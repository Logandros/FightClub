local _, ns = ...
local C = ns.constants

SLASH_FIGHTCLUB1 = "/petledger"
SLASH_FIGHTCLUB2 = "/pl"
SLASH_FIGHTCLUB3 = "/fightclub"
SLASH_FIGHTCLUB4 = "/fc"

SlashCmdList.FIGHTCLUB = function(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")

	if msg == "" or msg == "toggle" then
		ns.main:ToggleWindow()
		return
	end

	-- /fc queue opens Pets (queue lives in the Pets right pane only).
	if msg == "queue" then
		ns.ui:Show()
		ns.ui:SetPanel(C.PANEL_PETS)
		return
	end

	if msg == "pets" or msg == "teams" or msg == "targets" or msg == "options" then
		ns.ui:Show()
		ns.ui:SetPanel(msg)
		return
	end

	if msg == "minimize" then
		ns.ui:Show()
		ns.ui:SetMinimized(not ns.settings.minimized)
		return
	end

	if msg == "import" then
		ns.rematchMigrate:ShowImportDialog()
		return
	end

	if msg == "import rematch" or msg == "rematch" then
		if not ns.rematchMigrate:EnsureRematchDataLoaded() then
			return
		end
		local conflicts = ns.rematchMigrate:CountRematchConflicts()
		ns.rematchMigrate:PromptConflictMode(conflicts, function(mode)
			ns.rematchMigrate:ImportFromRematch({ conflictMode = mode })
		end)
		return
	end

	if msg == "import scripts" or msg == "scripts" then
		ns.rematchMigrate:ImportScriptsFromRematch()
		return
	end

	if msg == "battledata" or msg == "battle data" or msg == "bd" then
		if ns.battleData then
			ns.battleData:ShowLast()
		end
		return
	end

	if msg == "battledata live" or msg == "bd live" then
		if ns.battleData then
			ns.battleData:ShowLive()
		end
		return
	end

	if msg == "trace" then
		ns.trace:Show()
		return
	end

	if msg == "stats" then
		ns.collectionStats:Toggle()
		return
	end

	if msg == "trace clear" then
		ns.trace:Clear()
		print(C.CHAT_PREFIX .. " Trace cleared.")
		return
	end

	if msg == "clear teams" then
		ns.rematchMigrate:ConfirmClearTeams()
		return
	end

	if msg == "clear queue" then
		ns.rematchMigrate:ConfirmClearQueue()
		return
	end

	if msg == "importtest" then
		local ok, messages = ns.teamStrings:RunFixtureChecks()
		for i = 1, #messages do
			print(C.CHAT_PREFIX .. " " .. messages[i])
		end
		print(C.CHAT_PREFIX .. (ok and " Fixture checks passed." or " Fixture checks FAILED."))
		return
	end

	if msg == "target" then
		local mode = ns.settings.interactMode or "none"
		local unit = UnitExists("target") and "target" or (UnitExists("npc") and "npc") or (UnitExists("softinteract") and "softinteract") or nil
		local npcID = unit and ns.targetInfo:GetUnitNpcID(unit) or ns.targetInfo.currentTarget
		local name = npcID and ns.targetInfo:GetNpcName(npcID) or "unknown"
		local hasTeams = npcID and ns.savedTargets:HasTeams(npcID)
		local preferred = npcID and ns.savedTargets:GetPreferredTeamID(npcID)
		local team = preferred and ns.savedTeams[preferred]
		local species
		if unit and UnitBattlePetSpeciesID then
			species = UnitBattlePetSpeciesID(unit)
			if issecretvalue and issecretvalue(species) then
				species = "secret"
			end
		end
		print(C.CHAT_PREFIX .. " Target debug:")
		print(format("  unit=%s  npcID=%s  name=%s  species=%s", tostring(unit), tostring(npcID), tostring(name), tostring(species)))
		print(format("  interactMode=%s  hasTeams=%s  preferred=%s", mode, tostring(hasTeams and true or false), team and team.name or tostring(preferred)))
		if mode == "none" then
			print("  Tip: Options → Target Interact → Prompt (or Autoload).")
		elseif not npcID then
			print("  Tip: Could not resolve NPC id (common when GUID/name are secret). Try /reload after update.")
		elseif not hasTeams then
			print("  Tip: No Fight Club team is linked to this NPC yet.")
		end
		if ns.interact and ns.interact.RetryCurrent then
			ns.interact:RetryCurrent()
		end
		return
	end

	print(C.CHAT_PREFIX .. " commands: /fc, /fightclub, /pl, /fc pets|teams|targets|options, /fc minimize, /fc import, /fc rematch, /fc import scripts, /fc battledata, /fc clear teams, /fc clear queue, /fc importtest, /fc target, /fc stats (collection statistics), /fc trace (copyable log for bug reports), /fc trace clear")
end

BINDING_HEADER_FIGHTCLUB = "Fight Club"
BINDING_NAME_FIGHTCLUB_TOGGLE = "Toggle Fight Club"
