-- The shard orb: total shards in the middle, the soulstone line under it, and a Delete button that appears only
-- when loose shards are over the limit. The soul bag and loose counts are in the orb's tooltip. Settings decide whether the Delete button shows, whether
-- a second click is needed, when the total turns amber, whether the orb is locked, and whether it fades.

local ADDON, ns = ...
local SK = ns.SK
local Shards = SK.Shards

local SIZE = 120
-- The ring runs right out to the edge and is thin (55 to 60 from the centre), as on the board, with a thin dark line
-- inside it and then the purple core. Its lit part, from the top and clockwise, shows how full the soul bags are. It is
-- drawn from the shipped ring art (Media/Ring, RingHalf): a dim full ring, and two turned half rings, each seen
-- through one half of the orb (a frame that clips its children), which together light any part of the circle smoothly.
local INNER, CORE = 110, 106 -- the dark line's and the core's diameters (whole pixels)
local STONE_H, FOOT_H = 30, 24 -- under the disc: the soulstone lines, then the Delete button (only when over the limit)
local UNDER = 16 -- from the disc to the soulstone lines: room for the soulstone gem, which hangs 14 px below the disc
local HEIGHT = SIZE + UNDER + STONE_H + 6 + FOOT_H
local RED = { 1, 0.25, 0.25 }
local AMBER = { 1, 0.7, 0.2 }
local WHITE = SK.Style and SK.Style.C.orbText or { 0.95, 0.92, 1 }
local FADED = 0.35
local CONFIRM_SECS = 5  -- how long the "really delete" state waits for the second click
-- Sections (1.0.0-beta8): dark ticks cut the ring into one section per soul bag slot (or per shard of the goal). Past
-- MAX_TICKS the sections would be slivers, so the ring stays smooth.
local MAX_TICKS = 32
-- Both kinds of divider are the same narrow width, and each is just long enough to cut cleanly through its band.
local TICK_W = 2
local TICK_H = 7                 -- across the ring band (55 to 60)
local GAUGE_TICK_H = 6           -- across the gauge's thinner band (43 to 47)
local TICK_R = 57.5              -- the band's middle, from the orb's centre
-- The inner gauge: the thin band (Media/Thin) 94 across, from 43 to 47, inside the dark line.
local GAUGE = 94

-- Turns a half ring so its arc (on the right of the circle as drawn) covers deg to deg + 180, clockwise from the top.
-- Seen through the half of the orb its frame clips to, that lights one end of the half: see SK.UpdateRing.
local function turn(t, deg)
    t:SetRotation(-math.rad(deg)) -- the game turns counter-clockwise for a positive angle
    t.turned = deg
    t:Show()
end

-- Two clipped half rings of art `kind`, `size` across, centred on the orb's disc: { right, left }.
local function halfRings(f, kind, size, c)
    local list = {}
    for i, side in ipairs({ "right", "left" }) do
        local clip = CreateFrame("Frame", nil, f)
        clip:SetSize(SIZE / 2, SIZE)
        clip:SetPoint("TOPLEFT", f, "TOPLEFT", side == "right" and SIZE / 2 or 0, 0)
        if clip.SetClipsChildren then clip:SetClipsChildren(true) end
        local t = SK.Style.Disc(clip, "BACKGROUND", 0, size, c, 1, kind)
        t:SetPoint("CENTER", f, "TOPLEFT", SIZE / 2, -SIZE / 2)
        t:Hide()
        list[i] = t
    end
    return list
end

-- One inner gauge bar in each half of the orb, { right, left }: a vertical status bar with the whole thin ring as its
-- fill, clipped to its half. A status bar is the one widget that takes the game's hidden health and mana, and it shows
-- the ring from the bottom up to that share without the addon ever reading the number.
local function gaugeBars(f)
    local list = {}
    for i, side in ipairs({ "right", "left" }) do
        local clip = CreateFrame("Frame", nil, f)
        clip:SetSize(SIZE / 2, SIZE)
        clip:SetPoint("TOPLEFT", f, "TOPLEFT", side == "right" and SIZE / 2 or 0, 0)
        if clip.SetClipsChildren then clip:SetClipsChildren(true) end
        local bar = CreateFrame("StatusBar", nil, clip)
        bar:SetSize(GAUGE, GAUGE)
        bar:SetPoint("CENTER", f, "TOPLEFT", SIZE / 2, -SIZE / 2)
        local t = bar:CreateTexture(nil, "ARTWORK")
        SK.Style.Art(t, "thin")
        bar:SetStatusBarTexture(t)
        bar:SetOrientation("VERTICAL")
        if bar.SetRotatesTexture then bar:SetRotatesTexture(false) end
        bar:Hide()
        list[i] = bar
    end
    return list
end

local function plural(n, word)
    return n .. " " .. word .. (n == 1 and "" or "s")
end

-- Whether the mouse is over the orb's disc or anything shown on it (the rows, the group buttons, the gem, Delete).
local function hovered()
    local orb = SK.orb
    if not orb then return false end
    if MouseIsOver(orb, 0, HEIGHT - SIZE, 0, 0) then return true end -- the disc, not the lines of text under it
    local list = { orb.delete }
    list[#list + 1] = SK.gem
    for _, rf in ipairs(SK.Rows and SK.Rows.rows or {}) do
        list[#list + 1] = rf
        list[#list + 1] = rf.cat
    end
    for _, f in ipairs(list) do
        if f:IsShown() and MouseIsOver(f) then return true end
    end
    return false
end

-- Fades the orb out of combat until the mouse is over it, when the setting is on. over = true when the mouse just
-- entered one of its buttons. While the mouse keeps the orb solid it is looked at again every FADE_CHECK seconds: the
-- gaps between the buttons have no "mouse left" event of their own.
local FADE_CHECK = 0.2
function SK.UpdateFade(over)
    local orb = SK.orb
    if not orb then return end
    local fading = SK.db.fade and not SK.InCombat()
    local solid = not fading or over == true or hovered()
    orb:SetAlpha(solid and 1 or FADED)
    if fading and solid and not SK.fadeTimer and C_Timer and C_Timer.After then
        SK.fadeTimer = true
        C_Timer.After(FADE_CHECK, function()
            SK.fadeTimer = false
            SK.Safe("the fade", SK.UpdateFade)
        end)
    end
end

-- Puts the orb down where it was dragged and saves the place. Only when a move is really going on: the game also ends
-- a "drag" that never moved anything (a locked orb, or in combat). Combat ends a move (PLAYER_REGEN_DISABLED), since
-- the orb holds secure buttons and can't be put down once the game locks them.
function SK.FinishMove()
    local orb = SK.orb
    if not (orb and orb.dragging) or InCombatLockdown() then return end
    orb.dragging = false
    orb:StopMovingOrSizing()
    SK.SavePosition(orb)
    local pos = SK.db.pos
    orb:ClearAllPoints()
    orb:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

function SK.BuildOrb()
    if SK.orb then return SK.orb end

    local f = CreateFrame("Frame", "ShardkeeperOrb", UIParent)
    f:SetSize(SIZE, HEIGHT)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    -- Only the disc takes the mouse; what lies under it (the soulstone lines, the place for Delete) is click-through.
    if f.SetHitRectInsets then f:SetHitRectInsets(0, 0, 0, HEIGHT - SIZE) end
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        self.dragged = true
        -- Moving is not done in combat (the rows and the gem sit on the orb). A locked orb moves only with shift.
        if SK.InCombat() then
            SK.Print("the orb can't be moved in combat")
            return
        end
        if SK.db.lock and not IsShiftKeyDown() then return end
        self.dragging = true
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function() SK.FinishMove() end)
    f:SetScript("OnEnter", function(self)
        SK.UpdateFade(true)
        -- on the side away from the group buttons, so it never hides them
        local rowsLeft = SK.db.rows and SK.db.rows.open == "left"
        GameTooltip:SetOwner(self, rowsLeft and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
        for i, l in ipairs(SK.OrbTooltip()) do
            if i == 1 then
                GameTooltip:AddLine(l[1])
            elseif not pcall(GameTooltip.AddDoubleLine, GameTooltip, l[1], l[2], 0.77, 0.72, 0.65, l[3][1], l[3][2], l[3][3]) then
                -- a tooltip may refuse a hidden value
                GameTooltip:AddDoubleLine(l[1], "hidden", 0.77, 0.72, 0.65, l[3][1], l[3][2], l[3][3])
            end
        end
        GameTooltip:AddLine("Left-click: open or close all spell groups", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("Right-click: settings", 0.7, 0.7, 0.7)
        GameTooltip:AddLine(SK.db.lock and "Shift-drag: move" or "Drag: move", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Clicks on the orb's own (plain) frame; no secure button is touched. Right-click opens the settings. Left-click
    -- opens every spell group, or closes them all when any is open (Rows.ToggleAll; in combat the change waits until it
    -- ends). A left press that turned into a drag is not a click.
    f:SetScript("OnMouseDown", function(self) self.dragged = false end)
    f:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            if SK.ToggleSettings then SK.ToggleSettings() end
        elseif button == "LeftButton" and not self.dragged then
            if SK.Rows and SK.Rows.ToggleAll then SK.Rows.ToggleAll() end
        end
    end)

    local pos = SK.db.pos
    if pos then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER")
    end

    -- The orb (UI/Style.lua), back to front: the ring of segments over an unlit disc, a thin dark line, and the purple
    -- core, a soft radial gradient lit from the upper left as on the board. Under it: the soulstone lines and, only when
    -- loose shards are over the limit, the Delete button. Nothing else: the counts are in the tooltip.
    local Style, C = SK.Style, SK.Style.C
    f.rim = Style.Disc(f, "BACKGROUND", -4, SIZE, C.ringOff, 1, "ring")
    f.rim:SetPoint("TOP", f, "TOP", 0, 0)
    -- The lit part: a half ring in each half of the orb, clipped to that half and turned (SK.UpdateRing).
    f.halves = halfRings(f, "ringHalf", SIZE, C.ringOn)
    f.canClip = f.halves[1]:GetParent().SetClipsChildren ~= nil and f.halves[1].SetRotation ~= nil
    -- The section ticks, in the dark line's colour, on a layer above the lit halves.
    f.tickLayer = CreateFrame("Frame", nil, f)
    f.tickLayer:SetAllPoints(f)
    f.ticks = {}
    for i = 1, MAX_TICKS do
        local t = f.tickLayer:CreateTexture(nil, "ARTWORK")
        t:SetSize(TICK_W, TICK_H)
        Style.Art(t, "tick")
        Style.Paint(t, C.edge)
        t:Hide()
        f.ticks[i] = t
    end
    -- The inner gauge (settings: none, mana, health or both): a dim full band, and a clipped status bar per half.
    f.gaugeBack = Style.Disc(f, "ARTWORK", 0, GAUGE, C.gaugeOff, 1, "thin")
    f.gaugeBack:SetPoint("CENTER", f, "TOPLEFT", SIZE / 2, -SIZE / 2)
    f.gaugeBack:Hide()
    f.gauge = gaugeBars(f)
    -- Drawn back to front: the lit ring halves and the gauge bars, then the ticks over both.
    f.tickLayer:SetFrameLevel(f:GetFrameLevel() + 3)
    f.gaugeTicks = {}
    for i = 1, 2 do -- top and bottom, between health and mana when both show
        local t = f.tickLayer:CreateTexture(nil, "ARTWORK")
        t:SetSize(TICK_W, GAUGE_TICK_H)
        Style.Art(t, "tick")
        Style.Paint(t, C.edge)
        t:SetPoint("CENTER", f, "TOPLEFT", SIZE / 2, -SIZE / 2 + (i == 1 and 45 or -45))
        t:Hide()
        f.gaugeTicks[i] = t
    end
    f.outline = Style.Outline(f, "BACKGROUND", -5, SIZE, f.rim)
    f.disc = Style.Disc(f, "BACKGROUND", -2, INNER, C.edge)
    f.disc:SetPoint("CENTER", f.rim, "CENTER", 0, 0)
    -- The core: the board's radial gradient, pre-drawn smooth in Media/Core with its own colours.
    f.core = f:CreateTexture(nil, "BORDER")
    f.core:SetSize(CORE, CORE)
    Style.Art(f.core, "core")
    f.core:SetPoint("CENTER", f.rim, "CENTER", 0, 0)

    f.total = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    Style.Font(f.total, "display", 40)
    if f.total.SetShadowOffset then
        f.total:SetShadowColor(0, 0, 0, 0.8)
        f.total:SetShadowOffset(1, -2)
    end
    f.total:SetPoint("CENTER", f.rim, "CENTER", 0, 7)

    f.caption = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.caption:SetPoint("TOP", f.total, "BOTTOM", 0, -1)
    Style.Font(f.caption, "label", 10)
    f.caption:SetText("SHARDS")
    f.caption:SetTextColor(C.orbSub[1], C.orbSub[2], C.orbSub[3], 1)

    -- The soulstone line under the disc: the title in the state's colour, and a quiet second line.
    f.stoneTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.stoneTitle:SetPoint("TOP", f, "TOP", 0, -(SIZE + UNDER))
    Style.Font(f.stoneTitle, "label", 12)
    f.stoneSub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.stoneSub:SetPoint("TOP", f.stoneTitle, "BOTTOM", 0, -1)
    f.stoneSub:SetTextColor(C.dim[1], C.dim[2], C.dim[3], 1)

    f.delete = Style.Button(f, "ShardkeeperDelete", SIZE, FOOT_H, {
        border = C.redEdge, fill = C.redBg, text = C.redText, font = "GameFontNormal",
    })
    f.delete:SetPoint("TOP", f, "TOP", 0, -(SIZE + UNDER + STONE_H + 6))
    f.delete:SetScript("OnClick", function() SK.DeleteClicked() end)
    f.delete:SetScript("OnEnter", function() SK.UpdateFade(true) end)
    f.delete:Hide()

    f:SetShown(SK.db.shown)
    SK.orb = f
    SK.UpdateFade()
    return f
end

-- The orb's tooltip: a title, then label, value and the value's colour. The counts the board showed under the orb,
-- then health, mana and spell power (general, shadow, fire: gear often adds to one school only). Hidden health and mana
-- are still written by the game's own text functions; anything it won't write reads "hidden"; a value this client can't
-- give is left out.
function SK.OrbTooltip()
    local scan = SK.lastScan or Shards.Scan()
    local over = scan.loose > SK.db.limit
    local plain, good, bad = { 0.91, 0.89, 0.84 }, { 0.65, 0.94, 0.69 }, { 1, 0.54, 0.48 }
    local C = SK.Style.C
    local lines = {
        { "Shardkeeper" },
        { "In soul bag", scan.room > 0 and ("%d of %d"):format(scan.soul, scan.room) or tostring(scan.soul), plain },
        { "Loose", ("%d / max %d"):format(scan.loose, SK.db.limit), over and bad or good },
    }
    local Compat = SK.Compat
    for _, v in ipairs({ { "Health", "health", C.health }, { "Mana", "mana", C.mana } }) do
        local cur, max, hidden = Compat.Vital(v[2])
        if max then
            local text = "hidden"
            if not hidden then
                text = ("%d / %d"):format(cur, max)
            else
                local ok, s = pcall(string.format, "%s / %s", cur, max)
                if ok then text = s end
            end
            lines[#lines + 1] = { v[1], text, v[3] }
        end
    end
    local power = { 0.84, 0.72, 1 }
    for _, v in ipairs({ { "Spell power", nil, plain }, { "Shadow spell power", 6, power }, { "Fire spell power", 3, { 1, 0.7, 0.48 } } }) do
        local n, why = Compat.SpellPower(v[2])
        if n then
            lines[#lines + 1] = { v[1], "+" .. n, v[3] }
        elseif why == "secret" then
            lines[#lines + 1] = { v[1], "hidden", plain }
        end
    end
    return lines
end

function SK.SavePosition(f)
    local point, _, relPoint, x, y = f:GetPoint()
    -- Whole pixels, so the orb and everything on it stays on the pixel grid.
    SK.db.pos = { point = point, relPoint = relPoint, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
end

-- Lights the ring: the share that is full, from the top and clockwise. Drawing only. Each half ring shows its arc on
-- the right of the circle; turned clockwise by (angle - 180) degrees and seen only through its half of the orb, the
-- right one lights 0 to angle (up to half full) and the left one 180 to angle (past half full). With sections set, n
-- dark ticks cut it into n sections (none past MAX_TICKS, or below 2). Without clipping or turning on this client the
-- whole ring brightens with the share instead, and there are no ticks.
function SK.UpdateRing(orb, soul, capacity, sections)
    local share = 0
    if capacity > 0 then share = math.max(0, math.min(1, soul / capacity)) end
    orb.fill = share
    local n = (sections and orb.canClip and capacity >= 2 and capacity <= MAX_TICKS) and capacity or 0
    orb.sections = n
    for i, t in ipairs(orb.ticks) do
        if i <= n then
            local deg = (i - 1) * 360 / n
            local r = math.rad(deg)
            t:ClearAllPoints()
            t:SetPoint("CENTER", orb, "TOPLEFT", SIZE / 2 + TICK_R * math.sin(r), -SIZE / 2 + TICK_R * math.cos(r))
            t:SetRotation(-r)
            t:Show()
        else
            t:Hide()
        end
    end
    local right, left = orb.halves[1], orb.halves[2]
    if not orb.canClip then
        local a, b = SK.Style.C.ringOff, SK.Style.C.ringOn
        SK.Style.Paint(orb.rim, { a[1] + (b[1] - a[1]) * share, a[2] + (b[2] - a[2]) * share, a[3] + (b[3] - a[3]) * share })
        right:Hide()
        left:Hide()
        return
    end
    local angle = share * 360
    if share <= 0 then
        right:Hide()
        left:Hide()
    elseif share <= 0.5 then
        turn(right, angle - 180)
        left:Hide()
    else
        turn(right, 0)
        turn(left, math.min(angle, 360) - 180)
    end
end

-- Hands health or mana to one gauge bar, untouched: the game draws the share even when the value is hidden from us.
local function fillBar(bar, kind)
    local cur, max = SK.Compat.Vital(kind)
    if not max then return bar:Hide() end
    bar:SetMinMaxValues(0, max)
    bar:SetValue(cur)
    local c = SK.Style.C[kind]
    bar:SetStatusBarColor(c[1], c[2], c[3], 1)
    bar:Show()
end

-- The inner gauge, from the setting: nothing; mana or health as a full thin ring; or both, split in half: health in the
-- left half and mana in the right. Each fills from the bottom up. Drawing only, safe in combat.
function SK.UpdateGauge()
    local orb = SK.orb
    if not orb then return end
    local mode = SK.db.ring.inner
    local right, left = orb.gauge[1], orb.gauge[2]
    if mode == "none" or not orb.canClip then
        orb.gaugeBack:Hide()
        right:Hide()
        left:Hide()
        for _, t in ipairs(orb.gaugeTicks) do t:Hide() end
        return
    end
    orb.gaugeBack:Show()
    for _, t in ipairs(orb.gaugeTicks) do t:SetShown(mode == "both") end
    SK.Safe("the health and mana ring", function()
        fillBar(left, mode == "mana" and "mana" or "health")
        fillBar(right, mode == "health" and "health" or "mana")
    end)
end

-- Redraws the orb from the bags. Returns the scan and the number of loose shards over the limit.
function SK.Refresh()
    local orb = SK.orb
    local scan = Shards.Scan()
    local extra = Shards.Excess(scan, SK.db.limit)
    if not orb then return scan, extra end
    local delete = SK.db.delete

    SK.lastScan = scan
    if SK.Queue and SK.Queue.UpdateFooter then SK.Queue.UpdateFooter() end
    orb.total:SetText(tostring(scan.total))
    -- The ring: how full the soul bags are, one section per slot. With no soul bag it fills toward the goal from the
    -- settings, one section per shard of it, and the caption says "of 10"; with no goal it stays empty.
    local ring = SK.db.ring
    if scan.room > 0 or ring.goal <= 0 then
        SK.UpdateRing(orb, scan.soul, scan.room, ring.sections)
        orb.caption:SetText("SHARDS")
    else
        SK.UpdateRing(orb, scan.total, ring.goal, ring.sections)
        orb.caption:SetText("OF " .. ring.goal)
    end
    SK.UpdateGauge()

    -- Under the warning level the total is amber. Over the limit it is red, which wins.
    local low = delete.warn and scan.total < delete.warnBelow
    if low and not SK.lowWarned then
        SK.Print("you have " .. plural(scan.total, "soul shard") .. ", under your warning level of " .. delete.warnBelow)
    end
    SK.lowWarned = low

    if extra > 0 then
        orb.total:SetTextColor(unpack(RED))
    elseif low then
        orb.total:SetTextColor(unpack(AMBER))
    else
        orb.total:SetTextColor(unpack(WHITE))
    end

    -- One shard goes per click (the game lets one delete through per click), so the button says so: "Delete 1 of 3".
    local armed = SK.deleteArmedAt and (time() - SK.deleteArmedAt) < CONFIRM_SECS
    local waiting = Shards.IsWaiting()
    if extra > 0 and delete.button then
        if waiting then
            orb.delete:SetText("Deleting...")
        elseif armed then
            orb.delete:SetText("Really delete?")
        elseif extra == 1 then
            orb.delete:SetText("Delete 1 shard")
        else
            orb.delete:SetText("Delete 1 of " .. extra)
        end
        orb.delete:Show()
    else
        orb.delete:Hide()
    end
    orb.delete:SetEnabled(extra > 0 and not SK.InCombat() and not waiting)
    if SK.UpdateGem then SK.UpdateGem() end
    SK.UpdateFade()
    return scan, extra
end

-- Deletes one extra loose shard per click. The bags confirm it on the next bag update (Shards.Confirm); until then the
-- button says "Deleting..." and does nothing. With "ask before deleting" on, the first click only asks.
function SK.DeleteClicked()
    if SK.InCombat() then
        SK.Print("can't delete shards in combat")
        return
    end
    local scan = Shards.Scan(C_Container) -- read again now, not the counts on screen
    if Shards.Excess(scan, SK.db.limit) <= 0 then return SK.Refresh() end
    if SK.db.delete.confirm then
        local armed = SK.deleteArmedAt and (time() - SK.deleteArmedAt) < CONFIRM_SECS
        if not armed then
            SK.deleteArmedAt = time()
            SK.Refresh()
            if C_Timer and C_Timer.After then
                C_Timer.After(CONFIRM_SECS, function() SK.Refresh() end)
            end
            return
        end
    end
    local ok, why = Shards.DeleteOne(function(confirmed, after)
        local left = Shards.Excess(after, SK.db.limit)
        if not confirmed then
            SK.deleteArmedAt = nil
            SK.Print("the game did not delete the shard. Click Delete to try again.")
        elseif left == 0 then
            SK.deleteArmedAt = nil
            SK.Print("loose shards are back at your limit (" .. after.loose .. ")")
        end
        SK.Refresh()
    end)
    if not ok then
        if why == "cursor" then
            SK.Print("put down the item on your cursor first")
        elseif why == "pickup" then
            SK.Print("the game did not let the shard be picked up. Click Delete to try again.")
        elseif why == "wrong" then
            SK.Print("something other than a soul shard was picked up, so nothing was deleted")
        end
    end
    SK.Refresh()
end

-- Health and mana for the inner gauge. Only the player's own; nothing to do while the gauge is off.
local vitals = CreateFrame("Frame")
for _, ev in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER" }) do
    SK.RegisterPlayerEvent(vitals, ev)
end
vitals:RegisterEvent("PLAYER_REGEN_ENABLED")
vitals:SetScript("OnEvent", function(_, event, unit)
    if not (SK.orb and SK.db and SK.db.ring.inner ~= "none") then return end
    if event ~= "PLAYER_REGEN_ENABLED" and unit ~= "player" then return end
    SK.Safe("the health and mana ring (" .. event .. ")", SK.UpdateGauge)
end)
