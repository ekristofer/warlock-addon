-- The look: the orb's ring, round shapes, the count badge, and that the drawing never touches a secure frame in combat.

local function lit(orb)
    local n = 0
    for _, t in ipairs(orb.segs) do
        if t.texture and t.texture[1] > 0.6 then n = n + 1 end
    end
    return n
end

test("the orb ring fills with the soul bag: 5 of 6 slots lights 100 of 120 segments", function()
    T.StandardBags()
    SK.Refresh()
    eq(#SK.orb.segs, 120)
    eq(SK.orb.lit, 100)
    eq(lit(SK.orb), 100)
end)

test("the ring is empty when there is no soul bag", function()
    Mock.SetBag(0, 0, 16, { { 6265, 3 } })
    SK.Refresh()
    eq(SK.orb.lit, 0)
    eq(lit(SK.orb), 0)
end)

test("ring segments lie along the ring: the first at the top, turned to follow it", function()
    local t = SK.orb.segs[1]
    local _, _, _, x, y = t:GetPoint()
    check(math.abs(x) < 1 and y > 50, "first segment at the top")
    eq(t.rotation, 0)
    check(SK.orb.segs[31].rotation ~= 0, "a quarter round it is turned")
end)

test("the orb's discs are cut round with a mask", function()
    check(SK.orb.core.masks and #SK.orb.core.masks == 1, "core is masked")
    check(SK.gem.fill.masks and #SK.gem.fill.masks == 1, "gem is round")
end)

test("under the orb: only the soulstone lines, and the Delete button when over the limit", function()
    T.StandardBags()
    SK.SetLimit(10)
    eq(SK.orb.within, nil, "no Within limit box")
    eq(SK.orb.box, nil, "no counts box")
    check(not SK.orb.delete:IsShown(), "no Delete within the limit")
    local tip = SK.OrbTooltip()
    eq(tip[3][2], "7 / max 10", "the loose count is in the tooltip")
    eq(tip[3][3][1], 0.65, "green within the limit")
    SK.SetLimit(4)
    check(SK.orb.delete:IsShown(), "Delete shown")
    eq(SK.OrbTooltip()[3][3][1], 1, "red over the limit")
    check(SK.orb.stoneTitle:GetText() ~= nil, "stone title set")
end)

test("the orb is as on the board: a thin ring out to the edge, a dark line, a gradient core", function()
    local _, _, _, x, y = SK.orb.segs[1]:GetPoint()
    local w, h = SK.orb.segs[1]:GetSize()
    check(y + h / 2 <= 60 and y + h / 2 >= 59, "the ring reaches the orb's edge")
    check(#SK.orb.glow >= 10, "the core is a gradient of discs")
    eq(SK.orb.core, SK.orb.glow[1], "the outermost disc is the core")
    local outer, inner = SK.orb.glow[1].texture, SK.orb.glow[#SK.orb.glow].texture
    check(inner[1] > outer[1] and inner[3] > outer[3], "lighter toward the middle")
    local _, _, _, ix, iy = SK.orb.glow[#SK.orb.glow]:GetPoint()
    check(ix < 0 and iy > 0, "the light spot is up and to the left")
end)

test("symbols are drawn from the board's paths, one bar per straight piece", function()
    local f = CreateFrame("Frame", nil, UIParent)
    local gem = SK.Style.Strokes(f, "gem", 16, 1.5, { 1, 1, 1 })
    eq(#gem, 6, "five sides and the crown line")
    check(#SK.Style.Strokes(f, "shield", 16, 1.5, { 1, 1, 1 }) >= 8, "the shield's curves are cut into pieces")
    check(#SK.Style.Strokes(f, "horns", 16, 1.5, { 1, 1, 1 }) >= 9, "horns: a bowl, a stem and a dome")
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

-- The groups: three round buttons just outside the orb, closed at first, each opening a row of spells beside it.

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

groupTest("the groups start closed: the buttons show, the spells do not", function()
    closeAll()
    for _, rf in ipairs(SK.Rows.rows) do
        check(rf.cat:IsShown(), rf.key .. " group button shown")
        for _, b in ipairs(rf.buttons) do check(not b:IsShown(), "spell button hidden") end
    end
end)

groupTest("clicking a group button opens its spells beside it, and again closes them", function()
    closeAll()
    local demons = SK.Rows.rows[2]
    Mock.Click(demons.cat)
    check(demons.buttons[1]:IsShown(), "Imp shown")
    eq(SK.db.folded.demons, false)
    local p, rel, relPoint, x = demons:GetPoint()
    eq(p, "TOPLEFT")
    eq(rel, ShardkeeperRows, "anchored to the rows frame, never to the group button")
    local _, _, _, cx = demons.cat:GetPoint()
    check(x > cx + 20 and x < cx + 40, "starts just beyond the group button (orb-relative offsets)")
    Mock.Click(demons.cat)
    check(not demons.buttons[1]:IsShown(), "closed again")
end)

groupTest("the group buttons sit outside the orb's edge and never cover the count", function()
    closeAll()
    for _, rf in ipairs(SK.Rows.rows) do
        local _, _, _, x, y = rf.cat:GetPoint()
        -- the disc has radius 60 and the button with its ring about 18: no overlap needs a distance over 78
        check(math.sqrt(x * x + y * y) >= 78, rf.key .. " is clear of the disc")
    end
end)

groupTest("the group buttons are 36 apart, so open rows never touch", function()
    closeAll()
    local _, _, _, _, y1 = SK.Rows.rows[1].cat:GetPoint()
    local _, _, _, _, y2 = SK.Rows.rows[2].cat:GetPoint()
    local _, _, _, _, y3 = SK.Rows.rows[3].cat:GetPoint()
    check(y1 - y2 >= 36 and y2 - y3 >= 36, "36 or more between rows")
end)

groupTest("a group with no known spell has no button", function()
    closeAll()
    Mock.spells[698] = nil
    Mock.Fire("SPELLS_CHANGED")
    check(not SK.Rows.rows[3].cat:IsShown(), "Utility has nothing to open")
end)

groupTest("an open group's ring is brighter than a closed one's", function()
    closeAll()
    local g = SK.Rows.rows[2].cat
    local closed = g.ring.texture[1]
    Mock.Click(g)
    check(g.ring.texture[1] > closed, "brighter when open")
end)

groupTest("each group has a drawn symbol", function()
    for _, rf in ipairs(SK.Rows.rows) do
        check(rf.cat.glyph and #rf.cat.glyph >= 2, rf.key .. " symbol")
    end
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

groupTest("the summon queue sits under the orb", function()
    local _, rel = SK.Queue.frame:GetPoint()
    eq(rel, SK.orb)
end)

-- The game refuses to anchor a protected frame (one holding secure buttons) to a texture or to a plain frame such as a
-- group button. The mock raises the same error, so these tests fail if the addon ever does it again.

test("the mock refuses to anchor a protected frame to a texture or to a plain sibling", function()
    local parent = CreateFrame("Frame", nil, UIParent)
    local secure = CreateFrame("Button", nil, parent, "SecureUnitButtonTemplate")
    local plain = CreateFrame("Frame", nil, UIParent)
    local tex = parent:CreateTexture()
    check(not pcall(secure.SetPoint, secure, "CENTER", tex, "CENTER", 0, 0), "texture refused")
    check(not pcall(secure.SetPoint, secure, "CENTER", plain, "CENTER", 0, 0), "plain frame refused")
    check(pcall(secure.SetPoint, secure, "CENTER", parent, "CENTER", 0, 0), "its parent is fine")
    check(pcall(secure.SetPoint, secure, "CENTER", UIParent, "CENTER", 0, 0), "UIParent is fine")
    local holder = CreateFrame("Frame", nil, parent)
    CreateFrame("Button", nil, holder, "SecureUnitButtonTemplate")
    check(not pcall(holder.SetPoint, holder, "CENTER", plain, "CENTER", 0, 0), "a frame holding a secure button counts too")
end)

groupTest("laying out the rows anchors no protected frame to a region, whatever the side or size", function()
    closeAll()
    for _, rf in ipairs(SK.Rows.rows) do Mock.Click(rf.cat) end
    for _, side in ipairs({ "right", "left" }) do
        for _, size in ipairs({ 80, 100, 125 }) do
            SK.db.rows.open, SK.db.rows.size = side, size
            SK.Rows.Apply()
            eq(SK.Rows.lastError, nil, side .. " " .. size)
        end
    end
end)

groupTest("a bag or aura update that changes nothing does not lay the rows out again", function()
    closeAll()
    local calls, apply = 0, SK.Rows.Apply
    SK.Rows.Apply = function(...) calls = calls + 1 return apply(...) end
    for _ = 1, 20 do
        Mock.Fire("BAG_UPDATE", 0)
        Mock.Fire("UNIT_AURA", "player")
    end
    SK.Rows.Apply = apply
    eq(calls, 0)
end)

groupTest("a failed layout does not make every later event run it again", function()
    closeAll()
    local calls, apply = 0, SK.Rows.Apply
    local real = ShardkeeperRows.SetPoint
    ShardkeeperRows.SetPoint = function() error("boom") end
    SK.Rows.Apply()
    ShardkeeperRows.SetPoint = real
    check(SK.Rows.lastError ~= nil, "the failure is kept")
    SK.Rows.Apply = function(...) calls = calls + 1 return apply(...) end
    for _ = 1, 10 do Mock.Fire("BAG_UPDATE", 0) end
    SK.Rows.Apply = apply
    eq(calls, 0)
end)
