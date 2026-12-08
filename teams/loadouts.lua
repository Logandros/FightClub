local _, ns = ...

ns.loadouts = {}

local function ensureSpecialSlots()
	local slots = ns.settings.SpecialSlots
	if type(slots) ~= "table" then
		slots = {}
		ns.settings.SpecialSlots = slots
	end
	return slots
end

function ns.loadouts:IsPetIDSpecial(petID)
	return ns.tags:IsSpecial(petID) ~= nil
end

function ns.loadouts:GetSpecialPetID(slot)
	local slots = ensureSpecialSlots()
	return slots[slot]
end

function ns.loadouts:SetSpecialPetID(slot, petID)
	local slots = ensureSpecialSlots()
	if petID and self:IsPetIDSpecial(petID) then
		slots[slot] = petID
	else
		slots[slot] = nil
	end
end

function ns.loadouts:ClearSpecialSlots()
	local slots = ensureSpecialSlots()
	wipe(slots)
end

-- Returns display petID (may be special) plus ability IDs from the journal.
function ns.loadouts:GetSlot(slot)
	local special = self:GetSpecialPetID(slot)
	local ok, petID, a1, a2, a3, locked = pcall(C_PetJournal.GetPetLoadOutInfo, slot)
	if not ok then
		return special, nil, nil, nil, true
	end
	if special then
		return special, a1, a2, a3, locked
	end
	return petID, a1, a2, a3, locked
end

function ns.loadouts:SlotPet(slot, petID)
	if type(slot) ~= "number" or slot < 1 or slot > 3 then
		return
	end
	if self:IsPetIDSpecial(petID) then
		self:SetSpecialPetID(slot, petID)
		return
	end
	self:SetSpecialPetID(slot, nil)
	if type(petID) == "string" then
		pcall(C_PetJournal.SetPetLoadOutInfo, slot, petID)
	end
end

function ns.loadouts:SetSlotPetID(slot, petID)
	-- After a successful load, remember special intent even though journal holds a real pet.
	if self:IsPetIDSpecial(petID) then
		self:SetSpecialPetID(slot, petID)
	else
		self:SetSpecialPetID(slot, nil)
	end
end

-- Leveling pets come from the queue when present; otherwise fall back to best XP remaining.
function ns.loadouts:PickLevelingPet(exclude)
	exclude = exclude or {}
	if ns.queue then
		ns.queue:UpdateTopPicks()
		local fromQueue = ns.queue:GetTopPickExcluding(exclude)
		if fromQueue then
			return fromQueue
		end
	end

	local bestID, bestRemaining = nil, -1
	for petID in ns.roster:AllPets() do
		if type(petID) == "string" and not exclude[petID] then
			local info = ns.petInfo:Get(petID)
			if info and info.valid and info.isOwned and info.canBattle and (info.level or 0) < 25 then
				local living = (info.health or 0) > 0
				local full = (info.maxHealth or 0) > 0 and (info.health or 0) >= info.maxHealth
				if ns.settings.queuePreferLiving and not living then
					-- skip
				elseif ns.settings.queuePreferFullHealth and not full then
					-- skip
				else
					local remaining = (info.maxXp or 0) - (info.xp or 0)
					if remaining < 0 then
						remaining = 0
					end
					local score = (info.level or 0) * 100000 + remaining
					if score > bestRemaining then
						bestRemaining = score
						bestID = petID
					end
				end
			end
		end
	end
	return bestID
end

function ns.loadouts:PickRandomPet(petType, exclude)
	exclude = exclude or {}
	local candidates = {}
	for petID in ns.roster:AllPets() do
		if type(petID) == "string" and not exclude[petID] then
			local info = ns.petInfo:Get(petID)
			if info and info.valid and info.isOwned and info.canBattle then
				if not petType or petType == 0 or info.petType == petType then
					candidates[#candidates + 1] = petID
				end
			end
		end
	end
	if #candidates == 0 then
		return nil
	end
	return candidates[math.random(1, #candidates)]
end

function ns.loadouts:ResolvePetID(petID, tag, exclude)
	exclude = exclude or {}
	local special, randomType = ns.tags:IsSpecial(petID)
	if special == "leveling" then
		return self:PickLevelingPet(exclude), special
	end
	if special == "random" then
		return self:PickRandomPet(randomType or 0, exclude), special
	end
	if special == "ignored" then
		return nil, special
	end

	if type(petID) == "string" and petID:find("^BattlePet%-") then
		local info = ns.petInfo:Get(petID)
		if info and info.valid and info.isOwned and not exclude[petID] then
			return petID, nil
		end
	end

	if tag then
		local found = ns.tags:FindPetID(tag, exclude)
		if type(found) == "string" and found:find("^BattlePet%-") then
			return found, nil
		end
	end

	return nil, nil
end
