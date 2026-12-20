-- Secret values in combat (1.0.0-beta3). WoW Forever hides some values from addons in combat; comparing one raised
-- "attempt to compare local 'start' (a secret number value ...)" 58 times in one fight. The mock hands out secrets in
-- combat and raises the same error, so these tests fail if any code compares one.

local function known(list)
    for id, name in pairs(list) do Mock.spells[id] = name end
    Mock.Fire("SPELLS_CHANGED")
end

local function errorsIn(fn)
    local before = #Mock.prints
    local ok, err = pcall(fn)
    return ok, err
end

test("the mock's secrets raise the game's error when compared", function()
    local s = Mock.Secret()
    check(issecretvalue(s), "a secret")
    check(not pcall(function() return s > 0 end), "comparing raises")
    check(not issecretvalue(5), "a plain number is not secret")
end)

test("cooldowns and usability in combat: no error, and the buttons keep their look", function()
    known({ [698] = "Ritual of Summoning", [693] = "Create Soulstone" })
    Mock.cooldowns[698] = 600
    Mock.Fire("SPELL_UPDATE_COOLDOWN")
    local ritual = SK.Rows.rows[3].buttons[4]
    eq(ritual.dimmed, true, "dimmed out of combat")
    Mock.inCombat = true
    Mock.Fire("PLAYER_REGEN_DISABLED")
    local ok, err = pcall(Mock.Fire, "SPELL_UPDATE_COOLDOWN")
    check(ok, "no error in combat: " .. tostring(err))
    ok, err = pcall(Mock.Fire, "SPELL_UPDATE_USABLE")
    check(ok, "no error in combat: " .. tostring(err))
    eq(ritual.dimmed, true, "kept")
    eq(SK.Compat.IsUsable(698), nil, "can't tell in combat")
end)

test("the armour glow and the demon outline keep their state when buffs and the pet are secret", function()
    known({ [28176] = "Fel Armor", [688] = "Summon Imp" })
    Mock.pet = "Imp"
    Mock.Fire("UNIT_PET", "player")
    local armour = SK.Rows.rows[1].buttons[1]
    local imp = SK.Rows.rows[2].buttons[1]
    check(armour.edge:IsShown(), "armour missing: glows")
    check(imp.edge:IsShown(), "imp out: outlined")
    Mock.inCombat = true
    Mock.auras = { "Fel Armor" }
    local ok, err = pcall(Mock.Fire, "UNIT_AURA", "player")
    check(ok, tostring(err))
    ok, err = pcall(Mock.Fire, "UNIT_PET", "player")
    check(ok, tostring(err))
    check(armour.edge:IsShown(), "kept while secret")
    check(imp.edge:IsShown(), "kept while secret")
    Mock.inCombat = false
    Mock.Fire("UNIT_AURA", "player")
    check(not armour.edge:IsShown(), "updated after combat")
end)

test("a cast in combat with a secret spell ID is ignored without an error", function()
    Mock.spells[20707] = "Soulstone Resurrection"
    Mock.inCombat = true
    local ok, err = pcall(Mock.Fire, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20707)
    check(ok, tostring(err))
    eq(SK.db.soulstone, nil, "not tracked (the ID could not be read)")
end)

test("a chat line in combat that the game keeps secret is skipped without an error", function()
    Mock.inCombat = true
    local ok, err = pcall(Mock.Fire, "CHAT_MSG_PARTY", "123", "Ann Ones")
    check(ok, tostring(err))
    eq(#SK.Queue.Entries(), 0)
end)

test("bag updates and the queue's checks in combat raise nothing", function()
    T.StandardBags()
    Mock.Fire("CHAT_MSG_PARTY", "123", "Ann Ones")
    Mock.inCombat = true
    local ok, err = pcall(T.Bags)
    check(ok, tostring(err))
    ok, err = pcall(Mock.Flush, SK.Queue and 20 or 0)
    check(ok, tostring(err))
end)

test("buffs are not looked up in combat (the game refuses aura lookups then)", function()
    known({ [28176] = "Fel Armor" })
    Mock.auras = { "Fel Armor" }
    Mock.Fire("UNIT_AURA", "player")
    local armour = SK.Rows.rows[1].buttons[1]
    check(not armour.edge:IsShown(), "armour on: no glow")
    Mock.inCombat = true
    local has, why = SK.Compat.HasBuff("Fel Armor")
    eq(has, nil); eq(why, "secret")
    local ok, err = pcall(Mock.Fire, "UNIT_AURA", "player")
    check(ok, tostring(err))
    check(not armour.edge:IsShown(), "kept while in combat")
    Mock.inCombat = false
    Mock.auras = {}
    Mock.Fire("PLAYER_REGEN_ENABLED")
    check(armour.edge:IsShown(), "updated when combat ends")
end)
