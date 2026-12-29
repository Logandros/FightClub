local _, ns = ...

ns.roster = {}

local allPets = {}
local allSpecies = {}
local speciesPetIDs = {}
local uniqueOwnedCount = 0
-- Owned pet IDs from the last full scan, to tell whether the collection itself changed.
local knownOwned = {}
local knownOwnedCount = 0

local updating = false
-- Stays true through expand/restore AND one frame after, so deferred
-- PET_JOURNAL_LIST_UPDATE from filter writes cannot re-enter Update (CPU loop).
local isUpdatingRoster = false
local loaded = false
local emptyRetries = 0
local EMPTY_RETRY_LIMIT = 10

local journalBackup = {
	search = "",
	collected = true,
	notCollected = true,
	types = {},
	sources = {},
}

local function canRead(value)
	if issecretvalue and issecretvalue(value) then
		return false
	end
	return value ~= nil and value ~= ""
end

local function readableNumber(value)
	if not canRead(value) or type(value) ~= "number" then
		return 0
	end
	return value
end

local function readCounts()
	local ok, numPets, numOwned = pcall(C_PetJournal.GetNumPets)
	if not ok then
		return 0, 0
	end
	return readableNumber(numPets), readableNumber(numOwned)
end

local function readOwnedPetIDs()
	if not C_PetJournal.GetOwnedPetIDs then
		return 0, nil
	end
	local ok, petIDs = pcall(C_PetJournal.GetOwnedPetIDs)
	if not ok or type(petIDs) ~= "table" then
		return 0, nil
	end
	return #petIDs, petIDs
end

local function backupJournal()
	journalBackup.search = ""
	if C_PetJournal.GetSearchFilter then
		local ok, search = pcall(C_PetJournal.GetSearchFilter)
		if ok and type(search) == "string" then
			journalBackup.search = search
		end
	end

	if LE_PET_JOURNAL_FILTER_COLLECTED then
		journalBackup.collected = C_PetJournal.IsFilterChecked(LE_PET_JOURNAL_FILTER_COLLECTED)
		journalBackup.notCollected = C_PetJournal.IsFilterChecked(LE_PET_JOURNAL_FILTER_NOT_COLLECTED)
	end

	wipe(journalBackup.types)
	local numTypes = C_PetJournal.GetNumPetTypes() or 0
	for i = 1, numTypes do
		journalBackup.types[i] = C_PetJournal.IsPetTypeChecked(i)
	end

	wipe(journalBackup.sources)
	local numSources = C_PetJournal.GetNumPetSources() or 0
	for i = 1, numSources do
		journalBackup.sources[i] = C_PetJournal.IsPetSourceChecked(i)
	end
end

local function expandJournal()
	backupJournal()

	if C_PetJournal.ClearSearchFilter then
		pcall(C_PetJournal.ClearSearchFilter)
	end
	if C_PetJournal.SetDefaultFilters then
		pcall(C_PetJournal.SetDefaultFilters)
	end
	if LE_PET_JOURNAL_FILTER_COLLECTED then
		C_PetJournal.SetFilterChecked(LE_PET_JOURNAL_FILTER_COLLECTED, true)
		C_PetJournal.SetFilterChecked(LE_PET_JOURNAL_FILTER_NOT_COLLECTED, true)
	end
	if C_PetJournal.SetAllPetTypesChecked then
		C_PetJournal.SetAllPetTypesChecked(true)
	end
	if C_PetJournal.SetAllPetSourcesChecked then
		C_PetJournal.SetAllPetSourcesChecked(true)
	end
end

local function restoreJournal()
	if C_PetJournal.SetSearchFilter then
		pcall(C_PetJournal.SetSearchFilter, journalBackup.search or "")
	end
	if LE_PET_JOURNAL_FILTER_COLLECTED then
		C_PetJournal.SetFilterChecked(LE_PET_JOURNAL_FILTER_COLLECTED, journalBackup.collected)
		C_PetJournal.SetFilterChecked(LE_PET_JOURNAL_FILTER_NOT_COLLECTED, journalBackup.notCollected)
	end
	-- API quirk: types use SetPetTypeFilter; sources use SetPetSourceChecked.
	for i = 1, C_PetJournal.GetNumPetTypes() or 0 do
		if journalBackup.types[i] ~= nil and C_PetJournal.SetPetTypeFilter then
			C_PetJournal.SetPetTypeFilter(i, journalBackup.types[i])
		end
	end
	for i = 1, C_PetJournal.GetNumPetSources() or 0 do
		if journalBackup.sources[i] ~= nil and C_PetJournal.SetPetSourceChecked then
			C_PetJournal.SetPetSourceChecked(i, journalBackup.sources[i])
		end
	end
end

local function addOwned(petID)
	if not canRead(petID) or type(petID) ~= "string" then
		return
	end
	allPets[#allPets + 1] = petID

	local ok, speciesID = pcall(C_PetJournal.GetPetInfoByPetID, petID)
	if not ok or not canRead(speciesID) or type(speciesID) ~= "number" then
		return
	end
	local list = speciesPetIDs[speciesID]
	if not list then
		list = {}
		speciesPetIDs[speciesID] = list
		uniqueOwnedCount = uniqueOwnedCount + 1
		allSpecies[#allSpecies + 1] = speciesID
	end
	list[#list + 1] = petID
end

local function addMissingSpecies(speciesID)
	if not canRead(speciesID) or type(speciesID) ~= "number" then
		return
	end
	if speciesPetIDs[speciesID] then
		return
	end
	speciesPetIDs[speciesID] = {}
	allSpecies[#allSpecies + 1] = speciesID
	allPets[#allPets + 1] = speciesID
end

function ns.roster:IsLoaded()
	return loaded
end

function ns.roster:GetNumPets()
	return #allPets
end

function ns.roster:GetNumOwned()
	local _, owned = readCounts()
	local count = 0
	for i = 1, #allPets do
		if type(allPets[i]) == "string" then
			count = count + 1
		end
	end
	return count > 0 and count or owned
end

function ns.roster:GetNumUniqueOwned()
	return uniqueOwnedCount
end

function ns.roster:GetNumSpecies()
	return #allSpecies
end

function ns.roster:AllPets()
	local i = 0
	return function()
		i = i + 1
		return allPets[i]
	end
end

function ns.roster:GetSpeciesPetIDs(speciesID)
	return speciesPetIDs[speciesID]
end

local function finishRosterGate()
	-- Brief grace so restoreJournal's deferred LIST_UPDATE events are ignored.
	-- A single frame is not always enough; filter writes can land slightly later.
	C_Timer.After(0.05, function()
		isUpdatingRoster = false
		updating = false
	end)
end

local function scanIndex()
	local total = readCounts()
	for i = 1, total do
		local ok, petID, speciesID, isOwned = pcall(C_PetJournal.GetPetInfoByIndex, i)
		if ok and canRead(speciesID) then
			if isOwned and canRead(petID) and type(petID) == "string" then
				if not speciesPetIDs[speciesID] then
					addOwned(petID)
				end
			else
				addMissingSpecies(speciesID)
			end
		end
	end
end

function ns.roster:Update()
	if updating or isUpdatingRoster then
		return
	end
	updating = true
	isUpdatingRoster = true

	local ownedCount, ownedPetIDs = readOwnedPetIDs()
	local numPets, numOwned = readCounts()

	if ownedCount == 0 and numPets == 0 and numOwned == 0 then
		emptyRetries = emptyRetries + 1
		pcall(restoreJournal)
		finishRosterGate()
		if emptyRetries <= EMPTY_RETRY_LIMIT then
			C_Timer.After(0.5, function()
				ns.roster:Update()
			end)
		end
		return
	end

	emptyRetries = 0
	wipe(allPets)
	wipe(allSpecies)
	wipe(speciesPetIDs)
	wipe(knownOwned)
	uniqueOwnedCount = 0
	knownOwnedCount = ownedPetIDs and ownedCount or 0
	ns.petInfo:Invalidate()

	if ownedPetIDs then
		for i = 1, #ownedPetIDs do
			local petID = ownedPetIDs[i]
			if canRead(petID) then
				knownOwned[petID] = true
			end
			addOwned(petID)
		end
	end

	pcall(expandJournal)
	scanIndex()
	pcall(restoreJournal)

	loaded = #allPets > 0
	ns.events:Fire("FIGHTCLUB_ROSTER_UPDATED")
	finishRosterGate()

	-- Second pass after Not Collected expansion settles; still gated against re-entry.
	C_Timer.After(0.15, function()
		if updating or isUpdatingRoster then
			return
		end
		updating = true
		isUpdatingRoster = true
		pcall(expandJournal)
		local before = #allPets
		scanIndex()
		pcall(restoreJournal)
		local changed = #allPets ~= before or (not loaded and #allPets > 0)
		if not loaded and #allPets > 0 then
			loaded = true
		end
		if changed then
			ns.events:Fire("FIGHTCLUB_ROSTER_UPDATED")
		end
		finishRosterGate()
	end)
end

function ns.roster:RequestUpdate()
	emptyRetries = 0
	self:Update()
end

local pendingUpdate = false

-- True when pets were added or removed since the last full scan.
local function ownedSetChanged()
	local count, petIDs = readOwnedPetIDs()
	if not petIDs or count ~= knownOwnedCount then
		return true
	end
	for i = 1, count do
		local petID = petIDs[i]
		if canRead(petID) and not knownOwned[petID] then
			return true
		end
	end
	return false
end

-- PET_JOURNAL_LIST_UPDATE also fires whenever any addon changes the journal's
-- filters. A full scan rewrites those filters itself, so rescanning on every
-- update can ping-pong with another addon that scans the journal the same way
-- (each one's filter writes trigger the other's scan). Only rescan when the
-- collection itself changed; otherwise refresh pet info without touching filters.
local function scheduleUpdate()
	if updating or isUpdatingRoster or pendingUpdate then
		return
	end
	pendingUpdate = true
	C_Timer.After(0, function()
		pendingUpdate = false
		if updating or isUpdatingRoster then
			return
		end
		if loaded and not ownedSetChanged() then
			ns.petInfo:Invalidate()
			ns.events:Fire("FIGHTCLUB_ROSTER_UPDATED")
			return
		end
		ns.roster:Update()
	end)
end

-- Don't let our own expand/restore overwrite the saved search snapshot.
if C_PetJournal.SetSearchFilter then
	hooksecurefunc(C_PetJournal, "SetSearchFilter", function(search)
		if not isUpdatingRoster then
			journalBackup.search = search or ""
		end
	end)
end
if C_PetJournal.ClearSearchFilter then
	hooksecurefunc(C_PetJournal, "ClearSearchFilter", function()
		if not isUpdatingRoster then
			journalBackup.search = ""
		end
	end)
end

ns.events:Register(ns.roster, "PLAYER_LOGIN", function()
	ns.events:Register(ns.roster, "PET_JOURNAL_LIST_UPDATE", scheduleUpdate)
	ns.events:Register(ns.roster, "NEW_PET_ADDED", scheduleUpdate)
	ns.events:Register(ns.roster, "PET_JOURNAL_PET_DELETED", scheduleUpdate)
	hooksecurefunc(C_PetJournal, "ReleasePetByID", scheduleUpdate)
	-- Do not expand/scan the pet journal during the loading screen.
end)

ns.events:Register(ns.roster, "FIGHTCLUB_READY", function()
	C_Timer.After(0.25, function()
		scheduleUpdate()
	end)
end)
