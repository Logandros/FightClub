local _, ns = ...

ns.main = {}

local readyFired = false

local function fireReady()
	if readyFired then
		return
	end
	readyFired = true
	ns.settings:ApplyDefaults()
	-- Clear any sticky "pending Rematch import" left from older builds that
	-- auto-enabled Rematch (that path could stall login).
	if ns.settings then
		ns.settings.rematchImportPendingReload = false
		ns.settings.rematchImportDisableAfter = false
	end
	ns.ui:Initialize()
	ns.events:Fire("FIGHTCLUB_READY")
end

local function onPlayerLogin()
	ns.settings:ApplyDefaults()
	-- Do not build panels / scan the pet journal on the loading screen.
	-- Heavy work waits until the world is up.
end

local function onEnteringWorld()
	-- One short defer so the loading bar can finish before we allocate UI.
	C_Timer.After(0.1, fireReady)
end

function ns.main:ToggleWindow()
	if not readyFired then
		fireReady()
	end
	if not ns.ui or not ns.ui.frame then
		return
	end
	-- ui:Toggle handles journal-embed vs standalone.
	ns.ui:Toggle()
end

-- Addon compartment and binding entry points.
function FightClub_ToggleWindow()
	ns.main:ToggleWindow()
end

ns.events:Register(ns.main, "PLAYER_LOGIN", onPlayerLogin)
ns.events:Register(ns.main, "PLAYER_ENTERING_WORLD", onEnteringWorld)
