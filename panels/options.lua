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

-- Dark ink on parchment (Options only). Avoid GameFontHighlight white.
local INK_R, INK_G, INK_B = 0.18, 0.12, 0.06
local INK_DIM_R, INK_DIM_G, INK_DIM_B = 0.32, 0.24, 0.14
-- Headers: dark espresso on parchment. Plain GameFontNormal — no OUTLINE
-- (outline + Friz made headers tight/blobbed and unreadable).
local HEADER_R, HEADER_G, HEADER_B = 0.10, 0.07, 0.04

local function styleHeader(fs)
	if not fs then
		return
	end
	fs:SetFontObject(GameFontNormal)
	fs:SetTextColor(HEADER_R, HEADER_G, HEADER_B)
end

local function makeCheckbox(parent, label, checked, onClick)
	local btn = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	btn:SetSize(24, 24)
	btn:SetChecked(checked and true or false)
	local text = btn:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	text:SetPoint("LEFT", btn, "RIGHT", 2, 0)
	text:SetText(label)
	text:SetTextColor(INK_R, INK_G, INK_B)
	btn.Label = text
	btn:SetScript("OnClick", function(self)
		onClick(self:GetChecked())
	end)
	return btn
end

function panel:UpdateInteractButton()
	if self.interactButton then
		self.interactButton:SetText(interactLabel(ns.settings.interactMode or "none"))
	end
end

function panel:OpenInteractMenu(anchor)
	local menu = { { text = "On Target", isTitle = true } }
	local current = ns.settings.interactMode or "none"
	for i = 1, #INTERACT_OPTIONS do
		local opt = INTERACT_OPTIONS[i]
		menu[#menu + 1] = {
			text = opt.label,
			checked = current == opt.value,
			func = function()
				ns.settings.interactMode = opt.value
				panel:UpdateInteractButton()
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

	-- Options tab only: parchment fill. Pets / Teams / Targets keep their own wells.
	if not frame.OptionsParchment then
		local parchment = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
		parchment:SetAllPoints(frame)
		parchment:SetTexture([[Interface\AchievementFrame\UI-Achievement-Parchment-Horizontal]])
		parchment:SetTexCoord(0.05, 0.95, 0.02, 0.55)
		parchment:SetVertexColor(1, 1, 1, 1)
		frame.OptionsParchment = parchment
	end

	local title = frame.Title
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("Options")
	title:SetFontObject(GameFontNormalLarge)
	title:SetTextColor(HEADER_R, HEADER_G, HEADER_B)

	local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -28, 8)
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
	help:SetTextColor(INK_R, INK_G, INK_B)
	-- ASCII-only: WoW default fonts render Unicode arrows/dashes as missing boxes.
	help:SetText("When you hard-target (click) an NPC that has a Fight Club team: do nothing, prompt to load, open Fight Club on Targets, or autoload the preferred team. Mouseover alone does not trigger this. If Rematch is also set to autoload/prompt on target or mouseover, disable Rematch's interact options while testing Fight Club - they will race.")

	local button = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
	button:SetSize(140, 22)
	button:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -10)
	button:SetScript("OnClick", function(self)
		panel:OpenInteractMenu(self)
	end)
	self.interactButton = button
	self:UpdateInteractButton()

	local queueNote = child:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	queueNote:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -24)
	queueNote:SetPoint("RIGHT", child, "RIGHT", -8, 0)
	queueNote:SetJustifyH("LEFT")
	queueNote:SetWordWrap(true)
	queueNote:SetTextColor(INK_R, INK_G, INK_B)
	queueNote:SetText("Queue sort and Active Sort are under Pets > Queue (right pane) > Queue menu. Add pets from the Pets list (Queue Pet) or Fill Queue.")

	local battleTitle = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	battleTitle:SetPoint("TOPLEFT", queueNote, "BOTTOMLEFT", 0, -24)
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
	battleHelp:SetTextColor(INK_DIM_R, INK_DIM_G, INK_DIM_B)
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
	chromeHelp:SetTextColor(INK_DIM_R, INK_DIM_G, INK_DIM_B)
	chromeHelp:SetText("Safari reminder only after loading a team from a target when that team can still level. Injured warning only checks pets on the preferred team for that target (not your whole journal), and stays quiet when Revive is unavailable and you have no bandages - e.g. mid-instance runs.")
	child.bottomAnchor = chromeHelp
end

function panel:UpdateJournalCheckbox()
	-- Journal replace is controlled from the main Fight Club checkbox, not Options.
end

function panel:OnShow()
	self:UpdateInteractButton()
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
