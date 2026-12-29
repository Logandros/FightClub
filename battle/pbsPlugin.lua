--[[
	Fight Club ↔ Pet Battle Scripts plugin.

	Autobattle execution stays owned by tdBattlePetScript (tdBattlePetScriptAutoButton).
	This module only keys scripts to Fight Club team IDs (ns.settings.currentTeamID)
	so PBS can select the right script when a battle starts.

	Without PBS installed, every helper no-ops and Teams UI hides script actions.
]]

local _, ns = ...

ns.pbs = ns.pbs or {}

local PLUGIN_NAME = "FightClub"
local SCRIPT_BEGIN = "%-+BEGIN PET BATTLE SCRIPT%-+"
local SCRIPT_END = "%-+END PET BATTLE SCRIPT%-+"

local function getPBS()
	return _G.PetBattleScripts
end

function ns.pbs:IsAvailable()
	return self.plugin ~= nil and getPBS() ~= nil
end

function ns.pbs:GetPlugin()
	return self.plugin
end

function ns.pbs:HasScript(teamID)
	if not teamID or not self:IsAvailable() then
		return false
	end
	return self.plugin:GetScript(teamID) ~= nil
end

function ns.pbs:GetScript(teamID)
	if not teamID or not self:IsAvailable() then
		return nil
	end
	return self.plugin:GetScript(teamID)
end

function ns.pbs:OpenEditor(teamID)
	if not teamID or not self:IsAvailable() then
		return false
	end
	local team = FightClubSavedTeams and FightClubSavedTeams[teamID]
	local name = (team and team.name) or teamID
	self.plugin:OpenScriptEditor(teamID, name)
	return true
end

-- replace: drop an existing script for this team first (used by imports, where the
-- pasted script must win over anything already stored under the team ID).
function ns.pbs:SetScriptCode(teamID, code, replace)
	if not teamID or type(code) ~= "string" or code == "" or not self:IsAvailable() then
		return false
	end
	if self.plugin:GetScript(teamID) then
		if not replace then
			return false
		end
		self.plugin:RemoveScript(teamID)
	end
	local team = FightClubSavedTeams and FightClubSavedTeams[teamID]
	local PBS = getPBS()
	self.plugin:AddScript(teamID, PBS:GetClass("Script"):New({
		name = (team and team.name) or teamID,
		code = code,
	}, self.plugin, teamID))
	return true
end

function ns.pbs:RemoveScript(teamID)
	if not teamID or not self:IsAvailable() then
		return false
	end
	if not self.plugin:GetScript(teamID) then
		return false
	end
	self.plugin:RemoveScript(teamID)
	return true
end

-- Team IDs are reused (lowest free number), so a script left behind by a removed
-- team would attach itself to the next team created with that ID. Drop scripts
-- whose team no longer exists. Returns the number removed.
function ns.pbs:RemoveOrphanScripts()
	if not self:IsAvailable() or type(FightClubSavedTeams) ~= "table" then
		return 0
	end
	local orphans = {}
	for key in self.plugin:IterateScripts() do
		if not FightClubSavedTeams[key] then
			orphans[#orphans + 1] = key
		end
	end
	for i = 1, #orphans do
		self.plugin:RemoveScript(orphans[i])
	end
	return #orphans
end

--- Extract fenced script body from notes; returns code, notesWithoutFence.
--- Safe to call without PBS installed (used by Rematch migrate note cleanup).
function ns.pbs.ExtractScriptFromNotes(notes)
	if type(notes) ~= "string" or notes == "" then
		return nil, notes
	end
	local b1, b2 = notes:find(SCRIPT_BEGIN)
	local e1, e2 = notes:find(SCRIPT_END)
	if not b1 or not e1 or e1 <= b2 then
		return nil, notes
	end
	local code = notes:sub(b2 + 1, e1 - 1)
	code = code:gsub("^%s+", ""):gsub("%s+$", "")
	if code == "" then
		return nil, notes
	end
	local pre = b1 > 1 and notes:sub(1, b1 - 1) or ""
	local post = e2 < #notes and notes:sub(e2 + 1) or ""
	local cleaned = (pre .. post):gsub("\n\n\n+", "\n\n"):gsub("^%s+", ""):gsub("%s+$", "")
	if cleaned == "" then
		cleaned = nil
	end
	return code, cleaned
end

function ns.pbs:IngestScriptFromTeamNotes(teamID)
	if not teamID or not self:IsAvailable() then
		return false
	end
	local team = FightClubSavedTeams and FightClubSavedTeams[teamID]
	if not team then
		return false
	end
	local code, cleaned = self.ExtractScriptFromNotes(team.notes)
	if cleaned ~= team.notes then
		team.notes = cleaned
	end
	if not code then
		return false
	end
	if self.plugin:GetScript(teamID) then
		return false
	end
	local PBS = getPBS()
	local scriptData = { name = team.name or teamID, code = code }
	self.plugin:AddScript(teamID, PBS:GetClass("Script"):New(scriptData, self.plugin, teamID))
	return true
end

function ns.pbs:CopyFromRematchPlugin(rematchTeamID, fcTeamID)
	if not rematchTeamID or not fcTeamID or not self:IsAvailable() then
		return false
	end
	local PBS = getPBS()
	local rematchPlugin = PBS:GetPlugin("Rematch")
	if not rematchPlugin then
		return false
	end
	local src = rematchPlugin:GetScript(rematchTeamID)
	if not src then
		return false
	end
	local team = FightClubSavedTeams and FightClubSavedTeams[fcTeamID]
	local db = CopyTable(src:GetDB())
	db.name = (team and team.name) or db.name or fcTeamID
	if self.plugin:GetScript(fcTeamID) then
		self.plugin:RemoveScript(fcTeamID)
	end
	self.plugin:AddScript(fcTeamID, PBS:GetClass("Script"):New(db, self.plugin, fcTeamID))
	return true
end

--- After Rematch→FC migrate: copy Rematch-plugin script and/or note-fence script onto new FC key.
function ns.pbs:ImportForMigratedTeam(rematchTeamID, fcTeamID, rematchTeam)
	if not fcTeamID or not self:IsAvailable() then
		return false
	end
	local copied = self:CopyFromRematchPlugin(rematchTeamID, fcTeamID)
	-- Prefer Rematch SV notes if FC notes were already stripped empty during create.
	local team = FightClubSavedTeams and FightClubSavedTeams[fcTeamID]
	if team and (not team.notes or team.notes == "") and rematchTeam and type(rematchTeam.notes) == "string" then
		team.notes = rematchTeam.notes
	end
	local fromNotes = self:IngestScriptFromTeamNotes(fcTeamID)
	return copied or fromNotes
end

--- One-shot for teams already in FC: copy Rematch-plugin scripts onto matching FC teams by name,
--- then ingest any remaining note-fence scripts. Skips FC teams that already have a script.
--- Returns { copied, fromNotes, skipped, unmatched }.
function ns.pbs:SyncScriptsFromRematch()
	local stats = { copied = 0, fromNotes = 0, skipped = 0, unmatched = 0 }
	if not self:IsAvailable() then
		return stats
	end

	local PBS = getPBS()
	local rematchPlugin = PBS:GetPlugin("Rematch")
	local rematchTeams = rawget(_G, "Rematch5SavedTeams")

	if rematchPlugin and rematchPlugin.IterateScripts then
		for rematchID, script in rematchPlugin:IterateScripts() do
			local name
			local rematchTeam = type(rematchTeams) == "table" and rematchTeams[rematchID]
			if type(rematchTeam) == "table" and type(rematchTeam.name) == "string" then
				name = rematchTeam.name
			elseif script and script.GetName then
				name = script:GetName()
			end

			local fcID = name and ns.savedTeams:GetTeamIDByName(name)
			if not fcID then
				stats.unmatched = stats.unmatched + 1
			elseif self:HasScript(fcID) then
				stats.skipped = stats.skipped + 1
			elseif self:CopyFromRematchPlugin(rematchID, fcID) then
				stats.copied = stats.copied + 1
			else
				stats.unmatched = stats.unmatched + 1
			end
		end
	end

	if FightClubSavedTeams then
		for teamID in pairs(FightClubSavedTeams) do
			if type(teamID) == "string" and teamID:find("^team:") then
				if self:IngestScriptFromTeamNotes(teamID) then
					stats.fromNotes = stats.fromNotes + 1
				end
			end
		end
	end

	return stats
end

local function ensurePluginOrdered(PBS, pluginName)
	local db = PBS.db
	if not db or not db.profile then
		return
	end
	local orders = db.profile.pluginOrders
	if type(orders) ~= "table" then
		db.profile.pluginOrders = { pluginName }
		orders = db.profile.pluginOrders
	end
	local found = false
	for i = 1, #orders do
		if orders[i] == pluginName then
			found = true
			break
		end
	end
	if not found then
		-- Prefer Fight Club ahead of Rematch when both exist so Autobattle
		-- picks the FC-keyed script while an FC team is loaded.
		table.insert(orders, 1, pluginName)
	end
	local pm = PBS:GetModule("PluginManager", true)
	if pm and pm.RebuildPluginOrders then
		pm:RebuildPluginOrders()
	end
end

local function hydrateScripts(PBS, plugin)
	local scripts = PBS.db.global.scripts
	scripts[PLUGIN_NAME] = scripts[PLUGIN_NAME] or {}
	for key, db in pairs(scripts[PLUGIN_NAME]) do
		if not plugin:GetScript(key) then
			plugin:AddScript(key, PBS:GetClass("Script"):New(CopyTable(db), plugin, key))
		end
	end
end

local function syncScriptNames(plugin)
	if not plugin then
		return
	end
	for key, script in plugin:IterateScripts() do
		local team = FightClubSavedTeams and FightClubSavedTeams[key]
		if team and team.name and script:GetName() ~= team.name then
			script:SetName(team.name)
		end
	end
end

local function registerPlugin()
	if ns.pbs.plugin then
		return true
	end
	local PBS = getPBS()
	if not PBS or type(PBS.NewPlugin) ~= "function" then
		return false
	end

	local plugin = PBS:NewPlugin(PLUGIN_NAME, "AceEvent-3.0")
	ns.pbs.plugin = plugin

	-- NewPlugin may initialize immediately (PBS already enabled). Configure here
	-- instead of relying on OnInitialize, which can run before these assigns.
	plugin:SetPluginTitle("Fight Club")
	plugin:SetPluginNotes("Selects Autobattle scripts by the loaded Fight Club team. Autobattle itself stays owned by Pet Battle Scripts.")
	plugin:SetPluginIcon("Interface\\AddOns\\FightClub\\media\\icon")

	function plugin:GetCurrentKey()
		local teamID = ns.settings and ns.settings.currentTeamID
		if type(teamID) == "string" and teamID:find("^team:") and FightClubSavedTeams and FightClubSavedTeams[teamID] then
			return teamID
		end
		return nil
	end

	function plugin:GetTitleByKey(key)
		local team = FightClubSavedTeams and FightClubSavedTeams[key]
		return (team and team.name) or tostring(key)
	end

	function plugin:IterateKeys()
		return coroutine.wrap(function()
			if not FightClubSavedTeams then
				return
			end
			for teamID in pairs(FightClubSavedTeams) do
				if type(teamID) == "string" and teamID:find("^team:") then
					coroutine.yield(teamID)
				end
			end
		end)
	end

	function plugin:OnTooltipFormatting(tip, key)
		local team = FightClubSavedTeams and FightClubSavedTeams[key]
		if not team then
			tip:AddLine("No Fight Club team for this script.", 1, 0.2, 0.2)
			return
		end
		tip:AddLine(format("Team: %s", team.name or key), 0.2, 1, 0.2)
		for i = 1, 3 do
			local petID = team.pets and team.pets[i]
			local info = petID and ns.petInfo and ns.petInfo:Get(petID)
			if info and info.valid and info.icon and info.name then
				tip:AddLine(format("|T%s:20|t %s", info.icon, info.name))
			elseif not petID then
				tip:AddLine("Empty")
			else
				local special = ns.tags and ns.tags.IsSpecial and ns.tags:IsSpecial(petID)
				if special == "leveling" then
					tip:AddLine("Leveling")
				elseif special == "ignored" then
					tip:AddLine("Ignored")
				elseif special == "random" then
					tip:AddLine("Random")
				else
					tip:AddLine(tostring(petID))
				end
			end
		end
	end

	function plugin:OnEnable()
		ns.events:Register(plugin, "FIGHTCLUB_TEAM_DELETED", function(_, teamID)
			if teamID and self:GetScript(teamID) then
				self:RemoveScript(teamID)
			end
		end)
		ns.events:Register(plugin, "FIGHTCLUB_TEAMS_CHANGED", function()
			syncScriptNames(self)
		end)
		ns.events:Register(plugin, "FIGHTCLUB_TEAM_LOADED", function()
			syncScriptNames(self)
		end)
	end

	function plugin:OnDisable()
		ns.events:Unregister(plugin, "FIGHTCLUB_TEAM_DELETED")
		ns.events:Unregister(plugin, "FIGHTCLUB_TEAMS_CHANGED")
		ns.events:Unregister(plugin, "FIGHTCLUB_TEAM_LOADED")
	end

	-- Late registration: InitPlugins already ran without FightClub, so seed scripts
	-- from SavedVariables and put us in the director plugin order.
	hydrateScripts(PBS, plugin)
	ensurePluginOrdered(PBS, PLUGIN_NAME)

	-- Sweep orphaned scripts once saved teams are loaded (this can run before
	-- Fight Club's SavedVariables when Pet Battle Scripts loads first).
	if IsLoggedIn() then
		ns.pbs:RemoveOrphanScripts()
	else
		local sweeper = {}
		ns.events:Register(sweeper, "PLAYER_LOGIN", function()
			ns.events:Unregister(sweeper, "PLAYER_LOGIN")
			ns.pbs:RemoveOrphanScripts()
		end)
	end

	plugin:EnableWithAddon("FightClub")
	-- Do NOT call PluginManager:LoadPlugins() here. That drains PBS's whole
	-- enable queue and can Enable the Rematch plugin before Rematch has
	-- registered TeamMenu → assert "Menu definition doesn't exist for TeamMenu".
	-- Enable only the Fight Club plugin on the next frame (FightClub is already loaded).
	C_Timer.After(0, function()
		if not plugin or plugin:IsEnabled() then
			return
		end
		local disabled = PBS.db and PBS.db.profile and PBS.db.profile.pluginDisabled
		if disabled and disabled[PLUGIN_NAME] then
			return
		end
		plugin:Enable()
	end)

	return true
end

local function tryRegister()
	if registerPlugin() then
		ns.events:Unregister(ns.pbs, "ADDON_LOADED")
		ns.events:Unregister(ns.pbs, "PLAYER_LOGIN")
		return true
	end
	return false
end

-- Prefer PLAYER_LOGIN so Rematch menus (and PBS) are past their own init.
-- Still listen for late PBS loads.
if not tryRegister() then
	ns.events:Register(ns.pbs, "ADDON_LOADED", function(_, name)
		if name == "tdBattlePetScript" then
			tryRegister()
		end
	end)
	ns.events:Register(ns.pbs, "PLAYER_LOGIN", function()
		tryRegister()
	end)
end
