-- The soulstone gem on the orb's edge: green while our soulstone is out (minutes left on it), purple
-- while one is in the bags, grey when there is none. Hover for the details. It is not clickable in 0.3.

local ADDON, ns = ...
local SK = ns.SK

local GEM = 22
local OFFSET = 42 -- from the disc's centre, to the upper left, on the edge (about 45 degrees)
local COLORS = {
    out  = { 0.2, 0.9, 0.3 },
    bag  = { 0.65, 0.35, 1 },
    none = { 0.45, 0.45, 0.45 },
}

local function describe(st)
    if st.state == "out" then
        return "Soulstone on " .. st.target .. ": " .. st.minutes .. " min left"
    elseif st.state == "bag" then
        return st.count .. (st.count == 1 and " soulstone" or " soulstones") .. " in your bags"
    end
    return "No soulstone out or in your bags"
end

function SK.BuildGem(orb)
    if SK.gem then return SK.gem end

    local g = CreateFrame("Frame", "ShardkeeperSoulstone", orb)
    g:SetSize(GEM, GEM)
    g:SetPoint("CENTER", orb.disc, "CENTER", -OFFSET, OFFSET)
    g:EnableMouse(true)

    g.fill = g:CreateTexture(nil, "ARTWORK")
    g.fill:SetAllPoints(g)

    g.label = g:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    g.label:SetPoint("CENTER", g, "CENTER", 0, 0)

    g:SetScript("OnEnter", function(self)
        if not self.status then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Soulstone")
        GameTooltip:AddLine(describe(self.status), 1, 1, 1)
        GameTooltip:Show()
    end)
    g:SetScript("OnLeave", function() GameTooltip:Hide() end)

    SK.gem = g
    SK.UpdateGem()
    return g
end

-- Redraws the gem from the soulstone tracker and the bags. Called from SK.Refresh and after a cast.
function SK.UpdateGem()
    local g = SK.gem
    if not g then return end
    local st = SK.Soulstone.Status(SK.Soulstone.Now(), SK.Soulstone.BagCount())
    g.status = st
    g.fill:SetColorTexture(unpack(COLORS[st.state]))
    g.label:SetText(st.state == "out" and (st.minutes .. "m") or "")
end
