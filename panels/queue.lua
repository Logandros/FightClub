local _, ns = ...

local panel = {}
ns.panels.queue = panel

-- Rematch-style normal pet rows (icon + rarity border + type watermark + breed).
local ROW_HEIGHT = 44
local ICON_SIZE = 40
local ICON_PAD = 2
local BACK_LEFT = ICON_SIZE + ICON_PAD + 3 -- strip starts just past the icon

local function showMenu(menu, anchor)
	ns.menu:Show(menu, anchor)
end

local function createQueueRow(parent)
	local button = CreateFrame("Button", nil, parent)
	button:SetHeight(ROW_HEIGHT)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	-- Soft dark bar behind name/breed (icon sits outside it, Rematch-style).
	button.Back = button:CreateTexture(nil, "BACKGROUND", nil, -1)
	button.Back:SetPoint("TOPLEFT", BACK_LEFT, 0)
	button.Back:SetPoint("BOTTOMRIGHT", 0, 0)
	button.Back:SetColorTexture(0.06, 0.06, 0.07, 0.92)

	button.Background = button:CreateTexture(nil, "BACKGROUND")
	button.Background:SetAllPoints()
	ns.panelSurface:ApplyRowBackground(button.Background, "normal")

	button.Highlight = button:CreateTexture(nil, "HIGHLIGHT")
	button.Highlight:SetAllPoints()
	ns.panelSurface:ApplyRowBackground(button.Highlight, "hover")

	button.Icon = button:CreateTexture(nil, "ARTWORK")
	button.Icon:SetSize(ICON_SIZE, ICON_SIZE)
	button.Icon:SetPoint("TOPLEFT", ICON_PAD, -ICON_PAD)
	button.Icon:SetTexCoord(0.075, 0.925, 0.075, 0.925)

	-- Rarity-tinted frame around the icon.
	button.Border = button:CreateTexture(nil, "ARTWORK", nil, 1)
	button.Border:SetTexture("Interface\\Common\\WhiteIconFrame")
	button.Border:SetPoint("TOPLEFT", button.Icon, "TOPLEFT", -1, 1)
	button.Border:SetPoint("BOTTOMRIGHT", button.Icon, "BOTTOMRIGHT", 1, -1)

	-- Dead / injured wash over the icon.
	button.Status = button:CreateTexture(nil, "ARTWORK", nil, 2)
	button.Status:SetPoint("TOPLEFT", button.Icon, "TOPLEFT", 0, 0)
	button.Status:SetPoint("BOTTOMRIGHT", button.Icon, "BOTTOMRIGHT", 0, 0)
	button.Status:SetColorTexture(1, 0.1, 0.1, 0.35)
	button.Status:Hide()

	-- Custom ink family badge sits above SpeciesGlow (BACKGROUND).
	button.TypeDecal = button:CreateTexture(nil, "ARTWORK", nil, 2)
	button.TypeDecal:SetSize(36, 36)
	button.TypeDecal:SetPoint("RIGHT", -4, 0)
	button.TypeDecal:SetAlpha(0.95)

	button.Name = button:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	button.Name:SetJustifyH("LEFT")
	button.Name:SetWordWrap(false)
	button.Name:SetPoint("LEFT", button.Icon, "RIGHT", 8, 0)
	button.Name:SetPoint("RIGHT", -36, 0)
	button.Name:SetTextColor(1, 0.82, 0)
	local font, _, flags = button.Name:GetFont()
	if font then
		button.Name:SetFont(font, 12, flags)
	end

	-- Breed sits on the species emblem (overlay A: outlined gold) — styled in fillQueueRow.
	button.Breed = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	button.Breed:Hide()

	button.Favorite = button:CreateTexture(nil, "OVERLAY")
	button.Favorite:SetSize(20, 20)
	button.Favorite:SetPoint("TOPLEFT", button.Icon, "TOPLEFT", -6, 5)
	button.Favorite:SetAtlas("PetJournal-FavoritesIcon")
	button.Favorite:Hide()

	-- Round ink level badge + species-gap glow (#3 Glow toward species).
	ns.ink:CreateRoundLevelBadge(button, button.Icon, {
		size = 18,
		x = -2,
		y = 4,
		bindLevel = false,
	})
	ns.ink:EnsureSpeciesGlow(button)

	button:SetScript("OnClick", function(self, mouseButton)
		panel:OnRowClick(self.petID, mouseButton, self)
	end)
	button:SetScript("OnEnter", function(self)
		if not self.petID then
			return
		end
		local info = ns.petInfo:Get(self.petID)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local name = info and info.name or self.petID
		if info and info.qualityR then
			GameTooltip:SetText(name, info.qualityR, info.qualityG, info.qualityB)
		else
			GameTooltip:SetText(name, 1, 1, 1)
		end
		if info then
			GameTooltip:AddLine(format("Level %d", info.level or 0), 0.8, 0.8, 0.8)
			if info.breedName then
				GameTooltip:AddLine("Breed: " .. info.breedName, 0.6, 0.9, 1)
			end
			if info.maxXp and info.maxXp > 0 then
				GameTooltip:AddLine(format("XP %d / %d", info.xp or 0, info.maxXp), 0.65, 0.85, 1)
			end
			local health = info.health or 0
			local maxHealth = info.maxHealth or 0
			if maxHealth > 0 then
				GameTooltip:AddLine(format("Health %d / %d", health, maxHealth), 0.7, 0.9, 0.7)
			end
		end
		GameTooltip:AddLine("Double-click: send to top", 0.5, 0.5, 0.5)
		GameTooltip:AddLine("Right-click: move / remove", 0.5, 0.5, 0.5)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)

	return button
end

local function fillQueueRow(button, petID, selected)
	local info = ns.petInfo:Get(petID)
	button.Icon:SetTexture((info and info.icon) or "Interface\\Icons\\INV_Misc_QuestionMark")

	local health = info and info.health or 0
	local maxHealth = info and info.maxHealth or 0
	local dead = info and maxHealth > 0 and health <= 0
	local injured = info and maxHealth > 0 and health > 0 and health < maxHealth

	if dead then
		button.Border:SetVertexColor(1, 0.25, 0.25)
		button.Status:SetAlpha(0.45)
		button.Status:Show()
		button.Icon:SetDesaturated(true)
	elseif injured then
		button.Border:SetVertexColor(info.qualityR or 0.5, info.qualityG or 0.5, info.qualityB or 0.5)
		button.Status:SetAlpha(0.22)
		button.Status:Show()
		button.Icon:SetDesaturated(false)
	else
		button.Border:SetVertexColor(info and info.qualityR or 0.5, info and info.qualityG or 0.5, info and info.qualityB or 0.5)
		button.Status:Hide()
		button.Icon:SetDesaturated(false)
	end

	local typeIcon = info and ns.petInfo:GetTypeIcon(info.petType)
	if typeIcon then
		button.TypeDecal:SetTexture(typeIcon)
		button.TypeDecal:SetTexCoord(ns.petInfo:GetTypeIconTexCoords(info.petType))
		button.TypeDecal:Show()
	else
		button.TypeDecal:Hide()
	end

	button.Name:SetText((info and info.name) or petID)
	button.Name:SetPoint("RIGHT", -44, 0)
	ns.ink:StyleBreedOnEmblem(button, info and info.breedName or nil)

	-- Blizzard Pet Journal uses GameFontNormal gold for names; rarity stays on the icon border.
	if dead then
		button.Name:SetTextColor(1, 0.3, 0.3)
	elseif injured then
		button.Name:SetTextColor(1, 0.75, 0.4)
	else
		button.Name:SetTextColor(1, 0.82, 0)
	end

	button.Favorite:SetShown(not not (info and info.isFavorite))

	local level = info and info.level
	ns.ink:ShowRoundLevelBadge(button, level, level ~= nil)
	ns.ink:ApplySpeciesGlow(button, typeIcon and info and info.petType or nil)

	ns.panelSurface:ApplyRowBackground(button.Background, selected and "selected" or "normal")
end

function panel:LayoutList()
	local list = self.list
	if not list then
		return
	end
	-- Only fully-visible rows (the old +1 overflow clipped the last entry).
	local height = math.max(0, (list:GetHeight() or 200) - 4)
	local need = math.max(1, math.floor(height / ROW_HEIGHT))
	list.buttons = list.buttons or {}
	list.visibleCount = need
	while #list.buttons < need do
		local i = #list.buttons + 1
		local button = createQueueRow(list)
		button:SetPoint("TOPLEFT", 2, -(i - 1) * ROW_HEIGHT)
		button:SetPoint("TOPRIGHT", -18, -(i - 1) * ROW_HEIGHT)
		list.buttons[i] = button
	end
	for i = 1, need do
		local button = list.buttons[i]
		button:SetHeight(ROW_HEIGHT)
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", 2, -(i - 1) * ROW_HEIGHT)
		button:SetPoint("TOPRIGHT", -18, -(i - 1) * ROW_HEIGHT)
	end
	for i = need + 1, #list.buttons do
		list.buttons[i]:Hide()
	end
end

function panel:UpdateList()
	local list = self.list
	if not list then
		return
	end
	local q = ns.queue:GetQueue()
	local visible = list.visibleCount or #(list.buttons or {})
	local offset = self.offset or 0
	local maxOffset = math.max(0, #q - visible)
	if offset > maxOffset then
		offset = maxOffset
		self.offset = offset
	end

	if list.Scroll then
		list.Scroll:SetMinMaxValues(0, maxOffset)
		list.Scroll:SetValue(offset)
		list.Scroll:SetShown(maxOffset > 0)
	end

	if self.status then
		self.status:SetText(format("%d in queue · %s", #q, ns.queue:DescribeSort()))
	end

	for i, button in ipairs(list.buttons or {}) do
		if i > visible then
			button:Hide()
		else
			local index = offset + i
			local entry = q[index]
			local petID = entry and entry.petID
			button.petID = petID
			button.queueIndex = index
			if not petID then
				button:Hide()
			else
				button:Show()
				fillQueueRow(button, petID, self.selectedPetID == petID)
			end
		end
	end
end

function panel:OnRowClick(petID, mouseButton, anchor)
	if not petID then
		return
	end
	if mouseButton == "RightButton" then
		self:OpenPetMenu(petID, anchor)
		return
	end

	local now = GetTime()
	if self.lastClickPetID == petID and (now - (self.lastClickTime or 0)) < 0.35 then
		self.lastClickPetID = nil
		self.lastClickTime = 0
		if not ns.settings.queueActiveSort then
			ns.queue:MoveToTop(petID)
		end
		return
	end
	self.lastClickPetID = petID
	self.lastClickTime = now
	self.selectedPetID = petID
	self:UpdateList()
	if ns.petCard then
		ns.petCard:Show(petID)
	end
end

function panel:OpenPetMenu(petID, anchor)
	local info = ns.petInfo:Get(petID)
	local active = ns.settings.queueActiveSort
	local menu = {
		{ text = info and info.name or petID, isTitle = true },
	}
	if not active then
		menu[#menu + 1] = {
			text = "Move to Top",
			func = function()
				ns.queue:MoveToTop(petID)
			end,
		}
		menu[#menu + 1] = {
			text = "Move Up",
			func = function()
				ns.queue:MoveUp(petID)
			end,
		}
		menu[#menu + 1] = {
			text = "Move Down",
			func = function()
				ns.queue:MoveDown(petID)
			end,
		}
		menu[#menu + 1] = {
			text = "Move to Bottom",
			func = function()
				ns.queue:MoveToBottom(petID)
			end,
		}
	else
		menu[#menu + 1] = { text = "Active Sort is on — manual move disabled", disabled = true }
	end
	menu[#menu + 1] = {
		text = "Remove from Queue",
		func = function()
			ns.queue:RemovePetID(petID)
		end,
	}
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end

function panel:OpenQueueMenu(anchor)
	local mode = ns.settings.queueSortMode or "manual"
	local function applySort(newMode)
		if newMode then
			ns.settings.queueSortMode = newMode
		end
		local m = ns.settings.queueSortMode
		if m == "manual" then
			m = "asc"
		end
		ns.queue:SortQueue(m)
		ns.queue:Process()
	end
	local menu = {
		{ text = "Queue", isTitle = true },
		{ text = "Level order", isTitle = true },
		{
			text = "Ascending Level",
			checked = mode == "asc",
			func = function()
				applySort("asc")
			end,
		},
		{
			text = "Median Level",
			checked = mode == "median",
			func = function()
				applySort("median")
			end,
		},
		{
			text = "Descending Level",
			checked = mode == "desc",
			func = function()
				applySort("desc")
			end,
		},
		{ text = "Also prioritize", isTitle = true },
		{
			text = "Rares First (blue+)",
			checked = not not ns.settings.queueSortRaresFirst,
			func = function()
				ns.settings.queueSortRaresFirst = not ns.settings.queueSortRaresFirst
				applySort()
			end,
		},
		{
			text = "Favorites First",
			checked = not not ns.settings.queueSortFavoritesFirst,
			func = function()
				ns.settings.queueSortFavoritesFirst = not ns.settings.queueSortFavoritesFirst
				applySort()
			end,
		},
		{
			text = "Active Sort",
			checked = not not ns.settings.queueActiveSort,
			func = function()
				ns.settings.queueActiveSort = not ns.settings.queueActiveSort
				if ns.settings.queueActiveSort and (ns.settings.queueSortMode == "manual") then
					ns.settings.queueSortMode = "asc"
				end
				ns.queue:Process()
			end,
		},
		{
			text = "Prefer Living Pets",
			checked = not not ns.settings.queuePreferLiving,
			func = function()
				ns.settings.queuePreferLiving = not ns.settings.queuePreferLiving
				ns.queue:Process()
			end,
		},
		{
			text = "Prefer Full Health",
			checked = not not ns.settings.queuePreferFullHealth,
			func = function()
				ns.settings.queuePreferFullHealth = not ns.settings.queuePreferFullHealth
				ns.queue:Process()
			end,
		},
		{
			text = "Fill Queue",
			func = function()
				ns.queue:FillFromFiltered(false)
			end,
		},
		{
			text = "Fill Queue More",
			func = function()
				ns.queue:FillFromFiltered(true)
			end,
		},
		{
			text = "Empty Queue",
			func = function()
				ns.rematchMigrate:ConfirmClearQueue()
			end,
		},
		{
			text = "Import Queue String…",
			func = function()
				ns.rematchMigrate:ShowImportDialog()
			end,
		},
		{
			text = "Import from Rematch",
			-- Queue panel imports leveling queue only (Teams → Import pulls teams).
			func = function()
				ns.rematchMigrate:ImportQueueFromRematch()
			end,
		},
		{
			text = "Export Queue",
			func = function()
				ns.rematchMigrate:ShowImportDialog(ns.teamStrings:ExportQueue())
			end,
		},
		{ text = "Cancel" },
	}
	showMenu(menu, anchor)
end

function panel:Refresh()
	self:LayoutList()
	self:UpdateList()
	self:RefreshSidePane()
end

-- Compact Queue column embedded on the Pets tab (Pets | Team | Queue).
function panel:AttachSidePane(parent)
	if not parent then
		return
	end
	if self.sidePane then
		self.sidePane:SetParent(parent)
		self.sidePane:ClearAllPoints()
		self.sidePane:SetAllPoints(parent)
		return self.sidePane
	end

	local pane = CreateFrame("Frame", nil, parent)
	pane:SetAllPoints(parent)
	self.sidePane = pane
	self.sideOffset = 0

	local title = pane:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title:SetPoint("TOPLEFT", 8, -8)
	title:SetText("Queue")
	title:SetTextColor(0.91, 0.78, 0.47)
	self.sideTitle = title

	local menuBtn = CreateFrame("Button", nil, pane, "UIPanelButtonTemplate")
	menuBtn:SetSize(56, 18)
	menuBtn:SetPoint("TOPRIGHT", -8, -6)
	menuBtn:SetText("Menu")
	menuBtn:SetScript("OnClick", function(self)
		panel:OpenQueueMenu(self)
	end)
	if ns.ink and ns.ink.StylePillTab then
		ns.ink:StylePillTab(menuBtn, false)
	end
	self.sideMenu = menuBtn

	local status = pane:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	status:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
	status:SetPoint("RIGHT", menuBtn, "LEFT", -6, 0)
	status:SetJustifyH("LEFT")
	status:SetWordWrap(false)
	self.sideStatus = status

	local list = CreateFrame("Frame", nil, pane)
	list:SetPoint("TOPLEFT", 4, -36)
	list:SetPoint("BOTTOMRIGHT", -4, 4)
	if list.SetClipsChildren then
		list:SetClipsChildren(true)
	end
	self.sideList = list

	list.Scroll = ns.panelSurface:CreateSlimScrollBar(list)
	list.Scroll:SetPoint("TOPRIGHT", -2, -2)
	list.Scroll:SetPoint("BOTTOMRIGHT", -2, 2)
	list.Scroll:SetMinMaxValues(0, 0)
	list.Scroll:SetValueStep(1)
	list.Scroll:SetObeyStepOnDrag(true)
	list.Scroll:SetScript("OnValueChanged", function(_, value)
		panel.sideOffset = math.floor(value + 0.5)
		panel:UpdateSideList()
	end)
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta)
		panel.sideOffset = math.max(0, (panel.sideOffset or 0) - delta * 3)
		panel:UpdateSideList()
	end)
	list:SetScript("OnSizeChanged", function()
		panel:LayoutSideList()
		panel:UpdateSideList()
	end)

	self:LayoutSideList()
	self:UpdateSideList()
	return pane
end

function panel:LayoutSideList()
	local list = self.sideList
	if not list then
		return
	end
	local height = math.max(0, (list:GetHeight() or 200) - 4)
	local need = math.max(1, math.floor(height / ROW_HEIGHT))
	list.buttons = list.buttons or {}
	list.visibleCount = need
	while #list.buttons < need do
		local i = #list.buttons + 1
		local button = createQueueRow(list)
		list.buttons[i] = button
	end
	for i = 1, need do
		local button = list.buttons[i]
		button:SetHeight(ROW_HEIGHT)
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", 2, -(i - 1) * ROW_HEIGHT)
		button:SetPoint("TOPRIGHT", -16, -(i - 1) * ROW_HEIGHT)
	end
	for i = need + 1, #list.buttons do
		list.buttons[i]:Hide()
	end
end

function panel:UpdateSideList()
	local list = self.sideList
	if not list then
		return
	end
	local q = ns.queue:GetQueue()
	local visible = list.visibleCount or #(list.buttons or {})
	local offset = self.sideOffset or 0
	local maxOffset = math.max(0, #q - visible)
	if offset > maxOffset then
		offset = maxOffset
		self.sideOffset = offset
	end

	if list.Scroll then
		list.Scroll:SetMinMaxValues(0, maxOffset)
		list.Scroll:SetValue(offset)
		list.Scroll:SetShown(maxOffset > 0)
	end

	if self.sideStatus then
		self.sideStatus:SetText(format("%d · %s", #q, ns.queue:DescribeSort()))
	end

	for i, button in ipairs(list.buttons or {}) do
		if i > visible then
			button:Hide()
		else
			local index = offset + i
			local entry = q[index]
			local petID = entry and entry.petID
			button.petID = petID
			button.queueIndex = index
			if not petID then
				button:Hide()
			else
				button:Show()
				fillQueueRow(button, petID, self.selectedPetID == petID)
			end
		end
	end
end

function panel:RefreshSidePane()
	if not self.sideList then
		return
	end
	self:LayoutSideList()
	self:UpdateSideList()
end

function panel:Setup(frame)
	self.frame = frame
	frame.Body:Hide()
	frame.Title:Hide()
	self.offset = 0

	local bar = CreateFrame("Frame", nil, frame)
	bar:SetPoint("TOPLEFT", 0, -2)
	bar:SetPoint("TOPRIGHT", 0, -2)
	bar:SetHeight(28)
	self.bar = bar

	bar.QueueMenu = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
	bar.QueueMenu:SetSize(90, 22)
	bar.QueueMenu:SetPoint("LEFT", 0, 0)
	bar.QueueMenu:SetText("Queue")
	bar.QueueMenu:SetScript("OnClick", function(self)
		panel:OpenQueueMenu(self)
	end)

	bar.AddPet = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
	bar.AddPet:SetSize(100, 22)
	bar.AddPet:SetPoint("LEFT", bar.QueueMenu, "RIGHT", 6, 0)
	bar.AddPet:SetText("Add Pet…")
	bar.AddPet:SetScript("OnClick", function()
		panel:ShowPetPicker()
	end)

	self.status = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	self.status:SetPoint("LEFT", bar.AddPet, "RIGHT", 12, 0)
	self.status:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
	self.status:SetJustifyH("LEFT")

	local list = ns.panelSurface:Create(frame)
	list:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -4)
	list:SetPoint("BOTTOMRIGHT", 0, 0)
	self.list = list

	list.Scroll = ns.panelSurface:CreateSlimScrollBar(list)
	list.Scroll:SetPoint("TOPRIGHT", -4, -6)
	list.Scroll:SetPoint("BOTTOMRIGHT", -4, 6)
	list.Scroll:SetMinMaxValues(0, 0)
	list.Scroll:SetValueStep(1)
	list.Scroll:SetObeyStepOnDrag(true)
	list.Scroll:SetScript("OnValueChanged", function(_, value)
		panel.offset = math.floor(value + 0.5)
		panel:UpdateList()
	end)
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta)
		panel.offset = math.max(0, (panel.offset or 0) - delta * 3)
		panel:UpdateList()
	end)
	list:SetScript("OnSizeChanged", function()
		panel:LayoutList()
		panel:UpdateList()
	end)

	-- Simple pet picker for Add Pet
	local picker = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	picker:SetPoint("TOPLEFT", list, "TOPLEFT", 20, -20)
	picker:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -20, 20)
	picker:SetFrameStrata("DIALOG")
	picker:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	picker:SetBackdropColor(0.05, 0.06, 0.08, 0.98)
	picker:SetBackdropBorderColor(0.7, 0.65, 0.5, 1)
	picker:Hide()
	picker.Title = picker:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	picker.Title:SetPoint("TOPLEFT", 12, -10)
	picker.Title:SetText("Add to Queue")
	picker.Close = CreateFrame("Button", nil, picker, "UIPanelCloseButton")
	picker.Close:SetPoint("TOPRIGHT", 2, 2)
	picker.Close:SetScript("OnClick", function()
		picker:Hide()
	end)
	picker.Search = CreateFrame("EditBox", nil, picker, "InputBoxTemplate")
	picker.Search:SetAutoFocus(false)
	picker.Search:SetHeight(20)
	picker.Search:SetPoint("TOPLEFT", 16, -32)
	picker.Search:SetPoint("RIGHT", -16, 0)
	picker.Search:SetScript("OnTextChanged", function()
		panel:UpdatePetPicker()
	end)
	picker.buttons = {}
	for i = 1, 12 do
		local button = CreateFrame("Button", nil, picker)
		button:SetHeight(22)
		button:SetPoint("TOPLEFT", 12, -58 - (i - 1) * 22)
		button:SetPoint("TOPRIGHT", -28, -58 - (i - 1) * 22)
		button.Icon = button:CreateTexture(nil, "ARTWORK")
		button.Icon:SetSize(18, 18)
		button.Icon:SetPoint("LEFT", 2, 0)
		button.Label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		button.Label:SetPoint("LEFT", button.Icon, "RIGHT", 6, 0)
		button.Label:SetPoint("RIGHT", -4, 0)
		button.Label:SetJustifyH("LEFT")
		button.Highlight = button:CreateTexture(nil, "HIGHLIGHT")
		button.Highlight:SetAllPoints()
		button.Highlight:SetColorTexture(1, 1, 1, 0.1)
		button:SetScript("OnClick", function(self)
			if self.petID then
				ns.queue:AddPetID(self.petID)
				picker:Hide()
			end
		end)
		picker.buttons[i] = button
	end
	picker.Scroll = ns.panelSurface:CreateSlimScrollBar(picker)
	picker.Scroll:SetPoint("TOPRIGHT", -6, -58)
	picker.Scroll:SetPoint("BOTTOMRIGHT", -6, 12)
	picker.Scroll:SetMinMaxValues(0, 0)
	picker.Scroll:SetValueStep(1)
	picker.Scroll:SetObeyStepOnDrag(true)
	picker.Scroll:SetScript("OnValueChanged", function(_, value)
		picker.offset = math.floor(value + 0.5)
		panel:FillPetPicker()
	end)
	picker:EnableMouseWheel(true)
	picker:SetScript("OnMouseWheel", function(_, delta)
		picker.offset = math.max(0, (picker.offset or 0) - delta * 3)
		panel:FillPetPicker()
	end)
	self.picker = picker

	ns.events:Register(panel, "FIGHTCLUB_QUEUE_CHANGED", function()
		if panel.frame and panel.frame:IsShown() then
			panel:Refresh()
		elseif panel.sideList then
			panel:RefreshSidePane()
		end
	end)
	ns.events:Register(panel, "FIGHTCLUB_ROSTER_UPDATED", function()
		if panel.frame and panel.frame:IsShown() then
			panel:Refresh()
		elseif panel.sideList then
			panel:RefreshSidePane()
		end
		if panel.picker and panel.picker:IsShown() then
			panel:UpdatePetPicker()
		end
	end)

	self:LayoutList()
	self:UpdateList()
end

function panel:ShowPetPicker()
	local picker = self.picker
	picker:Show()
	picker.Search:SetText("")
	self:UpdatePetPicker()
end

function panel:UpdatePetPicker()
	local picker = self.picker
	if not picker or not picker:IsShown() then
		return
	end
	local search = (picker.Search:GetText() or ""):lower()
	local results = {}
	for petID in ns.roster:AllPets() do
		if type(petID) == "string" and ns.queue:PetIDCanLevel(petID) and not ns.queue:IsPetLeveling(petID) then
			local info = ns.petInfo:Get(petID)
			if info and info.valid then
				if search == "" or (info.name and info.name:lower():find(search, 1, true)) then
					results[#results + 1] = petID
				end
			end
		end
	end
	table.sort(results, function(a, b)
		local ia, ib = ns.petInfo:Get(a), ns.petInfo:Get(b)
		local la, lb = ia and ia.level or 0, ib and ib.level or 0
		if la ~= lb then
			return la < lb
		end
		return (ia and ia.name or "") < (ib and ib.name or "")
	end)
	picker.results = results
	picker.offset = 0
	self:FillPetPicker()
end

function panel:FillPetPicker()
	local picker = self.picker
	local results = picker.results or {}
	local offset = picker.offset or 0
	for i, button in ipairs(picker.buttons) do
		local petID = results[offset + i]
		button.petID = petID
		if not petID then
			button:Hide()
		else
			button:Show()
			local info = ns.petInfo:Get(petID)
			button.Icon:SetTexture(info and info.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			button.Label:SetText(info and format("%s  (%d)", info.name, info.level or 0) or petID)
		end
	end
	local maxOffset = math.max(0, #results - #picker.buttons)
	picker.Scroll:SetMinMaxValues(0, maxOffset)
	picker.Scroll:SetValue(offset)
	picker.Scroll:SetShown(maxOffset > 0)
end

function panel:OnShow()
	self:Refresh()
end
