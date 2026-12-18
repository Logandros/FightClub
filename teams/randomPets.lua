local _, ns = ...

-- Picks pets for Random team slots. Every owned battle pet that is alive gets a
-- weight; the highest weight wins and ties are broken at random. Weight order,
-- most important first:
--   matching family (Random <Family> slots)
--   level
--   quality
--   not already used in a saved team (unless rules are Lenient)
--   counters the enemy pet (strong attacks against it; aggressive counts every one)
--   tough against the enemy's family
--   full health
-- Strict rules also skip pets that are injured or in a saved team.

ns.randomPets = {}

local ELEKK_PLUSHIE = 1426 -- can battle on paper, but is a toy

local function petTypeOK(petType)
	return type(petType) == "number" and petType >= 1 and petType <= 10
end

function ns.randomPets:GetWeight(petID, opts)
	local info = ns.petInfo:Get(petID)
	if not info or not info.valid or not info.isOwned or info.canBattle == false then
		return nil
	end
	if info.speciesID == ELEKK_PLUSHIE then
		return nil
	end
	local health, maxHealth = info.health or 0, info.maxHealth or 0
	if health <= 0 then
		return nil
	end
	if C_PetJournal.PetIsSummonable then
		local ok, summonable = pcall(C_PetJournal.PetIsSummonable, petID)
		if ok and summonable == false then
			return nil
		end
	end

	local rules = opts.rules or ns.settings.randomPetRules or "normal"
	local inTeams = ns.savedTeams:CountTeamsForPet(petID) > 0
	local injured = health < maxHealth
	if rules == "strict" and (inTeams or injured) then
		return nil
	end

	local weight = injured and 1 or 2
	local enemyType = opts.enemyType
	if petTypeOK(enemyType) then
		if info.toughFamily == enemyType then
			weight = weight + 10
		end
		-- No credit for attacks if the enemy's family hits this pet hard.
		if ns.typeChart:GetStrongVsFamily(info.petType) ~= enemyType then
			local strong = 0
			for _, vsFamily in pairs(info.strongVs or {}) do
				if vsFamily == enemyType then
					strong = strong + 1
				end
			end
			if not ns.settings.randomAggressiveCounters then
				strong = math.min(strong, 1)
			end
			-- Halved so pets with every attack of one type don't always win.
			weight = weight + 100 * math.ceil(strong / 2)
		end
	end
	if rules == "lenient" or not inTeams then
		weight = weight + 1000
	end
	weight = weight + 10000 * math.min(9, info.quality or 0)
	weight = weight + 100000 * math.min(25, info.level or 0)
	if petTypeOK(opts.petType) and info.petType == opts.petType then
		weight = weight + 10000000
	end
	return weight
end

-- opts: petType (family for Random <Family>, 0/nil = any), enemyType, exclude, rules.
function ns.randomPets:Pick(opts)
	opts = opts or {}
	local exclude = opts.exclude or {}
	local best, picks = 0, {}
	for petID in ns.roster:AllPets() do
		if type(petID) == "string" and not exclude[petID] then
			local weight = self:GetWeight(petID, opts)
			if weight then
				if weight > best then
					best = weight
					wipe(picks)
					picks[1] = petID
				elseif weight == best then
					picks[#picks + 1] = petID
				end
			end
		end
	end
	if #picks == 0 then
		return nil
	end
	return picks[math.random(1, #picks)]
end

-- Random choice for each ability slot among the abilities the pet has learned.
function ns.randomPets:PickAbilities(petID)
	local info = ns.petInfo:Get(petID)
	if not info or not info.valid or not info.speciesID then
		return 0, 0, 0
	end
	local ok, ids, levels = pcall(C_PetJournal.GetPetAbilityList, info.speciesID)
	if not ok or type(ids) ~= "table" then
		return 0, 0, 0
	end
	local level = info.level or 1
	local chosen = {}
	for slot = 1, 3 do
		local options = {}
		for _, index in ipairs({ slot, slot + 3 }) do
			local abilityID = ids[index]
			if abilityID and (levels[index] or 1) <= level then
				options[#options + 1] = abilityID
			end
		end
		chosen[slot] = #options > 0 and options[math.random(1, #options)] or 0
	end
	return chosen[1], chosen[2], chosen[3]
end

-- Enemy pet families for a trainer's three slots (from notable trainer data).
-- A trainer with one or two pets repeats the last one for the empty slots.
function ns.randomPets:GetEnemyTypes(npcID)
	local types = {}
	if not npcID or not ns.notableData then
		return types
	end
	local pets = ns.notableData:GetPets(npcID) or {}
	for i = 1, math.min(3, #pets) do
		local display = ns.notableData:GetEnemyDisplay(pets[i])
		types[i] = display and display.petType or nil
	end
	if #pets == 1 then
		types[2], types[3] = types[1], types[1]
	elseif #pets == 2 then
		types[3] = types[2]
	end
	return types
end

-- Enemy families for a team: its targeted trainer when that is one of its
-- linked targets, otherwise its first linked target.
function ns.randomPets:GetEnemyTypesForTeam(team)
	local targets = team and team.targets
	if type(targets) ~= "table" or #targets == 0 then
		return {}
	end
	local npcID = targets[1]
	local targeted = UnitExists("target") and ns.targetInfo and ns.targetInfo.GetUnitNpcID
		and ns.targetInfo:GetUnitNpcID("target")
	if targeted then
		for i = 1, #targets do
			if targets[i] == targeted then
				npcID = targeted
				break
			end
		end
	end
	return self:GetEnemyTypes(npcID)
end
