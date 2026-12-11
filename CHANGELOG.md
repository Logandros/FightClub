# Fight Club Pets 1.1.0

In-game addon: **Fight Club** (`FightClub`, `/fc`).

## Highlights

Major UI polish pass over the 1.0.0 baseline: Pets three-pane journal, ink-sketch chrome, Current Team loadout plates, Options parchment, and Safari Hat worn feedback.

### Pets journal
- **Three panes** left-to-right: Pets | Current Team | Queue (no standalone Queue tab)
- Pane widths locked at **280** each; frame **864×624**
- Species-row **family-color glow**, round level badges, outlined gold breed overlay
- Filter flyouts; **Hide Duplicates** (species dedupe) under Battle Pets Only
- Centered Pets status line with quiet ink cream/gold outline typography

### Current Team & Target
- Blizzard-style team slots: HP current/max + bar, XP under 25, abilities + dropdown, per-slot 3D model
- Quiet family-color wash on slots; breed letters top-right
- **Blue leveling arrow** (`levelingstat.blp`) left of breed when pet level is 1–24
- Target pane: family wash, species silhouette behind the 3D model, click name/model for pet card
- Pet card flags row shows **expansion name** right-aligned when known

### Options & Safari Hat
- Options tab: parchment background, dark ink body text, ASCII help strings
- Readable Options headers (plain GameFont, no outline blob)
- Safari Hat chrome: **pulsating wash** when owned but not worn; when worn, pulse stops and a **red brush down-arrow** overlay appears centered (~1.44× icon / ~3× the prior small mark)

### Media cleanup
- Runtime media trimmed to textures/sounds the addon actually loads
- Removed unused CurseForge-only icon PNG duplicates from the addon package (`icon.png` / `icon64.png` / `icon128.png`); in-game icon remains `media/icon.tga`

### Still included
- Teams, targets, Rematch import, leveling queue, battle UI, Squirt/Battle Dates, PBS Autobattle hooks
