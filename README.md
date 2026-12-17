# Fight Club

A World of Warcraft retail pet journal alternative for managing battle pet teams, targets, and leveling — with battle UI polish, Squirt/bonus date tracking, and optional Rematch / Pet Battle Scripts hooks.

Listed on CurseForge as **Fight Club Pets** (the name “Fight Club” alone was already taken). In-game the addon folder, title, and commands remain **Fight Club** / `/fc`.

**Author:** Logandros, with help from Cursor  
**Version:** 1.1.3  
**Repo:** https://github.com/Logandros/FightClubPets

Fight Club can replace the default pet journal (checkbox on the Collections footer) or run as its own window. Open it with `/fc`, a key binding, or the addon compartment button.

## Features

### Teams & targets
- Save loaded pets into teams and organize them into groups
- Link teams to targets so you can load the right lineup when you fight that NPC again
- Multiple teams per target: preferred team loads first; if pets on that team are hurt or dead, Fight Club offers the next healthy team (Growing Ectoplasm 1 → 2 style)
- Team notes for reminders; notes also appear during battles
- Leveling / random / ignored slot types when building teams
- Random Team helper for a quick counter-oriented loadout
- Import / export team strings; full Rematch teams + groups + queue import when Rematch data is available

### Pets
- Collection list with filters (type, rarity, source, level, favorites, and more)
- Type / Strong Vs / Tough Vs style filtering via the type chart
- Pet card for abilities, stats, and details
- Drag pets into loadout slots, favorites, summon, and queue from context menus

### Leveling queue
- Queue pets you want to level and slot them into leveling slots on saved teams
- Queue menu sorting, Active Sort, Rares First, and Fill Queue
- Optional toast when a leveling pet is promoted into your loadout
- Pets leave the flow as they finish leveling; fill and manage the queue from the Pets right pane (Queue)

### Target interact & toolbar
- On hard-target of an NPC with saved teams: do nothing, prompt to load, open Targets, or autoload (Options)
- Heal / Bandage / Safari Hat strip
- Safari Hat reminder after loading a target team that can still level
- Injured-team warning when the preferred team’s pets are hurt (stays quiet when you can’t heal — e.g. mid-instance)

### Battle Dates (Squirt calendar)
Toolbar calendar for pet-battle bonus windows, chosen from the game region:
- **Squirt** — garrison Menagerie trainer rotation (~every 15 days)
- **Pet Battle Bonus** — Sign of the Critter weeks
- **Super Squirt** — days that land on both

Region 1 uses the NA lists. Region 3 uses the EU lists. Other regions, and a failed region lookup, show that dates are unavailable for this region. Optional login/day notifications per event type. Schedules extend forward from the seeded year.

### In battle
- Larger ability icons with centered cooldown turn counts (hotkeys stay in the corner)
- Pet switcher cards show ability icons and strong/weak arrows vs the active enemy
- Optional enemy ability bar (Shift-drag to move)
- Notes and Battle Data on the battle bar (Notes are movable; Battle Data is a copyable round/team snapshot)
- Autobattle keybind (`+`) when Rematch isn’t owning it — Autobattle itself stays with [Pet Battle Scripts](https://www.curseforge.com/wow/addons/tdbattlepetscript)

### Rematch & scripts
- Prompt to import Rematch teams, groups, and leveling queue when both addons are loaded
- Conflict prompts for duplicate team names and target preferences
- Autobattle scripts live in PBS; Fight Club copies Rematch-plugin scripts onto matching teams when PBS is loaded, or via **Import > Import Scripts from Rematch**

Optional deps: [Rematch](https://www.curseforge.com/wow/addons/rematch), [tdBattlePetScript](https://www.curseforge.com/wow/addons/tdbattlepetscript). Disable Rematch’s target interact while testing Fight Club’s, or they will race.

## How to use

1. Install into `_retail_/Interface/AddOns/FightClub` and enable the addon.
2. Open with `/fc` (or `/fightclub`). Optionally check **Fight Club** on the Collections journal footer to replace the default pet journal.
3. Build or import teams, link them on the **Targets** tab, and fill the **Queue** (Pets right pane) with pets to level.
4. Set **Options → Target Interact** to Prompt or Autoload if you want loadouts when you click a trainer.
5. Click the toolbar calendar for Squirt / Super Squirt / Pet Battle Bonus dates.

### Panels

| Tab | Purpose |
|-----|---------|
| **Pets** | Collection, filters, loadout, current team, leveling queue (three panes) |
| **Teams** | Saved teams and groups |
| **Targets** | Notable/trainer NPCs and linked teams |
| **Options** | Interact mode, battle extras, Safari / injured / toast toggles |

Tooltips cover a lot of the UI — poke around the Filter, Sort, Teams, and Pets → Queue menus.

## Install

Download the latest `FightClub-<version>.zip` from the [Releases page](https://github.com/Logandros/FightClub/releases/latest) and extract it into `World of Warcraft\_retail_\Interface\AddOns\`. The zip already contains a `FightClub` folder with the right name.

Don't use **Code → Download ZIP**. That zip's folder is named `FightClub-main`, and WoW won't load the addon from a folder with that name.

Or clone it with git:

```bash
git clone https://github.com/Logandros/FightClubPets.git "FightClub"
```

Place the `FightClub` folder in `World of Warcraft\_retail_\Interface\AddOns\`.

## Slash & bindings

| Command | Action |
|--------|--------|
| `/fc` or `/fightclub` | Open the journal |
| `/fc pets\|teams\|targets\|queue\|options` | Jump to a panel |
| `/fc minimize` | Minimize the window |
| `/fc import` / `/fc rematch` | Rematch import helpers |
| `/fc import scripts` | Sync Autobattle scripts from PBS/Rematch |
| `/fc battledata` | Battle data utilities |
| Key Binding → Fight Club | Toggle Fight Club |

See `/fc` chat output for the full list (including clear/import test helpers).

## FAQ

### Can I uninstall Rematch?

Yes — once you’re sure your teams and leveling queue are in Fight Club. Keep Rematch installed only while you import and visually compare. After you’ve settled on Fight Club, they aren’t meant to run side by side.

## Feedback

Suggestions, bugs, and ideas welcome on [GitHub Issues](https://github.com/Logandros/FightClubPets/issues) or the CurseForge comments once the project is live.
