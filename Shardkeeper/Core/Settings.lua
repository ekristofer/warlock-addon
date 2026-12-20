-- The settings logic with no frames: the summon keywords and the choices the settings window offers. The window
-- (UI/Settings.lua) and the tests call these; the saved values and their defaults are in Core/Core.lua.

local ADDON, ns = ...
local SK = ns.SK
local S = {}
SK.Settings = S

S.KEYWORD_MAX = 8     -- most keywords the summon queue listens for
S.KEYWORD_LEN = 20    -- longest keyword, in characters
S.SIZES = { 80, 100, 125 }
S.OPENS = { "right", "left" }

-- The keywords the summon queue listens for, in the order they were added.
function S.Keywords()
    return SK.db.summon.keywords
end

-- Tidies a keyword the player typed: inner spaces become one, the ends are trimmed and it is lower case.
-- Returns the keyword, or nil and the reason it is not valid.
function S.Clean(word)
    local w = tostring(word or ""):gsub("%s+", " ")
    w = w:match("^%s*(.-)%s*$"):lower()
    if w == "" then return nil, "type a word first" end
    if #w > S.KEYWORD_LEN then return nil, "keep it under " .. S.KEYWORD_LEN .. " characters" end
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
