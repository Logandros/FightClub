local _, ns = ...

ns.petInfo = {}

local cache = {}
local abilityNameCache = {}
local abilityTypeCache = {}
local abilityIDs = {}
local abilityLevels = {}

local ITEM_QUALITY_COLORS = _G.ITEM_QUALITY_COLORS
local PET_TYPE_SUFFIX = _G.PET_TYPE_SUFFIX

local function canRead(value)
	if issecretvalue and issecretvalue(value) then
		return false
	end
	return value ~= nil
end

local function asString(value)
	if type(value) == "string" and canRead(value) and value ~= "" then
		return value
	end
	return nil
end

local function qualityColor(quality)
	-- GetPetStats rarity is 1-4; ITEM_QUALITY_COLORS is 0-based.
	local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[(quality or 1) - 1]
	if color then
		return color.r, color.g, color.b
	end
	return 1, 1, 1
end

local function getAbilityName(abilityID)
	if not abilityID then
		return nil
	end
	local cached = abilityNameCache[abilityID]
	if cached ~= nil then
		return cached ~= false and cached or nil
	end
	-- Returns: id, name, icon, maxCooldown, description, numTurns, petType, noHints
	local ok, _, name, _, _, _, _, abilityType = pcall(C_PetBattles.GetAbilityInfoByID, abilityID)
	if ok and type(name) == "string" and canRead(name) then
		abilityNameCache[abilityID] = name
		abilityTypeCache[abilityID] = abilityType
		return name
	end
	abilityNameCache[abilityID] = false
	return nil
end

function ns.petInfo:GetAbilityIcon(abilityID)
	if type(abilityID) == "table" then
		abilityID = abilityID.abilityID or abilityID[1]
	end
	if type(abilityID) ~= "number" then
		return nil
	end
	local ok, _, _, icon = pcall(C_PetBattles.GetAbilityInfoByID, abilityID)
	if ok and icon then
		return icon
	end
	return nil
end

function ns.petInfo:GetAbilityType(abilityID)
	if type(abilityID) == "table" then
		abilityID = abilityID.abilityID or abilityID[1]
	end
	if type(abilityID) ~= "number" then
		return nil
	end
	if abilityTypeCache[abilityID] ~= nil then
		return abilityTypeCache[abilityID] or nil
	end
	getAbilityName(abilityID)
	return abilityTypeCache[abilityID]
end

local function fillAbilities(info, speciesID)
	info.abilityIDs = info.abilityIDs or {}
	info.abilityNames = info.abilityNames or {}
	info.abilityLevels = info.abilityLevels or {}
	info.strongVs = info.strongVs or {}
	wipe(info.abilityIDs)
	wipe(info.abilityNames)
	wipe(info.abilityLevels)
	wipe(info.strongVs)
	wipe(abilityIDs)
	wipe(abilityLevels)

	if not speciesID then
		return
	end

	local ok = pcall(C_PetJournal.GetPetAbilityList, speciesID, abilityIDs, abilityLevels)
	if not ok then
		return
	end

	for i = 1, #abilityIDs do
		local abilityID = abilityIDs[i]
		info.abilityIDs[i] = abilityID
		info.abilityLevels[i] = abilityLevels[i]
		local name = getAbilityName(abilityID)
		info.abilityNames[i] = name
		local abilityType = abilityTypeCache[abilityID]
		if abilityType then
			local strong = ns.typeChart:GetAbilityStrongVs(abilityType)
			if strong then
				info.strongVs[abilityID] = strong
			end
		end
	end
end

local function fillBreed(info)
	info.breedID = nil
	info.breedName = nil

	-- Own breed engine (collection/breed.lua); no longer needs Rematch/BPBID loaded.
	if not info.isOwned or not ns.breed then
		return
	end

	-- Journal stats never include the in-battle Flying speed bonus, so flying=false.
	local breedID = ns.breed:Calculate(
		info.speciesID,
		info.quality,
		info.level,
		info.maxHealth,
		info.power,
		info.speed,
		false,
		false
	)
	if breedID then
		info.breedID = breedID
		info.breedName = ns.breed:GetName(breedID)
	end
end

local function buildOwned(info, petID)
	-- Prefer the table API when present; fall back to the positional returns.
	-- Positional order is: speciesID, customName, level, xp, maxXp, displayID,
	-- isFavorite, name, icon, petType, creatureID, sourceText, description, ...
	if C_PetJournal.GetPetInfoTableByPetID then
		local ok, data = pcall(C_PetJournal.GetPetInfoTableByPetID, petID)
		if ok and type(data) == "table" and canRead(data.speciesID) then
			info.valid = true
			info.petID = petID
			info.speciesID = data.speciesID
			info.customName = asString(data.customName)
			info.speciesName = asString(data.name)
			info.name = info.customName or info.speciesName or ("Pet " .. tostring(data.speciesID))
			info.level = canRead(data.petLevel) and data.petLevel or 0
			info.xp = canRead(data.xp) and data.xp or 0
			info.maxXp = canRead(data.maxXP) and data.maxXP or 0
			info.displayID = data.displayID
			info.isFavorite = not not data.isFavorite
			info.icon = data.icon
			info.petType = data.petType
			info.creatureID = data.creatureID
			info.sourceText = asString(data.sourceText) or ""
			info.description = asString(data.description) or ""
			info.isWild = not not data.isWild
			info.canBattle = not not data.canBattle
			info.tradable = not not data.tradable
			info.unique = not not data.unique
			info.obtainable = data.obtainable ~= false
		else
			info.valid = false
			return
		end
	else
		local ok, speciesID, customName, level, xp, maxXp, displayID, isFavorite, name, icon, petType, creatureID, sourceText, description, isWild, canBattle, tradable, unique, obtainable =
			pcall(C_PetJournal.GetPetInfoByPetID, petID)
		if not ok or not canRead(speciesID) then
			info.valid = false
			return
		end

		info.valid = true
		info.petID = petID
		info.speciesID = speciesID
		info.customName = asString(customName)
		info.speciesName = asString(name)
		info.name = info.customName or info.speciesName or ("Pet " .. tostring(speciesID))
		info.level = canRead(level) and level or 0
		info.xp = canRead(xp) and xp or 0
		info.maxXp = canRead(maxXp) and maxXp or 0
		info.displayID = displayID
		info.isFavorite = not not isFavorite
		info.icon = icon
		info.petType = petType
		info.creatureID = creatureID
		info.sourceText = asString(sourceText) or ""
		info.description = asString(description) or ""
		info.isWild = not not isWild
		info.canBattle = not not canBattle
		info.tradable = not not tradable
		info.unique = not not unique
		info.obtainable = obtainable ~= false
	end

	local statsOk, health, maxHealth, power, speed, rarity = pcall(C_PetJournal.GetPetStats, petID)
	if statsOk then
		info.health = canRead(health) and health or 0
		info.maxHealth = canRead(maxHealth) and maxHealth or 0
		info.power = canRead(power) and power or 0
		info.speed = canRead(speed) and speed or 0
		info.quality = canRead(rarity) and rarity or 0
	else
		info.health, info.maxHealth, info.power, info.speed, info.quality = 0, 0, 0, 0, 0
	end
end

local function buildSpecies(info, speciesID)
	local ok, speciesName, icon, petType, creatureID, sourceText, description, isWild, canBattle, tradable, unique, obtainable =
		pcall(C_PetJournal.GetPetInfoBySpeciesID, speciesID)
	speciesName = asString(speciesName)
	if not ok or not speciesName then
		info.valid = false
		return
	end

	info.valid = true
	info.petID = nil
	info.speciesID = speciesID
	info.name = speciesName
	info.speciesName = speciesName
	info.customName = nil
	info.level = 0
	info.isFavorite = false
	info.icon = icon
	info.petType = petType
	info.creatureID = creatureID
	info.sourceText = asString(sourceText) or ""
	info.description = asString(description) or ""
	info.isWild = not not isWild
	info.canBattle = not not canBattle
	info.tradable = not not tradable
	info.unique = not not unique
	info.obtainable = obtainable ~= false
	info.health, info.maxHealth, info.power, info.speed, info.quality = 0, 0, 0, 0, 0
end

-- Training/rarity stones (and similar items) enter spell targeting. A click on
-- a pet must then call SpellTargetBattlePet; the row click would otherwise
-- select the pet or show its card and leave the stone unused.
-- Returns true when targeting was active, so the caller skips normal click handling.
function ns.petInfo:SpellTargetIfTargeting(petKey)
	if not SpellIsTargeting or not SpellIsTargeting() then
		return false
	end
	if type(petKey) == "string" and C_PetJournal and C_PetJournal.SpellTargetBattlePet then
		local info = self:Get(petKey)
		if info and info.valid and info.isOwned and info.petID then
			C_PetJournal.SpellTargetBattlePet(info.petID)
		end
	end
	return true
end

function ns.petInfo:Invalidate(petKey)
	if petKey then
		cache[petKey] = nil
	else
		wipe(cache)
		wipe(abilityNameCache)
		wipe(abilityTypeCache)
	end
end

function ns.petInfo:Get(petKey)
	if petKey == nil then
		return nil
	end

	local info = cache[petKey]
	if info and info.valid then
		return info
	end

	info = info or {}
	wipe(info)
	cache[petKey] = info
	info.key = petKey
	info.isOwned = type(petKey) == "string"

	if info.isOwned then
		buildOwned(info, petKey)
	else
		buildSpecies(info, petKey)
	end

	if not info.valid then
		return info
	end

	info.petTypeSuffix = info.petType and PET_TYPE_SUFFIX and PET_TYPE_SUFFIX[info.petType] or nil
	info.strongFamily = ns.typeChart:GetStrongVsFamily(info.petType)
	info.toughFamily = ns.typeChart:GetToughVsFamily(info.petType)
	info.qualityR, info.qualityG, info.qualityB = qualityColor(info.quality)
	if ns.speciesInfo and info.speciesID then
		info.expansionID = ns.speciesInfo:GetExpansion(info.speciesID)
		info.expansionName = info.expansionID ~= nil and _G["EXPANSION_NAME" .. info.expansionID] or nil
	else
		info.expansionID = nil
		info.expansionName = nil
	end
	fillAbilities(info, info.speciesID)
	fillBreed(info)
	return info
end

-- Ink-sketch circular family badges (media/types/*.tga). Index = pet type 1-10.
local CUSTOM_TYPE_ICON = {
	"humanoid",
	"dragonkin",
	"flying",
	"undead",
	"critter",
	"magic",
	"elemental",
	"beast",
	"aquatic",
	"mechanical",
}

function ns.petInfo:GetTypeIcon(petType)
	local key = petType and CUSTOM_TYPE_ICON[petType]
	if key then
		return "Interface\\AddOns\\FightClub\\media\\types\\" .. key
	end
	local suffix = petType and PET_TYPE_SUFFIX and PET_TYPE_SUFFIX[petType]
	if not suffix then
		return nil
	end
	return "Interface\\PetBattles\\PetIcon-" .. suffix
end

function ns.petInfo:UsesCustomTypeIcon(petType)
	return petType and CUSTOM_TYPE_ICON[petType] ~= nil
end

-- Custom badges are full 0-1 textures; Blizzard PetIcon-* sheets use a crop.
function ns.petInfo:GetTypeIconTexCoords(petType)
	if self:UsesCustomTypeIcon(petType) then
		return 0, 1, 0, 1
	end
	return 0.4921875, 0.796875, 0.50390625, 0.65625
end

-- Vertical nudge in UI units at the 36x36 Pets/Queue size. Negative moves down.
-- Dragonkin = 2, Critter = 5, Aquatic = 9.
local TYPE_ICON_Y = {
	[2] = -3,
	[5] = -2,
	[9] = -3,
}

function ns.petInfo:GetTypeIconYOffset(petType, size)
	local base = petType and TYPE_ICON_Y[petType] or 0
	if base == 0 then
		return 0
	end
	size = tonumber(size) or 36
	return base * (size / 36)
end

-- Place a family icon and apply the per-family vertical offset for this draw size.
-- relativeTo may be nil, in which case the texture is anchored to its parent.
function ns.petInfo:PlaceTypeIcon(texture, petType, size, point, relativeTo, relativePoint, x, y)
	if not texture then
		return 0
	end
	local offset = self:GetTypeIconYOffset(petType, size)
	texture:ClearAllPoints()
	if relativeTo then
		texture:SetPoint(point, relativeTo, relativePoint or point, x or 0, (y or 0) + offset)
	else
		texture:SetPoint(point, x or 0, (y or 0) + offset)
	end
	return offset
end
