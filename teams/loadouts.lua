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

local function readStats(petID)
	local ok, health, maxHealth, power, speed = pcall(C_PetJournal.GetPetStats, petID)
	if ok and type(health) == "number" then
		return health, maxHealth or 0, power or 0, speed or 0
	end
end

-- With "load healthiest" on, returns the owned copy of petID's species with the most
-- current health (petID itself when nothing is healthier). Copies must share its
-- max health, power and speed (same breed and quality) unless any breed is allowed.
function ns.loadouts:FindHealthiestPetID(petID, exclude)
	if not ns.settings.loadHealthiest or type(petID) ~= "string" then
		return petID
	end
	local info = ns.petInfo:Get(petID)
	local ids = info and info.valid and info.speciesID and ns.roster:GetSpeciesPetIDs(info.speciesID)
	if not ids or #ids < 2 then
		return petID
	end
	local bestHealth, maxHealth, power, speed = readStats(petID)
	if not bestHealth or bestHealth >= maxHealth then
		return petID
	end
	local anyBreed = ns.settings.loadHealthiestAnyBreed
	local bestID = petID
	for i = 1, #ids do
		local otherID = ids[i]
		if otherID ~= petID and not (exclude and exclude[otherID]) then
			local health, otherMax, otherPower, otherSpeed = readStats(otherID)
			if health and health > bestHealth
				and (anyBreed or (otherMax == maxHealth and otherPower == power and otherSpeed == speed)) then
				bestID, bestHealth = otherID, health
			end
		end
	end
	return bestID
end

-- True when loadedPetID may stand in for teamPetID under "load healthiest".
function ns.loadouts:IsHealthiestStandIn(teamPetID, loadedPetID)
	if not ns.settings.loadHealthiest or type(teamPetID) ~= "string" or type(loadedPetID) ~= "string" then
		return false
	end
	local a, b = ns.petInfo:Get(teamPetID), ns.petInfo:Get(loadedPetID)
	return a and b and a.valid and b.valid and a.speciesID ~= nil and a.speciesID == b.speciesID or false
end

-- enemyType (optional): family of the enemy pet this slot faces, for random counters.
function ns.loadouts:ResolvePetID(petID, tag, exclude, enemyType)
	exclude = exclude or {}
	local special, randomType = ns.tags:IsSpecial(petID)
	if special == "leveling" then
		return self:PickLevelingPet(exclude), special
	end
	if special == "random" then
		local picked = ns.randomPets and ns.randomPets:Pick({
			petType = randomType or 0,
			enemyType = enemyType,
			exclude = exclude,
		})
		return picked or self:PickRandomPet(randomType or 0, exclude), special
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
