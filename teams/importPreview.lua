local _, ns = ...
local C = ns.constants

-- Import preview: lists every team in a paste with a checkbox, so only the
-- ticked teams are imported, or one team is loaded without saving it.

local module = {}
ns.importPreview = module

local ROW_HEIGHT = 22
local WIDTH = 540
local LIST_WIDTH = WIDTH - 58

local ICON_LEVELING = "Interface\\Icons\\INV_Pet_Achievement_RaiseAPetLevel_15"
local ICON_RANDOM = "Interface\\Icons\\INV_Misc_Dice_02"
local ICON_UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"

local function chat(msg)
	print(C.CHAT_PREFIX .. " " .. msg)
end

-- Icon and name for one slot of an unsaved team, and whether the pet is missing.
local function slotInfo(petID)
	local special = ns.tags:IsSpecial(petID)
	if special == "leveling" then
		return ICON_LEVELING, "Leveling pet"
	elseif special == "random" then
		return ICON_RANDOM, "Random pet"
	elseif special == "ignored" then
		return ICON_UNKNOWN, "Ignored slot"
	end
	if type(petID) == "string" and petID:find("^BattlePet%-") then
		local _, customName, level, _, _, _, _, name, icon = C_PetJournal.GetPetInfoByPetID(petID)
		return icon or ICON_UNKNOWN, format("%s (level %d)", customName or name or "?", level or 0)
	end
	if type(petID) == "number" and petID > 0 then
		local name, icon = C_PetJournal.GetPetInfoBySpeciesID(petID)
		return icon or ICON_UNKNOWN, (name or "?") .. " (not owned)", true
	end
	return ICON_UNKNOWN, "Empty slot"
end

local function selectedEntries(frame)
	local list = {}
	for _, entry in ipairs(frame.entries or {}) do
		if entry.kind == "team" and entry.checked then
			list[#list + 1] = entry
		end
	end
	return list
end

local function updateButtons(frame)
	local selected = selectedEntries(frame)
	local count = #selected
	frame.ImportSelected:SetText(format("Import %d", count))
	frame.ImportSelected:SetEnabled(count > 0)
	frame.LoadOnly:SetEnabled(count == 1)
	local new, exists, missing = 0, 0, 0
	for _, entry in ipairs(selected) do
		if entry.exists then
			exists = exists + 1
		else
			new = new + 1
		end
		if entry.missing > 0 then
			missing = missing + 1
		end
	end
	frame.Summary:SetText(format(
		"%d of %d teams ticked: %d new, %d with a name you already have, %d missing pets.",
		count, frame.numTeams or 0, new, exists, missing
	))
end

local function setGroupChecked(frame, groupIndex, checked)
	for _, entry in ipairs(frame.entries) do
		if entry.kind == "team" and entry.group == groupIndex then
			entry.checked = checked
		end
	end
end

local function rowOnEnter(row)
	local entry = row.entry
	if not entry then
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	if entry.kind == "group" then
		GameTooltip:SetText(entry.name, 1, 0.82, 0)
		GameTooltip:AddLine("Click to tick or untick every team in this group.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
		return
	end
	GameTooltip:SetText(entry.name, 1, 1, 1)
	for slot = 1, 3 do
		local _, label, missing = slotInfo(entry.team.pets[slot])
		if missing then
			GameTooltip:AddLine(label, 1, 0.35, 0.35)
		else
			GameTooltip:AddLine(label, 0.85, 0.85, 0.85)
		end
	end
	if entry.exists then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("You already have a team with this name. Import asks whether to overwrite, keep both or skip it.", 1, 0.82, 0, true)
	end
	GameTooltip:Show()
end

local function createRow(frame, index)
	local row = CreateFrame("Button", nil, frame.Child)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
	row:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)

	row.Highlight = row:CreateTexture(nil, "HIGHLIGHT")
	row.Highlight:SetAllPoints()
	row.Highlight:SetColorTexture(1, 1, 1, 0.06)

	row.Check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.Check:SetSize(22, 22)
	row.Check:SetPoint("LEFT", 0, 0)
	row.Check:SetScript("OnClick", function(check)
		local entry = row.entry
		if entry then
			entry.checked = check:GetChecked() and true or false
			updateButtons(frame)
		end
	end)

	row.Icons = {}
	for slot = 1, 3 do
		local icon = row:CreateTexture(nil, "ARTWORK")
		icon:SetSize(16, 16)
		icon:SetPoint("LEFT", row.Check, "RIGHT", 4 + (slot - 1) * 18, 0)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		row.Icons[slot] = icon
	end

	row.Status = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.Status:SetPoint("RIGHT", -4, 0)
	row.Status:SetJustifyH("RIGHT")

	row.Name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.Name:SetPoint("LEFT", row.Icons[3], "RIGHT", 6, 0)
	row.Name:SetPoint("RIGHT", row.Status, "LEFT", -6, 0)
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)

	row:SetScript("OnClick", function()
		local entry = row.entry
		if not entry then
			return
		end
		if entry.kind == "group" then
			-- Tick every team in the group unless all are ticked already.
			local all = true
			for _, other in ipairs(frame.entries) do
				if other.kind == "team" and other.group == entry.index and not other.checked then
					all = false
				end
			end
			setGroupChecked(frame, entry.index, not all)
		else
			entry.checked = not entry.checked
		end
		module:RefreshRows()
	end)
	row:SetScript("OnEnter", rowOnEnter)
	row:SetScript("OnLeave", GameTooltip_Hide)
	return row
end

function module:RefreshRows()
	local frame = self.window
	if not frame then
		return
	end
	frame.rows = frame.rows or {}
	local entries = frame.entries or {}
	for i, entry in ipairs(entries) do
		local row = frame.rows[i] or createRow(frame, i)
		frame.rows[i] = row
		row.entry = entry
		if entry.kind == "group" then
			row.Check:Hide()
			for slot = 1, 3 do
				row.Icons[slot]:Hide()
			end
			row.Name:ClearAllPoints()
			row.Name:SetPoint("LEFT", 4, 0)
			row.Name:SetPoint("RIGHT", row.Status, "LEFT", -6, 0)
			row.Name:SetText("|cffffd200" .. entry.name .. "|r")
			row.Status:SetText("")
		else
			row.Check:Show()
			row.Check:SetChecked(entry.checked)
			for slot = 1, 3 do
				local icon, _, missing = slotInfo(entry.team.pets[slot])
				row.Icons[slot]:SetTexture(icon)
				row.Icons[slot]:SetDesaturated(missing and true or false)
				row.Icons[slot]:Show()
			end
			row.Name:ClearAllPoints()
			row.Name:SetPoint("LEFT", row.Icons[3], "RIGHT", 6, 0)
			row.Name:SetPoint("RIGHT", row.Status, "LEFT", -6, 0)
			row.Name:SetText(entry.name)
			local status = entry.exists and "|cffe8d040exists|r" or "|cff40d040new|r"
			if entry.missing > 0 then
				status = format("|cffe05050%d missing|r  %s", entry.missing, status)
			end
			row.Status:SetText(status)
		end
		row:Show()
	end
	for i = #entries + 1, #frame.rows do
		frame.rows[i]:Hide()
		frame.rows[i].entry = nil
	end
	frame.Child:SetHeight(math.max(10, #entries * ROW_HEIGHT))
	updateButtons(frame)
end

local function ensureWindow()
	if module.window then
		return module.window
	end
	local frame = CreateFrame("Frame", "FightClubImportPreview", UIParent, "BackdropTemplate")
	frame:SetSize(WIDTH, 440)
	frame:SetPoint("CENTER", 0, 20)
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	if ns.ink and ns.ink.StyleDialogFrame then
		ns.ink:StyleDialogFrame(frame)
	else
		frame:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true,
			tileSize = 16,
			edgeSize = 16,
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		frame:SetBackdropColor(0.05, 0.055, 0.07, 0.97)
		frame:SetBackdropBorderColor(0.78, 0.7, 0.45, 1)
	end
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	tinsert(UISpecialFrames, "FightClubImportPreview")

	frame.Title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	frame.Title:SetPoint("TOP", 0, -16)
	frame.Title:SetText("Import Preview")

	frame.Close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.Close:SetPoint("TOPRIGHT", -2, -2)

	frame.Hint = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.Hint:SetPoint("TOPLEFT", 22, -40)
	frame.Hint:SetPoint("TOPRIGHT", -22, -40)
	frame.Hint:SetJustifyH("LEFT")
	frame.Hint:SetText("Tick the teams to import. Grey icons are pets you don't own. Click a group name to tick its whole group.")

	local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 20, -62)
	scroll:SetPoint("BOTTOMRIGHT", -38, 92)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(LIST_WIDTH, 10)
	scroll:SetScrollChild(child)
	frame.Scroll = scroll
	frame.Child = child

	frame.Summary = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.Summary:SetPoint("BOTTOMLEFT", 22, 66)
	frame.Summary:SetPoint("BOTTOMRIGHT", -22, 66)
	frame.Summary:SetJustifyH("LEFT")

	local function makeBtn(text, width, onClick)
		local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		button:SetSize(width, 22)
		button:SetText(text)
		button:SetScript("OnClick", onClick)
		return button
	end

	frame.All = makeBtn("All", 50, function()
		for _, entry in ipairs(frame.entries or {}) do
			entry.checked = true
		end
		module:RefreshRows()
	end)
	frame.All:SetPoint("BOTTOMLEFT", 22, 34)

	frame.None = makeBtn("None", 54, function()
		for _, entry in ipairs(frame.entries or {}) do
			entry.checked = false
		end
		module:RefreshRows()
	end)
	frame.None:SetPoint("LEFT", frame.All, "RIGHT", 4, 0)

	frame.NewOnly = makeBtn("New Only", 76, function()
		for _, entry in ipairs(frame.entries or {}) do
			entry.checked = not entry.exists
		end
		module:RefreshRows()
	end)
	frame.NewOnly:SetPoint("LEFT", frame.None, "RIGHT", 4, 0)

	frame.ImportSelected = makeBtn("Import", 90, function()
		local selected = selectedEntries(frame)
		if #selected == 0 or not frame.onImport then
			return
		end
		local lines = {}
		for i, entry in ipairs(selected) do
			lines[i] = entry.line
		end
		frame:Hide()
		frame.onImport(table.concat(lines, "\n"))
	end)
	frame.ImportSelected:SetPoint("LEFT", frame.NewOnly, "RIGHT", 12, 0)

	frame.LoadOnly = makeBtn("Load Without Saving", 140, function()
		local selected = selectedEntries(frame)
		if #selected ~= 1 then
			return
		end
		if InCombatLockdown() or C_PetBattles.IsInBattle() then
			chat("Can't load a team in combat or during a pet battle.")
			return
		end
		-- Parse again so the pets picked match your collection right now.
		local team = ns.teamStrings:ParseTeamTable(selected[1].line) or selected[1].team
		if ns.loadTeam:LoadTeamTable(team) then
			chat(format("Loaded %s without saving it.", team.name or "the team"))
		end
	end)
	frame.LoadOnly:SetPoint("LEFT", frame.ImportSelected, "RIGHT", 4, 0)
	frame.LoadOnly:SetScript("OnEnter", function(button)
		GameTooltip:SetOwner(button, "ANCHOR_TOP")
		GameTooltip:SetText("Load Without Saving", 1, 1, 1)
		GameTooltip:AddLine("Tick one team to put its pets and abilities in your battle slots without adding it to your teams. Notes and scripts are not kept.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	frame.LoadOnly:SetScript("OnLeave", GameTooltip_Hide)

	frame:Hide()
	module.window = frame
	return frame
end

-- Shows every team in the paste. onImport(text) gets the ticked team lines.
-- Returns false when the paste holds no teams.
function module:Show(text, onImport)
	local entries = ns.teamStrings:ListImportEntries(text)
	local numTeams = 0
	for i, entry in ipairs(entries) do
		entry.index = i
		if entry.kind == "team" then
			numTeams = numTeams + 1
			entry.checked = true
		end
	end
	if numTeams == 0 then
		return false
	end
	-- Drop group headers that hold no teams.
	local kept = {}
	for i, entry in ipairs(entries) do
		local hasTeams = entry.kind == "team"
		if entry.kind == "group" then
			local nextEntry = entries[i + 1]
			hasTeams = nextEntry and nextEntry.kind == "team" and nextEntry.group == i
		end
		if hasTeams then
			kept[#kept + 1] = entry
		end
	end
	local frame = ensureWindow()
	frame.entries = kept
	frame.numTeams = numTeams
	frame.onImport = onImport
	frame.Scroll:SetVerticalScroll(0)
	self:RefreshRows()
	frame:Show()
	frame:Raise()
	return true
end
