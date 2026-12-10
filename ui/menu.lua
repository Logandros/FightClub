local _, ns = ...

ns.menu = {}

local menuFrame
local catcherFrame
local scrollFrame
local scrollChild
local buttons = {}
local ROW = 24
local WIDTH = 280
local ICON = 18
local PAD = 8
local SCROLL_GUTTER = 16
local MAX_MENU_RATIO = 0.65 -- of UIParent height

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

local function ensureFrame()
	if menuFrame then
		return menuFrame
	end

	menuFrame = CreateFrame("Frame", "FightClubMenuFrame", UIParent, "BackdropTemplate")
	menuFrame:SetFrameStrata("TOOLTIP")
	menuFrame:SetFrameLevel(100)
	menuFrame:SetClampedToScreen(true)
	if ns.ink and ns.ink.StyleMenuFrame then
		ns.ink:StyleMenuFrame(menuFrame)
	else
		menuFrame:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true,
			tileSize = 16,
			edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		menuFrame:SetBackdropColor(0.04, 0.04, 0.06, 0.97)
		menuFrame:SetBackdropBorderColor(0.55, 0.48, 0.28, 0.95)
	end
	menuFrame:EnableMouse(true)
	menuFrame:EnableMouseWheel(true)
	menuFrame:Hide()

	scrollFrame = CreateFrame("ScrollFrame", nil, menuFrame)
	scrollFrame:SetPoint("TOPLEFT", PAD, -PAD)
	scrollFrame:SetPoint("BOTTOMRIGHT", -PAD, PAD)

	scrollChild = CreateFrame("Frame", nil, scrollFrame)
	scrollChild:SetSize(1, 1)
	scrollFrame:SetScrollChild(scrollChild)

	menuFrame.ScrollBar = CreateFrame("Slider", nil, menuFrame)
	menuFrame.ScrollBar:SetPoint("TOPRIGHT", -3, -16)
	menuFrame.ScrollBar:SetPoint("BOTTOMRIGHT", -3, 16)
	menuFrame.ScrollBar:SetMinMaxValues(0, 0)
	menuFrame.ScrollBar:SetValue(0)
	styleSlimScrollBar(menuFrame.ScrollBar)
	menuFrame.ScrollBar:SetScript("OnValueChanged", function(_, value)
		scrollFrame:SetVerticalScroll(value)
	end)
	menuFrame.ScrollBar:Hide()

	local function wheel(_, delta)
		local bar = menuFrame.ScrollBar
		if not bar or not bar:IsShown() then
			return
		end
		local minV, maxV = bar:GetMinMaxValues()
		local nextV = math.max(minV, math.min(maxV, bar:GetValue() - delta * ROW * 3))
		bar:SetValue(nextV)
	end
	menuFrame:SetScript("OnMouseWheel", wheel)
	scrollFrame:EnableMouseWheel(true)
	scrollFrame:SetScript("OnMouseWheel", wheel)

	menuFrame:SetScript("OnHide", function()
		if catcherFrame then
			catcherFrame:Hide()
			catcherFrame:EnableKeyboard(false)
		end
		if ns.abilityTooltip then
			ns.abilityTooltip:Hide()
		end
	end)

	return menuFrame
end

local function getButton(index)
	local button = buttons[index]
	if button then
		return button
	end

	ensureFrame()
	button = CreateFrame("Button", nil, scrollChild)
	button:SetHeight(ROW)
	button:SetPoint("TOPLEFT", 0, -(index - 1) * ROW)
	button:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW)

	-- Title wash strip (shown only for isTitle rows).
	button.TitleWash = button:CreateTexture(nil, "BACKGROUND")
	button.TitleWash:SetAllPoints()
	button.TitleWash:SetColorTexture(0.16, 0.14, 0.11, 0.95)
	button.TitleWash:Hide()

	-- Soft gold hover (Full ink sketch).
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

	button.Label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	button.Label:SetPoint("LEFT", 22, 0)
	button.Label:SetPoint("RIGHT", -6, 0)
	button.Label:SetJustifyH("LEFT")
	button.Label:SetWordWrap(false)

	buttons[index] = button
	return button
end

local function layoutButtonLabel(button, hasIcon, isTitle)
	button.Label:ClearAllPoints()
	if isTitle then
		button.Label:SetPoint("LEFT", 8, 0)
		button.Label:SetPoint("RIGHT", -6, 0)
		return
	end
	local leftAnchor = button.CheckRim or button.Check
	local leftOff = 6
	if hasIcon then
		button.Icon:ClearAllPoints()
		button.Icon:SetPoint("LEFT", leftAnchor, "RIGHT", leftOff, 0)
		button.Icon:Show()
		button.Label:SetPoint("LEFT", button.Icon, "RIGHT", 4, 0)
	else
		button.Icon:Hide()
		button.Label:SetPoint("LEFT", leftAnchor, "RIGHT", leftOff, 0)
	end
	button.Label:SetPoint("RIGHT", -6, 0)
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

function ns.menu:Hide()
	if menuFrame then
		menuFrame:Hide()
	end
	if catcherFrame then
		catcherFrame:Hide()
		catcherFrame:EnableKeyboard(false)
	end
end

function ns.menu:IsShown()
	return menuFrame and menuFrame:IsShown()
end

-- items: { text=, icon=, isTitle=, checked=, disabled=, func=, keepShownOnClick=,
--          tooltipAbilityID=, onEnter=, onLeave= }
function ns.menu:Show(items, anchor)
	local frame = ensureFrame()
	local catcher = ensureCatcher()
	local count = 0

	for i = 1, #items do
		local item = items[i]
		if item and item.text then
			count = count + 1
			local button = getButton(count)
			button:Show()
			button.Label:SetText(item.text)
			local hasCheck = item.checked ~= nil

			if item.isTitle then
				setChecked(button, false, false)
				button.TitleWash:Show()
				button.Label:SetFontObject(GameFontNormal)
				button.Label:SetTextColor(0.91, 0.78, 0.47)
				layoutButtonLabel(button, false, true)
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
				if item.icon then
					button.Icon:SetTexture(item.icon)
					layoutButtonLabel(button, true, false)
				else
					layoutButtonLabel(button, false, false)
				end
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
				if item.icon then
					button.Icon:SetTexture(item.icon)
					layoutButtonLabel(button, true, false)
				elseif hasCheck then
					layoutButtonLabel(button, false, false)
				else
					-- Submenu / action rows (Family >, Cancel) — no checkbox.
					button.Icon:Hide()
					button.Label:ClearAllPoints()
					button.Label:SetPoint("LEFT", 8, 0)
					button.Label:SetPoint("RIGHT", -6, 0)
				end
				button.Highlight:SetAlpha(1)
				button:EnableMouse(true)
				button:Enable()
				button:SetAlpha(1)
				button:SetScript("OnEnter", function(self)
					if item.onEnter then
						item.onEnter(self)
					elseif item.tooltipAbilityID then
						ns.abilityTooltip:Show(self, item.tooltipAbilityID)
					end
				end)
				button:SetScript("OnLeave", function()
					if item.onLeave then
						item.onLeave()
					else
						ns.abilityTooltip:Hide()
					end
				end)
				button:SetScript("OnClick", function()
					-- Hide first so a nested Show() (submenu) is not immediately closed.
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

	for i = count + 1, #buttons do
		buttons[i]:Hide()
	end

	local contentH = math.max(ROW, count * ROW)
	local parentH = (UIParent and UIParent:GetHeight()) or 800
	local maxOuter = math.max(ROW + PAD * 2, math.floor(parentH * MAX_MENU_RATIO))
	local needOuter = contentH + PAD * 2
	local useScroll = needOuter > maxOuter
	local outerH = useScroll and maxOuter or needOuter
	local contentW = WIDTH - PAD * 2 - (useScroll and SCROLL_GUTTER or 0)

	scrollChild:SetSize(contentW, contentH)
	frame:SetSize(WIDTH, outerH)
	scrollFrame:ClearAllPoints()
	if useScroll then
		scrollFrame:SetPoint("TOPLEFT", PAD, -PAD)
		scrollFrame:SetPoint("BOTTOMRIGHT", -(PAD + SCROLL_GUTTER), PAD)
		frame.ScrollBar:SetMinMaxValues(0, math.max(0, contentH - (outerH - PAD * 2)))
		frame.ScrollBar:SetValue(0)
		frame.ScrollBar:Show()
		scrollFrame:SetVerticalScroll(0)
	else
		scrollFrame:SetPoint("TOPLEFT", PAD, -PAD)
		scrollFrame:SetPoint("BOTTOMRIGHT", -PAD, PAD)
		frame.ScrollBar:SetMinMaxValues(0, 0)
		frame.ScrollBar:SetValue(0)
		frame.ScrollBar:Hide()
		scrollFrame:SetVerticalScroll(0)
	end

	for i = 1, count do
		local button = buttons[i]
		button:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
		button:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", 0, -(i - 1) * ROW)
	end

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
