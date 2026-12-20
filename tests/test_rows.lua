-- The spell rows: which buttons show, the secure attributes, the armour glow, the demon outline, folding,
-- and that nothing secure changes in combat until it ends.

-- Marks the spells as known (ID -> the game's name) and tells the rows.
local function known(list)
    for id, name in pairs(list) do Mock.spells[id] = name end
    Mock.Fire("SPELLS_CHANGED")
end

-- The button that casts the spell with this ID in a row.
local function button(key, spellId)
    for _, rf in ipairs(SK.Rows.rows) do
        if rf.key == key then
            for _, b in ipairs(rf.buttons) do
                for _, v in ipairs(b.item.variants) do
                    if v.id == spellId then return b end
                end
            end
        end
    end
    error("no button for spell " .. spellId .. " in row " .. key)
end

test("a known spell shows its button and casts it by name", function()
    known({ [688] = "Summon Imp" })
    local b = button("demons", 688)
    check(b:IsShown(), "shown")
    eq(b:GetAttribute("type"), "spell")
    eq(b:GetAttribute("spell"), "Summon Imp")
end)

test("nothing known: every button is hidden", function()
    for _, rf in ipairs(SK.Rows.rows) do
        for _, b in ipairs(rf.buttons) do check(not b:IsShown(), "hidden: " .. b.name) end
    end
end)

test("a spell whose game name differs from the list is hidden, never cast", function()
    known({ [688] = "Summon Imp Old" })
    check(not button("demons", 688):IsShown(), "hidden")
end)

test("one armour button casts whichever armour is known", function()
    known({ [687] = "Demon Armor" })
    local b = button("buffs", 687)
    check(b:IsShown(), "Demon Armor shown")
    eq(b:GetAttribute("spell"), "Demon Armor")
end)

test("armour glows when missing and stops when it is up", function()
    known({ [28176] = "Fel Armor" })
    local b = button("buffs", 28176)
    check(b.edge:IsShown(), "glows with no armour")
    Mock.auras = { "Unending Breath", "Fel Armor" }
    Mock.Fire("UNIT_AURA", "player")
    check(not b.edge:IsShown(), "no glow with armour up")
end)

test("the active demon is outlined, the others are not", function()
    known({ [688] = "Summon Imp", [697] = "Summon Voidwalker" })
    Mock.pet = "Imp"
    Mock.Fire("UNIT_PET", "player")
    check(button("demons", 688).edge:IsShown(), "Imp outlined")
    check(not button("demons", 697).edge:IsShown(), "Voidwalker not outlined")
end)

test("right-click on a demon casts Fel Domination", function()
    known({ [688] = "Summon Imp", [18708] = "Fel Domination" })
    local b = button("demons", 688)
    eq(b:GetAttribute("type2"), "spell")
    eq(b:GetAttribute("spell2"), "Fel Domination")
end)

test("the Healthstone uses the stone when there is one, and creates one when not", function()
    known({ [6201] = "Create Healthstone" })
    local b = button("utility", 6201)
    eq(b:GetAttribute("spell"), "Create Healthstone")
    Mock.items[5512] = 2
    Mock.Fire("BAG_UPDATE", 0)
    eq(b:GetAttribute("type"), "item")
    eq(b:GetAttribute("item"), "Healthstone")
    eq(b.count:GetText(), "2", "count shown")
end)

test("folding a row hides its spell buttons and keeps its category button", function()
    known({ [698] = "Ritual of Summoning" })
    local b = button("utility", 698)
    check(b:IsShown(), "shown when open")
    SK.Rows.ToggleFold("utility")
    check(not b:IsShown(), "hidden when folded")
    eq(SK.Rows.IsFolded("utility"), true)
    SK.Rows.ToggleFold("utility")
    check(b:IsShown(), "shown again when opened")
end)

test("in combat, new spells and folding wait until combat ends and touch no secure frame", function()
    Mock.inCombat = true
    known({ [698] = "Ritual of Summoning" })
    SK.Rows.ToggleFold("utility")
    eq(Mock.protectedWrites, 0, "no secure frame changed in combat")
    check(not button("utility", 698):IsShown(), "not yet laid out")

    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    check(not button("utility", 698):IsShown(), "folded once combat ends")
    eq(Mock.protectedWrites, 0, "no protected write at any point")
end)

test("in combat, a Healthstone made or used waits for the end of combat", function()
    known({ [6201] = "Create Healthstone" })
    Mock.inCombat = true
    Mock.items[5512] = 3
    Mock.Fire("BAG_UPDATE", 0)
    local b = button("utility", 6201)
    eq(b:GetAttribute("type"), "spell", "attribute not changed in combat")
    eq(b.count:GetText(), "3", "count still updates")
    eq(Mock.protectedWrites, 0)

    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(b:GetAttribute("type"), "item", "changed once combat ends")
end)

test("the three rows are Buffs, Demons and Utility, in that order", function()
    local rows = SK.Rows.rows
    check(#rows == 3, "three rows")
    eq(rows[1].key, "buffs")
    eq(rows[2].key, "demons")
    eq(rows[3].key, "utility")
end)
