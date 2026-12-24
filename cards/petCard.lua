local _, ns = ...

ns.petCard = {}

local CARD_WIDTH = 340
-- Six stacked ability rows were 144px tall. Two rows of three use 74px, so the card can drop by 70.
local CARD_HEIGHT = 510
local NUM_ABILITIES = 6
local ABILITY_ROW = 36
local ABILITY_COLS = 3
local ABILITY_GAP_X = 4
local ABILITY_GAP_Y = 2
local ABILITY_CELL_W = math.floor((CARD_WIDTH - 32 - (ABILITY_COLS - 1) * ABILITY_GAP_X) / ABILITY_COLS)
local BUTTON_BAR = 40
local MODEL_SIZE = 132
local GOLD_R, GOLD_G, GOLD_B = 1, 0.82, 0

local function qualityName(quality)
	return _G["BATTLE_PET_BREED_QUALITY" .. (quality or 0)]
		or _G["ITEM_QUALITY" .. ((quality or 1) - 1) .. "_DESC"]
		or ""
end

local function familyName(petType)
	return _G["BATTLE_PET_NAME_" .. (petType or 0)] or "Unknown"
end

local function qualityRGB(quality)
	local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[(quality or 1) - 1]
	if color then
		return color.r, color.g, color.b
	end
	return 1, 1, 1
end

local PREVIEW_HEX = "|cff7fff7f"
local MAX_PREVIEW_QUALITY = 4

local function countSharedAbilities(a, b)
	if not a or not b then
		return 0
	end
	local set = {}
	for i = 1, #(a.abilityIDs or {}) do
		set[a.abilityIDs[i]] = true
	end
	local shared = 0
	for i = 1, #(b.abilityIDs or {}) do
		if set[b.abilityIDs[i]] then
			shared = shared + 1
		end
	end
	return shared
end

local function possibleBreedsText(speciesID)
	local list = ns.breed and ns.breed:GetPossible(speciesID)
	if type(list) ~= "table" or #list == 0 then
		return nil
	end
	local names = {}
	for i = 1, #list do
		local breedID = list[i]
		names[#names + 1] = ns.breed:GetName(breedID) or tostring(breedID)
	end
	return table.concat(names, ", ")
end

local function collectedLine(info)
	if not info or not info.speciesID then
		return "Collected: —"
	end
	local owned = ns.roster and ns.roster.GetSpeciesPetIDs and ns.roster:GetSpeciesPetIDs(info.speciesID) or nil
	local count = owned and #owned or 0
	local limit = 3
	if C_PetJournal.GetNumCollectedInfo then
		local ok, num, maxOwned = pcall(C_PetJournal.GetNumCollectedInfo, info.speciesID)
		if ok then
			count = tonumber(num) or count
			limit = tonumber(maxOwned) or limit
		end
	end

	if count <= 0 then
		return format("Collected (0/%d)", limit)
	end

	local parts = {}
	if owned then
		for i = 1, #owned do
			local other = ns.petInfo:Get(owned[i])
			if other and other.valid then
				local bit = tostring(other.level or "?")
				if other.breedName then
					bit = bit .. " " .. other.breedName
				end
				-- Tint by rarity when we have quality colors.
				if other.qualityR then
					bit = format("|cff%02x%02x%02x%s|r", other.qualityR * 255, other.qualityG * 255, other.qualityB * 255, bit)
				end
				parts[#parts + 1] = bit
			end
		end
	end
	if #parts > 0 then
		return format("Collected (%d/%d): %s", count, limit, table.concat(parts, ", "))
	end
	return format("Collected (%d/%d)", count, limit)
end

local function createStatRow(parent, iconCoords)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(160, 18)

	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(16, 16)
	row.Icon:SetPoint("LEFT", 0, 0)
	row.Icon:SetTexture("Interface\\PetBattles\\PetBattle-StatIcons")
	row.Icon:SetTexCoord(iconCoords[1], iconCoords[2], iconCoords[3], iconCoords[4])

	row.Text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.Text:SetPoint("LEFT", row.Icon, "RIGHT", 6, 0)
	row.Text:SetJustifyH("LEFT")
	return row
end

local function createStatusBar(parent, r, g, b)
	local wrap = CreateFrame("Button", nil, parent)
	wrap:SetHeight(14)
	wrap:EnableMouse(true)

	wrap.Back = wrap:CreateTexture(nil, "BACKGROUND")
	wrap.Back:SetPoint("TOPLEFT", 1, -2)
	wrap.Back:SetPoint("BOTTOMRIGHT", -1, 2)
	wrap.Back:SetColorTexture(0.08, 0.08, 0.1, 0.95)

	wrap.Bar = wrap:CreateTexture(nil, "ARTWORK")
	wrap.Bar:SetPoint("TOPLEFT", wrap.Back, "TOPLEFT", 1, -1)
	wrap.Bar:SetHeight(8)
	wrap.Bar:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
	wrap.Bar:SetVertexColor(r, g, b)

	-- Segment ticks for a more finished look.
	wrap.ticks = {}
	for i = 1, 9 do
		local tick = wrap:CreateTexture(nil, "OVERLAY")
		tick:SetColorTexture(0, 0, 0, 0.55)
		tick:SetWidth(1)
		tick:SetPoint("TOP", wrap.Back, "TOPLEFT", 0, -1)
		tick:SetPoint("BOTTOM", wrap.Back, "BOTTOMLEFT", 0, 1)
		wrap.ticks[i] = tick
	end

	wrap.Border = wrap:CreateTexture(nil, "OVERLAY")
	wrap.Border:SetTexture("Interface\\Common\\WhiteIconFrame")
	wrap.Border:SetPoint("TOPLEFT", wrap.Back, "TOPLEFT", -1, 1)
	wrap.Border:SetPoint("BOTTOMRIGHT", wrap.Back, "BOTTOMRIGHT", 1, -1)
	wrap.Border:SetVertexColor(0.55, 0.55, 0.55, 0.7)

	wrap.Label = wrap:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	wrap.Label:SetPoint("LEFT", wrap, "LEFT", 0, 12)
	wrap.Label:SetTextColor(GOLD_R, GOLD_G, GOLD_B)

	wrap:SetScript("OnLeave", GameTooltip_Hide)
	return wrap
end

local function layoutStatusBar(wrap, value, maxValue)
	-- Width can be 0 on the first Update before layout; fall back to the card column.
	local width = (wrap:GetWidth() or 0) - 4
	if width < 20 then
		width = CARD_WIDTH - MODEL_SIZE - 52
	end
	for i = 1, #wrap.ticks do
		local tick = wrap.ticks[i]
		local x = width * (i / 10)
		tick:ClearAllPoints()
		tick:SetPoint("TOP", wrap.Back, "TOPLEFT", x, -1)
		tick:SetPoint("BOTTOM", wrap.Back, "BOTTOMLEFT", x, 1)
	end

	maxValue = tonumber(maxValue) or 0
	value = tonumber(value) or 0
	wrap.value = value
	wrap.maxValue = maxValue
	if maxValue <= 0 then
		wrap.Bar:SetWidth(1)
		wrap.Bar:Hide()
		return 0
	end
	local pct = math.max(0, math.min(1, value / maxValue))
	wrap.Bar:Show()
	wrap.Bar:SetWidth(math.max(1, (width - 2) * pct))
	return pct
end

function ns.petCard:Create()
	-- Rebuild if this is an older card missing XP bar, Expansion label, or the ability grid.
	if self.frame and self.frame.XPBar and self.frame.Expansion and self.frame.AbilityGrid then
		return self.frame
	end
	if self.frame then
		self.frame:Hide()
		self.frame:SetParent(nil)
		self.frame = nil
	end

	-- Child of the main window so closing Fight Club always closes the card.
	local parent = FightClubFrame or UIParent
	local frame = CreateFrame("Frame", "FightClubPetCard", parent, "BackdropTemplate")
	frame:SetSize(CARD_WIDTH, CARD_HEIGHT)
	frame:SetPoint("TOPLEFT", parent, "TOPRIGHT", 8, 0)
	frame:EnableMouse(true)
	frame:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	frame:SetBackdropColor(0.05, 0.055, 0.07, 0.97)
	frame:SetBackdropBorderColor(0.78, 0.7, 0.45, 1)
	frame:Hide()

	-- Soft header wash.
	frame.HeaderWash = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
	frame.HeaderWash:SetPoint("TOPLEFT", 5, -5)
	frame.HeaderWash:SetPoint("TOPRIGHT", -5, -5)
	frame.HeaderWash:SetHeight(72)
	frame.HeaderWash:SetColorTexture(0.18, 0.14, 0.06, 0.35)

	frame.Close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.Close:SetPoint("TOPRIGHT", 2, 2)
	frame.Close:SetFrameLevel(frame:GetFrameLevel() + 20)
	frame.Close:SetScript("OnClick", function()
		ns.petCard:Hide()
	end)
	frame:HookScript("OnHide", function()
		ns.abilityTooltip:Hide()
		ns.notes:Hide()
	end)

	frame.FavoriteStar = frame:CreateTexture(nil, "OVERLAY")
	frame.FavoriteStar:SetSize(18, 18)
	frame.FavoriteStar:SetPoint("TOPRIGHT", frame.Close, "BOTTOMLEFT", -2, -2)
	frame.FavoriteStar:SetAtlas("PetJournal-FavoritesIcon")
	frame.FavoriteStar:Hide()

	-- Header
	frame.IconBorder = frame:CreateTexture(nil, "ARTWORK")
	frame.IconBorder:SetSize(48, 48)
	frame.IconBorder:SetPoint("TOPLEFT", 14, -14)
	frame.IconBorder:SetTexture("Interface\\Common\\WhiteIconFrame")

	frame.Icon = frame:CreateTexture(nil, "ARTWORK")
	frame.Icon:SetSize(42, 42)
	frame.Icon:SetPoint("CENTER", frame.IconBorder, "CENTER")
	frame.Icon:SetTexCoord(0.075, 0.925, 0.075, 0.925)

	frame.Name = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	frame.Name:SetPoint("TOPLEFT", frame.IconBorder, "TOPRIGHT", 10, -2)
	frame.Name:SetPoint("RIGHT", frame.Close, "LEFT", -8, 0)
	frame.Name:SetJustifyH("LEFT")
	frame.Name:SetWordWrap(false)

	frame.SubName = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.SubName:SetPoint("TOPLEFT", frame.Name, "BOTTOMLEFT", 0, -2)
	frame.SubName:SetJustifyH("LEFT")

	frame.Level = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	frame.Level:SetPoint("TOPLEFT", frame.IconBorder, "BOTTOMLEFT", 0, -10)
	frame.Level:SetTextColor(GOLD_R, GOLD_G, GOLD_B)

	frame.FamilyIcon = frame:CreateTexture(nil, "ARTWORK")
	frame.FamilyIcon:SetSize(18, 18)
	frame.FamilyIcon:SetPoint("LEFT", frame.Level, "RIGHT", 10, 0)

	frame.Family = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	frame.Family:SetPoint("LEFT", frame.FamilyIcon, "RIGHT", 4, 0)

	frame.Quality = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	frame.Quality:SetPoint("TOPRIGHT", -16, -64)
	frame.Quality:SetJustifyH("RIGHT")

	frame.Breed = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.Breed:SetPoint("TOPRIGHT", frame.Quality, "BOTTOMRIGHT", 0, -2)
	frame.Breed:SetJustifyH("RIGHT")

	frame.Flags = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	frame.Flags:SetPoint("TOPLEFT", frame.Level, "BOTTOMLEFT", 0, -6)
	frame.Flags:SetJustifyH("LEFT")

	-- Stat preview: click level, quality or breed to see the stats of any combination.
	local function previewHit(region, field, title)
		local hit = CreateFrame("Button", nil, frame)
		hit:SetPoint("TOPLEFT", region, "TOPLEFT", -3, 3)
		hit:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", 3, -3)
		hit:SetFrameLevel(frame:GetFrameLevel() + 5)
		hit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		hit:EnableMouseWheel(true)
		hit:SetScript("OnClick", function(_, button)
			ns.petCard:StepPreview(field, button == "RightButton" and -1 or 1, IsShiftKeyDown())
		end)
		hit:SetScript("OnMouseWheel", function(_, delta)
			ns.petCard:StepPreview(field, delta, IsShiftKeyDown())
		end)
		hit:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText("Preview " .. title, 1, 1, 1)
			GameTooltip:AddLine("Click or scroll to see this pet's stats at another " .. title:lower() .. ". Right-click goes back.", 0.8, 0.8, 0.8, true)
			if field == "level" then
				GameTooltip:AddLine("Hold Shift to move 5 levels.", 0.8, 0.8, 0.8, true)
			end
			GameTooltip:Show()
		end)
		hit:SetScript("OnLeave", GameTooltip_Hide)
		return hit
	end
	frame.LevelHit = previewHit(frame.Level, "level", "Level")
	frame.QualityHit = previewHit(frame.Quality, "quality", "Quality")
	frame.BreedHit = previewHit(frame.Breed, "breed", "Breed")

	frame.PreviewReset = CreateFrame("Button", nil, frame)
	frame.PreviewReset:SetPoint("TOPLEFT", frame.Flags, "TOPLEFT", -2, 2)
	frame.PreviewReset:SetSize(90, 14)
	frame.PreviewReset:SetFrameLevel(frame:GetFrameLevel() + 5)
	frame.PreviewReset:SetScript("OnClick", function()
		ns.petCard:ResetPreview()
	end)
	frame.PreviewReset:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Previewed stats", 1, 1, 1)
		GameTooltip:AddLine("These aren't this pet's real stats. Click to go back.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	frame.PreviewReset:SetScript("OnLeave", GameTooltip_Hide)
	frame.PreviewReset:Hide()

	-- Same row as Flags: expansion name right-aligned. Anchor to Level (not Flags)
	-- so Flags→Expansion does not create a circular SetPoint dependency.
	frame.Expansion = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	frame.Expansion:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
	frame.Expansion:SetPoint("TOP", frame.Level, "BOTTOM", 0, -6)
	frame.Expansion:SetJustifyH("RIGHT")
	frame.Flags:SetPoint("RIGHT", frame.Expansion, "LEFT", -8, 0)

	-- Model stage (right of stats) — fills the empty visual mass Rematch uses.
	frame.ModelStage = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	frame.ModelStage:SetSize(MODEL_SIZE + 8, MODEL_SIZE + 8)
	frame.ModelStage:SetPoint("TOPRIGHT", -12, -108)
	frame.ModelStage:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 12,
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	frame.ModelStage:SetBackdropColor(0.02, 0.02, 0.03, 0.9)
	frame.ModelStage:SetBackdropBorderColor(0.55, 0.48, 0.32, 0.9)

	frame.ModelWash = frame.ModelStage:CreateTexture(nil, "BACKGROUND")
	frame.ModelWash:SetPoint("TOPLEFT", 4, -4)
	frame.ModelWash:SetPoint("BOTTOMRIGHT", -4, 4)
	frame.ModelWash:SetColorTexture(0.25, 0.18, 0.08, 0.25)

	frame.ModelType = frame.ModelStage:CreateTexture(nil, "ARTWORK")
	frame.ModelType:SetSize(72, 72)
	frame.ModelType:SetPoint("CENTER", 0, 0)
	frame.ModelType:SetAlpha(0.18)

	frame.Model = CreateFrame("PlayerModel", nil, frame.ModelStage)
	frame.Model:SetPoint("TOPLEFT", 6, -6)
	frame.Model:SetPoint("BOTTOMRIGHT", -6, 6)
	if ns.npcModel then
		ns.npcModel:AttachDragRotate(frame.Model)
	end

	-- Stats column
	frame.HealthRow = createStatRow(frame, { 0.5, 1, 0.5, 1 })
	frame.HealthRow:SetPoint("TOPLEFT", 16, -118)
	frame.PowerRow = createStatRow(frame, { 0, 0.5, 0, 0.5 })
	frame.PowerRow:SetPoint("TOPLEFT", frame.HealthRow, "BOTTOMLEFT", 0, -4)
	frame.SpeedRow = createStatRow(frame, { 0, 0.5, 0.5, 1 })
	frame.SpeedRow:SetPoint("TOPLEFT", frame.PowerRow, "BOTTOMLEFT", 0, -4)

	-- Keep legacy aliases used nowhere but handy for debugging.
	frame.Health = frame.HealthRow.Text
	frame.Power = frame.PowerRow.Text
	frame.Speed = frame.SpeedRow.Text

	frame.HPBar = createStatusBar(frame, 0.26, 0.78, 0.28)
	frame.HPBar:SetPoint("TOPLEFT", frame.SpeedRow, "BOTTOMLEFT", 0, -14)
	frame.HPBar:SetPoint("RIGHT", frame.ModelStage, "LEFT", -10, 0)
	frame.HPBar.Label:SetText("Health")
	frame.HPBar:SetScript("OnEnter", function(self)
		if not self.maxValue or self.maxValue <= 0 then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Health", GOLD_R, GOLD_G, GOLD_B)
		GameTooltip:AddLine(format("%d / %d", self.value or 0, self.maxValue), 1, 1, 1)
		local missing = math.max(0, (self.maxValue or 0) - (self.value or 0))
		if missing > 0 then
			GameTooltip:AddLine(format("%d health missing", missing), 1, 0.45, 0.45)
		else
			GameTooltip:AddLine("At full health", 0.6, 0.9, 0.6)
		end
		local pct = ((self.value or 0) / self.maxValue) * 100
		GameTooltip:AddLine(format("%.0f%%", pct), 0.75, 0.85, 1)
		GameTooltip:Show()
	end)

	frame.XPBar = createStatusBar(frame, 0.25, 0.55, 0.95)
	frame.XPBar:SetPoint("TOPLEFT", frame.HPBar, "BOTTOMLEFT", 0, -16)
	frame.XPBar:SetPoint("RIGHT", frame.HPBar, "RIGHT", 0, 0)
	frame.XPBar.Label:SetText("Experience")
	frame.XPBar:SetScript("OnEnter", function(self)
		if not self.maxValue or self.maxValue <= 0 then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText("Experience", GOLD_R, GOLD_G, GOLD_B)
			GameTooltip:AddLine(self.tipBody or "Max level", 0.8, 0.8, 0.8, true)
			GameTooltip:Show()
			return
		end
		local xp = self.value or 0
		local maxXp = self.maxValue
		local remain = math.max(0, maxXp - xp)
		local pct = (xp / maxXp) * 100
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Experience", GOLD_R, GOLD_G, GOLD_B)
		GameTooltip:AddLine(format("%d / %d XP", xp, maxXp), 1, 1, 1)
		GameTooltip:AddLine(format("%d XP to next level", remain), 0.65, 0.85, 1)
		GameTooltip:AddLine(format("%.1f%% through this level", pct), 1, 0.82, 0)
		GameTooltip:Show()
	end)

	-- Matchups
	local function createMatchupIcon(parentFrame)
		local button = CreateFrame("Button", nil, parentFrame)
		button:SetSize(100, 22)

		button.Icon = button:CreateTexture(nil, "ARTWORK")
		button.Icon:SetSize(20, 20)
		button.Icon:SetPoint("LEFT", 0, 0)

		button.Label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		button.Label:SetPoint("LEFT", button.Icon, "RIGHT", 4, 0)
		button.Label:SetJustifyH("LEFT")

		button:SetScript("OnLeave", GameTooltip_Hide)
		return button
	end

	frame.StrongLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	frame.StrongLabel:SetPoint("TOPLEFT", frame.XPBar, "BOTTOMLEFT", 0, -14)
	frame.StrongLabel:SetText("Strong vs")
	frame.StrongLabel:SetTextColor(GOLD_R, GOLD_G, GOLD_B)
	frame.StrongButton = createMatchupIcon(frame)
	frame.StrongButton:SetPoint("LEFT", frame.StrongLabel, "RIGHT", 6, 0)
	frame.StrongIcon = frame.StrongButton.Icon

	frame.ToughLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	frame.ToughLabel:SetPoint("LEFT", frame.StrongButton, "RIGHT", 12, 0)
	frame.ToughLabel:SetText("Tough vs")
	frame.ToughLabel:SetTextColor(GOLD_R, GOLD_G, GOLD_B)
	frame.ToughButton = createMatchupIcon(frame)
	frame.ToughButton:SetPoint("LEFT", frame.ToughLabel, "RIGHT", 6, 0)
	frame.ToughIcon = frame.ToughButton.Icon

	-- Abilities
	frame.AbilitiesLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	frame.AbilitiesLabel:SetPoint("TOPLEFT", frame.StrongLabel, "BOTTOMLEFT", 0, -14)
	frame.AbilitiesLabel:SetText("Abilities")
	frame.AbilitiesLabel:SetTextColor(GOLD_R, GOLD_G, GOLD_B)

	frame.AbilityGrid = true
	frame.abilityButtons = {}
	for i = 1, NUM_ABILITIES do
		local button = CreateFrame("Button", nil, frame)
		local col = (i - 1) % ABILITY_COLS
		local row = math.floor((i - 1) / ABILITY_COLS)
		button:SetSize(ABILITY_CELL_W, ABILITY_ROW)
		button:SetPoint(
			"TOPLEFT",
			frame.AbilitiesLabel,
			"BOTTOMLEFT",
			col * (ABILITY_CELL_W + ABILITY_GAP_X),
			-4 - row * (ABILITY_ROW + ABILITY_GAP_Y)
		)

		button.Wash = button:CreateTexture(nil, "BACKGROUND")
		button.Wash:SetAllPoints()
		button.Wash:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)

		-- Family decal stays 24×24. It is not drawn to the right of the spell ability.
		button.TypeDecal = button:CreateTexture(nil, "BORDER")
		button.TypeDecal:SetSize(24, 24)
		button.TypeDecal:SetPoint("RIGHT", -2, 0)
		button.TypeDecal:SetAlpha(0.35)
		button.TypeDecal:Hide()

		button.Icon = button:CreateTexture(nil, "ARTWORK")
		button.Icon:SetSize(20, 20)
		button.Icon:SetPoint("LEFT", 2, 0)

		button.Index = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		button.Index:SetPoint("BOTTOMRIGHT", button.Icon, "BOTTOMRIGHT", 1, -1)
		button.Index:SetText(tostring(((i - 1) % 3) + 1))

		button.Name = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		button.Name:SetPoint("LEFT", button.Icon, "RIGHT", 4, 0)
		button.Name:SetPoint("RIGHT", button, "RIGHT", -2, 0)
		button.Name:SetJustifyH("LEFT")
		button.Name:SetWordWrap(true)
		button.Name:SetMaxLines(2)

		button:SetScript("OnEnter", function(self)
			if self.abilityID then
				ns.abilityTooltip:Show(self, self.abilityID, frame.maxHealth, frame.power, frame.speed)
			end
		end)
		button:SetScript("OnLeave", function()
			ns.abilityTooltip:Hide()
		end)

		frame.abilityButtons[i] = button
	end

	-- Footer meta stack (pinned above buttons).
	frame.Teams = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.Teams:SetPoint("BOTTOMLEFT", 14, BUTTON_BAR)
	frame.Teams:SetPoint("BOTTOMRIGHT", -14, BUTTON_BAR)
	frame.Teams:SetJustifyH("LEFT")

	frame.Similar = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.Similar:SetPoint("BOTTOMLEFT", frame.Teams, "TOPLEFT", 0, 3)
	frame.Similar:SetPoint("BOTTOMRIGHT", frame.Teams, "TOPRIGHT", 0, 3)
	frame.Similar:SetJustifyH("LEFT")
	frame.Similar:SetWordWrap(false)

	frame.PossibleBreeds = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.PossibleBreeds:SetPoint("BOTTOMLEFT", frame.Similar, "TOPLEFT", 0, 3)
	frame.PossibleBreeds:SetPoint("BOTTOMRIGHT", frame.Similar, "TOPRIGHT", 0, 3)
	frame.PossibleBreeds:SetJustifyH("LEFT")
	frame.PossibleBreeds:SetWordWrap(false)

	frame.Collected = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.Collected:SetPoint("BOTTOMLEFT", frame.PossibleBreeds, "TOPLEFT", 0, 3)
	frame.Collected:SetPoint("BOTTOMRIGHT", frame.PossibleBreeds, "TOPRIGHT", 0, 3)
	frame.Collected:SetJustifyH("LEFT")
	frame.Collected:SetWordWrap(false)

	frame.Source = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	-- Anchor to the left cell of the lower ability row so source text stays full width.
	frame.Source:SetPoint("TOPLEFT", frame.abilityButtons[4], "BOTTOMLEFT", 0, -8)
	frame.Source:SetPoint("BOTTOMRIGHT", frame.Collected, "TOPRIGHT", 0, 6)
	frame.Source:SetJustifyH("LEFT")
	frame.Source:SetJustifyV("TOP")
	frame.Source:SetWordWrap(true)
	frame.Source:SetNonSpaceWrap(false)

	-- Actions
	frame.Notes = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.Notes:SetSize(72, 22)
	frame.Notes:SetPoint("BOTTOMLEFT", 12, 10)
	frame.Notes:SetText("Notes")

	frame.Favorite = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.Favorite:SetSize(80, 22)
	frame.Favorite:SetPoint("LEFT", frame.Notes, "RIGHT", 4, 0)
	frame.Favorite:SetText("Favorite")

	frame.Summon = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.Summon:SetSize(72, 22)
	frame.Summon:SetPoint("LEFT", frame.Favorite, "RIGHT", 4, 0)
	frame.Summon:SetText("Summon")

	frame.Rename = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.Rename:SetSize(72, 22)
	frame.Rename:SetPoint("LEFT", frame.Summon, "RIGHT", 4, 0)
	frame.Rename:SetText("Rename")

	self.frame = frame
	return frame
end

-- Preview state is { level, quality, breedID } while the card shows previewed stats.
-- Pets you don't own always preview, starting at Rare level 25.
function ns.petCard:StartPreview(info)
	local frame = self.frame
	if frame.preview then
		return frame.preview
	end
	local possible = ns.breed:GetPossible(info.speciesID)
	local breedID = info.breedID or (possible and possible[1])
	if not breedID or not ns.breed:GetStats(info.speciesID, breedID, 4, 25) then
		return nil
	end
	local owned = info.isOwned and (info.quality or 0) > 0
	frame.preview = {
		level = owned and info.level or 25,
		quality = owned and info.quality or 4,
		breedID = breedID,
	}
	return frame.preview
end

function ns.petCard:StepPreview(field, delta, shift)
	local frame = self.frame
	local info = frame and frame.petKey and ns.petInfo:Get(frame.petKey)
	if not info or not info.valid then
		return
	end
	local preview = self:StartPreview(info)
	if not preview then
		return
	end
	local step = delta > 0 and 1 or -1
	if field == "level" then
		preview.level = math.max(1, math.min(25, preview.level + step * (shift and 5 or 1)))
	elseif field == "quality" then
		local top = math.max(MAX_PREVIEW_QUALITY, info.quality or 0)
		preview.quality = ((preview.quality - 1 + step) % top) + 1
	elseif field == "breed" then
		local list = ns.breed:GetPossible(info.speciesID) or { preview.breedID }
		local index = 1
		for i = 1, #list do
			if list[i] == preview.breedID then
				index = i
			end
		end
		preview.breedID = list[((index - 1 + step) % #list) + 1]
	end
	-- Back on the pet's real values: drop the preview.
	if info.isOwned and preview.level == info.level and preview.quality == info.quality
		and preview.breedID == info.breedID then
		frame.preview = nil
	end
	self:Update(frame.petKey)
end

function ns.petCard:ResetPreview()
	local frame = self.frame
	if frame and frame.preview then
		frame.preview = nil
		self:Update(frame.petKey)
	end
end

function ns.petCard:FindSimilar(info, limit)
	limit = limit or 3
	if not info or not info.speciesID then
		return {}
	end

	local scored = {}
	for petKey in ns.roster:AllPets() do
		local other = ns.petInfo:Get(petKey)
		if other and other.valid and other.speciesID ~= info.speciesID then
			local shared = countSharedAbilities(info, other)
			if shared >= 3 then
				scored[#scored + 1] = { name = other.speciesName or other.name, shared = shared, key = petKey }
			end
		end
	end

	table.sort(scored, function(a, b)
		if a.shared == b.shared then
			return a.name < b.name
		end
		return a.shared > b.shared
	end)

	local names = {}
	local seen = {}
	for i = 1, #scored do
		local speciesName = scored[i].name
		if not seen[speciesName] then
			seen[speciesName] = true
			names[#names + 1] = speciesName
			if #names >= limit then
				break
			end
		end
	end
	return names
end

function ns.petCard:UpdateModel(info)
	local frame = self.frame
	if not frame or not frame.Model then
		return
	end
	if ns.npcModel and ns.npcModel.ModelsEnabled and not ns.npcModel:ModelsEnabled() then
		if frame.ModelStage then
			frame.ModelStage:Show()
		end
		if ns.npcModel.Conceal then
			ns.npcModel:Conceal(frame.Model)
		else
			frame.Model:ClearModel()
			frame.Model:Hide()
		end
		local portrait = ns.npcModel.EnsurePortrait and ns.npcModel:EnsurePortrait(frame, "ModelPortrait", frame.ModelStage)
		local icon = info and (info.icon or (ns.npcModel.IconForSpecies and ns.npcModel:IconForSpecies(info.speciesID)))
		if ns.npcModel.ShowPortrait then
			ns.npcModel:ShowPortrait(portrait, icon, frame.ModelStage, 96)
		end
		local typeIcon = info and ns.petInfo:GetTypeIcon(info.petType)
		if typeIcon and frame.ModelType then
			frame.ModelType:SetTexture(typeIcon)
			frame.ModelType:SetTexCoord(ns.petInfo:GetTypeIconTexCoords(info.petType))
			ns.petInfo:PlaceTypeIcon(frame.ModelType, info.petType, 72, "CENTER", nil, nil, 0, 0)
			frame.ModelType:Show()
		elseif frame.ModelType then
			frame.ModelType:Hide()
		end
		return
	end
	if frame.ModelPortrait then
		frame.ModelPortrait:Hide()
	end
	if frame.ModelStage then
		frame.ModelStage:Show()
	end
	local model = frame.Model
	model:ClearModel()
	model:Show()

	local shown = false
	if info.displayID and model.SetDisplayInfo then
		shown = pcall(model.SetDisplayInfo, model, info.displayID)
	end
	if not shown and info.creatureID and model.SetCreature then
		shown = pcall(model.SetCreature, model, info.creatureID)
	end
	if not shown and info.speciesID and ns.npcModel then
		shown = ns.npcModel:Apply(model, nil, { speciesID = info.speciesID })
	end

	if shown then
		if model.SetCamDistanceScale then
			model:SetCamDistanceScale(1.35)
		end
		if model.SetPosition then
			model:SetPosition(0, 0, -0.1)
		end
		if model.SetRotation then
			model._rot = model._rot or 0.3
			model:SetRotation(model._rot)
		end
		model:Show()
	else
		model:Hide()
	end

	local typeIcon = ns.petInfo:GetTypeIcon(info.petType)
	if typeIcon then
		frame.ModelType:SetTexture(typeIcon)
		frame.ModelType:SetTexCoord(ns.petInfo:GetTypeIconTexCoords(info.petType))
		ns.petInfo:PlaceTypeIcon(frame.ModelType, info.petType, 72, "CENTER", nil, nil, 0, 0)
		frame.ModelType:Show()
	else
		frame.ModelType:Hide()
	end
end

function ns.petCard:Update(petKey)
	local frame = self:Create()
	local info = ns.petInfo:Get(petKey)
	if not info or not info.valid then
		frame:Hide()
		return
	end

	if frame.previewKey ~= petKey then
		frame.preview = nil
		frame.previewKey = petKey
	end
	if not info.isOwned then
		self:StartPreview(info)
	end
	local preview = frame.preview
	local previewHP, previewPower, previewSpeed
	if preview then
		previewHP, previewPower, previewSpeed = ns.breed:GetStats(info.speciesID, preview.breedID, preview.quality, preview.level)
		if not previewHP then
			preview = nil
		end
	end

	frame.petKey = petKey
	frame.maxHealth = info.maxHealth or 1000
	frame.power = info.power or 100
	frame.speed = info.speed or 100

	if info.icon then
		frame.Icon:SetTexture(info.icon)
		frame.Icon:SetDesaturated(not info.isOwned)
	end
	frame.IconBorder:SetVertexColor(info.qualityR or 1, info.qualityG or 1, info.qualityB or 1)

	if info.customName then
		frame.Name:SetText(info.customName)
		frame.Name:SetTextColor(info.qualityR or GOLD_R, info.qualityG or GOLD_G, info.qualityB or GOLD_B)
		frame.SubName:SetText(info.speciesName or "")
		frame.SubName:Show()
	else
		frame.Name:SetText(info.name or "")
		frame.Name:SetTextColor(info.qualityR or GOLD_R, info.qualityG or GOLD_G, info.qualityB or GOLD_B)
		frame.SubName:Hide()
	end

	local flagBits = {}
	if info.isOwned and ns.queue and info.petID and ns.queue:IsPetLeveling(info.petID) then
		flagBits[#flagBits + 1] = "|cff66ccffLeveling|r"
	end
	if info.unique then
		flagBits[#flagBits + 1] = "Unique"
	end
	if info.tradable == false then
		flagBits[#flagBits + 1] = "No Trade"
	end
	if info.isWild then
		flagBits[#flagBits + 1] = "Wild"
	end
	if preview then
		table.insert(flagBits, 1, PREVIEW_HEX .. "Preview|r")
		if not info.isOwned then
			table.insert(flagBits, 2, "Not collected")
		end
	end
	frame.Flags:SetText(table.concat(flagBits, "  ·  "))
	frame.PreviewReset:SetShown(preview ~= nil and info.isOwned)

	local expansionName = info.expansionName
	if frame.Expansion then
		if expansionName and expansionName ~= "" then
			frame.Expansion:SetText(expansionName)
			frame.Expansion:Show()
			frame.Flags:ClearAllPoints()
			frame.Flags:SetPoint("TOPLEFT", frame.Level, "BOTTOMLEFT", 0, -6)
			frame.Flags:SetPoint("RIGHT", frame.Expansion, "LEFT", -8, 0)
		else
			frame.Expansion:SetText("")
			frame.Expansion:Hide()
			frame.Flags:ClearAllPoints()
			frame.Flags:SetPoint("TOPLEFT", frame.Level, "BOTTOMLEFT", 0, -6)
			frame.Flags:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
		end
	end

	if info.isOwned then
		frame.Level:SetText(format("Level %d", info.level or 1))
		frame.Quality:SetText(qualityName(info.quality))
		frame.Quality:SetTextColor(info.qualityR or 1, info.qualityG or 1, info.qualityB or 1)
		frame.Breed:SetText(info.breedName and ("Breed " .. info.breedName) or "")
		frame.Health:SetText(format("%d / %d", info.health or 0, info.maxHealth or 0))
		frame.Power:SetText(tostring(info.power or 0))
		frame.Speed:SetText(tostring(info.speed or 0))
	else
		frame.Level:SetText("Not collected")
		frame.Quality:SetText("")
		frame.Breed:SetText("")
		frame.Health:SetText("—")
		frame.Power:SetText("—")
		frame.Speed:SetText("—")
	end
	if preview then
		frame.Level:SetText(format("%sLevel %d|r", PREVIEW_HEX, preview.level))
		frame.Quality:SetText(qualityName(preview.quality))
		frame.Quality:SetTextColor(qualityRGB(preview.quality))
		frame.Breed:SetText(format("%sBreed %s|r", PREVIEW_HEX, ns.breed:GetName(preview.breedID) or "?"))
		frame.Health:SetText(PREVIEW_HEX .. previewHP .. "|r")
		frame.Power:SetText(PREVIEW_HEX .. previewPower .. "|r")
		frame.Speed:SetText(PREVIEW_HEX .. previewSpeed .. "|r")
		frame.maxHealth, frame.power, frame.speed = previewHP, previewPower, previewSpeed
	end

	frame.Family:SetText(familyName(info.petType))
	local typeIcon = ns.petInfo:GetTypeIcon(info.petType)
	if typeIcon then
		frame.FamilyIcon:SetTexture(typeIcon)
		frame.FamilyIcon:SetTexCoord(ns.petInfo:GetTypeIconTexCoords(info.petType))
		local iconY = ns.petInfo:PlaceTypeIcon(frame.FamilyIcon, info.petType, 18, "LEFT", frame.Level, "RIGHT", 10, 0)
		frame.Family:ClearAllPoints()
		frame.Family:SetPoint("LEFT", frame.FamilyIcon, "RIGHT", 4, -iconY)
		frame.FamilyIcon:Show()
	else
		frame.FamilyIcon:Hide()
		frame.Family:ClearAllPoints()
		frame.Family:SetPoint("LEFT", frame.FamilyIcon, "RIGHT", 4, 0)
	end

	self:UpdateModel(info)

	-- Bars
	if preview then
		frame.HPBar:Show()
		layoutStatusBar(frame.HPBar, previewHP, previewHP)
	elseif info.isOwned and (info.maxHealth or 0) > 0 then
		frame.HPBar:Show()
		layoutStatusBar(frame.HPBar, info.health or 0, info.maxHealth or 0)
	else
		frame.HPBar:Hide()
	end

	if info.isOwned and (info.level or 0) < 25 and (info.maxXp or 0) > 0 then
		frame.XPBar:Show()
		frame.XPBar.tipBody = nil
		layoutStatusBar(frame.XPBar, info.xp or 0, info.maxXp or 0)
	elseif info.isOwned and (info.level or 0) >= 25 then
		frame.XPBar:Show()
		frame.XPBar.tipBody = "This pet is max level."
		layoutStatusBar(frame.XPBar, 1, 1)
		frame.XPBar.Bar:SetVertexColor(0.55, 0.55, 0.6)
	else
		frame.XPBar:Hide()
	end
	if info.isOwned and (info.level or 0) < 25 then
		frame.XPBar.Bar:SetVertexColor(0.25, 0.55, 0.95)
	end

	local function fillMatchup(button, petType, title, body)
		local icon = ns.petInfo:GetTypeIcon(petType)
		if not icon or not petType then
			button:Hide()
			return
		end
		local name = familyName(petType)
		button.Icon:SetTexture(icon)
		button.Icon:SetTexCoord(ns.petInfo:GetTypeIconTexCoords(petType))
		local iconY = ns.petInfo:PlaceTypeIcon(button.Icon, petType, 20, "LEFT", nil, nil, 0, 0)
		button.Icon:SetVertexColor(1, 1, 1, 1)
		button.Label:ClearAllPoints()
		button.Label:SetPoint("LEFT", button.Icon, "RIGHT", 4, -iconY)
		button.Label:SetText(name)
		button.petType = petType
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(title, GOLD_R, GOLD_G, GOLD_B)
			GameTooltip:AddLine(body .. familyName(self.petType), 1, 1, 1, true)
			GameTooltip:Show()
		end)
		button:Show()
	end

	local strongType = ns.typeChart:GetAbilityStrongVs(info.petType) or info.strongFamily
	local toughType = info.toughFamily
	fillMatchup(frame.StrongButton, strongType, "Strong vs", "This pet deals extra damage to ")
	fillMatchup(frame.ToughButton, toughType, "Tough vs", "This pet takes reduced damage from ")

	if info.canBattle == false then
		frame.AbilitiesLabel:SetText("Abilities  |cffaaaaaa(cannot battle)|r")
	else
		frame.AbilitiesLabel:SetText("Abilities")
	end

	for i = 1, NUM_ABILITIES do
		local button = frame.abilityButtons[i]
		local abilityID = info.abilityIDs and info.abilityIDs[i]
		button.abilityID = abilityID
		if abilityID then
			local icon = ns.petInfo:GetAbilityIcon(abilityID)
			button.Icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			local name = info.abilityNames and info.abilityNames[i]
			name = (type(name) == "string" and name) or ("Ability " .. i)
			local levelReq = info.abilityLevels and info.abilityLevels[i]
			if levelReq and levelReq > 1 then
				button.Name:SetText(format("%s |cffaaaaaa(%d)|r", name, levelReq))
			else
				button.Name:SetText(name)
			end
			-- Abilities the shown level hasn't unlocked yet are greyed.
			local shownLevel = preview and preview.level or (info.isOwned and info.level)
			local locked = shownLevel and levelReq and shownLevel < levelReq
			button.Icon:SetDesaturated(info.canBattle == false or not not locked)
			button.Name:SetAlpha(locked and 0.5 or 1)

			-- Custom family icons are omitted from the abilities list.
			if button.TypeDecal then
				button.TypeDecal:SetSize(24, 24)
				ns.petInfo:PlaceTypeIcon(button.TypeDecal, info.petType, 24, "RIGHT", nil, nil, -2, 0)
				button.TypeDecal:Hide()
			end
			button:Show()
		else
			button:Hide()
		end
	end

	-- Source + lore. Prefer Blizzard's colored source text; append lore if room.
	local source = info.sourceText and info.sourceText:gsub("|n", "\n") or ""
	local lore = info.description
	if type(lore) == "string" and lore ~= "" then
		if source ~= "" then
			source = source .. "\n\n|cffc0c0c0" .. lore .. "|r"
		else
			source = "|cffc0c0c0" .. lore .. "|r"
		end
	end
	if #source > 280 then
		source = source:sub(1, 277) .. "..."
	end
	frame.Source:SetText(source)

	frame.Collected:SetText(collectedLine(info))

	local breeds = possibleBreedsText(info.speciesID)
	if breeds then
		frame.PossibleBreeds:SetText("|cffffd100Possible Breeds:|r " .. breeds)
	else
		frame.PossibleBreeds:SetText("|cffffd100Possible Breeds:|r —")
	end

	local similar = self:FindSimilar(info, 2)
	if #similar > 0 then
		frame.Similar:SetText("Similar: " .. table.concat(similar, ", "))
	else
		frame.Similar:SetText("Similar: none found")
	end

	local teamNames = ns.savedTeams and ns.savedTeams.GetNamesForPet and ns.savedTeams:GetNamesForPet(petKey) or {}
	if #teamNames > 0 then
		local text = "Teams: " .. table.concat(teamNames, ", ")
		if #text > 52 then
			text = text:sub(1, 49) .. "..."
		end
		frame.Teams:SetText(text)
	else
		frame.Teams:SetText("Teams: none yet")
	end

	local owned = info.isOwned and info.petID
	frame.Favorite:SetEnabled(not not owned)
	frame.Summon:SetEnabled(not not owned)
	frame.Rename:SetEnabled(not not owned)
	frame.Favorite:SetText((info.isFavorite and "Unfavorite") or "Favorite")
	frame.FavoriteStar:SetShown(not not info.isFavorite)

	frame.Favorite:SetScript("OnClick", function()
		if not info.petID then
			return
		end
		C_PetJournal.SetFavorite(info.petID, info.isFavorite and 0 or 1)
		ns.petInfo:Invalidate(info.petID)
		ns.petCard:Update(petKey)
		if ns.panels and ns.panels.pets and ns.panels.pets.Refresh then
			ns.panels.pets:Refresh()
		else
			ns.events:Fire("FIGHTCLUB_FILTERS_CHANGED")
		end
	end)

	frame.Summon:SetScript("OnClick", function()
		if info.petID then
			C_PetJournal.SummonPetByGUID(info.petID)
		end
	end)

	frame.Rename:SetScript("OnClick", function()
		if not info.petID then
			return
		end
		StaticPopup_Show("FIGHTCLUB_RENAME_PET", info.name, nil, info.petID)
	end)

	frame.Notes:SetScript("OnClick", function()
		local petID = info.isOwned and info.petID or nil
		ns.notes:ShowEditor(info.speciesID, info.name or info.speciesName, frame, petID, info.speciesName or info.name)
	end)
end

function ns.petCard:Show(petKey)
	self:Create()
	local frame = self.frame
	if frame:GetParent() ~= FightClubFrame and FightClubFrame then
		frame:SetParent(FightClubFrame)
	end
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", frame:GetParent(), "TOPRIGHT", 8, 0)
	self:Update(petKey)
	frame:Show()
	frame:Raise()
end

function ns.petCard:Hide()
	ns.notes:Hide()
	if self.frame then
		self.frame:Hide()
	end
	ns.abilityTooltip:Hide()
	if ns.panels and ns.panels.pets and ns.panels.pets.selectedPetKey then
		ns.panels.pets.selectedPetKey = nil
		if ns.panels.pets.UpdateList then
			ns.panels.pets:UpdateList()
		end
	end
end

function ns.petCard:Toggle(petKey)
	if self.frame and self.frame:IsShown() and self.frame.petKey == petKey then
		self:Hide()
		return
	end
	self:Show(petKey)
end

local function applyRename(petID, name)
	if not petID then
		return
	end
	C_PetJournal.SetCustomName(petID, name or "")
	ns.petInfo:Invalidate(petID)
	if ns.petCard.frame and ns.petCard.frame:IsShown() and ns.petCard.frame.petKey == petID then
		ns.petCard:Update(petID)
	end
	ns.events:Fire("FIGHTCLUB_FILTERS_CHANGED")
end

ns.events:Register(ns.petCard, "FIGHTCLUB_TEAMS_CHANGED", function()
	local frame = ns.petCard.frame
	if frame and frame:IsShown() and frame.petKey then
		ns.petCard:Update(frame.petKey)
	end
end)

StaticPopupDialogs["FIGHTCLUB_RENAME_PET"] = {
	text = "Rename %s:",
	button1 = ACCEPT,
	button2 = CANCEL,
	hasEditBox = true,
	maxLetters = 16,
	OnShow = function(dialog, data)
		local box = dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox
		if box then
			local _, customName = C_PetJournal.GetPetInfoByPetID(data)
			box:SetText((type(customName) == "string" and customName) or "")
			box:HighlightText()
		end
	end,
	OnAccept = function(dialog, data)
		local box = dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox
		applyRename(data, box and box:GetText() or "")
	end,
	EditBoxOnEnterPressed = function(editBox, data)
		applyRename(data, editBox:GetText() or "")
		editBox:GetParent():Hide()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}
