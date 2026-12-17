--[[
	Pet switch UI (PetBattleFrame.BottomFrame.PetSelectionFrame).

	Blizzard's three ornate boxes are Pet1/Pet2/Pet3. Stock UI only shows
	portrait / name / HP. Fight Club restyles each into a tight card:
	portrait → name → health → three abilities (strong/weak arrows).
]]

local _, ns = ...

ns.petSwitcher = ns.petSwitcher or {}
local module = ns.petSwitcher

local ALLY = Enum.BattlePetOwner.Ally
local ENEMY = Enum.BattlePetOwner.Enemy

local CARD_WIDTH = 158
local CARD_HEIGHT = 152
local PORTRAIT = 48
local ABILITY = 28
local ABILITY_GAP = 5
local PAD = 10

local function getHealthRatio(petIndex)
	if not petIndex or petIndex < 1 then
		return 0, 0, 0
	end
	local health = C_PetBattles.GetHealth(ALLY, petIndex) or 0
	local maxHealth = C_PetBattles.GetMaxHealth(ALLY, petIndex) or 0
	if maxHealth <= 0 then
		return health, maxHealth, 0
	end
	return health, maxHealth, health / maxHealth
end

local function enemyActiveType()
	local enemyIndex = C_PetBattles.GetActivePet(ENEMY)
	if not enemyIndex or enemyIndex < 1 then
		return nil
	end
	return C_PetBattles.GetPetType(ENEMY, enemyIndex)
end

local function hideRegion(region)
	if not region then
		return
	end
	if region.SetAlpha then
		region:SetAlpha(0)
	end
	if region.Hide then
		region:Hide()
	end
end

local function swapModelsEnabled()
	return ns.settings.showSwapPetModels == true
end

local function hideModelSceneShadow(scene, petButton)
	if not scene and not petButton then
		return
	end
	local shadow = scene and scene.Shadow or petButton and petButton.Shadow
	if shadow then
		hideRegion(shadow)
	end
end

local function ensurePortraitClip(petButton)
	if not petButton.FightClubPortraitClip then
		local clip = CreateFrame("Frame", nil, petButton)
		clip:SetClipsChildren(true)
		petButton.FightClubPortraitClip = clip
	end
	return petButton.FightClubPortraitClip
end

-- Returns the frame abilities/name should anchor under (clip for 3D, icon for 2D).
local function applySwapPortrait(petButton, modelsOn)
	local scene = petButton.PetModelScene
	local icon = petButton.Icon or petButton.icon
	local portraitAnchor = icon

	if modelsOn and scene then
		local clip = ensurePortraitClip(petButton)
		clip:ClearAllPoints()
		clip:SetSize(PORTRAIT, PORTRAIT)
		clip:SetPoint("TOP", petButton, "TOP", 0, -PAD)
		clip:Show()

		if scene:GetParent() ~= clip then
			scene:SetParent(clip)
		end
		scene:ClearAllPoints()
		scene:SetAllPoints(clip)
		scene:Show()
		if scene.SetAlpha then
			scene:SetAlpha(1)
		end
		hideModelSceneShadow(scene, petButton)

		if icon then
			icon:Hide()
		end
		portraitAnchor = clip
	elseif scene and scene.Hide then
		if petButton.FightClubPortraitClip then
			petButton.FightClubPortraitClip:Hide()
		end
		scene:Hide()
	end

	return portraitAnchor
end

local function ensureAbilityButton(parent, index)
	parent.FightClubAbilities = parent.FightClubAbilities or {}
	local button = parent.FightClubAbilities[index]
	if button then
		-- Older builds used a full-rect black "border" that washed out the icon.
		if button.Border then
			button.Border:Hide()
		end
		return button
	end

	button = CreateFrame("Button", nil, parent)
	button:SetSize(ABILITY, ABILITY)
	button:EnableMouse(true)

	button.Icon = button:CreateTexture(nil, "ARTWORK")
	button.Icon:SetAllPoints()
	button.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	button.EffPad = button:CreateTexture(nil, "OVERLAY", nil, 1)
	button.EffPad:SetSize(11, 11)
	button.EffPad:SetPoint("BOTTOMRIGHT", 1, -1)
	button.EffPad:SetColorTexture(0, 0, 0, 0.8)
	button.EffPad:Hide()

	button.EffArrow = button:CreateTexture(nil, "OVERLAY", nil, 2)
	button.EffArrow:SetSize(9, 9)
	button.EffArrow:SetPoint("CENTER", button.EffPad, "CENTER", 0, 0)
	button.EffArrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
	button.EffArrow:Hide()

	button.Cooldown = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	button.Cooldown:SetPoint("CENTER", 0, 0)
	button.Cooldown:SetTextColor(1, 1, 1, 1)
	local font = button.Cooldown:GetFont()
	if font then
		button.Cooldown:SetFont(font, 13, "OUTLINE")
	end

	button:SetScript("OnEnter", function(self)
		if not self.abilityID then
			return
		end
		local maxHealth, power, speed = 1000, 100, 100
		if self.petIndex then
			maxHealth = C_PetBattles.GetMaxHealth(ALLY, self.petIndex) or maxHealth
			power = C_PetBattles.GetPower(ALLY, self.petIndex) or power
			speed = C_PetBattles.GetSpeed(ALLY, self.petIndex) or speed
		end
		if ns.abilityTooltip then
			ns.abilityTooltip:Show(self, self.abilityID, maxHealth, power, speed)
		end
	end)
	button:SetScript("OnLeave", function()
		if ns.abilityTooltip then
			ns.abilityTooltip:Hide()
		end
		GameTooltip:Hide()
	end)
	button:SetScript("OnClick", function() end)

	parent.FightClubAbilities[index] = button
	return button
end

local function ensureAbilityRow(petButton)
	if petButton.FightClubAbilityRow then
		return petButton.FightClubAbilityRow
	end
	local row = CreateFrame("Frame", nil, petButton)
	local width = ABILITY * 3 + ABILITY_GAP * 2
	row:SetSize(width, ABILITY)
	petButton.FightClubAbilityRow = row
	return row
end

local function updateAbilityButton(button, petIndex, slot, enemyType)
	local abilityID, name, icon = C_PetBattles.GetAbilityInfo(ALLY, petIndex, slot)
	button.petIndex = petIndex
	button.abilityID = abilityID
	button.abilityName = name
	if not abilityID then
		button:Hide()
		return
	end

	button.Icon:SetTexture(icon)
	button.Icon:SetVertexColor(1, 1, 1, 1)
	local _, currentCooldown, currentLockdown = C_PetBattles.GetAbilityState(ALLY, petIndex, slot)
	local turns = math.max(currentCooldown or 0, currentLockdown or 0)
	-- Only grey out while on cooldown; keep art bright otherwise.
	button.Icon:SetDesaturated(turns > 0)
	if turns > 0 then
		button.Cooldown:SetText(turns)
		button.Cooldown:Show()
	else
		button.Cooldown:SetText("")
		button.Cooldown:Hide()
	end

	local verdict
	if enemyType and ns.typeChart then
		local ok, _, _, _, _, _, _, abilityType = pcall(C_PetBattles.GetAbilityInfoByID, abilityID)
		if ok and abilityType then
			verdict = ns.typeChart:GetAbilityVsFamily(abilityType, enemyType)
		end
	end
	if verdict == "strong" then
		button.EffArrow:SetTexCoord(0, 0.5625, 1, 0)
		button.EffArrow:SetVertexColor(0.2, 0.95, 0.2, 1)
		button.EffPad:Show()
		button.EffArrow:Show()
	elseif verdict == "weak" then
		button.EffArrow:SetTexCoord(0, 0.5625, 0, 1)
		button.EffArrow:SetVertexColor(0.95, 0.25, 0.25, 1)
		button.EffPad:Show()
		button.EffArrow:Show()
	else
		button.EffPad:Hide()
		button.EffArrow:Hide()
	end
	button:Show()
end

local function clearTopFrameOverrides(frame)
	if not frame then
		return
	end
	if frame.FightClubDeadX then
		frame.FightClubDeadX:Hide()
	end
	if frame.FightClubInjuredWash then
		frame.FightClubInjuredWash:Hide()
	end
	local icon = frame.Icon or frame.icon
	if icon then
		if icon.SetDesaturated then
			icon:SetDesaturated(false)
		end
		if icon.SetVertexColor then
			icon:SetVertexColor(1, 1, 1)
		end
	end
end

local function styleSelectionPet(petButton, petIndex)
	if not petButton then
		return
	end

	petButton:SetSize(CARD_WIDTH, CARD_HEIGHT)

	-- Hide Blizzard chrome that leaves the empty ornate box / ghost art.
	hideRegion(petButton.Framing)
	hideRegion(petButton.SelectedTexture)
	hideRegion(petButton.MouseoverHighlight)
	hideRegion(petButton.HealthDivider)
	if petButton.GetNormalTexture then
		hideRegion(petButton:GetNormalTexture())
	end
	if petButton.GetPushedTexture then
		hideRegion(petButton:GetPushedTexture())
	end
	if petButton.GetHighlightTexture then
		hideRegion(petButton:GetHighlightTexture())
	end
	if petButton.GetCheckedTexture then
		hideRegion(petButton:GetCheckedTexture())
	end

	local modelsOn = swapModelsEnabled()
	local portraitAnchor = applySwapPortrait(petButton, modelsOn)

	if not petButton.FightClubCardBG then
		local bg = petButton:CreateTexture(nil, "BACKGROUND", nil, -7)
		bg:SetAllPoints()
		bg:SetColorTexture(0.05, 0.05, 0.07, 0.92)
		petButton.FightClubCardBG = bg
		local edge = petButton:CreateTexture(nil, "BACKGROUND", nil, -6)
		edge:SetPoint("TOPLEFT", 0, 0)
		edge:SetPoint("BOTTOMRIGHT", 0, 0)
		edge:SetColorTexture(0.45, 0.38, 0.22, 0.85)
		-- inset fill so edge reads as a thin rim
		local inset = petButton:CreateTexture(nil, "BACKGROUND", nil, -5)
		inset:SetPoint("TOPLEFT", 2, -2)
		inset:SetPoint("BOTTOMRIGHT", -2, 2)
		inset:SetColorTexture(0.05, 0.05, 0.07, 0.96)
		petButton.FightClubCardInset = inset
	end

	local icon = petButton.Icon or petButton.icon
	local name = petButton.Name
	local healthBar = petButton.ActualHealthBar
	local healthBG = petButton.HealthBarBG
	local healthText = petButton.HealthText
	local level = petButton.Level
	local levelUnderlay = petButton.LevelUnderlay
	local deadOverlay = petButton.DeadOverlay

	local showIconPortrait = not (modelsOn and petButton.PetModelScene)
	if icon and showIconPortrait then
		icon:SetParent(petButton)
		icon:ClearAllPoints()
		icon:SetSize(PORTRAIT, PORTRAIT)
		icon:SetPoint("TOP", petButton, "TOP", 0, -PAD)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		icon:SetDrawLayer("ARTWORK", 1)
		icon:Show()
		icon:SetAlpha(1)
	end

	local levelAnchor = portraitAnchor or icon
	if levelAnchor and ns.ink and ns.ink.RestyleBattleLevelBadge then
		ns.ink:RestyleBattleLevelBadge(petButton, levelAnchor)
	else
		if levelUnderlay and levelAnchor then
			levelUnderlay:SetParent(petButton)
			levelUnderlay:ClearAllPoints()
			levelUnderlay:SetPoint("BOTTOMRIGHT", levelAnchor, "BOTTOMRIGHT", 1, -1)
			levelUnderlay:SetDrawLayer("OVERLAY", 1)
			levelUnderlay:Show()
		end
		if level then
			level:SetParent(petButton)
			level:ClearAllPoints()
			level:SetPoint("CENTER", levelUnderlay or levelAnchor, "BOTTOMRIGHT", -6, 6)
			level:SetDrawLayer("OVERLAY", 2)
		end
	end

	if name then
		name:SetParent(petButton)
		name:ClearAllPoints()
		name:SetPoint("TOP", levelAnchor or icon, "BOTTOM", 0, -3)
		name:SetWidth(CARD_WIDTH - PAD * 2)
		name:SetJustifyH("CENTER")
		name:SetTextColor(1, 0.82, 0)
		name:Show()
	end

	local healthAnchor = name or levelAnchor or icon
	local barLeft = PAD + 4
	local barRight = PAD + 4
	if healthBG then
		healthBG:SetParent(petButton)
		healthBG:ClearAllPoints()
		healthBG:SetPoint("TOP", healthAnchor, "BOTTOM", 0, -3)
		healthBG:SetPoint("LEFT", petButton, "LEFT", barLeft, 0)
		healthBG:SetPoint("RIGHT", petButton, "RIGHT", -barRight, 0)
		healthBG:SetHeight(11)
		healthBG:SetAlpha(1)
		healthBG:Show()
	end
	if healthBar then
		healthBar:SetParent(petButton)
		healthBar:ClearAllPoints()
		healthBar:SetPoint("TOPLEFT", healthBG or healthAnchor, healthBG and "TOPLEFT" or "BOTTOMLEFT", healthBG and 0 or barLeft, healthBG and 0 or -3)
		healthBar:SetPoint("BOTTOMLEFT", healthBG or healthAnchor, healthBG and "BOTTOMLEFT" or "BOTTOMLEFT", healthBG and 0 or barLeft, healthBG and 0 or -14)
		local _, _, ratio = getHealthRatio(petIndex)
		local fullW = CARD_WIDTH - barLeft - barRight
		healthBar:SetWidth(math.max(ratio > 0 and 1 or 0, fullW * math.max(0, math.min(1, ratio))))
		healthBar:SetAlpha(1)
		healthBar:Show()
	end
	if healthText then
		healthText:SetParent(petButton)
		healthText:ClearAllPoints()
		healthText:SetPoint("CENTER", healthBG or healthBar, "CENTER", 0, 0)
		healthText:SetDrawLayer("OVERLAY", 3)
		healthText:Show()
	end

	local health, maxHealth = getHealthRatio(petIndex)
	local dead = maxHealth > 0 and health <= 0
	if icon and showIconPortrait then
		icon:SetDesaturated(dead)
		icon:SetVertexColor(dead and 0.55 or 1, dead and 0.55 or 1, dead and 0.55 or 1)
	elseif modelsOn and petButton.PetModelScene and petButton.PetModelScene.SetDesaturated then
		petButton.PetModelScene:SetDesaturated(dead)
	end
	if deadOverlay then
		deadOverlay:SetParent(petButton)
		deadOverlay:ClearAllPoints()
		if levelAnchor then
			deadOverlay:SetAllPoints(levelAnchor)
		elseif icon then
			deadOverlay:SetAllPoints(icon)
		end
		deadOverlay:SetDrawLayer("OVERLAY", 4)
		deadOverlay:SetShown(dead)
	end

	local row = ensureAbilityRow(petButton)
	row:ClearAllPoints()
	row:SetPoint("TOP", healthBG or healthBar or healthAnchor, "BOTTOM", 0, -6)

	local enemyType = enemyActiveType()
	for slot = 1, 3 do
		local abilityButton = ensureAbilityButton(row, slot)
		abilityButton:ClearAllPoints()
		abilityButton:SetPoint("LEFT", row, "LEFT", (slot - 1) * (ABILITY + ABILITY_GAP), 0)
		updateAbilityButton(abilityButton, petIndex, slot, enemyType)
	end
end

function module:RefreshSelection()
	local bottom = PetBattleFrame and PetBattleFrame.BottomFrame
	local sel = bottom and bottom.PetSelectionFrame
	if not sel or not sel:IsShown() then
		return
	end

	local numPets = C_PetBattles.GetNumPets(ALLY) or 3
	local visible = math.min(3, numPets)
	local gap = 10
	local total = visible * CARD_WIDTH + math.max(0, visible - 1) * gap
	local left = -total / 2

	for i = 1, 3 do
		local petButton = sel["Pet" .. i]
		if petButton then
			if i <= visible then
				petButton:Show()
				styleSelectionPet(petButton, i)
				petButton:ClearAllPoints()
				petButton:SetPoint("BOTTOMLEFT", sel, "BOTTOM", left + (i - 1) * (CARD_WIDTH + gap), 6)
			else
				petButton:Hide()
			end
		end
	end

	sel:SetHeight(CARD_HEIGHT + 16)
end

function module:RefreshBench()
	if not PetBattleFrame then
		return
	end
	clearTopFrameOverrides(PetBattleFrame.ActiveAlly)
	clearTopFrameOverrides(PetBattleFrame.Ally2)
	clearTopFrameOverrides(PetBattleFrame.Ally3)
end

function module:Refresh()
	if not C_PetBattles.IsInBattle() then
		return
	end
	self:RefreshBench()
	self:RefreshSelection()
end

function module:ScheduleRefresh()
	if self._pending then
		return
	end
	self._pending = true
	C_Timer.After(0, function()
		self._pending = false
		self:RefreshSelection()
	end)
end

function module:Setup()
	if not PetBattleFrame then
		return
	end

	local bottom = PetBattleFrame.BottomFrame
	local sel = bottom and bottom.PetSelectionFrame
	if sel and not sel.__fcHooked then
		sel.__fcHooked = true
		sel:HookScript("OnShow", function()
			-- Blizzard finishes filling pets after OnShow; restyle twice.
			module:RefreshSelection()
			C_Timer.After(0, function()
				module:RefreshSelection()
			end)
		end)
	end

	if type(PetBattlePetSelectionFrame_Show) == "function" and not module._showHooked then
		module._showHooked = true
		hooksecurefunc("PetBattlePetSelectionFrame_Show", function()
			module:ScheduleRefresh()
		end)
	end

	-- Catch Blizzard's per-pet updates that shove Icon/Name back.
	if type(PetBattlePetSelectionFrame_UpdateAvailable) == "function" and not module._updateHooked then
		module._updateHooked = true
		hooksecurefunc("PetBattlePetSelectionFrame_UpdateAvailable", function()
			module:ScheduleRefresh()
		end)
	end

	self:RefreshBench()
end

ns.events:Register(module, "PLAYER_LOGIN", function(self)
	if C_AddOns.IsAddOnLoaded("Blizzard_PetBattleUI") then
		self:Setup()
	else
		ns.events:Register(self, "ADDON_LOADED", function(_, addon)
			if addon == "Blizzard_PetBattleUI" then
				self:Setup()
				ns.events:Unregister(self, "ADDON_LOADED")
			end
		end)
	end

	ns.events:Register(self, "PET_BATTLE_OPENING_START", function()
		self:Setup()
	end)
	ns.events:Register(self, "PET_BATTLE_PET_CHANGED", function()
		self:ScheduleRefresh()
	end)
	ns.events:Register(self, "PET_BATTLE_PET_ROUND_PLAYBACK_COMPLETE", function()
		self:ScheduleRefresh()
	end)
	ns.events:Register(self, "PET_BATTLE_HEALTH_CHANGED", function()
		self:RefreshSelection()
	end)
end)
