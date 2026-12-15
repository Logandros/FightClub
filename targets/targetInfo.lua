local _, ns = ...

ns.targetInfo = {}

local HISTORY_SIZE = 5
local targetHistory = {}
local nameCache = {}

ns.targetInfo.currentTarget = nil
ns.targetInfo.recentTarget = nil
-- Trainer whose team was loaded by mouseover interact. Mouseover does not
-- change the hard target, so the Pets pane uses this while nothing is targeted.
ns.targetInfo.interactTarget = nil

local function isSecretValue(value)
	return issecretvalue and issecretvalue(value)
end

local function isPublicString(value)
	if isSecretValue(value) then
		return false
	end
	return type(value) == "string" and value ~= ""
end

local function isPublicNumber(value)
	if isSecretValue(value) then
		return false
	end
	return type(value) == "number"
end

-- Player / summoned companion pets must not resolve to a trainer via species.
local function isIgnoredInteractUnit(unit)
	if not unit or not UnitExists(unit) then
		return false
	end
	local isPlayer = UnitIsPlayer(unit)
	if not isSecretValue(isPlayer) and isPlayer then
		return true
	end
	if UnitIsBattlePetCompanion then
		local isCompanion = UnitIsBattlePetCompanion(unit)
		if not isSecretValue(isCompanion) and isCompanion then
			return true
		end
	end
	if UnitIsOtherPlayersBattlePet then
		local otherPet = UnitIsOtherPlayersBattlePet(unit)
		if not isSecretValue(otherPet) and otherPet then
			return true
		end
	end
	return false
end

local function isLinkedOrNotable(npcID)
	if type(npcID) ~= "number" or npcID == 0 then
		return false
	end
	if ns.notableData and ns.notableData:Get(npcID) then
		return true
	end
	if ns.savedTargets and ns.savedTargets.HasTeams and ns.savedTargets:HasTeams(npcID) then
		return true
	end
	return false
end

-- True when the unit is a wild battle pet or exposes a battle-pet species.
local function isBattlePetUnit(unit)
	if UnitIsWildBattlePet then
		local wild = UnitIsWildBattlePet(unit)
		if not isSecretValue(wild) and wild then
			return true
		end
	end
	if UnitBattlePetSpeciesID then
		local speciesID = UnitBattlePetSpeciesID(unit)
		if isPublicNumber(speciesID) and speciesID > 0 then
			return true
		end
	end
	return false
end

-- Resolve a unit to a pet-battle-relevant npcID (never a random quest/town NPC).
-- Order matters for WoW 12.1 restricted instances (e.g. Wailing Caverns):
-- 1) Reject player/companion
-- 2) UnitGUID when the NPC is notable/linked or a wild battle pet
-- 3) UnitBattlePetSpeciesID → unique notable species map
-- 4) Public UnitName → unique notable name map
function ns.targetInfo:GetUnitNpcID(unit)
	if not unit or not UnitExists(unit) then
		return nil
	end
	if isIgnoredInteractUnit(unit) then
		return nil
	end

	local guid = UnitGUID(unit)
	if isPublicString(guid) then
		local npcID = tonumber(guid:match(".-%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
		if npcID and npcID ~= 0 then
			if isLinkedOrNotable(npcID) or isBattlePetUnit(unit) then
				return npcID
			end
		end
	end

	-- Scripted dungeon opponents may expose species while GUID/name stay secret.
	-- Do not require UnitIsWildBattlePet — Klutz-style trainers often are not "wild".
	if UnitBattlePetSpeciesID then
		local speciesID = UnitBattlePetSpeciesID(unit)
		if isPublicNumber(speciesID) and ns.notableData and ns.notableData.GetNpcIDBySpecies then
			local npcID = ns.notableData:GetNpcIDBySpecies(speciesID)
			if npcID then
				return npcID
			end
		end
	end

	local unitName = UnitName(unit)
	if isPublicString(unitName) and ns.notableData and ns.notableData.GetNpcIDByName then
		local npcID = ns.notableData:GetNpcIDByName(unitName)
		if npcID then
			return npcID
		end
	end

	return nil
end

function ns.targetInfo:GetNpcName(npcID)
	if type(npcID) == "string" then
		npcID = tonumber(npcID:match("target:(%d+)")) or tonumber(npcID)
	end
	if type(npcID) ~= "number" then
		return "No Target"
	end

	local notable = ns.notableData and ns.notableData:GetName(npcID)
	if notable then
		return notable
	end

	if nameCache[npcID] then
		return nameCache[npcID]
	end

	-- Live target name if currently targeting this NPC.
	if self.currentTarget == npcID and UnitExists("target") then
		local name = UnitName("target")
		if isPublicString(name) then
			nameCache[npcID] = name
			return name
		end
	end

	-- Tooltip scan for creature name (may need a second pass while cache fills).
	local tip = FightClubNpcTooltip or CreateFrame("GameTooltip", "FightClubNpcTooltip", nil, "GameTooltipTemplate")
	tip:SetOwner(UIParent, "ANCHOR_NONE")
	tip:SetHyperlink(format("unit:Creature-0-0-0-0-%d-0000000000", npcID))
	if tip:NumLines() > 0 then
		local name = _G["FightClubNpcTooltipTextLeft1"] and _G["FightClubNpcTooltipTextLeft1"]:GetText()
		if isPublicString(name) then
			nameCache[npcID] = name
			return name
		end
	end

	return format("NPC %d", npcID)
end

function ns.targetInfo:GetTargetHistory()
	return targetHistory
end

function ns.targetInfo:SetRecentTarget(npcID)
	if type(npcID) ~= "number" then
		return
	end
	self.recentTarget = npcID
	for i = #targetHistory, 1, -1 do
		if targetHistory[i] == npcID then
			table.remove(targetHistory, i)
		end
	end
	targetHistory[#targetHistory + 1] = npcID
	while #targetHistory > HISTORY_SIZE do
		table.remove(targetHistory, 1)
	end
end

function ns.targetInfo:PLAYER_TARGET_CHANGED()
	local npcID
	if UnitExists("target") then
		-- Hard target wins. Do not fall back to npc/softinteract/mouseover while
		-- something is targeted (self + nearby Son of Skum used to stick).
		npcID = self:GetUnitNpcID("target")
	else
		npcID = self:GetUnitNpcID("npc")
		if not npcID and UnitExists("softinteract") then
			npcID = self:GetUnitNpcID("softinteract")
		end
		if not npcID and UnitExists("mouseover") then
			npcID = self:GetUnitNpcID("mouseover")
		end
	end

	if npcID then
		self.interactTarget = nil
		self:SetRecentTarget(npcID)
		self.currentTarget = npcID
		-- Cache live name when available.
		local name = UnitExists("target") and UnitName("target")
		if isPublicString(name) then
			nameCache[npcID] = name
		end
	else
		self.currentTarget = nil
		if UnitExists("target") then
			self.recentTarget = nil
		end
	end

	ns.events:Fire("FIGHTCLUB_TARGET_CHANGED", self.currentTarget)
end

ns.events:Register(ns.targetInfo, "PLAYER_TARGET_CHANGED", function(self)
	self:PLAYER_TARGET_CHANGED()
end)

-- Mouseover must not re-run target resolution while something is hard-targeted.
-- Every UPDATE_MOUSEOVER_UNIT (including hovering the TargetFrame raid-marker menu)
-- used to dispatch FIGHTCLUB_TARGET_CHANGED and taint Blizzard's SetRaidTarget path.
-- Retry for secret/delayed ids on target uses PLAYER_TARGET_CHANGED and scenario events.
ns.events:Register(ns.targetInfo, "UPDATE_MOUSEOVER_UNIT", function(self)
	if UnitExists("target") then
		return
	end
	if UnitExists("npc") or UnitExists("softinteract") or UnitExists("mouseover") then
		self:PLAYER_TARGET_CHANGED()
	end
end)

ns.events:Register(ns.targetInfo, "SCENARIO_UPDATE", function(self)
	if UnitExists("target") or UnitExists("npc") then
		self:PLAYER_TARGET_CHANGED()
	end
end)

ns.events:Register(ns.targetInfo, "SCENARIO_CRITERIA_UPDATE", function(self)
	if UnitExists("target") or UnitExists("npc") then
		self:PLAYER_TARGET_CHANGED()
	end
end)

ns.events:Register(ns.targetInfo, "FIGHTCLUB_READY", function(self)
	if UnitExists("target") then
		self:PLAYER_TARGET_CHANGED()
	end
end)
