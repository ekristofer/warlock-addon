-- Shardkeeper: shard orb, loose-shard limit and one-click delete of the extra.
-- Core: namespace, saved settings, events and the /sk command.

local ADDON, ns = ...
local SK = {}
ns.SK = SK
_G.Shardkeeper = SK

SK.DEFAULTS = {
    limit = 10,   -- most soul shards allowed loose (outside soul bags); GUESS, to tune in game
    shown = true, -- orb visible
    pos = nil,    -- { point, relPoint, x, y } once moved; centre of the screen until then
}

function SK.Print(msg)
    print("|cff9d7bffShardkeeper|r: " .. tostring(msg))
end

local function applyDefaults(db)
    for key, value in pairs(SK.DEFAULTS) do
        if db[key] == nil then db[key] = value end
    end
    return db
end

-- Loads ShardkeeperCharDB (per character) and fills in missing defaults.
function SK.LoadDB()
    ShardkeeperCharDB = applyDefaults(ShardkeeperCharDB or {})
    SK.db = ShardkeeperCharDB
    return SK.db
end

function SK.SetLimit(n)
    SK.db.limit = n
    if SK.Refresh then SK.Refresh() end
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

local events = CreateFrame("Frame")
SK.frame = events
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("BAG_UPDATE")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
events:RegisterEvent("SPELLS_CHANGED")
events:SetScript("OnEvent", function(_, event, arg1, _, arg3)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        SK.LoadDB()
    elseif event == "PLAYER_LOGIN" then
        SK.BuildOrb()
        buildRows()
        buildGem()
        buildQueue()
        SK.Refresh()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        -- arg1 is the unit, arg3 the spell ID: only our own casts count
        if arg1 == "player" and SK.Soulstone and SK.Soulstone.OnCast(arg3) then SK.UpdateGem() end
    elseif SK.orb and (event == "BAG_UPDATE" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED" or event == "SPELLS_CHANGED") then
        SK.Refresh()
    end
end)

SLASH_SHARDKEEPER1 = "/sk"
SlashCmdList["SHARDKEEPER"] = function(msg)
    SK.Slash(msg)
end

function SK.Slash(msg)
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "limit" then
        local n = tonumber(arg)
        if n and n >= 0 and n == math.floor(n) then
            SK.SetLimit(n)
            SK.Print("loose shard limit is " .. n)
        else
            SK.Print("usage: /sk limit <whole number, 0 or more>")
        end
    elseif cmd == "hide" or cmd == "show" then
        SK.db.shown = (cmd == "show")
        if SK.orb then SK.orb:SetShown(SK.db.shown) end
    elseif cmd == "reset" then
        SK.db.pos = nil
        if SK.orb then
            SK.orb:ClearAllPoints()
            SK.orb:SetPoint("CENTER")
        end
        SK.Print("orb moved back to the centre")
    elseif cmd == "gem" then
        local key = arg:lower()
        if key == "status" then
            for _, line in ipairs(SK.GemReport()) do SK.Print(line) end
        elseif key == "" then
            SK.Print("the gem tracks " .. SK.Stones.Get(SK.Stones.Choice()).title .. ". Choose: " .. SK.Stones.KeyList())
        elseif SK.Stones.Get(key) then
            SK.SetGemStone(key)
            SK.Print("the gem now tracks " .. SK.Stones.Get(key).title .. ". Left-click creates one.")
        else
            SK.Print("usage: /sk gem <" .. SK.Stones.KeyList() .. ">")
        end
    elseif cmd == "rows" then
        if not SK.Rows then
            SK.Print("the spell rows are not loaded. Quit the game completely and start it again: /reload does not read new files.")
            return
        end
        for _, line in ipairs(SK.Rows.Report()) do SK.Print(line) end
    else
        SK.Print("commands: /sk limit <n>, /sk show, /sk hide, /sk reset, /sk gem <stone or status>, /sk rows")
    end
end
