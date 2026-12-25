-- The four spell groups: Buffs, Demons, Stones and Utility. Each group is a round button (flat colour, gold ring, a
-- drawn symbol) just outside the orb's right edge; clicking it opens that group's spell buttons in a row out
-- beside it (closed at first, the choice is kept per character). Spell buttons are secure (SecureUnitButtonTemplate, see below), so their
-- attributes, layout and shown state change only out of combat: a change made in combat waits for
-- PLAYER_REGEN_ENABLED. Counts, the armour glow and the demon outline are text and textures and update at once.

local ADDON, ns = ...
local SK = ns.SK
local Spells = SK.Spells
local Compat = SK.Compat
local Rows = {}
SK.Rows = Rows

local BTN, GAP = 32, 4
local CAT, CAT_RING = 30, 2 -- the group button: colour disc and gold ring width
-- Where the group buttons sit, from the orb disc's centre, in whole pixels: four on one arc of radius 84, just outside
-- the orb's edge (60) so they never cover the shard count, spaced by equal angles (26.5 degrees), so every pair is the
-- same distance apart (38 to 39 px). The arc is turned up (counter-clockwise) until the lowest button is 43 px from
-- the soulstone gem at 28, -53 (UI/Gem.lua), the same gap as between the buttons. The top two are 32 px apart in
-- height, exactly a spell button's height, so their open rows touch without overlapping.
local SPOTS = { { 58, 61 }, { 79, 29 }, { 83, -10 }, { 70, -46 } }
Rows.SPOTS = SPOTS
local GOLD = { 1, 0.82, 0.2 }     -- the glow round a demon that is out
local AMBER = { 1, 0.45, 0.15 }   -- the pulsing glow round a missing armour: cast it (Kristofer, 1.0.0-beta6: one
                                  -- gold glow meant both "missing" and "out")

local built        -- the container, a child of the orb
local rowList = {} -- row frames in order: { key, row, cat, buttons }
local buttons = {} -- every spell button
local pending = false

-- The first variant the character knows, whose game name matches the list (a rank in brackets is allowed), and the
-- game's name for it. Nil when none does. The same check as the gem's (Compat.Resolve).
function Rows.Resolve(variants)
    return Compat.Resolve(variants)
end

-- What a button does: { type, spell, item, macrotext, type2, spell2, id, stone }, or nil when the button is not shown.
-- `spell` is the game's own name for the spell (with its rank, if the game adds one), so the cast is the rank that was
-- found. A stone button (Healthstone, Soulstone, Spellstone or Firestone) uses a stone from the bags by its item ID
-- when there is one, any rank, and makes one when not; its right-click always makes one, as on the gem. A Soulstone
-- goes on a friendly living target, else on yourself (a macro, as on the gem).
function Rows.PlanFor(item)
    local plan
    local v, name = Rows.Resolve(item.variants)
    local stoneKey, stoneId
    for _, key in ipairs(item.stones or {}) do
        local count, id = SK.Stones.Find(key)
        if count > 0 and id then
            stoneKey, stoneId = key, id
            break
        end
    end
    if stoneId then
        if stoneKey == "soulstone" then
            plan = { type = "macro", macrotext = "/use [@target,help,nodead][@player] item:" .. stoneId }
        else
            plan = { type = "item", item = "item:" .. stoneId }
        end
        plan.stone = stoneKey
        if name then plan.type2, plan.spell2 = "spell", name end
    else
        if not v then return nil end
        plan = { type = "spell", spell = name, id = v.id }
    end
    if item.demon then
        local _, fd = Rows.Resolve(Spells.FEL_DOMINATION)
        if fd then plan.type2, plan.spell2 = "spell", fd end
    end
    return plan
end

local function sig(plan)
    if not plan then return "" end
    return table.concat({ plan.type or "", plan.spell or "", plan.item or "", plan.macrotext or "", plan.type2 or "",
        plan.spell2 or "" }, "|")
end

-- Both forms are set: the plain ones (type, spell, item) and the numbered ones for a left click (1) and a
-- right click (2). On WoW Forever the standard SecureActionButtonTemplate buttons did not cast when clicked
-- (0.2.0 and 0.2.1, Kristofer's test). A working addon there builds its cast buttons from
-- SecureUnitButtonTemplate with numbered attributes, and that is what is used here (confirmed in game with
-- 0.2.2). helpbutton1 tells the unit button which attribute a left click uses on a friendly
-- target. Attributes that do not apply are cleared so nothing stale is left when a button changes use. The plain ones
-- answer every mouse button that has none of its own, so a right click with nothing to do gets the type "none":
-- without it, it cast the left click's spell too (before 1.0.1).
local function setAttrs(b, plan)
    b:SetAttribute("type", plan.type)
    b:SetAttribute("spell", plan.spell)
    b:SetAttribute("item", plan.item)
    b:SetAttribute("type1", plan.type)
    b:SetAttribute("spell1", plan.spell)
    b:SetAttribute("item1", plan.item)
    b.soulstoneUse = plan.stone == "soulstone" and plan.macrotext ~= nil
    b:SetAttribute("macrotext", plan.macrotext)
    b:SetAttribute("macrotext1", plan.macrotext)
    b:SetAttribute("helpbutton1", plan.spell and "spell1" or nil)
    b:SetAttribute("type2", plan.type2 or "none")
    b:SetAttribute("spell2", plan.spell2)
end

Rows.TEMPLATE = "SecureUnitButtonTemplate"

-- The secure cast button every spell button is made with, the gem's included: same template, same clicks.
-- PostClick only notes a Soulstone use (b.soulstoneUse, set with the plan): the click itself stays the game's.
function Rows.NewSecureButton(parent, name)
    local b = CreateFrame("Button", name, parent, Rows.TEMPLATE)
    b:RegisterForClicks("AnyUp")
    b:SetScript("PostClick", function(self, button)
        if button == "LeftButton" and self.soulstoneUse and SK.Soulstone then SK.Soulstone.Clicked() end
    end)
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
    b.edge = Style.Disc(b, "BACKGROUND", -3, BTN + 16, GOLD, 1, "glow")
    b.edge:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.edge:Hide()
    -- A slow pulse, played only while the glow means "missing" (drawing only: safe in combat).
    if b.edge.CreateAnimationGroup then
        local pulse = b.edge:CreateAnimationGroup()
        pulse:SetLooping("BOUNCE")
        local fade = pulse:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0.35)
        fade:SetDuration(0.9)
        fade:SetSmoothing("IN_OUT")
        b.pulse = pulse
    end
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
    -- A hover tooltip with the spell's name (the buttons carry no text). Only a tooltip: no click handler.
    b:SetScript("OnEnter", function(self)
        SK.UpdateFade(true)
        if not self.tipName then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.tipName)
        local plan = self.plan
        if plan and plan.stone then
            GameTooltip:AddLine("Left-click: use one" .. (plan.stone == "soulstone" and " (on your friendly target, else on you)" or ""), 0.7, 0.7, 0.7)
            if plan.spell2 then GameTooltip:AddLine("Right-click: create one", 0.7, 0.7, 0.7) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Style.RoundHighlight(b, BTN)
    buttons[#buttons + 1] = b
    return b
end

-- Gold ring colours: full gold while the group is open, a dimmer gold while it is closed.
local RING_OPEN, RING_SHUT = { 0.91, 0.78, 0.45 }, { 0.62, 0.52, 0.3 }

-- The group's round button: gold ring, the group's flat colour and the board's symbol (smooth art from Media/), with
-- a round hover highlight. A plain button: the spell buttons it opens
-- move only out of combat (see Rows.Apply).
local GLYPHS = { buffs = "shield", demons = "horns", stones = "gem", utility = "star" }

local function buildGroup(orb, row)
    local Style, C = SK.Style, SK.Style.C
    local g = CreateFrame("Button", "ShardkeeperRow" .. row.key, orb)
    g:SetSize(CAT, CAT)
    g.row = row
    g.outline = Style.Outline(g, "BACKGROUND", -3, CAT + 2 * CAT_RING)
    g.ring = Style.Disc(g, "BACKGROUND", -2, CAT + 2 * CAT_RING, RING_SHUT)
    g.ring:SetPoint("CENTER", g, "CENTER", 0, 0)
    g.fill = Style.Disc(g, "BACKGROUND", -1, CAT, Style.CATEGORY[row.key] or C.orbMid)
    g.fill:SetPoint("CENTER", g, "CENTER", 0, 0)
    g.glyph = Style.Glyph(g, GLYPHS[row.key] or "gem", C.goldText)
    Style.RoundHighlight(g, CAT + 2 * CAT_RING)
    g:SetScript("OnClick", function() Rows.ToggleFold(row.key) end)
    g:SetScript("OnEnter", function(self)
        SK.UpdateFade(true)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(row.title)
        GameTooltip:AddLine(row.hint or "", 0.7, 0.7, 0.7)
        GameTooltip:AddLine(Rows.IsFolded(row.key) and "Click to open" or "Click to close", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    g:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return g
end

local HINTS = { buffs = "Armor and self-buffs", demons = "Right-click for Fel Domination", stones = "Healthstone, Soulstone, Spellstone, Firestone", utility = "Rituals, scouting, travel" }

local function buildRow(container, row)
    row.hint = row.hint or HINTS[row.key]
    local rf = CreateFrame("Frame", nil, container)
    rf.key, rf.row = row.key, row
    rf.cat = buildGroup(SK.orb, row)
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

-- Opens every group, or closes them all when any is open (left-click on the orb). Only groups you can see count as
-- open: not one switched off in the settings, nor one with no spells yet (rf.usable, set in layout). Kept per
-- character; the buttons move when combat ends, as with one group.
function Rows.ToggleAll()
    if not SK.db then return end
    local anyOpen = false
    for _, rf in ipairs(rowList) do
        if rf.usable and not Rows.IsFolded(rf.key) then anyOpen = true end
    end
    SK.db.folded = SK.db.folded or {}
    for _, row in ipairs(Spells.ROWS) do SK.db.folded[row.key] = anyOpen end
    Rows.Apply()
    return not anyOpen
end

-- Redraws the text, the armour glow and the demon outline. Safe in combat.
function Rows.Refresh()
    if not built then return end
    local C = SK.Style.C
    for _, rf in ipairs(rowList) do
        local c = Rows.IsFolded(rf.key) and RING_SHUT or RING_OPEN
        SK.Style.Paint(rf.cat.ring, c)
    end
    local counts = {} -- stone key -> count in the bags, read once per refresh
    local function stonesFor(item)
        local n = 0
        for _, key in ipairs(item.stones) do
            if counts[key] == nil then counts[key] = SK.Stones.Count(key) end
            n = n + counts[key]
        end
        return n
    end
    local family, familyWhy = Compat.PetFamily()
    for _, b in ipairs(buttons) do
        if b.item.stones then
            local stones = stonesFor(b.item)
            b.count:SetText(stones > 0 and tostring(stones) or "")
            b.badge:SetShown(stones > 0)
            b.badgeRing:SetShown(stones > 0)
        end
        -- Dimmed, as on the Main board, while the spell lacks a reagent or mana or is on cooldown. Drawing only.
        -- A secret answer in combat (nil) keeps what the button showed.
        local dim = false
        if b.plan and b.plan.type == "spell" and b.plan.id then
            local usable = Compat.IsUsable(b.plan.id)
            if usable == nil then dim = b.dimmed and true or false else dim = not usable end
        end
        b.dimmed = dim
        if b.icon.SetVertexColor then
            if dim then b.icon:SetVertexColor(0.4, 0.4, 0.4, 1) else b.icon:SetVertexColor(1, 1, 1, 1) end
        end
        local glow = false -- false, "missing" (amber, pulsing) or "out" (gold)
        local keep = false -- the game hid the answer (in combat): keep the glow as it was
        if b.plan and b:IsShown() then
            -- nil means this client can't list buffs: no glow rather than a glow that is always on
            if b.item.armor then
                local has, why = Compat.HasBuff(Compat.BaseName(b.plan.spell))
                if why == "secret" then keep = true elseif has == false then glow = "missing" end
            end
            if b.item.demon then
                if familyWhy == "secret" then keep = true elseif family == b.item.demon then glow = "out" end
            end
        end
        if not keep then
            b.glow = glow
            b.edge:SetShown(glow ~= false)
            if glow then SK.Style.Paint(b.edge, glow == "missing" and AMBER or GOLD) end
            if b.pulse then
                if glow == "missing" then
                    if not b.pulse:IsPlaying() then b.pulse:Play() end
                else
                    b.pulse:Stop()
                end
            end
        end
    end
end

-- Lays out the group buttons and the open rows and sets the secure attributes. Deferred while in combat. Settings
-- decide which groups show, the size (a scale of the spell rows) and the side: "right" puts the group buttons on the
-- orb's right and the rows run out to the right, "left" mirrors both.
--
-- The row frames and spell buttons are protected (they hold secure buttons), and the game refuses to anchor a protected
-- frame to a texture or to a plain frame such as a group button ("Cannot anchor protected frames to regions", 0.5.2
-- redesign). So they are anchored only to `built`, which is anchored to the orb, with offsets worked out here: `built`
-- has the orb's top left corner as its own, and its scale is the size setting, so an offset from the corner is
-- divided by the scale. The group buttons are plain frames and may sit anywhere.
local DISC = 60 -- the orb disc's radius; its centre is (DISC, -DISC) from the orb's top left corner

-- How far up (or, below zero, down) each open row moves from the middle of its group button. centres are the open rows'
-- heights, top to bottom, and rowHeight is a row's height on screen. Up to 100% nothing moves. Larger rows are taller
-- than the space between the group buttons, so rows that would overlap are pushed apart by just enough, evenly to both
-- sides; the group buttons keep their places.
function Rows.Spread(centres, rowHeight)
    local shift, first = {}, 1
    local pushed = 0 -- how far the current run of touching rows is pushed apart in all
    local function close(last)
        for i = first, last do shift[i] = shift[i] + pushed / 2 end
        first, pushed = last + 1, 0
    end
    for i, y in ipairs(centres) do
        local short = i > 1 and rowHeight - (centres[i - 1] - y) or 0 -- how much too close to the row above
        if short <= 0 and i > 1 then close(i - 1) end
        if short > 0 then pushed = pushed + short end
        shift[i] = -pushed
    end
    close(#centres)
    return shift
end

local function layout()
    local rowsSettings = SK.db.rows
    local left = rowsSettings.open == "left"
    local scale = SK.Settings.Scale(rowsSettings.size)
    built:SetScale(scale)
    built:ClearAllPoints()
    built:SetPoint("TOPLEFT", SK.orb, "TOPLEFT", 0, 0)

    local slot = 0
    local open = {} -- the rows with buttons to show: { rf, placed, width, cx, cy }
    for _, rf in ipairs(rowList) do
        local folded = Rows.IsFolded(rf.key)
        local visible = rowsSettings.shown[rf.key] ~= false
        local placed, x = {}, 0
        local hasSpell = false
        for _, b in ipairs(rf.buttons) do
            local plan = b.plan
            if plan then
                hasSpell = true
                local v, name = Rows.Resolve(b.item.variants)
                v = v or b.item.variants[1]
                -- Icon and attributes are ready even while the group is closed, so opening it later changes only
                -- the layout.
                b.icon:SetTexture(Compat.SpellTexture(v.id))
                b.tipName = (plan.stone and SK.Stones.Get(plan.stone).title) or name or v.name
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

        -- The group button: shown when the group is on in settings and has a spell to open.
        local g = rf.cat
        local cx, cy
        rf.usable = visible and hasSpell
        if rf.usable then
            slot = slot + 1
            local spot = SPOTS[slot] or SPOTS[#SPOTS]
            cx, cy = left and -spot[1] or spot[1], spot[2]
            g:ClearAllPoints()
            g:SetPoint("CENTER", SK.orb, "TOPLEFT", DISC + cx, -DISC + cy)
            g:Show()
        else
            g:Hide()
        end

        if #placed == 0 then
            rf:Hide()
        else
            open[#open + 1] = { rf = rf, placed = placed, width = x - GAP, cx = cx, cy = cy }
        end
    end

    local centres = {}
    for i, o in ipairs(open) do centres[i] = o.cy end
    local shift = Rows.Spread(centres, BTN * scale)
    for i, o in ipairs(open) do
        local rf = o.rf
        rf:ClearAllPoints()
        rf:SetSize(o.width, BTN)
        -- Out beside the group button, on the side away from the orb: its edge is the button's centre, plus the
        -- button's radius, ring and a gap. Its middle is at the button's middle, at every size.
        local reach = CAT / 2 + CAT_RING + 9
        local top = -DISC + o.cy + shift[i] + BTN * scale / 2
        if left then
            rf:SetPoint("TOPRIGHT", built, "TOPLEFT", (DISC + o.cx - reach) / scale, top / scale)
        else
            rf:SetPoint("TOPLEFT", built, "TOPLEFT", (DISC + o.cx + reach) / scale, top / scale)
        end
        for _, e in ipairs(o.placed) do
            e.b:ClearAllPoints()
            local at = left and (o.width - (e.x + BTN)) or e.x
            e.b:SetPoint("TOPLEFT", rf, "TOPLEFT", at, 0)
            e.b:Show()
        end
        rf:Show()
    end
    built:SetSize(1, 1)
end

function Rows.Apply()
    if not built then return end
    if InCombatLockdown() then
        pending = true
        Rows.Refresh()
        return
    end
    pending = false

    -- Every button's plan is set first, so that even if the layout below fails the update check (dirty) is quiet and
    -- does not run the layout again on every bag or aura event.
    for _, rf in ipairs(rowList) do
        for _, b in ipairs(rf.buttons) do
            local plan = Rows.PlanFor(b.item)
            b.plan, b.sig = plan, sig(plan)
        end
    end
    local ok, err = pcall(layout)
    if not ok and err ~= Rows.lastError then
        Rows.lastError = err
        SK.Print("the spell rows could not be laid out: " .. tostring(err))
    end
    Rows.Refresh()
end

-- True when a button's plan has changed since it was last laid out (for example a Healthstone was made).
local function dirty()
    for _, b in ipairs(buttons) do
        if sig(Rows.PlanFor(b.item)) ~= b.sig then return true end
    end
    return false
end

-- Spells in the spellbook that no row lists, as chat lines of a few names each ("on no row: Life Tap 1454, ..."), so
-- spells this client has and the lists lack can be found. Empty when the client cannot read its spellbook.
function Rows.Unlisted()
    local listed = {}
    for _, row in ipairs(Spells.ROWS) do
        for _, item in ipairs(row.items) do
            for _, v in ipairs(item.variants) do listed[v.name] = true end
        end
    end
    for _, v in ipairs(Spells.FEL_DOMINATION) do listed[v.name] = true end
    local names, seen = {}, {}
    for _, sp in ipairs(Compat.SpellBook()) do
        local base = Compat.BaseName(sp.name)
        if not listed[base] and not seen[base] then
            seen[base] = true
            names[#names + 1] = sp.name .. " " .. sp.id
        end
    end
    local lines = {}
    if #names == 0 then return lines end
    lines[1] = "in your spellbook but on no row (" .. #names .. "):"
    for i = 1, #names, 6 do
        lines[#lines + 1] = "  " .. table.concat(names, ", ", i, math.min(i + 5, #names))
    end
    return lines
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
            -- Ranks of one spell in the same state are said once: "Banish [18647/710] not known".
            local parts, last = {}, nil
            for _, v in ipairs(b.item.variants) do
                local state = Compat.SpellState(v)
                if last and last.name == v.name and last.state == state then
                    last.ids[#last.ids + 1] = v.id
                else
                    last = { name = v.name, state = state, ids = { v.id } }
                    parts[#parts + 1] = last
                end
            end
            for i, p in ipairs(parts) do parts[i] = p.name .. " [" .. table.concat(p.ids, "/") .. "] " .. p.state end
            local found = b.plan and b.plan.id and Rows.Resolve(b.item.variants)
            local how = (found and found.byName) and (" (found by name, ID " .. found.id .. ")") or ""
            lines[#lines + 1] = "  " .. (b.plan and "shown" or "hidden") .. how .. ": " .. table.concat(parts, "; ")
        end
    end
    for _, line in ipairs(Rows.Unlisted()) do lines[#lines + 1] = line end
    return lines
end

-- Builds the rows under the orb. Called at login, after the orb is built.
function SK.BuildRows()
    local orb = SK.orb
    if not orb then return end
    if built and built:GetParent() == orb then return Rows.Apply() end

    built = CreateFrame("Frame", "ShardkeeperRows", orb)
    Rows.built = built
    built:SetPoint("TOPLEFT", orb, "TOPLEFT", 0, 0)
    rowList, buttons = {}, {}
    for _, row in ipairs(Spells.ROWS) do
        rowList[#rowList + 1] = buildRow(built, row)
    end
    Rows.rows = rowList
    Rows.Apply()
end

-- Called by the shared, bundled bag handler (Core/Core.lua): a Healthstone made or used changes the plan.
-- In combat only the counts and looks are redrawn: the buttons can't change then, so the plans are not even
-- re-checked (that asks the spellbook and the bags many times a second, and any answer may be hidden in combat).
function Rows.BagsChanged()
    if not built then return end
    if InCombatLockdown() then
        pending = true
        return Rows.Refresh()
    end
    if dirty() then Rows.Apply() else Rows.Refresh() end
end

-- Spells, auras, the pet and cooldowns. Bag updates come through Rows.BagsChanged instead.
local events = CreateFrame("Frame")
for _, ev in ipairs({ "SPELLS_CHANGED", "PLAYER_REGEN_ENABLED", "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE" }) do
    events:RegisterEvent(ev)
end
SK.RegisterPlayerEvent(events, "UNIT_AURA")
SK.RegisterPlayerEvent(events, "UNIT_PET")
local function onEvent(event, unit)
    if not built then return end
    if event == "PLAYER_REGEN_ENABLED" then
        -- Also redraw: buffs, the pet and usability could not be read in combat.
        if pending or dirty() then Rows.Apply() else Rows.Refresh() end
        return
    end
    if (event == "UNIT_AURA" or event == "UNIT_PET") and unit ~= "player" then return end
    if event == "SPELLS_CHANGED" then Compat.ForgetSpellBook() end
    -- In combat: redraw only, and re-check the plans when combat ends (see Rows.BagsChanged).
    if InCombatLockdown() then
        if event == "SPELLS_CHANGED" then pending = true end
        return Rows.Refresh()
    end
    if event == "SPELLS_CHANGED" or dirty() then
        Rows.Apply()
    else
        Rows.Refresh()
    end
end
events:SetScript("OnEvent", function(_, event, unit)
    SK.Safe("the spell buttons (" .. event .. ")", onEvent, event, unit)
end)
