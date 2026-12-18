local _, ns = ...
local C = ns.constants

-- Leveling preferences decide which queued pets may fill a team's leveling slot.
-- Same fields as Rematch so imported preferences work unchanged:
--   minXP / maxXP  level range (maxXP may be fractional, e.g. 24.5)
--   minHP / maxHP  max health range
--   allowMM        Magic and Mechanical pets skip the minimum health and level checks
--   expectedDD     pet type of the damage expected; adjusts health for type matchups
-- Default preferences apply to every team; a group's override them and a team's
-- override both.

ns.preferences = {}

local FIELDS = { "minXP", "maxXP", "minHP", "maxHP", "allowMM", "expectedDD" }
local MAGIC, MECHANICAL = 6, 10

local combined = {}

local function isUsed(prefs)
	return type(prefs) == "table" and next(prefs) ~= nil
end

function ns.preferences:IsUsed(prefs)
	return isUsed(prefs)
end

-- Team whose preferences apply: the team being loaded, else the loaded team.
function ns.preferences:GetActiveTeamID()
	local loading = ns.loadTeam and ns.loadTeam.GetLoadingTeamID and ns.loadTeam:GetLoadingTeamID()
	return loading or ns.settings.currentTeamID
end

function ns.preferences:GetDefault()
	if type(ns.settings.DefaultPreferences) ~= "table" then
		ns.settings.DefaultPreferences = {}
	end
	return ns.settings.DefaultPreferences
end

function ns.preferences:GetTeamPreferences(teamID)
	local team = teamID and ns.savedTeams[teamID]
	return team and team.preferences or nil
end

-- The group a team is listed under in the Teams panel (favorites show in Favorites).
function ns.preferences:GetTeamGroupID(team)
	if not team then
		return nil
	end
	return team.favorite and "group:favorites" or team.groupID
end

function ns.preferences:GetGroupPreferences(groupID)
	local group = groupID and ns.savedGroups[groupID]
	return group and group.preferences or nil
end

-- Default, then group, then team (later wins). Returns a shared table: copy to keep.
function ns.preferences:GetCombined(teamID)
	wipe(combined)
	local function apply(prefs)
		if isUsed(prefs) then
			for k, v in pairs(prefs) do
				combined[k] = v
			end
		end
	end
	apply(self:GetDefault())
	local team = teamID and ns.savedTeams[teamID]
	if team then
		apply(self:GetGroupPreferences(self:GetTeamGroupID(team)))
		apply(team.preferences)
	end
	return combined
end

function ns.preferences:IsPaused()
	return ns.settings.preferencesPaused == true
end

function ns.preferences:SetPaused(paused)
	ns.settings.preferencesPaused = paused and true or false
	if ns.queue then
		ns.queue:Process()
	end
end

-- True when preferences are active (not paused) and any apply to teamID.
function ns.preferences:AreActive(teamID)
	if self:IsPaused() then
		return false
	end
	return isUsed(self:GetCombined(teamID))
end

-- True when petID meets prefs (combined preferences for the active team if nil).
function ns.preferences:IsPetPreferred(petID, prefs)
	if self:IsPaused() then
		return true
	end
	prefs = prefs or self:GetCombined(self:GetActiveTeamID())
	if not isUsed(prefs) then
		return true
	end
	local info = ns.petInfo:Get(petID)
	if not info or not info.valid or not info.isOwned then
		return false
	end

	local maxHealth = info.maxHealth or 0
	local level = info.level or 0
	local fullLevel = level
	if (info.maxXp or 0) > 0 then
		fullLevel = level + (info.xp or 0) / info.maxXp
	end
	local exemptMM = prefs.allowMM and (info.petType == MAGIC or info.petType == MECHANICAL)

	if prefs.minHP and not exemptMM then
		local effective = maxHealth
		if prefs.expectedDD then
			-- Damage strong vs this family hits 1.5x, so the pet effectively has less health.
			local matchup = ns.typeChart:GetAbilityVsFamily(prefs.expectedDD, info.petType)
			if matchup == "strong" then
				effective = maxHealth / 1.5
			elseif matchup == "weak" then
				effective = maxHealth * 1.5
			end
		end
		if effective < prefs.minHP then
			return false
		end
	end
	if prefs.maxHP and maxHealth > prefs.maxHP then
		return false
	end
	if prefs.minXP and not exemptMM and fullLevel < prefs.minXP then
		return false
	end
	if prefs.maxXP then
		local compare = fullLevel
		if prefs.maxXP == math.floor(prefs.maxXP) then
			compare = level
		end
		if compare > prefs.maxXP then
			return false
		end
	end
	return true
end

local function petTypeName(petType)
	return _G["BATTLE_PET_NAME_" .. (petType or 0)] or "?"
end

-- One line per preference, or nil when none apply.
function ns.preferences:Describe(prefs)
	if not isUsed(prefs) then
		return nil
	end
	local lines = {}
	if prefs.minXP then
		lines[#lines + 1] = "Minimum level: " .. prefs.minXP
	end
	if prefs.maxXP then
		lines[#lines + 1] = "Maximum level: " .. prefs.maxXP
	end
	if prefs.minHP then
		lines[#lines + 1] = "Minimum health: " .. prefs.minHP
	end
	if prefs.maxHP then
		lines[#lines + 1] = "Maximum health: " .. prefs.maxHP
	end
	if prefs.expectedDD then
		lines[#lines + 1] = "Expected damage: " .. petTypeName(prefs.expectedDD)
	end
	if prefs.allowMM then
		lines[#lines + 1] = "Any Magic or Mechanical pet allowed"
	end
	return lines
end

--[[ Editor dialog ]]

local editor

local function scopeTable(scope, id, create)
	if scope == "default" then
		return ns.preferences:GetDefault()
	end
	local owner
	if scope == "team" then
		owner = id and ns.savedTeams[id]
	elseif scope == "group" then
		owner = id and ns.savedGroups[id]
	end
	if not owner then
		return nil
	end
	if create and type(owner.preferences) ~= "table" then
		owner.preferences = {}
	end
	return owner.preferences
end

local function scopeTitle(scope, id)
	if scope == "team" then
		local team = id and ns.savedTeams[id]
		return "Team: " .. ((team and team.name) or "?"), "Overrides group and default preferences."
	elseif scope == "group" then
		local group = id and ns.savedGroups[id]
		return "Group: " .. ((group and group.name) or "?"), "Applies to this group's teams. Overrides default preferences."
	end
	return "Default", "Applies to every team unless its group or team sets its own."
end

local function makeNumberRow(parent, label, anchor, yOffset)
	local text = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	text:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, yOffset)
	text:SetWidth(130)
	text:SetJustifyH("LEFT")
	text:SetText(label)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	box:SetSize(70, 20)
	box:SetAutoFocus(false)
	box:SetMaxLetters(6)
	box:SetPoint("LEFT", text, "RIGHT", 8, 0)
	box:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	box:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)
	return text, box
end

local function readNumber(box)
	local value = tonumber((box:GetText() or ""):match("^%s*(.-)%s*$"))
	if value and value > 0 then
		return value
	end
	return nil
end

local function updateExpectedButton()
	local value = editor.expectedDD
	editor.Expected:SetText(value and petTypeName(value) or "Any")
end

local function ensureEditor()
	if editor then
		return editor
	end
	editor = CreateFrame("Frame", "FightClubPreferencesDialog", UIParent, "BackdropTemplate")
	editor:SetSize(360, 330)
	editor:SetPoint("CENTER")
	editor:SetFrameStrata("DIALOG")
	editor:EnableMouse(true)
	editor:SetMovable(true)
	editor:RegisterForDrag("LeftButton")
	editor:SetScript("OnDragStart", editor.StartMoving)
	editor:SetScript("OnDragStop", editor.StopMovingOrSizing)
	if ns.ink and ns.ink.StyleDialogFrame then
		ns.ink:StyleDialogFrame(editor)
	end
	tinsert(UISpecialFrames, "FightClubPreferencesDialog")

	editor.Title = editor:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	editor.Title:SetPoint("TOP", 0, -16)
	editor.Title:SetText("Leveling Preferences")

	editor.Scope = editor:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	editor.Scope:SetPoint("TOPLEFT", 24, -44)
	editor.Scope:SetPoint("TOPRIGHT", -24, -44)
	editor.Scope:SetJustifyH("LEFT")

	editor.ScopeHelp = editor:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	editor.ScopeHelp:SetPoint("TOPLEFT", editor.Scope, "BOTTOMLEFT", 0, -4)
	editor.ScopeHelp:SetPoint("TOPRIGHT", editor.Scope, "BOTTOMRIGHT", 0, -4)
	editor.ScopeHelp:SetJustifyH("LEFT")

	local minLevelText
	minLevelText, editor.MinXP = makeNumberRow(editor, "Minimum level", editor.ScopeHelp, -14)
	local maxLevelText
	maxLevelText, editor.MaxXP = makeNumberRow(editor, "Maximum level", minLevelText, -12)
	local minHPText
	minHPText, editor.MinHP = makeNumberRow(editor, "Minimum health", maxLevelText, -12)
	local maxHPText
	maxHPText, editor.MaxHP = makeNumberRow(editor, "Maximum health", minHPText, -12)

	local expectedText = editor:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	expectedText:SetPoint("TOPLEFT", maxHPText, "BOTTOMLEFT", 0, -14)
	expectedText:SetWidth(130)
	expectedText:SetJustifyH("LEFT")
	expectedText:SetText("Expected damage")
	editor.Expected = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
	editor.Expected:SetSize(110, 22)
	editor.Expected:SetPoint("LEFT", expectedText, "RIGHT", 4, 0)
	editor.Expected:SetScript("OnClick", function(btn)
		local menu = { { text = "Expected damage", isTitle = true } }
		menu[#menu + 1] = {
			text = "Any",
			checked = editor.expectedDD == nil,
			func = function()
				editor.expectedDD = nil
				updateExpectedButton()
			end,
		}
		for petType = 1, 10 do
			menu[#menu + 1] = {
				text = petTypeName(petType),
				checked = editor.expectedDD == petType,
				func = function()
					editor.expectedDD = petType
					updateExpectedButton()
				end,
			}
		end
		ns.menu:Show(menu, btn)
	end)

	editor.AllowMM = CreateFrame("CheckButton", nil, editor, "UICheckButtonTemplate")
	editor.AllowMM:SetSize(24, 24)
	editor.AllowMM:SetPoint("TOPLEFT", expectedText, "BOTTOMLEFT", -4, -10)
	local mmText = editor.AllowMM:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	mmText:SetPoint("LEFT", editor.AllowMM, "RIGHT", 2, 0)
	mmText:SetText("Allow any Magic or Mechanical pet")

	editor.Help = editor:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	editor.Help:SetPoint("TOPLEFT", editor.AllowMM, "BOTTOMLEFT", 4, -8)
	editor.Help:SetPoint("RIGHT", editor, "RIGHT", -24, 0)
	editor.Help:SetJustifyH("LEFT")
	editor.Help:SetText("Leave a box empty for no limit. Queued pets that fail these are skipped for leveling slots while another queued pet passes.")

	local function makeBtn(text, width)
		local button = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
		button:SetSize(width, 24)
		button:SetText(text)
		return button
	end
	editor.Save = makeBtn(SAVE or "Save", 90)
	editor.Save:SetPoint("BOTTOMLEFT", 24, 18)
	editor.Save:SetScript("OnClick", function()
		ns.preferences:SaveEditor()
	end)
	editor.Clear = makeBtn("Clear", 90)
	editor.Clear:SetPoint("LEFT", editor.Save, "RIGHT", 8, 0)
	editor.Clear:SetScript("OnClick", function()
		for _, box in ipairs({ editor.MinXP, editor.MaxXP, editor.MinHP, editor.MaxHP }) do
			box:SetText("")
		end
		editor.AllowMM:SetChecked(false)
		editor.expectedDD = nil
		updateExpectedButton()
	end)
	editor.Cancel = makeBtn(CANCEL or "Cancel", 90)
	editor.Cancel:SetPoint("BOTTOMRIGHT", -24, 18)
	editor.Cancel:SetScript("OnClick", function()
		editor:Hide()
	end)

	editor:Hide()
	return editor
end

-- scope: "default" | "group" | "team"; id: groupID or teamID.
function ns.preferences:ShowEditor(scope, id)
	if scope == "team" and not ns.savedTeams[id] then
		return
	end
	if scope == "group" and not ns.savedGroups[id] then
		return
	end
	local frame = ensureEditor()
	frame.scope, frame.id = scope, id
	local title, help = scopeTitle(scope, id)
	frame.Scope:SetText(title)
	frame.ScopeHelp:SetText(help)
	local prefs = scopeTable(scope, id, false) or {}
	local function fill(box, value)
		box:SetText(value and tostring(value) or "")
	end
	fill(frame.MinXP, prefs.minXP)
	fill(frame.MaxXP, prefs.maxXP)
	fill(frame.MinHP, prefs.minHP)
	fill(frame.MaxHP, prefs.maxHP)
	frame.AllowMM:SetChecked(prefs.allowMM and true or false)
	frame.expectedDD = prefs.expectedDD
	updateExpectedButton()
	frame:Show()
end

function ns.preferences:SaveEditor()
	local frame = editor
	if not frame then
		return
	end
	local values = {
		minXP = readNumber(frame.MinXP),
		maxXP = readNumber(frame.MaxXP),
		minHP = readNumber(frame.MinHP),
		maxHP = readNumber(frame.MaxHP),
		allowMM = frame.AllowMM:GetChecked() and true or nil,
		expectedDD = frame.expectedDD,
	}
	local prefs = scopeTable(frame.scope, frame.id, true)
	if prefs then
		for _, key in ipairs(FIELDS) do
			prefs[key] = values[key]
		end
		-- Team and group tables are dropped when empty; default always exists.
		if frame.scope ~= "default" and not isUsed(prefs) then
			local owner = frame.scope == "team" and ns.savedTeams[frame.id] or ns.savedGroups[frame.id]
			if owner then
				owner.preferences = nil
			end
		end
	end
	if frame.scope == "team" then
		ns.savedTeams:SyncSidelineField(frame.id, "preferences")
	end
	frame:Hide()
	ns.events:Fire("FIGHTCLUB_PREFERENCES_CHANGED")
	if ns.queue then
		ns.queue:Process()
	end
	if C and C.CHAT_PREFIX and ns.preferences:IsPaused() then
		print(C.CHAT_PREFIX .. " leveling preferences are paused. Resume them from the Queue menu.")
	end
end
