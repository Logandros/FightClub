local _, ns = ...
local settings = ns.settings

ns.filters = {}

local filtered = {}
local searchWords = {}

local function ensureFilterTable()
	if type(FightClubSettings.filters) ~= "table" then
		FightClubSettings.filters = {
			search = "",
			collected = true,
			missing = true,
			favoritesOnly = false,
			battleOnly = true,
			families = {},
			strong = {},
			tough = {},
			sources = {},
			expansions = {},
			rarities = {},
			levelMin = 1,
			levelMax = 25,
			breeds = {},
			tags = {}, -- marker index 1-8, or 0 for "No Tag"
			other = {}, -- see OTHER_FILTERS
			showHidden = false,
			scriptsOnly = false,
			sort = "name",
			reverse = false,
			unique = false,
		}
	end
	-- Migrate older saved filter tables.
	if FightClubSettings.filters.battleOnly == nil then
		FightClubSettings.filters.battleOnly = true
	end
	if type(FightClubSettings.filters.other) ~= "table" then
		FightClubSettings.filters.other = {}
	end
	return FightClubSettings.filters
end

-- Hook settings defaults.
local previousApply = settings.ApplyDefaults
rawset(settings, "ApplyDefaults", function()
	previousApply()
	ensureFilterTable()
end)

local function anySelected(map)
	if not map then
		return false
	end
	for _, value in pairs(map) do
		if value then
			return true
		end
	end
	return false
end

local function isSelected(map, key)
	if not anySelected(map) then
		return true
	end
	return not not map[key]
end

local function lowerText(value)
	if type(value) ~= "string" then
		return ""
	end
	return value:lower()
end

--[[
	Search operators. A word shaped like key<op>value filters on a field instead
	of matching text:
	  level>20   speed=250-300   hp>=1500   breed=pp   quality=rare
	  family=beast   expansion=df   ability=bleed
	Numeric keys take =, !=, <, <=, >, >= or a range (a-b). Text keys take = or !=.
]]
local searchTerms = {}

local NUMERIC_KEYS = {
	level = "level", lvl = "level",
	health = "maxHealth", hp = "maxHealth",
	power = "power", pow = "power", pw = "power",
	speed = "speed", spd = "speed",
}
local TEXT_KEYS = {
	breed = "breed",
	quality = "quality", rarity = "quality",
	family = "family", type = "family",
	expansion = "expansion", exp = "expansion", xpac = "expansion",
	ability = "ability", ab = "ability", desc = "ability",
}
local QUALITY_WORDS = { poor = 1, common = 2, uncommon = 3, rare = 4, epic = 5, legendary = 6 }
local EXPANSION_WORDS = {
	classic = 0, vanilla = 0, tbc = 1, bc = 1, wotlk = 2, wrath = 2, cata = 3,
	mop = 4, wod = 5, legion = 6, bfa = 7, sl = 8, df = 9, tww = 10, mid = 11, midnight = 11,
}

local function parseNumberValue(op, value)
	local low, high = value:match("^(%d+)%-(%d+)$")
	if low then
		return { kind = "range", low = tonumber(low), high = tonumber(high) }
	end
	local number = tonumber(value)
	if not number then
		return nil
	end
	return { kind = op, value = number }
end

local function parseTerm(word)
	local key, op, value = word:match("^(%a+)([<>=!]+)(.+)$")
	if not key then
		key, value = word:match("^(%a+):(.+)$")
		op = "="
	end
	if not key then
		return nil
	end
	if op == "==" then
		op = "="
	end
	local field = NUMERIC_KEYS[key]
	if field then
		if op ~= "=" and op ~= "!=" and op ~= "<" and op ~= "<=" and op ~= ">" and op ~= ">=" then
			return nil
		end
		local test = parseNumberValue(op, value)
		if test then
			test.field = field
			return test
		end
		return nil
	end
	field = TEXT_KEYS[key]
	if field and (op == "=" or op == "!=") then
		return { field = field, text = value, negate = op == "!=" }
	end
	return nil
end

local function parseSearch(search)
	wipe(searchWords)
	wipe(searchTerms)
	search = (search or ""):lower()
	if search == "" then
		return searchWords
	end
	for word in search:gmatch("%S+") do
		local term = parseTerm(word)
		if term then
			searchTerms[#searchTerms + 1] = term
		else
			searchWords[#searchWords + 1] = word
		end
	end
	return searchWords
end

local function compareNumber(test, number)
	if number == nil then
		return false
	end
	local kind, value = test.kind, test.value
	if kind == "range" then
		return number >= math.min(test.low, test.high) and number <= math.max(test.low, test.high)
	elseif kind == "=" then
		return number == value
	elseif kind == "!=" then
		return number ~= value
	elseif kind == "<" then
		return number < value
	elseif kind == "<=" then
		return number <= value
	elseif kind == ">" then
		return number > value
	elseif kind == ">=" then
		return number >= value
	end
	return false
end

-- Lowercased name and description per ability, so the ability= search stays fast.
local abilityText = {}

local function getAbilityText(abilityID)
	local text = abilityText[abilityID]
	if text == nil then
		local ok, _, name, _, _, description = pcall(C_PetBattles.GetAbilityInfoByID, abilityID)
		text = ""
		if ok then
			text = lowerText(name) .. " " .. lowerText(description)
		end
		abilityText[abilityID] = text
	end
	return text
end

local function matchesTextTerm(info, term)
	local field, text = term.field, term.text
	if field == "breed" then
		local name = lowerText(info.breedName):gsub("/", "")
		local want = text:gsub("/", "")
		return name ~= "" and (name == want or tostring(info.breedID) == want)
	elseif field == "quality" then
		local want = QUALITY_WORDS[text] or tonumber(text)
		if not want then
			for word, quality in pairs(QUALITY_WORDS) do
				if word:sub(1, #text) == text then
					want = quality
					break
				end
			end
		end
		return info.isOwned and want ~= nil and info.quality == want
	elseif field == "family" then
		local name = lowerText(_G["BATTLE_PET_NAME_" .. (info.petType or 0)])
		return name ~= "" and name:sub(1, #text) == text
	elseif field == "expansion" then
		local expansionID = info.expansionID
		if expansionID == nil then
			return false
		end
		if EXPANSION_WORDS[text] then
			return expansionID == EXPANSION_WORDS[text]
		end
		if tonumber(text) then
			return expansionID == tonumber(text)
		end
		return lowerText(_G["EXPANSION_NAME" .. expansionID]):find(text, 1, true) ~= nil
	elseif field == "ability" then
		for i = 1, #(info.abilityIDs or {}) do
			if getAbilityText(info.abilityIDs[i]):find(text, 1, true) then
				return true
			end
		end
		return false
	end
	return false
end

local function matchesTerms(info)
	for i = 1, #searchTerms do
		local term = searchTerms[i]
		local hit
		if term.kind then
			-- Stats and level only mean something for pets you own.
			hit = info.isOwned and compareNumber(term, tonumber(info[term.field])) or false
		else
			hit = matchesTextTerm(info, term)
			if term.negate then
				hit = not hit
			end
		end
		if not hit then
			return false
		end
	end
	return true
end

local function matchesSearch(info, words)
	if #words == 0 then
		return true
	end

	local haystacks = {
		lowerText(info.name),
		lowerText(info.speciesName),
		lowerText(info.sourceText),
		lowerText(info.breedName),
	}
	for i = 1, #(info.abilityNames or {}) do
		local abilityName = info.abilityNames[i]
		if type(abilityName) == "string" then
			haystacks[#haystacks + 1] = abilityName:lower()
		end
	end

	for i = 1, #words do
		local word = words[i]
		local found = false
		for h = 1, #haystacks do
			if haystacks[h]:find(word, 1, true) then
				found = true
				break
			end
		end
		if not found then
			return false
		end
	end
	return true
end

local function matchesSource(info, sources)
	if not anySelected(sources) then
		return true
	end
	local text = lowerText(info.sourceText)
	for sourceID, enabled in pairs(sources) do
		if enabled then
			local label = _G["BATTLE_PET_SOURCE_" .. sourceID]
			if type(label) == "string" and text:find(label:lower(), 1, true) then
				return true
			end
		end
	end
	return false
end

local function matchesExpansion(info, expansions)
	if not anySelected(expansions) then
		return true
	end
	-- Expansion IDs are filled later from species data. Unknown species fail closed
	-- only when the player has picked specific expansions.
	local expansionID = info.expansionID
	if not expansionID then
		return false
	end
	return not not expansions[expansionID]
end

-- "Other" filters. All picked ones must match.
ns.filters.OTHER = {
	{ key = "inTeam", label = "In a Team" },
	{ key = "notInTeam", label = "Not in a Team" },
	{ key = "hasNotes", label = "Has Notes" },
	{ key = "tradable", label = "Tradable" },
	{ key = "notTradable", label = "Not Tradable" },
	{ key = "duplicates", label = "Two or More Copies" },
	{ key = "no25", label = "Species Has No Level 25" },
	{ key = "currentZone", label = "Found in Current Zone" },
}

-- Per-run facts about the whole collection: copies owned and level-25 owned
-- per species.
local speciesCount, speciesHas25 = {}, {}

local function countCollection()
	wipe(speciesCount)
	wipe(speciesHas25)
	for petKey in ns.roster:AllPets() do
		local info = ns.petInfo:Get(petKey)
		if info and info.valid and info.isOwned and info.speciesID then
			speciesCount[info.speciesID] = (speciesCount[info.speciesID] or 0) + 1
			if (info.level or 0) >= 25 then
				speciesHas25[info.speciesID] = true
			end
		end
	end
end

local function matchesOther(info, other, zone)
	if other.inTeam or other.notInTeam then
		local inTeam = info.isOwned and info.petID and ns.savedTeams:CountTeamsForPet(info.petID) > 0
		if other.inTeam and not inTeam then
			return false
		end
		if other.notInTeam and inTeam then
			return false
		end
	end
	if other.hasNotes and not ns.notes:HasAny(info.speciesID, info.isOwned and info.petID) then
		return false
	end
	if other.tradable and not info.tradable then
		return false
	end
	if other.notTradable and info.tradable then
		return false
	end
	if other.duplicates and (speciesCount[info.speciesID] or 0) < 2 then
		return false
	end
	if other.no25 and speciesHas25[info.speciesID] then
		return false
	end
	if other.currentZone then
		if not zone or not lowerText(info.sourceText):find(zone, 1, true) then
			return false
		end
	end
	return true
end

local function matchesTag(info, tags)
	if not anySelected(tags) then
		return true
	end
	local tag = info.isOwned and ns.petMarks:GetTag(info.petID) or 0
	return not not tags[tag]
end

function ns.filters:Get()
	return ensureFilterTable()
end

function ns.filters:SetSearch(text)
	local filters = ensureFilterTable()
	filters.search = text or ""
	ns.events:Fire("FIGHTCLUB_FILTERS_CHANGED")
end

function ns.filters:Toggle(key, subKey)
	local filters = ensureFilterTable()
	if subKey ~= nil then
		filters[key] = filters[key] or {}
		filters[key][subKey] = not filters[key][subKey]
	else
		filters[key] = not filters[key]
	end
	ns.events:Fire("FIGHTCLUB_FILTERS_CHANGED")
end

function ns.filters:Set(key, value, silent)
	local filters = ensureFilterTable()
	filters[key] = value
	if not silent then
		ns.events:Fire("FIGHTCLUB_FILTERS_CHANGED")
	end
end

function ns.filters:Reset()
	FightClubSettings.filters = nil
	ensureFilterTable()
	ns.events:Fire("FIGHTCLUB_FILTERS_CHANGED")
end

-- Tags and hidden pets live outside the filter table; refilter when they change.
ns.events:Register(ns.filters, "FIGHTCLUB_PET_MARKS_CHANGED", function()
	ns.events:Fire("FIGHTCLUB_FILTERS_CHANGED")
end)

function ns.filters:GetResults()
	return filtered
end

function ns.filters:GetResultCount()
	return #filtered
end

function ns.filters:Run()
	wipe(filtered)
	local filters = ensureFilterTable()
	local words = parseSearch(filters.search)
	local uniqueBest = {}
	local other = filters.other or {}
	local useOther = anySelected(other)
	local zone
	if other.currentZone then
		zone = lowerText(GetZoneText and GetZoneText() or "")
		if zone == "" then
			zone = nil
		end
	end
	if other.duplicates or other.no25 then
		countCollection()
	end

	for petKey in ns.roster:AllPets() do
		local info = ns.petInfo:Get(petKey)
		if info and info.valid then
			local ok = true

			if info.isOwned and not filters.collected then
				ok = false
			elseif (not info.isOwned) and not filters.missing then
				ok = false
			end

			if ok and filters.favoritesOnly and not info.isFavorite then
				ok = false
			end

			if ok and not filters.showHidden and ns.petMarks:IsHidden(info) then
				ok = false
			end

			if ok and not matchesTag(info, filters.tags) then
				ok = false
			end

			if ok and useOther and not matchesOther(info, other, zone) then
				ok = false
			end

			-- Companions (balloons, squires, etc.) still appear in the journal with
			-- stats/abilities, but Blizzard sets canBattle=false.
			if ok and filters.battleOnly and not info.canBattle then
				ok = false
			end

			if ok and not isSelected(filters.families, info.petType) then
				ok = false
			end

			if ok and anySelected(filters.strong) then
				local hit = false
				if info.strongVs then
					for _, family in pairs(info.strongVs) do
						if filters.strong[family] then
							hit = true
							break
						end
					end
				end
				if not hit then
					ok = false
				end
			end

			if ok and anySelected(filters.tough) then
				if not (info.toughFamily and filters.tough[info.toughFamily]) then
					ok = false
				end
			end

			if ok and not matchesSource(info, filters.sources) then
				ok = false
			end

			if ok and not matchesExpansion(info, filters.expansions) then
				ok = false
			end

			if ok and anySelected(filters.rarities) then
				if not info.isOwned or not filters.rarities[info.quality] then
					ok = false
				end
			end

			if ok and info.isOwned then
				local level = info.level or 0
				if level < (filters.levelMin or 1) or level > (filters.levelMax or 25) then
					ok = false
				end
			end

			if ok and anySelected(filters.breeds) then
				if not info.breedID or not filters.breeds[info.breedID] then
					ok = false
				end
			end

			-- scriptsOnly stays stubbed: Teams panel shows script badges / Edit Script.
			-- Pet-collection script filter can wire to ns.pbs later if needed.
			if ok and filters.scriptsOnly then
				ok = false
			end

			if ok and not matchesSearch(info, words) then
				ok = false
			end

			if ok and #searchTerms > 0 and not matchesTerms(info) then
				ok = false
			end

			if ok then
				if filters.unique then
					local speciesID = info.speciesID
					local previous = uniqueBest[speciesID]
					if not previous then
						uniqueBest[speciesID] = petKey
					else
						local prevInfo = ns.petInfo:Get(previous)
						local better = false
						if info.isOwned and not prevInfo.isOwned then
							better = true
						elseif info.isOwned and prevInfo.isOwned then
							if (info.quality or 0) > (prevInfo.quality or 0) then
								better = true
							elseif info.quality == prevInfo.quality and (info.level or 0) > (prevInfo.level or 0) then
								better = true
							elseif info.quality == prevInfo.quality and info.level == prevInfo.level and (info.maxHealth or 0) > (prevInfo.maxHealth or 0) then
								better = true
							end
						end
						if better then
							uniqueBest[speciesID] = petKey
						end
					end
				else
					filtered[#filtered + 1] = petKey
				end
			end
		end
	end

	if filters.unique then
		for _, petKey in pairs(uniqueBest) do
			filtered[#filtered + 1] = petKey
		end
	end

	ns.sort:Apply(filtered, filters)
	ns.events:Fire("FIGHTCLUB_FILTERED_LIST_UPDATED")
	return filtered
end
