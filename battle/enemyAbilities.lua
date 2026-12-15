local _, ns = ...

ns.enemyAbilities = {}

local module = ns.enemyAbilities

local ENEMY = Enum.BattlePetOwner.Enemy
local ALLY = Enum.BattlePetOwner.Ally
local ICON_SIZE = 48
local SPACING = 10
local PAD = 8

local bar
local abilityButtons = {}
local casts = {}
local currentRound = 0

local function wipeCasts()
	wipe(casts)
	currentRound = 0
end

local function ensurePetCasts(index)
	if not casts[index] then
		casts[index] = {}
	end
	return casts[index]
end

local function getRemainingCooldown(enemyIndex, slot, abilityID, baseCooldown)
	local petCasts = casts[enemyIndex]
	local cast = petCasts and petCasts[slot]
	if not cast or cast.id ~= abilityID then
		return 0
	end
	return math.max(0, (baseCooldown or 0) + cast.turn - currentRound)
end

local function getCenterOffset(frame)
	local left = frame:GetLeft()
	local bottom = frame:GetBottom()
	local width = frame:GetWidth()
	local height = frame:GetHeight()
	if not left or not bottom or not width or not height then
		return nil, nil
	end
	local uiWidth = UIParent:GetWidth()
	local uiHeight = UIParent:GetHeight()
	local centerX = left + width / 2 - uiWidth / 2
	local centerY = bottom + height / 2 - uiHeight / 2
	return centerX, centerY
end

local function setDefaultAnchor()
	bar:ClearAllPoints()
	if PetBattleFrame and PetBattleFrame.BottomFrame then
		bar:SetPoint("BOTTOM", PetBattleFrame.BottomFrame, "TOP", 0, 28)
	else
		bar:SetPoint("CENTER", UIParent, "CENTER", 0, -160)
	end
end

local function applyLayout()
	if not bar then
		return
	end

	local savedX = ns.settings.enemyAbilityBarX
	local savedY = ns.settings.enemyAbilityBarY
	local width = ICON_SIZE * 3 + SPACING * 2 + PAD * 2
	local height = ICON_SIZE + PAD * 2
	bar:SetSize(width, height)

	for i = 1, 3 do
		local button = abilityButtons[i]
		button:SetSize(ICON_SIZE, ICON_SIZE)
		button:ClearAllPoints()
		if i == 1 then
			button:SetPoint("LEFT", bar, "LEFT", PAD, 0)
		else
			button:SetPoint("LEFT", abilityButtons[i - 1], "RIGHT", SPACING, 0)
		end
	end

	bar:ClearAllPoints()
	if type(savedX) == "number" and type(savedY) == "number" then
		bar:SetPoint("CENTER", UIParent, "CENTER", savedX, savedY)
	else
		setDefaultAnchor()
	end
end

local function showBarTooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	GameTooltip:SetText("Enemy abilities", 1, 1, 1)
	GameTooltip:AddLine("Shift-drag to move", 0.7, 0.7, 0.7)
	GameTooltip:Show()
end

local function startBarDrag()
	if not IsShiftKeyDown() or not bar then
		return
	end
	if ns.abilityTooltip then
		ns.abilityTooltip:Hide()
	end
	GameTooltip:Hide()
	bar.moving = true
	bar:StartMoving()
end

local function stopBarDrag()
	if not bar or not bar.moving then
		return
	end
	bar:StopMovingOrSizing()
	bar.moving = false
	local x, y = getCenterOffset(bar)
	if x and y then
		ns.settings.enemyAbilityBarX = math.floor(x + 0.5)
		ns.settings.enemyAbilityBarY = math.floor(y + 0.5)
	end
end

local function createAbilityButton(parent, index)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(ICON_SIZE, ICON_SIZE)
	button.abilitySlot = index

	button.Icon = button:CreateTexture(nil, "ARTWORK")
	button.Icon:SetAllPoints()
	button.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	button.Border = button:CreateTexture(nil, "OVERLAY", nil, 2)
	button.Border:SetAllPoints()
	button.Border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	button.Border:SetTexCoord(0.2, 0.8, 0.2, 0.8)
	button.Border:SetVertexColor(0.6, 0.6, 0.6, 0.9)

	button.CooldownText = button:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	button.CooldownText:SetPoint("CENTER", 0, 0)
	button.CooldownText:SetTextColor(1, 1, 1, 1)
	local font = button.CooldownText:GetFont()
	if font then
		button.CooldownText:SetFont(font, 22, "OUTLINE")
	end

	-- Base cooldown length (e.g. "this ability is a 4-round CD") — small corner badge.
	button.MaxCooldownBadge = CreateFrame("Frame", nil, button)
	button.MaxCooldownBadge:SetSize(18, 18)
	button.MaxCooldownBadge:SetPoint("TOPRIGHT", 3, 3)
	button.MaxCooldownBadge:SetFrameLevel(button:GetFrameLevel() + 5)
	button.MaxCooldownBadge:Hide()

	local function maskedCircle(parent, drawLayer, size, r, g, b, a)
		local tex = parent:CreateTexture(nil, drawLayer)
		tex:SetPoint("CENTER")
		tex:SetSize(size, size)
		tex:SetColorTexture(r, g, b, a)
		local mask = parent:CreateMaskTexture()
		mask:SetAllPoints(tex)
		mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		tex:AddMaskTexture(mask)
		return tex
	end

	-- Gold rim, then dark face so the max-CD digit stays readable on any icon art.
	button.MaxCooldownBadge.Ring = maskedCircle(button.MaxCooldownBadge, "BACKGROUND", 18, 0.95, 0.78, 0.2, 0.95)
	button.MaxCooldownBadge.Fill = maskedCircle(button.MaxCooldownBadge, "ARTWORK", 15, 0.06, 0.06, 0.08, 0.96)

	button.MaxCooldownText = button.MaxCooldownBadge:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	button.MaxCooldownText:SetPoint("CENTER", 0, 0.5)
	button.MaxCooldownText:SetTextColor(1, 0.92, 0.4, 1)
	local maxFont = button.MaxCooldownText:GetFont()
	if maxFont then
		button.MaxCooldownText:SetFont(maxFont, 11, "OUTLINE")
	end

	button.EffPad = button:CreateTexture(nil, "OVERLAY", nil, 0)
	button.EffPad:SetSize(14, 14)
	button.EffPad:SetPoint("TOPLEFT", 0, 0)
	button.EffPad:SetColorTexture(0, 0, 0, 0.75)
	button.EffPad:Hide()

	button.EffArrow = button:CreateTexture(nil, "OVERLAY", nil, 1)
	button.EffArrow:SetSize(12, 12)
	button.EffArrow:SetPoint("CENTER", button.EffPad, "CENTER", 0, 0)
	button.EffArrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
	button.EffArrow:Hide()

	button:SetScript("OnEnter", function(self)
		if not self.abilityID then
			showBarTooltip(self)
			return
		end
		local maxHealth, power, speed = 1000, 100, 100
		local enemyIndex = C_PetBattles.GetActivePet(ENEMY)
		if enemyIndex and enemyIndex > 0 then
			maxHealth = C_PetBattles.GetMaxHealth(ENEMY, enemyIndex) or maxHealth
			power = C_PetBattles.GetPower(ENEMY, enemyIndex) or power
			speed = C_PetBattles.GetSpeed(ENEMY, enemyIndex) or speed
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

	button:RegisterForDrag("LeftButton")
	button:SetScript("OnDragStart", startBarDrag)
	button:SetScript("OnDragStop", stopBarDrag)

	return button
end

local function updateBar()
	if not bar then
		return
	end

	if ns.settings.showEnemyAbilityBar == false or not C_PetBattles.IsInBattle() then
		bar:Hide()
		return
	end

	if C_PetBattles.ShouldShowPetSelect and C_PetBattles.ShouldShowPetSelect() then
		bar:Hide()
		return
	end

	local enemyIndex = C_PetBattles.GetActivePet(ENEMY)
	if not enemyIndex or enemyIndex == 0 then
		bar:Hide()
		return
	end

	local allyIndex = C_PetBattles.GetActivePet(ALLY)
	local allyType = allyIndex and allyIndex > 0 and C_PetBattles.GetPetType(ALLY, allyIndex) or nil

	local hasAbility = false
	for slot = 1, 3 do
		local button = abilityButtons[slot]
		local abilityID, name, icon, baseCooldown = C_PetBattles.GetAbilityInfo(ENEMY, enemyIndex, slot)
		if abilityID then
			hasAbility = true
			local remaining = getRemainingCooldown(enemyIndex, slot, abilityID, baseCooldown)
			button.abilityID = abilityID
			button.Icon:SetTexture(icon)
			button.Icon:SetDesaturated(remaining > 0)
			if remaining > 0 then
				button.CooldownText:SetText(remaining)
				button.CooldownText:Show()
			else
				button.CooldownText:SetText("")
				button.CooldownText:Hide()
			end
			if baseCooldown and baseCooldown > 0 then
				button.MaxCooldownText:SetText(baseCooldown)
				button.MaxCooldownBadge:Show()
			else
				button.MaxCooldownText:SetText("")
				button.MaxCooldownBadge:Hide()
			end

			local verdict
			if allyType and ns.typeChart then
				local ok, _, _, _, _, _, _, abilityType = pcall(C_PetBattles.GetAbilityInfoByID, abilityID)
				if ok and abilityType then
					verdict = ns.typeChart:GetAbilityVsFamily(abilityType, allyType)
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
		else
			button.abilityID = nil
			button.EffPad:Hide()
			button.EffArrow:Hide()
			button:Hide()
		end
	end

	bar:SetShown(hasAbility)
end

local function ensureBar()
	if bar then
		return
	end

	bar = CreateFrame("Frame", "FightClubEnemyAbilityBar", UIParent, "BackdropTemplate")
	bar:SetFrameStrata("HIGH")
	bar:SetClampedToScreen(true)
	bar:SetMovable(true)
	bar:EnableMouse(true)
	bar:Hide()

	bar:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 12,
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	bar:SetBackdropColor(0.05, 0.05, 0.08, 0.82)
	bar:SetBackdropBorderColor(0.45, 0.45, 0.5, 0.9)

	bar:SetScript("OnEnter", function(self)
		showBarTooltip(self)
	end)
	bar:SetScript("OnLeave", GameTooltip_Hide)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", startBarDrag)
	bar:SetScript("OnDragStop", stopBarDrag)

	bar.selectionPoll = 0
	bar.wasPetSelectShown = false
	bar:SetScript("OnUpdate", function(self, elapsed)
		self.selectionPoll = self.selectionPoll + elapsed
		if self.selectionPoll < 0.05 then
			return
		end
		self.selectionPoll = 0
		if not C_PetBattles.IsInBattle() then
			return
		end
		local shown = C_PetBattles.ShouldShowPetSelect and C_PetBattles.ShouldShowPetSelect() or false
		if shown ~= self.wasPetSelectShown then
			self.wasPetSelectShown = shown
			if shown then
				self:Hide()
			else
				updateBar()
			end
		end
	end)

	for i = 1, 3 do
		abilityButtons[i] = createAbilityButton(bar, i)
	end

	applyLayout()
end

local function isEnemyCastMessage(message)
	local isHeal = ACTION_SPELL_HEAL and message:find(ACTION_SPELL_HEAL, 1, true)
	local mentionsEnemy = message:find(_G.ENEMY or "Enemy", 1, true)
	if isHeal then
		return mentionsEnemy and true or false
	end
	return not mentionsEnemy
end

local function processCombatLog(message)
	if type(message) ~= "string" then
		return
	end
	if issecretvalue and issecretvalue(message) then
		return
	end

	if PET_BATTLE_COMBAT_LOG_NEW_ROUND then
		local pattern = PET_BATTLE_COMBAT_LOG_NEW_ROUND:gsub("%%d", "(%%d+)")
		local round = message:match(pattern)
		if round then
			currentRound = tonumber(round) or currentRound
			updateBar()
			return
		end
	end

	local abilityID = tonumber(message:match("|HbattlePetAbil:(%d+)"))
	if not abilityID or not isEnemyCastMessage(message) then
		return
	end

	local enemyIndex = C_PetBattles.GetActivePet(ENEMY)
	if not enemyIndex or enemyIndex == 0 then
		return
	end

	for slot = 1, 3 do
		local id = C_PetBattles.GetAbilityInfo(ENEMY, enemyIndex, slot)
		if id == abilityID then
			local petCasts = ensurePetCasts(enemyIndex)
			petCasts[slot] = { id = abilityID, turn = currentRound }
			updateBar()
			return
		end
	end
end

function module:ApplySettings()
	ensureBar()
	applyLayout()
	updateBar()
end

function module:PET_BATTLE_OPENING_START()
	wipeCasts()
	ensureBar()
	C_Timer.After(0, function()
		applyLayout()
		updateBar()
	end)
end

function module:PET_BATTLE_CLOSE()
	wipeCasts()
	if bar then
		bar:Hide()
	end
end

function module:CHAT_MSG_PET_BATTLE_COMBAT_LOG(message)
	processCombatLog(message)
end

function module:PET_BATTLE_PET_CHANGED()
	updateBar()
end

function module:PET_BATTLE_PET_ROUND_PLAYBACK_COMPLETE()
	updateBar()
end

ns.events:Register(module, "PLAYER_LOGIN", function(self)
	ns.events:Register(self, "PET_BATTLE_OPENING_START", self.PET_BATTLE_OPENING_START)
	ns.events:Register(self, "PET_BATTLE_CLOSE", self.PET_BATTLE_CLOSE)
	ns.events:Register(self, "CHAT_MSG_PET_BATTLE_COMBAT_LOG", self.CHAT_MSG_PET_BATTLE_COMBAT_LOG)
	ns.events:Register(self, "PET_BATTLE_PET_CHANGED", self.PET_BATTLE_PET_CHANGED)
	ns.events:Register(self, "PET_BATTLE_PET_ROUND_PLAYBACK_COMPLETE", self.PET_BATTLE_PET_ROUND_PLAYBACK_COMPLETE)
end)
