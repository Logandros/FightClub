local _, ns = ...

ns.loadTeam = {}

local LOAD_TIMEOUT = 20
local LOAD_WAIT = 0.25

local loadingTeamID
local loadingTable -- set while loading an unsaved team (import preview)
local loadPlan = {}
local timeout = 0
local loading = false

local function clearPlan()
	wipe(loadPlan)
end

-- Companion handling. Changing the battle slots can summon the first slot's pet.
-- companionOnLoad: "game" leaves it, "keep" brings back the companion you had
-- out before the load (or none), "dismiss" puts away whatever is out.
local COMPANION_SETTLE = 0.6
local companionBefore
local companionRemembered = false

local function summonedGUID()
	local ok, guid = pcall(C_PetJournal.GetSummonedPetGUID)
	if not ok or (issecretvalue and issecretvalue(guid)) or type(guid) ~= "string" then
		return nil
	end
	return guid
end

function ns.loadTeam:RememberCompanion()
	if companionRemembered then
		return
	end
	companionRemembered = true
	companionBefore = summonedGUID()
end

function ns.loadTeam:RestoreCompanion()
	if not companionRemembered then
		return
	end
	local before = companionBefore
	companionRemembered = false
	companionBefore = nil
	local mode = ns.settings.companionOnLoad
	if mode ~= "keep" and mode ~= "dismiss" then
		return
	end
	C_Timer.After(COMPANION_SETTLE, function()
		if InCombatLockdown() or C_PetBattles.IsInBattle() or UnitIsDeadOrGhost("player") then
			return
		end
		local current = summonedGUID()
		-- Summoning the pet that is already out puts it away.
		if mode == "dismiss" then
			if current then
				C_PetJournal.SummonPetByGUID(current)
			end
		elseif current ~= before then
			if before and C_PetJournal.GetPetInfoByPetID(before) then
				C_PetJournal.SummonPetByGUID(before)
			elseif current then
				C_PetJournal.SummonPetByGUID(current)
			end
		end
	end)
end

local function updatePlan()
	local needsWork = false
	for i = #loadPlan, 1, -1 do
		local plan = loadPlan[i]
		local slot = plan[1]
		if type(slot) ~= "number" then
			table.remove(loadPlan, i)
		else
			local ok, loadedPetID, loadedA1, loadedA2, loadedA3, locked = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
			if not ok or locked then
				table.remove(loadPlan, i)
			else
				local petID, a1, a2, a3 = plan[2], plan[3], plan[4], plan[5]
				if petID and loadedPetID == petID then
					plan[2] = nil
				end
				if not a1 or a1 == 0 or loadedA1 == a1 then
					plan[3] = nil
				end
				if not a2 or a2 == 0 or loadedA2 == a2 then
					plan[4] = nil
				end
				if not a3 or a3 == 0 or loadedA3 == a3 then
					plan[5] = nil
				end
				if not plan[2] and not plan[3] and not plan[4] and not plan[5] then
					table.remove(loadPlan, i)
				else
					needsWork = true
				end
			end
		end
	end
	return needsWork
end

-- C_PetJournal.SetPetLoadOutInfo updates the real loadout, but Blizzard's Pet
-- Journal panels often stay stale until OnShow. Rematch hits the same gap and
-- forces PetJournal_UpdatePetLoadOut after it finishes loading.
local function refreshBlizzardLoadoutUI()
	if not PetJournal then
		return
	end
	if PetJournal_UpdatePetLoadOut then
		pcall(PetJournal_UpdatePetLoadOut)
	end
	if PetJournal_UpdateAll then
		pcall(PetJournal_UpdateAll)
	end
end

local function finishLoad()
	loading = false
	local teamID = loadingTeamID
	local unsaved = loadingTable
	loadingTeamID = nil
	loadingTable = nil
	if #loadPlan > 0 then
		for i = 1, #loadPlan do
			local plan = loadPlan[i]
			ns.trace:Add("  Slot %d did not finish: pet %s, abilities %s/%s/%s still pending (gave up after %d tries)",
				plan[1], plan[2] and ns.trace:Pet(plan[2]) or "ok", tostring(plan[3] or "ok"), tostring(plan[4] or "ok"),
				tostring(plan[5] or "ok"), timeout)
		end
	end
	ns.trace:Add("Load finished: %s", unsaved and ("unsaved team " .. tostring(unsaved.name)) or ns.trace:Team(teamID))
	clearPlan()

	ns.loadTeam.changedTeamID = nil
	if unsaved then
		-- Not a saved team, so nothing is marked as loaded.
		ns.settings.currentTeamID = nil
		for slot = 1, 3 do
			ns.loadouts:SetSlotPetID(slot, unsaved.pets and unsaved.pets[slot])
		end
		teamID = nil
	else
		local team = teamID and ns.savedTeams[teamID]
		if team then
			ns.settings.currentTeamID = teamID
			team.lastLoaded = time()
			ns.savedTeams:SyncSidelineField(teamID, "lastLoaded")
			for slot = 1, 3 do
				ns.loadouts:SetSlotPetID(slot, team.pets[slot])
			end
		end
	end
	refreshBlizzardLoadoutUI()
	ns.loadTeam:RestoreCompanion()
	ns.events:Fire("FIGHTCLUB_TEAM_LOADED", teamID)
end

local function runLoad()
	if not loading then
		return
	end

	if timeout < LOAD_TIMEOUT and updatePlan() then
		timeout = timeout + 1
		for i = 1, #loadPlan do
			local plan = loadPlan[i]
			if plan[2] then
				ns.loadouts:SlotPet(plan[1], plan[2])
			end
			if plan[3] then
				pcall(C_PetJournal.SetAbility, plan[1], 1, plan[3])
			end
			if plan[4] then
				pcall(C_PetJournal.SetAbility, plan[1], 2, plan[4])
			end
			if plan[5] then
				pcall(C_PetJournal.SetAbility, plan[1], 3, plan[5])
			end
		end
		if updatePlan() then
			C_Timer.After(LOAD_WAIT, runLoad)
			return
		end
	end

	finishLoad()
end

-- teamTable: an unsaved team ({ name, pets, tags, abilities }) to load instead.
local function startLoad(teamID, teamTable)
	local team = teamTable or ns.savedTeams[teamID]
	if not team then
		ns.trace:Add("Load refused: team %s no longer exists", tostring(teamID))
		return false
	end
	team.pets = team.pets or {}
	if teamTable then
		ns.trace:Add("Loading unsaved team %s", tostring(team.name))
	else
		ns.trace:Add("Loading %s", ns.trace:Team(teamID))
	end

	loading = true
	loadingTeamID = not teamTable and teamID or nil
	loadingTable = teamTable
	timeout = 0
	clearPlan()
	ns.loadTeam:RememberCompanion()

	local exclude = {}
	-- The team's own saved pets, so a healthier-copy swap never takes another slot's pet.
	local teamPets = {}
	for slot = 1, 3 do
		local petID = team.pets[slot]
		if type(petID) == "string" and petID:find("^BattlePet%-") then
			teamPets[petID] = true
		end
	end
	local enemyTypes = ns.randomPets and ns.randomPets:GetEnemyTypesForTeam(team) or {}
	for slot = 1, 3 do
		local petID = team.pets[slot]
		local tag = team.tags and team.tags[slot]
		local abilities = team.abilities and team.abilities[slot]
		local resolved, special = ns.loadouts:ResolvePetID(petID, tag, exclude, enemyTypes[slot])
		local firstResolved = resolved
		if not special and resolved == petID and ns.settings.loadHealthiest then
			local skip = {}
			for id in pairs(exclude) do
				skip[id] = true
			end
			for id in pairs(teamPets) do
				if id ~= petID then
					skip[id] = true
				end
			end
			resolved = ns.loadouts:FindHealthiestPetID(petID, skip)
			if resolved ~= firstResolved then
				ns.trace:Add("  Slot %d: healthier copy %s instead of %s", slot, ns.trace:Pet(resolved), ns.trace:Pet(firstResolved))
			end
		end

		-- A pet you don't own: fill in with the closest pet you do own.
		local substitute
		if not special and not resolved and ns.settings.substituteMissing ~= false and ns.substitutes then
			local parsed = tag and ns.tags:Parse(tag)
			local speciesID = (parsed and parsed.speciesID) or (type(petID) == "number" and petID > 0 and petID) or nil
			if speciesID then
				local skip = {}
				for id in pairs(exclude) do
					skip[id] = true
				end
				for id in pairs(teamPets) do
					skip[id] = true
				end
				substitute = ns.substitutes:Best(speciesID, abilities, skip, parsed and parsed.breedID)
				if substitute then
					resolved = substitute.petID
					local name = C_PetJournal.GetPetInfoBySpeciesID(speciesID)
					print(format("%s Using %s in place of %s, which you don't have.", ns.constants.CHAT_PREFIX,
						ns.substitutes:Describe(substitute), type(name) == "string" and name or "a missing pet"))
				end
			end
		end

		if special == "ignored" then
			ns.trace:Add("  Slot %d: ignored slot, left as is", slot)
		elseif not resolved or type(resolved) ~= "string" then
			ns.trace:Add("  Slot %d: no pet to load for %s%s", slot, ns.trace:Pet(petID),
				special and (" (" .. special .. ": none eligible)") or " (not owned, no substitute)")
		elseif resolved and type(resolved) == "string" then
			exclude[resolved] = true
			local a1 = abilities and abilities[1] or 0
			local a2 = abilities and abilities[2] or 0
			local a3 = abilities and abilities[3] or 0
			if substitute then
				a1, a2, a3 = substitute.abilities[1], substitute.abilities[2], substitute.abilities[3]
			end
			-- A substitute can't take the missing pet's abilities.
			if (a1 == 0 and a2 == 0 and a3 == 0) and tag and not substitute then
				a1, a2, a3 = ns.tags:GetAbilities(tag)
			end
			if special == "random" and ns.settings.randomAbilities then
				a1, a2, a3 = ns.randomPets:PickAbilities(resolved)
			end
			loadPlan[#loadPlan + 1] = { slot, resolved, a1, a2, a3 }
			ns.trace:Add("  Slot %d: %s%s, abilities %s/%s/%s", slot, ns.trace:Pet(resolved),
				substitute and " (substitute)" or (special and (" (" .. special .. ")") or ""),
				tostring(a1), tostring(a2), tostring(a3))
		end
	end

	runLoad()
	return true
end

function ns.loadTeam:IsLoading()
	return loading
end

function ns.loadTeam:GetLoadingTeamID()
	return loadingTeamID
end

function ns.loadTeam:LoadTeamID(teamID)
	if not teamID or not ns.savedTeams[teamID] then
		return false
	end
	if loading then
		loading = false
		loadingTeamID = nil
		loadingTable = nil
		clearPlan()
	end
	return startLoad(teamID)
end

-- Load a team that isn't saved (for example from the import preview).
function ns.loadTeam:LoadTeamTable(team)
	if type(team) ~= "table" or type(team.pets) ~= "table" then
		return false
	end
	if loading then
		loading = false
		loadingTeamID = nil
		loadingTable = nil
		clearPlan()
	end
	return startLoad(nil, team)
end

function ns.loadTeam:UnloadTeam()
	loading = false
	loadingTeamID = nil
	loadingTable = nil
	clearPlan()
	companionRemembered = false
	companionBefore = nil
	ns.settings.currentTeamID = nil
	ns.loadouts:ClearSpecialSlots()
	ns.events:Fire("FIGHTCLUB_TEAM_LOADED", nil)
end

function ns.loadTeam:GetCurrentTeamID()
	return ns.settings.currentTeamID
end

-- True when the Blizzard journal loadout still matches this Fight Club team.
-- Ignored slots skipped; concrete pets must match petID; leveling needs any pet;
-- random:N requires a pet of that family (0 = any family).
function ns.loadTeam:TeamMatchesJournal(teamID)
	local team = teamID and ns.savedTeams[teamID]
	if not team then
		return false
	end

	for slot = 1, 3 do
		local petID = team.pets and team.pets[slot]
		local special, randomType = ns.tags:IsSpecial(petID)
		local ok, loadedPetID = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
		if not ok then
			return false
		end

		if special == "ignored" then
			-- leave journal alone
		elseif special == "leveling" then
			if type(loadedPetID) ~= "string" then
				return false
			end
		elseif special == "random" then
			if type(loadedPetID) ~= "string" then
				return false
			end
			-- random:0 = any family; otherwise journal pet must match the type.
			if randomType and randomType > 0 then
				local info = ns.petInfo:Get(loadedPetID)
				if not info or not info.valid or info.petType ~= randomType then
					return false
				end
			end
		elseif type(petID) == "string" and petID:find("^BattlePet%-") then
			if loadedPetID ~= petID and not ns.loadouts:IsHealthiestStandIn(petID, loadedPetID) then
				return false
			end
		elseif petID == nil then
			-- empty team slot
		end
	end
	return true
end

function ns.loadTeam:ValidateLoadedTeam()
	if loading then
		return
	end
	local teamID = ns.settings.currentTeamID
	if not teamID then
		return
	end
	if not ns.savedTeams[teamID] or not self:TeamMatchesJournal(teamID) then
		ns.trace:Add("Loaded team %s no longer matches your battle slots; marked as not loaded", ns.trace:Team(teamID))
		self:UnloadTeam()
		-- Pets were swapped by hand: remember the team so it can be updated.
		if ns.savedTeams[teamID] then
			self.changedTeamID = teamID
		end
	end
end

-- Update Team -----------------------------------------------------------------
-- After loading a team, swapping a pet or changing an ability makes the battle
-- slots differ from the saved team. These let the player save the slots over it.

local function abilitiesDiffer(saved, a1, a2, a3)
	local loaded = { a1, a2, a3 }
	for i = 1, 3 do
		local want = saved and tonumber(saved[i]) or 0
		if want > 0 and loaded[i] ~= want then
			return true
		end
	end
	return false
end

-- The team the slots came from (loaded, or unloaded by a manual swap), when the
-- slots no longer match it. Returns nil when there is nothing to update.
function ns.loadTeam:GetChangedTeamID()
	if loading then
		return nil
	end
	local teamID = ns.settings.currentTeamID or self.changedTeamID
	local team = teamID and ns.savedTeams[teamID]
	if not team then
		self.changedTeamID = nil
		return nil
	end
	for slot = 1, 3 do
		local petID = team.pets and team.pets[slot]
		local ok, loadedPetID, a1, a2, a3 = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
		if not ok then
			return nil
		end
		if not ns.tags:IsSpecial(petID) then
			if type(petID) == "string" and petID:find("^BattlePet%-") then
				local standIn = ns.loadouts:IsHealthiestStandIn(petID, loadedPetID)
				if loadedPetID ~= petID and not standIn then
					return teamID
				end
				if not standIn and abilitiesDiffer(team.abilities and team.abilities[slot], a1, a2, a3) then
					return teamID
				end
			elseif petID == nil and type(loadedPetID) == "string" then
				return teamID
			end
		end
	end
	return nil
end

-- Saves the battle slots over the team. Leveling, random and ignored slots stay.
function ns.loadTeam:UpdateTeamFromLoadout(teamID)
	local team = teamID and ns.savedTeams[teamID]
	if not team or InCombatLockdown() or C_PetBattles.IsInBattle() then
		return false
	end
	for slot = 1, 3 do
		if not ns.tags:IsSpecial(team.pets and team.pets[slot]) then
			local ok, petID, a1, a2, a3 = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
			if ok and type(petID) == "string" then
				ns.savedTeams:SetSlotPet(team, slot, petID, a1 or 0, a2 or 0, a3 or 0)
			end
		end
	end
	self.changedTeamID = nil
	team.lastChanged = time()
	ns.savedTeams:SyncSidelineField(teamID, "lastChanged")
	ns.savedTeams:SyncSidelineField(teamID, "pets")
	ns.savedTeams:SyncSidelineField(teamID, "abilities")
	ns.savedTeams:SyncSidelineField(teamID, "tags")
	ns.settings.currentTeamID = teamID
	for slot = 1, 3 do
		ns.loadouts:SetSlotPetID(slot, team.pets[slot])
	end
	ns.savedTeams:TeamsChanged()
	ns.events:Fire("FIGHTCLUB_TEAM_LOADED", teamID)
	return true
end

local validatePending = false
local function scheduleValidate()
	if validatePending then
		return
	end
	validatePending = true
	C_Timer.After(0, function()
		validatePending = false
		ns.loadTeam:ValidateLoadedTeam()
	end)
end

ns.events:Register(ns.loadTeam, "PLAYER_LOGIN", function()
	-- Manual journal swaps (or other addons) go through these APIs.
	hooksecurefunc(C_PetJournal, "SetPetLoadOutInfo", scheduleValidate)
	hooksecurefunc(C_PetJournal, "SetAbility", scheduleValidate)
end)

ns.events:Register(ns.loadTeam, "FIGHTCLUB_READY", function(self)
	self:ValidateLoadedTeam()
end)

-- Any other load (a team, a suggestion, random pets) replaces the changed team.
-- ValidateLoadedTeam sets it again right after its own unload.
ns.events:Register(ns.loadTeam, "FIGHTCLUB_TEAM_LOADED", function(self)
	self.changedTeamID = nil
end)

--[[ Load healthiest: re-check after battles and heals ]]

local HEALTH_SETTLE_WAIT = 1.25 -- seconds for journal health to update after a battle or heal
local POST_BATTLE_WINDOW = 3 -- seconds after a battle to watch for health changes
local BANDAGE_SPELL_ID = 133994

local function canSwapPets()
	if InCombatLockdown() then
		return false
	end
	if C_PetBattles.IsInBattle() then
		return false
	end
	if C_PetJournal.IsJournalUnlocked and not C_PetJournal.IsJournalUnlocked() then
		return false
	end
	return true
end

-- For the loaded team, swap any injured saved pet for a healthier copy, keeping
-- the loaded abilities. Leveling, random and ignored slots are left alone.
function ns.loadTeam:AssertHealthiestPets()
	if loading or not ns.settings.loadHealthiest or not ns.settings.loadHealthiestAfterBattle then
		return
	end
	local team = ns.settings.currentTeamID and ns.savedTeams[ns.settings.currentTeamID]
	if not team or not canSwapPets() then
		return
	end
	-- Never take a pet that is loaded, or another slot's saved pet.
	local loaded = {}
	for slot = 1, 3 do
		local ok, loadedPetID = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
		if ok and type(loadedPetID) == "string" then
			loaded[loadedPetID] = true
		end
	end
	for slot = 1, 3 do
		local teamPetID = team.pets and team.pets[slot]
		if not ns.tags:IsSpecial(teamPetID) and type(teamPetID) == "string" then
			local ok, loadedPetID, a1, a2, a3 = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
			if ok and type(loadedPetID) == "string" then
				local skip = {}
				for id in pairs(loaded) do
					skip[id] = true
				end
				for other = 1, 3 do
					local otherPetID = team.pets[other]
					if other ~= slot and type(otherPetID) == "string" then
						skip[otherPetID] = true
					end
				end
				local better = ns.loadouts:FindHealthiestPetID(loadedPetID, skip)
				if better and better ~= loadedPetID then
					ns.loadouts:SlotPet(slot, better)
					for index, abilityID in ipairs({ a1, a2, a3 }) do
						if abilityID and abilityID > 0 then
							pcall(C_PetJournal.SetAbility, slot, index, abilityID)
						end
					end
					loaded[better] = true
				end
			end
		end
	end
end

local healthWatch = {}

local function scheduleHealthCheck()
	C_Timer.After(HEALTH_SETTLE_WAIT, function()
		ns.loadTeam:AssertHealthiestPets()
	end)
end

ns.events:Register(healthWatch, "PET_BATTLE_CLOSE", function()
	if not (ns.settings.loadHealthiest and ns.settings.loadHealthiestAfterBattle) then
		return
	end
	-- Health lands in the journal a moment after the battle closes.
	ns.events:Register(healthWatch, "PET_JOURNAL_LIST_UPDATE", function()
		ns.events:Unregister(healthWatch, "PET_JOURNAL_LIST_UPDATE")
		scheduleHealthCheck()
	end)
	C_Timer.After(POST_BATTLE_WINDOW, function()
		ns.events:Unregister(healthWatch, "PET_JOURNAL_LIST_UPDATE")
	end)
end)

ns.events:Register(healthWatch, "UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
	if unit ~= "player" then
		return
	end
	if spellID == (ns.constants and ns.constants.REVIVE_SPELL_ID) or spellID == BANDAGE_SPELL_ID then
		if ns.settings.loadHealthiest and ns.settings.loadHealthiestAfterBattle then
			scheduleHealthCheck()
		end
	end
end)
