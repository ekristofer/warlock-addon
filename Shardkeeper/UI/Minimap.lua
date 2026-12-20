-- The minimap button: a small square on the minimap's edge that opens the settings. It is our own frame, with no
-- library. GUESS: its place on the edge (ANGLE) and its size; check both in game.

local ADDON, ns = ...
local SK = ns.SK

local ANGLE = 225   -- degrees, counted from the right of the minimap: lower left, where few buttons sit
local RADIUS = 80   -- from the minimap's centre, in pixels
local SIZE = 28

-- Builds the button once. Called at login. Does nothing when the client has no minimap.
function SK.BuildMinimap()
    if SK.minimap then return SK.minimap end
    if not Minimap then
        SK.Print("there is no minimap to put the button on. Use /sk to open the settings.")
        return nil
    end

    local b = CreateFrame("Button", "ShardkeeperMinimap", Minimap)
    b:SetSize(SIZE, SIZE)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    b:RegisterForClicks("LeftButtonUp")
    local rad = math.rad(ANGLE)
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(rad) * RADIUS, math.sin(rad) * RADIUS)

    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints(b)
    b.bg:SetColorTexture(0.08, 0.06, 0.12, 0.9)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.label:SetText("SK")

    b:SetScript("OnClick", function() SK.ToggleSettings() end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Shardkeeper")
        GameTooltip:AddLine("Click: settings", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    SK.minimap = b
    return b
end
