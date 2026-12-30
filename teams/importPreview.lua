local _, ns = ...
local C = ns.constants

-- Import preview: lists every team in a paste with a checkbox, so only the
-- ticked teams are imported, or one team is loaded without saving it.

local module = {}
ns.importPreview = module

local ROW_HEIGHT = 22
local WIDTH = 600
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

-- Species, abilities and breed the import asked for in one slot.
local function wantedSlot(entry, slot)
	local parsed = ns.tags:Parse(entry.original.tags[slot])
	local speciesID = parsed and parsed.speciesID
	if not speciesID then
		local petID = entry.original.pets[slot]
		speciesID = type(petID) == "number" and petID > 0 and petID or nil
	end
	return speciesID, parsed and parsed.abilities, parsed and parsed.breedID
end

-- Pets the rest of the team already uses, so a substitute never doubles up.
local function otherTeamPets(entry, slot)
	local exclude = {}
	for other = 1, 3 do
		local petID = entry.team.pets[other]
		if other ~= slot and type(petID) == "string" and petID:find("^BattlePet%-") then
			exclude[petID] = true
		end
	end
	return exclude
end

local function countMissing(entry)
	local missing = 0
	for slot = 1, 3 do
		local petID = entry.team.pets[slot]
		if type(petID) == "number" and petID > 0 then
			missing = missing + 1
		end
	end
	entry.missing = missing
end

-- Puts a substitute (from ns.substitutes:Find) in a missing slot, rewriting the
-- import line so the saved team uses it. nil puts the original pet back.
local function setSubstitute(entry, slot, sub)
	entry.swapped = entry.swapped or {}
	if sub then
		local tag = ns.rematchTags:EncodeFromSlot(sub.petID, sub.abilities)
		local line = tag and ns.teamStrings:ReplaceSlotInLine(entry.line, slot, tag)
		if not line then
			return
		end
		entry.line = line
		entry.swapped[slot] = sub.petID
	else
		local originalTags = { entry.originalLine:match(":([%w,]*):(%w*):(%w*):(%w*):") }
		local line = ns.teamStrings:ReplaceSlotInLine(entry.line, slot, originalTags[slot + 1])
		if line then
			entry.line = line
		end
		entry.swapped[slot] = nil
	end
	entry.team = ns.teamStrings:ParseTeamTable(entry.line) or entry.team
	countMissing(entry)
end

local function numSwapped(entry)
	local count = 0
	for _ in pairs(entry.swapped or {}) do
		count = count + 1
	end
	return count
end

local function fillMissing(entry)
	for slot = 1, 3 do
		local petID = entry.team.pets[slot]
		if type(petID) == "number" and petID > 0 then
			local speciesID, abilities, breedID = wantedSlot(entry, slot)
			local sub = speciesID and ns.substitutes:Best(speciesID, abilities, otherTeamPets(entry, slot), breedID)
			if sub then
				setSubstitute(entry, slot, sub)
			end
		end
	end
end

-- Why a substitute was suggested, its stats and the abilities it would use.
local function showSubstituteTooltip(owner, sub, wantName)
	local info = ns.petInfo:Get(sub.petID)
	if not info or not info.valid then
		return
	end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	local r, g, b = info.qualityR or 1, info.qualityG or 1, info.qualityB or 1
	GameTooltip:SetText(format("%s (%d)", info.name or "?", info.level or 0), r, g, b)
	local family = info.petType and _G["BATTLE_PET_NAME_" .. info.petType]
	GameTooltip:AddLine(table.concat({ family or "", info.breedName or "" }, "  "), 0.85, 0.85, 0.85)
	GameTooltip:AddLine(format("Health %d   Power %d   Speed %d", info.maxHealth or 0, info.power or 0, info.speed or 0), 0.85, 0.85, 0.85)
	if (info.maxHealth or 0) > 0 and (info.health or 0) < info.maxHealth then
		GameTooltip:AddLine(info.health <= 0 and "Dead" or format("Injured: %d / %d", info.health, info.maxHealth), 1, 0.35, 0.35)
	end
	if #sub.reasons > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Why it fits in place of " .. wantName .. ":", 1, 0.82, 0)
		for _, reason in ipairs(sub.reasons) do
			GameTooltip:AddLine("  " .. reason, 0.85, 0.85, 0.85, true)
		end
	end
	local names = {}
	for i = 1, 3 do
		local abilityID = sub.abilities and sub.abilities[i]
		if abilityID and abilityID > 0 then
			local _, name = C_PetBattles.GetAbilityInfoByID(abilityID)
			names[#names + 1] = name or ("#" .. abilityID)
		end
	end
	if #names > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Abilities: " .. table.concat(names, ", "), 0.6, 0.8, 1, true)
	end
	GameTooltip:Show()
end

local function openSlotMenu(button, entry, slot)
	local speciesID, abilities, breedID = wantedSlot(entry, slot)
	local petID = entry.team.pets[slot]
	local isMissing = type(petID) == "number" and petID > 0
	if not speciesID or not (isMissing or (entry.swapped and entry.swapped[slot])) then
		return
	end
	local wantName = C_PetJournal.GetPetInfoBySpeciesID(speciesID) or "the missing pet"
	local menu = { { text = "Instead of " .. wantName, isTitle = true } }
	local subs = ns.substitutes:Find(speciesID, abilities, { limit = 4, exclude = otherTeamPets(entry, slot), breedID = breedID })
	for _, sub in ipairs(subs) do
		local info = ns.petInfo:Get(sub.petID)
		menu[#menu + 1] = {
			text = ns.substitutes:Describe(sub),
			icon = info and info.icon,
			onEnter = function(menuButton)
				showSubstituteTooltip(menuButton, sub, wantName)
			end,
			onLeave = GameTooltip_Hide,
			checked = entry.swapped and entry.swapped[slot] == sub.petID,
			func = function()
				setSubstitute(entry, slot, sub)
				module:RefreshRows()
			end,
		}
	end
	if #subs == 0 then
		menu[#menu + 1] = { text = "No pet of yours comes close", disabled = true }
	end
	menu[#menu + 1] = {
		text = "Keep " .. wantName .. " (substitute when loading)",
		checked = not (entry.swapped and entry.swapped[slot]),
		func = function()
			setSubstitute(entry, slot, nil)
			module:RefreshRows()
		end,
	}
	ns.menu:Show(menu, button, { width = 280 })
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
	local new, exists, missing, anyMissing = 0, 0, 0, false
	for _, entry in ipairs(frame.entries or {}) do
		if entry.kind == "team" and entry.missing > 0 then
			anyMissing = true
		end
	end
	frame.FillMissing:SetEnabled(anyMissing)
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
		elseif entry.swapped and entry.swapped[slot] then
			GameTooltip:AddLine(label .. " (substitute)", 0.4, 0.8, 1)
		else
			GameTooltip:AddLine(label, 0.85, 0.85, 0.85)
		end
	end
	if entry.missing > 0 or numSwapped(entry) > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click a pet you don't own to pick one of yours to save in its place. The team's notes still name the original pet.", 0.6, 0.8, 1, true)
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
		local icon = CreateFrame("Button", nil, row)
		icon:SetSize(16, 16)
		icon:SetPoint("LEFT", row.Check, "RIGHT", 4 + (slot - 1) * 18, 0)
		icon.Tex = icon:CreateTexture(nil, "ARTWORK")
		icon.Tex:SetAllPoints()
		icon.Tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		icon.Swap = icon:CreateTexture(nil, "OVERLAY")
		icon.Swap:SetPoint("TOPLEFT", -1, 1)
		icon.Swap:SetPoint("BOTTOMRIGHT", 1, -1)
		icon.Swap:SetColorTexture(0.3, 0.7, 1, 0.35)
		icon.Swap:Hide()
		icon:SetScript("OnClick", function(self)
			if row.entry and row.entry.kind == "team" then
				openSlotMenu(self, row.entry, slot)
			end
		end)
		icon:SetScript("OnEnter", function()
			rowOnEnter(row)
		end)
		icon:SetScript("OnLeave", GameTooltip_Hide)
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
				row.Icons[slot].Tex:SetTexture(icon)
				row.Icons[slot].Tex:SetDesaturated(missing and true or false)
				row.Icons[slot].Swap:SetShown(entry.swapped and entry.swapped[slot] and true or false)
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
			local swapped = numSwapped(entry)
			if swapped > 0 then
				status = format("|cff4db3ff%d swapped|r  %s", swapped, status)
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
	frame.Hint:SetText("Tick the teams to import. Grey icons are pets you don't own: click one to save one of your pets in its place. Click a group name to tick its whole group.")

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
	frame.FillMissing = makeBtn("Fill Missing", 90, function()
		for _, entry in ipairs(frame.entries or {}) do
			if entry.kind == "team" and entry.missing > 0 then
				fillMissing(entry)
			end
		end
		module:RefreshRows()
	end)
	frame.FillMissing:SetPoint("LEFT", frame.NewOnly, "RIGHT", 4, 0)
	frame.FillMissing:SetScript("OnEnter", function(button)
		GameTooltip:SetOwner(button, "ANCHOR_TOP")
		GameTooltip:SetText("Fill Missing", 1, 1, 1)
		GameTooltip:AddLine("Every pet you don't own is replaced with your closest pet, the same one Check Pets suggests first. Click a pet icon to choose a different one or put the original back.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	frame.FillMissing:SetScript("OnLeave", GameTooltip_Hide)

	frame.ImportSelected:SetPoint("LEFT", frame.FillMissing, "RIGHT", 12, 0)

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
			entry.originalLine = entry.line
			entry.original = { pets = CopyTable(entry.team.pets), tags = CopyTable(entry.team.tags) }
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
