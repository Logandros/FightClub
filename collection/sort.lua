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

local comparators = {
	name = function(a, b)
		local na, nb = nameKey(a), nameKey(b)
		if na == nb then
			return (a.level or 0) > (b.level or 0)
		end
		return na < nb
	end,
	level = function(a, b)
		if (a.level or 0) == (b.level or 0) then
			return nameKey(a) < nameKey(b)
		end
		return (a.level or 0) > (b.level or 0)
	end,
	rarity = function(a, b)
		if (a.quality or 0) == (b.quality or 0) then
			return nameKey(a) < nameKey(b)
		end
		return (a.quality or 0) > (b.quality or 0)
	end,
	type = function(a, b)
		if (a.petType or 0) == (b.petType or 0) then
			return nameKey(a) < nameKey(b)
		end
		return (a.petType or 0) < (b.petType or 0)
	end,
	health = function(a, b)
		if (a.maxHealth or 0) == (b.maxHealth or 0) then
			return nameKey(a) < nameKey(b)
		end
		return (a.maxHealth or 0) > (b.maxHealth or 0)
	end,
	power = function(a, b)
		if (a.power or 0) == (b.power or 0) then
			return nameKey(a) < nameKey(b)
		end
		return (a.power or 0) > (b.power or 0)
	end,
	speed = function(a, b)
		if (a.speed or 0) == (b.speed or 0) then
			return nameKey(a) < nameKey(b)
		end
		return (a.speed or 0) > (b.speed or 0)
	end,
	unique = function(a, b)
		-- Unique is primarily a filter mode; keep a stable name order.
		return nameKey(a) < nameKey(b)
	end,
}

function ns.sort:Apply(list, filters)
	filters = filters or ns.filters:Get()
	local sortKey = filters.sort or "name"
	if sortKey == "unique" then
		sortKey = "name"
	end
	local comparator = comparators[sortKey] or comparators.name
	local reverse = not not filters.reverse

	table.sort(list, function(keyA, keyB)
		local a = ns.petInfo:Get(keyA)
		local b = ns.petInfo:Get(keyB)
		if type(a) ~= "table" or type(b) ~= "table" then
			return tostring(keyA) < tostring(keyB)
		end
		if reverse then
			return comparator(b, a)
		end
		return comparator(a, b)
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
}
