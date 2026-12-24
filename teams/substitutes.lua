local _, ns = ...

-- Substitutes for pets you don't own. Scores each owned pet against the missing
-- species: same family, the same abilities or abilities that do the same job
-- (weather, stun, heal, shield, dodge, damage over time), similar stats, and a
-- ready, high-level pet.
ns.substitutes = {}
local module = ns.substitutes

local ROLES = {
	{ key = "weather", label = "changes the weather", words = { "weather" } },
	{ key = "stun", label = "stuns", words = { "stun" } },
	{ key = "heal", label = "heals", words = { "heal" } },
	{ key = "shield", label = "shields", words = { "shield", "absorb", "block" } },
	{ key = "dodge", label = "dodges", words = { "dodge", "invulnerable", "underground", "untargetable" } },
	{ key = "dot", label = "damages over time", words = { "each round", "every round", "bleed", "poison", "burn" } },
	{ key = "first", label = "goes first", words = { "always goes first" } },
	{ key = "swap", label = "swaps pets", words = { "swap", "switch" } },
}

local abilityCache = {}

-- Family and effect roles of an ability, from its description.
local function abilityFacts(abilityID)
	abilityID = tonumber(abilityID)
	if not abilityID or abilityID <= 0 then
		return nil
	end
	local facts = abilityCache[abilityID]
	if facts then
		return facts
	end
	local ok, _, name, _, _, description, _, petType = pcall(C_PetBattles.GetAbilityInfoByID, abilityID)
	facts = { id = abilityID, roles = {} }
	if ok then
		facts.name = type(name) == "string" and name or nil
		facts.petType = type(petType) == "number" and petType or nil
		local text = type(description) == "string" and description:lower() or ""
		for _, role in ipairs(ROLES) do
			for _, word in ipairs(role.words) do
				if text:find(word, 1, true) then
					facts.roles[role.key] = true
					break
				end
			end
		end
	end
	abilityCache[abilityID] = facts
	return facts
end

local function roleLabel(key)
	for _, role in ipairs(ROLES) do
		if role.key == key then
			return role.label
		end
	end
	return key
end

local function speciesAbilities(speciesID)
	local ids, levels = {}, {}
	if speciesID then
		pcall(C_PetJournal.GetPetAbilityList, speciesID, ids, levels)
	end
	return ids, levels
end

-- How well one ability stands in for another, and why.
local function matchAbility(have, want)
	if not have or not want then
		return 0
	end
	if have.id == want.id then
		return 40, "has " .. (want.name or "the same ability")
	end
	local score, shared = 0, nil
	for key in pairs(want.roles) do
		if have.roles[key] then
			score = score + 15
			shared = shared or key
		end
	end
	if have.petType and have.petType == want.petType then
		score = score + 8
	end
	return score, shared and ("also " .. roleLabel(shared)) or nil
end

local function targetStats(speciesID, breedID)
	if not breedID or breedID < 3 then
		local possible = ns.breed:GetPossible(speciesID)
		breedID = possible and possible[1]
	end
	if not breedID then
		return nil
	end
	local health, power, speed = ns.breed:GetStats(speciesID, breedID, 4, 25)
	if not health then
		return nil
	end
	return { health, power, speed }
end

local function statPenalty(info, target)
	if not target then
		return 0
	end
	local mine = { info.maxHealth or 0, info.power or 0, info.speed or 0 }
	local penalty = 0
	for i = 1, 3 do
		if target[i] > 0 then
			penalty = penalty + math.min(1, math.abs(mine[i] - target[i]) / target[i]) * 25
		end
	end
	return penalty
end

local function copyRank(info)
	local health = (info.maxHealth or 0) > 0 and (info.health or 0) / info.maxHealth or 1
	return (info.level or 0) * 10 + (info.quality or 0) * 2 + health
end

-- Ranked substitutes for a species. abilities is the team's { a1, a2, a3 } for
-- that slot (zeros allowed). opts: exclude = { [petID] = true }, limit, breedID.
-- Each result: { petID, score, abilities = { a1, a2, a3 }, reasons = { ... } }.
function module:Find(speciesID, abilities, opts)
	opts = opts or {}
	local exclude = opts.exclude or {}
	local limit = opts.limit or 3
	if not speciesID then
		return {}
	end
	local _, _, wantFamily = C_PetJournal.GetPetInfoBySpeciesID(speciesID)
	local wantIDs = speciesAbilities(speciesID)
	local wanted = {}
	for i = 1, 3 do
		local abilityID = abilities and tonumber(abilities[i]) or 0
		if abilityID <= 0 then
			abilityID = wantIDs[i] or 0
		end
		wanted[i] = abilityFacts(abilityID)
	end
	local stats = targetStats(speciesID, opts.breedID)

	-- Best copy of each owned species that can battle.
	local copies = {}
	for petKey in ns.roster:AllPets() do
		local info = ns.petInfo:Get(petKey)
		if info and info.valid and info.isOwned and info.canBattle and info.petID and not exclude[info.petID] then
			local best = copies[info.speciesID]
			if not best or copyRank(info) > copyRank(best) then
				copies[info.speciesID] = info
			end
		end
	end

	local results = {}
	for candidateSpecies, info in pairs(copies) do
		local ids, levels = speciesAbilities(candidateSpecies)
		local score, reasons, chosen = 0, {}, { 0, 0, 0 }
		if candidateSpecies == speciesID then
			score = score + 200
			reasons[#reasons + 1] = "same species"
		elseif info.petType == wantFamily then
			score = score + 30
			reasons[#reasons + 1] = "same family"
		end
		for slot = 1, 3 do
			local bestScore, bestReason, bestID = -1, nil, 0
			for _, index in ipairs({ slot, slot + 3 }) do
				local abilityID = ids[index]
				if abilityID and (levels[index] or 1) <= (info.level or 0) then
					local value, reason = matchAbility(abilityFacts(abilityID), wanted[slot])
					if value > bestScore then
						bestScore, bestReason, bestID = value, reason, abilityID
					end
				end
			end
			if bestScore > 0 then
				score = score + bestScore
			end
			chosen[slot] = bestID
			if bestReason then
				reasons[#reasons + 1] = bestReason
			end
		end
		score = score - statPenalty(info, stats)
		score = score + (info.level or 0) * 1.2 + (info.quality or 0) * 3
		if (info.maxHealth or 0) > 0 then
			if (info.health or 0) <= 0 then
				score = score - 60
			elseif info.health < info.maxHealth then
				score = score - 20
			end
		end
		results[#results + 1] = { petID = info.petID, score = score, abilities = chosen, reasons = reasons }
	end
	table.sort(results, function(a, b)
		return a.score > b.score
	end)
	for i = #results, limit + 1, -1 do
		results[i] = nil
	end
	return results
end

function module:Best(speciesID, abilities, exclude, breedID)
	return self:Find(speciesID, abilities, { exclude = exclude, limit = 1, breedID = breedID })[1]
end

-- "Name (25)" for chat and reports.
function module:Describe(result)
	local info = result and ns.petInfo:Get(result.petID)
	if not info or not info.valid then
		return "?"
	end
	return format("%s (%d)", info.name or "?", info.level or 0)
end
