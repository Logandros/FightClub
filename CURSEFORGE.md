# CurseForge project draft (Fight Club Pets 1.1.3)

Paste these into **Create Project** on CurseForge (WoW → Addons). Upload a zip of the `FightClub` folder (include `FightClub.toc` at the zip root as `FightClub/FightClub.toc`).

In-game name stays **Fight Club**; CurseForge listing name is **Fight Club Pets** because bare “Fight Club” is taken by an empty betting project.

## Project fields

| Field | Value |
|--------|--------|
| **Name** | Fight Club Pets |
| **Slug** | fight-club-pets (or CurseForge suggestion) |
| **Game** | World of Warcraft |
| **Category** | Addons → **Pet Battles** (also: Miscellaneous if needed) |
| **Summary** | Pet journal for teams, targets, leveling queue, Squirt dates, and battle UI — with Rematch import and PBS Autobattle. |
| **Website / Source** | https://github.com/Logandros/FightClubPets |
| **Issue tracker** | https://github.com/Logandros/FightClubPets/issues |
| **License** | All Rights Reserved (or your preferred license) |
| **Authors** | Logandros (primary). Credit in description: with help from Cursor. |
| **Logo** | Upload from `media/icon.tga` (or export a PNG for the project page) |
| **Game versions** | Retail (match TOC Interface: 12.0.x / current) |
| **Release type** | Release · **File name** e.g. `FightClub-1.1.3.zip` |

## Description (Markdown — paste in Markdown mode)

```markdown
**Fight Club Pets** (in-game: **Fight Club**) is a retail pet journal alternative for managing battle pet teams, targets, and leveling — with battle UI polish, Squirt/bonus date tracking, and optional Rematch / Pet Battle Scripts integration.

**Author:** Logandros, with help from Cursor  
**Version:** 1.1.3  
**Source:** https://github.com/Logandros/FightClubPets

**UI polish is a main focus right now.** **1.1.2** builds on the ink-sketch Pets three-pane layout with Import/Export polish, Target Interact mouseover Autoload, Autoload success sound, combat-safe journal sizing, Auto button hotkey, and Safari worn arrow at 30×30 — fully usable for teams, targets, queue, import, and battles. Expect more visual refinements; feedback on what feels rough is welcome.

### Features

- **Teams & targets** — Save loadouts, organize groups, link teams to trainers. Multiple teams per target: preferred loads first; next healthy team if pets are hurt or dead.
- **Pets** — Collection filters, type / Strong Vs / Tough Vs style filtering, pet cards, drag-to-slot loadouts, favorites and queue from menus.
- **Leveling queue** — Queue pets to level into designated slots; sort / Active Sort / Rares First / Fill Queue; optional toast when a leveling pet is slotted.
- **Target interact** — Prompt, open Targets, or autoload on hard-target. Heal / Bandage / Safari strip, Safari reminder, injured-team warning.
- **Battle Dates** — Toolbar calendar for **Squirt**, **Super Squirt**, and **Pet Battle Bonus** (Sign of the Critter) windows, using NA dates on region 1 and EU dates on region 3, with optional notifications.
- **In battle** — Larger ability icons with centered cooldown turn counts; switcher abilities + strong/weak arrows; optional enemy ability bar; Notes and Battle Data; Autobattle keybind when Rematch isn’t owning it.
- **Rematch import** — Import teams, groups, and leveling queue. Autobattle scripts stay in Pet Battle Scripts and sync onto Fight Club teams when PBS is loaded.

### How to use

1. Install to `_retail_/Interface/AddOns/FightClub` and enable the addon.
2. Open with `/fc`. Optionally check **Fight Club** on the Collections journal footer to replace the default pet journal.
3. Build or import teams, link them on **Targets**, fill the **Queue** on the Pets tab (right pane).
4. Set **Options → Target Interact** to Prompt or Autoload if desired.
5. Use the toolbar calendar for Squirt / bonus dates.

Optional dependencies: [Rematch](https://www.curseforge.com/wow/addons/rematch), [Pet Battle Scripts](https://www.curseforge.com/wow/addons/tdbattlepetscript). If both addons autoload/prompt on target, disable one side’s interact options so they don’t race.

`/fc` or `/fightclub` opens the journal. See in-game `/fc` help for more commands.

### FAQ

**Can I uninstall Rematch?**  
Yes — once you’re sure your teams and leveling queue are in Fight Club. Keep Rematch installed only while you import and visually compare. After you’ve settled on Fight Club, they aren’t meant to run side by side.

Feedback: [GitHub Issues](https://github.com/Logandros/FightClubPets/issues) or comments here.
```

## Zip checklist

1. From the AddOns folder, zip the `FightClub` directory (not loose files).
2. Confirm zip contains `FightClub/FightClub.toc`.
3. Do **not** include `.git` or `.cursor` in the user zip.
4. Upload as **Release** for current retail game version.
5. After the project exists, link the GitHub repo in project settings.
