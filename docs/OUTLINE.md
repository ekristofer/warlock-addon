# Warlock addon (working title Shardkeeper): outline

Lean replacement for a bloated warlock addon (the Necrosis-style widget). Started 20 Dec 2026. Mockup: `design/` (canvas source; also live at https://claude.ai/artifact/YBBTFRY4jj2bZ1YoiNxtsc).

## Look
One small movable widget: a shard orb in the middle (total shards, soul bag vs loose, ring = how full the soul bag is, soulstone gem on its edge) and four round group buttons beside it, each opening a row of round spell buttons: Buffs, Demons, Stones, Utility.

## 1.0 features
1. Shard orb: total, in soul bag, loose.
2. Loose-shard limit: max for shards outside soul bags. Over it, count turns red and a Delete button appears ("Delete 1 of N": the game allows one delete per click, so each click removes one). Soul bag shards never touched.
3. Soulstone tracker: green + minutes left + target when out, purple when one is in the bag, grey when none.
4. Buffs: armor (glows when missing), Unending Breath, Detect Invisibility, Shadow Ward, Soul Link.
5. Demons: every known demon (Imp, Voidwalker, Succubus, Incubus, Felhunter, Felguard, Inferno, Ritual of Doom), active one outlined, right-click = Fel Domination.
6. Stones: Healthstone, Soulstone, Spellstone, Firestone (count; left-click uses one or makes one, right-click makes one). Utility: Ritual of Summoning, Ritual of Souls, Eye of Kilrogg, Track Demons, Banish, Enslave Demon, mount.
7. Summon queue: group members who type a keyword (e.g. "123"; keyword list in Settings, listen in Party/Raid/Whispers) join a queue pop-up. Rows: class-coloured name, zone, keyword, wait time, Summon (target + Ritual of Summoning), ✕. Removed when they arrive next to you; pop-up hides when empty.
8. Settings window, minimap button, `/sk`.

## Left out on purpose
DoT/curse timers, RP speeches, multiple skins, menu for every spell, trade automation.

## Maybe later
Low-shard sound, Banish/Enslave timers, optional group-chat lines for soulstone/summons.

## Technical notes
- Same setup as Telegnome: Core/UI/Features folders, tests/ with mock client, TOC version, GitHub Action zip, two changelogs, CurseForge.
- Spell buttons = SecureUnitButtonTemplate with numbered attributes (SecureActionButtonTemplate did not cast on WoW Forever; see CLAUDE.md); can't be created/moved/changed in combat, so queue layout changes until PLAYER_REGEN_ENABLED. Counts/timers update freely.
- Spells listed by ID with every rank (highest first), shown only if known; a name the game writes with its rank is accepted, and a spell not found by ID is looked up by name in the spellbook. Refresh on SPELLS_CHANGED.
- Soul bag detection via bag type (soul bag family flag) from the container API, plus the reagent bag (bag 5); shards = item 6265 or the name "Soul Shard". Stones by ID or name.
- Delete: PickupContainerItem + DeleteCursorItem from a real click, out of combat, cursor empty. Answered in game: one delete per click, so one shard per click, confirmed by the next bag update.
- Soulstone: own cast + target via UNIT_SPELLCAST_SUCCEEDED, timer; cooldown from the game.
- Summon queue: CHAT_MSG_PARTY/RAID/WHISPER (still fire with Telegnome hiding whispers). Summon buttons are secure: someone who joins in combat is said in chat and gets a row when combat ends.
- SavedVariables per character: position, size, limit, rows shown.

## Build order
0.1 orb + limit + Delete (riskiest first) · 0.2 rows as secure buttons · 0.3 soulstone gem · 0.4 summon queue · 0.5 settings/minimap/slash · 1.0 polish (done in 1.0.0), beta with friends, CurseForge.

## Look decisions (Kristofer, 2026-12-20)
Group buttons sit just outside the orb's rim (not a separate column), simple circles as on the mockup, closed by default; spells open in a row beside their button. Under the orb only the soulstone line and, over the limit, the red Delete: no soul bag box and no "Within limit" box (the counts are in the orb's tooltip). As clean as possible.
