-- The stone gem on the orb's upper left edge. It tracks one chosen warlock stone (Healthstone, Soulstone,
-- Spellstone or Firestone; `/sk gem <type>` picks it). Colours: green while our soulstone is on a target
-- (soulstone only, with the minutes left), purple while the chosen stone is in the bags (with the count),
-- grey when there is none. Left-click creates the chosen stone (a secure cast, so it is set out of combat).
-- Right-click will open settings in step 0.5; for now it only says so.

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
        return st.count .. " " .. st.title .. (st.count == 1 and "" or "s") .. " in your bags"
    end
    return "No " .. st.title .. " in your bags"
end

function SK.BuildGem(orb)
    if SK.gem then return SK.gem end

    -- A secure unit button, like the spell rows: the left click's spell is set by SK.ApplyGem.
    local g = CreateFrame("Button", "ShardkeeperGem", orb, "SecureUnitButtonTemplate")
    g:SetSize(GEM, GEM)
    g:SetPoint("CENTER", orb.disc, "CENTER", -OFFSET, OFFSET)
    g:RegisterForClicks("AnyUp")

    g.fill = g:CreateTexture(nil, "ARTWORK")
    g.fill:SetAllPoints(g)

    g.label = g:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    g.label:SetPoint("CENTER", g, "CENTER", 0, 0)

    g:SetScript("OnEnter", function(self)
        if not self.status then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.status.title)
        GameTooltip:AddLine(describe(self.status), 1, 1, 1)
        if self.spellName then
            GameTooltip:AddLine("Left-click: create one", 0.7, 0.7, 0.7)
        else
            GameTooltip:AddLine("This character cannot create one", 0.7, 0.7, 0.7)
        end
        GameTooltip:AddLine("Right-click: settings (coming in 0.5)", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    g:SetScript("OnLeave", function() GameTooltip:Hide() end)
    g:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            SK.Print("settings come in 0.5. For now choose the stone with /sk gem healthstone, soulstone, spellstone or firestone.")
        end
    end)

    SK.gem = g
    SK.UpdateGem()
    return g
end

-- Sets what the left click casts: the chosen stone's create spell, when this character knows it. Secure
-- attributes cannot change in combat, so in combat this does nothing and the change is made when combat
-- ends (SK.Refresh runs then, and calls this again).
function SK.ApplyGem()
    local g = SK.gem
    if not g or InCombatLockdown() then return end
    local spell = SK.Stones.CreateName(SK.Stones.Get(SK.Stones.Choice()))
    g.spellName = spell
    g:SetAttribute("type", spell and "spell" or nil)
    g:SetAttribute("spell", spell)
    g:SetAttribute("type1", spell and "spell" or nil)
    g:SetAttribute("spell1", spell)
end

-- Redraws the gem from the chosen stone and the bags. Called from SK.Refresh, after a cast, and on
-- SPELLS_CHANGED.
function SK.UpdateGem()
    local g = SK.gem
    if not g then return end
    local key = SK.Stones.Choice()
    local stone = SK.Stones.Get(key)
    local count = SK.Stones.Count(key)

    local st
    if key == "soulstone" then
        st = SK.Soulstone.Status(SK.Soulstone.Now(), count)
    elseif count > 0 then
        st = { state = "bag", count = count }
    else
        st = { state = "none" }
    end
    st.title = stone.title
    g.status = st

    g.fill:SetColorTexture(unpack(COLORS[st.state]))
    if st.state == "out" then
        g.label:SetText(st.minutes .. "m")
    elseif st.state == "bag" then
        g.label:SetText(tostring(st.count))
    else
        g.label:SetText("")
    end
    SK.ApplyGem()
end

-- Changes the tracked stone and saves the choice.
function SK.SetGemStone(key)
    SK.db.gemStone = key
    SK.UpdateGem()
end
