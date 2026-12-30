local _, ns = ...
local C = ns.constants

ns.chrome = {
	loadedFromTarget = false,
	safariShine = false,
}

local chrome = ns.chrome
local strip
local healBtn
local bandageBtn
local safariBtn
local lesserTreatBtn
local petTreatBtn
local levelingStoneBtn
local rarityStoneBtn
local felTouchedStoneBtn
local findBattleBtn
local battleDatesBtn
local importTeamsBtn
local exportTeamsBtn
local function isSecretValue(value)
	return issecretvalue and issecretvalue(value)
end

local function publicNumber(value)
	if isSecretValue(value) or type(value) ~= "number" then
		return nil
	end
	return value
end

local function getSpellTexture(spellID)
	if C_Spell and C_Spell.GetSpellTexture then
		return C_Spell.GetSpellTexture(spellID)
	end
	return GetSpellTexture and GetSpellTexture(spellID)
end

local function getItemIcon(itemID)
	if C_Item and C_Item.GetItemIconByID then
		return C_Item.GetItemIconByID(itemID)
	end
	return GetItemIcon and GetItemIcon(itemID)
end

local function getItemCount(itemID)
	local count
	if C_Item and C_Item.GetItemCount then
		count = C_Item.GetItemCount(itemID)
	elseif GetItemCount then
		count = GetItemCount(itemID)
	end
	return publicNumber(count) or 0
end

-- Ownership is the toy collection, not cached item or spell data.
-- PlayerHasToy can be false until the toy box finishes loading; callers
-- recheck on TOYS_UPDATED. A missing, secret, or failed result is not ownership.
function chrome:PlayerOwnsSafariHat()
	if not PlayerHasToy then
		return false
	end
	local ok, hasToy = pcall(PlayerHasToy, C.SAFARI_HAT_ITEM_ID)
	if not ok or isSecretValue(hasToy) then
		return false
	end
	return hasToy == true
end

local function safariAuraBySpell(spellID)
	if not spellID or isSecretValue(spellID) then
		return nil
	end
	if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
		local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
		if ok and aura then
			return aura
		end
	end
	return nil
end

local function safariAuraName(aura, fallback)
	if type(aura) == "table" and aura.name and not isSecretValue(aura.name) then
		return aura.name
	end
	return fallback
end

-- Worn state must not depend on toy item data. GetItemSpell returns nil until
-- the Safari Hat record is cached, which made a worn hat look unequipped.
function chrome:GetSafariBuffName()
	local knownID = C.SAFARI_HAT_SPELL_ID or 158486
	local knownAura = safariAuraBySpell(knownID)
	if knownAura then
		return safariAuraName(knownAura, "Safari Hat"), knownID
	end

	local itemID = C.SAFARI_HAT_ITEM_ID
	if C_Item and C_Item.RequestLoadItemDataByID then
		pcall(C_Item.RequestLoadItemDataByID, itemID)
	end
	local buffName, spellID
	if C_Item and C_Item.GetItemSpell then
		local ok, name, id = pcall(C_Item.GetItemSpell, itemID)
		if ok then
			buffName, spellID = name, id
		end
	end
	if isSecretValue(buffName) or isSecretValue(spellID) then
		buffName, spellID = nil, nil
	end
	if spellID and spellID ~= knownID then
		local aura = safariAuraBySpell(spellID)
		if aura then
			return safariAuraName(aura, buffName or "Safari Hat"), spellID
		end
	end

	-- Last check: the aura can be present even when a spell-id lookup misses.
	if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
		for i = 1, 80 do
			local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
			if not ok or not aura then
				break
			end
			local auraSpell = aura.spellId
			if auraSpell and not isSecretValue(auraSpell) and (auraSpell == knownID or (spellID and auraSpell == spellID)) then
				return safariAuraName(aura, buffName or "Safari Hat"), auraSpell
			end
		end
	end
	return nil
end

function chrome:IsPetInjured(petID)
	if type(petID) ~= "string" or not petID:find("^BattlePet%-") then
		return false
	end
	local info = ns.petInfo:Get(petID)
	if not info or not info.valid then
		return false
	end
	local health = publicNumber(info.health)
	local maxHealth = publicNumber(info.maxHealth)
	return health and maxHealth and maxHealth > 0 and health < maxHealth
end

function chrome:AnyPetInjured()
	if not ns.roster then
		return false
	end
	for petID in ns.roster:AllPets() do
		if type(petID) == "string" and petID:find("^BattlePet%-") then
			local info = ns.petInfo:Get(petID)
			if info and info.valid and info.isOwned and info.canBattle and self:IsPetInjured(petID) then
				return true
			end
		end
	end
	return false
end

-- Only pets on this team (or the live loadout for leveling/random slots).
function chrome:TeamHasInjuredPets(teamID)
	local team = teamID and ns.savedTeams[teamID]
	if not team or not team.pets then
		return false
	end
	for slot = 1, 3 do
		local petID = team.pets[slot]
		local special = ns.tags and ns.tags:IsSpecial(petID)
		if special == "ignored" then
			-- skip
		elseif special then
			local ok, loaded = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
			if ok and self:IsPetInjured(loaded) then
				return true
			end
		elseif self:IsPetInjured(petID) then
			return true
		end
	end
	return false
end

-- True when Revive is usable (not on CD) or at least one bandage is available.
function chrome:CanOfferHeal()
	local itemID = C.BANDAGE_ITEM_ID
	local count = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(itemID))
		or (GetItemCount and GetItemCount(itemID))
		or 0
	if type(count) == "number" and count > 0 then
		return true
	end
	local spellID = C.REVIVE_SPELL_ID
	if C_Spell and C_Spell.IsSpellUsable then
		local usable = C_Spell.IsSpellUsable(spellID)
		if type(usable) == "boolean" and usable then
			return true
		end
	elseif IsUsableSpell then
		local usable = IsUsableSpell(spellID)
		if type(usable) == "boolean" and usable then
			return true
		end
	end
	local start, duration
	if C_Spell and C_Spell.GetSpellCooldown then
		local info = C_Spell.GetSpellCooldown(spellID)
		if type(info) == "table" then
			start = publicNumber(info.startTime)
			duration = publicNumber(info.duration)
		end
	elseif GetSpellCooldown then
		local s, d = GetSpellCooldown(spellID)
		start, duration = publicNumber(s), publicNumber(d)
	end
	-- On cooldown (or secret/unreadable in restricted instances): treat as unavailable.
	if start and duration and duration > 1.5 then
		return false
	end
	-- Usability API unavailable but no CD readout — allow the warn so heal still surfaces outside instances.
	return true
end

-- True when the team (or what's in the battle slots) has a pet that can still
-- gain XP. A leveling slot only counts when the queue has a pet to put in it.
function chrome:TeamCanLevel(teamID)
	local team = teamID and ns.savedTeams[teamID]
	if team then
		for slot = 1, 3 do
			local petID = team.pets and team.pets[slot]
			local special = ns.tags:IsSpecial(petID)
			if special == "leveling" and ns.queue and ns.queue:HasPetThatCanLevel() then
				return true
			end
			if type(petID) == "string" and petID:find("^BattlePet%-") then
				local info = ns.petInfo:Get(petID)
				if info and info.valid and (info.level or 25) < 25 then
					return true
				end
			end
		end
	end
	-- Journal loadout after resolve (random → lowbie).
	for slot = 1, 3 do
		local ok, loaded = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
		if ok and type(loaded) == "string" then
			local info = ns.petInfo:Get(loaded)
			if info and info.valid and (info.level or 25) < 25 then
				return true
			end
		end
	end
	return false
end

local function createSecureButton(parent, name)
	local btn = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
	btn:SetSize(28, 28)
	btn:RegisterForClicks("AnyUp", "AnyDown")

	btn.Icon = btn:CreateTexture(nil, "ARTWORK")
	btn.Icon:SetAllPoints()
	btn.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	btn.Border = btn:CreateTexture(nil, "OVERLAY")
	btn.Border:SetAllPoints()
	btn.Border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	btn.Border:SetTexCoord(0.2, 0.8, 0.2, 0.8)
	btn.Border:SetVertexColor(0.65, 0.65, 0.65, 0.9)

	btn.Count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	btn.Count:SetPoint("BOTTOMRIGHT", 1, 1)

	btn.Cooldown = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
	btn.Cooldown:SetAllPoints()

	btn.Shine = btn:CreateTexture(nil, "OVERLAY", nil, 7)
	btn.Shine:SetAllPoints()
	btn.Shine:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	btn.Shine:SetBlendMode("ADD")
	btn.Shine:SetVertexColor(1, 0.85, 0.2, 0.85)
	btn.Shine:Hide()

	-- Shown while Safari Hat buff is active (click cancels).
	btn.Cancel = btn:CreateTexture(nil, "OVERLAY", nil, 6)
	btn.Cancel:SetSize(16, 16)
	btn.Cancel:SetPoint("TOPRIGHT", 2, 2)
	btn.Cancel:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
	btn.Cancel:Hide()

	btn:SetScript("OnLeave", GameTooltip_Hide)
	return btn
end

local function createClickButton(parent, name)
	local btn = CreateFrame("Button", name, parent)
	btn:SetSize(C.CHROME_ICON_SIZE or 28, C.CHROME_ICON_SIZE or 28)
	-- LeftButtonUp only — AnyUp+AnyDown double-fires OnClick (popup open then instant close).
	btn:RegisterForClicks("LeftButtonUp")

	btn.Icon = btn:CreateTexture(nil, "ARTWORK")
	btn.Icon:SetAllPoints()
	btn.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	btn.Border = btn:CreateTexture(nil, "OVERLAY")
	btn.Border:SetAllPoints()
	btn.Border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	btn.Border:SetTexCoord(0.2, 0.8, 0.2, 0.8)
	btn.Border:SetVertexColor(0.65, 0.65, 0.65, 0.9)

	btn.Count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	btn.Count:SetPoint("BOTTOMRIGHT", 1, 1)

	btn.Cancel = btn:CreateTexture(nil, "OVERLAY", nil, 6)
	btn.Cancel:SetSize(16, 16)
	btn.Cancel:SetPoint("TOPRIGHT", 2, 2)
	btn.Cancel:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
	btn.Cancel:Hide()

	btn:SetScript("OnLeave", GameTooltip_Hide)
	return btn
end

function chrome:PickBestStone(stoneList, defaultStone)
	local petID = C_PetJournal.GetSummonedPetGUID and C_PetJournal.GetSummonedPetGUID()
	local numTypes = (C_PetJournal.GetNumPetTypes and C_PetJournal.GetNumPetTypes()) or 10
	if type(petID) == "string" then
		local info = ns.petInfo:Get(petID)
		if info and info.valid and info.petType and stoneList[info.petType] then
			local itemID = stoneList[info.petType]
			if getItemCount(itemID) > 0 then
				return itemID
			end
		end
	end
	for i = numTypes + 1, #stoneList do
		local itemID = stoneList[i]
		if getItemCount(itemID) > 0 then
			return itemID
		end
	end
	return defaultStone
end

function chrome:UpdateItemButton(btn, itemID, fallbackIcon)
	if not btn or not itemID then
		return
	end
	-- Request icon data; until cached, SetTexture(nil) would leave the previous art
	-- stuck on the button (looked like satchel "needed a mouseover to stick").
	if C_Item and C_Item.RequestLoadItemDataByID then
		pcall(C_Item.RequestLoadItemDataByID, itemID)
	end
	local icon = getItemIcon(itemID)
	if not icon or icon == 0 then
		icon = fallbackIcon or "Interface\\Icons\\INV_Misc_QuestionMark"
	end
	btn.Icon:SetTexture(icon)
	local count = getItemCount(itemID)
	btn.Count:SetText(count > 0 and count or "")
	local dim = count == 0
	btn.Icon:SetDesaturated(false)
	btn.Icon:SetVertexColor(dim and 0.5 or 1, dim and 0.5 or 1, dim and 0.5 or 1)
	if not InCombatLockdown() then
		btn:SetAttribute("type", count > 0 and "item" or nil)
		btn:SetAttribute("item", count > 0 and ("item:" .. itemID) or nil)
	end
end

function chrome:UpdateHealButton()
	if not healBtn then
		return
	end
	local spellID = C.REVIVE_SPELL_ID
	healBtn.Icon:SetTexture(getSpellTexture(spellID) or "Interface\\Icons\\Spell_Holy_DivineSpirit")
	local injured = self:AnyPetInjured()
	if not InCombatLockdown() then
		if injured then
			healBtn:SetAttribute("type", "spell")
			healBtn:SetAttribute("spell", spellID)
		else
			healBtn:SetAttribute("type", nil)
		end
	end
	healBtn.Icon:SetDesaturated(not injured)
	healBtn.Icon:SetVertexColor(injured and 1 or 0.5, injured and 1 or 0.5, injured and 1 or 0.5)
	-- Cooldown numbers can be secret in restricted instances; never compare/taint on them.
	local start, duration, modRate
	if C_Spell and C_Spell.GetSpellCooldown then
		local info = C_Spell.GetSpellCooldown(spellID)
		if type(info) == "table" then
			start = publicNumber(info.startTime)
			duration = publicNumber(info.duration)
			modRate = publicNumber(info.modRate)
		else
			start = publicNumber(info)
		end
	elseif GetSpellCooldown then
		local s, d = GetSpellCooldown(spellID)
		start, duration = publicNumber(s), publicNumber(d)
	end
	if start and duration and duration > 1.5 then
		healBtn.Cooldown:SetCooldown(start, duration, modRate)
	else
		healBtn.Cooldown:Clear()
	end
end

function chrome:UpdateBandageButton()
	if not bandageBtn then
		return
	end
	local itemID = C.BANDAGE_ITEM_ID
	bandageBtn.Icon:SetTexture(getItemIcon(itemID) or "Interface\\Icons\\INV_Misc_Bandage_01")
	local count = getItemCount(itemID)
	bandageBtn.Count:SetText(count > 0 and count or "")
	local injured = self:AnyPetInjured()
	if not InCombatLockdown() then
		if injured and count > 0 then
			bandageBtn:SetAttribute("type", "item")
			bandageBtn:SetAttribute("item", "item:" .. itemID)
		else
			bandageBtn:SetAttribute("type", nil)
		end
	end
	local dim = (not injured) or count == 0
	bandageBtn.Icon:SetVertexColor(dim and 0.5 or 1, dim and 0.5 or 1, dim and 0.5 or 1)
end

function chrome:GetSafariHatIcon()
	local itemID = C.SAFARI_HAT_ITEM_ID
	if C_Item and C_Item.RequestLoadItemDataByID then
		pcall(C_Item.RequestLoadItemDataByID, itemID)
	end
	local icon = getItemIcon(itemID)
	if (not icon or icon == 0) and C_ToyBox and C_ToyBox.GetToyInfo then
		local ok, _, _, toyIcon = pcall(C_ToyBox.GetToyInfo, itemID)
		if ok and toyIcon and not isSecretValue(toyIcon) and toyIcon ~= 0 then
			icon = toyIcon
		end
	end
	-- Stable fallbacks — never leave the chrome slot blank.
	if not icon or icon == 0 then
		icon = "Interface\\Icons\\INV_Helm_Cloth_PetSafari_A_01"
	end
	return icon
end

-- safariReason says why there's no reminder (for /fc trace).
function chrome:RefreshSafariShine(teamID)
	self.safariShine = false
	if ns.settings.safariHatReminder == false then
		self.safariReason = "reminder is off"
		return
	end
	teamID = teamID or ns.settings.currentTeamID
	-- With no saved team loaded (e.g. Random Team), TeamCanLevel checks the battle slots.
	if not self:TeamCanLevel(teamID) then
		self.safariReason = "no pet can gain XP (all 25, and no queued pet for a leveling slot)"
		return
	end
	if not self:PlayerOwnsSafariHat() then
		self.safariReason = "Safari Hat not in your toy box"
		return
	end
	if self:GetSafariBuffName() then
		self.safariReason = "already wearing it"
		return
	end
	self.safariReason = nil
	self.safariShine = true
end

-- Bump when Safari overlay layout changes so /reload rebuilds mid-session frames.
local SAFARI_VISUAL_VER = 11
local SAFARI_DOWN_ARROW_TEX = "Interface\\AddOns\\FightClub\\media\\safari-down-arrow"

local function ensureSafariVisuals(btn)
	if not btn then
		return
	end
	if btn.FightClubSafariVisuals == SAFARI_VISUAL_VER then
		return
	end

	-- Tear down prior pulse/arrow if we're upgrading visuals.
	if btn.PulseAnim then
		btn.PulseAnim:Stop()
	end
	if btn.PulseGlow then
		btn.PulseGlow:Hide()
	end
	if btn.RemoveArrow and btn.RemoveArrow.Hide then
		btn.RemoveArrow:Hide()
	end
	if btn.RemoveArrowFS then
		btn.RemoveArrowFS:Hide()
	end
	if btn.RemoveArrowBg then
		btn.RemoveArrowBg:Hide()
		btn.RemoveArrowBg = nil
	end

	btn.FightClubSafariVisuals = SAFARI_VISUAL_VER

	-- Hide shared green-X cancel / static shine (Safari owns its overlays).
	if btn.Cancel then
		btn.Cancel:Hide()
	end
	if btn.Shine then
		btn.Shine:Hide()
	end

	-- Pulse: solid wash locked to the icon square (edge-to-edge, not ActionButton-Border padding).
	local glow = btn.PulseGlow or btn:CreateTexture(nil, "OVERLAY", nil, 4)
	glow:ClearAllPoints()
	glow:SetAllPoints(btn.Icon)
	glow:SetTexture("Interface\\Buttons\\WHITE8X8")
	glow:SetBlendMode("ADD")
	glow:SetVertexColor(1, 0.78, 0.18, 1)
	glow:SetAlpha(0.35)
	glow:Hide()
	btn.PulseGlow = glow

	if not btn.PulseAnim then
		local ag = glow:CreateAnimationGroup()
		ag:SetLooping("REPEAT")
		local fadeIn = ag:CreateAnimation("Alpha")
		fadeIn:SetFromAlpha(0.2)
		fadeIn:SetToAlpha(0.72)
		fadeIn:SetDuration(0.7)
		fadeIn:SetSmoothing("IN_OUT")
		fadeIn:SetOrder(1)
		local fadeOut = ag:CreateAnimation("Alpha")
		fadeOut:SetFromAlpha(0.72)
		fadeOut:SetToAlpha(0.2)
		fadeOut:SetDuration(0.7)
		fadeOut:SetSmoothing("IN_OUT")
		fadeOut:SetOrder(2)
		btn.PulseAnim = ag
	end

	-- Wearing: red down-arrow TGA, centered at fixed 30×30.
	local arrow = btn.RemoveArrowTex
	if not arrow then
		arrow = btn:CreateTexture(nil, "OVERLAY", nil, 6)
		btn.RemoveArrowTex = arrow
	end
	arrow:ClearAllPoints()
	arrow:SetSize(30, 30)
	arrow:SetPoint("CENTER", btn.Icon, "CENTER", 0, 0)
	arrow:SetTexture(SAFARI_DOWN_ARROW_TEX)
	if arrow.SetRotation then
		arrow:SetRotation(0)
	end
	arrow:SetTexCoord(0, 1, 0, 1)
	arrow:SetVertexColor(1, 1, 1, 1)
	arrow:SetAlpha(1)
	arrow:Hide()
	btn.RemoveArrow = arrow
end

local function setSafariPulse(on)
	if not safariBtn or not safariBtn.PulseGlow then
		return
	end
	if on then
		-- Keep wash locked to the icon square every show (edge-to-edge).
		safariBtn.PulseGlow:ClearAllPoints()
		safariBtn.PulseGlow:SetAllPoints(safariBtn.Icon)
		safariBtn.PulseGlow:Show()
		if safariBtn.PulseAnim and not safariBtn.PulseAnim:IsPlaying() then
			safariBtn.PulseAnim:Play()
		end
	else
		if safariBtn.PulseAnim then
			safariBtn.PulseAnim:Stop()
		end
		safariBtn.PulseGlow:Hide()
	end
end

function chrome:UpdateSafariButton()
	if not safariBtn then
		return
	end
	ensureSafariVisuals(safariBtn)

	local itemID = C.SAFARI_HAT_ITEM_ID
	safariBtn.Icon:SetTexture(self:GetSafariHatIcon())
	safariBtn.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local hasHat = self:PlayerOwnsSafariHat()
	local buffName = hasHat and self:GetSafariBuffName() or nil
	if not InCombatLockdown() then
		if buffName then
			safariBtn:SetAttribute("type", "cancelaura")
			safariBtn:SetAttribute("unit", "player")
			safariBtn:SetAttribute("spell", buffName)
		else
			safariBtn:SetAttribute("type", "item")
			safariBtn:SetAttribute("item", "item:" .. itemID)
		end
	end
	if buffName then
		-- Wearing: natural icon + centered safari-down-arrow TGA, no pulse.
		safariBtn.Icon:SetDesaturated(false)
		safariBtn.Icon:SetVertexColor(1, 1, 1)
		safariBtn.Border:SetVertexColor(0.75, 0.55, 0.2, 1)
		if safariBtn.RemoveArrow then
			safariBtn.RemoveArrow:Show()
		end
		setSafariPulse(false)
	elseif hasHat then
		-- Owned, not wearing: natural icon. It pulses only when a pet can gain XP
		-- (safariShine: setting on, team or queue has a pet below 25).
		safariBtn.Icon:SetDesaturated(false)
		safariBtn.Icon:SetVertexColor(1, 1, 1)
		safariBtn.Border:SetVertexColor(0.65, 0.65, 0.65, 0.9)
		if safariBtn.RemoveArrow then
			safariBtn.RemoveArrow:Hide()
		end
		setSafariPulse(self.safariShine and true or false)
	else
		-- No toy: dimmed.
		safariBtn.Icon:SetDesaturated(true)
		safariBtn.Icon:SetVertexColor(0.5, 0.5, 0.5)
		safariBtn.Border:SetVertexColor(0.65, 0.65, 0.65, 0.9)
		if safariBtn.RemoveArrow then
			safariBtn.RemoveArrow:Hide()
		end
		setSafariPulse(false)
	end
end

function chrome:UpdateConsumableButtons()
	if lesserTreatBtn then
		lesserTreatBtn.itemID = C.LESSER_PET_TREAT_ITEM_ID
		self:UpdateItemButton(lesserTreatBtn, C.LESSER_PET_TREAT_ITEM_ID, "Interface\\Icons\\INV_Misc_Food_11")
	end
	if petTreatBtn then
		petTreatBtn.itemID = C.PET_TREAT_ITEM_ID
		self:UpdateItemButton(petTreatBtn, C.PET_TREAT_ITEM_ID, "Interface\\Icons\\INV_Misc_Food_71")
	end
	if levelingStoneBtn then
		local itemID = self:PickBestStone(C.LEVELING_STONES, C.DEFAULT_LEVELING_STONE_ITEM_ID)
		levelingStoneBtn.itemID = itemID
		self:UpdateItemButton(levelingStoneBtn, itemID, "Interface\\Icons\\Icon_UpgradeStone_legendary")
	end
	if rarityStoneBtn then
		local itemID = self:PickBestStone(C.RARITY_STONES, C.DEFAULT_RARITY_STONE_ITEM_ID)
		rarityStoneBtn.itemID = itemID
		self:UpdateItemButton(rarityStoneBtn, itemID, "Interface\\Icons\\Icon_UpgradeStone_Rare")
	end
	if felTouchedStoneBtn then
		felTouchedStoneBtn.itemID = C.FEL_TOUCHED_STONE_ITEM_ID
		self:UpdateItemButton(
			felTouchedStoneBtn,
			C.FEL_TOUCHED_STONE_ITEM_ID,
			"Interface\\Icons\\inv_misc_enchantedpearlA"
		)
	end
end

function chrome:UpdateFindBattleButton()
	if not findBattleBtn then
		return
	end
	local queueState = C_PetBattles and C_PetBattles.GetPVPMatchmakingInfo and C_PetBattles.GetPVPMatchmakingInfo()
	findBattleBtn.Cancel:SetShown(queueState and true or false)
	findBattleBtn.Icon:SetTexture("Interface\\Icons\\PetBattle_Attack")
end

function chrome:Update()
	if not strip then
		return
	end
	-- Visibility is owned by ApplyLayout (ChromeBar:SetShown). Avoid SetShown here —
	-- bag/cooldown events can run while secret values have tainted the path.
	if ns.settings.showChromeStrip == false or ns.settings.minimized then
		return
	end
	self:RefreshSafariShine(ns.settings.currentTeamID)
	self:UpdateHealButton()
	self:UpdateBandageButton()
	self:UpdateSafariButton()
	self:UpdateConsumableButtons()
	self:UpdateFindBattleButton()
end

-- Reminder popup stands alone. The journal stays closed unless the player already opened it.
local function makeNoticeActionButton(parent, name)
	local btn = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
	btn:SetSize(32, 32)
	btn:RegisterForClicks("AnyUp", "AnyDown")

	btn.Icon = btn:CreateTexture(nil, "ARTWORK")
	btn.Icon:SetAllPoints()
	btn.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	btn.Border = btn:CreateTexture(nil, "OVERLAY")
	btn.Border:SetAllPoints()
	btn.Border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	btn.Border:SetTexCoord(0.2, 0.8, 0.2, 0.8)
	btn.Border:SetVertexColor(0.65, 0.65, 0.65, 0.9)

	btn.Count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	btn.Count:SetPoint("BOTTOMRIGHT", 1, 1)

	btn.Cooldown = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
	btn.Cooldown:SetAllPoints()

	btn:SetScript("OnLeave", GameTooltip_Hide)
	return btn
end

-- A second click right after a heal would spend another bandage or Revive before
-- the pets' health updates. After one goes off, the buttons rest for a moment.
local HEAL_LOCK = 1.5

local function isActingClick(down)
	return (down and true or false) == (GetCVarBool("ActionButtonUseKeyDown") and true or false)
end

local function healLocked(notice)
	return notice.healLockUntil and GetTime() < notice.healLockUntil
end

-- One pet in the recovery row: icon, health bar, and a skull when dead.
local function makeNoticePet(parent)
	local pet = CreateFrame("Button", nil, parent)
	pet:SetSize(40, 40)
	pet.Icon = pet:CreateTexture(nil, "ARTWORK")
	pet.Icon:SetPoint("TOPLEFT", 3, -3)
	pet.Icon:SetPoint("BOTTOMRIGHT", -3, 3)
	pet.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	pet.Border = pet:CreateTexture(nil, "OVERLAY")
	pet.Border:SetAllPoints()
	pet.Border:SetTexture("Interface\\Common\\WhiteIconFrame")
	pet.Glow = pet:CreateTexture(nil, "OVERLAY", nil, 2)
	pet.Glow:SetPoint("TOPLEFT", -10, 10)
	pet.Glow:SetPoint("BOTTOMRIGHT", 10, -10)
	pet.Glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	pet.Glow:SetBlendMode("ADD")
	pet.Glow:SetVertexColor(1, 0.1, 0.1, 1)
	pet.Glow:Hide()
	pet.Skull = pet:CreateTexture(nil, "OVERLAY", nil, 3)
	pet.Skull:SetSize(20, 20)
	pet.Skull:SetPoint("CENTER")
	pet.Skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
	pet.Skull:Hide()
	pet.Health = CreateFrame("StatusBar", nil, pet)
	pet.Health:SetSize(40, 5)
	pet.Health:SetPoint("TOP", pet, "BOTTOM", 0, -2)
	pet.Health:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	pet.Health.Back = pet.Health:CreateTexture(nil, "BACKGROUND")
	pet.Health.Back:SetPoint("TOPLEFT", -1, 1)
	pet.Health.Back:SetPoint("BOTTOMRIGHT", 1, -1)
	pet.Health.Back:SetColorTexture(0, 0, 0, 0.8)
	pet:SetScript("OnEnter", function(self)
		local info = self.petID and ns.petInfo:Get(self.petID)
		if not info or not info.valid then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(info.name or "Pet", info.qualityR or 1, info.qualityG or 1, info.qualityB or 1)
		local health, maxHealth = publicNumber(info.health) or 0, publicNumber(info.maxHealth) or 0
		if maxHealth > 0 and health <= 0 then
			GameTooltip:AddLine("Dead", 1, 0.3, 0.3)
		elseif maxHealth > 0 then
			GameTooltip:AddLine(format("%d / %d health", health, maxHealth), 1, 1, 1)
		end
		GameTooltip:Show()
	end)
	pet:SetScript("OnLeave", GameTooltip_Hide)
	pet:Hide()
	return pet
end

-- Fills the recovery row from the battle slots. Returns true when it shows.
local function updateNoticePets(notice, show)
	local any = false
	for slot = 1, 3 do
		local pet = notice.Pets[slot]
		local ok, petID = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
		local info = show and ok and type(petID) == "string" and ns.petInfo:Get(petID)
		if info and info.valid then
			any = true
			pet.petID = petID
			pet.Icon:SetTexture(info.icon)
			pet.Border:SetVertexColor(info.qualityR or 1, info.qualityG or 1, info.qualityB or 1)
			local health, maxHealth = publicNumber(info.health) or 0, publicNumber(info.maxHealth) or 0
			local fraction = maxHealth > 0 and math.max(0, math.min(1, health / maxHealth)) or 1
			local dead = maxHealth > 0 and health <= 0
			pet.Health:SetMinMaxValues(0, 1)
			pet.Health:SetValue(fraction)
			pet.Health:SetStatusBarColor(1 - fraction, 0.25 + 0.6 * fraction, 0.2)
			pet.Icon:SetDesaturated(dead)
			pet.Glow:SetShown(dead)
			pet.Skull:SetShown(dead)
			pet:Show()
		else
			pet.petID = nil
			pet:Hide()
		end
	end
	if any then
		local size, gap = 40, 14
		for slot = 1, 3 do
			local pet = notice.Pets[slot]
			pet:ClearAllPoints()
			pet:SetPoint("BOTTOM", notice, "BOTTOM", (slot - 2) * (size + gap), 92)
		end
	end
	return any
end

-- Both heal buttons rest after either one goes off (one heals the whole team).
local function lockHeals(notice)
	notice.healLockUntil = GetTime() + HEAL_LOCK
	if not InCombatLockdown() then
		notice.Heal:SetAttribute("type", nil)
		notice.Bandage:SetAttribute("type", nil)
	end
end

local function noticeStillHurt(notice)
	if not notice or not notice.teamHurt then
		return false
	end
	if notice.injuryScope == "any" then
		return chrome:AnyPetInjured()
	end
	if notice.teamID then
		return chrome:TeamHasInjuredPets(notice.teamID)
	end
	return chrome:AnyPetInjured()
end

local function noticeHatNeeded(notice)
	if not notice or not notice.safariMissing then
		return false
	end
	if not chrome:PlayerOwnsSafariHat() then
		return false
	end
	return not chrome:GetSafariBuffName()
end

local function layoutNoticeActions(notice, showHeal, showHat)
	if InCombatLockdown() then
		notice.needsLayout = true
		return
	end
	notice.needsLayout = false
	notice.Heal:SetShown(showHeal)
	notice.Bandage:SetShown(showHeal)
	notice.Safari:SetShown(showHat)
	local shown = {}
	if showHeal then
		shown[#shown + 1] = notice.Heal
		shown[#shown + 1] = notice.Bandage
	end
	if showHat then
		shown[#shown + 1] = notice.Safari
	end
	local size, gap = 32, 10
	local total = #shown * size + math.max(0, #shown - 1) * gap
	local x = -total / 2
	for i = 1, #shown do
		local btn = shown[i]
		btn:ClearAllPoints()
		btn:SetPoint("BOTTOM", notice, "BOTTOM", x + size / 2, 44)
		x = x + size + gap
	end
end

function chrome:EnsurePetsOpenNotice()
	if self.petsOpenNotice then
		return self.petsOpenNotice
	end
	-- Secure action buttons cannot be created during combat lockdown.
	if InCombatLockdown() then
		return nil
	end
	local notice = CreateFrame("Frame", "FightClubPetsOpenNotice", UIParent, "BackdropTemplate")
	notice:SetSize(280, 156)
	notice:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	notice:SetFrameStrata("FULLSCREEN_DIALOG")
	notice:SetFrameLevel(200)
	notice:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true,
		tileSize = 32,
		edgeSize = 24,
		insets = { left = 6, right = 6, top = 6, bottom = 6 },
	})
	notice:EnableMouse(true)
	notice:Hide()
	notice.Text = notice:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	notice.Text:SetPoint("TOPLEFT", 18, -20)
	notice.Text:SetPoint("TOPRIGHT", -18, -20)
	notice.Text:SetJustifyH("CENTER")
	notice.Text:SetJustifyV("TOP")

	notice.Pets = {}
	for slot = 1, 3 do
		notice.Pets[slot] = makeNoticePet(notice)
	end

	notice.Heal = makeNoticeActionButton(notice, "FightClubNoticeHeal")
	notice.Heal:Hide()
	notice.Heal:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetSpellByID(C.REVIVE_SPELL_ID)
		if self.onCooldown then
			GameTooltip:AddLine("Revive Battle Pets is on cooldown.", 1, 0.35, 0.35, true)
		end
		GameTooltip:Show()
	end)
	notice.Heal:SetScript("PreClick", function()
		if InCombatLockdown() then
			return
		end
		chrome:RefreshPetsOpenNotice()
	end)
	notice.Heal:SetScript("PostClick", function(self, _, down)
		if isActingClick(down) and self:GetAttribute("type") then
			lockHeals(notice)
		end
		C_Timer.After(0.35, function()
			chrome:RefreshPetsOpenNotice()
			chrome:Update()
		end)
		C_Timer.After(1, function()
			chrome:RefreshPetsOpenNotice()
		end)
		C_Timer.After(HEAL_LOCK + 0.1, function()
			chrome:RefreshPetsOpenNotice()
		end)
	end)

	notice.Bandage = makeNoticeActionButton(notice, "FightClubNoticeBandage")
	notice.Bandage:Hide()
	notice.Bandage:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetItemByID(C.BANDAGE_ITEM_ID)
		GameTooltip:Show()
	end)
	notice.Bandage:SetScript("PreClick", function()
		if InCombatLockdown() then
			return
		end
		chrome:RefreshPetsOpenNotice()
	end)
	notice.Bandage:SetScript("PostClick", function(self, _, down)
		if isActingClick(down) and self:GetAttribute("type") then
			lockHeals(notice)
		end
		C_Timer.After(0.35, function()
			chrome:RefreshPetsOpenNotice()
			chrome:Update()
		end)
		C_Timer.After(1, function()
			chrome:RefreshPetsOpenNotice()
		end)
		C_Timer.After(HEAL_LOCK + 0.1, function()
			chrome:RefreshPetsOpenNotice()
		end)
	end)

	notice.Safari = makeNoticeActionButton(notice, "FightClubNoticeSafari")
	notice.Safari:Hide()
	notice.Safari:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetItemByID(C.SAFARI_HAT_ITEM_ID)
		GameTooltip:AddLine("Click to equip Safari Hat.", 0.85, 0.85, 0.85, true)
		GameTooltip:Show()
	end)
	notice.Safari:SetScript("PreClick", function()
		if InCombatLockdown() then
			return
		end
		chrome:RefreshPetsOpenNotice()
	end)
	notice.Safari:SetScript("PostClick", function()
		C_Timer.After(0.35, function()
			chrome:RefreshPetsOpenNotice()
			chrome:Update()
		end)
		C_Timer.After(1, function()
			chrome:RefreshPetsOpenNotice()
		end)
	end)

	notice.Okay = CreateFrame("Button", nil, notice, "UIPanelButtonTemplate")
	notice.Okay:SetSize(80, 22)
	notice.Okay:SetPoint("BOTTOM", 0, 14)
	notice.Okay:SetText("Okay")
	notice.Okay:SetScript("OnClick", function()
		if InCombatLockdown() then
			notice.pendingDismiss = true
			return
		end
		notice:Hide()
	end)
	self.petsOpenNotice = notice
	return notice
end

function chrome:RefreshPetsOpenNotice()
	local notice = self.petsOpenNotice
	if not notice or not notice:IsShown() then
		return
	end
	local teamHurt = noticeStillHurt(notice)
	local safariMissing = noticeHatNeeded(notice)
	notice.teamHurt = teamHurt or notice.teamHurt
	if not teamHurt and not safariMissing then
		if InCombatLockdown() then
			notice.pendingDismiss = true
			return
		end
		notice.pendingDismiss = false
		notice:Hide()
		return
	end
	notice.teamHurt = teamHurt
	notice.safariMissing = safariMissing or notice.safariMissing
	if not safariMissing then
		notice.safariMissing = false
	end

	local lines = {}
	if safariMissing then
		lines[#lines + 1] = "Safari Hat not equipped"
	end
	if teamHurt then
		lines[#lines + 1] = "Team not at full health"
	end
	notice.Text:SetText(table.concat(lines, "\n"))
	-- Recovery row: the three battle pets, dead ones marked.
	if updateNoticePets(notice, teamHurt) then
		notice:SetHeight(#lines > 1 and 212 or 198)
	else
		notice:SetHeight(#lines > 1 and 164 or 148)
	end

	local injured = teamHurt
	local locked = healLocked(notice)
	if notice.Heal then
		local spellID = C.REVIVE_SPELL_ID
		notice.Heal.Icon:SetTexture(getSpellTexture(spellID) or "Interface\\Icons\\Spell_Holy_DivineSpirit")
		local start, duration, modRate
		if C_Spell and C_Spell.GetSpellCooldown then
			local info = C_Spell.GetSpellCooldown(spellID)
			if type(info) == "table" then
				start = publicNumber(info.startTime)
				duration = publicNumber(info.duration)
				modRate = publicNumber(info.modRate)
			else
				start = publicNumber(info)
			end
		elseif GetSpellCooldown then
			local s, d = GetSpellCooldown(spellID)
			start, duration = publicNumber(s), publicNumber(d)
		end
		local onCooldown = start and duration and duration > 1.5
		notice.Heal.onCooldown = onCooldown and true or false
		if onCooldown then
			notice.Heal.Cooldown:SetCooldown(start, duration, modRate)
		else
			notice.Heal.Cooldown:Clear()
		end
		if not InCombatLockdown() then
			if injured and not locked then
				notice.Heal:SetAttribute("type", "spell")
				notice.Heal:SetAttribute("spell", spellID)
			else
				notice.Heal:SetAttribute("type", nil)
			end
		end
		local healDim = (not injured) or onCooldown or locked
		notice.Heal.Icon:SetDesaturated(onCooldown and true or false)
		notice.Heal.Icon:SetVertexColor(healDim and 0.5 or 1, healDim and 0.5 or 1, healDim and 0.5 or 1)

		local itemID = C.BANDAGE_ITEM_ID
		notice.Bandage.Icon:SetTexture(getItemIcon(itemID) or "Interface\\Icons\\INV_Misc_Bandage_01")
		local count = getItemCount(itemID)
		notice.Bandage.Count:SetText(count > 0 and count or "")
		if not InCombatLockdown() then
			if injured and count > 0 and not locked then
				notice.Bandage:SetAttribute("type", "item")
				notice.Bandage:SetAttribute("item", "item:" .. itemID)
			else
				notice.Bandage:SetAttribute("type", nil)
			end
		end
		local dimBandage = (not injured) or count == 0 or locked
		notice.Bandage.Icon:SetVertexColor(dimBandage and 0.5 or 1, dimBandage and 0.5 or 1, dimBandage and 0.5 or 1)

		notice.Safari.Icon:SetTexture(self:GetSafariHatIcon())
		if not InCombatLockdown() then
			if safariMissing then
				notice.Safari:SetAttribute("type", "item")
				notice.Safari:SetAttribute("item", "item:" .. C.SAFARI_HAT_ITEM_ID)
			else
				notice.Safari:SetAttribute("type", nil)
			end
		end
		layoutNoticeActions(notice, injured, safariMissing)
	end
end

function chrome:ShowPetsOpenNotice(safariMissing, teamHurt, teamID, injuryScope)
	-- Each half of the popup follows its own reminder setting.
	if ns.settings.injuryReminder == false then
		teamHurt = false
	end
	safariMissing = safariMissing and ns.settings.safariHatReminder ~= false
		and self:PlayerOwnsSafariHat() and not self:GetSafariBuffName()
	if not safariMissing and not teamHurt then
		return
	end
	local notice = self:EnsurePetsOpenNotice()
	if not notice then
		self.pendingPetsNotice = {
			safariMissing = safariMissing,
			teamHurt = teamHurt,
			teamID = teamID,
			injuryScope = injuryScope,
		}
		return
	end
	notice.safariMissing = safariMissing and true or false
	notice.teamHurt = teamHurt and true or false
	notice.teamID = teamID
	notice.injuryScope = injuryScope or "team"
	notice.pendingDismiss = false
	notice:ClearAllPoints()
	local journal = ns.ui and ns.ui.frame
	if journal and journal:IsShown() then
		notice:SetPoint("CENTER", journal, "CENTER", 0, 24)
	else
		notice:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	end
	notice:Show()
	notice:Raise()
	self:RefreshPetsOpenNotice()
end

function chrome:FlushPendingPetsNotice()
	local notice = self.petsOpenNotice
	if notice and notice.pendingDismiss and not InCombatLockdown() then
		notice.pendingDismiss = false
		self:RefreshPetsOpenNotice()
	elseif notice and notice.needsLayout and notice:IsShown() then
		self:RefreshPetsOpenNotice()
	end
	local pending = self.pendingPetsNotice
	if pending and not InCombatLockdown() then
		self.pendingPetsNotice = nil
		self:ShowPetsOpenNotice(pending.safariMissing, pending.teamHurt, pending.teamID, pending.injuryScope)
	end
end

-- Injured and Safari reminders need the team and the Heal / Safari strip.
-- ui:Show() restores the last tab, which can be Options and hide the team.
local function showJournalOnPets()
	if not ns.ui or not ns.ui.frame then
		return
	end
	ns.ui:Show()
	if InCombatLockdown and InCombatLockdown() then
		return
	end
	if ns.settings.minimized and ns.ui.SetMinimized then
		ns.ui:SetMinimized(false)
	end
	if ns.ui.SetPanel and ns.constants then
		ns.ui:SetPanel(ns.constants.PANEL_PETS)
	end
end

function chrome:HandleSafariReminder(teamID)
	local fromTarget = self.loadedFromTarget
	self.loadedFromTarget = false
	self:RefreshSafariShine(teamID)
	if teamID then
		ns.trace:Add("Safari Hat after loading %s: %s", ns.trace:Team(teamID),
			self.safariShine and (fromTarget and "reminder shown" or "toolbar pulse (popup only after a target load)")
				or ("no reminder, " .. (self.safariReason or "?")))
	end
	-- After a target load that needs the hat, bring Fight Club forward on Pets.
	if fromTarget and self.safariShine then
		local hurt = teamID and self:TeamHasInjuredPets(teamID)
		self:ShowPetsOpenNotice(true, hurt and true or false, teamID, "team")
	end
	self:Update()
end

-- After a battle, watch for injuries for a few seconds. Health lost by quitting
-- or forfeiting reaches the journal a moment after the battle window closes, so
-- one early check can miss it.
local AFTER_BATTLE_CHECKS = { 0.5, 1.5, 3, 5 }
local AFTER_BATTLE_WINDOW = 6

-- Read the battle pets' health fresh instead of from the pet info cache.
local function refreshLoadoutHealth()
	for slot = 1, 3 do
		local ok, petID = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
		if ok and type(petID) == "string" then
			ns.petInfo:Invalidate(petID)
		end
	end
end

function chrome:CheckAfterBattle()
	if not self.afterBattleUntil or GetTime() > self.afterBattleUntil then
		return
	end
	if ns.settings.injuryReminder == false or C_PetBattles.IsInBattle() then
		return
	end
	refreshLoadoutHealth()
	if self:AnyPetInjured() then
		-- One reminder per battle; the window keeps itself up to date after that.
		self.afterBattleUntil = nil
		self:ShowPetsOpenNotice(false, true, ns.settings.currentTeamID, "any")
	end
	self:Update()
end

function chrome:OnBattleClose()
	self.afterBattleUntil = GetTime() + AFTER_BATTLE_WINDOW
	for _, delay in ipairs(AFTER_BATTLE_CHECKS) do
		C_Timer.After(delay, function()
			chrome:CheckAfterBattle()
		end)
	end
	self:Update()
end

function chrome:Setup(parent)
	if strip or not parent then
		return
	end

	-- Icon bar: consumables + Find Battle + Battle Dates on the left; journal toggle on the right.
	strip = parent
	strip:EnableMouse(true)
	local gap = C.CHROME_ICON_GAP or 4

	healBtn = createSecureButton(strip, "FightClubChromeHeal")
	healBtn:SetPoint("LEFT", 8, 0)
	healBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetSpellByID(C.REVIVE_SPELL_ID)
		if not chrome:AnyPetInjured() then
			GameTooltip:AddLine("All pets are at full health.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:Show()
	end)
	healBtn:SetScript("PreClick", function()
		if InCombatLockdown() then
			return
		end
		chrome:UpdateHealButton()
	end)

	bandageBtn = createSecureButton(strip, "FightClubChromeBandage")
	bandageBtn:SetPoint("LEFT", healBtn, "RIGHT", gap, 0)
	bandageBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetItemByID(C.BANDAGE_ITEM_ID)
		if not chrome:AnyPetInjured() then
			GameTooltip:AddLine("All pets are at full health.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:Show()
	end)
	bandageBtn:SetScript("PreClick", function()
		if InCombatLockdown() then
			return
		end
		chrome:UpdateBandageButton()
	end)

	safariBtn = createSecureButton(strip, "FightClubChromeSafari")
	safariBtn:SetPoint("LEFT", bandageBtn, "RIGHT", gap, 0)
	safariBtn.Icon:SetTexture(self:GetSafariHatIcon())
	safariBtn.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	safariBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetItemByID(C.SAFARI_HAT_ITEM_ID)
		if not chrome:PlayerOwnsSafariHat() then
			GameTooltip:AddLine("Safari Hat is not in the toy box.", 0.7, 0.7, 0.7, true)
		elseif chrome:GetSafariBuffName() then
			GameTooltip:AddLine("Wearing - click to remove.", 1, 0.35, 0.3, true)
		elseif chrome.safariShine then
			GameTooltip:AddLine("Reminder: equip Safari Hat for leveling XP.", 1, 0.82, 0, true)
		else
			GameTooltip:AddLine("Click to equip Safari Hat.", 0.85, 0.85, 0.85, true)
		end
		GameTooltip:Show()
	end)

	local function bindItemBtn(btn)
		btn:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			if self.itemID then
				GameTooltip:SetItemByID(self.itemID)
			end
			GameTooltip:Show()
		end)
		btn:SetScript("PreClick", function()
			if InCombatLockdown() then
				return
			end
			chrome:UpdateConsumableButtons()
		end)
	end

	lesserTreatBtn = createSecureButton(strip, "FightClubChromeLesserTreat")
	lesserTreatBtn:SetPoint("LEFT", safariBtn, "RIGHT", gap, 0)
	bindItemBtn(lesserTreatBtn)

	petTreatBtn = createSecureButton(strip, "FightClubChromePetTreat")
	petTreatBtn:SetPoint("LEFT", lesserTreatBtn, "RIGHT", gap, 0)
	bindItemBtn(petTreatBtn)

	levelingStoneBtn = createSecureButton(strip, "FightClubChromeLevelingStone")
	levelingStoneBtn:SetPoint("LEFT", petTreatBtn, "RIGHT", gap, 0)
	bindItemBtn(levelingStoneBtn)

	rarityStoneBtn = createSecureButton(strip, "FightClubChromeRarityStone")
	rarityStoneBtn:SetPoint("LEFT", levelingStoneBtn, "RIGHT", gap, 0)
	bindItemBtn(rarityStoneBtn)

	felTouchedStoneBtn = createSecureButton(strip, "FightClubChromeFelTouchedStone")
	felTouchedStoneBtn:SetPoint("LEFT", rarityStoneBtn, "RIGHT", gap, 0)
	bindItemBtn(felTouchedStoneBtn)

	findBattleBtn = createClickButton(strip, "FightClubChromeFindBattle")
	findBattleBtn:SetPoint("LEFT", felTouchedStoneBtn, "RIGHT", gap, 0)
	findBattleBtn.Icon:SetTexture("Interface\\Icons\\PetBattle_Attack")
	findBattleBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Find Battle", 1, 1, 1)
		local queueState = C_PetBattles and C_PetBattles.GetPVPMatchmakingInfo and C_PetBattles.GetPVPMatchmakingInfo()
		if queueState == "proposal" then
			GameTooltip:AddLine("Click to decline the match.", 1, 0.82, 0, true)
		elseif queueState then
			GameTooltip:AddLine("Click to leave the queue.", 1, 0.82, 0, true)
		else
			GameTooltip:AddLine("Queue for a PvP pet battle.", nil, nil, nil, true)
		end
		GameTooltip:Show()
	end)
	findBattleBtn:SetScript("OnClick", function()
		if not C_PetBattles then
			return
		end
		local queueState = C_PetBattles.GetPVPMatchmakingInfo and C_PetBattles.GetPVPMatchmakingInfo()
		if queueState == "proposal" then
			C_PetBattles.DeclineQueuedPVPMatch()
		elseif queueState then
			C_PetBattles.StopPVPMatchmaking()
		else
			C_PetBattles.StartPVPMatchmaking()
		end
		chrome:UpdateFindBattleButton()
	end)

	battleDatesBtn = createClickButton(strip, "FightClubChromeBattleDates")
	battleDatesBtn:SetPoint("LEFT", findBattleBtn, "RIGHT", gap, 0)
	-- Drawn calendar face (header + day number). Blizzard calendar sheet/atlas
	-- crops kept resolving to blank or unrelated art on modern clients.
	do
		local btn = battleDatesBtn
		btn.Icon:Hide()

		btn.CalBack = btn:CreateTexture(nil, "ARTWORK")
		btn.CalBack:SetPoint("TOPLEFT", 2, -2)
		btn.CalBack:SetPoint("BOTTOMRIGHT", -2, 2)
		btn.CalBack:SetColorTexture(0.92, 0.88, 0.78, 1)

		btn.CalHeader = btn:CreateTexture(nil, "ARTWORK", nil, 1)
		btn.CalHeader:SetPoint("TOPLEFT", btn.CalBack, "TOPLEFT", 0, 0)
		btn.CalHeader:SetPoint("TOPRIGHT", btn.CalBack, "TOPRIGHT", 0, 0)
		btn.CalHeader:SetHeight(7)
		btn.CalHeader:SetColorTexture(0.75, 0.18, 0.14, 1)

		btn.CalDay = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		btn.CalDay:SetPoint("CENTER", btn.CalBack, "CENTER", 0, -2)
		btn.CalDay:SetTextColor(0.15, 0.12, 0.1, 1)
		local function refreshCalDay()
			local day = tonumber(date("%d")) or 1
			if C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime then
				local t = C_DateAndTime.GetCurrentCalendarTime()
				if t and t.monthDay then
					day = t.monthDay
				end
			end
			btn.CalDay:SetText(tostring(day))
		end
		refreshCalDay()
		btn:HookScript("OnShow", refreshCalDay)
	end
	battleDatesBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Battle Dates", 1, 1, 1)
		GameTooltip:AddLine("Squirt, Super Squirt, and Pet Battle Bonus days.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	battleDatesBtn:SetScript("OnClick", function()
		if ns.battleDates then
			ns.battleDates:TogglePopup()
		end
	end)

	-- Import / Export teams (same dialogs as Teams → Import… / Export).
	importTeamsBtn = createClickButton(strip, "FightClubChromeImportTeams")
	importTeamsBtn:SetPoint("LEFT", battleDatesBtn, "RIGHT", gap, 0)
	importTeamsBtn.Icon:SetTexture("Interface\\AddOns\\FightClub\\media\\chrome-import-teams")
	importTeamsBtn.Icon:SetTexCoord(0, 1, 0, 1)
	importTeamsBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Import Teams", 1, 1, 1)
		GameTooltip:AddLine("Import from Xu-Fu's Pet Guides, Fight Club, or Rematch", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	importTeamsBtn:SetScript("OnClick", function()
		if ns.rematchMigrate and ns.rematchMigrate.ShowImportDialog then
			ns.rematchMigrate:ShowImportDialog()
		end
	end)

	exportTeamsBtn = createClickButton(strip, "FightClubChromeExportTeams")
	exportTeamsBtn:SetPoint("LEFT", importTeamsBtn, "RIGHT", gap, 0)
	exportTeamsBtn.Icon:SetTexture("Interface\\AddOns\\FightClub\\media\\chrome-export-teams")
	exportTeamsBtn.Icon:SetTexCoord(0, 1, 0, 1)
	exportTeamsBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Export Teams", 1, 1, 1)
		GameTooltip:AddLine("Export for sharing with others", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	exportTeamsBtn:SetScript("OnClick", function()
		if not ns.rematchMigrate or not ns.rematchMigrate.ShowExportDialog then
			return
		end
		local text = ns.teamStrings and ns.teamStrings.ExportAll and ns.teamStrings:ExportAll() or ""
		ns.rematchMigrate:ShowExportDialog(text, "Teams export ready — Ctrl+C to copy.")
	end)

	-- Totals ("Unique N") used to sit beside the chrome icon strip; removed —
	-- Pets count bar already shows Owned / unique.

	self:Update()
end

function chrome:ApplyLayout()
	local frame = ns.ui and ns.ui.frame
	if not frame or not frame.ChromeBar or not frame.Content or not frame.TabBar then
		return
	end
	local show = ns.settings.showChromeStrip ~= false and not ns.settings.minimized
	frame.ChromeBar:SetShown(show)
	frame.Content:ClearAllPoints()
	-- Match left/right margins: Content tracks ChromeBar's full width (under the
	-- portrait, same as Rematch). PortraitContainer stays above; inset wells sit
	-- inside PanelHost so we don't paint over the frame bezel.
	local edge = 8
	if show then
		frame.ChromeBar:SetHeight(C.CHROME_HEIGHT or 32)
		frame.Content:SetPoint("TOPLEFT", frame.ChromeBar, "BOTTOMLEFT", 0, -4)
	else
		frame.Content:SetPoint("TOPLEFT", frame.TabBar, "BOTTOMLEFT", -44, -4)
	end
	-- Embedded journal needs room for Summon + Fight Club checkbox footer.
	local bottomPad = (ns.ui and ns.ui.IsEmbedded and ns.ui:IsEmbedded()) and 28 or edge
	frame.Content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -edge, bottomPad)
	if frame.Content.SetClipsChildren then
		frame.Content:SetClipsChildren(true)
	end
	if frame.PanelHost and frame.PanelHost.SetClipsChildren then
		frame.PanelHost:SetClipsChildren(true)
	end
	self:Update()
	if ns.journal and ns.journal.UpdateCheckboxes then
		ns.journal:UpdateCheckboxes()
	end
end

ns.events:Register(chrome, "FIGHTCLUB_READY", function(self)
	if ns.ui and ns.ui.frame and ns.ui.frame.ChromeBar then
		self:Setup(ns.ui.frame.ChromeBar)
		self:ApplyLayout()
	end
	self:EnsurePetsOpenNotice()
end)

ns.events:Register(chrome, "FIGHTCLUB_TEAM_LOADED", function(self, teamID)
	self:HandleSafariReminder(teamID)
	self:Update()
end)

ns.events:Register(chrome, "BAG_UPDATE_DELAYED", function(self)
	self:Update()
	self:RefreshPetsOpenNotice()
end)

ns.events:Register(chrome, "SPELL_UPDATE_COOLDOWN", function(self)
	self:UpdateHealButton()
	self:RefreshPetsOpenNotice()
end)

ns.events:Register(chrome, "UNIT_AURA", function(self, unit)
	if unit == "player" then
		self:RefreshSafariShine(ns.settings.currentTeamID)
		self:UpdateSafariButton()
		self:RefreshPetsOpenNotice()
	end
end)

ns.events:Register(chrome, "GET_ITEM_INFO_RECEIVED", function(self, itemID)
	if itemID == C.SAFARI_HAT_ITEM_ID then
		self:RefreshSafariShine(ns.settings.currentTeamID)
		self:UpdateSafariButton()
	end
end)

ns.events:Register(chrome, "TOYS_UPDATED", function(self)
	self:RefreshSafariShine(ns.settings.currentTeamID)
	self:UpdateSafariButton()
	self:RefreshPetsOpenNotice()
end)

-- A leveling slot only needs the hat while the queue has a pet for it.
ns.events:Register(chrome, "FIGHTCLUB_QUEUE_CHANGED", function(self)
	self:RefreshSafariShine(ns.settings.currentTeamID)
	self:UpdateSafariButton()
end)

ns.events:Register(chrome, "NEW_TOY_ADDED", function(self)
	self:RefreshSafariShine(ns.settings.currentTeamID)
	self:UpdateSafariButton()
end)

ns.events:Register(chrome, "COMPANION_UPDATE", function(self)
	self:UpdateConsumableButtons()
end)

ns.events:Register(chrome, "PET_BATTLE_QUEUE_STATUS", function(self)
	self:UpdateFindBattleButton()
end)

ns.events:Register(chrome, "PET_BATTLE_CLOSE", function(self)
	-- PET_BATTLE_CLOSE can fire twice per battle; the checks only restart the window.
	self:OnBattleClose()
end)

-- The journal reporting new health during the window triggers a check right away.
ns.events:Register(chrome, "PET_JOURNAL_LIST_UPDATE", function(self)
	if self.afterBattleUntil then
		C_Timer.After(0.1, function()
			chrome:CheckAfterBattle()
		end)
	end
end)

ns.events:Register(chrome, "FIGHTCLUB_ROSTER_UPDATED", function(self)
	self:Update()
	self:RefreshPetsOpenNotice()
end)

ns.events:Register(chrome, "PLAYER_REGEN_ENABLED", function(self)
	self:FlushPendingPetsNotice()
end)
