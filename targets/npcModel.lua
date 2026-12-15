local _, ns = ...

-- Shared PlayerModel fill for trainer NPCs / wild battle pets.
ns.npcModel = {}

local DEFAULT_CAM = 2.0

local function frameModel(model, scale)
	if model.SetCamDistanceScale then
		model:SetCamDistanceScale(scale or DEFAULT_CAM)
	end
	if model.SetPortraitZoom then
		model:SetPortraitZoom(0)
	end
	if model.SetPosition then
		model:SetPosition(0, 0, -0.15)
	end
	if model.SetRotation then
		model:SetRotation(model._rot or -0.4)
	end
	if model.SetAnimation then
		pcall(model.SetAnimation, model, 0, -1)
	end
	if model.RefreshCamera then
		pcall(model.RefreshCamera, model)
	end
end

local function trySpeciesDisplay(model, speciesID, camScale)
	if not speciesID or speciesID <= 0 or not C_PetJournal or not C_PetJournal.GetPetInfoBySpeciesID then
		return false
	end
	local info = { pcall(C_PetJournal.GetPetInfoBySpeciesID, speciesID) }
	if not info[1] then
		return false
	end
	-- GetPetInfoBySpeciesID: [5]=companionID, [13]=creatureDisplayID (after pcall success).
	local creatureID = info[5]
	local creatureDisplayID = info[13]
	local scale = camScale or DEFAULT_CAM
	if type(creatureDisplayID) == "number" and creatureDisplayID > 0 and model.SetDisplayInfo then
		if pcall(model.SetDisplayInfo, model, creatureDisplayID) then
			model.displayID = creatureDisplayID
			frameModel(model, scale)
			return true
		end
	end
	if type(creatureID) == "number" and creatureID > 0 then
		pcall(model.SetCreature, model, creatureID)
		model.displayID = creatureID
		frameModel(model, scale)
		return true
	end
	return false
end

-- 3D models unless the player chose 2D portraits. Missing settings stay on 3D.
function ns.npcModel:ModelsEnabled()
	if not ns.settings then
		return true
	end
	if ns.settings.petDisplayMode == "2d" then
		return false
	end
	if ns.settings.petDisplayMode == "3d" then
		return true
	end
	return ns.settings.showPetModels ~= false
end

function ns.npcModel:UsesPortraits()
	return not self:ModelsEnabled()
end

function ns.npcModel:EnsurePortrait(owner, key, parent)
	if not owner or not key or not parent then
		return nil
	end
	if owner[key] then
		return owner[key]
	end
	local tex = parent:CreateTexture(nil, "OVERLAY")
	tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	tex:Hide()
	owner[key] = tex
	return tex
end

function ns.npcModel:ShowPortrait(tex, icon, anchor, size)
	if not tex then
		return false
	end
	if not icon then
		tex:Hide()
		return false
	end
	tex:ClearAllPoints()
	tex:SetSize(size, size)
	tex:SetPoint("CENTER", anchor or tex:GetParent(), "CENTER", 0, 0)
	tex:SetTexture(icon)
	tex:Show()
	return true
end

function ns.npcModel:HidePortrait(tex)
	if tex then
		tex:Hide()
	end
end

function ns.npcModel:IconForSpecies(speciesID)
	if type(speciesID) ~= "number" or speciesID <= 0 then
		return nil
	end
	if not C_PetJournal or not C_PetJournal.GetPetInfoBySpeciesID then
		return nil
	end
	local ok, _, icon = pcall(C_PetJournal.GetPetInfoBySpeciesID, speciesID)
	if ok and icon then
		return icon
	end
	return nil
end

-- Portrait icon for a wild battle pet. Trainer team pets are never used as a substitute.
function ns.npcModel:IconForTarget(npcID, speciesID)
	if speciesID then
		local icon = self:IconForSpecies(speciesID)
		if icon then
			return icon
		end
	end
	if (not npcID) and (not speciesID or speciesID <= 0) and UnitExists and UnitExists("target") and UnitBattlePetSpeciesID then
		return self:IconForSpecies(UnitBattlePetSpeciesID("target"))
	end
	return nil
end

local trainerDisplayByNpc = {}
local portraitLookup

local function unitIsNpc(unit, npcID)
	if not npcID or not UnitExists or not UnitExists(unit) or not UnitGUID then
		return false
	end
	local guid = UnitGUID(unit)
	if type(guid) ~= "string" then
		return false
	end
	local id = tonumber(guid:match(".-%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
	return id == npcID
end

local function placePortrait(tex, anchor, size)
	tex:ClearAllPoints()
	tex:SetSize(size, size)
	tex:SetPoint("CENTER", anchor or tex:GetParent(), "CENTER", 0, 0)
	tex:SetTexCoord(0, 1, 0, 1)
end

local function paintDisplayPortrait(tex, displayID, anchor, size)
	if type(displayID) ~= "number" or displayID <= 0 or not SetPortraitTextureFromCreatureDisplayID then
		tex:Hide()
		return false
	end
	placePortrait(tex, anchor, size)
	local ok = pcall(SetPortraitTextureFromCreatureDisplayID, tex, displayID)
	if ok then
		tex:Show()
		return true
	end
	tex:Hide()
	return false
end

-- Trainer portrait only. Uses the live unit portrait when that NPC is present,
-- otherwise the creature display portrait. Leaves the texture blank when neither exists.
function ns.npcModel:ShowTrainerPortrait(tex, npcID, anchor, size, onDone)
	if not tex then
		return false
	end
	tex:Hide()
	size = size or 64
	if not npcID then
		if onDone then
			onDone(false)
		end
		return false
	end

	local units = { "target", "npc", "mouseover" }
	for i = 1, #units do
		local unit = units[i]
		if unitIsNpc(unit, npcID) and SetPortraitTexture then
			placePortrait(tex, anchor, size)
			local ok = pcall(SetPortraitTexture, tex, unit)
			if ok then
				tex:Show()
				if onDone then
					onDone(true)
				end
				return true
			end
		end
	end

	if trainerDisplayByNpc[npcID] then
		local shown = paintDisplayPortrait(tex, trainerDisplayByNpc[npcID], anchor, size)
		if onDone then
			onDone(shown)
		end
		return shown
	end

	if not portraitLookup then
		portraitLookup = CreateFrame("PlayerModel", nil, UIParent)
		portraitLookup:SetSize(1, 1)
		portraitLookup:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -8, 8)
		portraitLookup:Hide()
	end
	local model = portraitLookup
	model._portraitToken = (model._portraitToken or 0) + 1
	local token = model._portraitToken
	tex._trainerPortraitToken = token

	local function finish(displayID)
		if tex._trainerPortraitToken ~= token then
			return
		end
		if type(displayID) == "number" and displayID > 0 then
			trainerDisplayByNpc[npcID] = displayID
		end
		local shown = paintDisplayPortrait(tex, displayID, anchor, size)
		if model._portraitToken == token then
			model:SetScript("OnUpdate", nil)
			if model.ClearModel then
				model:ClearModel()
			end
			model:Hide()
		end
		if onDone then
			onDone(shown)
		end
	end

	local ok = pcall(model.SetCreature, model, npcID)
	if not ok then
		finish(nil)
		return false
	end
	local displayID = model.GetDisplayInfo and model:GetDisplayInfo()
	if type(displayID) == "number" and displayID > 0 then
		finish(displayID)
		return tex:IsShown() and true or false
	end

	model:SetScript("OnUpdate", function(self)
		if self._portraitToken ~= token then
			return
		end
		local id = self.GetDisplayInfo and self:GetDisplayInfo()
		if type(id) == "number" and id > 0 then
			finish(id)
		end
	end)
	if C_Timer and C_Timer.After then
		C_Timer.After(1, function()
			if model._portraitToken == token and tex._trainerPortraitToken == token then
				local id = model.GetDisplayInfo and model:GetDisplayInfo()
				finish(id)
			end
		end)
	end
	return false
end

function ns.npcModel:Conceal(model)
	if not model then
		return
	end
	if model.ClearModel then
		model:ClearModel()
	end
	model:Hide()
end

function ns.npcModel:RefreshDisplays()
	if ns.petCard and ns.petCard.frame and ns.petCard.frame.petKey then
		ns.petCard:Update(ns.petCard.frame.petKey)
	elseif ns.petCard and ns.petCard.frame and ns.petCard.frame.Model then
		if ns.petCard.frame.ModelStage then
			ns.petCard.frame.ModelStage:Show()
		end
		if not self:ModelsEnabled() then
			self:Conceal(ns.petCard.frame.Model)
		end
	end
	local pets = ns.panels and ns.panels.pets
	if pets and pets.UpdateTeamPane then
		pets:UpdateTeamPane()
	end
	local targets = ns.panels and ns.panels.targets
	if targets and targets.UpdateDetail then
		targets:UpdateDetail()
	end
end

-- Fill model for a trainer npcID and/or battle-pet speciesID. Returns true if shown.
-- opts: { speciesID = number, camScale = number } — camScale defaults to 2.0 (Target); team slots pass 1.5.
function ns.npcModel:Apply(model, npcID, opts)
	if not model then
		return false
	end
	if not self:ModelsEnabled() then
		self:Conceal(model)
		return false
	end
	opts = opts or {}
	local speciesHint = opts.speciesID
	local camScale = opts.camScale or DEFAULT_CAM

	if not npcID and not speciesHint then
		model:Hide()
		model.npcID = nil
		model.displayID = nil
		model.speciesID = nil
		return false
	end

	if model.npcID == npcID and model.speciesID == (speciesHint or model.speciesID) and model.displayID then
		-- Keep cam in sync when callers request a non-default zoom (e.g. team slots).
		if model.SetCamDistanceScale then
			model:SetCamDistanceScale(camScale)
		end
		model:Show()
		return true
	end

	model.npcID = npcID
	model.displayID = nil
	model.speciesID = nil
	model:ClearModel()
	model:Show()

	-- Prefer the trainer/NPC creature model when we have an npcID.
	if npcID then
		local ok = pcall(model.SetCreature, model, npcID)
		local displayID = ok and model.GetDisplayInfo and model:GetDisplayInfo() or nil
		if type(displayID) == "number" and displayID > 0 then
			model.displayID = displayID
			frameModel(model, camScale)
			return true
		end

		-- Fallback: first opponent battle pet from notable data.
		local pets = ns.notableData and ns.notableData:GetPets(npcID)
		local link = pets and pets[1]
		local speciesID = link and tonumber(tostring(link):match("battlepet:(%d+)"))
		if trySpeciesDisplay(model, speciesID, camScale) then
			model.speciesID = speciesID
			return true
		end
	end

	-- Explicit species, or wild battle-pet unit target.
	local speciesID = speciesHint
	if (not speciesID or speciesID <= 0) and UnitExists("target") and UnitBattlePetSpeciesID then
		speciesID = UnitBattlePetSpeciesID("target")
	end
	if speciesID and speciesID > 0 and trySpeciesDisplay(model, speciesID, camScale) then
		model.speciesID = speciesID
		return true
	end

	model:Hide()
	return false
end

function ns.npcModel:AttachDragRotate(model)
	if not model or model._fcDragRotate then
		return
	end
	model._fcDragRotate = true
	model:EnableMouse(true)
	model:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" then
			return
		end
		self:SetScript("OnUpdate", function(m)
			local x = GetCursorPosition()
			local scale = m:GetEffectiveScale()
			if m._dragX then
				local rot = (m._rot or -0.4) + (x - m._dragX) / (50 * scale)
				m._rot = rot
				if m.SetRotation then
					m:SetRotation(rot)
				end
			end
			m._dragX = x
		end)
		self._dragX = GetCursorPosition()
		self._rot = self._rot or -0.4
	end)
	model:SetScript("OnMouseUp", function(self)
		self:SetScript("OnUpdate", nil)
		self._dragX = nil
	end)
end
