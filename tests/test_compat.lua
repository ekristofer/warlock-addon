-- The compatibility layer and the safety around it: the rows must work whichever shape of game functions
-- the client has (WoW Forever: C_Spell and friends, no GetSpellInfo), and a problem with the rows must
-- never stop the orb. Every test starts with the modern shape (Mock.Reset); tests switch where needed.

local Compat = SK.Compat

local function known(list)
    for id, name in pairs(list) do Mock.spells[id] = name end
    Mock.Fire("SPELLS_CHANGED")
end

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
    error("no button for spell " .. spellId)
end

local function printed(text)
    for _, line in ipairs(Mock.prints) do
        if line:find(text, 1, true) then return true end
    end
    return false
end

test("modern client: GetSpellInfo is missing and the rows still build and cast by name", function()
    eq(GetSpellInfo, nil, "no GetSpellInfo here")
    known({ [688] = "Summon Imp" })
    local b = button("demons", 688)
    check(b:IsShown(), "shown")
    eq(b:GetAttribute("spell"), "Summon Imp")
    eq(b.icon.tex, "spell-688", "icon from C_Spell.GetSpellTexture")
end)

test("old client: the global functions work the same way", function()
    Mock.UseOldApi()
    eq(C_Spell, nil, "no C_Spell here")
    known({ [688] = "Summon Imp", [28176] = "Fel Armor" })
    check(button("demons", 688):IsShown(), "demon shown")
    local armour = button("buffs", 28176)
    check(armour.edge:IsShown(), "armour glows with no buff")
    Mock.auras = { "Fel Armor" }
    Mock.Fire("UNIT_AURA", "player")
    check(not armour.edge:IsShown(), "no glow once the buff is up (UnitBuff)")
    T.Healthstones(4)
    known({ [6201] = "Create Healthstone" })
    eq(button("utility", 6201).count:GetText(), "4", "count from the bags")
end)

test("modern client: armour glow uses C_UnitAuras, the Healthstone count the bags", function()
    known({ [28176] = "Fel Armor", [6201] = "Create Healthstone" })
    local armour = button("buffs", 28176)
    check(armour.edge:IsShown(), "glows with no buff")
    Mock.auras = { "Unending Breath", "Fel Armor" }
    Mock.Fire("UNIT_AURA", "player")
    check(not armour.edge:IsShown(), "no glow with the buff up")
    T.Healthstones(2)
    T.Bags()
    eq(button("utility", 6201).count:GetText(), "2")
end)

test("a client with none of the functions: nothing raises, the buttons stay hidden", function()
    Mock.UseBareApi()
    Mock.spells[688] = "Summon Imp"
    Mock.Fire("SPELLS_CHANGED")
    check(not button("demons", 688):IsShown(), "hidden")
    Mock.Fire("UNIT_AURA", "player")
    Mock.Fire("BAG_UPDATE", 0)
    check(not SK.Rows.rows[1].cat:IsShown(), "no group icon when there is nothing to open")
end)

test("no way to list buffs: the armour does not glow forever", function()
    Mock.UseBareApi()
    eq(Compat.HasBuff("Fel Armor"), nil)
    IsSpellKnown = function() return true end
    GetSpellInfo = function() return "Fel Armor" end
    Mock.Fire("SPELLS_CHANGED")
    check(button("buffs", 28176):IsShown(), "armour button shown")
    check(not button("buffs", 28176).edge:IsShown(), "no glow without a way to check")
end)

test("spell known: C_SpellBook is asked first, and the older functions after it", function()
    Mock.UseBareApi()
    eq(Compat.IsSpellKnown(688), false, "nothing to ask")
    local asked = {}
    C_SpellBook = { IsSpellKnown = function() asked[#asked + 1] = "C_SpellBook" return false end }
    IsSpellKnown = function() asked[#asked + 1] = "IsSpellKnown" return false end
    IsPlayerSpell = function(id) asked[#asked + 1] = "IsPlayerSpell" return id == 688 end
    eq(Compat.IsSpellKnown(688), true, "IsPlayerSpell finds it when the others say no")
    eq(table.concat(asked, ","), "C_SpellBook,IsSpellKnown,IsPlayerSpell", "the namespaced function first")
    asked = {}
    C_SpellBook = { IsSpellKnown = function() asked[#asked + 1] = "C_SpellBook" return true end }
    eq(Compat.IsSpellKnown(1), true)
    eq(table.concat(asked, ","), "C_SpellBook", "a yes from C_SpellBook ends the lookup")
end)

test("a wrong ID (the game has no such spell) hides the button on the modern client", function()
    Mock.spells[688] = nil
    known({ [697] = "Summon Voidwalker" })
    check(not button("demons", 688):IsShown(), "Imp hidden")
    check(button("demons", 697):IsShown(), "Voidwalker shown")
end)

test("/sk rows names the functions in use and why each button is hidden", function()
    known({ [688] = "Summon Imp", [697] = "Summon Voidwalker X" })
    Mock.prints = {}
    SK.Slash("rows")
    check(printed("spell names: C_Spell.GetSpellInfo"), "spell names function")
    check(printed("spell known: C_SpellBook.IsSpellKnown"), "spell known function")
    check(printed("buffs: C_UnitAuras.GetAuraDataByIndex"), "buffs function")
    check(printed("shown: Summon Imp [688] ok"), "Imp shown")
    check(printed("hidden: Summon Voidwalker [697] the game calls it 'Summon Voidwalker X'"), "name mismatch said")
    check(printed("Summon Succubus [712] not known"), "unknown spell said")
end)

test("/sk rows on a client with no functions says MISSING", function()
    Mock.UseBareApi()
    Mock.prints = {}
    SK.Slash("rows")
    check(printed("spell names: MISSING"), "spell names missing")
    check(printed("spell known: MISSING"), "spell known missing")
end)

test("/sk rows says to restart the game when the rows files did not load", function()
    local rows = SK.Rows
    SK.Rows = nil
    Mock.prints = {}
    SK.Slash("rows")
    SK.Rows = rows
    check(printed("Quit the game completely"), "restart hint")
end)

test("login without the rows code (old file list): the orb still works and the chat says to restart", function()
    local build = SK.BuildRows
    SK.BuildRows = nil
    T.StandardBags()
    SK.orb = nil
    Mock.prints = {}
    Mock.Fire("PLAYER_LOGIN")
    SK.BuildRows = build
    check(printed("Quit the game completely"), "restart hint")
    eq(SK.orb.total:GetText(), "12", "orb refreshed anyway")
end)

test("login when the rows fail to build: the orb still works and the chat shows the error", function()
    local build = SK.BuildRows
    SK.BuildRows = function() error("boom") end
    T.StandardBags()
    SK.orb = nil
    Mock.prints = {}
    Mock.Fire("PLAYER_LOGIN")
    SK.BuildRows = build
    check(printed("failed to build") and printed("boom"), "error in chat")
    eq(SK.orb.total:GetText(), "12", "orb refreshed anyway")
end)

test("/sk help lists /sk rows", function()
    Mock.prints = {}
    SK.Slash("help")
    check(printed("/sk rows"), "help mentions rows")
end)
