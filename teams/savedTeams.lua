local _, ns = ...

ns.savedTeams = {}

local metaTeams = {
	empty = { teamID = "empty", name = "", pets = {}, tags = {}, abilities = {} },
	sideline = { teamID = "sideline", name = "", pets = {}, tags = {}, abilities = {} },
	original = { teamID = "original", name = "", pets = {}, tags = {}, abilities = {} },
}

local petsByTeamCount = {}
local teamIDsByName = {}
local numTeams = 0
local changePending = false
local bulkDepth = 0

local function validateTeam(team)
	return type(team) == "table"
		and type(team.teamID) == "string"
		and type(team.name) == "string"
		and type(team.pets) == "table"
		and type(team.tags) == "table"
end

local function ensureAbilityTable(slotAbilities)
	if type(slotAbilities) ~= "table" then
		return { 0, 0, 0 }
	end
	return {
		slotAbilities[1] or 0,
		slotAbilities[2] or 0,
		slotAbilities[3] or 0,
	}
end

local function copyTeam(source, dest)
	if not validateTeam(source) or type(dest) ~= "table" or not dest.teamID then
		return
	end

	for key in pairs(dest) do
		if key == "teamID" then
			-- keep
		elseif key == "pets" or key == "tags" or key == "abilities" or key == "targets" then
			wipe(dest[key])
		else
			dest[key] = nil
		end
	end

	dest.pets = dest.pets or {}
	dest.tags = dest.tags or {}
	dest.abilities = dest.abilities or {}

	dest.name = (source.name or ""):match("^%s*(.-)%s*$") or ""
	dest.groupID = source.groupID or "group:none"
	dest.favorite = source.favorite and true or nil
	dest.notes = source.notes
	dest.homeID = source.homeID
	if type(source.preferences) == "table" then
		dest.preferences = CopyTable(source.preferences)
	else
		dest.preferences = nil
	end
	if type(source.winrecord) == "table" then
		dest.winrecord = CopyTable(source.winrecord)
	else
		dest.winrecord = nil
	end
	if type(source.battleStats) == "table" then
		dest.battleStats = CopyTable(source.battleStats)
	else
		dest.battleStats = nil
	end
	-- time() stamps for the Teams list sort.
	dest.lastChanged = tonumber(source.lastChanged)
	dest.lastLoaded = tonumber(source.lastLoaded)

	for i = 1, 3 do
		dest.pets[i] = source.pets[i]
		dest.tags[i] = source.tags[i]
		dest.abilities[i] = ensureAbilityTable(source.abilities and source.abilities[i])
	end

	if type(source.targets) == "table" and #source.targets > 0 then
		dest.targets = dest.targets or {}
		for i = 1, #source.targets do
			dest.targets[i] = source.targets[i]
		end
	else
		dest.targets = nil
	end
end

local function newTeamID()
	local n = 1
	while FightClubSavedTeams["team:" .. n] do
		n = n + 1
	end
	return "team:" .. n
end

local function rebuildIndexes()
	wipe(petsByTeamCount)
	wipe(teamIDsByName)
	numTeams = 0

	for teamID, team in pairs(FightClubSavedTeams) do
		if type(team) == "table" and type(team.name) == "string" then
			numTeams = numTeams + 1
			teamIDsByName[team.name:lower()] = teamID
			for i = 1, 3 do
				local petID = team.pets and team.pets[i]
				if type(petID) == "string" and petID:find("^BattlePet%-") then
					petsByTeamCount[petID] = (petsByTeamCount[petID] or 0) + 1
				end
			end
		end
	end
end

local function fireChanged()
	changePending = false
	rebuildIndexes()
	if ns.savedGroups and ns.savedGroups.Update then
		ns.savedGroups:Update()
	end
	ns.events:Fire("FIGHTCLUB_TEAMS_CHANGED")
end

local function queueChanged()
	if bulkDepth > 0 then
		return
	end
	if changePending then
		return
	end
	changePending = true
	C_Timer.After(0, fireChanged)
end

-- Suspend TEAMS_CHANGED while importing many teams; call EndBulk when finished.
function ns.savedTeams:BeginBulk()
	bulkDepth = bulkDepth + 1
end

function ns.savedTeams:EndBulk()
	bulkDepth = math.max(0, bulkDepth - 1)
	if bulkDepth == 0 then
		queueChanged()
	end
end

function ns.savedTeams:IsBulk()
	return bulkDepth > 0
end

local function getter(_, key)
	if metaTeams[key] then
		return metaTeams[key]
	end
	return FightClubSavedTeams[key]
end

local function setter(_, key, value)
	if key == "empty" then
		return
	end

	if value == nil then
		if metaTeams[key] then
			copyTeam(metaTeams.empty, metaTeams[key])
		elseif FightClubSavedTeams[key] then
			FightClubSavedTeams[key] = nil
			queueChanged()
		end
		return
	end

	if not validateTeam(value) then
		return
	end

	if metaTeams[key] then
		copyTeam(value, metaTeams[key])
		return
	end

	if FightClubSavedTeams[key] then
		copyTeam(value, FightClubSavedTeams[key])
		queueChanged()
	end
end

function ns.savedTeams:EmptySideline()
	copyTeam(metaTeams.empty, metaTeams.sideline)
	metaTeams.sideline.pets = { nil, nil, nil }
	metaTeams.sideline.tags = { nil, nil, nil }
	metaTeams.sideline.abilities = {
		{ 0, 0, 0 },
		{ 0, 0, 0 },
		{ 0, 0, 0 },
	}
	metaTeams.sideline.groupID = "group:none"
	metaTeams.sideline.name = ""
	metaTeams.sideline.notes = ""
	metaTeams.sideline.favorite = nil
	metaTeams.sideline.targets = nil
	metaTeams.sideline.preferences = nil
	metaTeams.sideline.winrecord = nil
	metaTeams.sideline.homeID = nil
	metaTeams.sideline.sourceTeamID = nil
end

function ns.savedTeams:CopyToSideline(teamID)
	local team = self[teamID]
	if not team then
		self:EmptySideline()
		return metaTeams.sideline
	end
	copyTeam(team, metaTeams.sideline)
	metaTeams.sideline.sourceTeamID = teamID
	return metaTeams.sideline
end

-- Preferences and win records change outside the team editor. When that team is
-- open in the editor, mirror the field so saving the editor doesn't restore an old copy.
function ns.savedTeams:SyncSidelineField(teamID, key)
	local sideline = metaTeams.sideline
	local team = teamID and FightClubSavedTeams[teamID]
	if not team or sideline.sourceTeamID ~= teamID then
		return
	end
	local value = team[key]
	sideline[key] = type(value) == "table" and CopyTable(value) or value
end

function ns.savedTeams:CopySidelineToOriginal()
	copyTeam(metaTeams.sideline, metaTeams.original)
end

function ns.savedTeams:GetSideline()
	return metaTeams.sideline
end

function ns.savedTeams:IsNameUnique(name, ignoreTeamID)
	if type(name) ~= "string" or name:match("^%s*$") then
		return false
	end
	local existing = teamIDsByName[name:lower()]
	return not existing or existing == ignoreTeamID
end

function ns.savedTeams:MakeUniqueName(base, ignoreTeamID)
	base = (base and base:match("^%s*(.-)%s*$")) or "New Team"
	if base == "" then
		base = "New Team"
	end
	if self:IsNameUnique(base, ignoreTeamID) then
		return base
	end
	local n = 2
	while not self:IsNameUnique(base .. " " .. n, ignoreTeamID) do
		n = n + 1
	end
	return base .. " " .. n
end

function ns.savedTeams:Create(fromTeam)
	fromTeam = fromTeam or metaTeams.sideline
	local teamID = newTeamID()
	-- IDs are reused; never let a new team pick up a script left under its ID.
	if ns.pbs and ns.pbs.RemoveScript then
		ns.pbs:RemoveScript(teamID)
	end
	local team = {
		teamID = teamID,
		name = "",
		pets = {},
		tags = {},
		abilities = {},
	}
	copyTeam(fromTeam, team)
	team.teamID = teamID
	team.name = self:MakeUniqueName(team.name ~= "" and team.name or "New Team")
	team.groupID = team.groupID or "group:none"
	team.lastChanged = time()
	FightClubSavedTeams[teamID] = team
	metaTeams.sideline.sourceTeamID = teamID
	queueChanged()
	return teamID
end

function ns.savedTeams:CommitSideline(teamID)
	local sideline = metaTeams.sideline
	if not teamID then
		teamID = sideline.sourceTeamID
	end
	if teamID and FightClubSavedTeams[teamID] then
		sideline.name = self:MakeUniqueName(sideline.name, teamID)
		copyTeam(sideline, FightClubSavedTeams[teamID])
		FightClubSavedTeams[teamID].teamID = teamID
		FightClubSavedTeams[teamID].lastChanged = time()
		queueChanged()
		return teamID
	end
	return self:Create(sideline)
end

function ns.savedTeams:Delete(teamID)
	if not teamID or not FightClubSavedTeams[teamID] then
		return
	end
	FightClubSavedTeams[teamID] = nil
	if ns.settings.currentTeamID == teamID then
		ns.settings.currentTeamID = nil
	end
	ns.events:Fire("FIGHTCLUB_TEAM_DELETED", teamID)
	queueChanged()
end

function ns.savedTeams:AllTeams()
	return pairs(FightClubSavedTeams)
end

function ns.savedTeams:GetNumTeams()
	return numTeams
end

function ns.savedTeams:GetTeamIDByName(name)
	if type(name) ~= "string" then
		return nil
	end
	return teamIDsByName[name:lower()]
end

function ns.savedTeams:GetNamesForPet(petKey)
	local names = {}
	if type(petKey) ~= "string" then
		return names
	end
	for _, team in pairs(FightClubSavedTeams) do
		if type(team) == "table" and team.pets then
			for i = 1, 3 do
				if team.pets[i] == petKey then
					names[#names + 1] = team.name or team.teamID
					break
				end
			end
		end
	end
	table.sort(names, function(a, b)
		return a:lower() < b:lower()
	end)
	return names
end

function ns.savedTeams:CountTeamsForPet(petKey)
	return petsByTeamCount[petKey] or 0
end

function ns.savedTeams:SetSlotPet(team, slot, petID, a1, a2, a3)
	if not team or slot < 1 or slot > 3 then
		return
	end
	team.pets = team.pets or {}
	team.tags = team.tags or {}
	team.abilities = team.abilities or {}

	team.pets[slot] = petID
	if ns.tags:IsSpecial(petID) then
		team.abilities[slot] = { 0, 0, 0 }
		team.tags[slot] = ns.tags:Create(petID)
	else
		a1, a2, a3 = a1 or 0, a2 or 0, a3 or 0
		if (a1 == 0 and a2 == 0 and a3 == 0) and type(petID) == "string" then
			local info = ns.petInfo:Get(petID)
			if info and info.abilityIDs then
				a1 = info.abilityIDs[1] or 0
				a2 = info.abilityIDs[2] or 0
				a3 = info.abilityIDs[3] or 0
			end
		end
		team.abilities[slot] = { a1, a2, a3 }
		team.tags[slot] = ns.tags:Create(petID, a1, a2, a3)
	end
end

function ns.savedTeams:FillFromLoadout(team)
	team = team or metaTeams.sideline
	for slot = 1, 3 do
		local ok, petID, a1, a2, a3 = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
		if ok and petID then
			local special = ns.settings.SpecialSlots and ns.settings.SpecialSlots[slot]
			if special and ns.tags:IsSpecial(special) then
				self:SetSlotPet(team, slot, special)
			else
				self:SetSlotPet(team, slot, petID, a1 or 0, a2 or 0, a3 or 0)
			end
		else
			team.pets[slot] = nil
			team.tags[slot] = nil
			team.abilities[slot] = { 0, 0, 0 }
		end
	end
	return team
end

-- Add an owned pet to the first empty slot of a team (or create a new team).
function ns.savedTeams:AddPetToTeam(teamID, petID)
	if type(petID) ~= "string" then
		return nil
	end

	if not teamID then
		self:EmptySideline()
		local sideline = metaTeams.sideline
		sideline.name = self:MakeUniqueName("New Team")
		self:SetSlotPet(sideline, 1, petID)
		return self:Create(sideline)
	end

	local team = FightClubSavedTeams[teamID]
	if not team then
		return nil
	end

	for i = 1, 3 do
		local existing = team.pets[i]
		if existing == nil or existing == "" then
			self:SetSlotPet(team, i, petID)
			queueChanged()
			return teamID
		end
	end

	-- No empty slot: open Teams panel with this pet on sideline instead of overwriting.
	return nil
end

function ns.savedTeams:TeamsChanged()
	fireChanged()
end

function ns.savedTeams:Initialize()
	FightClubSavedTeams = FightClubSavedTeams or {}
	self:EmptySideline()
	rebuildIndexes()
end

ns.events:Register(ns.savedTeams, "FIGHTCLUB_READY", function()
	ns.savedTeams:Initialize()
	if ns.savedGroups then
		ns.savedGroups:Initialize()
	end
end)

-- Metatable last so method assignments above are not swallowed by __newindex.
setmetatable(ns.savedTeams, {
	__index = getter,
	__newindex = setter,
})
