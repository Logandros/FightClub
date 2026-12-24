local _, ns = ...

ns.notes = {}

local NOTES_HEIGHT = 140

local function ensureNotes()
	if type(FightClubSettings.PetNotes) ~= "table" then
		FightClubSettings.PetNotes = {}
	end
	return FightClubSettings.PetNotes
end

function ns.notes:Get(speciesID)
	if not speciesID then
		return ""
	end
	return ensureNotes()[speciesID] or ""
end

function ns.notes:Set(speciesID, text)
	if not speciesID then
		return
	end
	local notes = ensureNotes()
	if not text or text == "" then
		notes[speciesID] = nil
	else
		notes[speciesID] = text
	end
	ns.events:Fire("FIGHTCLUB_NOTES_CHANGED", speciesID)
end

-- Notes for one owned pet (by pet GUID), separate from the species notes.
local function ensurePetNotes()
	if type(FightClubSettings.PetIDNotes) ~= "table" then
		FightClubSettings.PetIDNotes = {}
	end
	return FightClubSettings.PetIDNotes
end

function ns.notes:GetPet(petID)
	if type(petID) ~= "string" then
		return ""
	end
	return ensurePetNotes()[petID] or ""
end

function ns.notes:SetPet(petID, text)
	if type(petID) ~= "string" then
		return
	end
	local notes = ensurePetNotes()
	if not text or text == "" then
		notes[petID] = nil
	else
		notes[petID] = text
	end
	ns.events:Fire("FIGHTCLUB_NOTES_CHANGED", nil, petID)
end

-- True when the species or this one pet has a note.
function ns.notes:HasAny(speciesID, petID)
	return self:Get(speciesID) ~= "" or self:GetPet(petID) ~= ""
end

function ns.notes:IsShown()
	return self.frame and self.frame:IsShown()
end

function ns.notes:Hide()
	if self.frame then
		self.frame:Hide()
	end
end

function ns.notes:Create(parent)
	if self.frame then
		self.frame:SetParent(parent or self.frame:GetParent())
		return self.frame
	end

	parent = parent or UIParent
	local frame = CreateFrame("Frame", "FightClubNotesFrame", parent, "BackdropTemplate")
	frame:SetHeight(NOTES_HEIGHT)
	frame:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 12,
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	frame:SetBackdropColor(0.05, 0.05, 0.08, 0.96)
	frame:SetBackdropBorderColor(0.7, 0.7, 0.7, 1)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:Hide()

	frame.Close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.Close:SetPoint("TOPRIGHT", 2, 2)
	frame.Close:SetScript("OnClick", function()
		frame:Hide()
	end)

	-- Drag from the title strip so the edit box keeps normal text selection.
	local drag = CreateFrame("Frame", nil, frame)
	drag:SetPoint("TOPLEFT", 4, -4)
	drag:SetPoint("TOPRIGHT", frame.Close, "TOPLEFT", -2, 0)
	drag:SetHeight(22)
	drag:EnableMouse(true)
	drag:RegisterForDrag("LeftButton")
	drag:SetScript("OnDragStart", function()
		frame:StartMoving()
	end)
	drag:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
	end)
	frame.DragHandle = drag

	frame.Title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	frame.Title:SetPoint("TOPLEFT", 10, -10)
	frame.Title:SetPoint("RIGHT", frame.Close, "LEFT", -2, 0)
	frame.Title:SetJustifyH("LEFT")
	frame.Title:SetWordWrap(false)
	frame.Title:SetMaxLines(1)

	local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
	-- Starts below the close button so the scroll bar's up arrow doesn't cover it.
	scroll:SetPoint("TOPLEFT", 10, -34)
	scroll:SetPoint("BOTTOMRIGHT", -30, 36)

	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetFontObject(GameFontHighlight)
	edit:SetWidth(260)
	edit:SetAutoFocus(false)
	edit:SetScript("OnEscapePressed", edit.ClearFocus)
	scroll:SetScrollChild(edit)
	frame.EditBox = edit
	frame.Scroll = scroll

	frame.Save = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.Save:SetSize(70, 22)
	frame.Save:SetPoint("BOTTOMRIGHT", -10, 8)
	frame.Save:SetText("Save")
	frame.Save:SetScript("OnClick", function()
		local text = frame.EditBox:GetText() or ""
		if frame.mode == "team" then
			local team = frame.teamTable
			if not team and frame.teamID then
				team = ns.savedTeams[frame.teamID]
			end
			if team then
				if text == "" then
					team.notes = nil
				else
					team.notes = text
				end
				-- Keep saved team in sync when editing via sideline with a source id.
				if frame.teamID and ns.savedTeams[frame.teamID] and ns.savedTeams[frame.teamID] ~= team then
					ns.savedTeams[frame.teamID].notes = team.notes
				end
				ns.events:Fire("FIGHTCLUB_TEAM_NOTES_CHANGED", frame.teamID or team.teamID)
			end
		else
			ns.notes:SaveScope(text)
		end
		frame:Hide()
	end)

	-- Species / This Pet switch, shown when the notes belong to an owned pet.
	local function scopeTab(label, scope)
		local tab = CreateFrame("Button", nil, frame)
		tab:SetSize(64, 18)
		tab.Text = tab:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		tab.Text:SetPoint("CENTER")
		tab.Text:SetText(label)
		tab.Line = tab:CreateTexture(nil, "ARTWORK")
		tab.Line:SetColorTexture(1, 0.82, 0, 0.9)
		tab.Line:SetPoint("BOTTOMLEFT", 4, 0)
		tab.Line:SetPoint("BOTTOMRIGHT", -4, 0)
		tab.Line:SetHeight(1)
		tab:SetScript("OnClick", function()
			ns.notes:SwitchScope(scope)
		end)
		tab:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			if scope == "pet" then
				GameTooltip:SetText("Notes for this pet only", 1, 1, 1)
			else
				GameTooltip:SetText("Notes for every pet of this species", 1, 1, 1)
			end
			GameTooltip:Show()
		end)
		tab:SetScript("OnLeave", GameTooltip_Hide)
		tab:Hide()
		return tab
	end
	frame.PetTab = scopeTab("This Pet", "pet")
	frame.PetTab:SetPoint("BOTTOMLEFT", 8, 10)
	frame.SpeciesTab = scopeTab("Species", "species")
	frame.SpeciesTab:SetPoint("LEFT", frame.PetTab, "RIGHT", 2, 0)

	self.frame = frame
	return frame
end

-- Save the editor text to whichever note (species or pet) it is showing.
function ns.notes:SaveScope(text)
	local frame = self.frame
	if not frame then
		return
	end
	if frame.scope == "pet" and frame.petID then
		if text ~= self:GetPet(frame.petID) then
			self:SetPet(frame.petID, text)
		end
	elseif frame.speciesID then
		if text ~= self:Get(frame.speciesID) then
			self:Set(frame.speciesID, text)
		end
	end
end

function ns.notes:UpdateScopeTabs()
	local frame = self.frame
	local showTabs = frame.mode == "species" and frame.petID ~= nil
	for _, tab in ipairs({ frame.PetTab, frame.SpeciesTab }) do
		tab:SetShown(showTabs)
	end
	if not showTabs then
		return
	end
	local function paint(tab, active, hasNote)
		tab.Line:SetShown(active)
		if active then
			tab.Text:SetTextColor(1, 0.82, 0)
		elseif hasNote then
			tab.Text:SetTextColor(0.9, 0.9, 0.9)
		else
			tab.Text:SetTextColor(0.5, 0.5, 0.5)
		end
	end
	paint(frame.PetTab, frame.scope == "pet", self:GetPet(frame.petID) ~= "")
	paint(frame.SpeciesTab, frame.scope ~= "pet", self:Get(frame.speciesID) ~= "")
	local name = frame.scope == "pet" and (frame.petName or "Pet") or (frame.speciesName or "Pet")
	self:SetTitleText((frame.scope == "pet" and "Pet notes: " or "Species notes: ") .. name)
end

-- Keep what was typed, then show the other note.
function ns.notes:SwitchScope(scope)
	local frame = self.frame
	if not frame or frame.scope == scope then
		return
	end
	self:SaveScope(frame.EditBox:GetText() or "")
	frame.scope = scope
	if scope == "pet" then
		frame.EditBox:SetText(self:GetPet(frame.petID))
	else
		frame.EditBox:SetText(self:Get(frame.speciesID))
	end
	self:UpdateScopeTabs()
end

local function positionNotesFrame(frame, anchor)
	frame:ClearAllPoints()
	if anchor then
		frame:SetParent(UIParent)
		frame:SetSize(320, NOTES_HEIGHT)
		frame:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 8)
	else
		frame:SetParent(UIParent)
		frame:SetSize(320, NOTES_HEIGHT)
		frame:SetPoint("CENTER")
	end
	frame.Scroll:GetScrollChild():SetWidth(math.max(100, frame:GetWidth() - 40))
	frame.EditBox:SetWidth(math.max(100, frame:GetWidth() - 40))
end

-- petID is optional: with an owned pet the editor also offers notes for that one pet.
-- speciesName names the species tab when the pet has a custom name.
function ns.notes:ShowEditor(speciesID, petName, anchor, petID, speciesName)
	if not speciesID then
		return
	end

	local frame = self:Create(anchor)
	if self:IsShown() and frame.mode == "species" and frame.speciesID == speciesID and frame.petID == petID then
		frame:Hide()
		return
	end

	if anchor and anchor ~= UIParent then
		-- Pet card embeds notes under the card.
		frame:SetParent(anchor)
		frame:SetMovable(false)
		if frame.DragHandle then
			frame.DragHandle:EnableMouse(false)
		end
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
		frame:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
		frame.Scroll:GetScrollChild():SetWidth(math.max(100, (anchor:GetWidth() or 320) - 40))
		frame.EditBox:SetWidth(math.max(100, (anchor:GetWidth() or 320) - 40))
	else
		frame:SetMovable(true)
		if frame.DragHandle then
			frame.DragHandle:EnableMouse(true)
		end
		positionNotesFrame(frame, nil)
	end

	frame.mode = "species"
	frame.teamID = nil
	frame.speciesID = speciesID
	frame.petID = type(petID) == "string" and petID or nil
	frame.petName = petName
	frame.speciesName = speciesName or petName
	-- Open on the pet's own note when it has one.
	frame.scope = (frame.petID and self:GetPet(frame.petID) ~= "") and "pet" or "species"
	if frame.scope == "pet" then
		frame.EditBox:SetText(self:GetPet(frame.petID))
	else
		frame.EditBox:SetText(self:Get(speciesID))
	end
	self:SetTitleText("Notes: " .. (petName or "Pet"))
	self:UpdateScopeTabs()
	frame:Show()
	frame:Raise()
	self:RaiseClose()
end

-- Reparenting resets frame levels; keep the close button above the scroll bar.
function ns.notes:RaiseClose()
	local frame = self.frame
	if frame and frame.Close then
		frame.Close:SetFrameLevel(frame:GetFrameLevel() + 10)
	end
end

function ns.notes:SetTitleText(text)
	local frame = self.frame
	if not frame or not frame.Title then
		return
	end
	frame.Title:SetText(text or "")
	-- Force layout so the RIGHT anchor clips long team names inside the frame.
	frame.Title:SetWidth(math.max(40, (frame:GetWidth() or 320) - 44))
end

-- teamTable is optional (e.g. Teams sideline). If omitted, uses savedTeams[teamID].
function ns.notes:ShowTeamEditor(teamID, teamName, anchor, teamTable)
	local team = teamTable
	if not team and teamID then
		team = ns.savedTeams[teamID]
	end
	if not team then
		return
	end

	local key = teamID or team.teamID or team.name or "sideline"
	local frame = self:Create(UIParent)
	if self:IsShown() and frame.mode == "team" and frame.teamKey == key then
		frame:Hide()
		return
	end

	frame:SetMovable(true)
	if frame.DragHandle then
		frame.DragHandle:EnableMouse(true)
	end
	-- From the battle micro button (or mid-battle), open at screen center like
	-- Battle Data so the popup does not cover the pet-battle action bar.
	local fromBattleMicro = anchor and anchor.GetName and anchor:GetName() == "FightClubNotesMicroButton"
	local inBattle = C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle()
	if fromBattleMicro or inBattle then
		positionNotesFrame(frame, nil)
		frame:SetFrameStrata("DIALOG")
	else
		positionNotesFrame(frame, anchor)
		frame:SetFrameStrata("FULLSCREEN_DIALOG")
	end

	frame.mode = "team"
	frame.teamKey = key
	frame.teamID = teamID
	frame.teamTable = team
	frame.speciesID = nil
	frame.petID = nil
	self:UpdateScopeTabs()
	self:SetTitleText("Team notes: " .. (teamName or team.name or "Team"))
	frame.EditBox:SetText(team.notes or "")
	frame:Show()
	frame:Raise()
	self:RaiseClose()
end
