-- The spells on the three rows, listed by spell ID. Each variant is an ID with the name the game gives it.
-- A button is shown only when the spell is known AND the game's name for that ID matches, so a wrong ID
-- hides its button instead of casting some other spell.
--
-- GUESSED: the IDs and names below come from the usual warlock spell IDs and are NOT yet checked in
-- WoW Forever. Any that is wrong just hides its button. See the PR description.

local ADDON, ns = ...
local SK = ns.SK
local Spells = {}
SK.Spells = Spells

Spells.FEL_DOMINATION = { { id = 18708, name = "Fel Domination" } } -- right-click on a demon button

-- The stone spells, one entry per rank, highest rank first: the first rank the character knows is cast. Older clients
-- name each rank differently ("Create Healthstone (Major)"); the name check accepts that (Compat.KnownName).
local function ranks(base, ids)
    local list = {}
    for i, id in ipairs(ids) do list[i] = { id = id, name = base } end
    return list
end
Spells.CREATE = {
    healthstone = ranks("Create Healthstone", { 27230, 11730, 11729, 5699, 6202, 6201 }),
    soulstone = ranks("Create Soulstone", { 27238, 20757, 20756, 20755, 20752, 693 }),
    spellstone = ranks("Create Spellstone", { 28172, 17728, 17727, 2362 }),
    firestone = ranks("Create Firestone", { 27250, 17953, 17952, 17951, 6366 }),
}

local stoneSpells = {}
for _, v in ipairs(Spells.CREATE.spellstone) do stoneSpells[#stoneSpells + 1] = v end
for _, v in ipairs(Spells.CREATE.firestone) do stoneSpells[#stoneSpells + 1] = v end

-- Each row: key (saved fold state), title (on the category button) and items in order.
-- An item has `variants`, highest rank first (the first one known is used, so every level gets its best rank). Extra fields:
--   armor = true     the row glows this button when the buff is missing
--   demon = "Imp"   outlined while that pet is out; right-click casts Fel Domination
--   stones = { "healthstone" }  left-click uses that stone from the bags when there is one (any rank, the first key
--                               found), else creates one; right-click always creates one. Shows the count.
-- Variants for several spells at once, each { name, { IDs highest rank first } }, in the order given.
local function family(...)
    local list = {}
    for _, f in ipairs({ ... }) do
        for _, id in ipairs(f[2]) do list[#list + 1] = { id = id, name = f[1] } end
    end
    return list
end

Spells.ROWS = {
    {
        key = "buffs", title = "Buffs",
        items = {
            -- One armour button: the best armour known. Fel Armor, then Demon Armor, then Demon Skin (levels 1-19).
            -- 687 is Demon Skin, not Demon Armor: listing it as Demon Armor hid the button before 1.0.
            { armor = true, variants = family(
                { "Fel Armor", { 28189, 28176 } },
                { "Demon Armor", { 27260, 11735, 11734, 11733, 1086, 706 } },
                { "Demon Skin", { 696, 687 } }) },
            { variants = family({ "Unending Breath", { 5697 } }) },
            -- Vanilla has three spells (Lesser, plain, Greater); later clients one "Detect Invisibility" on ID 132.
            { variants = family(
                { "Detect Greater Invisibility", { 11743 } },
                { "Detect Invisibility", { 2970, 132 } },
                { "Detect Lesser Invisibility", { 132 } }) },
            { variants = family({ "Shadow Ward", { 28610, 11740, 11739, 6229 } }) },
            { variants = family({ "Soul Link", { 19028 } }) },
        },
    },
    {
        key = "demons", title = "Demons",
        items = {
            { demon = "Imp", variants = { { id = 688, name = "Summon Imp" } } },
            { demon = "Voidwalker", variants = { { id = 697, name = "Summon Voidwalker" } } },
            { demon = "Succubus", variants = { { id = 712, name = "Summon Succubus" } } },
            -- WoW Forever has the Incubus (Kristofer, 2026-12-20). GUESS: the retail ID 713 and the pet family
            -- "Incubus"; if the ID differs, the button is found by its name in the spellbook.
            { demon = "Incubus", variants = { { id = 713, name = "Summon Incubus" } } },
            { demon = "Felhunter", variants = { { id = 691, name = "Summon Felhunter" } } },
            { demon = "Felguard", variants = { { id = 30146, name = "Summon Felguard" } } },
            { demon = "Infernal", variants = { { id = 1122, name = "Inferno" } } },
            { demon = "Doomguard", variants = { { id = 18540, name = "Ritual of Doom" } } },
        },
    },
    {
        key = "utility", title = "Utility",
        items = {
            { stones = { "healthstone" }, variants = Spells.CREATE.healthstone },
            { stones = { "soulstone" }, variants = Spells.CREATE.soulstone },
            { stones = { "spellstone", "firestone" }, variants = stoneSpells },
            { variants = { { id = 698, name = "Ritual of Summoning" } } },
            { variants = { { id = 29893, name = "Ritual of Souls" } } },
            { variants = { { id = 126, name = "Eye of Kilrogg" } } },
            -- Kristofer calls it Track Demons; classic clients name the warlock spell Sense Demons (5500).
            -- GUESS: the ID; either name is accepted and the spellbook lookup finds it if the ID differs.
            { variants = family({ "Track Demons", { 5500 } }, { "Sense Demons", { 5500 } }) },
            { variants = family({ "Banish", { 18647, 710 } }) },
            { variants = family({ "Enslave Demon", { 11726, 11725, 1098 } }) },
            { variants = {
                { id = 23161, name = "Summon Dreadsteed" },
                { id = 5784, name = "Summon Felsteed" },
            } },
        },
    },
}
