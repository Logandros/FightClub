local _, ns = ...
local C = ns.constants

--[[
	/fc trace: a rolling log of team loading, target prompts and leveling picks,
	so a player can copy exactly why a team did or didn't load into a bug report.
	Always recording; kept in memory only (cleared on /reload).
]]

ns.trace = {}

local MAX_LINES = 300
local lines = {}
local first = 1 -- ring buffer start
local count = 0
local lastText, lastIndex, repeats

local function stamp()
	local t = GetTime() or 0
	return format("%s.%d", date("%H:%M:%S"), math.floor((t % 1) * 10))
end

local function store(text)
	if count < MAX_LINES then
		count = count + 1
		lines[count] = text
		return count
	end
	lines[first] = text
	local index = first
	first = first % MAX_LINES + 1
	return index
end

-- ns.trace:Add("Loading %s", name). Repeated identical lines fold into one with a count.
function ns.trace:Add(fmt, ...)
	local ok, text = pcall(format, fmt, ...)
	if not ok then
		text = tostring(fmt)
	end
	if text == lastText and lastIndex and lines[lastIndex] then
		repeats = repeats + 1
		lines[lastIndex] = format("%s  %s  (x%d)", stamp(), text, repeats)
		return
	end
	lastText = text
	repeats = 1
	lastIndex = store(format("%s  %s", stamp(), text))
end

function ns.trace:Clear()
	wipe(lines)
	first, count = 1, 0
	lastText, lastIndex, repeats = nil, nil, nil
end

function ns.trace:GetLines()
	local out = {}
	-- Oldest first: once full, the ring starts at "first".
	for i = 0, count - 1 do
		out[#out + 1] = lines[(first - 1 + i) % MAX_LINES + 1]
	end
	return out
end

-- Short label for a pet ID, species ID or special slot.
function ns.trace:Pet(petID)
	if petID == nil then
		return "none"
	end
	if ns.tags and ns.tags.IsSpecial then
		local special = ns.tags:IsSpecial(petID)
		if special then
			return special
		end
	end
	local info = ns.petInfo and ns.petInfo:Get(petID)
	if info and info.valid and info.name then
		if info.isOwned then
			return format("%s (L%d)", info.name, info.level or 0)
		end
		return info.name .. " (not owned)"
	end
	return tostring(petID)
end

function ns.trace:Team(teamID)
	local team = teamID and ns.savedTeams and ns.savedTeams[teamID]
	if team and team.name then
		return format("%s [%s]", team.name, teamID)
	end
	return tostring(teamID)
end

function ns.trace:Npc(npcID)
	if not npcID then
		return "none"
	end
	local name = ns.targetInfo and ns.targetInfo.GetNpcName and ns.targetInfo:GetNpcName(npcID)
	return format("%s [%s]", name or "?", tostring(npcID))
end

local function header()
	local s = ns.settings
	local out = {}
	local build, _, _, interface = GetBuildInfo()
	out[#out + 1] = format("Fight Club %s trace  |  game %s (%s)  |  %s", ns.version or "?", build or "?", tostring(interface), date("%Y-%m-%d %H:%M"))
	out[#out + 1] = format("Loaded team: %s", s.currentTeamID and ns.trace:Team(s.currentTeamID) or "none")
	for slot = 1, 3 do
		local ok, petID = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
		out[#out + 1] = format("  Slot %d: %s", slot, ok and ns.trace:Pet(petID) or "?")
	end
	out[#out + 1] = format("Target: interact=%s  mouseover=%s  current=%s",
		tostring(s.interactMode), tostring(s.mouseoverInteractMode),
		ns.trace:Npc(ns.targetInfo and ns.targetInfo.currentTarget))
	out[#out + 1] = format("Loading: healthiest=%s  substitutes=%s  companion=%s  queue=%d  locked=%s",
		tostring(s.loadHealthiest), tostring(s.substituteMissing ~= false), tostring(s.companionOnLoad or "game"),
		ns.queue and ns.queue:GetCount() or 0,
		ns.queue and ns.queue.GetLockedPetID and ns.trace:Pet(ns.queue:GetLockedPetID()) or "none")
	out[#out + 1] = format("Pet Battle Scripts: %s  |  Rematch loaded: %s",
		ns.pbs and ns.pbs.IsAvailable and (ns.pbs:IsAvailable() and "yes" or "no") or "no",
		C_AddOns.IsAddOnLoaded("Rematch") and "yes" or "no")
	out[#out + 1] = ""
	return out
end

function ns.trace:BuildText()
	local out = header()
	local logged = self:GetLines()
	if #logged == 0 then
		out[#out + 1] = "(nothing logged yet: target a trainer or load a team, then run /fc trace again)"
	end
	for i = 1, #logged do
		out[#out + 1] = logged[i]
	end
	return table.concat(out, "\n")
end

function ns.trace:Show()
	if ns.rematchMigrate and ns.rematchMigrate.ShowExportDialog then
		ns.rematchMigrate:ShowExportDialog(self:BuildText(), "Trace ready: Ctrl+C to copy, then paste it into your bug report.", "Fight Club Trace")
	else
		print(C.CHAT_PREFIX .. " Trace window unavailable.")
	end
end
