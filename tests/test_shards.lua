-- Counting soul shards, the loose-shard limit, and the one-at-a-time delete queue. No frames here.

local S = SK.Shards

-- Runs the queue to its end and returns what the orb would report.
local function runQueue(limit)
    local result = {}
    S.StartQueue(function() return limit end, function() end, function(removed, reason)
        result.removed, result.reason = removed, reason
    end)
    Mock.Flush(60)
    return result
end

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

test("one delete takes one shard from a stack and confirms it by rescan", function()
    T.StandardBags()  -- loose: 7 in one stack
    local ok, why = S.DeleteOne(C_Container)
    eq(ok, true, "confirmed")
    eq(why, nil)
    eq(Mock.deleted, 1, "game saw one delete")
    eq(S.Scan(C_Container).loose, 6, "one less loose")
    eq(Mock.cursor, nil, "cursor empty")
end)

test("one delete from a non-stacking shard (one per slot)", function()
    Mock.SetBag(0, 0, 16, { { 6265, 1 }, { 6265, 1 }, { 6265, 1 } })
    local ok = S.DeleteOne(C_Container)
    eq(ok, true)
    eq(S.Scan(C_Container).loose, 2)
end)

test("the queue removes every extra shard, one confirmed delete per step", function()
    T.StandardBags()  -- loose 7
    local steps = {}
    local done = {}
    S.StartQueue(function() return 4 end,
        function(removed, left) steps[#steps + 1] = left end,
        function(removed, reason) done.removed, done.reason = removed, reason end)
    eq(Mock.deleted, 1, "first delete happens at once")
    Mock.Flush(60)
    eq(done.removed, 3, "three removed")
    eq(done.reason, "done")
    eq(S.Scan(C_Container).loose, 4, "back at the limit")
    eq(S.Scan(C_Container).soul, 5, "soul bag untouched")
    eq(steps[#steps], 0, "last step left none over")
    eq(S.IsQueueing(), false, "queue finished")
end)

test("the queue stops early when the game refuses the next delete, and reports only what went", function()
    -- The game lets one pick-up through; every later one is refused without an error.
    Mock.pickupLimit = 1
    T.StandardBags()  -- loose 7, limit 0 => 7 extra
    local result = runQueue(0)
    eq(result.removed, 1, "only one really removed")
    eq(result.reason, "pickup", "stopped, not claimed done")
    eq(S.Scan(C_Container).loose, 6, "bags agree with the report")
end)

test("the queue stops when combat starts", function()
    T.StandardBags()
    local done = {}
    S.StartQueue(function() return 4 end, function() Mock.inCombat = true end,
        function(removed, reason) done.removed, done.reason = removed, reason end)
    Mock.Flush(60)
    eq(done.reason, "combat")
    eq(done.removed, 1, "one delete before combat")
    eq(S.Scan(C_Container).loose, 6)
end)

test("the queue stops when something is on the cursor", function()
    T.StandardBags()
    local done = {}
    S.StartQueue(function() return 4 end, function() Mock.cursor = { itemID = 2589, count = 1 } end,
        function(removed, reason) done.removed, done.reason = removed, reason end)
    Mock.Flush(60)
    eq(done.reason, "cursor")
    eq(done.removed, 1)
end)

test("the queue reads the limit each step", function()
    T.StandardBags()  -- loose 7
    local limit = 5
    local done = {}
    S.StartQueue(function() return limit end,
        function(removed) if removed == 1 then limit = 6 end end,
        function(removed, reason) done.removed, done.reason = removed, reason end)
    Mock.Flush(60)
    eq(done.removed, 1, "limit raised after the first step stops the queue")
    eq(done.reason, "done")
end)

test("a second queue cannot start while one runs", function()
    T.StandardBags()
    local first = S.StartQueue(function() return 4 end, function() end, function() end)
    local second = S.StartQueue(function() return 4 end, function() end, function() end)
    eq(first, true)
    eq(second, false, "refused")
    Mock.Flush(60)
end)

test("nothing happens under the limit", function()
    T.StandardBags()
    local result = runQueue(20)
    eq(result.removed, 0)
    eq(result.reason, "done")
    eq(Mock.deleted, 0)
end)

test("a queue never touches other items", function()
    Mock.SetBag(0, 0, 16, { { 2589, 10 }, { 6265, 6 } })
    runQueue(0)
    local info = C_Container.GetContainerItemInfo(0, 1)
    eq(info.itemID, 2589, "linen still there")
    eq(info.stackCount, 10, "linen count unchanged")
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
