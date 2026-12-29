local _, ns = ...

local panel = {}
ns.panels.targets = panel

local ROW_HEIGHT = 26
local LIST_WIDTH = 240
local TEAM_ROW_HEIGHT = 56
local TEAM_PET_SIZE = 40
local TEAM_ABILITY_SIZE = 14
-- One-row strip leaves room for the model; extra assigned teams scroll.
local TEAM_ROW_VISIBLE = 1
local ENEMY_ROW_HEIGHT = 58
local ACTION_BAR_HEIGHT = 34

local LEVELING_ICON = "Interface\\Icons\\INV_Pet_Achievement_RaiseAPetLevel_15"
local RANDOM_ICON = "Interface\\Icons\\INV_Misc_Dice_02"
local EMPTY_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

-- Resolve a team slot to icon / name / abilities for the Targets team list.
local function getTeamSlotDisplay(team, slot)
	if not team then
		return nil
	end
	local petID = team.pets and team.pets[slot]
	local special, randomType = ns.tags:IsSpecial(petID)
	if special == "ignored" then
		return nil
	end
	if special == "leveling" then
		return { icon = LEVELING_ICON, name = "Leveling Pet", abilities = {} }
	end
	if special == "random" then
		local suffix = randomType and randomType > 0 and _G.PET_TYPE_SUFFIX and _G.PET_TYPE_SUFFIX[randomType]
		return { icon = RANDOM_ICON, name = suffix and ("Random " .. suffix) or "Random Pet", abilities = {} }
	end

	local abilities = { 0, 0, 0 }
	if team.abilities and team.abilities[slot] then
		abilities[1] = team.abilities[slot][1] or 0
		abilities[2] = team.abilities[slot][2] or 0
		abilities[3] = team.abilities[slot][3] or 0
	elseif team.tags and team.tags[slot] then
		abilities[1], abilities[2], abilities[3] = ns.tags:GetAbilities(team.tags[slot])
	end

	local info
	if type(petID) == "string" and petID:find("^BattlePet%-") then
		info = ns.petInfo:Get(petID)
	end
	if (not info or not info.valid) and team.tags and team.tags[slot] then
		local speciesID = ns.tags:GetSpecies(team.tags[slot])
		if speciesID then
			info = ns.petInfo:Get(speciesID)
		end
	end
	if (not info or not info.valid) and type(petID) == "number" then
		info = ns.petInfo:Get(petID)
	end
	if not info or not info.valid then
		return { icon = EMPTY_ICON, name = "Empty", abilities = abilities }
	end

	-- Prefer stored ability picks; fall back to species defaults when unset.
	for i = 1, 3 do
		if not abilities[i] or abilities[i] == 0 then
			abilities[i] = info.abilityIDs and info.abilityIDs[i] or 0
		end
	end

	return {
		icon = info.icon or EMPTY_ICON,
		name = info.name or "Pet",
		level = info.level,
		health = info.health,
		maxHealth = info.maxHealth,
		power = info.power,
		speed = info.speed,
		abilities = abilities,
		injured = info.maxHealth and info.maxHealth > 0 and info.health and info.health < info.maxHealth,
	}
end

local function showTeamPetTooltip(owner, display)
	if not display then
		return
	end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(display.name or "Pet", 1, 1, 1)
	if display.level and display.level > 0 then
		GameTooltip:AddLine(format("Level %d", display.level), 0.8, 0.8, 0.8)
	end
	if display.maxHealth and display.maxHealth > 0 then
		GameTooltip:AddLine(format("Health %d / %d", display.health or 0, display.maxHealth), 0.7, 0.9, 0.7)
	end
	local anyAbility = false
	for i = 1, 3 do
		local abilityID = display.abilities and display.abilities[i]
		if type(abilityID) == "number" and abilityID > 0 then
			if not anyAbility then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine("Abilities", 1, 0.82, 0)
				anyAbility = true
			end
			local ok, _, abilityName = pcall(C_PetBattles.GetAbilityInfoByID, abilityID)
			GameTooltip:AddLine(format("  %d. %s", i, (ok and abilityName) or ("Ability " .. abilityID)), 0.9, 0.9, 0.9)
		end
	end
	GameTooltip:AddLine(" ", 1, 1, 1)
	GameTooltip:AddLine("Hover an ability icon for details.", 0.55, 0.55, 0.55)
	GameTooltip:Show()
end

local function showMenu(menu, anchor)
	ns.menu:Show(menu, anchor)
end

local function npcName(npcID)
	return ns.targetInfo:GetNpcName(npcID)
end

function panel:GetExpandedHeaders()
	if not self.expandedHeaders then
		self.expandedHeaders = {}
	end
	return self.expandedHeaders
end

-- How many NPCs under this header have at least one linked team.
function panel:CountLinkedInHeader(headerID)
	local count = 0
	for _, row in ipairs(ns.notableData:GetInHeader(headerID)) do
		if ns.savedTargets:HasTeams(row.npcID) then
			count = count + 1
		end
	end
	return count
end

local function speciesFromPet(pet)
	if type(pet) == "number" then
		return pet
	end
	return type(pet) == "string" and tonumber(pet:match("battlepet:(%d+)")) or nil
end

-- Search matches the trainer's name or one of its pets' names.
local function npcMatchesSearch(npcID, search)
	if npcName(npcID):lower():find(search, 1, true) then
		return true
	end
	for _, pet in ipairs(ns.notableData:GetPets(npcID)) do
		local speciesID = speciesFromPet(pet)
		local name = speciesID and C_PetJournal.GetPetInfoBySpeciesID(speciesID)
		if type(name) == "string" and name:lower():find(search, 1, true) then
			return true
		end
	end
	return false
end

-- Searching: matching trainers under their zone, every zone opened. A zone whose
-- name matches lists all its trainers.
function panel:BuildSearchRows(search)
	local rows = {}
	local listed = {}
	for _, headerID in ipairs(ns.notableData:GetHeaderOrder()) do
		local header = ns.notableData:GetHeaderByID(headerID)
		if header then
			local zoneMatch = (header.name or ""):lower():find(search, 1, true)
			local headerRow
			for _, row in ipairs(ns.notableData:GetInHeader(headerID)) do
				listed[row.npcID] = true
				if zoneMatch or npcMatchesSearch(row.npcID, search) then
					if not headerRow then
						headerRow = { kind = "header", headerID = headerID, header = header, forceExpanded = true }
						rows[#rows + 1] = headerRow
					end
					rows[#rows + 1] = { kind = "npc", npcID = row.npcID, row = row }
				end
			end
		end
	end
	local others = {}
	for npcID in ns.savedTargets:AllTargets() do
		if not listed[npcID] and npcMatchesSearch(npcID, search) then
			others[#others + 1] = npcID
		end
	end
	if #others > 0 then
		table.sort(others, function(a, b)
			return npcName(a):lower() < npcName(b):lower()
		end)
		rows[#rows + 1] = {
			kind = "header",
			headerID = "other",
			header = { name = "Other Linked Targets" },
			forceExpanded = true,
		}
		for i = 1, #others do
			rows[#rows + 1] = { kind = "npc", npcID = others[i] }
		end
	end
	if #rows == 0 then
		rows[#rows + 1] = { kind = "empty", text = "No targets match." }
	end
	self.rows = rows
	return rows
end

function panel:BuildListRows()
	if self.searchText then
		return self:BuildSearchRows(self.searchText)
	end
	local rows = {}
	local expanded = self:GetExpandedHeaders()
	local listed = {}

	-- Single catalog: all notable trainers by zone/expansion header.
	for _, headerID in ipairs(ns.notableData:GetHeaderOrder()) do
		local header = ns.notableData:GetHeaderByID(headerID)
		if header then
			rows[#rows + 1] = { kind = "header", headerID = headerID, header = header }
			if expanded[headerID] then
				for _, row in ipairs(ns.notableData:GetInHeader(headerID)) do
					listed[row.npcID] = true
					rows[#rows + 1] = { kind = "npc", npcID = row.npcID, row = row }
				end
			else
				for _, row in ipairs(ns.notableData:GetInHeader(headerID)) do
					listed[row.npcID] = true
				end
			end
		end
	end

	-- Linked custom NPCs that aren't in the notable catalog.
	local orphans = {}
	for npcID in ns.savedTargets:AllTargets() do
		if not listed[npcID] then
			orphans[#orphans + 1] = npcID
		end
	end
	if #orphans > 0 then
		table.sort(orphans, function(a, b)
			return npcName(a):lower() < npcName(b):lower()
		end)
		local otherID = "other"
		rows[#rows + 1] = {
			kind = "header",
			headerID = otherID,
			header = { name = "Other Linked Targets" },
		}
		-- Default expanded for the small orphan set.
		if expanded[otherID] == nil then
			expanded[otherID] = true
		end
		if expanded[otherID] then
			for i = 1, #orphans do
				rows[#rows + 1] = { kind = "npc", npcID = orphans[i] }
			end
		end
	end

	if #rows == 0 then
		rows[#rows + 1] = { kind = "empty", text = "No targets found." }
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
		button.Label:SetPoint("RIGHT", -8, 0)
		button.Label:SetJustifyH("LEFT")

		button.Badge = button:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		button.Badge:SetPoint("RIGHT", -8, 0)

		-- Opponent pet icons (right side, before linked-team badge).
		button.EnemyIcons = {}
		for s = 1, 3 do
			local icon = button:CreateTexture(nil, "OVERLAY")
			icon:SetSize(16, 16)
			icon:SetPoint("RIGHT", button, "RIGHT", -28 - (3 - s) * 18, 0)
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			icon:Hide()
			button.EnemyIcons[s] = icon
		end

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

local function hideEnemyIcons(button)
	if not button.EnemyIcons then
		return
	end
	for s = 1, 3 do
		button.EnemyIcons[s]:Hide()
	end
end

local function petTypeIcon(petType)
	local suffix = petType and _G.PET_TYPE_SUFFIX and _G.PET_TYPE_SUFFIX[petType]
	if suffix then
		return "Interface\\Icons\\Pet_Type_" .. suffix
	end
	return nil
end

local function showEnemyIcons(button, npcID, rightInset)
	hideEnemyIcons(button)
	rightInset = rightInset or 8
	local pets = ns.notableData:GetPets(npcID) or {}
	local shown = {}
	for s = 1, math.min(3, #pets) do
		local display = ns.notableData:GetEnemyDisplay(pets[s])
		if display then
			shown[#shown + 1] = display
		elseif pets[s] then
			-- Still reserve a slot so 1-pet trainers aren't "blank" if journal lookup lags.
			shown[#shown + 1] = { icon = "Interface\\Icons\\INV_Misc_QuestionMark" }
		end
	end
	for i = 1, #shown do
		local icon = button.EnemyIcons[i]
		icon:ClearAllPoints()
		icon:SetPoint("RIGHT", button, "RIGHT", -(rightInset + (#shown - i) * 18), 0)
		local tex = shown[i].icon or petTypeIcon(shown[i].petType) or "Interface\\Icons\\INV_Misc_QuestionMark"
		icon:SetTexture(tex)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		icon:Show()
	end
	return #shown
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
			button.Badge:SetText("")
			hideEnemyIcons(button)
			button.Label:ClearAllPoints()
			if row.kind == "header" then
				local expanded = row.forceExpanded or self:GetExpandedHeaders()[row.headerID]
				ns.ink:SetExpandDisc(button, expanded, true)
				button.Label:SetPoint("LEFT", button.ExpandDisc, "RIGHT", 6, 0)
				button.Label:SetText(row.header.name or ("Map " .. row.headerID))
				button.Label:SetFontObject(GameFontNormalSmall)
				button.Label:SetTextColor(0.95, 0.92, 0.86)
				ns.panelSurface:ApplyRowBackground(button.Background, "header")
				local linked = self:CountLinkedInHeader(row.headerID)
				if linked > 0 then
					button.Badge:SetText(tostring(linked))
					button.Badge:SetTextColor(0.55, 0.85, 0.55)
					button.Label:SetPoint("RIGHT", -28, 0)
				else
					button.Label:SetPoint("RIGHT", -8, 0)
				end
			elseif row.kind == "empty" then
				ns.ink:SetExpandDisc(button, false, false)
				button.Label:SetPoint("LEFT", 8, 0)
				button.Label:SetText(row.text or "")
				button.Label:SetFontObject(GameFontDisableSmall)
				ns.panelSurface:ApplyRowBackground(button.Background, "normal")
				button.Label:SetPoint("RIGHT", -8, 0)
			else
				ns.ink:SetExpandDisc(button, false, false)
				button.Label:SetPoint("LEFT", 8, 0)
				local selected = self.selectedNpcID == row.npcID
				local hasTeams = ns.savedTargets:HasTeams(row.npcID)
				local current = ns.targetInfo.currentTarget == row.npcID
				local prefix = current and "* " or ""
				button.Label:SetText(prefix .. npcName(row.npcID))
				button.Label:SetFontObject(GameFontHighlightSmall)
				button.Label:SetTextColor(1, 1, 1)
				ns.panelSurface:ApplyRowBackground(button.Background, selected and "selected" or "normal")
				local badgePad = 8
				if hasTeams then
					local teams = ns.savedTargets[row.npcID]
					button.Badge:SetText(teams and tostring(#teams) or "")
					button.Badge:SetTextColor(0.55, 0.85, 0.55)
					badgePad = 28
				end
				local enemyCount = showEnemyIcons(button, row.npcID, badgePad)
				local rightPad = badgePad + (enemyCount > 0 and (enemyCount * 18 + 4) or 0)
				button.Label:SetPoint("RIGHT", -rightPad, 0)
			end
		end
		end
	end
end

function panel:OnRowClick(row, mouseButton, anchor)
	if not row then
		return
	end
	if row.kind == "header" then
		if row.forceExpanded then
			return
		end
		local expanded = self:GetExpandedHeaders()
		expanded[row.headerID] = not expanded[row.headerID]
		self:UpdateList()
		return
	end
	if row.kind ~= "npc" then
		return
	end

	if mouseButton == "RightButton" then
		self:OpenNpcMenu(row.npcID, anchor)
		return
	end

	-- keepScroll: don't yank the list when clicking a visible row.
	self:SelectNpc(row.npcID, { scrollTo = false })
end

function panel:SelectNpc(npcID, opts)
	opts = opts or {}
	-- Default scroll only for external jumps (interact / assign); clicks pass scrollTo=false.
	local scrollTo = opts.scrollTo
	if scrollTo == nil then
		scrollTo = true
	end

	self.selectedNpcID = npcID
	ns.targetInfo:SetRecentTarget(npcID)

	-- Expand the map header so the row can be found in the zone list.
	local row = npcID and ns.notableData:Get(npcID)
	if row and row.headerID then
		self:GetExpandedHeaders()[row.headerID] = true
	else
		-- Custom linked NPC: keep the Other section open.
		self:GetExpandedHeaders().other = true
	end

	self:UpdateList()
	if scrollTo then
		self:EnsureNpcVisible(npcID)
	end
	self:UpdateDetail()
end

-- Scroll only if the NPC row is off-screen; never force it to the top.
function panel:EnsureNpcVisible(npcID)
	if not npcID or not self.rows then
		return
	end
	local index
	for i = 1, #self.rows do
		local row = self.rows[i]
		if row.kind == "npc" and row.npcID == npcID then
			index = i
			break
		end
	end
	if not index then
		return
	end
	local visible = (self.list and self.list.visibleCount) or #(self.list and self.list.buttons or {})
	if visible < 1 then
		return
	end
	local maxOffset = math.max(0, #self.rows - visible)
	local offset = self.offset or 0
	local first = offset + 1
	local last = offset + visible
	if index >= first and index <= last then
		return
	end
	if index < first then
		offset = index - 1
	else
		offset = index - visible
	end
	self.offset = math.max(0, math.min(offset, maxOffset))
	self:UpdateList()
end

function panel:ScrollToNpc(npcID)
	self:EnsureNpcVisible(npcID)
end

function panel:OpenNpcMenu(npcID, anchor)
	local menu = {
		{ text = npcName(npcID), isTitle = true },
		{
			text = "Assign Team…",
			func = function()
				panel:OpenAssignMenu(npcID, anchor)
			end,
		},
	}
	local preferred = ns.savedTargets:GetPreferredTeamID(npcID)
	if preferred then
		menu[#menu + 1] = {
			text = "Load Preferred",
			func = function()
				ns.loadTeam:LoadTeamID(preferred)
			end,
		}
	end
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end

function panel:OpenAssignMenu(npcID, anchor)
	local menu = { { text = "Assign Team", isTitle = true } }
	local assigned = {}
	local existing = ns.savedTargets[npcID]
	if existing then
		for i = 1, #existing do
			assigned[existing[i]] = true
		end
	end

	local names = {}
	for teamID, team in ns.savedTeams:AllTeams() do
		if type(team) == "table" and team.name then
			names[#names + 1] = { teamID = teamID, name = team.name }
		end
	end
	table.sort(names, function(a, b)
		return a.name:lower() < b.name:lower()
	end)

	for i = 1, #names do
		local entry = names[i]
		if not assigned[entry.teamID] then
			menu[#menu + 1] = {
				text = entry.name,
				func = function()
					if ns.interact and ns.interact.SuppressCurrent then
						ns.interact:SuppressCurrent()
					end
					ns.savedTargets:AttachTeam(npcID, entry.teamID, false)
					panel:SelectNpc(npcID)
				end,
			}
		end
	end

	if #menu == 1 then
		menu[#menu + 1] = { text = "No teams available", disabled = true }
	end
	menu[#menu + 1] = { text = "Cancel" }
	showMenu(menu, anchor)
end

function panel:LayoutEnemyRow()
	local detail = self.detail
	local row = detail and detail.EnemyRow
	if not row or not detail.enemySlots then
		return
	end
	local width = row:GetWidth() or 300
	local col = width / 3
	for i = 1, 3 do
		local slot = detail.enemySlots[i]
		slot:ClearAllPoints()
		slot:SetPoint("TOPLEFT", (i - 1) * col + 2, 0)
		slot:SetSize(math.max(40, col - 4), ENEMY_ROW_HEIGHT)
	end
end

function panel:UpdateEnemyPets(npcID)
	local detail = self.detail
	if not detail or not detail.enemySlots then
		return
	end

	self:LayoutEnemyRow()
	local pets = npcID and ns.notableData:GetPets(npcID) or {}
	local any = false
	for i = 1, 3 do
		local slot = detail.enemySlots[i]
		local display = pets[i] and ns.notableData:GetEnemyDisplay(pets[i])
		if display then
			any = true
			slot:Show()
			slot.Icon:SetTexture(display.icon)
			slot.Name:SetText(display.name or "")
			for a = 1, 3 do
				local ab = slot.abilities[a]
				local abilityID = display.abilities and display.abilities[a]
				if type(abilityID) == "table" then
					abilityID = abilityID.abilityID or abilityID[1]
				end
				ab.abilityID = abilityID
				if type(abilityID) == "number" then
					ab.Icon:SetTexture(ns.petInfo:GetAbilityIcon(abilityID) or "Interface\\Icons\\INV_Misc_QuestionMark")
					ab:Show()
				else
					ab.abilityID = nil
					ab:Hide()
				end
			end
		else
			slot:Hide()
		end
	end
	if detail.EnemyLabel then
		detail.EnemyLabel:SetShown(true)
		detail.EnemyLabel:SetText(any and "Opponent pets" or "Opponent pets unknown")
	end
	if detail.EnemyRow then
		detail.EnemyRow:SetShown(true)
	end
end

function panel:UpdateTargetModel(npcID)
	local model = self.detail and self.detail.Model
	if not model then
		return
	end
	if self.detail and self.detail.Portrait then
		self.detail.Portrait:Hide()
	end
	if ns.npcModel and ns.npcModel.ModelsEnabled and not ns.npcModel:ModelsEnabled() then
		if ns.npcModel.Conceal then
			ns.npcModel:Conceal(model)
		else
			model:ClearModel()
			model:Hide()
		end
		local portrait = ns.npcModel.EnsurePortrait and ns.npcModel:EnsurePortrait(self.detail, "Portrait", self.detail)
		if portrait and npcID and ns.npcModel.ShowTrainerPortrait then
			ns.npcModel:ShowTrainerPortrait(portrait, npcID, model, 96)
		elseif portrait then
			portrait:Hide()
		end
		return
	end
	if ns.npcModel then
		ns.npcModel:Apply(model, npcID)
	end
end

function panel:UpdateDetail()
	local detail = self.detail
	if not detail then
		return
	end

	local npcID = self.selectedNpcID
	if not npcID then
		detail.Name:SetText("Select a target")
		detail.Sub:SetText("Expand a zone, or target a battle pet / trainer in the world.")
		detail.Load:Disable()
		detail.Assign:Disable()
		detail.Create:Disable()
		detail.Suggest:Disable()
		self.suggestion = nil
		detail.TeamsLabel:SetText("Your teams (top = preferred)")
		self:UpdateEnemyPets(nil)
		self:UpdateTeamList({})
		self:UpdateTargetModel(nil)
		return
	end

	detail.Name:SetText(npcName(npcID))
	local header = ns.notableData:GetHeader(npcID)
	local notable = ns.notableData:Get(npcID)
	local parts = {}
	if header then
		parts[#parts + 1] = header.name
	end
	if notable and notable.mapID and C_Map and C_Map.GetMapInfo then
		local info = C_Map.GetMapInfo(notable.mapID)
		if info and info.name and info.name ~= (header and header.name) then
			parts[#parts + 1] = info.name
		end
	end
	parts[#parts + 1] = "NPC " .. npcID
	detail.Sub:SetText(table.concat(parts, "  ·  "))

	self:UpdateEnemyPets(npcID)
	self:UpdateTargetModel(npcID)

	local teams = ns.savedTargets[npcID] or {}
	detail.Load:SetEnabled(#teams > 0)
	detail.Assign:Enable()
	detail.Create:Enable()
	local hasEnemies = #(ns.notableData:GetPets(npcID) or {}) > 0
	detail.Suggest:SetEnabled(hasEnemies)
	-- With no saved team, the team strip offers a suggested counter team.
	if #teams == 0 and hasEnemies then
		self.suggestion = self:GetSuggestion(npcID)
	else
		self.suggestion = nil
	end
	detail.TeamsLabel:SetText(self.suggestion and "Suggested team from your pets" or "Your teams (top = preferred)")
	self:UpdateTeamList(teams)
end

-- Cached per trainer until the collection changes (scoring walks every pet).
function panel:GetSuggestion(npcID)
	if self.suggestionCache and self.suggestionCache.npcID == npcID and not self.suggestionDirty then
		return self.suggestionCache.result
	end
	self.suggestionDirty = nil
	self.suggestionCache = { npcID = npcID, result = ns.counterTeam:Build(npcID) }
	return self.suggestionCache.result
end

function panel:ShowSuggestionRow(button, suggestion)
	button.teamID = nil
	button.suggestion = suggestion
	button:Show()
	button.Label:SetText("|cffffd100Suggested team|r  |cff8c8c8c(click to load)|r")
	button.Stats:SetText("Right-click to save it as a team for this target.")
	ns.panelSurface:ApplyRowBackground(button.Background, "normal")
	for slot = 1, 3 do
		local petBtn = button.Pets[slot]
		local pick = suggestion.slots[slot]
		petBtn.display = nil
		petBtn.pick = pick
		if pick then
			petBtn:Show()
			petBtn.Icon:SetTexture(pick.info.icon or EMPTY_ICON)
			petBtn.Icon:SetDesaturated(false)
			for a = 1, 3 do
				local ab = petBtn.abilities[a]
				local abilityID = pick.abilities[a]
				if abilityID and abilityID > 0 then
					ab.abilityID = abilityID
					ab.Icon:SetTexture(ns.petInfo:GetAbilityIcon(abilityID) or EMPTY_ICON)
					ab:Show()
				else
					ab.abilityID = nil
					ab:Hide()
				end
			end
		else
			petBtn:Hide()
		end
	end
end

function panel:LoadSuggestion(save)
	local npcID = self.selectedNpcID
	local suggestion = npcID and ns.counterTeam:Build(npcID)
	if not suggestion then
		print(ns.constants.CHAT_PREFIX .. " No suggestion: Fight Club doesn't know this target's pets, or none of yours can battle.")
		return
	end
	ns.counterTeam:Load(suggestion, function(ok)
		if save then
			panel:SaveLoadoutForNpc(npcID)
		end
		panel:UpdateDetail()
		if not ok then
			print(ns.constants.CHAT_PREFIX .. " Some suggested pets or abilities didn't load. Try again in a moment.")
		end
	end)
end

-- Save what's in the battle slots as a team linked to the target, and mark it loaded.
function panel:SaveLoadoutForNpc(npcID)
	ns.savedTeams:EmptySideline()
	local sideline = ns.savedTeams:GetSideline()
	ns.savedTeams:FillFromLoadout(sideline)
	sideline.name = ns.savedTeams:MakeUniqueName(npcName(npcID))
	ns.savedTargets:AttachToSideline(npcID)
	local teamID = ns.savedTeams:Create(sideline)
	ns.savedTargets:AttachTeam(npcID, teamID, true)
	ns.settings.currentTeamID = teamID
	ns.events:Fire("FIGHTCLUB_TEAM_LOADED", teamID)
	print(format("%s Saved |cffffffff%s|r as a team for %s.", ns.constants.CHAT_PREFIX, ns.savedTeams[teamID].name, npcName(npcID)))
end

function panel:UpdateTeamList(teams)
	local list = self.teamList
	if not list then
		return
	end
	for _, button in ipairs(list.buttons) do
		button.suggestion = nil
		for slot = 1, 3 do
			button.Pets[slot].pick = nil
		end
	end
	if (not teams or #teams == 0) and self.suggestion then
		list.rows = {}
		list.Scroll:SetShown(false)
		self:ShowSuggestionRow(list.buttons[1], self.suggestion)
		for i = 2, #list.buttons do
			list.buttons[i]:Hide()
		end
		return
	end
	list.rows = teams or {}
	local offset = list.offset or 0
	local maxOffset = math.max(0, #list.rows - #list.buttons)
	if offset > maxOffset then
		offset = maxOffset
		list.offset = offset
	end
	list.Scroll:SetMinMaxValues(0, maxOffset)
	list.Scroll:SetValue(offset)
	list.Scroll:SetShown(maxOffset > 0)

	local preferredID = self.selectedNpcID and ns.savedTargets:GetPreferredTeamID(self.selectedNpcID)

	for i, button in ipairs(list.buttons) do
		local teamID = list.rows[offset + i]
		button.teamID = teamID
		if not teamID then
			button:Hide()
		else
			button:Show()
			local team = ns.savedTeams[teamID]
			local preferred = preferredID and teamID == preferredID
			local loaded = ns.settings.currentTeamID == teamID
			local prefix = preferred and "* " or ""
			if loaded then
				prefix = prefix .. "[L] "
			end
			button.Label:SetText(prefix .. (team and team.name or teamID))
			local rec = self.selectedNpcID and ns.battleTimer:GetStats(teamID, self.selectedNpcID)
			if rec then
				local summary = ns.battleTimer:FormatSummary(rec)
				local wl = format("%d-%d", rec.wins or 0, rec.losses or 0)
				button.Stats:SetText(summary and (wl .. "  ·  " .. summary) or wl)
			else
				button.Stats:SetText("")
			end
			-- Preferred is marked with "*"; loaded gets a soft selected wash.
			ns.panelSurface:ApplyRowBackground(button.Background, loaded and "selected" or "normal")

			for slot = 1, 3 do
				local petBtn = button.Pets[slot]
				local display = getTeamSlotDisplay(team, slot)
				petBtn.display = display
				if display then
					petBtn:Show()
					petBtn.Icon:SetTexture(display.icon or EMPTY_ICON)
					petBtn.Icon:SetDesaturated(display.injured and true or false)
					for a = 1, 3 do
						local ab = petBtn.abilities[a]
						local abilityID = display.abilities and display.abilities[a]
						if type(abilityID) == "number" and abilityID > 0 then
							ab.abilityID = abilityID
							ab.Icon:SetTexture(ns.petInfo:GetAbilityIcon(abilityID) or EMPTY_ICON)
							ab:Show()
						else
							ab.abilityID = nil
							ab:Hide()
						end
					end
				else
					petBtn:Hide()
					petBtn.display = nil
				end
			end
		end
	end
end

function panel:OpenTeamRowMenu(teamID, anchor)
	local npcID = self.selectedNpcID
	if not npcID or not teamID then
		return
	end
	local team = ns.savedTeams[teamID]
	local menu = {
		{ text = team and team.name or teamID, isTitle = true },
		{
			text = "Load",
			func = function()
				ns.loadTeam:LoadTeamID(teamID)
			end,
		},
		{
			text = "Prefer (move to top)",
			func = function()
				ns.savedTargets:PreferTeam(npcID, teamID)
				panel:UpdateDetail()
				panel:UpdateList()
			end,
		},
		{
			text = "Unlink",
			func = function()
				ns.savedTargets:DetachTeam(npcID, teamID)
				panel:UpdateDetail()
				panel:UpdateList()
			end,
		},
		{ text = "Cancel" },
	}
	showMenu(menu, anchor)
end

function panel:CreateTeamForNpc()
	local npcID = self.selectedNpcID
	if not npcID then
		return
	end
	if ns.interact and ns.interact.SuppressCurrent then
		ns.interact:SuppressCurrent()
	end
	ns.savedTeams:EmptySideline()
	local sideline = ns.savedTeams:GetSideline()
	sideline.name = ns.savedTeams:MakeUniqueName(npcName(npcID))
	ns.savedTargets:AttachToSideline(npcID)
	local teamID = ns.savedTeams:Create(sideline)
	ns.savedTargets:AttachTeam(npcID, teamID, true)
	if ns.interact and ns.interact.SuppressCurrent then
		ns.interact:SuppressCurrent()
	end
	if ns.ui then
		ns.ui:SetPanel(ns.constants.PANEL_TEAMS)
	end
	if ns.panels.teams then
		ns.panels.teams.selectedTeamID = teamID
		ns.savedTeams:CopyToSideline(teamID)
		if ns.panels.teams.Refresh then
			ns.panels.teams:Refresh()
		end
	end
end

function panel:Refresh()
	self:LayoutList()
	self:UpdateList()
	self:UpdateDetail()
end

function panel:Setup(frame)
	self.frame = frame
	frame.Body:Hide()
	frame.Title:Hide()
	self.offset = 0

	local search = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
	search:SetHeight(20)
	search:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -4)
	search:SetWidth(LIST_WIDTH - 12)
	search:SetAutoFocus(false)
	if search.Instructions then
		search.Instructions:SetText("Search trainers, zones, pets")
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

	local list = ns.panelSurface:Create(frame)
	list:SetPoint("TOPLEFT", 0, -28)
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

	local detail = ns.panelSurface:Create(frame)
	detail:SetPoint("TOPLEFT", frame, "TOPLEFT", LIST_WIDTH, 0)
	detail:SetPoint("BOTTOMRIGHT", 0, 0)
	self.detail = detail
	ns.panelSurface:AddDivider(frame, list)

	-- Top: name + info
	detail.Name = detail:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	detail.Name:SetPoint("TOPLEFT", 12, -10)
	detail.Name:SetPoint("TOPRIGHT", -12, -10)
	detail.Name:SetJustifyH("LEFT")
	detail.Name:SetText("Select a target")

	detail.Sub = detail:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	detail.Sub:SetPoint("TOPLEFT", detail.Name, "BOTTOMLEFT", 0, -4)
	detail.Sub:SetPoint("TOPRIGHT", -12, 0)
	detail.Sub:SetJustifyH("LEFT")
	detail.Sub:SetText("Expand a zone, or target a battle pet / trainer in the world.")

	detail.EnemyLabel = detail:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	detail.EnemyLabel:SetPoint("TOPLEFT", detail.Sub, "BOTTOMLEFT", 0, -10)
	detail.EnemyLabel:SetText("Opponent pets")

	-- Opponent pets in one horizontal row (icon + name, abilities underneath).
	local enemyRow = CreateFrame("Frame", nil, detail)
	enemyRow:SetPoint("TOPLEFT", detail.EnemyLabel, "BOTTOMLEFT", 0, -4)
	enemyRow:SetPoint("TOPRIGHT", -12, 0)
	enemyRow:SetHeight(ENEMY_ROW_HEIGHT)
	enemyRow:SetScript("OnSizeChanged", function()
		panel:LayoutEnemyRow()
	end)
	detail.EnemyRow = enemyRow

	detail.enemySlots = {}
	for i = 1, 3 do
		local slot = CreateFrame("Frame", nil, enemyRow)
		slot:SetSize(100, ENEMY_ROW_HEIGHT)

		slot.Icon = slot:CreateTexture(nil, "ARTWORK")
		slot.Icon:SetSize(28, 28)
		slot.Icon:SetPoint("TOPLEFT", 0, 0)
		slot.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

		slot.Name = slot:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		slot.Name:SetPoint("TOPLEFT", slot.Icon, "TOPRIGHT", 6, -2)
		slot.Name:SetPoint("RIGHT", -2, 0)
		slot.Name:SetJustifyH("LEFT")
		slot.Name:SetWordWrap(false)

		slot.abilities = {}
		for a = 1, 3 do
			local ab = CreateFrame("Button", nil, slot)
			ab:SetSize(20, 20)
			ab:SetPoint("TOPLEFT", slot.Icon, "BOTTOMLEFT", (a - 1) * 22, -4)
			ab.Icon = ab:CreateTexture(nil, "ARTWORK")
			ab.Icon:SetAllPoints()
			ab.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			ab:SetScript("OnEnter", function(self)
				if self.abilityID and ns.abilityTooltip then
					ns.abilityTooltip:Show(self, self.abilityID)
				end
			end)
			ab:SetScript("OnLeave", function()
				if ns.abilityTooltip then
					ns.abilityTooltip:Hide()
				end
			end)
			ab:Hide()
			slot.abilities[a] = ab
		end

		slot:Hide()
		detail.enemySlots[i] = slot
	end

	-- Bottom zone: actions, then a short team list above them, model fills the middle.
	local function actionBtn(text, width)
		local button = CreateFrame("Button", nil, detail, "UIPanelButtonTemplate")
		button:SetSize(width, 22)
		button:SetText(text)
		return button
	end

	detail.Load = actionBtn("Load", 70)
	detail.Load:SetPoint("BOTTOMLEFT", 12, 10)
	detail.Load:SetScript("OnClick", function()
		local npcID = panel.selectedNpcID
		local teamID = npcID and ns.savedTargets:GetPreferredTeamID(npcID)
		if teamID then
			ns.loadTeam:LoadTeamID(teamID)
			panel:UpdateDetail()
			panel:UpdateList()
		end
	end)
	detail.Assign = actionBtn("Assign…", 80)
	detail.Assign:SetPoint("LEFT", detail.Load, "RIGHT", 6, 0)
	detail.Assign:SetScript("OnClick", function(self)
		if panel.selectedNpcID then
			panel:OpenAssignMenu(panel.selectedNpcID, self)
		end
	end)
	detail.Create = actionBtn("Create Team", 100)
	detail.Create:SetPoint("LEFT", detail.Assign, "RIGHT", 6, 0)
	detail.Create:SetScript("OnClick", function()
		panel:CreateTeamForNpc()
	end)
	detail.Suggest = actionBtn("Suggest Team", 104)
	detail.Suggest:SetPoint("LEFT", detail.Create, "RIGHT", 6, 0)
	detail.Suggest:SetScript("OnClick", function()
		panel:LoadSuggestion(false)
	end)
	detail.Suggest:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Suggest Team", 1, 1, 1)
		GameTooltip:AddLine("Load your best counter for each of this target's pets, with abilities that hit them hard. It isn't saved unless you save it.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	detail.Suggest:SetScript("OnLeave", GameTooltip_Hide)

	local teamListHeight = TEAM_ROW_VISIBLE * TEAM_ROW_HEIGHT
	local teamList = CreateFrame("Frame", nil, detail)
	teamList:SetPoint("BOTTOMLEFT", 12, ACTION_BAR_HEIGHT)
	teamList:SetPoint("BOTTOMRIGHT", -12, ACTION_BAR_HEIGHT)
	teamList:SetHeight(teamListHeight)
	self.teamList = teamList
	teamList.buttons = {}
	teamList.offset = 0

	detail.TeamsLabel = detail:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	detail.TeamsLabel:SetPoint("BOTTOMLEFT", teamList, "TOPLEFT", 0, 2)
	detail.TeamsLabel:SetJustifyH("LEFT")
	detail.TeamsLabel:SetText("Your teams (top = preferred)")

	-- Middle: 3D model between opponent row and team strip (anchor to frames, not FontStrings).
	local model = CreateFrame("PlayerModel", nil, detail)
	model:SetPoint("TOPLEFT", enemyRow, "BOTTOMLEFT", 20, -8)
	-- Leave a slim gap above the team strip for the "Your teams" label (~16px).
	model:SetPoint("BOTTOMRIGHT", teamList, "TOPRIGHT", -20, 16)
	model:SetFrameLevel(detail:GetFrameLevel() + 1)
	model:Hide()
	if ns.npcModel then
		ns.npcModel:AttachDragRotate(model)
	end
	detail.Model = model

	-- Keep teams above the model if anything overlaps.
	teamList:SetFrameLevel(detail:GetFrameLevel() + 5)

	for i = 1, TEAM_ROW_VISIBLE do
		local button = CreateFrame("Button", nil, teamList)
		button:SetHeight(TEAM_ROW_HEIGHT)
		button:SetPoint("TOPLEFT", 0, -(i - 1) * TEAM_ROW_HEIGHT)
		button:SetPoint("TOPRIGHT", -18, -(i - 1) * TEAM_ROW_HEIGHT)
		button.Background = button:CreateTexture(nil, "BACKGROUND")
		button.Background:SetAllPoints()
		ns.panelSurface:ApplyRowBackground(button.Background, "normal")
		button.Highlight = button:CreateTexture(nil, "HIGHLIGHT")
		button.Highlight:SetAllPoints()
		ns.panelSurface:ApplyRowBackground(button.Highlight, "hover")
		button.Label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		button.Label:SetPoint("TOPLEFT", 8, -6)
		button.Label:SetPoint("RIGHT", -(TEAM_PET_SIZE * 3 + 28), 0)
		button.Label:SetJustifyH("LEFT")
		button.Label:SetWordWrap(false)

		-- Record and battle times of this team against the selected target.
		button.Stats = button:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		button.Stats:SetPoint("TOPLEFT", button.Label, "BOTTOMLEFT", 0, -4)
		button.Stats:SetPoint("RIGHT", button.Label, "RIGHT", 0, 0)
		button.Stats:SetJustifyH("LEFT")
		button.Stats:SetWordWrap(false)

		button:SetScript("OnEnter", function(self)
			if self.suggestion then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText("Suggested team", 1, 1, 1)
				GameTooltip:AddLine("Your best counter for each of this target's pets, with abilities that hit them hard. Hover a pet to see why it was picked.", 0.8, 0.8, 0.8, true)
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine("Click to load. Right-click to save it as a team.", 0.55, 0.55, 0.55)
				GameTooltip:Show()
				return
			end
			if not (self.teamID and panel.selectedNpcID) then
				return
			end
			local team = ns.savedTeams[self.teamID]
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(team and team.name or self.teamID, 1, 1, 1)
			GameTooltip:AddLine("vs " .. ns.targetInfo:GetNpcName(panel.selectedNpcID), 1, 0.82, 0)
			ns.battleTimer:AddTargetTooltipLines(GameTooltip, self.teamID, panel.selectedNpcID)
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Click to load. Right-click for options.", 0.55, 0.55, 0.55)
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", GameTooltip_Hide)

		-- Three pet icons + ability ability icons (mouseover for ability details).
		button.Pets = {}
		for slot = 1, 3 do
			local petBtn = CreateFrame("Button", nil, button)
			petBtn:SetSize(TEAM_PET_SIZE, TEAM_PET_SIZE)
			petBtn:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -8 - (3 - slot) * (TEAM_PET_SIZE + 6), 6)
			petBtn.Icon = petBtn:CreateTexture(nil, "ARTWORK")
			petBtn.Icon:SetAllPoints()
			petBtn.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			petBtn:SetScript("OnEnter", function(self)
				if self.pick then
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					ns.counterTeam:AddPickTooltip(GameTooltip, self.pick)
					GameTooltip:Show()
					return
				end
				showTeamPetTooltip(self, self.display)
			end)
			petBtn:SetScript("OnLeave", function()
				GameTooltip:Hide()
				if ns.abilityTooltip then
					ns.abilityTooltip:Hide()
				end
			end)
			petBtn:SetScript("OnClick", function()
				-- Clicks pass through to load/prefer via the row; ignore on pet chrome.
			end)

			petBtn.abilities = {}
			for a = 1, 3 do
				local ab = CreateFrame("Button", nil, petBtn)
				ab:SetSize(TEAM_ABILITY_SIZE, TEAM_ABILITY_SIZE)
				ab:SetFrameLevel(petBtn:GetFrameLevel() + 2)
				-- Ability chips centered along the bottom edge of the pet icon.
				local abRowWidth = TEAM_ABILITY_SIZE * 3 + 2
				ab:SetPoint(
					"BOTTOMLEFT",
					petBtn,
					"BOTTOMLEFT",
					(TEAM_PET_SIZE - abRowWidth) / 2 + (a - 1) * (TEAM_ABILITY_SIZE + 1),
					2
				)
				ab.Icon = ab:CreateTexture(nil, "ARTWORK")
				ab.Icon:SetAllPoints()
				ab.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				ab:SetScript("OnEnter", function(self)
					GameTooltip:Hide()
					if self.abilityID and ns.abilityTooltip then
						local display = petBtn.display or (petBtn.pick and petBtn.pick.info)
						ns.abilityTooltip:Show(
							self,
							self.abilityID,
							display and display.maxHealth,
							display and display.power,
							display and display.speed
						)
					end
				end)
				ab:SetScript("OnLeave", function()
					if ns.abilityTooltip then
						ns.abilityTooltip:Hide()
					end
				end)
				ab:Hide()
				petBtn.abilities[a] = ab
			end

			petBtn:Hide()
			button.Pets[slot] = petBtn
		end

		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:SetScript("OnClick", function(self, mouseButton)
			if self.suggestion then
				if mouseButton == "RightButton" then
					showMenu({
						{ text = "Suggested team", isTitle = true },
						{ text = "Load", func = function() panel:LoadSuggestion(false) end },
						{ text = "Save as Team for This Target", func = function() panel:LoadSuggestion(true) end },
						{ text = "Cancel" },
					}, self)
				else
					panel:LoadSuggestion(false)
				end
				return
			end
			if not self.teamID then
				return
			end
			if mouseButton == "RightButton" then
				panel:OpenTeamRowMenu(self.teamID, self)
			else
				ns.loadTeam:LoadTeamID(self.teamID)
				panel:UpdateDetail()
			end
		end)
		teamList.buttons[i] = button
	end

	teamList.Scroll = ns.panelSurface:CreateSlimScrollBar(teamList)
	teamList.Scroll:SetPoint("TOPRIGHT", 0, -4)
	teamList.Scroll:SetPoint("BOTTOMRIGHT", 0, 4)
	teamList.Scroll:SetMinMaxValues(0, 0)
	teamList.Scroll:SetValueStep(1)
	teamList.Scroll:SetObeyStepOnDrag(true)
	teamList.Scroll:SetScript("OnValueChanged", function(_, value)
		teamList.offset = math.floor(value + 0.5)
		panel:UpdateTeamList(teamList.rows)
	end)
	teamList:EnableMouseWheel(true)
	teamList:SetScript("OnMouseWheel", function(_, delta)
		teamList.offset = math.max(0, (teamList.offset or 0) - delta)
		panel:UpdateTeamList(teamList.rows)
	end)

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
	ns.events:Register(panel, "FIGHTCLUB_ROSTER_UPDATED", function()
		panel.suggestionDirty = true
	end)
	ns.events:Register(panel, "FIGHTCLUB_BATTLESTATS_CHANGED", function()
		if panel.frame and panel.frame:IsShown() and panel.teamList then
			panel:UpdateTeamList(panel.teamList.rows)
		end
	end)
	ns.events:Register(panel, "FIGHTCLUB_TARGET_CHANGED", function()
		if panel.frame and panel.frame:IsShown() then
			panel:UpdateList()
			panel:UpdateDetail()
		end
	end)

	self:LayoutList()
	self:UpdateDetail()
end

function panel:OnShow()
	self:Refresh()
end
