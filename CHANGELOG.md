Fight Club Pets (unreleased)

- The Safari Hat reminder and the toolbar hat's pulse now only come up when a pet can gain XP: a pet below 25 on the team or in your battle slots, or a pet in your leveling queue for a leveling slot. Before, the toolbar hat pulsed whenever you weren't wearing it, and an empty leveling slot counted as a pet to level. `/fc trace` now notes the hat decision after each team load.
- **Lock the leveling pet**: right-click a pet in the leveling queue and choose **Lock as Leveling Pet**. It keeps the first leveling slot, whatever the sort order or leveling preferences say, until it reaches level 25. A lock icon marks it in the queue.
- **Targets search**: a search box above the Targets list finds trainers by name, zone or one of their pets.
- **More sorting on the Pets tab**: sort by Teams, Expansion or Breed, and add a second and third sort level under **Then By** in the Sort menu.
- **Notes when a battle starts**: turn on **Open team notes when a trainer battle starts** in Options → Battle, and the loaded team's notes open by themselves in trainer battles.
- **PvE and PvP win records**: battles are now counted separately against trainers and wild pets (PvE) and against other players (PvP). Hover a team for both records. **Sort → Win Rates Count** chooses which one the Teams list shows. Battles fought before this update only count toward the overall record.
- **Sort teams**: the **Sort** button next to the Teams search orders each group by name, win rate, battles fought, last changed or last loaded.
- **Import preview**: **Preview** in the Import dialog lists every team in the paste with its pets, whether it's new or already saved, and how many pets you're missing. Click a pet you don't own to save one of yours in its place (the closest matches are listed, as in Check Pets), or click **Fill Missing** to swap in the closest pet for every missing one. Tick only the teams you want and click **Import**, or tick one and click **Load Without Saving** to try it without adding it to your teams.
- **Explode damage**: in battle, Explode's ability button shows roughly how much damage it will do to the enemy pet (40% of your pet's max health, with family strengths and the Magic damage cap), green when it's enough to kill. Buffs, debuffs and weather aren't counted. Turn it off in Options → Battle.
- **Collection statistics**: the **Stats** button on the Pets tab (or `/fc stats`) shows how many species you've collected by family, source and expansion, with level 25 and rare counts, and your pets by breed.
- Saving a team in the team editor no longer clears its battle times.
- **/fc trace** opens a copyable log of recent team loads, target prompts and leveling picks, with your settings at the top. Paste it into a bug report to show why a team did or didn't load. `/fc trace clear` empties it.

Fight Club Pets 1.4.0

- **Battle bar, right side**: a strip right of Auto, matching the Notes and timer strip on the left, shows your Autobattle key and how many pets are left in your leveling queue. Click the key to change it (right-click clears it). Hover the queue count for the next few pets, or click it to open the queue. The Auto button now just says Auto, without the key and the +.
- The injury reminder now also comes up after you quit or forfeit a battle. The health a forfeit costs reaches the game a moment after the battle closes, so Fight Club now keeps checking for a few seconds instead of once.
- Importing teams with Pet Battle Scripts now gives every team its own script. Before, a new team could keep a script left behind by a deleted or cleared team, and pasted scripts lost their line breaks.
- Fixed heavy CPU use and a once-a-second stutter when Fight Club runs alongside another addon that scans the pet journal, such as ArkInventory. Fight Club now rescans your collection only when pets are added or removed, not every time the journal's filters change.

Fight Club Pets 1.3.0

- **Recovery row**: the injury reminder now shows your three battle pets with health bars, and dead pets are marked with a red glow and a skull. After Revive or a bandage goes off, both buttons rest for a moment so a quick second click can't spend another.
- **Update Team**: after loading a team, swapping a pet or changing an ability marks the team "(changed)" on the Pets tab, and **Update Team** saves your current pets and abilities over it. Leveling, random and ignored slots stay as they are.
- **Substitutes for missing pets**: loading a team with a pet you don't own now loads the closest pet you do own (same family, the same or similar abilities such as weather, stuns, heals or shields, and similar stats), says so in chat, and leaves the team unchanged. Check Pets lists the two closest for each missing pet. Turn it off in Options → Teams.
- The Notes window's close button no longer sits behind its scroll bar.
- The pet swap cards show the level badge in the top-left corner, so it no longer covers long pet names.
- **Search filters**: the Pets search box understands filters such as `level>20`, `level=10-15`, `hp>=1500`, `speed=250-300`, `breed=pp`, `quality=rare`, `family=beast` and `expansion=df`, and `ability=bleed` searches ability names and descriptions. Use `!=` for "not". Hover the search box for the list.
- **Stat preview** on the pet card: click (or scroll over) the level, quality or breed to see the pet's stats at any combination. Right-click steps back and Shift moves 5 levels. Abilities the shown level hasn't unlocked are greyed. Pets you don't own preview at Rare level 25.
- **Notes for one pet**: the pet card's Notes now has **This Pet** and **Species** tabs, so a single pet can have its own note alongside the species note. Has Notes counts either.
- **Check Pets**: the Import window and a team's right-click menu list what each team's pets need: pets you don't have, a different breed, abilities not unlocked yet, injuries and pets still leveling. Nothing is imported by checking.
- **Send Team**: send a team from its right-click menu to another Fight Club user, by character name or a Battle.net friend's BattleTag. They're asked before it's imported, and Check Pets opens if their pets need anything. Turn off receiving in Options → Teams.
- **XP bars in battle**: your pets below level 25 show a thin XP bar on the pet battle frame, bench pets included. Turn it off in Options → Battle.
- **Companion after loading** (Options → Teams): when a team loads, leave the summoned companion as the game sets it, bring back the one you had out, or dismiss it.
- **For addon authors**: `FightClubAPI` lets other addons listen for team loads, battle results, target changes and team edits, read teams and battle stats, and load a team. See `core/api.lua`.
- Targeting or hovering a trainer whose team is already loaded now shows the Safari Hat reminder when the team can level and you aren't wearing the hat (and the injury reminder when the team is hurt). Before, the hat reminder only came up when the team was loaded, so switching characters with the team still loaded skipped it.
- **Suggested team**: on the Targets tab, a trainer you have no team for shows a suggested team built from your own pets: for each of its pets, your best counter, with the abilities that hit it hardest. Hover a pet to see why it was picked (strong attacks, resisting the enemy's attacks, level, injuries). Click to load it, or right-click to save it as a team for that trainer. **Suggest Team** loads a suggestion for any trainer, even one you already have teams for. It's a quick estimate, not a battle simulation, so check it before tough fights.
- **Battle timer**: a stopwatch sits next to Pass during pet battles. It keeps counting through a `/reload` and stops when the battle ends. Click it to open Battle Data.
- **Battle times**: for a battle fought with a saved team, Fight Club records how long it took and the result, per team and per trainer. Hover a team for its last and average time, its five fastest wins and its recent results. The Targets tab shows each team's record and best time against that trainer. A chat line announces a new best time (Options → Teams). The win-record reset also clears times.
- The battle Notes button and the timer now sit together beside Pass, styled like the Pass and Auto buttons. The separate Battle Data icon is gone; the timer opens Battle Data instead.
- **Teams search**: a search box above the Teams list finds teams by name, notes or pet names, including teams in collapsed groups.
- **Teams for your target**: targeting a trainer with saved teams shows just those teams (linked to it or named after it). Click the "Teams for …" header to show everything until the target changes. Turn it off in Options → Teams.
- **Export** a single team or group from its right-click menu, and the leveling queue from the Queue menu.
- Deleting a team now asks first. **Ask before deleting teams or caging pets** (Options → Teams) turns off that question and the cage question. Releasing a pet always asks.
- The four reminder options in Options → Extras are now two: **Remind me about injured pets** (after a battle, and when you target a trainer whose loaded team is hurt) and **Remind me to wear the Safari Hat**. Both use the same reminder window with Revive, Bandage and Safari Hat buttons; the separate "Pets Injured" window is gone. Turning off an old injury option or the popup switch carries over.
- **Pet tags**: right-click a pet → Tag to mark it with one of eight marker icons, shown on its row.
- **Hide pets**: right-click → Hide This Pet (or Hide This Species for pets you don't own). Filters → Show Hidden Pets brings them back, dimmed.
- New Pets filters: **Expansion**, **Breed**, **Tags**, and **Other** (In a Team, Not in a Team, Has Notes, Tradable, Not Tradable, Two or More Copies, Species Has No Level 25, Found in Current Zone).

- **Minimap button** (Options → Extras → Show minimap button): left-click opens or closes Fight Club, right-click opens Options, drag to move it around the minimap.

- **Leveling preferences**: set a minimum and maximum level and health, an expected damage type, and "allow any Magic or Mechanical pet" for which queued pets may fill a leveling slot. Set them as defaults (Queue menu → Leveling Preferences), per group, or per team (right-click menus on the Teams tab). Team overrides group, group overrides default. Queued pets that don't qualify are greyed out and only used when no queued pet qualifies. Pause them from the Queue menu. Rematch team, group and default preferences come over on import.
- **Load the healthiest copy of each pet** (Options → Teams): when a team loads, an injured pet is swapped for a healthier copy of the same pet, optionally any breed, and optionally again after battles and heals.
- **Win/loss records**: Fight Club counts wins, losses and draws for the loaded team and shows the win rate on each team row, with the full record on hover. Right-click a team to reset it. The Rematch import has an "Import win/loss records" checkbox, and if Fight Club has no records yet but Rematch does, it offers to copy them (also under Teams → Import… → Import Win Records from Rematch).
- **Breeds in battle**: hovering a pet in a pet battle shows its breed, the breeds of that pet you own, and each possible breed's stats at level 25.
- **Smarter Random slots** (Options → Teams): Random slots prefer level 25, higher-quality pets that counter the linked trainer's pets, with Strict / Normal / Lenient rules about injured pets and pets used in other teams, an option to favour pets with more counter attacks, and an option to randomize abilities.

- Clicking the new-pet toast (or a battle pet link's "view in journal") while Fight Club replaces the pet journal now opens the Pets tab scrolled to that pet, with it selected and its pet card open. If a search or filter was hiding the pet, filters reset and the search shows that pet's species.
- The selected pet in the Pets list and the Queue now has a thin gold frame around its name bar, so it's easier to spot.

Fight Club Pets 1.2.0

- Releases now come as a `FightClub-<version>.zip` on the GitHub Releases page. It contains a `FightClub` folder that extracts straight into `Interface\AddOns`.
- Options has a **Leveling Queue** section. **Add new pets to the leveling queue** (off by default) queues pets you catch, learn, or uncage when they can battle and are under level 25, and says so in chat. **Skip if one is at 25 or queued** leaves the pet out when that species already has a level 25 or is already in the queue. **Minimum quality** (Any, Common or better, Uncommon or better, Rare) sets the lowest quality that gets added. **Show leveling-pet toast** moved here from Extras.
- The Options page uses two columns (Battle and Leveling Queue on the left, Extras on the right), so all options fit without scrolling. Target Interact's Click, Mouseover, and Autoload sound share one row, and the Autoload sound help text is gone.
- Pets tab right-click menu adds **Rename**, **Release**, and **Put in Cage**, each with a confirmation. Release and Put in Cage only appear for pets that allow them, and are greyed out while the pet is in a battle slot, during a pet battle, or (for caging) while it is injured.
- Breeds are back on the Pets list, Queue list, pet card, and Current Team slots. Breed lookup used to borrow Rematch's breed engine (`BPBID_Internal`), so breeds went blank on any character with Rematch disabled. Fight Club now ships its own copy of the BattlePetBreedID data and calculator (`collection/breedData.lua`, `collection/breed.lua`). Flying pets no longer get the in-battle speed adjustment applied to journal stats.
- Pets list: pets in the leveling queue show the blue leveling arrow next to the breed, and it updates as pets are added to or removed from the queue.
- Options: separate **Use 3D models for Switch Pet** toggle (default off). Journal/team/target 3D still follows **Use 3D models**. When Switch Pet 3D is on, battle swap shows clipped Blizzard models in the card header; when off, swap uses 2D portraits only.

Fight Club Pets 1.1.4

- Fix retail raid marker on target: stop re-running target resolution on every mouseover while a unit is targeted (was tainting Blizzard's SetRaidTarget menu).
- Retail secure execution: addon Lua must not call `SetRaidTarget` from Target Interact or other automated paths (use player-initiated `/tm` via secure buttons if marking is needed).
- CI check blocks `SetRaidTarget` / related raid-marker APIs from shipping Lua.

Fight Club Pets 1.1.3

Injury and Safari Hat reminders now appear on a standalone popup with heal, bandage, and hat actions, and the journal stays closed unless it was already open. The earlier Pets-tab reminder change is included as well, and the later popup is the behavior those reminders use. Mouseover autoload shows the trainer under the cursor while nothing is targeted, and Current Team health bars refresh from the journal and paint their fills after that load. Safari Hat reminders stay quiet when the toy is not owned, and a worn hat is recognized without waiting for toy item data.

Family icons are clearer square emblems. Aquatic and Dragonkin icons sit slightly lower, and Critter sits a little lower, with the shift scaled to the size of each icon. The circular glow around family icons on the Pets and Queue lists is gone. The pet card lays abilities out three across in two rows, leaves the family icons off that ability list, and shows a learn level as a number in parentheses. Options has a Use 3D models checkbox, checked by default. Turning it off shows 2D portraits on the pet card, the Pets target, Current Team slots, and Targets detail, and a trainer target uses the trainer portrait when one is available. The Options help paragraphs are removed, and the remaining controls close up the space.

Options labels now read Show quick access toolbar, Show injury reminder after battle, Remind me to equip the Safari Hat, Show hat and injury reminder popup, and Warn when targeting an injured loaded team. Show hat and injury reminder popup is checked by default. Unchecking it stops the reminder popup, and the journal is not opened in its place.

Battle Dates follow the game region. Region 1 keeps the North American Squirt, Super Squirt, and Pet Battle Bonus dates. Region 3 uses the European dates. Other regions, and a failed region lookup, say that dates are unavailable for this region and skip the login notices.

After a team import, owned battle-capable pets under level 25 from the imported teams are added to the leveling queue. The Import Teams dialog has a checkbox labeled Add pets under level 25 to the leveling queue, checked each time the dialog opens. Unchecking it skips that add for the import. Pets already on the queue stay where they are. Import from Rematch also queues those under-25 pets from the teams it imported, without adding a pet twice. The group picker still defaults to Ungrouped, and New Group can create a group and use it as the import destination.
