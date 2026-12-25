-- The settings (0.5): saved defaults filled in per key, the summon keywords and switches, the settings window
-- and its controls, combat deferral of the row layout, lock and fade of the orb, the delete confirm and warning,
-- the soulstone and summon chat lines, the minimap button and the orb's right-click.

local S = SK.Settings

local function printed(s)
    for _, line in ipairs(Mock.prints) do
        if line:find(s, 1, true) then return true end
    end
    return false
end

local function lastSent()
    return Mock.sent[#Mock.sent]
end

local function say(text, sender, event)
    Mock.Fire(event or "CHAT_MSG_PARTY", text, sender)
end

local function win()
    SK.OpenSettings()
    return SK.window
end

-- One known spell in each of the four groups, so every group button is there.
local function aSpellPerGroup()
    Mock.spells[28176], Mock.spells[688] = "Fel Armor", "Summon Imp"
    Mock.spells[6201], Mock.spells[698] = "Create Healthstone", "Ritual of Summoning"
    Mock.Fire("SPELLS_CHANGED")
end

-- Saved settings and their defaults

test("an old saved file keeps its values and gets the rest of the defaults, per key", function()
    ShardkeeperCharDB = { limit = 4, delete = { button = false } }
    Mock.Fire("ADDON_LOADED", "Shardkeeper")
    eq(SK.db.limit, 4, "kept")
    eq(SK.db.delete.button, false, "kept, nested")
    eq(SK.db.delete.warn, true, "filled in, nested")
    eq(SK.db.delete.warnBelow, 5, "filled in, nested")
    eq(SK.db.rows.size, 100, "filled in, a whole table missing")
    eq(SK.db.rows.shown.demons, true, "filled in, deeper")
    eq(SK.db.notify.summonGroup, true)
    eq(SK.db.summon.listen.whisper, true)
end)

test("a saved keyword list is kept as it is, and an empty one stays empty", function()
    ShardkeeperCharDB = { summon = { keywords = { "sum" } } }
    Mock.Fire("ADDON_LOADED", "Shardkeeper")
    eq(#SK.db.summon.keywords, 1, "the saved list, not the defaults")
    eq(SK.db.summon.keywords[1], "sum")
    ShardkeeperCharDB = { summon = { keywords = {} } }
    Mock.Fire("ADDON_LOADED", "Shardkeeper")
    eq(#SK.db.summon.keywords, 0, "an empty list is not filled back in")
end)

test("the settings version is saved, and is 1 for this release", function()
    eq(SK.SETTINGS_VERSION, 1)
    eq(SK.db.version, 1)
end)

-- Summon keywords

test("a keyword is tidied: trimmed, lower case, inner spaces made one", function()
    local ok = S.Add("   Sum   Pls  ")
    check(ok, "added")
    check(S.Keywords()[3] == "sum pls", "stored tidied")
end)

test("a keyword that is empty, too long, already there or past the limit is refused", function()
    local ok, why = S.Add("   ")
    check(not ok and why:find("type a word"), "empty refused")
    ok, why = S.Add(string.rep("x", 21))
    check(not ok and why:find("20 characters at most"), "too long refused")
    ok, why = S.Add("123")
    check(not ok and why:find("already"), "duplicate refused")
    S.Add("a1"); S.Add("a2"); S.Add("a3"); S.Add("a4"); S.Add("a5"); S.Add("a6")
    eq(#S.Keywords(), 8, "eight words")
    ok, why = S.Add("one more")
    check(not ok and why:find("holds 8"), "ninth refused")
end)

test("a removed keyword no longer summons", function()
    check(S.Remove("123"), "removed")
    check(not S.Remove("123"), "already gone")
    say("123", "Ann X")
    eq(#SK.Queue.Entries(), 0, "no longer a keyword")
    say("summon", "Ann X")
    eq(#SK.Queue.Entries(), 1, "the other keyword still is")
end)

test("a keyword added in settings summons, in any case and with spaces", function()
    S.Add("Sum Pls")
    say("  SUM   pls ", "Ann X")
    eq(#SK.Queue.Entries(), 1)
    eq(SK.Queue.Entries()[1].word, "sum pls")
end)

test("with the summon queue off, keywords add nobody and the pop-up stays hidden", function()
    SK.db.summon.enabled = false
    say("summon", "Ann X")
    eq(#SK.Queue.Entries(), 0)
    eq(SK.Queue.frame:IsShown(), false)
end)

test("a channel switched off is not listened to", function()
    SK.db.summon.listen.whisper = false
    say("summon", "Bob Y", "CHAT_MSG_WHISPER")
    eq(#SK.Queue.Entries(), 0, "whispers ignored")
    say("summon", "Ann X", "CHAT_MSG_PARTY")
    eq(#SK.Queue.Entries(), 1, "party still counts")
end)

-- The window and the ways to open it

test("/sk opens the settings window, and /sk help lists the commands", function()
    SK.Slash("")
    check(SK.window and SK.window:IsShown(), "window shown")
    SK.Slash("help")
    check(printed("(settings)") and printed("/sk rows"), "help lists settings and rows")
end)

test("the minimap button is built at login and toggles the window", function()
    eq(SK.minimap.name, "ShardkeeperMinimap")
    Mock.Click(SK.minimap)
    check(SK.window:IsShown(), "opened")
    Mock.Click(SK.minimap)
    check(not SK.window:IsShown(), "closed")
end)

test("right-click on the orb opens and closes the settings", function()
    Mock.MouseClick(SK.orb, "RightButton")
    check(SK.window and SK.window:IsShown(), "right-click opens")
    Mock.MouseClick(SK.orb, "RightButton")
    check(not SK.window:IsShown(), "and closes")
    eq(Mock.protectedWrites, 0)
end)

test("left-click on the orb opens every spell group, and closes them all when any is open", function()
    aSpellPerGroup()
    SK.db.folded = nil
    SK.Rows.Apply()
    Mock.MouseClick(SK.orb, "LeftButton")
    for _, k in ipairs({ "buffs", "demons", "stones", "utility" }) do eq(SK.Rows.IsFolded(k), false, k .. " open") end
    SK.Rows.ToggleFold("demons")
    Mock.MouseClick(SK.orb, "LeftButton")
    for _, k in ipairs({ "buffs", "demons", "stones", "utility" }) do eq(SK.Rows.IsFolded(k), true, k .. " closed") end
    check(not (SK.window and SK.window:IsShown()), "left-click does not open the settings")
end)

test("left-click on the orb in combat waits for the end of combat, and a drag is not a click", function()
    Mock.spells[698] = "Ritual of Summoning"
    Mock.Fire("SPELLS_CHANGED")
    SK.db.folded = nil
    SK.Rows.Apply()
    Mock.inCombat = true
    Mock.MouseClick(SK.orb, "LeftButton")
    eq(Mock.protectedWrites, 0, "nothing protected changes in combat")
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(SK.Rows.IsFolded("utility"), false, "opened when combat ends")
    SK.db.lock = false
    Mock.MouseDrag(SK.orb, "CENTER", UIParent, "CENTER", 40, 0)
    eq(SK.Rows.IsFolded("utility"), false, "the drag did not close the groups")
end)

test("the Close button hides the window", function()
    local w = win()
    Mock.Click(w.c.close)
    check(not w:IsShown(), "closed")
end)

test("the window shows the saved values", function()
    local w = win()
    eq(w.c.limitValue:GetText(), "10")
    eq(w.c.warnValue:GetText(), "5")
    eq(w.c.version:GetText(), "Settings version 1")
    eq(w.c.size[2].b.selected, true, "the chosen size is filled")
    eq(w.c.size[1].b.selected, false)
    eq(w.c.gem[2].b.selected, true, "the chosen stone is filled")
    eq(w.c.keywords[1].word:GetText(), "123")
    eq(w.c.keywords[3].word:IsShown(), false, "an empty keyword row is hidden")
end)

-- The controls write the settings

test("the limit steps up and down, and not below zero", function()
    local w = win()
    Mock.Click(w.c.limitPlus)
    eq(SK.db.limit, 11)
    eq(w.c.limitValue:GetText(), "11")
    SK.db.limit = 0
    SK.RefreshSettings()
    Mock.Click(w.c.limitMinus)
    eq(SK.db.limit, 0, "stays at zero")
end)

test("the warning level steps up", function()
    local w = win()
    Mock.Click(w.c.warnPlus)
    eq(SK.db.delete.warnBelow, 6)
    eq(w.c.warnValue:GetText(), "6")
end)

test("the gem stone is chosen in the window and saved", function()
    local w = win()
    Mock.Click(w.c.gem[1].b)
    eq(SK.db.gemStone, "healthstone")
    eq(SK.gem.status.title, "Healthstone", "the gem follows")
    eq(w.c.gem[1].b.selected, true)
    eq(w.c.gem[2].b.selected, false)
end)

test("a row is shown or hidden from the window", function()
    Mock.spells[688] = "Summon Imp"
    Mock.Fire("SPELLS_CHANGED")
    local w = win()
    Mock.Click(w.c.rowToggles.demons)
    eq(SK.db.rows.shown.demons, false)
    eq(w.c.rowToggles.demons:GetText(), "Demons: off")
    local rows = SK.Rows.rows
    eq(rows[2]:IsShown(), false, "the Demons row is hidden")
    Mock.Click(w.c.rowToggles.demons)
    eq(rows[2]:IsShown(), true, "and shown again")
end)

test("the row size is a scale of the whole block", function()
    local w = win()
    Mock.Click(w.c.size[3].b)
    eq(SK.db.rows.size, 125)
    eq(ShardkeeperRows:GetScale(), 1.25)
    eq(Mock.protectedWrites, 0)
end)

test("rows open to the left: the group buttons and the rows are mirrored", function()
    Mock.spells[28176] = "Fel Armor"
    Mock.Fire("SPELLS_CHANGED")
    local w = win()
    local rf = SK.Rows.rows[1]
    Mock.Click(w.c.open[2].b)
    eq(SK.db.rows.open, "left")
    local _, _, _, x = rf.cat:GetPoint()
    check(x < 60, "group button on the orb's left (left of the disc's centre)")
    eq(rf:GetPoint(1), "TOPRIGHT", "the row runs out to the left")
    Mock.Click(w.c.open[1].b)
    _, _, _, x = rf.cat:GetPoint()
    check(x > 0, "back on the right")
    eq(rf:GetPoint(1), "TOPLEFT")
end)

test("a size or direction change in combat waits until combat ends", function()
    local w = win()
    Mock.inCombat = true
    Mock.Click(w.c.size[1].b)
    eq(SK.db.rows.size, 80, "the setting is saved")
    eq(ShardkeeperRows:GetScale(), 1, "the rows do not move in combat")
    eq(Mock.protectedWrites, 0)
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(ShardkeeperRows:GetScale(), 0.8, "applied when combat ends")
end)

test("the lock and fade checkboxes save their values", function()
    local w = win()
    eq(w.c.lock:GetChecked(), true, "locked by default")
    Mock.Click(w.c.lock)
    eq(SK.db.lock, false)
    Mock.Click(w.c.fade)
    eq(SK.db.fade, true)
end)

test("the summon and soulstone checkboxes save their values", function()
    local w = win()
    Mock.Click(w.c.soulstoneGroup)
    eq(SK.db.notify.soulstoneGroup, true)
    Mock.Click(w.c.summonGroup)
    eq(SK.db.notify.summonGroup, false)
    Mock.Click(w.c.soulstoneExpired)
    eq(SK.db.notify.soulstoneExpired, false)
    Mock.Click(w.c.summonEnabled)
    eq(SK.db.summon.enabled, false)
    Mock.Click(w.c.listen.raid)
    eq(SK.db.summon.listen.raid, false)
    eq(w.c.listen.raid:GetText(), "Raid: off")
end)

test("a keyword is added from the window's box, and a refusal says why", function()
    local w = win()
    w.c.input:SetText("sum pls")
    w.c.input.scripts.OnEnterPressed(w.c.input)
    check(S.Keywords()[3] == "sum pls", "added")
    eq(w.c.input:GetText(), "", "box cleared")
    w.c.input:SetText("123")
    w.c.add.scripts.OnClick(w.c.add)
    eq(#S.Keywords(), 3, "duplicate not added")
    eq(w.status:GetText(), "\"123\" is already in the list")
end)

test("a keyword is removed with its X from the window", function()
    local w = win()
    Mock.Click(w.c.keywords[1].x)
    eq(S.Keywords()[1], "summon", "123 removed")
    eq(w.c.keywords[1].word:GetText(), "summon")
end)

-- The orb: lock, fade, delete and warning

test("a locked orb moves only with shift held", function()
    SK.orb.moving = nil
    SK.orb.scripts.OnDragStart(SK.orb)
    check(not SK.orb.moving, "no move without shift")
    Mock.shift = true
    SK.orb.scripts.OnDragStart(SK.orb)
    check(SK.orb.moving, "moves with shift")
end)

test("an unlocked orb moves without shift, and not in combat", function()
    SK.db.lock = false
    SK.orb.moving = nil
    SK.orb.scripts.OnDragStart(SK.orb)
    check(SK.orb.moving, "moves")
    SK.orb.moving = nil
    Mock.inCombat = true
    SK.orb.scripts.OnDragStart(SK.orb)
    check(not SK.orb.moving, "not in combat")
    check(printed("can't be moved in combat"), "said why")
end)

test("fade: the orb stays solid while the mouse is over one of its rows", function()
    aSpellPerGroup()
    SK.db.fade = true
    Mock.mouseOver = SK.Rows.rows[1]
    SK.UpdateFade()
    eq(SK.orb:GetAlpha(), 1, "a row counts as the orb")
    Mock.mouseOver = nil
    SK.UpdateFade()
    eq(SK.orb:GetAlpha(), 0.35)
end)

test("fade: out of combat the orb is faint until the mouse is over it", function()
    SK.db.fade = true
    SK.UpdateFade()
    eq(SK.orb:GetAlpha(), 0.35)
    Mock.mouseOver = SK.orb
    SK.UpdateFade()
    eq(SK.orb:GetAlpha(), 1, "full while the mouse is over it")
    Mock.mouseOver = nil
    Mock.inCombat = true
    SK.UpdateFade()
    eq(SK.orb:GetAlpha(), 1, "full in combat")
end)

test("the Delete button is hidden when its setting is off, even over the limit", function()
    T.StandardBags()
    SK.db.delete.button = false
    SK.SetLimit(4)
    check(not SK.orb.delete:IsShown(), "hidden")
    local r, g = SK.orb.total:GetTextColor()
    check(r == 1 and g < 0.5, "still red")
end)

test("with ask before deleting, the first click only asks, and a second click deletes", function()
    T.StandardBags()
    SK.SetLimit(4)
    SK.db.delete.confirm = true
    SK.Refresh()
    Mock.Click(SK.orb.delete)
    eq(Mock.deleted, 0, "nothing deleted on the first click")
    eq(SK.orb.delete.text, "Really delete?")
    Mock.Click(SK.orb.delete)
    eq(Mock.deleted, 1, "one deleted on the second click")
    T.Bags()
    Mock.Click(SK.orb.delete)
    eq(Mock.deleted, 2, "the next click within a few seconds does not ask again")
end)

test("the ask goes back to normal after a few seconds", function()
    T.StandardBags()
    SK.SetLimit(4)
    SK.db.delete.confirm = true
    SK.Refresh()
    Mock.Click(SK.orb.delete)
    eq(SK.orb.delete.text, "Really delete?")
    Mock.Flush(6)
    eq(SK.orb.delete.text, "Delete 1 of 3")
    eq(Mock.deleted, 0)
end)

test("under the warning level the total is amber and said once in chat", function()
    Mock.SetBag(0, 0, 16, { { 6265, 3 } })
    SK.Refresh()
    local r, g = SK.orb.total:GetTextColor()
    check(r == 1 and math.abs(g - 0.7) < 0.01, "amber")
    check(printed("under your warning level of 5"), "said")
    local count = 0
    for _, line in ipairs(Mock.prints) do
        if line:find("warning level", 1, true) then count = count + 1 end
    end
    SK.Refresh()
    local again = 0
    for _, line in ipairs(Mock.prints) do
        if line:find("warning level", 1, true) then again = again + 1 end
    end
    eq(again, count, "not said again on the next refresh")
end)

test("the warning can be switched off", function()
    Mock.SetBag(0, 0, 16, { { 6265, 3 } })
    SK.db.delete.warn = false
    SK.Refresh()
    local r, g = SK.orb.total:GetTextColor()
    check(r > 0.9 and g > 0.9, "white (the board's pale lilac white)")
end)

-- Chat lines

test("a soulstone that runs out is said once in chat", function()
    SK.db.soulstone = { target = "Bob", startedAt = 0 }
    Mock.now = 2000
    SK.UpdateGem()
    check(printed("your soulstone on Bob has run out"), "said")
    eq(SK.db.soulstone, nil, "forgotten")
end)

test("the soulstone expiry line can be switched off", function()
    SK.db.notify.soulstoneExpired = false
    SK.db.soulstone = { target = "Bob", startedAt = 0 }
    Mock.now = 2000
    SK.UpdateGem()
    check(not printed("has run out"), "not said")
end)

test("casting a soulstone can be said in the group", function()
    Mock.spells[20707] = "Soulstone Resurrection"
    Mock.group = { { name = "Ann X", token = "PALADIN" } }
    Mock.targetName = "Ann X"
    SK.db.notify.soulstoneGroup = true
    Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20707)
    eq(lastSent().text, "Soulstoned Ann X")
    eq(lastSent().channel, "PARTY")
end)

test("a soulstone is not announced when the setting is off or we are alone", function()
    Mock.spells[20707] = "Soulstone Resurrection"
    Mock.targetName = "Ann X"
    SK.db.notify.soulstoneGroup = true
    Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20707)
    eq(#Mock.sent, 0, "alone, nothing sent")
    Mock.group = { { name = "Ann X", token = "PALADIN" } }
    SK.db.notify.soulstoneGroup = false
    Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20707)
    eq(#Mock.sent, 0, "off, nothing sent")
end)

test("the summon line in party can be switched off", function()
    Mock.group = { { name = "Ann X", token = "PALADIN" } }
    SK.db.notify.summonGroup = false
    say("summon", "Ann X")
    local macro = SK.Queue.rows[1].summon:GetAttribute("macrotext1")
    check(macro:find("/cast Ritual of Summoning", 1, true), "still summons")
    check(not macro:find("please click", 1, true), "no line in chat")
end)

test("the minimap button is round with the addon's icon, and the addon compartment opens the settings too", function()
    eq(SK.minimap.icon.tex, SK.ICON)
    check(SK.ICON:find("Media", 1, true), "the icon ships in Media")
    Shardkeeper_OnAddonCompartmentClick()
    check(SK.window and SK.window:IsShown(), "compartment opens the window")
    Shardkeeper_OnAddonCompartmentClick()
    check(not SK.window:IsShown(), "and closes it")
end)

-- 1.0.1

test("a keyword counts letters, not bytes, and its capitals match", function()
    check(S.Add("\208\191\209\128\208\184\208\183\209\139\208\178\208\176\209\130\208\181\208\187\209\140"), "11 Cyrillic letters fit")
    check(S.Add("h\195\164mta mig"), "added")
    say("H\195\132MTA MIG", "Ann X")
    eq(#SK.Queue.Entries(), 1, "in capitals too")
    eq(S.Lower("\195\133\195\132\195\150 \195\151"), "\195\165\195\164\195\182 \195\151", "the multiplication sign is no letter")
    eq(S.Lower("\208\159\208\160\208\129"), "\208\191\209\128\209\145", "Cyrillic capitals")
end)

test("a damaged setting gets its default back, and the rest is kept", function()
    ShardkeeperCharDB = { limit = "abc", ring = "x", fade = true, pos = { point = 5 }, soulstone = "gone",
        folded = 3, summon = { keywords = { "sum", 7 } } }
    Mock.Fire("ADDON_LOADED", "Shardkeeper")
    eq(SK.db.limit, 10)
    eq(SK.db.ring.goal, 10)
    eq(SK.db.fade, true, "kept")
    eq(SK.db.pos, nil)
    eq(SK.db.soulstone, nil)
    eq(SK.db.folded, nil)
    eq(#SK.db.summon.keywords, 1)
    SK.Refresh()
    ShardkeeperCharDB = "broken"
    Mock.Fire("ADDON_LOADED", "Shardkeeper")
    eq(SK.db.limit, 10, "a file that is no table at all")
end)

test("a limit over 999, saved by 1.0.0, comes down to 999", function()
    ShardkeeperCharDB = { limit = 5000 }
    Mock.Fire("ADDON_LOADED", "Shardkeeper")
    eq(SK.db.limit, 999)
end)

test("fade: solid from the first moment of combat, faint again after it", function()
    SK.db.fade = true
    SK.Refresh()
    eq(SK.orb:GetAlpha(), 0.35)
    T.StartCombat()
    eq(SK.orb:GetAlpha(), 1)
    T.EndCombat()
    eq(SK.orb:GetAlpha(), 0.35)
end)

test("fade: the group buttons, spell buttons and the gem wake the orb, and it fades again after them", function()
    aSpellPerGroup()
    SK.db.fade = true
    local rf = SK.Rows.rows[2]
    for name, f in pairs({ group = rf.cat, spell = rf.buttons[1], gem = SK.gem, delete = SK.orb.delete }) do
        Mock.mouseOver = nil
        SK.UpdateFade()
        eq(SK.orb:GetAlpha(), 0.35, name .. ": faint before")
        f.scripts.OnEnter(f)
        eq(SK.orb:GetAlpha(), 1, name .. ": solid under the mouse")
        if f.scripts.OnLeave then f.scripts.OnLeave(f) end
        Mock.Flush(1)
        eq(SK.orb:GetAlpha(), 0.35, name .. ": faint after")
    end
end)

test("fade: a closed row that lies under the mouse does not keep the orb solid", function()
    aSpellPerGroup()
    SK.db.fade = true
    SK.Rows.ToggleFold("demons")
    Mock.mouseOver = SK.Rows.rows[2]
    SK.UpdateFade()
    eq(SK.orb:GetAlpha(), 0.35)
end)
