--[[
	Fight Club bootstrap.
	Own addon namespace and saved data. Rematch is read-only for optional import.
]]

local ADDON_NAME, ns = ...

ns.addonName = ADDON_NAME
ns.version = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "0.9.0-import"
ns.panels = ns.panels or {}

-- Public handle for slash commands, keybinds, and the addon compartment.
FightClub = ns
