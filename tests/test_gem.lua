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
    eq(SK.db.gemStone, nil, "no change saved")
    eq(SK.Stones.Choice(), "soulstone")
end)

test("the gem counts the chosen stone in the bags, not the others", function()
    Mock.SetBag(1, 0, 16, { { 5512, 2 }, { 5232, 1 } })
    SK.SetGemStone("healthstone")
    eq(gemStatus().state, "bag")
    eq(gemStatus().count, 2)
    eq(gemStatus().title, "Healthstone")
    eq(SK.gem.label:GetText(), "2")
    SK.SetGemStone("spellstone")
    eq(gemStatus().state, "none", "no spellstone in the bags")
    eq(SK.gem.label:GetText(), "")
end)

test("the gem shows grey when the chosen stone is not in the bags", function()
    SK.SetGemStone("firestone")
    eq(gemStatus().state, "none")
    eq(SK.gem.fill.texture[3], 0.45)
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

test("right-click sets no action and says that settings come in 0.5", function()
    Mock.spells[693] = "Create Soulstone"
    SK.SetGemStone("soulstone")
    SK.gem.scripts.OnClick(SK.gem, "RightButton")
    eq(SK.gem:GetAttribute("type2"), nil, "no secure right-click action")
    check(lastPrint():find("0.5", 1, true), "says settings come in 0.5")
end)

test("the gem follows the stone when a spell is learned", function()
    SK.SetGemStone("spellstone")
    eq(SK.gem:GetAttribute("spell1"), nil)
    Mock.spells[2362] = "Create Spellstone"
    Mock.Fire("SPELLS_CHANGED")
    eq(SK.gem:GetAttribute("spell1"), "Create Spellstone")
end)
