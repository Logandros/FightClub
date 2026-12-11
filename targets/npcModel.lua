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

-- Fill model for a trainer npcID and/or battle-pet speciesID. Returns true if shown.
-- opts: { speciesID = number, camScale = number } — camScale defaults to 2.0 (Target); team slots pass 1.5.
function ns.npcModel:Apply(model, npcID, opts)
	if not model then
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
