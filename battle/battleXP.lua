local _, ns = ...

-- Thin XP bars under your pets on the pet battle frame, for pets below level 25.
ns.battleXP = {}
local module = ns.battleXP

local MAX_LEVEL = 25
local XP_R, XP_G, XP_B = 0.25, 0.55, 0.95

local function readable(value)
	return value ~= nil and not (issecretvalue and issecretvalue(value))
end

local function allyFrames()
	local battle = PetBattleFrame
	if not battle then
		return {}
	end
	return { battle.ActiveAlly, battle.Ally2, battle.Ally3 }
end

local function ensureBar(unitFrame)
	if unitFrame.FightClubXP then
		return unitFrame.FightClubXP
	end
	local small = unitFrame ~= PetBattleFrame.ActiveAlly
	local bar = CreateFrame("StatusBar", nil, unitFrame)
	bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	bar:SetStatusBarColor(XP_R, XP_G, XP_B)
	bar:SetHeight(small and 3 or 4)
	local anchor = unitFrame.HealthBarBG or unitFrame.ActualHealthBar
	if anchor and not small then
		bar:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
		bar:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
	else
		bar:SetPoint("TOPLEFT", unitFrame, "BOTTOMLEFT", 2, -1)
		bar:SetPoint("TOPRIGHT", unitFrame, "BOTTOMRIGHT", -2, -1)
	end
	bar.Back = bar:CreateTexture(nil, "BACKGROUND")
	bar.Back:SetPoint("TOPLEFT", -1, 1)
	bar.Back:SetPoint("BOTTOMRIGHT", 1, -1)
	bar.Back:SetColorTexture(0, 0, 0, 0.75)
	bar:Hide()
	unitFrame.FightClubXP = bar
	return bar
end

local function updateFrame(unitFrame)
	if not unitFrame then
		return
	end
	local bar = unitFrame.FightClubXP
	local owner, index = unitFrame.petOwner, unitFrame.petIndex
	local show = ns.settings.showBattleXP ~= false
		and C_PetBattles.IsInBattle()
		and unitFrame:IsShown()
		and owner == Enum.BattlePetOwner.Ally
		and readable(index)
	local xp, maxXp, level
	if show then
		local ok
		ok, level = pcall(C_PetBattles.GetLevel, owner, index)
		if not ok or not readable(level) or level >= MAX_LEVEL then
			show = false
		else
			ok, xp, maxXp = pcall(C_PetBattles.GetXP, owner, index)
			show = ok and readable(xp) and readable(maxXp) and maxXp > 0
		end
	end
	if not show then
		if bar then
			bar:Hide()
		end
		return
	end
	bar = ensureBar(unitFrame)
	bar:SetMinMaxValues(0, maxXp)
	bar:SetValue(math.min(xp, maxXp))
	bar:Show()
end

function module:Update()
	for _, unitFrame in ipairs(allyFrames()) do
		updateFrame(unitFrame)
	end
end

local function scheduleUpdate()
	C_Timer.After(0, function()
		module:Update()
	end)
end

-- The pet battle UI loads on demand; hook its unit frame refresh once it exists.
local hooked = false
local function hookUnitFrames()
	if hooked or not PetBattleUnitFrame_UpdateDisplay then
		return
	end
	hooked = true
	hooksecurefunc("PetBattleUnitFrame_UpdateDisplay", function(unitFrame)
		if unitFrame and (unitFrame == PetBattleFrame.ActiveAlly or unitFrame == PetBattleFrame.Ally2
			or unitFrame == PetBattleFrame.Ally3) then
			updateFrame(unitFrame)
		end
	end)
end

ns.events:Register(module, "PLAYER_LOGIN", function(self)
	if C_AddOns.IsAddOnLoaded("Blizzard_PetBattleUI") then
		hookUnitFrames()
	else
		ns.events:Register(self, "ADDON_LOADED", function(_, addon)
			if addon == "Blizzard_PetBattleUI" then
				hookUnitFrames()
				ns.events:Unregister(self, "ADDON_LOADED")
			end
		end)
	end
end)

for _, event in ipairs({
	"PET_BATTLE_OPENING_DONE",
	"PET_BATTLE_PET_CHANGED",
	"PET_BATTLE_XP_CHANGED",
	"PET_BATTLE_LEVEL_CHANGED",
	"PET_BATTLE_FINAL_ROUND",
	"PET_BATTLE_CLOSE",
}) do
	ns.events:Register(module, event, scheduleUpdate)
end
