-- The shard orb: total shards in the middle, soul bag and loose counts under it, and a Delete button
-- that appears when loose shards are over the limit. Settings decide whether the Delete button shows, whether
-- a second click is needed, when the total turns amber, whether the orb is locked, and whether it fades.

local ADDON, ns = ...
local SK = ns.SK
local Shards = SK.Shards

local SIZE = 120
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
    for _, f in ipairs({ SK.orb, SK.Rows and SK.Rows.built, SK.gem }) do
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
    f:SetSize(SIZE, SIZE + 26)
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

    f.disc = f:CreateTexture(nil, "BACKGROUND")
    f.disc:SetSize(SIZE, SIZE)
    f.disc:SetPoint("TOP", f, "TOP", 0, 0)
    f.disc:SetColorTexture(0.08, 0.06, 0.12, 0.9)

    f.total = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    f.total:SetPoint("CENTER", f.disc, "CENTER", 0, 8)

    f.detail = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.detail:SetPoint("TOP", f.total, "BOTTOM", 0, -2)

    f.delete = CreateFrame("Button", "ShardkeeperDelete", f, "UIPanelButtonTemplate")
    f.delete:SetSize(SIZE, 22)
    f.delete:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
    f.delete:SetScript("OnClick", function() SK.DeleteClicked() end)
    f.delete:Hide()

    f:SetShown(SK.db.shown)
    SK.orb = f
    SK.UpdateFade()
    return f
end

function SK.SavePosition(f)
    local point, _, relPoint, x, y = f:GetPoint()
    SK.db.pos = { point = point, relPoint = relPoint, x = x, y = y }
end

-- Redraws the orb from the bags. Returns the scan and the number of loose shards over the limit.
function SK.Refresh()
    local orb = SK.orb
    local scan = Shards.Scan()
    local extra = Shards.Excess(scan, SK.db.limit)
    if not orb then return scan, extra end
    local delete = SK.db.delete

    orb.total:SetText(tostring(scan.total))
    orb.detail:SetText(("bag %d, loose %d"):format(scan.soul, scan.loose))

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
