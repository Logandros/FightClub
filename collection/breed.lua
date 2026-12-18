local _, ns = ...

-- Self-contained breed engine. Breed display used to depend on BPBID_Internal,
-- which only exists when Rematch (or BattlePetBreedID) is loaded; with Rematch
-- disabled every breed label went blank. This uses Fight Club's own copy of the
-- BattlePetBreedID data (collection/breedData.lua -> ns.breedArrays).

ns.breed = {}

local BREED_NAMES = { nil, nil, "B/B", "P/P", "S/S", "H/H", "H/P", "P/S", "H/S", "P/B", "S/B", "H/B" }
local ALL_BREEDS = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 }

local function round(value)
	return math.floor(value + 0.5)
end

local function arrays()
	local data = ns.breedArrays
	if not data then
		return nil
	end
	if not data.BasePetStats and data.InitializeArrays then
		data.InitializeArrays()
	end
	if data.BasePetStats and data.BreedStats and data.RealRarityValues then
		return data
	end
	return nil
end

function ns.breed:GetName(breedID)
	return BREED_NAMES[tonumber(breedID) or 0]
end

-- Possible breed IDs for a species (array), or nil when unknown.
function ns.breed:GetPossible(speciesID)
	local data = arrays()
	return data and data.BreedsPerSpecies and data.BreedsPerSpecies[speciesID] or nil
end

-- Returns breedID (number) or nil. Picks the breed whose predicted stats are
-- closest to the pet's actual stats (same approach as BattlePetBreedID).
function ns.breed:Calculate(speciesID, quality, level, maxHealth, power, speed, wild, flying)
	level, quality = tonumber(level), tonumber(quality) or 0
	maxHealth, power, speed = tonumber(maxHealth), tonumber(power), tonumber(speed)
	if not speciesID or not level or level < 1 or not maxHealth or maxHealth <= 0 or not power or not speed then
		return nil
	end
	local data = arrays()
	if not data then
		return nil
	end
	local base = data.BasePetStats[speciesID]
	if not base then
		return nil
	end

	-- Flying racial: above 50% health the displayed speed is 150%.
	if flying then
		speed = speed / 1.5
	end
	local wildHP, wildPower = 1, 1
	if wild then
		wildHP = 1.2
		wildPower = level < 6 and 1.4 or 1.25
	end

	local minQ, maxQ = quality, quality
	if quality < 1 then
		minQ, maxQ = 1, 6
	end

	local possible = data.BreedsPerSpecies and data.BreedsPerSpecies[speciesID]
	local candidates = (possible and #possible > 0) and possible or ALL_BREEDS

	local bestDiff, bestID
	for q = minQ, maxQ do
		local rarity = data.RealRarityValues[q]
		if rarity then
			local ql = rarity * 2 * level
			for _, breedID in ipairs(candidates) do
				local stats = data.BreedStats[breedID]
				if stats then
					local hp = round(((base[1] + stats[1]) * ql * 5 + 100) / wildHP)
					local pw = round(((base[2] + stats[2]) * ql) / wildPower)
					local sp = round((base[3] + stats[3]) * ql)
					local diff = math.abs(hp - maxHealth) / 5 + math.abs(pw - power) + math.abs(sp - speed)
					if not bestDiff or diff < bestDiff - 0.0001 then
						bestDiff, bestID = diff, breedID
					end
				end
			end
		end
	end
	return bestID
end

-- Predicted max health, power and speed for a species and breed at a quality and
-- level (defaults: Rare, level 25). Returns nil when the data is unknown.
function ns.breed:GetStats(speciesID, breedID, quality, level)
	local data = arrays()
	local base = data and data.BasePetStats[speciesID]
	local stats = data and data.BreedStats[breedID]
	local rarity = data and data.RealRarityValues[quality or 4]
	if not base or not stats or not rarity then
		return nil
	end
	local ql = rarity * 2 * (level or 25)
	return round((base[1] + stats[1]) * ql * 5 + 100), round((base[2] + stats[2]) * ql), round((base[3] + stats[3]) * ql)
end
