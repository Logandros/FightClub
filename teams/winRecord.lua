local _, ns = ...
local C = ns.constants

-- Win / loss / draw record per saved team, stored as team.winrecord
-- { wins, losses, draws, battles } (same shape as Rematch, so imports copy over).
-- record.pve and record.pvp hold the same counts split by opponent; they only
-- exist for battles fought since the split was added.

ns.winRecord = {}

local ALLY = Enum.BattlePetOwner.Ally
local ENEMY = Enum.BattlePetOwner.Enemy

local battleTeamID -- team loaded when the battle started
local battleMode -- "pve" or "pvp", decided when the battle starts
local playerForfeit

local MODE_LABELS = { all = "All battles", pve = "PvE only", pvp = "PvP only" }

local function chat(msg)
	print(C.CHAT_PREFIX .. " " .. msg)
end

-- mode: nil or "all" for every battle, "pve" or "pvp" for one kind only.
function ns.winRecord:Get(teamID, mode)
	local team = teamID and ns.savedTeams[teamID]
	local record = team and team.winrecord
	if type(record) ~= "table" then
		return nil
	end
	if mode == "pve" or mode == "pvp" then
		record = record[mode]
		if type(record) ~= "table" then
			return nil
		end
	end
	if (record.battles or 0) <= 0 then
		return nil
	end
	return record
end

-- Which battles the Teams list shows win rates for (setting winRecordMode).
function ns.winRecord:GetDisplayMode()
	local mode = ns.settings.winRecordMode
	return MODE_LABELS[mode] and mode or "all"
end

function ns.winRecord:SetDisplayMode(mode)
	ns.settings.winRecordMode = MODE_LABELS[mode] and mode or "all"
	ns.events:Fire("FIGHTCLUB_WINRECORD_CHANGED")
end

function ns.winRecord:GetModeLabel(mode)
	return MODE_LABELS[mode or "all"]
end

-- Win rate 0-1 for the display mode, or nil when there are no battles.
function ns.winRecord:GetWinRate(teamID, mode)
	local record = self:Get(teamID, mode or self:GetDisplayMode())
	if not record then
		return nil
	end
	return (record.wins or 0) / record.battles, record.battles
end

-- "75%" colored green / yellow / red, or nil when the team has no battles.
function ns.winRecord:FormatPercent(teamID, mode)
	local record = self:Get(teamID, mode or self:GetDisplayMode())
	if not record then
		return nil
	end
	local percent = math.floor((record.wins or 0) * 100 / record.battles + 0.5)
	local color = percent >= 60 and "|cff40d040" or (percent >= 40 and "|cffe8d040" or "|cffe05050")
	return color .. percent .. "%|r"
end

function ns.winRecord:AddTooltipLines(tooltip, teamID)
	local record = self:Get(teamID)
	if not record then
		return
	end
	tooltip:AddLine(format(
		"Wins %d  ·  Losses %d  ·  Draws %d",
		record.wins or 0,
		record.losses or 0,
		record.draws or 0
	), 0.85, 0.85, 0.85)
end

-- PvE / PvP breakdown, when the team has any split counts.
function ns.winRecord:AddSplitTooltipLines(tooltip, teamID)
	local pve, pvp = self:Get(teamID, "pve"), self:Get(teamID, "pvp")
	if not pve and not pvp then
		return
	end
	for _, entry in ipairs({ { "PvE", pve, "pve" }, { "PvP", pvp, "pvp" } }) do
		local r = entry[2]
		if r then
			tooltip:AddLine(format(
				"%s: %d-%d-%d  (%s)",
				entry[1],
				r.wins or 0,
				r.losses or 0,
				r.draws or 0,
				self:FormatPercent(teamID, entry[3])
			), 0.85, 0.85, 0.85)
		end
	end
end

function ns.winRecord:Reset(teamID)
	local team = teamID and ns.savedTeams[teamID]
	if team then
		team.winrecord = nil
		ns.savedTeams:SyncSidelineField(teamID, "winrecord")
		ns.events:Fire("FIGHTCLUB_WINRECORD_CHANGED", teamID)
	end
end

local function sideAlive(owner)
	local numPets = C_PetBattles.GetNumPets(owner) or 0
	for i = 1, numPets do
		local health = C_PetBattles.GetHealth(owner, i)
		if health and health > 0 then
			return true
		end
	end
	return false
end

-- Wild battles and NPC trainers are PvE; another player is PvP.
local function currentBattleMode()
	if C_PetBattles.IsWildBattle and C_PetBattles.IsWildBattle() then
		return "pve"
	end
	if C_PetBattles.IsPlayerNPC and C_PetBattles.IsPlayerNPC(ENEMY) then
		return "pve"
	end
	return "pvp"
end

local function record(teamID, result, mode)
	local team = ns.savedTeams[teamID]
	if not team then
		return
	end
	if type(team.winrecord) ~= "table" then
		team.winrecord = {}
	end
	local r = team.winrecord
	r[result] = (r[result] or 0) + 1
	r.battles = (r.battles or 0) + 1
	if mode == "pve" or mode == "pvp" then
		if type(r[mode]) ~= "table" then
			r[mode] = {}
		end
		local split = r[mode]
		split[result] = (split[result] or 0) + 1
		split.battles = (split.battles or 0) + 1
	end
	ns.savedTeams:SyncSidelineField(teamID, "winrecord")
	ns.events:Fire("FIGHTCLUB_WINRECORD_CHANGED", teamID)
	-- Battle times (battle/battleTimer.lua) use the same verdict.
	ns.events:Fire("FIGHTCLUB_BATTLE_RESULT", teamID, result)
end

-- After a /reload mid-battle the team that started the battle is restored
-- from the saved battle session.
function ns.winRecord:RestoreBattleTeam(teamID)
	if ns.settings.trackWinRecord and teamID and ns.savedTeams[teamID] then
		battleTeamID = teamID
	end
end

local watcher = {}

ns.events:Register(watcher, "PET_BATTLE_OPENING_START", function()
	playerForfeit = nil
	battleTeamID = nil
	battleMode = currentBattleMode()
	local teamID = ns.settings.currentTeamID
	-- Only count battles fought with the saved team actually in the slots.
	if ns.settings.trackWinRecord and teamID and ns.loadTeam:TeamMatchesJournal(teamID) then
		battleTeamID = teamID
	end
end)

ns.events:Register(watcher, "PET_BATTLE_FINAL_ROUND", function(_, winner)
	local teamID = battleTeamID
	battleTeamID = nil
	-- After a /reload mid-battle the mode is worked out again here.
	local mode = battleMode or currentBattleMode()
	battleMode = nil
	if not teamID or not ns.settings.trackWinRecord then
		return
	end
	if winner == ALLY then
		record(teamID, "wins", mode)
		return
	end
	-- winner reads as the enemy for draws and forfeits too; work out which it was.
	local allyAlive, enemyAlive = sideAlive(ALLY), sideAlive(ENEMY)
	if allyAlive and enemyAlive then
		record(teamID, playerForfeit and "losses" or "wins", mode)
	elseif not allyAlive and not enemyAlive then
		record(teamID, "draws", mode)
	else
		record(teamID, "losses", mode)
	end
end)

ns.events:Register(watcher, "PLAYER_LOGIN", function()
	hooksecurefunc(C_PetBattles, "ForfeitGame", function()
		playerForfeit = true
	end)
end)

--[[ Import from Rematch ]]

local function rematchTeams()
	return type(Rematch5SavedTeams) == "table" and Rematch5SavedTeams or nil
end

local function hasRecord(r)
	return type(r) == "table" and (tonumber(r.battles) or 0) > 0
end

-- Fight Club teams (by name) that a Rematch team with a win record matches.
-- Returns a list of { teamID = fcTeamID, winrecord = rematchRecord }.
function ns.winRecord:FindRematchMatches()
	local matches = {}
	local teams = rematchTeams()
	if not teams then
		return matches
	end
	for key, team in pairs(teams) do
		if type(key) == "string" and key:find("^team:") and type(team) == "table"
			and type(team.name) == "string" and hasRecord(team.winrecord) then
			local fcTeamID = ns.savedTeams:GetTeamIDByName(team.name)
			if fcTeamID then
				matches[#matches + 1] = { teamID = fcTeamID, winrecord = team.winrecord }
			end
		end
	end
	return matches
end

function ns.winRecord:AnyFightClubRecords()
	for _, team in pairs(FightClubSavedTeams or {}) do
		if type(team) == "table" and hasRecord(team.winrecord) then
			return true
		end
	end
	return false
end

-- Copy Rematch win records onto Fight Club teams with the same name.
-- Replaces a Fight Club record only when replace is true.
function ns.winRecord:ImportFromRematch(replace)
	if not rematchTeams() then
		if ns.rematchMigrate and ns.rematchMigrate.EnsureRematchDataLoaded then
			ns.rematchMigrate:EnsureRematchDataLoaded()
		end
		return 0
	end
	local copied = 0
	for _, match in ipairs(self:FindRematchMatches()) do
		local team = ns.savedTeams[match.teamID]
		if team and (replace or not hasRecord(team.winrecord)) then
			team.winrecord = CopyTable(match.winrecord)
			ns.savedTeams:SyncSidelineField(match.teamID, "winrecord")
			copied = copied + 1
		end
	end
	chat(format("Imported win/loss records for %d team(s) from Rematch.", copied))
	ns.events:Fire("FIGHTCLUB_WINRECORD_CHANGED")
	return copied
end

-- After the first import: when Fight Club has no win records yet but Rematch has
-- some for matching teams, offer to copy them once per session.
function ns.winRecord:MaybePromptImport()
	if ns.settings.winRecordImportDontAsk or self:AnyFightClubRecords() then
		return
	end
	local matches = self:FindRematchMatches()
	if #matches == 0 then
		return
	end
	StaticPopup_Show("FIGHTCLUB_IMPORT_WINRECORDS", #matches)
end

StaticPopupDialogs["FIGHTCLUB_IMPORT_WINRECORDS"] = {
	text = "Rematch has win/loss records for %d of your Fight Club teams, and Fight Club has none yet.\n\nImport them?",
	button1 = "Import",
	button2 = "Not Now",
	button3 = "Don't Ask Again",
	OnAccept = function()
		ns.winRecord:ImportFromRematch(false)
	end,
	OnAlt = function()
		ns.settings.winRecordImportDontAsk = true
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

ns.events:Register(watcher, "FIGHTCLUB_READY", function()
	-- Let the first-run Rematch import prompt (if any) go first.
	C_Timer.After(4, function()
		if ns.rematchMigrate and ns.rematchMigrate.IsPromptShown and ns.rematchMigrate:IsPromptShown() then
			return
		end
		ns.winRecord:MaybePromptImport()
	end)
end)
