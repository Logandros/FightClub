--[[
	In-battle player ability bar cues.

	- Enlarge Blizzard ability buttons when Rematch is not already managing them
	- Large centered turn-count cooldown (hotkey stays in the corner)
	- Damage estimate on abilities whose damage scales with the user's health
	  (Explode), green when it is enough to finish the enemy pet

	Script recommendation wash was removed — Blizzard's strong-vs arrow is enough cue;
	Autobattle still comes from Pet Battle Scripts.
]]

local _, ns = ...

ns.abilityBar = ns.abilityBar or {}
local module = ns.abilityBar

local ICON_SIZE = 54
local CD_FONT_SIZE = 26

local updateHooked = false
local layoutHooked = false

local ALLY = Enum.BattlePetOwner.Ally
local ENEMY = Enum.BattlePetOwner.Enemy
local MAGIC = 6 -- Magic pets take at most 35% of their max health from one hit.

-- Ability ID -> share of the user's max health dealt as damage.
local HEALTH_SCALING = {
	[282] = 0.40, -- Explode
}

local function readable(value)
	if value == nil or (issecretvalue and issecretvalue(value)) then
		return nil
	end
	return value
end

-- Estimated damage of the ability in slot against the active enemy pet, and
-- whether that is enough to kill it. Buffs, debuffs and weather are not included.
function module:GetHealthScalingEstimate(slot)
	local allyIndex = readable(C_PetBattles.GetActivePet(ALLY))
	local enemyIndex = readable(C_PetBattles.GetActivePet(ENEMY))
	if not allyIndex or not enemyIndex then
		return nil
	end
	local abilityID, _, _, _, _, _, abilityType = C_PetBattles.GetAbilityInfo(ALLY, allyIndex, slot)
	abilityID = readable(abilityID)
	local share = abilityID and HEALTH_SCALING[abilityID]
	if not share then
		return nil
	end
	local maxHealth = readable(C_PetBattles.GetMaxHealth(ALLY, allyIndex))
	if not maxHealth or maxHealth <= 0 then
		return nil
	end
	local damage = maxHealth * share
	local enemyFamily = readable(C_PetBattles.GetPetType(ENEMY, enemyIndex))
	local matchup = ns.typeChart:GetAbilityVsFamily(readable(abilityType), enemyFamily)
	if matchup == "strong" then
		damage = damage * 1.5
	elseif matchup == "weak" then
		damage = damage * 2 / 3
	end
	local enemyMax = readable(C_PetBattles.GetMaxHealth(ENEMY, enemyIndex))
	if enemyFamily == MAGIC and enemyMax then
		damage = math.min(damage, enemyMax * 0.35)
	end
	damage = math.floor(damage + 0.5)
	local enemyHealth = readable(C_PetBattles.GetHealth(ENEMY, enemyIndex))
	return damage, enemyHealth and damage >= enemyHealth, abilityID
end

local function updateEstimate(button, slot)
	if not button then
		return
	end
	local damage, kills
	if ns.settings.showHealthDamageEstimate ~= false then
		damage, kills = module:GetHealthScalingEstimate(slot)
	end
	if not damage then
		if button.FightClubEstimate then
			button.FightClubEstimate:Hide()
		end
		return
	end
	if not button.FightClubEstimate then
		local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		text:SetPoint("BOTTOM", button, "BOTTOM", 0, 3)
		local font, size = text:GetFont()
		if font then
			text:SetFont(font, size or 11, "OUTLINE")
		end
		button.FightClubEstimate = text
	end
	button.FightClubEstimate:SetText("~" .. damage)
	if kills then
		button.FightClubEstimate:SetTextColor(0.25, 1, 0.25)
	else
		button.FightClubEstimate:SetTextColor(1, 1, 1)
	end
	button.FightClubEstimate:Show()
end

local function getBottomFrame()
	return PetBattleFrame and PetBattleFrame.BottomFrame
end

local function getAbilityButton(slot)
	local bottom = getBottomFrame()
	return bottom and bottom.abilityButtons and bottom.abilityButtons[slot]
end

local function getIcon(button)
	return button and (button.Icon or button.icon)
end

local function rematchOwnsButton(button)
	return button and (button.__rematchModernActionButton or button.__rematchActionManaged)
end

local function styleCooldownFont(button)
	local cd = button.Cooldown
	if not cd then
		return
	end
	cd:ClearAllPoints()
	cd:SetPoint("CENTER", button, "CENTER", 0, 0)
	cd:SetJustifyH("CENTER")
	cd:SetTextColor(1, 1, 1, 1)
	local font, _, flags = cd:GetFont()
	if font then
		cd:SetFont(font, CD_FONT_SIZE, flags and flags ~= "" and flags or "OUTLINE")
	end
	if button.CooldownShadow then
		-- Soften Blizzard's dim plate so the big turn number stays readable.
		button.CooldownShadow:SetAlpha(0.35)
	end
end

local function hideLegacyWash(button)
	-- Older builds painted a full-icon green wash; keep it hidden if present.
	if button.FightClubWash then
		button.FightClubWash:Hide()
	end
end

local function styleAbilityButton(button)
	if not button then
		return
	end

	if not rematchOwnsButton(button) then
		button:SetSize(ICON_SIZE, ICON_SIZE)
		local icon = getIcon(button)
		if icon then
			icon:ClearAllPoints()
			icon:SetAllPoints(button)
			icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		end
		local hotKey = button.HotKey
		if hotKey then
			hotKey:ClearAllPoints()
			hotKey:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
		end
	end

	styleCooldownFont(button)
	hideLegacyWash(button)
end

function module:Refresh()
	if not C_PetBattles.IsInBattle() then
		return
	end
	for slot = 1, 3 do
		styleAbilityButton(getAbilityButton(slot))
		updateEstimate(getAbilityButton(slot), slot)
	end
end

function module:OnActionButtonUpdate(button)
	if not button or not C_PetBattles.IsInBattle() then
		return
	end
	local bottom = getBottomFrame()
	if not bottom or not bottom.abilityButtons then
		return
	end
	for slot = 1, 3 do
		if bottom.abilityButtons[slot] == button then
			styleCooldownFont(button)
			hideLegacyWash(button)
			if not rematchOwnsButton(button) and button:GetWidth() < ICON_SIZE - 1 then
				button:SetSize(ICON_SIZE, ICON_SIZE)
			end
			return
		end
	end
end

function module:ScheduleRefresh()
	if self._pending then
		return
	end
	self._pending = true
	C_Timer.After(0, function()
		self._pending = false
		self:Refresh()
	end)
end

function module:Setup()
	if not getBottomFrame() then
		return
	end

	if not updateHooked and type(PetBattleActionButton_UpdateState) == "function" then
		updateHooked = true
		hooksecurefunc("PetBattleActionButton_UpdateState", function(button)
			module:OnActionButtonUpdate(button)
		end)
	end

	if not layoutHooked and type(PetBattleFrame_UpdateActionBarLayout) == "function" then
		layoutHooked = true
		hooksecurefunc("PetBattleFrame_UpdateActionBarLayout", function()
			module:ScheduleRefresh()
		end)
	end

	self:Refresh()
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
		self:ScheduleRefresh()
	end)
	ns.events:Register(self, "PET_BATTLE_PET_ROUND_PLAYBACK_COMPLETE", function()
		self:ScheduleRefresh()
	end)
	ns.events:Register(self, "PET_BATTLE_PET_CHANGED", function()
		self:ScheduleRefresh()
	end)
	ns.events:Register(self, "PET_BATTLE_HEALTH_CHANGED", function()
		self:ScheduleRefresh()
	end)
	ns.events:Register(self, "PET_BATTLE_MAX_HEALTH_CHANGED", function()
		self:ScheduleRefresh()
	end)
end)
