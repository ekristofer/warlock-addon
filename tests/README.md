# Shardkeeper tests

Automated checks run outside the game. They load a stand-in for the WoW client (`wow_mock.lua`), then the addon's files in TOC order, and drive the addon the way the game would: bag updates, events, clicks, dragging and `/sk`.

These files never ship to players: the release zip only contains the `Shardkeeper` folder.

## Running

Needs Python 3 and [lupa](https://pypi.org/project/lupa/):

```
pip install lupa
python3 tests/run_tests.py            # everything
python3 tests/run_tests.py orb        # only files with "orb" in the name
python3 tests/run_tests.py -v         # list every passing test too
```

Every test file runs in its own fresh Lua state, and the runner exits with 1 if anything fails.

## Files

| File | What it covers |
|---|---|
| `wow_mock.lua` | The fake client: frames, textures, events (`Mock.Fire`), clicks, drags, bags (`Mock.SetBag`), the cursor, combat |
| `testlib.lua` | `test`, `check`, `eq`; every test starts from a fresh world (`T.Reset`) |
| `run_tests.py` | Loads everything and runs the `test_*.lua` files |
| `test_shards.lua` | Counting shards, the loose-shard limit, one delete and its confirmation by the next bag update (stacks, splits, combat, cursor, refused or wrong pick-ups, hidden bag types), how often the bags are read |
| `test_orb.lua` | The orb's numbers, bundled bag updates, red count, Delete one per click, combat, moving (also when combat starts mid-drag), `/sk hide`/`show`/`reset` in combat, other classes |
| `test_smoke.lua` | The addon loads, defaults, orb built at login |
| `test_style.lua` | The look: orb ring, round shapes, count badge, drawn buttons and queue panel, no secure change in combat |
| `test_rows.lua` | The spell rows: known spells, name check with ranks, best rank, lookup by name in the spellbook, armour glow, demon outline, Fel Domination, Healthstone ranks, dimmed spells, mount and demons, `/sk rows` unlisted spells, folding, row spacing at every size, combat deferral |
| `test_cast.lua` | What a click on a spell button is set up to do: the unit-button template, numbered left and right click attributes, Healthstone item, clearing, combat |
| `test_gem.lua` | The stone gem: choosing the stone with `/sk gem`, counting it in the bags, left-click uses the stone and right-click makes one (set out of combat) |
| `test_soulstone.lua` | The soulstone gem: green timer from our own cast, the target and minutes, 30-minute expiry and its message, a target changed during the cast, purple and grey from the bags, saved through a reload |
| `test_ring.lua` | The orb's ring sections (soul bag slots, or the goal with no soul bag), the inner ring (mana, health, both split, secret values), the hover card's health, mana and spell power, and their settings |
| `test_queue.lua` | The summon queue: keywords in party, raid and whispers, the pop-up, the Summon macro and chat line, names with a space and a realm, X and range, leaving and joining the group, zone and footer, "Summoning...", combat (nothing protected changes) |
| `test_combat.lua` | What else combat blocks: no button re-checks in combat, hidden zone and bag sizes, a refused chat line, a Soulstone used in combat caught from the bags, the safety net |
| `test_secret.lua` | Secret values in combat: cooldowns, usability, buffs, the pet, cast IDs and chat lines raise nothing and keep the last look |
| `test_settings.lua` | The 0.5 settings: saved defaults filled in per key, the settings version, summon keywords and switches, the settings window and its controls, row size and direction deferred in combat, lock and fade, delete confirm and the warning, chat lines, minimap button, orb right-click |
| `test_compat.lua` | The compatibility layer: modern, old and bare client shapes, `/sk rows`, and the orb surviving a missing or failing rows file |

## Writing a test

```lua
test("the limit is per loose shard, not per stack", function()
    Mock.SetBag(0, 0, 16, { { 6265, 3 }, { 6265, 3 } })
    eq(SK.Shards.Excess(SK.Shards.Scan(C_Container), 4), 2)
end)
```

- Bags are set by the test: `Mock.SetBag(bag, family, numSlots, { {itemID, count}, ... })`. Soul bags use `family = SK.Shards.SOUL_BAG_FLAG`.
- `Mock.inCombat` and `Mock.cursor` set the state; `Mock.deleted` counts what the game deleted.
- Combat: `T.StartCombat()` and `T.EndCombat()` do it in the game's order (the start event comes before `InCombatLockdown()` turns true). Setting `Mock.inCombat` alone is fine when only the state matters.
- Unit events reach only frames that asked for that unit (`RegisterUnitEvent`), so `Mock.Fire("UNIT_AURA", "party1")` reaches nobody here.
- Bag updates are bundled by the addon: use `T.Bags()` (fires `BAG_UPDATE` and waits the short delay). `T.Healthstones(n)` puts n Healthstones in bag 1.
- `Mock.unusable[id]` and `Mock.cooldowns[id]` make a spell unusable or on cooldown; `Mock.book = { {name, id}, ... }` fills the spellbook (fire `SPELLS_CHANGED` after); `Mock.itemNames[id]` names an item.
- Spells and buffs: `Mock.spells[id] = name` marks a spell known, `Mock.auras` lists buffs, `Mock.pet` is the pet's family. Changing a secure button, or a frame that holds one (the orb, the rows, the summon pop-up), in combat counts in `Mock.protectedWrites`, which should stay 0.
- Client shapes: every test starts with the modern one (`C_Spell`, `C_SpellBook`, `C_UnitAuras`, `C_Item`, no `GetSpellInfo`), like WoW Forever. `Mock.UseOldApi()` switches to the old globals and `Mock.UseBareApi()` to a client with none of them.
- The mock runs the newest Lua that lupa brings (5.4 or later), not the game's Lua 5.1. Keep to what both support.
