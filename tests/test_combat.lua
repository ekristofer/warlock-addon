-- Combat on WoW Forever blocks or hides more than the secret values in test_secret.lua: the spell buttons are not
-- re-checked in combat, a hidden zone shows no zone, a refused chat line is printed instead, a Soulstone used in
-- combat is caught when it leaves the bags, hidden bag sizes count as empty, and the safety net (SK.Safe) turns an
-- unexpected error into one chat line.

local SOULSTONE_ITEM = 5232

test("in combat the spell buttons are redrawn but their plans are not re-checked", function()
    local calls = 0
    local plan = SK.Rows.PlanFor
    SK.Rows.PlanFor = function(...) calls = calls + 1 return plan(...) end
    Mock.inCombat = true
    Mock.Fire("UNIT_AURA", "player")
    Mock.Fire("SPELL_UPDATE_COOLDOWN")
    Mock.Fire("SPELLS_CHANGED")
    T.Bags()
    SK.Rows.PlanFor = plan
    eq(calls, 0, "no plan look-ups in combat")
    eq(Mock.protectedWrites, 0)
end)

test("a spell learned in combat gets its button when combat ends", function()
    Mock.inCombat = true
    Mock.spells[28176] = "Fel Armor"
    Mock.Fire("SPELLS_CHANGED")
    local armour = SK.Rows.rows[1].buttons[1]
    eq(armour:GetAttribute("spell"), nil, "not yet")
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(armour:GetAttribute("spell"), "Fel Armor")
end)

test("a zone the game hides in combat shows no zone, without an error", function()
    Mock.group = { { name = "Ann Ones", token = "MAGE" } }
    C_Map = {
        GetBestMapForUnit = function() return Mock.Secret() end,
        GetMapInfo = function() error("GetMapInfo must not get a secret") end,
    }
    local ok, zone = pcall(SK.Queue.ZoneOf, "party1")
    C_Map = nil
    check(ok, tostring(zone))
    eq(zone, nil)
end)

test("a chat line the game refuses is printed to you instead", function()
    Mock.group = { { name = "Ann Ones", token = "MAGE" } }
    Mock.chatBlocked = true
    local ok, sent = pcall(SK.Chat, "Soulstoned Ann Ones")
    check(ok, tostring(sent))
    eq(sent, false)
    check(Mock.prints[#Mock.prints]:find("Soulstoned Ann Ones", 1, true), "printed")
    eq(#Mock.sent, 0)
end)

test("a Soulstone used from the gem in combat is tracked when it leaves the bags", function()
    SK.db.notify.soulstoneGroup = true
    Mock.group = { { name = "Bob Stone", token = "PRIEST" } }
    Mock.SetBag(1, 0, 16, { { SOULSTONE_ITEM, 1 } })
    SK.SetGemStone("soulstone")
    SK.Refresh()
    Mock.targetName = "Bob Stone"
    Mock.inCombat = true
    Mock.Click(SK.gem, "LeftButton")
    -- The game hides which spell was cast: the cast itself tracks nothing.
    Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20707)
    eq(SK.db.soulstone, nil)
    Mock.SetBag(1, 0, 16, {})
    T.Bags()
    check(SK.db.soulstone ~= nil, "tracked from the bags")
    eq(SK.db.soulstone.target, "Bob Stone")
    eq(SK.gem.status.state, "out")
    eq(Mock.sent[#Mock.sent].text, "Soulstoned Bob Stone")
end)

test("a Soulstone used on no friendly target goes on you", function()
    Mock.SetBag(1, 0, 16, { { SOULSTONE_ITEM, 1 } })
    SK.SetGemStone("soulstone")
    SK.Refresh()
    Mock.targetName, Mock.targetFriendly = "Grim Boar", false
    Mock.Click(SK.gem, "LeftButton")
    Mock.SetBag(1, 0, 16, {})
    T.Bags()
    eq(SK.db.soulstone.target, "yourself")
end)

test("the Utility Soulstone button is caught the same way", function()
    Mock.SetBag(1, 0, 16, { { SOULSTONE_ITEM, 1 } })
    T.Bags()
    local b
    for _, x in ipairs(SK.Rows.rows[3].buttons) do if x.soulstoneUse then b = x end end
    check(b ~= nil, "the Soulstone button uses the stone")
    Mock.targetName = "Cy Friend"
    Mock.inCombat = true
    Mock.Click(b, "LeftButton")
    Mock.SetBag(1, 0, 16, {})
    T.Bags()
    eq(SK.db.soulstone and SK.db.soulstone.target, "Cy Friend")
end)

test("a click long before the stone leaves the bags is not counted", function()
    Mock.SetBag(1, 0, 16, { { SOULSTONE_ITEM, 1 } })
    SK.SetGemStone("soulstone")
    SK.Refresh()
    Mock.Click(SK.gem, "LeftButton")
    Mock.now = Mock.now + SK.Soulstone.CLICK_SECS + 1
    Mock.SetBag(1, 0, 16, {})
    T.Bags()
    eq(SK.db.soulstone, nil, "traded or deleted, not used")
end)

test("a right-click (make one) is not taken for a use", function()
    Mock.SetBag(1, 0, 16, { { SOULSTONE_ITEM, 1 } })
    SK.SetGemStone("soulstone")
    SK.Refresh()
    Mock.Click(SK.gem, "RightButton")
    eq(SK.Soulstone.pending, nil)
end)

test("a bag size or type the game hides counts as an empty bag", function()
    local api = {
        GetContainerNumSlots = function() return Mock.Secret() end,
        GetContainerNumFreeSlots = function() return 0, Mock.Secret() end,
        GetContainerItemInfo = function() return nil end,
    }
    local ok, scan = pcall(SK.Shards.Scan, api)
    check(ok, tostring(scan))
    eq(scan.total, 0)
end)

test("the safety net turns an error in an event into one chat line", function()
    SK.strict = false
    local refresh = SK.Refresh
    SK.Refresh = function() error("blocked") end
    local before = #Mock.prints
    local ok, err = pcall(function()
        Mock.Fire("PLAYER_REGEN_DISABLED")
        Mock.Fire("PLAYER_REGEN_DISABLED")
    end)
    SK.Refresh = refresh
    SK.strict = true
    check(ok, tostring(err))
    eq(#Mock.prints - before, 1, "one line, not one per event")
    check(Mock.prints[#Mock.prints]:find("Please report", 1, true), Mock.prints[#Mock.prints])
end)
