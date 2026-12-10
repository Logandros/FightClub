local _, ns = ...
local C = ns.constants

ns.ui = ns.ui or {}

local ui = ns.ui

local function setPortrait(frame)
	local portrait = frame.PortraitContainer and frame.PortraitContainer.portrait
		or frame.portrait
	if portrait then
		portrait:SetTexture([[Interface\Icons\PetJournalPortrait]])
	end
end

local function setTitle(frame, text)
	if frame.TitleContainer and frame.TitleContainer.TitleText then
		frame.TitleContainer.TitleText:SetText(text)
	elseif frame.TitleText then
		frame.TitleText:SetText(text)
	end
end

function ui:Initialize()
	local frame = FightClubFrame
	self.frame = frame

	local portrait = frame.PortraitContainer and frame.PortraitContainer.portrait or frame.portrait
	if portrait then
		portrait:SetTexture(C.ICON)
	else
		setPortrait(frame)
	end
	setTitle(frame, C.DISPLAY_NAME)

	frame:SetSize(C.FRAME_WIDTH, C.FRAME_HEIGHT)
	frame:SetScale(ns.settings.frameScale or C.DEFAULT_SCALE)

	self:RestorePosition()
	self:BuildTabs()
	self:CreatePanels()
	self:SetPanel(ns.settings.currentPanel or C.DEFAULT_PANEL)
	self:SetMinimized(ns.settings.minimized and true or false)
	if ns.ink and ns.ink.ApplyMainWindow then
		ns.ink:ApplyMainWindow(frame)
	end
	if ns.chrome and ns.chrome.Setup and frame.ChromeBar then
		ns.chrome:Setup(frame.ChromeBar)
		ns.chrome:ApplyLayout()
	end

	frame:HookScript("OnHide", function()
		ui:SavePosition()
		if ns.petCard then
			ns.petCard:Hide()
		end
		if ns.panels and ns.panels.pets then
			ns.panels.pets.selectedPetKey = nil
		end
	end)

	local function closeLedger()
		if ns.journal and ns.journal:IsActive() then
			HideUIPanel(CollectionsJournal)
			return
		end
		ui:Hide()
	end

	if frame.CloseButton then
		frame.CloseButton:SetScript("OnClick", closeLedger)
	end
	-- PortraitFrameTemplate may keep the close button under TitleContainer.
	if frame.TitleContainer and frame.TitleContainer.CloseButton then
		frame.TitleContainer.CloseButton:SetScript("OnClick", closeLedger)
	end

	-- Title-bar hit owns drag (RegisterForDrag) so we never StartMoving on a
	-- plain frame click — that path was saving bad anchors and snapping the frame.
	local titleHit = CreateFrame("Button", nil, frame)
	titleHit:SetFrameLevel((frame.TitleContainer and frame.TitleContainer:GetFrameLevel() or frame:GetFrameLevel()) + 5)
	titleHit:SetPoint("TOPLEFT", 60, -1)
	titleHit:SetPoint("TOPRIGHT", -32, -1)
	titleHit:SetHeight(22)
	titleHit:RegisterForDrag("LeftButton")
	titleHit:SetScript("OnDragStart", function()
		if ns.journal and ns.journal:IsActive() then
			return
		end
		if not InCombatLockdown() then
			frame:StartMoving()
		end
	end)
	titleHit:SetScript("OnDragStop", function()
		if ns.journal and ns.journal:IsActive() then
			return
		end
		frame:StopMovingOrSizing()
		ui:SavePosition()
	end)
	self.titleHit = titleHit
end

function ui:IsEmbedded()
	return ns.journal and ns.journal:IsActive()
end

function ui:ConfigureEmbed()
	local frame = self.frame
	if not frame or not CollectionsJournal then
		return
	end

	-- Journal mode is always maximized.
	if ns.settings.minimized then
		self:SetMinimized(false)
	end

	-- Like Rematch: empty title/chrome areas must not eat mouse so CollectionsJournal
	-- (the real UIPanel) can be dragged. Child buttons/panels keep their own mouse.
	frame:EnableMouse(false)
	if self.titleHit then
		self.titleHit:EnableMouse(false)
	end
	if frame.TitleContainer then
		frame.TitleContainer:EnableMouse(false)
	end
	if frame.PortraitContainer then
		frame.PortraitContainer:EnableMouse(false)
	end
	-- Keep close usable while the title bar itself passes drag through.
	if frame.CloseButton then
		frame.CloseButton:EnableMouse(true)
	end
	if frame.TitleContainer and frame.TitleContainer.CloseButton then
		frame.TitleContainer.CloseButton:EnableMouse(true)
	end

	-- Widen + tallen CollectionsJournal so Pets | Team | Queue fit. Embed
	-- ignores FRAME_*; without this, panes clip / scrap remains under lists.
	if ns.journal and ns.journal.EnsureCollectionsSize then
		ns.journal:EnsureCollectionsSize()
	elseif ns.journal and ns.journal.EnsureWideCollections then
		ns.journal:EnsureWideCollections()
	end

	-- Match Rematch journal flush: cover Collections' body (and its hidden
	-- NineSlice bottom) so Fight Club's own PortraitFrame bottom bar shows.
	-- Collection tabs hang below CollectionsJournal's bottom edge, so y=-5
	-- does not cover them; Content bottomPad keeps list rows above the bar.
	frame:SetScale(1)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", CollectionsJournal, "TOPLEFT", -10, 5)
	frame:SetPoint("BOTTOMRIGHT", CollectionsJournal, "BOTTOMRIGHT", 10, -5)

	-- Make sure PortraitFrame bottom chrome is visible after re-anchoring.
	local nine = frame.NineSlice
	if nine then
		for _, key in ipairs({
			"BottomEdge", "BottomLeftCorner", "BottomRightCorner",
			"LeftEdge", "RightEdge",
		}) do
			local piece = nine[key]
			if piece then
				piece:SetAlpha(1)
				piece:Show()
			end
		end
	end

	if ns.chrome and ns.chrome.ApplyLayout then
		ns.chrome:ApplyLayout()
	end
	if ns.journal and ns.journal.UpdateCheckboxes then
		ns.journal:UpdateCheckboxes()
	end
end

function ui:ConfigureStandalone()
	local frame = self.frame
	if not frame then
		return
	end

	frame:EnableMouse(true)
	if self.titleHit then
		self.titleHit:EnableMouse(true)
	end
	if frame.TitleContainer then
		frame.TitleContainer:EnableMouse(true)
	end
	if frame.PortraitContainer then
		frame.PortraitContainer:EnableMouse(true)
	end

	frame:SetSize(C.FRAME_WIDTH, C.FRAME_HEIGHT)
	frame:SetScale(ns.settings.frameScale or C.DEFAULT_SCALE)
	self:RestorePosition()
	if ns.settings.minimized then
		self:SetMinimized(true)
	else
		self:SetMinimized(false)
	end
	if ns.chrome and ns.chrome.ApplyLayout then
		ns.chrome:ApplyLayout()
	end
	if ns.journal and ns.journal.UpdateCheckboxes then
		ns.journal:UpdateCheckboxes()
	end
end

function ui:CreatePanels()
	local host = self.frame.PanelHost
	self.panelFrames = {}

	for _, panelID in ipairs(ns.panelOrder) do
		local panel = CreateFrame("Frame", nil, host)
		panel:SetAllPoints()
		panel:Hide()
		panel.panelID = panelID

		local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
		title:SetPoint("TOP", 0, -16)
		title:SetText(ns.panelTitles[panelID])
		panel.Title = title

		local body = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		body:SetPoint("TOPLEFT", 24, -56)
		body:SetPoint("BOTTOMRIGHT", -24, 24)
		body:SetJustifyH("LEFT")
		body:SetJustifyV("TOP")
		body:SetWordWrap(true)
		panel.Body = body

		-- Always register the panel frame first so a Setup error cannot strand the tabs.
		self.panelFrames[panelID] = panel

		local module = ns.panels[panelID]
		if module and module.Setup then
			local ok, err = pcall(module.Setup, module, panel)
			if not ok then
				panel.Title:Show()
				panel.Body:Show()
				panel.Body:SetText("This panel failed to load.\n\n" .. tostring(err))
				print(C.CHAT_PREFIX .. " panel setup error (" .. panelID .. "):", err)
			end
		end
	end

	-- Content placeholder only shows before a real panel body is ready.
	if self.frame.Content and self.frame.Content.Placeholder then
		self.frame.Content.Placeholder:Hide()
	end
end

function ui:SetPanel(panelID)
	if not self.panelFrames[panelID] then
		panelID = C.DEFAULT_PANEL
	end

	ns.settings.currentPanel = panelID

	for id, panel in pairs(self.panelFrames) do
		panel:SetShown(id == panelID and not ns.settings.minimized)
	end

	self:UpdateTabs()
	setTitle(self.frame, format("%s - %s", C.DISPLAY_NAME, ns.panelTitles[panelID] or "Pets"))

	local module = ns.panels[panelID]
	if module and module.OnShow then
		module:OnShow(self.panelFrames[panelID])
	end

	ns.events:Fire("FIGHTCLUB_PANEL_CHANGED", panelID)
end

function ui:SetMinimized(minimized)
	ns.settings.minimized = not not minimized
	local frame = self.frame
	if not frame then
		return
	end

	if ns.settings.minimized then
		frame:SetHeight(C.FRAME_MINIMIZED_HEIGHT)
		if frame.TabBar then
			frame.TabBar:Hide()
		end
		if frame.ChromeBar then
			frame.ChromeBar:Hide()
		end
		if frame.Content then
			frame.Content:Hide()
		end
		if frame.PanelHost then
			frame.PanelHost:Hide()
		end
		setTitle(frame, C.DISPLAY_NAME)
	else
		frame:SetHeight(C.FRAME_HEIGHT)
		if frame.TabBar then
			frame.TabBar:Show()
		end
		if frame.Content then
			frame.Content:Show()
		end
		if frame.PanelHost then
			frame.PanelHost:Show()
		end
		self:SetPanel(ns.settings.currentPanel or C.DEFAULT_PANEL)
		if ns.chrome and ns.chrome.ApplyLayout then
			ns.chrome:ApplyLayout()
		end
	end
end

-- Always re-anchor TOPLEFT to UIParent using GetLeft/GetTop. Raw GetPoint after
-- StartMoving can yield TOPRIGHT/0,0 (or other corners) and the next restore snaps.
function ui:SavePosition()
	local frame = self.frame
	if not frame then
		return
	end
	-- Never persist journal-embedded geometry into the standalone position.
	if self:IsEmbedded() then
		return
	end

	local left = frame:GetLeft()
	local top = frame:GetTop()
	if not left or not top then
		return
	end

	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)

	ns.settings.framePoint = "TOPLEFT"
	ns.settings.frameRelativePoint = "BOTTOMLEFT"
	ns.settings.frameX = left
	ns.settings.frameY = top
end

function ui:RestorePosition()
	local frame = self.frame
	if not frame then
		return
	end

	local point = ns.settings.framePoint
	local relativePoint = ns.settings.frameRelativePoint
	local x = ns.settings.frameX
	local y = ns.settings.frameY

	-- Migrate older CENTER-relative / mixed anchors into TOPLEFT/BOTTOMLEFT.
	if point ~= "TOPLEFT" or relativePoint ~= "BOTTOMLEFT" or type(x) ~= "number" or type(y) ~= "number" then
		frame:ClearAllPoints()
		frame:SetPoint(
			point or "CENTER",
			UIParent,
			relativePoint or "CENTER",
			x or 0,
			y or 0
		)
		self:SavePosition()
		return
	end

	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end

function ui:Show()
	if InCombatLockdown() then
		print(C.CHAT_PREFIX .. " cannot open during combat.")
		return
	end
	-- Prefer journal embed when that mode is enabled and Rematch isn't owning it.
	if ns.settings.useJournalReplacement and ns.journal and ns.journal.CanReplace and ns.journal:CanReplace() then
		ns.journal:OpenCollectionsPets()
		return
	end
	if self:IsEmbedded() then
		self.frame:Show()
		self.frame:Raise()
		return
	end
	self.frame:Show()
	self.frame:Raise()
end

function ui:Hide()
	if self:IsEmbedded() then
		if CollectionsJournal then
			HideUIPanel(CollectionsJournal)
		end
		return
	end
	self:SavePosition()
	self.frame:Hide()
	if ns.petCard then
		ns.petCard:Hide()
	end
end

function ui:Toggle()
	if self:IsEmbedded() then
		if ToggleCollectionsJournal then
			ToggleCollectionsJournal()
		elseif CollectionsJournal then
			HideUIPanel(CollectionsJournal)
		end
		return
	end
	if ns.settings.useJournalReplacement and ns.journal and ns.journal.CanReplace and ns.journal:CanReplace() then
		ns.journal:OpenCollectionsPets()
		return
	end
	if self.frame:IsShown() then
		self:Hide()
	else
		self.frame:Show()
		self.frame:Raise()
	end
end
