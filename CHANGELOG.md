# Changelog

## 0.2.0 (unreleased)

Spell rows
- Three rows of spell buttons to the right of the orb: Buffs, Demons and Utility. Each row starts with a button that folds it, and the fold is kept per character.
- A spell button shows only when the character knows that spell. A spell the game names differently is hidden rather than cast.
- Buffs: armour (glows while it is missing), Unending Breath, Detect Invisibility, Shadow Ward and Soul Link.
- Demons: a button for each demon. The one that is out is outlined, and right-click casts Fel Domination.
- Utility: Healthstone (shows the count; uses a stone when you have one, otherwise makes one), Soulstone, Spellstone or Firestone, Ritual of Summoning, Ritual of Souls, Eye of Kilrogg, Banish and Enslave Demon.
- Folding a row, and new spells, take effect when combat ends, because the game does not let addons move secure buttons in combat.

Development
- 12 new tests in `tests/test_rows.lua`; 45 tests in total.

## 0.1.0 (unreleased)

First build of the shard orb.
- Orb in the middle of the screen: total soul shards, with soul bag and loose counts under it. Drag to move; the place is kept.
- Loose-shard limit (default 10, change with `/sk limit N`). Over it, the count turns red and a "Delete N shards" button appears. One click starts removing the extra loose shards, one at a time, and the button shows how many are left. The chat reports only the shards the bags confirm, and says so if the game stops early. Soul bag shards are never touched.
- Delete is refused in combat and while something is on the cursor.
- `/sk show`, `/sk hide`, `/sk reset`.
- Automated tests under `tests/`.
