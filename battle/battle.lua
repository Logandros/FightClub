local _, ns = ...

-- Battle chrome helpers (notes button, battle timer strip). Autobattle remains owned by
-- Pet Battle Scripts (tdBattlePetScriptAutoButton); see battle/pbsPlugin.lua
-- for Fight Club script keying only.

ns.battle = {}

local battle = ns.battle

local function isUserTeam(teamID)
	return type(teamID) == "string" and teamID:find("^team:") and ns.savedTeams[teamID] ~= nil
end

local function teamHasNotes(teamID)
	local team = teamID and ns.savedTeams[teamID]
	return team and type(team.notes) == "string" and team.notes ~= ""
end

function battle:UpdateNotesButton()
	local btn = self.NotesButton
	if not btn then
		return
	end

	local teamID = ns.settings.currentTeamID
	if isUserTeam(teamID) then
		btn:Enable()
		btn.Icon:SetDesaturated(false)
		if teamHasNotes(teamID) then
			btn.Icon:SetVertexColor(1, 0.82, 0)
		else
			btn.Icon:SetVertexColor(0.85, 0.85, 0.85)
		end
	else
		btn:Disable()
		btn.Icon:SetDesaturated(true)
		btn.Icon:SetVertexColor(0.5, 0.5, 0.5)
	end
end

-- Utility strip: [Notes][03:27] on the wood rail left of Pass, built from the
-- same red panel buttons as Pass and Auto so it reads as part of the bar.
-- Clicking the timer opens Battle Data.
local STRIP_HEIGHT = 22
local NOTES_WIDTH = 30
local TIMER_WIDTH = 66
local STRIP_GAP = 2
local STRIP_PAD = 3

local function makePanelButton(parent, name, width)
	local btn = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
	btn:SetSize(width, STRIP_HEIGHT)
	btn:RegisterForClicks("LeftButtonUp")
	btn:SetMotionScriptsWhileDisabled(true)
	if btn.Text then
		btn.Text:SetText("")
	end
	return btn
end

function battle:EnsureStrip()
	if self.Strip then
		return self.Strip
	end
	local bottom = PetBattleFrame and PetBattleFrame.BottomFrame
	if not bottom then
		return nil
	end

	local strip = CreateFrame("Frame", "FightClubBattleStrip", bottom, "BackdropTemplate")
	strip:SetSize(NOTES_WIDTH + TIMER_WIDTH + STRIP_GAP + STRIP_PAD * 2, STRIP_HEIGHT + STRIP_PAD * 2)
	strip:SetFrameLevel(bottom:GetFrameLevel() + 20)
	-- Dark recess like the plaques behind Pass and Auto.
	strip:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
	})
	strip:SetBackdropColor(0.06, 0.03, 0.02, 0.9)
	strip:SetBackdropBorderColor(0.32, 0.22, 0.1, 1)
	strip:Hide()

	-- Notes
	local notes = makePanelButton(strip, "FightClubNotesMicroButton", NOTES_WIDTH)
	notes:SetPoint("LEFT", strip, "LEFT", STRIP_PAD, 0)
	notes.Icon = notes:CreateTexture(nil, "OVERLAY")
	notes.Icon:SetSize(16, 16)
	notes.Icon:SetPoint("CENTER", 0, 0)
	notes.Icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
	notes.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	notes:SetScript("OnEnter", function(btn)
		GameTooltip:SetOwner(btn, "ANCHOR_TOP")
		local teamID = ns.settings.currentTeamID
		GameTooltip:SetText("Team notes", 1, 1, 1)
		if isUserTeam(teamID) then
			local team = ns.savedTeams[teamID]
			GameTooltip:AddLine(team and team.name or teamID, 0.9, 0.9, 0.9)
			if teamHasNotes(teamID) then
				GameTooltip:AddLine("Click to view or edit this team's notes.", 0.7, 0.7, 0.7, true)
			else
				GameTooltip:AddLine("Click to add notes to this team.", 0.7, 0.7, 0.7, true)
			end
		else
			GameTooltip:AddLine("Load a Fight Club team to use notes.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:Show()
	end)
	notes:SetScript("OnLeave", GameTooltip_Hide)
	notes:SetScript("OnClick", function(btn)
		local teamID = ns.settings.currentTeamID
		if not isUserTeam(teamID) then
			return
		end
		local team = ns.savedTeams[teamID]
		ns.notes:ShowTeamEditor(teamID, team and team.name, btn)
	end)
	notes:SetScript("OnShow", function()
		battle:UpdateNotesButton()
	end)
	self.NotesButton = notes

	-- Timer (also the Battle Data button)
	local timer = makePanelButton(strip, "FightClubBattleTimerButton", TIMER_WIDTH)
	timer:SetPoint("LEFT", notes, "RIGHT", STRIP_GAP, 0)
	timer.Display = ns.battleTimer:CreateDisplay(timer, "GameFontNormal")
	timer:SetScript("OnEnter", function(btn)
		ns.battleTimer:ShowButtonTooltip(btn)
	end)
	timer:SetScript("OnLeave", GameTooltip_Hide)
	timer:SetScript("OnClick", function()
		if ns.battleData then
			if C_PetBattles.IsInBattle() and ns.battleData:GetLive() then
				ns.battleData:ShowLive()
			else
				ns.battleData:ShowLast()
			end
		end
	end)
	ns.battleTimer.Button = timer
	ns.battleTimer:UpdateDisplay()

	if PetBattleFrame_UpdatePassButtonAndTimer then
		hooksecurefunc("PetBattleFrame_UpdatePassButtonAndTimer", function()
			battle:LayoutStrip()
		end)
	end

	self.Strip = strip
	self:UpdateNotesButton()
	return strip
end

-- Right strip: [key][queue count] on the rail right of Auto, mirroring the left
-- strip. The key cell shows and changes the Autobattle key; the queue cell shows
-- how many pets are left in the leveling queue.
local QUEUE_WIDTH = 66
local QUEUE_PREVIEW = 5

local function stripBackdrop(strip)
	strip:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
	})
	strip:SetBackdropColor(0.06, 0.03, 0.02, 0.9)
	strip:SetBackdropBorderColor(0.32, 0.22, 0.1, 1)
end

local function keyLabel(key)
	if not key then
		return "|cff808080-|r"
	end
	return key
end

local function openQueue()
	if not ns.ui or not ns.ui.frame then
		return
	end
	ns.ui:Show()
	if ns.settings.minimized and ns.ui.SetMinimized then
		ns.ui:SetMinimized(false)
	end
	if ns.ui.SetPanel then
		ns.ui:SetPanel(ns.constants.PANEL_PETS)
	end
end

function battle:EnsureRightStrip()
	if self.RightStrip then
		return self.RightStrip
	end
	local bottom = PetBattleFrame and PetBattleFrame.BottomFrame
	if not bottom then
		return nil
	end

	local strip = CreateFrame("Frame", "FightClubBattleStripRight", bottom, "BackdropTemplate")
	strip:SetFrameLevel(bottom:GetFrameLevel() + 20)
	strip:SetHeight(STRIP_HEIGHT + STRIP_PAD * 2)
	stripBackdrop(strip)
	strip:Hide()

	-- Autobattle key
	local key = makePanelButton(strip, "FightClubAutobattleKeyButton", NOTES_WIDTH)
	key:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	key:SetPoint("LEFT", strip, "LEFT", STRIP_PAD, 0)
	key.Label = key:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	key.Label:SetPoint("CENTER", 0, 0)
	key:SetScript("OnEnter", function(btn)
		local current = ns.battleKeybinds:GetKey()
		GameTooltip:SetOwner(btn, "ANCHOR_TOP")
		GameTooltip:SetText("Autobattle key", 1, 1, 1)
		if current then
			GameTooltip:AddLine("Current key: |cffffffff" .. current .. "|r", 1, 0.82, 0)
			GameTooltip:AddLine("Pressing it clicks Auto.", 0.8, 0.8, 0.8, true)
		else
			GameTooltip:AddLine("No key set.", 1, 0.82, 0)
		end
		GameTooltip:AddLine("Click to change it, then press a key or scroll the mouse wheel. Right-click to clear it.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	key:SetScript("OnLeave", GameTooltip_Hide)
	key:SetScript("OnClick", function(btn, mouseButton)
		if mouseButton == "RightButton" then
			ns.battleKeybinds:SetAutobattleKey("")
		else
			ns.battleKeybinds:StartCapture(btn)
		end
	end)
	self.KeyButton = key

	-- Leveling queue count
	local queue = makePanelButton(strip, "FightClubQueueCountButton", QUEUE_WIDTH)
	queue.Icon = queue:CreateTexture(nil, "OVERLAY")
	queue.Icon:SetSize(14, 14)
	queue.Icon:SetPoint("LEFT", 10, 0)
	queue.Icon:SetTexture("Interface\\AddOns\\FightClub\\media\\levelingstat")
	queue.Count = queue:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	queue.Count:SetPoint("LEFT", queue.Icon, "RIGHT", 4, 0)
	queue.Count:SetPoint("RIGHT", -8, 0)
	queue.Count:SetJustifyH("CENTER")
	queue:SetScript("OnEnter", function(btn)
		local list = ns.queue:GetQueue()
		GameTooltip:SetOwner(btn, "ANCHOR_TOP")
		GameTooltip:SetText("Leveling queue", 1, 1, 1)
		if #list == 0 then
			GameTooltip:AddLine("No pets in the queue.", 0.8, 0.8, 0.8)
		else
			GameTooltip:AddLine(format("%d pet%s left to level", #list, #list == 1 and "" or "s"), 1, 0.82, 0)
			for i = 1, math.min(QUEUE_PREVIEW, #list) do
				local info = ns.petInfo:Get(list[i])
				if info and info.valid then
					GameTooltip:AddDoubleLine(info.name or "?", "Level " .. (info.level or "?"),
						info.qualityR or 1, info.qualityG or 1, info.qualityB or 1, 0.8, 0.8, 0.8)
				end
			end
			if #list > QUEUE_PREVIEW then
				GameTooltip:AddLine(format("and %d more", #list - QUEUE_PREVIEW), 0.6, 0.6, 0.6)
			end
		end
		GameTooltip:AddLine("Click to open the queue on the Pets tab.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	queue:SetScript("OnLeave", GameTooltip_Hide)
	queue:SetScript("OnClick", openQueue)
	self.QueueButton = queue

	self.RightStrip = strip
	return strip
end

-- Key cell only when Fight Club handles the Autobattle key; it widens for long keys.
function battle:UpdateRightStrip()
	local strip = self.RightStrip
	if not strip then
		return
	end
	local key, queue = self.KeyButton, self.QueueButton
	local showKey = ns.battleKeybinds and ns.battleKeybinds:OwnsKeybind()
	key:SetShown(showKey and true or false)
	queue:ClearAllPoints()
	local width = STRIP_PAD * 2 + QUEUE_WIDTH
	if showKey then
		key.Label:SetText(keyLabel(ns.battleKeybinds:GetKey()))
		local keyWidth = math.max(NOTES_WIDTH, math.ceil(key.Label:GetStringWidth()) + 14)
		key:SetWidth(keyWidth)
		queue:SetPoint("LEFT", key, "RIGHT", STRIP_GAP, 0)
		width = width + keyWidth + STRIP_GAP
	else
		queue:SetPoint("LEFT", strip, "LEFT", STRIP_PAD, 0)
	end
	strip:SetWidth(width)
	local count = ns.queue and ns.queue:GetCount() or 0
	queue.Count:SetText(count > 0 and tostring(count) or "|cff808080-|r")
	queue.Icon:SetDesaturated(count == 0)
end

-- Left-most visible piece of the Pass area (PvP shows a turn-timer bar
-- beside Pass; PvE shows Pass alone).
local function passAreaAnchor()
	local turnTimer = PetBattleFrame.BottomFrame.TurnTimer
	local skip = turnTimer and turnTimer.SkipButton
	if not (skip and skip:IsVisible()) then
		return nil
	end
	local anchor, left = skip, skip:GetLeft()
	for _, key in ipairs({ "TimerBG", "Bar", "ArtFrame", "ArtFrame2" }) do
		local region = turnTimer[key]
		if region and region.IsVisible and region:IsVisible() and region.GetLeft then
			local l = region:GetLeft()
			if l and left and l < left then
				anchor, left = region, l
			end
		end
	end
	return anchor
end

function battle:LayoutStrip()
	local strip = self:EnsureStrip()
	if not strip then
		return
	end
	if not C_PetBattles.IsInBattle() then
		strip:Hide()
		return
	end
	strip:ClearAllPoints()
	local anchor = passAreaAnchor()
	if anchor then
		strip:SetPoint("RIGHT", anchor, "LEFT", -12, 0)
	else
		-- Pass is hidden (for example by another battle UI): sit above the bar.
		strip:SetPoint("BOTTOM", PetBattleFrame.BottomFrame, "TOP", 0, 4)
	end
	strip:Show()
	self:UpdateNotesButton()
	ns.battleTimer:UpdateDisplay()
	self:LayoutRightStrip()
end

-- Right of Auto, or of Pass when Pet Battle Scripts' Auto button isn't there.
function battle:LayoutRightStrip()
	local strip = self:EnsureRightStrip()
	if not strip then
		return
	end
	if not C_PetBattles.IsInBattle() then
		strip:Hide()
		return
	end
	strip:ClearAllPoints()
	local auto = ns.battleKeybinds and ns.battleKeybinds:GetAutoButton()
	local skip = PetBattleFrame.BottomFrame.TurnTimer and PetBattleFrame.BottomFrame.TurnTimer.SkipButton
	if auto and auto:IsVisible() then
		strip:SetPoint("LEFT", auto, "RIGHT", 12, 0)
	elseif skip and skip:IsVisible() then
		strip:SetPoint("LEFT", skip, "RIGHT", 12, 0)
	else
		strip:SetPoint("BOTTOMLEFT", self.Strip, "BOTTOMRIGHT", 8, 0)
	end
	self:UpdateRightStrip()
	strip:Show()
end

-- Kept for callers from older code paths.
function battle:LayoutMicroButtons()
	self:LayoutStrip()
end

function battle:SetupNotesButton()
	self:EnsureStrip()
end

function battle:Setup()
	if not PetBattleFrame or not PetBattleFrame.BottomFrame then
		return
	end
	self.setupDone = true
	self:EnsureStrip()
	self:LayoutStrip()
end

function battle:ADDON_LOADED(addon)
	if addon == "Blizzard_PetBattleUI" then
		self:Setup()
		ns.events:Unregister(self, "ADDON_LOADED")
	end
end

function battle:PET_BATTLE_OPENING_START()
	-- Ensure the button exists even if PetBattleUI was already loaded oddly.
	if not self.Strip then
		self.setupDone = false
		self:Setup()
	end
	self:LayoutStrip()
	-- Pass/turn-timer positions settle on the next frame.
	C_Timer.After(0, function()
		if C_PetBattles.IsInBattle() then
			battle:LayoutStrip()
		end
	end)
	self:MaybeOpenNotes()
end

-- Option: open the loaded team's notes when a trainer battle starts.
function battle:MaybeOpenNotes()
	if not ns.settings.openNotesInBattle or not ns.notes then
		return
	end
	if C_PetBattles.IsWildBattle and C_PetBattles.IsWildBattle() then
		return
	end
	if not C_PetBattles.IsPlayerNPC(Enum.BattlePetOwner.Enemy) then
		return
	end
	local teamID = ns.settings.currentTeamID
	if not isUserTeam(teamID) or not teamHasNotes(teamID) then
		return
	end
	local frame = ns.notes.frame
	if ns.notes:IsShown() and frame and frame.mode == "team" and frame.teamID == teamID then
		return
	end
	ns.notes:ShowTeamEditor(teamID, nil, self.NotesButton)
end

function battle:PET_BATTLE_FINAL_ROUND()
	self.wasInPVP = not C_PetBattles.IsPlayerNPC(Enum.BattlePetOwner.Enemy)
end

function battle:PET_BATTLE_CLOSE()
	if self.Strip then
		self.Strip:Hide()
	end
	if self.RightStrip then
		self.RightStrip:Hide()
	end

	if ns.notes and ns.notes:IsShown() then
		local frame = ns.notes.frame
		if frame and frame.mode == "team" and not (frame.EditBox and frame.EditBox:HasFocus()) then
			ns.notes:Hide()
		end
	end

	if not ns.settings.showAfterBattle then
		return
	end
	if self.wasInPVP and ns.settings.showAfterPveOnly then
		return
	end
	if ns.ui and ns.ui.frame and not ns.ui.frame:IsShown() then
		ns.ui:Show()
	end
end

function battle:OnTeamOrNotesChanged()
	if self.NotesButton then
		self:UpdateNotesButton()
	end
end

ns.events:Register(battle, "PLAYER_LOGIN", function(self)
	if C_AddOns.IsAddOnLoaded("Blizzard_PetBattleUI") then
		self:Setup()
	else
		ns.events:Register(self, "ADDON_LOADED", self.ADDON_LOADED)
	end
	ns.events:Register(self, "PET_BATTLE_OPENING_START", self.PET_BATTLE_OPENING_START)
	ns.events:Register(self, "PET_BATTLE_FINAL_ROUND", self.PET_BATTLE_FINAL_ROUND)
	ns.events:Register(self, "PET_BATTLE_CLOSE", self.PET_BATTLE_CLOSE)
	ns.events:Register(self, "FIGHTCLUB_TEAM_NOTES_CHANGED", self.OnTeamOrNotesChanged)
	ns.events:Register(self, "FIGHTCLUB_TEAM_LOADED", self.OnTeamOrNotesChanged)
	ns.events:Register(self, "FIGHTCLUB_QUEUE_CHANGED", self.UpdateRightStrip)
end)
