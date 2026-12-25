-- The orb: the numbers, the red count and the Delete button, the click, combat, moving and /sk.

test("the orb shows the total, and its tooltip the bag and loose counts", function()
    T.StandardBags()
    SK.Refresh()
    eq(SK.orb.total:GetText(), "12")
    local tip = SK.OrbTooltip()
    eq(tip[2][1], "In soul bag")
    eq(tip[2][2], "5 of 6", "shards in the soul bag, of its slots")
    eq(tip[3][2], "7 / max " .. SK.db.limit)
end)

test("the orb refreshes when the bags change, once for a burst of bag updates", function()
    T.StandardBags()
    SK.Refresh()
    Mock.SetBag(0, 0, 16, { { 6265, 2 } })
    local scans = 0
    local scan = SK.Shards.Scan
    SK.Shards.Scan = function(...) scans = scans + 1 return scan(...) end
    for bag = 0, 4 do Mock.Fire("BAG_UPDATE", bag) end
    eq(SK.orb.total:GetText(), "12", "not yet: the updates are bundled")
    Mock.Flush(SK.BAG_DELAY)
    SK.Shards.Scan = scan
    eq(SK.orb.total:GetText(), "7", "read once the burst is over")
    eq(scans, 1, "five bag updates, one scan")
end)

test("over the limit: the count turns red and Delete says one goes per click", function()
    T.StandardBags()
    SK.SetLimit(4)
    local r, g = SK.orb.total:GetTextColor()
    check(r > 0.9 and g < 0.5, "count is red")
    check(SK.orb.delete:IsShown(), "delete button shown")
    eq(SK.orb.delete.text, "Delete 1 of 3")
end)

test("one extra shard is said in the singular", function()
    T.StandardBags()
    SK.SetLimit(6)
    eq(SK.orb.delete.text, "Delete 1 shard")
end)

test("at or under the limit: count is white and no Delete button", function()
    T.StandardBags()
    SK.SetLimit(7)
    local r, g = SK.orb.total:GetTextColor()
    check(r > 0.9 and g > 0.9, "count is white (the board's pale lilac white)")
    check(not SK.orb.delete:IsShown(), "no delete button")
end)

test("a click deletes one shard, which counts once the next bag update confirms it", function()
    T.StandardBags()
    SK.SetLimit(4)
    Mock.Click(SK.orb.delete)
    eq(Mock.deleted, 1, "one delete per click")
    eq(SK.orb.delete.text, "Deleting...", "waits for the bags")
    check(not SK.orb.delete:IsEnabled(), "a second click waits too")
    Mock.Click(SK.orb.delete)
    eq(Mock.deleted, 1, "nothing more while waiting")
    T.Bags()
    check(SK.orb.delete:IsEnabled(), "confirmed: ready for the next click")
    eq(SK.orb.delete.text, "Delete 1 of 2")
    eq(SK.orb.total:GetText(), "11")
end)

test("three clicks remove three extra shards and hide the button", function()
    T.StandardBags()
    SK.SetLimit(4)
    for _ = 1, 3 do
        Mock.Click(SK.orb.delete)
        T.Bags()
    end
    eq(Mock.deleted, 3)
    eq(SK.orb.total:GetText(), "9", "total after the deletes")
    check(not SK.orb.delete:IsShown(), "button hidden again")
    check(Mock.prints[#Mock.prints]:find("back at your limit (4)", 1, true), "said once at the end: " .. Mock.prints[#Mock.prints])
    eq(SK.orb.total:GetText(), "9")
    eq(SK.Shards.Scan().soul, 5, "the soul bag is untouched")
end)

test("a delete the bags never confirm is said in chat, and the button is back", function()
    T.StandardBags()
    SK.SetLimit(4)
    -- The game takes the pick-up and the delete but the bags do not change (as if the server refused it).
    local split = C_Container.SplitContainerItem
    C_Container.SplitContainerItem = function() Mock.cursor = { itemID = 6265, count = 1 } end
    Mock.Click(SK.orb.delete)
    C_Container.SplitContainerItem = split
    T.Bags()
    check(not SK.orb.delete:IsEnabled(), "a bag update without the change keeps waiting")
    Mock.Flush(SK.Shards.CONFIRM_SECS)
    check(Mock.prints[#Mock.prints]:find("did not delete the shard", 1, true), "honest message")
    eq(SK.orb.total:GetText(), "12", "count matches the bags")
    check(SK.orb.delete:IsEnabled(), "enabled again")
    eq(SK.orb.delete.text, "Delete 1 of 3")
end)

test("a delete with no bag update at all is checked by a rescan after a moment", function()
    T.StandardBags()
    SK.SetLimit(4)
    Mock.Click(SK.orb.delete)
    Mock.Flush(SK.Shards.CONFIRM_SECS)
    check(SK.orb.delete:IsEnabled(), "ready again")
    eq(SK.orb.delete.text, "Delete 1 of 2", "the rescan saw the shard gone")
end)

test("Delete is disabled in combat, and a click there deletes nothing", function()
    T.StandardBags()
    SK.SetLimit(4)
    Mock.inCombat = true
    SK.Refresh()
    check(not SK.orb.delete:IsEnabled(), "disabled in combat")
    Mock.Click(SK.orb.delete)
    eq(Mock.deleted, 0, "nothing deleted")
end)

test("leaving combat enables Delete again", function()
    T.StandardBags()
    SK.SetLimit(4)
    Mock.inCombat = true
    Mock.Fire("PLAYER_REGEN_DISABLED")
    check(not SK.orb.delete:IsEnabled(), "disabled in combat")
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    check(SK.orb.delete:IsEnabled(), "enabled out of combat")
end)

test("an item on the cursor stops the delete and says why", function()
    T.StandardBags()
    SK.SetLimit(4)
    Mock.cursor = { itemID = 2589, count = 1 }
    Mock.Click(SK.orb.delete)
    eq(Mock.deleted, 0)
    check(Mock.prints[#Mock.prints]:find("cursor", 1, true), "says why")
end)

test("a click in combat says so in chat", function()
    T.StandardBags()
    SK.SetLimit(4)
    Mock.inCombat = true
    SK.DeleteClicked()
    check(Mock.prints[#Mock.prints]:find("in combat"), "combat message")
    eq(Mock.deleted, 0)
end)

test("the orb is kept where it was dragged", function()
    Mock.Drag(SK.orb, "TOPLEFT", UIParent, "TOPLEFT", 300, -200)
    eq(SK.db.pos.point, "TOPLEFT")
    eq(SK.db.pos.x, 300)
    eq(SK.db.pos.y, -200)
    SK.orb:Hide()
    SK.orb = nil
    SK.BuildOrb()
    local point, _, _, x, y = SK.orb:GetPoint(1)
    eq(point, "TOPLEFT", "point after rebuild")
    eq(x, 300, "x after rebuild")
    eq(y, -200, "y after rebuild")
end)

test("/sk limit sets the limit; bad input is refused", function()
    SlashCmdList.SHARDKEEPER("limit 6")
    eq(SK.db.limit, 6)
    SlashCmdList.SHARDKEEPER("limit -2")
    eq(SK.db.limit, 6, "negative refused")
    SlashCmdList.SHARDKEEPER("limit 2.5")
    eq(SK.db.limit, 6, "fraction refused")
    SlashCmdList.SHARDKEEPER("limit lots")
    eq(SK.db.limit, 6, "word refused")
end)

test("/sk hide and show; /sk reset puts the orb back in the centre", function()
    SlashCmdList.SHARDKEEPER("hide")
    check(not SK.orb:IsShown(), "hidden")
    eq(SK.db.shown, false, "remembered")
    SlashCmdList.SHARDKEEPER("show")
    check(SK.orb:IsShown(), "shown")
    Mock.Drag(SK.orb, "TOPLEFT", UIParent, "TOPLEFT", 50, -50)
    SlashCmdList.SHARDKEEPER("reset")
    eq(SK.db.pos, nil, "saved place cleared")
    eq(SK.orb:GetPoint(1), "CENTER", "back at the centre")
end)

test("/sk hide and show in combat wait until combat ends, and touch nothing protected", function()
    Mock.inCombat = true
    SlashCmdList.SHARDKEEPER("hide")
    eq(Mock.protectedWrites, 0, "the orb holds secure buttons: no change in combat")
    check(SK.orb:IsShown(), "still shown in combat")
    eq(SK.db.shown, false, "the choice is saved")
    check(Mock.prints[#Mock.prints]:find("hides when combat ends", 1, true), "says so")
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    check(not SK.orb:IsShown(), "hidden after combat")
end)

test("/sk reset in combat waits until combat ends", function()
    Mock.Drag(SK.orb, "TOPLEFT", UIParent, "TOPLEFT", 50, -50)
    Mock.inCombat = true
    SlashCmdList.SHARDKEEPER("reset")
    eq(Mock.protectedWrites, 0)
    eq(SK.orb:GetPoint(1), "TOPLEFT", "not moved in combat")
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(SK.orb:GetPoint(1), "CENTER", "moved when combat ends")
end)

test("dragging the orb in combat does not start a move", function()
    SK.db.lock = false
    Mock.inCombat = true
    SK.orb.scripts.OnDragStart(SK.orb)
    eq(SK.orb.moving, nil, "no move")
    eq(Mock.protectedWrites, 0)
end)

-- Moving the orb around combat (1.0.1)

test("a drag across the orb in combat touches nothing protected and saves no place", function()
    Mock.inCombat = true
    Mock.MouseDrag(SK.orb, "CENTER", UIParent, "CENTER", 40, 0)
    eq(Mock.protectedWrites, 0)
    eq(SK.db.pos, nil)
end)

test("combat puts down an orb that is being moved, and letting go later does nothing", function()
    Mock.shift = true
    SK.orb.scripts.OnMouseDown(SK.orb, "LeftButton")
    SK.orb.scripts.OnDragStart(SK.orb)
    check(SK.orb.moving, "moving")
    SK.orb.points = { { "CENTER", UIParent, "CENTER", 25, 10 } } -- where the mouse has it now
    T.StartCombat()
    check(not SK.orb.moving, "put down before the game locks it")
    eq(SK.db.pos.x, 25, "and kept where it was")
    Mock.Drop(SK.orb, "CENTER", UIParent, "CENTER", 90, 0)
    eq(SK.db.pos.x, 25, "letting go in combat changes nothing")
    eq(Mock.protectedWrites, 0)
end)

test("a locked orb dragged without shift saves no place", function()
    Mock.MouseDrag(SK.orb, "CENTER", UIParent, "CENTER", 40, 0)
    eq(SK.db.pos, nil)
end)

test("/sk reset in combat is not undone by a drag in the same fight", function()
    Mock.Drag(SK.orb, "TOPLEFT", UIParent, "TOPLEFT", 50, -50)
    T.StartCombat()
    SK.Slash("reset")
    Mock.Drag(SK.orb, "TOPLEFT", UIParent, "TOPLEFT", 50, -50)
    T.EndCombat()
    eq(SK.orb:GetPoint(1), "CENTER")
    eq(SK.db.pos, nil, "no old place left for the next login")
end)

test("Delete is off from the first moment of combat, and on again after it", function()
    T.StandardBags()
    SK.SetLimit(4)
    T.StartCombat()
    check(not SK.orb.delete:IsEnabled(), "off, though the game locks a moment later")
    T.EndCombat()
    check(SK.orb.delete:IsEnabled(), "on again")
end)

test("only the disc takes the mouse, not the space under it", function()
    eq(SK.orb.hit[4], SK.orb:GetHeight() - 120, "clicks pass through below the disc")
end)

test("/sk limit takes whole numbers up to 999, as the window does", function()
    for _, bad in ipairs({ "1e999", "1000", "nan", "0x10", "" }) do
        SlashCmdList.SHARDKEEPER("limit " .. bad)
        eq(SK.db.limit, 10, bad .. " refused")
    end
    SlashCmdList.SHARDKEEPER("limit 999")
    eq(SK.db.limit, 999)
end)

test("a click on Delete that picks up something else deletes nothing and says so", function()
    T.StandardBags()
    SK.SetLimit(4)
    local split = C_Container.SplitContainerItem
    C_Container.SplitContainerItem = function() Mock.cursor = { itemID = 19019, count = 1 } end
    Mock.Click(SK.orb.delete)
    C_Container.SplitContainerItem = split
    eq(Mock.deleted, 0)
    eq(Mock.cursor, nil, "put back")
    check(Mock.prints[#Mock.prints]:find("nothing was deleted", 1, true), "says so")
end)

-- Other classes (1.0.1)

test("a character that is no warlock gets nothing at login, and /sk says why", function()
    SK.orb, SK.gem, SK.minimap, SK.window = nil, nil, nil, nil
    Mock.playerClass = "MAGE"
    Mock.prints = {}
    Mock.Fire("PLAYER_LOGIN")
    eq(SK.orb, nil, "no orb")
    eq(SK.minimap, nil, "no minimap button")
    eq(#Mock.prints, 0, "and no line about soul shards")
    T.Bags()
    T.StartCombat()
    T.EndCombat()
    SK.Slash("")
    check(Mock.prints[1]:find("warlock addon", 1, true), "says why")
    eq(SK.window, nil, "no settings window")
    SK.notWarlock = nil
end)
