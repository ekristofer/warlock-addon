-- The orb's ring and inner gauge (1.0.0-beta8): the ring cut into one section per soul bag slot (or per shard of the
-- goal when there is no soul bag), the thin inner ring for mana, health or both (split in half), and the hover card's
-- health, mana and spell power. Health and mana may be secret in combat: the gauge keeps its look until it can read
-- them again.

local SOUL = SK.Shards.SOUL_BAG_FLAG

local function shards(n)
    local items = {}
    for i = 1, n do items[i] = { 6265, 1 } end
    return items
end

local function shownTicks()
    local n = 0
    for _, t in ipairs(SK.orb.ticks) do if t:IsShown() then n = n + 1 end end
    return n
end

local function near(a, b) return math.abs(a - b) < 0.001 end

test("the ring has one section per soul bag slot", function()
    Mock.SetBag(1, SOUL, 16, shards(13))
    SK.Refresh()
    eq(SK.orb.sections, 16)
    eq(shownTicks(), 16)
    check(near(SK.orb.fill, 13 / 16), "fill " .. SK.orb.fill)
    eq(SK.orb.caption:GetText(), "SHARDS")
end)

test("the ticks sit on the ring, turned across it", function()
    Mock.SetBag(1, SOUL, 4, shards(1))
    SK.Refresh()
    local first, second = SK.orb.ticks[1], SK.orb.ticks[2]
    local _, _, _, x, y = first:GetPoint()
    check(near(x, 60) and near(y, -60 + 57.5), "the first tick at the top")
    eq(first.rotation, 0)
    _, _, _, x, y = second:GetPoint()
    check(near(x, 60 + 57.5) and near(y, -60), "the second at the right (a quarter round for 4 slots)")
    check(near(second.rotation, -math.pi / 2), "turned a quarter clockwise")
end)

test("sections can be turned off, and a very big bag stays smooth", function()
    Mock.SetBag(1, SOUL, 16, shards(4))
    SK.db.ring.sections = false
    SK.Refresh()
    eq(shownTicks(), 0)
    SK.db.ring.sections = true
    Mock.SetBag(1, SOUL, 36, shards(4))
    SK.Refresh()
    eq(shownTicks(), 0, "36 sections would be slivers")
end)

test("with no soul bag the ring fills toward the goal, one section per shard of it", function()
    Mock.SetBag(0, 0, 16, shards(7))
    SK.Refresh()
    eq(SK.db.ring.goal, 10, "the default goal")
    check(near(SK.orb.fill, 0.7), "7 of 10")
    eq(SK.orb.sections, 10)
    eq(SK.orb.caption:GetText(), "OF 10")
    eq(SK.orb.total:GetText(), "7")
end)

test("the inner ring is off by default", function()
    SK.Refresh()
    eq(SK.db.ring.inner, "none")
    check(not SK.orb.gaugeBack:IsShown(), "no gauge")
    check(not SK.orb.gauge[1]:IsShown() and not SK.orb.gauge[2]:IsShown(), "no halves")
end)

test("inner ring: mana fills clockwise from the top", function()
    SK.db.ring.inner = "mana"
    Mock.mana = { 3000, 5000 }
    SK.Refresh()
    check(SK.orb.gaugeBack:IsShown(), "the dim band shows")
    check(near(SK.orb.gaugeShare.mana, 0.6), "60%")
    eq(SK.orb.gauge[1].turned, 0, "the right half full")
    check(near(SK.orb.gauge[2].turned, 360 * 0.6 - 180), "the left half up to 216 degrees")
    eq(SK.orb.gauge[1].colour[3], SK.Style.C.mana[3], "blue")
    Mock.mana = { 1000, 5000 }
    Mock.Fire("UNIT_POWER_UPDATE", "player", "MANA")
    check(near(SK.orb.gauge[1].turned, 360 * 0.2 - 180), "follows the mana")
    check(not SK.orb.gauge[2]:IsShown(), "under half: the left half is off")
end)

test("inner ring: health, in green", function()
    SK.db.ring.inner = "health"
    Mock.health = { 1000, 4000 }
    SK.Refresh()
    check(near(SK.orb.gaugeShare.health, 0.25), "25%")
    eq(SK.orb.gauge[1].colour[2], SK.Style.C.health[2], "green")
    Mock.health = { 4000, 4000 }
    Mock.Fire("UNIT_HEALTH", "player")
    check(near(SK.orb.gaugeShare.health, 1), "full")
end)

test("inner ring: both, health on the left half and mana on the right, from the bottom up", function()
    SK.db.ring.inner = "both"
    Mock.health = { 2000, 4000 }
    Mock.mana = { 5000, 5000 }
    SK.Refresh()
    local right, left = SK.orb.gauge[1], SK.orb.gauge[2]
    check(near(left.turned, 90), "health half: the left half lit from 180 to 270 degrees")
    check(near(right.turned, 0), "mana full: the right half lit from 0 to 180")
    eq(left.colour[2], SK.Style.C.health[2])
    eq(right.colour[3], SK.Style.C.mana[3])
    check(SK.orb.gaugeTicks[1]:IsShown() and SK.orb.gaugeTicks[2]:IsShown(), "the two halves are cut apart")
    SK.db.ring.inner = "mana"
    SK.Refresh()
    check(not SK.orb.gaugeTicks[1]:IsShown(), "no cuts with one gauge")
end)

test("health and mana the game hides in combat keep the last look, then catch up", function()
    SK.db.ring.inner = "mana"
    Mock.mana = { 2500, 5000 }
    SK.Refresh()
    Mock.inCombat = true
    Mock.mana = { 500, 5000 }
    local ok, err = pcall(Mock.Fire, "UNIT_POWER_UPDATE", "player", "MANA")
    check(ok, tostring(err))
    check(near(SK.orb.gaugeShare.mana, 0.5), "kept while hidden")
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    check(near(SK.orb.gaugeShare.mana, 0.1), "updated after combat")
end)

test("the hover card has health, mana and spell power: general, shadow and fire", function()
    Mock.health, Mock.mana = { 3500, 4000 }, { 2000, 5000 }
    local rows = {}
    for _, l in ipairs(SK.OrbTooltip()) do rows[l[1]] = l[2] end
    eq(rows["Health"], "3500 / 4000")
    eq(rows["Mana"], "2000 / 5000")
    eq(rows["Spell power"], "+100", "general: the lowest school")
    eq(rows["Shadow spell power"], "+300")
    eq(rows["Fire spell power"], "+150")
end)

test("in combat a hidden value reads hidden", function()
    Mock.inCombat = true
    local rows = {}
    local ok, err = pcall(function()
        for _, l in ipairs(SK.OrbTooltip()) do rows[l[1]] = l[2] end
    end)
    check(ok, tostring(err))
    eq(rows["Health"], "hidden")
    eq(rows["Shadow spell power"], "hidden")
end)

test("a client with no spell power function leaves those lines out", function()
    local f = GetSpellBonusDamage
    GetSpellBonusDamage = nil
    local rows = {}
    for _, l in ipairs(SK.OrbTooltip()) do rows[l[1]] = l[2] end
    GetSpellBonusDamage = f
    eq(rows["Spell power"], nil)
    check(rows["Health"] ~= nil, "health still there")
end)

test("the settings window sets the sections, the goal and the inner ring", function()
    SK.OpenSettings()
    local c = SK.window.c
    Mock.Click(c.inner[4].b)
    eq(SK.db.ring.inner, "both")
    check(c.inner[4].b.selected, "Both is filled")
    check(SK.orb.gaugeBack:IsShown(), "the gauge shows at once")
    Mock.Click(c.goalPlus)
    eq(SK.db.ring.goal, 11)
    eq(c.goalValue:GetText(), "11")
    Mock.Click(c.sections)
    eq(SK.db.ring.sections, false)
    eq(Mock.protectedWrites, 0)
end)
