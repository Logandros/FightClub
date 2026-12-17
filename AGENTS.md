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
