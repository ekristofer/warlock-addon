-- Test helpers. A test file calls test("name", function() ... end); inside, check(cond, msg) and
-- eq(actual, expected, msg) record failures. A Lua error inside a test is a failure too.
-- Every test starts from a fresh world: no bags, no cursor, out of combat, default settings, orb built.

T = { results = {} }
SK = ns.SK

-- Loads the addon's events the way the game does, once per test.
function T.Reset()
    Mock.Reset()
    ShardkeeperCharDB = nil
    SK.orb = nil
    SK.gem = nil
    SK.window = nil
    SK.minimap = nil
    SK.deleteArmedAt = nil
    SK.lowWarned = nil
    SK.bagTimer, SK.shownPending, SK.resetPending, SK.fadeTimer, SK.fighting = false, false, false, false, false
    if SK.Shards and SK.Shards.Forget then SK.Shards.Forget() end
    if SK.Shards and SK.Shards.ClearWaiting then SK.Shards.ClearWaiting() end
    if SK.Compat and SK.Compat.ForgetSpellBook then SK.Compat.ForgetSpellBook() end
    SK.strict = true -- the safety net (SK.Safe) re-raises in tests instead of printing
    SK.safeWarned = {}
    if SK.Soulstone then SK.Soulstone.pending = nil end
    Mock.Fire("ADDON_LOADED", "Shardkeeper")
    Mock.Fire("PLAYER_LOGIN")
    -- The groups start closed in the game; most tests want the spell buttons shown, so they start open.
    -- A test of the default sets SK.db.folded = nil and calls SK.Rows.Apply().
    if SK.db and SK.Rows then
        SK.db.folded = { buffs = false, demons = false, stones = false, utility = false }
        SK.Rows.Apply()
    end
end

-- In the game every change to the bags sends BAG_UPDATE at once. Many tests set a bag and then redraw or count
-- directly, so setting one also makes the addon forget its last reading. (A test of the event itself turns this off.)
function Mock.onBags()
    if SK.Shards and SK.Shards.Forget then SK.Shards.Forget() end
end

-- Combat as the game starts and ends it: PLAYER_REGEN_DISABLED comes a moment before InCombatLockdown() is true, and
-- PLAYER_REGEN_ENABLED after it is false again.
function T.StartCombat()
    Mock.Fire("PLAYER_REGEN_DISABLED")
    Mock.inCombat = true
end
function T.EndCombat()
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
end

-- A bag update as the game sends it, and the short wait after which the addon reads the bags (they are bundled).
function T.Bags()
    Mock.Fire("BAG_UPDATE", 0)
    Mock.Flush(SK.BAG_DELAY)
end

-- Puts n Healthstones (the Minor one, item 5512) in bag 1, or empties it with n = 0.
function T.Healthstones(n)
    Mock.SetBag(1, 0, 16, n > 0 and { { 5512, n } } or {})
end

local current
function test(name, fn)
    current = { name = name, ok = true, msg = nil }
    local ok, err = xpcall(function()
        T.Reset()
        fn()
    end, function(e) return tostring(e) .. "\n" .. debug.traceback("", 2):sub(1, 600) end)
    if not ok then current.ok, current.msg = false, "error: " .. err end
    T.results[#T.results + 1] = current
    current = nil
end

function check(cond, msg)
    if not cond and current and current.ok then
        current.ok = false
        current.msg = msg or "check failed"
    end
    return cond
end

local function show(v)
    if type(v) == "string" then return ("%q"):format(v) end
    return tostring(v)
end

function eq(actual, expected, msg)
    return check(actual == expected, (msg and (msg .. ": ") or "") .. "got " .. show(actual) .. ", expected " .. show(expected))
end

function T.Results() return T.results end

---------------------------------------------------------------------------
-- Shortcuts
---------------------------------------------------------------------------

-- The standard set-up: 7 loose shards in the backpack and 5 in a soul bag (12 in total).
function T.StandardBags()
    Mock.SetBag(0, 0, 16, { { 6265, 7 }, { 2589, 3 } })  -- backpack: shards and linen cloth
    Mock.SetBag(1, SK.Shards.SOUL_BAG_FLAG, 6, { { 6265, 5 } })  -- soul bag
end

