local _, ns = ...

-- Family matchups from Blizzard pet-battle rules (1-based pet types).
-- defenseByFamily[family] = { takesExtraFrom, takesLessFrom }
-- offenseByAbilityType[abilityType] = { dealsExtraTo, dealsLessTo }
ns.typeChart = {
	defenseByFamily = {
		{ 4, 5 },  -- Humanoid: weak to Undead, tough vs Critter
		{ 1, 3 },  -- Dragonkin: weak to Humanoid, tough vs Flying
		{ 6, 8 },  -- Flying: weak to Magic, tough vs Beast
		{ 5, 2 },  -- Undead: weak to Critter, tough vs Dragonkin
		{ 8, 7 },  -- Critter: weak to Beast, tough vs Elemental
		{ 2, 9 },  -- Magic: weak to Dragonkin, tough vs Aquatic
		{ 9, 10 }, -- Elemental: weak to Aquatic, tough vs Mechanical
		{ 10, 1 }, -- Beast: weak to Mechanical, tough vs Humanoid
		{ 3, 4 },  -- Aquatic: weak to Flying, tough vs Undead
		{ 7, 6 },  -- Mechanical: weak to Elemental, tough vs Magic
	},
	offenseByAbilityType = {
		{ 2, 8 },  -- Humanoid
		{ 6, 4 },  -- Dragonkin
		{ 9, 2 },  -- Flying
		{ 1, 9 },  -- Undead
		{ 4, 1 },  -- Critter
		{ 3, 10 }, -- Magic
		{ 10, 5 }, -- Elemental
		{ 5, 3 },  -- Beast
		{ 7, 6 },  -- Aquatic
		{ 8, 7 },  -- Mechanical
	},
}

function ns.typeChart:GetStrongVsFamily(family)
	local row = family and self.defenseByFamily[family]
	return row and row[1] or nil
end

function ns.typeChart:GetToughVsFamily(family)
	local row = family and self.defenseByFamily[family]
	return row and row[2] or nil
end

function ns.typeChart:GetAbilityStrongVs(abilityType)
	local row = abilityType and self.offenseByAbilityType[abilityType]
	return row and row[1] or nil
end

function ns.typeChart:GetAbilityWeakVs(abilityType)
	local row = abilityType and self.offenseByAbilityType[abilityType]
	return row and row[2] or nil
end

-- Returns "strong", "weak", or nil vs a defending pet family (1-10).
function ns.typeChart:GetAbilityVsFamily(abilityType, family)
	if not abilityType or not family then
		return nil
	end
	if self:GetAbilityStrongVs(abilityType) == family then
		return "strong"
	end
	if self:GetAbilityWeakVs(abilityType) == family then
		return "weak"
	end
	return nil
end
