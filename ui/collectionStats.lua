local _, ns = ...

-- Collection statistics window: owned / total species by family, source and
-- expansion, plus owned pets by breed. Open with /fc stats or the Pets tab.

local module = {}
ns.collectionStats = module

local WIDTH = 480
local ROW_HEIGHT = 22
local MAX_ROWS = 16
local BAR_WIDTH = 130

local TABS = {
	{ key = "family", label = "Family" },
	{ key = "source", label = "Source" },
	{ key = "expansion", label = "Expansion" },
	{ key = "breed", label = "Breed" },
}

local RARE = 4 -- quality 4 = Rare

local function sourceIDFor(text, numSources)
	text = type(text) == "string" and text:lower() or ""
	if text == "" then
		return nil
	end
	for sourceID = 1, numSources do
		local label = _G["BATTLE_PET_SOURCE_" .. sourceID]
		if type(label) == "string" and text:find(label:lower(), 1, true) then
			return sourceID
		end
	end
	return nil
end

local function bucket(map, key, label, order)
	local entry = map[key]
	if not entry then
		entry = { label = label, order = order or 0, species = 0, owned = 0, pets = 0, max = 0, rare = 0 }
		map[key] = entry
	end
	return entry
end

-- Counts everything once per open. Species are counted from the roster,
-- which lists each owned pet and each species you are missing.
function module:Collect()
	local numSources = C_PetJournal.GetNumPetSources and C_PetJournal.GetNumPetSources() or 0
	local species = {} -- speciesID -> { info, owned }
	local data = {
		family = {},
		source = {},
		expansion = {},
		breed = {},
		totalSpecies = 0,
		ownedSpecies = 0,
		pets = 0,
		max = 0,
		rare = 0,
	}

	for key in ns.roster:AllPets() do
		local info = ns.petInfo:Get(key)
		if info and info.valid and info.speciesID then
			local entry = species[info.speciesID]
			if type(key) == "string" then
				if not entry then
					entry = { info = info, owned = true, pets = {} }
					species[info.speciesID] = entry
				end
				entry.owned = true
				entry.pets[#entry.pets + 1] = info
			elseif not entry and info.obtainable ~= false then
				species[info.speciesID] = { info = info, owned = false, pets = {} }
			end
		end
	end

	for _, entry in pairs(species) do
		local info = entry.info
		local groups = {}
		if info.petType then
			groups[#groups + 1] = bucket(data.family, info.petType,
				_G["BATTLE_PET_NAME_" .. info.petType] or ("Family " .. info.petType), info.petType)
		end
		local sourceID = sourceIDFor(info.sourceText, numSources)
		groups[#groups + 1] = bucket(data.source, sourceID or 0,
			sourceID and _G["BATTLE_PET_SOURCE_" .. sourceID] or "Other", sourceID or 99)
		if info.expansionID ~= nil then
			groups[#groups + 1] = bucket(data.expansion, info.expansionID,
				info.expansionName or ("Expansion " .. info.expansionID), info.expansionID)
		else
			groups[#groups + 1] = bucket(data.expansion, -1, "Unknown", 99)
		end

		data.totalSpecies = data.totalSpecies + 1
		if entry.owned then
			data.ownedSpecies = data.ownedSpecies + 1
		end
		for _, group in ipairs(groups) do
			group.species = group.species + 1
			if entry.owned then
				group.owned = group.owned + 1
			end
		end

		for _, pet in ipairs(entry.pets) do
			local isMax = (pet.level or 0) >= 25
			local isRare = (pet.quality or 0) >= RARE
			data.pets = data.pets + 1
			data.max = data.max + (isMax and 1 or 0)
			data.rare = data.rare + (isRare and 1 or 0)
			for _, group in ipairs(groups) do
				group.pets = group.pets + 1
				group.max = group.max + (isMax and 1 or 0)
				group.rare = group.rare + (isRare and 1 or 0)
			end
			if pet.canBattle then
				local breed = bucket(data.breed, pet.breedName or "?", pet.breedName or "Unknown", pet.breedID or 99)
				breed.pets = breed.pets + 1
				breed.max = breed.max + (isMax and 1 or 0)
				breed.rare = breed.rare + (isRare and 1 or 0)
			end
		end
	end
	return data
end

local function sortedRows(map, byCount)
	local rows = {}
	for _, entry in pairs(map) do
		rows[#rows + 1] = entry
	end
	table.sort(rows, function(a, b)
		if byCount and a.pets ~= b.pets then
			return a.pets > b.pets
		end
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.label < b.label
	end)
	return rows
end

local function percent(part, whole)
	if not whole or whole <= 0 then
		return 0
	end
	return math.floor(part * 100 / whole + 0.5)
end

function module:Render()
	local frame = self.window
	local data = self.data
	if not frame or not data then
		return
	end
	local tab = frame.tab or "family"
	for _, button in ipairs(frame.Tabs) do
		local active = button.key == tab
		button:SetEnabled(not active)
	end

	frame.Summary:SetText(format(
		"Species %d / %d (%d%%)   ·   Pets %d   ·   Level 25: %d   ·   Rare: %d",
		data.ownedSpecies, data.totalSpecies, percent(data.ownedSpecies, data.totalSpecies),
		data.pets, data.max, data.rare
	))

	local isBreed = tab == "breed"
	for _, t in ipairs(TABS) do
		if t.key == tab then
			frame.HeaderLeft:SetText(t.label)
		end
	end
	frame.HeaderBar:SetText(isBreed and "Share of battle pets" or "Species collected")
	frame.HeaderRight:SetText("Lvl 25 · Rare")

	local rows = sortedRows(data[tab] or {}, isBreed)
	local battlePets = 0
	if isBreed then
		for _, entry in ipairs(rows) do
			battlePets = battlePets + entry.pets
		end
	end
	for i = 1, MAX_ROWS do
		local row = frame.Rows[i]
		local entry = rows[i]
		if entry then
			row.Label:SetText(entry.label)
			local share, text
			if isBreed then
				share = battlePets > 0 and entry.pets / battlePets or 0
				text = format("%d pets (%d%%)", entry.pets, percent(entry.pets, battlePets))
			else
				share = entry.species > 0 and entry.owned / entry.species or 0
				text = format("%d / %d (%d%%)", entry.owned, entry.species, percent(entry.owned, entry.species))
			end
			row.Fill:SetWidth(math.max(1, BAR_WIDTH * share))
			row.Fill:SetShown(share > 0)
			if share >= 1 then
				row.Fill:SetColorTexture(0.25, 0.75, 0.3, 0.9)
			else
				row.Fill:SetColorTexture(0.85, 0.68, 0.25, 0.9)
			end
			row.Count:SetText(text)
			row.Extra:SetText(format("%d · %d", entry.max, entry.rare))
			row.entry = entry
			row:Show()
		else
			row.entry = nil
			row:Hide()
		end
	end
	if #rows > MAX_ROWS then
		frame.Footer:SetText(format("%d more not shown.", #rows - MAX_ROWS))
	else
		frame.Footer:SetText(isBreed and "Breeds count owned battle pets, every copy."
			or "Counts unique species. Pets that can no longer be obtained are only counted if you own them.")
	end
end

local function rowOnEnter(row)
	local entry = row.entry
	if not entry then
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetText(entry.label, 1, 1, 1)
	if (module.window.tab or "family") ~= "breed" then
		GameTooltip:AddLine(format("Species collected: %d of %d", entry.owned, entry.species), 0.85, 0.85, 0.85)
		GameTooltip:AddLine(format("Missing: %d", entry.species - entry.owned), 0.85, 0.85, 0.85)
	end
	GameTooltip:AddLine(format("Pets owned (every copy): %d", entry.pets), 0.85, 0.85, 0.85)
	GameTooltip:AddLine(format("Level 25: %d   Rare: %d", entry.max, entry.rare), 0.85, 0.85, 0.85)
	GameTooltip:Show()
end

local function ensureWindow()
	if module.window then
		return module.window
	end
	local frame = CreateFrame("Frame", "FightClubCollectionStats", UIParent, "BackdropTemplate")
	frame:SetSize(WIDTH, 132 + MAX_ROWS * ROW_HEIGHT)
	frame:SetPoint("CENTER", 0, 20)
	frame:SetFrameStrata("DIALOG")
	if ns.ink and ns.ink.StyleDialogFrame then
		ns.ink:StyleDialogFrame(frame)
	else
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
	end
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	tinsert(UISpecialFrames, "FightClubCollectionStats")

	frame.Title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	frame.Title:SetPoint("TOP", 0, -16)
	frame.Title:SetText("Collection Statistics")

	frame.Close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.Close:SetPoint("TOPRIGHT", -2, -2)

	frame.Summary = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.Summary:SetPoint("TOP", 0, -40)

	frame.Tabs = {}
	local tabWidth = 90
	local left = (WIDTH - (#TABS * tabWidth + (#TABS - 1) * 4)) / 2
	for i, t in ipairs(TABS) do
		local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		button:SetSize(tabWidth, 22)
		button:SetPoint("TOPLEFT", left + (i - 1) * (tabWidth + 4), -58)
		button:SetText(t.label)
		button.key = t.key
		button:SetScript("OnClick", function()
			frame.tab = t.key
			module:Render()
		end)
		frame.Tabs[i] = button
	end

	local top = -90
	frame.HeaderLeft = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	frame.HeaderLeft:SetPoint("TOPLEFT", 24, top)
	frame.HeaderBar = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	frame.HeaderBar:SetPoint("TOPLEFT", 160, top)
	frame.HeaderRight = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	frame.HeaderRight:SetPoint("TOPRIGHT", -24, top)

	frame.Rows = {}
	for i = 1, MAX_ROWS do
		local row = CreateFrame("Frame", nil, frame)
		row:SetHeight(ROW_HEIGHT)
		row:SetPoint("TOPLEFT", 20, top - 14 - (i - 1) * ROW_HEIGHT)
		row:SetPoint("TOPRIGHT", -20, top - 14 - (i - 1) * ROW_HEIGHT)
		row:EnableMouse(true)
		row:SetScript("OnEnter", rowOnEnter)
		row:SetScript("OnLeave", GameTooltip_Hide)

		if i % 2 == 0 then
			local stripe = row:CreateTexture(nil, "BACKGROUND")
			stripe:SetAllPoints()
			stripe:SetColorTexture(1, 1, 1, 0.03)
		end

		row.Label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		row.Label:SetPoint("LEFT", 4, 0)
		row.Label:SetWidth(130)
		row.Label:SetJustifyH("LEFT")
		row.Label:SetWordWrap(false)

		row.Track = row:CreateTexture(nil, "ARTWORK")
		row.Track:SetPoint("LEFT", 140, 0)
		row.Track:SetSize(BAR_WIDTH, 10)
		row.Track:SetColorTexture(0, 0, 0, 0.45)

		row.Fill = row:CreateTexture(nil, "OVERLAY")
		row.Fill:SetPoint("LEFT", row.Track, "LEFT", 0, 0)
		row.Fill:SetHeight(10)

		row.Count = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		row.Count:SetPoint("LEFT", row.Track, "RIGHT", 8, 0)
		row.Count:SetJustifyH("LEFT")

		row.Extra = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		row.Extra:SetPoint("RIGHT", -4, 0)
		row.Extra:SetJustifyH("RIGHT")

		frame.Rows[i] = row
	end

	frame.Footer = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	frame.Footer:SetPoint("BOTTOMLEFT", 24, 16)
	frame.Footer:SetPoint("BOTTOMRIGHT", -24, 16)
	frame.Footer:SetJustifyH("LEFT")

	frame:Hide()
	module.window = frame
	return frame
end

function module:Show()
	local frame = ensureWindow()
	if not ns.roster:IsLoaded() then
		print(ns.constants.CHAT_PREFIX .. " Pets are still loading. Try again in a moment.")
		return
	end
	self.data = self:Collect()
	frame.tab = frame.tab or "family"
	self:Render()
	frame:Show()
	frame:Raise()
end

function module:Toggle()
	if self.window and self.window:IsShown() then
		self.window:Hide()
	else
		self:Show()
	end
end
