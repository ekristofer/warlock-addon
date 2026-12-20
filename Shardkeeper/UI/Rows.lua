-- The three spell groups: Buffs, Demons and Utility. Each group is a small round icon button on the orb's edge;
-- clicking it opens that group's spell buttons in a row under the orb (closed at first, the choice is kept per
-- character). Spell buttons are secure (SecureUnitButtonTemplate, see below), so their
-- attributes, layout and shown state change only out of combat: a change made in combat waits for
-- PLAYER_REGEN_ENABLED. Counts, the armour glow and the demon outline are text and textures and update at once.

local ADDON, ns = ...
local SK = ns.SK
local Spells = SK.Spells
local Compat = SK.Compat
local Rows = {}
SK.Rows = Rows

local BTN, GAP = 32, 4
local GROUP, ARC_R = 26, 65 -- group icon size, and its distance from the orb's centre
-- Where the group icons sit on the orb's rim, in degrees (0 = right, 90 = up). The gem is at 135, so the left side skips it.
local ARC = { right = { 35, 0, -35 }, left = { 195, 225, 255 } }
local GOLD = { 1, 0.82, 0.2 }

local built        -- the container, a child of the orb
local rowList = {} -- row frames in order: { key, row, cat, buttons }
local buttons = {} -- every spell button
local pending = false

-- The first variant the character knows, whose game name matches the list. Nil when none does.
function Rows.Resolve(variants)
    for _, v in ipairs(variants) do
        if Compat.IsSpellKnown(v.id) and Compat.SpellName(v.id) == v.name then return v end
    end
    return nil
end

-- What a button does: { type, spell, item, type2, spell2 }, or nil when the button is not shown.
function Rows.PlanFor(item)
    local plan
    if item.healthstone and Compat.ItemCount(Spells.HEALTHSTONE.id) > 0 then
        plan = { type = "item", item = Spells.HEALTHSTONE.name }
    else
        local v = Rows.Resolve(item.variants)
        if not v then return nil end
        plan = { type = "spell", spell = v.name }
    end
    if item.demon then
        local fd = Rows.Resolve(Spells.FEL_DOMINATION)
        if fd then plan.type2, plan.spell2 = "spell", fd.name end
    end
    return plan
end

local function sig(plan)
    if not plan then return "" end
    return table.concat({ plan.type or "", plan.spell or "", plan.item or "", plan.type2 or "", plan.spell2 or "" }, "|")
end

-- Both forms are set: the plain ones (type, spell, item) and the numbered ones for a left click (1) and a
-- right click (2). On WoW Forever the standard SecureActionButtonTemplate buttons did not cast when clicked
-- (0.2.0 and 0.2.1, Kristofer's test). A working addon there builds its cast buttons from
-- SecureUnitButtonTemplate with numbered attributes, and that is what is used here. Unverified until
-- 0.2.2 is tried in game. helpbutton1 tells the unit button which attribute a left click uses on a friendly
-- target. Attributes that do not apply are cleared so nothing stale is left when a button changes use.
local function setAttrs(b, plan)
    b:SetAttribute("type", plan.type)
    b:SetAttribute("spell", plan.spell)
    b:SetAttribute("item", plan.item)
    b:SetAttribute("type1", plan.type)
    b:SetAttribute("spell1", plan.spell)
    b:SetAttribute("item1", plan.item)
    b:SetAttribute("helpbutton1", plan.spell and "spell1" or nil)
    b:SetAttribute("type2", plan.type2)
    b:SetAttribute("spell2", plan.spell2)
end

Rows.TEMPLATE = "SecureUnitButtonTemplate"
Rows.SetAttrs = setAttrs

-- The secure cast button every spell button is made with, the gem's included: same template, same clicks.
function Rows.NewSecureButton(parent, name)
    local b = CreateFrame("Button", name, parent, Rows.TEMPLATE)
    b:RegisterForClicks("AnyUp")
    return b
end

local function makeButton(parent, name, item)
    local b = Rows.NewSecureButton(parent, name)
    b:SetSize(BTN, BTN)
    b.item = item
    -- Round, as on the board (UI/Style.lua): a gold glow disc (armour missing, demon out), a thin bronze ring, a dark
    -- ring, the spell icon cut round, and a small dark badge for the count. Drawing only: the secure button is
    -- untouched.
    local Style, C = SK.Style, SK.Style.C
    b.edge = Style.Disc(b, "BACKGROUND", -3, BTN + 8, GOLD)
    b.edge:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.edge:Hide()
    b.ring = Style.Disc(b, "BACKGROUND", -2, BTN + 2, C.bronze)
    b.ring:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.dark = Style.Disc(b, "BACKGROUND", -1, BTN, C.ink)
    b.dark:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
    b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    Style.Round(b.icon)
    b.badgeRing = Style.Disc(b, "ARTWORK", 2, 17, C.bronze)
    b.badgeRing:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 5, -5)
    b.badge = Style.Disc(b, "ARTWORK", 3, 15, C.ink)
    b.badge:SetPoint("CENTER", b.badgeRing, "CENTER", 0, 0)
    b.badgeRing:Hide()
    b.badge:Hide()
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("CENTER", b.badge, "CENTER", 0, 0)
    buttons[#buttons + 1] = b
    return b
end

-- The group's round icon button on the orb: a ring (gold when the group is open, bronze when closed), the group's
-- colour, and the icon of its first spell. A plain button: it is the only thing that opens a group, and the
-- spell buttons move only out of combat (see Rows.Apply).
local function buildGroup(orb, row)
    local Style, C = SK.Style, SK.Style.C
    local g = CreateFrame("Button", "ShardkeeperRow" .. row.key, orb)
    g:SetSize(GROUP, GROUP)
    g.row = row
    g.ring = Style.Disc(g, "BACKGROUND", -2, GROUP + 4, C.bronze)
    g.ring:SetPoint("CENTER", g, "CENTER", 0, 0)
    g.dark = Style.Disc(g, "BACKGROUND", -1, GROUP, C.ink)
    g.dark:SetPoint("CENTER", g, "CENTER", 0, 0)
    g.fill = Style.Disc(g, "BACKGROUND", 0, GROUP - 4, Style.CATEGORY[row.key] or C.orbMid)
    g.fill:SetPoint("CENTER", g, "CENTER", 0, 0)
    g.icon = g:CreateTexture(nil, "ARTWORK")
    g.icon:SetPoint("TOPLEFT", g, "TOPLEFT", 5, -5)
    g.icon:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", -5, 5)
    g.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    Style.Round(g.icon)
    if g.SetHighlightTexture then
        g:SetHighlightTexture(Style.WHITE, "ADD")
        local hl = g.GetHighlightTexture and g:GetHighlightTexture()
        if hl and hl.SetAlpha then hl:SetAlpha(0.15) end
    end
    g:SetScript("OnClick", function() Rows.ToggleFold(row.key) end)
    g:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(row.title)
        GameTooltip:AddLine(Rows.IsFolded(row.key) and "Click to open" or "Click to close", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    g:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return g
end

local function buildRow(container, row)
    local rf = CreateFrame("Frame", nil, container)
    rf.key, rf.row = row.key, row
    rf.cat = buildGroup(container:GetParent(), row)
    rf.buttons = {}
    for i, item in ipairs(row.items) do
        rf.buttons[i] = makeButton(rf, "ShardkeeperRow" .. row.key .. i, item)
    end
    return rf
end

function Rows.IsFolded(key)
    local folded = SK.db and SK.db.folded
    return folded == nil or folded[key] ~= false -- closed until the player opens it
end

-- Folds or opens a row. The fold is kept per character; the buttons move when combat ends.
function Rows.ToggleFold(key)
    SK.db.folded = SK.db.folded or {}
    SK.db.folded[key] = not Rows.IsFolded(key)
    Rows.Apply()
end

-- Redraws the text, the armour glow and the demon outline. Safe in combat.
function Rows.Refresh()
    if not built then return end
    local C = SK.Style.C
    for _, rf in ipairs(rowList) do
        local c = Rows.IsFolded(rf.key) and C.bronze or C.gold
        rf.cat.ring:SetColorTexture(c[1], c[2], c[3], 1)
    end
    local stones = Compat.ItemCount(Spells.HEALTHSTONE.id)
    local family = Compat.PetFamily()
    for _, b in ipairs(buttons) do
        if b.item.healthstone then
            b.count:SetText(stones > 0 and tostring(stones) or "")
            b.badge:SetShown(stones > 0)
            b.badgeRing:SetShown(stones > 0)
        end
        local glow = false
        if b.plan and b:IsShown() then
            -- nil means this client can't list buffs: no glow rather than a glow that is always on
            if b.item.armor and Compat.HasBuff(b.plan.spell) == false then glow = true end
            if b.item.demon and family == b.item.demon then glow = true end
        end
        b.edge:SetShown(glow)
    end
end

-- Where a group icon sits on the orb's rim: angle in degrees from the orb disc's centre.
local function placeGroup(g, angle)
    local a = math.rad(angle)
    g:ClearAllPoints()
    g:SetPoint("CENTER", SK.orb.rim, "CENTER", math.cos(a) * ARC_R, math.sin(a) * ARC_R)
end

-- Lays out the groups and the open rows and sets the secure attributes. Deferred while in combat. Settings decide
-- which groups show, the size (a scale of the spell rows) and the side: "right" lines the rows up with the orb's
-- left edge and puts the group icons on its right, "left" mirrors both. The rows sit under the orb.
function Rows.Apply()
    if not built then return end
    if InCombatLockdown() then
        pending = true
        Rows.Refresh()
        return
    end
    pending = false

    local rowsSettings = SK.db.rows
    local left = rowsSettings.open == "left"
    built:SetScale(SK.Settings.Scale(rowsSettings.size))
    built:ClearAllPoints()
    if left then
        built:SetPoint("TOPRIGHT", SK.orb, "BOTTOMRIGHT", 0, -4)
    else
        built:SetPoint("TOPLEFT", SK.orb, "BOTTOMLEFT", 0, -4)
    end

    local y, width, slot = 0, 0, 0
    local arc = left and ARC.left or ARC.right
    for _, rf in ipairs(rowList) do
        local folded = Rows.IsFolded(rf.key)
        local visible = rowsSettings.shown[rf.key] ~= false
        local placed, x, iconTex = {}, 0, nil
        for _, b in ipairs(rf.buttons) do
            local plan = Rows.PlanFor(b.item)
            b.plan, b.sig = plan, sig(plan)
            if plan then
                local v = Rows.Resolve(b.item.variants) or b.item.variants[1]
                iconTex = iconTex or Compat.SpellTexture(v.id)
                -- Icon and attributes are ready even while the group is closed, so opening it later changes only
                -- the layout.
                b.icon:SetTexture(Compat.SpellTexture(v.id))
                setAttrs(b, plan)
                if not folded and visible then
                    placed[#placed + 1] = { b = b, x = x }
                    x = x + BTN + GAP
                else
                    b:Hide()
                end
            else
                b:Hide()
            end
        end

        -- The group icon: shown when the group is on in settings and has a spell to open.
        local g = rf.cat
        if visible and iconTex then
            slot = slot + 1
            placeGroup(g, arc[slot] or arc[#arc])
            g.icon:SetTexture(iconTex)
            g:Show()
        else
            g:Hide()
        end

        if #placed == 0 then
            rf:Hide()
        else
            local rowWidth = x - GAP
            -- Mirror for the left: the row's right edge lines up with the block's right edge.
            local function at(x0, w)
                if left then return rowWidth - (x0 + w) end
                return x0
            end
            rf:ClearAllPoints()
            rf:SetSize(rowWidth, BTN)
            if left then
                rf:SetPoint("TOPRIGHT", built, "TOPRIGHT", 0, -y)
            else
                rf:SetPoint("TOPLEFT", built, "TOPLEFT", 0, -y)
            end
            for _, e in ipairs(placed) do
                e.b:ClearAllPoints()
                e.b:SetPoint("TOPLEFT", rf, "TOPLEFT", at(e.x, BTN), 0)
                e.b:Show()
            end
            rf:Show()
            width = math.max(width, rowWidth)
            y = y + BTN + GAP
        end
    end
    built:SetSize(math.max(1, width), math.max(0, y - GAP))
    Rows.Refresh()
end

-- True when a button's plan has changed since it was last laid out (for example a Healthstone was made).
local function dirty()
    for _, b in ipairs(buttons) do
        if sig(Rows.PlanFor(b.item)) ~= b.sig then return true end
    end
    return false
end

local function variantState(v)
    if not Compat.IsSpellKnown(v.id) then return "not known" end
    local name = Compat.SpellName(v.id)
    if name ~= v.name then return "the game calls it " .. (name and ("'" .. name .. "'") or "nothing") end
    return "ok"
end

-- Lines for /sk rows: which game functions are used, and for each button whether it shows and why not.
function Rows.Report()
    local lines = {}
    for _, line in ipairs(Compat.Report()) do lines[#lines + 1] = line end
    if not built then
        lines[#lines + 1] = "the rows are not built"
        return lines
    end
    for _, rf in ipairs(rowList) do
        lines[#lines + 1] = rf.row.title .. (Rows.IsFolded(rf.key) and " (folded):" or ":")
        for _, b in ipairs(rf.buttons) do
            local parts = {}
            for _, v in ipairs(b.item.variants) do
                parts[#parts + 1] = v.name .. " [" .. v.id .. "] " .. variantState(v)
            end
            lines[#lines + 1] = "  " .. (b.plan and "shown" or "hidden") .. ": " .. table.concat(parts, "; ")
        end
    end
    return lines
end

-- Builds the rows under the orb. Called at login, after the orb is built.
function SK.BuildRows()
    local orb = SK.orb
    if not orb then return end
    if built and built:GetParent() == orb then return Rows.Apply() end

    built = CreateFrame("Frame", "ShardkeeperRows", orb)
    Rows.built = built
    built:SetPoint("TOPLEFT", orb, "BOTTOMLEFT", 0, -4)
    rowList, buttons = {}, {}
    for _, row in ipairs(Spells.ROWS) do
        rowList[#rowList + 1] = buildRow(built, row)
    end
    Rows.rows = rowList
    Rows.Apply()
end

local events = CreateFrame("Frame")
for _, ev in ipairs({ "SPELLS_CHANGED", "BAG_UPDATE", "UNIT_AURA", "UNIT_PET", "PLAYER_REGEN_ENABLED" }) do
    events:RegisterEvent(ev)
end
events:SetScript("OnEvent", function(_, event, unit)
    if not built then return end
    if event == "PLAYER_REGEN_ENABLED" then
        if pending then Rows.Apply() end
        return
    end
    if (event == "UNIT_AURA" or event == "UNIT_PET") and unit ~= "player" then return end
    if event == "SPELLS_CHANGED" or dirty() then
        Rows.Apply()
    else
        Rows.Refresh()
    end
end)
