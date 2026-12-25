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

-- The item ID in a bag slot: the ID field the game gives, else the number in the item link.
function Shards.ItemId(info)
    if not info then return nil end
    local Secret = SK.Compat and SK.Compat.Secret or function() return false end
    if not Secret(info.itemID) and info.itemID then return info.itemID end
    if not Secret(info.hyperlink) and info.hyperlink then return tonumber(info.hyperlink:match("item:(%d+)")) end
    return nil
end

local function nameOf(itemID)
    return SK.Compat and SK.Compat.ItemName(itemID)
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

-- Reads every bag in Shards.Bags(): a list of { bag, numSlots, family, bagged, items }, where bagged says shards there
-- are safe (soul bag or reagent bag) and items lists the filled slots as { slot, info, id }.
local function read(api)
    local bags = {}
    for _, bag in ipairs(Shards.Bags()) do
        -- A size the game hides (secret) counts as an empty bag. A hidden bag type counts as a soul bag: when we can't
        -- tell, the shards there are not ours to delete.
        local numSlots = api.GetContainerNumSlots(bag)
        if SK.Compat.Secret(numSlots) or type(numSlots) ~= "number" then numSlots = 0 end
        local _, family = api.GetContainerNumFreeSlots(bag)
        local hidden = SK.Compat.Secret(family)
        if hidden then family = nil end
        local b = { bag = bag, numSlots = numSlots, family = family, bagged = hidden or Shards.IsBagged(bag, family), items = {} }
        for slot = 1, numSlots do
            local info = api.GetContainerItemInfo(bag, slot)
            if info then b.items[#b.items + 1] = { slot = slot, info = info, id = Shards.ItemId(info) } end
        end
        bags[#bags + 1] = b
    end
    return bags
end

-- The bags as last read. The counts for the orb, the gem and the buttons all come from this one reading, until a bag
-- update (or the end of combat) makes it out of date (Shards.Forget, called in Core/Core.lua).
local snapshot
function Shards.Forget()
    snapshot = nil
end

function Shards.Snapshot()
    snapshot = snapshot or read(C_Container)
    return snapshot
end

-- The one bag walk every count uses (shards, stones, the ring's room): calls fn(bag, slot, info, itemID, bagged) for
-- every filled slot. onBag(bag, numSlots, family), when given, runs once per bag before its slots. With api the bags
-- are read again there and then (deleting does this: it never trusts an older reading).
function Shards.Walk(fn, api, onBag)
    local bags
    if api then
        bags = read(api)
        if api == C_Container then snapshot = bags end
    else
        bags = Shards.Snapshot()
    end
    for _, b in ipairs(bags) do
        if onBag then onBag(b.bag, b.numSlots, b.family) end
        for _, it in ipairs(b.items) do fn(b.bag, it.slot, it.info, it.id, b.bagged) end
    end
end

-- Counts shards in the backpack and bags. Returns { total, soul, loose, slots, room }, where slots lists
-- every shard stack as { bag, slot, count, soul } and room is the number of slots in soul bags (for the ring).
function Shards.Scan(api)
    local scan = { total = 0, soul = 0, loose = 0, slots = {}, room = 0 }
    Shards.Walk(function(bag, slot, info, id, bagged)
        if Shards.IsShard(id) then
            local count = info.stackCount
            if SK.Compat.Secret(count) or not count then count = 1 end
            scan.total = scan.total + count
            if bagged then
                scan.soul = scan.soul + count
            else
                scan.loose = scan.loose + count
            end
            scan.slots[#scan.slots + 1] = { bag = bag, slot = slot, count = count, soul = bagged }
        end
    end, api, function(_, numSlots, family)
        if Shards.IsSoulBag(family) then scan.room = scan.room + numSlots end
    end)
    return scan
end

-- Lines for /sk shards: each bag's family (soul bag or not) and each item in it, with its ID and name, so the
-- real IDs can be checked on the client. Long bags are cut after 60 items.
function Shards.Report(api)
    local lines = {}
    local items = 0
    Shards.Walk(function(_, slot, info, id)
        items = items + 1
        if items <= 60 then
            lines[#lines + 1] = "  slot " .. slot .. ": item " .. tostring(id) .. " " .. tostring(nameOf(id) or "(name not loaded)")
                .. " x" .. tostring(info.stackCount or 1) .. (Shards.IsShard(id) and " [shard]" or "")
        end
    end, api, function(bag, numSlots, family)
        local label = bag == Shards.REAGENT_BAG and " (reagent bag)" or (Shards.IsSoulBag(family) and " (soul bag)" or "")
        lines[#lines + 1] = "bag " .. bag .. ": " .. numSlots .. " slots, family " .. tostring(family) .. label
    end)
    if items > 60 then lines[#lines + 1] = "  ... " .. (items - 60) .. " more items not listed" end
    return lines
end

-- How many loose shards are over the limit. Soul bag shards never count.
function Shards.Excess(scan, limit)
    return math.max(0, scan.loose - (limit or 0))
end

-- Deleting. WoW Forever lets one item delete through per click (PR #5), so a click deletes ONE loose shard: the first
-- loose stack, one item off it. The bags often change only a moment later, so the delete is not trusted at once: it
-- waits, and the next bag update (or a rescan after CONFIRM_SECS when none comes) says whether the shard is gone.
Shards.CONFIRM_SECS = 2
local waiting = nil -- { loose = loose shards before the delete, token } while a delete waits for its confirmation

function Shards.IsWaiting()
    return waiting ~= nil
end

-- Picks up one loose shard and deletes it. Returns true when the delete was sent (not yet confirmed); otherwise
-- false and a reason: "combat", "cursor", "waiting", "none", "pickup" or "wrong" (something other than a shard came up:
-- it is put back). onResult(confirmed, scan) runs once, when the bags show the shard gone (true) or after CONFIRM_SECS
-- without that (false).
function Shards.DeleteOne(onResult, api)
    api = api or C_Container
    if InCombatLockdown() then return false, "combat" end
    if waiting then return false, "waiting" end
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
    -- A delete can't be undone, so it only happens when the cursor is known to hold a soul shard.
    local kind, id = GetCursorInfo()
    local hidden = SK.Compat.Secret(kind) or SK.Compat.Secret(id)
    if not hidden and not kind then return false, "pickup" end
    if hidden or kind ~= "item" or not Shards.IsShard(id) then
        ClearCursor()
        Shards.Forget()
        return false, "wrong"
    end
    DeleteCursorItem()
    ClearCursor()
    Shards.Forget()

    local token = {}
    waiting = { loose = before.loose, token = token, onResult = onResult, api = api }
    if C_Timer and C_Timer.After then
        C_Timer.After(Shards.CONFIRM_SECS, function()
            if waiting and waiting.token == token then Shards.Confirm(true) end
        end)
    end
    return true
end

-- Called on every (bundled) bag update, and once by the timer with final = true. Ends the wait when the rescan shows
-- one loose shard fewer, or, on the final check, says the delete did not go through. Returns the scan.
function Shards.Confirm(final)
    local w = waiting
    if not w then return nil end
    local scan = Shards.Scan(w.api)
    if scan.loose < w.loose then
        waiting = nil
        if w.onResult then w.onResult(true, scan) end
    elseif final then
        waiting = nil
        if w.onResult then w.onResult(false, scan) end
    end
    return scan
end

-- Forgets a delete that is waiting, without a result (used by the tests between runs).
function Shards.ClearWaiting()
    waiting = nil
end
