--[[
	Leveling-queue toast — Rematch-style “Now leveling:” popup when the #1
	queue pet is newly slotted after another pet finishes leveling.
]]

local _, ns = ...

ns.toast = ns.toast or {}
local module = ns.toast

local function setupToast(frame, petID)
	if type(petID) == "string" then
		local info = ns.petInfo:Get(petID)
		frame.Title:SetText("Now leveling:")
		frame.Name:SetText((info and info.name) or "Pet")
		frame.Icon.Texture:SetTexture((info and info.icon) or "Interface\\Icons\\INV_Misc_QuestionMark")
	else
		frame.Title:SetText("Fight Club leveling queue")
		frame.Name:SetText("All done leveling pets!")
		frame.Icon.Texture:SetTexture("Interface\\Icons\\INV_Pet_Achievement_WinAPetBattle")
	end
end

function module:ToastLevelingPet(petID)
	if ns.settings.hideLevelingToast then
		return
	end
	if not self.LevelingToastSystem then
		self.LevelingToastSystem = AlertFrame:AddQueuedAlertFrameSubSystem(
			"FightClubLevelingToastTemplate",
			setupToast,
			2,
			0
		)
	end
	self.LevelingToastSystem:AddAlert(petID)
end

function module:MaybeToastNewTopPet(petID)
	if type(petID) ~= "string" then
		return
	end
	if petID == ns.settings.lastToastedPetID then
		return
	end
	ns.settings.lastToastedPetID = petID
	self:ToastLevelingPet(petID)
end
