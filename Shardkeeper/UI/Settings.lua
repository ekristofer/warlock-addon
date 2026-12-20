-- The Settings window. It opens from /sk, the minimap button and a right-click on the gem. Every control writes the
-- saved setting at once and then re-applies it (SK.ApplySettings): the rows defer their layout until combat ends,
-- since they are secure buttons. The window itself is an ordinary frame and can always be opened.

local ADDON, ns = ...
local SK = ns.SK
local S = SK.Settings

local WIDTH, HEIGHT = 500, 850
local LEFT = 18
local GOLD = { 1, 0.82, 0.2 }

local win                -- the window, built on first use
local refreshers = {}    -- functions that set each control from the saved settings

local function changed()
    SK.ApplySettings()
    SK.RefreshSettings()
end

local function text(parent, s, x, y, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    fs:SetText(s)
    return fs
end

local function heading(parent, s, y)
    local fs = text(parent, s, LEFT, y, "GameFontNormal")
    fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3], 1)
    return fs
end

local function button(parent, s, x, y, w, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    b:SetText(s)
    b:SetScript("OnClick", onClick)
    return b
end

-- A tick box with its label. get and set read and write the saved value.
local function check(parent, s, x, y, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y + 2)
    text(parent, s, x + 28, y - 3)
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        changed()
    end)
    refreshers[#refreshers + 1] = function() cb:SetChecked(get() == true) end
    return cb
end

-- A button that turns a setting on or off, shown as "Label: on" or "Label: off".
local function toggle(parent, label, x, y, w, get, set)
    local b
    b = button(parent, label, x, y, w, function()
        set(not get())
        changed()
    end)
    refreshers[#refreshers + 1] = function() b:SetText(label .. ": " .. (get() and "on" or "off")) end
    return b
end

-- A row of buttons, one per option; the chosen one is marked with "> ".
local function choices(parent, x, y, w, options, get, set)
    local list = {}
    for i, o in ipairs(options) do
        local b = button(parent, o.text, x + (i - 1) * (w + 6), y, w, function()
            set(o.value)
            changed()
        end)
        list[#list + 1] = { b = b, value = o.value, text = o.text }
    end
    refreshers[#refreshers + 1] = function()
        for _, e in ipairs(list) do
            e.b:SetText((e.value == get() and "> " or "") .. e.text)
        end
    end
    return list
end

-- A minus, a value and a plus, kept between lo and hi. Returns the minus and plus buttons and the value text.
local function stepper(parent, x, y, get, set, lo, hi)
    local minus = button(parent, "-", x, y, 26, function()
        set(math.max(lo, get() - 1))
        changed()
    end)
    local value = text(parent, "", x + 34, y - 5, "GameFontNormal")
    local plus = button(parent, "+", x + 64, y, 26, function()
        set(math.min(hi, get() + 1))
        changed()
    end)
    refreshers[#refreshers + 1] = function() value:SetText(tostring(get())) end
    return minus, plus, value
end

-- Builds the window once. Control references are kept in win.c, so the tests and the refreshers can reach them.
local function build()
    -- SK.window is cleared when the saved settings are reloaded (the tests do this); then the window is built again.
    if SK.window then
        win = SK.window
        return win
    end
    win = nil
    refreshers = {}
    local f = CreateFrame("Frame", "ShardkeeperSettings", UIParent)
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    f.bg:SetColorTexture(0.08, 0.06, 0.12, 0.96)
    f.c = {}
    local c = f.c

    text(f, "Shardkeeper settings", LEFT, -14, "GameFontNormalLarge")
    c.close = button(f, "Close", WIDTH - 90, -12, 72, function() f:Hide() end)

    local y = -44

    -- Soul shards
    heading(f, "Soul shards", y); y = y - 24
    text(f, "Most loose shards to keep", LEFT, y - 4)
    c.limitMinus, c.limitPlus, c.limitValue = stepper(f, WIDTH - 120, y,
        function() return SK.db.limit end,
        function(n) SK.db.limit = n end, 0, 999)
    y = y - 28
    text(f, "Shards in a soul bag don't count and are never deleted.", LEFT, y, "GameFontDisableSmall"); y = y - 20
    c.deleteButton = check(f, "Show a Delete button on the orb when I'm over the limit", LEFT, y,
        function() return SK.db.delete.button end, function(v) SK.db.delete.button = v end); y = y - 26
    c.deleteConfirm = check(f, "Ask before deleting (a second click confirms)", LEFT, y,
        function() return SK.db.delete.confirm end, function(v) SK.db.delete.confirm = v end); y = y - 26
    c.warn = check(f, "Warn me when I have fewer than", LEFT, y,
        function() return SK.db.delete.warn end, function(v) SK.db.delete.warn = v end)
    c.warnMinus, c.warnPlus, c.warnValue = stepper(f, WIDTH - 120, y,
        function() return SK.db.delete.warnBelow end,
        function(n) SK.db.delete.warnBelow = n end, 1, 99)
    y = y - 34

    -- Widget
    heading(f, "Widget", y); y = y - 24
    text(f, "Gem stone", LEFT, y - 4)
    c.gem = choices(f, LEFT + 100, y, 66, {
        { value = "healthstone", text = "Health" },
        { value = "soulstone", text = "Soul" },
        { value = "spellstone", text = "Spell" },
        { value = "firestone", text = "Fire" },
    }, function() return SK.Stones.Choice() end,
       function(v) SK.SetGemStone(v) end)
    y = y - 28
    text(f, "Rows", LEFT, y - 4)
    c.rowToggles = {}
    for i, key in ipairs({ "buffs", "demons", "utility" }) do
        local title = key:sub(1, 1):upper() .. key:sub(2)
        c.rowToggles[key] = toggle(f, title, LEFT + 100 + (i - 1) * 106, y, 100,
            function() return SK.db.rows.shown[key] ~= false end,
            function(v) SK.db.rows.shown[key] = v end)
    end
    y = y - 28
    text(f, "Size", LEFT, y - 4)
    c.size = choices(f, LEFT + 100, y, 66, {
        { value = 80, text = "80%" },
        { value = 100, text = "100%" },
        { value = 125, text = "125%" },
    }, function() return SK.db.rows.size end,
       function(v) SK.db.rows.size = v end)
    y = y - 28
    text(f, "Rows open to", LEFT, y - 4)
    c.open = choices(f, LEFT + 100, y, 66, {
        { value = "right", text = "Right" },
        { value = "left", text = "Left" },
    }, function() return SK.db.rows.open end,
       function(v) SK.db.rows.open = v end)
    y = y - 28
    c.lock = check(f, "Lock position (shift-drag to move)", LEFT, y,
        function() return SK.db.lock end, function(v) SK.db.lock = v end); y = y - 26
    c.fade = check(f, "Fade out of combat until the mouse is over it", LEFT, y,
        function() return SK.db.fade end, function(v) SK.db.fade = v end); y = y - 34

    -- Soulstone and summons
    heading(f, "Soulstone and summons", y); y = y - 24
    c.soulstoneExpired = check(f, "Tell me when my soulstone runs out", LEFT, y,
        function() return SK.db.notify.soulstoneExpired end,
        function(v) SK.db.notify.soulstoneExpired = v end); y = y - 26
    c.soulstoneGroup = check(f, "Say in group chat who I soulstoned", LEFT, y,
        function() return SK.db.notify.soulstoneGroup end,
        function(v) SK.db.notify.soulstoneGroup = v end); y = y - 26
    c.summonGroup = check(f, "Say in group chat who I'm summoning", LEFT, y,
        function() return SK.db.notify.summonGroup end,
        function(v) SK.db.notify.summonGroup = v end); y = y - 26
    c.summonEnabled = check(f, "Add group members who type a keyword to the summon queue", LEFT, y,
        function() return SK.db.summon.enabled end,
        function(v) SK.db.summon.enabled = v end); y = y - 28

    text(f, "Keywords (up to " .. S.KEYWORD_MAX .. ")", LEFT, y, "GameFontNormalSmall")
    y = y - 18
    local kwTop = y
    c.keywords = {}
    for i = 1, S.KEYWORD_MAX do
        local row = {}
        row.word = text(f, "", LEFT + 8, kwTop - (i - 1) * 22 - 4)
        row.x = button(f, "X", WIDTH - 60, kwTop - (i - 1) * 22, 26, function()
            if row.current then
                S.Remove(row.current)
                changed()
            end
        end)
        c.keywords[i] = row
    end

    -- The box, Add, the status line, the listen row and the version move up and down with the number of keywords,
    -- so the window has no empty gap when the list is short.
    local status = text(f, "", LEFT, 0, "GameFontDisableSmall")
    local function add()
        local raw = c.input:GetText()
        local ok, why = S.Add(raw)
        if ok then
            c.input:SetText("")
            status:SetText("Added \"" .. S.Clean(raw) .. "\".")
        else
            status:SetText(why)
        end
        changed()
    end
    c.input = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    c.input:SetSize(300, 20)
    c.input:SetAutoFocus(false)
    c.input:SetMaxLetters(S.KEYWORD_LEN)
    c.input:SetScript("OnEnterPressed", add)
    c.add = button(f, "Add", WIDTH - 90, 0, 60, add)

    c.listenLabel = text(f, "Listen in", LEFT, 0)
    c.listen = {}
    local listenBtns = {}
    for i, key in ipairs({ "party", "raid", "whisper" }) do
        local title = ({ party = "Party", raid = "Raid", whisper = "Whispers" })[key]
        c.listen[key] = toggle(f, title, LEFT + 100 + (i - 1) * 126, 0, 110,
            function() return SK.db.summon.listen[key] ~= false end,
            function(v) SK.db.summon.listen[key] = v end)
        listenBtns[i] = c.listen[key]
    end

    c.version = text(f, "", LEFT, 0, "GameFontDisableSmall")

    local function placeBelow()
        local n = math.min(#S.Keywords(), S.KEYWORD_MAX)
        local iy = kwTop - n * 22 - 6
        c.input:ClearAllPoints()
        c.input:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT + 8, iy)
        c.add:ClearAllPoints()
        c.add:SetPoint("TOPLEFT", f, "TOPLEFT", WIDTH - 90, iy)
        status:ClearAllPoints()
        status:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, iy - 26)
        local ly = iy - 56
        c.listenLabel:ClearAllPoints()
        c.listenLabel:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, ly - 4)
        for i, b in ipairs(listenBtns) do
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT + 100 + (i - 1) * 126, ly)
        end
        c.version:ClearAllPoints()
        c.version:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, ly - 34)
    end

    refreshers[#refreshers + 1] = function()
        local list = S.Keywords()
        for i, row in ipairs(c.keywords) do
            row.current = list[i]
            if row.current then
                row.word:SetText(row.current)
                row.word:Show()
                row.x:Show()
            else
                row.word:Hide()
                row.x:Hide()
            end
        end
        placeBelow()
    end
    refreshers[#refreshers + 1] = function()
        c.version:SetText("Settings version " .. tostring(SK.db.version))
    end
    placeBelow()

    f:Hide()
    f.status = status
    win = f
    SK.window = f
    return f
end

-- Sets every control from the saved settings. Safe to call when the window is closed or not built.
function SK.RefreshSettings()
    if not win then return end
    for _, fn in ipairs(refreshers) do fn() end
end

function SK.OpenSettings()
    local f = build()
    SK.RefreshSettings()
    f:Show()
end

function SK.ToggleSettings()
    local f = build()
    if f:IsShown() then
        f:Hide()
    else
        SK.OpenSettings()
    end
end
