local _, ns = ...

ns.constants = {
	DISPLAY_NAME = "Fight Club",
	CHAT_PREFIX = "|cff66bbffFight Club|r",
	ICON = "Interface\\AddOns\\FightClub\\media\\icon",
	-- Last known-good journal chrome/list look (toc 0.12.25-visual-baseline).
	VISUAL_BASELINE = "0.12.25-visual-baseline",

	PANEL_PETS = "pets",
	PANEL_TEAMS = "teams",
	PANEL_TARGETS = "targets",
	PANEL_OPTIONS = "options",

	DEFAULT_PANEL = "pets",

	-- LOCKED (Vito): Pets three panes @ 280 each; FRAME_WIDTH 864.
	-- Content = FRAME_WIDTH−16; Frame = 16 + 3*280 + 2*4 gaps.
	-- Height 624 (+44 vs 580): +1 Pets and +1 Queue row (no scrap-nudge).
	FRAME_WIDTH = 864,
	FRAME_HEIGHT = 624,
	FRAME_MINIMIZED_HEIGHT = 58,
	DEFAULT_SCALE = 1,

	-- Blizzard pet utility spells / items (chrome strip).
	REVIVE_BATTLE_PETS_SPELL_ID = 125439,
	REVIVE_SPELL_ID = 125439,
	BATTLE_PET_BANDAGE_ITEM_ID = 86143,
	BANDAGE_ITEM_ID = 86143,
	SAFARI_HAT_ITEM_ID = 92738,
	SAFARI_HAT_SPELL_ID = 158486,
	PET_TREAT_ITEM_ID = 98114,
	LESSER_PET_TREAT_ITEM_ID = 98112,
	DEFAULT_LEVELING_STONE_ITEM_ID = 116429,
	DEFAULT_RARITY_STONE_ITEM_ID = 98715,
	FEL_TOUCHED_STONE_ITEM_ID = 127755, -- Fel-Touched Battle-Training Stone
	-- Type-specific stones first (indexes 1..numPetTypes), then generics.
	RARITY_STONES = { 92682, 92683, 92677, 92681, 92676, 92678, 92665, 92675, 92679, 92680, 98715, 92741 },
	LEVELING_STONES = { 116416, 116419, 116421, 116423, 116418, 116422, 116420, 116374, 116424, 116417, 116429, 127755, 122457 },
	PET_ACHIEVEMENT_CATEGORY = 15117,

	CHROME_HEIGHT = 32,
	CHROME_ICON_SIZE = 28,
	CHROME_ICON_GAP = 4,

	-- Autoload success cues. Names match DBM Special Announcements entries that
	-- arrive via SharedMedia (Wildu) on this machine — not numeric FileDataIDs in
	-- DBM-Core. Fight Club plays shipped copies with PlaySoundFile (same API DBM uses).
	-- None first; remaining labels A–Z (Cancel stays last in the Options menu builder).
	AUTOLOAD_SOUNDS = {
		{ key = "none", label = "None" },
		{ key = "beep", label = "Beep", file = "Interface\\AddOns\\FightClub\\media\\sounds\\Beep.ogg" },
		{ key = "blipUp", label = "Blip Up", file = "Interface\\AddOns\\FightClub\\media\\sounds\\BlipUp.ogg" },
		{ key = "chimeReady", label = "Chime Ready", file = "Interface\\AddOns\\FightClub\\media\\sounds\\ChimeReady.ogg" },
		{ key = "heartbeatPunchy", label = "Heartbeat Punchy", file = "Interface\\AddOns\\FightClub\\media\\sounds\\HeartbeatPunchy.ogg" },
		{ key = "powerUp", label = "Power Up", file = "Interface\\AddOns\\FightClub\\media\\sounds\\PowerUp.ogg" },
		{ key = "sonarPing", label = "Sonar Ping", file = "Interface\\AddOns\\FightClub\\media\\sounds\\SonarPing.ogg" },
		{ key = "sparkleChord", label = "Sparkle Chord", file = "Interface\\AddOns\\FightClub\\media\\sounds\\SparkleChord.ogg" },
		{ key = "warningBuzz", label = "Warning Buzz", file = "Interface\\AddOns\\FightClub\\media\\sounds\\WarningBuzz.ogg" },
		{ key = "whoosh", label = "Whoosh", file = "Interface\\AddOns\\FightClub\\media\\sounds\\Whoosh.ogg" },
	},
}

ns.panelOrder = {
	ns.constants.PANEL_PETS,
	ns.constants.PANEL_TEAMS,
	ns.constants.PANEL_TARGETS,
	ns.constants.PANEL_OPTIONS,
}

ns.panelTitles = {
	[ns.constants.PANEL_PETS] = "Pets",
	[ns.constants.PANEL_TEAMS] = "Teams",
	[ns.constants.PANEL_TARGETS] = "Targets",
	[ns.constants.PANEL_OPTIONS] = "Options",
}
