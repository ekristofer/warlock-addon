# Setup and conventions

Shardkeeper follows the same basic setup as Telegnome (ekristofer/telegnome-addon). This page records those conventions so they can be looked up here without opening the other repo. Only the setup is shared; no Telegnome game code is copied.

## Game client

- Client: **WoW Forever**, Interface **16001** (confirmed by Kristofer, 2026-12-20). Telegnome's TOC uses the same number.
- Earlier builds guessed 20505 (TBC Classic); that was wrong.
- The tests run on Lua 5.4 while the game runs Lua 5.1, so a few game limits don't show up in tests.
- Installing a build: delete the old `Shardkeeper` folder, copy the new one into `_forever_/Interface/AddOns/` and restart the game (or log out to the character screen). `/reload` does not read new or removed files, so it is only enough for edits inside existing files.
- `GetSpellInfo` is nil on this client. Spell, buff and item lookups go through `Shardkeeper/Core/Compat.lua`. The full list of what we learned in game is in `CLAUDE.md` under "WoW Forever client notes".

## TOC

File `Shardkeeper/Shardkeeper.toc`, same field order as Telegnome:

```
## Interface: 16001
## Title: Shardkeeper
## Notes: <one sentence>
## Author: Kristofer
## Version: 0.1.0
## Category: Class
## SavedVariablesPerCharacter: ShardkeeperCharDB
```

- Files are listed in load order with backslash paths (`Core\Core.lua`), grouped under `#` comment headings.
- `## Version:` is the single source of the version number; the release tag must match it (see Releases).
- Telegnome also sets `## IconTexture:` (points at `Media\Icon`) and `## AddonCompartmentFunc:`; add these when Shardkeeper gets an icon and a minimap/compartment entry (build 0.5).

## Folder layout

```
Shardkeeper/          the addon itself: the only folder that ships
  Shardkeeper.toc
  Core/               data, events, slash command
  UI/                 frames and widgets
  Features/           larger features (Telegnome uses this; add when needed)
  Media/              .tga textures (Telegnome uses this; add when needed)
tests/                automated tests, never shipped
docs/                 notes and outline, never shipped
CHANGELOG.md          full changelog
CHANGELOG_CURSEFORGE.md   short player-facing changelog (add for 1.0)
.github/workflows/release.yml
```

Telegnome also has a `.gitattributes` that keeps text files (`.lua`, `.toc`, `.md`, `.yml`, `.xml`) on LF line endings and marks `.tga` and `.png` as binary. Shardkeeper should add the same file.

## Tests

- Run with `python3 tests/run_tests.py` (needs Python 3 and `pip install lupa`).
- `python3 tests/run_tests.py orb` runs only files whose name contains a word; `-v` lists every passing test.
- The runner loads `tests/wow_mock.lua` (a stand-in for the WoW client), then the addon's files in TOC order, logs in, and runs each `tests/test_*.lua` in its own fresh Lua state. Exit code 1 if anything fails.
- `tests/testlib.lua` gives `test`, `check`, `eq` and shortcuts. Timers only run when a test calls `Mock.Flush(seconds)`.
- `tests/README.md` lists every test file and what it covers.
- Note every new test count in the changelog's Development section, as Telegnome does.

## Changelog

`CHANGELOG.md`, newest first:

```
# Changelog

## 1.3.0

Feature area
- Full sentence about what changed, from the player's side.

Development
- Tests, tooling.
```

- One `## X.Y.Z` heading per version, then short headings for each area of the addon, each followed by bullet points written as full sentences.
- Telegnome also keeps `CHANGELOG_CURSEFORGE.md`: a shorter version for players, with `**New**` and `**Fixed**` groups of one-line bullets under each `## X.Y.Z`. Start it when Shardkeeper goes to CurseForge (1.0).

## Releases

Telegnome publishes with `.github/workflows/release.yml`:

- Triggered by pushing a tag `vX.Y.Z` (or `vX.Y.Z-beta1` for a test version).
- It first checks that the tag equals `v` + the TOC's `## Version:` and fails if not.
- It zips only the addon folder (`zip -r Telegnome-<tag>.zip Telegnome -x '*.DS_Store'`), so `tests/` and `docs/` never ship.
- `softprops/action-gh-release@v2` attaches the zip to a GitHub release with generated notes. A tag with a hyphen is published as a pre-release.
- Needs `permissions: contents: write`.

To release: set `## Version:` in the TOC, add the changelog entry, commit, then tag and push (`git tag v0.1.0 && git push origin v0.1.0`). Shardkeeper's own release workflow is being added separately.
