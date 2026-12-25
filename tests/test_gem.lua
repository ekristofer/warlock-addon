-- The stone gem: it tracks one chosen stone (saved, changed with /sk gem), counts that stone in the bags, and
-- its left click uses it and its right click creates it, through secure attributes set out of combat. The item and spell IDs are guesses (see Core/Stones.lua).

local function lastPrint()
    return Mock.prints[#Mock.prints] or ""
end

local function known(list)
    for id, name in pairs(list) do Mock.spells[id] = name end
    Mock.Fire("SPELLS_CHANGED")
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
    eq(SK.orb.stoneTitle:GetText(), "Healthstone \194\183 ready", "no count: you carry one of each stone")
    eq(SK.orb.stoneSub:GetText(), "in your bags")
    known({ [2362] = "Create Spellstone" })
    SK.SetGemStone("spellstone")
    eq(gemStatus().state, "none", "no spellstone in the bags")
    eq(SK.gem.look, "none")
    eq(SK.orb.stoneTitle:GetText(), "Spellstone \194\183 not made")
    eq(SK.orb.stoneSub:GetText(), "right-click the gem to make one")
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

test("right-click creates the chosen stone when the character knows its spell", function()
    Mock.spells[6201] = "Create Healthstone"
    SK.SetGemStone("healthstone")
    eq(SK.gem:GetAttribute("type2"), "spell")
    eq(SK.gem:GetAttribute("spell2"), "Create Healthstone")
end)

test("no plain attributes, so the left click never casts the create spell (it did before 1.0.0-beta2)", function()
    Mock.spells[693] = "Create Soulstone"
    SK.SetGemStone("soulstone")
    for _, k in ipairs({ "type", "spell", "item", "spell1", "helpbutton1" }) do
        eq(SK.gem:GetAttribute(k), nil, k)
    end
end)

test("left-click uses the chosen stone from the bags by its item ID", function()
    Mock.spells[6201] = "Create Healthstone"
    SK.SetGemStone("healthstone")
    eq(SK.gem:GetAttribute("type1"), nil, "nothing to use with no stone")
    Mock.SetBag(1, 0, 16, { { 9421, 1 } })
    T.Bags()
    eq(SK.gem:GetAttribute("type1"), "item")
    eq(SK.gem:GetAttribute("item1"), "item:9421")
    eq(SK.gem:GetAttribute("spell2"), "Create Healthstone", "right-click still creates one")
end)

test("a Soulstone goes on a friendly target, else on yourself", function()
    SK.SetGemStone("soulstone")
    Mock.SetBag(1, 0, 16, { { 16896, 1 } })
    T.Bags()
    eq(SK.gem:GetAttribute("type1"), "macro")
    eq(SK.gem:GetAttribute("macrotext1"), "/use [@target,help,nodead][@player] item:16896")
    eq(SK.gem:GetAttribute("item1"), nil)
end)

test("a stone the character cannot create leaves the right click empty", function()
    SK.SetGemStone("firestone")
    eq(SK.gem:GetAttribute("type2"), nil)
    eq(SK.gem:GetAttribute("spell2"), nil)
end)

test("a create spell with a different name is not used", function()
    Mock.spells[6201] = "Something Else"
    SK.SetGemStone("healthstone")
    eq(SK.gem:GetAttribute("spell2"), nil, "the game's name must match")
end)

test("changing the stone in combat waits until combat ends", function()
    Mock.spells[693] = "Create Soulstone"
    Mock.spells[6201] = "Create Healthstone"
    SK.SetGemStone("soulstone")
    eq(SK.gem:GetAttribute("spell2"), "Create Soulstone")
    Mock.inCombat = true
    SK.SetGemStone("healthstone")
    eq(SK.gem:GetAttribute("spell2"), "Create Soulstone", "not changed in combat")
    eq(Mock.protectedWrites, 0)
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(SK.gem:GetAttribute("spell2"), "Create Healthstone", "changed when combat ends")
end)

test("the gem has no Lua OnClick, and right-click no longer opens the settings", function()
    eq(SK.gem.scripts.OnClick, nil, "a Lua OnClick on a secure button is what the rows do not have")
    -- A PostClick is allowed (it runs after the game's click); it only notes a Soulstone use.
    Mock.Click(SK.gem, "RightButton")
    check(not (SK.window and SK.window:IsShown()), "settings stay closed")
end)

test("the gem is the same secure button as the spell rows", function()
    eq(SK.gem.template, SK.Rows.TEMPLATE)
end)

test("the gem follows the stone when a spell is learned", function()
    SK.SetGemStone("spellstone")
    eq(SK.gem:GetAttribute("spell2"), nil)
    Mock.spells[2362] = "Create Spellstone"
    Mock.Fire("SPELLS_CHANGED")
    eq(SK.gem:GetAttribute("spell2"), "Create Spellstone")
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
    Mock.onBags()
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
    eq(SK.gem:GetAttribute("spell2"), "Create Soulstone (Greater)")
end)

-- 1.0.1

test("the hint does not tell a character to make a stone it can't make", function()
    eq(SK.orb.stoneSub:GetText(), "you can't make one yet")
    known({ [693] = "Create Soulstone" })
    eq(SK.orb.stoneSub:GetText(), "right-click the gem to make one")
end)

test("the gem finds a create spell that is only in the spellbook, as soon as it is learnt", function()
    local info = C_Spell.GetSpellInfo
    C_Spell.GetSpellInfo = function(id) if type(id) == "number" then return info(id) end end -- no lookup by name
    SK.SetGemStone("spellstone")
    Mock.book = { { "Life Tap", 1454 } }
    Mock.Fire("SPELLS_CHANGED")
    eq(SK.gem:GetAttribute("spell2"), nil)
    Mock.book = { { "Life Tap", 1454 }, { "Create Spellstone", 99001 } }
    known({ [99001] = "Create Spellstone" })
    eq(SK.gem:GetAttribute("spell2"), "Create Spellstone")
end)

test("the best stone in the bags is used, whatever the order in the bags", function()
    SK.SetGemStone("healthstone")
    Mock.SetBag(1, 0, 16, { { 5512, 1 }, { 9421, 1 }, { 5510, 1 } })
    T.Bags()
    eq(SK.gem:GetAttribute("item1"), "item:9421", "Major over Minor and Greater")
    eq(SK.Rows.rows[3].buttons[1]:GetAttribute("item1"), "item:9421", "the Healthstone button too")
    Mock.itemNames[77777] = "Master Healthstone"
    Mock.SetBag(2, 0, 16, { { 77777, 1 } })
    T.Bags()
    eq(SK.gem:GetAttribute("item1"), "item:77777", "also one ranked by its name")
end)

test("an open settings window follows /sk limit and /sk gem", function()
    SK.OpenSettings()
    SK.Slash("limit 6")
    eq(SK.window.c.limitValue:GetText(), "6")
    SK.Slash("gem firestone")
    eq(SK.window.c.gem[4].b.selected, true)
end)
