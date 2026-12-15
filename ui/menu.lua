local _, ns = ...

ns.menu = {}

local catcherFrame
local rootPanel
local subPanel
local closeSubTimer
local openSubOwner

local ROW = 24
local DEFAULT_WIDTH = 220
local SUB_WIDTH = 156
local ICON = 16
local PAD = 8
local SCROLL_GUTTER = 16
local MAX_MENU_RATIO = 0.65 -- of UIParent height
local ARROW = ">"

local function cancelCloseSub()
	if closeSubTimer then
		closeSubTimer:Cancel()
		closeSubTimer = nil
	end
end

local function ensureCatcher()
	if catcherFrame then
		return catcherFrame
	end

	-- Full-screen invisible layer under the menu: any click outside = dismiss.
	catcherFrame = CreateFrame("Button", "FightClubMenuCatcher", UIParent)
	catcherFrame:SetAllPoints(UIParent)
	catcherFrame:SetFrameStrata("FULLSCREEN_DIALOG")
	catcherFrame:SetFrameLevel(1)
	catcherFrame:EnableMouse(true)
	catcherFrame:RegisterForClicks("AnyUp")
	catcherFrame:Hide()
	catcherFrame:SetScript("OnClick", function()
		ns.menu:Hide()
	end)
	-- Dismiss on Escape without eating other keys.
	catcherFrame:EnableKeyboard(true)
	catcherFrame:SetScript("OnKeyDown", function(self, key)
		if key == "ESCAPE" then
			if self.SetPropagateKeyboardInput then
				self:SetPropagateKeyboardInput(false)
			end
			ns.menu:Hide()
		elseif self.SetPropagateKeyboardInput then
			self:SetPropagateKeyboardInput(true)
		end
	end)

	return catcherFrame
end

local function styleSlimScrollBar(bar)
	bar:SetWidth(SCROLL_GUTTER)
	bar:SetOrientation("VERTICAL")
	bar:SetObeyStepOnDrag(true)
	bar:SetValueStep(ROW)

	if not bar.Track then
		local track = bar:CreateTexture(nil, "BACKGROUND")
		track:SetAllPoints()
		track:SetColorTexture(0.08, 0.07, 0.05, 0.95)
		bar.Track = track
	end

	if not bar.Thumb then
		local thumb = bar:CreateTexture(nil, "ARTWORK")
		thumb:SetSize(SCROLL_GUTTER - 2, 28)
		thumb:SetColorTexture(0.55, 0.48, 0.32, 1)
		bar:SetThumbTexture(thumb)
		bar.Thumb = thumb
	end
end

local function stylePanel(frame)
	if ns.ink and ns.ink.StyleMenuFrame then
		ns.ink:StyleMenuFrame(frame)
	else
		frame:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true,
			tileSize = 16,
			edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		frame:SetBackdropColor(0.04, 0.04, 0.06, 0.97)
		frame:SetBackdropBorderColor(0.55, 0.48, 0.28, 0.95)
	end
end

local function createPanel(name, level)
	local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
	frame:SetFrameStrata("TOOLTIP")
	frame:SetFrameLevel(level)
	frame:SetClampedToScreen(true)
	stylePanel(frame)
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	frame:Hide()

	frame.buttons = {}
	frame.Scroll = CreateFrame("ScrollFrame", nil, frame)
	frame.Scroll:SetPoint("TOPLEFT", PAD, -PAD)
	frame.Scroll:SetPoint("BOTTOMRIGHT", -PAD, PAD)

	frame.Child = CreateFrame("Frame", nil, frame.Scroll)
	frame.Child:SetSize(1, 1)
	frame.Scroll:SetScrollChild(frame.Child)

	frame.ScrollBar = CreateFrame("Slider", nil, frame)
	frame.ScrollBar:SetPoint("TOPRIGHT", -3, -16)
	frame.ScrollBar:SetPoint("BOTTOMRIGHT", -3, 16)
	frame.ScrollBar:SetMinMaxValues(0, 0)
	frame.ScrollBar:SetValue(0)
	styleSlimScrollBar(frame.ScrollBar)
	frame.ScrollBar:SetScript("OnValueChanged", function(_, value)
		frame.Scroll:SetVerticalScroll(value)
	end)
	frame.ScrollBar:Hide()

	local function wheel(_, delta)
		local bar = frame.ScrollBar
		if not bar or not bar:IsShown() then
			return
		end
		local minV, maxV = bar:GetMinMaxValues()
		local nextV = math.max(minV, math.min(maxV, bar:GetValue() - delta * ROW * 3))
		bar:SetValue(nextV)
	end
	frame:SetScript("OnMouseWheel", wheel)
	frame.Scroll:EnableMouseWheel(true)
	frame.Scroll:SetScript("OnMouseWheel", wheel)

	return frame
end

local function ensureRoot()
	if rootPanel then
		return rootPanel
	end
	rootPanel = createPanel("FightClubMenuFrame", 100)
	rootPanel:SetScript("OnHide", function()
		cancelCloseSub()
		openSubOwner = nil
		if subPanel then
			subPanel:Hide()
		end
		if catcherFrame then
			catcherFrame:Hide()
			catcherFrame:EnableKeyboard(false)
		end
		if ns.abilityTooltip then
			ns.abilityTooltip:Hide()
		end
	end)
	return rootPanel
end

local function ensureSub()
	if subPanel then
		return subPanel
	end
	subPanel = createPanel("FightClubMenuSubFrame", 120)
	subPanel:EnableMouse(true)
	subPanel:SetScript("OnEnter", function()
		cancelCloseSub()
	end)
	subPanel:SetScript("OnLeave", function()
		ns.menu:_ScheduleCloseSub()
	end)
	return subPanel
end

local function getButton(panel, index)
	local button = panel.buttons[index]
	if button then
		return button
	end

	button = CreateFrame("Button", nil, panel.Child)
	button:SetHeight(ROW)
	button:SetPoint("TOPLEFT", 0, -(index - 1) * ROW)
	button:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW)

	button.TitleWash = button:CreateTexture(nil, "BACKGROUND")
	button.TitleWash:SetAllPoints()
	button.TitleWash:SetColorTexture(0.16, 0.14, 0.11, 0.95)
	button.TitleWash:Hide()

	button.Highlight = button:CreateTexture(nil, "HIGHLIGHT")
	button.Highlight:SetAllPoints()
	button.Highlight:SetColorTexture(0.91, 0.78, 0.47, 0.18)

	button.Check = button:CreateTexture(nil, "ARTWORK", nil, 3)
	button.Check:SetSize(8, 8)
	button.Check:Hide()
	if ns.ink and ns.ink.StyleMenuCheck then
		ns.ink:StyleMenuCheck(button, false)
	end

	button.Icon = button:CreateTexture(nil, "ARTWORK")
	button.Icon:SetSize(ICON, ICON)
	button.Icon:SetPoint("LEFT", 22, 0)
	button.Icon:Hide()

	button.Arrow = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	button.Arrow:SetPoint("RIGHT", -6, 0)
	button.Arrow:SetTextColor(0.91, 0.78, 0.47)
	button.Arrow:SetText(ARROW)
	button.Arrow:Hide()

	button.Label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	button.Label:SetPoint("LEFT", 22, 0)
	button.Label:SetPoint("RIGHT", -6, 0)
	button.Label:SetJustifyH("LEFT")
	button.Label:SetWordWrap(false)

	panel.buttons[index] = button
	return button
end

local function layoutButtonLabel(button, hasIcon, isTitle, hasArrow)
	button.Label:ClearAllPoints()
	local rightPad = hasArrow and -16 or -6
	if isTitle then
		button.Label:SetPoint("LEFT", 8, 0)
		button.Label:SetPoint("RIGHT", rightPad, 0)
		return
	end
	local leftAnchor = button.CheckRim or button.Check
	local leftOff = 6
	if hasIcon then
		local iconY = button.IconY or 0
		button.Icon:ClearAllPoints()
		button.Icon:SetPoint("LEFT", leftAnchor, "RIGHT", leftOff, iconY)
		button.Icon:Show()
		button.Label:SetPoint("LEFT", button.Icon, "RIGHT", 4, -iconY)
	else
		button.Icon:Hide()
		button.Label:SetPoint("LEFT", leftAnchor, "RIGHT", leftOff, 0)
	end
	button.Label:SetPoint("RIGHT", rightPad, 0)
end

local function setChecked(button, checked, showBox)
	if ns.ink and ns.ink.StyleMenuCheck and showBox then
		ns.ink:StyleMenuCheck(button, checked)
		if button.CheckRim then
			button.CheckRim:Show()
		end
		if button.CheckEdge then
			button.CheckEdge:Show()
		end
	elseif showBox == false then
		if button.CheckRim then
			button.CheckRim:Hide()
		end
		if button.CheckEdge then
			button.CheckEdge:Hide()
		end
		if button.Check then
			button.Check:Hide()
		end
	else
		if button.Check then
			button.Check:SetShown(checked and true or false)
		end
	end
end

local function applyIcon(button, item)
	if not item.icon then
		button.Icon:Hide()
		return false
	end
	button.Icon:SetTexture(item.icon)
	if item.iconTexCoord then
		local tc = item.iconTexCoord
		button.Icon:SetTexCoord(tc[1] or 0, tc[2] or 1, tc[3] or 0, tc[4] or 1)
	else
		button.Icon:SetTexCoord(0, 1, 0, 1)
	end
	button.IconY = item.iconY or 0
	return true
end

local function hideSubmenu()
	cancelCloseSub()
	openSubOwner = nil
	if subPanel then
		subPanel:Hide()
	end
end

function ns.menu:_ScheduleCloseSub()
	cancelCloseSub()
	closeSubTimer = C_Timer.NewTimer(0.18, function()
		closeSubTimer = nil
		if subPanel and subPanel:IsMouseOver() then
			return
		end
		if openSubOwner and openSubOwner:IsMouseOver() then
			return
		end
		hideSubmenu()
	end)
end

local function populate(panel, items, width, isSub)
	local count = 0
	width = width or DEFAULT_WIDTH

	for i = 1, #items do
		local item = items[i]
		if item and item.text then
			count = count + 1
			local button = getButton(panel, count)
			button:Show()
			button.Label:SetText(item.text)
			local hasCheck = item.checked ~= nil
			local hasSub = item.submenu and type(item.submenu) == "table"
			local hasArrow = hasSub or item.hasArrow
			button.Arrow:SetShown(hasArrow and true or false)

			if item.isTitle then
				setChecked(button, false, false)
				button.TitleWash:Show()
				button.Label:SetFontObject(GameFontNormal)
				button.Label:SetTextColor(0.91, 0.78, 0.47)
				layoutButtonLabel(button, false, true, false)
				button.Arrow:Hide()
				button.Highlight:SetAlpha(0)
				button:SetScript("OnClick", nil)
				button:SetScript("OnEnter", nil)
				button:SetScript("OnLeave", nil)
				button:EnableMouse(false)
				button:SetAlpha(1)
			elseif item.disabled then
				setChecked(button, false, hasCheck)
				button.TitleWash:Hide()
				button.Label:SetFontObject(GameFontDisableSmall)
				button.Label:SetTextColor(0.5, 0.5, 0.5)
				layoutButtonLabel(button, applyIcon(button, item), false, false)
				button.Arrow:Hide()
				button.Highlight:SetAlpha(0)
				button:SetScript("OnClick", nil)
				button:SetScript("OnEnter", nil)
				button:SetScript("OnLeave", nil)
				button:EnableMouse(false)
				button:SetAlpha(0.85)
			else
				button.TitleWash:Hide()
				button.Label:SetFontObject(GameFontHighlightSmall)
				button.Label:SetTextColor(0.95, 0.92, 0.86)
				setChecked(button, item.checked and true or false, hasCheck)
				local hasIcon = applyIcon(button, item)
				if hasIcon or hasCheck then
					layoutButtonLabel(button, hasIcon, false, hasArrow)
				else
					button.Icon:Hide()
					button.Label:ClearAllPoints()
					button.Label:SetPoint("LEFT", 8, 0)
					button.Label:SetPoint("RIGHT", hasArrow and -16 or -6, 0)
				end
				button.Highlight:SetAlpha(1)
				button:EnableMouse(true)
				button:Enable()
				button:SetAlpha(1)

				button:SetScript("OnEnter", function(self)
					cancelCloseSub()
					if hasSub and not isSub then
						ns.menu:_ShowSubmenu(self, item.submenu, item.submenuWidth or SUB_WIDTH)
					elseif not isSub then
						hideSubmenu()
					end
					if item.onEnter then
						item.onEnter(self)
					elseif item.tooltipAbilityID then
						ns.abilityTooltip:Show(self, item.tooltipAbilityID)
					end
				end)
				button:SetScript("OnLeave", function()
					if hasSub and not isSub then
						ns.menu:_ScheduleCloseSub()
					end
					if item.onLeave then
						item.onLeave()
					else
						ns.abilityTooltip:Hide()
					end
				end)
				button:SetScript("OnClick", function()
					if hasSub and not isSub then
						-- Keep root open; flyout already shown on enter.
						ns.menu:_ShowSubmenu(button, item.submenu, item.submenuWidth or SUB_WIDTH)
						return
					end
					if item.keepShownOnClick then
						if item.func then
							item.func()
						end
						if item.checked ~= nil then
							item.checked = not item.checked
							setChecked(button, item.checked, true)
						end
					else
						ns.menu:Hide()
						if item.func then
							item.func()
						end
					end
				end)
			end
		end
	end

	for i = count + 1, #panel.buttons do
		panel.buttons[i]:Hide()
	end

	local contentH = math.max(ROW, count * ROW)
	local parentH = (UIParent and UIParent:GetHeight()) or 800
	local maxOuter = math.max(ROW + PAD * 2, math.floor(parentH * MAX_MENU_RATIO))
	local needOuter = contentH + PAD * 2
	local useScroll = needOuter > maxOuter
	local outerH = useScroll and maxOuter or needOuter
	local contentW = width - PAD * 2 - (useScroll and SCROLL_GUTTER or 0)

	panel.Child:SetSize(contentW, contentH)
	panel:SetSize(width, outerH)
	panel.Scroll:ClearAllPoints()
	if useScroll then
		panel.Scroll:SetPoint("TOPLEFT", PAD, -PAD)
		panel.Scroll:SetPoint("BOTTOMRIGHT", -(PAD + SCROLL_GUTTER), PAD)
		panel.ScrollBar:SetMinMaxValues(0, math.max(0, contentH - (outerH - PAD * 2)))
		panel.ScrollBar:SetValue(0)
		panel.ScrollBar:Show()
		panel.Scroll:SetVerticalScroll(0)
	else
		panel.Scroll:SetPoint("TOPLEFT", PAD, -PAD)
		panel.Scroll:SetPoint("BOTTOMRIGHT", -PAD, PAD)
		panel.ScrollBar:SetMinMaxValues(0, 0)
		panel.ScrollBar:SetValue(0)
		panel.ScrollBar:Hide()
		panel.Scroll:SetVerticalScroll(0)
	end

	for i = 1, count do
		local button = panel.buttons[i]
		button:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
		button:SetPoint("TOPRIGHT", panel.Child, "TOPRIGHT", 0, -(i - 1) * ROW)
	end
end

function ns.menu:_ShowSubmenu(ownerButton, items, width)
	cancelCloseSub()
	local panel = ensureSub()
	openSubOwner = ownerButton
	populate(panel, items, width or SUB_WIDTH, true)
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", ownerButton, "TOPRIGHT", 2, 4)
	panel:Show()
	panel:Raise()
end

function ns.menu:Hide()
	cancelCloseSub()
	openSubOwner = nil
	if subPanel then
		subPanel:Hide()
	end
	if rootPanel then
		rootPanel:Hide()
	end
	if catcherFrame then
		catcherFrame:Hide()
		catcherFrame:EnableKeyboard(false)
	end
end

function ns.menu:IsShown()
	return rootPanel and rootPanel:IsShown()
end

-- items: { text=, icon=, iconTexCoord={l,r,t,b}, isTitle=, checked=, disabled=,
--          func=, keepShownOnClick=, submenu=, submenuWidth=, hasArrow=,
--          tooltipAbilityID=, onEnter=, onLeave= }
-- opts: { width= } optional root width
function ns.menu:Show(items, anchor, opts)
	local frame = ensureRoot()
	local catcher = ensureCatcher()
	opts = opts or {}
	hideSubmenu()

	populate(frame, items, opts.width or DEFAULT_WIDTH, false)

	frame:ClearAllPoints()
	if type(anchor) == "table" and anchor.GetPoint then
		frame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
	else
		local x, y = GetCursorPosition()
		local scale = UIParent:GetEffectiveScale()
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
	end

	catcher:Show()
	catcher:EnableKeyboard(true)
	catcher:SetFrameStrata("FULLSCREEN_DIALOG")
	catcher:SetFrameLevel(1)
	frame:Show()
	frame:Raise()
end
