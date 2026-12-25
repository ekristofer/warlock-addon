-- Shardkeeper: shard orb, loose-shard limit and one-click delete of the extra.
-- Core: namespace, saved settings, events and the /sk command.

local ADDON, ns = ...
local SK = {}
ns.SK = SK
_G.Shardkeeper = SK

-- The addon's icon (the minimap button, the addon list and the addon compartment).
SK.ICON = "Interface\\AddOns\\Shardkeeper\\Media\\Icon"

-- The settings version. Bump it when a saved setting changes meaning, and add a step to migrate() below.
SK.SETTINGS_VERSION = 1

-- Every saved setting and its default. Nested tables are filled in one key at a time, so a saved file from an
-- older version keeps what it has and gets the rest. Lists (keywords) are not filled in: an empty list stays empty.
SK.DEFAULTS = {
    version = SK.SETTINGS_VERSION,
    limit = 10,        -- most soul shards allowed loose (outside soul bags); GUESS, to tune in game
    shown = true,      -- orb visible
    pos = nil,         -- { point, relPoint, x, y } once moved; centre of the screen until then
    lock = true,       -- the orb only moves while shift is held
    fade = false,      -- out of combat, the orb fades until the mouse is over it
    gemStone = "soulstone",
    ring = {
        sections = true,   -- the ring is cut into sections: one per soul bag slot, or up to the goal
        goal = 10,         -- with no soul bag, the ring fills toward this many shards (0: no goal, an empty ring)
        inner = "none",    -- the thin ring inside: "none", "mana", "health" or "both" (health left, mana right)
    },
    delete = {
        button = true,     -- show the Delete button on the orb when over the limit
        confirm = false,   -- a second click is needed to delete
        warn = true,       -- the total turns amber below warnBelow
        warnBelow = 5,
    },
    rows = {
        shown = { buffs = true, demons = true, stones = true, utility = true },
        size = 100,        -- percent: 80, 100 or 125
        open = "right",    -- the rows open to the "right" or "left" of the orb
    },
    notify = {
        soulstoneExpired = true,  -- chat line when our soulstone runs out
        soulstoneGroup = false,   -- say in party or raid who we soulstoned
        summonGroup = true,       -- say in party or raid who we are summoning
    },
    summon = {
        enabled = true,
        keywords = { "123", "summon" },
        listen = { party = true, raid = true, whisper = true },
    },
}

function SK.Print(msg)
    print("|cff9d7bffShardkeeper|r: " .. tostring(msg))
end

-- The safety net around every event handler: WoW Forever blocks more in combat than we know of, and an error in an
-- event handler repeats on every event (180 times in one fight). Runs fn(...) protected; on an error it prints one
-- chat line per place and session and carries on. The tests set SK.strict, so there the error is raised instead.
SK.safeWarned = {}
function SK.Safe(where, fn, ...)
    if SK.strict then return fn(...) end
    local ok, err = pcall(fn, ...)
    if not ok and not SK.safeWarned[where] then
        SK.safeWarned[where] = true
        SK.Print("something the game blocks stopped " .. where .. (InCombatLockdown() and " in combat" or "")
            .. ". It tries again on the next update. Please report this line: " .. tostring(err))
    end
end

-- Whether we are in a fight. PLAYER_REGEN_DISABLED fires a moment before InCombatLockdown() turns true, so what is
-- drawn at the start of combat (the fade, the Delete button) asks here. What the game refuses in combat (moving or
-- changing secure buttons) goes by InCombatLockdown() alone: until that is true it is still allowed.
function SK.InCombat()
    return SK.fighting == true or InCombatLockdown()
end

-- Registers a unit event for the player only, so the same event for a whole raid does not reach us.
function SK.RegisterPlayerEvent(frame, event)
    if frame.RegisterUnitEvent then frame:RegisterUnitEvent(event, "player") else frame:RegisterEvent(event) end
end

-- Whether this character is not a warlock: then nothing is built. False when the client does not say.
function SK.WrongClass()
    if not UnitClass then return false end
    local _, class = UnitClass("player")
    if SK.Compat.Secret(class) or not class then return false end
    return class ~= "WARLOCK"
end

-- Says a line in party or raid, when we are in one. Quiet when solo. The game may refuse an addon's chat line (in
-- combat on WoW Forever): then the line is printed to you instead. Returns true when it was sent.
function SK.Chat(text)
    local channel
    local raid, group = IsInRaid and IsInRaid(), IsInGroup and IsInGroup()
    if SK.Compat.Secret(raid) or SK.Compat.Secret(group) then
        raid, group = false, false
    end
    if raid then
        channel = "RAID"
    elseif group then
        channel = "PARTY"
    end
    if not (channel and SendChatMessage) then return false end
    if pcall(SendChatMessage, text, channel) then return true end
    SK.Print(text .. " (the game did not let Shardkeeper say this in chat)")
    return false
end

local function copy(value)
    if type(value) ~= "table" then return value end
    local t = {}
    for k, v in pairs(value) do t[k] = copy(v) end
    return t
end

-- A list is a table whose first key is 1. Lists are copied from the defaults only when missing.
local function isList(t) return t[1] ~= nil end

-- A missing setting, or one of the wrong type (a damaged file), gets its default.
local function fill(db, defaults)
    for key, value in pairs(defaults) do
        if type(db[key]) ~= type(value) then
            db[key] = copy(value)
        elseif type(value) == "table" and not isList(value) then
            fill(db[key], value)
        end
    end
    return db
end

-- The saved values that have no default, dropped when they are not what we save there.
local function dropDamaged(db)
    local pos, stone = db.pos, db.soulstone
    if pos ~= nil and not (type(pos) == "table" and type(pos.point) == "string" and type(pos.x) == "number"
        and type(pos.y) == "number") then
        db.pos = nil
    end
    if stone ~= nil and not (type(stone) == "table" and type(stone.startedAt) == "number"
        and type(stone.target) == "string") then
        db.soulstone = nil
    end
    if type(db.folded) ~= "table" then db.folded = nil end
    local words = db.summon.keywords
    for i = #words, 1, -1 do
        if type(words[i]) ~= "string" then table.remove(words, i) end
    end
end

-- Steps from an older settings version to the current one, run before the defaults are filled in, so db.version is
-- still the version the file was saved with (nil in a new or very old file). Nothing to do yet at version 1.
local function migrate(db)
    db.version = SK.SETTINGS_VERSION
    return db
end

-- Loads ShardkeeperCharDB (per character), brings it to the current version and fills in missing settings.
function SK.LoadDB()
    local db = type(ShardkeeperCharDB) == "table" and ShardkeeperCharDB or {}
    ShardkeeperCharDB = fill(migrate(db), SK.DEFAULTS)
    dropDamaged(ShardkeeperCharDB)
    ShardkeeperCharDB.limit = math.max(0, math.min(SK.Settings.LIMIT_MAX, ShardkeeperCharDB.limit))
    SK.db = ShardkeeperCharDB
    return SK.db
end

function SK.SetLimit(n)
    SK.db.limit = n
    if SK.Refresh then SK.Refresh() end
    if SK.RefreshSettings then SK.RefreshSettings() end
end

-- Puts the orb back at the centre of the screen. The orb holds secure buttons, so in combat this waits for
-- PLAYER_REGEN_ENABLED (see SK.Slash).
function SK.ResetOrb()
    if InCombatLockdown() then
        SK.resetPending = true
        return
    end
    SK.resetPending = false
    if not SK.orb then return end
    SK.orb:ClearAllPoints()
    SK.orb:SetPoint("CENTER")
end

-- Re-applies every setting to what is on screen: the rows (deferred in combat), the orb and the queue.
function SK.ApplySettings()
    if SK.Rows and SK.Rows.Apply then SK.Rows.Apply() end
    if SK.Refresh then SK.Refresh() end
    if SK.Queue and SK.Queue.Refresh then SK.Queue.Refresh() end
end

-- Builds the spell rows without letting a problem there stop the orb: the orb is already built and
-- refreshed even when the rows fail, and the chat says why.
local function buildRows()
    if not SK.BuildRows then
        SK.Print("the spell rows are missing. Quit the game completely and start it again: /reload does not read new files.")
        return
    end
    local ok, err = pcall(SK.BuildRows)
    if not ok then SK.Print("the spell rows failed to build: " .. tostring(err)) end
end

-- Builds the soulstone gem, again without letting a problem stop the orb.
local function buildGem()
    if not SK.BuildGem then
        SK.Print("the soulstone gem is missing. Quit the game completely and start it again: /reload does not read new files.")
        return
    end
    local ok, err = pcall(SK.BuildGem, SK.orb)
    if not ok then SK.Print("the soulstone gem failed to build: " .. tostring(err)) end
end

-- Builds the summon queue pop-up under the orb, again without letting a problem stop the orb.
local function buildQueue()
    if not SK.BuildQueue then
        SK.Print("the summon queue is missing. Quit the game completely and start it again: /reload does not read new files.")
        return
    end
    local ok, err = pcall(SK.BuildQueue)
    if not ok then SK.Print("the summon queue failed to build: " .. tostring(err)) end
end

-- Builds the minimap button, again without letting a problem stop the orb.
local function buildMinimap()
    if not SK.BuildMinimap then
        SK.Print("the minimap button is missing. Quit the game completely and start it again: /reload does not read new files.")
        return
    end
    local ok, err = pcall(SK.BuildMinimap)
    if not ok then SK.Print("the minimap button failed to build: " .. tostring(err)) end
end

-- Shows or hides the orb as saved. The orb holds secure buttons, so the game refuses this in combat: it waits for
-- PLAYER_REGEN_ENABLED then.
function SK.ApplyShown()
    if not SK.orb then return end
    if InCombatLockdown() then
        SK.shownPending = true
        return
    end
    SK.shownPending = false
    SK.orb:SetShown(SK.db.shown)
end

-- The one bag handler. BAG_UPDATE fires once per bag and often several times in a row (a loot, a delete, a stone
-- made), so updates are bundled: the first one starts a short timer, and when it runs the bags are read once for the
-- orb, the gem, the rows and a delete that waits for its confirmation.
SK.BAG_DELAY = 0.1
function SK.BagsChanged()
    SK.bagTimer = false
    if SK.Shards then SK.Shards.Forget() end
    if SK.Shards and SK.Shards.IsWaiting() then SK.Shards.Confirm(false) end
    if SK.Soulstone and SK.Soulstone.BagsChanged and SK.Soulstone.BagsChanged() and SK.UpdateGem then SK.UpdateGem() end
    if SK.orb then SK.Refresh() end
    if SK.Rows and SK.Rows.BagsChanged then SK.Rows.BagsChanged() end
end

local function bagUpdate()
    if SK.Shards then SK.Shards.Forget() end -- whoever asks before the timer runs gets the new bags
    if SK.bagTimer then return end
    if C_Timer and C_Timer.After then
        SK.bagTimer = true
        C_Timer.After(SK.BAG_DELAY, function() SK.Safe("the bag update", SK.BagsChanged) end)
    else
        SK.BagsChanged()
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("BAG_UPDATE")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
SK.RegisterPlayerEvent(events, "UNIT_SPELLCAST_SUCCEEDED")
events:RegisterEvent("SPELLS_CHANGED")
local function onEvent(event, arg1, arg3)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        SK.LoadDB()
    elseif event == "PLAYER_LOGIN" then
        SK.notWarlock = SK.WrongClass()
        if SK.notWarlock then return end -- another class: no orb, no buttons, no chat lines
        SK.BuildOrb()
        buildRows()
        buildGem()
        buildQueue()
        buildMinimap()
        SK.Refresh()
    elseif event == "BAG_UPDATE" then
        bagUpdate()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        -- arg1 is the unit, arg3 the spell ID: only our own casts count
        if arg1 == "player" and SK.Soulstone and SK.Soulstone.OnCast(arg3) then SK.UpdateGem() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        SK.fighting = false
        SK.Shards.Forget() -- what the game hid in combat can be read again
        if SK.orb then SK.FinishMove() end
        if SK.resetPending then SK.ResetOrb() end
        if SK.shownPending then SK.ApplyShown() end
        if SK.orb then SK.Refresh() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        SK.fighting = true
        if SK.orb then
            SK.FinishMove() -- the last moment the game lets the orb be put down
            SK.Refresh()
        end
    elseif event == "SPELLS_CHANGED" then
        SK.Compat.ForgetSpellBook()
        if SK.orb then SK.Refresh() end
    end
end
events:SetScript("OnEvent", function(_, event, arg1, _, arg3)
    SK.Safe("the orb (" .. event .. ")", onEvent, event, arg1, arg3)
end)

SLASH_SHARDKEEPER1 = "/sk"
SlashCmdList["SHARDKEEPER"] = function(msg)
    SK.Slash(msg)
end

local HELP = "commands: /sk (settings), /sk limit <n>, /sk show, /sk hide, /sk reset, /sk gem <stone or status>, /sk rows, /sk shards, /sk help"

function SK.Slash(msg)
    if SK.notWarlock then
        SK.Print("this is a warlock addon, so it does nothing on this character")
        return
    end
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "" or cmd == "settings" or cmd == "options" then
        if SK.OpenSettings then
            SK.OpenSettings()
        else
            SK.Print("the settings window is missing. Quit the game completely and start it again: /reload does not read new files.")
        end
    elseif cmd == "limit" then
        local n = arg:match("^%d+$") and tonumber(arg)
        if n and n <= SK.Settings.LIMIT_MAX then
            SK.SetLimit(n)
            SK.Print("loose shard limit is " .. n)
        else
            SK.Print("usage: /sk limit <whole number, 0 to " .. SK.Settings.LIMIT_MAX .. ">")
        end
    elseif cmd == "hide" or cmd == "show" then
        SK.db.shown = (cmd == "show")
        SK.ApplyShown()
        if SK.shownPending then
            SK.Print("the orb " .. (SK.db.shown and "shows" or "hides") .. " when combat ends")
        end
    elseif cmd == "reset" then
        SK.db.pos = nil
        if InCombatLockdown() then
            SK.resetPending = true
            SK.Print("the orb moves back to the centre when combat ends")
        else
            SK.ResetOrb()
            SK.Print("orb moved back to the centre")
        end
    elseif cmd == "gem" then
        local key = arg:lower()
        if key == "status" then
            for _, line in ipairs(SK.GemReport()) do SK.Print(line) end
        elseif key == "" then
            SK.Print("the gem tracks " .. SK.Stones.Get(SK.Stones.Choice()).title .. ". Choose: " .. SK.Stones.KeyList())
        elseif SK.Stones.Get(key) then
            SK.SetGemStone(key)
            SK.Print("the gem now tracks " .. SK.Stones.Get(key).title .. ". Left-click uses one, right-click makes one.")
        else
            SK.Print("usage: /sk gem <" .. SK.Stones.KeyList() .. ">")
        end
    elseif cmd == "rows" then
        if not SK.Rows then
            SK.Print("the spell rows are not loaded. Quit the game completely and start it again: /reload does not read new files.")
            return
        end
        for _, line in ipairs(SK.Rows.Report()) do SK.Print(line) end
    elseif cmd == "shards" then
        if not SK.Shards then
            SK.Print("the shard counter is not loaded. Quit the game completely and start it again: /reload does not read new files.")
            return
        end
        for _, line in ipairs(SK.Shards.Report()) do SK.Print(line) end
    elseif cmd == "help" then
        SK.Print(HELP)
    else
        SK.Print(HELP)
    end
end
