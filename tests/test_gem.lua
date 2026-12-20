-- The stone gem: it tracks one chosen stone (saved, changed with /sk gem), counts that stone in the bags, and
-- its left click creates it through a secure spell attribute, set out of combat. Right-click only says that
-- settings come in 0.5. The item and spell IDs are guesses (see Core/Stones.lua).

local function lastPrint()
    return Mock.prints[#Mock.prints] or ""
end

local function gemStatus()
    return SK.gem.status
end

test("the gem tracks soulstones until the player picks another stone", function()
    eq(SK.Stones.Choice(), "soulstone")
    SK.Slash("gem healthstone")
    eq(SK.db.gemStone, "healthstone", "the choice is saved")
    eq(SK.Stones.Choice(), "healthstone")
end)

test("/sk gem with no stone lists the choices, with an unknown one it says so and keeps the choice", function()
    SK.Slash("gem")
    check(lastPrint():find("healthstone, soulstone, spellstone, firestone", 1, true), "lists the stones")
    SK.Slash("gem bogus")
    check(lastPrint():find("usage", 1, true), "usage message")
    eq(SK.db.gemStone, "soulstone", "no change saved: the filled-in default stays")
    eq(SK.Stones.Choice(), "soulstone")
end)

test("the gem counts the chosen stone in the bags, not the others", function()
    Mock.SetBag(1, 0, 16, { { 5512, 2 }, { 5232, 1 } })
    SK.SetGemStone("healthstone")
    eq(gemStatus().state, "bag")
    eq(gemStatus().count, 2)
    eq(gemStatus().title, "Healthstone")
    eq(SK.gem.look, "bag")
    eq(SK.orb.stoneTitle:GetText(), "Healthstone \194\183 2", "the count is in the line under the orb")
    SK.SetGemStone("spellstone")
    eq(gemStatus().state, "none", "no spellstone in the bags")
    eq(SK.gem.look, "none")
end)

test("the gem shows grey when the chosen stone is not in the bags", function()
    SK.SetGemStone("firestone")
    eq(gemStatus().state, "none")
    eq(SK.gem.look, "none")
    eq(SK.gem.symbol.kind, "gem", "the board's gem symbol")
    local f = SK.gem.fill.colour
    check(f[1] < 0.2 and f[2] < 0.2, "a dark fill, not a bright one")
end)

test("the soulstone timer only shows green on the soulstone choice", function()
    Mock.spells[20707] = "Soulstone Resurrection"
    Mock.targetName = "Bob"
    Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20707)
    eq(gemStatus().state, "out")
    SK.SetGemStone("healthstone")
    eq(gemStatus().state, "none", "the timer is not the healthstone")
    SK.SetGemStone("soulstone")
    eq(gemStatus().state, "out", "back on the soulstone, the timer is shown again")
end)

test("left-click creates the chosen stone when the character knows its spell", function()
    Mock.spells[6201] = "Create Healthstone"
    SK.SetGemStone("healthstone")
    eq(SK.gem:GetAttribute("type1"), "spell")
    eq(SK.gem:GetAttribute("spell1"), "Create Healthstone")
    eq(SK.gem:GetAttribute("type"), "spell", "plain form too")
    eq(SK.gem:GetAttribute("spell"), "Create Healthstone")
end)

test("a stone the character cannot create leaves the left click empty", function()
    SK.SetGemStone("firestone")
    eq(SK.gem:GetAttribute("type1"), nil)
    eq(SK.gem:GetAttribute("spell1"), nil)
end)

test("a create spell with a different name is not used", function()
    Mock.spells[6201] = "Something Else"
    SK.SetGemStone("healthstone")
    eq(SK.gem:GetAttribute("spell1"), nil, "the game's name must match")
end)

test("changing the stone in combat waits until combat ends", function()
    Mock.spells[693] = "Create Soulstone"
    Mock.spells[6201] = "Create Healthstone"
    SK.SetGemStone("soulstone")
    eq(SK.gem:GetAttribute("spell1"), "Create Soulstone")
    Mock.inCombat = true
    SK.SetGemStone("healthstone")
    eq(SK.gem:GetAttribute("spell1"), "Create Soulstone", "not changed in combat")
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(SK.gem:GetAttribute("spell1"), "Create Healthstone", "changed when combat ends")
end)

test("the gem has no Lua click handler, like the spell buttons, and no right-click action yet", function()
    Mock.spells[693] = "Create Soulstone"
    SK.SetGemStone("soulstone")
    eq(SK.gem.scripts.OnClick, nil, "a Lua OnClick on a secure button is what the rows do not have")
    eq(SK.gem:GetAttribute("type2"), nil, "no secure right-click action")
end)

test("the gem's left click uses the same attributes as the spell button for the same spell", function()
    Mock.spells[693] = "Create Soulstone"
    Mock.Fire("SPELLS_CHANGED")
    SK.SetGemStone("soulstone")
    local rowBtn
    for _, rf in ipairs(SK.Rows.rows) do
        for _, b in ipairs(rf.buttons) do
            for _, v in ipairs(b.item.variants) do
                if v.id == 693 then rowBtn = b end
            end
        end
    end
    check(rowBtn ~= nil, "the Create Soulstone row button exists")
    eq(SK.gem.template, rowBtn.template, "same template")
    for _, k in ipairs({ "type", "spell", "type1", "spell1", "helpbutton1", "type2", "spell2", "item1" }) do
        eq(SK.gem:GetAttribute(k), rowBtn:GetAttribute(k), k)
    end
end)

test("the gem follows the stone when a spell is learned", function()
    SK.SetGemStone("spellstone")
    eq(SK.gem:GetAttribute("spell1"), nil)
    Mock.spells[2362] = "Create Spellstone"
    Mock.Fire("SPELLS_CHANGED")
    eq(SK.gem:GetAttribute("spell1"), "Create Spellstone")
end)

test("the gem sits on the orb's lower right edge, above the orb and the rows", function()
    local p, rel, rp, x, y = SK.gem:GetPoint()
    eq(p, "CENTER")
    eq(rel, SK.orb, "anchored to the orb frame, not to a texture (the game refuses that for a secure button)")
    eq(rp, "TOPLEFT")
    local dx, dy = x - 60, y + 60 -- from the disc's centre
    check(dx > 0 and dy < 0, "lower right of the disc's centre")
    check(math.sqrt(dx * dx + dy * dy) < 65, "on the disc's edge, not off it")
    check(SK.gem:GetFrameLevel() > SK.orb:GetFrameLevel(), "raised above the orb")
    eq(SK.gem:GetFrameStrata(), SK.orb:GetFrameStrata(), "the orb's own strata, so other windows cover it")
    check(SK.Queue.frame:GetFrameStrata() ~= "HIGH", "the summon pop-up too")
    check(SK.gem:IsMouseEnabled(), "takes the mouse")
end)

test("left-click also sets the helpbutton like the spell rows", function()
    Mock.spells[693] = "Create Soulstone"
    SK.SetGemStone("soulstone")
    eq(SK.gem:GetAttribute("helpbutton1"), "spell1")
    SK.SetGemStone("firestone")
    eq(SK.gem:GetAttribute("helpbutton1"), nil, "cleared when the stone cannot be created")
end)

test("/sk gem status prints the stone, the spell, whether the gem is shown and where it is", function()
    Mock.spells[693] = "Create Soulstone"
    SK.SetGemStone("soulstone")
    local before = #Mock.prints
    SK.Slash("gem status")
    local text = table.concat(Mock.prints, "\n", before + 1, #Mock.prints)
    check(text:find("stone: Soulstone", 1, true), "names the stone")
    check(text:find("693 ok", 1, true), "says the spell is known: " .. text)
    check(text:find("27238 not known", 1, true), "and which ranks are not")
    check(text:find("Create Soulstone", 1, true), "gives the game's name")
    check(text:find("gem shown true", 1, true), "says the gem is shown")
    check(text:find("from the orb's top left", 1, true), "gives the position")
    for i = before + 1, #Mock.prints do
        check(#Mock.prints[i] < 255, "each chat line stays under 255 characters")
    end
end)

test("a stone is counted from its item link, or by its name when the ID is not in our list", function()
    Mock.bags[1] = { family = 0, numSlots = 16, items = { { hyperlink = "|Hitem:5232::|h[Minor Soulstone]|h", stackCount = 1 } } }
    eq(SK.Stones.Count("soulstone"), 1, "ID read from the link")
    Mock.itemNames[88888] = "Greater Soulstone"
    Mock.SetBag(2, 0, 16, { { 88888, 1 } })
    eq(SK.Stones.Count("soulstone"), 2, "and one known only by its name")
    Mock.itemNames[88889] = "Soulstone Fragment"
    Mock.SetBag(3, 0, 16, { { 88889, 1 } })
    eq(SK.Stones.Count("soulstone"), 2, "a name that only starts with the title does not count")
end)

test("the gem casts the best rank of the create spell this character knows", function()
    Mock.spells[693] = "Create Soulstone (Minor)"
    Mock.spells[20756] = "Create Soulstone (Greater)"
    Mock.Fire("SPELLS_CHANGED")
    SK.SetGemStone("soulstone")
    eq(SK.gem:GetAttribute("spell1"), "Create Soulstone (Greater)")
end)
