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

local events = CreateFrame("Frame")
SK.frame = events
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("BAG_UPDATE")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        SK.LoadDB()
    elseif event == "PLAYER_LOGIN" then
        SK.BuildOrb()
        SK.BuildRows()
        SK.Refresh()
    elseif SK.orb and (event == "BAG_UPDATE" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED") then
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
    else
        SK.Print("commands: /sk limit <n>, /sk show, /sk hide, /sk reset")
    end
end
