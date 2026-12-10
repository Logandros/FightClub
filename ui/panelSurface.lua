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
	-- Soft gold wash (Blizzard Pet Journal selection, not Rematch blue).
	selected = { 0.85, 0.70, 0.12, 0.20 },
	hover = { 1, 1, 1, 0.06 },
}

function ns.panelSurface:ApplyRowBackground(texture, kind)
	local c = self.ROW[kind or "normal"] or self.ROW.normal
	texture:SetColorTexture(c[1], c[2], c[3], c[4])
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
