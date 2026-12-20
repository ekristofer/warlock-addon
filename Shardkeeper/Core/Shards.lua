-- Soul shard counting, the loose-shard limit and deleting the extra one at a time. No frames here: the orb
-- calls these, and the tests call them with a stand-in for C_Container.

local ADDON, ns = ...
local SK = ns.SK
local Shards = {}
SK.Shards = Shards

Shards.ITEM_ID = 6265 -- Soul Shard
-- Bag family bit that marks a soul bag. GUESS: confirm in game with GetItemFamily / bag family.
Shards.SOUL_BAG_FLAG = 4

local function hasFlag(value, flag)
    return math.floor((value or 0) / flag) % 2 == 1
end

function Shards.IsSoulBag(family)
    return hasFlag(family, Shards.SOUL_BAG_FLAG)
end

local SHARD_NAME = "Soul Shard"
local nameCache = {}  -- item ID -> the game's name, once it is known

-- The item ID in a bag slot: the ID field the game gives, else the number in the item link.
function Shards.ItemId(info)
    if not info then return nil end
    if info.itemID then return info.itemID end
    if info.hyperlink then return tonumber(info.hyperlink:match("item:(%d+)")) end
    return nil
end

-- The game's name for an item, or nil while the client has not loaded it.
local function nameOf(itemID)
    if not itemID then return nil end
    if nameCache[itemID] then return nameCache[itemID] end
    local name
    if C_Item and C_Item.GetItemNameByID then name = C_Item.GetItemNameByID(itemID) end
    if not name and GetItemInfo then name = GetItemInfo(itemID) end
    if name then nameCache[itemID] = name end
    return name
end

-- Whether an item is a soul shard: by the ID we know, or else by the game's name for the item. The name check
-- is there because the ID was a guess that did not match on WoW Forever (0.5.0 showed 0 shards).
function Shards.IsShard(itemID)
    if not itemID then return false end
    if itemID == Shards.ITEM_ID then return true end
    return nameOf(itemID) == SHARD_NAME
end

-- The reagent bag is bag 5 (as on retail). On WoW Forever the soul bag can sit in it, so shards there count as
-- bagged: they are never deleted. GUESS on the family: whether a soul bag in that slot has the soul bag flag.
Shards.REAGENT_BAG = 5

function Shards.BagCount()
    return NUM_BAG_SLOTS or 4
end

-- Every bag the shards and stones are counted in: the backpack, the bags, and the reagent bag.
function Shards.Bags()
    local list = {}
    for bag = 0, Shards.BagCount() do list[#list + 1] = bag end
    list[#list + 1] = Shards.REAGENT_BAG
    return list
end

-- Whether shards in this bag count as bagged: a soul bag, or the reagent bag.
function Shards.IsBagged(bag, family)
    return bag == Shards.REAGENT_BAG or Shards.IsSoulBag(family)
end

-- Counts shards in the backpack and bags. Returns { total, soul, loose, slots }, where slots lists
-- every shard stack as { bag, slot, count, soul }.
function Shards.Scan(api)
    api = api or C_Container
    local scan = { total = 0, soul = 0, loose = 0, slots = {} }
    for _, bag in ipairs(Shards.Bags()) do
        local numSlots = api.GetContainerNumSlots(bag) or 0
        local _, family = api.GetContainerNumFreeSlots(bag)
        local inSoulBag = Shards.IsBagged(bag, family)
        for slot = 1, numSlots do
            local info = api.GetContainerItemInfo(bag, slot)
            if info and Shards.IsShard(Shards.ItemId(info)) then
                local count = info.stackCount or 1
                scan.total = scan.total + count
                if inSoulBag then
                    scan.soul = scan.soul + count
                else
                    scan.loose = scan.loose + count
                end
                scan.slots[#scan.slots + 1] = { bag = bag, slot = slot, count = count, soul = inSoulBag }
            end
        end
    end
    return scan
end

-- Lines for /sk shards: each bag's family (soul bag or not) and each item in it, with its ID and name, so the
-- real IDs can be checked on the client. Long bags are cut after 60 items.
function Shards.Report(api)
    api = api or C_Container
    local lines = {}
    local items = 0
    for _, bag in ipairs(Shards.Bags()) do
        local numSlots = api.GetContainerNumSlots(bag) or 0
        local _, family = api.GetContainerNumFreeSlots(bag)
        local label = bag == Shards.REAGENT_BAG and " (reagent bag)" or (Shards.IsSoulBag(family) and " (soul bag)" or "")
        lines[#lines + 1] = "bag " .. bag .. ": " .. numSlots .. " slots, family " .. tostring(family) .. label
        for slot = 1, numSlots do
            local info = api.GetContainerItemInfo(bag, slot)
            if info then
                items = items + 1
                if items <= 60 then
                    local id = Shards.ItemId(info)
                    lines[#lines + 1] = "  slot " .. slot .. ": item " .. tostring(id) .. " " .. tostring(nameOf(id) or "(name not loaded)")
                        .. " x" .. tostring(info.stackCount or 1) .. (Shards.IsShard(id) and " [shard]" or "")
                end
            end
        end
    end
    if items > 60 then lines[#lines + 1] = "  ... " .. (items - 60) .. " more items not listed" end
    return lines
end

-- How many loose shards are over the limit. Soul bag shards never count.
function Shards.Excess(scan, limit)
    return math.max(0, scan.loose - (limit or 0))
end

-- Deletes ONE loose shard: the first loose stack, one item off it. The game may refuse some deletes,
-- so the result is checked by a rescan of the bags. Returns true only when one less loose shard is
-- there afterwards; otherwise false and a reason: "combat", "cursor", "none", "pickup" or "unconfirmed".
function Shards.DeleteOne(api)
    api = api or C_Container
    if InCombatLockdown() then return false, "combat" end
    if GetCursorInfo() then return false, "cursor" end

    local before = Shards.Scan(api)
    local target
    for _, s in ipairs(before.slots) do
        if not s.soul then target = s break end
    end
    if not target then return false, "none" end

    if target.count == 1 then
        api.PickupContainerItem(target.bag, target.slot)
    else
        api.SplitContainerItem(target.bag, target.slot, 1)
    end
    if not GetCursorInfo() then return false, "pickup" end
    DeleteCursorItem()
    ClearCursor()

    if Shards.Scan(api).loose == before.loose - 1 then return true end
    return false, "unconfirmed"
end

-- The queue: removes the loose shards over the limit, one confirmed delete per step, with a short
-- pause between steps. It stops early when the game does not confirm a delete, when combat starts,
-- or when something is on the cursor. The limit is read again on every step.
Shards.STEP_DELAY = 0.25
local queue = nil

function Shards.IsQueueing()
    return queue ~= nil
end

-- onStep(removed, left) runs after each confirmed delete; onDone(removed, reason) runs once at the end,
-- with reason "done" when nothing is left over the limit. Returns false if a queue is already running.
function Shards.StartQueue(getLimit, onStep, onDone)
    if queue then return false end
    queue = { removed = 0, getLimit = getLimit, onStep = onStep, onDone = onDone }
    Shards.Step()
    return true
end

function Shards.Step()
    local q = queue
    if not q then return end
    local limit = q.getLimit()
    if Shards.Excess(Shards.Scan(), limit) <= 0 then return Shards.Finish("done") end

    local ok, why = Shards.DeleteOne()
    if not ok then return Shards.Finish(why) end

    q.removed = q.removed + 1
    q.onStep(q.removed, Shards.Excess(Shards.Scan(), limit))
    C_Timer.After(Shards.STEP_DELAY, Shards.Step)
end

function Shards.Finish(reason)
    local q = queue
    queue = nil
    if q then q.onDone(q.removed, reason) end
end
