local _, ns = ...
local C = ns.constants

ns.rematchMigrate = {}

local function chat(msg)
	print(C.CHAT_PREFIX .. " " .. msg)
end

local function tableHasEntries(t)
	if type(t) ~= "table" then
		return false
	end
	if #t > 0 then
		return true
	end
	for _ in pairs(t) do
		return true
	end
	return false
end

local function rematchHasTeams()
	-- Prefer live Rematch API when the addon is loaded (metatable-backed).
	if rematch and rematch.savedTeams and rematch.savedTeams.GetNumTeams then
		local ok, count = pcall(rematch.savedTeams.GetNumTeams, rematch.savedTeams)
		if ok and type(count) == "number" and count > 0 then
			return true
		end
	end
	if type(Rematch5SavedTeams) ~= "table" then
		return false
	end
	for teamID, team in pairs(Rematch5SavedTeams) do
		if type(teamID) == "string" and teamID:find("^team:") and type(team) == "table" then
			return true
		end
	end
	return false
end

local function rematchHasQueue()
	-- Live Rematch settings (metatable reads Rematch5Settings).
	if rematch and rematch.settings then
		local q = rematch.settings.LevelingQueue
		if tableHasEntries(q) then
			return true
		end
	end
	local settings = Rematch5Settings
	if type(settings) ~= "table" then
		return false
	end
	return tableHasEntries(settings.LevelingQueue)
end

function ns.rematchMigrate:HasRematchData()
	return rematchHasTeams() or rematchHasQueue()
end

function ns.rematchMigrate:GetRematchDataSummary()
	local teams, queue = 0, 0
	if rematch and rematch.savedTeams and rematch.savedTeams.GetNumTeams then
		local ok, count = pcall(rematch.savedTeams.GetNumTeams, rematch.savedTeams)
		if ok and type(count) == "number" then
			teams = count
		end
	elseif type(Rematch5SavedTeams) == "table" then
		for teamID, team in pairs(Rematch5SavedTeams) do
			if type(teamID) == "string" and teamID:find("^team:") and type(team) == "table" then
				teams = teams + 1
			end
		end
	end
	local q = (rematch and rematch.settings and rematch.settings.LevelingQueue)
		or (Rematch5Settings and Rematch5Settings.LevelingQueue)
	if type(q) == "table" then
		queue = #q
		if queue == 0 then
			for _ in pairs(q) do
				queue = queue + 1
			end
		end
	end
	return teams, queue
end

local function isRematchAddonLoaded()
	if C_AddOns and C_AddOns.IsAddOnLoaded then
		return C_AddOns.IsAddOnLoaded("Rematch")
	end
	return IsAddOnLoaded and IsAddOnLoaded("Rematch")
end

local function isRematchAddonEnabled()
	local player = UnitName and UnitName("player")
	if C_AddOns and C_AddOns.GetAddOnEnableState then
		-- Try both signatures used across builds: (name) and (character, name).
		local state = C_AddOns.GetAddOnEnableState("Rematch")
		if type(state) ~= "number" and player then
			state = C_AddOns.GetAddOnEnableState(player, "Rematch")
		end
		if type(state) == "number" then
			return state > 0
		end
	end
	if GetAddOnEnableState then
		return GetAddOnEnableState(nil, "Rematch") > 0
			or (player and GetAddOnEnableState(player, "Rematch") > 0)
	end
	return false
end

-- Rematch SavedVariables only exist in memory when Rematch is enabled and loaded.
-- Fight Club never enables/loads Rematch itself (that hung login with Rematch plugins).
function ns.rematchMigrate:EnsureRematchDataLoaded(opts)
	opts = opts or {}
	-- Drop sticky pending flags from older builds.
	ns.settings.rematchImportPendingReload = false
	ns.settings.rematchImportDisableAfter = false
	ns.settings.rematchImportQueueOnly = false

	if self:HasRematchData() then
		return true
	end

	local what = opts.queueOnly and "leveling queue" or "teams/queue"
	if isRematchAddonLoaded() then
		chat("Rematch is loaded, but no " .. what .. " were found in its saved variables.")
		return false
	end

	StaticPopup_Show(opts.queueOnly and "FIGHTCLUB_REMATCH_NEEDED_QUEUE" or "FIGHTCLUB_REMATCH_NEEDED")
	chat(
		"Enable Rematch (Esc > AddOns), /reload, then run Import again while both addons are loaded. "
			.. "Or paste a Rematch export string."
	)
	return false
end

function ns.rematchMigrate:FinishPendingRematchImport()
	-- Older builds set a pending-reload flag; always clear it — we no longer auto-import on login.
	ns.settings.rematchImportPendingReload = false
	ns.settings.rematchImportDisableAfter = false
	ns.settings.rematchImportQueueOnly = false
	return false
end

function ns.rematchMigrate:ResetMigrationFlag()
	ns.settings.rematchMigrationDone = false
	ns.settings.rematchMigrationDontAsk = false
end

function ns.rematchMigrate:ClearTeams()
	wipe(FightClubSavedTeams)
	if ns.pbs and ns.pbs.RemoveOrphanScripts then
		ns.pbs:RemoveOrphanScripts()
	end
	-- Keep builtins; remove user groups.
	local keep = {
		["group:favorites"] = true,
		["group:none"] = true,
	}
	for groupID in pairs(FightClubSavedGroups) do
		if not keep[groupID] then
			FightClubSavedGroups[groupID] = nil
		end
	end
	ns.settings.GroupOrder = { "group:favorites", "group:none" }
	ns.settings.currentTeamID = nil
	wipe(FightClubSavedTargets)
	ns.savedGroups:EnsureDefaults()
	ns.savedGroups:Update()
	self:ResetMigrationFlag()
	ns.events:Fire("FIGHTCLUB_TEAMS_CHANGED")
	if ns.panels.teams and ns.panels.teams.Refresh then
		ns.panels.teams:Refresh()
	end
	if ns.panels.targets and ns.panels.targets.Refresh then
		ns.panels.targets:Refresh()
	end
	chat("Teams and groups cleared. Migration will ask again on next reload if Rematch data is present.")
end

function ns.rematchMigrate:ClearQueue()
	ns.queue:Empty()
	if ns.panels.queue and ns.panels.queue.RefreshSidePane then
		ns.panels.queue:RefreshSidePane()
	end
	chat("Leveling queue cleared.")
end

local mapRematchGroupID

local function normalizeRematchPet(petID)
	if petID == 0 or petID == "0" or petID == "leveling" then
		return 0
	end
	if petID == "ignored" then
		return "ignored"
	end
	if type(petID) == "string" and petID:match("^random:") then
		return petID
	end
	return petID
end

local function copyGroupPreferences(rematchGroupID, fcGroupID)
	local source = Rematch5SavedGroups and Rematch5SavedGroups[rematchGroupID]
	local dest = fcGroupID and ns.savedGroups[fcGroupID]
	if dest and type(source) == "table" and type(source.preferences) == "table" and next(source.preferences)
		and not (type(dest.preferences) == "table" and next(dest.preferences)) then
		dest.preferences = CopyTable(source.preferences)
	end
end

local function mapRematchGroup(groupID, name, overwrite, groupMap)
	if groupMap[groupID] then
		return groupMap[groupID]
	end
	local fcGroupID = mapRematchGroupID(groupID, name, overwrite, groupMap)
	copyGroupPreferences(groupID, fcGroupID)
	return fcGroupID
end

function mapRematchGroupID(groupID, name, overwrite, groupMap)
	if groupID == "group:favorites" or (name and name:lower():find("favorite")) then
		groupMap[groupID] = "group:favorites"
		return "group:favorites"
	end
	if groupID == "group:none" or (name and name:lower():find("ungrouped")) then
		groupMap[groupID] = "group:none"
		return "group:none"
	end
	local existing = name and ns.savedGroups:GetGroupIDByName(name)
	if existing and overwrite then
		groupMap[groupID] = existing
		return existing
	end
	local newID = ns.savedGroups:Create(name or "Imported Group")
	groupMap[groupID] = newID
	return newID
end

-- conflictMode: "overwrite" | "skip" | "both"
local function importRematchTeamRecord(team, fcGroupID, conflictMode, groupMap, withWinRecords)
	if type(team) ~= "table" or type(team.name) ~= "string" then
		return nil, "bad"
	end
	conflictMode = conflictMode or "both"
	ns.savedTeams:EmptySideline()
	local sideline = ns.savedTeams:GetSideline()
	sideline.name = team.name
	sideline.notes = type(team.notes) == "string" and team.notes or nil
	if type(team.preferences) == "table" then
		sideline.preferences = CopyTable(team.preferences)
	end
	if withWinRecords and type(team.winrecord) == "table" then
		sideline.winrecord = CopyTable(team.winrecord)
	end
	sideline.favorite = team.favorite and true or nil
	if sideline.favorite then
		local home = team.homeID and groupMap and groupMap[team.homeID]
		sideline.homeID = home or "group:none"
		sideline.groupID = "group:none"
	else
		sideline.groupID = fcGroupID or "group:none"
		sideline.homeID = nil
	end

	local exclude = {}
	for slot = 1, 3 do
		local rematchTag = team.tags and team.tags[slot]
		local petID = normalizeRematchPet(team.pets and team.pets[slot])
		local a1, a2, a3 = 0, 0, 0
		local fcTag
		if rematchTag and rematchTag ~= "" then
			petID, fcTag, a1, a2, a3 = ns.rematchTags:Decode(rematchTag, exclude)
		elseif petID == 0 then
			fcTag = "ZL"
		elseif petID == "ignored" then
			fcTag = "ZI"
		elseif type(petID) == "string" and petID:match("^random:") then
			local t = petID:match("^random:(%d+)$") or "0"
			fcTag = "ZR:" .. t
		else
			fcTag = ns.tags:Create(petID)
			a1, a2, a3 = ns.tags:GetAbilities(fcTag)
		end
		sideline.pets[slot] = petID
		sideline.tags[slot] = fcTag
		sideline.abilities[slot] = { a1 or 0, a2 or 0, a3 or 0 }
	end

	if type(team.targets) == "table" and #team.targets > 0 then
		sideline.targets = {}
		for i = 1, #team.targets do
			local npcID = team.targets[i]
			if type(npcID) == "string" then
				npcID = tonumber(npcID:match("(%d+)$")) or tonumber(npcID, 32)
			end
			if type(npcID) == "number" then
				sideline.targets[#sideline.targets + 1] = npcID
			end
		end
		if #sideline.targets == 0 then
			sideline.targets = nil
		end
	end

	local existing = ns.savedTeams:GetTeamIDByName(sideline.name)
	if existing then
		if conflictMode == "skip" then
			return nil, "skipped"
		end
		if conflictMode == "overwrite" then
			return ns.savedTeams:CommitSideline(existing), "overwritten"
		end
		sideline.name = ns.savedTeams:MakeUniqueName(sideline.name)
		return ns.savedTeams:Create(sideline), "renamed"
	end
	return ns.savedTeams:Create(sideline), "created"
end

function ns.rematchMigrate:CountRematchConflicts()
	local conflicts = 0
	if type(Rematch5SavedTeams) ~= "table" then
		return 0
	end
	for teamID, team in pairs(Rematch5SavedTeams) do
		if type(teamID) == "string" and teamID:find("^team:") and type(team) == "table" and type(team.name) == "string" then
			if ns.savedTeams:GetTeamIDByName(team.name) then
				conflicts = conflicts + 1
			end
		end
	end
	return conflicts
end

function ns.rematchMigrate:ImportQueueFromRematch()
	return self:ImportFromRematch({ queueOnly = true })
end

--- Copy Autobattle scripts from Pet Battle Scripts' Rematch plugin onto existing FC teams (by name).
--- Does not re-import teams. Requires tdBattlePetScript. Rematch can stay disabled — scripts live in PBS.
function ns.rematchMigrate:ImportScriptsFromRematch()
	if not (ns.pbs and ns.pbs.IsAvailable and ns.pbs:IsAvailable()) then
		chat("Pet Battle Scripts (tdBattlePetScript) must be enabled to import Autobattle scripts.")
		return nil
	end
	local stats = ns.pbs:SyncScriptsFromRematch()
	chat(format(
		"Scripts synced from Pet Battle Scripts / Rematch: %d copied, %d from notes, %d already had a script, %d unmatched.",
		stats.copied or 0,
		stats.fromNotes or 0,
		stats.skipped or 0,
		stats.unmatched or 0
	))
	if (stats.copied or 0) == 0 and (stats.fromNotes or 0) == 0 and (stats.skipped or 0) == 0 then
		chat("No Rematch-plugin scripts found in Pet Battle Scripts, or no Fight Club team names matched.")
	end
	if ns.panels.teams and ns.panels.teams.Refresh then
		ns.panels.teams:Refresh()
	end
	return stats
end

function ns.rematchMigrate:ImportFromRematch(opts)
	opts = opts or {}
	local queueOnly = not not opts.queueOnly
	local conflictMode = opts.conflictMode or (opts.overwrite and "overwrite" or "both")
	local overwriteGroups = conflictMode == "overwrite"
	if not self:EnsureRematchDataLoaded({ queueOnly = queueOnly }) then
		return nil
	end

	-- Win/loss records come along unless the caller (or the saved choice) says no.
	local withWinRecords = opts.winRecords
	if withWinRecords == nil then
		withWinRecords = ns.settings.rematchImportWinRecords ~= false
	end
	local groupMap = {}
	local importedGroups, importedTeams, importedQueue = 0, 0, 0
	local skipped, overwritten, renamed = 0, 0, 0
	local scriptsCopied = 0
	local teamIDs = {}

	if not queueOnly then
		-- Groups first (preserve Rematch GroupOrder when present).
		local order = Rematch5Settings and Rematch5Settings.GroupOrder
		if type(Rematch5SavedGroups) == "table" then
			local function importOneGroup(groupID, group)
				if type(group) ~= "table" then
					return
				end
				if groupID == "group:favorites" or groupID == "group:none" then
					groupMap[groupID] = groupID
					return
				end
				local fcID = mapRematchGroup(groupID, group.name, overwriteGroups, groupMap)
				if fcID and fcID ~= "group:favorites" and fcID ~= "group:none" then
					importedGroups = importedGroups + 1
				end
			end
			if type(order) == "table" then
				for _, groupID in ipairs(order) do
					importOneGroup(groupID, Rematch5SavedGroups[groupID])
				end
			end
			for groupID, group in pairs(Rematch5SavedGroups) do
				if not groupMap[groupID] then
					importOneGroup(groupID, group)
				end
			end
		end

		if type(Rematch5SavedTeams) == "table" then
			for teamID, team in pairs(Rematch5SavedTeams) do
				if type(teamID) == "string" and teamID:find("^team:") and type(team) == "table" then
					local rematchGroup = team.groupID or "group:none"
					local fcGroup = groupMap[rematchGroup]
					if not fcGroup then
						local g = Rematch5SavedGroups and Rematch5SavedGroups[rematchGroup]
						fcGroup = mapRematchGroup(rematchGroup, g and g.name, overwriteGroups, groupMap)
					end
					if team.favorite then
						if team.homeID and not groupMap[team.homeID] then
							local g = Rematch5SavedGroups and Rematch5SavedGroups[team.homeID]
							mapRematchGroup(team.homeID, g and g.name, overwriteGroups, groupMap)
						end
					end
					local newID, status = importRematchTeamRecord(team, fcGroup, conflictMode, groupMap, withWinRecords)
					if status == "skipped" then
						skipped = skipped + 1
					elseif status == "overwritten" then
						overwritten = overwritten + 1
						importedTeams = importedTeams + 1
						if newID then
							teamIDs[#teamIDs + 1] = newID
						end
					elseif status == "renamed" then
						renamed = renamed + 1
						importedTeams = importedTeams + 1
						if newID then
							teamIDs[#teamIDs + 1] = newID
						end
					elseif status == "created" then
						importedTeams = importedTeams + 1
						if newID then
							teamIDs[#teamIDs + 1] = newID
						end
					end
					if newID and status ~= "skipped" and status ~= "bad" then
						if ns.pbs and ns.pbs:IsAvailable() and ns.pbs.ImportForMigratedTeam then
							if ns.pbs:ImportForMigratedTeam(teamID, newID, team) then
								scriptsCopied = scriptsCopied + 1
							end
						elseif ns.pbs and ns.pbs.ExtractScriptFromNotes then
							-- No PBS: still strip Rematch script fences from stored notes.
							local fcTeam = FightClubSavedTeams[newID]
							if fcTeam and type(fcTeam.notes) == "string" then
								local _, cleaned = ns.pbs.ExtractScriptFromNotes(fcTeam.notes)
								fcTeam.notes = cleaned
							end
						end
					end
				end
			end
		end
	end

	if rematchHasQueue() then
		local queue = (rematch and rematch.settings and rematch.settings.LevelingQueue)
			or (Rematch5Settings and Rematch5Settings.LevelingQueue)
			or {}
		local exclude = {}
		for _, entry in ipairs(queue) do
			local petID = entry and entry.petID
			local tag = entry and entry.petTag
			if tag and tag ~= "" then
				petID = ns.rematchTags:Decode(tag, exclude) or petID
			end
			if type(petID) == "string" and ns.queue:AddPetID(petID) then
				importedQueue = importedQueue + 1
			end
		end
	elseif queueOnly then
		chat("No Rematch leveling queue found to import.")
		return nil
	end

	-- Team pets join the queue after Rematch's own leveling queue is copied,
	-- so a pet already added by that copy is not added again.
	local queuedFromTeams = 0
	if not queueOnly and ns.queue and ns.queue.AddPetsFromImportedTeams then
		queuedFromTeams = ns.queue:AddPetsFromImportedTeams(teamIDs)
	end

	if not queueOnly then
		-- Rematch default leveling preferences, when Fight Club has none of its own.
		local rematchDefaults = Rematch5Settings and Rematch5Settings.DefaultPreferences
		if type(rematchDefaults) == "table" and next(rematchDefaults) and ns.preferences
			and not ns.preferences:IsUsed(ns.preferences:GetDefault()) then
			ns.settings.DefaultPreferences = CopyTable(rematchDefaults)
		end
		if not withWinRecords then
			-- Chose not to import them: don't ask again later.
			ns.settings.winRecordImportDontAsk = true
		end
		ns.savedGroups:Update()
		ns.events:Fire("FIGHTCLUB_TEAMS_CHANGED")
		ns.events:Fire("FIGHTCLUB_PREFERENCES_CHANGED")
		ns.settings.rematchMigrationDone = true
	end

	if ns.panels.teams and ns.panels.teams.Refresh then
		ns.panels.teams:Refresh()
	end
	if ns.panels.queue and ns.panels.queue.RefreshSidePane then
		ns.panels.queue:RefreshSidePane()
	end
	if ns.panels.targets and ns.panels.targets.Refresh then
		ns.panels.targets:Refresh()
	end

	if queueOnly then
		chat(format("Imported %d pets from Rematch leveling queue.", importedQueue))
	else
		chat(format(
			"Imported from Rematch: %d teams (%d overwritten, %d renamed, %d kept FC), %d groups, %d queue pets, %d scripts copied. (Autobattle still runs via Pet Battle Scripts.)",
			importedTeams,
			overwritten,
			renamed,
			skipped,
			importedGroups,
			importedQueue,
			scriptsCopied
		))
	end
	local result = {
		teams = importedTeams,
		groups = importedGroups,
		queue = importedQueue,
		skipped = skipped,
		overwritten = overwritten,
		renamed = renamed,
		scriptsCopied = scriptsCopied,
		queuedFromTeams = queuedFromTeams,
		teamIDs = teamIDs,
	}
	if not queueOnly then
		self:PromptTargetPreferenceConflicts(teamIDs)
	end
	return result
end

-- After import: imported teams may be linked to targets that still prefer an older FC team.
function ns.rematchMigrate:CollectTargetPreferenceConflicts(teamIDs)
	local conflicts = {}
	if type(teamIDs) ~= "table" then
		return conflicts
	end
	-- Ensure reverse index is current.
	if ns.savedTargets and ns.savedTargets.Update then
		ns.savedTargets:Update()
	end
	local seenNpc = {}
	for i = 1, #teamIDs do
		local teamID = teamIDs[i]
		local team = teamID and ns.savedTeams[teamID]
		if team and type(team.targets) == "table" then
			for t = 1, #team.targets do
				local npcID = team.targets[t]
				if type(npcID) == "number" and not seenNpc[npcID] then
					local preferred = ns.savedTargets:GetPreferredTeamID(npcID)
					if preferred and preferred ~= teamID and ns.savedTeams[preferred] then
						seenNpc[npcID] = true
						conflicts[#conflicts + 1] = {
							npcID = npcID,
							importedTeamID = teamID,
							preferredTeamID = preferred,
							importedName = team.name or teamID,
							preferredName = ns.savedTeams[preferred].name or preferred,
							targetName = (ns.targetInfo and ns.targetInfo.GetNpcName and ns.targetInfo:GetNpcName(npcID))
								or tostring(npcID),
						}
					end
				end
			end
		end
	end
	return conflicts
end

function ns.rematchMigrate:PreferImportedOnTargets(conflicts)
	if type(conflicts) ~= "table" then
		return 0
	end
	local count = 0
	for i = 1, #conflicts do
		local c = conflicts[i]
		if c and c.npcID and c.importedTeamID then
			ns.savedTargets:PreferTeam(c.npcID, c.importedTeamID)
			count = count + 1
		end
	end
	if ns.panels.targets and ns.panels.targets.Refresh then
		ns.panels.targets:Refresh()
	end
	return count
end

function ns.rematchMigrate:PromptTargetPreferenceConflicts(teamIDs)
	local conflicts = self:CollectTargetPreferenceConflicts(teamIDs)
	if #conflicts == 0 then
		return
	end

	-- Always log examples so the issue is visible even if the dialog is dismissed.
	local maxChat = math.min(5, #conflicts)
	chat(format(
		"Warning: %d target(s) already preferred a different Fight Club team after import.",
		#conflicts
	))
	for i = 1, maxChat do
		local c = conflicts[i]
		chat(format(
			"  %s → preferred \"%s\", imported \"%s\"",
			c.targetName or tostring(c.npcID),
			c.preferredName or "?",
			c.importedName or "?"
		))
	end
	if #conflicts > maxChat then
		chat(format("  …and %d more.", #conflicts - maxChat))
	end

	local frame = CreateFrame("Frame", "FightClubTargetPreferDialog", UIParent, "BackdropTemplate")
	frame:SetSize(480, 220)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true,
		tileSize = 32,
		edgeSize = 32,
		insets = { left = 8, right = 8, top = 8, bottom = 8 },
	})
	frame:EnableMouse(true)
	tinsert(UISpecialFrames, "FightClubTargetPreferDialog")

	frame.Title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	frame.Title:SetPoint("TOP", 0, -16)
	frame.Title:SetText("Target Preferences")

	local example = conflicts[1]
	local exampleText = ""
	if example then
		exampleText = format(
			"\n\nExample: %s currently prefers \"%s\" over imported \"%s\".",
			example.targetName or "target",
			example.preferredName or "?",
			example.importedName or "?"
		)
	end

	frame.Text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	frame.Text:SetPoint("TOPLEFT", 24, -44)
	frame.Text:SetPoint("TOPRIGHT", -24, -44)
	frame.Text:SetJustifyH("LEFT")
	frame.Text:SetText(format(
		"%d target(s) already had a preferred Fight Club team.%s\n\nMake the imported teams preferred on those targets?",
		#conflicts,
		exampleText
	))

	local function makeBtn(text, width, onClick)
		local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		button:SetSize(width, 24)
		button:SetText(text)
		button:SetScript("OnClick", onClick)
		return button
	end

	local prefer = makeBtn("Prefer Imported", 140, function()
		frame:Hide()
		local n = ns.rematchMigrate:PreferImportedOnTargets(conflicts)
		chat(format("Preferred imported teams on %d target(s).", n))
	end)
	prefer:SetPoint("BOTTOMLEFT", 24, 24)

	local keep = makeBtn("Keep Current", 120, function()
		frame:Hide()
		chat("Kept existing target preferences. Use Targets tab to reorder if needed.")
	end)
	keep:SetPoint("LEFT", prefer, "RIGHT", 8, 0)

	frame:Show()
end

-- Ask how to resolve same-named teams, then run callback(conflictMode).
function ns.rematchMigrate:PromptConflictMode(conflictCount, onChoose, onCancel)
	if type(onChoose) ~= "function" then
		return
	end
	if not conflictCount or conflictCount < 1 then
		onChoose("both")
		return
	end

	local frame = CreateFrame("Frame", "FightClubImportConflictDialog", UIParent, "BackdropTemplate")
	frame:SetSize(540, 210)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	if ns.ink and ns.ink.StyleDialogFrame then
		ns.ink:StyleDialogFrame(frame)
	else
		frame:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8",
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		frame:SetBackdropColor(0.10, 0.09, 0.07, 1)
	end
	frame:EnableMouse(true)
	tinsert(UISpecialFrames, "FightClubImportConflictDialog")

	frame.Title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	frame.Title:SetPoint("TOP", 0, -16)
	frame.Title:SetText("Duplicate Teams Found")

	frame.Text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	frame.Text:SetPoint("TOPLEFT", 24, -44)
	frame.Text:SetPoint("TOPRIGHT", -24, -44)
	frame.Text:SetJustifyH("LEFT")
	frame.Text:SetText(format(
		"%d team name(s) already exist in Fight Club.\n\nWhich data should win for those duplicates?",
		conflictCount
	))

	local chose = false
	local function makeBtn(text, width, mode)
		local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		button:SetSize(width, 24)
		button:SetText(text)
		button:SetScript("OnClick", function()
			chose = true
			frame:Hide()
			onChoose(mode)
		end)
		return button
	end

	-- Keep FC = skip Rematch copy; Use Rematch = overwrite; Keep Both = rename import.
	local keepFC = makeBtn("Keep Fight Club", 130, "skip")
	keepFC:SetPoint("BOTTOMLEFT", 20, 24)
	local useRematch = makeBtn("Use Rematch", 110, "overwrite")
	useRematch:SetPoint("LEFT", keepFC, "RIGHT", 6, 0)
	local keepBoth = makeBtn("Keep Both", 100, "both")
	keepBoth:SetPoint("LEFT", useRematch, "RIGHT", 6, 0)
	local cancel = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	cancel:SetSize(80, 24)
	cancel:SetText("Cancel")
	cancel:SetScript("OnClick", function()
		frame:Hide()
	end)
	cancel:SetPoint("LEFT", keepBoth, "RIGHT", 6, 0)

	frame:SetScript("OnHide", function()
		if not chose and type(onCancel) == "function" then
			onCancel()
		end
	end)

	frame:Show()
end

--[[ UI: Import paste dialog + Export copy dialog (separate frames) ]]

local importDialog
local exportDialog

local function styleInkDialog(frame)
	if ns.ink and ns.ink.StyleDialogFrame then
		ns.ink:StyleDialogFrame(frame)
	else
		frame:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8",
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		frame:SetBackdropColor(0.10, 0.09, 0.07, 1)
	end
end

local function makeEditWell(parent, topOffset, bottomOffset)
	local well = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	well:SetPoint("TOPLEFT", 20, topOffset or -70)
	well:SetPoint("BOTTOMRIGHT", -40, bottomOffset or 110)
	well:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
		insets = { left = 1, right = 1, top = 1, bottom = 1 },
	})
	well:SetBackdropColor(0.05, 0.05, 0.06, 1)
	well:SetBackdropBorderColor(0.04, 0.04, 0.04, 1)
	well:EnableMouse(true)

	local scroll = CreateFrame("ScrollFrame", nil, well, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 6, -6)
	scroll:SetPoint("BOTTOMRIGHT", -6, 6)
	scroll:EnableMouse(true)

	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetFontObject(ChatFontNormal)
	edit:SetWidth(480)
	edit:SetAutoFocus(false)
	edit:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	scroll:SetScrollChild(edit)

	local function focusEdit()
		edit:SetFocus()
	end

	-- EditBoxes can't report their text height, so measure it with a hidden
	-- FontString in the same font and width.
	local measure = well:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
	measure:SetJustifyH("LEFT")
	measure:SetWordWrap(true)
	measure:SetNonSpaceWrap(true)
	measure:Hide()

	local function sizeEditToWell()
		local scrollH = scroll:GetHeight() or 0
		local scrollW = scroll:GetWidth() or 480
		if scrollW > 0 then
			edit:SetWidth(scrollW)
			measure:SetWidth(scrollW)
		end
		measure:SetText(edit:GetText() or "")
		local textH = measure:GetStringHeight() or 0
		edit:SetHeight(math.max(scrollH, textH + 8, 40))
	end

	well:SetScript("OnMouseDown", focusEdit)
	scroll:SetScript("OnMouseDown", focusEdit)
	scroll:SetScript("OnSizeChanged", sizeEditToWell)
	edit:SetScript("OnTextChanged", sizeEditToWell)
	edit:SetScript("OnEditFocusGained", sizeEditToWell)
	C_Timer.After(0, sizeEditToWell)

	return well, scroll, edit, sizeEditToWell
end

local function groupDisplayName(groupID)
	groupID = groupID or "group:none"
	local group = ns.savedGroups and ns.savedGroups[groupID]
	return (group and group.name) or (groupID == "group:none" and "Ungrouped") or groupID
end

local function refreshImportGroupButton()
	if not importDialog or not importDialog.Group then
		return
	end
	importDialog.Group:SetText(groupDisplayName(importDialog.selectedGroupID))
end

local function selectImportedGroup(groupID)
	if not importDialog then
		return
	end
	importDialog.selectedGroupID = groupID or "group:none"
	refreshImportGroupButton()
end

-- Same name prompt and Create rules as Teams → New Group.
local importGroupPrompt

local function ensureImportGroupPrompt()
	if importGroupPrompt then
		return importGroupPrompt
	end
	local prompt = CreateFrame("Frame", "FightClubImportGroupPrompt", UIParent, "BackdropTemplate")
	prompt:SetSize(280, 110)
	prompt:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	prompt:SetFrameStrata("FULLSCREEN_DIALOG")
	prompt:SetFrameLevel(120)
	prompt:EnableMouse(true)
	styleInkDialog(prompt)
	prompt:Hide()
	tinsert(UISpecialFrames, "FightClubImportGroupPrompt")
	prompt.Title = prompt:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	prompt.Title:SetPoint("TOP", 0, -16)
	prompt.Title:SetText("New Group")
	prompt.Edit = CreateFrame("EditBox", nil, prompt, "InputBoxTemplate")
	prompt.Edit:SetAutoFocus(false)
	prompt.Edit:SetSize(220, 20)
	prompt.Edit:SetPoint("TOP", prompt.Title, "BOTTOM", 0, -12)
	prompt.Edit:SetScript("OnEnterPressed", function()
		prompt.OK:Click()
	end)
	prompt.Edit:SetScript("OnEscapePressed", function()
		prompt:Hide()
	end)
	prompt.OK = CreateFrame("Button", nil, prompt, "UIPanelButtonTemplate")
	prompt.OK:SetSize(80, 22)
	prompt.OK:SetPoint("BOTTOMRIGHT", prompt, "BOTTOM", -6, 16)
	prompt.OK:SetText("OK")
	prompt.OK:SetScript("OnClick", function()
		local text = prompt.Edit:GetText() or ""
		local cb = prompt.onAccept
		prompt:Hide()
		if cb then
			cb(text)
		end
	end)
	prompt.Cancel = CreateFrame("Button", nil, prompt, "UIPanelButtonTemplate")
	prompt.Cancel:SetSize(80, 22)
	prompt.Cancel:SetPoint("BOTTOMLEFT", prompt, "BOTTOM", 6, 16)
	prompt.Cancel:SetText("Cancel")
	prompt.Cancel:SetScript("OnClick", function()
		prompt:Hide()
	end)
	importGroupPrompt = prompt
	return prompt
end

local function promptNewImportGroup()
	if not importDialog or importDialog.importBusy then
		return
	end
	local function acceptName(text)
		-- savedGroups:Create trims the name and uses "New Group" when it is empty.
		local groupID = ns.savedGroups:Create(text)
		selectImportedGroup(groupID)
		if ns.panels.teams and ns.panels.teams.Refresh then
			ns.panels.teams:Refresh()
		end
	end
	local teamsPanel = ns.panels and ns.panels.teams
	if teamsPanel and teamsPanel.PromptText and teamsPanel.prompt then
		teamsPanel:PromptText("New Group", "New Group", acceptName)
		return
	end
	local prompt = ensureImportGroupPrompt()
	prompt.Title:SetText("New Group")
	prompt.Edit:SetText("New Group")
	prompt.onAccept = acceptName
	prompt:SetParent(UIParent)
	prompt:SetFrameStrata("FULLSCREEN_DIALOG")
	prompt:SetFrameLevel(120)
	prompt:ClearAllPoints()
	prompt:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	prompt:Show()
	prompt:Raise()
	prompt.Edit:SetFocus()
	prompt.Edit:HighlightText()
end

local function openImportGroupPicker(anchor)
	if not importDialog or importDialog.importBusy then
		return
	end
	ns.savedGroups:EnsureDefaults()
	local menu = { { text = "Save imported teams to", isTitle = true } }
	local order = ns.savedGroups:GetOrder()
	for _, groupID in ipairs(order) do
		if groupID ~= "group:favorites" then
			local group = ns.savedGroups[groupID]
			if group then
				local id = groupID
				menu[#menu + 1] = {
					text = group.name or groupID,
					checked = (importDialog.selectedGroupID or "group:none") == id,
					func = function()
						selectImportedGroup(id)
					end,
				}
			end
		end
	end
	menu[#menu + 1] = {
		text = "New Group",
		func = function()
			promptNewImportGroup()
		end,
	}
	menu[#menu + 1] = { text = "Cancel" }
	ns.menu:Show(menu, anchor)
end

local function ensureImportDialog()
	if importDialog then
		return importDialog
	end
	local dialog = CreateFrame("Frame", "FightClubImportDialog", UIParent, "BackdropTemplate")
	importDialog = dialog
	dialog:SetSize(560, 450)
	dialog:SetPoint("CENTER")
	dialog:SetFrameStrata("DIALOG")
	styleInkDialog(dialog)
	dialog:EnableMouse(true)
	dialog:SetMovable(true)
	dialog:RegisterForDrag("LeftButton")
	dialog:SetScript("OnDragStart", dialog.StartMoving)
	dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)
	tinsert(UISpecialFrames, "FightClubImportDialog")

	dialog.Title = dialog:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	dialog.Title:SetPoint("TOP", 0, -16)
	dialog.Title:SetText("Import Teams")

	dialog.Hint = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	dialog.Hint:SetPoint("TOPLEFT", 24, -42)
	dialog.Hint:SetPoint("TOPRIGHT", -24, -42)
	dialog.Hint:SetJustifyH("LEFT")
	dialog.Hint:SetText("Paste a Xu-Fu, Fight Club, or Rematch Team. Choose a group then click Import.")

	dialog.GroupLabel = dialog:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	dialog.GroupLabel:SetPoint("TOPLEFT", 24, -68)
	dialog.GroupLabel:SetText("Group")

	dialog.Group = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
	dialog.Group:SetSize(180, 22)
	dialog.Group:SetPoint("LEFT", dialog.GroupLabel, "RIGHT", 8, 0)
	dialog.Group:SetText("Ungrouped")
	dialog.Group:SetScript("OnClick", function(self)
		openImportGroupPicker(self)
	end)

	dialog.NewGroup = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
	dialog.NewGroup:SetSize(90, 22)
	dialog.NewGroup:SetPoint("LEFT", dialog.Group, "RIGHT", 6, 0)
	dialog.NewGroup:SetText("New Group")
	dialog.NewGroup:SetScript("OnClick", function()
		promptNewImportGroup()
	end)

	dialog.QueueUnderLevel = CreateFrame("CheckButton", nil, dialog, "UICheckButtonTemplate")
	dialog.QueueUnderLevel:SetSize(24, 24)
	dialog.QueueUnderLevel:SetPoint("TOPLEFT", 20, -90)
	dialog.QueueUnderLevel:SetChecked(true)
	dialog.QueueUnderLevel.Label = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	dialog.QueueUnderLevel.Label:SetPoint("LEFT", dialog.QueueUnderLevel, "RIGHT", 2, 0)
	dialog.QueueUnderLevel.Label:SetText("Add pets under level 25 to the leveling queue")
	dialog.QueueUnderLevel:SetScript("OnClick", function(self)
		dialog.queueImportedPets = self:GetChecked() and true or false
	end)
	dialog.queueImportedPets = true

	dialog.EditWell, dialog.Scroll, dialog.Edit = makeEditWell(dialog, -116, 110)
	dialog.importBusy = false
	dialog.pasteText = ""
	dialog.selectedGroupID = "group:none"

	-- Cap visible EditBox text. Full paste is captured via OnChar (WeakAuras/semlar pattern)
	-- so WoW does not freeze rendering a multi-hundred-KB MultiLineEditBox.
	local PREVIEW_BYTES = 2500
	local pasteChunk, pasteLen, pasteStamp = {}, 0, 0
	dialog.Edit:SetMaxBytes(PREVIEW_BYTES)

	local function setPastePreview(fullText)
		dialog.pasteText = fullText or ""
		dialog.Edit:SetMaxBytes(PREVIEW_BYTES)
		local preview = dialog.pasteText
		if #preview > PREVIEW_BYTES then
			preview = preview:sub(1, PREVIEW_BYTES - 20) .. "\n…(truncated)…"
		end
		dialog.Edit:SetText(preview)
		dialog.Edit:ClearFocus()
		if dialog.Group and not dialog.importBusy then
			dialog.Group:SetEnabled(true)
		end
	end

	local function finishBufferedPaste(edit)
		edit:SetScript("OnUpdate", nil)
		local count = pasteLen
		local pasted = table.concat(pasteChunk)
		pasteChunk, pasteLen = {}, 0
		if count < 40 then
			dialog.pasteText = ""
			return
		end
		pasted = (pasted:match("^%s*(.-)%s*$")) or ""
		if pasted == "" then
			return
		end
		setPastePreview(pasted)
		dialog.Summary:SetText(format(
			"Paste received (%d characters). Click Import once — progress will update while teams load.",
			#pasted
		))
		chat(format("Paste buffered (%d chars). Click Import once.", #pasted))
	end

	dialog.Edit:SetScript("OnChar", function(self, char)
		if dialog.importBusy then
			return
		end
		if pasteStamp ~= GetTime() then
			pasteChunk, pasteLen, pasteStamp = {}, 0, GetTime()
			self:SetScript("OnUpdate", finishBufferedPaste)
		end
		pasteLen = pasteLen + 1
		pasteChunk[pasteLen] = char
		if pasteLen == 1 or pasteLen % 2000 == 0 then
			dialog.Summary:SetText(format("Receiving paste… %d characters (wait — do not click Import yet).", pasteLen))
		end
	end)

	dialog.Summary = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	dialog.Summary:SetPoint("BOTTOMLEFT", 24, 68)
	dialog.Summary:SetPoint("BOTTOMRIGHT", -24, 68)
	dialog.Summary:SetJustifyH("LEFT")
	dialog.Summary:SetText("")

	local function makeBtn(text, width, onClick)
		local button = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
		button:SetSize(width, 22)
		button:SetText(text)
		button:SetScript("OnClick", onClick)
		return button
	end

	local function setImportBusy(busy)
		dialog.importBusy = not not busy
		local enabled = not busy
		if dialog.Import then
			dialog.Import:SetEnabled(enabled)
		end
		if dialog.Analyze then
			dialog.Analyze:SetEnabled(enabled)
		end
		if dialog.Check then
			dialog.Check:SetEnabled(enabled)
		end
		if dialog.Preview then
			dialog.Preview:SetEnabled(enabled)
		end
		if dialog.Close then
			dialog.Close:SetEnabled(enabled)
		end
		if dialog.Group then
			dialog.Group:SetEnabled(enabled)
		end
		if dialog.NewGroup then
			dialog.NewGroup:SetEnabled(enabled)
		end
		if dialog.QueueUnderLevel then
			dialog.QueueUnderLevel:SetEnabled(enabled)
		end
		dialog.Edit:SetEnabled(enabled)
	end

	local function getImportText()
		if type(dialog.pasteText) == "string" and dialog.pasteText ~= "" then
			return dialog.pasteText
		end
		return dialog.Edit:GetText() or ""
	end

	local function applyImportResult(result)
		setImportBusy(false)
		if not result then
			dialog.Summary:SetText("Nothing imported.")
			return
		end
		if result.kind == "queue" then
			dialog.Summary:SetText(format("Queue: added %d, skipped %d", result.added or 0, result.skipped or 0))
			chat(format("Queue import: added %d, skipped %d.", result.added or 0, result.skipped or 0))
		else
			dialog.Summary:SetText(format(
				"Imported %d teams (%d overwrite, %d renamed, %d kept FC), %d groups, %d queued.",
				result.teams or 0,
				result.overwritten or 0,
				result.renamed or 0,
				result.skipped or 0,
				result.groups or 0,
				result.queued or 0
			))
			chat(dialog.Summary:GetText())
			if (result.teams or 0) > 0 then
				ns.settings.rematchMigrationDone = true
			end
			ns.rematchMigrate:PromptTargetPreferenceConflicts(result.teamIDs)
		end
		if ns.panels.teams and ns.panels.teams.Refresh then
			ns.panels.teams:Refresh()
		end
		if ns.panels.queue and ns.panels.queue.RefreshSidePane then
			ns.panels.queue:RefreshSidePane()
		end
		if ns.panels.targets and ns.panels.targets.Refresh then
			ns.panels.targets:Refresh()
		end
	end

	local function startPasteImport(text, conflictMode)
		if dialog.importBusy then
			dialog.Summary:SetText("Import already running — please wait.")
			return
		end
		setImportBusy(true)
		dialog.Summary:SetText("Preparing import…")
		chat("Import started — wait for the finish message before clicking Import again.")

		C_Timer.After(0, function()
			dialog.Summary:SetText("Importing… please wait (do not click again).")
			local destination = dialog.selectedGroupID or "group:none"
			if not FightClubSavedGroups[destination] then
				destination = "group:none"
			end
			local queueImportedPets = true
			if dialog.QueueUnderLevel then
				queueImportedPets = dialog.QueueUnderLevel:GetChecked() and true or false
			elseif dialog.queueImportedPets ~= nil then
				queueImportedPets = dialog.queueImportedPets and true or false
			end
			ns.teamStrings:ImportAsync(text, {
				conflictMode = conflictMode or "both",
				defaultGroupID = destination,
				ignoreGroupHeaders = true,
				queueImportedPets = queueImportedPets,
			}, function(done, total, phase)
				if phase == "prepare" then
					dialog.Summary:SetText(format("Preparing… %d / %d lines", done, total))
				else
					dialog.Summary:SetText(format(
						"Importing… %d / %d — please wait (do not click again).",
						done,
						total
					))
				end
			end, applyImportResult)
		end)
	end

	dialog.Analyze = makeBtn("Analyze", 80, function()
		if dialog.importBusy then
			return
		end
		local text = getImportText()
		if text:match("^%s*$") then
			dialog.Summary:SetText("Paste an export string first.")
			return
		end
		dialog.Summary:SetText("Analyzing…")
		C_Timer.After(0, function()
			local nGroups, nTeams, nConflicts, nBad, _, isQueue = ns.teamStrings:Analyze(text)
			if isQueue then
				local nNew, nOld, nCant, nBadQ = ns.teamStrings:AnalyzeQueue(text)
				dialog.Summary:SetText(format("Queue: +%d new, %d already, %d can't, %d bad", nNew, nOld, nCant, nBadQ))
			else
				dialog.Summary:SetText(format(
					"Groups %d · Teams %d · Conflicts %d · Bad %d — click Import once.",
					nGroups,
					nTeams,
					nConflicts,
					nBad
				))
			end
		end)
	end)
	dialog.Analyze:SetPoint("BOTTOMLEFT", 24, 36)

	-- Imports text (the whole paste, or the teams ticked in the preview).
	local function runImport(text)
		if dialog.importBusy then
			dialog.Summary:SetText("Import already running — please wait.")
			return
		end
		if type(text) ~= "string" or text:match("^%s*$") then
			dialog.Summary:SetText("Paste an export string first (click the box, Ctrl+V).")
			return
		end
		setImportBusy(true)
		dialog.Summary:SetText("Checking paste…")
		C_Timer.After(0, function()
			local nGroups, nTeams, nConflicts, _, _, isQueue = ns.teamStrings:Analyze(text)
			if isQueue then
				dialog.importBusy = false
				startPasteImport(text, "both")
				return
			end
			if (nTeams or 0) >= 40 then
				chat(format(
					"About to import ~%d teams%s. Progress will update while loading — click Import only once.",
					nTeams,
					(nGroups and nGroups > 0) and format(" / %d groups", nGroups) or ""
				))
			end
			if not nConflicts or nConflicts < 1 then
				dialog.importBusy = false
				startPasteImport(text, "both")
				return
			end
			dialog.Summary:SetText("Choose how to handle duplicates, then wait for import to finish.")
			ns.rematchMigrate:PromptConflictMode(nConflicts, function(mode)
				dialog.importBusy = false
				startPasteImport(text, mode)
			end, function()
				setImportBusy(false)
				dialog.Summary:SetText("Import cancelled.")
			end)
		end)
	end

	dialog.Import = makeBtn("Import", 80, function()
		runImport(getImportText())
	end)
	dialog.Import:SetPoint("LEFT", dialog.Analyze, "RIGHT", 6, 0)

	-- Lists missing pets, breed differences, locked abilities and injuries.
	dialog.Check = makeBtn("Check Pets", 90, function()
		if dialog.importBusy then
			return
		end
		local text = getImportText()
		if text:match("^%s*$") then
			dialog.Summary:SetText("Paste an export string first.")
			return
		end
		if not ns.importCheck:ShowForText(text) then
			dialog.Summary:SetText("No teams to check in this paste.")
		end
	end)
	dialog.Check:SetPoint("LEFT", dialog.Import, "RIGHT", 6, 0)
	dialog.Check:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Check Pets", 1, 1, 1)
		GameTooltip:AddLine("See which pets you're missing, breed differences, abilities your pets haven't unlocked, and injuries. Nothing is imported.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	dialog.Check:SetScript("OnLeave", GameTooltip_Hide)

	-- Pick which teams to import, or load one without saving it.
	dialog.Preview = makeBtn("Preview", 80, function()
		if dialog.importBusy then
			return
		end
		local text = getImportText()
		if text:match("^%s*$") then
			dialog.Summary:SetText("Paste an export string first.")
			return
		end
		local _, _, _, _, _, isQueue = ns.teamStrings:Analyze(text)
		if isQueue then
			dialog.Summary:SetText("This is a leveling queue, not teams. Click Import to add it.")
			return
		end
		if not ns.importPreview:Show(text, function(selectedText)
			dialog.Summary:SetText("Importing the teams ticked in the preview…")
			runImport(selectedText)
		end) then
			dialog.Summary:SetText("No teams to preview in this paste.")
		end
	end)
	dialog.Preview:SetPoint("LEFT", dialog.Check, "RIGHT", 6, 0)
	dialog.Preview:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Preview", 1, 1, 1)
		GameTooltip:AddLine("List every team in the paste. Tick the ones to import, or load one without saving it.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	dialog.Preview:SetScript("OnLeave", GameTooltip_Hide)

	dialog.Close = makeBtn("Close", 80, function()
		if dialog.importBusy then
			dialog.Summary:SetText("Import still running — please wait before closing.")
			return
		end
		dialog:Hide()
	end)
	dialog.Close:SetPoint("BOTTOMRIGHT", -24, 36)

	dialog:Hide()
	return dialog
end

local function ensureExportDialog()
	if exportDialog then
		return exportDialog
	end
	local dialog = CreateFrame("Frame", "FightClubExportDialog", UIParent, "BackdropTemplate")
	exportDialog = dialog
	dialog:SetSize(560, 420)
	dialog:SetPoint("CENTER")
	dialog:SetFrameStrata("DIALOG")
	styleInkDialog(dialog)
	dialog:EnableMouse(true)
	dialog:SetMovable(true)
	dialog:RegisterForDrag("LeftButton")
	dialog:SetScript("OnDragStart", dialog.StartMoving)
	dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)
	tinsert(UISpecialFrames, "FightClubExportDialog")

	dialog.Title = dialog:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	dialog.Title:SetPoint("TOP", 0, -16)
	dialog.Title:SetText("Export Teams")

	dialog.Hint = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	dialog.Hint:SetPoint("TOPLEFT", 24, -42)
	dialog.Hint:SetPoint("TOPRIGHT", -24, -42)
	dialog.Hint:SetJustifyH("LEFT")
	dialog.Hint:SetText("Select all (Ctrl+A) and copy (Ctrl+C).")

	dialog.EditWell, dialog.Scroll, dialog.Edit = makeEditWell(dialog, -70, 110)
	dialog.Edit:SetMaxBytes(0)

	dialog.Summary = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	dialog.Summary:SetPoint("BOTTOMLEFT", 24, 68)
	dialog.Summary:SetPoint("BOTTOMRIGHT", -24, 68)
	dialog.Summary:SetJustifyH("LEFT")
	dialog.Summary:SetText("")

	local function makeBtn(text, width, onClick)
		local button = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
		button:SetSize(width, 22)
		button:SetText(text)
		button:SetScript("OnClick", onClick)
		return button
	end

	local function showExportText(text, label)
		dialog.Edit:SetMaxBytes(0)
		dialog.Edit:SetText(text or "")
		dialog.Edit:HighlightText()
		dialog.Edit:SetFocus()
		dialog.Summary:SetText(label or "")
	end

	dialog.Export = makeBtn("Export", 80, function()
		showExportText(ns.teamStrings:ExportAll() or "", "Teams export ready — Ctrl+C to copy.")
	end)
	dialog.Export:SetPoint("BOTTOMLEFT", 24, 36)

	dialog.Close = makeBtn("Close", 80, function()
		dialog:Hide()
	end)
	dialog.Close:SetPoint("BOTTOMRIGHT", -24, 36)

	dialog.ShowExportText = showExportText
	dialog:Hide()
	return dialog
end

function ns.rematchMigrate:ShowImportDialog()
	local d = ensureImportDialog()
	if d.importBusy then
		chat("An import is already running — wait for it to finish.")
		d:Show()
		return
	end
	if exportDialog and exportDialog:IsShown() then
		exportDialog:Hide()
	end
	d.selectedGroupID = "group:none"
	refreshImportGroupButton()
	if d.Group then
		d.Group:SetEnabled(true)
	end
	if d.NewGroup then
		d.NewGroup:SetEnabled(true)
	end
	-- Dialog choices are not persisted, so each open starts checked.
	d.queueImportedPets = true
	if d.QueueUnderLevel then
		d.QueueUnderLevel:SetChecked(true)
		d.QueueUnderLevel:SetEnabled(true)
	end
	d.Title:SetText("Import Teams")
	if d.Hint then
		d.Hint:SetText("Paste a Xu-Fu, Fight Club, or Rematch Team. Choose a group then click Import.")
	end
	d.pasteText = ""
	d.Edit:SetMaxBytes(2500)
	d.Edit:SetText("")
	d.Summary:SetText("Click the box and Ctrl+V to paste. Choose a group above (default: Ungrouped).")
	d:Show()
	d.Edit:SetFocus()
end

-- Export window. With no text it exports every team.
function ns.rematchMigrate:ShowExportDialog(optionalText, summaryLabel, title)
	local d = ensureExportDialog()
	if importDialog and importDialog:IsShown() then
		if importDialog.importBusy then
			chat("An import is already running — finish or wait before exporting.")
			return
		end
		importDialog:Hide()
	end
	d.Title:SetText(title or "Export Teams")
	if optionalText and optionalText ~= "" then
		d.ShowExportText(optionalText, summaryLabel or format("Loaded %d characters — Ctrl+C to copy.", #optionalText))
	else
		d.ShowExportText(ns.teamStrings:ExportAll() or "", "Teams export ready — Ctrl+C to copy.")
	end
	d:Show()
end

--[[ Migration prompt ]]

local migrateFrame

local function ensureMigrateFrame()
	if migrateFrame then
		return migrateFrame
	end
	migrateFrame = CreateFrame("Frame", "FightClubRematchMigrateDialog", UIParent, "BackdropTemplate")
	migrateFrame:SetSize(440, 290)
	migrateFrame:SetPoint("CENTER")
	migrateFrame:SetFrameStrata("DIALOG")
	migrateFrame:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true,
		tileSize = 32,
		edgeSize = 32,
		insets = { left = 8, right = 8, top = 8, bottom = 8 },
	})
	migrateFrame:EnableMouse(true)
	tinsert(UISpecialFrames, "FightClubRematchMigrateDialog")

	migrateFrame.Title = migrateFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	migrateFrame.Title:SetPoint("TOP", 0, -18)
	migrateFrame.Title:SetText("Rematch Data Found")

	migrateFrame.Text = migrateFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	migrateFrame.Text:SetPoint("TOPLEFT", 24, -48)
	migrateFrame.Text:SetPoint("TOPRIGHT", -24, -48)
	migrateFrame.Text:SetJustifyH("LEFT")
	migrateFrame.Text:SetText(
		"Fight Club found Rematch teams/queue in memory.\n\nImport them now?\n\nIf any team names already exist, you will choose whether to keep Fight Club, use Rematch, or keep both.\n\nAutobattle scripts live in Pet Battle Scripts and are copied onto matching Fight Club teams when PBS is loaded (or use Import > Import Scripts from Rematch)."
	)

	local function makeBtn(text, width, onClick)
		local button = CreateFrame("Button", nil, migrateFrame, "UIPanelButtonTemplate")
		button:SetSize(width, 24)
		button:SetText(text)
		button:SetScript("OnClick", onClick)
		return button
	end

	local winCheck = CreateFrame("CheckButton", nil, migrateFrame, "UICheckButtonTemplate")
	winCheck:SetSize(24, 24)
	winCheck:SetPoint("BOTTOMLEFT", 20, 56)
	local winText = winCheck:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	winText:SetPoint("LEFT", winCheck, "RIGHT", 2, 0)
	winText:SetText("Import win/loss records")
	migrateFrame.WinRecords = winCheck

	migrateFrame.Import = makeBtn("Import", 100, function()
		migrateFrame:Hide()
		local withWins = migrateFrame.WinRecords:GetChecked() and true or false
		ns.settings.rematchImportWinRecords = withWins
		local conflicts = ns.rematchMigrate:CountRematchConflicts()
		ns.rematchMigrate:PromptConflictMode(conflicts, function(mode)
			ns.rematchMigrate:ImportFromRematch({ conflictMode = mode, winRecords = withWins })
		end)
	end)
	migrateFrame.Import:SetPoint("BOTTOMLEFT", 24, 24)

	migrateFrame.Later = makeBtn("Not Now", 100, function()
		migrateFrame:Hide()
	end)
	migrateFrame.Later:SetPoint("LEFT", migrateFrame.Import, "RIGHT", 8, 0)

	migrateFrame.DontAsk = makeBtn("Don't Ask Again", 140, function()
		ns.settings.rematchMigrationDontAsk = true
		ns.settings.rematchMigrationDone = true
		migrateFrame:Hide()
		chat("Won't ask about Rematch import again. Use Teams → Import from Rematch to run manually.")
	end)
	migrateFrame.DontAsk:SetPoint("BOTTOMRIGHT", -24, 24)

	migrateFrame:Hide()
	return migrateFrame
end

function ns.rematchMigrate:ShowMigratePrompt()
	local frame = ensureMigrateFrame()
	frame.WinRecords:SetChecked(ns.settings.rematchImportWinRecords ~= false)
	frame:Show()
end

function ns.rematchMigrate:IsPromptShown()
	return migrateFrame ~= nil and migrateFrame:IsShown()
end

function ns.rematchMigrate:MaybePromptOnReady()
	if ns.settings.rematchMigrationDontAsk or ns.settings.rematchMigrationDone then
		return
	end
	if not self:HasRematchData() then
		return
	end

	-- Already have Fight Club teams (e.g. paste import) — don't nag on every reload.
	local existing = ns.savedTeams:GetNumTeams() or 0
	if existing > 0 then
		ns.settings.rematchMigrationDone = true
		return
	end

	local prompted = false
	local function tryPrompt()
		if prompted then
			return
		end
		if ns.settings.rematchMigrationDontAsk or ns.settings.rematchMigrationDone then
			return
		end
		if not self:HasRematchData() then
			return
		end
		if (ns.savedTeams:GetNumTeams() or 0) > 0 then
			ns.settings.rematchMigrationDone = true
			return
		end
		prompted = true
		self:ShowMigratePrompt()
	end

	-- Wait for roster so pet-tag matching works, with a fallback timer.
	ns.events:Register(self, "FIGHTCLUB_ROSTER_UPDATED", function()
		tryPrompt()
	end)
	C_Timer.After(2, tryPrompt)
end

function ns.rematchMigrate:ConfirmClearTeams()
	StaticPopup_Show("FIGHTCLUB_CLEAR_TEAMS")
end

function ns.rematchMigrate:ConfirmClearQueue()
	StaticPopup_Show("FIGHTCLUB_CLEAR_QUEUE")
end

StaticPopupDialogs["FIGHTCLUB_CLEAR_TEAMS"] = {
	text = "Clear all Fight Club teams and custom groups?\n\nThis also resets the Rematch migration flag so the next /reload can prompt again.",
	button1 = YES,
	button2 = NO,
	OnAccept = function()
		ns.rematchMigrate:ClearTeams()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

StaticPopupDialogs["FIGHTCLUB_CLEAR_QUEUE"] = {
	text = "Clear the Fight Club leveling queue?",
	button1 = YES,
	button2 = NO,
	OnAccept = function()
		ns.rematchMigrate:ClearQueue()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

StaticPopupDialogs["FIGHTCLUB_REMATCH_NEEDED"] = {
	text = "Rematch must be enabled for Fight Club to read its saved teams.\n\n1) Esc > AddOns > enable Rematch\n2) /reload\n3) Teams > Import > Import from Rematch\n\nFight Club will not enable Rematch for you. You can disable Rematch again afterward.",
	button1 = OKAY,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

StaticPopupDialogs["FIGHTCLUB_REMATCH_NEEDED_QUEUE"] = {
	text = "Rematch must be enabled for Fight Club to read its leveling queue.\n\n1) Esc > AddOns > enable Rematch\n2) /reload\n3) Queue > Import from Rematch\n\nFight Club will not enable Rematch for you. You can disable Rematch again afterward.",
	button1 = OKAY,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

ns.events:Register(ns.rematchMigrate, "FIGHTCLUB_READY", function()
	-- Always clear sticky pending-import state from older builds.
	ns.rematchMigrate:FinishPendingRematchImport()
	ns.rematchMigrate:MaybePromptOnReady()
end)
