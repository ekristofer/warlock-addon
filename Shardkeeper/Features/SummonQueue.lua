-- The summon queue: a pop-up of people who typed a keyword such as "123" in party, raid or whispers. Each row
-- shows the name (in its class colour), the word typed, the wait, a Summon button and an X.
-- Summon is a secure macro: it targets the person, casts Ritual of Summoning and says in party or raid
-- "Summoning <name>, please click". A person leaves the queue when they stand within interaction range (checked
-- every 15 seconds and when the group changes), or when X is clicked. The pop-up hides when the queue is empty.
-- Summon macros are set out of combat only. A row whose macro is not up to date shows "after combat" and its
-- Summon button is hidden until PLAYER_REGEN_ENABLED, so a click can never summon the wrong person.
-- GUESSES (see the PR): the keywords, the range, the announcement text, and no announcement to whisperers
-- who are not in the group.

local ADDON, ns = ...
local SK = ns.SK
local Q = {}
SK.Queue = Q

-- The keywords come from the settings (Settings > Summon queue), whole message, any case.
Q.RANGE = 3                       -- CheckInteractDistance index, about 10 yards
Q.MAX_ROWS = 6
Q.TICK = 15                       -- seconds between range checks and wait-time updates
Q.EVENTS = {
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_WHISPER", "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED",
}

local RITUAL = "Ritual of Summoning"
local HEADER, ROW_H, ROW_W, GAP = 26, 30, 280, 2

local entries = {}  -- { name, full, word, time, colour }; name has no realm, full is as the chat gave it
local rows = {}     -- the Q.MAX_ROWS row frames, top to bottom
local frame, title
local tick          -- range check and wait-time update, defined below
local builtFor      -- the orb the pop-up was built under
local pending = false

-- The name without a realm suffix. Names can hold a space ("Aldrin Holloway") and may end in "-Realm".
function Q.ShortName(name)
    local base = (name or ""):match("^(.-)%-[^%-]*$")
    return base or (name or "")
end

-- The keyword the message is, or nil. Whole message only, ignoring case, spaces around it and repeated spaces inside.
function Q.Keyword(message)
    local text = tostring(message or ""):gsub("%s+", " ")
    text = text:match("^%s*(.-)%s*$"):lower()
    for _, k in ipairs(SK.db.summon.keywords) do
        if text == k then return k end
    end
    return nil
end

local function groupUnits()
    local units = {}
    if IsInRaid and IsInRaid() then
        for i = 1, 40 do units[#units + 1] = "raid" .. i end
    elseif IsInGroup and IsInGroup() then
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end
    return units
end

-- The group unit for a name (without realm), or nil when that person is not in our group.
local function unitFor(name)
    for _, u in ipairs(groupUnits()) do
        local n = UnitName(u)
        if n and Q.ShortName(n) == name then return u end
    end
    return nil
end

local function classColour(unit)
    local token
    if UnitClass then
        local _
        _, token = UnitClass(unit)
    end
    local c = token and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
    if c then return { c.r, c.g, c.b } end
    return { 1, 1, 1 }
end

function Q.WaitText(e)
    local secs = time() - e.time
    if secs < 60 then return "just now" end
    return math.floor(secs / 60) .. " min"
end

-- The macro the Summon button runs. Targets the person, casts the ritual and, when they are in our group,
-- says so in party or raid. Whisperers who are not in the group get no announcement (a guess, see the PR).
local function macroFor(e)
    if not e then return nil end
    local lines = { "/target " .. e.full, "/cast " .. RITUAL }
    if unitFor(e.name) and SK.db.notify.summonGroup then
        local channel = (IsInRaid and IsInRaid()) and "/raid " or "/party "
        lines[#lines + 1] = channel .. "Summoning " .. e.name .. ", please click"
    end
    return table.concat(lines, "\n")
end

-- Sets the Summon button's macro. Only called out of combat.
local function setSecure(row, macro)
    local s = row.summon
    s:SetAttribute("type", macro and "macro" or nil)
    s:SetAttribute("macrotext", macro)
    s:SetAttribute("type1", macro and "macro" or nil)
    s:SetAttribute("macrotext1", macro)
    row.macro = macro
end

-- Adds a person who typed a keyword. Returns true when they joined. Our own messages do not count.
function Q.Add(sender, word)
    local name = Q.ShortName(sender)
    if name == "" or name == Q.ShortName(UnitName("player")) then return false end
    for _, e in ipairs(entries) do
        if e.name == name then return false end
    end
    local unit = unitFor(name)
    entries[#entries + 1] = {
        name = name, full = sender, word = word, time = time(),
        colour = unit and classColour(unit) or { 1, 1, 1 },
    }
    Q.Refresh()
    return true
end

-- Takes one person out of the queue, by name. Returns true when they were there.
function Q.Remove(name)
    for i, e in ipairs(entries) do
        if e.name == name then
            table.remove(entries, i)
            Q.Refresh()
            return true
        end
    end
    return false
end

function Q.Clear()
    entries = {}
    Q.Refresh()
end

-- Drops everyone who is now within range. Returns true when anyone was dropped.
function Q.Sweep()
    local dropped = false
    for i = #entries, 1, -1 do
        local u = unitFor(entries[i].name)
        if u and CheckInteractDistance and CheckInteractDistance(u, Q.RANGE) then
            table.remove(entries, i)
            dropped = true
        end
    end
    if dropped then Q.Refresh() end
    return dropped
end

function Q.Entries()
    return entries
end

-- Lays out the rows and the header. Text always updates; the secure macros only out of combat.
function Q.Refresh()
    if not frame then return end
    local inCombat = InCombatLockdown()
    pending = false

    local shownCount = math.min(#entries, Q.MAX_ROWS)
    local text = "Summon queue (" .. #entries .. ")"
    if #entries > Q.MAX_ROWS then text = text .. ", " .. (#entries - Q.MAX_ROWS) .. " more waiting" end
    title:SetText(text)

    for i, row in ipairs(rows) do
        local e = entries[i]
        row.entry = e
        if e then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(HEADER + (i - 1) * (ROW_H + GAP)))
            row.name:SetText(e.name)
            row.name:SetTextColor(e.colour[1], e.colour[2], e.colour[3], 1)
            row.dot:SetColorTexture(e.colour[1], e.colour[2], e.colour[3], 1)
            row.info:SetText("typed \"" .. e.word .. "\" · " .. Q.WaitText(e))
            local macro = macroFor(e)
            if not inCombat then
                setSecure(row, macro)
                row.holder:Show()
                row.wait:Hide()
            elseif row.macro == macro then
                row.holder:Show()
                row.wait:Hide()
            else
                row.holder:Hide()
                row.wait:SetText("after combat")
                row.wait:Show()
                pending = true
            end
            row:Show()
        else
            row.holder:Hide()
            row:Hide()
        end
    end

    frame:SetSize(ROW_W, HEADER + shownCount * (ROW_H + GAP))
    frame:SetShown(#entries > 0 and SK.db.summon.enabled)
end

local function buildRow(i)
    local row = CreateFrame("Frame", nil, frame)
    row:SetSize(ROW_W, ROW_H)
    row.bg = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.bg:SetAllPoints(row)
    row.bg:SetColorTexture(0, 0, 0, 0.2)
    row.line = row:CreateTexture(nil, "BACKGROUND", nil, 2)
    row.line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 2, 0)
    row.line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -2, 0)
    row.line:SetHeight(1)
    row.line:SetColorTexture(SK.Style.C.divider[1], SK.Style.C.divider[2], SK.Style.C.divider[3], 1)
    row.dot = SK.Style.Disc(row, "ARTWORK", 0, 8, SK.Style.C.muted)
    row.dot:SetPoint("LEFT", row, "LEFT", 10, 0)

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 26, -3)
    row.info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.info:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 26, 3)
    row.info:SetTextColor(SK.Style.C.muted[1], SK.Style.C.muted[2], SK.Style.C.muted[3], 1)

    row.x = SK.Style.Button(row, "ShardkeeperQueueX" .. i, 22, 22, {
        border = SK.Style.C.bronze, fill = SK.Style.C.panelBg, text = SK.Style.C.muted, fillAlpha = 0,
    })
    row.x:SetPoint("RIGHT", row, "RIGHT", -2, 0)
    row.x:SetText("X")
    row.x:SetScript("OnClick", function()
        if row.entry then Q.Remove(row.entry.name) end
    end)

    -- A plain holder carries the secure button. Hiding the holder stops clicks on the button without any
    -- change to the secure frame itself, which is what makes "after combat" safe.
    row.holder = CreateFrame("Frame", nil, row)
    row.holder:SetSize(64, 22)
    row.holder:SetPoint("RIGHT", row.x, "LEFT", -4, 0)
    row.summon = SK.Rows.NewSecureButton(row.holder, "ShardkeeperQueueSummon" .. i)
    row.summon:SetAllPoints(row.holder)
    -- Drawn only: border and fill textures and a label. The secure button gets no script and no attribute here.
    SK.Style.Box(row.summon, SK.Style.C.purpleEdge, SK.Style.C.purpleBg, 1)
    row.summon.bg = row.summon.fill
    row.summon.label = row.summon:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.summon.label:SetPoint("CENTER", row.summon, "CENTER")
    row.summon.label:SetText("Summon")
    row.summon.label:SetTextColor(SK.Style.C.purpleText[1], SK.Style.C.purpleText[2], SK.Style.C.purpleText[3], 1)
    row.summon:SetHighlightTexture(SK.Style.WHITE, "ADD")
    row.summon:GetHighlightTexture():SetAlpha(0.15)

    row.wait = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.wait:SetPoint("RIGHT", row.x, "LEFT", -6, 0)
    row.wait:Hide()
    return row
end

-- Builds the pop-up under the orb. Called at login, and again when the orb is rebuilt.
function SK.BuildQueue()
    local orb = SK.orb
    if not orb then return end
    if frame and builtFor == orb then return Q.Refresh() end

    entries, pending = {}, false
    builtFor = orb
    frame = CreateFrame("Frame", "ShardkeeperQueue", UIParent)
    frame:SetFrameStrata("HIGH")
    frame:SetFrameLevel(orb:GetFrameLevel() + 30)
    -- Under the open spell rows, which sit under the orb (they are 0 high when every group is closed).
    frame:SetPoint("TOP", (SK.Rows and SK.Rows.built) or orb, "BOTTOM", 0, -6)
    frame:SetSize(ROW_W, HEADER)

    -- The board's pop-up: a gold-bronze border, a dark body and a darker header band (UI/Style.lua).
    local Style, C = SK.Style, SK.Style.C
    Style.Box(frame, C.panelEdge, C.panelBg, 2, 0.96)
    frame.head = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
    frame.head:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
    frame.head:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
    frame.head:SetHeight(HEADER - 2)
    frame.head:SetColorTexture(C.panelHead[1], C.panelHead[2], C.panelHead[3], 1)

    title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -7)
    title:SetTextColor(C.gold[1], C.gold[2], C.gold[3], 1)
    -- Text-like button in the link colour, as on the board.
    local clear = Style.Button(frame, "ShardkeeperQueueClear", 70, 18, {
        border = C.panelHead, fill = C.panelHead, text = C.link,
    })
    clear:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -4)
    clear:SetText("Clear all")
    clear:SetScript("OnClick", function() Q.Clear() end)

    rows = {}
    for i = 1, Q.MAX_ROWS do rows[i] = buildRow(i) end
    Q.rows, Q.frame, Q.title = rows, frame, title
    Q.Refresh()
    if C_Timer and C_Timer.After then C_Timer.After(Q.TICK, tick) end
end

-- Range checks and wait times, every Q.TICK seconds. Started by SK.BuildQueue; each run schedules the next.
tick = function()
    if frame then
        Q.Sweep()
        Q.Refresh()
    end
    if C_Timer and C_Timer.After then C_Timer.After(Q.TICK, tick) end
end

-- Which "listen" setting covers a chat event. Whispers, party and raid each have one.
local LISTEN = {
    CHAT_MSG_PARTY = "party", CHAT_MSG_PARTY_LEADER = "party",
    CHAT_MSG_RAID = "raid", CHAT_MSG_RAID_LEADER = "raid",
    CHAT_MSG_WHISPER = "whisper",
}

local events = CreateFrame("Frame")
for _, ev in ipairs(Q.EVENTS) do events:RegisterEvent(ev) end
events:SetScript("OnEvent", function(_, event, msg, sender)
    if not frame then return end
    if event == "PLAYER_REGEN_ENABLED" then
        if pending then Q.Refresh() end
    elseif event == "GROUP_ROSTER_UPDATE" then
        Q.Sweep()
        Q.Refresh()
    elseif msg then
        -- With the queue off, or the channel not listened to, the message is ignored.
        if not SK.db.summon.enabled then return end
        local channel = LISTEN[event]
        if channel and SK.db.summon.listen[channel] == false then return end
        local word = Q.Keyword(msg)
        if word then Q.Add(sender, word) end
    end
end)
