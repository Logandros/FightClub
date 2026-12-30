local _, ns = ...

local panel = {}
ns.panels.pets = panel

local journalCheck -- defined after OpenPetMenu

-- Rematch-layout rows with Blizzard Pet Journal gold name color.
local ROW_HEIGHT = 44
local ICON_SIZE = 40
local ICON_PAD = 2
local BACK_LEFT = ICON_SIZE + ICON_PAD + 3
local COUNT_BAR_HEIGHT = 22
local PETS_CHROME_HEIGHT = 28
local LIST_EDGE_PAD = 2
-- LOCKED: Pets | Current Team | Queue @ 280 each (FRAME_WIDTH 864).
local PANE_WIDTH = 280
local PANE_GAP = 4
-- Blizzard-style loadout plates (icon/HP/XP/abilities/model); Target chrome stays above.
local SLOT_HEIGHT = 104
local SLOT_ICON = 36
-- LOCKED: team slot 3D size + cam (Target host/cam separate).
local SLOT_MODEL = 80
local SLOT_ABILITY = 22
local SLOT_MODEL_CAM = 1.0
-- Smaller Target model so all 3 team slots fit (proportional Target vs Team).
local MODEL_HEIGHT = 72
local C = ns.constants
local NAME_R, NAME_G, NAME_B = 1, 0.82, 0 -- GameFontNormal / Blizzard journal gold

local function attachLevelBadge(parent, icon)
	local plate, _, fs = ns.ink:CreateRoundLevelBadge(parent, icon, {
		size = 16,
		x = 0,
		y = 2,
	})
	return plate, fs
end

local function petTypeName(petType)
	return _G["BATTLE_PET_NAME_" .. petType]
		or (_G.PET_TYPE_SUFFIX and _G.PET_TYPE_SUFFIX[petType])
		or tostring(petType)
end

local function showMenu(menu, anchor)
	ns.menu:Show(menu, anchor)
end

local function canSlotPets()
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

local function getPetOnCursor()
	local cursorType, petID = GetCursorInfo()
	if cursorType == "battlepet" and type(petID) == "string" then
		return petID
	end
	return nil
end

local function refreshBlizzardLoadoutUI()
	if PetJournal_UpdatePetLoadOut then
		pcall(PetJournal_UpdatePetLoadOut)
	end
end

local function slotPetIntoLoadout(slot, petID)
	if not canSlotPets() or type(slot) ~= "number" or type(petID) ~= "string" then
		return false
	end
	ClearCursor()
	ns.loadouts:SlotPet(slot, petID)
	refreshBlizzardLoadoutUI()
	panel:UpdateTeamPane()
	return true
end

local function createRow(parent)
	local button = CreateFrame("Button", nil, parent)
	button:SetHeight(ROW_HEIGHT)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")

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

	button.Border = button:CreateTexture(nil, "ARTWORK", nil, 1)
	button.Border:SetTexture("Interface\\Common\\WhiteIconFrame")
	button.Border:SetPoint("TOPLEFT", button.Icon, "TOPLEFT", -1, 1)
	button.Border:SetPoint("BOTTOMRIGHT", button.Icon, "BOTTOMRIGHT", 1, -1)

	button.Status = button:CreateTexture(nil, "ARTWORK", nil, 2)
	button.Status:SetPoint("TOPLEFT", button.Icon)
	button.Status:SetPoint("BOTTOMRIGHT", button.Icon)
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
	button.Name:SetTextColor(NAME_R, NAME_G, NAME_B)
	-- Explicit size so it matches Blizzard Pet Journal list weight.
	local font, _, flags = button.Name:GetFont()
	if font then
		button.Name:SetFont(font, 12, flags)
	end

	-- Breed sits on the species emblem (overlay A: outlined gold) — styled in fillRow.
	button.Breed = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	button.Breed:Hide()

	-- In-queue marker: same blue leveling arrow as the Current Team sub-25 badge.
	button.QueueArrow = button:CreateTexture(nil, "OVERLAY", nil, 5)
	button.QueueArrow:SetSize(14, 14)
	button.QueueArrow:SetTexture("Interface\\AddOns\\FightClub\\media\\levelingstat")
	button.QueueArrow:Hide()

	-- Player's tag (marker icon), between the name and the family emblem.
	button.Tag = button:CreateTexture(nil, "OVERLAY")
	button.Tag:SetSize(16, 16)
	button.Tag:SetPoint("RIGHT", button, "RIGHT", -44, 0)
	button.Tag:Hide()

	button.Favorite = button:CreateTexture(nil, "OVERLAY")
	button.Favorite:SetSize(20, 20)
	button.Favorite:SetPoint("TOPLEFT", button.Icon, "TOPLEFT", -6, 5)
	button.Favorite:SetAtlas("PetJournal-FavoritesIcon")
	button.Favorite:Hide()

	ns.ink:CreateRoundLevelBadge(button, button.Icon, { size = 18, x = -2, y = 4 })
	ns.ink:EnsureSpeciesGlow(button)

	button:SetScript("OnClick", function(self, mouseButton)
		if mouseButton == "LeftButton" and ns.petInfo:SpellTargetIfTargeting(self.petKey) then
			return
		end
		local cursorPet = getPetOnCursor()
		if mouseButton == "LeftButton" and cursorPet then
			-- Dropping on a list row does nothing; clear only if Shift not held.
			return
		end
		panel:OnPetClick(self.petKey, mouseButton)
	end)
	button:SetScript("OnEnter", function(self)
		panel:OnPetEnter(self)
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:SetScript("OnDragStart", function(self)
		if not canSlotPets() then
			return
		end
		local info = ns.petInfo:Get(self.petKey)
		if info and info.isOwned and info.petID and info.canBattle ~= false then
			C_PetJournal.PickupPet(info.petID)
		end
	end)

	return button
end

local function fillRow(button, petKey, index)
	local info = ns.petInfo:Get(petKey)
	button.petKey = petKey
	button.index = index
	button:Show()

	if not info or not info.valid then
		button.Name:SetText("Unknown")
		button.Name:SetTextColor(0.55, 0.55, 0.55)
		button.Icon:SetTexture(nil)
		button.Border:SetVertexColor(0.5, 0.5, 0.5)
		button.TypeDecal:Hide()
		ns.ink:StyleBreedOnEmblem(button, nil)
		button.QueueArrow:Hide()
		ns.ink:ShowRoundLevelBadge(button, nil, false)
		ns.ink:ApplySpeciesGlow(button, nil)
		ns.ink:ApplyFamilyRowWash(button, nil)
		button.Favorite:Hide()
		button.Status:Hide()
		button.Tag:Hide()
		button:SetAlpha(1)
		return
	end

	button.Icon:SetTexture(info.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
	button.Icon:SetDesaturated(not info.isOwned)

	local health = info.health or 0
	local maxHealth = info.maxHealth or 0
	local dead = info.isOwned and maxHealth > 0 and health <= 0
	local injured = info.isOwned and maxHealth > 0 and health > 0 and health < maxHealth

	if not info.isOwned then
		button.Border:SetVertexColor(0.45, 0.45, 0.45)
		button.Status:Hide()
	elseif dead then
		button.Border:SetVertexColor(1, 0.25, 0.25)
		button.Status:SetAlpha(0.45)
		button.Status:Show()
		button.Icon:SetDesaturated(true)
	elseif injured then
		button.Border:SetVertexColor(info.qualityR or 0.5, info.qualityG or 0.5, info.qualityB or 0.5)
		button.Status:SetAlpha(0.22)
		button.Status:Show()
	else
		button.Border:SetVertexColor(info.qualityR or 0.5, info.qualityG or 0.5, info.qualityB or 0.5)
		button.Status:Hide()
	end

	local typeIcon = ns.petInfo:GetTypeIcon(info.petType)
	if typeIcon then
		button.TypeDecal:SetTexture(typeIcon)
		button.TypeDecal:SetTexCoord(ns.petInfo:GetTypeIconTexCoords(info.petType))
		ns.petInfo:PlaceTypeIcon(button.TypeDecal, info.petType, 36, "RIGHT", nil, nil, -4, 0)
		button.TypeDecal:Show()
	else
		button.TypeDecal:Hide()
	end

	button.Name:SetText(info.name)
	-- Breed overlays the emblem; name only needs room for TypeDecal (and a tag).
	local tag = info.isOwned and ns.petMarks:GetTag(info.petID)
	if tag then
		button.Tag:SetTexture(ns.petMarks:GetTagTexture(tag))
		button.Tag:Show()
		button.Name:SetPoint("RIGHT", -62, 0)
	else
		button.Tag:Hide()
		button.Name:SetPoint("RIGHT", -44, 0)
	end
	-- Hidden pets only show with "Show Hidden Pets"; dim them so they stand out.
	button:SetAlpha(ns.petMarks:IsHidden(info) and 0.5 or 1)
	ns.ink:StyleBreedOnEmblem(button, info.breedName)

	-- Blue arrow left of the breed letters when this pet is in the leveling queue.
	local queued = info.isOwned and info.petID and ns.queue and ns.queue:IsPetLeveling(info.petID)
	if queued then
		button.QueueArrow:ClearAllPoints()
		if button.Breed:IsShown() then
			button.QueueArrow:SetPoint("RIGHT", button.Breed, "LEFT", -2, 0)
		else
			button.QueueArrow:SetPoint("BOTTOMRIGHT", button, "RIGHT", -3, -19)
		end
		button.QueueArrow:Show()
	else
		button.QueueArrow:Hide()
	end

	if not info.isOwned then
		button.Name:SetTextColor(0.55, 0.55, 0.55)
	elseif dead then
		button.Name:SetTextColor(1, 0.3, 0.3)
	elseif injured then
		button.Name:SetTextColor(1, 0.75, 0.4)
	else
		button.Name:SetTextColor(NAME_R, NAME_G, NAME_B)
	end

	button.Favorite:SetShown(not not info.isFavorite)

	ns.ink:ShowRoundLevelBadge(button, info.isOwned and info.level or nil, info.isOwned and info.level ~= nil)
	ns.ink:ApplySpeciesGlow(button, typeIcon and info.petType or nil)

	local selected = panel.selectedPetKey ~= nil and panel.selectedPetKey == petKey
	ns.panelSurface:SetRowSelected(button, selected)
end

local function barFillWidth(bar)
	local width = bar.Back and bar.Back:GetWidth() or 0
	if width <= 0 then
		width = bar:GetWidth() or 0
	end
	if width <= 0 and bar.GetParent then
		local parent = bar:GetParent()
		width = parent and parent:GetWidth() or 0
	end
	return width
end

local function layoutBarFill(bar, ratio)
	if not bar or not bar.Fill or not bar.Back then
		return
	end
	local width = barFillWidth(bar)
	if width <= 0 then
		-- Hidden or not laid out yet: keep the ratio and paint when a width exists.
		bar._fillTries = (bar._fillTries or 0) + 1
		if bar._fillTries <= 8 then
			C_Timer.After(0.05, function()
				if bar._ratio then
					layoutBarFill(bar, bar._ratio)
				end
			end)
		end
		return
	end
	bar._fillTries = 0
	ratio = math.max(0, math.min(1, ratio or bar._ratio or 0))
	bar.Fill:SetHeight(bar:GetHeight() or 8)
	bar.Fill:SetWidth(math.max(ratio > 0 and 1 or 0, width * ratio))
	bar.Fill:SetShown(ratio > 0)
end

local function createLoadoutBar(parent, r, g, b)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(8)
	bar.Back = bar:CreateTexture(nil, "BACKGROUND")
	bar.Back:SetAllPoints()
	bar.Back:SetColorTexture(0.08, 0.08, 0.1, 0.95)
	bar.Fill = bar:CreateTexture(nil, "ARTWORK")
	bar.Fill:SetPoint("TOPLEFT", bar.Back, "TOPLEFT", 0, 0)
	bar.Fill:SetPoint("BOTTOMLEFT", bar.Back, "BOTTOMLEFT", 0, 0)
	bar.Fill:SetWidth(1)
	bar.Fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
	bar.Fill:SetVertexColor(r, g, b)
	bar.Border = bar:CreateTexture(nil, "OVERLAY")
	bar.Border:SetTexture("Interface\\Common\\WhiteIconFrame")
	bar.Border:SetPoint("TOPLEFT", bar.Back, "TOPLEFT", -1, 1)
	bar.Border:SetPoint("BOTTOMRIGHT", bar.Back, "BOTTOMRIGHT", 1, -1)
	bar.Border:SetVertexColor(0.45, 0.45, 0.45, 0.75)
	bar:SetScript("OnSizeChanged", function(self)
		layoutBarFill(self, self._ratio)
	end)
	return bar
end

local function setTeamSlotHealth(slot, info)
	if not slot.HealthBar then
		return
	end
	local health = info and info.health or 0
	local maxHealth = info and info.maxHealth or 0
	if not info or not info.valid or maxHealth <= 0 then
		slot.HealthBar:Hide()
		slot.HealthBar._ratio = nil
		if slot.Heart then
			slot.Heart:Hide()
		end
		if slot.HealthText then
			slot.HealthText:SetText("")
			slot.HealthText:Hide()
		end
		return
	end

	local ratio = math.max(0, math.min(1, health / maxHealth))
	slot.HealthBar._ratio = ratio
	if health <= 0 then
		slot.HealthBar.Fill:SetVertexColor(0.85, 0.2, 0.2)
		slot.HealthText:SetTextColor(1, 0.35, 0.35)
	elseif ratio < 1 then
		slot.HealthBar.Fill:SetVertexColor(0.95, 0.72, 0.2)
		slot.HealthText:SetTextColor(1, 0.82, 0.4)
	else
		slot.HealthBar.Fill:SetVertexColor(0.26, 0.78, 0.28)
		slot.HealthText:SetTextColor(0.7, 0.95, 0.7)
	end
	slot.HealthText:SetText(format("%d/%d", health, maxHealth))
	slot.HealthText:Show()
	if slot.Heart then
		slot.Heart:Show()
	end
	slot.HealthBar:Show()
	slot.HealthBar.Fill:SetShown(ratio > 0)
	layoutBarFill(slot.HealthBar, ratio)
	-- Width can still be 0 on the load frame; paint again once layout settles.
	C_Timer.After(0, function()
		if slot.HealthBar and slot.HealthBar:IsShown() and slot.HealthBar._ratio then
			layoutBarFill(slot.HealthBar, slot.HealthBar._ratio)
		end
	end)
end

local function setTeamSlotXP(slot, info)
	if not slot.XPBar then
		return
	end
	local level = info and info.level or 0
	local xp = info and info.xp or 0
	local maxXp = info and info.maxXp or 0
	if not info or not info.valid or level >= 25 or maxXp <= 0 then
		slot.XPBar:Hide()
		slot.XPBar._ratio = nil
		if slot.XPText then
			slot.XPText:Hide()
		end
		return
	end
	local ratio = math.max(0, math.min(1, xp / maxXp))
	slot.XPBar._ratio = ratio
	slot.XPBar.Fill:SetVertexColor(0.25, 0.55, 0.95)
	if slot.XPText then
		slot.XPText:SetText(format("%d/%d", xp, maxXp))
		slot.XPText:Show()
	end
	slot.XPBar:Show()
	slot.XPBar.Fill:SetShown(ratio > 0)
	layoutBarFill(slot.XPBar, ratio)
end

-- Center the 3 ability buttons under the HP/XP bar column.
local function layoutAbilityRow(slot)
	if not slot.AbilityRow or not slot.HealthBar then
		return
	end
	if not slot.HealthBar:IsShown() then
		slot.AbilityRow:Hide()
		return
	end
	local anchor = (slot.XPBar and slot.XPBar:IsShown()) and slot.XPBar or slot.HealthBar
	local barW = slot.HealthBar:GetWidth() or 0
	local rowW = SLOT_ABILITY * 3 + 8
	local xOff = (barW > rowW) and ((barW - rowW) / 2) or 0
	slot.AbilityRow:SetSize(rowW, SLOT_ABILITY)
	slot.AbilityRow:ClearAllPoints()
	slot.AbilityRow:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", xOff, -3)
	slot.AbilityRow:Show()
end

local function openLoadoutAbilityMenu(slotIndex, abilityIndex, anchor)
	if not canSlotPets() then
		return
	end
	local ok, petID, a1, a2, a3 = pcall(C_PetJournal.GetPetLoadOutInfo, slotIndex)
	if not ok or type(petID) ~= "string" then
		return
	end
	local info = ns.petInfo:Get(petID)
	if not info or not info.abilityIDs then
		return
	end
	local current = (abilityIndex == 1 and a1) or (abilityIndex == 2 and a2) or (abilityIndex == 3 and a3) or 0
	local first = info.abilityIDs[abilityIndex]
	local second = info.abilityIDs[abilityIndex + 3]
	local firstName = (info.abilityNames and info.abilityNames[abilityIndex]) or "Ability A"
	local secondName = (info.abilityNames and info.abilityNames[abilityIndex + 3]) or "Ability B"
	local level = info.level or 0
	local firstLvl = info.abilityLevels and info.abilityLevels[abilityIndex]
	local secondLvl = info.abilityLevels and info.abilityLevels[abilityIndex + 3]

	local menu = {
		{ text = "Ability " .. abilityIndex, isTitle = true },
	}
	if first then
		local locked = firstLvl and level < firstLvl
		menu[#menu + 1] = {
			text = firstName .. (locked and format(" (%d)", firstLvl) or ""),
			icon = ns.petInfo:GetAbilityIcon(first),
			checked = current == first or current == 0,
			disabled = locked,
			tooltipAbilityID = first,
			func = function()
				pcall(C_PetJournal.SetAbility, slotIndex, abilityIndex, first)
				panel:UpdateTeamPane()
			end,
		}
	end
	if second then
		local locked = secondLvl and level < secondLvl
		menu[#menu + 1] = {
			text = secondName .. (locked and format(" (%d)", secondLvl) or ""),
			icon = ns.petInfo:GetAbilityIcon(second),
			checked = current == second,
			disabled = locked,
			tooltipAbilityID = second,
			func = function()
				pcall(C_PetJournal.SetAbility, slotIndex, abilityIndex, second)
				panel:UpdateTeamPane()
			end,
		}
	end
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end

local function createTeamSlot(parent, slotIndex)
	local slot = CreateFrame("Button", nil, parent)
	slot:SetHeight(SLOT_HEIGHT)
	slot:SetID(slotIndex)
	slot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	slot:RegisterForDrag("LeftButton")
	slot:EnableMouse(true)

	slot.Background = slot:CreateTexture(nil, "BACKGROUND")
	slot.Background:SetAllPoints()
	ns.panelSurface:ApplyRowBackground(slot.Background, "header")

	-- A: quiet family wash overlay (no border; does not shrink workspace).
	slot.FamilyWash = slot:CreateTexture(nil, "BACKGROUND", nil, 1)
	slot.FamilyWash:SetAllPoints()
	slot.FamilyWash:Hide()

	slot.Highlight = slot:CreateTexture(nil, "HIGHLIGHT")
	slot.Highlight:SetAllPoints()
	ns.panelSurface:ApplyRowBackground(slot.Highlight, "hover")

	slot.DropGlow = slot:CreateTexture(nil, "ARTWORK", nil, 7)
	slot.DropGlow:SetAllPoints()
	slot.DropGlow:SetColorTexture(0.25, 0.55, 0.25, 0.25)
	slot.DropGlow:Hide()

	slot.Icon = slot:CreateTexture(nil, "ARTWORK")
	slot.Icon:SetSize(SLOT_ICON, SLOT_ICON)
	slot.Icon:SetPoint("TOPLEFT", 8, -8)
	slot.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	slot.IconBorder = slot:CreateTexture(nil, "ARTWORK", nil, 1)
	slot.IconBorder:SetTexture("Interface\\Common\\WhiteIconFrame")
	slot.IconBorder:SetPoint("TOPLEFT", slot.Icon, "TOPLEFT", -1, 1)
	slot.IconBorder:SetPoint("BOTTOMRIGHT", slot.Icon, "BOTTOMRIGHT", 1, -1)

	slot.LevelBg, slot.Level = attachLevelBadge(slot, slot.Icon)

	-- Quiet family watermark under the 3D model (overlay only — no reserved column).
	slot.TypeDecal = slot:CreateTexture(nil, "ARTWORK", nil, 0)
	slot.TypeDecal:SetSize(48, 48)
	slot.TypeDecal:SetPoint("CENTER", 0, 0) -- re-anchored to Model below
	slot.TypeDecal:SetAlpha(0.32)
	slot.TypeDecal:Hide()

	slot.Breed = slot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	slot.Breed:Hide()

	-- Blue leveling arrow (media/levelingstat.blp), left of breed when level 1-24.
	slot.LevelingArrow = slot:CreateTexture(nil, "OVERLAY", nil, 5)
	slot.LevelingArrow:SetSize(14, 14)
	slot.LevelingArrow:SetTexture("Interface\\AddOns\\FightClub\\media\\levelingstat")
	slot.LevelingArrow:Hide()

	slot.Model = CreateFrame("PlayerModel", nil, slot)
	slot.Model:SetSize(SLOT_MODEL, SLOT_MODEL)
	slot.Model:SetPoint("TOPRIGHT", -6, -6)
	slot.Model:SetFrameLevel(slot:GetFrameLevel() + 2)
	slot.Model:EnableMouse(false)
	slot.Model:Hide()
	slot.TypeDecal:ClearAllPoints()
	slot.TypeDecal:SetPoint("CENTER", slot.Model, "CENTER", 0, 0)

	slot.Name = slot:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	slot.Name:SetPoint("TOPLEFT", slot.Icon, "TOPRIGHT", 6, 2)
	slot.Name:SetPoint("RIGHT", slot.Model, "LEFT", -4, 0)
	slot.Name:SetJustifyH("LEFT")
	slot.Name:SetWordWrap(false)

	-- Kept for empty/special copy ("Drop a pet here" / type name when useful).
	slot.Sub = slot:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	slot.Sub:SetPoint("TOPLEFT", slot.Name, "BOTTOMLEFT", 0, -1)
	slot.Sub:SetPoint("RIGHT", slot.Model, "LEFT", -4, 0)
	slot.Sub:SetJustifyH("LEFT")
	slot.Sub:SetWordWrap(false)

	-- HP/XP start clear of the round level badge on icon BOTTOMRIGHT (~12px past name left).
	local BAR_CLEAR = 12
	slot.Heart = slot:CreateTexture(nil, "ARTWORK")
	slot.Heart:SetSize(12, 12)
	slot.Heart:SetPoint("TOPLEFT", slot.Name, "BOTTOMLEFT", BAR_CLEAR, -2)
	slot.Heart:SetTexture("Interface\\Common\\Friendship-Heart")
	slot.Heart:Hide()

	slot.HealthText = slot:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	slot.HealthText:SetPoint("LEFT", slot.Heart, "RIGHT", 2, 0)
	slot.HealthText:SetPoint("RIGHT", slot.Model, "LEFT", -4, 0)
	slot.HealthText:SetJustifyH("LEFT")
	slot.HealthText:Hide()

	slot.HealthBar = createLoadoutBar(slot, 0.26, 0.78, 0.28)
	slot.HealthBar:SetPoint("TOPLEFT", slot.Heart, "BOTTOMLEFT", 0, -2)
	slot.HealthBar:SetPoint("RIGHT", slot.Model, "LEFT", -4, 0)
	slot.HealthBar:Hide()
	slot.HealthBar:SetScript("OnSizeChanged", function(self)
		layoutBarFill(self, self._ratio)
		if slot.AbilityRow and slot.AbilityRow:IsShown() then
			layoutAbilityRow(slot)
		end
	end)

	slot.XPBar = createLoadoutBar(slot, 0.25, 0.55, 0.95)
	slot.XPBar:SetPoint("TOPLEFT", slot.HealthBar, "BOTTOMLEFT", 0, -2)
	slot.XPBar:SetPoint("RIGHT", slot.Model, "LEFT", -4, 0)
	slot.XPBar:Hide()

	slot.XPText = slot:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	slot.XPText:SetPoint("CENTER", slot.XPBar, "CENTER", 0, 0)
	slot.XPText:SetTextColor(0.75, 0.85, 1)
	slot.XPText:Hide()

	-- Ability row centered under HP/XP bars (layoutAbilityRow after bar updates).
	slot.AbilityRow = CreateFrame("Frame", nil, slot)
	slot.AbilityRow:SetSize(SLOT_ABILITY * 3 + 8, SLOT_ABILITY)
	slot.AbilityRow:Hide()

	slot.Abilities = {}
	for i = 1, 3 do
		local btn = CreateFrame("Button", nil, slot.AbilityRow)
		btn:SetSize(SLOT_ABILITY, SLOT_ABILITY)
		btn:SetFrameLevel(slot:GetFrameLevel() + 2)
		btn:RegisterForClicks("LeftButtonUp")
		btn.Icon = btn:CreateTexture(nil, "ARTWORK")
		btn.Icon:SetAllPoints()
		btn.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		btn.Border = btn:CreateTexture(nil, "OVERLAY")
		btn.Border:SetTexture("Interface\\Common\\WhiteIconFrame")
		btn.Border:SetAllPoints()
		btn.Border:SetVertexColor(0.75, 0.7, 0.55, 0.9)
		btn.Arrow = btn:CreateTexture(nil, "OVERLAY")
		btn.Arrow:SetSize(8, 8)
		btn.Arrow:SetPoint("BOTTOMRIGHT", 1, -1)
		btn.Arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
		btn.abilityIndex = i
		if i == 1 then
			btn:SetPoint("LEFT", 0, 0)
		else
			btn:SetPoint("LEFT", slot.Abilities[i - 1], "RIGHT", 4, 0)
		end
		btn:SetScript("OnClick", function(self)
			openLoadoutAbilityMenu(slot:GetID(), self.abilityIndex, self)
		end)
		btn:SetScript("OnEnter", function(self)
			if self.abilityID and ns.abilityTooltip then
				ns.abilityTooltip:Show(self, self.abilityID)
			elseif self.abilityID then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText("Ability", 1, 0.82, 0)
				GameTooltip:Show()
			end
		end)
		btn:SetScript("OnLeave", function()
			if ns.abilityTooltip then
				ns.abilityTooltip:Hide()
			else
				GameTooltip_Hide()
			end
		end)
		btn:Hide()
		slot.Abilities[i] = btn
	end

	local function receive()
		local petID = getPetOnCursor()
		if petID then
			slotPetIntoLoadout(slot:GetID(), petID)
		end
	end

	slot:SetScript("OnClick", function(self, mouseButton)
		if mouseButton == "RightButton" then
			return
		end
		if mouseButton == "LeftButton" and self.petID and ns.petInfo:SpellTargetIfTargeting(self.petID) then
			return
		end
		if getPetOnCursor() then
			receive()
			return
		end
		if self.petID then
			panel.selectedPetKey = self.petID
			ns.petCard:Show(self.petID)
			panel:UpdateList()
			if ns.journal and ns.journal.UpdateEmbedSummonButton then
				ns.journal:UpdateEmbedSummonButton()
			end
		end
	end)
	slot:SetScript("OnReceiveDrag", receive)
	slot:SetScript("OnDragStart", function(self)
		if not canSlotPets() or not self.petID then
			return
		end
		C_PetJournal.PickupPet(self.petID)
	end)
	slot:SetScript("OnEnter", function(self)
		if getPetOnCursor() then
			self.DropGlow:Show()
		end
		if self.petID then
			local info = ns.petInfo:Get(self.petID)
			if info and info.valid then
				GameTooltip:SetOwner(self, "ANCHOR_LEFT")
				GameTooltip:SetText(info.name, info.qualityR or 1, info.qualityG or 1, info.qualityB or 1)
				GameTooltip:AddLine(format("Level %d", info.level or 0), 1, 1, 1)
				local health, maxHealth = info.health or 0, info.maxHealth or 0
				if maxHealth > 0 then
					GameTooltip:AddLine(format("Health %d / %d", health, maxHealth), 0.6, 1, 0.6)
				end
				GameTooltip:AddLine("Click ability icons to change loadout", 0.5, 0.5, 0.5)
				GameTooltip:AddLine("Drag pets here to slot them", 0.5, 0.5, 0.5)
				GameTooltip:Show()
			end
		else
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:SetText("Empty slot")
			GameTooltip:AddLine("Drag a pet from the list onto this slot.", nil, nil, nil, true)
			GameTooltip:Show()
		end
	end)
	slot:SetScript("OnLeave", function(self)
		self.DropGlow:Hide()
		GameTooltip_Hide()
	end)

	return slot
end

function panel:GetOffset()
	return self.offset or 0
end

function panel:SetOffset(offset)
	local results = self.results or {}
	local numVisible = (self.frame and self.frame.numVisible) or 1
	local maxOffset = math.max(0, #results - numVisible)
	offset = math.max(0, math.min(maxOffset, math.floor(offset + 0.5)))
	self.offset = offset
	if self.frame and self.frame.ScrollBar then
		self.frame.ScrollBar:SetValue(offset)
	end
	self:UpdateList()
end

function panel:UpdateScrollRange()
	local frame = self.frame
	if not frame or not frame.ScrollBar then
		return
	end
	local results = self.results or {}
	local numVisible = frame.numVisible or 1
	local maxOffset = math.max(0, #results - numVisible)
	frame.ScrollBar:SetMinMaxValues(0, maxOffset)
	frame.ScrollBar:SetValueStep(1)
	frame.ScrollBar:SetStepsPerPage(math.max(1, numVisible - 1))
	if maxOffset == 0 then
		frame.ScrollBar:Hide()
	else
		frame.ScrollBar:Show()
	end
	if (self.offset or 0) > maxOffset then
		self.offset = maxOffset
	end
	frame.ScrollBar:SetValue(self.offset or 0)
end

function panel:UpdateList()
	local frame = self.frame
	if not frame or not frame.ListViewport then
		return
	end

	if not frame.rows then
		self:LayoutRows()
		if not frame.rows then
			return
		end
	end

	local results = self.results or {}
	local offset = self:GetOffset()
	local numVisible = frame.numVisible or 1

	for i = 1, numVisible do
		local button = frame.rows[i]
		local index = offset + i
		local petKey = results[index]
		if petKey then
			button:ClearAllPoints()
			local topOffset = frame.listTopOffset or 0
			button:SetPoint("TOPLEFT", frame.ListViewport, "TOPLEFT", 0, -(topOffset + (i - 1) * ROW_HEIGHT))
			button:SetPoint("RIGHT", frame.ListViewport, "RIGHT", 0, 0)
			fillRow(button, petKey, index)
		elseif button then
			button:Hide()
		end
	end
end

function panel:LayoutRows()
	local frame = self.frame
	local viewport = frame and frame.ListViewport
	if not viewport then
		return
	end

	local height = math.max(0, math.floor((viewport:GetHeight() or 0) + 0.5))
	local numVisible = math.max(1, math.floor(height / ROW_HEIGHT))
	-- Flush to top; leftover < one row stays as a thin bottom edge (do not
	-- scrap-nudge FRAME/CJ — that overshot Pets by a second row).
	frame.listTopOffset = 0
	frame.numVisible = numVisible

	-- Drop stale row widgets (pre-restyle) so createRow always owns the pool.
	if frame.rows then
		for i = 1, #frame.rows do
			local old = frame.rows[i]
			if old and not old.TypeDecal then
				old:Hide()
				old:SetParent(nil)
				frame.rows[i] = nil
			end
		end
	end
	frame.rows = frame.rows or {}

	for i = 1, numVisible do
		if not frame.rows[i] then
			frame.rows[i] = createRow(viewport)
		end
		frame.rows[i]:SetHeight(ROW_HEIGHT)
	end
	for i = numVisible + 1, #frame.rows do
		frame.rows[i]:Hide()
	end

	self:UpdateScrollRange()
	self:UpdateList()
end

-- Pets pane target: live battle-relevant unit only. Do not stick a recent
-- trainer after the player targets a normal (non-battle) NPC.
local function getCurrentNpcID()
	if UnitExists("target") and ns.targetInfo and ns.targetInfo.GetUnitNpcID then
		local targeted = ns.targetInfo:GetUnitNpcID("target")
		if targeted then
			return targeted
		end
	end
	-- Mouseover autoload does not change the hard target. Prefer that trainer
	-- while nothing is targeted, instead of the previous recent trainer.
	if ns.targetInfo and ns.targetInfo.interactTarget and not UnitExists("target") then
		return ns.targetInfo.interactTarget
	end
	if ns.targetInfo and ns.targetInfo.currentTarget then
		return ns.targetInfo.currentTarget
	end
	if ns.targetInfo and ns.targetInfo.recentTarget then
		return ns.targetInfo.recentTarget
	end
	return nil
end

-- Score how well an owned pet counters an enemy family (Rematch-style strong-vs).
local function counterScore(info, enemyType)
	if not info or not info.valid or not info.isOwned or info.canBattle == false then
		return 0
	end
	if (info.health or 0) <= 0 then
		return 0
	end
	if not enemyType then
		-- No enemy type: prefer healthy level-25 battle pets.
		local score = (info.level or 0)
		if info.health == info.maxHealth then
			score = score + 5
		end
		return score
	end
	local score = 0
	-- Family that this enemy is weak to.
	if ns.typeChart:GetStrongVsFamily(enemyType) == info.petType then
		score = score + 20
	end
	-- Abilities that deal strong damage to this enemy family.
	if info.strongVs then
		for _, vsType in pairs(info.strongVs) do
			if vsType == enemyType then
				score = score + 6
			end
		end
	end
	score = score + (info.level or 0)
	if info.health == info.maxHealth then
		score = score + 3
	end
	if (info.quality or 0) >= 4 then
		score = score + 1
	end
	return score
end

local function pickCounterPet(enemyType, exclude)
	local bestScore = 0
	local candidates = {}
	for petID in ns.roster:AllPets() do
		if type(petID) == "string" and not exclude[petID] then
			local info = ns.petInfo:Get(petID)
			local score = counterScore(info, enemyType)
			if score > bestScore then
				wipe(candidates)
				candidates[1] = petID
				bestScore = score
			elseif score > 0 and score == bestScore then
				candidates[#candidates + 1] = petID
			end
		end
	end
	if #candidates == 0 then
		return nil
	end
	return candidates[math.random(1, #candidates)]
end

local function enemyTypesForNpc(npcID)
	return ns.randomPets:GetEnemyTypes(npcID)
end

local function isPublicString(value)
	if issecretvalue and issecretvalue(value) then
		return false
	end
	return type(value) == "string" and value ~= ""
end

local function isPublicNumber(value)
	if issecretvalue and issecretvalue(value) then
		return false
	end
	return type(value) == "number"
end

local function resolveTargetPetKey(speciesID, npcID)
	local function keyForSpecies(sid)
		if not sid or sid <= 0 then
			return nil, nil
		end
		local owned = ns.roster and ns.roster.GetSpeciesPetIDs and ns.roster:GetSpeciesPetIDs(sid)
		if owned and owned[1] then
			local info = ns.petInfo:Get(owned[1])
			return owned[1], info and info.petType or nil
		end
		local info = ns.petInfo:Get(sid)
		return sid, info and info.petType or nil
	end

	if speciesID then
		return keyForSpecies(speciesID)
	end
	if npcID and ns.notableData and ns.notableData.GetPets then
		local pets = ns.notableData:GetPets(npcID) or {}
		local display = pets[1] and ns.notableData:GetEnemyDisplay(pets[1])
		if display and display.speciesID then
			return keyForSpecies(display.speciesID)
		end
	end
	return nil, nil
end

function panel:UpdateTargetPane()
	local frame = self.frame
	if not frame or not frame.TargetName then
		return
	end

	local npcID = getCurrentNpcID()
	local speciesID
	if UnitExists("target") and UnitBattlePetSpeciesID then
		local rawSpecies = UnitBattlePetSpeciesID("target")
		if isPublicNumber(rawSpecies) and rawSpecies > 0 then
			speciesID = rawSpecies
		end
	end

	local name
	if npcID and ns.targetInfo then
		name = ns.targetInfo:GetNpcName(npcID)
	elseif speciesID then
		-- Wild battle pet with no notable trainer id — still a valid pet target.
		local unitName = UnitName("target")
		if isPublicString(unitName) then
			name = unitName
		end
	end

	if isPublicString(name) then
		frame.TargetName:SetText(name)
		frame.TargetName:SetTextColor(1, 1, 1)
	else
		-- Non-battle NPCs / empty target: do not show their name or model.
		frame.TargetName:SetText("None")
		frame.TargetName:SetTextColor(0.55, 0.55, 0.55)
		npcID = nil
		speciesID = nil
	end

	local hasTeam = npcID and ns.savedTargets and ns.savedTargets:HasTeams(npcID)
	if frame.LoadTargetButton then
		frame.LoadTargetButton:SetShown(not not hasTeam)
		if hasTeam then
			local preferred = ns.savedTargets:GetPreferredTeamID(npcID)
			local team = preferred and ns.savedTeams[preferred]
			if team and team.name then
				frame.LoadTargetButton:SetText("Load")
				frame.LoadTargetButton.tooltip = "Load " .. team.name
			else
				frame.LoadTargetButton:SetText("Load")
				frame.LoadTargetButton.tooltip = "Load preferred team for this target"
			end
		end
	end
	if frame.TargetTitle and frame.RandomTeamButton then
		frame.TargetTitle:ClearAllPoints()
		frame.TargetTitle:SetPoint("TOPLEFT", 10, -10)
		local titleRight = (frame.LoadTargetButton and frame.LoadTargetButton:IsShown()) and frame.LoadTargetButton or frame.RandomTeamButton
		frame.TargetTitle:SetPoint("RIGHT", titleRight, "LEFT", -8, 0)
	end
	frame._targetNpcID = npcID

	-- Quiet family wash (A) on Target area; None → clear.
	local petKey, petType = resolveTargetPetKey(speciesID, npcID)
	frame._targetPetKey = petKey
	frame._targetSpeciesID = speciesID
	if frame.TargetHost and ns.ink and ns.ink.ApplyTeamSlotWash then
		ns.ink:ApplyTeamSlotWash(frame.TargetHost, petType)
	end

	-- If target cleared while its card is open, dismiss like other pet-card closes.
	if not petKey and ns.petCard and ns.petCard.frame and ns.petCard.frame:IsShown() then
		local shownKey = ns.petCard.frame.petKey
		if shownKey and frame._lastTargetPetKey and shownKey == frame._lastTargetPetKey then
			ns.petCard:Hide()
		end
	end
	frame._lastTargetPetKey = petKey

	-- 3D model, or the pet portrait when 2D is selected, for pet-battle trainers / wild battle pets.
	local modelShown = false
	local modelsOn = not ns.npcModel or not ns.npcModel.ModelsEnabled or ns.npcModel:ModelsEnabled()
	if frame.TargetPortrait then
		frame.TargetPortrait:Hide()
	end
	if not modelsOn then
		if frame.TargetModel then
			if ns.npcModel and ns.npcModel.Conceal then
				ns.npcModel:Conceal(frame.TargetModel)
			else
				frame.TargetModel:ClearModel()
				frame.TargetModel:Hide()
			end
		end
		local portrait = frame.ModelHost and ns.npcModel and ns.npcModel.EnsurePortrait and ns.npcModel:EnsurePortrait(frame, "TargetPortrait", frame.ModelHost)
		if speciesID then
			local icon = ns.npcModel and ns.npcModel.IconForTarget and ns.npcModel:IconForTarget(nil, speciesID)
			if icon and portrait and ns.npcModel.ShowPortrait then
				modelShown = ns.npcModel:ShowPortrait(portrait, icon, frame.ModelHost, 56) and true or false
			end
		elseif npcID and portrait and ns.npcModel.ShowTrainerPortrait then
			local host = frame.ModelHost
			ns.npcModel:ShowTrainerPortrait(portrait, npcID, host, 56, function(shown)
				if host then
					host:SetHeight(shown and MODEL_HEIGHT or 1)
				end
			end)
			modelShown = portrait:IsShown() and true or false
			if not modelShown then
				-- Keep the host open while the trainer portrait resolves; the callback collapses it if none exists.
				modelShown = true
			end
		end
		if frame.ModelHost then
			frame.ModelHost:SetHeight(modelShown and MODEL_HEIGHT or 1)
			frame.ModelHost:SetShown(true)
		end
	elseif frame.TargetModel and ns.npcModel then
		modelShown = ns.npcModel:Apply(frame.TargetModel, npcID, { speciesID = speciesID }) and true or false
		if frame.ModelHost then
			frame.ModelHost:SetHeight(modelShown and MODEL_HEIGHT or 1)
			frame.ModelHost:SetShown(true)
		end
	elseif frame.ModelHost then
		frame.ModelHost:SetHeight(1)
	end

	-- Species silhouette behind Target model (same asset/alpha as petCard.ModelType).
	if frame.TargetSilhouette then
		local typeIcon = modelShown and petType and ns.petInfo and ns.petInfo:GetTypeIcon(petType)
		if typeIcon then
			frame.TargetSilhouette:SetTexture(typeIcon)
			frame.TargetSilhouette:SetTexCoord(ns.petInfo:GetTypeIconTexCoords(petType))
			ns.petInfo:PlaceTypeIcon(frame.TargetSilhouette, petType, 64, "CENTER", nil, nil, 0, 0)
			frame.TargetSilhouette:Show()
		else
			frame.TargetSilhouette:Hide()
		end
	end
end

function panel:LoadTargetTeam()
	local npcID = self.frame and self.frame._targetNpcID or getCurrentNpcID()
	if not npcID then
		return
	end
	if ns.interact and ns.interact.LoadPreferred then
		ns.interact:LoadPreferred(npcID)
	else
		local teamID = ns.savedTargets:GetPreferredTeamID(npcID)
		if teamID then
			ns.loadTeam:LoadTeamID(teamID)
		end
	end
	self:UpdateTeamPane()
end

function panel:LoadRandomCounters()
	if not canSlotPets() then
		print((C and C.CHAT_PREFIX or "|cff66bbffFight Club|r") .. ": can't change pets right now.")
		return
	end

	local npcID = getCurrentNpcID()
	local enemyTypes = enemyTypesForNpc(npcID)
	-- Fall back: if we have a hard target with a battle-pet species, use that type.
	if #enemyTypes == 0 and UnitExists("target") and UnitBattlePetSpeciesID then
		local speciesID = UnitBattlePetSpeciesID("target")
		if speciesID and speciesID > 0 then
			local ok, _, _, petType = pcall(C_PetJournal.GetPetInfoBySpeciesID, speciesID)
			if ok and petType then
				enemyTypes[1], enemyTypes[2], enemyTypes[3] = petType, petType, petType
			end
		end
	end

	local exclude = {}
	local picked = 0
	for slot = 1, 3 do
		local petID = pickCounterPet(enemyTypes[slot], exclude)
		if petID then
			exclude[petID] = true
			ns.loadouts:SlotPet(slot, petID)
			picked = picked + 1
		end
	end
	refreshBlizzardLoadoutUI()
	-- Random counters are not a saved team.
	if ns.loadTeam and ns.loadTeam.UnloadTeam then
		-- Keep slotted pets; only clear "current team" association.
		ns.settings.currentTeamID = nil
		ns.events:Fire("FIGHTCLUB_TEAM_LOADED", nil)
	end
	self:UpdateTeamPane()
	if picked == 0 then
		print((C and C.CHAT_PREFIX or "|cff66bbffFight Club|r") .. ": no counter pets found.")
	elseif not npcID and #enemyTypes == 0 then
		print((C and C.CHAT_PREFIX or "|cff66bbffFight Club|r") .. ": no target type — loaded random healthy pets.")
	end
end

function panel:UpdateTeamPane()
	local frame = self.frame
	if not frame or not frame.TeamSlots then
		return
	end

	self:UpdateTargetPane()

	if frame.TeamTitle then
		frame.TeamTitle:SetText("Current Team")
	end
	local changedID = ns.loadTeam:GetChangedTeamID()
	if frame.TeamHint then
		local teamID = ns.settings.currentTeamID
		local team = teamID and ns.savedTeams[teamID]
		if changedID then
			frame.TeamHint:SetText(format("%s |cffff9933(changed)|r", ns.savedTeams[changedID].name or "Team"))
		elseif team and team.name then
			frame.TeamHint:SetText(team.name)
		else
			frame.TeamHint:SetText("Drag pets from the list")
		end
	end
	if frame.UpdateTeamButton then
		frame.UpdateTeamButton.teamID = changedID
		frame.UpdateTeamButton:SetShown(changedID ~= nil)
	end

	for slotIndex = 1, 3 do
		local slot = frame.TeamSlots[slotIndex]
		local displayID, a1, a2, a3 = ns.loadouts:GetSlot(slotIndex)
		local ok, loadedPetID = pcall(C_PetJournal.GetPetLoadOutInfo, slotIndex)
		local petID = (ok and type(loadedPetID) == "string" and loadedPetID) or (type(displayID) == "string" and displayID:find("^BattlePet%-") and displayID) or nil
		slot.petID = petID

		local function clearAbilities()
			for i = 1, 3 do
				local btn = slot.Abilities[i]
				btn.abilityID = nil
				btn.Icon:SetTexture(nil)
				btn:Hide()
			end
		end

		local function clearModel()
			if slot.Model then
				slot.Model:ClearModel()
				slot.Model:Hide()
				slot.Model.speciesID = nil
				slot.Model.displayID = nil
			end
			if slot.Portrait then
				slot.Portrait:Hide()
			end
		end

		local function styleTeamSlotBreed(breedName)
			local fs = slot.Breed
			if not fs then
				return
			end
			if not slot.FightClubTeamBreedStyled then
				local font = fs:GetFont()
				if font then
					fs:SetFont(font, 10, "OUTLINE")
				end
				fs:SetTextColor(0.94, 0.84, 0.55)
				fs:SetJustifyH("RIGHT")
				fs:SetDrawLayer("OVERLAY", 6)
				slot.FightClubTeamBreedStyled = true
			end
			-- Top-right of the slot (over model corner). Overlay only — no layout shift.
			fs:ClearAllPoints()
			fs:SetPoint("TOPRIGHT", slot, "TOPRIGHT", -4, -4)
			if breedName and breedName ~= "" then
				fs:SetText(breedName)
				fs:Show()
			else
				fs:SetText("")
				fs:Hide()
			end
		end

		local function styleLevelingArrow(info)
			local arrow = slot.LevelingArrow
			if not arrow then
				return
			end
			local level = info and tonumber(info.level) or nil
			local canLevel = info and info.valid and level and level >= 1 and level < 25
			if not canLevel then
				arrow:Hide()
				return
			end
			arrow:ClearAllPoints()
			-- A little left of the breed letters (or breed anchor if breed hidden).
			if slot.Breed and slot.Breed:IsShown() then
				arrow:SetPoint("RIGHT", slot.Breed, "LEFT", -3, 0)
			else
				arrow:SetPoint("TOPRIGHT", slot, "TOPRIGHT", -28, -4)
			end
			arrow:Show()
		end

		local function clearFamilyMark()
			if slot.TypeDecal then
				slot.TypeDecal:Hide()
			end
			styleTeamSlotBreed(nil)
			styleLevelingArrow(nil)
		end

		local function setFamilyMark(info)
			if not slot.TypeDecal or not info then
				clearFamilyMark()
				return
			end
			local typeIcon = ns.petInfo and ns.petInfo:GetTypeIcon(info.petType)
			if typeIcon then
				slot.TypeDecal:SetTexture(typeIcon)
				slot.TypeDecal:SetTexCoord(ns.petInfo:GetTypeIconTexCoords(info.petType))
				ns.petInfo:PlaceTypeIcon(slot.TypeDecal, info.petType, 48, "CENTER", slot.Model, "CENTER", 0, 0)
				slot.TypeDecal:SetAlpha(0.32)
				slot.TypeDecal:Show()
			else
				slot.TypeDecal:Hide()
			end
			styleTeamSlotBreed(info.breedName)
			styleLevelingArrow(info)
		end

		local special = ns.tags and ns.tags.IsSpecial and select(1, ns.tags:IsSpecial(displayID))
		if special and not petID then
			slot.Icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
			slot.Icon:SetDesaturated(false)
			slot.Name:SetText(special == "leveling" and "Leveling" or special == "random" and "Random" or special == "ignored" and "Ignored" or "Special")
			slot.Name:SetTextColor(NAME_R, NAME_G, NAME_B)
			slot.Sub:SetText("")
			slot.Sub:Show()
			if slot.IconBorder then
				slot.IconBorder:SetVertexColor(0.5, 0.5, 0.5, 0.8)
			end
			ns.ink:ShowRoundLevelBadge(slot, nil, false)
			ns.ink:ApplyTeamSlotWash(slot, nil)
			clearFamilyMark()
			setTeamSlotHealth(slot, nil)
			setTeamSlotXP(slot, nil)
			clearAbilities()
			clearModel()
			if slot.AbilityRow then
				slot.AbilityRow:Hide()
			end
		elseif petID then
			-- Health can change without a cache drop; read current journal stats.
			ns.petInfo:Invalidate(petID)
			local info = ns.petInfo:Get(petID)
			local showedAbilities = false
			if info and info.valid then
				local health = info.health or 0
				local maxHealth = info.maxHealth or 0
				local dead = maxHealth > 0 and health <= 0
				local injured = maxHealth > 0 and health > 0 and health < maxHealth
				slot.Icon:SetTexture(info.icon)
				slot.Icon:SetDesaturated(dead)
				slot.Name:SetText(info.name)
				if dead then
					slot.Name:SetTextColor(1, 0.35, 0.35)
				elseif injured then
					slot.Name:SetTextColor(1, 0.75, 0.4)
				else
					slot.Name:SetTextColor(info.qualityR or 1, info.qualityG or 1, info.qualityB or 1)
				end
				if slot.IconBorder then
					slot.IconBorder:SetVertexColor(info.qualityR or 0.5, info.qualityG or 0.5, info.qualityB or 0.5, 1)
				end
				ns.ink:ShowRoundLevelBadge(slot, info.level, info.level ~= nil)
				ns.ink:ApplyTeamSlotWash(slot, info.petType)
				setFamilyMark(info)
				slot.Sub:SetText("")
				slot.Sub:Hide()
				setTeamSlotHealth(slot, info)
				setTeamSlotXP(slot, info)

				local modelsOn = not ns.npcModel or not ns.npcModel.ModelsEnabled or ns.npcModel:ModelsEnabled()
				if slot.Portrait then
					slot.Portrait:Hide()
				end
				if modelsOn and slot.Model and ns.npcModel and info.speciesID then
					local shown = ns.npcModel:Apply(slot.Model, nil, {
						speciesID = info.speciesID,
						camScale = SLOT_MODEL_CAM,
					})
					if shown then
						slot.Model:Show()
					else
						clearModel()
					end
				elseif not modelsOn and slot.Model and ns.npcModel then
					clearModel()
					local portrait = ns.npcModel.EnsurePortrait and ns.npcModel:EnsurePortrait(slot, "Portrait", slot)
					local icon = info.icon or (ns.npcModel.IconForSpecies and ns.npcModel:IconForSpecies(info.speciesID))
					if portrait and ns.npcModel.ShowPortrait then
						ns.npcModel:ShowPortrait(portrait, icon, slot.Model, 64)
					end
				else
					clearModel()
				end
			else
				slot.Icon:SetTexture(nil)
				slot.Icon:SetDesaturated(false)
				slot.Name:SetText("Unknown")
				slot.Name:SetTextColor(0.7, 0.7, 0.7)
				slot.Sub:SetText("")
				slot.Sub:Hide()
				if slot.IconBorder then
					slot.IconBorder:SetVertexColor(0.5, 0.5, 0.5, 0.8)
				end
				ns.ink:ShowRoundLevelBadge(slot, nil, false)
				ns.ink:ApplyTeamSlotWash(slot, nil)
				clearFamilyMark()
				setTeamSlotHealth(slot, nil)
				setTeamSlotXP(slot, nil)
				clearAbilities()
				clearModel()
			end
			local abilities = { a1, a2, a3 }
			for i = 1, 3 do
				local btn = slot.Abilities[i]
				local abilityID = abilities[i]
				local icon = abilityID and ns.petInfo:GetAbilityIcon(abilityID)
				if icon then
					btn.abilityID = abilityID
					btn.Icon:SetTexture(icon)
					btn:Show()
					showedAbilities = true
				else
					btn.abilityID = nil
					btn.Icon:SetTexture(nil)
					btn:Hide()
				end
			end
			if showedAbilities then
				layoutAbilityRow(slot)
			elseif slot.AbilityRow then
				slot.AbilityRow:Hide()
			end
		else
			slot.Icon:SetTexture(nil)
			slot.Icon:SetDesaturated(false)
			slot.Name:SetText("Empty")
			slot.Name:SetTextColor(0.55, 0.55, 0.55)
			slot.Sub:SetText("Drop a pet here")
			slot.Sub:Show()
			if slot.IconBorder then
				slot.IconBorder:SetVertexColor(0.5, 0.5, 0.5, 0.8)
			end
			ns.ink:ShowRoundLevelBadge(slot, nil, false)
			ns.ink:ApplyTeamSlotWash(slot, nil)
			clearFamilyMark()
			setTeamSlotHealth(slot, nil)
			setTeamSlotXP(slot, nil)
			clearAbilities()
			clearModel()
			if slot.AbilityRow then
				slot.AbilityRow:Hide()
			end
		end
	end
end

function panel:Setup(frame)
	frame.Title:Hide()
	frame.Body:Hide()

	-- Slim top bar: centered Showing / Owned / Journal (ink cream, quiet outline).
	local top = CreateFrame("Frame", nil, frame)
	top:SetPoint("TOPLEFT", 0, -2)
	top:SetPoint("TOPRIGHT", 0, -2)
	top:SetHeight(COUNT_BAR_HEIGHT)

	local count = top:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	count:SetPoint("LEFT", top, "LEFT", 8, 0)
	count:SetPoint("RIGHT", top, "RIGHT", -8, 0)
	count:SetJustifyH("CENTER")
	count:SetJustifyV("MIDDLE")
	count:SetWordWrap(false)
	local fontPath, fontSize = count:GetFont()
	if fontPath then
		count:SetFont(fontPath, fontSize or 11, "OUTLINE")
	end
	local cream = ns.ink and ns.ink.COLOR and ns.ink.COLOR.cream
	if cream then
		count:SetTextColor(cream[1], cream[2], cream[3])
	else
		count:SetTextColor(0.95, 0.92, 0.86)
	end
	count:SetText("Loading pets...")
	frame.CountLabel = count

	-- Three panes @ PANE_WIDTH: Queue pinned RIGHT, Team beside it, Pets fills left
	-- (≈PANE_WIDTH when FRAME_WIDTH / journal widen fit).
	-- Search / Filter / Sort live inside the Pets pane chrome (like Team / Queue).
	local body = CreateFrame("Frame", nil, frame)
	body:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, 0)
	body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	frame.BodyPane = body

	local queuePane = ns.panelSurface:Create(body)
	queuePane:SetPoint("TOPRIGHT", 0, 0)
	queuePane:SetPoint("BOTTOMRIGHT", 0, 0)
	queuePane:SetWidth(PANE_WIDTH)
	if queuePane.SetClipsChildren then
		queuePane:SetClipsChildren(true)
	end
	frame.QueuePane = queuePane

	local teamPane = ns.panelSurface:Create(body)
	teamPane:SetPoint("TOPRIGHT", queuePane, "TOPLEFT", -PANE_GAP, 0)
	teamPane:SetPoint("BOTTOMRIGHT", queuePane, "BOTTOMLEFT", -PANE_GAP, 0)
	teamPane:SetWidth(PANE_WIDTH)
	if teamPane.SetClipsChildren then
		teamPane:SetClipsChildren(true)
	end
	frame.TeamPane = teamPane

	local listHolder = ns.panelSurface:Create(body)
	listHolder:SetPoint("TOPLEFT", 0, 0)
	listHolder:SetPoint("BOTTOMLEFT", 0, 0)
	listHolder:SetPoint("RIGHT", teamPane, "LEFT", -PANE_GAP, 0)
	if listHolder.SetClipsChildren then
		listHolder:SetClipsChildren(true)
	end
	frame.ListHolder = listHolder

	-- Pets pane chrome: Search / Filter / Sort only (count stays on top bar).
	local petsChrome = CreateFrame("Frame", nil, listHolder)
	petsChrome:SetPoint("TOPLEFT", 0, 0)
	petsChrome:SetPoint("TOPRIGHT", 0, 0)
	petsChrome:SetHeight(PETS_CHROME_HEIGHT)
	frame.PetsChrome = petsChrome

	local filterButton = CreateFrame("Button", nil, petsChrome, "UIPanelButtonTemplate")
	filterButton:SetSize(56, 18)
	filterButton:SetPoint("TOPRIGHT", -64, -5)
	filterButton:SetText("Filter")
	filterButton:SetScript("OnClick", function(button)
		panel:OpenFilterMenu(button)
	end)
	if ns.ink and ns.ink.StylePillTab then
		-- Gold “hot” Filter control (Full ink sketch toolbar).
		ns.ink:StylePillTab(filterButton, true)
	end
	frame.FilterButton = filterButton

	local sortButton = CreateFrame("Button", nil, petsChrome, "UIPanelButtonTemplate")
	sortButton:SetSize(56, 18)
	sortButton:SetPoint("TOPRIGHT", -4, -5)
	sortButton:SetText("Sort")
	sortButton:SetScript("OnClick", function(button)
		panel:OpenSortMenu(button)
	end)
	if ns.ink and ns.ink.StylePillTab then
		ns.ink:StylePillTab(sortButton, false)
	end
	frame.SortButton = sortButton

	local statsButton = CreateFrame("Button", nil, petsChrome, "UIPanelButtonTemplate")
	statsButton:SetSize(56, 18)
	statsButton:SetPoint("RIGHT", filterButton, "LEFT", -4, 0)
	statsButton:SetText("Stats")
	statsButton:SetScript("OnClick", function()
		ns.collectionStats:Toggle()
	end)
	statsButton:SetScript("OnEnter", function(button)
		GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Collection Statistics", 1, 1, 1)
		GameTooltip:AddLine("Species collected by family, source and expansion, and your pets by breed.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	statsButton:SetScript("OnLeave", GameTooltip_Hide)
	if ns.ink and ns.ink.StylePillTab then
		ns.ink:StylePillTab(statsButton, false)
	end
	frame.StatsButton = statsButton

	local search = CreateFrame("EditBox", nil, petsChrome, "SearchBoxTemplate")
	search:SetHeight(18)
	search:SetPoint("TOPLEFT", 6, -5)
	search:SetPoint("RIGHT", statsButton, "LEFT", -4, 0)
	search:SetAutoFocus(false)
	search:SetScript("OnTextChanged", function(editBox)
		if SearchBoxTemplate_OnTextChanged then
			SearchBoxTemplate_OnTextChanged(editBox)
		end
		ns.filters:SetSearch(editBox:GetText() or "")
	end)
	search:HookScript("OnEnter", function(editBox)
		GameTooltip:SetOwner(editBox, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText("Search", 1, 1, 1)
		GameTooltip:AddLine("Words match pet names, sources and ability names. Add filters like these:", 0.8, 0.8, 0.8, true)
		GameTooltip:AddDoubleLine("level>20  level=10-15", "Level", 1, 0.82, 0, 0.7, 0.7, 0.7)
		GameTooltip:AddDoubleLine("hp>=1500  power<300  speed=250-300", "Stats", 1, 0.82, 0, 0.7, 0.7, 0.7)
		GameTooltip:AddDoubleLine("breed=pp  quality=rare", "Breed, quality", 1, 0.82, 0, 0.7, 0.7, 0.7)
		GameTooltip:AddDoubleLine("family=beast  expansion=df", "Family, expansion", 1, 0.82, 0, 0.7, 0.7, 0.7)
		GameTooltip:AddDoubleLine("ability=bleed  ability=weather", "Ability text", 1, 0.82, 0, 0.7, 0.7, 0.7)
		GameTooltip:AddLine("Use != for \"not\", for example breed!=bb.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	search:HookScript("OnLeave", GameTooltip_Hide)
	frame.SearchBox = search

	body:SetScript("OnSizeChanged", function()
		if ns.panels.queue and ns.panels.queue.RefreshSidePane then
			ns.panels.queue:RefreshSidePane()
		end
		if panel.LayoutRows then
			panel:LayoutRows()
		end
	end)

	-- Top: Target title + Random Team / Load tucked in the top-right (no full-width button row).
	local randomBtn = CreateFrame("Button", nil, teamPane, "UIPanelButtonTemplate")
	randomBtn:SetSize(100, 20)
	randomBtn:SetPoint("TOPRIGHT", -8, -8)
	randomBtn:SetText("Random Team")
	randomBtn:SetScript("OnClick", function()
		panel:LoadRandomCounters()
	end)
	randomBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("Random Team", 1, 0.82, 0)
		GameTooltip:AddLine("Load three pets that counter the current target's enemy types (strong vs).", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	randomBtn:SetScript("OnLeave", GameTooltip_Hide)
	frame.RandomTeamButton = randomBtn

	local loadBtn = CreateFrame("Button", nil, teamPane, "UIPanelButtonTemplate")
	loadBtn:SetSize(56, 20)
	loadBtn:SetPoint("RIGHT", randomBtn, "LEFT", -4, 0)
	loadBtn:SetText("Load")
	loadBtn:Hide()
	loadBtn:SetScript("OnClick", function()
		panel:LoadTargetTeam()
	end)
	loadBtn:SetScript("OnEnter", function(self)
		if self.tooltip then
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:SetText(self.tooltip, 1, 1, 1)
			GameTooltip:Show()
		end
	end)
	loadBtn:SetScript("OnLeave", GameTooltip_Hide)
	frame.LoadTargetButton = loadBtn

	-- Title shares the top row with Load / Random Team; name sits on the next
	-- line so button chrome never covers the NPC name.
	local targetTitle = teamPane:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	targetTitle:SetPoint("TOPLEFT", 10, -10)
	targetTitle:SetPoint("RIGHT", loadBtn, "LEFT", -8, 0)
	targetTitle:SetJustifyH("LEFT")
	targetTitle:SetWordWrap(false)
	targetTitle:SetText("Target")
	frame.TargetTitle = targetTitle

	local targetName = teamPane:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	targetName:SetPoint("TOPLEFT", 10, -32)
	targetName:SetPoint("TOPRIGHT", -10, -32)
	targetName:SetJustifyH("LEFT")
	targetName:SetWordWrap(false)
	targetName:SetText("None")
	frame.TargetName = targetName

	-- Bottom: Current Team slots
	frame.TeamSlots = {}
	for i = 3, 1, -1 do
		local slot = createTeamSlot(teamPane, i)
		if i == 3 then
			slot:SetPoint("BOTTOMLEFT", 6, 8)
			slot:SetPoint("BOTTOMRIGHT", -6, 8)
		else
			slot:SetPoint("BOTTOMLEFT", frame.TeamSlots[i + 1], "TOPLEFT", 0, 4)
			slot:SetPoint("BOTTOMRIGHT", frame.TeamSlots[i + 1], "TOPRIGHT", 0, 4)
		end
		frame.TeamSlots[i] = slot
	end

	local teamHint = teamPane:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	teamHint:SetPoint("BOTTOMLEFT", frame.TeamSlots[1], "TOPLEFT", 4, 4)
	teamHint:SetPoint("BOTTOMRIGHT", frame.TeamSlots[1], "TOPRIGHT", -4, 4)
	teamHint:SetJustifyH("LEFT")
	teamHint:SetText("Drag pets from the list")
	frame.TeamHint = teamHint

	local teamTitle = teamPane:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	teamTitle:SetPoint("BOTTOMLEFT", teamHint, "TOPLEFT", 0, 2)
	teamTitle:SetPoint("BOTTOMRIGHT", teamHint, "TOPRIGHT", 0, 2)
	teamTitle:SetJustifyH("LEFT")
	teamTitle:SetText("Current Team")
	frame.TeamTitle = teamTitle

	-- Shown when the slots no longer match the team that was loaded.
	local updateBtn = CreateFrame("Button", nil, teamPane, "UIPanelButtonTemplate")
	updateBtn:SetSize(96, 20)
	updateBtn:SetPoint("BOTTOMRIGHT", frame.TeamSlots[1], "TOPRIGHT", -2, 4)
	updateBtn:SetText("Update Team")
	updateBtn:Hide()
	updateBtn:SetScript("OnClick", function(self)
		local team = self.teamID and ns.savedTeams[self.teamID]
		if team and ns.loadTeam:UpdateTeamFromLoadout(self.teamID) then
			print(format("%s Updated |cffffffff%s|r with your current pets.", C and C.CHAT_PREFIX or "Fight Club", team.name or "team"))
		end
		panel:UpdateTeamPane()
	end)
	updateBtn:SetScript("OnEnter", function(self)
		local team = self.teamID and ns.savedTeams[self.teamID]
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("Update Team", 1, 1, 1)
		GameTooltip:AddLine(format("Your pets or abilities no longer match %s. Save the current ones over it.",
			team and team.name or "the loaded team"), 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	updateBtn:SetScript("OnLeave", GameTooltip_Hide)
	frame.UpdateTeamButton = updateBtn
	teamHint:SetPoint("BOTTOMRIGHT", updateBtn, "BOTTOMLEFT", -4, 0)

	-- Fixed-height model host so Current Team isn't pushed into a huge empty gap.
	local modelHost = CreateFrame("Frame", nil, teamPane)
	modelHost:SetHeight(MODEL_HEIGHT)
	modelHost:SetPoint("TOPLEFT", targetName, "BOTTOMLEFT", 4, -4)
	modelHost:SetPoint("TOPRIGHT", teamPane, "TOPRIGHT", -8, 0)
	frame.ModelHost = modelHost

	-- Quiet family silhouette behind the 3D model (mirrors petCard.ModelType; not on team slots).
	local targetSilhouette = modelHost:CreateTexture(nil, "ARTWORK", nil, 0)
	targetSilhouette:SetSize(64, 64)
	targetSilhouette:SetPoint("CENTER", 0, 0)
	targetSilhouette:SetAlpha(0.18)
	targetSilhouette:Hide()
	frame.TargetSilhouette = targetSilhouette

	-- Target chrome host: quiet family wash (A) behind name + model only.
	local targetHost = CreateFrame("Frame", nil, teamPane)
	targetHost:SetPoint("TOPLEFT", 4, -4)
	targetHost:SetPoint("TOPRIGHT", -4, -4)
	targetHost:SetPoint("BOTTOMLEFT", modelHost, "BOTTOMLEFT", -2, -4)
	targetHost:SetPoint("BOTTOMRIGHT", modelHost, "BOTTOMRIGHT", 2, -4)
	targetHost:SetFrameLevel(math.max(1, (teamPane:GetFrameLevel() or 1)))
	frame.TargetHost = targetHost
	if ns.ink and ns.ink.ApplyTeamSlotWash then
		ns.ink:ApplyTeamSlotWash(targetHost, nil)
	end

	-- Click hit over name + model (not Load / Random Team). Same toggle as Pets list.
	local targetHit = CreateFrame("Button", nil, teamPane)
	targetHit:SetPoint("TOPLEFT", targetName, "TOPLEFT", -6, 10)
	targetHit:SetPoint("TOPRIGHT", modelHost, "TOPRIGHT", 4, 10)
	targetHit:SetPoint("BOTTOMLEFT", modelHost, "BOTTOMLEFT", -2, -2)
	targetHit:SetPoint("BOTTOMRIGHT", modelHost, "BOTTOMRIGHT", 4, -2)
	targetHit:SetFrameLevel((teamPane:GetFrameLevel() or 1) + 2)
	targetHit:RegisterForClicks("LeftButtonUp")
	targetHit:EnableMouse(true)
	frame.TargetHit = targetHit

	local function clickTargetCard()
		local key = frame._targetPetKey
		if key then
			panel:OnPetClick(key, "LeftButton")
		end
	end
	targetHit:SetScript("OnClick", clickTargetCard)

	local targetModel = CreateFrame("PlayerModel", nil, modelHost)
	targetModel:SetAllPoints()
	targetModel:SetFrameLevel(targetHit:GetFrameLevel() + 2)
	targetModel:Hide()
	if ns.npcModel then
		ns.npcModel:AttachDragRotate(targetModel)
	end
	-- Model sits above the hit button for drag-rotate; treat a click (no drag) like TargetHit.
	targetModel:HookScript("OnMouseDown", function(self, button)
		if button == "LeftButton" then
			self._fcClickX = GetCursorPosition()
		end
	end)
	targetModel:HookScript("OnMouseUp", function(self, button)
		if button ~= "LeftButton" then
			return
		end
		local start = self._fcClickX
		self._fcClickX = nil
		if start and math.abs((GetCursorPosition() or 0) - start) < 5 then
			clickTargetCard()
		end
	end)
	frame.TargetModel = targetModel

	-- Keep Load / Random above the Target hit so clicks still work.
	if frame.RandomTeamButton then
		frame.RandomTeamButton:SetFrameLevel(targetHit:GetFrameLevel() + 3)
	end
	if frame.LoadTargetButton then
		frame.LoadTargetButton:SetFrameLevel(targetHit:GetFrameLevel() + 3)
	end

	-- Keep Current Team parked under the model host (not stretched across leftover height).
	teamTitle:ClearAllPoints()
	teamTitle:SetPoint("TOPLEFT", modelHost, "BOTTOMLEFT", 0, -8)
	teamTitle:SetPoint("TOPRIGHT", modelHost, "BOTTOMRIGHT", 0, -8)
	teamHint:ClearAllPoints()
	teamHint:SetPoint("TOPLEFT", teamTitle, "BOTTOMLEFT", 0, -2)
	teamHint:SetPoint("TOPRIGHT", teamTitle, "BOTTOMRIGHT", 0, -2)
	frame.TeamSlots[1]:ClearAllPoints()
	frame.TeamSlots[1]:SetPoint("TOPLEFT", teamHint, "BOTTOMLEFT", -4, -4)
	frame.TeamSlots[1]:SetPoint("TOPRIGHT", teamHint, "BOTTOMRIGHT", 4, -4)
	for i = 2, 3 do
		frame.TeamSlots[i]:ClearAllPoints()
		frame.TeamSlots[i]:SetPoint("TOPLEFT", frame.TeamSlots[i - 1], "BOTTOMLEFT", 0, -4)
		frame.TeamSlots[i]:SetPoint("TOPRIGHT", frame.TeamSlots[i - 1], "BOTTOMRIGHT", 0, -4)
	end

	if ns.panels.queue and ns.panels.queue.AttachSidePane then
		local ok, err = pcall(ns.panels.queue.AttachSidePane, ns.panels.queue, queuePane)
		if not ok then
			print((ns.constants and ns.constants.CHAT_PREFIX or "Fight Club") .. " queue side pane error:", err)
		end
	end

	local viewport = CreateFrame("Frame", nil, listHolder)
	viewport:SetPoint("TOPLEFT", petsChrome, "BOTTOMLEFT", 4, -LIST_EDGE_PAD)
	viewport:SetPoint("BOTTOMRIGHT", -22, LIST_EDGE_PAD)
	if viewport.SetClipsChildren then
		viewport:SetClipsChildren(true)
	end
	viewport:EnableMouse(true)
	viewport:EnableMouseWheel(true)
	viewport:SetScript("OnMouseWheel", function(_, delta)
		panel:SetOffset((panel.offset or 0) - delta * 3)
	end)
	frame.ListViewport = viewport

	local scrollBar = CreateFrame("Slider", nil, listHolder)
	scrollBar:SetPoint("TOPRIGHT", petsChrome, "BOTTOMRIGHT", -4, -LIST_EDGE_PAD)
	scrollBar:SetPoint("BOTTOMRIGHT", -4, LIST_EDGE_PAD)
	scrollBar:SetWidth(16)
	scrollBar:SetOrientation("VERTICAL")
	scrollBar:SetMinMaxValues(0, 0)
	scrollBar:SetValue(0)
	scrollBar:SetObeyStepOnDrag(true)

	local track = scrollBar:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints()
	track:SetColorTexture(0.1, 0.1, 0.1, 0.8)

	local thumb = scrollBar:CreateTexture(nil, "ARTWORK")
	thumb:SetSize(14, 32)
	thumb:SetColorTexture(0.35, 0.35, 0.35, 1)
	scrollBar:SetThumbTexture(thumb)

	scrollBar:SetScript("OnValueChanged", function(_, value)
		local offset = math.floor(value + 0.5)
		if offset ~= (panel.offset or 0) then
			panel.offset = offset
			panel:UpdateList()
		end
	end)
	frame.ScrollBar = scrollBar

	viewport:SetScript("OnSizeChanged", function()
		panel:LayoutRows()
	end)

	ns.events:Register(panel, "FIGHTCLUB_ROSTER_UPDATED", function()
		panel:Refresh()
		panel:UpdateTeamPane()
	end)
	ns.events:Register(panel, "FIGHTCLUB_FILTERS_CHANGED", function()
		panel:Refresh()
	end)
	ns.events:Register(panel, "FIGHTCLUB_QUEUE_CHANGED", function()
		-- Repaint rows so the in-queue arrow follows adds/removes.
		if panel.frame and panel.frame.rows then
			panel:UpdateList()
		end
	end)
	ns.events:Register(panel, "FIGHTCLUB_TEAM_LOADED", function()
		panel:UpdateTeamPane()
		C_Timer.After(0.15, function()
			panel:UpdateTeamPane()
		end)
	end)
	ns.events:Register(panel, "FIGHTCLUB_TARGET_CHANGED", function()
		panel:UpdateTargetPane()
	end)

	if not panel._loadoutHooked then
		panel._loadoutHooked = true
		hooksecurefunc(C_PetJournal, "SetPetLoadOutInfo", function()
			C_Timer.After(0, function()
				if panel.frame and panel.frame:IsVisible() then
					panel:UpdateTeamPane()
				end
			end)
		end)
		hooksecurefunc(C_PetJournal, "SetAbility", function()
			C_Timer.After(0, function()
				if panel.frame and panel.frame:IsVisible() then
					panel:UpdateTeamPane()
				end
			end)
		end)
	end

	panel.frame = frame
	panel.results = {}
	panel.offset = 0

	C_Timer.After(0, function()
		panel:LayoutRows()
		panel:Refresh()
		panel:UpdateTeamPane()
		if not ns.roster:IsLoaded() then
			ns.roster:RequestUpdate()
		end
	end)
end

function panel:OnShow()
	self:LayoutRows()
	if not ns.roster:IsLoaded() then
		ns.roster:RequestUpdate()
	end
	self:Refresh()
	self:UpdateTeamPane()
	if ns.panels.queue and ns.panels.queue.RefreshSidePane then
		ns.panels.queue:RefreshSidePane()
	end
end

function panel:Refresh()
	if not self.frame or not self.frame.CountLabel then
		return
	end
	if not self.frame.rows then
		self:LayoutRows()
	end
	if ns.panels.queue and ns.panels.queue.RefreshSidePane then
		ns.panels.queue:RefreshSidePane()
	end

	local ok, results = pcall(function()
		return ns.filters:Run()
	end)
	if not ok then
		self.frame.CountLabel:SetText("Filter error - enable script errors")
		print((ns.constants and ns.constants.CHAT_PREFIX or "|cff66bbffFight Club|r") .. " filter error:", results)
		return
	end

	self.results = results or {}
	self:UpdateScrollRange()
	self:UpdateList()
	self:UpdateTeamPane()

	-- Quiet gold pipes between cream labels (ink chrome, not loud).
	local gold = "|cffc9b07a"
	local soft = "|cffefe6d4"
	self.frame.CountLabel:SetText(format(
		"%sShowing|r %s%d|r  %s·|r  %sOwned|r %s%d|r %s(%d unique)|r  %s·|r  %sJournal|r %s%d|r",
		gold,
		soft,
		#self.results,
		gold,
		gold,
		soft,
		ns.roster:GetNumOwned(),
		"|cffb8ad96",
		ns.roster:GetNumUniqueOwned(),
		gold,
		gold,
		soft,
		ns.roster:GetNumPets()
	))
end

function panel:OnPetClick(petKey, mouseButton)
	if mouseButton == "RightButton" then
		self:OpenPetMenu(petKey)
		return
	end

	if self.selectedPetKey == petKey and ns.petCard.frame and ns.petCard.frame:IsShown() then
		self.selectedPetKey = nil
		ns.petCard:Hide()
	else
		self.selectedPetKey = petKey
		ns.petCard:Show(petKey)
	end
	self:UpdateList()
	if ns.journal and ns.journal.UpdateEmbedSummonButton then
		ns.journal:UpdateEmbedSummonButton()
	end
end

local function indexOfPet(results, petKey)
	for i = 1, #(results or {}) do
		if results[i] == petKey then
			return i
		end
	end
	return nil
end

-- Switch to the Pets tab, scroll the list to petID, select it, and open its pet card.
-- If the pet is hidden by the current search or filters, filters are reset and the
-- search is set to the pet's species name. Returns true when the pet was shown.
function panel:ShowPetInList(petID, isRetry)
	if not petID or not self.frame or not ns.ui or not ns.ui.frame then
		return false
	end
	if ns.settings.minimized then
		ns.ui:SetMinimized(false)
	end
	if ns.settings.currentPanel ~= C.PANEL_PETS then
		ns.ui:SetPanel(C.PANEL_PETS)
	end

	self:Refresh()
	local index = indexOfPet(self.results, petID)

	if not index then
		local info = ns.petInfo:Get(petID)
		local text = (info and info.speciesName) or ""
		ns.filters:Reset()
		ns.filters:Set("search", text)
		if self.frame.SearchBox then
			self.frame.SearchBox:SetText(text)
		end
		index = indexOfPet(self.results, petID)
		if not index and ns.filters:Get().battleOnly then
			-- Pets that cannot battle are hidden by the default filters.
			ns.filters:Set("battleOnly", false)
			index = indexOfPet(self.results, petID)
		end
	end

	if not index then
		-- A just-learned pet can arrive before the roster has rescanned.
		if not isRetry then
			ns.roster:RequestUpdate()
			C_Timer.After(0.5, function()
				panel:ShowPetInList(petID, true)
			end)
		end
		return false
	end

	local numVisible = self.frame.numVisible or 1
	self:SetOffset(index - math.floor(numVisible / 2))
	self.selectedPetKey = petID
	ns.petCard:Show(petID)
	self:UpdateList()
	if ns.journal and ns.journal.UpdateEmbedSummonButton then
		ns.journal:UpdateEmbedSummonButton()
	end
	return true
end

function panel:OnPetEnter(button)
	local info = ns.petInfo:Get(button.petKey)
	if not info or not info.valid then
		return
	end

	GameTooltip:SetOwner(button, "ANCHOR_CURSOR")
	GameTooltip:SetText(info.name, info.qualityR or 1, info.qualityG or 1, info.qualityB or 1)
	if info.isOwned then
		GameTooltip:AddLine(format("Level %d", info.level or 0), 1, 1, 1)
		if info.breedName then
			GameTooltip:AddLine("Breed: " .. info.breedName, 0.6, 0.9, 1)
		end
		GameTooltip:AddLine("Drag onto a team slot to load", 0.5, 0.5, 0.5)
	else
		GameTooltip:AddLine("Not collected", 1, 0.3, 0.3)
	end
	GameTooltip:AddLine("Click for pet card", 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

function panel:OpenPetMenu(petKey)
	local info = ns.petInfo:Get(petKey)
	if not info or not info.valid then
		return
	end

	local menu = {
		{ text = info.name, isTitle = true },
	}

	if info.isOwned and info.petID then
		menu[#menu + 1] = {
			text = info.isFavorite and "Remove Favorite" or "Set Favorite",
			func = function()
				C_PetJournal.SetFavorite(info.petID, info.isFavorite and 0 or 1)
				ns.petInfo:Invalidate(info.petID)
				panel:Refresh()
			end,
		}
		menu[#menu + 1] = {
			text = "Summon",
			func = function()
				C_PetJournal.SummonPetByGUID(info.petID)
			end,
		}
		menu[#menu + 1] = {
			text = "Rename",
			func = function()
				StaticPopup_Show("FIGHTCLUB_RENAME_PET", info.name, nil, info.petID)
			end,
		}
		for slot = 1, 3 do
			menu[#menu + 1] = {
				text = format("Put in Slot %d", slot),
				func = function()
					slotPetIntoLoadout(slot, info.petID)
				end,
			}
		end
		menu[#menu + 1] = {
			text = "Add to Team",
			func = function()
				panel:AddPetToNewTeam(info.petID)
			end,
		}
		local currentTag = ns.petMarks:GetTag(info.petID)
		local tagMenu = { { text = "Tag", isTitle = true } }
		for tag = 1, ns.petMarks.NUM_TAGS do
			tagMenu[#tagMenu + 1] = {
				text = ns.petMarks:GetTagLabel(tag),
				checked = currentTag == tag,
				func = function()
					ns.petMarks:SetTag(info.petID, currentTag ~= tag and tag or nil)
				end,
			}
		end
		tagMenu[#tagMenu + 1] = {
			text = "Remove Tag",
			disabled = currentTag == nil,
			func = function()
				ns.petMarks:SetTag(info.petID, nil)
			end,
		}
		menu[#menu + 1] = {
			text = "Tag",
			hasArrow = true,
			submenu = tagMenu,
			submenuWidth = 130,
		}
		if ns.queue and ns.queue:PetIDCanLevel(info.petID) then
			local queued = ns.queue:IsPetLeveling(info.petID)
			menu[#menu + 1] = {
				text = queued and "Remove from Queue" or "Add to Queue",
				func = function()
					if queued then
						ns.queue:RemovePetID(info.petID)
					else
						ns.queue:AddPetID(info.petID)
					end
				end,
			}
		end

		-- Release / Put in Cage, gated like Blizzard's Pet Journal menu.
		local inBattle = C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle()
		local slotted = journalCheck("PetIsSlotted", info.petID)
		if journalCheck("PetCanBeReleased", info.petID) then
			local blocked = inBattle and " (in battle)" or slotted and " (in battle slot)" or ""
			menu[#menu + 1] = {
				text = "Release" .. blocked,
				disabled = blocked ~= "",
				func = function()
					StaticPopup_Show("FIGHTCLUB_RELEASE_PET", info.name, nil, info.petID)
				end,
			}
		end
		if journalCheck("PetIsTradable", info.petID) then
			local blocked = inBattle and " (in battle)"
				or slotted and " (in battle slot)"
				or journalCheck("PetIsHurt", info.petID) and " (heal first)"
				or ""
			menu[#menu + 1] = {
				text = "Put in Cage" .. blocked,
				disabled = blocked ~= "",
				func = function()
					if ns.settings.confirmDeletes == false then
						-- Skip the question; OnAccept does the same checks.
						StaticPopupDialogs["FIGHTCLUB_CAGE_PET"].OnAccept(nil, info.petID)
						return
					end
					StaticPopup_Show("FIGHTCLUB_CAGE_PET", info.name, nil, info.petID)
				end,
			}
		end
	end

	local hidden = ns.petMarks:IsHidden(info)
	menu[#menu + 1] = {
		text = hidden and "Unhide" or (info.isOwned and "Hide This Pet" or "Hide This Species"),
		func = function()
			ns.petMarks:SetHidden(info, not hidden)
		end,
	}

	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, "cursor")
end

-- Safe yes/no wrapper for C_PetJournal checks (missing API or error = false).
function journalCheck(apiName, petID)
	local fn = C_PetJournal and C_PetJournal[apiName]
	if not fn or not petID then
		return false
	end
	local ok, result = pcall(fn, petID)
	return ok and result and true or false
end

-- After a pet leaves the collection: drop cached info, close its card, prune the queue.
local function onPetRemoved(petID)
	ns.petInfo:Invalidate(petID)
	ns.petMarks:Forget(petID)
	if panel.selectedPetKey == petID then
		panel.selectedPetKey = nil
	end
	local card = ns.petCard and ns.petCard.frame
	if card and card:IsShown() and card.petKey == petID then
		ns.petCard:Hide()
	end
	C_Timer.After(0.5, function()
		if ns.queue and ns.queue.Update then
			ns.queue:Update()
		end
	end)
end

StaticPopupDialogs["FIGHTCLUB_RELEASE_PET"] = {
	text = "Release %s?\n\nThis permanently removes the pet from your collection.",
	button1 = YES,
	button2 = NO,
	OnAccept = function(_, petID)
		if petID and journalCheck("PetCanBeReleased", petID) then
			C_PetJournal.ReleasePetByID(petID)
			onPetRemoved(petID)
		end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	showAlert = true,
	preferredIndex = 3,
}

StaticPopupDialogs["FIGHTCLUB_CAGE_PET"] = {
	text = "Put %s in a cage?\n\nThe pet leaves your collection and goes into your bags as a tradable item.",
	button1 = YES,
	button2 = NO,
	OnAccept = function(_, petID)
		if petID and journalCheck("PetIsTradable", petID) then
			C_PetJournal.CagePetByID(petID)
			onPetRemoved(petID)
		end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

function panel:AddPetToNewTeam(petID)
	local teamID = ns.savedTeams:AddPetToTeam(nil, petID)
	if not teamID then
		return
	end
	ns.ui:SetPanel(ns.constants.PANEL_TEAMS)
	if ns.panels.teams then
		ns.panels.teams.selectedTeamID = teamID
		ns.savedTeams:CopyToSideline(teamID)
		ns.panels.teams:Refresh()
	end
end

local function typeFilterSubmenu(title, key)
	local filters = ns.filters:Get()
	local menu = {
		{ text = title, isTitle = true },
	}
	local numTypes = C_PetJournal.GetNumPetTypes() or 10
	for i = 1, numTypes do
		local l, r, t, b = ns.petInfo:GetTypeIconTexCoords(i)
		menu[#menu + 1] = {
			text = petTypeName(i),
			icon = ns.petInfo:GetTypeIcon(i),
			iconTexCoord = { l, r, t, b },
			iconY = ns.petInfo:GetTypeIconYOffset(i, 16),
			checked = not not filters[key][i],
			func = function() ns.filters:Toggle(key, i) end,
			keepShownOnClick = true,
		}
	end
	return menu
end

function panel:OpenFilterMenu(anchor)
	local filters = ns.filters:Get()

	local rarityMenu = {
		{ text = "Rarity", isTitle = true },
	}
	for quality = 1, 4 do
		local name = _G["ITEM_QUALITY" .. (quality - 1) .. "_DESC"] or ("Quality " .. quality)
		rarityMenu[#rarityMenu + 1] = {
			text = name,
			checked = not not filters.rarities[quality],
			func = function() ns.filters:Toggle("rarities", quality) end,
			keepShownOnClick = true,
		}
	end

	local sourceMenu = {
		{ text = "Source", isTitle = true },
	}
	local numSources = C_PetJournal.GetNumPetSources() or 0
	for i = 1, numSources do
		sourceMenu[#sourceMenu + 1] = {
			text = _G["BATTLE_PET_SOURCE_" .. i] or ("Source " .. i),
			checked = not not filters.sources[i],
			func = function() ns.filters:Toggle("sources", i) end,
			keepShownOnClick = true,
		}
	end

	local expansionMenu = {
		{ text = "Expansion", isTitle = true },
	}
	local numExpansions = GetNumExpansions and GetNumExpansions() or 11
	for expansionID = 0, numExpansions - 1 do
		local name = _G["EXPANSION_NAME" .. expansionID]
		if name then
			expansionMenu[#expansionMenu + 1] = {
				text = name,
				checked = not not filters.expansions[expansionID],
				func = function() ns.filters:Toggle("expansions", expansionID) end,
				keepShownOnClick = true,
			}
		end
	end

	local breedMenu = {
		{ text = "Breed", isTitle = true },
	}
	for breedID = 3, 12 do
		breedMenu[#breedMenu + 1] = {
			text = ns.breed:GetName(breedID),
			checked = not not filters.breeds[breedID],
			func = function() ns.filters:Toggle("breeds", breedID) end,
			keepShownOnClick = true,
		}
	end

	local tagMenu = {
		{ text = "Tags", isTitle = true },
	}
	for tag = 1, ns.petMarks.NUM_TAGS do
		tagMenu[#tagMenu + 1] = {
			text = ns.petMarks:GetTagLabel(tag),
			checked = not not filters.tags[tag],
			func = function() ns.filters:Toggle("tags", tag) end,
			keepShownOnClick = true,
		}
	end
	tagMenu[#tagMenu + 1] = {
		text = "No Tag",
		checked = not not filters.tags[0],
		func = function() ns.filters:Toggle("tags", 0) end,
		keepShownOnClick = true,
	}

	local otherMenu = {
		{ text = "Other", isTitle = true },
	}
	for _, entry in ipairs(ns.filters.OTHER) do
		otherMenu[#otherMenu + 1] = {
			text = entry.label,
			checked = not not (filters.other and filters.other[entry.key]),
			func = function() ns.filters:Toggle("other", entry.key) end,
			keepShownOnClick = true,
		}
	end

	local levelMenu = {
		{ text = "Level", isTitle = true },
		{
			text = "Any Level",
			func = function()
				ns.filters:Set("levelMin", 1, true)
				ns.filters:Set("levelMax", 25)
			end,
			keepShownOnClick = true,
		},
		{
			text = "Level 25",
			func = function()
				ns.filters:Set("levelMin", 25, true)
				ns.filters:Set("levelMax", 25)
			end,
			keepShownOnClick = true,
		},
		{
			text = "Level 1-24",
			func = function()
				ns.filters:Set("levelMin", 1, true)
				ns.filters:Set("levelMax", 24)
			end,
			keepShownOnClick = true,
		},
	}

	showMenu({
		{ text = "Filters", isTitle = true },
		{
			text = "Collected",
			checked = filters.collected,
			func = function() ns.filters:Toggle("collected") end,
			keepShownOnClick = true,
		},
		{
			text = "Missing",
			checked = filters.missing,
			func = function() ns.filters:Toggle("missing") end,
			keepShownOnClick = true,
		},
		{
			text = "Favorites Only",
			checked = filters.favoritesOnly,
			func = function() ns.filters:Toggle("favoritesOnly") end,
			keepShownOnClick = true,
		},
		{
			text = "Battle Pets Only",
			checked = filters.battleOnly ~= false,
			func = function() ns.filters:Toggle("battleOnly") end,
			keepShownOnClick = true,
		},
		{
			text = "Hide Duplicates",
			checked = filters.unique,
			func = function() ns.filters:Toggle("unique") end,
			keepShownOnClick = true,
		},
		{
			text = "Family",
			hasArrow = true,
			submenu = typeFilterSubmenu("Family", "families"),
		},
		{
			text = "Strong vs",
			hasArrow = true,
			submenu = typeFilterSubmenu("Strong vs", "strong"),
		},
		{
			text = "Tough vs",
			hasArrow = true,
			submenu = typeFilterSubmenu("Tough vs", "tough"),
		},
		{
			text = "Rarity",
			hasArrow = true,
			submenu = rarityMenu,
			submenuWidth = 140,
		},
		{
			text = "Source",
			hasArrow = true,
			submenu = sourceMenu,
			submenuWidth = 168,
		},
		{
			text = "Level",
			hasArrow = true,
			submenu = levelMenu,
			submenuWidth = 130,
		},
		{
			text = "Expansion",
			hasArrow = true,
			submenu = expansionMenu,
			submenuWidth = 170,
		},
		{
			text = "Breed",
			hasArrow = true,
			submenu = breedMenu,
			submenuWidth = 110,
		},
		{
			text = "Tags",
			hasArrow = true,
			submenu = tagMenu,
			submenuWidth = 130,
		},
		{
			text = "Other",
			hasArrow = true,
			submenu = otherMenu,
			submenuWidth = 190,
		},
		{
			text = format("Show Hidden Pets (%d)", ns.petMarks:CountHidden()),
			checked = not not filters.showHidden,
			func = function() ns.filters:Toggle("showHidden") end,
			keepShownOnClick = true,
		},
		{
			text = "Add Filtered to Queue",
			func = function()
				if not ns.queue then
					return
				end
				ns.queue:FillFromFiltered()
			end,
		},
		{
			text = "Reset Filters",
			func = function() ns.filters:Reset() end,
		},
		{ text = "Cancel" },
	}, anchor)
end

function panel:OpenSortMenu(anchor)
	local filters = ns.filters:Get()
	local menu = {
		{ text = "Sort", isTitle = true },
	}

	for _, entry in ipairs(ns.sort.names) do
		menu[#menu + 1] = {
			text = entry.label,
			checked = (filters.sort or "name") == entry.key,
			func = function()
				ns.filters:Set("sort", entry.key)
			end,
		}
	end

	-- Second and third sort levels, used when pets tie on the ones before.
	local function levelSubmenu(field, earlier)
		local sub = {
			{
				text = "None",
				checked = not filters[field],
				func = function()
					ns.filters:Set(field, nil)
				end,
			},
		}
		for _, entry in ipairs(ns.sort.names) do
			local used = false
			for _, key in ipairs(earlier) do
				if key == entry.key then
					used = true
				end
			end
			if not used then
				sub[#sub + 1] = {
					text = entry.label,
					checked = filters[field] == entry.key,
					func = function()
						ns.filters:Set(field, entry.key)
					end,
				}
			end
		end
		return sub
	end
	local primary = filters.sort or "name"
	local secondLabel = filters.sort2 and filters.sort2 ~= primary and ns.sort:GetLabel(filters.sort2)
	menu[#menu + 1] = {
		text = "Then By: " .. (secondLabel or "None"),
		submenu = levelSubmenu("sort2", { primary }),
	}
	if secondLabel then
		local thirdLabel = filters.sort3 and filters.sort3 ~= primary and filters.sort3 ~= filters.sort2
			and ns.sort:GetLabel(filters.sort3)
		menu[#menu + 1] = {
			text = "And Then By: " .. (thirdLabel or "None"),
			submenu = levelSubmenu("sort3", { primary, filters.sort2 }),
		}
	end

	menu[#menu + 1] = {
		text = "Reverse",
		checked = filters.reverse,
		func = function() ns.filters:Toggle("reverse") end,
		keepShownOnClick = true,
	}
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end
