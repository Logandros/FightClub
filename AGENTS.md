# Instructions for AI coding agents

These rules apply to every agent working on Fight Club (Cursor local or cloud agents, Claude Code, or any other tool).

## One source of truth

- `main` on GitHub is the only official version of Fight Club.
- The maintainer's installed addon folder is itself a git clone of this repo. What is in that folder is what has been tested in game.
- The installed folder and `main` must always end up identical. Never leave work only in the installed folder, and never leave merged work on GitHub that the installed folder does not have.

## Before starting any work

1. Run `git fetch` and `git status`.
2. If the working tree has uncommitted changes you did not make, stop and ask the maintainer before touching them. They may be untested or unpushed work.
3. If the branch is behind `origin/main`, pull first.
4. Do not run a local agent and a cloud agent on the same feature at the same time. That is how two different versions of one feature ended up on two different paths once already.

## Finishing a change

1. Work on a short-lived branch off `main` (for example `cursor/<topic>` or `claude/<topic>`).
2. Wait until the maintainer has confirmed the change in game before pushing.
3. Push, open a pull request, wait for the checks to pass, merge it, and delete the branch.
4. After the merge, pull `main` in the installed folder so it matches GitHub again.
5. Add a line to the `Fight Club Pets (unreleased)` section of `CHANGELOG.md` for user-visible changes.

## Privacy (public repository)

Never write personal information into code, comments, docs, commit messages, pull requests or branch names. That includes:

- real names (the public handle `Logandros` is fine as the author credit),
- local file paths or computer usernames,
- quotes or summaries of chat conversations with the maintainer,
- character names, account names or email addresses.

Comments explain the code only, not who asked for a change or where files live on someone's computer. Check the diff for these before every commit.

## Project notes

- Retail only. Do not call `SetRaidTarget`, `SetRaidTargetIcon` or `PlaceRaidMarker` from addon Lua; CI blocks it.
- Pet breeds come from Fight Club's own engine (`collection/breed.lua` with data in `collection/breedData.lua`). Do not reintroduce a dependency on Rematch or BattlePetBreedID globals (`BPBID_Internal`, `BPBID_Arrays`).
- Adding a new file to `FightClub.toc` requires a full game restart, not `/reload`. Tell the maintainer when that applies.

## Releases

- Releases are built by the BigWigs packager (`.github/workflows/release.yml`, configured by `.pkgmeta`). Pushing a tag that starts with `v` (for example `v1.2.1`) builds `FightClub-<tag>.zip` with a single top-level `FightClub` folder, attaches it to a GitHub Release, and uploads it to CurseForge (project ID in the `X-Curse-Project-ID` line of `FightClub.toc`, API key in the `CF_API_KEY` repository secret).
- Merging to `main` never publishes anything. Only a tag does. Do not create or push a release tag unless the maintainer asks for a release.
- Before tagging, on a branch merged through a pull request like any other change:
  - set `## Version:` in `FightClub.toc` to the new version (the packager does not change it), and the `**Version:**` lines in `README.md` and `CURSEFORGE.md`;
  - rename the `Fight Club Pets (unreleased)` heading in `CHANGELOG.md` to `Fight Club Pets <version>` and add a new empty unreleased heading above it. `CHANGELOG.md` becomes the release notes.
- Tag only from `main`, after the release commit is merged and the installed folder matches `main`. Then check the Release run on the Actions tab and the zip on the Releases page.
- After tagging, update the description in `CURSEFORGE.md` by the rules in its "Updating the description at a release" section, and give the maintainer the new text to paste on CurseForge.
- Files that should not ship to players (dev tools, agent docs, scripts) go in the `ignore` list in `.pkgmeta`. Do not change `package-as: FightClub`; players extract the zip straight into `Interface\AddOns`.

## Shared UI helpers

- Selected list rows: call `ns.panelSurface:SetRowSelected(row, selected)` (`ui/panelSurface.lua`). It draws the selected wash plus a thin gold frame around `row.Back`, under the round level badge. The Pets list and the Queue use it; new lists should too, so selection looks the same everywhere. Do not call `ApplyRowBackground(..., "selected")` directly for rows.
- Going to a pet: call `ns.panels.pets:ShowPetInList(petID)` (`panels/pets.lua`). It switches to the Pets tab, scrolls to the pet, selects it and opens its pet card, clearing filters that hide it. The `PetJournal_SelectPet` hook in `ui/journal.lua` uses it for the new-pet toast and battle pet links.
