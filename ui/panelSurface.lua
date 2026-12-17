local _, ns = ...

-- List / detail wells use Blizzard's InsetFrameTemplate so every panel shares
-- the same recessed scrolling window. Row washes stay fully transparent except
-- selection — a light header wash was the "overlay that turns black when expanded".
ns.panelSurface = {}

function ns.panelSurface:Paint(_frame)
end

ns.panelSurface.PaintHost = ns.panelSurface.Paint

function ns.panelSurface:Create(parent, name)
	return CreateFrame("Frame", name, parent, "InsetFrameTemplate")
end

function ns.panelSurface:AddDivider(_parent, _relativeLeft)
	-- Inset frames already separate columns; no extra divider line.
end

ns.panelSurface.ROW = {
	normal = { 0, 0, 0, 0 },
	header = { 0, 0, 0, 0 }, -- same as normal — no muddy overlay on collapsed rows
	-- Soft gold wash (ink cream/gold selection, not Rematch blue).
	selected = { 0.91, 0.78, 0.47, 0.18 },
	hover = { 1, 1, 1, 0.06 },
}

function ns.panelSurface:ApplyRowBackground(texture, kind)
	local c = self.ROW[kind or "normal"] or self.ROW.normal
	texture:SetColorTexture(c[1], c[2], c[3], c[4])
end

-- Thin gold frame around a selected list row (Pets list and Queue share it).
-- Frames row.Back (the name bar beside the icon) when present, like the Blizzard
-- journal, otherwise the whole row.
local SELECT_EDGE = 2
local SELECT_COLOR = { 1, 0.82, 0, 0.95 }

local function createSelectionFrame(row)
	local anchor = row.Back or row
	local edges = {}
	for i = 1, 4 do
		-- Below the round level badge (OVERLAY 1-2) so the badge stays on top.
		local tex = row:CreateTexture(nil, "OVERLAY", nil, -1)
		tex:SetColorTexture(SELECT_COLOR[1], SELECT_COLOR[2], SELECT_COLOR[3], SELECT_COLOR[4])
		edges[i] = tex
	end
	-- top, bottom, left, right
	edges[1]:SetPoint("TOPLEFT", anchor, "TOPLEFT")
	edges[1]:SetPoint("TOPRIGHT", anchor, "TOPRIGHT")
	edges[1]:SetHeight(SELECT_EDGE)
	edges[2]:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT")
	edges[2]:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT")
	edges[2]:SetHeight(SELECT_EDGE)
	edges[3]:SetPoint("TOPLEFT", anchor, "TOPLEFT")
	edges[3]:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT")
	edges[3]:SetWidth(SELECT_EDGE)
	edges[4]:SetPoint("TOPRIGHT", anchor, "TOPRIGHT")
	edges[4]:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT")
	edges[4]:SetWidth(SELECT_EDGE)
	row.SelectionEdges = edges
	return edges
end

-- Selected wash plus gold frame for a list row.
function ns.panelSurface:SetRowSelected(row, selected)
	if row.Background then
		self:ApplyRowBackground(row.Background, selected and "selected" or "normal")
	end
	local edges = row.SelectionEdges
	if not edges then
		if not selected then
			return
		end
		edges = createSelectionFrame(row)
	end
	for i = 1, #edges do
		edges[i]:SetShown(selected and true or false)
	end
end

-- Slim track/thumb scrollbar (Pets list / menus). Prefer over UIPanelScrollBarTemplate.
function ns.panelSurface:CreateSlimScrollBar(parent, width)
	width = width or 16
	local bar = CreateFrame("Slider", nil, parent)
	bar:SetWidth(width)
	bar:SetOrientation("VERTICAL")
	bar:SetMinMaxValues(0, 0)
	bar:SetValue(0)
	bar:SetObeyStepOnDrag(true)

	local track = bar:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints()
	track:SetColorTexture(0.1, 0.1, 0.1, 0.8)
	bar.Track = track

	local thumb = bar:CreateTexture(nil, "ARTWORK")
	thumb:SetSize(math.max(10, width - 2), 32)
	thumb:SetColorTexture(0.35, 0.35, 0.35, 1)
	bar:SetThumbTexture(thumb)
	bar.Thumb = thumb

	return bar
end
