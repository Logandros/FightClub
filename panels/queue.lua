local _, ns = ...

local panel = {}
ns.panels.queue = panel

-- Queue UI lives only as the Pets right pane (Pets | Team | Queue).
-- No standalone Queue tab; add pets via Pets list → Queue Pet.
local ROW_HEIGHT = 44
local ICON_SIZE = 40
local ICON_PAD = 2
local BACK_LEFT = ICON_SIZE + ICON_PAD + 3 -- strip starts just past the icon

local function showMenu(menu, anchor)
	ns.menu:Show(menu, anchor)
end

local function canPickupPet()
	if InCombatLockdown and InCombatLockdown() then
		return false
	end
	if C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle() then
		return false
	end
	if C_PetBattles and C_PetBattles.GetPVPMatchmakingInfo and C_PetBattles.GetPVPMatchmakingInfo() then
		return false
	end
	if C_PetJournal.IsJournalUnlocked and not C_PetJournal.IsJournalUnlocked() then
		return false
	end
	return true
end

local function createQueueRow(parent)
	local button = CreateFrame("Button", nil, parent)
	button:SetHeight(ROW_HEIGHT)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")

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

	-- Locked leveling pet.
	button.Lock = button:CreateTexture(nil, "OVERLAY", nil, 3)
	button.Lock:SetSize(14, 14)
	button.Lock:SetPoint("BOTTOMRIGHT", button.Icon, "BOTTOMRIGHT", 4, -3)
	button.Lock:SetTexture("Interface\\PetBattles\\PetBattle-LockIcon")
	button.Lock:Hide()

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
		if ns.queue:IsPetLocked(self.petID) then
			GameTooltip:AddLine("Locked: keeps the first leveling slot until level 25", 1, 0.82, 0, true)
		elseif not ns.queue:IsPetPreferred(self.petID) then
			GameTooltip:AddLine("Doesn't meet the loaded team's leveling preferences", 1, 0.45, 0.45, true)
		end
		GameTooltip:AddLine("Drag to Current Team to slot", 0.5, 0.5, 0.5)
		GameTooltip:AddLine("Double-click: send to top", 0.5, 0.5, 0.5)
		GameTooltip:AddLine("Right-click: move / remove", 0.5, 0.5, 0.5)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	-- Same battlepet cursor as Pets list → Current Team slots receive via OnReceiveDrag.
	button:SetScript("OnDragStart", function(self)
		if not canPickupPet() or not self.petID then
			return
		end
		local info = ns.petInfo:Get(self.petID)
		if info and info.isOwned and info.petID and info.canBattle ~= false then
			C_PetJournal.PickupPet(info.petID)
		end
	end)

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
		ns.petInfo:PlaceTypeIcon(button.TypeDecal, info.petType, 36, "RIGHT", nil, nil, -4, 0)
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
	-- Pets that fail the loaded team's leveling preferences read as greyed out.
	local preferred = ns.queue:IsPetPreferred(petID)
	if not preferred then
		button.Name:SetTextColor(0.55, 0.55, 0.55)
	end
	button.Icon:SetAlpha(preferred and 1 or 0.6)

	button.Favorite:SetShown(not not (info and info.isFavorite))
	button.Lock:SetShown(ns.queue:IsPetLocked(petID))

	local level = info and info.level
	ns.ink:ShowRoundLevelBadge(button, level, level ~= nil)
	ns.ink:ApplySpeciesGlow(button, typeIcon and info and info.petType or nil)

	ns.panelSurface:SetRowSelected(button, selected)
end

function panel:OnRowClick(petID, mouseButton, anchor)
	if not petID then
		return
	end
	if mouseButton == "LeftButton" and ns.petInfo:SpellTargetIfTargeting(petID) then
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
	-- Clicking the selected pet again closes its card, like the Pets list.
	if self.selectedPetID == petID and ns.petCard and ns.petCard.frame and ns.petCard.frame:IsShown() then
		self.selectedPetID = nil
		ns.petCard:Hide()
		self:RefreshSidePane()
		return
	end
	self.selectedPetID = petID
	self:RefreshSidePane()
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
	if ns.queue:IsPetLocked(petID) then
		menu[#menu + 1] = {
			text = "Unlock Leveling Pet",
			func = function()
				ns.queue:SetLockedPetID(nil)
			end,
		}
	else
		menu[#menu + 1] = {
			text = "Lock as Leveling Pet",
			func = function()
				ns.queue:SetLockedPetID(petID)
			end,
		}
	end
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

-- Queue menu entries for leveling preferences (defaults, loaded team, pause).
function panel:BuildPreferencesSubmenu()
	local items = {
		{
			text = "Default Preferences…",
			func = function()
				ns.preferences:ShowEditor("default")
			end,
		},
	}
	local teamID = ns.settings.currentTeamID
	local team = teamID and ns.savedTeams[teamID]
	if team then
		items[#items + 1] = {
			text = "Loaded Team's Preferences…",
			func = function()
				ns.preferences:ShowEditor("team", teamID)
			end,
		}
		local groupID = ns.preferences:GetTeamGroupID(team)
		if groupID then
			items[#items + 1] = {
				text = "Loaded Team's Group Preferences…",
				func = function()
					ns.preferences:ShowEditor("group", groupID)
				end,
			}
		end
	end
	items[#items + 1] = {
		text = "Pause Preferences",
		checked = ns.preferences:IsPaused(),
		func = function()
			ns.preferences:SetPaused(not ns.preferences:IsPaused())
		end,
	}
	return items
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
			text = "Leveling Preferences",
			submenu = panel:BuildPreferencesSubmenu(),
		},
		{
			text = "Fill",
			func = function()
				ns.queue:FillFromFiltered()
			end,
		},
		{
			text = "Empty",
			func = function()
				ns.rematchMigrate:ConfirmClearQueue()
			end,
		},
		{
			text = "Import String…",
			func = function()
				ns.rematchMigrate:ShowImportDialog()
			end,
		},
		{
			text = "Export String…",
			func = function()
				local text = ns.teamStrings:ExportQueue()
				if text == "" then
					print(ns.constants.CHAT_PREFIX .. " The leveling queue is empty.")
					return
				end
				ns.rematchMigrate:ShowExportDialog(text, "Queue export ready — Ctrl+C to copy.", "Export Queue")
			end,
		},
		{
			text = "Import from Rematch",
			-- Pets Queue pane imports leveling queue only (Teams → Import pulls teams).
			func = function()
				ns.rematchMigrate:ImportQueueFromRematch()
			end,
		},
		{ text = "Cancel" },
	}
	showMenu(menu, anchor)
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
		self:RefreshSidePane()
		return self.sidePane
	end

	local pane = CreateFrame("Frame", nil, parent)
	pane:SetAllPoints(parent)
	self.sidePane = pane
	self.sideOffset = 0

	local menuBtn = CreateFrame("Button", nil, pane, "UIPanelButtonTemplate")
	menuBtn:SetSize(56, 18)
	menuBtn:SetPoint("TOPLEFT", 8, -6)
	menuBtn:SetText("Queue")
	menuBtn:SetScript("OnClick", function(btn)
		panel:OpenQueueMenu(btn)
	end)
	if ns.ink and ns.ink.StylePillTab then
		ns.ink:StylePillTab(menuBtn, false)
	end
	self.sideMenu = menuBtn

	local status = pane:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	status:SetPoint("LEFT", menuBtn, "RIGHT", 8, 0)
	status:SetPoint("RIGHT", pane, "RIGHT", -8, 0)
	status:SetJustifyH("LEFT")
	status:SetWordWrap(false)
	self.sideStatus = status

	local list = CreateFrame("Frame", nil, pane)
	list:SetPoint("TOPLEFT", 4, -28)
	list:SetPoint("BOTTOMRIGHT", -4, 4)
	if list.SetClipsChildren then
		list:SetClipsChildren(true)
	end
	list.buttons = {}
	self.sideList = list

	list.Scroll = ns.panelSurface:CreateSlimScrollBar(list, 12)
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
		local q = ns.queue:GetQueue()
		local visible = list.visibleCount or 1
		local maxOffset = math.max(0, #q - visible)
		panel.sideOffset = math.max(0, math.min(maxOffset, (panel.sideOffset or 0) - delta))
		if list.Scroll then
			list.Scroll:SetValue(panel.sideOffset)
		end
		panel:UpdateSideList()
	end)
	list:SetScript("OnSizeChanged", function()
		panel:LayoutSideList()
		panel:UpdateSideList()
	end)

	if not self._sideEvents then
		self._sideEvents = true
		ns.events:Register(panel, "PET_JOURNAL_LIST_UPDATE", function()
			panel:RefreshSidePane()
		end)
		ns.events:Register(panel, "FIGHTCLUB_QUEUE_CHANGED", function()
			panel:RefreshSidePane()
		end)
		ns.events:Register(panel, "FIGHTCLUB_SETTINGS_CHANGED", function()
			panel:RefreshSidePane()
		end)
		ns.events:Register(panel, "FIGHTCLUB_TEAMS_CHANGED", function()
			panel:RefreshSidePane()
		end)
	end

	self:RefreshSidePane()
	return pane
end

function panel:LayoutSideList()
	local list = self.sideList
	if not list then
		return
	end
	-- Match Pets list math: full list height, no scrap-nudge (FRAME_HEIGHT 624 ≈ +1 row).
	local height = math.max(0, math.floor((list:GetHeight() or 0) + 0.5))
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

-- Compat for callers that still expect Refresh (side pane only).
function panel:Refresh()
	self:RefreshSidePane()
end
