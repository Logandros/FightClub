local _, ns = ...

ns.queue = {}

local queueLookup = {}
local topPicks = {}
local processPending = false
local processTimeout = 0
local PROCESS_TIMEOUT = 12
local PROCESS_WAIT = 0.25

-- Level-order modes only; rares/favorites are separate combinable flags.
local SORT_MODES = {
	manual = true,
	asc = true,
	median = true,
	desc = true,
}

local function migrateSortSettings()
	local mode = ns.settings.queueSortMode
	-- Older single-mode "favorites" / "rares" become flags + ascending level.
	if mode == "favorites" then
		ns.settings.queueSortFavoritesFirst = true
		ns.settings.queueSortMode = "asc"
	elseif mode == "rares" then
		ns.settings.queueSortRaresFirst = true
		ns.settings.queueSortMode = "asc"
	elseif not SORT_MODES[mode] then
		ns.settings.queueSortMode = "manual"
	end
end

local function getQueue()
	local q = ns.settings.LevelingQueue
	if type(q) ~= "table" then
		q = {}
		ns.settings.LevelingQueue = q
	end
	return q
end

local function fireChanged()
	ns.events:Fire("FIGHTCLUB_QUEUE_CHANGED")
end

local function rebuildLookup()
	wipe(queueLookup)
	local q = getQueue()
	for i = 1, #q do
		local petID = q[i] and q[i].petID
		if type(petID) == "string" then
			queueLookup[petID] = i
		end
	end
end

function ns.queue:GetQueue()
	return getQueue()
end

function ns.queue:GetCount()
	return #getQueue()
end

function ns.queue:IsPetLeveling(petID)
	return petID and queueLookup[petID] ~= nil
end

function ns.queue:GetPetIndex(petID)
	return petID and queueLookup[petID]
end

function ns.queue:PetIDCanLevel(petID)
	if type(petID) ~= "string" then
		return false
	end
	local info = ns.petInfo:Get(petID)
	return info
		and info.valid
		and info.isOwned
		and info.canBattle
		and type(info.level) == "number"
		and info.level < 25
end

local function isLiving(info)
	if not info then
		return false
	end
	local health = info.health or 0
	return health > 0
end

local function isFullHealth(info)
	if not info then
		return false
	end
	local health = info.health or 0
	local maxHealth = info.maxHealth or 0
	return maxHealth > 0 and health >= maxHealth
end

function ns.queue:IsEligiblePick(petID, exclude)
	if exclude and exclude[petID] then
		return false
	end
	if not self:PetIDCanLevel(petID) then
		return false
	end
	local info = ns.petInfo:Get(petID)
	if ns.settings.queuePreferLiving and not isLiving(info) then
		return false
	end
	if ns.settings.queuePreferFullHealth and not isFullHealth(info) then
		return false
	end
	return true
end

function ns.queue:UpdateTopPicks()
	wipe(topPicks)
	local q = getQueue()
	local preferLiving = ns.settings.queuePreferLiving
	local preferFull = ns.settings.queuePreferFullHealth

	local function consider(strictLiving, strictFull)
		for i = 1, #q do
			if #topPicks >= 3 then
				return
			end
			local petID = q[i].petID
			if type(petID) == "string" and self:PetIDCanLevel(petID) then
				local info = ns.petInfo:Get(petID)
				local ok = true
				if strictLiving and not isLiving(info) then
					ok = false
				end
				if ok and strictFull and not isFullHealth(info) then
					ok = false
				end
				if ok then
					local already = false
					for j = 1, #topPicks do
						if topPicks[j] == petID then
							already = true
							break
						end
					end
					if not already then
						topPicks[#topPicks + 1] = petID
					end
				end
			end
		end
	end

	-- Strictest first, then relax so slots still fill when possible.
	if preferLiving and preferFull then
		consider(true, true)
	end
	if preferLiving then
		consider(true, false)
	end
	consider(false, false)
end

function ns.queue:GetTopPick(index)
	return topPicks[index]
end

function ns.queue:GetTopPickExcluding(exclude)
	exclude = exclude or {}
	for i = 1, #topPicks do
		local petID = topPicks[i]
		if petID and not exclude[petID] then
			return petID
		end
	end
	-- Fallback: scan queue if topPicks empty/stale.
	local q = getQueue()
	for i = 1, #q do
		local petID = q[i].petID
		if petID and not exclude[petID] and self:IsEligiblePick(petID, exclude) then
			return petID
		end
	end
	for i = 1, #q do
		local petID = q[i].petID
		if petID and not exclude[petID] and self:PetIDCanLevel(petID) then
			return petID
		end
	end
	return nil
end

--[[ Sorting ]]

local function medianScore(level)
	-- Closer to 10.5 ranks higher for median sort.
	return 1000 - math.abs((level or 0) - 10.5) * 40
end

-- Weight layout (higher lists first), Rematch-style layers:
--   favorites flag · rarity (if rares-first) · level order · leftover rarity/name
local function sortWeight(petID, mode)
	local info = ns.petInfo:Get(petID)
	if not info or not info.valid then
		return 0, ""
	end
	local level = info.level or 0
	local rarity = info.quality or 0 -- 1 poor … 4 rare (blue)
	local favorite = info.isFavorite and 1 or 0
	local owned = info.isOwned and 1 or 0
	local name = (info.name or ""):lower()
	local weight = owned * 100000000

	if ns.settings.queueSortFavoritesFirst then
		weight = weight + favorite * 10000000
	end
	if ns.settings.queueSortRaresFirst then
		weight = weight + rarity * 1000000
	end

	if mode == "asc" then
		weight = weight + (25 - level) * 1000
	elseif mode == "desc" then
		weight = weight + level * 1000
	elseif mode == "median" then
		weight = weight + medianScore(level) * 10
	end

	-- Mild rarity tiebreak even when Rares First is off.
	if not ns.settings.queueSortRaresFirst then
		weight = weight + rarity
	end
	return weight, name
end

function ns.queue:SortQueue(mode)
	migrateSortSettings()
	mode = mode or ns.settings.queueSortMode or "asc"
	if mode == "manual" or not SORT_MODES[mode] then
		-- Flags alone can still sort when Active Sort / explicit Apply needs an order:
		-- treat as ascending level underneath.
		if mode == "manual" and (ns.settings.queueSortRaresFirst or ns.settings.queueSortFavoritesFirst) then
			mode = "asc"
		else
			return
		end
	end
	if SORT_MODES[mode] and mode ~= "manual" then
		ns.settings.queueSortMode = mode
	end

	local q = getQueue()
	local weights = {}
	local names = {}
	for i = 1, #q do
		local petID = q[i].petID
		local w, n = sortWeight(petID, mode)
		weights[petID] = w
		names[petID] = n
	end

	table.sort(q, function(a, b)
		local wa = weights[a.petID] or 0
		local wb = weights[b.petID] or 0
		if wa ~= wb then
			return wa > wb
		end
		local na = names[a.petID] or ""
		local nb = names[b.petID] or ""
		if na ~= nb then
			return na < nb
		end
		return tostring(a.petID) < tostring(b.petID)
	end)

	rebuildLookup()
end

function ns.queue:DescribeSort()
	migrateSortSettings()
	local mode = ns.settings.queueSortMode or "manual"
	local parts = {}
	if mode == "asc" then
		parts[#parts + 1] = "Ascending Level"
	elseif mode == "median" then
		parts[#parts + 1] = "Median Level"
	elseif mode == "desc" then
		parts[#parts + 1] = "Descending Level"
	else
		parts[#parts + 1] = "Manual order"
	end
	if ns.settings.queueSortRaresFirst then
		parts[#parts + 1] = "Rares first"
	end
	if ns.settings.queueSortFavoritesFirst then
		parts[#parts + 1] = "Favorites first"
	end
	if ns.settings.queueActiveSort then
		parts[#parts + 1] = "Active"
	end
	return table.concat(parts, " · ")
end

--[[ Update / Process ]]

function ns.queue:Update()
	local q = getQueue()
	for i = #q, 1, -1 do
		local entry = q[i]
		local petID = entry and entry.petID
		if type(petID) ~= "string" then
			table.remove(q, i)
		else
			local info = ns.petInfo:Get(petID)
			if not info or not info.valid or not info.isOwned then
				table.remove(q, i)
			elseif (info.level or 0) >= 25 then
				table.remove(q, i)
			end
		end
	end

	-- Deduplicate
	wipe(queueLookup)
	for i = #q, 1, -1 do
		local petID = q[i].petID
		if queueLookup[petID] then
			table.remove(q, i)
		else
			queueLookup[petID] = true
		end
	end
	rebuildLookup()

	if ns.settings.queueActiveSort then
		migrateSortSettings()
		local mode = ns.settings.queueSortMode
		if mode and mode ~= "manual" then
			self:SortQueue(mode)
		elseif ns.settings.queueSortRaresFirst or ns.settings.queueSortFavoritesFirst then
			self:SortQueue("asc")
		end
	end

	self:UpdateTopPicks()
end

local function runProcess()
	ns.queue:UpdateTopPicks()
	local pickIndex = 1
	local slotted = false
	local firstSlotted -- #1 queue pet newly put into a leveling slot (toast)

	for slot = 1, 3 do
		local special = ns.loadouts:GetSpecialPetID(slot)
		if special == 0 or ns.tags:IsSpecial(special) == "leveling" then
			local petID = ns.queue:GetTopPick(pickIndex)
			if petID then
				local ok, loaded = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
				if ok and loaded ~= petID then
					ns.loadouts:SlotPet(slot, petID)
					-- Keep leveling intent on the special overlay.
					ns.loadouts:SetSpecialPetID(slot, 0)
					slotted = true
					if pickIndex == 1 then
						firstSlotted = petID
					end
				end
				pickIndex = pickIndex + 1
			end
		end
	end

	if firstSlotted and ns.toast and ns.toast.MaybeToastNewTopPet then
		ns.toast:MaybeToastNewTopPet(firstSlotted)
	end

	if slotted and processTimeout > 0 then
		processTimeout = processTimeout - 1
		C_Timer.After(PROCESS_WAIT, runProcess)
	else
		processPending = false
		fireChanged()
	end
end

local function startProcess()
	processPending = false
	ns.queue:Update()
	processTimeout = PROCESS_TIMEOUT
	runProcess()
end

function ns.queue:Process()
	if processPending then
		return
	end
	processPending = true
	C_Timer.After(0, startProcess)
end

function ns.queue:ProcessNow()
	processPending = false
	startProcess()
end

--[[ CRUD ]]

function ns.queue:AddPetID(petID)
	if not self:PetIDCanLevel(petID) then
		return false
	end
	if self:IsPetLeveling(petID) then
		return false
	end
	local q = getQueue()
	q[#q + 1] = { petID = petID }
	rebuildLookup()
	self:Process()
	return true
end

function ns.queue:InsertPetID(petID, index)
	if not self:PetIDCanLevel(petID) then
		return false
	end
	local q = getQueue()
	index = math.max(1, math.min(index or (#q + 1), #q + 1))
	if self:IsPetLeveling(petID) then
		self:MoveIndex(self:GetPetIndex(petID), index)
		return true
	end
	table.insert(q, index, { petID = petID })
	rebuildLookup()
	self:Process()
	return true
end

function ns.queue:RemovePetID(petID)
	local index = self:GetPetIndex(petID)
	if not index then
		return
	end
	table.remove(getQueue(), index)
	rebuildLookup()
	self:Process()
end

function ns.queue:MoveIndex(oldIndex, newIndex)
	local q = getQueue()
	local size = #q
	if type(oldIndex) ~= "number" or oldIndex < 1 or oldIndex > size then
		return
	end
	if type(newIndex) ~= "number" or newIndex < 1 or newIndex > size + 1 then
		return
	end
	if oldIndex == newIndex or oldIndex + 1 == newIndex then
		return
	end
	local entry = table.remove(q, oldIndex)
	if newIndex > oldIndex then
		newIndex = newIndex - 1
	end
	table.insert(q, newIndex, entry)
	rebuildLookup()
	self:Process()
end

function ns.queue:MoveToTop(petID)
	local index = self:GetPetIndex(petID)
	if index and index > 1 then
		self:MoveIndex(index, 1)
	end
end

function ns.queue:MoveUp(petID)
	local index = self:GetPetIndex(petID)
	if index and index > 1 then
		self:MoveIndex(index, index - 1)
	end
end

function ns.queue:MoveDown(petID)
	local index = self:GetPetIndex(petID)
	local q = getQueue()
	if index and index < #q then
		self:MoveIndex(index, index + 2)
	end
end

function ns.queue:MoveToBottom(petID)
	local index = self:GetPetIndex(petID)
	local q = getQueue()
	if index and index < #q then
		self:MoveIndex(index, #q + 1)
	end
end

function ns.queue:Empty()
	wipe(getQueue())
	rebuildLookup()
	wipe(topPicks)
	self:Process()
end

--[[ Fill from Pets filters ]]

local function speciesHasLevel25(speciesID)
	for petID in ns.roster:AllPets() do
		if type(petID) == "string" then
			local info = ns.petInfo:Get(petID)
			if info and info.valid and info.speciesID == speciesID and (info.level or 0) >= 25 then
				return true
			end
		end
	end
	return false
end

-- TEMP DEBUG: remove ExplainFilteredFill + /pl queuewhy + Pets "Why Filtered Skip Queue?"
-- once fill skip behavior is confirmed. Analyze filter vs Fill rules (no changes).
function ns.queue:ExplainFilteredFill(fillMore, printReport)
	ns.filters:Run()
	local results = ns.filters:GetResults()
	local stats = {
		listed = #results,
		added = 0,
		notOwned = 0,
		cantLevel = 0,
		alreadyQueued = 0,
		speciesInQueue = 0,
		hasLevel25 = 0,
		duplicateInList = 0,
	}
	local examples = {
		cantLevel = {},
		alreadyQueued = {},
		speciesInQueue = {},
		hasLevel25 = {},
		duplicateInList = {},
		notOwned = {},
	}
	local seenSpecies = {}

	if not fillMore then
		local q = getQueue()
		for i = 1, #q do
			local info = ns.petInfo:Get(q[i].petID)
			if info and info.speciesID then
				seenSpecies[info.speciesID] = "queue"
			end
		end
	end

	local function note(bucket, name)
		local list = examples[bucket]
		if list then
			list[#list + 1] = name or "?"
		end
	end

	local function printNames(label, count, names)
		if count <= 0 then
			return
		end
		print(format("  %s: %d", label, count))
		-- Chat lines stay readable; chunk names ~6 per line.
		local chunk = {}
		for i = 1, #names do
			chunk[#chunk + 1] = names[i]
			if #chunk == 6 or i == #names then
				print("    " .. table.concat(chunk, ", "))
				wipe(chunk)
			end
		end
	end

	for i = 1, #results do
		local petKey = results[i]
		local info = ns.petInfo:Get(petKey)
		local name = info and info.name or tostring(petKey)

		if type(petKey) ~= "string" or not petKey:find("^BattlePet%-") then
			stats.notOwned = stats.notOwned + 1
			note("notOwned", name)
		elseif self:IsPetLeveling(petKey) then
			stats.alreadyQueued = stats.alreadyQueued + 1
			note("alreadyQueued", name)
		elseif not self:PetIDCanLevel(petKey) then
			stats.cantLevel = stats.cantLevel + 1
			note("cantLevel", name)
		elseif not fillMore and seenSpecies[info.speciesID] == "queue" then
			stats.speciesInQueue = stats.speciesInQueue + 1
			note("speciesInQueue", name)
		elseif not fillMore and seenSpecies[info.speciesID] == "list" then
			stats.duplicateInList = stats.duplicateInList + 1
			note("duplicateInList", name)
		elseif not fillMore and speciesHasLevel25(info.speciesID) then
			stats.hasLevel25 = stats.hasLevel25 + 1
			note("hasLevel25", name)
		else
			stats.added = stats.added + 1
			if not fillMore and info.speciesID then
				seenSpecies[info.speciesID] = "list"
			end
		end
	end

	if printReport then
		local mode = fillMore and "Fill More" or "Fill Queue"
		local prefix = (ns.constants and ns.constants.CHAT_PREFIX) or "|cff66bbffFight Club|r"
		print(format("%s %s breakdown (%d in filtered list):", prefix, mode, stats.listed))
		print(format("  would add: %d", stats.added))
		printNames("skipped not owned/missing", stats.notOwned, examples.notOwned)
		printNames("skipped can't level (25 / no battle / invalid)", stats.cantLevel, examples.cantLevel)
		printNames("skipped already in queue", stats.alreadyQueued, examples.alreadyQueued)
		printNames("skipped species already in queue", stats.speciesInQueue, examples.speciesInQueue)
		printNames("skipped species already has a 25", stats.hasLevel25, examples.hasLevel25)
		printNames("skipped extra copy of species in list", stats.duplicateInList, examples.duplicateInList)
	end

	return stats
end

-- fillMore: allow species that already have a 25 or are already represented in queue
function ns.queue:FillFromFiltered(fillMore)
	local stats = self:ExplainFilteredFill(fillMore, true)
	local added = 0
	local seenSpecies = {}

	if not fillMore then
		local q = getQueue()
		for i = 1, #q do
			local info = ns.petInfo:Get(q[i].petID)
			if info and info.speciesID then
				seenSpecies[info.speciesID] = true
			end
		end
	end

	ns.filters:Run()
	local results = ns.filters:GetResults()
	for i = 1, #results do
		local petKey = results[i]
		if type(petKey) == "string" and petKey:find("^BattlePet%-") then
			local info = ns.petInfo:Get(petKey)
			if info and self:PetIDCanLevel(petKey) and not self:IsPetLeveling(petKey) then
				local speciesID = info.speciesID
				local allow = fillMore
					or (not seenSpecies[speciesID] and not speciesHasLevel25(speciesID))
				if allow then
					local q = getQueue()
					q[#q + 1] = { petID = petKey }
					seenSpecies[speciesID] = true
					added = added + 1
				end
			end
		end
	end

	if added > 0 then
		rebuildLookup()
		self:Process()
	end
	return added, stats
end

function ns.queue:Initialize()
	getQueue()
	migrateSortSettings()
	rebuildLookup()
	self:Update()
end

ns.events:Register(ns.queue, "FIGHTCLUB_READY", function(self)
	self:Initialize()
	self:Process()
end)

ns.events:Register(ns.queue, "FIGHTCLUB_ROSTER_UPDATED", function(self)
	self:Process()
end)

ns.events:Register(ns.queue, "FIGHTCLUB_TEAM_LOADED", function(self)
	self:Process()
end)
