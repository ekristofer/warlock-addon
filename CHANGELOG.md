# Changelog

## 0.3.0

Soulstone
- A soulstone gem on the upper left edge of the orb. Green while your soulstone is on someone, with the minutes left on it; purple while a soulstone is in your bags, with how many; grey when there is neither. Hover it for the details (the target's name, the count).
- Casting a soulstone on a target starts the 30-minute timer, and it is kept through a reload. When the time runs out, the gem falls back to the bags.
- The gem is for information only in this version: it does not cast anything when clicked.

Development
- 12 new tests in `tests/test_soulstone.lua`; 77 tests in total.
- Guesses, not yet checked in WoW Forever: the soulstone item IDs (5232 to 5235, 16895, 16896, 22116), the 30-minute duration, and the spell name "Soulstone Resurrection" that starts the timer.

## 0.2.2

Fixes
- The spell buttons did nothing when clicked on WoW Forever, in 0.2.0 and 0.2.1. They are now built the way this game's other warlock addons build their cast buttons, with a unit button and numbered click settings, so that a click should cast the spell. This is a best guess that has not yet been tried in the game.
- Right-click on a demon button casts Fel Domination, and the Healthstone button uses a stone or makes one, with the same new setup.

Development
- 7 new tests in `tests/test_cast.lua`; 65 tests in total.
- `CLAUDE.md` client notes: spell buttons use `SecureUnitButtonTemplate` with numbered attributes, and a macro cast is the fallback.

## 0.2.1

Fixes
- The spell rows now show up on WoW Forever. Version 0.2.0 stopped while building them because the game has no `GetSpellInfo`, so only the orb appeared. The addon now uses whichever spell, buff and item functions the game has.
- If the rows cannot be built, the orb still works and the chat says why. After an update that adds files, it also tells you to restart the game, because `/reload` does not read new files.

Spell rows
- New `/sk rows` command: shows which game functions are used and, for each spell button, whether it is shown or hidden and why (spell not known, or the game names it differently). Use it to find spell IDs that are wrong for this game.
- The armour no longer glows when the game cannot list your buffs.

Development
- 13 new tests in `tests/test_compat.lua`; 58 tests in total. The mock can now act as the modern, the old or a bare client.
- `CLAUDE.md` has a "WoW Forever client notes" section, and the install steps say to restart the game instead of `/reload`.

## 0.2.0

Spell rows
- Three rows of spell buttons to the right of the orb: Buffs, Demons and Utility. Each row starts with a button that folds it, and the fold is kept per character.
- A spell button shows only when the character knows that spell. A spell the game names differently is hidden rather than cast.
- Buffs: armour (glows while it is missing), Unending Breath, Detect Invisibility, Shadow Ward and Soul Link.
- Demons: a button for each demon. The one that is out is outlined, and right-click casts Fel Domination.
- Utility: Healthstone (shows the count; uses a stone when you have one, otherwise makes one), Soulstone, Spellstone or Firestone, Ritual of Summoning, Ritual of Souls, Eye of Kilrogg, Banish and Enslave Demon.
- Folding a row, and new spells, take effect when combat ends, because the game does not let addons move secure buttons in combat.

Development
- 12 new tests in `tests/test_rows.lua`; 45 tests in total.

## 0.1.0

First build of the shard orb.
- Orb in the middle of the screen: total soul shards, with soul bag and loose counts under it. Drag to move; the place is kept.
- Loose-shard limit (default 10, change with `/sk limit N`). Over it, the count turns red and a "Delete N shards" button appears. One click starts removing the extra loose shards, one at a time, and the button shows how many are left. The chat reports only the shards the bags confirm, and says so if the game stops early. Soul bag shards are never touched.
- Delete is refused in combat and while something is on the cursor.
- `/sk show`, `/sk hide`, `/sk reset`.
- Automated tests under `tests/`.
