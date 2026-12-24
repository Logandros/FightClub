local _, ns = ...

--[[
	Public API for other addons: FightClubAPI.

	Callbacks
	  FightClubAPI:RegisterCallback(event, callback [, owner])
	  FightClubAPI:UnregisterCallback(event, owner)
	  The callback gets (event, ...). owner defaults to the callback itself and
	  identifies the registration; registering the same owner again replaces it.

	Events
	  READY                                  Fight Club has finished loading.
	  TEAM_LOADED       teamID, teamName     A saved team loaded. teamID is nil for an
	                                         unsaved loadout (for example a suggested team).
	  TEAMS_CHANGED                          Teams were added, edited or removed.
	  TEAM_DELETED      teamID
	  BATTLE_RESULT     teamID, result       result is "win", "loss" or "draw".
	  TARGET_CHANGED    npcID                The targeted pet battle opponent (nil when none).
	  QUEUE_CHANGED                          The leveling queue changed.

	Queries (return copies; changing them changes nothing in Fight Club)
	  FightClubAPI:GetVersion()
	  FightClubAPI:GetLoadedTeam()           -> teamID, teamName
	  FightClubAPI:GetTeamIDs()              -> { teamID, ... }
	  FightClubAPI:GetTeamInfo(teamID)       -> { teamID, name, groupID, notes, pets, abilities, targets }
	  FightClubAPI:GetTeamsForTarget(npcID)  -> { teamID, ... } in preferred order
	  FightClubAPI:GetBattleStats(teamID [, npcID])
	                                         -> { battles, wins, losses, draws, bestTime, averageTime }
	  FightClubAPI:ExportTeam(teamID)        -> team string (Rematch format)

	Actions
	  FightClubAPI:LoadTeam(teamID)          -> true when the load started
]]

local api = {}
FightClubAPI = api

local INTERNAL = {
	READY = "FIGHTCLUB_READY",
	TEAM_LOADED = "FIGHTCLUB_TEAM_LOADED",
	TEAMS_CHANGED = "FIGHTCLUB_TEAMS_CHANGED",
	TEAM_DELETED = "FIGHTCLUB_TEAM_DELETED",
	BATTLE_RESULT = "FIGHTCLUB_BATTLE_RESULT",
	TARGET_CHANGED = "FIGHTCLUB_TARGET_CHANGED",
	QUEUE_CHANGED = "FIGHTCLUB_QUEUE_CHANGED",
}

local callbacks = {}

local function teamName(teamID)
	local team = teamID and ns.savedTeams[teamID]
	return type(team) == "table" and team.name or nil
end

local RESULT_WORDS = { wins = "win", losses = "loss", draws = "draw" }

-- Extra arguments some events pass to callers.
local function eventArgs(event, ...)
	if event == "TEAM_LOADED" then
		local teamID = ...
		return teamID, teamName(teamID)
	elseif event == "BATTLE_RESULT" then
		local teamID, result = ...
		return teamID, RESULT_WORDS[result] or result
	end
	return ...
end

local function dispatch(event, ...)
	local list = callbacks[event]
	if not list then
		return
	end
	local handler = geterrorhandler()
	for _, entry in ipairs(CopyTable(list, true)) do
		-- One addon's error must not stop the others or Fight Club.
		xpcall(entry.callback, handler, event, eventArgs(event, ...))
	end
end

for event, internal in pairs(INTERNAL) do
	ns.events:Register(api, internal, function(_, ...)
		dispatch(event, ...)
	end)
end

function api:RegisterCallback(event, callback, owner)
	if not INTERNAL[event] then
		error("FightClubAPI: unknown event " .. tostring(event), 2)
	end
	if type(callback) ~= "function" then
		error("FightClubAPI: callback must be a function", 2)
	end
	owner = owner or callback
	local list = callbacks[event] or {}
	callbacks[event] = list
	for _, entry in ipairs(list) do
		if entry.owner == owner then
			entry.callback = callback
			return
		end
	end
	list[#list + 1] = { owner = owner, callback = callback }
end

function api:UnregisterCallback(event, owner)
	local list = callbacks[event]
	if not list then
		return
	end
	for i = #list, 1, -1 do
		if list[i].owner == owner then
			table.remove(list, i)
		end
	end
end

function api:GetVersion()
	return ns.version
end

function api:GetLoadedTeam()
	local teamID = ns.settings.currentTeamID
	if teamID and ns.savedTeams[teamID] then
		return teamID, teamName(teamID)
	end
	return nil
end

function api:GetTeamIDs()
	local list = {}
	for teamID, team in ns.savedTeams:AllTeams() do
		if type(team) == "table" and team.name then
			list[#list + 1] = teamID
		end
	end
	table.sort(list, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return list
end

function api:GetTeamInfo(teamID)
	local team = teamID and ns.savedTeams[teamID]
	if type(team) ~= "table" then
		return nil
	end
	return {
		teamID = teamID,
		name = team.name,
		groupID = team.groupID,
		notes = team.notes,
		pets = CopyTable(team.pets or {}),
		abilities = CopyTable(team.abilities or {}),
		targets = CopyTable(team.targets or {}),
	}
end

function api:GetTeamsForTarget(npcID)
	local teams = FightClubSavedTargets[tonumber(npcID) or npcID]
	local list = {}
	for _, teamID in ipairs(type(teams) == "table" and teams or {}) do
		if ns.savedTeams[teamID] then
			list[#list + 1] = teamID
		end
	end
	return list
end

function api:GetBattleStats(teamID, npcID)
	local rec = ns.battleTimer and ns.battleTimer:GetStats(teamID, npcID)
	local record = not npcID and ns.winRecord and ns.winRecord:Get(teamID)
	if not rec and not record then
		return nil
	end
	-- Timed stats when there are any, else the plain win record (from Rematch imports).
	local counts = rec or record
	return {
		battles = counts.battles or 0,
		wins = counts.wins or 0,
		losses = counts.losses or 0,
		draws = counts.draws or 0,
		bestTime = rec and rec.best and rec.best[1] or nil,
		averageTime = rec and ns.battleTimer:GetAverage(rec) or nil,
	}
end

function api:ExportTeam(teamID)
	return ns.teamStrings:ExportTeam(teamID)
end

function api:LoadTeam(teamID)
	if InCombatLockdown() or C_PetBattles.IsInBattle() then
		return false
	end
	return ns.loadTeam:LoadTeamID(teamID) and true or false
end
