local _, ns = ...

ns.abilityTooltip = {}

function ns.abilityTooltip:Show(owner, abilityID, maxHealth, power, speed)
	if type(abilityID) == "table" then
		abilityID = abilityID.abilityID or abilityID[1]
	end
	if type(abilityID) ~= "number" then
		return
	end

	if FloatingPetBattleAbility_Show then
		FloatingPetBattleAbility_Show(
			abilityID,
			maxHealth or 1000,
			power or 100,
			speed or 100
		)
		if FloatingPetBattleAbilityTooltip then
			FloatingPetBattleAbilityTooltip:ClearAllPoints()
			FloatingPetBattleAbilityTooltip:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 0)
			-- Hover tooltips dismiss on leave; the stock close X is unreachable and misleading.
			local close = FloatingPetBattleAbilityTooltip.CloseButton
				or FloatingPetBattleAbilityTooltip.Close
				or _G.FloatingPetBattleAbilityTooltipCloseButton
			if close then
				close:Hide()
			end
		end
		return
	end

	local ok, name, icon, maxCooldown, description = pcall(C_PetBattles.GetAbilityInfoByID, abilityID)
	if not ok or type(name) ~= "string" then
		return
	end

	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(name, 1, 1, 1)
	if type(description) == "string" and description ~= "" then
		GameTooltip:AddLine(description, 0.9, 0.9, 0.9, true)
	end
	if maxCooldown and maxCooldown > 0 then
		GameTooltip:AddLine(format("Cooldown: %d", maxCooldown), 0.7, 0.7, 0.7)
	end
	GameTooltip:Show()
end

function ns.abilityTooltip:Hide()
	if FloatingPetBattleAbilityTooltip then
		FloatingPetBattleAbilityTooltip:Hide()
	end
	GameTooltip:Hide()
end
