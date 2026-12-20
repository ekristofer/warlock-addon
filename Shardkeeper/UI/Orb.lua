-- The shard orb: total shards in the middle, the soulstone line under it, and a Delete button that appears only
-- when loose shards are over the limit. The soul bag and loose counts are in the orb's tooltip. Settings decide whether the Delete button shows, whether
-- a second click is needed, when the total turns amber, whether the orb is locked, and whether it fades.

local ADDON, ns = ...
local SK = ns.SK
local Shards = SK.Shards

local SIZE = 120
-- The ring is 120 thin radial segments round the rim (close enough to a smooth arc): the lit ones, from the top and
-- clockwise, show how full the soul bags are. As on the board it runs right out to the edge and is thin (a 25th of the
-- orb), with a thin dark line inside it and then the purple core.
local SEGS, SEG_W, SEG_H, RING_R = 120, 3.6, 5, 57.5
local INNER, CORE = 110, 105 -- the dark line's and the core's diameters
local STONE_H, FOOT_H = 30, 24 -- under the disc: the soulstone lines, then the Delete button (only when over the limit)
local HEIGHT = SIZE + 6 + STONE_H + 6 + FOOT_H
local RED = { 1, 0.25, 0.25 }
local AMBER = { 1, 0.7, 0.2 }
local WHITE = SK.Style and SK.Style.C.orbText or { 0.95, 0.92, 1 }
local FADED = 0.35
local CONFIRM_SECS = 5  -- how long the "really delete" state waits for the second click

local function plural(n, word)
    return n .. " " .. word .. (n == 1 and "" or "s")
end

-- Whether the mouse is over the orb or anything on it (the rows and the gem).
local function hovered()
    if not SK.orb then return false end
    local list = { SK.orb, SK.gem }
    for _, rf in ipairs(SK.Rows and SK.Rows.rows or {}) do
        list[#list + 1] = rf
        list[#list + 1] = rf.cat
    end
    for _, f in ipairs(list) do
        if f and MouseIsOver(f) then return true end
    end
    return false
end

-- Fades the orb out of combat until the mouse is over it, when the setting is on.
function SK.UpdateFade()
    local orb = SK.orb
    if not orb then return end
    local dim = SK.db.fade and not InCombatLockdown() and not hovered()
    orb:SetAlpha(dim and FADED or 1)
end

-- Checked again shortly after the mouse leaves, since leaving one child can be entering another.
local function recheckFade()
    if C_Timer and C_Timer.After then C_Timer.After(0.1, SK.UpdateFade) else SK.UpdateFade() end
end

function SK.BuildOrb()
    if SK.orb then return SK.orb end

    local f = CreateFrame("Frame", "ShardkeeperOrb", UIParent)
    f:SetSize(SIZE, HEIGHT)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        -- Moving is not done in combat (the rows and the gem sit on the orb). A locked orb moves only with shift.
        if InCombatLockdown() then
            SK.Print("the orb can't be moved in combat")
            return
        end
        if SK.db.lock and not IsShiftKeyDown() then return end
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SK.SavePosition(self)
    end)
    f:SetScript("OnEnter", function(self)
        SK.UpdateFade()
        -- on the side away from the group buttons, so it never hides them
        local rowsLeft = SK.db.rows and SK.db.rows.open == "left"
        GameTooltip:SetOwner(self, rowsLeft and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
        for i, l in ipairs(SK.OrbTooltip()) do
            if i == 1 then GameTooltip:AddLine(l[1]) else GameTooltip:AddDoubleLine(l[1], l[2], 0.77, 0.72, 0.65, l[3][1], l[3][2], l[3][3]) end
        end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function()
        GameTooltip:Hide()
        recheckFade()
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
    f.rim = Style.Disc(f, "BACKGROUND", -4, SIZE, C.ringOff)
    f.rim:SetPoint("TOP", f, "TOP", 0, 0)
    f.segs = {}
    for i = 1, SEGS do
        local a = math.rad(90 - (i - 1) * 360 / SEGS) -- the first segment at the top, clockwise
        local t = f:CreateTexture(nil, "BACKGROUND", nil, -3)
        t:SetSize(SEG_W, SEG_H)
        t:SetColorTexture(C.ringOff[1], C.ringOff[2], C.ringOff[3], 1)
        t:SetPoint("CENTER", f.rim, "CENTER", math.cos(a) * RING_R, math.sin(a) * RING_R)
        if t.SetRotation then t:SetRotation(a - math.rad(90)) end
        f.segs[i] = t
    end
    f.disc = Style.Disc(f, "BACKGROUND", -2, INNER, C.edge)
    f.disc:SetPoint("CENTER", f.rim, "CENTER", 0, 0)
    f.glow = Style.Gradient(f, "BORDER", f.rim, CORE, C.orbLight, C.orbMid, C.orbDark, 14)
    f.core = f.glow[1]

    f.total = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    if f.total.SetFont and STANDARD_TEXT_FONT then f.total:SetFont(STANDARD_TEXT_FONT, 40, "") end
    if f.total.SetShadowOffset then
        f.total:SetShadowColor(0, 0, 0, 0.8)
        f.total:SetShadowOffset(1, -2)
    end
    f.total:SetPoint("CENTER", f.rim, "CENTER", 0, 7)

    f.caption = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.caption:SetPoint("TOP", f.total, "BOTTOM", 0, -1)
    f.caption:SetText("SHARDS")
    f.caption:SetTextColor(C.orbSub[1], C.orbSub[2], C.orbSub[3], 1)

    -- The soulstone line under the disc: the title in the state's colour, and a quiet second line.
    f.stoneTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.stoneTitle:SetPoint("TOP", f, "TOP", 0, -(SIZE + 6))
    f.stoneSub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.stoneSub:SetPoint("TOP", f.stoneTitle, "BOTTOM", 0, -1)
    f.stoneSub:SetTextColor(C.dim[1], C.dim[2], C.dim[3], 1)

    f.delete = Style.Button(f, "ShardkeeperDelete", SIZE, FOOT_H, {
        border = C.redEdge, fill = C.redBg, text = C.redText, font = "GameFontNormal",
    })
    f.delete:SetPoint("TOP", f, "TOP", 0, -(SIZE + 6 + STONE_H + 6))
    f.delete:SetScript("OnClick", function() SK.DeleteClicked() end)
    f.delete:Hide()

    f:SetShown(SK.db.shown)
    SK.orb = f
    SK.UpdateFade()
    return f
end

-- The orb's tooltip: a title, then label, value and the value's colour. The counts the board showed under the orb.
function SK.OrbTooltip()
    local scan = SK.lastScan or Shards.Scan()
    local over = scan.loose > SK.db.limit
    local plain, good, bad = { 0.91, 0.89, 0.84 }, { 0.65, 0.94, 0.69 }, { 1, 0.54, 0.48 }
    return {
        { "Shardkeeper" },
        { "In soul bag", tostring(scan.soul), plain },
        { "Loose", ("%d / max %d"):format(scan.loose, SK.db.limit), over and bad or good },
    }
end

function SK.SavePosition(f)
    local point, _, relPoint, x, y = f:GetPoint()
    SK.db.pos = { point = point, relPoint = relPoint, x = x, y = y }
end

-- Room for shards in the soul bags, for the ring. Zero when there is no soul bag.
local function soulCapacity()
    local n = 0
    for _, bag in ipairs(Shards.Bags()) do
        local _, family = C_Container.GetContainerNumFreeSlots(bag)
        if Shards.IsSoulBag(family) then n = n + (C_Container.GetContainerNumSlots(bag) or 0) end
    end
    return n
end

-- Lights the ring: the share of the soul bags that is full, rounded to a segment. Drawing only.
function SK.UpdateRing(orb, soul, capacity)
    local lit = 0
    if capacity > 0 then lit = math.min(SEGS, math.floor(soul / capacity * SEGS + 0.5)) end
    local C = SK.Style.C
    for i, t in ipairs(orb.segs) do
        local c = i <= lit and C.ringOn or C.ringOff
        t:SetColorTexture(c[1], c[2], c[3], 1)
    end
    orb.lit = lit
end

-- Redraws the orb from the bags. Returns the scan and the number of loose shards over the limit.
function SK.Refresh()
    local orb = SK.orb
    local scan = Shards.Scan()
    local extra = Shards.Excess(scan, SK.db.limit)
    if not orb then return scan, extra end
    local delete = SK.db.delete

    SK.lastScan = scan
    orb.total:SetText(tostring(scan.total))
    SK.UpdateRing(orb, scan.soul, soulCapacity())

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

    local armed = SK.deleteArmedAt and (time() - SK.deleteArmedAt) < CONFIRM_SECS
    if extra > 0 and delete.button then
        if Shards.IsQueueing() then
            orb.delete:SetText("Deleting... " .. extra .. " left")
        elseif armed then
            orb.delete:SetText("Really delete " .. extra .. "?")
        else
            orb.delete:SetText("Delete " .. plural(extra, "shard"))
        end
        orb.delete:Show()
    else
        orb.delete:Hide()
    end
    orb.delete:SetEnabled(extra > 0 and not InCombatLockdown() and not Shards.IsQueueing())
    if SK.UpdateGem then SK.UpdateGem() end
    SK.UpdateFade()
    return scan, extra
end

-- Starts the queue that removes the extra loose shards, one confirmed delete per step. Only the
-- deletes the bags confirm are reported. With "ask before deleting" on, the first click only asks.
function SK.DeleteClicked()
    if InCombatLockdown() then
        SK.Print("can't delete shards in combat")
        return
    end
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
        SK.deleteArmedAt = nil
    end
    local started = Shards.StartQueue(
        function() return SK.db.limit end,
        function() SK.Refresh() end,
        function(removed, reason)
            SK.Refresh()
            if reason == "done" or reason == "none" then
                if removed > 0 then SK.Print("deleted " .. plural(removed, "loose shard")) end
            elseif reason == "combat" then
                SK.Print("stopped: combat started. deleted " .. plural(removed, "loose shard"))
            elseif reason == "cursor" then
                SK.Print("stopped: an item is on the cursor. deleted " .. plural(removed, "loose shard"))
            else
                SK.Print("stopped: the game did not confirm the next delete. deleted "
                    .. plural(removed, "loose shard") .. ". Click again to continue.")
            end
        end)
    if not started then
        SK.Print("already deleting shards")
    end
    SK.Refresh()
end
