local _, ns = ...

local panel = {}
ns.panels.teams = panel

local ROW_HEIGHT = 26
local SLOT_HEIGHT = 72
local SLOT_GAP = 4
local LIST_WIDTH = 240
local TEAM_ICON_RESERVE = 74 -- script badge + three 16px icons + gaps; keep label/icons aligned every row

local function showMenu(menu, anchor)
	ns.menu:Show(menu, anchor)
end

-- Order of teams inside each group (setting teamSortMode). Groups keep
-- teams by name; other modes sort a copy, highest / newest first.
local SORT_MODES = {
	{ key = "name", label = "Name" },
	{ key = "winrate", label = "Win rate" },
	{ key = "battles", label = "Battles fought" },
	{ key = "changed", label = "Last changed" },
	{ key = "used", label = "Last loaded" },
}

local function sortValue(mode, teamID, team)
	if mode == "winrate" then
		local rate, battles = ns.winRecord:GetWinRate(teamID)
		-- Teams without battles go last; more battles break ties.
		return rate or -1, battles or 0
	elseif mode == "battles" then
		local record = ns.winRecord:Get(teamID, ns.winRecord:GetDisplayMode())
		return record and record.battles or 0, 0
	elseif mode == "changed" then
		return tonumber(team.lastChanged) or 0, 0
	elseif mode == "used" then
		return tonumber(team.lastLoaded) or 0, 0
	end
	return 0, 0
end

local function sortedTeams(teamIDs)
	local mode = ns.settings.teamSortMode
	if not teamIDs or not mode or mode == "name" then
		return teamIDs or {}
	end
	local list, first, second, index = {}, {}, {}, {}
	for i, teamID in ipairs(teamIDs) do
		local team = ns.savedTeams[teamID]
		if team then
			list[#list + 1] = teamID
			first[teamID], second[teamID] = sortValue(mode, teamID, team)
			index[teamID] = i
		end
	end
	table.sort(list, function(a, b)
		if first[a] ~= first[b] then
			return first[a] > first[b]
		end
		if second[a] ~= second[b] then
			return second[a] > second[b]
		end
		-- Same value: keep the name order.
		return index[a] < index[b]
	end)
	return list
end

function panel:ShowSortMenu(anchor)
	local current = ns.settings.teamSortMode or "name"
	local menu = { { text = "Sort Teams By", isTitle = true } }
	for _, entry in ipairs(SORT_MODES) do
		menu[#menu + 1] = {
			text = entry.label,
			checked = current == entry.key,
			func = function()
				ns.settings.teamSortMode = entry.key
				panel.offset = 0
				panel:UpdateList()
			end,
		}
	end
	menu[#menu + 1] = { text = "Win Rates Count", isTitle = true }
	local winMode = ns.winRecord:GetDisplayMode()
	for _, key in ipairs({ "all", "pve", "pvp" }) do
		menu[#menu + 1] = {
			text = ns.winRecord:GetModeLabel(key),
			checked = winMode == key,
			func = function()
				ns.winRecord:SetDisplayMode(key)
			end,
		}
	end
	showMenu(menu, anchor)
end

local function petTypeName(petType)
	return _G["BATTLE_PET_NAME_" .. (petType or 0)] or "Any"
end

local function slotLabel(petID)
	local special, randomType = ns.tags:IsSpecial(petID)
	if special == "leveling" then
		return "Leveling", "Interface\\Icons\\INV_Pet_Achievement_RaiseAPetLevel_15"
	end
	if special == "ignored" then
		return "Ignored", "Interface\\Icons\\INV_Misc_QuestionMark"
	end
	if special == "random" then
		local name = (randomType and randomType > 0) and ("Random " .. petTypeName(randomType)) or "Random"
		return name, "Interface\\Icons\\INV_Misc_Dice_02"
	end
	if type(petID) == "string" then
		local info = ns.petInfo:Get(petID)
		if info and info.valid then
			return info.name, info.icon
		end
	end
	if type(petID) == "number" then
		local info = ns.petInfo:Get(petID)
		if info and info.valid then
			return info.name .. " (missing)", info.icon
		end
	end
	return "Empty", "Interface\\Icons\\INV_Misc_QuestionMark"
end

function panel:GetSideline()
	return ns.savedTeams:GetSideline()
end

local function teamMatchesSearch(team, search)
	if (team.name or ""):lower():find(search, 1, true) then
		return true
	end
	if type(team.notes) == "string" and team.notes:lower():find(search, 1, true) then
		return true
	end
	for s = 1, 3 do
		local name = slotLabel(team.pets and team.pets[s])
		if name and name:lower():find(search, 1, true) then
			return true
		end
	end
	return false
end

-- Teams for the current target: linked to it, or with its name in the team name.
function panel:GetTargetTeams()
	if ns.settings.filterTeamsForTarget == false or self.showAllTeams then
		return nil
	end
	local npcID = ns.targetInfo and ns.targetInfo.currentTarget
	if not npcID then
		return nil
	end
	local list, seen = {}, {}
	local linked = ns.savedTargets:GetTeams(npcID)
	for _, teamID in ipairs(linked or {}) do
		if ns.savedTeams[teamID] and not seen[teamID] then
			seen[teamID] = true
			list[#list + 1] = teamID
		end
	end
	local npcName = ns.targetInfo:GetNpcName(npcID)
	if npcName and not npcName:find("^NPC %d") then
		npcName = npcName:lower()
		for _, groupID in ipairs(ns.savedGroups:GetOrder()) do
			local group = ns.savedGroups[groupID]
			for _, teamID in ipairs(group and group.teams or {}) do
				local team = ns.savedTeams[teamID]
				if team and not seen[teamID] and (team.name or ""):lower():find(npcName, 1, true) then
					seen[teamID] = true
					list[#list + 1] = teamID
				end
			end
		end
	end
	if #list == 0 then
		return nil
	end
	return list, npcID
end

function panel:BuildListRows()
	local rows = {}
	local order = ns.savedGroups:GetOrder()

	-- Searching: every matching team under its group, collapsed groups included.
	local search = self.searchText
	if search and search ~= "" then
		for _, groupID in ipairs(order) do
			local group = ns.savedGroups[groupID]
			local header
			for _, teamID in ipairs(sortedTeams(group and group.teams)) do
				local team = ns.savedTeams[teamID]
				if team and teamMatchesSearch(team, search) then
					if not header then
						header = { kind = "group", groupID = groupID, group = group, forceExpanded = true }
						rows[#rows + 1] = header
					end
					rows[#rows + 1] = { kind = "team", teamID = teamID, team = team, groupID = groupID }
				end
			end
		end
		self.rows = rows
		return rows
	end

	-- Targeting a trainer: only its teams, with a header that shows everything.
	local targetTeams, npcID = self:GetTargetTeams()
	if targetTeams then
		rows[#rows + 1] = { kind = "target", npcID = npcID }
		for _, teamID in ipairs(targetTeams) do
			rows[#rows + 1] = { kind = "team", teamID = teamID, team = ns.savedTeams[teamID] }
		end
		self.rows = rows
		return rows
	end

	for _, groupID in ipairs(order) do
		local group = ns.savedGroups[groupID]
		if group then
			rows[#rows + 1] = { kind = "group", groupID = groupID, group = group }
			if group.isExpanded then
				local teams = sortedTeams(group.teams)
				for i = 1, #teams do
					local teamID = teams[i]
					local team = ns.savedTeams[teamID]
					if team then
						rows[#rows + 1] = { kind = "team", teamID = teamID, team = team, groupID = groupID }
					end
				end
			end
		end
	end
	self.rows = rows
	return rows
end

function panel:LayoutList()
	local list = self.list
	if not list then
		return
	end
	-- Only fully-visible rows (the old +1 overflow clipped the last entry).
	local height = math.max(0, (list:GetHeight() or 200) - 4)
	local need = math.max(1, math.floor(height / ROW_HEIGHT))
	list.buttons = list.buttons or {}
	list.visibleCount = need
	while #list.buttons < need do
		local i = #list.buttons + 1
		local button = CreateFrame("Button", nil, list)
		button:SetHeight(ROW_HEIGHT)
		button:SetPoint("TOPLEFT", 4, -(i - 1) * ROW_HEIGHT)
		button:SetPoint("TOPRIGHT", -18, -(i - 1) * ROW_HEIGHT)

		button.Background = button:CreateTexture(nil, "BACKGROUND")
		button.Background:SetAllPoints()
		ns.panelSurface:ApplyRowBackground(button.Background, "normal")

		button.Highlight = button:CreateTexture(nil, "HIGHLIGHT")
		button.Highlight:SetAllPoints()
		ns.panelSurface:ApplyRowBackground(button.Highlight, "hover")

		button.Label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		button.Label:SetPoint("LEFT", 8, 0)
		button.Label:SetPoint("RIGHT", -TEAM_ICON_RESERVE, 0)
		button.Label:SetJustifyH("LEFT")

		-- Fixed right cluster so every row’s pet icons share the same column.
		button.Icon1 = button:CreateTexture(nil, "ARTWORK")
		button.Icon1:SetSize(16, 16)
		button.Icon1:SetPoint("RIGHT", button, "RIGHT", -(16 * 2 + 4), 0)
		button.Icon2 = button:CreateTexture(nil, "ARTWORK")
		button.Icon2:SetSize(16, 16)
		button.Icon2:SetPoint("LEFT", button.Icon1, "RIGHT", 2, 0)
		button.Icon3 = button:CreateTexture(nil, "ARTWORK")
		button.Icon3:SetSize(16, 16)
		button.Icon3:SetPoint("LEFT", button.Icon2, "RIGHT", 2, 0)

		button.ScriptBadge = button:CreateTexture(nil, "ARTWORK")
		button.ScriptBadge:SetSize(14, 14)
		button.ScriptBadge:SetPoint("RIGHT", button.Icon1, "LEFT", -4, 0)
		button.ScriptBadge:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
		button.ScriptBadge:Hide()

		-- Win percentage, left of the script badge / pet icons.
		button.WinText = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		button.WinText:SetPoint("RIGHT", button, "RIGHT", -TEAM_ICON_RESERVE, 0)
		button.WinText:SetJustifyH("RIGHT")
		button.WinText:Hide()

		button:SetScript("OnEnter", function(self)
			local row = self.row
			if not row or row.kind ~= "team" then
				return
			end
			local hasTimes = ns.battleTimer and ns.battleTimer:GetStats(row.teamID)
			if not hasTimes and not ns.winRecord:Get(row.teamID) then
				return
			end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(row.team.name or row.teamID, 1, 1, 1)
			-- Battle times include the win/loss line; older teams may only
			-- have a win record (imported from Rematch, or before times existed).
			if not (hasTimes and ns.battleTimer:AddTeamTooltipLines(GameTooltip, row.teamID)) then
				ns.winRecord:AddTooltipLines(GameTooltip, row.teamID)
			end
			ns.winRecord:AddSplitTooltipLines(GameTooltip, row.teamID)
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", GameTooltip_Hide)

		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:SetScript("OnClick", function(self, mouseButton)
			panel:OnRowClick(self.row, mouseButton, self)
		end)

		list.buttons[#list.buttons + 1] = button
	end
	for i = need + 1, #list.buttons do
		list.buttons[i]:Hide()
	end
end

function panel:UpdateList()
	self:BuildListRows()
	local rows = self.rows or {}
	local list = self.list
	local visible = list.visibleCount or #(list.buttons or {})
	local offset = self.offset or 0
	local maxOffset = math.max(0, #rows - visible)
	if offset > maxOffset then
		offset = maxOffset
		self.offset = offset
	end

	if list.Scroll then
		list.Scroll:SetMinMaxValues(0, maxOffset)
		list.Scroll:SetValue(offset)
		list.Scroll:SetShown(maxOffset > 0)
	end

	for i, button in ipairs(list.buttons or {}) do
		if i > visible then
			button:Hide()
		else
			local row = rows[offset + i]
			button.row = row
			if not row then
				button:Hide()
			else
				button:Show()
				button.Icon1:Hide()
				button.Icon2:Hide()
				button.Icon3:Hide()
				if button.ScriptBadge then
					button.ScriptBadge:Hide()
				end
				button.WinText:Hide()
				button.Label:ClearAllPoints()
				button.Label:SetPoint("RIGHT", -TEAM_ICON_RESERVE, 0)
				if row.kind == "target" then
					ns.ink:SetExpandDisc(button, false, false)
					button.Label:SetPoint("LEFT", 8, 0)
					local name = ns.targetInfo:GetNpcName(row.npcID)
					button.Label:SetText("Teams for " .. name .. "  |cff8c8c8c(click to show all)|r")
					button.Label:SetFontObject(GameFontNormalSmall)
					button.Label:SetTextColor(1, 0.82, 0)
					ns.panelSurface:ApplyRowBackground(button.Background, "header")
				elseif row.kind == "group" then
					ns.ink:SetExpandDisc(button, row.forceExpanded or row.group.isExpanded, true)
					button.Label:SetPoint("LEFT", button.ExpandDisc, "RIGHT", 6, 0)
					button.Label:SetText(row.group.name or row.groupID)
					button.Label:SetFontObject(GameFontNormalSmall)
					button.Label:SetTextColor(0.95, 0.92, 0.86)
					ns.panelSurface:ApplyRowBackground(button.Background, "header")
				else
					ns.ink:SetExpandDisc(button, false, false)
					button.Label:SetPoint("LEFT", 8, 0)
					local selected = self.selectedTeamID == row.teamID
					local loaded = ns.settings.currentTeamID == row.teamID
					local prefix = loaded and "* " or ""
					button.Label:SetText(prefix .. (row.team.name or row.teamID))
					button.Label:SetFontObject(GameFontHighlightSmall)
					button.Label:SetTextColor(1, 1, 1)
					ns.panelSurface:ApplyRowBackground(button.Background, selected and "selected" or "normal")
					for s = 1, 3 do
						local icon = button["Icon" .. s]
						local _, texture = slotLabel(row.team.pets and row.team.pets[s])
						icon:SetTexture(texture)
						icon:Show()
					end
					if button.ScriptBadge and ns.pbs and ns.pbs:HasScript(row.teamID) then
						button.ScriptBadge:Show()
					end
					local winText = ns.winRecord:FormatPercent(row.teamID)
					if winText then
						button.WinText:SetText(winText)
						button.WinText:Show()
						button.Label:SetPoint("RIGHT", button.WinText, "LEFT", -4, 0)
					end
				end
			end
		end
	end
end

function panel:OnRowClick(row, mouseButton, anchor)
	if not row then
		return
	end
	if row.kind == "target" then
		-- Show every team until the target changes.
		self.showAllTeams = true
		self.offset = 0
		self:UpdateList()
		return
	end
	if row.kind == "group" then
		if mouseButton == "RightButton" then
			self:OpenGroupMenu(row.groupID, anchor)
		elseif not row.forceExpanded then
			ns.savedGroups:ToggleExpanded(row.groupID)
			self:UpdateList()
		end
		return
	end

	if mouseButton == "RightButton" then
		self:OpenTeamMenu(row.teamID, anchor)
		return
	end

	self.selectedTeamID = row.teamID
	ns.savedTeams:CopyToSideline(row.teamID)
	self:UpdateEditor()
	self:UpdateList()
end

function panel:OpenGroupMenu(groupID, anchor)
	local group = ns.savedGroups[groupID]
	if not group then
		return
	end
	local menu = {
		{ text = group.name or groupID, isTitle = true },
		{
			text = "Leveling Preferences…",
			func = function()
				ns.preferences:ShowEditor("group", groupID)
			end,
		},
		{
			text = "Export Group…",
			func = function()
				ns.rematchMigrate:ShowExportDialog(
					table.concat(ns.teamStrings:ExportGroup(groupID), "\n"),
					"Group export ready — Ctrl+C to copy.",
					"Export Group"
				)
			end,
		},
	}
	if groupID ~= "group:favorites" and groupID ~= "group:none" then
		menu[#menu + 1] = {
			text = "Rename Group",
			func = function()
				panel:PromptText("Rename Group", group.name, function(text)
					ns.savedGroups:Rename(groupID, text)
					panel:Refresh()
				end)
			end,
		}
		menu[#menu + 1] = {
			text = "Delete Group",
			func = function()
				ns.savedGroups:Delete(groupID)
				panel:Refresh()
			end,
		}
	end
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end

function panel:DeleteTeam(teamID)
	if not ns.savedTeams[teamID] then
		return
	end
	if panel.selectedTeamID == teamID then
		panel.selectedTeamID = nil
		ns.savedTeams:EmptySideline()
	end
	ns.savedTeams:Delete(teamID)
	panel:Refresh()
end

StaticPopupDialogs["FIGHTCLUB_DELETE_TEAM"] = {
	text = "Delete the team \"%s\"?",
	button1 = DELETE,
	button2 = CANCEL,
	OnAccept = function(_, teamID)
		panel:DeleteTeam(teamID)
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	showAlert = true,
	preferredIndex = 3,
}

function panel:OpenTeamMenu(teamID, anchor)
	local team = ns.savedTeams[teamID]
	if not team then
		return
	end
	local menu = {
		{ text = team.name or teamID, isTitle = true },
		{
			text = "Load",
			func = function()
				ns.loadTeam:LoadTeamID(teamID)
				panel:Refresh()
			end,
		},
		{
			text = "Notes",
			func = function()
				panel.selectedTeamID = teamID
				ns.savedTeams:CopyToSideline(teamID)
				panel:UpdateEditor()
				ns.notes:ShowTeamEditor(teamID, team.name, anchor, panel:GetSideline())
			end,
		},
	}
	if ns.pbs and ns.pbs:IsAvailable() then
		menu[#menu + 1] = {
			text = "Edit Script…",
			func = function()
				ns.pbs:OpenEditor(teamID)
			end,
		}
	end
	menu[#menu + 1] = {
		text = "Leveling Preferences…",
		func = function()
			ns.preferences:ShowEditor("team", teamID)
		end,
	}
	menu[#menu + 1] = {
		text = "Check Pets…",
		func = function()
			ns.importCheck:ShowForTeam(teamID)
		end,
	}
	menu[#menu + 1] = {
		text = "Export Team…",
		func = function()
			ns.rematchMigrate:ShowExportDialog(
				ns.teamStrings:ExportTeam(teamID) or "",
				"Team export ready — Ctrl+C to copy.",
				"Export Team"
			)
		end,
	}
	menu[#menu + 1] = {
		text = "Send Team…",
		func = function()
			ns.teamShare:PromptSend(teamID)
		end,
	}
	if ns.winRecord:Get(teamID) or (ns.battleTimer and ns.battleTimer:GetStats(teamID)) then
		menu[#menu + 1] = {
			text = "Reset Win Record and Times",
			func = function()
				ns.winRecord:Reset(teamID)
				ns.battleTimer:ResetTeam(teamID)
			end,
		}
	end
	menu[#menu + 1] = {
		text = "Delete",
		func = function()
			if ns.settings.confirmDeletes == false then
				panel:DeleteTeam(teamID)
			else
				StaticPopup_Show("FIGHTCLUB_DELETE_TEAM", team.name or teamID, nil, teamID)
			end
		end,
	}
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end

local function createAbilityButton(parent, slot, abilityIndex)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(28, 28)
	button.slot = slot
	button.abilityIndex = abilityIndex

	button.Icon = button:CreateTexture(nil, "ARTWORK")
	button.Icon:SetAllPoints()
	button.Icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")

	-- Thin gold outline only (no yellow wash over the icon art).
	button.Border = CreateFrame("Frame", nil, button, "BackdropTemplate")
	button.Border:SetPoint("TOPLEFT", -1, 1)
	button.Border:SetPoint("BOTTOMRIGHT", 1, -1)
	button.Border:SetBackdrop({
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 2,
		insets = { left = 0, right = 0, top = 0, bottom = 0 },
	})
	button.Border:SetBackdropBorderColor(1, 0.82, 0, 1)
	button.Border:SetBackdropColor(0, 0, 0, 0)
	button.Border:Hide()

	button:SetScript("OnEnter", function(self)
		if self.abilityID and self.abilityID ~= 0 then
			ns.abilityTooltip:Show(self, self.abilityID)
		end
	end)
	button:SetScript("OnLeave", function()
		ns.abilityTooltip:Hide()
	end)
	button:SetScript("OnClick", function(self)
		panel:OpenAbilityMenu(self.slot, self.abilityIndex, self)
	end)
	return button
end

function panel:CreateSlotCard(parent, slot)
	local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	card:SetHeight(SLOT_HEIGHT)
	card:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 12,
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	card:SetBackdropColor(0.07, 0.08, 0.1, 0.95)
	card:SetBackdropBorderColor(0.45, 0.45, 0.4, 1)
	card.slot = slot

	-- Icon + name/level up top; Type/Pick on a free row under the portrait; abilities top-right.
	card.Icon = card:CreateTexture(nil, "ARTWORK")
	card.Icon:SetSize(36, 36)
	card.Icon:SetPoint("TOPLEFT", 8, -6)

	card.Name = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	card.Name:SetPoint("TOPLEFT", card.Icon, "TOPRIGHT", 8, -1)
	card.Name:SetPoint("RIGHT", -110, 0)
	card.Name:SetJustifyH("LEFT")

	card.Sub = card:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	card.Sub:SetPoint("TOPLEFT", card.Name, "BOTTOMLEFT", 0, -2)
	card.Sub:SetPoint("RIGHT", -110, 0)
	card.Sub:SetJustifyH("LEFT")

	card.TypeButton = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
	card.TypeButton:SetSize(70, 20)
	card.TypeButton:SetPoint("BOTTOMLEFT", 8, 6)
	card.TypeButton:SetText("Type")
	card.TypeButton:SetScript("OnClick", function(self)
		panel:OpenSlotTypeMenu(slot, self)
	end)

	card.PickButton = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
	card.PickButton:SetSize(70, 20)
	card.PickButton:SetPoint("LEFT", card.TypeButton, "RIGHT", 4, 0)
	card.PickButton:SetText("Pick Pet")
	card.PickButton:SetScript("OnClick", function()
		panel:ShowPetPicker(slot)
	end)

	card.abilityButtons = {}
	for i = 1, 3 do
		card.abilityButtons[i] = createAbilityButton(card, slot, i)
	end
	-- Left-to-right ability order: 1, 2, 3 — top-right beside the portrait.
	card.abilityButtons[1]:SetPoint("TOPRIGHT", -72, -10)
	card.abilityButtons[2]:SetPoint("LEFT", card.abilityButtons[1], "RIGHT", 4, 0)
	card.abilityButtons[3]:SetPoint("LEFT", card.abilityButtons[2], "RIGHT", 4, 0)

	return card
end

function panel:SetAbility(slot, abilityIndex, abilityID)
	local team = self:GetSideline()
	local petID = team.pets and team.pets[slot]
	if ns.tags:IsSpecial(petID) or type(petID) ~= "string" then
		return
	end
	team.abilities = team.abilities or {}
	team.abilities[slot] = team.abilities[slot] or { 0, 0, 0 }
	team.abilities[slot][abilityIndex] = abilityID or 0
	team.tags[slot] = ns.tags:Create(petID, team.abilities[slot][1], team.abilities[slot][2], team.abilities[slot][3])
	self:UpdateEditor()
end

function panel:OpenAbilityMenu(slot, abilityIndex, anchor)
	local team = self:GetSideline()
	local petID = team.pets and team.pets[slot]
	if ns.tags:IsSpecial(petID) or type(petID) ~= "string" then
		return
	end
	local info = ns.petInfo:Get(petID)
	if not info or not info.abilityIDs then
		return
	end

	local current = team.abilities and team.abilities[slot] and team.abilities[slot][abilityIndex] or 0
	local first = info.abilityIDs[abilityIndex]
	local second = info.abilityIDs[abilityIndex + 3]
	local firstName = (info.abilityNames and info.abilityNames[abilityIndex]) or "Ability A"
	local secondName = (info.abilityNames and info.abilityNames[abilityIndex + 3]) or "Ability B"

	local menu = {
		{ text = "Ability " .. abilityIndex, isTitle = true },
	}
	if first then
		menu[#menu + 1] = {
			text = firstName,
			icon = ns.petInfo:GetAbilityIcon(first),
			checked = current == first or current == 0,
			tooltipAbilityID = first,
			func = function()
				panel:SetAbility(slot, abilityIndex, first)
			end,
		}
	end
	if second then
		menu[#menu + 1] = {
			text = secondName,
			icon = ns.petInfo:GetAbilityIcon(second),
			checked = current == second,
			tooltipAbilityID = second,
			func = function()
				panel:SetAbility(slot, abilityIndex, second)
			end,
		}
	end
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end

function panel:OpenSlotTypeMenu(slot, anchor)
	local menu = {
		{ text = "Slot " .. slot, isTitle = true },
		{
			text = "Pet",
			func = function()
				panel:ShowPetPicker(slot)
			end,
		},
		{
			text = "Leveling",
			func = function()
				ns.savedTeams:SetSlotPet(panel:GetSideline(), slot, 0)
				panel:UpdateEditor()
			end,
		},
		{
			text = "Ignored",
			func = function()
				ns.savedTeams:SetSlotPet(panel:GetSideline(), slot, "ignored")
				panel:UpdateEditor()
			end,
		},
		{
			text = "Random (Any)",
			func = function()
				ns.savedTeams:SetSlotPet(panel:GetSideline(), slot, "random:0")
				panel:UpdateEditor()
			end,
		},
	}
	local numTypes = C_PetJournal.GetNumPetTypes() or 10
	for i = 1, numTypes do
		menu[#menu + 1] = {
			text = "Random " .. petTypeName(i),
			func = function()
				ns.savedTeams:SetSlotPet(panel:GetSideline(), slot, "random:" .. i)
				panel:UpdateEditor()
			end,
		}
	end
	menu[#menu + 1] = {
		text = "Clear",
		func = function()
			local team = panel:GetSideline()
			team.pets[slot] = nil
			team.tags[slot] = nil
			team.abilities[slot] = { 0, 0, 0 }
			panel:UpdateEditor()
		end,
	}
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end

function panel:UpdateSlotCard(card, slot)
	local team = self:GetSideline()
	local petID = team.pets and team.pets[slot]
	local name, icon = slotLabel(petID)
	card.Icon:SetTexture(icon)
	card.Name:SetText(name)

	local special = ns.tags:IsSpecial(petID)
	if special then
		card.Sub:SetText(special:gsub("^%l", string.upper) .. " slot")
		card.PickButton:Disable()
	elseif type(petID) == "string" then
		local info = ns.petInfo:Get(petID)
		if info and info.valid then
			card.Sub:SetText(format("Level %d  %s", info.level or 0, petTypeName(info.petType)))
		else
			card.Sub:SetText("Missing pet")
		end
		card.PickButton:Enable()
	else
		card.Sub:SetText("No pet assigned")
		card.PickButton:Enable()
	end

	local abilities = team.abilities and team.abilities[slot]
	local info = (type(petID) == "string") and ns.petInfo:Get(petID) or nil
	for i = 1, 3 do
		local button = card.abilityButtons[i]
		local abilityID = abilities and abilities[i] or 0
		if special or not info then
			button.abilityID = nil
			button.Icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
			button.Icon:SetDesaturated(true)
			button.Border:Hide()
			button:Disable()
		else
			button:Enable()
			button.Icon:SetDesaturated(false)
			if abilityID == 0 and info.abilityIDs then
				abilityID = info.abilityIDs[i] or 0
			end
			button.abilityID = abilityID
			button.Icon:SetTexture(ns.petInfo:GetAbilityIcon(abilityID) or "Interface\\Icons\\INV_Misc_QuestionMark")
			local second = info.abilityIDs and info.abilityIDs[i + 3]
			button.Border:SetShown(second ~= nil and abilityID == second)
		end
	end
end

function panel:UpdateTargetsRow()
	local editor = self.editor
	if not editor or not editor.TargetsText then
		return
	end
	local team = self:GetSideline()
	local targets = team.targets
	if type(targets) ~= "table" or #targets == 0 then
		editor.TargetsText:SetText("None")
		return
	end
	local names = {}
	for i = 1, #targets do
		names[#names + 1] = ns.targetInfo:GetNpcName(targets[i])
	end
	editor.TargetsText:SetText(table.concat(names, ", "))
end

function panel:OpenRecentTargetMenu(anchor)
	local history = ns.targetInfo:GetTargetHistory()
	local menu = { { text = "Add Recent Target", isTitle = true } }
	if #history == 0 then
		menu[#menu + 1] = { text = "No recent targets", disabled = true }
	else
		for i = #history, 1, -1 do
			local npcID = history[i]
			menu[#menu + 1] = {
				text = ns.targetInfo:GetNpcName(npcID),
				func = function()
					ns.savedTargets:AttachToSideline(npcID)
					panel:UpdateTargetsRow()
				end,
			}
		end
	end
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end

function panel:OpenLinkedTargetsMenu(anchor)
	local team = self:GetSideline()
	local targets = team.targets
	local menu = { { text = "Linked Targets", isTitle = true } }
	if type(targets) ~= "table" or #targets == 0 then
		menu[#menu + 1] = { text = "None", disabled = true }
	else
		for i = 1, #targets do
			local npcID = targets[i]
			menu[#menu + 1] = {
				text = "Remove " .. ns.targetInfo:GetNpcName(npcID),
				func = function()
					ns.savedTargets:DetachFromSideline(npcID)
					panel:UpdateTargetsRow()
				end,
			}
		end
	end
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end

function panel:UpdateEditor()
	local editor = self.editor
	if not editor then
		return
	end
	local team = self:GetSideline()
	if not self.suppressName then
		editor.Name:SetText(team.name or "")
	end
	self:UpdateNotesButton()
	self:UpdateScriptButton()
	editor.Favorite:SetChecked(not not team.favorite)
	local group = ns.savedGroups[team.groupID or "group:none"]
	editor.Group:SetText(group and group.name or "Ungrouped")

	for i = 1, 3 do
		self:UpdateSlotCard(editor.slots[i], i)
	end

	self:UpdateTargetsRow()

	local hasSource = not not team.sourceTeamID
	editor.Delete:SetEnabled(hasSource and not not ns.savedTeams[team.sourceTeamID])
	local current = ns.settings.currentTeamID
	editor.Unload:SetEnabled(current ~= nil)
	editor.Load:SetEnabled(hasSource or (team.pets and (team.pets[1] or team.pets[2] or team.pets[3])))

	local npcID = ns.targetInfo and ns.targetInfo.currentTarget
	if editor.AddCurrentTarget then
		editor.AddCurrentTarget:SetEnabled(npcID ~= nil)
	end
end

function panel:SaveEditorToSideline()
	local team = self:GetSideline()
	team.name = self.editor.Name:GetText() or ""
	-- notes are edited via the notes popout (sideline.notes)
	team.favorite = self.editor.Favorite:GetChecked() and true or nil
end

function panel:UpdateNotesButton()
	local btn = self.editor and self.editor.NotesButton
	if not btn then
		return
	end
	local team = self:GetSideline()
	local hasNotes = team and type(team.notes) == "string" and team.notes ~= ""
	if hasNotes then
		btn.Icon:SetVertexColor(1, 0.82, 0)
		if self.editor.NotesLabel then
			self.editor.NotesLabel:SetTextColor(1, 0.82, 0)
		end
	else
		btn.Icon:SetVertexColor(0.55, 0.55, 0.55)
		if self.editor.NotesLabel then
			self.editor.NotesLabel:SetTextColor(0.6, 0.6, 0.6)
		end
	end
end

function panel:UpdateScriptButton()
	local btn = self.editor and self.editor.ScriptButton
	if not btn then
		return
	end
	local pbsOk = ns.pbs and ns.pbs:IsAvailable()
	btn:SetShown(pbsOk)
	if self.editor.ScriptLabel then
		self.editor.ScriptLabel:SetShown(pbsOk)
	end
	if not pbsOk then
		return
	end
	local team = self:GetSideline()
	local teamID = team and team.sourceTeamID
	local hasScript = teamID and ns.pbs:HasScript(teamID)
	if hasScript then
		btn.Icon:SetVertexColor(1, 0.82, 0)
		if self.editor.ScriptLabel then
			self.editor.ScriptLabel:SetTextColor(1, 0.82, 0)
		end
	else
		btn.Icon:SetVertexColor(0.55, 0.55, 0.55)
		if self.editor.ScriptLabel then
			self.editor.ScriptLabel:SetTextColor(0.6, 0.6, 0.6)
		end
	end
	btn:SetEnabled(not not teamID)
end

function panel:OpenNotesEditor(anchor)
	local team = self:GetSideline()
	if not team then
		return
	end
	local teamID = team.sourceTeamID
	ns.notes:ShowTeamEditor(teamID, team.name, anchor or self.editor.NotesButton, team)
end

function panel:OpenScriptEditor()
	local team = self:GetSideline()
	local teamID = team and team.sourceTeamID
	if not teamID then
		print("|cff88aaffFight Club:|r Save the team before editing its Autobattle script.")
		return
	end
	if not (ns.pbs and ns.pbs:OpenEditor(teamID)) then
		print("|cff88aaffFight Club:|r Pet Battle Scripts is required for Autobattle scripts.")
	end
end

function panel:PromptText(title, defaultText, onAccept)
	local prompt = self.prompt
	if not prompt then
		return
	end
	prompt.titleText = title
	prompt.Title:SetText(title or "Name")
	prompt.Edit:SetText(defaultText or "")
	prompt.onAccept = onAccept
	-- Stack above FightClubFrame (toplevel MEDIUM); stay on UIParent, not under the panel.
	prompt:SetParent(UIParent)
	prompt:SetFrameStrata("FULLSCREEN_DIALOG")
	prompt:SetFrameLevel(100)
	prompt:ClearAllPoints()
	prompt:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	prompt:Show()
	prompt:Raise()
	prompt.Edit:SetFocus()
	prompt.Edit:HighlightText()
end

function panel:ShowPetPicker(slot)
	self.pickerSlot = slot
	local picker = self.picker
	picker:Show()
	picker.Search:SetText("")
	self:UpdatePetPicker()
end

function panel:UpdatePetPicker()
	local picker = self.picker
	if not picker or not picker:IsShown() then
		return
	end
	local search = (picker.Search:GetText() or ""):lower()
	local results = {}
	for petID in ns.roster:AllPets() do
		if type(petID) == "string" then
			local info = ns.petInfo:Get(petID)
			if info and info.valid and info.canBattle then
				if search == "" or (info.name and info.name:lower():find(search, 1, true)) then
					results[#results + 1] = petID
				end
			end
		end
	end
	table.sort(results, function(a, b)
		local ia, ib = ns.petInfo:Get(a), ns.petInfo:Get(b)
		local na = ia and ia.name or ""
		local nb = ib and ib.name or ""
		if na == nb then
			return (ia and ia.level or 0) > (ib and ib.level or 0)
		end
		return na < nb
	end)
	picker.results = results
	picker.offset = 0
	self:FillPetPicker()
end

function panel:FillPetPicker()
	local picker = self.picker
	local results = picker.results or {}
	local offset = picker.offset or 0
	for i, button in ipairs(picker.buttons) do
		local petID = results[offset + i]
		button.petID = petID
		if not petID then
			button:Hide()
		else
			button:Show()
			local info = ns.petInfo:Get(petID)
			button.Icon:SetTexture(info and info.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			button.Label:SetText(info and format("%s  (%d)", info.name, info.level or 0) or petID)
		end
	end
	local maxOffset = math.max(0, #results - #picker.buttons)
	picker.Scroll:SetMinMaxValues(0, maxOffset)
	picker.Scroll:SetValue(offset)
	picker.Scroll:SetShown(maxOffset > 0)
end

function panel:OpenGroupPicker(anchor)
	local team = self:GetSideline()
	local menu = { { text = "Group", isTitle = true } }
	local order = ns.savedGroups:GetOrder()
	for _, groupID in ipairs(order) do
		if groupID ~= "group:favorites" then
			local group = ns.savedGroups[groupID]
			if group then
				menu[#menu + 1] = {
					text = group.name or groupID,
					checked = (team.groupID or "group:none") == groupID,
					func = function()
						team.groupID = groupID
						panel:UpdateEditor()
					end,
				}
			end
		end
	end
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end

function panel:NewTeam()
	ns.savedTeams:EmptySideline()
	local team = self:GetSideline()
	team.name = ns.savedTeams:MakeUniqueName("New Team")
	team.sourceTeamID = nil
	self.selectedTeamID = nil
	self:UpdateEditor()
	self:UpdateList()
	self.editor.Name:SetFocus()
	self.editor.Name:HighlightText()
end

function panel:SaveCurrentLoadout()
	ns.savedTeams:EmptySideline()
	ns.savedTeams:FillFromLoadout()
	local team = self:GetSideline()
	team.name = ns.savedTeams:MakeUniqueName("Loadout")
	team.sourceTeamID = nil
	self.selectedTeamID = nil
	self:UpdateEditor()
	self:PromptText("Save Team As", team.name, function(text)
		team.name = text
		local teamID = ns.savedTeams:Create(team)
		panel.selectedTeamID = teamID
		ns.savedTeams:CopyToSideline(teamID)
		panel:Refresh()
	end)
end

function panel:SaveTeam()
	self:SaveEditorToSideline()
	local team = self:GetSideline()
	if not team.name or team.name:match("^%s*$") then
		self:PromptText("Team Name", "New Team", function(text)
			panel.editor.Name:SetText(text)
			panel:SaveTeam()
		end)
		return
	end
	local wasLoaded = ns.settings.currentTeamID
		and (team.sourceTeamID == ns.settings.currentTeamID or not team.sourceTeamID)
	local teamID = ns.savedTeams:CommitSideline(team.sourceTeamID)
	self.selectedTeamID = teamID
	-- Saving changes to the loaded team clears [L] so target Prompt/Load can fire again.
	if wasLoaded or ns.settings.currentTeamID == teamID then
		ns.loadTeam:UnloadTeam()
		if ns.interact and ns.interact.RetryCurrent then
			ns.interact:RetryCurrent()
		end
	end
	ns.savedTeams:CopyToSideline(teamID)
	self:Refresh()
end

function panel:LoadSelected()
	self:SaveEditorToSideline()
	local team = self:GetSideline()
	local teamID = team.sourceTeamID
	if not teamID then
		-- Save first, then load.
		teamID = ns.savedTeams:CommitSideline(nil)
		self.selectedTeamID = teamID
	else
		ns.savedTeams:CommitSideline(teamID)
	end
	ns.loadTeam:LoadTeamID(teamID)
	ns.savedTeams:CopyToSideline(teamID)
	self:Refresh()
end

function panel:Refresh()
	self:LayoutList()
	self:UpdateList()
	if self.selectedTeamID and ns.savedTeams[self.selectedTeamID] then
		ns.savedTeams:CopyToSideline(self.selectedTeamID)
	end
	self:UpdateEditor()
end

function panel:Setup(frame)
	self.frame = frame
	frame.Body:Hide()
	frame.Title:Hide()

	-- Toolbar
	local bar = CreateFrame("Frame", nil, frame)
	bar:SetPoint("TOPLEFT", 0, -2)
	bar:SetPoint("TOPRIGHT", 0, -2)
	bar:SetHeight(28)
	self.bar = bar

	local function makeBtn(text, width, onClick)
		local button = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
		button:SetSize(width, 22)
		button:SetText(text)
		button:SetScript("OnClick", onClick)
		return button
	end

	bar.NewTeam = makeBtn("New Team", 90, function()
		panel:NewTeam()
	end)
	bar.NewTeam:SetPoint("LEFT", 0, 0)

	bar.NewGroup = makeBtn("New Group", 90, function()
		panel:PromptText("New Group", "New Group", function(text)
			ns.savedGroups:Create(text)
			panel:Refresh()
		end)
	end)
	bar.NewGroup:SetPoint("LEFT", bar.NewTeam, "RIGHT", 6, 0)

	bar.SaveCurrent = makeBtn("Save Current", 110, function()
		panel:SaveCurrentLoadout()
	end)
	bar.SaveCurrent:SetPoint("LEFT", bar.NewGroup, "RIGHT", 6, 0)

	bar.Import = makeBtn("Import…", 80, function()
		showMenu({
			{ text = "Import / Export", isTitle = true },
			{
				text = "Import Teams",
				func = function()
					ns.rematchMigrate:ShowImportDialog()
				end,
			},
			{
				text = "Import from Rematch",
				func = function()
					if not ns.rematchMigrate:EnsureRematchDataLoaded() then
						return
					end
					-- Same dialog as the first-run prompt (includes the win/loss checkbox).
					ns.rematchMigrate:ShowMigratePrompt()
				end,
			},
			{
				text = "Import Win Records from Rematch",
				func = function()
					if not ns.rematchMigrate:EnsureRematchDataLoaded() then
						return
					end
					ns.winRecord:ImportFromRematch(false)
				end,
			},
			{
				text = "Import Scripts from Rematch",
				func = function()
					ns.rematchMigrate:ImportScriptsFromRematch()
				end,
			},
			{
				text = "Clear All Teams…",
				func = function()
					ns.rematchMigrate:ConfirmClearTeams()
				end,
			},
			{
				text = "Export All Teams",
				func = function()
					ns.rematchMigrate:ShowExportDialog(
						ns.teamStrings:ExportAll(),
						"Teams export ready — Ctrl+C to copy."
					)
				end,
			},
			{ text = "Cancel" },
		}, bar.Import)
	end)
	bar.Import:SetPoint("LEFT", bar.SaveCurrent, "RIGHT", 6, 0)

	-- List (same dark surface as Content — no InsetFrameTemplate marble mismatch)
	local search = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
	search:SetHeight(20)
	search:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 8, -4)
	search:SetWidth(LIST_WIDTH - 62)
	search:SetAutoFocus(false)
	if search.Instructions then
		search.Instructions:SetText("Search teams, notes, pets")
	end
	search:SetScript("OnTextChanged", function(editBox)
		if SearchBoxTemplate_OnTextChanged then
			SearchBoxTemplate_OnTextChanged(editBox)
		end
		local text = strtrim(editBox:GetText() or ""):lower()
		panel.searchText = text ~= "" and text or nil
		panel.offset = 0
		panel:UpdateList()
	end)
	self.searchBox = search

	local sortButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	sortButton:SetSize(46, 22)
	sortButton:SetText("Sort")
	sortButton:SetPoint("LEFT", search, "RIGHT", 4, 0)
	sortButton:SetScript("OnClick", function(button)
		panel:ShowSortMenu(button)
	end)
	sortButton:SetScript("OnEnter", function(button)
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip:SetText("Sort Teams", 1, 1, 1)
		local label = "Name"
		for _, entry in ipairs(SORT_MODES) do
			if entry.key == (ns.settings.teamSortMode or "name") then
				label = entry.label
			end
		end
		GameTooltip:AddLine("Order: " .. label, 0.85, 0.85, 0.85)
		GameTooltip:AddLine("Win rates: " .. ns.winRecord:GetModeLabel(ns.winRecord:GetDisplayMode()), 0.85, 0.85, 0.85)
		GameTooltip:Show()
	end)
	sortButton:SetScript("OnLeave", GameTooltip_Hide)
	self.sortButton = sortButton

	local list = ns.panelSurface:Create(frame)
	list:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -28)
	list:SetPoint("BOTTOMLEFT", 0, 0)
	list:SetWidth(LIST_WIDTH)
	self.list = list

	list.Scroll = ns.panelSurface:CreateSlimScrollBar(list)
	list.Scroll:SetPoint("TOPRIGHT", -4, -6)
	list.Scroll:SetPoint("BOTTOMRIGHT", -4, 6)
	list.Scroll:SetMinMaxValues(0, 0)
	list.Scroll:SetValueStep(1)
	list.Scroll:SetObeyStepOnDrag(true)
	list.Scroll:SetScript("OnValueChanged", function(_, value)
		panel.offset = math.floor(value + 0.5)
		panel:UpdateList()
	end)
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta)
		panel.offset = math.max(0, (panel.offset or 0) - delta * 3)
		panel:UpdateList()
	end)
	list:SetScript("OnSizeChanged", function()
		panel:LayoutList()
		panel:UpdateList()
	end)

	-- Editor
	local editor = ns.panelSurface:Create(frame)
	editor:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", LIST_WIDTH, -4)
	editor:SetPoint("BOTTOMRIGHT", 0, 0)
	self.editor = editor
	ns.panelSurface:AddDivider(frame, list)

	editor.NameLabel = editor:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	editor.NameLabel:SetPoint("TOPLEFT", 12, -12)
	editor.NameLabel:SetText("Name")

	editor.Name = CreateFrame("EditBox", nil, editor, "InputBoxTemplate")
	editor.Name:SetAutoFocus(false)
	editor.Name:SetHeight(20)
	editor.Name:SetPoint("TOPLEFT", editor.NameLabel, "BOTTOMLEFT", 4, -4)
	editor.Name:SetPoint("RIGHT", editor, "RIGHT", -120, 0)
	editor.Name:SetScript("OnTextChanged", function()
		if not panel.suppressName then
			panel:GetSideline().name = editor.Name:GetText() or ""
		end
	end)
	editor.Name:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)

	editor.Favorite = CreateFrame("CheckButton", nil, editor, "UICheckButtonTemplate")
	editor.Favorite:SetPoint("LEFT", editor.Name, "RIGHT", 8, 0)
	editor.FavoriteLabel = editor:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	editor.FavoriteLabel:SetPoint("LEFT", editor.Favorite, "RIGHT", 0, 1)
	editor.FavoriteLabel:SetText("Favorite")
	editor.Favorite:SetScript("OnClick", function(self)
		local team = panel:GetSideline()
		if self:GetChecked() then
			team.homeID = team.groupID or "group:none"
			team.favorite = true
		else
			team.favorite = nil
			if team.homeID then
				team.groupID = team.homeID
			end
		end
	end)

	editor.GroupLabel = editor:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	editor.GroupLabel:SetPoint("TOPLEFT", editor.Name, "BOTTOMLEFT", -4, -10)
	editor.GroupLabel:SetText("Group")

	editor.Group = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
	editor.Group:SetSize(140, 22)
	editor.Group:SetPoint("TOPLEFT", editor.GroupLabel, "BOTTOMLEFT", 4, -4)
	editor.Group:SetText("Ungrouped")
	editor.Group:SetScript("OnClick", function(self)
		panel:OpenGroupPicker(self)
	end)

	-- Notes lives on the Group row (away from footer Targets / action buttons).
	local notesBtn = CreateFrame("Button", nil, editor)
	notesBtn:SetSize(24, 24)
	notesBtn:SetPoint("LEFT", editor.Group, "RIGHT", 12, 0)
	notesBtn.Icon = notesBtn:CreateTexture(nil, "ARTWORK")
	notesBtn.Icon:SetAllPoints()
	notesBtn.Icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
	notesBtn.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	notesBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Notes", 1, 1, 1)
		local team = panel:GetSideline()
		if team and type(team.notes) == "string" and team.notes ~= "" then
			GameTooltip:AddLine("Click to view or edit team notes.", 0.7, 0.7, 0.7, true)
		else
			GameTooltip:AddLine("Click to add team notes.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:Show()
	end)
	notesBtn:SetScript("OnLeave", GameTooltip_Hide)
	notesBtn:SetScript("OnClick", function(self)
		panel:OpenNotesEditor(self)
	end)
	editor.NotesButton = notesBtn

	editor.NotesLabel = editor:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	editor.NotesLabel:SetPoint("LEFT", notesBtn, "RIGHT", 6, 0)
	editor.NotesLabel:SetText("Notes")

	-- Script opens Pet Battle Scripts' editor for this saved team (Autobattle stays PBS-owned).
	local scriptBtn = CreateFrame("Button", nil, editor)
	scriptBtn:SetSize(24, 24)
	scriptBtn:SetPoint("LEFT", editor.NotesLabel, "RIGHT", 14, 0)
	scriptBtn.Icon = scriptBtn:CreateTexture(nil, "ARTWORK")
	scriptBtn.Icon:SetAllPoints()
	scriptBtn.Icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
	scriptBtn.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	scriptBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Script", 1, 1, 1)
		local team = panel:GetSideline()
		local teamID = team and team.sourceTeamID
		if not teamID then
			GameTooltip:AddLine("Save the team first, then you can edit its Autobattle script.", 0.7, 0.7, 0.7, true)
		elseif ns.pbs and ns.pbs:HasScript(teamID) then
			GameTooltip:AddLine("Click to edit this team's Autobattle script in Pet Battle Scripts.", 0.7, 0.7, 0.7, true)
		else
			GameTooltip:AddLine("Click to create an Autobattle script for this team (Pet Battle Scripts).", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:Show()
	end)
	scriptBtn:SetScript("OnLeave", GameTooltip_Hide)
	scriptBtn:SetScript("OnClick", function()
		panel:OpenScriptEditor()
	end)
	editor.ScriptButton = scriptBtn

	editor.ScriptLabel = editor:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	editor.ScriptLabel:SetPoint("LEFT", scriptBtn, "RIGHT", 6, 0)
	editor.ScriptLabel:SetText("Script")

	-- Footer first so pet slots can be constrained above Targets.
	local function actionBtn(text, width)
		local button = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
		button:SetSize(width, 22)
		button:SetText(text)
		return button
	end

	editor.Save = actionBtn("Save", 70)
	editor.Save:SetPoint("BOTTOMLEFT", 12, 12)
	editor.Save:SetScript("OnClick", function()
		panel:SaveTeam()
	end)

	editor.Load = actionBtn("Load", 70)
	editor.Load:SetPoint("LEFT", editor.Save, "RIGHT", 6, 0)
	editor.Load:SetScript("OnClick", function()
		panel:LoadSelected()
	end)

	editor.Unload = actionBtn("Unload", 70)
	editor.Unload:SetPoint("LEFT", editor.Load, "RIGHT", 6, 0)
	editor.Unload:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Unload", 1, 1, 1)
		GameTooltip:AddLine("Clears Fight Club's loaded-team marker.", 0.8, 0.8, 0.8, true)
		GameTooltip:AddLine("Does not change the pets currently in your journal slots.", 0.8, 0.8, 0.8, true)
		GameTooltip:AddLine("Used later by queue/targets so they know no team is active.", 0.65, 0.65, 0.65, true)
		GameTooltip:Show()
	end)
	editor.Unload:SetScript("OnLeave", GameTooltip_Hide)
	editor.Unload:SetScript("OnClick", function()
		ns.loadTeam:UnloadTeam()
		panel:Refresh()
	end)

	editor.Delete = actionBtn("Delete", 70)
	editor.Delete:SetPoint("LEFT", editor.Unload, "RIGHT", 6, 0)
	editor.Delete:SetScript("OnClick", function()
		local team = panel:GetSideline()
		local teamID = team.sourceTeamID
		if teamID then
			ns.savedTeams:Delete(teamID)
			panel.selectedTeamID = nil
			ns.savedTeams:EmptySideline()
			panel:Refresh()
		end
	end)

	editor.AddCurrentTarget = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
	editor.AddCurrentTarget:SetSize(100, 20)
	editor.AddCurrentTarget:SetPoint("BOTTOMLEFT", editor.Save, "TOPLEFT", 0, 8)
	editor.AddCurrentTarget:SetText("Add Current")
	editor.AddCurrentTarget:SetScript("OnClick", function()
		local npcID = ns.targetInfo.currentTarget or ns.targetInfo.recentTarget
		if npcID then
			ns.savedTargets:AttachToSideline(npcID)
			panel:UpdateTargetsRow()
		end
	end)

	editor.AddRecentTarget = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
	editor.AddRecentTarget:SetSize(80, 20)
	editor.AddRecentTarget:SetPoint("LEFT", editor.AddCurrentTarget, "RIGHT", 4, 0)
	editor.AddRecentTarget:SetText("Recent…")
	editor.AddRecentTarget:SetScript("OnClick", function(self)
		panel:OpenRecentTargetMenu(self)
	end)

	editor.EditTargets = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
	editor.EditTargets:SetSize(80, 20)
	editor.EditTargets:SetPoint("LEFT", editor.AddRecentTarget, "RIGHT", 4, 0)
	editor.EditTargets:SetText("Remove…")
	editor.EditTargets:SetScript("OnClick", function(self)
		panel:OpenLinkedTargetsMenu(self)
	end)

	editor.TargetsLabel = editor:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	editor.TargetsLabel:SetPoint("BOTTOMLEFT", editor.AddCurrentTarget, "TOPLEFT", 0, 6)
	editor.TargetsLabel:SetText("Targets")

	editor.TargetsText = editor:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	editor.TargetsText:SetPoint("LEFT", editor.TargetsLabel, "RIGHT", 8, 0)
	editor.TargetsText:SetPoint("RIGHT", -12, 0)
	editor.TargetsText:SetJustifyH("LEFT")
	editor.TargetsText:SetText("None")

	-- Invisible ledge above Targets so pet slots never run into the footer.
	local footerLedge = CreateFrame("Frame", nil, editor)
	footerLedge:SetHeight(1)
	footerLedge:SetPoint("LEFT", editor, "LEFT", 8, 0)
	footerLedge:SetPoint("RIGHT", editor, "RIGHT", -12, 0)
	footerLedge:SetPoint("BOTTOM", editor.TargetsLabel, "TOP", 0, 8)
	editor.footerLedge = footerLedge

	-- Pet slots fill only the space between Group and Targets (no footer overlap).
	local slotsHost = CreateFrame("Frame", nil, editor)
	slotsHost:SetPoint("TOPLEFT", editor.Group, "BOTTOMLEFT", -4, -10)
	slotsHost:SetPoint("TOPRIGHT", editor, "TOPRIGHT", -12, 0)
	slotsHost:SetPoint("BOTTOMLEFT", footerLedge, "TOPLEFT", 0, 0)
	slotsHost:SetPoint("BOTTOMRIGHT", footerLedge, "TOPRIGHT", 0, 0)
	editor.slotsHost = slotsHost

	editor.slots = {}
	for i = 1, 3 do
		editor.slots[i] = self:CreateSlotCard(slotsHost, i)
	end

	local function layoutSlots()
		local hostHeight = slotsHost:GetHeight() or 0
		if hostHeight < 1 then
			return
		end
		local cardHeight = math.floor((hostHeight - SLOT_GAP * 2) / 3)
		cardHeight = math.max(64, math.min(SLOT_HEIGHT, cardHeight))
		local y = 0
		for i = 1, 3 do
			local card = editor.slots[i]
			card:SetHeight(cardHeight)
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", slotsHost, "TOPLEFT", 0, -y)
			card:SetPoint("TOPRIGHT", slotsHost, "TOPRIGHT", 0, -y)
			y = y + cardHeight + SLOT_GAP
		end
	end
	editor.LayoutSlots = layoutSlots
	slotsHost:SetScript("OnSizeChanged", layoutSlots)
	C_Timer.After(0, layoutSlots)

	-- Name prompt (UIParent + FULLSCREEN_DIALOG so it is not buried under FightClubFrame)
	local prompt = CreateFrame("Frame", "FightClubTeamsNamePrompt", UIParent, "BackdropTemplate")
	prompt:SetSize(280, 110)
	prompt:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	prompt:SetFrameStrata("FULLSCREEN_DIALOG")
	prompt:SetFrameLevel(100)
	prompt:EnableMouse(true)
	if ns.ink and ns.ink.StyleDialogFrame then
		ns.ink:StyleDialogFrame(prompt)
	else
		prompt:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8",
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		prompt:SetBackdropColor(0.10, 0.09, 0.07, 1)
	end
	prompt:Hide()
	tinsert(UISpecialFrames, "FightClubTeamsNamePrompt")
	prompt.Title = prompt:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	prompt.Title:SetPoint("TOP", 0, -16)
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
	self.prompt = prompt

	-- Pet picker overlay
	local picker = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	picker:SetPoint("TOPLEFT", editor, "TOPLEFT", 20, -40)
	picker:SetPoint("BOTTOMRIGHT", editor, "BOTTOMRIGHT", -20, 40)
	picker:SetFrameStrata("DIALOG")
	picker:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	picker:SetBackdropColor(0.05, 0.06, 0.08, 0.98)
	picker:SetBackdropBorderColor(0.7, 0.65, 0.5, 1)
	picker:Hide()
	picker.Title = picker:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	picker.Title:SetPoint("TOPLEFT", 12, -10)
	picker.Title:SetText("Pick a Pet")
	picker.Close = CreateFrame("Button", nil, picker, "UIPanelCloseButton")
	picker.Close:SetPoint("TOPRIGHT", 2, 2)
	picker.Close:SetScript("OnClick", function()
		picker:Hide()
	end)
	picker.Search = CreateFrame("EditBox", nil, picker, "InputBoxTemplate")
	picker.Search:SetAutoFocus(false)
	picker.Search:SetHeight(20)
	picker.Search:SetPoint("TOPLEFT", 16, -32)
	picker.Search:SetPoint("RIGHT", -16, 0)
	picker.Search:SetScript("OnTextChanged", function()
		panel:UpdatePetPicker()
	end)
	picker.buttons = {}
	for i = 1, 12 do
		local button = CreateFrame("Button", nil, picker)
		button:SetHeight(22)
		button:SetPoint("TOPLEFT", 12, -58 - (i - 1) * 22)
		button:SetPoint("TOPRIGHT", -28, -58 - (i - 1) * 22)
		button.Icon = button:CreateTexture(nil, "ARTWORK")
		button.Icon:SetSize(18, 18)
		button.Icon:SetPoint("LEFT", 2, 0)
		button.Label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		button.Label:SetPoint("LEFT", button.Icon, "RIGHT", 6, 0)
		button.Label:SetPoint("RIGHT", -4, 0)
		button.Label:SetJustifyH("LEFT")
		button.Highlight = button:CreateTexture(nil, "HIGHLIGHT")
		button.Highlight:SetAllPoints()
		button.Highlight:SetColorTexture(1, 1, 1, 0.1)
		button:SetScript("OnClick", function(self)
			if self.petID then
				ns.savedTeams:SetSlotPet(panel:GetSideline(), panel.pickerSlot, self.petID)
				picker:Hide()
				panel:UpdateEditor()
			end
		end)
		picker.buttons[i] = button
	end
	picker.Scroll = ns.panelSurface:CreateSlimScrollBar(picker)
	picker.Scroll:SetPoint("TOPRIGHT", -6, -58)
	picker.Scroll:SetPoint("BOTTOMRIGHT", -6, 12)
	picker.Scroll:SetMinMaxValues(0, 0)
	picker.Scroll:SetValueStep(1)
	picker.Scroll:SetObeyStepOnDrag(true)
	picker.Scroll:SetScript("OnValueChanged", function(_, value)
		picker.offset = math.floor(value + 0.5)
		panel:FillPetPicker()
	end)
	picker:EnableMouseWheel(true)
	picker:SetScript("OnMouseWheel", function(_, delta)
		picker.offset = math.max(0, (picker.offset or 0) - delta * 3)
		panel:FillPetPicker()
	end)
	self.picker = picker

	ns.events:Register(panel, "FIGHTCLUB_TEAMS_CHANGED", function()
		if panel.frame and panel.frame:IsShown() then
			panel:Refresh()
		end
	end)
	ns.events:Register(panel, "FIGHTCLUB_TEAM_LOADED", function()
		if panel.frame and panel.frame:IsShown() then
			panel:Refresh()
		end
	end)
	ns.events:Register(panel, "FIGHTCLUB_BATTLESTATS_CHANGED", function()
		if panel.list then
			panel:UpdateList()
		end
	end)
	ns.events:Register(panel, "FIGHTCLUB_WINRECORD_CHANGED", function()
		if panel.list then
			panel:UpdateList()
		end
	end)
	ns.events:Register(panel, "FIGHTCLUB_TEAM_NOTES_CHANGED", function()
		if panel.frame and panel.frame:IsShown() then
			panel:UpdateNotesButton()
			panel:UpdateScriptButton()
		end
	end)
	ns.events:Register(panel, "FIGHTCLUB_TARGET_CHANGED", function()
		-- A new target ends "show all" and filters the list again.
		panel.showAllTeams = nil
		if panel.frame and panel.frame:IsShown() then
			panel.offset = 0
			panel:UpdateList()
			panel:UpdateEditor()
		end
	end)
	ns.events:Register(panel, "FIGHTCLUB_ROSTER_UPDATED", function()
		if panel.picker and panel.picker:IsShown() then
			panel:UpdatePetPicker()
		end
	end)

	ns.savedTeams:EmptySideline()
	self.offset = 0
	self:LayoutList()
	self:UpdateEditor()
end

function panel:OnShow()
	self:Refresh()
end
