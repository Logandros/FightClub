--[[
	Rematch-style “+” to change the Autobattle keybind.
	Autobattle itself stays owned by Pet Battle Scripts (tdBattlePetScriptAutoButton).
]]

local _, ns = ...

ns.battleKeybinds = ns.battleKeybinds or {}
local module = ns.battleKeybinds

local ignoreKeys = {
	BUTTON1 = true,
	BUTTON2 = true,
	UNKNOWN = true,
	LSHIFT = true,
	LCTRL = true,
	LALT = true,
	RSHIFT = true,
	RCTRL = true,
	RALT = true,
}

local captureFrame
local bindingOwner
local plusButton

local function getAutoButton()
	return _G.tdBattlePetScriptAutoButton
end

local function rematchOwnsAutobattleKeybind()
	local auto = getAutoButton()
	if auto and auto.__rematchPlusButton and auto.__rematchPlusButton:IsShown() then
		return true
	end
	local rematch = _G.Rematch
	if rematch and rematch.IsCustomBattleUIEnabled and rematch:IsCustomBattleUIEnabled() then
		if rematch.battleControls and rematch.battleControls.LayoutKeybind then
			return true
		end
	end
	return false
end

local function getBindingOwner()
	if not bindingOwner then
		bindingOwner = CreateFrame("Frame", "FightClubAutobattleBindingOwner", UIParent)
	end
	return bindingOwner
end

local function buildBindingKey(key)
	if not key or key == "" then
		return nil
	end
	if key == "ESCAPE" then
		return false
	end
	if ignoreKeys[key] then
		return nil
	end
	local binding = key
	if IsShiftKeyDown() then
		binding = "SHIFT-" .. binding
	end
	if IsControlKeyDown() then
		binding = "CTRL-" .. binding
	end
	if IsAltKeyDown() then
		binding = "ALT-" .. binding
	end
	return binding
end

local function closeCapture()
	if captureFrame then
		captureFrame:EnableKeyboard(false)
		captureFrame:Hide()
	end
end

local function ensureCaptureFrame()
	if captureFrame then
		return captureFrame
	end

	local frame = CreateFrame("Frame", "FightClubAutobattleKeybindCapture", UIParent, "BackdropTemplate")
	frame:Hide()
	frame:SetFrameStrata("DIALOG")
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	frame:SetSize(110, 28)
	frame:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
	})
	frame:SetBackdropColor(0.04, 0.05, 0.07, 0.96)
	frame:SetBackdropBorderColor(0.25, 0.72, 1, 0.85)
	if frame.SetPropagateKeyboardInput then
		frame:SetPropagateKeyboardInput(false)
	end

	frame.Text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.Text:SetPoint("CENTER")
	frame.Text:SetText("Set keybind.")
	frame.Text:SetTextColor(0.96, 0.97, 1, 1)

	frame:SetScript("OnKeyDown", function(self, key)
		if self.SetPropagateKeyboardInput then
			self:SetPropagateKeyboardInput(false)
		end
		local binding = buildBindingKey(key)
		if binding == false then
			closeCapture()
		elseif binding then
			module:SetAutobattleKey(binding)
			closeCapture()
		end
	end)
	frame:SetScript("OnMouseWheel", function(self, delta)
		local binding = buildBindingKey(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")
		if binding then
			module:SetAutobattleKey(binding)
			closeCapture()
		end
	end)
	frame:SetScript("OnUpdate", function(self, elapsed)
		self.pulse = (self.pulse or 0) + elapsed
		self.dots = (self.dots or 0) + elapsed
		local pulse = (math.cos((self.pulse % 2.8) * math.pi * 2 / 2.8) + 1) / 2
		self:SetAlpha(0.56 + pulse * 0.44)
		if self.dots >= 0.55 then
			self.dots = 0
			self.dotCount = ((self.dotCount or 0) % 3) + 1
			self.Text:SetText("Set keybind" .. string.rep(".", self.dotCount))
		end
	end)
	frame:SetScript("OnHide", function(self)
		self:EnableKeyboard(false)
	end)

	captureFrame = frame
	return frame
end

local function showCapture(anchor)
	local frame = ensureCaptureFrame()
	closeCapture()
	frame.pulse = 0
	frame.dots = 0
	frame.dotCount = 1
	frame.Text:SetText("Set keybind.")
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOM", anchor, "TOP", 0, 6)
	frame:Show()
	frame:EnableKeyboard(true)
	frame:Raise()
end

local function notifyPetBattleScripts(binding)
	local addon = _G.PetBattleScripts
	if not addon then
		return
	end
	if type(addon.SetSetting) == "function" then
		pcall(addon.SetSetting, addon, "autoButtonHotKey", binding or "")
	end
	if type(addon.SendMessage) == "function" then
		pcall(addon.SendMessage, addon, "PET_BATTLE_SCRIPT_SETTING_CHANGED_autoButtonHotKey", "autoButtonHotKey", binding or "")
	end
	if type(addon.GetModule) == "function" then
		local ok, ui = pcall(addon.GetModule, addon, "UI.PetBattle", true)
		if ok and ui and ui.UpdateHotKey then
			pcall(ui.UpdateHotKey, ui)
		end
	end
end

function module:ApplyAutobattleBinding()
	if InCombatLockdown() then
		return
	end

	local owner = getBindingOwner()
	ClearOverrideBindings(owner)

	local auto = getAutoButton()
	local binding = ns.settings.autobattleKey
	if binding == "" then
		binding = nil
	end

	local inBattle = C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle()
	if inBattle and binding and auto and auto:GetName() then
		SetOverrideBindingClick(owner, true, binding, auto:GetName(), "LeftButton")
		notifyPetBattleScripts(binding)
	elseif not inBattle then
		-- Keep PBS setting in sync out of battle so its options UI matches.
		if binding then
			notifyPetBattleScripts(binding)
		end
	end

	if auto and not rematchOwnsAutobattleKeybind() then
		-- Shorter label so the gold + and hotkey both fit.
		auto:SetText("Auto")
		if auto.HotKey then
			auto.HotKey:SetText(binding or "")
			-- TOPLEFT clears centered "Auto" and the TOPRIGHT + badge.
			-- Inset from left inner edge (x=+10); nudge up to sit on the top edge (y=+1).
			auto.HotKey:ClearAllPoints()
			auto.HotKey:SetPoint("TOPLEFT", auto, "TOPLEFT", 10, 1)
			auto.HotKey:SetTextColor(1, 0.69, 0.20, 1)
		end
	elseif auto and auto.HotKey then
		auto.HotKey:SetText(binding or "")
	end
end

function module:SetAutobattleKey(binding)
	ns.settings.autobattleKey = binding or ""
	self:ApplyAutobattleBinding()
end

function module:EnsurePlusButton()
	if rematchOwnsAutobattleKeybind() then
		if plusButton then
			plusButton:Hide()
		end
		return
	end

	local auto = getAutoButton()
	if not auto then
		if plusButton then
			plusButton:Hide()
		end
		return
	end

	if not plusButton then
		local plus = CreateFrame("Button", "FightClubAutobattleKeybindPlus", UIParent)
		plus:SetSize(18, 18)
		plus:SetFrameStrata("FULLSCREEN")
		plus:SetFrameLevel(220)
		plus:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		plus:EnableMouse(true)

		plus.Text = plus:CreateFontString(nil, "OVERLAY")
		plus.Text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
		plus.Text:SetPoint("CENTER", 0, 0)
		plus.Text:SetText("+")
		plus.Text:SetTextColor(1, 0.69, 0.20, 1)

		plus:SetScript("OnEnter", function(self)
			self.Text:SetTextColor(1, 0.9, 0.58, 1)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText("Change Autobattle keybind")
			GameTooltip:AddLine("Left-click, then press a key or scroll the mouse wheel.", 0.85, 0.88, 0.92, true)
			GameTooltip:AddLine("Right-click to clear the keybind.", 0.85, 0.88, 0.92, true)
			local current = ns.settings.autobattleKey
			if type(current) == "string" and current ~= "" then
				GameTooltip:AddLine("Current: " .. current, 0.67, 0.78, 0.88, true)
			end
			GameTooltip:Show()
		end)
		plus:SetScript("OnLeave", function(self)
			self.Text:SetTextColor(1, 0.69, 0.20, 1)
			GameTooltip:Hide()
		end)
		plus:SetScript("OnClick", function(self, mouseButton)
			if mouseButton == "RightButton" then
				module:SetAutobattleKey("")
				return
			end
			GameTooltip:Hide()
			showCapture(self)
		end)

		plusButton = plus
	end

	plusButton:ClearAllPoints()
	plusButton:SetPoint("TOPRIGHT", auto, "TOPRIGHT", 2, 4)
	plusButton:SetParent(UIParent)
	plusButton:Show()
	self:ApplyAutobattleBinding()
end

function module:Hide()
	closeCapture()
	if plusButton then
		plusButton:Hide()
	end
	if not InCombatLockdown() then
		ClearOverrideBindings(getBindingOwner())
	end
end

ns.events:Register(module, "PET_BATTLE_OPENING_START", function(self)
	-- Seed from PBS if Fight Club has never saved a key.
	if (not ns.settings.autobattleKey or ns.settings.autobattleKey == "") and _G.PetBattleScripts then
		local addon = _G.PetBattleScripts
		if type(addon.GetSetting) == "function" then
			local existing = addon:GetSetting("autoButtonHotKey")
			if type(existing) == "string" and existing ~= "" then
				ns.settings.autobattleKey = existing
			end
		end
	end
	C_Timer.After(0, function()
		if C_PetBattles.IsInBattle() then
			self:EnsurePlusButton()
		end
	end)
	C_Timer.After(0.15, function()
		if C_PetBattles.IsInBattle() then
			self:EnsurePlusButton()
		end
	end)
end)

ns.events:Register(module, "PET_BATTLE_CLOSE", function(self)
	self:Hide()
end)
