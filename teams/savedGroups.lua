local _, ns = ...

ns.savedGroups = {}

local BUILTIN = {
	["group:favorites"] = {
		groupID = "group:favorites",
		name = "Favorites",
		isExpanded = true,
		sortMode = "name",
		teams = {},
		builtin = true,
	},
	["group:none"] = {
		groupID = "group:none",
		name = "Ungrouped",
		isExpanded = true,
		sortMode = "name",
		teams = {},
		builtin = true,
	},
}

local function newGroupID()
	local n = 1
	while FightClubSavedGroups["group:" .. n] do
		n = n + 1
	end
	return "group:" .. n
end

local function ensureBuiltin(groupID)
	local saved = FightClubSavedGroups[groupID]
	if not saved then
		saved = CopyTable(BUILTIN[groupID])
		FightClubSavedGroups[groupID] = saved
	else
		saved.groupID = groupID
		saved.name = saved.name or BUILTIN[groupID].name
		saved.sortMode = saved.sortMode or "name"
		saved.teams = saved.teams or {}
		saved.builtin = true
		if saved.isExpanded == nil then
			saved.isExpanded = true
		end
	end
	return saved
end

local function getter(_, groupID)
	if not groupID then
		return nil
	end
	return FightClubSavedGroups[groupID]
end

local function setter(_, groupID, value)
	if groupID == "group:favorites" or groupID == "group:none" then
		return
	end
	if value == nil then
		FightClubSavedGroups[groupID] = nil
		return
	end
	if type(groupID) == "string" and type(value) == "table" then
		FightClubSavedGroups[groupID] = CopyTable(value)
		FightClubSavedGroups[groupID].groupID = groupID
	end
end

local function teamNameSort(a, b)
	local teamA = ns.savedTeams[a]
	local teamB = ns.savedTeams[b]
	local nameA = teamA and teamA.name and teamA.name:lower() or ""
	local nameB = teamB and teamB.name and teamB.name:lower() or ""
	if nameA ~= nameB then
		return nameA < nameB
	end
	return tostring(a) < tostring(b)
end

function ns.savedGroups:EnsureDefaults()
	FightClubSavedGroups = FightClubSavedGroups or {}
	ensureBuiltin("group:favorites")
	ensureBuiltin("group:none")

	local order = ns.settings.GroupOrder
	if type(order) ~= "table" or #order == 0 then
		order = { "group:favorites", "group:none" }
		ns.settings.GroupOrder = order
	else
		-- Ensure builtins exist in order.
		local hasFav, hasNone = false, false
		for i = 1, #order do
			if order[i] == "group:favorites" then
				hasFav = true
			end
			if order[i] == "group:none" then
				hasNone = true
			end
		end
		if not hasFav then
			table.insert(order, 1, "group:favorites")
		end
		if not hasNone then
			table.insert(order, "group:none")
		end
		-- Favorites always first.
		for i = #order, 1, -1 do
			if order[i] == "group:favorites" and i ~= 1 then
				table.remove(order, i)
			end
		end
		if order[1] ~= "group:favorites" then
			table.insert(order, 1, "group:favorites")
		end
	end
end

function ns.savedGroups:Update()
	self:EnsureDefaults()

	for groupID, group in pairs(FightClubSavedGroups) do
		if type(group) == "table" then
			group.teams = group.teams or {}
			wipe(group.teams)
		end
	end

	ensureBuiltin("group:favorites")
	ensureBuiltin("group:none")

	for teamID, team in ns.savedTeams:AllTeams() do
		if type(team) == "table" then
			if team.favorite then
				local fav = FightClubSavedGroups["group:favorites"]
				fav.teams[#fav.teams + 1] = teamID
			else
				local groupID = team.groupID or "group:none"
				if not FightClubSavedGroups[groupID] then
					groupID = "group:none"
					team.groupID = groupID
				end
				local group = FightClubSavedGroups[groupID]
				group.teams[#group.teams + 1] = teamID
			end
		end
	end

	for _, group in pairs(FightClubSavedGroups) do
		if type(group) == "table" and group.teams then
			table.sort(group.teams, teamNameSort)
		end
	end
end

function ns.savedGroups:Create(name)
	self:EnsureDefaults()
	name = (name and name:match("^%s*(.-)%s*$")) or "New Group"
	if name == "" then
		name = "New Group"
	end
	local groupID = newGroupID()
	FightClubSavedGroups[groupID] = {
		groupID = groupID,
		name = name,
		isExpanded = true,
		sortMode = "name",
		teams = {},
	}
	local order = ns.settings.GroupOrder
	order[#order + 1] = groupID
	ns.events:Fire("FIGHTCLUB_TEAMS_CHANGED")
	return groupID
end

function ns.savedGroups:Rename(groupID, name)
	local group = FightClubSavedGroups[groupID]
	if not group or group.builtin or groupID == "group:favorites" or groupID == "group:none" then
		return
	end
	name = (name and name:match("^%s*(.-)%s*$")) or group.name
	if name == "" then
		return
	end
	group.name = name
	ns.events:Fire("FIGHTCLUB_TEAMS_CHANGED")
end

function ns.savedGroups:Delete(groupID)
	if groupID == "group:favorites" or groupID == "group:none" then
		return
	end
	if not FightClubSavedGroups[groupID] then
		return
	end

	for _, team in ns.savedTeams:AllTeams() do
		if type(team) == "table" and team.groupID == groupID then
			team.groupID = "group:none"
		end
	end

	FightClubSavedGroups[groupID] = nil
	local order = ns.settings.GroupOrder
	if type(order) == "table" then
		for i = #order, 1, -1 do
			if order[i] == groupID then
				table.remove(order, i)
			end
		end
	end
	self:Update()
	ns.events:Fire("FIGHTCLUB_TEAMS_CHANGED")
end

function ns.savedGroups:SetExpanded(groupID, expanded)
	local group = FightClubSavedGroups[groupID]
	if group then
		group.isExpanded = not not expanded
	end
end

function ns.savedGroups:ToggleExpanded(groupID)
	local group = FightClubSavedGroups[groupID]
	if group then
		group.isExpanded = not group.isExpanded
		return group.isExpanded
	end
end

function ns.savedGroups:GetOrder()
	self:EnsureDefaults()
	return ns.settings.GroupOrder
end

function ns.savedGroups:GetGroupIDByName(name)
	if type(name) ~= "string" then
		return nil
	end
	local lower = name:lower()
	for groupID, group in pairs(FightClubSavedGroups) do
		if type(group) == "table" and type(group.name) == "string" and group.name:lower() == lower then
			return groupID
		end
	end
	-- Builtins may only exist after EnsureDefaults.
	self:EnsureDefaults()
	for groupID, group in pairs(FightClubSavedGroups) do
		if type(group) == "table" and type(group.name) == "string" and group.name:lower() == lower then
			return groupID
		end
	end
	return nil
end

function ns.savedGroups:Initialize()
	self:EnsureDefaults()
	self:Update()
end

-- Metatable last so method assignments above are not swallowed by __newindex.
setmetatable(ns.savedGroups, {
	__index = getter,
	__newindex = setter,
})
