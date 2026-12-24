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

-- What a gauge bar shows: its share, read through the secret the addon was handed.
local function shows(bar) return Mock.Reveal(bar.value) / bar.max end

test("inner ring: mana fills the whole ring from the bottom up, though the value is secret", function()
    SK.db.ring.inner = "mana"
    Mock.mana = { 3000, 5000 }
    SK.Refresh()
    check(SK.orb.gaugeBack:IsShown(), "the dim band shows")
    for _, bar in ipairs(SK.orb.gauge) do
        check(bar:IsShown(), "both halves")
        check(issecretvalue(bar.value), "handed on untouched")
        check(near(shows(bar), 0.6), "60%")
        eq(bar.orientation, "VERTICAL")
        eq(bar.barColour[3], SK.Style.C.mana[3], "blue")
    end
    Mock.mana = { 1000, 5000 }
    Mock.Fire("UNIT_POWER_FREQUENT", "player", "MANA")
    check(near(shows(SK.orb.gauge[1]), 0.2), "follows the mana")
end)

test("inner ring: health, in green", function()
    SK.db.ring.inner = "health"
    Mock.health = { 1000, 4000 }
    SK.Refresh()
    check(near(shows(SK.orb.gauge[1]), 0.25), "25%")
    eq(SK.orb.gauge[2].barColour[2], SK.Style.C.health[2], "green")
    Mock.health = { 4000, 4000 }
    Mock.Fire("UNIT_HEALTH", "player")
    check(near(shows(SK.orb.gauge[2]), 1), "full")
end)

test("inner ring: both, health on the left half and mana on the right", function()
    SK.db.ring.inner = "both"
    Mock.health = { 2000, 4000 }
    Mock.mana = { 5000, 5000 }
    SK.Refresh()
    local right, left = SK.orb.gauge[1], SK.orb.gauge[2]
    check(near(shows(left), 0.5), "health")
    check(near(shows(right), 1), "mana")
    eq(left.barColour[2], SK.Style.C.health[2])
    eq(right.barColour[3], SK.Style.C.mana[3])
    check(SK.orb.gaugeTicks[1]:IsShown() and SK.orb.gaugeTicks[2]:IsShown(), "the two halves are cut apart")
    eq(SK.orb.gaugeTicks[1].w, SK.orb.ticks[1].w, "same width as the section dividers")
    SK.db.ring.inner = "mana"
    SK.Refresh()
    check(not SK.orb.gaugeTicks[1]:IsShown(), "no cuts with one gauge")
    SK.db.ring.inner = "none"
    SK.Refresh()
    check(not left:IsShown() and not right:IsShown(), "nothing again")
end)

test("the inner ring keeps following in combat", function()
    SK.db.ring.inner = "mana"
    Mock.mana = { 2500, 5000 }
    SK.Refresh()
    Mock.inCombat = true
    Mock.mana = { 500, 5000 }
    Mock.Fire("UNIT_POWER_UPDATE", "player", "MANA")
    check(near(shows(SK.orb.gauge[1]), 0.1), "live")
    eq(Mock.protectedWrites, 0)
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

test("in combat health and mana are still written, and hidden spell power reads hidden", function()
    Mock.inCombat = true
    Mock.health = { 3500, 4000 }
    local rows = {}
    for _, l in ipairs(SK.OrbTooltip()) do rows[l[1]] = l[2] end
    eq(rows["Health"], "3500 / 4000")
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
