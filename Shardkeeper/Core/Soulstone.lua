-- The soulstone tracker: which soulstone is out (from our own cast, with the target and the minutes left)
-- and how many soulstones are in the bags. Logic only, no frames: the gem on the orb (UI/Gem.lua) draws it.

local ADDON, ns = ...
local SK = ns.SK
local Soulstone = {}
SK.Soulstone = Soulstone

-- GUESSED: the spell that puts a soulstone on a target, matched by the game's name for the cast spell,
-- and how long it lasts (30 minutes). Neither is checked in WoW Forever.
Soulstone.SPELL_NAME = "Soulstone Resurrection"
Soulstone.DURATION = 30 * 60

-- The clock, in seconds. The tests replace it.
function Soulstone.Now()
    return time()
end

-- Counts soulstones in the backpack and bags (the item IDs are in Core/Stones.lua).
function Soulstone.BagCount(api)
    return SK.Stones.Count("soulstone", api)
end

-- Called for every spell the player finishes casting. Starts the timer when it was a soulstone cast; the
-- game's name for the spell is checked, so a wrong spell ID cannot start it. Returns true when it did.
function Soulstone.OnCast(spellID, target)
    -- In combat the spell ID can be secret: then the cast is not tracked (soulstones are rarely cast in combat).
    if SK.Compat.Secret(spellID) or not spellID or SK.Compat.SpellName(spellID) ~= Soulstone.SPELL_NAME then return false end
    local name = target or UnitName("target")
    if SK.Compat.Secret(name) or not name then name = "yourself" end
    SK.db.soulstone = { target = name, startedAt = Soulstone.Now() }
    if SK.db.notify.soulstoneGroup and name ~= "yourself" then
        SK.Chat("Soulstoned " .. name)
    end
    return true
end

-- The state of the gem:
--   { state = "out", minutes = 27, target = "Bob" }   our soulstone is on someone (green)
--   { state = "bag", count = 2 }                      soulstones in the bags (purple)
--   { state = "none" }                                neither (grey)
-- An expired soulstone is forgotten here, and the result then carries expiredOn = the target's name, once.
-- Our own soulstone is shown before the bags.
function Soulstone.Status(now, bagCount)
    local expiredOn
    local s = SK.db and SK.db.soulstone
    if s and s.startedAt then
        local left = s.startedAt + Soulstone.DURATION - now
        if left > 0 then
            return { state = "out", minutes = math.ceil(left / 60), target = s.target }
        end
        SK.db.soulstone = nil
        expiredOn = s.target
    end
    local result
    if bagCount and bagCount > 0 then
        result = { state = "bag", count = bagCount }
    else
        result = { state = "none" }
    end
    result.expiredOn = expiredOn
    return result
end
