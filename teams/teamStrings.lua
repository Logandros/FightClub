local _, ns = ...
local C = ns.constants

ns.teamStrings = {}

local SCRIPT_FENCE = "%-+%s*BEGIN PET BATTLE SCRIPT%s*%-+.-%-+%s*END PET BATTLE SCRIPT%s*%-+"

local function stripScriptFences(notes)
	if type(notes) ~= "string" then
		return notes
	end
	notes = notes:gsub(SCRIPT_FENCE, "")
	notes = notes:gsub("\\n", "\n")
	notes = notes:match("^%s*(.-)%s*$") or notes
	if notes == "" then
		return nil
	end
	return notes
end

local function parseExtras(extras)
	if type(extras) ~= "string" or extras == "" then
		return nil, nil
	end
	local minHP, allowMM, expectedDD, maxHP, minXP, maxXP, notes =
		extras:match("^P:(%d*):(%d*):(%d*):(%d*):([%d%.]*):([%d%.]*):N:(.+)$")
	if not minHP then
		minHP, allowMM, expectedDD, maxHP, minXP, maxXP =
			extras:match("^P:(%d*):(%d*):(%d*):(%d*):([%d%.]*):([%d%.]*):$")
	end
	if not minHP then
		notes = extras:match("^N:(.+)$")
	end
	local preferences
	if minHP then
		preferences = {
			minHP = tonumber(minHP),
			allowMM = tonumber(allowMM) == 1 and true or nil,
			expectedDD = tonumber(expectedDD),
			maxHP = tonumber(maxHP),
			minXP = tonumber(minXP),
			maxXP = tonumber(maxXP),
		}
	end
	local scriptCode
	if type(notes) == "string" and ns.pbs and ns.pbs.ExtractScriptFromNotes then
		scriptCode, notes = ns.pbs.ExtractScriptFromNotes(notes)
		-- Export strings escape line breaks as \n; the script needs real ones too.
		if type(scriptCode) == "string" then
			scriptCode = scriptCode:gsub("\\n", "\n")
			scriptCode = scriptCode:match("^%s*(.-)%s*$") or scriptCode
			if scriptCode == "" then
				scriptCode = nil
			end
		end
		if type(notes) == "string" then
			notes = notes:gsub("\\n", "\n")
			notes = notes:match("^%s*(.-)%s*$") or notes
			if notes == "" then
				notes = nil
			end
		end
	else
		notes = stripScriptFences(notes)
	end
	return preferences, notes, scriptCode
end

local function isFavoriteGroupName(name)
	if not name then
		return false
	end
	local lower = name:lower()
	return lower == "favorites"
		or lower == "favorite teams"
		or lower == "favourite teams"
		or lower == "favourites"
end

local function isUngroupedName(name)
	if not name then
		return false
	end
	local lower = name:lower()
	return lower == "ungrouped"
		or lower == "ungrouped teams"
		or lower == "no group"
end

local function resolveImportGroupID(groupName, overwrite)
	if isFavoriteGroupName(groupName) then
		return "group:favorites"
	end
	if isUngroupedName(groupName) then
		return "group:none"
	end
	local existing = ns.savedGroups:GetGroupIDByName(groupName)
	if existing == "group:favorites" or existing == "group:none" then
		return existing
	end
	if existing and overwrite then
		return existing
	end
	-- Not overwriting: create another group even if the name already exists (Rematch behavior).
	return ns.savedGroups:Create(groupName)
end

-- Returns numGroups, numTeams, numConflicts, numBad, foundFirst ("group"|"team"|nil), isQueue
function ns.teamStrings:Analyze(import)
	if type(import) ~= "string" then
		return 0, 0, 0, 0, nil, false
	end
	local trimmed = import:match("^%s*(.-)%s*$") or ""
	-- Queue export: comma-separated Rematch tags, no newlines required.
	if trimmed ~= "" and not trimmed:find("\n") and not trimmed:find("__") and trimmed:find(",") then
		local looksLikeQueue = true
		local count = 0
		for tag in trimmed:gmatch("[^,]+") do
			tag = tag:match("^%s*(.-)%s*$") or ""
			if tag ~= "" then
				count = count + 1
				if not (tag:match("^Q") or tag:match("^Z") or tag:match("^%w+$")) then
					looksLikeQueue = false
					break
				end
				-- Team lines always contain multiple colons; queue tags usually do not.
				if tag:find(":") then
					looksLikeQueue = false
					break
				end
			end
		end
		if looksLikeQueue and count >= 2 then
			return 0, 0, 0, 0, nil, true
		end
	end

	local numGroups, numTeams, numConflicts, numBad = 0, 0, 0, 0
	local foundFirst
	for line in (import .. "\n"):gmatch("(.-)\n") do
		local test = line:match("^%s*(.-)%s*$") or ""
		local groupName = test:match("^__ (.-):*.* __$")
		if groupName then
			numGroups = numGroups + 1
			groupName = groupName:match("^([^:]+)") or groupName
			local existing = ns.savedGroups:GetGroupIDByName(groupName:match("^%s*(.-)%s*$"))
			if existing and existing ~= "group:favorites" and existing ~= "group:none" then
				numConflicts = numConflicts + 1
			end
			if not foundFirst then
				foundFirst = "group"
			end
		else
			local teamName = test:match("^([^\n]-):[%w,]*:%w*:%w*:%w*:")
			if teamName then
				numTeams = numTeams + 1
				if ns.savedTeams:GetTeamIDByName(teamName:match("^%s*(.-)%s*$")) then
					numConflicts = numConflicts + 1
				end
				if not foundFirst then
					foundFirst = "team"
				end
			elseif test:len() > 0 then
				numBad = numBad + 1
			end
		end
	end
	if foundFirst == "team" then
		numGroups = 0
	end
	return numGroups, numTeams, numConflicts, numBad, foundFirst, false
end

-- Fills dest.pets / tags / abilities from three Rematch pet tags.
local function decodeSlots(dest, tag1, tag2, tag3)
	local exclude = {}
	for slot, rematchTag in ipairs({ tag1, tag2, tag3 }) do
		local petID, fcTag, a1, a2, a3 = ns.rematchTags:Decode(rematchTag, exclude)
		if type(petID) == "string" and petID:find("^BattlePet%-") then
			exclude[petID] = true
		end
		dest.pets[slot] = petID
		dest.tags[slot] = fcTag
		dest.abilities[slot] = { a1 or 0, a2 or 0, a3 or 0 }
	end
end

-- name, npcIDs, tag1, tag2, tag3, extras of one team line, or nil.
local function splitTeamLine(line)
	if type(line) ~= "string" then
		return nil
	end
	line = line:match("^%s*(.-)%s*$") or ""
	local teamString, extras = line:match("^([^\n]-:[%w,]*:%w*:%w*:%w*:)(.+)$")
	if not teamString then
		teamString = line:match("^([^\n]-:[%w,]*:%w*:%w*:%w*:)$")
	end
	if not teamString then
		return nil
	end
	local name, npcIDs, pet1, pet2, pet3 = teamString:match("([^\n]-):([%w,]*):(%w*):(%w*):(%w*):$")
	if not name then
		return nil
	end
	return name:match("^%s*(.-)%s*$") or name, npcIDs, pet1, pet2, pet3, extras
end

-- The same team line with one slot's Rematch pet tag replaced.
function ns.teamStrings:ReplaceSlotInLine(line, slot, rematchTag)
	local name, npcIDs, pet1, pet2, pet3, extras = splitTeamLine(line)
	if not name or not rematchTag then
		return nil
	end
	local pets = { pet1, pet2, pet3 }
	pets[slot] = rematchTag
	return format("%s:%s:%s:%s:%s:%s", name, npcIDs or "", pets[1] or "", pets[2] or "", pets[3] or "", extras or "")
end

-- An unsaved team table from one team line (for the import preview).
-- Leaves the team editor's sideline alone.
function ns.teamStrings:ParseTeamTable(line)
	local name, _, pet1, pet2, pet3 = splitTeamLine(line)
	if not name then
		return nil
	end
	local team = { name = name, pets = {}, tags = {}, abilities = {} }
	decodeSlots(team, pet1, pet2, pet3)
	return team
end

local function fillSidelineFromParsed(name, npcIDs, tag1, tag2, tag3, preferences, notes, groupID)
	ns.savedTeams:EmptySideline()
	local sideline = ns.savedTeams:GetSideline()
	sideline.name = name
	sideline.groupID = groupID or "group:none"
	sideline.favorite = nil
	sideline.homeID = nil
	if groupID == "group:favorites" then
		sideline.favorite = true
		sideline.homeID = "group:none"
		sideline.groupID = "group:none"
	end
	sideline.notes = notes
	sideline.preferences = preferences

	decodeSlots(sideline, tag1, tag2, tag3)

	if type(npcIDs) == "string" and npcIDs:len() > 0 then
		sideline.targets = {}
		for token in npcIDs:gmatch("[^,]+") do
			local npcID = tonumber(token, 32)
			if npcID then
				sideline.targets[#sideline.targets + 1] = npcID
			end
		end
		if #sideline.targets == 0 then
			sideline.targets = nil
		end
	end
end

-- Parse one Rematch team line into the sideline (does not save).
function ns.teamStrings:ParseTeamLine(line, groupID)
	local name, npcIDs, pet1, pet2, pet3, extras = splitTeamLine(line)
	if not name then
		return false
	end
	local preferences, notes, scriptCode
	if extras then
		preferences, notes, scriptCode = parseExtras(extras)
	end
	self._pendingScriptCode = scriptCode
	fillSidelineFromParsed(name, npcIDs, pet1, pet2, pet3, preferences, notes, groupID)
	return true
end

local function finishImportWithScript(teamID, status)
	local code = ns.teamStrings._pendingScriptCode
	ns.teamStrings._pendingScriptCode = nil
	if teamID and code and ns.pbs and ns.pbs.SetScriptCode then
		ns.pbs:SetScriptCode(teamID, code, true)
	end
	return teamID, status
end

-- conflictMode: "overwrite" | "skip" | "both" (default both = import as "Name 2")
function ns.teamStrings:ImportTeamLine(line, groupID, conflictMode)
	if not self:ParseTeamLine(line, groupID) then
		self._pendingScriptCode = nil
		return nil, "bad"
	end
	conflictMode = conflictMode or "both"
	local sideline = ns.savedTeams:GetSideline()
	local existing = ns.savedTeams:GetTeamIDByName(sideline.name)
	if existing then
		if conflictMode == "skip" then
			self._pendingScriptCode = nil
			return nil, "skipped"
		end
		if conflictMode == "overwrite" then
			return finishImportWithScript(ns.savedTeams:CommitSideline(existing), "overwritten")
		end
		-- keep both
		sideline.name = ns.savedTeams:MakeUniqueName(sideline.name)
		return finishImportWithScript(ns.savedTeams:Create(sideline), "renamed")
	end
	return finishImportWithScript(ns.savedTeams:Create(sideline), "created")
end

function ns.teamStrings:ImportGroupHeader(line, overwrite)
	local groupName, sort, icon, color, showTab, extras =
		line:match("^__ ([^\n]-):(%d*):(%w*):(%w*):(%w*):(.+) __$")
	if not groupName then
		groupName, sort, icon, color, showTab = line:match("^__ ([^\n]-):(%d*):(%w*):(%w*):(%w*): __$")
	end
	if not groupName then
		groupName = line:match("^__ (.+) __$")
	end
	if not groupName then
		return nil
	end
	groupName = (groupName:match("^([^:]+)") or groupName):match("^%s*(.-)%s*$")
	local groupID = resolveImportGroupID(groupName, overwrite)
	-- FC groups only track name/sortMode string; Rematch numeric sort is ignored beyond expand.
	local group = FightClubSavedGroups[groupID]
	if group and not group.builtin then
		group.isExpanded = true
	elseif group then
		group.isExpanded = true
	end
	if extras then
		local preferences = parseExtras(extras:match("^%s*(.-)%s*$"))
		if preferences and group and not group.builtin then
			group.preferences = preferences
		end
	end
	return groupID
end

local BATCH_SIZE = 5
local PREPARE_BATCH = 80

local function classifyImportLine(test, includeGroups)
	if includeGroups then
		local groupLine = test:match("^(__ .+ __)$")
		if groupLine then
			return "group", groupLine
		end
	end
	local teamLine = test:match("^([^\n]-:[%w,]*:%w*:%w*:%w*:.*)$")
	if teamLine then
		return "team", teamLine
	end
	return nil, nil
end

local function buildImportJobs(import, numGroups, defaultGroupID)
	local jobs = {}
	local includeGroups = numGroups > 0
	for line in (import .. "\n"):gmatch("(.-)\n") do
		local test = line:match("^%s*(.-)%s*$") or ""
		local kind, payload = classifyImportLine(test, includeGroups)
		if kind then
			jobs[#jobs + 1] = { kind = kind, line = payload }
		end
	end
	return jobs
end

-- Split import text into lines once so async prepare can walk them in batches.
local function splitImportLines(import)
	local lines = {}
	for line in (import .. "\n"):gmatch("(.-)\n") do
		lines[#lines + 1] = line:match("^%s*(.-)%s*$") or ""
	end
	return lines
end

-- Every group header and team line in an import, for the import preview.
-- Group entries: { kind = "group", line, name }. Team entries: { kind = "team",
-- line, name, team (unsaved table), exists (teamID with that name),
-- missing (slots with a pet you don't own), group (index of its group entry) }.
function ns.teamStrings:ListImportEntries(import)
	local entries = {}
	if type(import) ~= "string" then
		return entries
	end
	local numGroups = self:Analyze(import)
	local includeGroups = (numGroups or 0) > 0
	local groupIndex
	for _, test in ipairs(splitImportLines(import)) do
		local kind, payload = classifyImportLine(test, includeGroups)
		if kind == "group" then
			local name = payload:match("^__ (.-) __$") or payload
			name = (name:match("^([^:]+)") or name):match("^%s*(.-)%s*$")
			entries[#entries + 1] = { kind = "group", line = payload, name = name }
			groupIndex = #entries
		elseif kind == "team" then
			local team = self:ParseTeamTable(payload)
			if team then
				local missing = 0
				for slot = 1, 3 do
					local petID = team.pets[slot]
					if type(petID) == "number" and petID > 0 then
						missing = missing + 1
					end
				end
				entries[#entries + 1] = {
					kind = "team",
					line = payload,
					name = team.name,
					team = team,
					exists = ns.savedTeams:GetTeamIDByName(team.name),
					missing = missing,
					group = groupIndex,
				}
			end
		end
	end
	return entries
end

-- Import Rematch export text. opts: conflictMode ("overwrite"|"skip"|"both"), defaultGroupID,
-- ignoreGroupHeaders (force all teams into defaultGroupID; skip paste group headers).
-- Returns summary table. Prefer ImportAsync for large pastes (keeps UI alive).
function ns.teamStrings:Import(import, opts)
	opts = opts or {}
	local conflictMode = opts.conflictMode or (opts.overwrite and "overwrite" or "both")
	local defaultGroupID = opts.defaultGroupID or "group:none"
	if not FightClubSavedGroups[defaultGroupID] then
		defaultGroupID = "group:none"
	end
	local ignoreGroupHeaders = not not opts.ignoreGroupHeaders

	local numGroups, numTeams, _, _, _, isQueue = self:Analyze(import)
	if isQueue then
		return self:ImportQueue(import)
	end
	if ignoreGroupHeaders then
		numGroups = 0
	end

	local groupID = defaultGroupID
	local firstGroupID
	local importedTeams, importedGroups = 0, 0
	local skipped, overwritten, renamed = 0, 0, 0
	local teamIDs = {}

	local function importOneTeam(teamLine, intoGroup)
		local teamID, status = self:ImportTeamLine(teamLine, intoGroup, conflictMode)
		if status == "skipped" then
			skipped = skipped + 1
		elseif status == "overwritten" then
			overwritten = overwritten + 1
			importedTeams = importedTeams + 1
			if teamID then
				teamIDs[#teamIDs + 1] = teamID
			end
		elseif status == "renamed" then
			renamed = renamed + 1
			importedTeams = importedTeams + 1
			if teamID then
				teamIDs[#teamIDs + 1] = teamID
			end
		elseif teamID then
			importedTeams = importedTeams + 1
			teamIDs[#teamIDs + 1] = teamID
		else
			skipped = skipped + 1
		end
	end

	ns.savedTeams:BeginBulk()
	local jobs = buildImportJobs(import, numGroups, defaultGroupID)
	for i = 1, #jobs do
		local job = jobs[i]
		if job.kind == "group" then
			groupID = self:ImportGroupHeader(job.line, conflictMode == "overwrite") or groupID
			importedGroups = importedGroups + 1
			if not firstGroupID then
				firstGroupID = groupID
			end
		else
			importOneTeam(job.line, groupID)
		end
	end
	ns.savedTeams:EndBulk()

	ns.savedGroups:Update()
	ns.events:Fire("FIGHTCLUB_TEAMS_CHANGED")

	local queued = 0
	if opts.queueImportedPets and ns.queue and ns.queue.AddPetsFromImportedTeams then
		queued = ns.queue:AddPetsFromImportedTeams(teamIDs)
	end

	return {
		kind = "teams",
		teams = importedTeams,
		groups = importedGroups,
		skipped = skipped,
		overwritten = overwritten,
		renamed = renamed,
		teamIDs = teamIDs,
		queued = queued,
		firstGroupID = firstGroupID or groupID,
		totalJobs = #jobs,
	}
end

-- Batched import so the frame can show progress and reject double-clicks.
-- onProgress(done, total, phase) where phase is "prepare" | "import"
-- onDone(result)
function ns.teamStrings:ImportAsync(import, opts, onProgress, onDone)
	opts = opts or {}
	local conflictMode = opts.conflictMode or (opts.overwrite and "overwrite" or "both")
	local defaultGroupID = opts.defaultGroupID or "group:none"
	if not FightClubSavedGroups[defaultGroupID] then
		defaultGroupID = "group:none"
	end
	local ignoreGroupHeaders = not not opts.ignoreGroupHeaders

	-- Cheap queue detect (same rules as Analyze) without a full team scan.
	local trimmed = type(import) == "string" and (import:match("^%s*(.-)%s*$") or "") or ""
	local isQueue = false
	if trimmed ~= "" and not trimmed:find("\n") and not trimmed:find("__") and trimmed:find(",") then
		local looksLikeQueue, count = true, 0
		for tag in trimmed:gmatch("[^,]+") do
			tag = tag:match("^%s*(.-)%s*$") or ""
			if tag ~= "" then
				count = count + 1
				if not (tag:match("^Q") or tag:match("^Z") or tag:match("^%w+$")) or tag:find(":") then
					looksLikeQueue = false
					break
				end
			end
		end
		isQueue = looksLikeQueue and count >= 2
	end
	if isQueue then
		local result = self:ImportQueue(import)
		if onDone then
			onDone(result)
		end
		return
	end

	local lines = splitImportLines(import or "")
	local lineCount = #lines
	-- If the first real content line is a team (not a group header), ignore groups like Analyze.
	-- Import Teams dialog also forces a destination group via ignoreGroupHeaders.
	local includeGroups = not ignoreGroupHeaders
	if includeGroups then
		for i = 1, lineCount do
			local test = lines[i]
			if test ~= "" then
				if test:match("^([^\n]-):[%w,]*:%w*:%w*:%w*:") and not test:match("^__ .+ __$") then
					includeGroups = false
				end
				break
			end
		end
	end

	local jobs = {}
	local lineIndex = 1

	local function beginImportPhase()
		local total = #jobs
		if total == 0 then
			if onDone then
				onDone({
					kind = "teams",
					teams = 0,
					groups = 0,
					skipped = 0,
					overwritten = 0,
					renamed = 0,
					teamIDs = {},
				})
			end
			return
		end

		local groupID = defaultGroupID
		local firstGroupID
		local importedTeams, importedGroups = 0, 0
		local skipped, overwritten, renamed = 0, 0, 0
		local teamIDs = {}
		local index = 1

		ns.savedTeams:BeginBulk()

		local function finish()
			ns.savedTeams:EndBulk()
			ns.savedGroups:Update()
			ns.events:Fire("FIGHTCLUB_TEAMS_CHANGED")
			local queued = 0
			if opts.queueImportedPets and ns.queue and ns.queue.AddPetsFromImportedTeams then
				queued = ns.queue:AddPetsFromImportedTeams(teamIDs)
			end
			if onDone then
				onDone({
					kind = "teams",
					teams = importedTeams,
					groups = importedGroups,
					skipped = skipped,
					overwritten = overwritten,
					renamed = renamed,
					teamIDs = teamIDs,
					queued = queued,
					firstGroupID = firstGroupID or groupID,
					totalJobs = total,
				})
			end
		end

		local function step()
			local limit = math.min(index + BATCH_SIZE - 1, total)
			while index <= limit do
				local job = jobs[index]
				if job.kind == "group" then
					groupID = self:ImportGroupHeader(job.line, conflictMode == "overwrite") or groupID
					importedGroups = importedGroups + 1
					if not firstGroupID then
						firstGroupID = groupID
					end
				else
					local teamID, status = self:ImportTeamLine(job.line, groupID, conflictMode)
					if status == "skipped" then
						skipped = skipped + 1
					elseif status == "overwritten" then
						overwritten = overwritten + 1
						importedTeams = importedTeams + 1
						if teamID then
							teamIDs[#teamIDs + 1] = teamID
						end
					elseif status == "renamed" then
						renamed = renamed + 1
						importedTeams = importedTeams + 1
						if teamID then
							teamIDs[#teamIDs + 1] = teamID
						end
					elseif teamID then
						importedTeams = importedTeams + 1
						teamIDs[#teamIDs + 1] = teamID
					else
						skipped = skipped + 1
					end
				end
				index = index + 1
			end

			if onProgress then
				onProgress(math.min(index - 1, total), total, "import")
			end

			if index > total then
				finish()
			else
				C_Timer.After(0, step)
			end
		end

		C_Timer.After(0, step)
	end

	local function prepareStep()
		local limit = math.min(lineIndex + PREPARE_BATCH - 1, lineCount)
		while lineIndex <= limit do
			local test = lines[lineIndex]
			local kind, payload = classifyImportLine(test, includeGroups)
			if kind then
				jobs[#jobs + 1] = { kind = kind, line = payload }
			end
			lineIndex = lineIndex + 1
		end

		if onProgress and lineCount > 0 then
			onProgress(math.min(lineIndex - 1, lineCount), lineCount, "prepare")
		end

		if lineIndex > lineCount then
			beginImportPhase()
		else
			C_Timer.After(0, prepareStep)
		end
	end

	C_Timer.After(0, prepareStep)
end

function ns.teamStrings:AnalyzeQueue(import)
	local numNew, numOld, numCant, numBad = 0, 0, 0, 0
	if type(import) ~= "string" or import:match("^%s*$") then
		return numNew, numOld, numCant, numBad
	end
	local exclude = {}
	for tag in import:gmatch("[^,]+") do
		tag = tag:match("^%s*(.-)%s*$") or ""
		if tag ~= "" then
			local speciesID = ns.rematchTags.FromBase32(tag:sub(5))
			if tag:sub(1, 1) == "Q" and speciesID then
				local petID = ns.rematchTags:Decode(tag, exclude)
				local info = petID and ns.petInfo:Get(petID)
				if not info or not info.valid or not info.level then
					numBad = numBad + 1
				elseif info.level >= 25 or not info.isOwned then
					numCant = numCant + 1
				elseif ns.queue:IsPetLeveling(petID) then
					numOld = numOld + 1
				elseif ns.queue:PetIDCanLevel(petID) then
					numNew = numNew + 1
					if type(petID) == "string" then
						exclude[petID] = true
					end
				else
					numCant = numCant + 1
				end
			else
				numBad = numBad + 1
			end
		end
	end
	return numNew, numOld, numCant, numBad
end

function ns.teamStrings:ImportQueue(import)
	local added, skipped = 0, 0
	if type(import) ~= "string" then
		return { kind = "queue", added = 0, skipped = 0 }
	end
	local exclude = {}
	for tag in import:gmatch("[^,]+") do
		tag = tag:match("^%s*(.-)%s*$") or ""
		if tag ~= "" then
			local petID = ns.rematchTags:Decode(tag, exclude)
			if type(petID) == "string" and ns.queue:AddPetID(petID) then
				added = added + 1
			else
				skipped = skipped + 1
			end
		end
	end
	return { kind = "queue", added = added, skipped = skipped }
end

local function exportPreferences(preferences)
	if type(preferences) ~= "table" then
		return ""
	end
	return format(
		"P:%s:%s:%s:%s:%s:%s:",
		preferences.minHP or "",
		preferences.allowMM and "1" or "",
		preferences.expectedDD or "",
		preferences.maxHP or "",
		preferences.minXP or "",
		preferences.maxXP or ""
	)
end

function ns.teamStrings:ExportTeam(teamID)
	local team = teamID and ns.savedTeams[teamID]
	if not team then
		return nil
	end
	local npcIDs = ""
	if type(team.targets) == "table" then
		local parts = {}
		for _, npcID in ipairs(team.targets) do
			local encoded = ns.rematchTags.ToBase32(npcID)
			if encoded then
				parts[#parts + 1] = encoded
			end
		end
		npcIDs = table.concat(parts, ",")
	end
	local t1 = ns.rematchTags:EncodeFromSlot(team.pets[1], team.abilities and team.abilities[1], team.tags and team.tags[1])
	local t2 = ns.rematchTags:EncodeFromSlot(team.pets[2], team.abilities and team.abilities[2], team.tags and team.tags[2])
	local t3 = ns.rematchTags:EncodeFromSlot(team.pets[3], team.abilities and team.abilities[3], team.tags and team.tags[3])
	local result = format("%s:%s:%s:%s:%s:", team.name or "", npcIDs, t1 or "", t2 or "", t3 or "")
	result = result .. exportPreferences(team.preferences)
	if type(team.notes) == "string" and team.notes:match("%S") then
		result = result .. "N:" .. team.notes:gsub("\n", "\\n")
	end
	return result
end

function ns.teamStrings:ExportGroupHeader(groupID)
	local group = groupID and FightClubSavedGroups[groupID]
	if not group or not group.name then
		return nil
	end
	return format("__ %s:1:::: __", group.name)
end

function ns.teamStrings:ExportGroup(groupID)
	local lines = {}
	local header = self:ExportGroupHeader(groupID)
	if header then
		lines[#lines + 1] = header
		lines[#lines + 1] = ""
	end
	local group = FightClubSavedGroups[groupID]
	if group and group.teams then
		for _, teamID in ipairs(group.teams) do
			local line = self:ExportTeam(teamID)
			if line then
				lines[#lines + 1] = line
			end
		end
	end
	return lines
end

function ns.teamStrings:ExportAll()
	local lines = {}
	for _, groupID in ipairs(ns.savedGroups:GetOrder()) do
		local groupLines = self:ExportGroup(groupID)
		for i = 1, #groupLines do
			lines[#lines + 1] = groupLines[i]
		end
		lines[#lines + 1] = ""
	end
	if #lines > 0 and lines[#lines] == "" then
		lines[#lines] = nil
	end
	return table.concat(lines, "\n")
end

function ns.teamStrings:ExportQueue()
	local parts = {}
	local q = ns.settings.LevelingQueue
	if type(q) ~= "table" then
		return ""
	end
	for i = 1, #q do
		local petID = q[i] and q[i].petID
		local tag = petID and ns.rematchTags:EncodeQueuePet(petID)
		if tag then
			parts[#parts + 1] = tag
		end
	end
	return table.concat(parts, ",")
end

-- Fixture sanity check (no roster required for string shape).
function ns.teamStrings:RunFixtureChecks()
	local sampleTeam =
		"Ashlei:2L2K:1115QC:ZL:ZL:N:Xu-Fu's Pet Guides =^_^=\\nhttps://www.wow-petguide.com/Strategy/34"
	local sampleQueue = "QD443D3,Q14A2KS,Q14A4VR"
	local ok = true
	local messages = {}

	local teamString = sampleTeam:match("^([^\n]-:[%w,]*:%w*:%w*:%w*:)")
	if not teamString then
		ok = false
		messages[#messages + 1] = "team line regex failed"
	else
		local name, npc, p1, p2, p3 = teamString:match("([^\n]-):([%w,]*):(%w*):(%w*):(%w*):$")
		if name ~= "Ashlei" or npc ~= "2L2K" or p1 ~= "1115QC" or p2 ~= "ZL" or p3 ~= "ZL" then
			ok = false
			messages[#messages + 1] = "team fields mismatch"
		else
			messages[#messages + 1] = "team line OK (Ashlei / 2L2K / ZL slots)"
		end
		local npcID = tonumber(npc, 32)
		if not npcID then
			ok = false
			messages[#messages + 1] = "npc base32 failed"
		else
			messages[#messages + 1] = "npc base32 OK (" .. tostring(npcID) .. ")"
		end
	end

	local species = ns.rematchTags.FromBase32("443D3")
	if not species then
		ok = false
		messages[#messages + 1] = "queue species decode failed"
	else
		messages[#messages + 1] = "queue tag species OK (" .. tostring(species) .. ")"
	end

	local nGroups, nTeams = self:Analyze(sampleTeam .. "\n")
	if nTeams ~= 1 then
		ok = false
		messages[#messages + 1] = "Analyze team count failed"
	else
		messages[#messages + 1] = "Analyze OK (1 team)"
	end

	local _, _, _, _, _, isQueue = self:Analyze(sampleQueue)
	if not isQueue then
		ok = false
		messages[#messages + 1] = "Analyze queue failed"
	else
		messages[#messages + 1] = "Analyze queue OK"
	end

	return ok, messages
end
