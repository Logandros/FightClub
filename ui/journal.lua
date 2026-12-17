local _, ns = ...
local C = ns.constants

ns.journal = {}

local journal = ns.journal
local enteringCombat = false
local hiddenCollectionsBackdrop
local setupDone = false
-- CollectionsJournal stock size before Fight Club widens/tallens for three panes.
local collectionsOrigWidth
local collectionsOrigHeight
-- SetWidth/SetHeight on CollectionsJournal is protected in combat; defer until regen.
local pendingEnsureSize = false
local pendingRestoreSize = false

function journal:EnsureWideCollections()
	self:EnsureCollectionsSize()
end

-- Widen + tallen CollectionsJournal so Pets|Team|Queue embed matches FRAME_* (± overhang).
function journal:EnsureCollectionsSize()
	if not CollectionsJournal then
		return
	end
	if not collectionsOrigWidth then
		collectionsOrigWidth = CollectionsJournal:GetWidth() or 0
	end
	if not collectionsOrigHeight then
		collectionsOrigHeight = CollectionsJournal:GetHeight() or 0
	end
	if InCombatLockdown() or enteringCombat then
		pendingEnsureSize = true
		pendingRestoreSize = false
		return
	end
	pendingEnsureSize = false
	-- LOCKED with FRAME_WIDTH 864 / panes 280: widen CJ so 3×280 fit (±10 overhang).
	local wantW = (C.FRAME_WIDTH or 864) - 20
	if (CollectionsJournal:GetWidth() or 0) + 0.5 < wantW then
		CollectionsJournal:SetWidth(wantW)
	end
	-- Embed uses TOPLEFT y=+5 / BOTTOMRIGHT y=-5 → FC height = CJ height + 10.
	-- Keep CJ at FRAME_HEIGHT−10 only (no scrap nudge — that gave Pets +2 rows).
	local wantH = (C.FRAME_HEIGHT or 624) - 10
	local curH = CollectionsJournal:GetHeight() or 0
	if math.abs(curH - wantH) > 0.5 then
		CollectionsJournal:SetHeight(wantH)
	end
end

function journal:RestoreCollectionsWidth()
	self:RestoreCollectionsSize()
end

function journal:RestoreCollectionsSize()
	if not CollectionsJournal then
		return
	end
	if InCombatLockdown() or enteringCombat then
		pendingRestoreSize = true
		pendingEnsureSize = false
		return
	end
	pendingRestoreSize = false
	if collectionsOrigWidth and collectionsOrigWidth > 0 then
		CollectionsJournal:SetWidth(collectionsOrigWidth)
	end
	if collectionsOrigHeight and collectionsOrigHeight > 0 then
		CollectionsJournal:SetHeight(collectionsOrigHeight)
	end
end

local function setCollectionsBackdropHidden(hidden)
	if not CollectionsJournal then
		return
	end

	if hidden then
		if hiddenCollectionsBackdrop then
			return
		end

		local state = { objects = {}, seen = {} }
		local function hideObject(object)
			if object and object.GetAlpha and object.SetAlpha and not state.seen[object] then
				state.seen[object] = true
				state.objects[#state.objects + 1] = { object = object, alpha = object:GetAlpha() }
				object:SetAlpha(0)
			end
		end

		for _, region in ipairs({ CollectionsJournal:GetRegions() }) do
			if region.GetObjectType and region:GetObjectType() == "Texture" then
				hideObject(region)
			end
		end
		hideObject(CollectionsJournal.NineSlice)
		hideObject(CollectionsJournal.BorderFrame)
		-- Title/portrait are not textures; hide so "Pet Journal" doesn't float above FC.
		hideObject(CollectionsJournal.TitleContainer)
		hideObject(CollectionsJournal.PortraitContainer)

		hiddenCollectionsBackdrop = state
	else
		if hiddenCollectionsBackdrop then
			for _, entry in ipairs(hiddenCollectionsBackdrop.objects) do
				if entry.object and entry.object.SetAlpha then
					entry.object:SetAlpha(entry.alpha)
				end
			end
			hiddenCollectionsBackdrop = nil
		end
		-- Defensive restore if stash was lost.
		if CollectionsJournal.NineSlice and CollectionsJournal.NineSlice.SetAlpha then
			CollectionsJournal.NineSlice:SetAlpha(1)
		end
		if CollectionsJournal.BorderFrame and CollectionsJournal.BorderFrame.SetAlpha then
			CollectionsJournal.BorderFrame:SetAlpha(1)
		end
		if CollectionsJournal.TitleContainer and CollectionsJournal.TitleContainer.SetAlpha then
			CollectionsJournal.TitleContainer:SetAlpha(1)
		end
		if CollectionsJournal.PortraitContainer and CollectionsJournal.PortraitContainer.SetAlpha then
			CollectionsJournal.PortraitContainer:SetAlpha(1)
		end
		for _, region in ipairs({ CollectionsJournal:GetRegions() }) do
			if region.GetObjectType and region:GetObjectType() == "Texture" and region.SetAlpha then
				region:SetAlpha(1)
			end
		end
	end
end

function journal:RestoreCollectionsChrome()
	setCollectionsBackdropHidden(false)
end

-- Rematch exports its addon table as global Rematch (see Rematch constants.lua).
local function rematchAPI()
	return _G.Rematch or _G.rematch
end

local function rematchIsLoaded()
	return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Rematch")
end

-- Rematch coexistence: yield while Rematch is set to replace the journal or already embedded.
local function rematchOwnsJournal()
	if not rematchIsLoaded() then
		return false
	end
	local api = rematchAPI()
	if api and api.journal and api.journal.IsActive and api.journal:IsActive() then
		return true
	end
	local useDefault = api and api.settings and api.settings.UseDefaultJournal
	-- UseDefaultJournal == false means Rematch wants the journal slot.
	if useDefault == false then
		return true
	end
	return false
end

function journal:IsActive()
	return CollectionsJournal and ns.ui and ns.ui.frame and ns.ui.frame:GetParent() == CollectionsJournal
end

function journal:CanReplace()
	if InCombatLockdown() or enteringCombat then
		return false
	end
	if not ns.settings.useJournalReplacement then
		return false
	end
	if rematchOwnsJournal() then
		return false
	end
	return true
end

function journal:UpdateCheckboxes()
	local active = self:IsActive()
	if self.petJournalCheck then
		self:AnchorPetJournalCheckbox()
		self.petJournalCheck:SetChecked(false)
		local showOnPJ = PetJournal and PetJournal:IsShown() and not active
		self.petJournalCheck:SetShown(showOnPJ)
		if InCombatLockdown() then
			self.petJournalCheck:Disable()
		else
			self.petJournalCheck:Enable()
		end
	end
	if self.embedCheck then
		self.embedCheck:SetShown(active)
		self.embedCheck:SetChecked(active)
	end
	if self.embedSummonButton then
		self.embedSummonButton:SetShown(active)
		if active then
			self:AnchorEmbedFooter()
			self:UpdateEmbedSummonButton()
		end
	end
	if ns.panels and ns.panels.options and ns.panels.options.UpdateJournalCheckbox then
		ns.panels.options:UpdateJournalCheckbox()
	end
end

function journal:EnterEmbed()
	if not CollectionsJournal or not PetJournal or not ns.ui or not ns.ui.frame then
		return
	end
	if not self:CanReplace() then
		return
	end

	PetJournal:Hide()

	local frame = ns.ui.frame
	frame:SetParent(CollectionsJournal)
	frame:SetFrameLevel(CollectionsJournal:GetFrameLevel() + 600)
	ns.ui:ConfigureEmbed()
	setCollectionsBackdropHidden(true)
	frame:Show()
	frame:Raise()
	self:UpdateCheckboxes()
end

function journal:LeaveEmbed(showPetJournal)
	if not ns.ui or not ns.ui.frame then
		return
	end

	local wasActive = self:IsActive()
	local frame = ns.ui.frame
	if wasActive then
		frame:Hide()
	end
	frame:SetParent(UIParent)
	self:RestoreCollectionsChrome()
	self:RestoreCollectionsWidth()
	ns.ui:ConfigureStandalone()
	self:UpdateCheckboxes()

	if showPetJournal and PetJournal and not InCombatLockdown() then
		PetJournal:Show()
		if PetJournal_UpdatePetLoadOut then
			pcall(PetJournal_UpdatePetLoadOut)
		end
	end
end

function journal:PetJournalOnShow()
	self:UpdateCheckboxes()
	if self:CanReplace() then
		self:EnterEmbed()
	else
		-- Using Blizzard journal: always ensure Collections chrome is visible
		-- (covers leave-path bugs that left NineSlice / title at alpha 0).
		self:RestoreCollectionsChrome()
		if InCombatLockdown() or enteringCombat then
			if self.petJournalCheck then
				self.petJournalCheck:Disable()
			end
		end
	end
end

function journal:PetJournalOnHide()
	if self:IsActive() then
		-- Collections tab change / hide: drop embed without forcing PetJournal back on.
		local frame = ns.ui.frame
		frame:Hide()
		frame:SetParent(UIParent)
		ns.ui:ConfigureStandalone()
	end
	-- Always restore chrome (matches Rematch leave safety).
	self:RestoreCollectionsChrome()
	self:RestoreCollectionsWidth()
	self:UpdateCheckboxes()
end

function journal:PetJournalOnSetShown(shown)
	if shown then
		self:PetJournalOnShow()
	else
		self:PetJournalOnHide()
	end
end

function journal:PLAYER_REGEN_DISABLED()
	enteringCombat = true
	-- Stay embedded through combat. Leaving used to flash Blizzard's journal and
	-- make the Fight Club checkbox look "off" until REGEN_ENABLED. Summon is
	-- disabled below; parenting is already set and does not need to change.
	if self.embedSummonButton then
		self.embedSummonButton:Disable()
	end
	if self.embedCheck then
		self.embedCheck:Disable()
	end
	if self.petJournalCheck then
		self.petJournalCheck:Disable()
	end
end

function journal:PLAYER_REGEN_ENABLED()
	enteringCombat = false
	-- Apply deferred CollectionsJournal size once (restore wins over ensure if both were queued).
	if pendingRestoreSize then
		pendingRestoreSize = false
		pendingEnsureSize = false
		self:RestoreCollectionsSize()
	elseif pendingEnsureSize then
		pendingEnsureSize = false
		self:EnsureCollectionsSize()
	end
	if self.petJournalCheck then
		self.petJournalCheck:Enable()
	end
	if self.embedCheck then
		self.embedCheck:Enable()
	end
	-- Refresh summon + re-assert embed if Collections/Pets is open and replace is on.
	if self:IsActive() then
		self:UpdateEmbedSummonButton()
		self:UpdateCheckboxes()
	elseif CollectionsJournal and CollectionsJournal:IsShown() and PetJournal and PetJournal:IsVisible() then
		self:PetJournalOnShow()
	end
end

local function rematchJournalCheckButton()
	if not rematchIsLoaded() then
		return nil
	end
	local api = rematchAPI()
	-- Rematch 5 creates an unnamed CheckButton on PetJournal (no global name).
	if api and api.journal and api.journal.UseRematchCheckButton then
		return api.journal.UseRematchCheckButton
	end
	-- Rematch 4 leftover name (usually hidden by Rematch 5).
	local legacy = _G.UseRematchButton
	if legacy and not legacy.overriden then
		return legacy
	end
	return nil
end

-- Sit beside Summon normally; when Rematch is loaded, shift right of Rematch's checkbox
-- so "Rematch" and "Fight Club" don't stack on the same spot.
function journal:AnchorPetJournalCheckbox()
	local button = self.petJournalCheck
	if not button then
		return
	end
	button:ClearAllPoints()

	local rematchBtn = rematchJournalCheckButton()
	if rematchBtn and rematchBtn.IsShown and rematchBtn:GetParent() == PetJournal then
		local rematchLabel = rematchBtn.Text or rematchBtn.text
		if rematchLabel and rematchLabel.GetObjectType and rematchLabel:GetObjectType() == "FontString" then
			button:SetPoint("LEFT", rematchLabel, "RIGHT", 10, 0)
		else
			-- Checkbox (26) + "Rematch" label ≈ 80px.
			button:SetPoint("LEFT", rematchBtn, "RIGHT", 64, 0)
		end
		return
	end

	-- Rematch loaded but its PJ checkbox not created yet: clear Summon by a fixed gap.
	if rematchIsLoaded() and PetJournalSummonButton then
		button:SetPoint("LEFT", PetJournalSummonButton, "RIGHT", 90, -1)
		return
	end

	if PetJournalSummonButton then
		button:SetPoint("LEFT", PetJournalSummonButton, "RIGHT", 4, -1)
	else
		button:SetPoint("TOPRIGHT", PetJournal, "TOPRIGHT", -40, -30)
	end
end

function journal:CreatePetJournalCheckbox()
	if self.petJournalCheck or not PetJournal then
		return
	end

	local button = CreateFrame("CheckButton", "FightClubUseJournalCheckButton", PetJournal, "UICheckButtonTemplate")
	button:SetSize(24, 24)
	local pjLabel = button.Text or button.text
	if pjLabel then
		pjLabel:SetText("Fight Club")
		-- Match Rematch / Blizzard journal gold (GameFontNormal), not white HighlightSmall.
		pjLabel:SetFontObject(GameFontNormal)
		pjLabel:SetTextColor(1, 0.82, 0)
	end
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Use Fight Club In Journal", 1, 1, 1)
		GameTooltip:AddLine(
			"Check this to restore Fight Club to the journal.\n\nYou can always use Fight Club in its standalone window via /fc or the key binding.",
			nil,
			nil,
			nil,
			true
		)
		if rematchOwnsJournal() then
			GameTooltip:AddLine(" ", 1, 1, 1)
			GameTooltip:AddLine("Rematch currently owns the journal. Turn off Rematch's journal replace first.", 1, 0.4, 0.4, true)
		end
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:SetScript("OnClick", function(self)
		self:SetChecked(false)
		if rematchOwnsJournal() then
			print(C.CHAT_PREFIX .. " Rematch currently owns the Pet Journal. Disable Rematch's journal replace first.")
			return
		end
		if InCombatLockdown() then
			print(C.CHAT_PREFIX .. " cannot embed during combat.")
			return
		end
		ns.settings.useJournalReplacement = true
		journal:PetJournalOnShow()
	end)

	self.petJournalCheck = button
	self:AnchorPetJournalCheckbox()
	-- Rematch may create its checkbox after us on first Collections open.
	C_Timer.After(0, function()
		if journal.petJournalCheck then
			journal:AnchorPetJournalCheckbox()
		end
	end)
	C_Timer.After(0.5, function()
		if journal.petJournalCheck then
			journal:AnchorPetJournalCheckbox()
		end
	end)
end

function journal:GetSelectedSummonPetID()
	local pets = ns.panels and ns.panels.pets
	local petKey = pets and pets.selectedPetKey
	if petKey then
		local info = ns.petInfo:Get(petKey)
		if info and info.isOwned and info.petID then
			return info.petID
		end
	end
	return nil
end

function journal:IsPetCurrentlySummoned(petID)
	if not petID then
		return false
	end
	if C_PetJournal.IsCurrentlySummoned then
		return C_PetJournal.IsCurrentlySummoned(petID)
	end
	local summoned = C_PetJournal.GetSummonedPetGUID and C_PetJournal.GetSummonedPetGUID()
	return summoned == petID
end

function journal:UpdateEmbedSummonButton()
	local button = self.embedSummonButton
	if not button then
		return
	end
	local petID = self:GetSelectedSummonPetID()
	local hasPet = petID ~= nil
	local summonable = hasPet and C_PetJournal.PetIsSummonable and C_PetJournal.PetIsSummonable(petID)
	if not summonable and hasPet and not C_PetJournal.PetIsSummonable then
		summonable = true
	end

	if hasPet and self:IsPetCurrentlySummoned(petID) then
		button:SetText(PET_DISMISS or "Dismiss")
	else
		button:SetText(BATTLE_PET_SUMMON or SUMMON or "Summon")
	end

	if hasPet and summonable and not InCombatLockdown() then
		button:Enable()
	else
		button:Disable()
	end
end

function journal:AnchorEmbedFooter()
	local summon = self.embedSummonButton
	local check = self.embedCheck
	if not summon then
		return
	end

	summon:ClearAllPoints()
	-- Lock to Blizzard's Summon so the control does not jump when toggling embed.
	local pjSummon = PetJournalSummonButton or (PetJournal and PetJournal.SummonButton)
	if pjSummon then
		summon:SetSize(pjSummon:GetWidth() or 160, pjSummon:GetHeight() or 22)
		summon:SetPoint("BOTTOMLEFT", pjSummon, "BOTTOMLEFT", 0, 0)
	else
		summon:SetSize(160, 22)
		summon:SetPoint("BOTTOMLEFT", ns.ui.frame, "BOTTOMLEFT", 0, 0)
	end

	if check then
		check:ClearAllPoints()
		-- Same gap as FightClubUseJournalCheckButton on the default Pet Journal.
		check:SetPoint("LEFT", summon, "RIGHT", 4, -1)
	end
end

function journal:CreateEmbedCheckbox()
	if self.embedCheck or not ns.ui or not ns.ui.frame then
		return
	end

	-- Match Blizzard Pet Journal footer: Summon bottom-left, checkbox immediately right.
	local parent = ns.ui.frame
	local summon = CreateFrame("Button", "FightClubEmbedSummonButton", parent, "UIPanelButtonTemplate")
	if MagicButton_OnLoad then
		pcall(MagicButton_OnLoad, summon)
	end
	summon:SetFrameLevel(parent:GetFrameLevel() + 25)
	summon:SetText(BATTLE_PET_SUMMON or SUMMON or "Summon")
	summon:Hide()
	summon:SetScript("OnClick", function()
		local petID = journal:GetSelectedSummonPetID()
		if not petID then
			return
		end
		if journal:IsPetCurrentlySummoned(petID) and C_PetJournal.DismissSummonedPet then
			C_PetJournal.DismissSummonedPet(petID)
		else
			C_PetJournal.SummonPetByGUID(petID)
		end
		PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
		C_Timer.After(0.15, function()
			journal:UpdateEmbedSummonButton()
		end)
	end)
	summon:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self:GetText() or (BATTLE_PET_SUMMON or "Summon"), 1, 1, 1)
		GameTooltip:AddLine(BATTLE_PETS_SUMMON_TOOLTIP or "Summon or dismiss this pet.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	summon:SetScript("OnLeave", GameTooltip_Hide)
	self.embedSummonButton = summon

	local button = CreateFrame("CheckButton", "FightClubEmbedJournalCheckButton", parent, "UICheckButtonTemplate")
	button:SetSize(24, 24)
	button:SetFrameLevel(parent:GetFrameLevel() + 25)
	local embedLabel = button.Text or button.text
	if embedLabel then
		embedLabel:ClearAllPoints()
		embedLabel:SetPoint("LEFT", button, "RIGHT", 2, 0)
		embedLabel:SetText("Fight Club")
		-- Same gold label Rematch uses beside Summon.
		embedLabel:SetFontObject(GameFontNormal)
		embedLabel:SetTextColor(1, 0.82, 0)
	end
	button:Hide()
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Remove Fight Club From Journal", 1, 1, 1)
		GameTooltip:AddLine(
			"Uncheck this to restore the default pet journal.\n\nYou can still use Fight Club standalone via /fc.",
			nil,
			nil,
			nil,
			true
		)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:SetScript("OnClick", function(self)
		-- Always appear checked while embedded; uncheck means leave embed.
		self:SetChecked(true)
		ns.settings.useJournalReplacement = false
		journal:LeaveEmbed(true)
	end)

	self.embedCheck = button
	self:AnchorEmbedFooter()

	if not self._summonHooks then
		self._summonHooks = true
		ns.events:Register(journal, "FIGHTCLUB_TEAM_LOADED", function(self)
			self:UpdateEmbedSummonButton()
		end)
	end
end

function journal:OpenCollectionsPets()
	if InCombatLockdown() then
		print(C.CHAT_PREFIX .. " cannot open journal during combat.")
		return
	end
	if not CollectionsJournal then
		if C_AddOns and C_AddOns.LoadAddOn then
			C_AddOns.LoadAddOn("Blizzard_Collections")
		elseif LoadAddOn then
			LoadAddOn("Blizzard_Collections")
		end
	end
	if ToggleCollectionsJournal then
		local petsTab = COLLECTIONS_JOURNAL_TAB_INDEX_PETS or 2
		if CollectionsJournal and CollectionsJournal:IsShown() then
			-- Already open: ensure Pets tab so PetJournal show hook fires.
			if CollectionsJournal_SetTab then
				CollectionsJournal_SetTab(CollectionsJournal, petsTab)
			elseif CollectionsJournal.SetTab then
				CollectionsJournal:SetTab(petsTab)
			end
			if PetJournal then
				self:PetJournalOnShow()
			end
		else
			ToggleCollectionsJournal(petsTab)
		end
	elseif CollectionsJournal then
		ShowUIPanel(CollectionsJournal)
	end
end

function journal:Setup()
	if setupDone or not PetJournal or not CollectionsJournal then
		return
	end
	setupDone = true

	hooksecurefunc(PetJournal, "Show", function()
		journal:PetJournalOnShow()
	end)
	hooksecurefunc(PetJournal, "Hide", function()
		journal:PetJournalOnHide()
	end)
	hooksecurefunc(PetJournal, "SetShown", function(_, shown)
		journal:PetJournalOnSetShown(shown)
	end)
	CollectionsJournal:HookScript("OnHide", function()
		journal:PetJournalOnHide()
	end)

	-- Blizzard calls PetJournal_SelectPet after opening the journal from a new-pet
	-- toast or a battle pet link's "view in journal". While Fight Club covers the
	-- journal, show that pet in the Fight Club Pets list instead.
	if type(PetJournal_SelectPet) == "function" then
		hooksecurefunc("PetJournal_SelectPet", function(_, petID)
			if journal:IsActive() and ns.panels.pets and ns.panels.pets.ShowPetInList then
				ns.panels.pets:ShowPetInList(petID)
			end
		end)
	end

	self:CreatePetJournalCheckbox()
	self:CreateEmbedCheckbox()
	self:UpdateCheckboxes()

	-- If the Pets tab is already open at setup time, honor replace setting.
	if PetJournal:IsVisible() then
		self:PetJournalOnShow()
	end
end

function journal:ADDON_LOADED(addon)
	if addon == "Blizzard_Collections" then
		ns.events:Unregister(self, "ADDON_LOADED")
		self:Setup()
	end
end

ns.events:Register(journal, "FIGHTCLUB_READY", function(self)
	self:CreateEmbedCheckbox()
	if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Blizzard_Collections") then
		self:Setup()
	else
		ns.events:Register(self, "ADDON_LOADED", self.ADDON_LOADED)
	end
end)

ns.events:Register(journal, "PLAYER_REGEN_DISABLED", function(self)
	self:PLAYER_REGEN_DISABLED()
end)

ns.events:Register(journal, "PLAYER_REGEN_ENABLED", function(self)
	self:PLAYER_REGEN_ENABLED()
end)
