local _, ns = ...

ns.savedTargets = {}

-- FightClubSavedTargets[npcID] = ordered { teamID, ... }; preferred = [1]
-- Source of truth for links remains team.targets; this reverse index is rebuilt
-- from teams and only reorders via Prefer / Set.

local targetsInTeams = {}

local function ensureTargetsTable(team)
	if type(team) ~= "table" then
		return nil
	end
	if type(team.targets) ~= "table" then
		team.targets = {}
	end
	return team.targets
end

local function tableContains(list, value)
	if type(list) ~= "table" then
		return false
	end
	for i = 1, #list do
		if list[i] == value then
			return true
		end
	end
	return false
end

local function tableRemoveValue(list, value)
	if type(list) ~= "table" then
		return
	end
	for i = #list, 1, -1 do
		if list[i] == value then
			table.remove(list, i)
		end
	end
end

local function tableInsertDistinct(list, value)
	if not tableContains(list, value) then
		list[#list + 1] = value
	end
end

local function normalizeNpcID(npcID)
	if type(npcID) == "string" then
		local num = tonumber(npcID:match("target:(%d+)")) or tonumber(npcID)
		return num
	end
	if type(npcID) == "number" then
		return npcID
	end
	return nil
end

function ns.savedTargets:AllTargets()
	return pairs(FightClubSavedTargets)
end

function ns.savedTargets:GetTeams(npcID)
	npcID = normalizeNpcID(npcID)
	local teams = npcID and FightClubSavedTargets[npcID]
	if not teams or #teams == 0 then
		return nil
	end
	local function valid(i)
		return teams[i] and ns.savedTeams[teams[i]]
	end
	-- Prefer first uninjured team in preferred order (Growing Ectoplasm 1→2 share
	-- npcID 116794; after fight 1 injures team 1, interact should offer team 2).
	if ns.chrome and ns.chrome.TeamHasInjuredPets then
		for i = 1, #teams do
			if valid(i) and not ns.chrome:TeamHasInjuredPets(teams[i]) then
				return teams, i
			end
		end
	end
	for i = 1, #teams do
		if valid(i) then
			return teams, i
		end
	end
	return nil
end

function ns.savedTargets:GetPreferredTeamID(npcID)
	local teams, index = self:GetTeams(npcID)
	if teams and index then
		return teams[index]
	end
	return nil
end

function ns.savedTargets:HasTeams(npcID)
	npcID = normalizeNpcID(npcID)
	local teams = npcID and FightClubSavedTargets[npcID]
	return teams and #teams > 0
end

-- Rebuild reverse index from team.targets while preserving preferred order.
function ns.savedTargets:Update()
	for npcID, teams in pairs(targetsInTeams) do
		wipe(teams)
	end

	for teamID, team in ns.savedTeams:AllTeams() do
		if type(team) == "table" and type(team.targets) == "table" then
			for i = 1, #team.targets do
				local npcID = normalizeNpcID(team.targets[i])
				if npcID then
					team.targets[i] = npcID
					if not targetsInTeams[npcID] then
						targetsInTeams[npcID] = {}
					end
					targetsInTeams[npcID][teamID] = true
				end
			end
		end
	end

	for npcID in pairs(targetsInTeams) do
		if not next(targetsInTeams[npcID]) then
			targetsInTeams[npcID] = nil
			FightClubSavedTargets[npcID] = nil
		end
	end

	for npcID, teams in pairs(FightClubSavedTargets) do
		if type(teams) == "table" then
			for i = #teams, 1, -1 do
				if not targetsInTeams[npcID] or not targetsInTeams[npcID][teams[i]] then
					table.remove(teams, i)
				end
			end
			if #teams == 0 then
				FightClubSavedTargets[npcID] = nil
			end
		else
			FightClubSavedTargets[npcID] = nil
		end
	end

	for npcID in pairs(targetsInTeams) do
		if not FightClubSavedTargets[npcID] then
			FightClubSavedTargets[npcID] = {}
		end
		for teamID in pairs(targetsInTeams[npcID]) do
			tableInsertDistinct(FightClubSavedTargets[npcID], teamID)
		end
	end
end

-- Replace the ordered team list for an npcID; keeps team.targets in sync.
function ns.savedTargets:Set(npcID, newTeams)
	npcID = normalizeNpcID(npcID)
	if not npcID then
		return
	end
	newTeams = newTeams or {}
	local oldTeams = FightClubSavedTargets[npcID] or {}

	for i = 1, #oldTeams do
		local teamID = oldTeams[i]
		if not tableContains(newTeams, teamID) then
			local team = FightClubSavedTeams and FightClubSavedTeams[teamID]
			if team and team.targets then
				tableRemoveValue(team.targets, npcID)
				if #team.targets == 0 then
					team.targets = nil
				end
			end
		end
	end

	for i = 1, #newTeams do
		local teamID = newTeams[i]
		if not tableContains(oldTeams, teamID) then
			local team = FightClubSavedTeams and FightClubSavedTeams[teamID]
			if team then
				local targets = ensureTargetsTable(team)
				tableInsertDistinct(targets, npcID)
			end
		end
	end

	if #newTeams == 0 then
		FightClubSavedTargets[npcID] = nil
	else
		if not FightClubSavedTargets[npcID] then
			FightClubSavedTargets[npcID] = {}
		end
		wipe(FightClubSavedTargets[npcID])
		for i = 1, #newTeams do
			FightClubSavedTargets[npcID][i] = newTeams[i]
		end
	end

	ns.savedTeams:TeamsChanged()
end

function ns.savedTargets:AttachTeam(npcID, teamID, prefer)
	npcID = normalizeNpcID(npcID)
	if not npcID or type(teamID) ~= "string" or not FightClubSavedTeams[teamID] then
		return
	end

	local team = FightClubSavedTeams[teamID]
	local targets = ensureTargetsTable(team)
	tableInsertDistinct(targets, npcID)

	local list = FightClubSavedTargets[npcID]
	if not list then
		list = {}
		FightClubSavedTargets[npcID] = list
	end

	tableRemoveValue(list, teamID)
	if prefer then
		table.insert(list, 1, teamID)
	else
		list[#list + 1] = teamID
	end

	ns.savedTeams:TeamsChanged()
end

function ns.savedTargets:DetachTeam(npcID, teamID)
	npcID = normalizeNpcID(npcID)
	if not npcID or type(teamID) ~= "string" then
		return
	end

	local team = FightClubSavedTeams and FightClubSavedTeams[teamID]
	if team and team.targets then
		tableRemoveValue(team.targets, npcID)
		if #team.targets == 0 then
			team.targets = nil
		end
	end

	local list = FightClubSavedTargets[npcID]
	if list then
		tableRemoveValue(list, teamID)
		if #list == 0 then
			FightClubSavedTargets[npcID] = nil
		end
	end

	ns.savedTeams:TeamsChanged()
end

function ns.savedTargets:PreferTeam(npcID, teamID)
	npcID = normalizeNpcID(npcID)
	local list = npcID and FightClubSavedTargets[npcID]
	if not list or not tableContains(list, teamID) then
		return
	end
	tableRemoveValue(list, teamID)
	table.insert(list, 1, teamID)
	ns.events:Fire("FIGHTCLUB_TEAMS_CHANGED")
end

function ns.savedTargets:AttachToSideline(npcID)
	npcID = normalizeNpcID(npcID)
	if not npcID then
		return
	end
	local sideline = ns.savedTeams:GetSideline()
	local targets = ensureTargetsTable(sideline)
	tableInsertDistinct(targets, npcID)
end

function ns.savedTargets:DetachFromSideline(npcID)
	npcID = normalizeNpcID(npcID)
	if not npcID then
		return
	end
	local sideline = ns.savedTeams:GetSideline()
	if sideline.targets then
		tableRemoveValue(sideline.targets, npcID)
		if #sideline.targets == 0 then
			sideline.targets = nil
		end
	end
end

function ns.savedTargets:Initialize()
	FightClubSavedTargets = FightClubSavedTargets or {}
	self:Update()
end

ns.events:Register(ns.savedTargets, "FIGHTCLUB_READY", function()
	ns.savedTargets:Initialize()
end)

ns.events:Register(ns.savedTargets, "FIGHTCLUB_TEAMS_CHANGED", function()
	-- Avoid re-entrancy: Update only rebuilds the reverse index.
	ns.savedTargets:Update()
end)

local function getter(_, npcID)
	npcID = normalizeNpcID(npcID)
	return npcID and FightClubSavedTargets[npcID]
end

local function setter(_, npcID, value)
	npcID = normalizeNpcID(npcID)
	if not npcID then
		return
	end
	if not value or (type(value) == "table" and not next(value)) then
		FightClubSavedTargets[npcID] = value
	end
end

setmetatable(ns.savedTargets, {
	__index = getter,
	__newindex = setter,
})
