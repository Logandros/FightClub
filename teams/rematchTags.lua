local _, ns = ...

-- Rematch compact pet tags → Fight Club pets / abilities / FC tags.
-- Rematch format: AAA B SSSS  (abilities 0-2, breed base32, species base32)
-- Specials: ZL, ZI, ZR<type>, ZU, ZN…; queue: Q + level + rarity + breed + species

ns.rematchTags = {}

local DIGITS = "0123456789ABCDEFGHIJKLMNOPQRSTUV"

local function toBase32(number)
	number = tonumber(number)
	if not number then
		return nil
	end
	number = math.abs(math.floor(number))
	local out = {}
	repeat
		local digit = (number % 32) + 1
		number = math.floor(number / 32)
		table.insert(out, 1, DIGITS:sub(digit, digit))
	until number == 0
	return table.concat(out)
end

local function fromBase32(str)
	if type(str) ~= "string" or str == "" then
		return nil
	end
	return tonumber(str, 32)
end

ns.rematchTags.ToBase32 = toBase32
ns.rematchTags.FromBase32 = fromBase32

local abilityList = {}
local abilityLevels = {}

local function speciesAbilityList(speciesID)
	wipe(abilityList)
	wipe(abilityLevels)
	if not speciesID then
		return nil
	end
	local ok = pcall(C_PetJournal.GetPetAbilityList, speciesID, abilityList, abilityLevels)
	if not ok then
		return nil
	end
	return abilityList
end

-- Rematch ability digit 1/2 → concrete abilityID for that slot (0 = unset).
local function abilityIDsFromOffsets(speciesID, o1, o2, o3)
	local list = speciesAbilityList(speciesID)
	local a1, a2, a3 = 0, 0, 0
	if not list then
		return a1, a2, a3
	end
	local function pick(slot, offset)
		offset = tonumber(offset) or 0
		if offset ~= 1 and offset ~= 2 then
			return 0
		end
		return list[slot + (offset - 1) * 3] or 0
	end
	return pick(1, o1), pick(2, o2), pick(3, o3)
end

-- Decode a Rematch tag into FC slot fields.
-- Returns: petID (0 / "ignored" / "random:n" / BattlePet / speciesID), fcTag, a1, a2, a3
function ns.rematchTags:Decode(tag, exclude)
	exclude = exclude or {}
	if type(tag) ~= "string" or tag == "" then
		return nil, "ZU", 0, 0, 0
	end

	if tag == "ZL" then
		return 0, "ZL", 0, 0, 0
	end
	if tag == "ZI" then
		return "ignored", "ZI", 0, 0, 0
	end
	if tag == "ZU" then
		return nil, "ZU", 0, 0, 0
	end

	local randomType = tag:match("^ZR(%w+)$")
	if randomType then
		local petType = fromBase32(randomType) or 0
		local petID = "random:" .. petType
		return petID, "ZR:" .. petType, 0, 0, 0
	end

	-- Notable/unnotable enemy pets — treat as ignored for FC teams.
	if tag:match("^ZN") then
		return "ignored", "ZI", 0, 0, 0
	end

	-- Queue tag: Q + level + rarity + breed + species
	local forQueue = tag:sub(1, 1) == "Q"
	local speciesID = fromBase32(tag:sub(5))
	if not speciesID then
		return nil, "ZU", 0, 0, 0
	end

	local breedID = fromBase32(tag:sub(4, 4)) or 0
	local a1, a2, a3 = 0, 0, 0
	if not forQueue then
		a1, a2, a3 = abilityIDsFromOffsets(speciesID, tag:sub(1, 1), tag:sub(2, 2), tag:sub(3, 3))
	end

	local minLevel, minRarity, maxLevel = 0, 0, 25
	if forQueue then
		minLevel = fromBase32(tag:sub(2, 2)) or 0
		minRarity = fromBase32(tag:sub(3, 3)) or 0
		maxLevel = 24
	end

	local bestID, bestWeight = nil, -1
	local owned = ns.roster:GetSpeciesPetIDs(speciesID)
	if owned then
		for i = 1, #owned do
			local petID = owned[i]
			if not exclude[petID] then
				local info = ns.petInfo:Get(petID)
				if info and info.valid and info.canBattle and info.level then
					local level = info.level or 0
					local rarity = info.quality or 0
					if level >= minLevel and level <= maxLevel and rarity >= minRarity then
						local breedWeight = (breedID ~= 0 and info.breedID == breedID) and 1 or 0
						local levelWeight = forQueue and (25 - level) or level
						local rarityWeight = rarity
						local weight
						if forQueue then
							weight = breedWeight * 1000 + levelWeight * 10 + rarityWeight
						else
							weight = levelWeight * 100 + breedWeight * 10 + rarityWeight
						end
						if weight > bestWeight then
							bestWeight = weight
							bestID = petID
						end
					end
				end
			end
		end
	end

	local petID = bestID or speciesID
	if type(petID) == "string" and petID:find("^BattlePet%-") then
		exclude[petID] = true
	end

	local fcTag
	if type(petID) == "string" and petID:find("^BattlePet%-") then
		fcTag = ns.tags:Create(petID, a1, a2, a3)
	else
		fcTag = format("S:%d|A:%d,%d,%d|B:%d", speciesID, a1, a2, a3, breedID)
	end

	return petID, fcTag, a1, a2, a3
end

-- Build a Rematch tag from an FC team slot (for export).
function ns.rematchTags:EncodeFromSlot(petID, abilities, fcTag)
	local special, randomType = ns.tags:IsSpecial(petID)
	if special == "leveling" then
		return "ZL"
	end
	if special == "ignored" then
		return "ZI"
	end
	if special == "random" then
		return "ZR" .. (toBase32(randomType or 0) or "0")
	end

	local parsed = fcTag and ns.tags:Parse(fcTag)
	local speciesID = parsed and parsed.speciesID
	local breedID = parsed and parsed.breedID or 0
	local a1 = abilities and abilities[1] or (parsed and parsed.abilities and parsed.abilities[1]) or 0
	local a2 = abilities and abilities[2] or (parsed and parsed.abilities and parsed.abilities[2]) or 0
	local a3 = abilities and abilities[3] or (parsed and parsed.abilities and parsed.abilities[3]) or 0

	if not speciesID then
		local info = ns.petInfo:Get(petID)
		if info and info.valid then
			speciesID = info.speciesID
			breedID = info.breedID or breedID
		elseif type(petID) == "number" then
			speciesID = petID
		end
	end
	if not speciesID then
		return "ZU"
	end

	local list = speciesAbilityList(speciesID)
	local function offset(slot, abilityID)
		abilityID = tonumber(abilityID) or 0
		if abilityID == 0 or not list then
			return 0
		end
		if list[slot] == abilityID then
			return 1
		end
		if list[slot + 3] == abilityID then
			return 2
		end
		return 0
	end

	return format(
		"%d%d%d%s%s",
		offset(1, a1),
		offset(2, a2),
		offset(3, a3),
		toBase32(breedID or 0) or "0",
		toBase32(speciesID) or "0"
	)
end

-- Queue export tag from owned petID (Rematch Q-prefix style).
function ns.rematchTags:EncodeQueuePet(petID)
	local info = ns.petInfo:Get(petID)
	if not info or not info.valid or not info.speciesID then
		return nil
	end
	return format(
		"Q%s%s%s%s",
		toBase32(info.level or 0) or "0",
		toBase32(info.quality or 0) or "0",
		toBase32(info.breedID or 0) or "0",
		toBase32(info.speciesID) or "0"
	)
end
