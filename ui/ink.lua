local _, ns = ...

-- Ink-sketch chrome helpers (thick outlines, cream/gold accents). Chrome only —
-- does not redraw pet art. Round level badges use circular mask textures.
ns.ink = ns.ink or {}

ns.ink.COLOR = {
	panel = { 0.08, 0.09, 0.11, 0.98 },
	wash = { 0.16, 0.14, 0.11, 0.95 },
	well = { 0.11, 0.12, 0.16, 0.96 },
	ink = { 0.04, 0.04, 0.04, 1 },
	cream = { 0.95, 0.92, 0.86, 1 },
	creamDim = { 0.66, 0.62, 0.56, 1 },
	gold = { 0.91, 0.78, 0.47, 1 },
	goldDeep = { 0.78, 0.62, 0.28, 1 },
	tabIdle = { 0.15, 0.13, 0.10, 1 },
	tabIdleText = { 0.66, 0.62, 0.56, 1 },
	tabOn = { 0.91, 0.78, 0.47, 1 },
	tabOnText = { 0.10, 0.08, 0.05, 1 },
	badgeFill = { 0.08, 0.07, 0.04, 1 },
	badgeText = { 1, 0.92, 0.55, 1 },
}

local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- Pet family tint (1-10) for species-gap glow and related chrome.
ns.ink.FAMILY_RGB = {
	{ 0.90, 0.72, 0.55 }, -- Humanoid
	{ 0.78, 0.45, 0.85 }, -- Dragonkin
	{ 0.45, 0.72, 0.95 }, -- Flying
	{ 0.45, 0.85, 0.55 }, -- Undead
	{ 0.78, 0.62, 0.40 }, -- Critter
	{ 0.72, 0.48, 0.95 }, -- Magic
	{ 0.95, 0.55, 0.28 }, -- Elemental
	{ 0.95, 0.78, 0.35 }, -- Beast
	{ 0.29, 0.56, 0.78 }, -- Aquatic
	{ 0.70, 0.75, 0.80 }, -- Mechanical
}

local function setColor(tex, c)
	if tex and c then
		tex:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
	end
end

local function colorTexture(tex, c)
	if tex and c then
		tex:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
	end
end

function ns.ink:GetFamilyColor(petType)
	return petType and self.FAMILY_RGB[petType] or nil
end

-- #3 Glow toward species: family color blooms from the type icon leftward.
function ns.ink:EnsureSpeciesGlow(button)
	if not button or button.SpeciesGlow then
		return button and button.SpeciesGlow
	end
	local glow = button:CreateTexture(nil, "BACKGROUND", nil, 0)
	glow:SetHeight(28)
	glow:Hide()
	button.SpeciesGlow = glow
	return glow
end

function ns.ink:ApplySpeciesGlow(button, petType)
	if not button then
		return
	end
	local glow = self:EnsureSpeciesGlow(button)
	local c = self:GetFamilyColor(petType)
	if not c or not button.TypeDecal or not button.TypeDecal:IsShown() then
		glow:Hide()
		return
	end
	glow:ClearAllPoints()
	glow:SetPoint("TOP", button, "TOP", 0, -6)
	glow:SetPoint("BOTTOM", button, "BOTTOM", 0, 6)
	glow:SetPoint("RIGHT", button.TypeDecal, "LEFT", 2, 0)
	-- Span the mid strip under the name; gradient is nearly clear on the left
	-- so name glyphs stay readable while color blooms toward the species icon.
	if button.Icon then
		glow:SetPoint("LEFT", button.Icon, "RIGHT", 6, 0)
	else
		glow:SetWidth(120)
	end
	if glow.SetGradient and CreateColor then
		glow:SetColorTexture(1, 1, 1, 1)
		glow:SetGradient(
			"HORIZONTAL",
			CreateColor(c[1], c[2], c[3], 0.02),
			CreateColor(c[1], c[2], c[3], 0.55)
		)
	else
		glow:SetColorTexture(c[1], c[2], c[3], 0.28)
	end
	glow:Show()
end

-- Thick ink outline around a frame (outer black + inner cream hairline).
function ns.ink:Stroke(frame, opts)
	if not frame or frame.FightClubInkStroke then
		return frame and frame.FightClubInkStroke
	end
	opts = opts or {}
	local thick = opts.thick or 3
	local stroke = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	stroke:SetAllPoints(frame)
	stroke:SetFrameLevel(math.max(1, (frame:GetFrameLevel() or 1) + (opts.levelDelta or 0)))
	stroke:EnableMouse(false)
	stroke:SetBackdrop({
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = thick,
		insets = { left = thick, right = thick, top = thick, bottom = thick },
	})
	local ink = ns.ink.COLOR.ink
	stroke:SetBackdropBorderColor(ink[1], ink[2], ink[3], 1)
	stroke:SetBackdropColor(0, 0, 0, 0)

	local hair = stroke:CreateTexture(nil, "BORDER", nil, 1)
	hair:SetPoint("TOPLEFT", thick, -thick)
	hair:SetPoint("BOTTOMRIGHT", -thick, thick)
	hair:SetColorTexture(0.35, 0.31, 0.27, 0.85)
	hair:SetDrawLayer("BORDER", 1)
	-- Hollow hairline: use 4 edges instead of full fill.
	hair:Hide()
	local cream = ns.ink.COLOR.creamDim
	local function edge(point, relPoint, w, h, x, y)
		local t = stroke:CreateTexture(nil, "BORDER", nil, 2)
		if w then
			t:SetSize(w, thick > 2 and 1 or 1)
		end
		if h then
			t:SetSize(thick > 2 and 1 or 1, h)
		end
		t:SetPoint(point, stroke, relPoint or point, x or 0, y or 0)
		t:SetColorTexture(cream[1], cream[2], cream[3], 0.55)
		return t
	end
	local inset = thick
	local top = stroke:CreateTexture(nil, "BORDER", nil, 2)
	top:SetHeight(1)
	top:SetPoint("TOPLEFT", inset, -inset)
	top:SetPoint("TOPRIGHT", -inset, -inset)
	top:SetColorTexture(cream[1], cream[2], cream[3], 0.5)
	local bottom = stroke:CreateTexture(nil, "BORDER", nil, 2)
	bottom:SetHeight(1)
	bottom:SetPoint("BOTTOMLEFT", inset, inset)
	bottom:SetPoint("BOTTOMRIGHT", -inset, inset)
	bottom:SetColorTexture(cream[1], cream[2], cream[3], 0.5)
	local left = stroke:CreateTexture(nil, "BORDER", nil, 2)
	left:SetWidth(1)
	left:SetPoint("TOPLEFT", inset, -inset)
	left:SetPoint("BOTTOMLEFT", inset, inset)
	left:SetColorTexture(cream[1], cream[2], cream[3], 0.5)
	local right = stroke:CreateTexture(nil, "BORDER", nil, 2)
	right:SetWidth(1)
	right:SetPoint("TOPRIGHT", -inset, -inset)
	right:SetPoint("BOTTOMRIGHT", -inset, inset)
	right:SetColorTexture(cream[1], cream[2], cream[3], 0.5)

	frame.FightClubInkStroke = stroke
	return stroke
end

function ns.ink:PaintWash(frame, color)
	if not frame then
		return
	end
	color = color or ns.ink.COLOR.wash
	if not frame.FightClubInkWash then
		local wash = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
		wash:SetAllPoints(frame)
		frame.FightClubInkWash = wash
	end
	colorTexture(frame.FightClubInkWash, color)
	frame.FightClubInkWash:Show()
end

-- Round level badge: gold circle rim + dark fill + centered level text.
-- Returns plate, ring, fontString. Also sets parent.LevelPlate/LevelRing/LevelBg
-- and LevelText; sets parent.Level only when opts.bindLevel (pets list) is true.
function ns.ink:CreateRoundLevelBadge(parent, anchorIcon, opts)
	opts = opts or {}
	local size = opts.size or 18
	local ringSize = size + 4

	local ring = parent:CreateTexture(nil, "OVERLAY", nil, 1)
	ring:SetSize(ringSize, ringSize)
	ring:SetTexture(CIRCLE)
	setColor(ring, ns.ink.COLOR.gold)
	ring:Hide()

	local plate = parent:CreateTexture(nil, "OVERLAY", nil, 2)
	plate:SetSize(size, size)
	plate:SetTexture(CIRCLE)
	setColor(plate, ns.ink.COLOR.badgeFill)
	plate:Hide()

	if anchorIcon then
		ring:SetPoint("CENTER", anchorIcon, "BOTTOMRIGHT", opts.x or -2, opts.y or 4)
		plate:SetPoint("CENTER", ring, "CENTER", 0, 0)
	end

	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	fs:SetPoint("CENTER", plate, "CENTER", 0, -0.5)
	fs:SetJustifyH("CENTER")
	local tc = ns.ink.COLOR.badgeText
	fs:SetTextColor(tc[1], tc[2], tc[3])
	fs:Hide()

	parent.LevelRing = ring
	parent.LevelPlate = plate
	parent.LevelBg = plate
	parent.LevelText = fs
	if opts.bindLevel ~= false then
		parent.Level = fs
	end

	return plate, ring, fs
end

function ns.ink:ShowRoundLevelBadge(owner, level, show)
	if not owner then
		return
	end
	local plate = owner.LevelPlate or owner.LevelBg
	local ring = owner.LevelRing
	local fs = owner.LevelText or owner.Level
	if show and level then
		if plate then
			plate:Show()
		end
		if ring then
			ring:Show()
		end
		if fs and fs.SetText then
			fs:SetText(tostring(level))
			fs:Show()
		end
	else
		if plate then
			plate:Hide()
		end
		if ring then
			ring:Hide()
		end
		if fs and fs.Hide then
			fs:Hide()
		end
	end
end

-- Convert an existing square Blizzard level underlay into a round ink badge overlay.
function ns.ink:RestyleBattleLevelBadge(petButton, icon)
	if not petButton or not icon then
		return
	end
	local underlay = petButton.LevelUnderlay
	if underlay then
		underlay:Hide()
	end
	if not petButton.FightClubRoundLevel then
		local plate, ring, fs = self:CreateRoundLevelBadge(petButton, icon, {
			size = 16,
			x = -1,
			y = 2,
			bindLevel = false,
		})
		petButton.FightClubRoundLevel = true
		petButton.FightClubLevelPlate = plate
		petButton.FightClubLevelRing = ring
		petButton.FightClubLevelFS = fs
	end
	local levelFS = petButton.Level
	local levelNum = levelFS and levelFS.GetText and levelFS:GetText()
	if levelFS then
		levelFS:ClearAllPoints()
		levelFS:SetPoint("CENTER", petButton.FightClubLevelPlate, "CENTER", 0, -0.5)
		levelFS:SetDrawLayer("OVERLAY", 3)
	end
	petButton.FightClubLevelPlate:Show()
	petButton.FightClubLevelRing:Show()
	if levelFS and levelNum and levelNum ~= "" then
		levelFS:Show()
	end
end

-- Restyle a tab button into an ink pill (thick black edge, cream/gold fill).
function ns.ink:StylePillTab(tab, selected)
	if not tab then
		return
	end
	if not tab.FightClubInkPill then
		-- Hide stock UIPanelButton art if present.
		if tab.SetNormalTexture then
			tab:SetNormalTexture("")
		end
		if tab.SetPushedTexture then
			tab:SetPushedTexture("")
		end
		if tab.SetHighlightTexture then
			tab:SetHighlightTexture("")
		end
		if tab.SetDisabledTexture then
			tab:SetDisabledTexture("")
		end
		local left = tab.Left or tab.left
		local middle = tab.Middle or tab.middle or tab.Center
		local right = tab.Right or tab.right
		for _, part in pairs({ left, middle, right, tab.LeftSeparator, tab.RightSeparator }) do
			if part and part.Hide then
				part:Hide()
			end
		end

		local bg = CreateFrame("Frame", nil, tab, "BackdropTemplate")
		bg:SetAllPoints(tab)
		bg:SetFrameLevel(math.max(1, tab:GetFrameLevel() - 1))
		bg:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8",
			edgeFile = "Interface\\Buttons\\WHITE8X8",
			edgeSize = 2,
			insets = { left = 2, right = 2, top = 2, bottom = 2 },
		})
		tab.FightClubInkPill = bg

		local hi = tab:CreateTexture(nil, "HIGHLIGHT")
		hi:SetPoint("TOPLEFT", 2, -2)
		hi:SetPoint("BOTTOMRIGHT", -2, 2)
		hi:SetColorTexture(1, 1, 1, 0.08)
		tab.FightClubInkHighlight = hi
	end

	local bg = tab.FightClubInkPill
	local ink = ns.ink.COLOR.ink
	bg:SetBackdropBorderColor(ink[1], ink[2], ink[3], 1)
	if selected then
		local on = ns.ink.COLOR.tabOn
		bg:SetBackdropColor(on[1], on[2], on[3], 1)
		local tt = ns.ink.COLOR.tabOnText
		if tab.Text then
			tab.Text:SetTextColor(tt[1], tt[2], tt[3])
		elseif tab.GetFontString and tab:GetFontString() then
			tab:GetFontString():SetTextColor(tt[1], tt[2], tt[3])
		end
		tab:SetAlpha(1)
	else
		local idle = ns.ink.COLOR.tabIdle
		bg:SetBackdropColor(idle[1], idle[2], idle[3], 1)
		local tt = ns.ink.COLOR.tabIdleText
		if tab.Text then
			tab.Text:SetTextColor(tt[1], tt[2], tt[3])
		elseif tab.GetFontString and tab:GetFontString() then
			tab:GetFontString():SetTextColor(tt[1], tt[2], tt[3])
		end
		tab:SetAlpha(1)
	end
end

-- Apply ink wash + stroke to the main Fight Club window chrome.
function ns.ink:ApplyMainWindow(frame)
	if not frame then
		return
	end

	local wash = ns.ink.COLOR.wash
	if frame.Bg then
		frame.Bg:SetVertexColor(wash[1], wash[2], wash[3], 1)
	end
	if frame.TitleBg then
		frame.TitleBg:SetVertexColor(wash[1] * 0.9, wash[2] * 0.9, wash[3] * 0.9, 1)
	end
	if frame.TopTileStreaks then
		frame.TopTileStreaks:SetVertexColor(0.2, 0.18, 0.14, 0.5)
	end

	self:Stroke(frame, { thick = 3, levelDelta = 20 })

	if frame.TabBar then
		self:PaintWash(frame.TabBar, ns.ink.COLOR.wash)
		self:Stroke(frame.TabBar, { thick = 2, levelDelta = 5 })
	end
	if frame.ChromeBar then
		self:PaintWash(frame.ChromeBar, { 0.12, 0.11, 0.09, 0.9 })
	end
	if frame.Content then
		self:PaintWash(frame.Content, ns.ink.COLOR.well)
		self:Stroke(frame.Content, { thick = 2, levelDelta = 3 })
	end
	if frame.PanelHost then
		-- PanelHost sits on Content; light wash only if no children cover it.
		self:PaintWash(frame.PanelHost, { 0, 0, 0, 0 })
	end
end

function ns.ink:StyleMenuFrame(frame)
	if not frame or not frame.SetBackdrop then
		return
	end
	frame:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 2,
		insets = { left = 2, right = 2, top = 2, bottom = 2 },
	})
	local panel = ns.ink.COLOR.panel
	local ink = ns.ink.COLOR.ink
	frame:SetBackdropColor(panel[1], panel[2], panel[3], 0.98)
	frame:SetBackdropBorderColor(ink[1], ink[2], ink[3], 1)
end
