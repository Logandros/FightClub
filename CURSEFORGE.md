# CurseForge project draft (Fight Club 1.0.0)

Paste these into **Create Project** on CurseForge (WoW → Addons). Upload a zip of the `FightClub` folder (include `FightClub.toc` at the zip root as `FightClub/FightClub.toc`).

## Project fields

| Field | Value |
|--------|--------|
| **Name** | Fight Club |
| **Slug** | fight-club (or curseforge suggestion) |
| **Game** | World of Warcraft |
| **Category** | Addons → **Pet Battles** (also: Miscellaneous if needed) |
| **Summary** | Pet journal for teams, targets, leveling queue, Squirt dates, and battle UI — with Rematch import and PBS Autobattle. |
| **Website / Source** | https://github.com/Logandros/FightClub |
| **Issue tracker** | https://github.com/Logandros/FightClub/issues |
| **License** | All Rights Reserved (or your preferred license) |
| **Authors** | Logandros (primary). Credit in description: with help from Cursor. |
| **Logo** | `media/icon128.png` or `media/icon.png` |
| **Game versions** | Retail (match TOC Interface: 12.0.x / current) |
| **Release type** | Release · **File name** e.g. `FightClub-1.0.0.zip` |

## Description (paste)

```html
<p><b>Fight Club</b> is a retail pet journal alternative for managing battle pet teams, targets, and leveling — with battle UI polish, Squirt/bonus date tracking, and optional Rematch / Pet Battle Scripts integration.</p>

<p><b>Author:</b> Logandros, with help from Cursor<br/>
<b>Version:</b> 1.0.0<br/>
<b>Source:</b> <a href="https://github.com/Logandros/FightClub">github.com/Logandros/FightClub</a></p>

<h3>Features</h3>
<ul>
<li><b>Teams &amp; targets</b> — Save loadouts, organize groups, link teams to trainers. Multiple teams per target: preferred loads first; next healthy team if pets are hurt or dead.</li>
<li><b>Pets</b> — Collection filters, type / Strong Vs / Tough Vs style filtering, pet cards, drag-to-slot loadouts, favorites and queue from menus.</li>
<li><b>Leveling queue</b> — Queue pets to level into designated slots; sort / prefer living &amp; full health; optional toast when a leveling pet is slotted.</li>
<li><b>Target interact</b> — Prompt, open Targets, or autoload on hard-target. Heal / Bandage / Safari strip, Safari reminder, injured-team warning.</li>
<li><b>Battle Dates</b> — Toolbar calendar for NA <b>Squirt</b>, <b>Super Squirt</b>, and <b>Pet Battle Bonus</b> (Sign of the Critter) windows, with optional notifications.</li>
<li><b>In battle</b> — Larger ability icons with centered cooldown turn counts; switcher abilities + strong/weak arrows; optional enemy ability bar; Notes and Battle Data; Autobattle keybind when Rematch isn’t owning it.</li>
<li><b>Rematch import</b> — Import teams, groups, and leveling queue (name + target preference prompts). Autobattle scripts stay in Pet Battle Scripts and sync onto Fight Club teams when PBS is loaded.</li>
</ul>

<h3>How to use</h3>
<ol>
<li>Install to <code>_retail_/Interface/AddOns/FightClub</code> and enable the addon.</li>
<li>Open with <code>/fc</code>. Optionally check <b>Fight Club</b> on the Collections journal footer to replace the default pet journal.</li>
<li>Build or import teams, link them on <b>Targets</b>, fill the <b>Queue</b>.</li>
<li>Set <b>Options → Target Interact</b> to Prompt or Autoload if desired.</li>
<li>Use the toolbar calendar for Squirt / bonus dates.</li>
</ol>

<p>Optional dependencies: <a href="https://www.curseforge.com/wow/addons/rematch">Rematch</a>, <a href="https://www.curseforge.com/wow/addons/tdbattlepetscript">Pet Battle Scripts (tdBattlePetScript)</a>. If both Rematch and Fight Club are set to autoload/prompt on target, disable one side’s interact options so they don’t race.</p>

<h3>Slash</h3>
<p><code>/fc</code> or <code>/fightclub</code> — open journal. Also: <code>/fc pets|teams|targets|queue|options</code>, <code>/fc import</code>, <code>/fc import scripts</code>, and more (see in-game <code>/fc</code> help).</p>

<p>Feedback and bugs: GitHub Issues or comments here. More UI polish and features are planned after this 1.0.0 baseline.</p>
```

## Zip checklist

1. From the AddOns folder, zip the `FightClub` directory (not loose files).
2. Confirm zip contains `FightClub/FightClub.toc`.
3. Do **not** include `.git`, `.cursor`, or `CURSEFORGE.md` if you prefer a clean user zip (optional; harmless if included).
4. Upload as **Release** for current retail game version.
5. After the project exists, link the GitHub repo in project settings.

## Note

CurseForge project creation and file upload must be done in the browser while logged in as **Logandros**. This file is the paste-ready content for that first submission.
