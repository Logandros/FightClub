--[[
	Battle stopwatch and per-team battle times.

	The stopwatch starts on PET_BATTLE_OPENING_START and freezes on
	PET_BATTLE_OVER (PET_BATTLE_FINAL_ROUND fires before the last round has
	finished playing). The start time is kept in saved variables so a /reload
	mid-battle keeps counting.

	Finished battles fought with a saved team are stored on the team:

	team.battleStats = {
		all = record,
		targets = { [npcID] = record },
	}
	record = {
		battles, wins, losses, draws,
		timed, totalTime,          -- battles with a known duration, and their sum
		best = { seconds, ... },   -- fastest wins, ascending (BEST_SIZE)
		history = { { r = "w"|"l"|"d", t = seconds|nil, at = epoch, npc = npcID|nil }, ... },
	}                              -- newest first (HISTORY_SIZE)

	Results come from ns.winRecord (FIGHTCLUB_BATTLE_RESULT), so forfeits and
	draws are judged the same way as the win record.
]]

local _, ns = ...
local C = ns.constants

ns.battleTimer = {}
local module = ns.battleTimer

local BEST_SIZE = 5
local HISTORY_SIZE = 10
-- Ignore a saved session older than this (stale data from a crash).
local MAX_SESSION_AGE = 3 * 60 * 60

local ENEMY = Enum.BattlePetOwner.Enemy

-- Live session: { startedAt = GetTime() value, elapsed = frozen seconds or nil,
-- partial = true when the start is unknown, teamID, npcID, result }
local session

local function chat(msg)
	print(C.CHAT_PREFIX .. " " .. msg)
end

--[[ Formatting ]]

function module:FormatTime(seconds)
	if type(seconds) ~= "number" or seconds < 0 then
		return "--:--"
	end
	seconds = math.floor(seconds)
	local minutes = math.floor(seconds / 60)
	if minutes > 99 then
		return "99:59"
	end
	return format("%02d:%02d", minutes, seconds % 60)
end

local RESULT_TEXT = {
	w = "|cff40d040Win|r",
	l = "|cffe05050Loss|r",
	d = "|cffe8d040Draw|r",
}

local RESULT_KEY = { wins = "w", losses = "l", draws = "d" }

--[[ Session ]]

local function saveSession()
	if not session then
		ns.settings.battleSession = nil
		return
	end
	ns.settings.battleSession = {
		startEpoch = session.startEpoch,
		partial = session.partial or nil,
		teamID = session.teamID,
		npcID = session.npcID,
	}
end

function module:GetElapsed()
	if not session then
		return nil
	end
	if session.elapsed then
		return session.elapsed
	end
	return math.max(0, GetTime() - session.startedAt)
end

function module:IsPartial()
	return session and session.partial or false
end

function module:IsRunning()
	return session ~= nil and session.elapsed == nil
end

function module:GetSession()
	return session
end

-- Unique notable trainer for the enemy team, from its pet species.
local function npcFromEnemySpecies()
	if not (ns.notableData and ns.notableData.GetNpcIDBySpecies) then
		return nil
	end
	local found
	local numPets = C_PetBattles.GetNumPets(ENEMY) or 0
	for i = 1, numPets do
		local ok, speciesID = pcall(C_PetBattles.GetPetSpeciesID, ENEMY, i)
		if ok and type(speciesID) == "number" then
			local npcID = ns.notableData:GetNpcIDBySpecies(speciesID)
			if npcID then
				if found and found ~= npcID then
					return nil -- enemy pets point at different trainers; don't guess
				end
				found = npcID
			end
		end
	end
	return found
end

local function teamLinksNpc(teamID, npcID)
	local team = teamID and ns.savedTeams[teamID]
	if not (team and type(team.targets) == "table" and npcID) then
		return false
	end
	for _, id in ipairs(team.targets) do
		if id == npcID then
			return true
		end
	end
	return false
end

-- Which trainer this battle is against. Wild and PvP battles have none.
-- Never falls back to "recent target" alone, so a stale NPC can't get credit.
function module:ResolveOpponent(teamID)
	if C_PetBattles.IsWildBattle and C_PetBattles.IsWildBattle() then
		return nil
	end
	if not C_PetBattles.IsPlayerNPC(ENEMY) then
		return nil
	end
	local npcID = npcFromEnemySpecies()
	if npcID then
		return npcID
	end
	local info = ns.targetInfo
	local current = info and (info.currentTarget or info.interactTarget)
	if current and teamLinksNpc(teamID, current) then
		return current
	end
	return nil
end

local function startSession(partial)
	session = {
		startedAt = GetTime(),
		startEpoch = time(),
		partial = partial or nil,
	}
	local teamID = ns.settings.currentTeamID
	if teamID and ns.savedTeams[teamID] and ns.loadTeam:TeamMatchesJournal(teamID) then
		session.teamID = teamID
	end
	-- Enemy species can be unreadable on the opening frame.
	C_Timer.After(0, function()
		if session and not session.elapsed then
			session.npcID = module:ResolveOpponent(session.teamID)
			saveSession()
		end
	end)
	saveSession()
	module:StartDriver()
	module:UpdateDisplay()
end

-- After a /reload in battle: carry on from the saved start time.
local function restoreSession()
	local saved = ns.settings.battleSession
	if not C_PetBattles.IsInBattle() then
		ns.settings.battleSession = nil
		return
	end
	if type(saved) == "table" and type(saved.startEpoch) == "number" then
		local age = time() - saved.startEpoch
		if age >= 0 and age < MAX_SESSION_AGE then
			session = {
				startedAt = GetTime() - age,
				startEpoch = saved.startEpoch,
				partial = saved.partial,
				teamID = saved.teamID,
				npcID = saved.npcID,
			}
			if session.teamID and ns.winRecord.RestoreBattleTeam then
				ns.winRecord:RestoreBattleTeam(session.teamID)
			end
			module:StartDriver()
			return
		end
	end
	-- Loaded mid-battle with no saved start: show "~" and don't store a time.
	startSession(true)
end

--[[ Stats storage ]]

local function newRecord()
	return { battles = 0, wins = 0, losses = 0, draws = 0, timed = 0, totalTime = 0, best = {}, history = {} }
end

local function addToRecord(rec, result, seconds, npcID)
	rec.battles = (rec.battles or 0) + 1
	rec[result] = (rec[result] or 0) + 1
	if seconds then
		rec.timed = (rec.timed or 0) + 1
		rec.totalTime = (rec.totalTime or 0) + seconds
	end

	local isNewBest = false
	if seconds and result == "wins" then
		rec.best = rec.best or {}
		local best = rec.best
		isNewBest = best[1] == nil or seconds < best[1]
		best[#best + 1] = seconds
		table.sort(best)
		while #best > BEST_SIZE do
			table.remove(best)
		end
	end

	rec.history = rec.history or {}
	table.insert(rec.history, 1, { r = RESULT_KEY[result], t = seconds, at = time(), npc = npcID })
	while #rec.history > HISTORY_SIZE do
		table.remove(rec.history)
	end
	return isNewBest
end

local function commit()
	-- Needs both the result (FINAL_ROUND) and the frozen clock (OVER); runs
	-- once, whichever arrives last.
	if not session or session.committed or not session.result or not session.elapsed then
		return
	end
	session.committed = true
	local teamID, result = session.teamID, session.result
	local team = teamID and ns.savedTeams[teamID]
	if not (team and ns.settings.trackWinRecord ~= false) then
		return
	end

	local seconds = (not session.partial) and session.elapsed and math.floor(session.elapsed) or nil
	if type(team.battleStats) ~= "table" then
		team.battleStats = {}
	end
	local stats = team.battleStats
	stats.all = stats.all or newRecord()
	stats.targets = stats.targets or {}

	local npcID = session.npcID
	addToRecord(stats.all, result, seconds, npcID)
	local newBest = false
	if npcID then
		stats.targets[npcID] = stats.targets[npcID] or newRecord()
		newBest = addToRecord(stats.targets[npcID], result, seconds, npcID)
	end

	ns.savedTeams:SyncSidelineField(teamID, "battleStats")
	ns.events:Fire("FIGHTCLUB_BATTLESTATS_CHANGED", teamID)

	if newBest and seconds and ns.settings.announceBestTimes ~= false then
		local rec = stats.targets[npcID]
		local name = ns.targetInfo and ns.targetInfo:GetNpcName(npcID) or "this trainer"
		if rec.best[2] then
			chat(format("New best time vs %s: |cffffffff%s|r (was %s).", name, module:FormatTime(seconds), module:FormatTime(rec.best[2])))
		else
			chat(format("First timed win vs %s: |cffffffff%s|r.", name, module:FormatTime(seconds)))
		end
	end
end

local function finish()
	if not session or session.elapsed then
		return
	end
	session.elapsed = math.max(0, GetTime() - session.startedAt)
	module:UpdateDisplay()
	commit()
end

--[[ Stats queries ]]

function module:GetStats(teamID, npcID)
	local team = teamID and ns.savedTeams[teamID]
	local stats = team and team.battleStats
	if type(stats) ~= "table" then
		return nil
	end
	local rec
	if npcID then
		rec = stats.targets and stats.targets[npcID]
	else
		rec = stats.all
	end
	if type(rec) ~= "table" or (rec.battles or 0) <= 0 then
		return nil
	end
	return rec
end

function module:GetAverage(rec)
	if rec and (rec.timed or 0) > 0 then
		return rec.totalTime / rec.timed
	end
	return nil
end

function module:GetLastTime(rec)
	local h = rec and rec.history
	for i = 1, (h and #h or 0) do
		if h[i].t then
			return h[i].t, h[i].r
		end
	end
	return nil
end

-- Short one-line summary such as "Best 1:55 · Last 2:31".
function module:FormatSummary(rec)
	if not rec then
		return nil
	end
	local parts = {}
	if rec.best and rec.best[1] then
		parts[#parts + 1] = "Best " .. self:FormatTime(rec.best[1])
	end
	local last = self:GetLastTime(rec)
	if last then
		parts[#parts + 1] = "Last " .. self:FormatTime(last)
	end
	if #parts == 0 then
		return nil
	end
	return table.concat(parts, "  ·  ")
end

local function addRecordLines(tooltip, rec, showHistory)
	tooltip:AddLine(format("Wins %d  ·  Losses %d  ·  Draws %d", rec.wins or 0, rec.losses or 0, rec.draws or 0), 0.85, 0.85, 0.85)
	local avg = module:GetAverage(rec)
	local last = module:GetLastTime(rec)
	if last or avg then
		tooltip:AddLine(format("Last %s  ·  Average %s", module:FormatTime(last), module:FormatTime(avg)), 0.85, 0.85, 0.85)
	end
	if rec.best and rec.best[1] then
		local times = {}
		for i, t in ipairs(rec.best) do
			times[i] = (i == 1 and "|cffffffff" or "") .. module:FormatTime(t) .. (i == 1 and "|r" or "")
		end
		tooltip:AddLine("Fastest wins: " .. table.concat(times, ", "), 0.6, 0.8, 1, true)
	end
	if showHistory and rec.history and rec.history[1] then
		local recent = {}
		for i = 1, math.min(5, #rec.history) do
			local h = rec.history[i]
			recent[#recent + 1] = (RESULT_TEXT[h.r] or "?") .. (h.t and (" " .. module:FormatTime(h.t)) or "")
		end
		tooltip:AddLine("Recent: " .. table.concat(recent, ", "), 0.75, 0.75, 0.75, true)
	end
end

-- Team-wide record plus up to three trainers this team has fought.
function module:AddTeamTooltipLines(tooltip, teamID)
	local all = self:GetStats(teamID)
	if not all then
		return false
	end
	addRecordLines(tooltip, all, true)

	local team = ns.savedTeams[teamID]
	local targets = team.battleStats.targets
	if type(targets) == "table" then
		local list = {}
		for npcID, rec in pairs(targets) do
			if (rec.battles or 0) > 0 then
				list[#list + 1] = { npcID = npcID, rec = rec }
			end
		end
		table.sort(list, function(a, b)
			return (a.rec.battles or 0) > (b.rec.battles or 0)
		end)
		for i = 1, math.min(3, #list) do
			local entry = list[i]
			local name = ns.targetInfo and ns.targetInfo:GetNpcName(entry.npcID) or ("NPC " .. entry.npcID)
			local summary = self:FormatSummary(entry.rec)
			tooltip:AddLine(" ")
			tooltip:AddLine(format("vs %s  (%d-%d)", name, entry.rec.wins or 0, entry.rec.losses or 0), 1, 0.82, 0)
			if summary then
				tooltip:AddLine(summary, 0.85, 0.85, 0.85)
			end
		end
	end
	return true
end

-- Record of one team against one trainer.
function module:AddTargetTooltipLines(tooltip, teamID, npcID)
	local rec = self:GetStats(teamID, npcID)
	if not rec then
		tooltip:AddLine("No battles recorded against this target yet.", 0.6, 0.6, 0.6, true)
		return false
	end
	addRecordLines(tooltip, rec, true)
	return true
end

function module:ResetTeam(teamID)
	local team = teamID and ns.savedTeams[teamID]
	if team then
		team.battleStats = nil
		ns.savedTeams:SyncSidelineField(teamID, "battleStats")
		ns.events:Fire("FIGHTCLUB_BATTLESTATS_CHANGED", teamID)
	end
end

--[[ Display ]]

-- Digits sit in fixed-width cells so the text doesn't shift as the time changes.
local CELL_CHARS = 5 -- MM:SS

local function layoutCells(display)
	local font = display.Measure
	local digitWidth = 0
	for d = 0, 9 do
		font:SetText(tostring(d))
		digitWidth = math.max(digitWidth, font:GetStringWidth())
	end
	font:SetText(":")
	local colonWidth = font:GetStringWidth() + 2
	font:SetText("~")
	display.tildeWidth = font:GetStringWidth()
	font:SetText("")
	-- Font not ready yet: use a sane width and measure again on the next update.
	if digitWidth <= 0 then
		digitWidth = 8
		colonWidth = 5
		display.needsLayout = true
	else
		display.needsLayout = nil
	end
	digitWidth = math.ceil(digitWidth)

	local total = digitWidth * 4 + colonWidth
	local x = -total / 2
	for i = 1, CELL_CHARS do
		local cell = display.Cells[i]
		local w = (i == 3) and colonWidth or digitWidth
		cell:ClearAllPoints()
		cell:SetWidth(w)
		cell:SetPoint("LEFT", display, "CENTER", x, 0)
		x = x + w
	end
	display.Prefix:ClearAllPoints()
	display.Prefix:SetPoint("RIGHT", display.Cells[1], "LEFT", -1, 0)
end

-- Builds the fixed-width text on any parent frame. Returns the holder.
function module:CreateDisplay(parent, fontObject)
	local display = CreateFrame("Frame", nil, parent)
	display:SetAllPoints()
	display.Measure = display:CreateFontString(nil, "ARTWORK", fontObject)
	-- Kept invisible rather than hidden so it can still be measured.
	display.Measure:SetAlpha(0)
	display.Cells = {}
	for i = 1, CELL_CHARS do
		local cell = display:CreateFontString(nil, "OVERLAY", fontObject)
		cell:SetJustifyH("CENTER")
		display.Cells[i] = cell
	end
	display.Prefix = display:CreateFontString(nil, "OVERLAY", fontObject)
	display.Prefix:SetJustifyH("RIGHT")
	layoutCells(display)
	return display
end

function module:SetDisplayText(display, seconds, partial)
	if display.needsLayout then
		layoutCells(display)
	end
	local text = self:FormatTime(seconds)
	for i = 1, CELL_CHARS do
		display.Cells[i]:SetText(text:sub(i, i))
	end
	display.Prefix:SetText(partial and "~" or "")
end

function module:SetDisplayColor(display, r, g, b)
	for i = 1, CELL_CHARS do
		display.Cells[i]:SetTextColor(r, g, b)
	end
	display.Prefix:SetTextColor(r, g, b)
end

function module:UpdateDisplay()
	local btn = self.Button
	if not (btn and btn.Display) then
		return
	end
	local elapsed = self:GetElapsed()
	self:SetDisplayText(btn.Display, elapsed or 0, self:IsPartial())
	if session and session.elapsed then
		-- Frozen at the end of the battle.
		self:SetDisplayColor(btn.Display, 0.6, 0.85, 1)
	else
		self:SetDisplayColor(btn.Display, 1, 0.82, 0)
	end
end

-- Ticks only while a battle is running; the button may not exist yet.
function module:StartDriver()
	if not self.driver then
		self.driver = CreateFrame("Frame")
		self.driver.wait = 0
		self.driver:SetScript("OnUpdate", function(frame, elapsed)
			frame.wait = frame.wait - elapsed
			if frame.wait > 0 then
				return
			end
			frame.wait = 0.2
			if not module:IsRunning() then
				frame:Hide()
			end
			module:UpdateDisplay()
		end)
	end
	self.driver.wait = 0
	self.driver:Show()
end

function module:ShowButtonTooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	GameTooltip:SetText("Battle time", 1, 1, 1)
	if self:IsPartial() then
		GameTooltip:AddLine("Started before Fight Club loaded; this battle's time won't be saved.", 0.7, 0.7, 0.7, true)
	end
	local teamID = session and session.teamID
	local npcID = session and session.npcID
	if teamID then
		local team = ns.savedTeams[teamID]
		GameTooltip:AddLine(" ")
		if npcID then
			local name = ns.targetInfo and ns.targetInfo:GetNpcName(npcID) or ("NPC " .. npcID)
			GameTooltip:AddLine(format("%s vs %s", team and team.name or teamID, name), 1, 0.82, 0, true)
			self:AddTargetTooltipLines(GameTooltip, teamID, npcID)
		else
			GameTooltip:AddLine(team and team.name or teamID, 1, 0.82, 0, true)
			if not self:AddTeamTooltipLines(GameTooltip, teamID) then
				GameTooltip:AddLine("No battles recorded for this team yet.", 0.6, 0.6, 0.6, true)
			end
		end
	elseif ns.settings.trackWinRecord ~= false then
		GameTooltip:AddLine("Times are saved when a Fight Club team is loaded.", 0.6, 0.6, 0.6, true)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Click to open Battle Data (teams, rounds, combat log).", 0.55, 0.8, 1, true)
	GameTooltip:Show()
end

--[[ Events ]]

ns.events:Register(module, "PLAYER_LOGIN", function(self)
	if C_PetBattles.IsInBattle() then
		restoreSession()
	else
		ns.settings.battleSession = nil
	end

	ns.events:Register(self, "PET_BATTLE_OPENING_START", function()
		startSession(false)
	end)
	ns.events:Register(self, "FIGHTCLUB_BATTLE_RESULT", function(_, teamID, result)
		if session and (session.teamID == nil or session.teamID == teamID) then
			session.teamID = teamID
			session.result = result
			-- PET_BATTLE_OVER may already have frozen the clock.
			commit()
		end
	end)
	ns.events:Register(self, "PET_BATTLE_OVER", function()
		finish()
	end)
	ns.events:Register(self, "PET_BATTLE_CLOSE", function()
		finish()
		ns.settings.battleSession = nil
	end)
end)
