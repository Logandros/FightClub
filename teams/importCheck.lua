local _, ns = ...

-- Import check: before or after importing, lists what each team's pets need.
-- For every slot it reports a missing pet, a different breed, abilities the
-- pet hasn't unlocked yet, injuries and pets still leveling.
ns.importCheck = {}
local module = ns.importCheck

local GREEN = "|cff66dd66"
local YELLOW = "|cffffd100"
local ORANGE = "|cffff9933"
local RED = "|cffff5555"
local GREY = "|cff999999"

local abilityIDs, abilityLevels = {}, {}

-- Level each ability unlocks at for a species, by ability ID.
local function unlockLevels(speciesID)
	wipe(abilityIDs)
	wipe(abilityLevels)
	local levels = {}
	if speciesID and pcall(C_PetJournal.GetPetAbilityList, speciesID, abilityIDs, abilityLevels) then
		for i = 1, #abilityIDs do
			levels[abilityIDs[i]] = abilityLevels[i] or 1
		end
	end
	return levels
end

local function abilityName(abilityID)
	local ok, _, name = pcall(C_PetBattles.GetAbilityInfoByID, abilityID)
	return ok and type(name) == "string" and name or ("ability " .. abilityID)
end

local function speciesName(speciesID)
	local ok, name = pcall(C_PetJournal.GetPetInfoBySpeciesID, speciesID)
	return ok and type(name) == "string" and name or ("species " .. tostring(speciesID))
end

local function breedName(breedID)
	return ns.breed:GetName(breedID) or "?"
end

-- Owned copy of the species with the wanted breed, highest level first.
local function bestCopyWithBreed(speciesID, breedID)
	local best
	for _, petID in ipairs(ns.roster:GetSpeciesPetIDs(speciesID) or {}) do
		local info = ns.petInfo:Get(petID)
		if info and info.valid and info.breedID == breedID and (not best or (info.level or 0) > (best.level or 0)) then
			best = info
		end
	end
	return best
end

-- Checks one slot. slot = { speciesID, breedID, abilities = {a1, a2, a3}, petID }
-- where petID is the owned pet that would load (nil when none is owned).
-- Returns the pet's label and a list of problems and notes.
local function checkSlot(slot)
	local problems, notes = {}, {}
	local speciesID = slot.speciesID
	local info = slot.petID and ns.petInfo:Get(slot.petID)
	if not info or not info.valid or not info.isOwned then
		problems[#problems + 1] = RED .. "not in your collection|r"
		-- Closest pets you own, which a team load uses in its place.
		local subs = ns.substitutes:Find(speciesID, slot.abilities, { limit = 2, exclude = slot.exclude, breedID = slot.breedID })
		if #subs > 0 then
			local names = {}
			for _, sub in ipairs(subs) do
				local why = sub.reasons[1] and (" - " .. table.concat(sub.reasons, ", ", 1, math.min(2, #sub.reasons))) or ""
				names[#names + 1] = ns.substitutes:Describe(sub) .. why
			end
			notes[#notes + 1] = format("%sclosest you own: %s|r", YELLOW, table.concat(names, "; "))
		end
		return speciesName(speciesID), problems, notes
	end

	local label = format("%s %s(%d%s)|r", info.name or speciesName(speciesID), GREY, info.level or 0,
		info.breedName and (" " .. info.breedName) or "")

	local wantBreed = tonumber(slot.breedID) or 0
	if wantBreed > 2 and info.breedID and info.breedID ~= wantBreed then
		local copy = bestCopyWithBreed(speciesID, wantBreed)
		if copy then
			notes[#notes + 1] = format("%steam uses %s; your %s copy is level %d|r", YELLOW, breedName(wantBreed),
				breedName(wantBreed), copy.level or 0)
		else
			problems[#problems + 1] = format("%sbreed %s, team uses %s|r", ORANGE, info.breedName or "?", breedName(wantBreed))
		end
	end

	local levels = unlockLevels(speciesID)
	for i = 1, 3 do
		local abilityID = slot.abilities and tonumber(slot.abilities[i]) or 0
		if abilityID > 0 then
			local needed = levels[abilityID]
			if needed and (info.level or 0) < needed then
				problems[#problems + 1] = format("%s%s unlocks at level %d|r", ORANGE, abilityName(abilityID), needed)
			end
		end
	end

	if (info.maxHealth or 0) > 0 then
		if (info.health or 0) <= 0 then
			problems[#problems + 1] = RED .. "dead, needs a revive|r"
		elseif info.health < info.maxHealth then
			notes[#notes + 1] = format("%sinjured (%d%%)|r", YELLOW, math.floor(info.health / info.maxHealth * 100))
		end
	end
	if (info.level or 0) < 25 then
		notes[#notes + 1] = format("%sstill leveling|r", GREY)
	end
	return label, problems, notes
end

-- Lines for one team. slots is a list of slot tables or { special = "..." }.
local function reportTeam(name, slots, out)
	local teamProblems = 0
	local body = {}
	for index = 1, 3 do
		local slot = slots[index]
		if not slot then
			body[#body + 1] = format("   %d. %sempty|r", index, GREY)
		elseif slot.special then
			body[#body + 1] = format("   %d. %s%s slot|r", index, GREY, slot.special)
		else
			local label, problems, notes = checkSlot(slot)
			teamProblems = teamProblems + #problems
			local details = {}
			for _, text in ipairs(problems) do
				details[#details + 1] = text
			end
			for _, text in ipairs(notes) do
				details[#details + 1] = text
			end
			local status = #details > 0 and table.concat(details, ", ") or (GREEN .. "ready|r")
			body[#body + 1] = format("   %d. %s: %s", index, label, status)
		end
	end
	local header
	if teamProblems == 0 then
		header = format("%s%s|r  %sready|r", YELLOW, name, GREEN)
	else
		header = format("%s%s|r  %s%d problem%s|r", YELLOW, name, ORANGE, teamProblems, teamProblems == 1 and "" or "s")
	end
	out[#out + 1] = header
	for _, line in ipairs(body) do
		out[#out + 1] = line
	end
	out[#out + 1] = " "
	return teamProblems
end

local SPECIAL_LABELS = { leveling = "Leveling", ignored = "Ignored", random = "Random" }

-- Slot from a Rematch-style pet tag in an import string.
local function slotFromRematchTag(tag, exclude)
	if tag == "" or tag == "ZU" then
		return nil
	end
	local petID, fcTag, a1, a2, a3 = ns.rematchTags:Decode(tag, exclude)
	local parsed = ns.tags:Parse(fcTag)
	if parsed and parsed.special then
		return { special = SPECIAL_LABELS[parsed.special] or parsed.special }
	end
	if petID == "ignored" then
		return { special = "Ignored" }
	end
	-- Rematch tags put the breed in the 4th character, species after it.
	local speciesID = ns.rematchTags.FromBase32(tag:sub(5))
	local breedID = ns.rematchTags.FromBase32(tag:sub(4, 4)) or 0
	if not speciesID then
		return nil
	end
	local owned = type(petID) == "string" and petID:find("^BattlePet%-") and petID or nil
	return { speciesID = speciesID, breedID = breedID, abilities = { a1, a2, a3 }, petID = owned }
end

-- Returns report lines for an import string, plus team and problem counts.
function module:CheckText(text)
	local out, teams, problems = {}, 0, 0
	if type(text) ~= "string" then
		return out, 0, 0
	end
	for line in (text .. "\n"):gmatch("(.-)\n") do
		local name, _, t1, t2, t3 = line:match("^%s*([^\n]-):([%w,]*):(%w*):(%w*):(%w*):")
		if name and not line:match("^%s*__ ") then
			local exclude = {}
			local slots = {
				slotFromRematchTag(t1, exclude),
				slotFromRematchTag(t2, exclude),
				slotFromRematchTag(t3, exclude),
			}
			teams = teams + 1
			problems = problems + reportTeam(name, slots, out)
		end
	end
	return out, teams, problems
end

-- Returns report lines for a saved team, plus its problem count.
function module:CheckTeam(teamID)
	local team = teamID and ns.savedTeams[teamID]
	local out = {}
	if not team then
		return out, 0
	end
	local slots = {}
	local exclude = {}
	for index = 1, 3 do
		local petID = team.pets[index]
		local tag = team.tags and team.tags[index]
		local special = ns.tags:IsSpecial(petID)
		if special then
			slots[index] = { special = SPECIAL_LABELS[special] or special }
		elseif petID ~= nil then
			local parsed = ns.tags:Parse(tag)
			local owned = type(petID) == "string" and petID:find("^BattlePet%-") and ns.petInfo:Get(petID)
			if not (owned and owned.valid) then
				-- The saved pet is gone; find the copy a load would use.
				owned = nil
				local resolved = tag and ns.tags:FindPetID(tag, exclude)
				if type(resolved) == "string" and resolved:find("^BattlePet%-") then
					owned = ns.petInfo:Get(resolved)
				end
			end
			local speciesID = (owned and owned.speciesID) or (parsed and parsed.speciesID)
				or (type(petID) == "number" and petID) or nil
			if owned and owned.petID then
				exclude[owned.petID] = true
			end
			slots[index] = {
				speciesID = speciesID,
				breedID = parsed and parsed.breedID or 0,
				abilities = team.abilities and team.abilities[index] or (parsed and parsed.abilities) or {},
				petID = owned and owned.petID or nil,
			}
		end
	end
	local problems = reportTeam(team.name or "Team", slots, out)
	return out, problems
end

-- Report window ------------------------------------------------------------

local function ensureWindow()
	if module.window then
		return module.window
	end
	local frame = CreateFrame("Frame", "FightClubImportCheck", UIParent, "BackdropTemplate")
	frame:SetSize(520, 380)
	frame:SetPoint("CENTER", 0, 40)
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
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
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	tinsert(UISpecialFrames, "FightClubImportCheck")

	frame.Title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	frame.Title:SetPoint("TOP", 0, -14)

	frame.Summary = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.Summary:SetPoint("TOPLEFT", 18, -38)
	frame.Summary:SetPoint("TOPRIGHT", -18, -38)
	frame.Summary:SetJustifyH("LEFT")

	frame.Close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.Close:SetPoint("TOPRIGHT", 0, 0)

	local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 16, -58)
	scroll:SetPoint("BOTTOMRIGHT", -32, 16)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(460, 10)
	scroll:SetScrollChild(child)
	frame.Text = child:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	frame.Text:SetPoint("TOPLEFT")
	frame.Text:SetWidth(460)
	frame.Text:SetJustifyH("LEFT")
	frame.Text:SetJustifyV("TOP")
	frame.Text:SetSpacing(2)
	frame.Child = child
	frame.Scroll = scroll

	frame:Hide()
	module.window = frame
	return frame
end

function module:ShowReport(title, summary, lines)
	local frame = ensureWindow()
	frame.Title:SetText(title)
	frame.Summary:SetText(summary or "")
	frame.Text:SetText(table.concat(lines, "\n"))
	frame.Child:SetHeight(math.max(10, frame.Text:GetStringHeight() + 8))
	frame.Scroll:SetVerticalScroll(0)
	frame:Show()
	frame:Raise()
end

-- Checks an import string and shows the report. Returns false when it held no teams.
function module:ShowForText(text)
	local lines, teams, problems = self:CheckText(text)
	if teams == 0 then
		return false
	end
	local summary
	if problems == 0 then
		summary = format("%d team%s checked. Everything is ready to battle.", teams, teams == 1 and "" or "s")
	else
		summary = format("%d team%s checked, %d problem%s. Yellow lines are only notes.", teams,
			teams == 1 and "" or "s", problems, problems == 1 and "" or "s")
	end
	self:ShowReport("Import Check", summary, lines)
	return true
end

function module:ShowForTeam(teamID)
	local lines, problems = self:CheckTeam(teamID)
	if #lines == 0 then
		return
	end
	local summary = problems == 0 and "Everything is ready to battle."
		or format("%d problem%s. Yellow lines are only notes.", problems, problems == 1 and "" or "s")
	self:ShowReport("Team Check", summary, lines)
end
