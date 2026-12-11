local _, ns = ...

local panel = {}
ns.panels.options = panel

local INTERACT_OPTIONS = {
	{ value = "none", label = "None" },
	{ value = "prompt", label = "Prompt to Load" },
	{ value = "window", label = "Show Window" },
	{ value = "autoload", label = "Autoload" },
}

local function interactLabel(value)
	for i = 1, #INTERACT_OPTIONS do
		if INTERACT_OPTIONS[i].value == value then
			return INTERACT_OPTIONS[i].label
		end
	end
	return "None"
end

local function autoloadSoundLabel(key)
	local list = ns.constants.AUTOLOAD_SOUNDS
	key = key or "none"
	if list then
		for i = 1, #list do
			if list[i].key == key then
				return list[i].label
			end
		end
	end
	return "None"
end

-- Same recessed InsetFrame well as Teams / Targets (no Options parchment).
local function styleHeader(fs)
	if not fs then
		return
	end
	fs:SetFontObject(GameFontNormal)
end

local function makeCheckbox(parent, label, checked, onClick)
	local btn = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	btn:SetSize(24, 24)
	btn:SetChecked(checked and true or false)
	local text = btn:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	text:SetPoint("LEFT", btn, "RIGHT", 2, 0)
	text:SetText(label)
	btn.Label = text
	btn:SetScript("OnClick", function(self)
		onClick(self:GetChecked())
	end)
	return btn
end

-- Click and Mouseover are mutually exclusive: at most one may be non-none.
function panel:SetClickInteractMode(value)
	value = value or "none"
	ns.settings.interactMode = value
	if value ~= "none" then
		ns.settings.mouseoverInteractMode = "none"
	end
	self:UpdateInteractButtons()
end

function panel:SetMouseoverInteractMode(value)
	value = value or "none"
	ns.settings.mouseoverInteractMode = value
	if value ~= "none" then
		ns.settings.interactMode = "none"
	end
	self:UpdateInteractButtons()
end

function panel:NormalizeInteractModes()
	local click = ns.settings.interactMode or "none"
	local hover = ns.settings.mouseoverInteractMode or "none"
	if click ~= "none" and hover ~= "none" then
		-- Prefer Click; clear Mouseover.
		ns.settings.mouseoverInteractMode = "none"
	end
	self:UpdateInteractButtons()
end

function panel:UpdateInteractButtons()
	if self.interactButton then
		self.interactButton:SetText(interactLabel(ns.settings.interactMode or "none"))
	end
	if self.mouseoverInteractButton then
		self.mouseoverInteractButton:SetText(interactLabel(ns.settings.mouseoverInteractMode or "none"))
	end
	if self.autoloadSoundButton then
		self.autoloadSoundButton:SetText(autoloadSoundLabel(ns.settings.autoloadSound or "none"))
	end
end

panel.UpdateInteractButton = panel.UpdateInteractButtons
panel.UpdateMouseoverInteractButton = panel.UpdateInteractButtons

function panel:SetAutoloadSound(key)
	key = key or "none"
	ns.settings.autoloadSound = key
	self:UpdateInteractButtons()
	if ns.interact and ns.interact.PlayAutoloadSound then
		ns.interact:PlayAutoloadSound(key)
	end
end

function panel:OpenAutoloadSoundMenu(anchor)
	local menu = { { text = "Autoload sound", isTitle = true } }
	local current = ns.settings.autoloadSound or "none"
	local list = ns.constants.AUTOLOAD_SOUNDS or {}
	for i = 1, #list do
		local opt = list[i]
		menu[#menu + 1] = {
			text = opt.label,
			checked = current == opt.key,
			func = function()
				panel:SetAutoloadSound(opt.key)
			end,
		}
	end
	menu[#menu + 1] = { text = "Cancel" }
	ns.menu:Show(menu, anchor)
end

function panel:OpenInteractMenu(anchor)
	local menu = { { text = "Click", isTitle = true } }
	local current = ns.settings.interactMode or "none"
	for i = 1, #INTERACT_OPTIONS do
		local opt = INTERACT_OPTIONS[i]
		menu[#menu + 1] = {
			text = opt.label,
			checked = current == opt.value,
			func = function()
				panel:SetClickInteractMode(opt.value)
			end,
		}
	end
	menu[#menu + 1] = { text = "Cancel" }
	ns.menu:Show(menu, anchor)
end

function panel:OpenMouseoverInteractMenu(anchor)
	local menu = { { text = "Mouseover", isTitle = true } }
	local current = ns.settings.mouseoverInteractMode or "none"
	for i = 1, #INTERACT_OPTIONS do
		local opt = INTERACT_OPTIONS[i]
		menu[#menu + 1] = {
			text = opt.label,
			checked = current == opt.value,
			func = function()
				panel:SetMouseoverInteractMode(opt.value)
			end,
		}
	end
	menu[#menu + 1] = { text = "Cancel" }
	ns.menu:Show(menu, anchor)
end

function panel:LayoutScroll()
	local scroll = self.scroll
	local child = self.scrollChild
	if not scroll or not child or not child.bottomAnchor then
		return
	end
	local width = math.max(200, scroll:GetWidth() or 200)
	child:SetWidth(width)
	-- Height from content bottom so the scrollbar can reach clipped Extras options.
	local top = 0
	local bottom = child.bottomAnchor:GetBottom()
	local childTop = child:GetTop()
	local height = 400
	if childTop and bottom then
		height = math.max(120, math.ceil(childTop - bottom + 16))
	end
	child:SetHeight(height)
	scroll:UpdateScrollChildRect()
end

function panel:Setup(frame)
	self.frame = frame
	frame.Body:Hide()

	if frame.OptionsParchment then
		frame.OptionsParchment:Hide()
		frame.OptionsParchment = nil
	end

	local well = ns.panelSurface:Create(frame)
	well:SetPoint("TOPLEFT", 0, 0)
	well:SetPoint("BOTTOMRIGHT", 0, 0)
	self.well = well

	local title = frame.Title
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", well, "TOPLEFT", 16, -16)
	title:SetText("Options")
	title:SetFontObject(GameFontNormalLarge)

	local scroll = CreateFrame("ScrollFrame", nil, well, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	scroll:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT", -28, 8)
	self.scroll = scroll

	local child = CreateFrame("Frame", nil, scroll)
	child:SetPoint("TOPLEFT")
	child:SetWidth(400)
	child:SetHeight(600)
	scroll:SetScrollChild(child)
	self.scrollChild = child

	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		-- GetVerticalScrollRange() returns a single max value (not min, max).
		local maxV = self:GetVerticalScrollRange() or 0
		local cur = self:GetVerticalScroll() or 0
		self:SetVerticalScroll(math.max(0, math.min(maxV, cur - delta * 28)))
	end)
	scroll:SetScript("OnSizeChanged", function()
		panel:LayoutScroll()
	end)

	-- Journal replace lives on the main Fight Club checkbox (Collections footer), not here.

	local interactLabelText = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	interactLabelText:SetPoint("TOPLEFT", 0, 0)
	interactLabelText:SetText("Target Interact")
	styleHeader(interactLabelText)

	local help = child:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	help:SetPoint("TOPLEFT", interactLabelText, "BOTTOMLEFT", 0, -6)
	help:SetPoint("RIGHT", child, "RIGHT", -8, 0)
	help:SetJustifyH("LEFT")
	help:SetWordWrap(true)
	-- ASCII-only: WoW default fonts render Unicode arrows/dashes as missing boxes.
	help:SetText("When you click or mouse over an NPC with a Fight Club team: Choose what will happen.")

	local clickLabel = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	clickLabel:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -14)
	clickLabel:SetText("Click")
	clickLabel:SetJustifyH("LEFT")

	local button = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
	button:SetSize(140, 22)
	button:SetPoint("LEFT", clickLabel, "RIGHT", 8, 0)
	button:SetScript("OnClick", function(self)
		panel:OpenInteractMenu(self)
	end)
	self.interactButton = button

	local mouseoverLabel = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	mouseoverLabel:SetPoint("LEFT", button, "RIGHT", 16, 0)
	mouseoverLabel:SetText("Mouseover")
	mouseoverLabel:SetJustifyH("LEFT")

	local mouseoverButton = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
	mouseoverButton:SetSize(140, 22)
	mouseoverButton:SetPoint("LEFT", mouseoverLabel, "RIGHT", 8, 0)
	mouseoverButton:SetScript("OnClick", function(self)
		panel:OpenMouseoverInteractMenu(self)
	end)
	self.mouseoverInteractButton = mouseoverButton
	self:NormalizeInteractModes()

	local soundLabel = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	soundLabel:SetPoint("TOPLEFT", clickLabel, "BOTTOMLEFT", 0, -14)
	soundLabel:SetText("Autoload sound")
	soundLabel:SetJustifyH("LEFT")

	local soundButton = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
	soundButton:SetSize(160, 22)
	soundButton:SetPoint("LEFT", soundLabel, "RIGHT", 8, 0)
	soundButton:SetScript("OnClick", function(self)
		panel:OpenAutoloadSoundMenu(self)
	end)
	self.autoloadSoundButton = soundButton
	self:UpdateInteractButtons()

	local soundHelp = child:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	soundHelp:SetPoint("TOPLEFT", soundLabel, "BOTTOMLEFT", 0, -6)
	soundHelp:SetPoint("RIGHT", child, "RIGHT", -8, 0)
	soundHelp:SetJustifyH("LEFT")
	soundHelp:SetWordWrap(true)
	soundHelp:SetText("Plays only after a successful preferred-team Autoload (click or mouseover). Selecting a sound previews it.")

	local battleTitle = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	battleTitle:SetPoint("TOPLEFT", soundHelp, "BOTTOMLEFT", 0, -20)
	battleTitle:SetText("Battle")
	styleHeader(battleTitle)

	local showAfter = makeCheckbox(child, "Show Fight Club after battle", ns.settings.showAfterBattle, function(checked)
		ns.settings.showAfterBattle = checked and true or false
		if self.showAfterPveOnly then
			self.showAfterPveOnly:SetEnabled(checked)
		end
	end)
	showAfter:SetPoint("TOPLEFT", battleTitle, "BOTTOMLEFT", -4, -8)
	self.showAfter = showAfter

	local pveOnly = makeCheckbox(child, "Only after PvE battles", ns.settings.showAfterPveOnly, function(checked)
		ns.settings.showAfterPveOnly = checked and true or false
	end)
	pveOnly:SetPoint("TOPLEFT", showAfter, "BOTTOMLEFT", 16, -2)
	pveOnly:SetEnabled(ns.settings.showAfterBattle and true or false)
	self.showAfterPveOnly = pveOnly

	local enemyBar = makeCheckbox(child, "Show enemy ability bar", ns.settings.showEnemyAbilityBar ~= false, function(checked)
		ns.settings.showEnemyAbilityBar = checked and true or false
		if ns.enemyAbilities and ns.enemyAbilities.ApplySettings then
			ns.enemyAbilities:ApplySettings()
		end
	end)
	enemyBar:SetPoint("TOPLEFT", pveOnly, "BOTTOMLEFT", -16, -6)
	self.showEnemyAbilityBar = enemyBar

	local battleHelp = child:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	battleHelp:SetPoint("TOPLEFT", enemyBar, "BOTTOMLEFT", 4, -8)
	battleHelp:SetPoint("RIGHT", child, "RIGHT", -8, 0)
	battleHelp:SetJustifyH("LEFT")
	battleHelp:SetWordWrap(true)
	battleHelp:SetText("During battles: notes button on the action bar; enemy abilities appear above it (Shift-drag to move).")

	local chromeTitle = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	chromeTitle:SetPoint("TOPLEFT", battleHelp, "BOTTOMLEFT", 0, -20)
	chromeTitle:SetText("Extras")
	styleHeader(chromeTitle)

	local chromeStrip = makeCheckbox(child, "Show Heal / Bandage / Safari strip", ns.settings.showChromeStrip ~= false, function(checked)
		ns.settings.showChromeStrip = checked and true or false
		if ns.chrome and ns.chrome.ApplyLayout then
			ns.chrome:ApplyLayout()
		end
	end)
	chromeStrip:SetPoint("TOPLEFT", chromeTitle, "BOTTOMLEFT", -4, -8)
	self.chromeStrip = chromeStrip

	local chromeInjured = makeCheckbox(child, "Show Fight Club after battle if pets injured", ns.settings.chromeShowAfterBattleIfInjured ~= false, function(checked)
		ns.settings.chromeShowAfterBattleIfInjured = checked and true or false
	end)
	chromeInjured:SetPoint("TOPLEFT", chromeStrip, "BOTTOMLEFT", 0, -2)
	self.chromeInjured = chromeInjured

	local safariRem = makeCheckbox(child, "Safari Hat reminder", ns.settings.safariHatReminder ~= false, function(checked)
		ns.settings.safariHatReminder = checked and true or false
		if ns.chrome and ns.chrome.Update then
			ns.chrome:Update()
		end
	end)
	safariRem:SetPoint("TOPLEFT", chromeInjured, "BOTTOMLEFT", 0, -2)
	self.safariRem = safariRem

	local levelingToast = makeCheckbox(child, "Show leveling-pet toast", ns.settings.hideLevelingToast ~= true, function(checked)
		ns.settings.hideLevelingToast = (not checked) and true or false
	end)
	levelingToast:SetPoint("TOPLEFT", safariRem, "BOTTOMLEFT", 0, -2)
	self.levelingToast = levelingToast

	local injuredWarn = makeCheckbox(child, "Warn when targeting with injured team pets", ns.settings.warnInjuredOnTarget ~= false, function(checked)
		ns.settings.warnInjuredOnTarget = checked and true or false
	end)
	injuredWarn:SetPoint("TOPLEFT", levelingToast, "BOTTOMLEFT", 0, -2)
	self.injuredWarn = injuredWarn

	local chromeHelp = child:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	chromeHelp:SetPoint("TOPLEFT", injuredWarn, "BOTTOMLEFT", 4, -6)
	chromeHelp:SetPoint("RIGHT", child, "RIGHT", -8, 0)
	chromeHelp:SetJustifyH("LEFT")
	chromeHelp:SetWordWrap(true)
	chromeHelp:SetText("Safari reminder only after loading a team from a target when that team can still level. Injured warning only checks pets on the preferred team for that target (not your whole journal), and stays quiet when Revive is unavailable and you have no bandages - e.g. mid-instance runs.")
	child.bottomAnchor = chromeHelp
end

function panel:UpdateJournalCheckbox()
	-- Journal replace is controlled from the main Fight Club checkbox, not Options.
end

function panel:OnShow()
	self:NormalizeInteractModes()
	if self.showAfter then
		self.showAfter:SetChecked(ns.settings.showAfterBattle and true or false)
	end
	if self.showAfterPveOnly then
		self.showAfterPveOnly:SetChecked(ns.settings.showAfterPveOnly and true or false)
		self.showAfterPveOnly:SetEnabled(ns.settings.showAfterBattle and true or false)
	end
	if self.showEnemyAbilityBar then
		self.showEnemyAbilityBar:SetChecked(ns.settings.showEnemyAbilityBar ~= false)
	end
	if self.chromeStrip then
		self.chromeStrip:SetChecked(ns.settings.showChromeStrip ~= false)
	end
	if self.chromeInjured then
		self.chromeInjured:SetChecked(ns.settings.chromeShowAfterBattleIfInjured ~= false)
	end
	if self.safariRem then
		self.safariRem:SetChecked(ns.settings.safariHatReminder ~= false)
	end
	if self.levelingToast then
		self.levelingToast:SetChecked(ns.settings.hideLevelingToast ~= true)
	end
	if self.injuredWarn then
		self.injuredWarn:SetChecked(ns.settings.warnInjuredOnTarget ~= false)
	end
	C_Timer.After(0, function()
		panel:LayoutScroll()
	end)
end
