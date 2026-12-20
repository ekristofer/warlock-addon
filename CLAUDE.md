# CLAUDE.md

Shardkeeper is a warlock addon for **WoW Forever** (soul shard orb, loose-shard limit, one-click delete). It follows the same way of working as Telegnome (`ekristofer/telegnome-addon`).

## Standing rules from Kristofer

- **Never start coding without Kristofer saying ok.** Plan, ask and propose first; write or change code only after an explicit go-ahead.
- **Ask about anything unclear before coding.** Questions go through the coordinator (the project chat), not as guesses in code. If something has to be guessed anyway, say so in the PR.

## Build, run, test

- No build step: the addon is plain Lua plus a TOC. To try it in game, copy the `Shardkeeper` folder to `World of Warcraft/_forever_/Interface/AddOns/` and `/reload`.
- Tests: `pip install lupa`, then `python3 tests/run_tests.py` (add a word to run only matching files, `-v` to list passing tests). Exit code 1 means a failure. Run them before every PR.
- The tests run on Lua 5.4; the game runs Lua 5.1. Avoid 5.2+ features (`goto`, integer division `//`, `utf8`, bit operators).

## Code layout

```
Shardkeeper/            the addon; the only folder that ships
  Shardkeeper.toc       load order, version, saved variables
  Core/                 settings, events, slash command (/sk), shard logic
  UI/                   frames and widgets (the orb)
  Features/             larger features, when they come (as in Telegnome)
tests/                  never shipped
  wow_mock.lua          stand-in for the WoW client
  testlib.lua           test, check, eq and helpers
  run_tests.py          loads the mock, then the addon in TOC order, then each test_*.lua
  test_*.lua            one file per area; list new files in tests/README.md
docs/                   outline and setup notes (docs/OUTLINE.md is the plan)
design/                 mockups
```

New Lua files must be added to the TOC, in load order, with backslash paths (`Core\Core.lua`) under a `#` heading.

## Conventions

- TOC `## Interface: 16001` (WoW Forever, same as Telegnome). `## Version:` in the TOC is the one place the version lives.
- Releases: tag `vX.Y.Z` (or `vX.Y.Z-beta1`) matching the TOC version exactly; the release workflow zips only `Shardkeeper/`.
- `CHANGELOG.md`, newest first: `## X.Y.Z`, then short area headings with full-sentence bullets written from the player's side, and a `Development` section for tests and tooling (with the test count).
- Work on a branch and open a PR; never push to `main` and don't merge your own PR. Every PR body starts with the attribution lines, including the `_Requested by **Kristofer** ..._` line.
- Never copy Telegnome game code; only its setup and conventions are shared.
- More detail: `docs/SETUP.md`.
