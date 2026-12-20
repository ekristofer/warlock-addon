-- The minimap button: a small round button on the minimap's edge, with the addon's icon (a little shard orb,
-- Media/Icon.tga), that opens the settings. It is our own frame, with no library. The addon compartment entry (the
-- addons button by the minimap, on clients that have one) does the same: Shardkeeper_OnAddonCompartmentClick in the TOC.
-- GUESS: its place on the edge (ANGLE), its size, and that the .tga loads on WoW Forever; check all three in game.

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

    -- Round, as the other buttons: a dark disc under the icon, which is already round with its own gold rim.
    b.bg = SK.Style.Disc(b, "BACKGROUND", 0, SIZE, SK.Style.C.ink)
    b.bg:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints(b)
    b.icon:SetTexture(SK.ICON)
    if b.SetHighlightTexture then
        b:SetHighlightTexture(SK.Style.WHITE, "ADD")
        local hl = b.GetHighlightTexture and b:GetHighlightTexture()
        if hl then
            if hl.SetAlpha then hl:SetAlpha(0.12) end
            SK.Style.Round(hl)
        end
    end

    b:SetScript("OnClick", function() SK.ToggleSettings() end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Shardkeeper")
        GameTooltip:AddLine("Click: settings", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("/sk help for commands", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    SK.minimap = b
    return b
end

-- The addon compartment (the addons button by the minimap), named in the TOC. Opens or closes the settings.
function Shardkeeper_OnAddonCompartmentClick()
    if SK.ToggleSettings then SK.ToggleSettings() end
end
