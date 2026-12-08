--[[
	Battle data log — copyable team + round snapshots for debugging / sharing.

	/fc battledata        open last finished battle
	/fc battledata live   open current in-progress recording
]]

local _, ns = ...
local C = ns.constants

ns.battleData = ns.battleData or {}
local module = ns.battleData

local ALLY = Enum.BattlePetOwner.Ally
local ENEMY = Enum.BattlePetOwner.Enemy

local current
local lastBattle
local exportFrame

local PET_TYPE_NAMES = {
	[1] = "Humanoid",
	[2] = "Dragonkin",
	[3] = "Flying",
	[4] = "Undead",
	[5] = "Critter",
	[6] = "Magic",
	[7] = "Elemental",
	[8] = "Beast",
	[9] = "Aquatic",
	[10] = "Mechanical",
}

local function safeCall(func, ...)
	if type(func) ~= "function" then
		return nil
	end
	local ok, a, b, c, d, e = pcall(func, ...)
	if not ok then
		return nil
	end
	return a, b, c, d, e
end

local function petTypeName(petType)
	return PET_TYPE_NAMES[petType] or tostring(petType or "?")
end

local function getPet(owner, petIndex)
	local name = safeCall(C_PetBattles.GetName, owner, petIndex) or "?"
	local speciesID = safeCall(C_PetBattles.GetPetSpeciesID, owner, petIndex)
	local level = safeCall(C_PetBattles.GetLevel, owner, petIndex) or "?"
	local health = safeCall(C_PetBattles.GetHealth, owner, petIndex) or "?"
	local maxHealth = safeCall(C_PetBattles.GetMaxHealth, owner, petIndex) or "?"
	local power = safeCall(C_PetBattles.GetPower, owner, petIndex) or "?"
	local speed = safeCall(C_PetBattles.GetSpeed, owner, petIndex) or "?"
	local petType = safeCall(C_PetBattles.GetPetType, owner, petIndex)

	local pet = {
		index = petIndex,
		name = name,
		speciesID = speciesID,
		level = level,
		health = health,
		maxHealth = maxHealth,
		power = power,
		speed = speed,
		petType = petType,
		abilities = {},
	}
	for slot = 1, 3 do
		local id, abilityName, _, maxCooldown, _, _, abilityType =
			safeCall(C_PetBattles.GetAbilityInfo, owner, petIndex, slot)
		pet.abilities[slot] = {
			id = id,
			name = abilityName or "?",
			cooldown = maxCooldown or 0,
			type = abilityType,
		}
	end
	return pet
end

local function getTeam(owner)
	local team = {}
	local count = safeCall(C_PetBattles.GetNumPets, owner) or 3
	if type(count) ~= "number" or count < 1 then
		count = 3
	end
	for i = 1, count do
		team[i] = getPet(owner, i)
	end
	return team
end

local function snapshotTeam(owner)
	local result = {}
	local active = safeCall(C_PetBattles.GetActivePet, owner) or 0
	local count = safeCall(C_PetBattles.GetNumPets, owner) or 3
	if type(count) ~= "number" or count < 1 then
		count = 3
	end
	for i = 1, count do
		result[i] = {
			health = safeCall(C_PetBattles.GetHealth, owner, i) or "?",
			maxHealth = safeCall(C_PetBattles.GetMaxHealth, owner, i) or "?",
			active = i == active,
		}
	end
	return result
end

local function takeSnapshot(label)
	if not current then
		return
	end
	current.snapshots[#current.snapshots + 1] = {
		round = current.round or 0,
		label = label or "snapshot",
		ally = snapshotTeam(ALLY),
		enemy = snapshotTeam(ENEMY),
	}
end

local function cleanCombatLog(message)
	if type(message) ~= "string" then
		return nil
	end
	local text = message
	text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
	text = text:gsub("|r", "")
	text = text:gsub("|HbattlePetAbil:(%d+):[^|]*|h%[?([^%]|]+)%]?|h", "%2 [abilityID=%1]")
	text = text:gsub("|HbattlePetAbil:(%d+)[^|]*|h([^|]+)|h", "%2 [abilityID=%1]")
	text = text:gsub("|Hbattlepet:[^|]*|h([^|]+)|h", "%1")
	text = text:gsub("|T[^|]+|t", "")
	return text
end

local function parseRound(message)
	if type(message) ~= "string" or not PET_BATTLE_COMBAT_LOG_NEW_ROUND then
		return nil
	end
	local pattern = PET_BATTLE_COMBAT_LOG_NEW_ROUND
		:gsub("([%(%)%.%+%-%*%?%[%]%^%$%%])", "%%%1")
		:gsub("%%%%d", "(%%d+)")
	return tonumber(message:match(pattern))
end

local function startBattle()
	local teamID = ns.settings and ns.settings.currentTeamID
	local team = teamID and ns.savedTeams and ns.savedTeams[teamID]
	current = {
		started = date("%Y-%m-%d %H:%M:%S"),
		round = 0,
		fcTeamID = teamID,
		fcTeamName = team and team.name,
		allyTeam = getTeam(ALLY),
		enemyTeam = getTeam(ENEMY),
		logs = {},
		snapshots = {},
		result = "UNKNOWN",
	}
	takeSnapshot("BATTLE START")
end

local function finishBattle()
	if not current then
		return
	end
	takeSnapshot("BATTLE END")
	local winner = safeCall(C_PetBattles.GetWinner)
	if winner == ALLY then
		current.result = "WIN"
	elseif winner == ENEMY then
		current.result = "LOSS"
	end
	current.finished = date("%Y-%m-%d %H:%M:%S")
	lastBattle = current
	current = nil
end

local function appendCombatLog(message)
	if not current then
		return
	end
	local clean = cleanCombatLog(message)
	if not clean then
		return
	end
	local round = parseRound(message)
	if round then
		current.round = round
		takeSnapshot("ROUND " .. round .. " START")
	end
	current.logs[#current.logs + 1] = {
		round = current.round or 0,
		text = clean,
	}
end

local function petLine(prefix, pet)
	local lines = {}
	lines[#lines + 1] = format(
		"%s#%d %s | SpeciesID: %s | Family: %s | Level: %s | HP: %s/%s | Power: %s | Speed: %s",
		prefix,
		pet.index,
		tostring(pet.name),
		tostring(pet.speciesID or "?"),
		petTypeName(pet.petType),
		tostring(pet.level),
		tostring(pet.health),
		tostring(pet.maxHealth),
		tostring(pet.power),
		tostring(pet.speed)
	)
	for slot = 1, 3 do
		local a = pet.abilities[slot]
		lines[#lines + 1] = format(
			"    Ability %d: %s | ID: %s | Family: %s | Cooldown: %s",
			slot,
			tostring(a.name or "?"),
			tostring(a.id or "?"),
			petTypeName(a.type),
			tostring(a.cooldown or 0)
		)
	end
	return table.concat(lines, "\n")
end

local function snapshotPetState(team, originalTeam)
	local parts = {}
	for i, state in ipairs(team or {}) do
		local pet = originalTeam and originalTeam[i]
		local name = pet and pet.name or ("Pet " .. i)
		parts[#parts + 1] = format(
			"%s#%d %s: %s/%s%s",
			state.active and "*" or " ",
			i,
			tostring(name),
			tostring(state.health),
			tostring(state.maxHealth),
			state.active and " [ACTIVE]" or ""
		)
	end
	return table.concat(parts, " | ")
end

function module:BuildExport(data)
	if not data then
		return "No pet battle has been recorded yet."
	end
	local out = {}
	out[#out + 1] = "=== FIGHT CLUB BATTLE DATA ==="
	out[#out + 1] = "Started: " .. tostring(data.started or "?")
	out[#out + 1] = "Finished: " .. tostring(data.finished or "(battle still active)")
	out[#out + 1] = "Result: " .. tostring(data.result or "?")
	if data.fcTeamName or data.fcTeamID then
		out[#out + 1] = format("Fight Club team: %s (%s)", tostring(data.fcTeamName or "?"), tostring(data.fcTeamID or "?"))
	end
	out[#out + 1] = ""
	out[#out + 1] = "--- ALLY TEAM ---"
	for _, pet in ipairs(data.allyTeam or {}) do
		out[#out + 1] = petLine("Ally", pet)
	end
	out[#out + 1] = ""
	out[#out + 1] = "--- ENEMY TEAM ---"
	for _, pet in ipairs(data.enemyTeam or {}) do
		out[#out + 1] = petLine("Enemy", pet)
	end
	out[#out + 1] = ""
	out[#out + 1] = "--- SNAPSHOTS ---"
	for _, snap in ipairs(data.snapshots or {}) do
		out[#out + 1] = format("[%s] Round %s", tostring(snap.label), tostring(snap.round))
		out[#out + 1] = "  Ally:  " .. snapshotPetState(snap.ally, data.allyTeam)
		out[#out + 1] = "  Enemy: " .. snapshotPetState(snap.enemy, data.enemyTeam)
	end
	out[#out + 1] = ""
	out[#out + 1] = "--- COMBAT LOG ---"
	for _, entry in ipairs(data.logs or {}) do
		out[#out + 1] = format("R%d: %s", entry.round or 0, entry.text or "")
	end
	return table.concat(out, "\n")
end

function module:GetLive()
	return current
end

function module:GetLast()
	return lastBattle
end

local function ensureExportFrame()
	if exportFrame then
		return exportFrame
	end
	local frame = CreateFrame("Frame", "FightClubBattleDataFrame", UIParent, "BackdropTemplate")
	frame:SetSize(560, 420)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 12,
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	frame:SetBackdropColor(0.05, 0.05, 0.08, 0.97)
	frame:SetBackdropBorderColor(0.7, 0.7, 0.7, 1)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:Hide()
	tinsert(UISpecialFrames, "FightClubBattleDataFrame")

	frame.Title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	frame.Title:SetPoint("TOPLEFT", 14, -12)
	frame.Title:SetText("Fight Club Battle Data")

	frame.Close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.Close:SetPoint("TOPRIGHT", 2, 2)

	local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 14, -36)
	scroll:SetPoint("BOTTOMRIGHT", -34, 44)

	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetFontObject(GameFontHighlightSmall)
	edit:SetWidth(500)
	edit:SetAutoFocus(false)
	edit:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
		frame:Hide()
	end)
	scroll:SetScrollChild(edit)
	frame.EditBox = edit

	frame.CopyHint = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	frame.CopyHint:SetPoint("BOTTOMLEFT", 14, 16)
	frame.CopyHint:SetText("Ctrl+C to copy")

	exportFrame = frame
	return frame
end

function module:ShowExport(data)
	local frame = ensureExportFrame()
	-- Second click on the Battle Data button toggles the window closed (like Notes).
	if frame:IsShown() then
		frame:Hide()
		return
	end
	local text = self:BuildExport(data)
	frame.EditBox:SetText(text)
	frame.EditBox:HighlightText()
	frame.EditBox:SetFocus()
	frame:Show()
	frame:Raise()
end

function module:ShowLast()
	self:ShowExport(lastBattle or current)
end

function module:ShowLive()
	self:ShowExport(current or lastBattle)
end

function module:SetupButton()
	if self.Button or not PetBattleFrame or not PetBattleFrame.BottomFrame then
		return
	end
	local btn = CreateFrame("Button", "FightClubBattleDataButton", UIParent)
	if ns.battle and ns.battle.StyleMicroUtilityButton then
		ns.battle:StyleMicroUtilityButton(btn, "Interface\\AddOns\\FightClub\\media\\battledataicon")
	else
		btn:SetSize(22, 22)
		btn.Icon = btn:CreateTexture(nil, "ARTWORK")
		btn.Icon:SetAllPoints()
		btn.Icon:SetTexture("Interface\\AddOns\\FightClub\\media\\battledataicon")
	end
	btn:Hide()

	btn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Battle Data", 1, 1, 1)
		GameTooltip:AddLine("Open a copyable log of this battle (teams, rounds, combat text).", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", GameTooltip_Hide)
	btn:SetScript("OnClick", function()
		if current then
			module:ShowLive()
		else
			module:ShowLast()
		end
	end)

	self.Button = btn
	if ns.battle and ns.battle.LayoutMicroButtons then
		ns.battle:LayoutMicroButtons()
	end
end

ns.events:Register(module, "PLAYER_LOGIN", function(self)
	ns.events:Register(self, "PET_BATTLE_OPENING_START", function()
		startBattle()
		C_Timer.After(0, function()
			if ns.battle and ns.battle.SetupNotesButton then
				ns.battle:SetupNotesButton()
			end
			self:SetupButton()
			if ns.battle and ns.battle.LayoutMicroButtons then
				ns.battle:LayoutMicroButtons()
			end
		end)
	end)
	ns.events:Register(self, "PET_BATTLE_CLOSE", function()
		-- FINAL_ROUND usually fires first; CLOSE is a safety net.
		if current then
			finishBattle()
		end
	end)
	ns.events:Register(self, "PET_BATTLE_FINAL_ROUND", function()
		if current then
			finishBattle()
		end
	end)
	ns.events:Register(self, "CHAT_MSG_PET_BATTLE_COMBAT_LOG", function(_, message)
		appendCombatLog(message)
	end)
end)
