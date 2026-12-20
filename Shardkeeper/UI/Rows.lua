-- The three foldable spell rows to the right of the orb: Buffs, Demons and Utility. Each row starts with a
-- category button that folds it. Spell buttons are secure (SecureActionButtonTemplate), so their
-- attributes, layout and shown state change only out of combat: a change made in combat waits for
-- PLAYER_REGEN_ENABLED. Counts, the armour glow and the demon outline are text and textures and update at once.

local ADDON, ns = ...
local SK = ns.SK
local Spells = SK.Spells
local Rows = {}
SK.Rows = Rows

local BTN, GAP, CAT_W = 32, 4, 64
local GOLD = { 1, 0.82, 0.2, 0.9 }

local built        -- the container, a child of the orb
local rowList = {} -- row frames in order: { key, row, cat, buttons }
local buttons = {} -- every spell button
local pending = false

-- The first variant the character knows, whose game name matches the list. Nil when none does.
function Rows.Resolve(variants)
    for _, v in ipairs(variants) do
        if IsSpellKnown(v.id) and GetSpellInfo(v.id) == v.name then return v end
    end
    return nil
end

local function hasBuff(name)
    for i = 1, 40 do
        local n = UnitBuff("player", i)
        if not n then return false end
        if n == name then return true end
    end
    return false
end

-- What a button does: { type, spell, item, type2, spell2 }, or nil when the button is not shown.
function Rows.PlanFor(item)
    local plan
    if item.healthstone and (GetItemCount(Spells.HEALTHSTONE.id) or 0) > 0 then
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

local function setAttrs(b, plan)
    b:SetAttribute("type", plan.type)
    b:SetAttribute("spell", plan.spell)
    b:SetAttribute("item", plan.item)
    b:SetAttribute("type2", plan.type2)
    b:SetAttribute("spell2", plan.spell2)
end

local function makeButton(parent, name, item)
    local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    b:SetSize(BTN, BTN)
    b:RegisterForClicks("AnyUp")
    b.item = item
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
    b.edge:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
    b.edge:SetColorTexture(unpack(GOLD))
    b.edge:Hide()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints(b)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    buttons[#buttons + 1] = b
    return b
end

local function buildRow(container, row)
    local rf = CreateFrame("Frame", nil, container)
    rf.key, rf.row = row.key, row
    rf.cat = CreateFrame("Button", "ShardkeeperRow" .. row.key, rf, "UIPanelButtonTemplate")
    rf.cat:SetSize(CAT_W, BTN)
    rf.cat:SetText(row.title)
    rf.cat:SetPoint("LEFT", rf, "LEFT", 0, 0)
    rf.cat:SetScript("OnClick", function() Rows.ToggleFold(row.key) end)
    rf.buttons = {}
    for i, item in ipairs(row.items) do
        rf.buttons[i] = makeButton(rf, "ShardkeeperRow" .. row.key .. i, item)
    end
    return rf
end

function Rows.IsFolded(key)
    local folded = SK.db and SK.db.folded
    return folded ~= nil and folded[key] == true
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
    local stones = GetItemCount(Spells.HEALTHSTONE.id) or 0
    for _, b in ipairs(buttons) do
        if b.item.healthstone then
            b.count:SetText(stones > 0 and tostring(stones) or "")
        end
        local glow = false
        if b.plan and b:IsShown() then
            if b.item.armor and not hasBuff(b.plan.spell) then glow = true end
            if b.item.demon and UnitExists("pet") and UnitCreatureFamily("pet") == b.item.demon then glow = true end
        end
        b.edge:SetShown(glow)
    end
end

-- Lays out the rows and sets the secure attributes. Deferred while in combat.
function Rows.Apply()
    if not built then return end
    if InCombatLockdown() then
        pending = true
        Rows.Refresh()
        return
    end
    pending = false

    local y, width = 0, CAT_W
    for _, rf in ipairs(rowList) do
        local folded = Rows.IsFolded(rf.key)
        local x = CAT_W + GAP
        rf:ClearAllPoints()
        rf:SetPoint("TOPLEFT", built, "TOPLEFT", 0, -y)
        for _, b in ipairs(rf.buttons) do
            local plan = Rows.PlanFor(b.item)
            b.plan, b.sig = plan, sig(plan)
            if plan and not folded then
                local v = Rows.Resolve(b.item.variants) or b.item.variants[1]
                b.icon:SetTexture(GetSpellTexture(v.id))
                setAttrs(b, plan)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", rf, "TOPLEFT", x, 0)
                b:Show()
                x = x + BTN + GAP
            else
                b:Hide()
            end
        end
        local rowWidth = folded and CAT_W or (x - GAP)
        rf:SetSize(rowWidth, BTN)
        width = math.max(width, CAT_W + GAP + rowWidth)
        y = y + BTN + GAP
    end
    built:SetSize(width, math.max(0, y - GAP))
    Rows.Refresh()
end

-- True when a button's plan has changed since it was last laid out (for example a Healthstone was made).
local function dirty()
    for _, b in ipairs(buttons) do
        if sig(Rows.PlanFor(b.item)) ~= b.sig then return true end
    end
    return false
end

-- Builds the rows under the orb. Called at login, after the orb is built.
function SK.BuildRows()
    local orb = SK.orb
    if not orb then return end
    if built and built:GetParent() == orb then return Rows.Apply() end

    built = CreateFrame("Frame", "ShardkeeperRows", orb)
    built:SetPoint("TOPLEFT", orb, "TOPRIGHT", 6, -4)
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
