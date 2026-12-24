--[[
	Pet tags and hidden pets.

	Tags: one of eight marker icons per owned pet (by petID), for sorting a
	collection into the player's own groups. The icons are display textures
	only; nothing here sets raid targets.

	Hidden: an owned pet is hidden by petID, an uncollected pet by species.
	The Pets filter menu has "Show Hidden Pets" to bring them back.
]]

local _, ns = ...

ns.petMarks = {}
local marks = ns.petMarks

marks.NUM_TAGS = 8

local TAG_NAMES = {
	RAID_TARGET_1 or "Star",
	RAID_TARGET_2 or "Circle",
	RAID_TARGET_3 or "Diamond",
	RAID_TARGET_4 or "Triangle",
	RAID_TARGET_5 or "Moon",
	RAID_TARGET_6 or "Square",
	RAID_TARGET_7 or "Cross",
	RAID_TARGET_8 or "Skull",
}

local function store(key)
	if type(FightClubSettings[key]) ~= "table" then
		FightClubSettings[key] = {}
	end
	return FightClubSettings[key]
end

function marks:GetTagTexture(tag)
	return "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. tag
end

function marks:GetTagName(tag)
	return TAG_NAMES[tag]
end

-- Menu text with the icon in front, for example "|T...|t Star".
function marks:GetTagLabel(tag)
	return format("|T%s:14:14|t %s", self:GetTagTexture(tag), TAG_NAMES[tag] or ("Tag " .. tag))
end

function marks:GetTag(petID)
	if type(petID) ~= "string" then
		return nil
	end
	return store("PetTags")[petID]
end

function marks:SetTag(petID, tag)
	if type(petID) ~= "string" then
		return
	end
	tag = tonumber(tag)
	if tag and (tag < 1 or tag > self.NUM_TAGS) then
		tag = nil
	end
	store("PetTags")[petID] = tag
	ns.events:Fire("FIGHTCLUB_PET_MARKS_CHANGED")
end

function marks:IsHidden(info)
	if not info then
		return false
	end
	if info.isOwned and info.petID then
		return store("HiddenPets")[info.petID] == true
	end
	return info.speciesID ~= nil and store("HiddenSpecies")[info.speciesID] == true
end

function marks:SetHidden(info, hidden)
	if not info then
		return
	end
	hidden = hidden and true or nil
	if info.isOwned and info.petID then
		store("HiddenPets")[info.petID] = hidden
	elseif info.speciesID then
		store("HiddenSpecies")[info.speciesID] = hidden
	end
	ns.events:Fire("FIGHTCLUB_PET_MARKS_CHANGED")
end

function marks:CountHidden()
	local count = 0
	for _ in pairs(store("HiddenPets")) do
		count = count + 1
	end
	for _ in pairs(store("HiddenSpecies")) do
		count = count + 1
	end
	return count
end

function marks:UnhideAll()
	FightClubSettings.HiddenPets = {}
	FightClubSettings.HiddenSpecies = {}
	ns.events:Fire("FIGHTCLUB_PET_MARKS_CHANGED")
end

-- Clean up after a pet leaves the collection (released or caged).
function marks:Forget(petID)
	if type(petID) ~= "string" then
		return
	end
	store("PetTags")[petID] = nil
	store("HiddenPets")[petID] = nil
	if type(FightClubSettings.PetIDNotes) == "table" then
		FightClubSettings.PetIDNotes[petID] = nil
	end
end
