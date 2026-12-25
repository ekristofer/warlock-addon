-- The soulstone gem: our own soulstone cast starts a timer (green, with the target and minutes left),
-- soulstones in the bags show purple, and neither shows grey. The spell and item IDs are guesses.

local SOULSTONE_SPELL = 20707 -- any ID: the name the game gives it is what counts
local OTHER_SPELL = 688

local function cast(spellId, unit, target)
    Mock.targetName = target
    Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", unit or "player", "guid", spellId)
end

local function known()
    Mock.spells[SOULSTONE_SPELL] = "Soulstone Resurrection"
    Mock.spells[OTHER_SPELL] = "Summon Imp"
end

-- The gem's bright ring carries the state's colour (the fill is a dark shade of it).
local function colour(g)
    local c = g.border.colour
    return c[1], c[2], c[3]
end

test("a fresh character with no soulstone shows the grey gem", function()
    check(SK.gem ~= nil, "the gem is built at login")
    eq(SK.gem.status.state, "none")
    local r, g, b = colour(SK.gem)
    check(math.abs(r - g) < 0.1 and math.abs(g - b) < 0.1, "grey")
end)

test("a soulstone in the bags shows the purple gem and counts it", function()
    Mock.SetBag(1, 0, 16, { { 5232, 1 }, { 6265, 4 } })
    SK.UpdateGem()
    eq(SK.gem.status.state, "bag")
    eq(SK.gem.status.count, 1, "only soulstones count, not shards")
    local r, g, b = colour(SK.gem)
    check(r > 0.6 and b > 0.9 and g < 0.55, "purple")
end)

test("soulstones in several bags are added together", function()
    Mock.SetBag(1, 0, 16, { { 5232, 1 } })
    Mock.SetBag(2, 0, 16, { { 16895, 2 } })
    eq(SK.Soulstone.BagCount(), 3)
end)

test("our own soulstone cast turns the gem green with the target and minutes", function()
    known()
    cast(SOULSTONE_SPELL, "player", "Bob")
    eq(SK.gem.status.state, "out")
    eq(SK.gem.status.target, "Bob")
    eq(SK.gem.status.minutes, 30)
    eq(SK.orb.stoneTitle:GetText(), "Soulstone \194\183 30m", "minutes in the line under the orb")
    local r, g = colour(SK.gem)
    check(g > 0.8 and r < 0.5, "green")
end)

test("the minutes left count down", function()
    known()
    cast(SOULSTONE_SPELL, "player", "Bob")
    Mock.now = 10 * 60
    SK.UpdateGem()
    eq(SK.gem.status.minutes, 20)
    eq(SK.orb.stoneTitle:GetText(), "Soulstone \194\183 20m")
end)

test("a soulstone on the target wins over one in the bags", function()
    known()
    Mock.SetBag(1, 0, 16, { { 5232, 1 } })
    cast(SOULSTONE_SPELL, "player", "Bob")
    SK.UpdateGem()
    eq(SK.gem.status.state, "out")
end)

test("the timer ends after 30 minutes and the gem falls back to the bags", function()
    known()
    Mock.SetBag(1, 0, 16, { { 5232, 1 } })
    cast(SOULSTONE_SPELL, "player", "Bob")
    Mock.now = 30 * 60
    SK.UpdateGem()
    eq(SK.gem.status.state, "bag")
    eq(SK.db.soulstone, nil, "the expired soulstone is forgotten")
end)

test("with no soulstone out and none in the bags the gem is grey again", function()
    known()
    cast(SOULSTONE_SPELL, "player", "Bob")
    Mock.now = 31 * 60
    SK.UpdateGem()
    eq(SK.gem.status.state, "none")
end)

test("a cast by someone else, or another spell, does not start the timer", function()
    known()
    cast(SOULSTONE_SPELL, "target", "Bob")
    eq(SK.gem.status.state, "none", "other unit ignored")
    cast(OTHER_SPELL, "player", "Bob")
    eq(SK.gem.status.state, "none", "another spell ignored")
end)

test("a cast with no target names the player as the target", function()
    known()
    cast(SOULSTONE_SPELL, "player", nil)
    eq(SK.gem.status.target, "yourself")
end)

test("the timer survives a reload, because it is saved", function()
    known()
    cast(SOULSTONE_SPELL, "player", "Bob")
    Mock.now = 5 * 60
    Mock.Fire("ADDON_LOADED", "Shardkeeper")
    Mock.Fire("PLAYER_LOGIN")
    eq(SK.gem.status.state, "out")
    eq(SK.gem.status.minutes, 25)
end)

test("a rescue spell with a different name does not count as a soulstone", function()
    Mock.spells[SOULSTONE_SPELL] = "Create Soulstone"
    check(not SK.Soulstone.OnCast(SOULSTONE_SPELL, "Bob"), "not our spell")
    eq(SK.db.soulstone, nil)
end)

-- The clock, who the stone went on, and the message when it runs out (1.0.1)

local function said(text)
    local n = 0
    for _, line in ipairs(Mock.prints) do if line:find(text, 1, true) then n = n + 1 end end
    return n
end

test("the minutes count down by themselves", function()
    known()
    cast(SOULSTONE_SPELL, "player", "Bob")
    Mock.Flush(10 * 60)
    eq(SK.orb.stoneTitle:GetText(), "Soulstone \194\183 20m")
end)

test("a soulstone that runs out is said once, by itself", function()
    known()
    cast(SOULSTONE_SPELL, "player", "Bob")
    Mock.Flush(31 * 60)
    eq(said("your soulstone on Bob has run out"), 1)
    eq(SK.gem.status.state, "none")
end)

test("it is also said while the gem tracks another stone", function()
    known()
    cast(SOULSTONE_SPELL, "player", "Bob")
    SK.SetGemStone("healthstone")
    Mock.Flush(31 * 60)
    eq(said("your soulstone on Bob has run out"), 1)
    SK.SetGemStone("soulstone")
    eq(said("has run out"), 1, "and not again when the gem is switched back")
end)

test("one that ran out while you were away is forgotten without a word", function()
    SK.db.soulstone = { target = "Bob", startedAt = 0 }
    Mock.now = 3 * 24 * 3600
    SK.UpdateGem()
    eq(SK.db.soulstone, nil)
    eq(said("has run out"), 0)
end)

test("with an enemy targeted the stone went on you, also out of combat", function()
    known()
    SK.db.notify.soulstoneGroup = true
    Mock.group = { { name = "Ann X", token = "PALADIN" } }
    Mock.targetFriendly = false
    cast(SOULSTONE_SPELL, "player", "Grim Boar")
    eq(SK.db.soulstone.target, "yourself")
    eq(#Mock.sent, 0, "nothing said in group chat")
end)

test("a target changed during the cast does not change who got it", function()
    known()
    Mock.SetBag(1, 0, 16, { { 5232, 1 } })
    SK.Refresh()
    Mock.targetName = "Bob Priest"
    Mock.Click(SK.gem, "LeftButton")
    Mock.now = Mock.now + 3
    cast(SOULSTONE_SPELL, "player", "Cy Rogue")
    eq(SK.db.soulstone.target, "Bob Priest")
end)
