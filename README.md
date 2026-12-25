<p align="center">
  <img src="docs/icon.png" width="128" alt="Shardkeeper icon">
</p>

<h1 align="center">Shardkeeper</h1>
<p align="center">A lean warlock widget for World of Warcraft: Forever</p>

<p align="center">
  <img src="docs/screenshots/closed.png" height="220" alt="The shard orb in game, groups closed: 13 shards, the Healthstone gem and the four group buttons">
  &nbsp;
  <img src="docs/screenshots/open.png" height="220" alt="The shard orb in game with all groups open: buffs, demons, stones and utility spells in rows beside their buttons">
</p>
<p align="center"><sub>In game on WoW Forever: groups closed (left) and all open (right).</sub></p>

Shardkeeper is one small, movable widget: a soul shard orb with your stones and spells around it. It replaces the big all-in-one warlock addons with just the parts you use every day.

## Features

- **Shard orb**: your total soul shards in the middle, and a ring cut into one section per soul bag slot, so you can see how many more fit. With no soul bag, the ring fills toward a goal you set (10 by default). Hover it for the soul bag and loose counts, health, mana and spell power (general, shadow and fire).
- **Inner ring** (optional): a thin ring inside the orb for your mana, your health, or both (health on the left half, mana on the right).
- **Loose-shard limit**: set how many shards may sit outside soul bags. Over the limit, the count turns red and a **Delete** button removes the extra, one shard per click. Shards in a soul bag are never touched.
- **Stone gem** on the orb's edge: green with the minutes left while your soulstone is on someone (and on whom), purple when one is in your bags ("ready"), grey when you need to make one ("not made"). Left-click uses one (a Soulstone goes on your friendly target, or on you), right-click makes one; `/sk gem` picks which stone it tracks (Soulstone, Healthstone, Spellstone or Firestone).
- **Buffs, Demons, Stones, Utility**: four small round buttons just outside the orb. Click one to open its spells in a row beside it:
  - Buffs: your best armour (Fel Armor, Demon Armor or Demon Skin; pulses amber when it is missing), Unending Breath, Detect Invisibility, Shadow Ward, Soul Link.
  - Demons: every demon you know, the one you have out glows gold. Right-click casts Fel Domination, which makes your next summon fast.
  - Stones: Healthstone, Soulstone, Spellstone and Firestone (each shows your count; left-click uses one, or makes one when you have none; right-click makes one).
  - Utility: Ritual of Summoning, Ritual of Souls, Eye of Kilrogg, Track Demons, Banish, Enslave Demon and your mount.
  - Only spells you know are shown, at their best rank. Spells that lack a reagent or are on cooldown are dimmed.
- **Summon queue**: when someone types a keyword such as `123` in party, raid or a whisper to you, they pop up in a list with their zone and how long they have waited. **Summon** targets them and casts Ritual of Summoning; they drop off when they arrive next to you or leave the group.
- **Settings window**, a **minimap button** and `/sk`.

## Installation

1. Download the latest `Shardkeeper-vX.Y.Z.zip` from the [Releases](../../releases) page.
2. Unzip it and copy the **`Shardkeeper`** folder into:
   ```
   World of Warcraft/_forever_/Interface/AddOns/
   ```
   You should end up with `.../AddOns/Shardkeeper/Shardkeeper.toc`.
3. Start the game (or log out to the character screen and back in) and make sure Shardkeeper is ticked in the AddOns list. When updating, delete the old `Shardkeeper` folder first and restart the game: `/reload` does not pick up new files.

> WoW Forever uses the `_forever_` folder.

Shardkeeper works on an **English** game client: it finds spells by their English names, so on another language the spell buttons stay hidden. It is made for warlocks and does nothing on other characters.

## Using it

Hold **Shift** and drag the orb to move it (or turn off the lock in the settings). Left-click the orb to open or close all the spell groups at once. Open the settings with a right-click on the orb, the minimap button, the addons button by the minimap, or `/sk`.

| Command | What it does |
|---|---|
| `/sk` | Open the settings |
| `/sk limit <n>` | Most loose shards to keep, 0 to 999 |
| `/sk show`, `/sk hide` | Show or hide the orb |
| `/sk reset` | Move the orb back to the centre of the screen |
| `/sk gem <stone>` | Which stone the gem tracks: `soulstone`, `healthstone`, `spellstone` or `firestone` |
| `/sk gem status` | What the gem uses and casts, and where it is |
| `/sk rows` | Which spell buttons are shown or hidden, and why |
| `/sk shards` | Every bag and item the shard count sees |
| `/sk help` | The list of commands |

Things that move the widget or change its buttons wait until combat ends; counts and timers keep updating in combat.

## Development

Plain Lua and a TOC, no build step. Tests run outside the game against a stand-in for the client: `pip install lupa`, then `python3 tests/run_tests.py`. See `tests/README.md`, `docs/SETUP.md` and `CLAUDE.md`.

## License

MIT, see [LICENSE](LICENSE). The fonts in `Shardkeeper/Media/Fonts` (Cinzel and Inter) are under the SIL Open Font License, see [OFL.txt](Shardkeeper/Media/Fonts/OFL.txt).
