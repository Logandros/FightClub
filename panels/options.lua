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

-- Second column starts this far right of the first (Options well is ~800px wide).
local COLUMN_OFFSET = 400

local QUALITY_OPTIONS = {
	{ value = 1, label = "Any quality" },
	{ value = 2, label = "Common or better" },
	{ value = 3, label = "Uncommon or better" },
	{ value = 4, label = "Rare" },
}

local function qualityLabel(value)
	for i = 1, #QUALITY_OPTIONS do
		if QUALITY_OPTIONS[i].value == value then
			return QUALITY_OPTIONS[i].label
		end
	end
	return QUALITY_OPTIONS[1].label
end

local RANDOM_RULES = {
	{ value = "strict", label = "Strict", tip = "Never pick injured pets or pets used in a saved team." },
	{ value = "normal", label = "Normal", tip = "Prefer pets that aren't used in a saved team." },
	{ value = "lenient", label = "Lenient", tip = "Any pet, whether or not it's in a saved team." },
}

local COMPANION_OPTIONS = {
	{ value = "game", label = "Leave It", tip = "Do nothing. Loading a team may summon its first pet." },
	{ value = "keep", label = "Keep Mine", tip = "Bring back the companion you had out before the team loaded, or none." },
	{ value = "dismiss", label = "Dismiss", tip = "Put away any companion once the team has loaded." },
}

local function companionLabel(value)
	for i = 1, #COMPANION_OPTIONS do
		if COMPANION_OPTIONS[i].value == value then
			return COMPANION_OPTIONS[i].label
		end
	end
	return COMPANION_OPTIONS[1].label
end

local function randomRulesLabel(value)
	for i = 1, #RANDOM_RULES do
		if RANDOM_RULES[i].value == value then
			return RANDOM_RULES[i].label
		end
	end
	return "Normal"
end

-- Enable/disable a checkbox and grey its label to match.
local function setCheckEnabled(btn, enabled)
	if not btn then
		return
	end
	btn:SetEnabled(enabled and true or false)
	if btn.Label then
		btn.Label:SetFontObject(enabled and GameFontNormal or GameFontDisable)
	end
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
	if not scroll or not child or not (child.bottomAnchors or child.bottomAnchor) then
		return
	end
	local width = math.max(200, scroll:GetWidth() or 200)
	child:SetWidth(width)
	-- Height from content bottom so the scrollbar can reach clipped Extras options.
	local top = 0
	-- Lowest point of either column.
	local bottom
	for _, anchor in ipairs(child.bottomAnchors or { child.bottomAnchor }) do
		local b = anchor:GetBottom()
		if b and (not bottom or b < bottom) then
			bottom = b
		end
	end
	local childTop = child:GetTop()
	local height = 400
	if childTop and bottom then
		height = math.max(120, math.ceil(childTop - bottom + 16))
	end
	child:SetHeight(height)
	scroll:UpdateScrollChildRect()
end

function panel:SetAutoAddMinQuality(value)
	ns.settings.queueAutoAddMinQuality = value or 1
	self:UpdateQueueOptions()
end

function panel:OpenMinQualityMenu(anchor)
	local menu = { { text = "Minimum quality", isTitle = true } }
	local current = tonumber(ns.settings.queueAutoAddMinQuality) or 1
	for i = 1, #QUALITY_OPTIONS do
		local opt = QUALITY_OPTIONS[i]
		menu[#menu + 1] = {
			text = opt.label,
			checked = current == opt.value,
			func = function()
				panel:SetAutoAddMinQuality(opt.value)
			end,
		}
	end
	menu[#menu + 1] = { text = "Cancel" }
	ns.menu:Show(menu, anchor)
end

-- Sync the Leveling Queue controls; filters grey out (keeping values) when auto-add is off.
function panel:UpdateQueueOptions()
	local on = ns.settings.queueAutoAddNew and true or false
	if self.queueAutoAdd then
		self.queueAutoAdd:SetChecked(on)
	end
	if self.queueSkipDupes then
		self.queueSkipDupes:SetChecked(ns.settings.queueAutoAddSkipDupes and true or false)
		setCheckEnabled(self.queueSkipDupes, on)
	end
	if self.minQualityButton then
		self.minQualityButton:SetText(qualityLabel(tonumber(ns.settings.queueAutoAddMinQuality) or 1))
		self.minQualityButton:SetEnabled(on)
	end
	if self.minQualityLabel then
		self.minQualityLabel:SetFontObject(on and GameFontNormal or GameFontDisable)
	end
	if self.levelingToast then
		self.levelingToast:SetChecked(ns.settings.hideLevelingToast ~= true)
	end
end

function panel:OpenRandomRulesMenu(anchor)
	local menu = { { text = "Random pet rules", isTitle = true } }
	local current = ns.settings.randomPetRules or "normal"
	for i = 1, #RANDOM_RULES do
		local opt = RANDOM_RULES[i]
		menu[#menu + 1] = {
			text = opt.label,
			checked = current == opt.value,
			func = function()
				ns.settings.randomPetRules = opt.value
				panel:UpdateTeamOptions()
			end,
		}
	end
	menu[#menu + 1] = { text = "Cancel" }
	ns.menu:Show(menu, anchor)
end

function panel:OpenCompanionMenu(anchor)
	local menu = { { text = "Companion after loading", isTitle = true } }
	local current = ns.settings.companionOnLoad or "game"
	for i = 1, #COMPANION_OPTIONS do
		local opt = COMPANION_OPTIONS[i]
		menu[#menu + 1] = {
			text = opt.label,
			checked = current == opt.value,
			func = function()
				ns.settings.companionOnLoad = opt.value
				panel:UpdateTeamOptions()
			end,
		}
	end
	menu[#menu + 1] = { text = "Cancel" }
	ns.menu:Show(menu, anchor)
end

-- Sync the Teams controls; the healthiest sub-options grey out when it's off.
function panel:UpdateTeamOptions()
	local healthiest = ns.settings.loadHealthiest and true or false
	if self.loadHealthiest then
		self.loadHealthiest:SetChecked(healthiest)
	end
	if self.healthiestAnyBreed then
		self.healthiestAnyBreed:SetChecked(ns.settings.loadHealthiestAnyBreed and true or false)
		setCheckEnabled(self.healthiestAnyBreed, healthiest)
	end
	if self.healthiestAfterBattle then
		self.healthiestAfterBattle:SetChecked(ns.settings.loadHealthiestAfterBattle and true or false)
		setCheckEnabled(self.healthiestAfterBattle, healthiest)
	end
	if self.trackWins then
		self.trackWins:SetChecked(ns.settings.trackWinRecord ~= false)
	end
	if self.targetFilter then
		self.targetFilter:SetChecked(ns.settings.filterTeamsForTarget ~= false)
	end
	if self.confirmDeletes then
		self.confirmDeletes:SetChecked(ns.settings.confirmDeletes ~= false)
	end
	if self.announceBest then
		self.announceBest:SetChecked(ns.settings.announceBestTimes ~= false)
		setCheckEnabled(self.announceBest, ns.settings.trackWinRecord ~= false)
	end
	if self.randomRulesButton then
		self.randomRulesButton:SetText(randomRulesLabel(ns.settings.randomPetRules or "normal"))
	end
	if self.randomAggressive then
		self.randomAggressive:SetChecked(ns.settings.randomAggressiveCounters and true or false)
	end
	if self.randomAbilities then
		self.randomAbilities:SetChecked(ns.settings.randomAbilities and true or false)
	end
	if self.battleBreeds then
		self.battleBreeds:SetChecked(ns.settings.showBattleBreeds ~= false)
	end
	if self.battleXP then
		self.battleXP:SetChecked(ns.settings.showBattleXP ~= false)
	end
	if self.openNotesInBattle then
		self.openNotesInBattle:SetChecked(ns.settings.openNotesInBattle and true or false)
	end
	if self.healthDamageEstimate then
		self.healthDamageEstimate:SetChecked(ns.settings.showHealthDamageEstimate ~= false)
	end
	if self.companionButton then
		self.companionButton:SetText(companionLabel(ns.settings.companionOnLoad or "game"))
	end
	if self.acceptShared then
		self.acceptShared:SetChecked(ns.settings.acceptSharedTeams ~= false)
	end
	if self.substitute then
		self.substitute:SetChecked(ns.settings.substituteMissing ~= false)
	end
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

	-- The tab already says Options; no page title.
	if frame.Title then
		frame.Title:Hide()
	end

	local scroll = CreateFrame("ScrollFrame", nil, well, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", well, "TOPLEFT", 16, -14)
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

	-- Click / Mouseover / Autoload sound stacked in the left column, buttons aligned.
	local INTERACT_LABEL_WIDTH = 110
	local clickLabel = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	clickLabel:SetPoint("TOPLEFT", interactLabelText, "BOTTOMLEFT", 0, -12)
	clickLabel:SetWidth(INTERACT_LABEL_WIDTH)
	clickLabel:SetText("Click")
	clickLabel:SetJustifyH("LEFT")

	local button = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
	button:SetSize(160, 22)
	button:SetPoint("LEFT", clickLabel, "RIGHT", 8, 0)
	button:SetScript("OnClick", function(self)
		panel:OpenInteractMenu(self)
	end)
	self.interactButton = button

	local mouseoverLabel = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	mouseoverLabel:SetPoint("TOPLEFT", clickLabel, "BOTTOMLEFT", 0, -16)
	mouseoverLabel:SetWidth(INTERACT_LABEL_WIDTH)
	mouseoverLabel:SetText("Mouseover")
	mouseoverLabel:SetJustifyH("LEFT")

	local mouseoverButton = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
	mouseoverButton:SetSize(160, 22)
	mouseoverButton:SetPoint("LEFT", mouseoverLabel, "RIGHT", 8, 0)
	mouseoverButton:SetScript("OnClick", function(self)
		panel:OpenMouseoverInteractMenu(self)
	end)
	self.mouseoverInteractButton = mouseoverButton
	self:NormalizeInteractModes()

	local soundLabel = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	soundLabel:SetPoint("TOPLEFT", mouseoverLabel, "BOTTOMLEFT", 0, -16)
	soundLabel:SetWidth(INTERACT_LABEL_WIDTH)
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

	local battleTitle = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	battleTitle:SetPoint("TOPLEFT", soundLabel, "BOTTOMLEFT", 0, -22)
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

	local battleBreeds = makeCheckbox(child, "Show breeds when hovering battle pets", ns.settings.showBattleBreeds ~= false, function(checked)
		ns.settings.showBattleBreeds = checked and true or false
	end)
	battleBreeds:SetPoint("TOPLEFT", enemyBar, "BOTTOMLEFT", 0, -2)
	self.battleBreeds = battleBreeds

	local battleXP = makeCheckbox(child, "Show XP bars on your pets in battle", ns.settings.showBattleXP ~= false, function(checked)
		ns.settings.showBattleXP = checked and true or false
		if ns.battleXP then
			ns.battleXP:Update()
		end
	end)
	battleXP:SetPoint("TOPLEFT", battleBreeds, "BOTTOMLEFT", 0, -2)
	self.battleXP = battleXP

	local openNotes = makeCheckbox(child, "Open team notes when a trainer battle starts", ns.settings.openNotesInBattle, function(checked)
		ns.settings.openNotesInBattle = checked and true or false
	end)
	openNotes:SetPoint("TOPLEFT", battleXP, "BOTTOMLEFT", 0, -2)
	self.openNotesInBattle = openNotes

	local estimate = makeCheckbox(child, "Show Explode damage on the ability button", ns.settings.showHealthDamageEstimate ~= false, function(checked)
		ns.settings.showHealthDamageEstimate = checked and true or false
		if ns.abilityBar and ns.abilityBar.Refresh then
			ns.abilityBar:Refresh()
		end
	end)
	estimate:SetPoint("TOPLEFT", openNotes, "BOTTOMLEFT", 0, -2)
	self.healthDamageEstimate = estimate

	-- Left column, continued: Leveling Queue.
	local queueTitle = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	queueTitle:SetPoint("TOPLEFT", estimate, "BOTTOMLEFT", 4, -16)
	queueTitle:SetText("Leveling Queue")
	styleHeader(queueTitle)

	local queueAutoAdd = makeCheckbox(child, "Add new pets to the leveling queue", ns.settings.queueAutoAddNew, function(checked)
		ns.settings.queueAutoAddNew = checked and true or false
		panel:UpdateQueueOptions()
	end)
	queueAutoAdd:SetPoint("TOPLEFT", queueTitle, "BOTTOMLEFT", -4, -8)
	self.queueAutoAdd = queueAutoAdd

	local queueSkipDupes = makeCheckbox(child, "Skip if one is at 25 or queued", ns.settings.queueAutoAddSkipDupes, function(checked)
		ns.settings.queueAutoAddSkipDupes = checked and true or false
	end)
	queueSkipDupes:SetPoint("TOPLEFT", queueAutoAdd, "BOTTOMLEFT", 16, -2)
	self.queueSkipDupes = queueSkipDupes

	local minQualityLabel = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	minQualityLabel:SetPoint("TOPLEFT", queueSkipDupes, "BOTTOMLEFT", 4, -8)
	minQualityLabel:SetText("Minimum quality:")
	minQualityLabel:SetJustifyH("LEFT")
	self.minQualityLabel = minQualityLabel

	local minQualityButton = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
	minQualityButton:SetSize(150, 22)
	minQualityButton:SetPoint("LEFT", minQualityLabel, "RIGHT", 8, 0)
	minQualityButton:SetScript("OnClick", function(btn)
		panel:OpenMinQualityMenu(btn)
	end)
	self.minQualityButton = minQualityButton

	local levelingToast = makeCheckbox(child, "Show leveling-pet toast", ns.settings.hideLevelingToast ~= true, function(checked)
		ns.settings.hideLevelingToast = (not checked) and true or false
	end)
	levelingToast:SetPoint("TOPLEFT", minQualityLabel, "BOTTOMLEFT", -20, -8)
	self.levelingToast = levelingToast
	self:UpdateQueueOptions()

	-- Right column: Extras, level with the Target Interact header.
	local chromeTitle = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	chromeTitle:SetPoint("TOPLEFT", interactLabelText, "TOPLEFT", COLUMN_OFFSET, 0)
	chromeTitle:SetText("Extras")
	styleHeader(chromeTitle)

	local chromeStrip = makeCheckbox(child, "Show quick access toolbar", ns.settings.showChromeStrip ~= false, function(checked)
		ns.settings.showChromeStrip = checked and true or false
		if ns.chrome and ns.chrome.ApplyLayout then
			ns.chrome:ApplyLayout()
		end
	end)
	chromeStrip:SetPoint("TOPLEFT", chromeTitle, "BOTTOMLEFT", -4, -8)
	self.chromeStrip = chromeStrip

	local minimapButton = makeCheckbox(child, "Show minimap button", ns.settings.showMinimapButton ~= false, function(checked)
		ns.settings.showMinimapButton = checked and true or false
		if ns.minimap then
			ns.minimap:Update()
		end
	end)
	minimapButton:SetPoint("TOPLEFT", chromeStrip, "BOTTOMLEFT", 0, -2)
	self.minimapButton = minimapButton

	-- Both reminders share one popup with Revive, Bandage and Safari Hat buttons.
	local function hideReminderIfBothOff()
		if ns.settings.injuryReminder == false and ns.settings.safariHatReminder == false and ns.chrome then
			ns.chrome.pendingPetsNotice = nil
			local notice = ns.chrome.petsOpenNotice
			if notice and notice:IsShown() then
				notice:Hide()
			end
		end
	end

	local injuryReminder = makeCheckbox(child, "Remind me about injured pets", ns.settings.injuryReminder ~= false, function(checked)
		ns.settings.injuryReminder = checked and true or false
		hideReminderIfBothOff()
	end)
	injuryReminder:SetPoint("TOPLEFT", minimapButton, "BOTTOMLEFT", 0, -2)
	injuryReminder:HookScript("OnEnter", function(btn)
		GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
		GameTooltip:SetText("Remind me about injured pets", 1, 1, 1)
		GameTooltip:AddLine("Shows Revive and Bandage buttons after a battle that left pets hurt, and when you target a trainer whose loaded team is hurt.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	injuryReminder:HookScript("OnLeave", GameTooltip_Hide)
	self.injuryReminder = injuryReminder

	local safariRem = makeCheckbox(child, "Remind me to wear the Safari Hat", ns.settings.safariHatReminder ~= false, function(checked)
		ns.settings.safariHatReminder = checked and true or false
		hideReminderIfBothOff()
		if ns.chrome and ns.chrome.Update then
			ns.chrome:Update()
		end
	end)
	safariRem:SetPoint("TOPLEFT", injuryReminder, "BOTTOMLEFT", 0, -2)
	safariRem:HookScript("OnEnter", function(btn)
		GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
		GameTooltip:SetText("Remind me to wear the Safari Hat", 1, 1, 1)
		GameTooltip:AddLine("When the loaded team has a pet that can level and you aren't wearing the hat, the toolbar hat pulses and the reminder offers a button to put it on.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	safariRem:HookScript("OnLeave", GameTooltip_Hide)
	self.safariRem = safariRem

	local modelsOn = not ns.npcModel or not ns.npcModel.ModelsEnabled or ns.npcModel:ModelsEnabled()
	local petModels = makeCheckbox(child, "Use 3D models", modelsOn, function(checked)
		ns.settings.showPetModels = checked and true or false
		ns.settings.petDisplayMode = checked and "3d" or "2d"
		if ns.npcModel and ns.npcModel.RefreshDisplays then
			ns.npcModel:RefreshDisplays()
		end
	end)
	petModels:SetPoint("TOPLEFT", safariRem, "BOTTOMLEFT", 0, -2)
	self.petModels = petModels

	local swapPetModels = makeCheckbox(child, "Use 3D models for Switch Pet", ns.settings.showSwapPetModels == true, function(checked)
		ns.settings.showSwapPetModels = checked and true or false
		if C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle() then
			local switcher = ns.petSwitcher
			if switcher then
				if switcher.ScheduleRefresh then
					switcher:ScheduleRefresh()
				elseif switcher.RefreshSelection then
					switcher:RefreshSelection()
				end
			end
		end
	end)
	swapPetModels:SetPoint("TOPLEFT", petModels, "BOTTOMLEFT", 16, -2)
	self.swapPetModels = swapPetModels

	-- Right column, continued: Teams. Leveling preferences live in the Queue and
	-- team/group right-click menus, not here.
	local teamsTitle = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	teamsTitle:SetPoint("TOPLEFT", swapPetModels, "BOTTOMLEFT", -12, -16)
	teamsTitle:SetText("Teams")
	styleHeader(teamsTitle)

	local loadHealthiest = makeCheckbox(child, "Load the healthiest copy of each pet", ns.settings.loadHealthiest, function(checked)
		ns.settings.loadHealthiest = checked and true or false
		panel:UpdateTeamOptions()
	end)
	loadHealthiest:SetPoint("TOPLEFT", teamsTitle, "BOTTOMLEFT", -4, -8)
	self.loadHealthiest = loadHealthiest

	local anyBreed = makeCheckbox(child, "Any breed (stats may differ)", ns.settings.loadHealthiestAnyBreed, function(checked)
		ns.settings.loadHealthiestAnyBreed = checked and true or false
	end)
	anyBreed:SetPoint("TOPLEFT", loadHealthiest, "BOTTOMLEFT", 16, -2)
	self.healthiestAnyBreed = anyBreed

	local afterBattle = makeCheckbox(child, "Also after battles and heals", ns.settings.loadHealthiestAfterBattle, function(checked)
		ns.settings.loadHealthiestAfterBattle = checked and true or false
	end)
	afterBattle:SetPoint("TOPLEFT", anyBreed, "BOTTOMLEFT", 0, -2)
	self.healthiestAfterBattle = afterBattle

	local trackWins = makeCheckbox(child, "Track win records and battle times", ns.settings.trackWinRecord ~= false, function(checked)
		ns.settings.trackWinRecord = checked and true or false
		if self.announceBest then
			setCheckEnabled(self.announceBest, checked)
		end
	end)
	trackWins:SetPoint("TOPLEFT", afterBattle, "BOTTOMLEFT", -16, -2)
	self.trackWins = trackWins

	local announceBest = makeCheckbox(child, "Announce new best times in chat", ns.settings.announceBestTimes ~= false, function(checked)
		ns.settings.announceBestTimes = checked and true or false
	end)
	announceBest:SetPoint("TOPLEFT", trackWins, "BOTTOMLEFT", 16, -2)
	setCheckEnabled(announceBest, ns.settings.trackWinRecord ~= false)
	self.announceBest = announceBest

	local rulesLabel = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	rulesLabel:SetPoint("TOPLEFT", announceBest, "BOTTOMLEFT", -12, -8)
	rulesLabel:SetText("Random pets:")
	rulesLabel:SetJustifyH("LEFT")

	local rulesButton = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
	rulesButton:SetSize(110, 22)
	rulesButton:SetPoint("LEFT", rulesLabel, "RIGHT", 8, 0)
	rulesButton:SetScript("OnClick", function(btn)
		panel:OpenRandomRulesMenu(btn)
	end)
	rulesButton:SetScript("OnEnter", function(btn)
		GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
		GameTooltip:SetText("Random pet rules", 1, 1, 1)
		GameTooltip:AddLine("How Random slots in teams choose pets. Higher level and quality always come first.", 0.8, 0.8, 0.8, true)
		for i = 1, #RANDOM_RULES do
			GameTooltip:AddLine(RANDOM_RULES[i].label .. ": " .. RANDOM_RULES[i].tip, 1, 0.82, 0, true)
		end
		GameTooltip:Show()
	end)
	rulesButton:SetScript("OnLeave", GameTooltip_Hide)
	self.randomRulesButton = rulesButton

	local aggressive = makeCheckbox(child, "Prefer pets with more counter attacks", ns.settings.randomAggressiveCounters, function(checked)
		ns.settings.randomAggressiveCounters = checked and true or false
	end)
	aggressive:SetPoint("TOPLEFT", rulesLabel, "BOTTOMLEFT", 12, -8)
	self.randomAggressive = aggressive

	local randomAbilities = makeCheckbox(child, "Random abilities too", ns.settings.randomAbilities, function(checked)
		ns.settings.randomAbilities = checked and true or false
	end)
	randomAbilities:SetPoint("TOPLEFT", aggressive, "BOTTOMLEFT", 0, -2)
	self.randomAbilities = randomAbilities

	local targetFilter = makeCheckbox(child, "Show only your target's teams in the Teams list", ns.settings.filterTeamsForTarget ~= false, function(checked)
		ns.settings.filterTeamsForTarget = checked and true or false
		if ns.panels.teams and ns.panels.teams.list then
			ns.panels.teams:UpdateList()
		end
	end)
	targetFilter:SetPoint("TOPLEFT", randomAbilities, "BOTTOMLEFT", -12, -8)
	self.targetFilter = targetFilter

	local confirmDeletes = makeCheckbox(child, "Ask before deleting teams or caging pets", ns.settings.confirmDeletes ~= false, function(checked)
		ns.settings.confirmDeletes = checked and true or false
	end)
	confirmDeletes:SetPoint("TOPLEFT", targetFilter, "BOTTOMLEFT", 0, -2)
	self.confirmDeletes = confirmDeletes

	local acceptShared = makeCheckbox(child, "Accept teams other players send you", ns.settings.acceptSharedTeams ~= false, function(checked)
		ns.settings.acceptSharedTeams = checked and true or false
	end)
	acceptShared:SetPoint("TOPLEFT", confirmDeletes, "BOTTOMLEFT", 0, -2)
	self.acceptShared = acceptShared

	local substitute = makeCheckbox(child, "Fill in for pets you don't own", ns.settings.substituteMissing ~= false, function(checked)
		ns.settings.substituteMissing = checked and true or false
	end)
	substitute:SetPoint("TOPLEFT", acceptShared, "BOTTOMLEFT", 0, -2)
	substitute:HookScript("OnEnter", function(btn)
		GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
		GameTooltip:SetText("Fill in for missing pets", 1, 1, 1)
		GameTooltip:AddLine("When a team uses a pet you don't have, load the closest pet you own instead: same family, abilities that do the same job, similar stats. The team itself isn't changed.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	substitute:HookScript("OnLeave", GameTooltip_Hide)
	self.substitute = substitute

	local companionLabelText = child:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	companionLabelText:SetPoint("TOPLEFT", substitute, "BOTTOMLEFT", 4, -8)
	companionLabelText:SetText("Companion after loading:")
	companionLabelText:SetJustifyH("LEFT")

	local companionButton = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
	companionButton:SetSize(100, 22)
	companionButton:SetPoint("LEFT", companionLabelText, "RIGHT", 8, 0)
	companionButton:SetScript("OnClick", function(btn)
		panel:OpenCompanionMenu(btn)
	end)
	companionButton:SetScript("OnEnter", function(btn)
		GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
		GameTooltip:SetText("Companion after loading", 1, 1, 1)
		GameTooltip:AddLine("What happens to your summoned companion pet when a team loads.", 0.8, 0.8, 0.8, true)
		for i = 1, #COMPANION_OPTIONS do
			GameTooltip:AddLine(COMPANION_OPTIONS[i].label .. ": " .. COMPANION_OPTIONS[i].tip, 1, 0.82, 0, true)
		end
		GameTooltip:Show()
	end)
	companionButton:SetScript("OnLeave", GameTooltip_Hide)
	self.companionButton = companionButton

	self:UpdateTeamOptions()

	child.bottomAnchors = { levelingToast, companionLabelText }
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
	if self.minimapButton then
		self.minimapButton:SetChecked(ns.settings.showMinimapButton ~= false)
	end
	if self.injuryReminder then
		self.injuryReminder:SetChecked(ns.settings.injuryReminder ~= false)
	end
	if self.safariRem then
		self.safariRem:SetChecked(ns.settings.safariHatReminder ~= false)
	end
	self:UpdateQueueOptions()
	if self.petModels then
		local modelsOn = not ns.npcModel or not ns.npcModel.ModelsEnabled or ns.npcModel:ModelsEnabled()
		self.petModels:SetChecked(modelsOn and true or false)
	end
	if self.swapPetModels then
		self.swapPetModels:SetChecked(ns.settings.showSwapPetModels == true)
	end
	self:UpdateTeamOptions()
	C_Timer.After(0, function()
		panel:LayoutScroll()
	end)
end
