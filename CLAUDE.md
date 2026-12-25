# CLAUDE.md

Shardkeeper is a warlock addon for **WoW Forever** (soul shard orb, loose-shard limit, one-click delete). It follows the same way of working as Telegnome (`ekristofer/telegnome-addon`).

## Standing rules from Kristofer

- **Never start coding without Kristofer saying ok.** Plan, ask and propose first; write or change code only after an explicit go-ahead.
- **Ask about anything unclear before coding.** Questions go through the coordinator (the project chat), not as guesses in code. If something has to be guessed anyway, say so in the PR.

## Build, run, test

- No build step: the addon is plain Lua plus a TOC. To try it in game, delete the old `Shardkeeper` folder, copy the new one to `World of Warcraft/_forever_/Interface/AddOns/` and **restart the game** (or log out to the character screen). `/reload` is only enough when files were changed in place; it does not read new or removed files (see the client notes below).
- Tests: `pip install lupa`, then `python3 tests/run_tests.py` (add a word to run only matching files, `-v` to list passing tests). Exit code 1 means a failure. Run them before every PR.
- The tests run on the newest Lua that lupa brings (5.4 or later); the game runs Lua 5.1. Avoid 5.2+ features (`goto`, integer division `//`, `utf8`, bit operators).

## Code layout

```
Shardkeeper/            the addon; the only folder that ships
  Shardkeeper.toc       load order, version, saved variables
  Core/                 settings, events, slash command (/sk), shard logic
  UI/                   frames and widgets (the orb)
  Features/             larger features (the summon queue)
  Media/                BLP textures (Icon, Circle, Ring, RingHalf, Thin, Tick, Core, Glow, symbols) and Fonts/ (OFL)
tools/                  never shipped; make_art.py redraws Media/*.blp (python3 -I tools/make_art.py, needs Pillow)
tests/                  never shipped
  wow_mock.lua          stand-in for the WoW client
  testlib.lua           test, check, eq and helpers
  run_tests.py          loads the mock, then the addon in TOC order, then each test_*.lua
  test_*.lua            one file per area; list new files in tests/README.md
docs/                   outline and setup notes (docs/OUTLINE.md is the plan)
design/                 mockups
```

New Lua files must be added to the TOC, in load order, with backslash paths (`Core\Core.lua`) under a `#` heading.

## WoW Forever client notes

What we learned in game. Check these before writing code that touches the client, and add to the list when something new turns up. The mock in `tests/wow_mock.lua` follows them.

- **The reagent bag is bag 5 and can hold the soul bag** (reported 2026-12-20: a soul bag with about 12 shards sat in the reagent bag slot, and `/sk shards` did not see it before 0.5.2). Every bag scan includes bag 5 (`Shards.Bags()`), and shards there count as bagged, never loose. Whether that slot's family carries the soul bag flag is still unconfirmed: `/sk shards` prints each bag's family.
- **A protected frame can only be anchored to its own ancestors, UIParent or other protected frames** (Kristofer's in-game error, 0.5.2: `Cannot anchor protected frames to regions`, 100 times). Protected means a secure template, or a frame that holds one (the orb, `ShardkeeperRows`, a row frame). Never anchor those to a texture, a font string or a plain frame such as a group button; anchor to the orb frame (or `ShardkeeperRows`, which sits on it) with offsets worked out in Lua, and divide offsets by a scaled frame's scale. Plain frames (the group buttons) may be anchored to anything. The mock raises this same error.
- **Interface 16001** is WoW Forever (confirmed by Kristofer). It is a modern-API client: Telegnome there uses `BackdropTemplate`, and Shardkeeper uses `C_Container`.
- **`GetSpellInfo` is nil** (Kristofer's in-game error, 2026-12-20, build 0.2.0: `Rows.lua:23: attempt to call a nil value`). The namespaced functions are used instead. Never call spell, buff or item functions directly: go through `SK.Compat` (`Core/Compat.lua`), which prefers `C_Spell`, `C_SpellBook`, `C_UnitAuras` and `C_Item` and falls back to the old globals. It returns nil, false or 0 and never raises when neither exists. Other old globals (`UnitBuff`, `GetSpellTexture`, `GetItemCount`, `IsSpellKnown`) are not confirmed missing or present here; `/sk rows` prints which function each lookup uses.
- **Art is BLP2 with mipmaps, never TGA**: a TGA carries no mipmaps, so TRILINEAR does nothing for it and shapes drawn small look jagged (Kristofer, 1.0.0-beta9 and before). `tools/make_art.py` writes uncompressed BLP2 and keeps clear pixels the shape's colour. Confirmed to load in game, fonts too (Kristofer's screenshot, 1.0.0-beta10).
- **New art files need a restart too**: a new `Media/*.blp` or font is not found until the game starts again (like new Lua files).
- **`/reload` does not read new files.** The game reads the TOC's file list when it starts or when you return to the character screen. After adding or removing a file, or changing the TOC, quit and restart the game. A new `Core.lua` next to an old file list fails at login (the exact failure of the first 0.2.0 test). `/reload` is fine when only existing files changed.
- **Soul shards do not stack** (reported from play, relayed by the coordinator). The shard code still counts `stackCount`, so it works either way.
- **One item delete per click goes through** (PR #5: the game removed one shard per click while the addon reported all of them). Since 1.0 Delete is honestly one shard per click ("Delete 1 of 3"). A delete is not trusted at once: it waits for the next bag update (or a rescan after `Shards.CONFIRM_SECS`) to show the shard gone. Trust the rescan, never the call.
- **A frame that holds secure buttons is protected too** (the orb, `ShardkeeperRows`, the summon pop-up and its rows): showing, hiding, moving or resizing it in combat is refused like a secure button. Defer those to `PLAYER_REGEN_ENABLED`; in combat change only text and colours. The mock counts these writes in `Mock.protectedWrites`.
- **Spell buttons cast with `SecureUnitButtonTemplate` and numbered attributes: confirmed in game** (0.2.2). Never `SetScript("OnClick")` on a secure cast button: it blocked the gem's cast (fixed in 0.3.2). `PostClick` is fine for drawing. Child frames must sit above the orb's frame level to be seen and clicked.
- **Shapes are shipped art, not built from squares** (Kristofer found the 0.5 look pixely). Use `Style.Disc`/`Style.Symbol`/`Style.Art` (white `.blp`, power of two, trilinear filtering, tinted with `Style.Paint`), round highlights with `Style.RoundHighlight`, and whole-pixel sizes and offsets. Don't raise frame strata to sit on top (the gem was HIGH and drew over every window): use a higher frame level in the orb's strata.
- **Some values are secret in combat** (Kristofer's error, 1.0.0-beta2: `Compat.lua:167: attempt to compare local 'start' (a secret number value, while execution tainted by 'Shardkeeper')`, 58 times in one fight). Like retail's secret values: a cooldown's start and duration, and possibly usability, buff names, the pet's family, a cast's spell ID, chat lines and unit names. Comparing, adding, joining or even testing one raises the error. Check every value that may be secret with `SK.Compat.Secret(v)` (`issecretvalue`) *before* any other use, and treat a secret as "can't tell": keep what was shown before and update after combat. The mock hands out secrets in combat (`Mock.secrets`, on by default) and raises the same error; `tests/test_secret.lua` covers it.
- **Buff lookups are refused outright in combat** (Kristofer's error, 1.0.0-beta4: `GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted by 'Shardkeeper'`, 180 times). Not a secret value to check: the call itself raises. `Compat.HasBuff` does not call it in combat (returns nil, "secret") and wraps it in `pcall`. Rows redraw on `PLAYER_REGEN_ENABLED`. The mock raises the same error.
- **Combat blocks more than we know** (Kristofer, 2026-12-20: "the game blocks many things during combat"). Rules: in combat redraw only (text, colours, counts); don't re-check spell plans, the spellbook or the bags for button changes, set `pending` and catch up on `PLAYER_REGEN_ENABLED`. Check every game answer with `Compat.Secret` before testing it, even a truth test. A cast's spell ID is hidden, so a Soulstone used from our buttons is tracked when it leaves the bags (`Soulstone.Clicked`, `Soulstone.BagsChanged`). Chat may be refused: `SK.Chat` sends under `pcall` and prints instead. Every event handler and repeating timer runs through `SK.Safe(where, fn, ...)`, which prints one line per place and session; tests set `SK.strict` so errors still fail them.
- **Current health and mana are secret even out of combat** (reported by other Forever addons, matching the beta8 ring never showing; maximums can be read). Hand `UnitHealth`/`UnitPower` straight to a `StatusBar` (`SetMinMaxValues`, `SetValue`) or a text function; never calculate with them. A status bar is the way to draw a gauge from them (`UI/Orb.lua`).
- **Character names have a first and last name with a space** ("Aldrin Holloway"), and may end in `-Realm`.
- **Bag updates are bundled, and the bags are read once per update**: one handler in `Core/Core.lua` (`SK.BagsChanged`, after `SK.BAG_DELAY`) redraws the orb, the gem and the rows and checks a waiting delete. They all count from one reading (`Shards.Snapshot`), which `Shards.Forget` drops on every `BAG_UPDATE` and at the end of combat. Deleting never uses it: it passes `C_Container` to read the bags there and then. Don't register `BAG_UPDATE` anywhere else. Tests call `T.Bags()` (fire, then flush the delay).
- **`PLAYER_REGEN_DISABLED` fires a moment before `InCombatLockdown()` turns true** (documented for retail; the tests follow it with `T.StartCombat()`). So what is drawn at the start of combat asks `SK.InCombat()`, and that event is the last chance to finish something protected, such as putting down an orb that is being dragged (`SK.FinishMove`). What the game refuses in combat still goes by `InCombatLockdown()`.
- **`OnDragStop` fires even when nothing moved** (a locked orb, or a drag refused in combat). Only finish a move that `StartMoving` really started.
- **Spell names can carry a rank in brackets** on older-style clients ("Create Healthstone (Major)"); `Compat.KnownName` accepts that, and the button casts the game's own name. Every spell lists all rank IDs, highest first, and when no listed ID is known the name is looked up in the spellbook (`Compat.SpellIdByName`), because WoW Forever numbers some spells differently. `/sk rows` lists spellbook spells that no row has.
- **Spell IDs and names are unverified guesses** until checked in game. A button shows only when the spell is known and the game's name for its ID matches the list; use `/sk rows` to see which buttons are hidden and why.
- **Secure buttons** cannot be created, moved, shown or have their attributes changed in combat. Rows queue such changes until `PLAYER_REGEN_ENABLED`.
- **Spell buttons use `SecureUnitButtonTemplate` with numbered attributes** (`type1`/`spell1` for the left click, `type2`/`spell2` for the right, `item1` for an item, `helpbutton1 = "spell1"`), set next to the plain `type`/`spell`. The plain ones answer every mouse button without a type of its own, so a right click that should do nothing needs `type2 = "none"` (1.0.1). Buttons built from the standard `SecureActionButtonTemplate` showed up but did nothing when clicked on WoW Forever (0.2.0 and 0.2.1, Kristofer's test). The Necrosis addon builds its buttons this way (only the template and attribute names are shared, no code), and 0.2.2 confirmed it works. Items are used by ID: `item1 = "item:<id>"`.
- **A release tag must equal the TOC `## Version:`** (`v0.2.1` for `## Version: 0.2.1`). The workflow checks this first and fails otherwise. Merge the version bump before tagging. To redo a tag, delete it (`git push origin --delete vX.Y.Z` and `git tag -d vX.Y.Z`), then tag the merged `main` again.

## Conventions

- TOC `## Interface: 16001` (WoW Forever, same as Telegnome). `## Version:` in the TOC is the one place the version lives.
- Releases: tag `vX.Y.Z` (or `vX.Y.Z-beta1`) matching the TOC version exactly; the release workflow zips only `Shardkeeper/`.
- `CHANGELOG.md`, newest first: `## X.Y.Z`, then short area headings with full-sentence bullets written from the player's side, and a `Development` section for tests and tooling (with the test count).
- Work on a branch and open a PR; never push to `main` and don't merge your own PR. Every PR body starts with the attribution lines, including the `_Requested by **Kristofer** ..._` line.
- Never copy Telegnome game code; only its setup and conventions are shared.
- More detail: `docs/SETUP.md`.
