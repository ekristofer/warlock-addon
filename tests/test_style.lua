-- The look: the orb's ring, round shapes, the count badge, and that the drawing never touches a secure frame in combat.

local function lit(orb)
    local n = 0
    for _, d in ipairs(orb.dots) do
        if d.texture and d.texture[1] > 0.6 then n = n + 1 end
    end
    return n
end

test("the orb ring fills with the soul bag: 5 of 6 slots lights 30 of 36 dots", function()
    T.StandardBags()
    SK.Refresh()
    eq(#SK.orb.dots, 36)
    eq(SK.orb.lit, 30)
    eq(lit(SK.orb), 30)
end)

test("the ring is empty when there is no soul bag", function()
    Mock.SetBag(0, 0, 16, { { 6265, 3 } })
    SK.Refresh()
    eq(SK.orb.lit, 0)
    eq(lit(SK.orb), 0)
end)

test("the orb's discs are cut round with a mask", function()
    check(SK.orb.core.masks and #SK.orb.core.masks == 1, "core is masked")
    check(SK.orb.dots[1].masks and #SK.orb.dots[1].masks == 1, "dots are masked")
    check(SK.gem.fill.masks and #SK.gem.fill.masks == 1, "gem is round")
end)

test("a spell button shows a count badge only when it has a count", function()
    for _, rf in ipairs(SK.Rows.rows) do
        for _, b in ipairs(rf.buttons) do
            if b.item.healthstone then
                check(not b.badge:IsShown(), "no badge without a Healthstone")
            end
        end
    end
end)

test("the Delete button is drawn red and disables in combat", function()
    T.StandardBags()
    SK.SetLimit(4)
    check(SK.orb.delete.fill ~= nil, "has its own fill")
    Mock.inCombat = true
    SK.Refresh()
    check(not SK.orb.delete:IsEnabled(), "disabled in combat")
    Mock.inCombat = false
end)

test("drawing the orb and rows in combat changes no secure frame", function()
    T.StandardBags()
    local before = Mock.protectedWrites
    Mock.inCombat = true
    SK.Refresh()
    SK.Rows.Refresh()
    Mock.Fire("BAG_UPDATE", 0)
    eq(Mock.protectedWrites, before)
    Mock.inCombat = false
end)

test("the queue pop-up has its panel, and a row has a class-coloured dot", function()
    Mock.group = { { name = "Aldrin Holloway", token = "PALADIN" } }
    Mock.Fire("CHAT_MSG_PARTY", "123", "Aldrin Holloway")
    local row = SK.Queue.rows[1]
    check(SK.Queue.frame.border ~= nil and SK.Queue.frame.head ~= nil, "panel border and header drawn")
    local c = SK.Queue.Entries()[1].colour
    eq(row.dot.texture[1], c[1])
    check(row.summon.border ~= nil, "Summon is drawn with a border")
    eq(row.summon.template, "SecureUnitButtonTemplate")
end)

-- The groups: three round icons on the orb, closed at first, each opening its spells under the orb.

local function groupTest(name, fn)
    test(name, function()
        Mock.spells[688] = "Summon Imp"
        Mock.spells[28176] = "Fel Armor"
        Mock.spells[698] = "Ritual of Summoning"
        Mock.Fire("SPELLS_CHANGED")
        fn()
    end)
end

local function closeAll()
    SK.db.folded = nil
    SK.Rows.Apply()
end

groupTest("the groups start closed: icons show, spell buttons do not", function()
    closeAll()
    local buffs, demons = SK.Rows.rows[1], SK.Rows.rows[2]
    check(buffs.cat:IsShown() and demons.cat:IsShown(), "group icons shown")
    for _, rf in ipairs(SK.Rows.rows) do
        for _, b in ipairs(rf.buttons) do check(not b:IsShown(), "spell button hidden") end
    end
    eq(ShardkeeperRows:GetHeight(), 0, "no height while closed")
end)

groupTest("clicking a group icon opens its spells under the orb, and again closes them", function()
    closeAll()
    local demons = SK.Rows.rows[2]
    Mock.Click(demons.cat)
    check(demons.buttons[1]:IsShown(), "Imp shown")
    eq(SK.db.folded.demons, false)
    local p, rel, relPoint = ShardkeeperRows:GetPoint()
    eq(rel, SK.orb, "under the orb")
    eq(relPoint, "BOTTOMLEFT")
    Mock.Click(demons.cat)
    check(not demons.buttons[1]:IsShown(), "closed again")
end)

groupTest("a group with no known spell has no icon", function()
    closeAll()
    Mock.spells[698] = nil
    Mock.Fire("SPELLS_CHANGED")
    check(not SK.Rows.rows[3].cat:IsShown(), "Utility has nothing to open")
end)

groupTest("an open group's ring is gold, a closed one bronze", function()
    closeAll()
    local g = SK.Rows.rows[2].cat
    local closed = g.ring.texture[1]
    Mock.Click(g)
    check(g.ring.texture[1] > closed, "brighter when open")
end)

groupTest("the group icons sit on the right of the orb, or the left when mirrored", function()
    closeAll()
    local _, _, _, x = SK.Rows.rows[1].cat:GetPoint()
    check(x > 0, "right side")
    SK.db.rows.open = "left"
    SK.Rows.Apply()
    _, _, _, x = SK.Rows.rows[1].cat:GetPoint()
    check(x < 0, "left side")
end)

groupTest("opening a group in combat waits until combat ends and touches no secure frame", function()
    closeAll()
    local demons = SK.Rows.rows[2]
    Mock.inCombat = true
    Mock.Click(demons.cat)
    check(not demons.buttons[1]:IsShown(), "not shown in combat")
    eq(Mock.protectedWrites, 0)
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    check(demons.buttons[1]:IsShown(), "shown after combat")
end)

groupTest("the summon queue sits under the spell rows", function()
    local _, rel = SK.Queue.frame:GetPoint()
    eq(rel, ShardkeeperRows)
end)
