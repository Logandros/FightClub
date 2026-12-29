local _, ns = ...

ns.events = {}

local frame = CreateFrame("Frame")
local registry = {}

-- Addon-only signals stay in our dispatcher. Never pass them to Frame:RegisterEvent.
local function isInternalEvent(event)
	return type(event) == "string" and event:sub(1, 10) == "FIGHTCLUB_"
end

local function dispatch(event, ...)
	local list = registry[event]
	if not list then
		return
	end

	-- Walk a snapshot: a handler may register or unregister (itself or others)
	-- while this runs, which would otherwise shift or shorten the live list.
	local n = #list
	if n == 1 then
		local entry = list[1]
		entry.callback(entry.owner, ...)
		return
	end
	local snapshot = {}
	for i = 1, n do
		snapshot[i] = list[i]
	end
	for i = 1, n do
		local entry = snapshot[i]
		if not entry.removed then
			entry.callback(entry.owner, ...)
		end
	end
end

frame:SetScript("OnEvent", function(_, event, ...)
	dispatch(event, ...)
end)

function ns.events:Register(owner, event, callback)
	if type(callback) ~= "function" then
		return
	end

	local list = registry[event]
	if not list then
		list = {}
		registry[event] = list
		if not isInternalEvent(event) then
			frame:RegisterEvent(event)
		end
	end

	for i = 1, #list do
		if list[i].owner == owner then
			list[i].callback = callback
			return
		end
	end

	list[#list + 1] = { owner = owner, callback = callback }
end

function ns.events:Unregister(owner, event)
	local list = registry[event]
	if not list then
		return
	end

	for i = #list, 1, -1 do
		if list[i].owner == owner then
			list[i].removed = true
			table.remove(list, i)
		end
	end

	if #list == 0 then
		registry[event] = nil
		if not isInternalEvent(event) then
			frame:UnregisterEvent(event)
		end
	end
end

function ns.events:Fire(event, ...)
	dispatch(event, ...)
end
