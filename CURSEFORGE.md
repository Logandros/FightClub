# CurseForge project page (Fight Club Pets)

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
| **Website / Source** | https://github.com/Logandros/FightClub |
| **Issue tracker** | https://github.com/Logandros/FightClub/issues |
| **License** | All Rights Reserved (or your preferred license) |
| **Authors** | Logandros (primary). Credit in description: with help from Cursor. |
| **Logo** | Upload from `media/icon.tga` (or export a PNG for the project page) |
| **Game versions** | Retail (match TOC Interface: 12.0.x / current) |
| **Release type** | Release · **File name** e.g. `FightClub-1.1.3.zip` |

## Updating the description at a release

The page has two lists that do different jobs. **What's New** covers only the current release. **Features** describes the whole addon and stays the same size. At each release:

1. **Fold the old What's New into Features.** For each bullet, either work it into an existing Features line in a few words, or drop it (fixes, small tweaks, anything a player would find on their own).
2. **Keep Features within its limits:** at most 8 lines, each one to three short sentences. To add something, tighten or replace words; don't just append. A new line only comes from splitting one that got too long, or replaces a weaker one.
3. **Write the new What's New** from the release's CHANGELOG section: at most 10 bullets, one or two short sentences each, most interesting first.
4. **Update the version line.** Leave older release notes off the page; the CHANGELOG link covers them, and CurseForge shows each file's notes.

## Description (Markdown, paste in Markdown mode)

```markdown
**Fight Club Pets** (in-game: **Fight Club**) is a pet journal for retail WoW. It manages battle pet teams, trainers and leveling, adds to the pet battle screen, and tracks Squirt and pet battle bonus days. It can import from Rematch and works with Pet Battle Scripts.

**Author:** Logandros, with help from Cursor  
**Version:** 1.3.0  
**Source:** https://github.com/Logandros/FightClub

### What's New in 1.3.0

- **Suggested teams** - Fight Club builds a counter team from your own pets for any trainer, with the best abilities picked for you.
- **Battle timer and times** - A stopwatch on the battle bar, plus best, average and recent times for each team against each trainer.
- **Check Pets** - Before you import or load a team, see which pets you're missing, breed differences, abilities you haven't unlocked, and injuries.
- **Substitutes** - When a team uses a pet you don't have, the closest pet you own fills in.
- **Send Team** - Share a team with a friend by character name or BattleTag.
- **Update Team** - Changed a pet or ability after loading a team? Save it over the team in one click.
- **Smarter Pets search** - Type filters like `level>20`, `breed=pp` or `ability=weather`. There are also new Expansion, Breed and Tag filters, pet tags, and hiding pets.
- **Pet card stat preview** - See any pet's stats at any level, quality and breed. Pets can have their own notes too.
- **In battle** - XP bars for your leveling pets, a cleaner Notes and timer bar, and a recovery reminder that shows your pets' health.
- **Quality of life** - Team search, a Teams list that shows only your target's teams, team and group export, and a choice of what happens to your companion when a team loads.

Every change, release by release: [CHANGELOG](https://github.com/Logandros/FightClub/blob/main/CHANGELOG.md)

### Features

- **Teams and trainers** - Save teams in groups and link them to trainers. Target or hover a trainer to get a prompt, open its page, or autoload its team, with an optional sound. A trainer can have several teams: the preferred one loads first, or the next healthy one if pets are hurt.
- **Pets** - A three-panel journal with filters for family, strong and tough matchups, source, rarity and more. Detailed pet cards show breeds, with breed detection built in. Drag pets into your slots, manage them from their menu (rename, cage, release, favorite, queue), and pick 2D or 3D models.
- **Leveling queue** - Queue pets to level in chosen slots, picking healthy pets first, with an optional toast when one is slotted. Sort and fill the queue, add new pets automatically, and queue low-level pets when you import teams.
- **Reminders** - Revive, Bandage and Safari Hat buttons on the toolbar, and a reminder when your team is hurt or could use the hat.
- **In battle** - Larger ability icons with cooldown counts, strong and weak arrows on the pet switcher, an optional enemy ability bar, team notes, Battle Data and an Autobattle key.
- **Battle Dates** - A toolbar calendar for Squirt, Super Squirt and Pet Battle Bonus days (NA and EU), with optional alerts.
- **Import and export** - Import teams, groups and the leveling queue from Rematch, Xu-Fu or Fight Club strings. Pet Battle Scripts stay linked to your teams.

### How to use

1. Install to `_retail_/Interface/AddOns/FightClub` and enable the addon.
2. Open with `/fc`. Optionally check **Fight Club** on the Collections journal footer to replace the default pet journal.
3. Build or import teams, link them on **Targets**, and fill the **Queue** on the Pets tab (right pane).
4. Set **Options → Target Interact** to Prompt or Autoload if you like.
5. Use the toolbar calendar for Squirt and bonus dates.

Optional: [Rematch](https://www.curseforge.com/wow/addons/rematch) (for importing) and [Pet Battle Scripts](https://www.curseforge.com/wow/addons/tdbattlepetscript). If Rematch and Fight Club both autoload or prompt on target, turn off one of them so they don't race.

`/fc` or `/fightclub` opens the journal. Type `/fc help` in game for more commands.

### FAQ

**Can I uninstall Rematch?**  
Yes, once your teams and leveling queue are in Fight Club. Keep Rematch only while you import and compare; the two aren't meant to run side by side.

Feedback: [GitHub Issues](https://github.com/Logandros/FightClub/issues) or comments here.
```

## Zip checklist

1. From the AddOns folder, zip the `FightClub` directory (not loose files).
2. Confirm zip contains `FightClub/FightClub.toc`.
3. Do **not** include `.git` or `.cursor` in the user zip.
4. Upload as **Release** for current retail game version.
5. After the project exists, link the GitHub repo in project settings.
