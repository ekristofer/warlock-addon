-- The look: the orb's ring, round shapes, the count badge, and that the drawing never touches a secure frame in combat.

test("the orb ring fills with the soul bag: 5 of 6 slots lights five sixths of the ring", function()
    T.StandardBags()
    SK.Refresh()
    check(math.abs(SK.orb.fill - 5 / 6) < 0.001, "share " .. SK.orb.fill)
    local right, left = SK.orb.halves[1], SK.orb.halves[2]
    check(right:IsShown() and left:IsShown(), "past half: both halves lit")
    eq(right.turned, 0, "the right half is whole")
    check(math.abs(left.turned - 120) < 0.01, "the left half turned to 300 degrees: " .. left.turned)
    check(math.abs(left.rotation + math.rad(120)) < 0.001, "turned clockwise (negative in the game)")
end)

test("under half full only the right half shows, turned back from the top", function()
    Mock.SetBag(1, SK.Shards.SOUL_BAG_FLAG, 8, { { 6265, 1 }, { 6265, 1 } })
    SK.Refresh()
    eq(SK.orb.fill, 0.25)
    check(SK.orb.halves[1]:IsShown(), "right half shown")
    check(not SK.orb.halves[2]:IsShown(), "left half hidden")
    eq(SK.orb.halves[1].turned, -90, "lights 0 to 90 degrees")
end)

test("with no soul bag and no goal the ring is empty", function()
    SK.db.ring.goal = 0
    Mock.SetBag(0, 0, 16, { { 6265, 3 } })
    SK.Refresh()
    eq(SK.orb.fill, 0)
    check(not SK.orb.halves[1]:IsShown() and not SK.orb.halves[2]:IsShown(), "nothing lit")
    eq(SK.orb.caption:GetText(), "SHARDS")
end)

test("each half ring is seen through its own half of the orb, a plain frame that clips", function()
    for i, t in ipairs(SK.orb.halves) do
        local clip = t:GetParent()
        eq(clip.clips, true, "clips its children")
        eq(clip.hasSecure, nil, "a plain frame, not protected")
        eq(clip.w, 60, "half the orb wide")
    end
    eq(SK.orb.canClip, true)
end)

test("the shapes are the shipped smooth art, tinted, with smooth filtering", function()
    eq(SK.orb.rim.tex, SK.Style.ART.ring)
    eq(SK.orb.core.tex, SK.Style.ART.core, "the core is the pre-drawn gradient")
    eq(SK.gem.fill.tex, SK.Style.ART.circle)
    check(SK.gem.fill.colour ~= nil, "tinted")
    eq(SK.gem.fill.filter, "TRILINEAR")
    for _, path in pairs(SK.Style.ART) do
        local file = path:gsub("^Interface\\AddOns\\", ""):gsub("\\", "/") .. ".blp"
        local f = io.open(file, "rb")
        check(f ~= nil, file .. " ships")
        if f then
            local head = f:read(20)
            local magic, kind, colour, _, _, mips, w, h = string.unpack("<c4I4BBBBI4I4", head)
            eq(magic, "BLP2", file)
            eq(colour, 3, file .. " is uncompressed")
            eq(mips, 1, file .. " has mipmaps")
            check(kind == 1 and w & (w - 1) == 0 and h & (h - 1) == 0, file .. " is a power of two")
            f:close()
        end
    end
end)

test("the count and the small capitals use the boards' shipped fonts", function()
    eq(SK.orb.total.font[1], SK.Style.FONTS.display)
    eq(SK.orb.caption.font[1], SK.Style.FONTS.label)
    for _, path in pairs(SK.Style.FONTS) do
        local f = io.open((path:gsub("^Interface\\AddOns\\", ""):gsub("\\", "/")), "rb")
        check(f ~= nil, path .. " ships")
        if f then f:close() end
    end
end)

test("a font the game won't take falls back to the game's own", function()
    local tried = {}
    local fs = { SetFont = function(_, path) tried[#tried + 1] = path return path == STANDARD_TEXT_FONT end }
    local had = STANDARD_TEXT_FONT
    STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    SK.Style.Font(fs, "display", 40)
    STANDARD_TEXT_FONT = had
    eq(tried[2], "Fonts\\FRIZQT__.TTF")
end)

test("spell icons are cut round with the shipped circle", function()
    local b = SK.Rows.rows[1].buttons[1]
    check(b.icon.masks and #b.icon.masks == 1, "masked")
    eq(b.icon.mask.tex, SK.Style.ART.circle)
end)

test("every hover highlight is round: groups, spell buttons, the gem and the minimap button", function()
    local list = { SK.Rows.rows[1].cat, SK.Rows.rows[1].buttons[1], SK.gem, SK.minimap }
    for i, b in ipairs(list) do
        local hl = b:GetHighlightTexture()
        check(hl ~= nil and hl.tex == SK.Style.ART.circle, "round highlight " .. i)
    end
end)

test("sizes and offsets are whole pixels", function()
    for _, rf in ipairs(SK.Rows.rows) do
        local _, _, _, x, y = rf.cat:GetPoint()
        if x then eq(x, math.floor(x), rf.key .. " x") eq(y, math.floor(y), rf.key .. " y") end
    end
    Mock.Drag(SK.orb, "CENTER", UIParent, "CENTER", 10.4, -3.6)
    eq(SK.db.pos.x, 10)
    eq(SK.db.pos.y, -4)
    local _, _, _, x = SK.orb:GetPoint()
    eq(x, 10, "the orb snaps to the saved whole pixel")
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

test("a spell button shows a count badge only when it has a count", function()
    for _, rf in ipairs(SK.Rows.rows) do
        for _, b in ipairs(rf.buttons) do
            check(not b.badge:IsShown(), "no badge with empty bags")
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
    eq(row.dot.colour[1], c[1])
    check(row.summon.border ~= nil, "Summon is drawn with a border")
    eq(row.summon.template, "SecureUnitButtonTemplate")
end)

-- The groups: three round buttons just outside the orb, closed at first, each opening a row of spells beside it.

local function groupTest(name, fn)
    test(name, function()
        Mock.spells[688] = "Summon Imp"
        Mock.spells[28176] = "Fel Armor"
        Mock.spells[698] = "Ritual of Summoning"
        Mock.spells[693] = "Create Soulstone"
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
        -- measured from the disc's centre, 60 px in from the orb's top left corner. The disc has radius 60 and the
        -- button with its ring about 18: no overlap needs a distance over 78
        x, y = x - 60, y + 60
        check(math.sqrt(x * x + y * y) >= 78, rf.key .. " is clear of the disc")
    end
end)

groupTest("the group buttons are 32 or more apart in height, so open rows never overlap", function()
    closeAll()
    local _, _, _, _, y1 = SK.Rows.rows[1].cat:GetPoint()
    local _, _, _, _, y2 = SK.Rows.rows[2].cat:GetPoint()
    local _, _, _, _, y3 = SK.Rows.rows[3].cat:GetPoint()
    local _, _, _, _, y4 = SK.Rows.rows[4].cat:GetPoint()
    check(y1 - y2 >= 32 and y2 - y3 >= 32 and y3 - y4 >= 32, "32 or more between rows")
end)

groupTest("a group with no known spell has no button", function()
    closeAll()
    Mock.spells[698] = nil
    Mock.Fire("SPELLS_CHANGED")
    check(not SK.Rows.rows[4].cat:IsShown(), "Utility has nothing to open")
end)

groupTest("an open group's ring is brighter than a closed one's", function()
    closeAll()
    local g = SK.Rows.rows[2].cat
    local closed = g.ring.colour[1]
    Mock.Click(g)
    check(g.ring.colour[1] > closed, "brighter when open")
end)

groupTest("each group has a drawn symbol", function()
    for _, rf in ipairs(SK.Rows.rows) do
        check(rf.cat.glyph and rf.cat.glyph.kind ~= nil, rf.key .. " symbol")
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
