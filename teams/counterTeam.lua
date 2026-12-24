--[[
	Suggested counter team for a trainer, built from the player's own pets.

	For each enemy pet in turn (from targets/notableData.lua) every owned,
	living battle pet is scored against it, and the best one not already
	picked takes that slot. Abilities are chosen per slot: an attack strong
	against the enemy's family first, then one that isn't weak against it.

	Score, most important first:
	  offense  - ability slots that can hit the enemy's family for extra damage
	  defense  - enemy attacks that are strong or weak against this pet's family
	             (the enemy's known abilities at its level, both choices per slot)
	  level    - level 25 wanted; under the enemy's level is heavily penalised
	  quality, health, then power + speed as a tiebreak

	This is a heuristic with no battle simulation: it doesn't know the
	trainer's exact ability picks, passives, weather or immunities. Tooltips
	say why each pet was chosen so the player can judge.
]]

local _, ns = ...

ns.counterTeam = {}
local module = ns.counterTeam

local ELEKK_PLUSHIE = 1426 -- can battle on paper, but is a toy

local abilityIDs, abilityLevels = {}, {}
-- Filled during one Build; species ability lists don't change mid-build.
local choiceCache = {}

-- Ability IDs a species can use at a level, as { [slot] = { first, second } }.
local function abilityChoices(speciesID, level)
	local key = speciesID .. ":" .. (level or 25)
	if choiceCache[key] ~= nil then
		return choiceCache[key] or nil
	end
	wipe(abilityIDs)
	wipe(abilityLevels)
	local ok = pcall(C_PetJournal.GetPetAbilityList, speciesID, abilityIDs, abilityLevels)
	if not ok then
		choiceCache[key] = false
		return nil
	end
	local choices = {}
	for slot = 1, 3 do
		choices[slot] = {}
		for _, index in ipairs({ slot, slot + 3 }) do
			local abilityID = abilityIDs[index]
			if abilityID and (abilityLevels[index] or 1) <= (level or 25) then
				choices[slot][#choices[slot] + 1] = abilityID
			end
		end
	end
	choiceCache[key] = choices
	return choices
end

local function familyName(family)
	return (_G.PET_TYPE_SUFFIX and _G.PET_TYPE_SUFFIX[family]) or ("family " .. tostring(family))
end

-- Enemy pets for a trainer: speciesID, family, level and its ability choices.
function module:GetEnemies(npcID)
	local enemies = {}
	if not (npcID and ns.notableData) then
		return enemies
	end
	for _, link in ipairs(ns.notableData:GetPets(npcID) or {}) do
		local parsed = ns.notableData:ParseEnemyPet(link)
		if parsed and parsed.speciesID then
			local ok, name, icon, family = pcall(C_PetJournal.GetPetInfoBySpeciesID, parsed.speciesID)
			if ok and family then
				enemies[#enemies + 1] = {
					speciesID = parsed.speciesID,
					name = name,
					icon = icon,
					family = family,
					level = parsed.level or 25,
					choices = abilityChoices(parsed.speciesID, parsed.level or 25) or {},
				}
			end
		end
		if #enemies == 3 then
			break
		end
	end
	return enemies
end

-- How the enemy's attacks land on a family: share of enemy ability slots
-- strong against it and weak against it (a slot counts half when only one of
-- its two choices matches, since the trainer's pick is unknown).
local function enemyThreat(enemy, family)
	local strong, weak = 0, 0
	local takesLessFrom = ns.typeChart:GetToughVsFamily(family)
	for slot = 1, 3 do
		local options = enemy.choices[slot] or {}
		if #options > 0 then
			local s, w = 0, 0
			for _, abilityID in ipairs(options) do
				local abilityType = ns.petInfo:GetAbilityType(abilityID)
				if abilityType then
					if ns.typeChart:GetAbilityStrongVs(abilityType) == family then
						s = s + 1
					elseif abilityType == takesLessFrom then
						w = w + 1
					end
				end
			end
			strong = strong + s / #options
			weak = weak + w / #options
		end
	end
	return strong, weak
end

-- Best ability per slot against a family: strong first, then neutral, then weak.
local function pickAbilities(choices, enemyFamily)
	local picked, strongSlots = {}, 0
	for slot = 1, 3 do
		local best, bestRank = 0, -1
		for _, abilityID in ipairs(choices[slot] or {}) do
			local vs = ns.typeChart:GetAbilityVsFamily(ns.petInfo:GetAbilityType(abilityID), enemyFamily)
			local rank = vs == "strong" and 2 or (vs == "weak" and 0 or 1)
			if rank > bestRank then
				best, bestRank = abilityID, rank
			end
		end
		picked[slot] = best
		if bestRank == 2 then
			strongSlots = strongSlots + 1
		end
	end
	return picked, strongSlots
end

local function scorePet(info, enemy)
	if not info or not info.valid or not info.isOwned or info.canBattle == false then
		return nil
	end
	if info.speciesID == ELEKK_PLUSHIE then
		return nil
	end
	local health, maxHealth = info.health or 0, info.maxHealth or 0
	if health <= 0 or maxHealth <= 0 then
		return nil
	end

	local choices = abilityChoices(info.speciesID, info.level or 1)
	if not choices then
		return nil
	end
	local abilities, strongSlots = pickAbilities(choices, enemy.family)
	local threat, resisted = enemyThreat(enemy, info.petType)

	local level = info.level or 0
	local score = strongSlots * 100
		- threat * 60
		+ resisted * 30
		+ level * 4
		- math.max(0, (enemy.level or 25) - level) * 20
		+ (info.quality or 0) * 5
		- (1 - health / maxHealth) * 40
		+ ((info.power or 0) + (info.speed or 0)) / 100

	return score, abilities, strongSlots, threat, resisted
end

local function reasonsFor(pick, enemy)
	local reasons = {}
	local enemyFamily = familyName(enemy.family)
	if pick.strongSlots > 0 then
		reasons[#reasons + 1] = format("|cff40d040%d %s strong against %s|r", pick.strongSlots,
			pick.strongSlots == 1 and "attack" or "attacks", enemyFamily)
	else
		reasons[#reasons + 1] = format("|cffe8d040No attacks strong against %s|r", enemyFamily)
	end
	if pick.resisted >= 1 then
		reasons[#reasons + 1] = format("|cff40d040Takes less damage from %s's attacks|r", enemy.name or "this pet")
	end
	if pick.threat >= 1 then
		reasons[#reasons + 1] = format("|cffe05050Weak to some of %s's attacks|r", enemy.name or "this pet")
	end
	local info = pick.info
	if (info.level or 0) < (enemy.level or 25) then
		reasons[#reasons + 1] = format("|cffe05050Level %d vs level %d|r", info.level or 0, enemy.level or 25)
	end
	if (info.health or 0) < (info.maxHealth or 0) then
		reasons[#reasons + 1] = "|cffe8d040Injured|r"
	end
	return reasons
end

-- Suggested team for a trainer, or nil when it has no known pets or the
-- player has no usable pets. Returns { npcID, slots = { pick, ... } } where
-- pick = { petID, info, abilities = {a1,a2,a3}, enemy, reasons, ... }.
function module:Build(npcID)
	wipe(choiceCache)
	local enemies = self:GetEnemies(npcID)
	if #enemies == 0 then
		return nil
	end
	local used, usedSpecies = {}, {}
	local result = { npcID = npcID, slots = {} }
	for i, enemy in ipairs(enemies) do
		local best
		for petID in ns.roster:AllPets() do
			if type(petID) == "string" and not used[petID] then
				local info = ns.petInfo:Get(petID)
				local score, abilities, strongSlots, threat, resisted = scorePet(info, enemy)
				if score then
					-- A second copy of a species already picked is a weaker choice.
					if usedSpecies[info.speciesID] then
						score = score - 25
					end
					if not best or score > best.score then
						best = {
							petID = petID,
							info = info,
							score = score,
							abilities = abilities,
							strongSlots = strongSlots,
							threat = threat,
							resisted = resisted,
						}
					end
				end
			end
		end
		if best then
			used[best.petID] = true
			usedSpecies[best.info.speciesID] = true
			best.enemy = enemy
			best.reasons = reasonsFor(best, enemy)
			result.slots[i] = best
		end
	end
	if not next(result.slots) then
		return nil
	end
	return result
end

function module:AddPickTooltip(tooltip, pick)
	tooltip:AddLine(pick.info.name or "Pet", 1, 1, 1)
	tooltip:AddLine(format("vs %s (%s)", pick.enemy.name or "?", familyName(pick.enemy.family)), 1, 0.82, 0)
	for _, line in ipairs(pick.reasons or {}) do
		tooltip:AddLine(line, 1, 1, 1, true)
	end
end

--[[ Loading ]]

local LOAD_TRIES = 20
local LOAD_WAIT = 0.1

local function slotMatches(slot, pick)
	local ok, petID, a1, a2, a3 = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
	if not ok or petID ~= pick.petID then
		return false
	end
	local want = pick.abilities
	return (want[1] == 0 or a1 == want[1]) and (want[2] == 0 or a2 == want[2]) and (want[3] == 0 or a3 == want[3])
end

-- Slots the suggested pets and abilities, retrying while the journal catches
-- up. onDone(success) runs once the slots match or the tries run out.
function module:Load(suggestion, onDone)
	if not suggestion then
		return
	end
	if InCombatLockdown() or C_PetBattles.IsInBattle() then
		print(ns.constants.CHAT_PREFIX .. " Can't change pets right now.")
		return
	end
	ns.loadTeam:RememberCompanion()
	-- Not a saved team.
	ns.settings.currentTeamID = nil
	for slot = 1, 3 do
		ns.loadouts:SetSlotPetID(slot, nil)
	end

	local tries = 0
	local function step()
		tries = tries + 1
		local done = true
		for slot = 1, 3 do
			local pick = suggestion.slots[slot]
			if pick and not slotMatches(slot, pick) then
				done = false
				ns.loadouts:SlotPet(slot, pick.petID)
				for a = 1, 3 do
					local abilityID = pick.abilities[a]
					if abilityID and abilityID > 0 then
						pcall(C_PetJournal.SetAbility, slot, a, abilityID)
					end
				end
			end
		end
		if done or tries >= LOAD_TRIES then
			if PetJournal_UpdatePetLoadOut then
				pcall(PetJournal_UpdatePetLoadOut)
			end
			ns.loadTeam:RestoreCompanion()
			ns.events:Fire("FIGHTCLUB_TEAM_LOADED", nil)
			if onDone then
				onDone(done)
			end
			return
		end
		C_Timer.After(LOAD_WAIT, step)
	end
	step()
end
