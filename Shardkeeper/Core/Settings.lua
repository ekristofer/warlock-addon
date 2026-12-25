-- The settings logic with no frames: the summon keywords and the choices the settings window offers. The window
-- (UI/Settings.lua) and the tests call these; the saved values and their defaults are in Core/Core.lua.

local ADDON, ns = ...
local SK = ns.SK
local S = {}
SK.Settings = S

S.KEYWORD_MAX = 8     -- most keywords the summon queue listens for
S.KEYWORD_LEN = 20    -- longest keyword, in characters
S.LIMIT_MAX = 999     -- highest loose-shard limit, in the window and for /sk limit

-- The keywords the summon queue listens for, in the order they were added.
function S.Keywords()
    return SK.db.summon.keywords
end

-- Text in lower case, also the letters string.lower leaves alone because they take two bytes: accented Latin letters
-- (\195\128 to \195\158, so also the Nordic and German ones) and Cyrillic.
function S.Lower(s)
    s = s:lower()
    s = s:gsub("\195([\128-\158])", function(c)
        return c ~= "\151" and "\195" .. string.char(c:byte() + 32) or nil -- \195\151 is the multiplication sign
    end)
    return (s:gsub("\208([\128-\175])", function(c)
        local b = c:byte()
        if b < 144 then return "\209" .. string.char(b + 16) end
        if b < 160 then return "\208" .. string.char(b + 32) end
        return "\209" .. string.char(b - 32)
    end))
end

-- How many characters a text has: every byte but the ones that continue a character.
function S.Length(s)
    return select(2, s:gsub("[^\128-\191]", ""))
end

-- Tidies a keyword the player typed: inner spaces become one, the ends are trimmed and it is lower case.
-- Returns the keyword, or nil and the reason it is not valid.
function S.Clean(word)
    local w = tostring(word or ""):gsub("%s+", " ")
    w = S.Lower(w:match("^%s*(.-)%s*$"))
    if w == "" then return nil, "type a word first" end
    if S.Length(w) > S.KEYWORD_LEN then return nil, "keep it to " .. S.KEYWORD_LEN .. " characters at most" end
    return w
end

-- Adds a keyword. Returns true, or false and the reason.
function S.Add(word)
    local w, why = S.Clean(word)
    if not w then return false, why end
    local list = S.Keywords()
    for _, k in ipairs(list) do
        if k == w then return false, "\"" .. w .. "\" is already in the list" end
    end
    if #list >= S.KEYWORD_MAX then return false, "the list holds " .. S.KEYWORD_MAX .. " words; remove one first" end
    list[#list + 1] = w
    return true
end

-- Removes a keyword. Returns true when it was there.
function S.Remove(word)
    local list = S.Keywords()
    for i, k in ipairs(list) do
        if k == word then
            table.remove(list, i)
            return true
        end
    end
    return false
end

-- The row scale for a size in percent (80, 100 or 125).
function S.Scale(percent)
    return (percent or 100) / 100
end
