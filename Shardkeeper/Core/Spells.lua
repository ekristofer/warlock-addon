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

Spells.HEALTHSTONE = { id = 5512, name = "Healthstone" }        -- the item the Healthstone button uses
Spells.FEL_DOMINATION = { { id = 18708, name = "Fel Domination" } } -- right-click on a demon button

-- Each row: key (saved fold state), title (on the category button) and items in order.
-- An item has `variants` (the first one known is used). Extra fields:
--   armor = true     the row glows this button when the buff is missing
--   demon = "Imp"   outlined while that pet is out; right-click casts Fel Domination
--   healthstone = true  uses the Healthstone item when the bags have one, else creates one
Spells.ROWS = {
    {
        key = "buffs", title = "Buffs",
        items = {
            { armor = true, variants = {
                { id = 28176, name = "Fel Armor" },
                { id = 687, name = "Demon Armor" },
            } },
            { variants = { { id = 5697, name = "Unending Breath" } } },
            { variants = { { id = 2970, name = "Detect Invisibility" } } },
            { variants = { { id = 6229, name = "Shadow Ward" } } },
            { variants = { { id = 19028, name = "Soul Link" } } },
        },
    },
    {
        key = "demons", title = "Demons",
        items = {
            { demon = "Imp", variants = { { id = 688, name = "Summon Imp" } } },
            { demon = "Voidwalker", variants = { { id = 697, name = "Summon Voidwalker" } } },
            { demon = "Succubus", variants = { { id = 712, name = "Summon Succubus" } } },
            { demon = "Felhunter", variants = { { id = 691, name = "Summon Felhunter" } } },
            { demon = "Felguard", variants = { { id = 30146, name = "Summon Felguard" } } },
        },
    },
    {
        key = "utility", title = "Utility",
        items = {
            { healthstone = true, variants = { { id = 6201, name = "Create Healthstone" } } },
            { variants = { { id = 693, name = "Create Soulstone" } } },
            { variants = {
                { id = 2362, name = "Create Spellstone" },
                { id = 6366, name = "Create Firestone" },
            } },
            { variants = { { id = 698, name = "Ritual of Summoning" } } },
            { variants = { { id = 29893, name = "Ritual of Souls" } } },
            { variants = { { id = 126, name = "Eye of Kilrogg" } } },
            { variants = { { id = 710, name = "Banish" } } },
            { variants = { { id = 1098, name = "Enslave Demon" } } },
        },
    },
}
