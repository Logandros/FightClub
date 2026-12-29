local _, ns = ...

ns.sort = {}

local function nameKey(info)
	if type(info) ~= "table" then
		return ""
	end
	local name = info.name
	if type(name) ~= "string" then
		name = tostring(name or "")
	end
	return name:lower()
end

local function teamCount(info)
	if not info.isOwned or not info.petID or not ns.savedTeams then
		return 0
	end
	return ns.savedTeams:CountTeamsForPet(info.petID)
end

-- Each key: how to read the value and which way it sorts first.
-- desc = true lists the highest value first. Missing values (nil) always go last.
local KEYS = {
	name = { value = nameKey },
	level = { value = function(info) return info.level or 0 end, desc = true },
	rarity = { value = function(info) return info.quality or 0 end, desc = true },
	type = { value = function(info) return info.petType or 0 end },
	health = { value = function(info) return info.maxHealth or 0 end, desc = true },
	power = { value = function(info) return info.power or 0 end, desc = true },
	speed = { value = function(info) return info.speed or 0 end, desc = true },
	teams = { value = teamCount, desc = true },
	expansion = { value = function(info) return info.expansionID end, desc = true },
	breed = { value = function(info) return info.breedName end },
}

-- -1 when a sorts before b, 1 when after, 0 when tied on this key.
local function compareKey(key, a, b, reverse)
	local def = KEYS[key]
	if not def then
		return 0
	end
	local va, vb = def.value(a), def.value(b)
	if va == vb then
		return 0
	end
	if va == nil then
		return 1
	end
	if vb == nil then
		return -1
	end
	local before
	if def.desc then
		before = va > vb
	else
		before = va < vb
	end
	if reverse then
		before = not before
	end
	return before and -1 or 1
end

-- The sort levels in use: primary, then up to two more, without repeats.
function ns.sort:GetKeys(filters)
	filters = filters or ns.filters:Get()
	local primary = filters.sort or "name"
	if primary == "unique" or not KEYS[primary] then
		primary = "name"
	end
	local keys = { primary }
	local seen = { [primary] = true }
	for _, extra in ipairs({ filters.sort2, filters.sort3 }) do
		if extra and KEYS[extra] and not seen[extra] then
			keys[#keys + 1] = extra
			seen[extra] = true
		end
	end
	return keys
end

function ns.sort:Apply(list, filters)
	filters = filters or ns.filters:Get()
	local keys = self:GetKeys(filters)
	local reverse = not not filters.reverse

	table.sort(list, function(keyA, keyB)
		local a = ns.petInfo:Get(keyA)
		local b = ns.petInfo:Get(keyB)
		if type(a) ~= "table" or type(b) ~= "table" then
			return tostring(keyA) < tostring(keyB)
		end
		for i = 1, #keys do
			-- Reverse flips the first sort level only.
			local result = compareKey(keys[i], a, b, reverse and i == 1)
			if result ~= 0 then
				return result < 0
			end
		end
		-- Tiebreaks: name, then highest level, then a stable key order.
		local na, nb = nameKey(a), nameKey(b)
		if na ~= nb then
			return na < nb
		end
		if (a.level or 0) ~= (b.level or 0) then
			return (a.level or 0) > (b.level or 0)
		end
		return tostring(keyA) < tostring(keyB)
	end)
end

ns.sort.names = {
	{ key = "name", label = "Name" },
	{ key = "level", label = "Level" },
	{ key = "rarity", label = "Rarity" },
	{ key = "type", label = "Family" },
	{ key = "health", label = "Health" },
	{ key = "power", label = "Power" },
	{ key = "speed", label = "Speed" },
	{ key = "teams", label = "Teams" },
	{ key = "expansion", label = "Expansion" },
	{ key = "breed", label = "Breed" },
}

function ns.sort:GetLabel(key)
	for _, entry in ipairs(self.names) do
		if entry.key == key then
			return entry.label
		end
	end
	return nil
end
