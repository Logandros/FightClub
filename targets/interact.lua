local _, ns = ...

ns.interact = {}

local lastInteract
local lastInjuredWarn
local lastMouseoverInteract
local mouseoverToken = 0
local mouseoverPending
local MOUSEOVER_DEBOUNCE = 0.2

local MODES = {
	none = true,
	prompt = true,
	window = true,
	autoload = true,
}

local function mode()
	local value = ns.settings.interactMode or "none"
	if not MODES[value] then
		return "none"
	end
	return value
end

local function mouseoverMode()
	local value = ns.settings.mouseoverInteractMode or "none"
	if not MODES[value] then
		return "none"
	end
	return value
end

local function autoloadSoundFile(key)
	local list = ns.constants.AUTOLOAD_SOUNDS
	if not list then
		return nil
	end
	key = key or "none"
	for i = 1, #list do
		local opt = list[i]
		if opt.key == key then
			return opt.file
		end
	end
	return nil
end

function ns.interact:PlayAutoloadSound(previewKey)
	local file = autoloadSoundFile(previewKey or ns.settings.autoloadSound or "none")
	if not file or file == "" then
		return
	end
	PlaySoundFile(file, "Master")
end

function ns.interact:IsTeamLoadedForTarget(npcID)
	if not npcID or not ns.settings.currentTeamID then
		return false
	end
	-- Only the preferred team counts as "already loaded" for this target.
	local preferred = ns.savedTargets:GetPreferredTeamID(npcID)
	return preferred and ns.settings.currentTeamID == preferred
end

function ns.interact:ShouldInteract(npcID)
	if not npcID then
		return false
	end
	if mode() == "none" then
		return false
	end
	if npcID == lastInteract then
		return false
	end
	if not ns.savedTargets:HasTeams(npcID) then
		return false
	end
	if InCombatLockdown() then
		return false
	end
	local preferred = ns.savedTargets:GetPreferredTeamID(npcID)
	if not preferred then
		return false
	end
	if self:IsTeamLoadedForTarget(npcID) then
		return false
	end
	return true
end

function ns.interact:ShouldWarnInjured(npcID)
	if not npcID then
		return false
	end
	if ns.settings.warnInjuredOnTarget == false then
		return false
	end
	if npcID == lastInjuredWarn then
		return false
	end
	if not ns.savedTargets:HasTeams(npcID) then
		return false
	end
	if not self:IsTeamLoadedForTarget(npcID) then
		return false
	end
	if InCombatLockdown() then
		return false
	end
	local teamID = ns.savedTargets:GetPreferredTeamID(npcID)
	if not teamID or not ns.chrome or not ns.chrome.TeamHasInjuredPets then
		return false
	end
	-- Only pets on this preferred team (not the whole journal).
	if not ns.chrome:TeamHasInjuredPets(teamID) then
		return false
	end
	-- Instance runs / post-revive CD: don't nag when neither Revive nor a bandage can help.
	if ns.chrome.CanOfferHeal and not ns.chrome:CanOfferHeal() then
		return false
	end
	return true
end

local pendingInjuredOpen = false

local function loadedPetsInjured(teamID)
	if not teamID or not ns.chrome then
		return false
	end
	-- Cached health can lag the loadout change; read current stats.
	if ns.petInfo and ns.petInfo.Invalidate and ns.loadouts then
		for slot = 1, 3 do
			local ok, petID = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
			if ok and type(petID) == "string" then
				ns.petInfo:Invalidate(petID)
			end
		end
	end
	if ns.chrome.TeamHasInjuredPets then
		return ns.chrome:TeamHasInjuredPets(teamID)
	end
	return false
end

local function openJournalForInjuredLoad(teamID)
	if not pendingInjuredOpen then
		return
	end
	pendingInjuredOpen = false
	if not loadedPetsInjured(teamID) then
		return
	end
	if not ns.ui or not ns.ui.frame or ns.ui.frame:IsShown() then
		return
	end
	ns.ui:Show()
	if InCombatLockdown and InCombatLockdown() then
		return
	end
	if ns.settings.minimized and ns.ui.SetMinimized then
		ns.ui:SetMinimized(false)
	end
	if ns.ui.SetPanel and ns.constants then
		ns.ui:SetPanel(ns.constants.PANEL_PETS)
	end
	if ns.chrome and ns.chrome.ShowPetsOpenNotice then
		if ns.chrome.RefreshSafariShine then
			ns.chrome:RefreshSafariShine(teamID)
		end
		local hatMissing = ns.chrome.safariShine and ns.chrome.PlayerOwnsSafariHat and ns.chrome:PlayerOwnsSafariHat()
		ns.chrome:ShowPetsOpenNotice(hatMissing and true or false, true)
	end
	-- Paint health fills after the Pets pane has a real width.
	if ns.panels and ns.panels.pets and ns.panels.pets.UpdateTeamPane then
		ns.panels.pets:UpdateTeamPane()
		C_Timer.After(0.05, function()
			if ns.panels.pets and ns.panels.pets.UpdateTeamPane then
				ns.panels.pets:UpdateTeamPane()
			end
		end)
	end
end

function ns.interact:LoadPreferred(npcID)
	local teamID = ns.savedTargets:GetPreferredTeamID(npcID)
	if teamID then
		if ns.chrome then
			ns.chrome.loadedFromTarget = true
		end
		-- Loading for this target shouldn't immediately cascade into the injured warn.
		if npcID then
			lastInjuredWarn = npcID
		end
		ns.loadTeam:LoadTeamID(teamID)
	end
	return teamID
end

function ns.interact:OpenTargetsForNpc(npcID)
	if ns.ui then
		ns.ui:Show()
		if ns.settings.minimized then
			ns.ui:SetMinimized(false)
		end
		ns.ui:SetPanel(ns.constants.PANEL_TARGETS)
	end
	if npcID and ns.panels.targets and ns.panels.targets.SelectNpc then
		ns.panels.targets:SelectNpc(npcID)
	end
	if ns.chrome and ns.chrome.Update then
		ns.chrome:Update()
	end
end

function ns.interact:ShowPrompt(npcID)
	local dialog = self.prompt
	if not dialog then
		return
	end
	local name = ns.targetInfo:GetNpcName(npcID)
	local teams = ns.savedTargets[npcID]
	local teamCount = teams and #teams or 0
	local teamID = ns.savedTargets:GetPreferredTeamID(npcID)
	local team = teamID and ns.savedTeams[teamID]
	dialog.npcID = npcID
	dialog.teamID = teamID
	dialog.Title:SetText("Load Team?")
	if teamCount > 1 then
		dialog.Text:SetText(format(
			"%s has %d saved teams.\n\nLoad preferred: %s?\n(Use Show Target to pick another.)",
			name,
			teamCount,
			team and team.name or "preferred team"
		))
	else
		dialog.Text:SetText(format("%s has a saved team.\n\nLoad %s?", name, team and team.name or "preferred team"))
	end

	-- Safari Hat cue: clickable equip + pulsing glow when the team can level.
	local showSafari = false
	local itemID = ns.constants.SAFARI_HAT_ITEM_ID
	if dialog.Safari and ns.settings.safariHatReminder ~= false and teamID and ns.chrome then
		local hasHat = ns.chrome.PlayerOwnsSafariHat and ns.chrome:PlayerOwnsSafariHat()
		local wearing = hasHat and ns.chrome.GetSafariBuffName and ns.chrome:GetSafariBuffName()
		if hasHat and not wearing and ns.chrome:TeamCanLevel(teamID) then
			showSafari = true
			local icon = ns.chrome.GetSafariHatIcon and ns.chrome:GetSafariHatIcon()
				or "Interface\\Icons\\INV_Helm_Cloth_PetSafari_A_01"
			dialog.Safari.Icon:SetTexture(icon)
			if not InCombatLockdown() then
				dialog.Safari:SetAttribute("type", "item")
				dialog.Safari:SetAttribute("item", "item:" .. itemID)
			end
		end
	end
	if dialog.Safari then
		dialog.Safari:SetShown(showSafari)
		if dialog.Safari.Glow then
			dialog.Safari.Glow:SetShown(showSafari)
		end
		dialog.Text:ClearAllPoints()
		if showSafari then
			dialog.Text:SetPoint("TOPLEFT", 72, -48)
			dialog.Text:SetPoint("TOPRIGHT", -20, -48)
			dialog.Text:SetJustifyH("LEFT")
		else
			dialog.Text:SetPoint("TOPLEFT", 20, -40)
			dialog.Text:SetPoint("TOPRIGHT", -20, -40)
			dialog.Text:SetJustifyH("CENTER")
		end
	end

	self:LayoutPromptButtons(teamCount > 1)
	dialog:Show()
	dialog:Raise()
end

-- Keep Load / Show Target / Cancel in one non-overlapping row.
function ns.interact:LayoutPromptButtons(showBrowse)
	local dialog = self.prompt
	if not dialog or not dialog.Load or not dialog.Cancel then
		return
	end
	local gap = 8
	local loadW, cancelW, browseW = 80, 80, 110
	showBrowse = showBrowse and dialog.ShowTarget
	if dialog.ShowTarget then
		dialog.ShowTarget:SetShown(showBrowse and true or false)
	end

	dialog.Cancel:ClearAllPoints()
	dialog.Load:ClearAllPoints()
	if showBrowse then
		local total = cancelW + browseW + loadW + gap * 2
		dialog.Cancel:SetSize(cancelW, 22)
		dialog.ShowTarget:SetSize(browseW, 22)
		dialog.Load:SetSize(loadW, 22)
		dialog.Cancel:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", -total / 2, 16)
		dialog.ShowTarget:ClearAllPoints()
		dialog.ShowTarget:SetPoint("LEFT", dialog.Cancel, "RIGHT", gap, 0)
		dialog.Load:SetPoint("LEFT", dialog.ShowTarget, "RIGHT", gap, 0)
	else
		dialog.Cancel:SetSize(cancelW, 22)
		dialog.Load:SetSize(loadW, 22)
		dialog.Cancel:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", -(cancelW + gap / 2), 16)
		dialog.Load:SetPoint("LEFT", dialog.Cancel, "RIGHT", gap, 0)
	end
end

function ns.interact:ShowInjuredPrompt(npcID)
	self:EnsureInjuredPrompt()
	local dialog = self.injuredPrompt
	if not dialog then
		return
	end
	local name = ns.targetInfo:GetNpcName(npcID)
	dialog.npcID = npcID
	local teamID = ns.savedTargets:GetPreferredTeamID(npcID)
	dialog.teamID = teamID
	dialog.Title:SetText("Pets Injured")
	dialog.Text:SetText(format(
		"Your team for %s is loaded, but pets on that team are hurt or dead.",
		name
	))
	self:UpdateInjuredActions()
	dialog:Show()
	dialog:Raise()
end

function ns.interact:ShowWindow(npcID)
	self:OpenTargetsForNpc(npcID)
end

function ns.interact:OnTargetChanged(npcID)
	-- Leaving a target clears one-shot guards so re-targeting can prompt again.
	if not npcID then
		lastInteract = nil
		lastInjuredWarn = nil
		return
	end
	if lastInteract and lastInteract ~= npcID then
		lastInteract = nil
		lastInjuredWarn = nil
	end
	-- Drop a stale [L] before deciding to prompt (e.g. random Magic slot with a non-Magic pet).
	if ns.loadTeam and ns.loadTeam.ValidateLoadedTeam then
		ns.loadTeam:ValidateLoadedTeam()
	end
	if self:ShouldInteract(npcID) then
		lastInteract = npcID
		lastMouseoverInteract = npcID
		local m = mode()
		if m == "prompt" then
			self:ShowPrompt(npcID)
		elseif m == "window" then
			self:ShowWindow(npcID)
		elseif m == "autoload" then
			if not InCombatLockdown() then
				pendingInjuredOpen = true
				local teamID = self:LoadPreferred(npcID)
				if teamID then
					self:PlayAutoloadSound()
					if not (ns.loadTeam and ns.loadTeam.IsLoading and ns.loadTeam:IsLoading()) then
						openJournalForInjuredLoad(teamID)
					end
				else
					pendingInjuredOpen = false
				end
			end
		end
		return
	end
	if self:ShouldWarnInjured(npcID) then
		lastInjuredWarn = npcID
		self:ShowInjuredPrompt(npcID)
	end
end

function ns.interact:ShouldMouseoverInteract(npcID)
	if not npcID then
		return false
	end
	if mouseoverMode() == "none" then
		return false
	end
	if npcID == lastMouseoverInteract then
		return false
	end
	if not ns.savedTargets:HasTeams(npcID) then
		return false
	end
	if InCombatLockdown() then
		return false
	end
	local preferred = ns.savedTargets:GetPreferredTeamID(npcID)
	if not preferred then
		return false
	end
	if self:IsTeamLoadedForTarget(npcID) then
		return false
	end
	return true
end

function ns.interact:ApplyMouseoverInteract(npcID)
	if not self:ShouldMouseoverInteract(npcID) then
		return
	end
	if ns.loadTeam and ns.loadTeam.ValidateLoadedTeam then
		ns.loadTeam:ValidateLoadedTeam()
	end
	-- Re-check after validate (loadout may now match preferred).
	if self:IsTeamLoadedForTarget(npcID) then
		lastMouseoverInteract = npcID
		return
	end
	-- Mouseover-only guard — do not set lastInteract (that blocked click re-prompts).
	lastMouseoverInteract = npcID
	local m = mouseoverMode()
	if m == "prompt" then
		self:ShowPrompt(npcID)
	elseif m == "window" then
		self:ShowWindow(npcID)
	elseif m == "autoload" then
		if not InCombatLockdown() then
			pendingInjuredOpen = true
			local teamID = self:LoadPreferred(npcID)
			if teamID then
				if ns.targetInfo then
					ns.targetInfo.interactTarget = npcID
					if ns.targetInfo.SetRecentTarget then
						ns.targetInfo:SetRecentTarget(npcID)
					end
				end
				self:PlayAutoloadSound()
				if ns.panels and ns.panels.pets and ns.panels.pets.UpdateTargetPane then
					ns.panels.pets:UpdateTargetPane()
				end
				if not (ns.loadTeam and ns.loadTeam.IsLoading and ns.loadTeam:IsLoading()) then
					openJournalForInjuredLoad(teamID)
				end
			else
				pendingInjuredOpen = false
			end
		end
	end
end

-- Debounced mouseover: wait until hover settles on the same npcID.
-- UPDATE_MOUSEOVER_UNIT often jumps A→B without a nil gap, so clear the
-- one-shot guard whenever the hovered npcID changes or cannot be resolved.
function ns.interact:OnMouseoverUnit()
	if mouseoverMode() == "none" then
		return
	end
	if not UnitExists("mouseover") then
		mouseoverToken = mouseoverToken + 1
		mouseoverPending = nil
		lastMouseoverInteract = nil
		return
	end
	if not ns.targetInfo or not ns.targetInfo.GetUnitNpcID then
		return
	end
	local npcID = ns.targetInfo:GetUnitNpcID("mouseover")
	if not npcID then
		-- Battle pets / unresolved units: treat as left the previous trainer.
		mouseoverToken = mouseoverToken + 1
		mouseoverPending = nil
		lastMouseoverInteract = nil
		return
	end
	-- Hovered a different NPC than the last prompt — allow returning to the old one.
	if lastMouseoverInteract and lastMouseoverInteract ~= npcID then
		lastMouseoverInteract = nil
	end
	mouseoverToken = mouseoverToken + 1
	local token = mouseoverToken
	mouseoverPending = npcID
	C_Timer.After(MOUSEOVER_DEBOUNCE, function()
		if token ~= mouseoverToken or mouseoverPending ~= npcID then
			return
		end
		if not UnitExists("mouseover") then
			return
		end
		local still = ns.targetInfo:GetUnitNpcID("mouseover")
		if still ~= npcID then
			return
		end
		ns.interact:ApplyMouseoverInteract(npcID)
	end)
end

function ns.interact:EnsurePrompt()
	if self.prompt then
		return
	end

	local dialog = CreateFrame("Frame", "FightClubInteractPrompt", UIParent, "BackdropTemplate")
	dialog:SetSize(380, 170)
	dialog:SetPoint("CENTER")
	dialog:SetFrameStrata("DIALOG")
	dialog:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true,
		tileSize = 32,
		edgeSize = 32,
		insets = { left = 8, right = 8, top = 8, bottom = 8 },
	})
	dialog:Hide()
	dialog:EnableMouse(true)
	dialog:SetMovable(true)
	dialog:RegisterForDrag("LeftButton")
	dialog:SetScript("OnDragStart", dialog.StartMoving)
	dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)

	dialog.Title = dialog:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	dialog.Title:SetPoint("TOP", 0, -16)

	-- Clickable Safari Hat (equip) when the preferred team can still level.
	-- Named secure button so SetAttribute("item") works; no Quickslot2 border
	-- (that art painted the hollow yellow square over the hat).
	local safari = CreateFrame("Button", "FightClubPromptSafari", dialog, "SecureActionButtonTemplate")
	safari:SetSize(40, 40)
	safari:SetPoint("TOPLEFT", 22, -48)
	safari:RegisterForClicks("AnyUp", "AnyDown")
	safari:EnableMouse(true)

	safari.Icon = safari:CreateTexture(nil, "ARTWORK")
	safari.Icon:SetPoint("TOPLEFT", 1, -1)
	safari.Icon:SetPoint("BOTTOMRIGHT", -1, 1)
	safari.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	-- Soft gold pulse around the icon (not UI-ActionButton-Border — that reads as a box).
	safari.Glow = safari:CreateTexture(nil, "BACKGROUND")
	safari.Glow:SetPoint("TOPLEFT", -3, 3)
	safari.Glow:SetPoint("BOTTOMRIGHT", 3, -3)
	safari.Glow:SetColorTexture(1, 0.82, 0.15, 0.55)

	safari:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(ns.constants.SAFARI_HAT_ITEM_ID)
		GameTooltip:AddLine("Click to equip the Safari Hat for leveling XP.", 1, 0.82, 0, true)
		GameTooltip:Show()
	end)
	safari:SetScript("OnLeave", GameTooltip_Hide)
	safari:SetScript("OnUpdate", function(self, elapsed)
		if not self:IsShown() or not self.Glow then
			return
		end
		self._pulse = (self._pulse or 0) + elapsed
		local a = 0.35 + 0.35 * (0.5 + 0.5 * math.cos(self._pulse * 4))
		self.Glow:SetColorTexture(1, 0.82, 0.15, a)
	end)
	safari:SetScript("PostClick", function()
		C_Timer.After(0.4, function()
			if not dialog:IsShown() or not dialog.Safari then
				return
			end
			if ns.chrome and ns.chrome.GetSafariBuffName and ns.chrome:GetSafariBuffName() then
				dialog.Safari:Hide()
				dialog.Text:ClearAllPoints()
				dialog.Text:SetPoint("TOPLEFT", 20, -40)
				dialog.Text:SetPoint("TOPRIGHT", -20, -40)
				dialog.Text:SetJustifyH("CENTER")
			end
			if ns.chrome and ns.chrome.Update then
				ns.chrome:Update()
			end
		end)
	end)
	safari:Hide()
	dialog.Safari = safari

	dialog.Text = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	dialog.Text:SetPoint("TOPLEFT", 20, -40)
	dialog.Text:SetPoint("TOPRIGHT", -20, -40)
	dialog.Text:SetJustifyH("CENTER")
	dialog.Text:SetWordWrap(true)

	dialog.Load = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
	dialog.Load:SetText("Load")
	dialog.Load:SetScript("OnClick", function()
		local teamID = dialog.teamID
		local npcID = dialog.npcID
		dialog:Hide()
		if teamID then
			if ns.chrome then
				ns.chrome.loadedFromTarget = true
			end
			-- Don't immediately pop the injured warn after accepting a load prompt.
			if npcID then
				lastInjuredWarn = npcID
			end
			ns.loadTeam:LoadTeamID(teamID)
		end
	end)

	dialog.Cancel = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
	dialog.Cancel:SetText("Cancel")
	dialog.Cancel:SetScript("OnClick", function()
		dialog:Hide()
	end)

	dialog.ShowTarget = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
	dialog.ShowTarget:SetText("Show Target")
	dialog.ShowTarget:Hide()
	dialog.ShowTarget:SetScript("OnClick", function()
		local npcID = dialog.npcID
		dialog:Hide()
		ns.interact:OpenTargetsForNpc(npcID)
	end)

	self.prompt = dialog
	self:LayoutPromptButtons(false)
end

local function publicNumber(value)
	if issecretvalue and issecretvalue(value) then
		return nil
	end
	if type(value) ~= "number" then
		return nil
	end
	return value
end

local function makeInjuredActionButton(parent, name)
	local btn = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
	btn:SetSize(36, 36)
	btn:RegisterForClicks("AnyUp", "AnyDown")

	btn.Icon = btn:CreateTexture(nil, "ARTWORK")
	btn.Icon:SetAllPoints()
	btn.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	btn.Border = btn:CreateTexture(nil, "OVERLAY")
	btn.Border:SetAllPoints()
	btn.Border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	btn.Border:SetTexCoord(0.2, 0.8, 0.2, 0.8)
	btn.Border:SetVertexColor(0.65, 0.65, 0.65, 0.9)

	btn.Count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	btn.Count:SetPoint("BOTTOMRIGHT", 2, 2)

	btn.Cooldown = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
	btn.Cooldown:SetAllPoints()

	btn:SetScript("OnLeave", GameTooltip_Hide)
	return btn
end

local function applyReviveCooldown(btn, spellID)
	if not btn or not btn.Cooldown then
		return false
	end
	local start, duration, modRate
	if C_Spell and C_Spell.GetSpellCooldown then
		local info = C_Spell.GetSpellCooldown(spellID)
		if type(info) == "table" then
			start = publicNumber(info.startTime)
			duration = publicNumber(info.duration)
			modRate = publicNumber(info.modRate)
		else
			start = publicNumber(info)
		end
	elseif GetSpellCooldown then
		local s, d = GetSpellCooldown(spellID)
		start, duration = publicNumber(s), publicNumber(d)
	end
	if start and duration and duration > 1.5 then
		btn.Cooldown:SetCooldown(start, duration, modRate)
		return true
	end
	btn.Cooldown:Clear()
	return false
end

function ns.interact:UpdateInjuredActions()
	local dialog = self.injuredPrompt
	if not dialog or not dialog.Heal then
		return
	end
	local C = ns.constants
	local injured = false
	if ns.chrome then
		if dialog.teamID and ns.chrome.TeamHasInjuredPets then
			injured = ns.chrome:TeamHasInjuredPets(dialog.teamID)
		elseif ns.chrome.AnyPetInjured then
			injured = ns.chrome:AnyPetInjured()
		end
	end

	local spellID = C.REVIVE_SPELL_ID
	local spellIcon = (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID))
		or (GetSpellTexture and GetSpellTexture(spellID))
		or "Interface\\Icons\\Spell_Holy_DivineSpirit"
	dialog.Heal.Icon:SetTexture(spellIcon)
	local onCooldown = applyReviveCooldown(dialog.Heal, spellID)
	dialog.Heal.onCooldown = onCooldown
	if not InCombatLockdown() then
		-- Keep the click wired so the secure button still fires, but dim when
		-- Revive is on CD so it is obvious heal will not apply yet.
		if injured then
			dialog.Heal:SetAttribute("type", "spell")
			dialog.Heal:SetAttribute("spell", spellID)
		else
			dialog.Heal:SetAttribute("type", nil)
		end
	end
	local healDim = (not injured) or onCooldown
	dialog.Heal.Icon:SetDesaturated(onCooldown)
	dialog.Heal.Icon:SetVertexColor(healDim and 0.5 or 1, healDim and 0.5 or 1, healDim and 0.5 or 1)

	local itemID = C.BANDAGE_ITEM_ID
	local itemIcon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID))
		or (GetItemIcon and GetItemIcon(itemID))
		or "Interface\\Icons\\INV_Misc_Bandage_01"
	local count = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(itemID))
		or (GetItemCount and GetItemCount(itemID))
		or 0
	dialog.Bandage.Icon:SetTexture(itemIcon)
	dialog.Bandage.Count:SetText(count > 0 and count or "")
	if not InCombatLockdown() then
		if injured and count > 0 then
			dialog.Bandage:SetAttribute("type", "item")
			dialog.Bandage:SetAttribute("item", "item:" .. itemID)
		else
			dialog.Bandage:SetAttribute("type", nil)
		end
	end
	local dimBandage = (not injured) or count == 0
	dialog.Bandage.Icon:SetVertexColor(dimBandage and 0.5 or 1, dimBandage and 0.5 or 1, dimBandage and 0.5 or 1)

	-- If pets are healed, auto-close the warning.
	if not injured and dialog:IsShown() then
		dialog:Hide()
	end
end

function ns.interact:EnsureInjuredPrompt()
	if self.injuredPrompt then
		return
	end

	local dialog = CreateFrame("Frame", "FightClubInjuredPrompt", UIParent, "BackdropTemplate")
	dialog:SetSize(340, 170)
	dialog:SetPoint("CENTER")
	dialog:SetFrameStrata("DIALOG")
	dialog:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true,
		tileSize = 32,
		edgeSize = 32,
		insets = { left = 8, right = 8, top = 8, bottom = 8 },
	})
	dialog:Hide()
	dialog:EnableMouse(true)
	dialog:SetMovable(true)
	dialog:RegisterForDrag("LeftButton")
	dialog:SetScript("OnDragStart", dialog.StartMoving)
	dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)

	dialog.Title = dialog:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	dialog.Title:SetPoint("TOP", 0, -16)

	dialog.Text = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	dialog.Text:SetPoint("TOPLEFT", 20, -38)
	dialog.Text:SetPoint("TOPRIGHT", -20, -38)
	dialog.Text:SetJustifyH("CENTER")
	dialog.Text:SetWordWrap(true)

	-- Exact width of three 36px icons + two 10px gaps so the row centers cleanly.
	local actions = CreateFrame("Frame", nil, dialog)
	actions:SetSize(36 * 3 + 10 * 2, 36)
	actions:SetPoint("BOTTOM", 0, 44)

	dialog.Heal = makeInjuredActionButton(actions, "FightClubInjuredHeal")
	dialog.Heal:SetPoint("LEFT", actions, "LEFT", 0, 0)
	dialog.Heal:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetSpellByID(ns.constants.REVIVE_SPELL_ID)
		-- Cooldown:GetCooldown() is not available on retail; use the flag from UpdateInjuredActions.
		if self.onCooldown then
			GameTooltip:AddLine("Revive Battle Pets is on cooldown.", 1, 0.35, 0.35, true)
		end
		GameTooltip:Show()
	end)
	dialog.Heal:SetScript("PostClick", function()
		C_Timer.After(0.35, function()
			ns.interact:UpdateInjuredActions()
			if ns.chrome and ns.chrome.Update then
				ns.chrome:Update()
			end
		end)
	end)

	dialog.Bandage = makeInjuredActionButton(actions, "FightClubInjuredBandage")
	dialog.Bandage:SetPoint("LEFT", dialog.Heal, "RIGHT", 10, 0)
	dialog.Bandage:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetItemByID(ns.constants.BANDAGE_ITEM_ID)
		GameTooltip:Show()
	end)
	dialog.Bandage:SetScript("PostClick", function()
		C_Timer.After(0.35, function()
			ns.interact:UpdateInjuredActions()
			if ns.chrome and ns.chrome.Update then
				ns.chrome:Update()
			end
		end)
	end)

	dialog.Dismiss = CreateFrame("Button", nil, actions)
	dialog.Dismiss:SetSize(36, 36)
	dialog.Dismiss:SetPoint("LEFT", dialog.Bandage, "RIGHT", 10, 0)
	dialog.Dismiss.Icon = dialog.Dismiss:CreateTexture(nil, "ARTWORK")
	dialog.Dismiss.Icon:SetAllPoints()
	dialog.Dismiss.Icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
	dialog.Dismiss:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Dismiss", 1, 1, 1)
		GameTooltip:Show()
	end)
	dialog.Dismiss:SetScript("OnLeave", GameTooltip_Hide)
	dialog.Dismiss:SetScript("OnClick", function()
		dialog:Hide()
	end)

	dialog.Open = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
	dialog.Open:SetSize(120, 22)
	dialog.Open:SetPoint("BOTTOM", 0, 14)
	dialog.Open:SetText("Open Fight Club")
	dialog.Open:SetScript("OnClick", function()
		local npcID = dialog.npcID
		dialog:Hide()
		ns.interact:OpenTargetsForNpc(npcID)
	end)

	dialog:SetScript("OnShow", function(self)
		ns.interact:UpdateInjuredActions()
		self.elapsed = 0
	end)
	dialog:SetScript("OnUpdate", function(self, elapsed)
		self.elapsed = (self.elapsed or 0) + elapsed
		if self.elapsed < 0.25 then
			return
		end
		self.elapsed = 0
		ns.interact:UpdateInjuredActions()
	end)

	self.injuredPrompt = dialog
end

ns.events:Register(ns.interact, "FIGHTCLUB_READY", function(self)
	self:EnsurePrompt()
	self:EnsureInjuredPrompt()
end)

ns.events:Register(ns.interact, "FIGHTCLUB_TARGET_CHANGED", function(self, npcID)
	self:OnTargetChanged(npcID)
end)

ns.events:Register(ns.interact, "FIGHTCLUB_TEAM_LOADED", function(self, teamID)
	openJournalForInjuredLoad(teamID)
	if ns.panels and ns.panels.pets and ns.panels.pets.UpdateTeamPane then
		ns.panels.pets:UpdateTeamPane()
	end
end)

ns.events:Register(ns.interact, "UPDATE_MOUSEOVER_UNIT", function(self)
	self:OnMouseoverUnit()
end)

function ns.interact:SuppressCurrent()
	local npcID = ns.targetInfo and ns.targetInfo.currentTarget
	if npcID then
		lastInteract = npcID
		lastInjuredWarn = npcID
		lastMouseoverInteract = npcID
	end
	if self.prompt and self.prompt:IsShown() then
		self.prompt:Hide()
	end
	if self.injuredPrompt and self.injuredPrompt:IsShown() then
		self.injuredPrompt:Hide()
	end
end

function ns.interact:ResetGuard()
	lastInteract = nil
	lastInjuredWarn = nil
	lastMouseoverInteract = nil
	mouseoverToken = mouseoverToken + 1
	mouseoverPending = nil
end

function ns.interact:RetryCurrent()
	self:ResetGuard()
	local npcID = ns.targetInfo and ns.targetInfo.currentTarget
	if npcID then
		self:OnTargetChanged(npcID)
	end
end

ns.events:Register(ns.interact, "FIGHTCLUB_TEAMS_CHANGED", function(self)
	local npcID = ns.targetInfo and ns.targetInfo.currentTarget
	if not npcID or npcID == lastInteract then
		return
	end
	self:OnTargetChanged(npcID)
end)
