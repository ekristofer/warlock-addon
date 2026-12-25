# Shardkeeper

## 1.0.1

**Fixed**
- Error when dragging the orb in combat.
- The soulstone timer counts down by itself, names the right person and tells you when it runs out.
- Summon can no longer start the ritual for your previous target.
- Open spell rows no longer overlap at 125% size.
- Fade works with the group buttons, spell buttons and gem, and ends the moment a fight starts.
- Right-click no longer casts on buttons without a right-click action.
- The Healthstone button uses your best stone.
- People who leave the group leave the summon queue.
- Extra safety checks before a shard is deleted.
- Much less work when your bags change.
- Other classes no longer see the addon.

Restart the game after updating.

## 1.0.0

First full release.

**Highlights**
- Shard orb with a ring cut into one section per soul bag slot, an optional inner health and mana ring, and a hover card with health, mana and spell power.
- Four group buttons beside the orb: Buffs, Demons, Stones and Utility.
- Soulstone gem on the orb's edge: left-click uses the stone, right-click makes one.
- Summon queue, loose-shard limit with a Delete button, settings window, minimap button and `/sk`.
- Smooth art and new fonts. New files since the older betas, so restart the game after copying.

## 1.0.0-beta8

**New**
- The orb's ring has one section per soul bag slot; with no soul bag it fills toward a goal you set.
- Optional inner ring for mana, health, or both (split in half).
- Hover the orb for health, mana and spell power (general, shadow, fire).
- A new look for the settings window: gold border, two columns, nicer buttons.

## 1.0.0-beta7

**Changed**
- Missing armour pulses amber; the gold glow is only for the demon you have out.
- The stone line under the orb says "ready" or "not made" instead of a count.

## 1.0.0-beta6

**Fixed**
- More combat safety: buttons catch up after combat, hidden zones and chat refusals no longer raise errors, and any other blocked call shows one line instead of an error flood.
- A Soulstone used in combat is now tracked on the gem.

## 1.0.0-beta5

**New**
- Track Demons in the Utility group.

**Fixed**
- Error spam in combat with the Buffs group open ("Auras cannot be accessed when secret").
- Group buttons are evenly spaced around the orb.

## 1.0.0-beta4

**New**
- Utility stone buttons use your stone when you have one (left-click) and make one with right-click.

## 1.0.0-beta3

**Fixed**
- Error spam in combat ("a secret number value").

## 1.0.0-beta2

**New**
- Stone gem: left-click uses the stone, right-click makes one.
- Shard orb: left-click opens or closes all spell groups, right-click opens the settings.

**Fixed**
- Right-clicking the stone gem made a stone instead of doing something else.

## 1.0.0-beta1

First test version of 1.0.

**New**
- A soul shard orb: your total shards in the middle, a ring that fills with your soul bag, and the soul bag and loose counts when you hover it.
- A limit for loose shards. Over it, the count turns red and a Delete button removes the extra, one shard per click. Shards in a soul bag are never touched.
- A stone gem on the orb: green with the minutes left while your soulstone is on someone, purple when you have one in your bags, grey when you need to make one. Left-click makes one.
- Buffs, Demons and Utility buttons beside the orb. Click one to open its spells: your best armour (glows when it is missing), every demon you know (the active one outlined, right-click for Fel Domination), Healthstone (count; click makes one or uses it), stones, rituals, Eye of Kilrogg, Banish, Enslave and your mount. Spells you can't cast right now are dimmed.
- A summon queue: group members who type a keyword such as "123" pop up in a list with their zone and wait time, and one click summons them.
- A settings window, a minimap button and `/sk`.

**Fixed (since the test builds)**
- Demon Skin was missing from Buffs.
- Higher Healthstone ranks were not counted or used.
- Spells named with their rank, and spells with other IDs on WoW Forever, were hidden.
- The stone gem drew over other windows.
- Round buttons had square hover highlights, and the shapes looked pixely.
