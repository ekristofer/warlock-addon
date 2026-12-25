-- The stone gem on the orb's lower right edge. It tracks one chosen warlock stone (Healthstone, Soulstone,
-- Spellstone or Firestone; `/sk gem <type>` picks it). Drawn as on the Main board: a dark disc in the state's
-- colour with a bright ring and the board's gem symbol. Green while our soulstone is on a target (soulstone only),
-- purple while the chosen stone is in the bags, grey when there is none. The minutes and the count are in the line
-- under the orb, not on the gem. Left-click uses the chosen stone from the bags (a Soulstone on a friendly target,
-- else on yourself); right-click creates one (the best rank you know). Both are secure attributes, so they are set
-- out of combat. Only the numbered attributes (type1, type2) are set: the plain "type" would answer every mouse
-- button, which made right-click cast too before 1.0.0-beta2. The settings open with a right-click on the orb.

local ADDON, ns = ...
local SK = ns.SK

local GEM = 36                     -- the button, and the dark line round the fill
local RING, FILL, SYMBOL = 40, 32, 18 -- the bright ring, the dark fill and the symbol, across
local OFFSET_X, OFFSET_Y = 28, -53 -- the gem's centre, from the disc's centre: at about 5 o'clock, below the four group buttons
-- Per state: the ring, the fill and the symbol (the board's soulstone gem for "out", its Soulstone button for "bag";
-- "none" is my guess in the board's quiet browns).
local hex = SK.Style.hex
local LOOKS = {
    out  = { ring = hex("6fd47f"), fill = hex("1d3b22"), symbol = hex("a6f0b1") },
    bag  = { ring = hex("b07cff"), fill = hex("3b2350"), symbol = hex("d9b3ff") },
    none = { ring = hex("6b625a"), fill = hex("2a2622"), symbol = hex("9c907f") },
}

local function describe(st)
    if st.state == "out" then
        return "Soulstone on " .. st.target .. ": " .. st.minutes .. " min left"
    elseif st.state == "bag" then
        return st.count .. " " .. st.title .. (st.count == 1 and "" or "s") .. " in your bags"
    end
    return "No " .. st.title .. " in your bags"
end

-- The two lines under the orb: "Soulstone · 24m" / "on yourself", in the state's colour. canMake is false when this
-- character knows no spell that makes the stone.
function SK.SetStoneText(st, stone, canMake)
    local orb = SK.orb
    if not orb then return end
    local c, title, sub
    if st.state == "out" then
        local me = UnitName and UnitName("player")
        title = "Soulstone \194\183 " .. st.minutes .. "m"
        sub = "on " .. ((st.target == me or st.target == "yourself") and "yourself" or st.target)
        c = { 0.65, 0.94, 0.69 }
    elseif st.state == "bag" then
        -- No count: a character carries only one of each stone (Kristofer, 1.0.0-beta6).
        title = stone.title .. " \194\183 ready"
        sub = "in your bags"
        c = { 0.85, 0.7, 1 }
    else
        title = stone.title .. " \194\183 not made"
        sub = canMake and "right-click the gem to make one" or "you can't make one yet"
        c = { 0.6, 0.6, 0.6 }
    end
    orb.stoneTitle:SetText(title)
    orb.stoneTitle:SetTextColor(c[1], c[2], c[3], 1)
    orb.stoneSub:SetText(sub)
end

function SK.BuildGem(orb)
    if SK.gem then return SK.gem end

    -- A secure unit button, built the same way as the spell rows: the left click's spell is set by SK.ApplyGem. It sits
    -- above the orb and the rows, so nothing drawn over it can take its clicks or its colour.
    local g = SK.Rows.NewSecureButton(orb, "ShardkeeperGem")
    g:SetSize(GEM, GEM)
    -- The gem is a secure (protected) button, so it is anchored to the orb frame itself, never to a texture on it: the
    -- game refuses that. The disc's centre is (60, -60) from the orb's top left corner.
    g:SetPoint("CENTER", orb, "TOPLEFT", 60 + OFFSET_X, -60 + OFFSET_Y)
    -- The orb's own strata, only a higher level: above the orb and its rows, under other windows (it was HIGH
    -- strata before 1.0, which drew it over every window).
    g:SetFrameLevel(orb:GetFrameLevel() + 20)
    g:EnableMouse(true)

    -- Round (UI/Style.lua): the state's ring, a dark line, the state's dark fill and the gem symbol.
    local Style = SK.Style
    g.outline = Style.Outline(g, "BACKGROUND", -4, RING)
    g.border = Style.Disc(g, "BACKGROUND", -3, RING, LOOKS.none.ring)
    g.border:SetPoint("CENTER", g, "CENTER", 0, 0)
    g.line = Style.Disc(g, "BACKGROUND", -2, GEM, Style.C.edge)
    g.line:SetPoint("CENTER", g, "CENTER", 0, 0)
    g.fill = Style.Disc(g, "BACKGROUND", -1, FILL, LOOKS.none.fill)
    g.fill:SetPoint("CENTER", g, "CENTER", 0, 0)
    g.symbol = Style.Symbol(g, "gem", SYMBOL, LOOKS.none.symbol, "ARTWORK", 1, 0, 0)
    Style.RoundHighlight(g, RING)

    g:SetScript("OnEnter", function(self)
        SK.UpdateFade(true)
        if not self.status then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.status.title)
        GameTooltip:AddLine(describe(self.status), 1, 1, 1)
        if self.useItem then
            GameTooltip:AddLine("Left-click: use one" .. (self.status.title == "Soulstone" and " (on your friendly target, else on you)" or ""), 0.7, 0.7, 0.7)
        end
        if self.spellName then
            GameTooltip:AddLine("Right-click: create one", 0.7, 0.7, 0.7)
        else
            GameTooltip:AddLine("This character cannot create one", 0.7, 0.7, 0.7)
        end
        GameTooltip:Show()
    end)
    g:SetScript("OnLeave", function() GameTooltip:Hide() end)
    SK.gem = g
    SK.UpdateGem()
    SK.SoulstoneTimer()
    return g
end

-- Counts the minutes down and notices when our soulstone runs out, every TICK seconds. Started once, with the gem;
-- each run schedules the next, also when one fails.
local TICK = 15
function SK.SoulstoneTimer()
    if not (C_Timer and C_Timer.After) then return end
    C_Timer.After(TICK, function()
        if SK.db.soulstone then SK.Safe("the soulstone timer", SK.UpdateGem) end
        SK.SoulstoneTimer()
    end)
end

-- Sets what the clicks do: left uses the chosen stone from the bags (by item ID), right casts its create spell when
-- this character knows it. Secure attributes cannot change in combat, so in combat this does nothing and the change is
-- made when combat ends (SK.Refresh runs then, and calls this again).
function SK.ApplyGem()
    local g = SK.gem
    if not g or InCombatLockdown() then return end
    local key = SK.Stones.Choice()
    local spell = SK.Stones.CreateName(SK.Stones.Get(key))
    local _, itemId = SK.Stones.Find(key)
    g.spellName, g.useItem, g.spellKey = spell, itemId, key
    -- Nothing plain (type, spell, item): those would answer every mouse button.
    g:SetAttribute("type", nil)
    g:SetAttribute("spell", nil)
    g:SetAttribute("item", nil)
    g:SetAttribute("helpbutton1", nil)
    g.soulstoneUse = (itemId and key == "soulstone") and true or false
    if itemId and key == "soulstone" then
        -- A macro, so the stone goes on a friendly living target and on yourself otherwise.
        g:SetAttribute("type1", "macro")
        g:SetAttribute("macrotext1", "/use [@target,help,nodead][@player] item:" .. itemId)
        g:SetAttribute("item1", nil)
    elseif itemId then
        g:SetAttribute("type1", "item")
        g:SetAttribute("item1", "item:" .. itemId)
        g:SetAttribute("macrotext1", nil)
    else
        g:SetAttribute("type1", nil)
        g:SetAttribute("item1", nil)
        g:SetAttribute("macrotext1", nil)
    end
    g:SetAttribute("spell1", nil)
    g:SetAttribute("type2", spell and "spell" or nil)
    g:SetAttribute("spell2", spell)
end

-- Redraws the gem from the chosen stone and the bags. Called from SK.Refresh, after a cast, on SPELLS_CHANGED and by
-- the soulstone timer. Whichever stone the gem tracks, it says when our soulstone has run out.
function SK.UpdateGem()
    local g = SK.gem
    if not g then return end
    local expired = SK.Soulstone.Expire(SK.Soulstone.Now())
    if expired and SK.db.notify.soulstoneExpired then
        SK.Print("your soulstone on " .. expired .. " has run out")
    end
    SK.ApplyGem()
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
    -- In combat the spells are not asked about, so for a stone picked in combat we don't know yet: assume it can be made.
    SK.SetStoneText(st, stone, g.spellKey ~= key or g.spellName ~= nil)

    local look = LOOKS[st.state]
    g.look = st.state
    SK.Style.Paint(g.border, look.ring)
    SK.Style.Paint(g.fill, look.fill)
    SK.Style.Recolor(g.symbol, look.symbol)
end

-- Changes the tracked stone and saves the choice.
function SK.SetGemStone(key)
    SK.db.gemStone = key
    SK.UpdateGem()
    if SK.RefreshSettings then SK.RefreshSettings() end
end

-- Lines for `/sk gem status`: the chosen stone, whether its create spell works here, and where the gem is.
function SK.GemReport()
    local g = SK.gem
    if not g then
        return { "the gem is not built. Quit the game completely and start it again: /reload does not read new files." }
    end
    local stone = SK.Stones.Get(SK.Stones.Choice())
    local _, _, _, x, y = g:GetPoint()
    local ranks = {}
    for _, v in ipairs(stone.create) do ranks[#ranks + 1] = v.id .. " " .. SK.Compat.SpellState(v) end
    return {
        "stone: " .. stone.title .. ". Create spell ranks: " .. table.concat(ranks, ", ")
            .. ". Left-click uses item " .. tostring(g.useItem) .. ", right-click casts " .. tostring(g.spellName),
        "gem shown " .. tostring(g:IsShown()) .. ", mouse " .. tostring(g:IsMouseEnabled()) .. ", size " .. g:GetWidth() .. "x" .. g:GetHeight(),
        "gem at " .. tostring(x) .. ", " .. tostring(y) .. " from the orb's top left, level " .. g:GetFrameLevel()
            .. " (orb " .. tostring(SK.orb and SK.orb:GetFrameLevel()) .. ")",
    }
end
