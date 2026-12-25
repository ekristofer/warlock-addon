-- The summon queue: keywords in party, raid and whispers, the pop-up, the Summon macro and its chat line,
-- names with a space and a realm suffix, leaving by X or when someone stands near, and combat.

local Q = SK.Queue

local function say(text, sender, event)
    Mock.Fire(event or "CHAT_MSG_PARTY", text, sender)
end

local function party(...)
    local members = {}
    for i, name in ipairs({ ... }) do
        members[i] = { name = name, token = "PALADIN" }
    end
    Mock.group = members
end

local function macro(row)
    return row.summon:GetAttribute("macrotext1")
end

test("123 from a party member joins the queue and shows the pop-up", function()
    party("Aldrin Holloway")
    say("123", "Aldrin Holloway")
    eq(#Q.Entries(), 1)
    check(Q.frame:IsShown(), "pop-up shown")
    eq(Q.rows[1].name:GetText(), "Aldrin Holloway")
    check(Q.rows[1]:IsShown(), "first row shown")
    check(Q.rows[2]:IsShown() == false, "second row hidden")
end)

test("the keyword is the whole message, any case, spaces around it do not count", function()
    say("  123 ", "Ann Ones")
    say("SUMMON", "Ben Twos")
    say("1234", "Cal Threes")
    say("call 123", "Dee Fours")
    say("123 please", "Eve Fives")
    eq(#Q.Entries(), 2, "only the two keywords count")
    eq(Q.Entries()[1].word, "123")
    eq(Q.Entries()[2].word, "summon")
end)

test("our own keyword message is ignored", function()
    say("123", Mock.playerName)
    eq(#Q.Entries(), 0)
    check(Q.frame:IsShown() == false, "pop-up stays hidden")
end)

test("the same person twice is one row", function()
    say("123", "Aldrin Holloway")
    say("123", "Aldrin Holloway")
    eq(#Q.Entries(), 1)
end)

test("a whisper counts too", function()
    say("summon", "Bob Smith", "CHAT_MSG_WHISPER")
    eq(#Q.Entries(), 1)
    eq(Q.rows[1].name:GetText(), "Bob Smith")
end)

test("a name with a realm suffix shows without it, and the macro targets the full name", function()
    say("123", "Aldrin Holloway-Stormwind")
    eq(Q.rows[1].name:GetText(), "Aldrin Holloway", "shown without the realm")
    check(macro(Q.rows[1]):find("/targetexact Aldrin Holloway-Stormwind", 1, true), "targets the full name")
end)

test("a space in the name survives matching a group member who has a realm", function()
    party("Aldrin Holloway")
    Mock.group[1].name = "Aldrin Holloway-Stormwind"
    say("123", "Aldrin Holloway")
    Mock.near["party1"] = true
    Mock.Fire("GROUP_ROSTER_UPDATE")
    eq(#Q.Entries(), 0, "matched to the group member and sent away when near")
end)

test("the Summon macro targets, casts Ritual of Summoning and announces in party", function()
    party("Aldrin Holloway")
    say("123", "Aldrin Holloway")
    local r = Q.rows[1]
    eq(r.summon:GetAttribute("type1"), "macro")
    eq(r.summon:GetAttribute("type"), "macro", "plain form kept")
    check(macro(r):find("/targetexact Aldrin Holloway", 1, true), "target")
    check(macro(r):find("/cast Ritual of Summoning", 1, true), "cast")
    check(macro(r):find("/party Summoning Aldrin Holloway, please click", 1, true), "announcement")
end)

test("in a raid the announcement goes to raid chat", function()
    party("Aldrin Holloway")
    Mock.raid = true
    say("123", "Aldrin Holloway")
    check(macro(Q.rows[1]):find("/raid Summoning Aldrin Holloway, please click", 1, true), "raid chat")
end)

test("a whisperer who is not in the group gets no announcement", function()
    say("123", "Bob Smith", "CHAT_MSG_WHISPER")
    check(macro(Q.rows[1]):find("/cast Ritual of Summoning", 1, true), "still casts")
    check(not macro(Q.rows[1]):find("Summoning Bob", 1, true), "no chat line")
end)

test("the name shows in its class colour when the person is in the group", function()
    party("Aldrin Holloway")
    say("123", "Aldrin Holloway")
    local c = Q.rows[1].name.color
    eq(c[1], RAID_CLASS_COLORS.PALADIN.r, "class colour")
    say("123", "Bob Smith", "CHAT_MSG_WHISPER")
    eq(Q.rows[2].name.color[1], 1, "white when not in the group")
end)

test("X takes a row out, and an empty queue hides the pop-up", function()
    say("123", "Ann Ones")
    say("123", "Ben Twos")
    Mock.Click(Q.rows[1].x)
    eq(#Q.Entries(), 1)
    eq(Q.rows[1].name:GetText(), "Ben Twos", "the next person moves up")
    Mock.Click(Q.rows[1].x)
    eq(#Q.Entries(), 0)
    check(Q.frame:IsShown() == false, "pop-up hidden when empty")
end)

test("Clear all empties the queue", function()
    say("123", "Ann Ones")
    say("123", "Ben Twos")
    Mock.Click(_G.ShardkeeperQueueClear)
    eq(#Q.Entries(), 0)
    check(Q.frame:IsShown() == false, "hidden")
end)

test("someone who stands within range leaves the queue on the next check", function()
    party("Aldrin Holloway", "Mira Thornfield")
    say("123", "Aldrin Holloway")
    say("123", "Mira Thornfield")
    Mock.near["party1"] = true
    Mock.Flush(15)
    eq(#Q.Entries(), 1, "Aldrin left")
    eq(Q.Entries()[1].name, "Mira Thornfield")
end)

test("a whisperer outside the group stays until X, even after a check", function()
    say("summon", "Bob Smith", "CHAT_MSG_WHISPER")
    Mock.Flush(60)
    eq(#Q.Entries(), 1)
end)

test("the wait time counts up", function()
    say("123", "Ann Ones")
    check(Q.rows[1].info:GetText():find("just now", 1, true), "starts as just now")
    Mock.Flush(120)
    check(Q.rows[1].info:GetText():find("2 min", 1, true), "2 min: " .. Q.rows[1].info:GetText())
end)

test("more than six people show six rows and say how many wait", function()
    for i = 1, 7 do say("123", "Person Number" .. i) end
    eq(#Q.Entries(), 7)
    for i = 1, Q.MAX_ROWS do check(Q.rows[i]:IsShown(), "row " .. i) end
    check(Q.rows[1].name:GetText() == "Person Number1", "first row")
    check(Q.title:GetText():find("7", 1, true), "header counts 7: " .. Q.title:GetText())
    check(Q.title:GetText():find("1 more waiting", 1, true), "says one waits")
end)

test("a person who joins in combat is said in chat and added when combat ends; nothing protected changes", function()
    Mock.inCombat = true
    Mock.secrets = false -- a chat line the game lets us read in combat (when it is secret, see test_secret.lua)
    say("123", "Aldrin Holloway")
    eq(Mock.protectedWrites, 0, "the pop-up holds secure buttons: no change in combat")
    check(not Q.frame:IsShown(), "the pop-up cannot be shown in combat")
    check(Mock.prints[#Mock.prints]:find("Aldrin Holloway wants a summon", 1, true), "said in chat")
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    check(Q.frame:IsShown(), "shown after combat")
    check(Q.rows[1]:IsShown(), "row shown")
    check(macro(Q.rows[1]):find("/targetexact Aldrin Holloway", 1, true), "macro set")
    eq(Mock.protectedWrites, 0)
end)

test("in combat no row changes hands: one who leaves is greyed out, and the rows move up after combat", function()
    say("123", "Ann Ones")
    say("123", "Ben Twos")
    Mock.inCombat = true
    Mock.Click(Q.rows[1].x)
    eq(Mock.protectedWrites, 0)
    eq(Q.rows[1].name:GetText(), "Ann Ones", "the row keeps its person, so its Summon is never for someone else")
    eq(Q.rows[1].info:GetText(), "left the queue")
    check(macro(Q.rows[1]):find("/targetexact Ann Ones", 1, true), "macro unchanged in combat")
    eq(Q.rows[2].name:GetText(), "Ben Twos")
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(Q.rows[1].name:GetText(), "Ben Twos", "moved up after combat")
    check(macro(Q.rows[1]):find("/targetexact Ben Twos", 1, true), "now Ben's macro")
    check(not Q.rows[2]:IsShown(), "the second row is hidden")
    eq(Mock.protectedWrites, 0)
end)

test("a row shows the zone when the game gives one, and the footer the shards and helpers", function()
    T.StandardBags()
    SK.Refresh()
    Mock.group = { { name = "Ann Ones", token = "MAGE" } }
    C_Map = {
        GetBestMapForUnit = function(unit) return unit == "party1" and 1453 or nil end,
        GetMapInfo = function(id) return id == 1453 and { name = "Stormwind City" } or nil end,
    }
    say("123", "Ann Ones", "CHAT_MSG_PARTY")
    C_Map = nil
    check(Q.rows[1].info:GetText():find("Stormwind City", 1, true), "zone: " .. Q.rows[1].info:GetText())
    eq(Q.frame.footer:GetText(), "12 shards \194\183 needs 2 helpers at the portal")
end)

test("Summon reads Summoning... for a while after a click", function()
    say("123", "Ann Ones")
    Mock.Click(Q.rows[1].summon)
    eq(Q.rows[1].summon.label:GetText(), "Summoning...")
    Mock.Flush(Q.SUMMONING_SECS)
    eq(Q.rows[1].summon.label:GetText(), "Summon")
end)

test("the Summon button is a secure unit button, as the spell rows are", function()
    say("123", "Ann Ones")
    eq(Q.rows[1].summon.template, "SecureUnitButtonTemplate")
end)

-- 1.0.1

test("Summon clears the old target first, so the ritual never goes to someone else", function()
    say("123", "Bob Smith", "CHAT_MSG_WHISPER")
    eq(macro(Q.rows[1]), "/cleartarget\n/targetexact Bob Smith\n/cast Ritual of Summoning")
end)

test("a group member is targeted by the name the game has: our own realm is left out, another one is kept", function()
    Mock.group = { { name = "Ann Ones", token = "MAGE" }, { name = "Ben Twos", token = "MAGE", realm = "Alpha" } }
    say("123", "Ann Ones-Home")
    say("123", "Ben Twos-Alpha")
    check(macro(Q.rows[1]):find("/targetexact Ann Ones\n", 1, true), macro(Q.rows[1]))
    check(macro(Q.rows[2]):find("/targetexact Ben Twos-Alpha\n", 1, true), macro(Q.rows[2]))
end)

test("two people with the same name on different realms are two rows", function()
    say("123", "Ann Ones-Alpha")
    say("123", "Ann Ones-Beta")
    eq(#Q.Entries(), 2)
    Mock.Click(Q.rows[1].x)
    eq(#Q.Entries(), 1)
    eq(Q.Entries()[1].full, "Ann Ones-Beta", "X takes out the right one")
end)

test("the same person with and without our own realm is one row", function()
    GetNormalizedRealmName = function() return "Home" end
    say("123", "Ann Ones")
    say("123", "Ann Ones-Home", "CHAT_MSG_WHISPER")
    local same = #Q.Entries()
    say("123", "Ann Ones-Alpha")
    local other = #Q.Entries()
    GetNormalizedRealmName = nil
    eq(same, 1)
    eq(other, 2, "another realm is another person")
end)

test("someone who leaves the group leaves the queue, a whisperer from outside stays", function()
    party("Ann Ones", "Ben Twos")
    say("123", "Ann Ones")
    say("123", "Bob Smith", "CHAT_MSG_WHISPER")
    party("Ben Twos")
    Mock.Fire("GROUP_ROSTER_UPDATE")
    eq(#Q.Entries(), 1)
    eq(Q.Entries()[1].name, "Bob Smith")
end)

test("nobody is taken to have left while the group's names are still loading", function()
    party("Ann Ones")
    say("123", "Ann Ones")
    Mock.group, Mock.groupSize = {}, 2 -- two of us, but the other one has no name yet
    Mock.Fire("GROUP_ROSTER_UPDATE")
    eq(#Q.Entries(), 1)
end)

test("a whisperer who joins the group gets the class colour and the announcement", function()
    say("123", "Ann Ones", "CHAT_MSG_WHISPER")
    eq(Q.rows[1].name.color[1], 1, "white while outside")
    Mock.group = { { name = "Ann Ones", token = "MAGE" } }
    Mock.Fire("GROUP_ROSTER_UPDATE")
    eq(Q.rows[1].name.color[1], RAID_CLASS_COLORS.MAGE.r)
    check(macro(Q.rows[1]):find("/party Summoning Ann Ones", 1, true), "announced")
end)

test("the footer follows the shards at once", function()
    say("123", "Ann Ones")
    T.StandardBags()
    T.Bags()
    eq(Q.frame.footer:GetText():match("^%d+"), "12")
end)

test("the pop-up stays on the screen", function()
    eq(Q.frame.clamped, true)
end)
