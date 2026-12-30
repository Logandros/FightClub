local _, ns = ...

ns.queue = {}

local queueLookup = {}
local topPicks = {}
local processPending = false
local processTimeout = 0
local PROCESS_TIMEOUT = 12
local PROCESS_WAIT = 0.25

-- Level-order modes; rares-first is a separate combinable flag.
local SORT_MODES = {
	manual = true,
	asc = true,
	median = true,
	desc = true,
}

local function migrateSortSettings()
	local mode = ns.settings.queueSortMode
	-- Older single-mode "favorites" / "rares" → ascending (+ rares flag).
	if mode == "favorites" then
		ns.settings.queueSortMode = "asc"
	elseif mode == "rares" then
		ns.settings.queueSortRaresFirst = true
		ns.settings.queueSortMode = "asc"
	elseif not SORT_MODES[mode] then
		ns.settings.queueSortMode = "manual"
	end
	-- Dropped settings (Favorites First / Prefer Living / Prefer Full Health).
	ns.settings.queueSortFavoritesFirst = nil
	ns.settings.queuePreferLiving = nil
	ns.settings.queuePreferFullHealth = nil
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

--[[ Lock ]]

-- A locked pet keeps the first leveling slot, whatever the sort order or the
-- leveling preferences say, until it reaches 25 or leaves the queue.
function ns.queue:GetLockedPetID()
	local petID = ns.settings.queueLockedPetID
	if petID and queueLookup[petID] then
		return petID
	end
	return nil
end

function ns.queue:IsPetLocked(petID)
	return petID ~= nil and self:GetLockedPetID() == petID
end

function ns.queue:SetLockedPetID(petID)
	if petID and not queueLookup[petID] then
		return
	end
	ns.settings.queueLockedPetID = petID
	if petID then
		ns.trace:Add("Locked leveling pet: %s", ns.trace:Pet(petID))
	else
		ns.trace:Add("Leveling pet unlocked")
	end
	self:Process()
end

-- Any queued pet below 25 that can battle.
function ns.queue:HasPetThatCanLevel()
	local q = getQueue()
	for i = 1, #q do
		if self:PetIDCanLevel(q[i].petID) then
			return true
		end
	end
	return false
end

function ns.queue:IsEligiblePick(petID, exclude)
	if exclude and exclude[petID] then
		return false
	end
	return self:PetIDCanLevel(petID)
end

-- petID -> true (meets leveling preferences) / false (doesn't), for queued pets that can level.
local preferredLookup = {}

-- Top three queued pets for leveling slots. Pets meeting the active team's leveling
-- preferences come first; others only fill in when too few pets meet them.
function ns.queue:UpdateTopPicks()
	wipe(topPicks)
	wipe(preferredLookup)
	local q = getQueue()
	local prefsAPI = ns.preferences
	local teamID = prefsAPI and prefsAPI:GetActiveTeamID()
	local active = prefsAPI and prefsAPI:AreActive(teamID)
	local prefs = active and prefsAPI:GetCombined(teamID) or nil
	for i = 1, #q do
		local petID = q[i].petID
		if type(petID) == "string" and self:PetIDCanLevel(petID) then
			preferredLookup[petID] = (not active) or prefsAPI:IsPetPreferred(petID, prefs)
		end
	end
	local locked = self:GetLockedPetID()
	if locked and self:PetIDCanLevel(locked) then
		topPicks[1] = locked
		preferredLookup[locked] = true
	else
		locked = nil
	end
	for pass = 1, 2 do
		local want = pass == 1
		for i = 1, #q do
			if #topPicks >= 3 then
				return
			end
			local petID = q[i].petID
			if preferredLookup[petID] == want and petID ~= locked then
				topPicks[#topPicks + 1] = petID
			end
		end
	end
end

-- False only for a queued pet that fails the active leveling preferences.
function ns.queue:IsPetPreferred(petID)
	return preferredLookup[petID] ~= false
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

-- Weight layout (higher lists first): rarity (if rares-first) · level order · leftover rarity/name
local function sortWeight(petID, mode)
	local info = ns.petInfo:Get(petID)
	if not info or not info.valid then
		return 0, ""
	end
	local level = info.level or 0
	local rarity = info.quality or 0 -- 1 poor … 4 rare (blue)
	local owned = info.isOwned and 1 or 0
	local name = (info.name or ""):lower()
	local weight = owned * 100000000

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
		-- Rares-first alone can still sort when Active Sort needs an order.
		if mode == "manual" and ns.settings.queueSortRaresFirst then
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

	-- The locked pet left the queue (usually by reaching 25): release the lock.
	local locked = ns.settings.queueLockedPetID
	if locked and not queueLookup[locked] then
		ns.settings.queueLockedPetID = nil
		local info = ns.petInfo:Get(locked)
		if info and info.valid and (info.level or 0) >= 25 then
			print(format("%s %s reached level 25, so it's no longer locked as your leveling pet.",
				ns.constants.CHAT_PREFIX, info.name or "Your pet"))
		end
		ns.trace:Add("Leveling lock released: %s left the queue", ns.trace:Pet(locked))
	end

	if ns.settings.queueActiveSort then
		migrateSortSettings()
		local mode = ns.settings.queueSortMode
		if mode and mode ~= "manual" then
			self:SortQueue(mode)
		elseif ns.settings.queueSortRaresFirst then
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
					ns.trace:Add("Leveling slot %d: %s%s", slot, ns.trace:Pet(petID),
						ns.queue:IsPetLocked(petID) and " (locked)" or "")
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

-- Queue owned battle-capable pets under level 25 from imported teams.
-- AddPetID applies the same ownership, battle, and level rules as a manual add,
-- and leaves a pet that is already queued where it is.
function ns.queue:AddPetsFromImportedTeams(teamIDs)
	local added = 0
	if type(teamIDs) ~= "table" then
		return added
	end
	for i = 1, #teamIDs do
		local teamID = teamIDs[i]
		local team = teamID and FightClubSavedTeams and FightClubSavedTeams[teamID]
		if type(team) == "table" and type(team.pets) == "table" then
			for slot = 1, 3 do
				local petID = team.pets[slot]
				if type(petID) == "string" and self:AddPetID(petID) then
					added = added + 1
				end
			end
		end
	end
	return added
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
	if ns.settings.queueLockedPetID == petID then
		ns.settings.queueLockedPetID = nil
	end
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
	ns.settings.queueLockedPetID = nil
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

-- Add levelable pets from current Pets filters (one per speciesID; skip if that species has a 25).
function ns.queue:FillFromFiltered()
	local added = 0
	local seenSpecies = {}

	local q = getQueue()
	for i = 1, #q do
		local info = ns.petInfo:Get(q[i].petID)
		if info and info.speciesID then
			seenSpecies[info.speciesID] = true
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
				if not seenSpecies[speciesID] and not speciesHasLevel25(speciesID) then
					q = getQueue()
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
	return added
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

--[[ Auto-add newly learned pets (Options > Leveling Queue) ]]

local function speciesInQueue(speciesID, exceptPetID)
	local q = getQueue()
	for i = 1, #q do
		local petID = q[i] and q[i].petID
		if petID and petID ~= exceptPetID then
			local info = ns.petInfo:Get(petID)
			if info and info.valid and info.speciesID == speciesID then
				return true
			end
		end
	end
	return false
end

local function announceAutoAdd(info)
	local name = info.name or "Pet"
	if info.qualityR then
		name = format("|cff%02x%02x%02x[%s]|r", info.qualityR * 255, info.qualityG * 255, info.qualityB * 255, name)
	end
	local color = ChatTypeInfo and ChatTypeInfo.SYSTEM
	local text = format("%s has also been added to your leveling queue!", name)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage(text, color and color.r or 1, color and color.g or 1, color and color.b or 0)
	end
end

function ns.queue:TryAutoAddNewPet(petID, tries)
	if not ns.settings or not ns.settings.queueAutoAddNew or type(petID) ~= "string" then
		return
	end
	tries = tries or 0
	-- Pets caught in battle: wait until the battle is over before touching the queue.
	if C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle() then
		if tries < 60 then
			C_Timer.After(1, function()
				ns.queue:TryAutoAddNewPet(petID, tries + 1)
			end)
		end
		return
	end

	ns.petInfo:Invalidate(petID)
	local info = ns.petInfo:Get(petID)
	if not info or not info.valid then
		-- Journal data can lag a moment behind NEW_PET_ADDED.
		if tries < 5 then
			C_Timer.After(0.5, function()
				ns.queue:TryAutoAddNewPet(petID, tries + 1)
			end)
		end
		return
	end
	if not self:PetIDCanLevel(petID) or self:IsPetLeveling(petID) then
		return
	end

	local minQuality = tonumber(ns.settings.queueAutoAddMinQuality) or 1
	if (info.quality or 0) < minQuality then
		return
	end
	if ns.settings.queueAutoAddSkipDupes then
		if speciesHasLevel25(info.speciesID) or speciesInQueue(info.speciesID, petID) then
			return
		end
	end

	if self:AddPetID(petID) then
		announceAutoAdd(info)
	end
end

ns.events:Register(ns.queue, "NEW_PET_ADDED", function(self, petID)
	self:TryAutoAddNewPet(petID)
end)

ns.events:Register(ns.queue, "FIGHTCLUB_ROSTER_UPDATED", function(self)
	self:Process()
end)

ns.events:Register(ns.queue, "FIGHTCLUB_TEAM_LOADED", function(self)
	self:Process()
end)

ns.events:Register(ns.queue, "FIGHTCLUB_PREFERENCES_CHANGED", function(self)
	self:Process()
end)
