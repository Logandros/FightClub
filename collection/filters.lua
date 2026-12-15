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
			tags = {},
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

local function parseSearch(search)
	wipe(searchWords)
	search = (search or ""):lower()
	if search == "" then
		return searchWords
	end
	for word in search:gmatch("%S+") do
		searchWords[#searchWords + 1] = word
	end
	return searchWords
end

local function lowerText(value)
	if type(value) ~= "string" then
		return ""
	end
	return value:lower()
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
