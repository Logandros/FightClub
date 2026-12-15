local _, ns = ...

-- Species → expansion (Rematch-style ranges + outliers). Blizzard has no direct API.
ns.speciesInfo = {}

-- [expansionID] = { firstSpeciesID, lastSpeciesID }
local expansionRanges = {
	[0] = { 39, 128 }, -- Classic
	[1] = { 130, 186 }, -- Burning Crusade
	[2] = { 187, 258 }, -- Wrath of the Lich King
	[3] = { 259, 343 }, -- Cataclysm
	[4] = { 346, 1365 }, -- Mists of Pandaria
	[5] = { 1384, 1693 }, -- Warlords of Draenor
	[6] = { 1699, 2163 }, -- Legion
	[7] = { 2165, 2872 }, -- Battle for Azeroth
	[8] = { 2878, 3255 }, -- Shadowlands
	[9] = { 3256, 4421 }, -- Dragonflight
	[10] = { 4422, 9999 }, -- The War Within
}

local expansionOutliers = {
	[1563] = 0, -- Bronze Whelpling
	[191] = 1, -- Clockwork Rocket Bot
	[1073] = 1, -- Terky
	[1351] = 2, -- Macabre Marionette
	[220] = 3, -- Withers
	[255] = 3, -- Celestial Dragon
	[231] = 4, -- Jade Tiger
	[1386] = 4, -- Dread Hatchling
	[1943] = 4, -- Noblegarden Bunny
	[115] = 5, -- Land Shark
	[1725] = 5, -- Grumpling
	[1730] = 5, -- Spectral Spinner
	[1740] = 5, -- Ghost Maggot
	[1741] = 5, -- Ghastly Rat
	[1761] = 5, -- Echo Batling
	[1764] = 5, -- Energized Manafiend
	[1765] = 5, -- Empyreal Manafiend
	[1766] = 5, -- Empowered Manafiend
	[1828] = 5, -- Baby Winston
	[2143] = 7, -- Tottle
	[2157] = 7, -- Dart
	[2798] = 8, -- Plagueborn Slime
	[4436] = 9, -- Pokee
	[4437] = 9, -- Fathom
	[4548] = 9, -- Marrlok
	[4579] = 9, -- Muskpaw Calf
	[4580] = 9, -- Astral Emperor's Serpentling
	[3525] = 10, -- Abyssal Lurker
	[3547] = 10, -- Mikah
	[3550] = 10, -- Undermoth
}

local function getExpansionIndex(speciesID, index)
	if index >= 0 and index <= #expansionRanges then
		local low = expansionRanges[index][1]
		local high = expansionRanges[index][2]
		if speciesID < low then
			return getExpansionIndex(speciesID, index - 1)
		elseif speciesID > high then
			return getExpansionIndex(speciesID, index + 1)
		end
		return index
	end
	return nil
end

function ns.speciesInfo:GetExpansion(speciesID)
	if expansionOutliers[speciesID] then
		return expansionOutliers[speciesID]
	end
	if type(speciesID) == "number" and speciesID > 0 then
		return getExpansionIndex(speciesID, 4)
	end
	return nil
end

function ns.speciesInfo:GetExpansionName(speciesID)
	local expansionID = self:GetExpansion(speciesID)
	if expansionID == nil then
		return nil
	end
	return _G["EXPANSION_NAME" .. expansionID]
end
