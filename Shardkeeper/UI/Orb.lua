-- The shard orb: total shards in the middle, soul bag and loose counts under it, and a Delete button
-- that appears when loose shards are over the limit.

local ADDON, ns = ...
local SK = ns.SK
local Shards = SK.Shards

local SIZE = 120
local RED = { 1, 0.25, 0.25 }
local WHITE = { 1, 1, 1 }

local function plural(n, word)
    return n .. " " .. word .. (n == 1 and "" or "s")
end

function SK.BuildOrb()
    if SK.orb then return SK.orb end

    local f = CreateFrame("Frame", "ShardkeeperOrb", UIParent)
    f:SetSize(SIZE, SIZE + 26)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SK.SavePosition(self)
    end)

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

    orb.total:SetText(tostring(scan.total))
    orb.detail:SetText(("bag %d, loose %d"):format(scan.soul, scan.loose))

    if extra > 0 then
        orb.total:SetTextColor(unpack(RED))
        orb.delete:SetText("Delete " .. plural(extra, "shard"))
        orb.delete:Show()
    else
        orb.total:SetTextColor(unpack(WHITE))
        orb.delete:Hide()
    end
    orb.delete:SetEnabled(extra > 0 and not InCombatLockdown())
    return scan, extra
end

function SK.DeleteClicked()
    if InCombatLockdown() then
        SK.Print("can't delete shards in combat")
        return
    end
    local deleted, why = Shards.DeleteExtra(nil, SK.db.limit)
    if why == "cursor" then
        SK.Print("empty the cursor first")
    elseif deleted > 0 then
        SK.Print("deleted " .. plural(deleted, "loose shard"))
    end
    SK.Refresh()
end
