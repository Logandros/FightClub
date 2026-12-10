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

-- Pet family tint (1-10) for species glow + row wash (Vito palette).
ns.ink.FAMILY_RGB = {
	{ 0.18, 0.32, 0.62 }, -- Humanoid: dark blue
	{ 0.28, 0.72, 0.38 }, -- Dragonkin: green
	{ 0.92, 0.82, 0.28 }, -- Flying: yellow
	{ 0.35, 0.62, 0.62 }, -- Undead: muted teal
	{ 0.72, 0.55, 0.38 }, -- Critter: light brown
	{ 0.62, 0.35, 0.82 }, -- Magic: purple
	{ 0.92, 0.48, 0.18 }, -- Elemental: orange
	{ 0.85, 0.22, 0.20 }, -- Beast: red
	{ 0.45, 0.72, 0.92 }, -- Aquatic: light blue
	{ 0.62, 0.62, 0.62 }, -- Mechanical: B&W / grayscale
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

-- #3 Glow toward species: family color blooms leftward AND continues behind
-- the type icon (BACKGROUND under TypeDecal ARTWORK/BORDER).
function ns.ink:EnsureSpeciesGlow(button)
	if not button then
		return
	end
	if not button.SpeciesGlow then
		local glow = button:CreateTexture(nil, "BACKGROUND", nil, 0)
		glow:Hide()
		button.SpeciesGlow = glow
	end
	if not button.SpeciesGlowCore then
		-- Soft circular wash centered on the species badge, still under the art.
		local core = button:CreateTexture(nil, "BACKGROUND", nil, 1)
		core:SetTexture(CIRCLE)
		core:Hide()
		button.SpeciesGlowCore = core
	end
	return button.SpeciesGlow, button.SpeciesGlowCore
end

function ns.ink:ApplySpeciesGlow(button, petType)
	if not button then
		return
	end
	local glow, core = self:EnsureSpeciesGlow(button)
	local c = self:GetFamilyColor(petType)
	if not c or not button.TypeDecal or not button.TypeDecal:IsShown() then
		glow:Hide()
		if core then
			core:Hide()
		end
		self:ApplyFamilyRowWash(button, nil)
		return
	end
	-- Soft mid-gap bloom that continues under the species icon (quieter aura).
	glow:ClearAllPoints()
	glow:SetPoint("TOP", button, "TOP", 0, -8)
	glow:SetPoint("BOTTOM", button, "BOTTOM", 0, 8)
	glow:SetPoint("RIGHT", button.TypeDecal, "RIGHT", 4, 0)
	if button.Icon then
		glow:SetPoint("LEFT", button.Icon, "RIGHT", 6, 0)
	else
		glow:SetWidth(120)
	end
	if glow.SetGradient and CreateColor then
		glow:SetColorTexture(1, 1, 1, 1)
		glow:SetGradient(
			"HORIZONTAL",
			CreateColor(c[1], c[2], c[3], 0.01),
			CreateColor(c[1], c[2], c[3], 0.28)
		)
	else
		glow:SetColorTexture(c[1], c[2], c[3], 0.14)
	end
	glow:Show()

	-- Tight, low-alpha halo behind the emblem (was oversized / too loud).
	if core then
		local w = (button.TypeDecal:GetWidth() or 36) * 1.12
		core:ClearAllPoints()
		core:SetSize(w, w)
		core:SetPoint("CENTER", button.TypeDecal, "CENTER", 0, 0)
		core:SetVertexColor(c[1], c[2], c[3], 0.22)
		core:Show()
	end

	self:ApplyFamilyRowWash(button, petType)
end

-- Subtle family-colored wash on the row mid strip (Back), same palette as glow.
function ns.ink:ApplyFamilyRowWash(button, petType)
	if not button or not button.Back then
		return
	end
	local c = self:GetFamilyColor(petType)
	if not c then
		button.Back:SetColorTexture(0.06, 0.06, 0.07, 0.92)
		return
	end
	button.Back:SetColorTexture(c[1], c[2], c[3], 0.14)
end

-- Thin cream-gold ink edge around a Current Team slot (B). Edge-only; no wash / no shrink.
function ns.ink:EnsureTeamSlotBorder(slot)
	if not slot then
		return
	end
	if slot.TeamSlotBorder then
		return slot.TeamSlotBorder
	end
	local cream = self.COLOR.cream
	local gold = self.COLOR.gold
	local r = (cream[1] + gold[1]) * 0.5
	local g = (cream[2] + gold[2]) * 0.5
	local b = (cream[3] + gold[3]) * 0.5
	local border = CreateFrame("Frame", nil, slot)
	border:SetAllPoints(slot)
	border:SetFrameLevel(math.max(1, (slot:GetFrameLevel() or 1) + 1))
	border:EnableMouse(false)
	local thick = 1
	local function edge(w, h, p1, x1, y1, p2, x2, y2)
		local t = border:CreateTexture(nil, "OVERLAY", nil, 7)
		if w then
			t:SetWidth(w)
		end
		if h then
			t:SetHeight(h)
		end
		t:SetPoint(p1, border, p1, x1 or 0, y1 or 0)
		if p2 then
			t:SetPoint(p2, border, p2, x2 or 0, y2 or 0)
		end
		t:SetColorTexture(r, g, b, 0.88)
		return t
	end
	edge(nil, thick, "TOPLEFT", 0, 0, "TOPRIGHT", 0, 0)
	edge(nil, thick, "BOTTOMLEFT", 0, 0, "BOTTOMRIGHT", 0, 0)
	edge(thick, nil, "TOPLEFT", 0, 0, "BOTTOMLEFT", 0, 0)
	edge(thick, nil, "TOPRIGHT", 0, 0, "BOTTOMRIGHT", 0, 0)
	slot.TeamSlotBorder = border
	return border
end

-- Thick ink outline: edge textures ONLY (no BackdropTemplate / no full-rect fill).
-- Never raise frame level above siblings — that covered PanelHost on every tab.
function ns.ink:Stroke(frame, opts)
	if not frame or frame.FightClubInkStroke then
		return frame and frame.FightClubInkStroke
	end
	opts = opts or {}
	local thick = opts.thick or 3
	local ink = ns.ink.COLOR.ink
	local cream = ns.ink.COLOR.creamDim

	local stroke = CreateFrame("Frame", nil, frame)
	stroke:SetAllPoints(frame)
	-- Stay at/under parent level so we never paint over Content / PanelHost.
	stroke:SetFrameLevel(math.max(1, (frame:GetFrameLevel() or 1) + (opts.levelDelta or 0)))
	stroke:EnableMouse(false)

	local function inkEdge(layerSub, w, h, point, x, y, point2, x2, y2)
		local t = stroke:CreateTexture(nil, "OVERLAY", nil, layerSub)
		if w and h then
			t:SetSize(w, h)
		elseif w then
			t:SetWidth(w)
		elseif h then
			t:SetHeight(h)
		end
		t:SetPoint(point, stroke, point, x or 0, y or 0)
		if point2 then
			t:SetPoint(point2, stroke, point2, x2 or 0, y2 or 0)
		end
		t:SetColorTexture(ink[1], ink[2], ink[3], 1)
		return t
	end

	-- Outer ink rim (four sides only).
	inkEdge(1, nil, thick, "TOPLEFT", 0, 0, "TOPRIGHT", 0, 0)
	inkEdge(1, nil, thick, "BOTTOMLEFT", 0, 0, "BOTTOMRIGHT", 0, 0)
	inkEdge(1, thick, nil, "TOPLEFT", 0, 0, "BOTTOMLEFT", 0, 0)
	inkEdge(1, thick, nil, "TOPRIGHT", 0, 0, "BOTTOMRIGHT", 0, 0)

	-- Inner cream hairline.
	local inset = thick
	local top = stroke:CreateTexture(nil, "OVERLAY", nil, 2)
	top:SetHeight(1)
	top:SetPoint("TOPLEFT", inset, -inset)
	top:SetPoint("TOPRIGHT", -inset, -inset)
	top:SetColorTexture(cream[1], cream[2], cream[3], 0.5)
	local bottom = stroke:CreateTexture(nil, "OVERLAY", nil, 2)
	bottom:SetHeight(1)
	bottom:SetPoint("BOTTOMLEFT", inset, inset)
	bottom:SetPoint("BOTTOMRIGHT", -inset, inset)
	bottom:SetColorTexture(cream[1], cream[2], cream[3], 0.5)
	local left = stroke:CreateTexture(nil, "OVERLAY", nil, 2)
	left:SetWidth(1)
	left:SetPoint("TOPLEFT", inset, -inset)
	left:SetPoint("BOTTOMLEFT", inset, inset)
	left:SetColorTexture(cream[1], cream[2], cream[3], 0.5)
	local right = stroke:CreateTexture(nil, "OVERLAY", nil, 2)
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
	-- Fully transparent: hide any prior wash (reload-safe cleanup).
	if color[4] == 0 then
		if frame.FightClubInkWash then
			frame.FightClubInkWash:Hide()
		end
		return
	end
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
	-- Thin gold stroke: only ~1px beyond the fill (was size+4 / bulky).
	local ringSize = opts.ringSize or (size + 2)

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
-- Never wash/stroke Content or PanelHost — that painted a dark sheet over every tab.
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

	-- Outer rim only; levelDelta 0 so we stay under PanelHost / Content children.
	self:Stroke(frame, { thick = 3, levelDelta = 0 })

	if frame.TabBar then
		self:PaintWash(frame.TabBar, ns.ink.COLOR.wash)
		self:Stroke(frame.TabBar, { thick = 2, levelDelta = 0 })
	end
	if frame.ChromeBar then
		self:PaintWash(frame.ChromeBar, { 0.12, 0.11, 0.09, 0.9 })
	end
	-- Clear any prior Content/PanelHost wash or stroke from earlier builds.
	if frame.Content then
		self:PaintWash(frame.Content, { 0, 0, 0, 0 })
		if frame.Content.FightClubInkStroke then
			frame.Content.FightClubInkStroke:Hide()
		end
	end
	if frame.PanelHost then
		self:PaintWash(frame.PanelHost, { 0, 0, 0, 0 })
		if frame.PanelHost.FightClubInkStroke then
			frame.PanelHost.FightClubInkStroke:Hide()
		end
	end
end

function ns.ink:StyleMenuFrame(frame)
	if not frame or not frame.SetBackdrop then
		return
	end
	-- Opaque panel fill only — edge via Stroke (WHITE8X8 edgeFile fills the rect).
	frame:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	-- Warm ink wash (#1a1712-ish), matching Filter mock “Full ink sketch”.
	frame:SetBackdropColor(0.10, 0.09, 0.07, 0.98)
	self:Stroke(frame, { thick = 3, levelDelta = 0 })
end

-- Cream/gold filled disc with dark + / − (expand mock option D).
function ns.ink:EnsureExpandDisc(button)
	if not button or button.ExpandDisc then
		return button and button.ExpandDisc
	end
	local disc = button:CreateTexture(nil, "ARTWORK", nil, 1)
	disc:SetSize(14, 14)
	disc:SetTexture(CIRCLE)
	local cream = ns.ink.COLOR.gold
	disc:SetVertexColor(cream[1], cream[2], cream[3], 1)
	disc:SetPoint("LEFT", 6, 0)
	disc:Hide()

	local glyph = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	glyph:SetPoint("CENTER", disc, "CENTER", 0, 0)
	glyph:SetJustifyH("CENTER")
	glyph:SetTextColor(0.08, 0.07, 0.05, 1)
	glyph:Hide()

	button.ExpandDisc = disc
	button.ExpandGlyph = glyph
	return disc
end

function ns.ink:SetExpandDisc(button, expanded, show)
	if not button then
		return
	end
	self:EnsureExpandDisc(button)
	if not show then
		button.ExpandDisc:Hide()
		button.ExpandGlyph:Hide()
		return
	end
	button.ExpandDisc:Show()
	button.ExpandGlyph:SetText(expanded and "-" or "+")
	button.ExpandGlyph:Show()
end

-- Breed overlay A: gold/cream text + hard black outline on the species emblem
-- (not a dark pill). Anchors to TypeDecal when present.
function ns.ink:StyleBreedOnEmblem(button, breedName)
	if not button then
		return
	end
	local fs = button.Breed
	if not fs then
		return
	end
	if not button.FightClubBreedStyled then
		local font = fs:GetFont()
		if font then
			fs:SetFont(font, 10, "OUTLINE")
		end
		-- #f0d58c cream-gold from breed mock A.
		fs:SetTextColor(0.94, 0.84, 0.55)
		fs:SetJustifyH("RIGHT")
		fs:SetDrawLayer("OVERLAY", 5)
		button.FightClubBreedStyled = true
	end
	fs:ClearAllPoints()
	if button.TypeDecal then
		fs:SetPoint("BOTTOMRIGHT", button.TypeDecal, "BOTTOMRIGHT", 1, -1)
	else
		fs:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -4, 4)
	end
	if breedName and breedName ~= "" then
		fs:SetText(breedName)
		fs:Show()
	else
		fs:SetText("")
		fs:Hide()
	end
end

-- Ink sketched checkbox: gold rim + dark well; gold fill when checked.
function ns.ink:StyleMenuCheck(button, checked)
	if not button then
		return
	end
	if not button.CheckEdge then
		local edge = button:CreateTexture(nil, "ARTWORK", nil, 1)
		edge:SetSize(12, 12)
		edge:SetPoint("LEFT", 5, 0)
		edge:SetColorTexture(0.91, 0.78, 0.47, 0.9)
		button.CheckEdge = edge

		local rim = button:CreateTexture(nil, "ARTWORK", nil, 2)
		rim:SetSize(10, 10)
		rim:SetPoint("CENTER", edge, "CENTER", 0, 0)
		rim:SetColorTexture(0.06, 0.05, 0.04, 1)
		button.CheckRim = rim

		if button.Check then
			button.Check:ClearAllPoints()
			button.Check:SetSize(7, 7)
			button.Check:SetPoint("CENTER", edge, "CENTER", 0, 0)
			button.Check:SetTexture(nil)
			button.Check:SetColorTexture(0.91, 0.78, 0.47, 1)
			button.Check:SetDrawLayer("ARTWORK", 3)
		end
	end
	button.CheckEdge:Show()
	button.CheckRim:Show()
	if button.Check then
		button.Check:SetShown(not not checked)
	end
end
