-- The soulstone tracker: which soulstone is out (from our own cast, with the target and the minutes left)
-- and how many soulstones are in the bags. Logic only, no frames: the gem on the orb (UI/Gem.lua) draws it.

local ADDON, ns = ...
local SK = ns.SK
local Soulstone = {}
SK.Soulstone = Soulstone

-- GUESSED: the soulstone items the bags can hold (Minor to Major, and two later ranks). Not yet checked in
-- WoW Forever; a wrong ID just means that stone is not counted.
Soulstone.ITEM_IDS = { [5232] = true, [5233] = true, [5234] = true, [5235] = true, [16895] = true, [16896] = true, [22116] = true }

-- GUESSED: the spell that puts a soulstone on a target, matched by the game's name for the cast spell,
-- and how long it lasts (30 minutes). Neither is checked in WoW Forever.
Soulstone.SPELL_NAME = "Soulstone Resurrection"
Soulstone.DURATION = 30 * 60

-- The clock, in seconds. The tests replace it.
function Soulstone.Now()
    return time()
end

-- Counts soulstones in the backpack and bags.
function Soulstone.BagCount(api)
    api = api or C_Container
    local count = 0
    for bag = 0, SK.Shards.BagCount() do
        for slot = 1, api.GetContainerNumSlots(bag) or 0 do
            local info = api.GetContainerItemInfo(bag, slot)
            if info and Soulstone.ITEM_IDS[info.itemID] then
                count = count + (info.stackCount or 1)
            end
        end
    end
    return count
end

-- Called for every spell the player finishes casting. Starts the timer when it was a soulstone cast; the
-- game's name for the spell is checked, so a wrong spell ID cannot start it. Returns true when it did.
function Soulstone.OnCast(spellID, target)
    if not spellID or SK.Compat.SpellName(spellID) ~= Soulstone.SPELL_NAME then return false end
    local name = target or UnitName("target") or "yourself"
    SK.db.soulstone = { target = name, startedAt = Soulstone.Now() }
    return true
end

-- The state of the gem:
--   { state = "out", minutes = 27, target = "Bob" }   our soulstone is on someone (green)
--   { state = "bag", count = 2 }                      soulstones in the bags (purple)
--   { state = "none" }                                neither (grey)
-- An expired soulstone is forgotten here. Our own soulstone is shown before the bags.
function Soulstone.Status(now, bagCount)
    local s = SK.db and SK.db.soulstone
    if s and s.startedAt then
        local left = s.startedAt + Soulstone.DURATION - now
        if left > 0 then
            return { state = "out", minutes = math.ceil(left / 60), target = s.target }
        end
        SK.db.soulstone = nil
    end
    if bagCount and bagCount > 0 then
        return { state = "bag", count = bagCount }
    end
    return { state = "none" }
end
