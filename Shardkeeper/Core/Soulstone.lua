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

-- Starts the timer on a target ("yourself", a name, or "your target" when the game hid the name). Announces it.
local function track(name)
    Soulstone.pending = nil
    SK.db.soulstone = { target = name, startedAt = Soulstone.Now() }
    if SK.db.notify.soulstoneGroup and name ~= "yourself" and name ~= Soulstone.UNKNOWN_TARGET then
        SK.Chat("Soulstoned " .. name)
    end
end
Soulstone.UNKNOWN_TARGET = "your target"

-- Who a Soulstone used now would go on: the macro's [@target,help,nodead][@player]. Unit answers may be secret in
-- combat; then the target is "your target" when there is one we can't read.
local function aimedAt()
    local Secret = SK.Compat.Secret
    if not (UnitExists and UnitIsFriend and UnitIsDeadOrGhost) then return "yourself" end
    local exists = UnitExists("target")
    if Secret(exists) then return Soulstone.UNKNOWN_TARGET end
    if not exists then return "yourself" end
    local friend, dead = UnitIsFriend("player", "target"), UnitIsDeadOrGhost("target")
    if Secret(friend) or Secret(dead) then return Soulstone.UNKNOWN_TARGET end
    if not friend or dead then return "yourself" end
    local name = UnitName("target")
    if Secret(name) or not name then return Soulstone.UNKNOWN_TARGET end
    return name
end

-- How long after a click a Soulstone leaving the bags still counts as that click (the cast takes about 3 seconds).
Soulstone.CLICK_SECS = 10

-- A left-click on one of our "use a Soulstone" buttons (the gem, the Soulstone button in Stones). Remembers the target
-- and the bag count; when the stone leaves the bags soon after, it was used (Soulstone.BagsChanged). In combat this is
-- the only way to know: the game hides which spell was cast.
function Soulstone.Clicked()
    Soulstone.pending = { target = aimedAt(), at = Soulstone.Now(), count = Soulstone.BagCount() }
end

-- The last click on one of those buttons, while it is recent enough to be the cast going on now.
local function recentClick()
    local p = Soulstone.pending
    if p and Soulstone.Now() - p.at <= Soulstone.CLICK_SECS then return p end
    return nil
end

-- Called for every spell the player finishes casting. Starts the timer when it was a soulstone cast; the
-- game's name for the spell is checked, so a wrong spell ID cannot start it. Returns true when it did.
-- Who it went on was settled at the click, about 3 seconds before: the target may be another one by now.
function Soulstone.OnCast(spellID)
    -- In combat the spell ID can be secret: then the cast is not tracked here, but a Soulstone used from our own
    -- buttons is still caught when it leaves the bags (Soulstone.Clicked, Soulstone.BagsChanged).
    if SK.Compat.Secret(spellID) or not spellID or SK.Compat.SpellName(spellID) ~= Soulstone.SPELL_NAME then return false end
    local click = recentClick()
    track(click and click.target or aimedAt())
    return true
end

-- Called by the bundled bag handler. Returns true when a clicked Soulstone left the bags and is now tracked.
function Soulstone.BagsChanged()
    local p = recentClick()
    if not p then
        Soulstone.pending = nil
        return false
    end
    if Soulstone.BagCount() < p.count then
        track(p.target)
        return true
    end
    return false
end

-- The state of the gem:
--   { state = "out", minutes = 27, target = "Bob" }   our soulstone is on someone (green)
--   { state = "bag", count = 2 }                      soulstones in the bags (purple)
--   { state = "none" }                                neither (grey)
-- Our own soulstone is shown before the bags. One that ran out does not count; Soulstone.Expire forgets it.
function Soulstone.Status(now, bagCount)
    local s = SK.db and SK.db.soulstone
    local left = s and s.startedAt + Soulstone.DURATION - now or 0
    if left > 0 then return { state = "out", minutes = math.ceil(left / 60), target = s.target } end
    if bagCount and bagCount > 0 then return { state = "bag", count = bagCount } end
    return { state = "none" }
end

-- A soulstone that ran out longer ago than this (while you were logged out) is forgotten without a message.
Soulstone.STALE_SECS = 5 * 60

-- Forgets our soulstone once it has run out, whichever stone the gem tracks. Returns the target's name once, when it
-- ran out just now.
function Soulstone.Expire(now)
    local s = SK.db and SK.db.soulstone
    if not s then return nil end
    local over = now - (s.startedAt + Soulstone.DURATION)
    if over < 0 then return nil end
    SK.db.soulstone = nil
    return over <= Soulstone.STALE_SECS and s.target or nil
end
