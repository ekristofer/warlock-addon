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
        self.dragged = true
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
        local pos = SK.db.pos
        self:ClearAllPoints()
        self:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    end)
    f:SetScript("OnEnter", function(self)
        SK.UpdateFade()
        -- on the side away from the group buttons, so it never hides them
        local rowsLeft = SK.db.rows and SK.db.rows.open == "left"
        GameTooltip:SetOwner(self, rowsLeft and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
        for i, l in ipairs(SK.OrbTooltip()) do
            if i == 1 then GameTooltip:AddLine(l[1]) else GameTooltip:AddDoubleLine(l[1], l[2], 0.77, 0.72, 0.65, l[3][1], l[3][2], l[3][3]) end
        end
        GameTooltip:AddLine("Left-click: open or close all spell groups", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("Right-click: settings", 0.7, 0.7, 0.7)
        GameTooltip:AddLine(SK.db.lock and "Shift-drag: move" or "Drag: move", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function()
        GameTooltip:Hide()
        recheckFade()
    end)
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
    f.halves = {}
    for i, side in ipairs({ "right", "left" }) do
        local clip = CreateFrame("Frame", nil, f)
        clip:SetSize(SIZE / 2, SIZE)
        clip:SetPoint("TOPLEFT", f, "TOPLEFT", side == "right" and SIZE / 2 or 0, 0)
        if clip.SetClipsChildren then clip:SetClipsChildren(true) end
        local t = Style.Disc(clip, "BACKGROUND", 0, SIZE, C.ringOn, 1, "ringHalf")
        t:SetPoint("CENTER", f.rim, "CENTER", 0, 0)
        t:Hide()
        f.halves[i] = t
    end
    f.canClip = f.halves[1]:GetParent().SetClipsChildren ~= nil and f.halves[1].SetRotation ~= nil
    f.disc = Style.Disc(f, "BACKGROUND", -2, INNER, C.edge)
    f.disc:SetPoint("CENTER", f.rim, "CENTER", 0, 0)
    -- The core: the board's radial gradient, pre-drawn smooth in Media/Core with its own colours.
    f.core = f:CreateTexture(nil, "BORDER")
    f.core:SetSize(CORE, CORE)
    Style.Art(f.core, "core")
    f.core:SetPoint("CENTER", f.rim, "CENTER", 0, 0)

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
    -- Whole pixels, so the orb and everything on it stays on the pixel grid.
    SK.db.pos = { point = point, relPoint = relPoint, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
end

-- Lights the ring: the share of the soul bags that is full, from the top and clockwise. Drawing only. Each half ring
-- shows its arc on the right of the circle; turned clockwise by (angle - 180) degrees and seen only through its half
-- of the orb, the right one lights 0 to angle (up to half full) and the left one 180 to angle (past half full).
-- Without clipping or turning on this client the whole ring brightens with the share instead.
function SK.UpdateRing(orb, soul, capacity)
    local share = 0
    if capacity > 0 then share = math.max(0, math.min(1, soul / capacity)) end
    orb.fill = share
    local right, left = orb.halves[1], orb.halves[2]
    if not orb.canClip then
        local a, b = SK.Style.C.ringOff, SK.Style.C.ringOn
        SK.Style.Paint(orb.rim, { a[1] + (b[1] - a[1]) * share, a[2] + (b[2] - a[2]) * share, a[3] + (b[3] - a[3]) * share })
        right:Hide()
        left:Hide()
        return
    end
    local angle = share * 360
    local function turn(t, deg)
        t:SetRotation(-math.rad(deg)) -- the game turns counter-clockwise for a positive angle
        t.turned = deg
        t:Show()
    end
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

-- Redraws the orb from the bags. Returns the scan and the number of loose shards over the limit.
function SK.Refresh()
    local orb = SK.orb
    local scan = Shards.Scan()
    local extra = Shards.Excess(scan, SK.db.limit)
    if not orb then return scan, extra end
    local delete = SK.db.delete

    SK.lastScan = scan
    orb.total:SetText(tostring(scan.total))
    SK.UpdateRing(orb, scan.soul, scan.room)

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
    orb.delete:SetEnabled(extra > 0 and not InCombatLockdown() and not waiting)
    if SK.UpdateGem then SK.UpdateGem() end
    SK.UpdateFade()
    return scan, extra
end

-- Deletes one extra loose shard per click. The bags confirm it on the next bag update (Shards.Confirm); until then the
-- button says "Deleting..." and does nothing. With "ask before deleting" on, the first click only asks.
function SK.DeleteClicked()
    if InCombatLockdown() then
        SK.Print("can't delete shards in combat")
        return
    end
    local scan = Shards.Scan()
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
        end
    end
    SK.Refresh()
end
