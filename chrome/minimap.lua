local _, ns = ...
local C = ns.constants

-- Minimap button: left-click toggles Fight Club, right-click opens Options,
-- drag moves it around the minimap edge. Shown when settings.showMinimapButton.
--
-- Uses LibDBIcon when another loaded addon provides it (most minimap-button
-- collectors only gather LibDBIcon buttons). Fight Club doesn't ship the library;
-- without it, a plain button of its own is used instead.

ns.minimap = {}

local DEFAULT_ANGLE = 200 -- degrees, measured counter-clockwise from the right
local LDB_NAME = "FightClub"
local button
local ldbIcon -- LibDBIcon-1.0, when available

local function onClick(mouseButton)
	if mouseButton == "RightButton" then
		ns.ui:Show()
		ns.ui:SetPanel(C.PANEL_OPTIONS)
	else
		FightClub_ToggleWindow()
		-- Opening from the minimap always lands on the Pets tab.
		if ns.ui.frame and ns.ui.frame:IsShown() then
			ns.ui:SetPanel(C.PANEL_PETS)
		end
	end
end

local function addTooltipLines(tooltip)
	tooltip:AddLine(C.DISPLAY_NAME or "Fight Club", 1, 1, 1)
	tooltip:AddLine("Left-click: open or close", 0.8, 0.8, 0.8)
	tooltip:AddLine("Right-click: options", 0.8, 0.8, 0.8)
	tooltip:AddLine("Drag: move", 0.8, 0.8, 0.8)
end

-- LibDBIcon saves its own { hide, minimapPos } table; start it from our angle.
local function iconDB()
	if type(ns.settings.minimapIcon) ~= "table" then
		ns.settings.minimapIcon = { minimapPos = tonumber(ns.settings.minimapAngle) or DEFAULT_ANGLE }
	end
	return ns.settings.minimapIcon
end

-- Registers with LibDBIcon if available. Returns true when it is in use.
local function setupLibDBIcon()
	if ldbIcon then
		return true
	end
	local stub = _G.LibStub
	local ldb = stub and stub("LibDataBroker-1.1", true)
	local icon = stub and stub("LibDBIcon-1.0", true)
	if not ldb or not icon then
		return false
	end
	local object = ldb:GetDataObjectByName(LDB_NAME) or ldb:NewDataObject(LDB_NAME, {
		type = "launcher",
		label = C.DISPLAY_NAME or "Fight Club",
		icon = C.ICON,
		OnClick = function(_, mouseButton)
			onClick(mouseButton)
		end,
		OnTooltipShow = addTooltipLines,
	})
	if not object then
		return false
	end
	local db = iconDB()
	db.hide = not ns.settings.showMinimapButton
	if not icon:IsRegistered(LDB_NAME) then
		icon:Register(LDB_NAME, object, db)
	end
	ldbIcon = icon
	return true
end

local function place()
	local angle = math.rad(tonumber(ns.settings.minimapAngle) or DEFAULT_ANGLE)
	local radius = (Minimap:GetWidth() / 2) + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function onDragUpdate()
	local mx, my = Minimap:GetCenter()
	local scale = Minimap:GetEffectiveScale()
	local cx, cy = GetCursorPosition()
	cx, cy = cx / scale, cy / scale
	ns.settings.minimapAngle = math.deg(math.atan2(cy - my, cx - mx)) % 360
	place()
end

local function create()
	button = CreateFrame("Button", "FightClubMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local background = button:CreateTexture(nil, "BACKGROUND")
	background:SetSize(20, 20)
	background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	background:SetPoint("TOPLEFT", 7, -5)

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18)
	icon:SetTexture(C.ICON)
	icon:SetPoint("TOPLEFT", 7, -6)
	button.Icon = icon

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetPoint("TOPLEFT")

	button:SetScript("OnClick", function(_, mouseButton)
		onClick(mouseButton)
	end)
	button:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", onDragUpdate)
		GameTooltip:Hide()
	end)
	button:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
	end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		addTooltipLines(GameTooltip)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
end

function ns.minimap:Update()
	if setupLibDBIcon() then
		local db = iconDB()
		db.hide = not ns.settings.showMinimapButton
		if db.hide then
			ldbIcon:Hide(LDB_NAME)
		else
			ldbIcon:Show(LDB_NAME)
		end
		return
	end
	if not ns.settings.showMinimapButton then
		if button then
			button:Hide()
		end
		return
	end
	if not button then
		create()
	end
	place()
	button:Show()
end

ns.events:Register(ns.minimap, "PLAYER_LOGIN", function(self)
	self:Update()
end)
