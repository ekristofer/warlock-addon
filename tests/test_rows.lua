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

test("one armour button casts whichever armour is known: Demon Skin at low level", function()
    known({ [687] = "Demon Skin" })
    local b = button("buffs", 687)
    check(b:IsShown(), "Demon Skin shown (687 is Demon Skin, not Demon Armor)")
    eq(b:GetAttribute("spell"), "Demon Skin")
end)

test("the armour button moves up to Demon Armor, then Fel Armor, as they are learnt", function()
    known({ [687] = "Demon Skin", [696] = "Demon Skin" })
    local b = button("buffs", 687)
    eq(b:GetAttribute("spell"), "Demon Skin")
    known({ [706] = "Demon Armor", [1086] = "Demon Armor" })
    eq(b:GetAttribute("spell"), "Demon Armor")
    known({ [28176] = "Fel Armor" })
    eq(b:GetAttribute("spell"), "Fel Armor")
end)

test("a spell the game names with its rank in brackets still shows, and casts that rank", function()
    known({ [6201] = "Create Healthstone (Minor)", [11730] = "Create Healthstone (Major)" })
    local b = button("stones", 6201)
    check(b:IsShown(), "shown")
    eq(b:GetAttribute("spell"), "Create Healthstone (Major)", "the highest rank known")
end)

test("a spell this client files under another ID is found by its name", function()
    known({ [99713] = "Summon Incubus" })
    local b = button("demons", 713)
    check(b:IsShown(), "Summon Incubus shown although its ID differs")
    eq(b:GetAttribute("spell"), "Summon Incubus")
    check(table.concat(SK.Rows.Report(), "\n"):find("found by name, ID 99713", 1, true), "/sk rows says how it was found")
end)

test("the Demons row has the Incubus, Inferno and Ritual of Doom", function()
    known({ [713] = "Summon Incubus", [1122] = "Inferno", [18540] = "Ritual of Doom" })
    check(button("demons", 713):IsShown(), "Incubus")
    check(button("demons", 1122):IsShown(), "Inferno")
    check(button("demons", 18540):IsShown(), "Ritual of Doom")
end)

test("the Utility row has Track Demons, under either name", function()
    local function shown(name)
        for _, b in ipairs(SK.Rows.rows[4].buttons) do
            if b:IsShown() and b:GetAttribute("spell") == name then return true end
        end
        return false
    end
    known({ [5500] = "Sense Demons" })
    check(shown("Sense Demons"), "Sense Demons")
    known({ [5500] = "Track Demons" })
    check(shown("Track Demons"), "Track Demons")
end)

test("the Utility row has the mount: Dreadsteed over Felsteed", function()
    known({ [5784] = "Summon Felsteed" })
    local b = button("utility", 5784)
    eq(b:GetAttribute("spell"), "Summon Felsteed")
    known({ [23161] = "Summon Dreadsteed" })
    eq(b:GetAttribute("spell"), "Summon Dreadsteed")
end)

test("a spell that lacks a reagent or is on cooldown is dimmed, and bright again when ready", function()
    known({ [693] = "Create Soulstone", [698] = "Ritual of Summoning" })
    local stone, ritual = button("stones", 693), button("utility", 698)
    eq(stone.dimmed, false, "ready")
    Mock.unusable[693] = true
    Mock.cooldowns[698] = 600
    Mock.Fire("SPELL_UPDATE_USABLE")
    eq(stone.dimmed, true, "no shard: dimmed")
    eq(ritual.dimmed, true, "on cooldown: dimmed")
    eq(stone.icon.vertex[1], 0.4)
    Mock.cooldowns[698] = 1
    Mock.Fire("SPELL_UPDATE_COOLDOWN")
    eq(ritual.dimmed, false, "the global cooldown does not dim")
    Mock.inCombat = true
    Mock.unusable[693] = nil
    Mock.Fire("SPELL_UPDATE_USABLE")
    eq(stone.dimmed, true, "in combat the answer is secret: the button keeps its look")
    eq(Mock.protectedWrites, 0, "drawing only")
    Mock.inCombat = false
    Mock.Fire("SPELL_UPDATE_USABLE")
    eq(stone.dimmed, false, "updated after combat")
end)

test("/sk rows lists spellbook spells that no row has", function()
    Mock.book = { { "Life Tap", 1454 }, { "Shadow Bolt", 686 }, { "Summon Imp", 688 } }
    Mock.Fire("SPELLS_CHANGED")
    local text = table.concat(SK.Rows.Report(), "\n")
    check(text:find("on no row (2)", 1, true), "two unlisted: " .. text)
    check(text:find("Life Tap 1454", 1, true), "names them with their IDs")
    check(not text:find("Summon Imp 688", 1, true), "a listed spell is not repeated")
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
    local b = button("stones", 6201)
    eq(b:GetAttribute("spell"), "Create Healthstone")
    T.Healthstones(2)
    T.Bags()
    eq(b:GetAttribute("type"), "item")
    eq(b:GetAttribute("item"), "item:5512")
    eq(b.count:GetText(), "2", "count shown")
end)

test("any Healthstone rank is counted and used, also one known only by its name", function()
    known({ [6201] = "Create Healthstone" })
    local b = button("stones", 6201)
    Mock.itemNames[77777] = "Major Healthstone"
    Mock.SetBag(1, 0, 16, { { 9421, 1 }, { 77777, 1 } })
    T.Bags()
    eq(b.count:GetText(), "2", "both ranks counted")
    eq(b:GetAttribute("item"), "item:9421", "used by item ID")
    eq(b.tipName, "Healthstone")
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
    T.Healthstones(3)
    T.Bags()
    local b = button("stones", 6201)
    eq(b:GetAttribute("type"), "spell", "attribute not changed in combat")
    eq(b.count:GetText(), "3", "count still updates")
    eq(Mock.protectedWrites, 0)

    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(b:GetAttribute("type"), "item", "changed once combat ends")
end)

test("the four rows are Buffs, Demons, Stones and Utility, in that order", function()
    local rows = SK.Rows.rows
    check(#rows == 4, "four rows")
    eq(rows[1].key, "buffs")
    eq(rows[2].key, "demons")
    eq(rows[3].key, "stones")
    eq(rows[4].key, "utility")
end)

test("Stones holds the four stones, one button each, and Utility the rest", function()
    local function ids(key)
        for _, rf in ipairs(SK.Rows.rows) do
            if rf.key == key then
                local list = {}
                for _, b in ipairs(rf.buttons) do list[#list + 1] = b.item.variants[#b.item.variants].id end
                return list, rf
            end
        end
    end
    local stones = ids("stones")
    eq(#stones, 4, "four stone buttons")
    for _, rf in ipairs(SK.Rows.rows) do
        for _, b in ipairs(rf.buttons) do
            eq(b.item.stones ~= nil, rf.key == "stones", "only the Stones row holds stone buttons")
        end
    end
    check(SK.Style.CATEGORY.utility ~= SK.Style.CATEGORY.stones, "the groups have their own colours")
end)

-- Stone buttons (1.0.0-beta4): left-click uses the stone when the bags have one, else makes one; right-click makes one.

test("the Soulstone button uses a Soulstone from the bags on a friendly target, else on you", function()
    known({ [693] = "Create Soulstone" })
    local b = button("stones", 693)
    eq(b:GetAttribute("type1"), "spell", "none in the bags: makes one")
    eq(b:GetAttribute("spell1"), "Create Soulstone")
    Mock.SetBag(1, 0, 16, { { 5232, 1 } })
    T.Bags()
    eq(b:GetAttribute("type1"), "macro")
    eq(b:GetAttribute("macrotext1"), "/use [@target,help,nodead][@player] item:5232")
    eq(b:GetAttribute("spell1"), nil, "no spell on the left click")
    eq(b:GetAttribute("type2"), "spell", "right-click makes one")
    eq(b:GetAttribute("spell2"), "Create Soulstone")
    eq(b.count:GetText(), "1", "count badge")
    eq(b.tipName, "Soulstone")
end)

test("the Healthstone button: right-click still makes one while left-click uses one", function()
    known({ [6201] = "Create Healthstone" })
    local b = button("stones", 6201)
    T.Healthstones(1)
    T.Bags()
    eq(b:GetAttribute("type1"), "item")
    eq(b:GetAttribute("item1"), "item:5512")
    eq(b:GetAttribute("type2"), "spell")
    eq(b:GetAttribute("spell2"), "Create Healthstone")
end)

test("the Spellstone/Firestone button uses whichever of the two is in the bags", function()
    known({ [6366] = "Create Firestone" })
    local b = button("stones", 6366)
    eq(b:GetAttribute("spell1"), "Create Firestone")
    Mock.SetBag(1, 0, 16, { { 1254, 1 } })
    T.Bags()
    eq(b:GetAttribute("type1"), "item")
    eq(b:GetAttribute("item1"), "item:1254")
    eq(b:GetAttribute("spell2"), "Create Firestone")
    eq(b.count:GetText(), "1")
    eq(b.tipName, "Firestone")
end)

test("a stone in the bags shows its button even when this character cannot make one", function()
    Mock.SetBag(1, 0, 16, { { 5232, 1 } })
    T.Bags()
    Mock.Fire("SPELLS_CHANGED")
    local b = button("stones", 693)
    check(b:IsShown(), "shown to use the stone")
    eq(b:GetAttribute("type1"), "macro")
    eq(b:GetAttribute("type2"), "none", "nothing to make")
end)

test("a stone made in combat switches the button to using it after combat, with nothing protected changed", function()
    known({ [693] = "Create Soulstone" })
    local b = button("stones", 693)
    Mock.inCombat = true
    Mock.SetBag(1, 0, 16, { { 5232, 1 } })
    T.Bags()
    eq(b:GetAttribute("type1"), "spell", "unchanged in combat")
    eq(b.count:GetText(), "1", "the count updates at once")
    eq(Mock.protectedWrites, 0)
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(b:GetAttribute("type1"), "macro", "uses it after combat")
end)

test("the four group buttons sit clear of the orb, the gem and each other", function()
    local s = SK.Rows.SPOTS
    local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
    eq(#s, 4)
    for i = 1, 4 do
        eq(s[i][1], math.floor(s[i][1]), "whole pixels")
        eq(s[i][2], math.floor(s[i][2]), "whole pixels")
        check(math.abs(dist(s[i], { 0, 0 }) - 84) < 1, "all on one arc")
        check(dist(s[i], { 28, -53 }) >= 42, "clear of the soulstone gem")
        if i > 1 then
            check(s[i - 1][2] - s[i][2] >= 32, "open rows do not overlap")
            check(dist(s[i - 1], s[i]) >= 36, "the buttons do not touch")
            check(math.abs(dist(s[i - 1], s[i]) - dist(s[1], s[2])) < 1, "and are evenly spaced")
        end
    end
end)

test("a missing armour pulses amber; a demon that is out glows steady gold", function()
    known({ [28176] = "Fel Armor", [688] = "Summon Imp" })
    Mock.pet = "Imp"
    Mock.Fire("UNIT_PET", "player")
    local armour, imp = button("buffs", 28176), button("demons", 688)
    check(armour.edge:IsShown() and imp.edge:IsShown(), "both glow")
    eq(armour.glow, "missing")
    eq(imp.glow, "out")
    local a, g = armour.edge.colour, imp.edge.colour
    check(a[2] < 0.6 and g[2] > 0.7, "amber for missing, gold for out")
    check(armour.pulse:IsPlaying(), "missing armour pulses")
    check(not imp.pulse:IsPlaying(), "the demon's glow is steady")
    Mock.auras = { "Fel Armor" }
    Mock.Fire("UNIT_AURA", "player")
    check(not armour.edge:IsShown(), "no glow with armour up")
    check(not armour.pulse:IsPlaying(), "and no pulse")
end)

-- 1.0.1

-- Every row's middle and edges on screen, from the orb's top left corner, at a size in percent.
local function rowBoxes(size)
    SK.db.rows.size = size
    SK.Rows.Apply()
    local s, list = size / 100, {}
    for _, rf in ipairs(SK.Rows.rows) do
        if rf:IsShown() then
            local _, _, _, _, y = rf:GetPoint()
            local _, _, _, _, cat = rf.cat:GetPoint()
            list[#list + 1] = { top = y * s, bottom = (y - rf:GetHeight()) * s, cat = cat }
        end
    end
    return list
end

local function aSpellPerGroup()
    known({ [28176] = "Fel Armor", [688] = "Summon Imp", [6201] = "Create Healthstone", [698] = "Ritual of Summoning" })
end

test("open rows never overlap, at any size, and stay beside their group button", function()
    aSpellPerGroup()
    for _, size in ipairs({ 80, 100, 125 }) do
        local boxes = rowBoxes(size)
        eq(#boxes, 4)
        for i, b in ipairs(boxes) do
            if i > 1 then check(boxes[i - 1].bottom >= b.top - 0.01, size .. "%: row " .. i .. " overlaps the one above") end
            local off = math.abs((b.top + b.bottom) / 2 - b.cat)
            check(off <= (size > 100 and 6.51 or 0.01), size .. "%: row " .. i .. " is " .. off .. " px off its button")
        end
    end
end)

test("one open row sits exactly beside its button at every size, on both sides", function()
    aSpellPerGroup()
    for _, side in ipairs({ "right", "left" }) do
        SK.db.rows.open = side
        for i, key in ipairs({ "buffs", "demons", "stones", "utility" }) do
            SK.db.folded = { [key] = false }
            for _, size in ipairs({ 80, 100, 125 }) do
                local b = rowBoxes(size)[1]
                check(math.abs((b.top + b.bottom) / 2 - b.cat) < 0.01, key .. " at " .. size .. "%, " .. side)
            end
        end
    end
end)

test("the group buttons stay on their places at every size", function()
    aSpellPerGroup()
    for _, size in ipairs({ 80, 125 }) do
        for i, b in ipairs(rowBoxes(size)) do eq(b.cat, -60 + SK.Rows.SPOTS[i][2], "button " .. i .. " at " .. size .. "%") end
    end
end)

test("a click on the orb goes by the groups you can see", function()
    known({ [28176] = "Fel Armor", [688] = "Summon Imp" }) -- nothing in Stones and Utility
    SK.db.folded = { buffs = true, demons = true, stones = false, utility = false }
    SK.Rows.Apply()
    SK.Rows.ToggleAll()
    eq(SK.Rows.IsFolded("buffs"), false, "empty groups do not count as open: the first click opens")
    SK.db.rows.shown.demons = false
    SK.db.folded = { buffs = true, demons = false, stones = true, utility = true }
    SK.Rows.Apply()
    SK.Rows.ToggleAll()
    eq(SK.Rows.IsFolded("buffs"), false, "nor does a group switched off in the settings")
end)

test("a spell found only in the spellbook is cast at its highest known rank", function()
    local info = C_Spell.GetSpellInfo
    C_Spell.GetSpellInfo = function(id) if type(id) == "number" then return info(id) end end -- no lookup by name
    Mock.book = { { "Create Healthstone (Greater)", 99003 }, { "Create Healthstone (Major)", 99002 },
        { "Create Healthstone (Minor)", 99001 }, { "Create Healthstone (Master)", 99004 } }
    known({ [99001] = "Create Healthstone (Minor)", [99002] = "Create Healthstone (Major)",
        [99003] = "Create Healthstone (Greater)" }) -- Master is listed but not learnt
    eq(button("stones", 6201):GetAttribute("spell1"), "Create Healthstone (Major)")
end)

test("ranks compare by number, by word, and by nothing", function()
    local R = SK.Compat.Rank
    eq(R("Rank 7"), 7)
    check(R("Minor Healthstone") < R("Lesser Healthstone") and R("Lesser Healthstone") < R("Healthstone")
        and R("Healthstone") < R("Greater Healthstone") and R("Greater Healthstone") < R("Major Healthstone")
        and R("Major Healthstone") < R("Master Healthstone"), "Minor to Master")
    eq(R(nil), R("Healthstone"))
end)
