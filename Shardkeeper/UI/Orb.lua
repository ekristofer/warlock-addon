-- The shard orb: total shards in the middle, soul bag and loose counts under it, and a Delete button
-- that appears when loose shards are over the limit. Settings decide whether the Delete button shows, whether
-- a second click is needed, when the total turns amber, whether the orb is locked, and whether it fades.

local ADDON, ns = ...
local SK = ns.SK
local Shards = SK.Shards

local SIZE = 120
-- The ring is 120 thin radial segments round the rim (close enough to a smooth arc): the lit ones, from the top and
-- clockwise, show how full the soul bags are.
local SEGS, SEG_W, SEG_H, RING_R = 120, 3.6, 6, 55
local STONE_H, BOX_H, FOOT_H = 30, 44, 28 -- under the disc: stone text, the counts box, the Delete button or "Within limit"
local HEIGHT = SIZE + 8 + STONE_H + 6 + BOX_H + 8 + FOOT_H
local RED = { 1, 0.25, 0.25 }
local AMBER = { 1, 0.7, 0.2 }
local WHITE = { 1, 1, 1 }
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
    f:SetScript("OnEnter", function() SK.UpdateFade() end)
    f:SetScript("OnLeave", recheckFade)

    local pos = SK.db.pos
    if pos then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER")
    end

    -- The orb (UI/Style.lua), back to front: a dark rim, the ring of segments, a dark inner ring, the purple core and two
    -- soft highlights that stand in for the board's gradient. Under it: the soulstone text, a box with the counts, and
    -- the Delete button (or "Within limit").
    local Style, C = SK.Style, SK.Style.C
    f.rim = Style.Disc(f, "BACKGROUND", -4, SIZE, C.edge)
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
    f.disc = Style.Disc(f, "BACKGROUND", -2, 98, C.edge)
    f.disc:SetPoint("CENTER", f.rim, "CENTER", 0, 0)
    f.core = Style.Disc(f, "BACKGROUND", -1, 92, C.orbMid)
    f.core:SetPoint("CENTER", f.rim, "CENTER", 0, 0)
    f.shine = Style.Disc(f, "BACKGROUND", 0, 58, C.orbLight, 0.5)
    f.shine:SetPoint("CENTER", f.rim, "CENTER", -8, 8)
    f.shine2 = Style.Disc(f, "BACKGROUND", 1, 28, C.orbLight, 0.45)
    f.shine2:SetPoint("CENTER", f.rim, "CENTER", -14, 14)

    f.total = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    if f.total.SetFont and STANDARD_TEXT_FONT then f.total:SetFont(STANDARD_TEXT_FONT, 40, "OUTLINE") end
    f.total:SetPoint("CENTER", f.rim, "CENTER", 0, 8)

    f.caption = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.caption:SetPoint("TOP", f.total, "BOTTOM", 0, -2)
    f.caption:SetText("SHARDS")
    f.caption:SetTextColor(C.orbSub[1], C.orbSub[2], C.orbSub[3], 1)

    -- The soulstone line under the disc: the title in the state's colour, and a quiet second line.
    f.stoneTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.stoneTitle:SetPoint("TOP", f, "TOP", 0, -(SIZE + 8))
    f.stoneSub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.stoneSub:SetPoint("TOP", f.stoneTitle, "BOTTOM", 0, -1)
    f.stoneSub:SetTextColor(C.muted[1], C.muted[2], C.muted[3], 1)

    -- The counts box: "In soul bag N" and "Loose N / max M".
    f.box = CreateFrame("Frame", nil, f)
    f.box:SetSize(SIZE, BOX_H)
    f.box:SetPoint("TOP", f, "TOP", 0, -(SIZE + 8 + STONE_H + 6))
    f.box.bg = f.box:CreateTexture(nil, "BACKGROUND")
    f.box.bg:SetAllPoints(f.box)
    f.box.bg:SetColorTexture(0, 0, 0, 0.35)
    local function line(text, y)
        local l = f.box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l:SetPoint("TOPLEFT", f.box, "TOPLEFT", 8, y)
        l:SetText(text)
        l:SetTextColor(C.muted[1], C.muted[2], C.muted[3], 1)
        local v = f.box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        v:SetPoint("TOPRIGHT", f.box, "TOPRIGHT", -8, y)
        return v
    end
    f.bagVal = line("In soul bag", -7)
    f.looseVal = line("Loose", -24)

    f.delete = Style.Button(f, "ShardkeeperDelete", SIZE, FOOT_H, {
        border = C.redEdge, fill = C.redBg, text = C.redText, font = "GameFontNormal",
    })
    f.delete:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
    f.delete:SetScript("OnClick", function() SK.DeleteClicked() end)
    f.delete:Hide()

    f.within = CreateFrame("Frame", nil, f)
    f.within:SetSize(SIZE, FOOT_H)
    f.within:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
    Style.Box(f.within, { 0.25, 0.36, 0.25 }, C.panelBg, 1, 0)
    f.within.label = f.within:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.within.label:SetPoint("CENTER", f.within, "CENTER", 0, 0)
    f.within.label:SetText("Within limit")
    f.within.label:SetTextColor(0.65, 0.94, 0.69, 1)

    f:SetShown(SK.db.shown)
    SK.orb = f
    SK.UpdateFade()
    return f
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

    orb.total:SetText(tostring(scan.total))
    orb.bagVal:SetText(tostring(scan.soul))
    orb.looseVal:SetText(("%d / max %d"):format(scan.loose, SK.db.limit))
    local lc = extra > 0 and { 1, 0.54, 0.48 } or { 0.65, 0.94, 0.69 }
    orb.looseVal:SetTextColor(lc[1], lc[2], lc[3], 1)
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
    orb.within:SetShown(extra == 0)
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
