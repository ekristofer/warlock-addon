-- Counting soul shards, the loose-shard limit, and the one-at-a-time delete queue. No frames here.

local S = SK.Shards

test("counts total, soul bag and loose shards", function()
    T.StandardBags()
    local scan = S.Scan(C_Container)
    eq(scan.total, 12, "total")
    eq(scan.soul, 5, "soul bag")
    eq(scan.loose, 7, "loose")
    eq(#scan.slots, 2, "two shard stacks")
end)

test("a normal bag's shards are loose, a soul bag's are not", function()
    Mock.SetBag(0, 0, 16, { { 6265, 4 } })
    local scan = S.Scan(C_Container)
    eq(scan.loose, 4)
    eq(scan.soul, 0)
end)

test("other items are not counted", function()
    Mock.SetBag(0, 0, 16, { { 2589, 20 }, { 6265, 1 } })
    eq(S.Scan(C_Container).total, 1)
end)

test("the limit counts loose shards only", function()
    T.StandardBags()
    local scan = S.Scan(C_Container)
    eq(S.Excess(scan, 7), 0, "exactly at the limit")
    eq(S.Excess(scan, 10), 0, "under the limit")
    eq(S.Excess(scan, 4), 3, "three over")
    eq(S.Excess(scan, 0), 7, "limit 0: every loose shard is extra")
end)

test("soul bag shards never count against the limit", function()
    Mock.SetBag(1, S.SOUL_BAG_FLAG, 6, { { 6265, 30 } })
    local scan = S.Scan(C_Container)
    eq(scan.soul, 30)
    eq(S.Excess(scan, 0), 0, "nothing loose, nothing extra")
end)

-- Runs one delete and returns what its confirmation said, after the next bag update.
local function deleteOne()
    local result = {}
    local ok, why = S.DeleteOne(function(confirmed, scan) result.confirmed, result.scan = confirmed, scan end, C_Container)
    result.ok, result.why = ok, why
    if ok then S.Confirm(false) end
    return result
end

test("one delete takes one shard from a stack, confirmed by the next rescan", function()
    T.StandardBags()  -- loose: 7 in one stack
    local r = deleteOne()
    eq(r.ok, true, "sent")
    eq(r.confirmed, true, "confirmed")
    eq(Mock.deleted, 1, "game saw one delete")
    eq(r.scan.loose, 6, "one less loose")
    eq(Mock.cursor, nil, "cursor empty")
    eq(S.IsWaiting(), false, "no longer waiting")
end)

test("one delete from a non-stacking shard (one per slot)", function()
    Mock.SetBag(0, 0, 16, { { 6265, 1 }, { 6265, 1 }, { 6265, 1 } })
    local r = deleteOne()
    eq(r.confirmed, true)
    eq(S.Scan(C_Container).loose, 2)
end)

test("a delete is not trusted at once: it waits for a bag update", function()
    T.StandardBags()
    local result
    local ok = S.DeleteOne(function(confirmed) result = confirmed end, C_Container)
    eq(ok, true)
    eq(result, nil, "no result before the bags are read")
    eq(S.IsWaiting(), true)
    local again, why = S.DeleteOne(function() end, C_Container)
    eq(again, false, "a second delete waits for the first")
    eq(why, "waiting")
    S.Confirm(false)
    eq(result, true)
end)

test("a delete the bags do not show is reported as not done after a moment", function()
    T.StandardBags()
    local split = C_Container.SplitContainerItem
    C_Container.SplitContainerItem = function() Mock.cursor = { itemID = 6265, count = 1 } end
    local result
    S.DeleteOne(function(confirmed) result = confirmed end, C_Container)
    C_Container.SplitContainerItem = split
    S.Confirm(false)
    eq(result, nil, "an update without the change keeps waiting")
    Mock.Flush(S.CONFIRM_SECS)
    eq(result, false, "then says it did not go through")
    eq(S.IsWaiting(), false)
end)

test("no delete in combat, with an item on the cursor, or with nothing loose", function()
    T.StandardBags()
    Mock.inCombat = true
    eq(select(2, S.DeleteOne(nil, C_Container)), "combat")
    Mock.inCombat = false
    Mock.cursor = { itemID = 2589, count = 1 }
    eq(select(2, S.DeleteOne(nil, C_Container)), "cursor")
    Mock.cursor = nil
    Mock.SetBag(0, 0, 16, {})
    eq(select(2, S.DeleteOne(nil, C_Container)), "none", "only soul bag shards left")
    eq(Mock.deleted, 0)
end)

test("a pick-up the game refuses is said, and nothing is deleted", function()
    Mock.pickupLimit = 0
    T.StandardBags()
    eq(select(2, S.DeleteOne(nil, C_Container)), "pickup")
    eq(Mock.deleted, 0)
end)

test("a delete never touches other items", function()
    Mock.SetBag(0, 0, 16, { { 2589, 10 }, { 6265, 6 } })
    deleteOne()
    local info = C_Container.GetContainerItemInfo(0, 1)
    eq(info.itemID, 2589, "linen still there")
    eq(info.stackCount, 10, "linen count unchanged")
end)

test("the scan counts the room in soul bags for the ring, in one bag walk", function()
    T.StandardBags()
    local scan = S.Scan(C_Container)
    check(scan.room > 0, "soul bag room counted: " .. scan.room)
end)

-- Soul shards by name, the item ID from a link, and /sk shards (0.5.1: 0.5.0 showed 0 shards on WoW Forever)

local function printedShards(text)
    for _, line in ipairs(Mock.prints) do
        if line:find(text, 1, true) then return true end
    end
    return false
end

test("a soul shard is counted by its name when the game uses an ID we do not know", function()
    Mock.itemNames[9999] = "Soul Shard"
    Mock.SetBag(0, 0, 16, { { 9999, 3 } })
    local scan = SK.Shards.Scan()
    eq(scan.total, 3, "counted")
    eq(scan.loose, 3, "in the backpack, so loose")
end)

test("the soul bag count holds shards found by name", function()
    Mock.itemNames[9999] = "Soul Shard"
    Mock.SetBag(1, SK.Shards.SOUL_BAG_FLAG, 6, { { 9999, 12 } })
    local scan = SK.Shards.Scan()
    eq(scan.total, 12)
    eq(scan.soul, 12, "in the soul bag")
    eq(scan.loose, 0)
end)

test("another item is not counted as a shard", function()
    Mock.itemNames[2589] = "Linen Cloth"
    Mock.SetBag(0, 0, 16, { { 2589, 4 } })
    eq(SK.Shards.Scan().total, 0)
end)

test("the item ID comes from the link when the game gives no ID field", function()
    eq(SK.Shards.ItemId({ hyperlink = "|cff9d9d9d|Hitem:4321::|h[Thing]|h|r" }), 4321)
    eq(SK.Shards.ItemId({ itemID = 6265 }), 6265)
    eq(SK.Shards.ItemId(nil), nil)
end)

test("/sk shards lists each bag with its family and marks the shards", function()
    Mock.itemNames[9999] = "Soul Shard"
    Mock.SetBag(1, SK.Shards.SOUL_BAG_FLAG, 6, { { 9999, 12 } })
    Mock.prints = {}
    SK.Slash("shards")
    check(printedShards("(soul bag)"), "soul bag named")
    check(printedShards("item 9999 Soul Shard x12 [shard]"), "item and shard listed")
end)

-- The reagent bag (bag 5) holds the soul bag on WoW Forever: its shards count as bagged and are never deleted (0.5.2)

test("shards in the reagent bag count as bagged, not loose", function()
    Mock.SetBag(5, 0, 98, { { 6265, 12 } })
    local scan = SK.Shards.Scan()
    eq(scan.total, 12, "counted")
    eq(scan.soul, 12, "bagged")
    eq(scan.loose, 0, "not loose")
end)

test("shards in the reagent bag are never over the loose limit, so never deleted", function()
    Mock.SetBag(5, 0, 98, { { 6265, 12 } })
    SK.SetLimit(0)
    eq(SK.Shards.Excess(SK.Shards.Scan(), SK.db.limit), 0, "no excess")
end)

test("a stone in the reagent bag is counted", function()
    Mock.SetBag(5, 0, 98, { { 5512, 2 } })
    eq(SK.Stones.Count("healthstone"), 2)
end)

test("/sk shards lists the reagent bag by name", function()
    Mock.SetBag(5, 0, 98, { { 6265, 12 } })
    Mock.prints = {}
    SK.Slash("shards")
    check(printedShards("bag 5: 98 slots"), "bag 5 listed")
    check(printedShards("(reagent bag)"), "named as the reagent bag")
    check(printedShards("item 6265"), "item listed")
end)

-- Delete safety and the one reading of the bags (1.0.1)

test("shards in a bag whose type the game hides are left alone", function()
    T.StandardBags()
    local free = C_Container.GetContainerNumFreeSlots
    C_Container.GetContainerNumFreeSlots = function(bag)
        if bag == 1 then return 0, Mock.Secret() end
        return free(bag)
    end
    local scan = S.Scan(C_Container)
    Mock.bags[0].items = {}
    local ok, why = S.DeleteOne(nil, C_Container)
    C_Container.GetContainerNumFreeSlots = free
    eq(scan.soul, 5, "counted as bagged")
    eq(scan.loose, 7, "the backpack still counts as loose")
    eq(ok, false)
    eq(why, "none")
    eq(Mock.deleted, 0)
end)

test("a pick-up that brings up something else is put back, not deleted", function()
    T.StandardBags()
    local split = C_Container.SplitContainerItem
    C_Container.SplitContainerItem = function() Mock.cursor = { itemID = 19019, count = 1 } end
    local ok, why = S.DeleteOne(nil, C_Container)
    C_Container.SplitContainerItem = split
    eq(ok, false)
    eq(why, "wrong")
    eq(Mock.deleted, 0)
    eq(Mock.cursor, nil)
    eq(S.IsWaiting(), false)
end)

test("a shard the game files under another ID can still be deleted", function()
    Mock.itemNames[9999] = "Soul Shard"
    Mock.SetBag(0, 0, 16, { { 9999, 1 } })
    eq(S.DeleteOne(nil, C_Container), true)
    eq(Mock.deleted, 1)
end)

-- Runs fn and returns how many times the bags were read (one read asks the size of all six bags).
local function reads(fn)
    local n, size = 0, C_Container.GetContainerNumSlots
    C_Container.GetContainerNumSlots = function(...) n = n + 1 return size(...) end
    fn()
    C_Container.GetContainerNumSlots = size
    return n / #S.Bags()
end

test("the bags are read once per bag update, and not at all for a spell, buff or cooldown event", function()
    Mock.spells[6201], Mock.spells[693], Mock.spells[28176] = "Create Healthstone", "Create Soulstone", "Fel Armor"
    Mock.Fire("SPELLS_CHANGED")
    Mock.itemNames[2589], Mock.itemNames[5512] = "Linen Cloth", "Minor Healthstone"
    Mock.SetBag(0, 0, 16, { { 6265, 7 }, { 2589, 3 }, { 5512, 1 } })
    Mock.onBags = nil -- from here only the game's own events say that the bags changed
    local ok, err = pcall(function()
        eq(reads(T.Bags), 1, "a bag update")
        for _, ev in ipairs({ "SPELL_UPDATE_USABLE", "SPELL_UPDATE_COOLDOWN" }) do
            eq(reads(function() Mock.Fire(ev) end), 0, ev)
        end
        eq(reads(function() Mock.Fire("UNIT_AURA", "player") end), 0, "UNIT_AURA")
        Mock.bags[0].items[1].stackCount = 9
        T.Bags()
        eq(SK.orb.total:GetText(), "9", "a bag update shows the new count")
        Mock.bags[0].items[1].stackCount = 8
        Mock.Fire("BAG_UPDATE", 0)
        eq(S.Scan().total, 8, "asked between the event and the bundled redraw: already the new bags")
        T.StartCombat()
        eq(reads(T.Bags), 1, "a bag update in combat")
        eq(reads(function() Mock.Fire("SPELL_UPDATE_USABLE") end), 0, "a spell event in combat")
        T.EndCombat()
    end)
    function Mock.onBags() S.Forget() end
    check(ok, tostring(err))
end)

test("health, mana and buff events are only asked for the player", function()
    local units = 0
    for _, f in ipairs(Mock.frames) do
        for ev, unit in pairs(f.events) do
            if ev:find("^UNIT_") then
                units = units + 1
                eq(unit, "player", ev)
            end
        end
    end
    check(units >= 8, "found the unit events: " .. units)
end)
