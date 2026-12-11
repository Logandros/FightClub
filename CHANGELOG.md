# Fight Club Pets 1.1.1

In-game addon: **Fight Club** (`FightClub`, `/fc`). CurseForge display name: **Fight Club Pets**.

## Highlights

Quality-of-life and polish on top of 1.1.0: Import/Export dialogs, Target Interact (including mouseover Autoload), Autoload success sound, combat-safe journal sizing, Auto button hotkey, and Safari worn arrow size.

### Import & Export
- **Import Teams** dialog: solid opaque ink-sketch chrome (not translucent glass); renamed from Paste Rematch / Xu-Fu; group picker (default Ungrouped)
- **Save Team As** stacks correctly above other frames; paste well focuses for paste
- Separate **Import** and **Export** dialogs; Export is **teams-only** (no Export Queue)

### Options & Target Interact
- Options uses the same recessed InsetFrame well as Teams/Targets (parchment removed)
- Rematch-related Options copy trimmed
- Target Interact: **Click** and **Mouseover** on one row, mutually exclusive (Click defaults to Prompt; Mouseover defaults to None)
- Mouseover Autoload / Prompt / Window (Rematch-like); re-prompt after decline when hovering a different trainer then returning
- **Autoload sound** dropdown (None + Whoosh…Beep pack, alphabetized A–Z); plays only after a successful preferred-team Autoload; selection previews the sound

### Journal & battle UI
- CollectionsJournal width/height restore deferred in combat (avoids `ADDON_ACTION_BLOCKED` on `SetWidth`)
- Autobattle button label → **Auto**; hotkey gold, positioned `TOPLEFT (12, -5)` clear of the + and label
- Safari Hat worn red down-arrow fixed at **30×30**

### Still included
- Everything from 1.1.0: Pets three-pane journal, teams/targets, Rematch import, leveling queue, battle UI, Squirt/Battle Dates, PBS Autobattle hooks
