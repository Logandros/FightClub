# Fight Club

A World of Warcraft retail pet battle journal for collections, teams, targets, and leveling — with battle UI polish and optional Rematch / Pet Battle Scripts hooks.

**Author:** Logandros, with help from Cursor  
**Version:** 1.0.0

## Features

### Journal
- **Pets** — browse and filter your collection with type chart awareness.
- **Teams** — build, group, note, and load teams; multiple teams can share one target.
- **Targets** — link teams to trainers/NPCs; preferred team loads first, then the next healthy team if pets on the preferred one are hurt or dead (classic Growing Ectoplasm 1 → 2 style).
- **Queue** — leveling queue with sort options, living/full-health preference, and an optional toast when a leveling pet is slotted.

### Target interact & chrome
- Hard-target an NPC with saved teams to prompt, open Targets, or autoload (configurable).
- Heal / Bandage / Safari Hat strip, with Safari reminder when a loaded target team can still level.
- Injured-team warning on target when Revive/bandages matter (skips mid-run noise when you can’t heal).

### Battle UI
- Larger ability icons with centered cooldown turn counts (hotkeys stay in the corner).
- Pet switcher cards show ability icons and strong/weak arrows vs the active enemy.
- Optional enemy ability bar; Notes and Battle Data on the battle bar (Notes movable).
- Autobattle keybind (`+`) when Rematch isn’t owning it; Autobattle itself stays with Pet Battle Scripts.

### Squirt & bonus dates
Toolbar calendar for NA pet-battle bonus windows:
- **Squirt** — garrison Menagerie trainer rotation (~every 15 days).
- **Pet Battle Bonus** — Sign of the Critter weeks.
- **Super Squirt** — days that land on both.

Schedules follow Squirt Calendar / Wowhead-style NA lists and extend forward from the seeded year.

### Rematch & scripts
- Import Rematch teams, groups, and leveling queue (with name-conflict and target-preference prompts).
- Autobattle scripts live in [Pet Battle Scripts](https://www.curseforge.com/wow/addons/tdbattlepetscript); Fight Club copies Rematch-plugin scripts onto matching teams when PBS is loaded (or via **Import → Import Scripts from Rematch**).

Optional deps: [Rematch](https://www.curseforge.com/wow/addons/rematch), [tdBattlePetScript](https://www.curseforge.com/wow/addons/tdbattlepetscript).

## Install

Copy this folder to `_retail_/Interface/AddOns/FightClub`, or:

```bash
git clone https://github.com/Logandros/FightClub.git "FightClub"
```

into your `Interface/AddOns` directory.

## Slash

| Command | Action |
|--------|--------|
| `/fc` or `/fightclub` | Open the journal |
| `/fc pets\|teams\|targets\|queue\|options` | Jump to a panel |
| `/fc import` / `/fc rematch` | Rematch import helpers |
| `/fc import scripts` | Sync Autobattle scripts from PBS/Rematch |

See `/fc` chat output for the full list.
