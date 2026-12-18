local _, ns = ...

-- Breed tooltip in pet battles: hovering any pet frame adds a small tooltip under
-- Blizzard's with the pet's breed, the breeds of that species you own, and each
-- possible breed's stats at level 25 Rare.

local module = {}
ns.battleBreeds = module

local ENEMY = Enum.BattlePetOwner.Enemy
local FLYING = 3
local UNIT_FRAMES = { "ActiveAlly", "ActiveEnemy", "Ally2", "Ally3", "Enemy2", "Enemy3" }

local GOLD = "|cffffd100"
local WHITE = "|cffffffff"
local BLUE = "|cff4fb4ff"

local tooltip
local hooked = false

local function readNumber(fn, owner, index)
	local ok, value = pcall(fn, owner, index)
	if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
		return value
	end
	return nil
end

-- Breed ID for the pet in a battle slot, or nil when it can't be worked out.
local function battleBreedID(owner, index, speciesID)
	local level = readNumber(C_PetBattles.GetLevel, owner, index)
	local quality = readNumber(C_PetBattles.GetBreedQuality, owner, index)
	local health = readNumber(C_PetBattles.GetHealth, owner, index)
	local maxHealth = readNumber(C_PetBattles.GetMaxHealth, owner, index)
	local power = readNumber(C_PetBattles.GetPower, owner, index)
	local speed = readNumber(C_PetBattles.GetSpeed, owner, index)
	local petType = readNumber(C_PetBattles.GetPetType, owner, index)
	if not level or not maxHealth or maxHealth <= 0 or not power or not speed then
		return nil
	end
	-- Flying pets show 150% speed while above half health.
	local flying = petType == FLYING and health and health / maxHealth > 0.5
	local wild = owner == ENEMY and C_PetBattles.IsWildBattle and C_PetBattles.IsWildBattle()
	return ns.breed:Calculate(speciesID, quality, level, maxHealth, power, speed, wild, flying)
end

local function ownedBreedText(speciesID)
	local ids = ns.roster:GetSpeciesPetIDs(speciesID)
	if not ids or #ids == 0 then
		return "None"
	end
	local names = {}
	for i = 1, #ids do
		local info = ns.petInfo:Get(ids[i])
		local name = info and info.breedName
		if name then
			names[#names + 1] = name
		end
	end
	return #names > 0 and table.concat(names, ", ") or "Unknown"
end

local function ensureTooltip()
	if not tooltip then
		tooltip = CreateFrame("GameTooltip", "FightClubBattleBreedTooltip", UIParent, "GameTooltipTemplate")
		tooltip:SetFrameStrata("TOOLTIP")
	end
	return tooltip
end

function module:Show(unitFrame)
	if not ns.settings.showBattleBreeds or not C_PetBattles.IsInBattle() then
		return
	end
	local owner, index = unitFrame.petOwner, unitFrame.petIndex
	if not owner or not index then
		return
	end
	local speciesID = readNumber(C_PetBattles.GetPetSpeciesID, owner, index)
	if not speciesID or speciesID == 0 then
		return
	end

	local tip = ensureTooltip()
	tip:SetOwner(unitFrame, "ANCHOR_NONE")
	tip:ClearAllPoints()
	if PetBattlePrimaryUnitTooltip and PetBattlePrimaryUnitTooltip:IsShown() then
		tip:SetPoint("TOPLEFT", PetBattlePrimaryUnitTooltip, "BOTTOMLEFT", 0, -2)
	else
		tip:SetPoint("TOPLEFT", unitFrame, "BOTTOMLEFT", 0, -6)
	end
	tip:ClearLines()

	local breedName = ns.breed:GetName(battleBreedID(owner, index, speciesID)) or "Unknown"
	tip:AddLine(GOLD .. "Breed:|r " .. WHITE .. breedName .. "|r")
	tip:AddLine(GOLD .. "You own:|r " .. WHITE .. ownedBreedText(speciesID) .. "|r", 1, 1, 1, true)
	local possible = ns.breed:GetPossible(speciesID)
	if possible and #possible > 0 then
		for _, breedID in ipairs(possible) do
			local health, power, speed = ns.breed:GetStats(speciesID, breedID)
			local name = ns.breed:GetName(breedID)
			if health and name then
				tip:AddLine(format("%s%s at 25:|r %s%d / %d / %d|r", BLUE, name, WHITE, health, power, speed))
			end
		end
	end
	tip:Show()
end

function module:Hide()
	if tooltip then
		tooltip:Hide()
	end
end

local function hookFrame(frame)
	if not frame or frame.fightClubBreedHooked then
		return
	end
	frame.fightClubBreedHooked = true
	frame:HookScript("OnEnter", function(self)
		-- Wait a frame so Blizzard's own tooltip is placed first.
		C_Timer.After(0, function()
			if self:IsMouseMotionFocus() then
				module:Show(self)
			end
		end)
	end)
	frame:HookScript("OnLeave", function()
		module:Hide()
	end)
end

function module:Setup()
	if hooked or not PetBattleFrame then
		return
	end
	hooked = true
	for _, key in ipairs(UNIT_FRAMES) do
		hookFrame(PetBattleFrame[key])
	end
end

ns.events:Register(module, "PLAYER_LOGIN", function(self)
	if C_AddOns.IsAddOnLoaded("Blizzard_PetBattleUI") then
		self:Setup()
	end
end)

ns.events:Register(module, "ADDON_LOADED", function(self, addon)
	if addon == "Blizzard_PetBattleUI" then
		self:Setup()
	end
end)

ns.events:Register(module, "PET_BATTLE_OPENING_START", function(self)
	self:Setup()
end)

ns.events:Register(module, "PET_BATTLE_CLOSE", function(self)
	self:Hide()
end)
