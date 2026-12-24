-- The Settings window. It opens from /sk, the minimap button and a right-click on the orb. Every control writes the
-- saved setting at once and then re-applies it (SK.ApplySettings): the rows defer their layout until combat ends,
-- since they are secure buttons. The window itself is an ordinary frame and can always be opened.
--
-- The look (1.0.0-beta8, Kristofer: "a rectangle of color and then buttons and text"): a dark panel with a gold
-- border and a header bar you drag it by, two columns of sections under gold headings with a thin rule, and the
-- addon's own flat buttons (UI/Style.lua): bronze-edged, the chosen option filled purple.

local ADDON, ns = ...
local SK = ns.SK
local S = SK.Settings

local WIDTH, HEIGHT = 820, 600
local HEAD_H = 40
local COL_W = 378
local COLS = { 20, 20 + COL_W + 24 } -- the two columns' left edges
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

-- A gold heading with a thin rule under it, across the column.
local function heading(parent, s, x, y)
    local fs = text(parent, s, x, y, "GameFontNormal")
    fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3], 1)
    local rule = parent:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - 17)
    rule:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + COL_W, y - 17)
    local C = SK.Style.C
    rule:SetColorTexture(C.panelEdge[1], C.panelEdge[2], C.panelEdge[3], 0.55)
    return fs
end

-- The addon's flat button: bronze edge, dark fill, light text. SetSelected fills it purple (the chosen option).
local LOOK = { border = { 0.42, 0.33, 0.24 }, fill = { 0.14, 0.11, 0.09 }, text = { 0.96, 0.9, 0.78 } }
local ON = { border = { 0.69, 0.49, 1 }, fill = { 0.27, 0.16, 0.38 } }
local function button(parent, s, x, y, w, onClick)
    local b = SK.Style.Button(parent, nil, w, 22, LOOK)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    b:SetText(s)
    b:SetScript("OnClick", onClick)
    function b:SetSelected(on)
        self.selected = on and true or false
        if on then SK.Style.SetBox(self, ON.border, ON.fill) else SK.Style.SetBox(self, LOOK.border, LOOK.fill) end
    end
    return b
end

-- A tick box with its label. get and set read and write the saved value.
local function check(parent, s, x, y, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x - 4, y + 2)
    text(parent, s, x + 24, y - 3)
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        changed()
    end)
    refreshers[#refreshers + 1] = function() cb:SetChecked(get() == true) end
    return cb
end

-- A button that turns a setting on or off: "Label: on" or "Label: off", filled while on.
local function toggle(parent, label, x, y, w, get, set)
    local b
    b = button(parent, label, x, y, w, function()
        set(not get())
        changed()
    end)
    refreshers[#refreshers + 1] = function()
        b:SetText(label .. ": " .. (get() and "on" or "off"))
        b:SetSelected(get())
    end
    return b
end

-- A row of buttons, one per option; the chosen one is filled.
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
        for _, e in ipairs(list) do e.b:SetSelected(e.value == get()) end
    end
    return list
end

-- A minus, a value and a plus, kept between lo and hi. Returns the minus and plus buttons and the value text.
local function stepper(parent, x, y, get, set, lo, hi)
    local minus = button(parent, "-", x, y, 24, function()
        set(math.max(lo, get() - 1))
        changed()
    end)
    local value = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    value:SetPoint("CENTER", parent, "TOPLEFT", x + 46, y - 11)
    local plus = button(parent, "+", x + 68, y, 24, function()
        set(math.min(hi, get() + 1))
        changed()
    end)
    refreshers[#refreshers + 1] = function() value:SetText(tostring(get())) end
    return minus, plus, value
end

-- The panel: a dark fill, a gold border, and a header bar with the title, the version and a close button. Dragging
-- the header moves the window.
local function frame()
    local Style, C = SK.Style, SK.Style.C
    local f = CreateFrame("Frame", "ShardkeeperSettings", UIParent)
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    Style.Box(f, C.panelEdge, C.panelBg, 2, 0.97)
    f.shade = f:CreateTexture(nil, "BACKGROUND", nil, -3) -- a dark line outside the gold
    f.shade:SetPoint("TOPLEFT", f, "TOPLEFT", -1, 1)
    f.shade:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 1, -1)
    f.shade:SetColorTexture(0, 0, 0, 0.8)

    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    head:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    head:SetHeight(HEAD_H - 2)
    head.bg = head:CreateTexture(nil, "BACKGROUND")
    head.bg:SetAllPoints(head)
    head.bg:SetColorTexture(C.panelHead[1], C.panelHead[2], C.panelHead[3], 1)
    head.line = head:CreateTexture(nil, "ARTWORK")
    head.line:SetHeight(1)
    head.line:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", 0, 0)
    head.line:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", 0, 0)
    head.line:SetColorTexture(C.panelEdge[1], C.panelEdge[2], C.panelEdge[3], 1)
    head.icon = head:CreateTexture(nil, "ARTWORK")
    head.icon:SetSize(24, 24)
    head.icon:SetPoint("LEFT", head, "LEFT", 10, 0)
    head.icon:SetTexture(SK.ICON)
    head.title = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    head.title:SetPoint("LEFT", head.icon, "RIGHT", 8, 0)
    head.title:SetText("Shardkeeper")
    head.title:SetTextColor(GOLD[1], GOLD[2], GOLD[3], 1)
    head.sub = head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    head.sub:SetPoint("LEFT", head.title, "RIGHT", 10, -1)
    head.sub:SetText("settings")
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() f:StartMoving() end)
    head:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    f.head = head
    return f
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
    local f = frame()
    f.c = {}
    local c = f.c
    c.close = button(f, "Close", WIDTH - 82, -10, 70, function() f:Hide() end)
    c.close:SetFrameLevel(f.head:GetFrameLevel() + 2)

    -- Left column: soul shards, the orb, the widget.
    local L = COLS[1]
    local R = L + COL_W -- right edge of the column, for the steppers and choices
    local y = -HEAD_H - 16

    heading(f, "Soul shards", L, y); y = y - 28
    text(f, "Most loose shards to keep", L, y - 4)
    c.limitMinus, c.limitPlus, c.limitValue = stepper(f, R - 92, y,
        function() return SK.db.limit end,
        function(n) SK.db.limit = n end, 0, 999)
    y = y - 26
    text(f, "Shards in a soul bag don't count and are never deleted.", L, y, "GameFontDisableSmall"); y = y - 20
    c.deleteButton = check(f, "Show a Delete button when I'm over the limit", L, y,
        function() return SK.db.delete.button end, function(v) SK.db.delete.button = v end); y = y - 26
    c.deleteConfirm = check(f, "Ask before deleting (a second click confirms)", L, y,
        function() return SK.db.delete.confirm end, function(v) SK.db.delete.confirm = v end); y = y - 26
    c.warn = check(f, "Warn me when I have fewer than", L, y,
        function() return SK.db.delete.warn end, function(v) SK.db.delete.warn = v end)
    c.warnMinus, c.warnPlus, c.warnValue = stepper(f, R - 92, y,
        function() return SK.db.delete.warnBelow end,
        function(n) SK.db.delete.warnBelow = n end, 1, 99)
    y = y - 38

    heading(f, "Orb", L, y); y = y - 28
    c.sections = check(f, "Cut the ring into sections (one per soul bag slot)", L, y,
        function() return SK.db.ring.sections end, function(v) SK.db.ring.sections = v end); y = y - 28
    text(f, "With no soul bag, fill toward", L, y - 4)
    c.goalMinus, c.goalPlus, c.goalValue = stepper(f, R - 92, y,
        function() return SK.db.ring.goal end,
        function(n) SK.db.ring.goal = n end, 0, 32)
    y = y - 26
    text(f, "0 leaves the ring empty when you have no soul bag.", L, y, "GameFontDisableSmall"); y = y - 22
    text(f, "Inner ring", L, y - 4)
    c.inner = choices(f, L + 96, y, 64, {
        { value = "none", text = "Nothing" },
        { value = "mana", text = "Mana" },
        { value = "health", text = "Health" },
        { value = "both", text = "Both" },
    }, function() return SK.db.ring.inner end,
       function(v) SK.db.ring.inner = v end)
    y = y - 24
    text(f, "Both: health on the left half, mana on the right.", L, y, "GameFontDisableSmall"); y = y - 32

    heading(f, "Widget", L, y); y = y - 28
    text(f, "Gem stone", L, y - 4)
    c.gem = choices(f, L + 96, y, 64, {
        { value = "healthstone", text = "Health" },
        { value = "soulstone", text = "Soul" },
        { value = "spellstone", text = "Spell" },
        { value = "firestone", text = "Fire" },
    }, function() return SK.Stones.Choice() end,
       function(v) SK.SetGemStone(v) end)
    y = y - 28
    text(f, "Groups", L, y - 4)
    c.rowToggles = {}
    for i, key in ipairs({ "buffs", "demons", "stones", "utility" }) do
        local title = key:sub(1, 1):upper() .. key:sub(2)
        c.rowToggles[key] = toggle(f, title, L + 96 + (i - 1) * 70, y, 68,
            function() return SK.db.rows.shown[key] ~= false end,
            function(v) SK.db.rows.shown[key] = v end)
    end
    y = y - 28
    text(f, "Size", L, y - 4)
    c.size = choices(f, L + 96, y, 66, {
        { value = 80, text = "80%" },
        { value = 100, text = "100%" },
        { value = 125, text = "125%" },
    }, function() return SK.db.rows.size end,
       function(v) SK.db.rows.size = v end)
    y = y - 28
    text(f, "Open to the", L, y - 4)
    c.open = choices(f, L + 96, y, 66, {
        { value = "right", text = "Right" },
        { value = "left", text = "Left" },
    }, function() return SK.db.rows.open end,
       function(v) SK.db.rows.open = v end)
    y = y - 30
    c.lock = check(f, "Lock position (shift-drag to move)", L, y,
        function() return SK.db.lock end, function(v) SK.db.lock = v end); y = y - 26
    c.fade = check(f, "Fade out of combat until the mouse is over it", L, y,
        function() return SK.db.fade end, function(v) SK.db.fade = v end)

    -- Right column: soulstone and summons.
    L = COLS[2]
    R = L + COL_W
    y = -HEAD_H - 16
    heading(f, "Soulstone and summons", L, y); y = y - 28
    c.soulstoneExpired = check(f, "Tell me when my soulstone runs out", L, y,
        function() return SK.db.notify.soulstoneExpired end,
        function(v) SK.db.notify.soulstoneExpired = v end); y = y - 26
    c.soulstoneGroup = check(f, "Say in group chat who I soulstoned", L, y,
        function() return SK.db.notify.soulstoneGroup end,
        function(v) SK.db.notify.soulstoneGroup = v end); y = y - 26
    c.summonGroup = check(f, "Say in group chat who I'm summoning", L, y,
        function() return SK.db.notify.summonGroup end,
        function(v) SK.db.notify.summonGroup = v end); y = y - 26
    c.summonEnabled = check(f, "Queue group members who type a keyword", L, y,
        function() return SK.db.summon.enabled end,
        function(v) SK.db.summon.enabled = v end); y = y - 30

    text(f, "Keywords (up to " .. S.KEYWORD_MAX .. ")", L, y, "GameFontNormalSmall")
    y = y - 20
    local kwTop = y
    c.keywords = {}
    for i = 1, S.KEYWORD_MAX do
        local row = {}
        row.word = text(f, "", L + 8, kwTop - (i - 1) * 24 - 4)
        row.x = button(f, "X", R - 26, kwTop - (i - 1) * 24, 24, function()
            if row.current then
                S.Remove(row.current)
                changed()
            end
        end)
        c.keywords[i] = row
    end

    -- The box, Add, the status line and the listen row move up and down with the number of keywords, so the column
    -- has no empty gap when the list is short.
    local status = text(f, "", L, 0, "GameFontDisableSmall")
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
    c.input:SetSize(COL_W - 90, 20)
    c.input:SetAutoFocus(false)
    c.input:SetMaxLetters(S.KEYWORD_LEN)
    c.input:SetScript("OnEnterPressed", add)
    c.add = button(f, "Add", R - 60, 0, 60, add)

    c.listenLabel = text(f, "Listen in", L, 0)
    c.listen = {}
    local listenBtns = {}
    for i, key in ipairs({ "party", "raid", "whisper" }) do
        local title = ({ party = "Party", raid = "Raid", whisper = "Whispers" })[key]
        c.listen[key] = toggle(f, title, L + 80 + (i - 1) * 100, 0, 94,
            function() return SK.db.summon.listen[key] ~= false end,
            function(v) SK.db.summon.listen[key] = v end)
        listenBtns[i] = c.listen[key]
    end

    c.version = text(f, "", 0, 0, "GameFontDisableSmall")
    c.version:ClearAllPoints()
    c.version:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 10)

    local function placeBelow()
        local n = math.min(#S.Keywords(), S.KEYWORD_MAX)
        local iy = kwTop - n * 24 - 6
        c.input:ClearAllPoints()
        c.input:SetPoint("TOPLEFT", f, "TOPLEFT", L + 8, iy)
        c.add:ClearAllPoints()
        c.add:SetPoint("TOPLEFT", f, "TOPLEFT", R - 60, iy)
        status:ClearAllPoints()
        status:SetPoint("TOPLEFT", f, "TOPLEFT", L, iy - 26)
        local ly = iy - 50
        c.listenLabel:ClearAllPoints()
        c.listenLabel:SetPoint("TOPLEFT", f, "TOPLEFT", L, ly - 4)
        for i, b in ipairs(listenBtns) do
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", f, "TOPLEFT", L + 80 + (i - 1) * 100, ly)
        end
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
