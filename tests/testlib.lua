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
    Mock.Fire("ADDON_LOADED", "Shardkeeper")
    Mock.Fire("PLAYER_LOGIN")
    -- The groups start closed in the game; most tests want the spell buttons shown, so they start open.
    -- A test of the default sets SK.db.folded = nil and calls SK.Rows.Apply().
    if SK.db and SK.Rows then
        SK.db.folded = { buffs = false, demons = false, utility = false }
        SK.Rows.Apply()
    end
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

-- Loose shards are over the limit by `n` with the standard set-up.
function T.Limit(n)
    SK.SetLimit(n)
end
