# Changelog

## 1.0.1

Fixes from a full review of 1.0.0. Restart the game after copying: a file was removed.

Orb
- Dragging the orb in combat no longer gives a "blocked action" error. When a fight starts while you drag it, the orb is put down where it is.
- A drag that moves nothing (a locked orb without shift, or a drag in combat) no longer saves a place, so `/sk reset` in combat is not undone by it.
- The empty space under the orb no longer takes your clicks.
- Left-clicking the orb no longer needs a second click when a group is switched off or has no spells yet.

Delete
- Two more safety checks. A bag whose type the game hides counts as a soul bag, so its shards are left alone. And a delete only goes through when the item picked up is a soul shard; anything else is put back.

Soulstone
- The minutes count down by themselves, and "your soulstone has run out" is said when it happens, whichever stone the gem tracks. One that ran out while you were logged out is forgotten quietly.
- The orb names the right person: whoever you had targeted when you clicked, or yourself when that was an enemy or nobody. Before, it named whatever you had targeted when the cast ended.
- The line under the orb no longer tells you to make a stone your character can't make yet.
- The gem finds a newly learnt create spell at once.

Fade
- The orb is solid from the first moment of a fight.
- The group buttons, spell buttons, gem and Delete button wake the orb too, and it fades again when you leave them.

Spell rows
- At 80% and 125% an open row sits level with its group button, and at 125% open rows no longer overlap: neighbours are pushed apart by a few pixels.
- Right-click does nothing on buttons that have no right-click action. Before, it cast the left-click spell.
- The Healthstone button and the gem use the best stone in your bags, not the first one found.
- A spell found only by its name in the spellbook is cast at its highest rank.

Summon queue
- Summon clears your target first and matches the exact name, so the ritual can't start for whoever you had targeted before.
- People who leave the group leave the queue. Someone who whispers first and joins later gets their class colour.
- Two people with the same name on different realms are two rows.
- The shard count at the bottom follows your bags at once, and the pop-up stays on the screen.

Settings
- `/sk limit` takes 0 to 999, as the window does, and an open settings window follows `/sk limit` and `/sk gem`.
- Summon keywords count letters, so words with letters such as å, ö or Cyrillic ones can be as long as others, and their capitals match.
- A damaged saved setting gets its default back instead of causing errors.
- Characters of other classes no longer get the orb, the minimap button or chat lines.
- The README says that Shardkeeper needs an English game client.

Development
- The bags are read once per bag update (it was 12 times in the same test), and no longer for every spell, buff and cooldown event. Health, mana and buff events are only asked for the player.
- 45 new tests, 294 in total. The test client starts combat in the game's order and only counts a drag that really moved.
- Cleanup: removed an unused texture (`ThinHalf`, 350 KB), unused colours, fields and test helpers, corrected outdated comments and docs, and gave the first 1.0 test version its right heading (1.0.0-beta1). Two layout tests checked nothing or measured from the wrong point; they now test what they say.
- Not checked in game yet: the new Summon macro, right-click on buttons without an action, and the row spacing at 125%.

## 1.0.0

The first full release. Everything from the betas (1.0.0-beta1 to beta15, below) is in, and it has been tried in game on WoW Forever.

- The shard orb with a ring cut into one section per soul bag slot, an optional inner health and mana ring, and a hover card with health, mana and spell power.
- Four group buttons beside the orb: Buffs, Demons, Stones and Utility. Each opens its spells in a row.
- The soulstone gem on the orb's edge: left-click uses the stone, right-click makes one.
- The summon queue, loose-shard limit with a Delete button, settings window, minimap button and `/sk`.
- Smooth art with mipmaps, Cinzel and Inter typefaces, and safe handling of values the game hides in combat.
- New screenshots in the README, taken in game.

Nothing in the code changed since 1.0.0-beta15 except the version number.

## 1.0.0-beta15

Groups
- The four group buttons turned a little further up along their arc, and the soulstone gem is back at 5 o'clock, so the gap between the gem and the Utility button matches the gaps between the group buttons.

Development
- The spacing tests follow the new spots (rows may touch but not overlap); 249 tests in total.

## 1.0.0-beta14

Groups
- The soulstone gem moved a little further left along the orb's edge, so there is a visible gap between it and the Utility button, like the gaps between the group buttons. The soulstone lines under the orb sit 2 px lower.

Development
- The gem clearance test now asks for a gap, not just no overlap; 249 tests in total.

## 1.0.0-beta13

Groups
- The four group buttons now sit on one arc, the same distance from the orb and evenly spaced, instead of the top one standing further out.
- The soulstone gem moved a little lower, to about 5 o'clock, so it no longer touches the Utility button. The soulstone lines under the orb sit 8 px lower to make room for it.

Development
- The spacing tests check the single arc, the even gaps and the gem's clearance; 249 tests in total.

## 1.0.0-beta12

Groups
- The stones have their own group, Stones, with a button of its own beside the orb: Healthstone, Soulstone, Spellstone and Firestone. Spellstone and Firestone are now two buttons, not one.
- Utility keeps the rest: Ritual of Summoning, Ritual of Souls, Eye of Kilrogg, Track Demons, Banish, Enslave Demon and your mount. Its button has a new star symbol and a teal colour.
- The four group buttons are re-spaced so that open rows still never touch and the lowest button stays clear of the soulstone gem.
- Settings has a Stones switch next to the other group switches.
- New art file (`Media/Star.blp`), so restart the game after copying.

Development
- The group tests follow the four groups, and new ones check the button spacing and the split; 249 tests in total.

## 1.0.0-beta11

Orb
- The dividers between shard sections, and between the health and mana halves, are narrower and the same width, so they fit the thin rings.

Development
- One check added to the gauge test; 248 tests in total.

## 1.0.0-beta10

Look
- Circles, rings and symbols are no longer jagged. The art now ships with smaller copies of itself (mipmaps) for the game to use when it draws small, and the dark fringe round soft edges is gone.
- The shard count is set in Cinzel and the small "SHARDS" and stone lines in Inter, the typefaces of the mockups.
- The group buttons have a thinner gold ring and a slightly smaller symbol, closer to the mockups.
- The orb, the gem and the group buttons have a thin dark edge, so they stand out against the game world.
- The small notch at the bottom of a more than half full ring is gone.

Development
- `tools/make_art.py` writes BLP2 files with mipmaps in place of TGA; the icon's source moved to `tools/Icon.tga`. New files, so restart the game.
- Two new tests (the fonts); 248 tests in total.

## 1.0.0-beta9

Orb
- The inner health and mana ring now works. WoW Forever hides your current health and mana from addons, so Shardkeeper now hands them straight to the game to draw, in and out of combat.
- The ring fills from the bottom up, in all three choices.
- The health and mana lines on the hover card show the numbers where the game allows it, and "hidden" where it doesn't.

Development
- The inner ring is drawn with status bars. The test client now keeps current health and mana secret at all times; 246 tests in total.

## 1.0.0-beta8

Orb
- The ring is cut into one section per soul bag slot, so you can count how many more shards fit. A very big bag (over 32 slots) keeps a smooth ring, and the sections can be turned off in the settings.
- With no soul bag, the ring now fills toward a goal you set (10 by default), one section per shard, and the caption reads "of 10". Set the goal to 0 for the old empty ring.
- A new optional inner ring shows your mana, your health, or both. With both, health fills the left half and mana the right half, each from the bottom up. If the game hides health or mana in combat, the ring keeps its last look and catches up when combat ends.
- Hovering the orb now also shows your health, mana and spell power: general (what every school gets), shadow and fire. A value the game hides in combat reads "hidden". The soul bag line now says "13 of 16".

Settings
- The window has a new look: a gold border, a header bar you can drag it by, gold section headings with a rule, and the addon's own buttons, with the chosen option filled purple instead of marked with ">".
- It is now wider and has two columns (shards, orb and widget on the left; soulstone and summons on the right), so it fits on smaller screens.
- New Orb section: sections on or off, the goal with no soul bag, and the inner ring (nothing, mana, health or both).

Development
- New art in `Media/` (`Thin`, `ThinHalf`, `Tick`) from `tools/make_art.py`: new files, so restart the game.
- New `tests/test_ring.lua` (13 tests); 246 tests in total. The test client now has health, mana and spell power, all secret in combat.

## 1.0.0-beta7

Look
- A missing armour now glows amber and pulses slowly, so it reads as "cast me". The steady gold glow now only marks the demon you have out. Before, both used the same gold glow.
- The line under the orb no longer shows a count, because you carry only one of each stone. It now reads "Healthstone · ready / in your bags", or "Healthstone · not made / right-click the gem to make one". The old hint said left-click, which has used the stone since beta2.

Development
- 1 new test and the gem text test updated; 233 tests in total. The test client can now play animations.

## 1.0.0-beta6

Combat
- The spell buttons no longer check themselves over and over in combat. They can't change then anyway, so they now catch up once when combat ends. That removes the last place where a hidden combat value could start another flood of errors.
- A Soulstone you use in combat from the gem or the Utility button is now tracked. The game hides which spell you cast then, so Shardkeeper counts it as used when the stone leaves your bags within 10 seconds of your click, on the target you had at the click.
- If the game refuses the "Soulstoned <name>" chat line, the line is printed to you instead of raising an error.
- The summon queue shows no zone for someone when the game hides it, instead of raising an error.
- As a safety net, an error caused by something else the game blocks now shows one chat line per session ("Please report this line") instead of hundreds of error pop-ups, and Shardkeeper carries on.

Development
- New `tests/test_combat.lua` (11 tests); 232 tests in total. The test client can now refuse chat lines, and it knows whether your target is friendly or dead. A small unused item-count helper was removed.

## 1.0.0-beta5

Fixes
- In combat with the Buffs group open, the chat filled with "GetAuraDataByIndex(): Auras cannot be accessed when secret" errors. WoW Forever refuses buff lookups from addons in combat, so Shardkeeper no longer asks then: the armour glow keeps its look during the fight and updates when combat ends.
- When combat ended, the armour glow, the demon outline and the dimming only caught up at the next buff or bag change. They now update as soon as combat ends.

Utility row
- Track Demons is back, in the Utility group (shown as Sense Demons on clients that use that name).

Look
- The three group buttons are now evenly spaced around the orb. Before, the top two sat further apart than the bottom two.

Development
- 3 new tests; 221 tests in total. The test client now refuses aura lookups in combat with the game's error.

## 1.0.0-beta4

Utility row
- The stone buttons now use the stone once you have one. Healthstone, Soulstone and the Spellstone/Firestone button: left-click uses the stone from your bags (any rank), or makes one when you have none. Right-click always makes one, as on the stone gem.
- A Soulstone used from its button goes on your friendly target, or on you when you have none.
- Each stone button shows how many of its stones you carry, and its tooltip says what each click does.
- A stone button shows when you carry that stone even if this character can't make one.
- A stone made or used in combat changes the button when combat ends (the game allows no change in combat); the count updates at once.

Development
- 5 new tests in `tests/test_rows.lua`; 218 tests in total.

## 1.0.0-beta3

Fixes
- In combat the chat filled with "attempt to compare local 'start' (a secret number value ...)" errors. WoW Forever hides some values from addons in combat (a spell's cooldown, and possibly buffs, your pet, your casts and chat lines), and the dimming of spells on cooldown compared one. Every such value is now checked first. In combat, a button keeps the look it had (dimmed, glowing or outlined) until the game shows the value again, and it updates when combat ends.
- A soulstone cast in combat is not tracked when the game hides which spell was cast, and a summon keyword typed in combat is missed when the game hides the chat line. Both used to raise errors in that case.

Development
- The test client now hands out secret values in combat and raises the game's error when one is compared. New `tests/test_secret.lua` (6 tests); 213 tests in total.

## 1.0.0-beta2

Clicks
- The stone gem: left-click uses the stone from your bags (a Soulstone goes on your friendly target, or on you when you have none), and right-click makes one, at the best rank you know. Before, both clicks made one, because the gem also set the click action that answers every mouse button.
- Right-click on the shard orb opens or closes the settings. The gem's right-click no longer does.
- Left-click on the shard orb opens all the spell groups, or closes them all when any is open. In combat it waits until combat ends, like opening one group. Dragging the orb is not counted as a click.
- The orb's tooltip lists its clicks.

Development
- 4 new tests, and the gem's click tests rewritten; 207 tests in total. The test client can now click and drag a plain frame with the mouse (`Mock.MouseClick`, `Mock.MouseDrag`).
- Guess, not yet checked in WoW Forever: that `/use [@target,help,nodead][@player] item:<id>` puts a Soulstone on the target from a secure macro.

## 1.0.0-beta1

The 1.0 polish pass: everything in the outline (`docs/OUTLINE.md`) and on the design boards (`design/project/`) is in. The look stays as chosen: group buttons just outside the orb, closed at first, and only the soulstone line and the red Delete under the orb.

Spell rows
- Demon Skin is back in Buffs. It was listed under the wrong name (as Demon Armor), which hid the button. The armour button now takes the best armour you know: Fel Armor, then Demon Armor, then Demon Skin.
- Every spell lists all its ranks, highest first, so each level gets a button with its best rank, and the button casts that rank.
- A spell whose name the game writes with its rank, such as "Create Healthstone (Major)", now shows its button. Before, the name check hid it.
- A spell is also found by its name in your spellbook when its ID on WoW Forever is not the one in our list, so a spell this client numbers differently still gets its button.
- New buttons: Summon Incubus, Inferno and Ritual of Doom in Demons, and the warlock mount (Dreadsteed, or Felsteed) in Utility.
- Spells that lack a reagent (a soul shard), lack mana or are on cooldown are dimmed, as on the Main board. They light up again when ready.
- `/sk rows` lists the spells in your spellbook that no row has, with their IDs, and says when a button was found by name.

Healthstone and stones
- The Healthstone button counts and uses every Healthstone rank (Minor to Master, and the improved ones from talents). It used to know only the Minor one and used the stone by the name "Healthstone", which the other ranks do not have. It now uses the stone by its item ID.
- Stones are also recognised by their name ("Major Soulstone") and by the item link, the same way soul shards are, in case the item IDs differ on WoW Forever.
- The gem's left-click and the stone buttons create the best rank you know.

Delete
- Delete now says what it does: one shard per click ("Delete 1 of 3"), because the game lets one delete through per click. The button reads "Deleting..." until your bags show the shard gone, then it is ready for the next click. Before, it tried to delete them all in a row and then said the rest had failed.
- When the bags never show the shard gone, the chat says so and the button is ready again.
- With "Ask before deleting" on, the first click asks once; the clicks right after it do not ask again.

Summon queue
- Each row shows the person's zone when the game gives it, and the pop-up has the board's footer: your shard count and "needs 2 helpers at the portal".
- Summon reads "Summoning..." for a few seconds after you click it.
- In combat the pop-up no longer changes anything the game protects. Rows keep their person (so Summon can never be for someone else); one who leaves is greyed out as "left the queue", and one who joins is said in chat and added when combat ends.

Look (smoother)
- The round shapes are now smooth: circles, the orb's ring, the purple core, the glow and the Buffs, Demons and Utility symbols are small high-resolution pictures shipped with the addon, drawn with soft edges and scaled smoothly by the game. Before they were built from many small squares and thin bars, which looked pixely.
- The orb's ring fills as one smooth arc (two half rings turned into place) instead of 120 little segments.
- Hovering a group button, a spell button, the stone gem or the minimap button lights a circle, not a square.
- The armour and demon glow is a soft halo.
- Sizes and offsets are whole pixels, and the orb snaps to a whole pixel when you let go of it.
- The stone gem and the summon pop-up no longer draw over other windows (bags, the map, the spellbook). They sit in the orb's own layer, just above the orb.

Orb and minimap
- `/sk hide` and `/sk show` in combat wait until combat ends instead of being refused by the game. `/sk reset` and dragging already did.
- The minimap button is round, with Shardkeeper's own icon. The icon also shows in the addon list, and the addons button by the minimap (the addon compartment) opens the settings.

Development
- One bag handler for the whole addon: bag updates are bundled (0.1 seconds), and the bags are read once for the orb, the gem, the rows and the delete check. One bag walk (`Shards.Walk`) serves the shard count, the ring, the stones and `/sk shards`.
- One spell check (`Compat.KnownName` and `Compat.Resolve`) serves the rows, the gem and the stones. `Compat.IsSpellKnown` asks `C_SpellBook` first.
- The test client now counts a change to a frame that holds secure buttons (the orb, the rows, the summon pop-up) in combat, as the game refuses it. That found the summon queue problem above.
- The art is drawn by `tools/make_art.py` (Pillow, never shipped) into `Media/`: Circle (also the mask for round spell icons, in place of the game's portrait mask), Ring, RingHalf, Core, Glow, Shield, Horns and Gem. Power-of-two sizes, set with trilinear filtering.
- New: `Media/Icon.tga`, the TOC's `IconTexture` and `AddonCompartmentFunc`, `README.md`, `LICENSE`, `CHANGELOG_CURSEFORGE.md` and `.gitattributes`. Restart the game after copying (new file).
- 19 new tests, and the delete, queue and look tests rewritten for the new behaviour; 203 tests in total.
- Guesses, not yet checked in WoW Forever: the rank IDs for every spell and stone, Summon Incubus's ID (713) and its pet family name, the zone lookup, the cooldown and reagent functions, that the .tga art loads, and that this client has frame clipping (`SetClipsChildren`) and texture turning for the ring (without them the whole ring brightens with the share instead).

## 0.5.4

Look (cleaner, and closer to the Main board in `design/project/`)
- Under the orb there is now only the soulstone line, and the red Delete button when loose shards are over the limit. The "In soul bag / Loose" box and the "Within limit" box are gone. The two counts are in the orb's tooltip instead (hover the orb), with the loose count green or red.
- The orb ring is thinner and runs right out to the edge, with a thin dark line inside it, as on the board. The purple core is bigger and lit from the upper left with a soft gradient, in place of the two flat highlight circles.
- The shard total is the board's pale lilac white with a soft shadow, in place of a heavy black outline. It still turns amber and red.
- The stone gem is drawn as on the board: a dark disc with a bright ring in the state's colour (green, purple or grey) and the board's gem symbol. The count and the minutes are no longer printed on the gem; they are in the line under the orb ("Healthstone · 1", "Soulstone · 24m").
- The symbols on the Buffs, Demons and Utility buttons are traced from the board's own shield, horns and gem outlines, in place of the blocky shapes.

Development
- The tests for the counts box and the gem's number now check the tooltip and the line under the orb. 2 new tests in `tests/test_style.lua`; 184 tests in total.

## 0.5.3

Look (closer to the Main board in `design/project/`)
- The orb ring is now a smooth purple arc (120 thin segments, from the top and clockwise) that fills with how full your soul bags are. The shard total is bigger, with a SHARDS caption.
- The stone gem sits on the orb's lower right edge.
- Under the orb: the soulstone line ("Soulstone · 24m" and "on yourself", or the stone in your bags, or none), a dark box with "In soul bag" and "Loose N / max M", and the red Delete button when you are over the limit, or a "Within limit" box when not.
- The three group buttons (Buffs, Demons, Utility) are flat purple, red and green circles with a gold ring and a clean drawn symbol (shield, horns, gem). They sit just outside the orb's right edge so they never cover the shard count. "Rows open to: Left" puts them on the left.
- The groups start closed. Click a group button and its spells open in a row out beside it; click again to close. The ring is brighter gold while open. Hovering a group or a spell shows its name. Opening or closing waits until combat ends. A group with no spell you know has no button.
- Spell buttons are round with a bronze ring and the icon cut round; the Healthstone count sits in a small dark badge; the armour and demon glow is a gold ring.
- The Delete button, the summon queue pop-up (gold-bronze border, header band, class-coloured dots, purple Summon button) and the stone gem follow the board's colours.

Fixes
- The spell rows showed an error in game and never opened ("Cannot anchor protected frames to regions", repeated 100 times). The game does not let a frame that holds spell buttons be anchored to a texture or to another plain frame, and the new group buttons were exactly that. The rows and the stone gem are now anchored only to the orb frame and the rows frame, with their places worked out as offsets.
- A failed layout is now caught and said once in chat, and no longer repeats on every bag or aura update.

Development
- The test client now raises the same error when a protected frame is anchored to a texture or a plain frame, so this cannot come back unseen. 8 new tests; 182 tests in total.
- New `UI/Style.lua` (colours and drawn shapes), so restart the game after copying. Look tests are in `tests/test_style.lua`.
- Guesses, not yet seen in WoW Forever: the round mask texture (`Interface\CharacterFrame\TempPortraitAlphaMask`), the drawn symbols (the board has its own), the group button positions, and that the segment ring looks smooth.
- The look changes above were listed under "Unreleased" until 1.0.0; they first shipped in 0.5.3.


## 0.5.2

Fixes
- Soul shards in the reagent bag are now counted. On WoW Forever the soul bag can sit in the reagent bag slot, which the shard count did not look at. Shards there count as bagged, so they are never deleted. Healthstones and other stones in that bag are counted too.
- `/sk shards` lists the reagent bag as well.

Development
- 4 new tests in `tests/test_shards.lua`; 174 tests in total.
- Guess, not yet checked in WoW Forever: that the reagent bag is bag 5, and whether a soul bag there carries the soul bag flag. `/sk shards` shows both.

## 0.5.1

Fixes
- The orb showed 0 soul shards on WoW Forever although the soul bag was full. A shard is now recognised by its name as well as by its ID, and the ID is read from the item link when the game gives no ID field.
- `/sk shards` lists each bag (and whether it is a soul bag) and every item in it, with its ID, name and whether it counts as a shard. Send that output if the count is still wrong.
- The Settings window fits: it is wider, and the keyword box, its Add button and the listen row move up and down with the number of keywords, so there is no empty gap when the list is short.

Development
- 5 new tests in `tests/test_shards.lua`; 164 tests in total.
- Guesses, not yet checked in WoW Forever: the name "Soul Shard" for the shard item, and the soul bag family bit (4), which still decides only the soul/loose split.

## 0.5.0

Settings
- A Settings window with everything you can change: the most loose shards to keep, the Delete button, asking before a delete, the warning level, the gem's stone, the spell rows (which ones show, their size and whether they open to the left or the right), locking the orb, fading it out of combat, the soulstone and summon chat lines, the summon queue with its keywords and the channels it listens to.
- Open it with `/sk`, with the new minimap button, or by right-clicking the stone gem.
- Changes apply at once. Moving the orb, and changing the rows' size or direction, wait until combat ends.
- Saved settings fill in any missing value from the defaults, so an older saved file keeps what it has. A settings version number is saved with them.

Orb
- The orb can be locked: it then moves only while shift is held. Moving it is not done in combat.
- With "fade out of combat" on, the orb is faint out of combat until the mouse is over it.
- With "ask before deleting" on, the first click asks "Really delete N?" and a second click within five seconds deletes.
- The total turns amber when it is under the warning level, and the chat says so once.
- `/sk` now opens the settings. `/sk help` lists the other commands.

Soulstone and summons
- The chat says when your soulstone runs out, and can say in party or raid who you soulstoned.
- The summon line in party or raid can be turned off.
- The summon queue can be turned off, and listens to party, raid and whispers separately.

Development
- 39 new tests in `tests/test_settings.lua`; 151 tests in total. Two older tests changed to match: `/sk help` now lists the commands, and the gem keeps the default stone.
- Guesses, not yet checked in WoW Forever: the minimap button's place and look, the two-click confirm, the warning chat line, the right-click on the gem (read after the secure click), and the rows' size and direction on the secure buttons.

## 0.4.0

Summon queue
- When a group member types "123" or "summon" in party, raid or whispers, they join a queue pop-up under the orb. Each row shows the name in its class colour, the word typed, how long they have waited, a Summon button and an X.
- Summon targets that person, casts Ritual of Summoning and says in party or raid "Summoning <name>, please click". Whispers from people outside the group are summoned without that chat line.
- A person leaves the queue when they stand near you, or when you click X. Clear all empties the queue. The pop-up hides itself when the queue is empty, and shows up to six people at once.
- A person who joins during combat appears at once, but their Summon button only works after combat, so a click can never summon the wrong person.

Development
- 20 new tests in `tests/test_queue.lua`; 112 tests in total.
- Guesses, not yet checked in WoW Forever: the two keywords, the range (about 10 yards), the Ritual of Summoning spell ID, and the chat line.

## 0.3.2

Stone gem
- The gem's left click now casts the stone the same way the spell buttons do. The gem had its own click handler on top of the secure button, which the spell buttons do not have; that handler is gone. The gem and the spell buttons now share one button builder and one attribute setup (`UI/Rows.lua`), so they cannot drift apart again.
- Right-click on the gem does nothing for now; the tooltip says settings come in 0.5.

Development
- 4 new tests in `tests/test_gem.lua`; 92 tests in total. One test checks that the gem's attributes match the Create Soulstone button's.

## 0.3.1

Stone gem
- The gem on the orb's edge is now drawn: it sits on the disc's upper left corner, with a pale border so it shows even when empty, and above the orb and the rows, so the orb can no longer cover it. It takes the mouse, so hovering shows its tooltip and right-click prints its note.
- The left click also sets the helper attribute the spell rows use, so it behaves like them on WoW Forever.
- New `/sk gem status`: prints the stone, whether its create spell is known and the game's name for it, whether the gem is shown, and where it sits. Use it when the gem does not respond.

Development
- 3 new tests in `tests/test_gem.lua`; 91 tests in total. The test helper now clears the gem between tests.

## 0.3.0

Stone gem
- A gem on the upper left edge of the orb tracks one warlock stone: Healthstone, Soulstone, Spellstone or Firestone. It shows green, purple or grey, and the count of that stone in your bags is on it.
- Left-click creates the chosen stone, when your character knows its spell.
- Right-click will open settings in a later version; for now it only says so. Choose the stone with `/sk gem <type>`. The choice is kept per character, and the default is Soulstone.
- Hover the gem for the details.

Soulstone
- Casting a soulstone on a target starts a 30-minute timer, shown on the gem as green with the minutes left and the target's name on hover. It is kept through a reload. When the time runs out, the gem shows the soulstones in your bags.

Development
- 23 new tests in `tests/test_gem.lua` and `tests/test_soulstone.lua`; 88 tests in total.
- Guesses, not yet checked in WoW Forever: the item IDs for each stone, the create spell IDs for Spellstone and Firestone, the 30-minute duration, and the spell name "Soulstone Resurrection" that starts the timer.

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
