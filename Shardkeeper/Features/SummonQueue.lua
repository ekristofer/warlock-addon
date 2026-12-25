-- The summon queue: a pop-up of people who typed a keyword such as "123" in party, raid or whispers. Each row
-- shows the name (in its class colour), the word typed, the wait, a Summon button and an X.
-- Summon is a secure macro: it targets the person, casts Ritual of Summoning and says in party or raid
-- "Summoning <name>, please click". A person leaves the queue when they stand within interaction range (checked
-- every 15 seconds and when the group changes), when they leave the group, or when X is clicked. The pop-up hides
-- when the queue is empty.
-- The pop-up holds secure Summon buttons, so the game treats the pop-up and its rows as protected: in combat they
-- cannot be shown, hidden, moved or resized, and the macros cannot change. So in combat the rows stay exactly where
-- they are (a click can never summon the wrong person, because no row changes hands), only text changes: someone who
-- leaves is greyed out as "left the queue", and someone who joins is said in chat and added when combat ends.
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
Q.SUMMONING_SECS = 10             -- how long Summon reads "Summoning..." after a click (the ritual's channel, roughly)
Q.EVENTS = {
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_WHISPER", "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED",
}

local RITUAL = "Ritual of Summoning"
local HEADER, ROW_H, ROW_W, GAP, FOOTER = 26, 30, 280, 2, 22

local entries = {}  -- { name, full, word, time, colour, grouped }; name has no realm, full is as the chat gave it,
                    -- grouped once they were seen in our group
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

-- The realm in a name ("Aldrin Holloway-Stormwind"), else our own realm, since the game leaves that one out. Nil when
-- this client does not say which realm is ours.
local function realmOf(name)
    local realm = (name or ""):match("%-([^%-]*)$")
    if realm and realm ~= "" then return realm end
    local own = GetNormalizedRealmName and GetNormalizedRealmName()
    if SK.Compat.Secret(own) or own == "" then return nil end
    return own
end

-- Whether two names, with or without a realm, are the same person. A realm we don't know matches any.
function Q.SamePerson(a, b)
    if Q.ShortName(a) ~= Q.ShortName(b) then return false end
    local ra, rb = realmOf(a), realmOf(b)
    return ra == nil or rb == nil or ra == rb
end

-- The keyword the message is, or nil. Whole message only, ignoring case, spaces around it and repeated spaces inside.
function Q.Keyword(message)
    local text = tostring(message or ""):gsub("%s+", " ")
    text = SK.Settings.Lower(text:match("^%s*(.-)%s*$"))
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

-- A unit's name with its realm when that is another one than ours ("Aldrin Holloway-Stormwind"), or nil while the game
-- does not give it (nobody there, still loading, or hidden in combat).
local function unitName(unit)
    local name, realm = UnitName(unit)
    if SK.Compat.Secret(name) or not name or name == UNKNOWNOBJECT then return nil end
    if SK.Compat.Secret(realm) or not realm or realm == "" then return name end
    return name .. "-" .. realm
end

-- The group unit for a person's name, and the name the game has for it. Nil when that person is not in our group.
local function unitFor(name)
    for _, u in ipairs(groupUnits()) do
        local n = unitName(u)
        if n and Q.SamePerson(n, name) then return u, n end
    end
    return nil
end

-- Whether every member of our group can be read by name now. While people load in, some can't, and then nobody is
-- taken to have left. Also true when we are in no group.
local function rosterKnown()
    local named = 0
    for _, u in ipairs(groupUnits()) do
        if unitName(u) then named = named + 1 end
    end
    local size = 0
    if GetNumGroupMembers then size = GetNumGroupMembers() end
    if SK.Compat.Secret(size) then return false end
    if not (IsInRaid and IsInRaid()) and size > 0 then size = size - 1 end -- a party's units leave us out
    return named >= size
end

local function classColour(unit)
    local token
    if UnitClass then
        local _
        _, token = UnitClass(unit)
        if SK.Compat.Secret(token) then token = nil end
    end
    local c = token and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
    if c then return { c.r, c.g, c.b } end
    return nil
end

-- The zone a group member is in, or nil when the client does not say. GUESS: GetRaidRosterInfo's zone in a raid, and
-- the map of the unit (C_Map) in a party; neither is checked on WoW Forever.
function Q.ZoneOf(unit)
    if not unit then return nil end
    local idx = unit:match("^raid(%d+)$")
    if idx and GetRaidRosterInfo then
        local zone = select(7, GetRaidRosterInfo(tonumber(idx)))
        if SK.Compat.Secret(zone) then zone = nil end
        if zone and zone ~= "" then return zone end
    end
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo then
        local map = C_Map.GetBestMapForUnit(unit)
        if SK.Compat.Secret(map) or not map then return nil end -- hidden in combat: no zone shown
        local info = C_Map.GetMapInfo(map)
        if SK.Compat.Secret(info) then return nil end
        if type(info) == "table" and not SK.Compat.Secret(info.name) and info.name and info.name ~= "" then return info.name end
    end
    return nil
end

-- The second line of a row: zone (when known), the word typed and the wait.
function Q.InfoText(e)
    local zone = Q.ZoneOf((unitFor(e.full)))
    return (zone and (zone .. " \194\183 ") or "") .. "typed \"" .. e.word .. "\" \194\183 " .. Q.WaitText(e)
end

function Q.WaitText(e)
    local secs = time() - e.time
    if secs < 60 then return "just now" end
    return math.floor(secs / 60) .. " min"
end

-- The macro the Summon button runs. Targets the person, casts the ritual and, when they are in our group,
-- says so in party or raid. Whisperers who are not in the group get no announcement (a guess, see the PR).
-- The old target is cleared first and only the exact name counts: a person who can't be targeted leaves us with no
-- target, so the ritual never goes to whoever was targeted before. A group member is targeted by the name the game has
-- for them, which leaves our own realm out.
local function macroFor(e)
    if not e then return nil end
    local unit, name = unitFor(e.full)
    local target = SLASH_TARGET_EXACT1 and "/targetexact " or "/target "
    local lines = { "/cleartarget", target .. (name or e.full), "/cast " .. RITUAL }
    if unit and SK.db.notify.summonGroup then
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
end

-- Adds a person who typed a keyword. Returns true when they joined. Our own messages do not count.
function Q.Add(sender, word)
    local name = Q.ShortName(sender)
    if name == "" or Q.SamePerson(sender, UnitName("player")) then return false end
    for _, e in ipairs(entries) do
        if Q.SamePerson(e.full, sender) then return false end
    end
    entries[#entries + 1] = { name = name, full = sender, word = word, time = time(), colour = { 1, 1, 1 } }
    if InCombatLockdown() then SK.Print(name .. " wants a summon. The queue shows them when combat ends.") end
    Q.Refresh()
    return true
end

-- Takes one person out of the queue, by their entry. Returns true when they were there.
function Q.Remove(entry)
    for i, e in ipairs(entries) do
        if e == entry then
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

-- Gives everyone who is in our group their class colour, also those who whispered first and joined later.
local function match()
    for _, e in ipairs(entries) do
        local unit = unitFor(e.full)
        if unit then
            e.grouped = true
            local c = classColour(unit)
            if c then e.colour = c end
        end
    end
end

-- Drops everyone who is now within range, and everyone who was in our group and left it. Returns true when anyone was
-- dropped.
function Q.Sweep()
    local dropped = false
    local known = rosterKnown()
    for i = #entries, 1, -1 do
        local u = unitFor(entries[i].full)
        local near = false
        if u and CheckInteractDistance then near = CheckInteractDistance(u, Q.RANGE) end
        local left = not u and entries[i].grouped and known
        if left or (not SK.Compat.Secret(near) and near) then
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

local function contains(e)
    for _, x in ipairs(entries) do
        if x == e then return true end
    end
    return false
end

-- The footer, as on the board: the shards there are for summons, and the helpers the ritual needs.
local function footerText()
    local total = SK.lastScan and SK.lastScan.total or 0
    return total .. " shard" .. (total == 1 and "" or "s") .. " \194\183 needs 2 helpers at the portal"
end

-- Called when the shards were counted again (SK.Refresh). Text only, so also in combat.
function Q.UpdateFooter()
    if frame then frame.footer:SetText(footerText()) end
end

-- In combat: text only. Rows keep their person; one who left is greyed out. Laid out properly when combat ends.
local function refreshInCombat()
    pending = true
    local waiting = 0
    for _, e in ipairs(entries) do
        local onRow = false
        for _, r in ipairs(rows) do if r.entry == e then onRow = true end end
        if not onRow then waiting = waiting + 1 end
    end
    title:SetText("Summon queue (" .. #entries .. ")" .. (waiting > 0 and (", " .. waiting .. " after combat") or ""))
    frame.footer:SetText(footerText())
    for _, row in ipairs(rows) do
        local e = row.entry
        if e then
            if contains(e) then
                row.info:SetText(Q.InfoText(e))
            else
                row.name:SetTextColor(0.5, 0.5, 0.5, 1)
                row.info:SetText("left the queue")
            end
        end
    end
end

-- Lays out the rows, the header and the footer, and sets the Summon macros. Out of combat only; in combat just the
-- text changes (see refreshInCombat).
function Q.Refresh()
    if not frame then return end
    match()
    if InCombatLockdown() then return refreshInCombat() end
    pending = false

    local shownCount = math.min(#entries, Q.MAX_ROWS)
    local text = "Summon queue (" .. #entries .. ")"
    if #entries > Q.MAX_ROWS then text = text .. ", " .. (#entries - Q.MAX_ROWS) .. " more waiting" end
    title:SetText(text)
    frame.footer:SetText(footerText())

    for i, row in ipairs(rows) do
        local e = entries[i]
        row.entry = e
        if e then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(HEADER + (i - 1) * (ROW_H + GAP)))
            row.name:SetText(e.name)
            row.name:SetTextColor(e.colour[1], e.colour[2], e.colour[3], 1)
            SK.Style.Paint(row.dot, e.colour)
            row.info:SetText(Q.InfoText(e))
            setSecure(row, macroFor(e))
            if row.summoning ~= e then row.summon.label:SetText("Summon") end
            row:Show()
        else
            setSecure(row, nil)
            row:Hide()
        end
    end

    frame:SetSize(ROW_W, HEADER + shownCount * (ROW_H + GAP) + FOOTER)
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
        if row.entry then Q.Remove(row.entry) end
    end)

    -- The Summon button: a secure unit button running the row's macro. Drawn only: border and fill textures and a
    -- label. The label says "Summoning..." for a while after a click (PostClick runs after the secure click, so the
    -- cast is untouched; there is no OnClick on this button).
    row.summon = SK.Rows.NewSecureButton(row, "ShardkeeperQueueSummon" .. i)
    row.summon:SetSize(70, 22)
    -- Anchored to the row (its parent), never to the X button: a protected frame may only sit on its ancestors.
    row.summon:SetPoint("RIGHT", row, "RIGHT", -28, 0)
    SK.Style.Box(row.summon, SK.Style.C.purpleEdge, SK.Style.C.purpleBg, 1)
    row.summon.bg = row.summon.fill
    row.summon.label = row.summon:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.summon.label:SetPoint("CENTER", row.summon, "CENTER")
    row.summon.label:SetText("Summon")
    row.summon.label:SetTextColor(SK.Style.C.purpleText[1], SK.Style.C.purpleText[2], SK.Style.C.purpleText[3], 1)
    row.summon:SetHighlightTexture(SK.Style.WHITE, "ADD")
    row.summon:GetHighlightTexture():SetAlpha(0.15)
    row.summon:SetScript("PostClick", function()
        local e = row.entry
        if not e then return end
        row.summoning = e
        row.summon.label:SetText("Summoning...")
        if C_Timer and C_Timer.After then
            C_Timer.After(Q.SUMMONING_SECS, function()
                if row.summoning == e then
                    row.summoning = nil
                    row.summon.label:SetText("Summon")
                end
            end)
        end
    end)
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
    -- The normal strata (as the orb), so other windows cover it; a higher level keeps it over the orb.
    frame:SetFrameLevel(orb:GetFrameLevel() + 30)
    frame:SetClampedToScreen(true) -- it hangs under the orb, which may stand at the bottom of the screen
    frame:SetPoint("TOP", orb, "BOTTOM", 0, -6)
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

    frame.footer = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.footer:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 8, 6)
    frame.footer:SetTextColor(C.muted[1], C.muted[2], C.muted[3], 1)

    rows = {}
    for i = 1, Q.MAX_ROWS do rows[i] = buildRow(i) end
    Q.rows, Q.frame, Q.title = rows, frame, title
    Q.Refresh()
    if C_Timer and C_Timer.After then C_Timer.After(Q.TICK, tick) end
end

-- Range checks and wait times, every Q.TICK seconds. Started by SK.BuildQueue; each run schedules the next.
-- The next run is scheduled even when this one fails, so one blocked read does not stop the queue for good.
local function sweep()
    Q.Sweep()
    Q.Refresh()
end
tick = function()
    if frame then SK.Safe("the summon queue", sweep) end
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
local function onEvent(event, msg, sender)
    if not frame then return end
    if event == "PLAYER_REGEN_ENABLED" then
        if pending then Q.Refresh() end
    elseif event == "GROUP_ROSTER_UPDATE" then
        Q.Sweep()
        Q.Refresh()
    elseif not SK.Compat.Secret(msg) and not SK.Compat.Secret(sender) and msg then
        -- (A chat line the game hides as secret in combat is skipped: it cannot be read.)
        -- With the queue off, or the channel not listened to, the message is ignored.
        if not SK.db.summon.enabled then return end
        local channel = LISTEN[event]
        if channel and SK.db.summon.listen[channel] == false then return end
        local word = Q.Keyword(msg)
        if word then Q.Add(sender, word) end
    end
end
events:SetScript("OnEvent", function(_, event, msg, sender)
    SK.Safe("the summon queue (" .. event .. ")", onEvent, event, msg, sender)
end)
