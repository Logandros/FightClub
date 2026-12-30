local _, ns = ...
local C = ns.constants

-- Account-wide tables owned by this addon. Rematch savedvars are never written.
FightClubSettings = {}
FightClubSavedTeams = {}
FightClubSavedGroups = {}
FightClubSavedTargets = {}

local defaults = {
	currentPanel = C.DEFAULT_PANEL,
	framePoint = "CENTER",
	frameRelativePoint = "CENTER",
	frameX = 0,
	frameY = 0,
	minimized = false,
	useJournalReplacement = false,
	showMinimapButton = true,
	minimapAngle = 200, -- degrees around the minimap edge
	cardSpeed = 0.2,
	tooltipSpeed = 0.2,
	confirmDeletes = true, -- ask before deleting a team or caging a pet
	filterTeamsForTarget = true, -- Teams list shows only the current target's teams
	autobattleKey = "A",
	PetNotes = {},
	GroupOrder = { "group:favorites", "group:none" },
	currentTeamID = nil,
	SpecialSlots = {},
	interactMode = "prompt", -- none | prompt | window | autoload
	mouseoverInteractMode = "none", -- none | prompt | window | autoload (hover tamer)
	autoloadSound = "none", -- none | whoosh | warningBuzz | … (see C.AUTOLOAD_SOUNDS)
	LevelingQueue = {},
	queueSortMode = "manual", -- manual | asc | median | desc (level order)
	queueSortRaresFirst = false,
	queueActiveSort = false,
	hideLevelingToast = false,
	queueAutoAddNew = false, -- add newly learned/caught pets under 25 to the queue
	queueAutoAddSkipDupes = false, -- ...unless that species has a 25 or is already queued
	queueAutoAddMinQuality = 1, -- 1 any | 2 common+ | 3 uncommon+ | 4 rare
	lastToastedPetID = nil,
	showAfterBattle = false,
	showAfterPveOnly = true,
	openNotesInBattle = false, -- open the loaded team's notes when a trainer battle starts
	showHealthDamageEstimate = true, -- damage estimate on Explode's ability button
	showEnemyAbilityBar = true,
	enemyAbilityBarX = nil,
	enemyAbilityBarY = nil,
	showChromeStrip = true,
	showPetModels = true,
	petDisplayMode = "3d", -- 3d | 2d
	showSwapPetModels = false,
	-- Reminder popup (Revive / Bandage / Safari Hat). Each kind has one switch.
	injuryReminder = true, -- after battles, and on targeting a trainer whose loaded team is hurt
	safariHatReminder = true, -- toolbar pulse + popup when the loaded team can level
	notifySquirtDay = false,
	notifySuperSquirtDay = false,
	notifyPetBattleBonus = false,
	rematchMigrationDone = false,
	rematchMigrationDontAsk = false,
	-- Set when Rematch must be enabled + /reload to expose its SavedVariables.
	rematchImportPendingReload = false,
	-- If true, disable Rematch again after a successful pending import.
	rematchImportDisableAfter = false,
	-- Pending import after reload should only pull the leveling queue.
	rematchImportQueueOnly = false,
	importConflictOverwrite = false,
	-- Leveling preferences (minXP/maxXP/minHP/maxHP/allowMM/expectedDD, Rematch format).
	-- Team and group preferences live on the team/group; these apply to every team.
	DefaultPreferences = {},
	preferencesPaused = false,
	-- Swap in the healthiest owned copy of a team's pet when it loads.
	loadHealthiest = false,
	loadHealthiestAnyBreed = false,
	loadHealthiestAfterBattle = false,
	-- Win/loss/draw per team (team.winrecord, Rematch format).
	trackWinRecord = true,
	-- Chat line when a team beats its fastest win against a trainer.
	announceBestTimes = true,
	rematchImportWinRecords = true,
	winRecordImportDontAsk = false,
	-- Win rate shown in the Teams list: "all" | "pve" | "pvp".
	winRecordMode = "all",
	-- Teams list order inside each group: "name" | "winrate" | "battles" | "changed" | "used".
	teamSortMode = "name",
	-- Random pet slots: "strict" | "normal" | "lenient".
	randomPetRules = "normal",
	randomAggressiveCounters = false,
	randomAbilities = false,
	-- Breed tooltip when hovering pets in a pet battle.
	showBattleBreeds = true,
	-- XP bars on your pets under level 25 during a battle.
	showBattleXP = true,
	-- Companion after a team loads: "game" | "keep" | "dismiss".
	companionOnLoad = "game",
	-- Offer to import teams other Fight Club users send you.
	acceptSharedTeams = true,
	-- Load the closest owned pet in place of a team pet you don't have.
	substituteMissing = true,
	-- Notes for one owned pet, by pet GUID (species notes are in PetNotes).
	PetIDNotes = {},
}

local function copyDefaults(target, source)
	for key, value in pairs(source) do
		if target[key] == nil then
			if type(value) == "table" then
				target[key] = CopyTable(value)
			else
				target[key] = value
			end
		elseif type(value) == "table" and type(target[key]) == "table" then
			copyDefaults(target[key], value)
		end
	end
end

-- Proxy always reads/writes the live global so PLAYER_LOGIN sees loaded SavedVariables.
local settings = {}
ns.settings = setmetatable(settings, {
	__index = function(_, key)
		return FightClubSettings[key]
	end,
	__newindex = function(_, key, value)
		FightClubSettings[key] = value
	end,
})

-- Methods must use rawset so they are not written into SavedVariables.
rawset(settings, "ApplyDefaults", function()
	-- Four reminder switches became two. Anyone who had turned off an injury
	-- reminder, or the popup as a whole, keeps injury reminders off; the
	-- popup switch also covered the hat popup.
	if FightClubSettings.injuryReminder == nil and (
		FightClubSettings.chromeShowAfterBattleIfInjured ~= nil
		or FightClubSettings.warnInjuredOnTarget ~= nil
		or FightClubSettings.showReminderPopup ~= nil
	) then
		local popupOff = FightClubSettings.showReminderPopup == false
		FightClubSettings.injuryReminder = not (popupOff
			or FightClubSettings.chromeShowAfterBattleIfInjured == false
			or FightClubSettings.warnInjuredOnTarget == false)
		if popupOff then
			FightClubSettings.safariHatReminder = false
		end
	end
	-- The window scale setting was removed; drop any saved value.
	FightClubSettings.frameScale = nil
	FightClubSettings.chromeShowAfterBattleIfInjured = nil
	FightClubSettings.warnInjuredOnTarget = nil
	FightClubSettings.showReminderPopup = nil
	copyDefaults(FightClubSettings, defaults)
	-- Older builds defaulted Target Interact to "none", which silently skips load prompts
	-- inside dungeons. Promote once to Rematch-like "prompt" unless the player already
	-- chose window/autoload.
	if FightClubSettings.interactModePromoted == nil then
		FightClubSettings.interactModePromoted = true
		if FightClubSettings.interactMode == nil or FightClubSettings.interactMode == "none" then
			FightClubSettings.interactMode = "prompt"
		end
	end
	-- Click vs Mouseover: only one may be active. Prefer Click if both were set.
	if FightClubSettings.mouseoverInteractMode == nil then
		FightClubSettings.mouseoverInteractMode = "none"
	end
	local click = FightClubSettings.interactMode or "none"
	local hover = FightClubSettings.mouseoverInteractMode or "none"
	if click ~= "none" and hover ~= "none" then
		FightClubSettings.mouseoverInteractMode = "none"
	end
	-- Standalone Queue tab removed; queue lives on Pets right pane.
	if FightClubSettings.currentPanel == "queue" then
		FightClubSettings.currentPanel = C.DEFAULT_PANEL
	end
	-- Keep the older boolean in sync. Missing or true stays 3D; false becomes 2D portraits.
	if FightClubSettings.petDisplayMode ~= "2d" and FightClubSettings.petDisplayMode ~= "3d" then
		FightClubSettings.petDisplayMode = (FightClubSettings.showPetModels == false) and "2d" or "3d"
	end
	FightClubSettings.showPetModels = FightClubSettings.petDisplayMode ~= "2d"
end)

rawset(settings, "GetDefaults", function()
	return defaults
end)
