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

test("the category buttons are drawn, labelled in capitals, and fold the row", function()
    local rf = SK.Rows.rows[1]
    eq(rf.cat:GetText(), "BUFFS")
    Mock.Click(rf.cat)
    check(SK.Rows.IsFolded("buffs"), "folded after a click")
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
