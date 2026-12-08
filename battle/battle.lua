local _, ns = ...

-- Battle chrome helpers (notes button, etc.). Autobattle remains owned by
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

local MICRO_BTN_SIZE = 24
local MICRO_HOST_GAP = 8

-- Matched pair: same size, same dark recess, same icon inset. No gold frame,
-- no mouse-down offset (that left Notes stuck with a black corner).
function battle:StyleMicroUtilityButton(btn, iconTexture, opts)
	opts = opts or {}
	btn:SetSize(MICRO_BTN_SIZE, MICRO_BTN_SIZE)
	btn:EnableMouse(true)
	btn:RegisterForClicks("LeftButtonUp")

	if btn.SetBackdrop then
		btn:SetBackdrop(nil)
	end
	if btn.Border then btn.Border:Hide() end
	if btn.IconFill then btn.IconFill:Hide() end
	if btn.Glyph then btn.Glyph:Hide() end
	if btn.GlyphFill then btn.GlyphFill:Hide() end

	if not btn.Plate then
		btn.Plate = btn:CreateTexture(nil, "BACKGROUND")
		btn.Plate:SetAllPoints()
	end
	-- Same dark well under both icons so Notes/Battle Data read as a set.
	btn.Plate:SetColorTexture(0.08, 0.07, 0.06, 1)
	btn.Plate:Show()

	if not btn.Icon then
		btn.Icon = btn:CreateTexture(nil, "ARTWORK")
	end
	btn.Icon:ClearAllPoints()
	btn.Icon:SetPoint("TOPLEFT", 1, -1)
	btn.Icon:SetPoint("BOTTOMRIGHT", -1, 1)
	btn.Icon:Show()

	if not btn.Hover then
		btn.Hover = btn:CreateTexture(nil, "HIGHLIGHT")
		btn.Hover:SetPoint("TOPLEFT", 1, -1)
		btn.Hover:SetPoint("BOTTOMRIGHT", -1, 1)
		btn.Hover:SetColorTexture(1, 1, 1, 0.15)
	end

	if iconTexture then
		btn.Icon:SetTexture(iconTexture)
		btn.Icon:SetTexCoord(opts.left or 0.08, opts.right or 0.92, opts.top or 0.08, opts.bottom or 0.92)
	end

	btn:SetScript("OnMouseDown", nil)
	btn:SetScript("OnMouseUp", nil)
end

-- Sit in the wood strip BETWEEN forfeit and the micro panel (outside the grid).
function battle:LayoutMicroButtons()
	local bottom = PetBattleFrame and PetBattleFrame.BottomFrame
	if not bottom then
		return
	end
	local micro = bottom.MicroButtonFrame
	local leftBound = bottom.ForfeitButton or bottom.CatchButton or bottom.Delimiter
	local notes = self.NotesButton
	local data = ns.battleData and ns.battleData.Button
	local inBattle = C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle()
	local hostH = MICRO_BTN_SIZE * 2 + MICRO_HOST_GAP

	if not self.MicroUtilityHost then
		self.MicroUtilityHost = CreateFrame("Frame", "FightClubMicroUtilityHost", UIParent)
	end
	local host = self.MicroUtilityHost
	host:SetSize(MICRO_BTN_SIZE, hostH)
	host:SetFrameStrata("FULLSCREEN")
	host:SetFrameLevel(200)

	local function prepare(btn)
		if not btn then
			return
		end
		btn:SetParent(host)
		btn:SetFrameStrata("FULLSCREEN")
		btn:SetFrameLevel(201)
		btn:SetSize(MICRO_BTN_SIZE, MICRO_BTN_SIZE)
		-- Re-apply even icon inset in case an older click script left it shifted.
		if btn.Icon then
			btn.Icon:ClearAllPoints()
			btn.Icon:SetPoint("TOPLEFT", 1, -1)
			btn.Icon:SetPoint("BOTTOMRIGHT", -1, 1)
		end
		btn:Show()
	end

	if not inBattle then
		host:Hide()
		if notes then notes:Hide() end
		if data then data:Hide() end
		return
	end

	host:ClearAllPoints()
	host:SetSize(MICRO_BTN_SIZE, hostH)

	local function placeInRecess()
		if not (micro and micro:IsShown()) then
			host:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -120, 90)
			return
		end

		local gapLeft = leftBound and leftBound:GetRight()
		local gapRight = micro:GetLeft()
		local _, microCY = micro:GetCenter()
		if gapLeft and gapRight and microCY and (gapRight - gapLeft) >= MICRO_BTN_SIZE + 8 then
			local cx = gapLeft + (gapRight - gapLeft) * 0.5
			host:ClearAllPoints()
			host:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx, microCY)
		else
			host:ClearAllPoints()
			host:SetPoint("RIGHT", micro, "LEFT", -8, 0)
		end
	end

	placeInRecess()
	prepare(notes)
	prepare(data)
	if notes then
		notes:ClearAllPoints()
		notes:SetPoint("TOP", host, "TOP", 0, 0)
	end
	if data then
		data:ClearAllPoints()
		if notes then
			data:SetPoint("TOP", notes, "BOTTOM", 0, -MICRO_HOST_GAP)
		else
			data:SetPoint("BOTTOM", host, "BOTTOM", 0, 0)
		end
	end
	host:Show()

	-- Coordinates are often nil on the opening frame; correct next tick.
	C_Timer.After(0, function()
		if C_PetBattles.IsInBattle() and host:IsShown() then
			placeInRecess()
		end
	end)
end

function battle:SetupNotesButton()
	if self.NotesButton or not PetBattleFrame or not PetBattleFrame.BottomFrame then
		return
	end

	local btn = CreateFrame("Button", "FightClubNotesMicroButton", UIParent)
	self:StyleMicroUtilityButton(btn, "Interface\\Icons\\INV_Misc_Note_01", {
		left = 0.08, right = 0.92, top = 0.08, bottom = 0.92,
	})
	btn:Hide()

	btn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local teamID = ns.settings.currentTeamID
		if isUserTeam(teamID) then
			local team = ns.savedTeams[teamID]
			GameTooltip:SetText("Notes", 1, 1, 1)
			GameTooltip:AddLine(team and team.name or teamID, 0.9, 0.9, 0.9)
			if teamHasNotes(teamID) then
				GameTooltip:AddLine("Click to view or edit team notes.", 0.7, 0.7, 0.7, true)
			else
				GameTooltip:AddLine("Click to add team notes.", 0.7, 0.7, 0.7, true)
			end
		else
			GameTooltip:SetText("Notes", 1, 1, 1)
			GameTooltip:AddLine("Load a Fight Club team to use notes.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", GameTooltip_Hide)
	btn:SetScript("OnClick", function()
		local teamID = ns.settings.currentTeamID
		if not isUserTeam(teamID) then
			return
		end
		local team = ns.savedTeams[teamID]
		ns.notes:ShowTeamEditor(teamID, team and team.name, btn)
	end)
	btn:SetScript("OnShow", function()
		battle:UpdateNotesButton()
	end)

	self.NotesButton = btn
	self:UpdateNotesButton()
	self:LayoutMicroButtons()
end

function battle:Setup()
	if not PetBattleFrame or not PetBattleFrame.BottomFrame then
		return
	end
	self.setupDone = true
	self:SetupNotesButton()
	if ns.battleData and ns.battleData.SetupButton then
		ns.battleData:SetupButton()
	end
	self:LayoutMicroButtons()
end

function battle:ADDON_LOADED(addon)
	if addon == "Blizzard_PetBattleUI" then
		self:Setup()
		ns.events:Unregister(self, "ADDON_LOADED")
	end
end

function battle:PET_BATTLE_OPENING_START()
	-- Ensure the button exists even if PetBattleUI was already loaded oddly.
	if not self.NotesButton then
		self.setupDone = false
		self:Setup()
	end
	if self.NotesButton then
		self.NotesButton:Show()
		self:UpdateNotesButton()
	end
	if ns.battleData and ns.battleData.SetupButton then
		ns.battleData:SetupButton()
	end
	self:LayoutMicroButtons()
	-- Micro children often lack valid GetLeft until the next frame.
	C_Timer.After(0, function()
		if C_PetBattles.IsInBattle() then
			battle:LayoutMicroButtons()
		end
	end)
end

function battle:PET_BATTLE_FINAL_ROUND()
	self.wasInPVP = not C_PetBattles.IsPlayerNPC(Enum.BattlePetOwner.Enemy)
end

function battle:PET_BATTLE_CLOSE()
	if self.MicroUtilityHost then
		self.MicroUtilityHost:Hide()
	end
	if self.NotesButton then
		self.NotesButton:Hide()
	end
	if ns.battleData and ns.battleData.Button then
		ns.battleData.Button:Hide()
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
end)
