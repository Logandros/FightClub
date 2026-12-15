local _, ns = ...

ns.tags = {}

-- Fight Club tag format (owned, not Rematch-compatible):
--   ZL              leveling
--   ZI              ignored
--   ZR:<type>       random (0 = any type, 1-10 = pet type)
--   S:<species>|A:<a1>,<a2>,<a3>|B:<breed>
-- Ability IDs are stored raw; 0 means unset.

function ns.tags:IsSpecial(petID)
	if petID == 0 or petID == "0" then
		return "leveling"
	end
	if petID == "ignored" then
		return "ignored"
	end
	if type(petID) == "string" then
		local value = petID:match("^random:(%d+)$")
		if value then
			return "random", tonumber(value)
		end
	end
	return nil
end

function ns.tags:Create(petID, a1, a2, a3)
	local special, randomType = self:IsSpecial(petID)
	if special == "leveling" then
		return "ZL"
	end
	if special == "ignored" then
		return "ZI"
	end
	if special == "random" then
		return "ZR:" .. tostring(randomType or 0)
	end

	local info = ns.petInfo:Get(petID)
	if not info or not info.valid or not info.speciesID then
		if type(petID) == "number" then
			return format("S:%d|A:0,0,0|B:0", petID)
		end
		return "ZU"
	end

	a1 = a1 or 0
	a2 = a2 or 0
	a3 = a3 or 0
	-- Prefer storing concrete ability IDs when provided.
	if a1 == 0 and a2 == 0 and a3 == 0 and info.isOwned then
		-- Leave zeros; editor/loadout will fill when known.
	end

	return format(
		"S:%d|A:%d,%d,%d|B:%d",
		info.speciesID,
		a1 or 0,
		a2 or 0,
		a3 or 0,
		info.breedID or 0
	)
end

function ns.tags:Parse(tag)
	if type(tag) ~= "string" then
		return nil
	end
	if tag == "ZL" then
		return { special = "leveling", petID = 0 }
	end
	if tag == "ZI" then
		return { special = "ignored", petID = "ignored" }
	end
	local randomType = tag:match("^ZR:(%d+)$")
	if randomType then
		randomType = tonumber(randomType) or 0
		return { special = "random", petID = "random:" .. randomType, petType = randomType }
	end

	local speciesID, a1, a2, a3, breed = tag:match("^S:(%d+)|A:(%-?%d+),(%-?%d+),(%-?%d+)|B:(%d+)$")
	if not speciesID then
		return nil
	end
	return {
		speciesID = tonumber(speciesID),
		abilities = { tonumber(a1) or 0, tonumber(a2) or 0, tonumber(a3) or 0 },
		breedID = tonumber(breed) or 0,
	}
end

function ns.tags:GetAbilities(tag)
	local parsed = self:Parse(tag)
	if not parsed or not parsed.abilities then
		return 0, 0, 0
	end
	return parsed.abilities[1], parsed.abilities[2], parsed.abilities[3]
end

function ns.tags:GetSpecies(tag)
	local parsed = self:Parse(tag)
	return parsed and parsed.speciesID or nil
end

-- Best owned match for a durable tag, excluding petIDs already claimed.
function ns.tags:FindPetID(tag, exclude)
	local parsed = self:Parse(tag)
	if not parsed then
		return nil
	end
	if parsed.special then
		return parsed.petID
	end
	if not parsed.speciesID then
		return nil
	end

	exclude = exclude or {}
	local bestID, bestScore = nil, -1
	local owned = ns.roster:GetSpeciesPetIDs(parsed.speciesID)
	if owned then
		for i = 1, #owned do
			local petID = owned[i]
			if not exclude[petID] then
				local info = ns.petInfo:Get(petID)
				if info and info.valid then
					local score = (info.level or 0) * 10 + (info.quality or 0)
					if parsed.breedID and parsed.breedID > 0 and info.breedID == parsed.breedID then
						score = score + 100
					end
					if score > bestScore then
						bestScore = score
						bestID = petID
					end
				end
			end
		end
	end

	return bestID or parsed.speciesID
end
