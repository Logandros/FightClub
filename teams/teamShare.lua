local _, ns = ...

-- Send a team to another Fight Club user, by character name (addon whisper) or
-- by Battle.net friend (BattleTag, while they're in World of Warcraft). The
-- receiver is asked before anything is imported.
ns.teamShare = {}
local module = ns.teamShare

local PREFIX = "FightClubTeam"
local CHUNK = 230
local MAX_CHUNKS = 40
local SEND_GAP = 0.15
local INCOMPLETE_TIMEOUT = 30

local function chat(text)
	print(ns.constants.CHAT_PREFIX .. " " .. text)
end

local function sendOK(result)
	-- Older clients return a boolean, newer ones an Enum.SendAddonMessageResult.
	return result == nil or result == true or result == 0
end

-- Battle.net friend in World of Warcraft whose BattleTag (with or without #1234) matches.
local function findBattleNetFriend(name)
	if not (BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo) then
		return nil
	end
	local want = name:lower()
	local numFriends = BNGetNumFriends() or 0
	for i = 1, numFriends do
		local account = C_BattleNet.GetFriendAccountInfo(i)
		local tag = account and type(account.battleTag) == "string" and account.battleTag:lower()
		if tag and (tag == want or tag:match("^([^#]+)") == want) then
			local game = account.gameAccountInfo
			if game and game.isOnline and game.clientProgram == BNET_CLIENT_WOW and game.gameAccountID then
				return game.gameAccountID, account.battleTag
			end
			return false, account.battleTag
		end
	end
	return nil
end

local function sendChunks(payload, sendOne)
	local id = format("%04x", math.random(0, 0xffff))
	local total = math.ceil(#payload / CHUNK)
	if total > MAX_CHUNKS then
		return false, "That team is too long to send."
	end
	for index = 1, total do
		local piece = payload:sub((index - 1) * CHUNK + 1, index * CHUNK)
		local message = format("%s:%d:%d:%s", id, index, total, piece)
		C_Timer.After((index - 1) * SEND_GAP, function()
			sendOne(message)
		end)
	end
	return true
end

function module:Send(teamID, target)
	local team = teamID and ns.savedTeams[teamID]
	local payload = team and ns.teamStrings:ExportTeam(teamID)
	target = target and target:match("^%s*(.-)%s*$") or ""
	if not payload or target == "" then
		return
	end
	local gameAccountID, battleTag = findBattleNetFriend(target)
	local ok, err
	if gameAccountID then
		ok, err = sendChunks(payload, function(message)
			BNSendGameData(gameAccountID, PREFIX, message)
		end)
		target = battleTag
	elseif gameAccountID == false then
		chat(format("%s isn't in World of Warcraft right now.", battleTag))
		return
	else
		local failed = false
		ok, err = sendChunks(payload, function(message)
			if failed then
				return
			end
			if not sendOK(C_ChatInfo.SendAddonMessage(PREFIX, message, "WHISPER", target)) then
				failed = true
				chat(format("Couldn't send to %s. Addon messages may be blocked here.", target))
			end
		end)
	end
	if ok then
		chat(format("Sent |cffffffff%s|r to %s. They need Fight Club to receive it.", team.name or "team", target))
	else
		chat(err)
	end
end

function module:PromptSend(teamID)
	local team = teamID and ns.savedTeams[teamID]
	if not team then
		return
	end
	StaticPopup_Show("FIGHTCLUB_SEND_TEAM", team.name or "team", nil, teamID)
end

-- Receiving -----------------------------------------------------------------

local partial = {}
local pending = {}

local function senderLabel(channel, sender)
	if channel == "BN" then
		local ok, info = pcall(C_BattleNet.GetGameAccountInfoByID, sender)
		if ok and info and info.characterName then
			return info.characterName
		end
		return "A Battle.net friend"
	end
	return Ambiguate(sender, "none")
end

local function showNext()
	if StaticPopup_Visible("FIGHTCLUB_RECEIVE_TEAM") or #pending == 0 then
		return
	end
	local entry = table.remove(pending, 1)
	StaticPopup_Show("FIGHTCLUB_RECEIVE_TEAM", entry.from, entry.name, entry)
end

local function received(payload, from)
	if ns.settings.acceptSharedTeams == false then
		return
	end
	local _, numTeams = ns.teamStrings:Analyze(payload)
	local name = payload:match("^%s*([^\n:]+):")
	if (numTeams or 0) < 1 or not name or #pending >= 5 then
		return
	end
	pending[#pending + 1] = { payload = payload, from = from, name = name }
	if InCombatLockdown() then
		chat(format("%s sent you a team. You'll be asked after combat.", from))
		return
	end
	showNext()
end

local function onMessage(channel, text, sender)
	local id, index, total, piece = text:match("^(%x+):(%d+):(%d+):(.*)$")
	index, total = tonumber(index), tonumber(total)
	if not id or not index or not total or total < 1 or total > MAX_CHUNKS or index > total then
		return
	end
	local key = tostring(sender) .. ":" .. id
	local entry = partial[key]
	if not entry then
		entry = { pieces = {}, count = 0, total = total, started = GetTime() }
		partial[key] = entry
	end
	if not entry.pieces[index] then
		entry.pieces[index] = piece
		entry.count = entry.count + 1
	end
	if entry.count >= entry.total then
		partial[key] = nil
		received(table.concat(entry.pieces), senderLabel(channel, sender))
	end
	-- Drop sends that never finished.
	local now = GetTime()
	for otherKey, other in pairs(partial) do
		if now - other.started > INCOMPLETE_TIMEOUT then
			partial[otherKey] = nil
		end
	end
end

ns.events:Register(module, "PLAYER_LOGIN", function()
	C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end)

ns.events:Register(module, "CHAT_MSG_ADDON", function(_, prefix, text, channel, sender)
	if prefix ~= PREFIX or channel ~= "WHISPER" then
		return
	end
	if issecretvalue and (issecretvalue(text) or issecretvalue(sender)) then
		return
	end
	onMessage(channel, text, sender)
end)

ns.events:Register(module, "BN_CHAT_MSG_ADDON", function(_, prefix, text, _, senderID)
	if prefix ~= PREFIX then
		return
	end
	if issecretvalue and (issecretvalue(text) or issecretvalue(senderID)) then
		return
	end
	onMessage("BN", text, senderID)
end)

ns.events:Register(module, "PLAYER_REGEN_ENABLED", function()
	showNext()
end)

local function importShared(entry)
	local result = ns.teamStrings:Import(entry.payload, { conflictMode = "both" })
	local teamID = result and result.teamIDs and result.teamIDs[1]
	if not teamID then
		chat("That team couldn't be imported.")
		return
	end
	chat(format("Imported |cffffffff%s|r from %s.", ns.savedTeams[teamID].name or entry.name, entry.from))
	local _, problems = ns.importCheck:CheckTeam(teamID)
	if problems > 0 then
		ns.importCheck:ShowForTeam(teamID)
	end
end

StaticPopupDialogs["FIGHTCLUB_SEND_TEAM"] = {
	text = "Send |cffffd100%s|r to which player?\n\nType a character name (Name-Realm for other realms) or a Battle.net friend's BattleTag.",
	button1 = SEND_LABEL or "Send",
	button2 = CANCEL,
	hasEditBox = true,
	maxLetters = 64,
	OnShow = function(dialog)
		local box = dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox
		if box then
			local name = UnitIsPlayer("target") and not UnitIsUnit("target", "player") and GetUnitName("target", true)
			box:SetText(type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name or "")
			box:HighlightText()
		end
	end,
	OnAccept = function(dialog, teamID)
		local box = dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox
		module:Send(teamID, box and box:GetText() or "")
	end,
	EditBoxOnEnterPressed = function(editBox, teamID)
		module:Send(teamID, editBox:GetText() or "")
		editBox:GetParent():Hide()
	end,
	EditBoxOnEscapePressed = function(editBox)
		editBox:GetParent():Hide()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

StaticPopupDialogs["FIGHTCLUB_RECEIVE_TEAM"] = {
	text = "%s sent you the team |cffffd100%s|r.\n\nImport it into your teams?",
	button1 = "Import",
	button2 = "No Thanks",
	OnAccept = function(_, entry)
		importShared(entry)
	end,
	OnHide = function()
		C_Timer.After(0.2, showNext)
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}
