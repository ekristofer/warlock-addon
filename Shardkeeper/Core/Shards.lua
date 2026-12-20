-- Soul shard counting, the loose-shard limit and deleting the extra. No frames here: the orb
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

function Shards.BagCount()
    return NUM_BAG_SLOTS or 4
end

-- Counts shards in the backpack and bags. Returns { total, soul, loose, slots }, where slots lists
-- every shard stack as { bag, slot, count, soul }.
function Shards.Scan(api)
    api = api or C_Container
    local scan = { total = 0, soul = 0, loose = 0, slots = {} }
    for bag = 0, Shards.BagCount() do
        local numSlots = api.GetContainerNumSlots(bag) or 0
        local _, family = api.GetContainerNumFreeSlots(bag)
        local inSoulBag = Shards.IsSoulBag(family)
        for slot = 1, numSlots do
            local info = api.GetContainerItemInfo(bag, slot)
            if info and info.itemID == Shards.ITEM_ID then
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

-- How many loose shards are over the limit. Soul bag shards never count.
function Shards.Excess(scan, limit)
    return math.max(0, scan.loose - (limit or 0))
end

-- Deletes loose shards until the loose count is back at the limit. Soul bag shards are never touched.
-- Returns the number deleted, and a reason when nothing was done: "combat" or "cursor".
function Shards.DeleteExtra(api, limit)
    api = api or C_Container
    if InCombatLockdown() then return 0, "combat" end
    if GetCursorInfo() then return 0, "cursor" end

    local scan = Shards.Scan(api)
    local remaining = Shards.Excess(scan, limit)
    local deleted = 0
    for _, s in ipairs(scan.slots) do
        if remaining <= 0 then break end
        if not s.soul then
            local n = math.min(s.count, remaining)
            if n == s.count then
                api.PickupContainerItem(s.bag, s.slot)
            else
                api.SplitContainerItem(s.bag, s.slot, n)
            end
            if not GetCursorInfo() then break end -- the pick-up did not happen; stop here
            DeleteCursorItem()
            ClearCursor()
            remaining = remaining - n
            deleted = deleted + n
        end
    end
    return deleted
end
