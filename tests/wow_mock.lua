-- A small stand-in for the WoW client, enough to load Shardkeeper and drive it from tests.
-- Frames and textures keep their state in plain fields (text, colour, shown, enabled, points, scripts).
-- Bags are plain tables set by the tests; the cursor is one stack, as in the game.

-- The game runs Lua 5.1 (global unpack); the tests run a newer one (table.unpack).
unpack = unpack or table.unpack

Mock = {
    frames = {}, prints = {}, bags = {}, cursor = nil, inCombat = false, deleted = 0, timers = {}, now = 0,
    protectedWrites = 0, spells = {}, auras = {}, pet = nil,
    group = nil, raid = false, near = {},
    sent = {},          -- chat lines sent with SendChatMessage: { text, channel }
    shift = false,      -- IsShiftKeyDown()
    mouseOver = nil,    -- the frame the mouse is over, for MouseIsOver()
    itemNames = {},     -- item ID -> the game's name, for C_Item.GetItemNameByID
}

NUM_BAG_SLOTS = 4

-- Secret values. In combat WoW Forever hands addons some values as secrets (Kristofer's error, 1.0.0-beta2:
-- "attempt to compare local 'start' (a secret number value ...)"). The mock does the same while Mock.inCombat and
-- Mock.secrets are set (Mock.Reset turns it on): cooldowns, usability, buff names, the pet's family, cast spell IDs and
-- chat lines come back as secrets. Comparing a secret, doing arithmetic on it or joining it to a string raises the
-- game's error. issecretvalue tells them apart.
local SecretMeta = {}
local function secretError() error("attempt to compare a secret value (a secret number value, while execution tainted by 'Shardkeeper')", 2) end
for _, m in ipairs({ "__lt", "__le", "__add", "__sub", "__mul", "__div", "__unm", "__concat", "__len", "__index", "__call" }) do
    SecretMeta[m] = secretError
end
-- What each secret hides, for the mock's widgets and the tests (the addon has no way to reach it). string.format may
-- write a secret on the real client, so a secret made from a value formats as that value.
local hidden = setmetatable({}, { __mode = "k" })
SecretMeta.__tostring = function(s) return tostring(hidden[s]) end
function Mock.Secret(v)
    local s = setmetatable({}, SecretMeta)
    hidden[s] = v
    return s
end
function Mock.Reveal(v) if issecretvalue(v) then return hidden[v] end return v end
function issecretvalue(v) return type(v) == "table" and getmetatable(v) == SecretMeta end
-- A value as the game would hand it now: secret in combat (when Mock.secrets is on), else as it is.
function Mock.Maybe(v)
    if Mock.inCombat and Mock.secrets then return Mock.Secret() end
    return v
end
SlashCmdList = {}

-- Clock and target: the tests move time with Mock.now and pick a target with Mock.targetName.
function time() return Mock.now end
-- Group: Mock.group = { {name=, token=}, ... } in order (party1.. or raid1..), nil when solo; Mock.raid
-- makes it a raid. Mock.near[unit] = true puts that unit in interaction range. Mock.playerName is us.
-- A member's realm = "Alpha" is another realm than ours: the game gives it as UnitName's second value.
Mock.playerName = "Ada Lovelace"
SLASH_TARGET_EXACT1 = "/targetexact"
RAID_CLASS_COLORS = {
    PALADIN = { r = 0.96, g = 0.55, b = 0.73 },
    MAGE = { r = 0.41, g = 0.8, b = 0.94 },
    WARLOCK = { r = 0.58, g = 0.51, b = 0.79 },
}
local function groupMember(unit)
    local idx = tonumber(unit:match("^party(%d)$") or unit:match("^raid(%d+)$"))
    return idx and Mock.group and Mock.group[idx]
end
function UnitName(unit)
    if unit == "target" then return Mock.targetName end
    if unit == "player" then return Mock.playerName end
    local m = groupMember(unit)
    if m then return m.name, m.realm end
end
function UnitClass(unit)
    if unit == "player" then return Mock.playerClass, Mock.playerClass end
    local m = groupMember(unit)
    if m then return m.token, m.token end
end
function IsInRaid() return Mock.raid == true end
function IsInGroup() return Mock.group ~= nil end
-- Everyone in the group: a party's list leaves us out, a raid's does not.
function GetNumGroupMembers() return Mock.group and (Mock.groupSize or #Mock.group + (Mock.raid and 0 or 1)) or 0 end
function CheckInteractDistance(unit, index) return Mock.near[unit] == true end

---------------------------------------------------------------------------
-- Frames, textures and font strings
---------------------------------------------------------------------------
local Obj = {}
Obj.__index = Obj

local function newObject(otype, name, parent)
    local o = setmetatable({
        otype = otype, name = name, parent = parent,
        shown = true, enabled = true, w = 0, h = 0, text = nil, color = { 1, 1, 1, 1 },
        points = {}, scripts = {}, events = {}, movable = false, texture = nil,
    }, Obj)
    if name then _G[name] = o end
    if otype ~= "FontString" and otype ~= "Texture" then
        Mock.frames[#Mock.frames + 1] = o
    end
    return o
end

-- Secure frames (SecureActionButtonTemplate, SecureUnitButtonTemplate) may not be changed in combat: the game blocks those calls, so
-- the mock counts them in Mock.protectedWrites and the tests check that none happened.
-- A frame that holds secure buttons (the orb, the rows frame) is protected too: moving, showing or hiding it in combat
-- is refused the same way, so those count as well.
local function guard(self)
    if Mock.inCombat and ((type(self.template) == "string" and self.template:find("Secure")) or self.hasSecure) then
        Mock.protectedWrites = Mock.protectedWrites + 1
    end
end

function Obj:Show() guard(self) self.shown = true end
function Obj:Hide() guard(self) self.shown = false end
function Obj:SetShown(v) guard(self) self.shown = v and true or false end
function Obj:GetParent() return self.parent end
function Obj:SetAttribute(k, v) guard(self) self.attrs = self.attrs or {} self.attrs[k] = v end
function Obj:GetAttribute(k) return self.attrs and self.attrs[k] end
function Obj:RegisterForClicks() end
function Obj:SetTexture(t, _, _, filter) self.tex = t self.filter = filter end
function Obj:IsShown() return self.shown end
function Obj:IsVisible() return self.shown end
function Obj:SetText(t) self.text = t end
function Obj:SetFont(path, size, flags) self.font = { path, size, flags } return true end
function Obj:GetText() return self.text end
function Obj:SetTextColor(r, g, b, a) self.color = { r, g, b, a or 1 } end
function Obj:GetTextColor() return unpack(self.color) end
function Obj:SetColorTexture(r, g, b, a) self.texture = { r, g, b, a or 1 } end
function Obj:SetSize(w, h) self.w, self.h = w, h end
function Obj:GetSize() return self.w, self.h end
function Obj:SetWidth(w) self.w = w end
function Obj:GetWidth() return self.w or 0 end
function Obj:GetHeight() return self.h or 0 end
function Obj:SetFrameLevel(l) self.level = l end
function Obj:GetFrameLevel() return self.level or 0 end
function Obj:SetFrameStrata(s) self.strata = s end
function Obj:GetFrameStrata() return self.strata or "MEDIUM" end
function Obj:SetHeight(h) self.h = h end
-- A frame is protected when it uses a secure template or holds a protected frame below it (the game treats such a parent as
-- protected too, which is why the orb cannot move in combat). The game refuses to anchor a protected frame to a texture
-- or font string, or to a plain frame that is not above it: on WoW Forever that raised "Cannot anchor protected frames
-- to regions" and Rows.Apply failed on every update (0.5.3). A protected frame is anchored only to its own ancestors,
-- to UIParent or to other protected frames. The mock raises the same error.
local function isProtected(o)
    return (type(o.template) == "string" and o.template:find("Secure") ~= nil) or o.hasSecure == true
end
local function isAncestor(a, o)
    local p = o.parent
    while p do
        if p == a then return true end
        p = p.parent
    end
    return false
end
function Obj:SetPoint(...)
    guard(self)
    local args = { ... }
    if #args == 0 then return end
    local rel = args[2]
    if type(rel) == "table" and isProtected(self) and rel ~= UIParent and not isAncestor(rel, self) and not isProtected(rel) then
        error("Action[SetPoint] failed because[Cannot anchor protected frames to regions]", 2)
    end
    self.points[#self.points + 1] = args
end
function Obj:ClearAllPoints() guard(self) self.points = {} end
function Obj:SetAllPoints() end
function Obj:GetPoint(i)
    local p = self.points[i or 1]
    if p then return p[1], p[2], p[3], p[4] or 0, p[5] or 0 end
    return "CENTER", nil, "CENTER", 0, 0
end
function Obj:SetScript(ev, fn) self.scripts[ev] = fn end
function Obj:GetScript(ev) return self.scripts[ev] end
function Obj:RegisterEvent(ev) self.events[ev] = true end
function Obj:RegisterUnitEvent(ev, unit) self.events[ev] = unit end -- only for that unit (see Mock.Fire)
function Obj:UnregisterEvent(ev) self.events[ev] = nil end
function Obj:RegisterForDrag() end
function Obj:SetMovable(v) self.movable = v and true or false end
function Obj:IsMovable() return self.movable end
function Obj:SetClampedToScreen(v) self.clamped = v and true or false end
function Obj:SetHitRectInsets(l, r, t, b) self.hit = { l, r, t, b } end
function Obj:EnableMouse(on) self.mouse = (on ~= false) end
function Obj:IsMouseEnabled() return self.mouse == true end
function Obj:StartMoving() guard(self) self.moving = true end
function Obj:StopMovingOrSizing() guard(self) self.moving = false end
function Obj:SetChecked(v) self.checked = v and true or false end
function Obj:GetChecked() return self.checked == true end
function Obj:SetAlpha(a) self.alpha = a end
function Obj:GetAlpha() return self.alpha or 1 end
function Obj:SetScale(s) self.scale = s end
function Obj:GetScale() return self.scale or 1 end
function Obj:SetAutoFocus() end
function Obj:SetMaxLetters() end
function Obj:SetFocus() end
function Obj:ClearFocus() end
function Obj:SetEnabled(v) self.enabled = v and true or false end
function Obj:Enable() self.enabled = true end
function Obj:Disable() self.enabled = false end
function Obj:IsEnabled() return self.enabled end
-- Look-only calls the addon's drawing helpers make (UI/Style.lua). The mock keeps what a test might check.
function Obj:SetTexCoord(...) self.texcoord = { ... } end
function Obj:SetVertexColor(r, g, b, a) self.vertex = { r, g, b, a } end
function Obj:SetJustifyH() end
function Obj:SetRotation(r) self.rotation = r end
function Obj:SetWordWrap() end
function Obj:SetHighlightTexture(path)
    if type(path) == "table" then self.highlight = path return end
    self.highlight = newObject("Texture", nil, self)
    self.highlight.tex = path
end
function Obj:SetBlendMode(m) self.blend = m end
function Obj:SetClipsChildren(v) self.clips = v end
function Obj:GetHighlightTexture() return self.highlight end
-- Status bars: they take secret values, as the game's do.
function Obj:SetMinMaxValues(lo, hi) self.min, self.max = lo, hi end
function Obj:SetValue(v) self.value = v end
function Obj:SetStatusBarTexture(t) self.bar = t end
function Obj:GetStatusBarTexture() return self.bar end
function Obj:SetStatusBarColor(r, g, b, a) self.barColour = { r, g, b, a or 1 } end
function Obj:SetOrientation(o) self.orientation = o end
function Obj:SetRotatesTexture(v) self.rotates = v end
-- Animations (the armour glow's pulse): the mock only keeps whether the group plays.
local Anim = {}
Anim.__index = Anim
for _, m in ipairs({ "SetLooping", "SetFromAlpha", "SetToAlpha", "SetDuration", "SetSmoothing" }) do
    Anim[m] = function() end
end
function Anim:CreateAnimation() return setmetatable({}, Anim) end
function Anim:Play() self.playing = true end
function Anim:Stop() self.playing = false end
function Anim:IsPlaying() return self.playing == true end
function Obj:CreateAnimationGroup() return setmetatable({ playing = false }, Anim) end
function Obj:CreateMaskTexture() return newObject("Texture", nil, self) end
function Obj:AddMaskTexture(m) self.masks = self.masks or {} self.masks[#self.masks + 1] = m end
function Obj:CreateTexture(name, layer)
    local t = newObject("Texture", nil, self)
    t.layer = layer
    return t
end
function Obj:CreateFontString(name, layer, template)
    local fs = newObject("FontString", nil, self)
    fs.layer, fs.template = layer, template
    return fs
end

function CreateFrame(otype, name, parent, template)
    local f = newObject(otype or "Frame", name, parent)
    f.template = template
    f.checkable = (otype == "CheckButton")
    if type(template) == "string" and template:find("Secure") then
        local p = parent
        while p do p.hasSecure = true p = p.parent end
    end
    return f
end

UIParent = newObject("Frame", "UIParent")
Minimap = newObject("Frame", "Minimap")

function IsShiftKeyDown() return Mock.shift == true end
function MouseIsOver(f) return Mock.mouseOver ~= nil and Mock.mouseOver == f end
function SendChatMessage(text, channel)
    if Mock.chatBlocked then error("SendChatMessage(): blocked while tainted by 'Shardkeeper'") end
    Mock.sent[#Mock.sent + 1] = { text = text, channel = channel } end

-- Tooltips do nothing here: the gem and the minimap button call them on hover.
GameTooltip = {}
function GameTooltip:SetOwner() end
function GameTooltip:AddLine() end
function GameTooltip:AddDoubleLine() end
function GameTooltip:Show() end
function GameTooltip:Hide() end

---------------------------------------------------------------------------
-- Events and clicks
---------------------------------------------------------------------------
-- Calls OnEvent on every frame that registered the event.
-- Event arguments the game makes secret in combat (Mock.secrets): a cast's spell ID, a chat line and its sender.
local SECRET_ARGS = {
    UNIT_SPELLCAST_SUCCEEDED = { [3] = true },
    CHAT_MSG_PARTY = { true, true }, CHAT_MSG_PARTY_LEADER = { true, true },
    CHAT_MSG_RAID = { true, true }, CHAT_MSG_RAID_LEADER = { true, true }, CHAT_MSG_WHISPER = { true, true },
}

function Mock.Fire(event, ...)
    local args = { n = select("#", ...), ... }
    local secret = SECRET_ARGS[event]
    if secret and Mock.inCombat and Mock.secrets then
        for i in pairs(secret) do args[i] = Mock.Secret() end
    end
    for _, f in ipairs({ unpack(Mock.frames) }) do
        local fn = f.scripts.OnEvent
        local want = f.events[event] -- true, or the one unit the event is wanted for
        if fn and want and (want == true or want == args[1]) then fn(f, event, unpack(args, 1, args.n)) end
    end
end

-- A click on a button: does nothing when the button is disabled, as in the game. A check button flips
-- first, as it does in the game. `which` is the mouse button ("LeftButton" by default); PostClick runs after
-- OnClick, as it does for secure buttons.
function Mock.Click(btn, which)
    if not btn:IsEnabled() then return end
    which = which or "LeftButton"
    if btn.checkable then btn.checked = not btn.checked end
    local fn = btn.scripts.OnClick
    if fn then fn(btn, which) end
    local post = btn.scripts.PostClick
    if post then post(btn, which) end
end

-- A mouse click on a plain frame (not a button): OnMouseDown, then OnMouseUp.
function Mock.MouseClick(f, which)
    which = which or "LeftButton"
    if f.scripts.OnMouseDown then f.scripts.OnMouseDown(f, which) end
    if f.scripts.OnMouseUp then f.scripts.OnMouseUp(f, which) end
end

-- A drag with the mouse, as the game sends it: down, drag start, drag stop, up.
function Mock.MouseDrag(f, point, relTo, relPoint, x, y)
    if f.scripts.OnMouseDown then f.scripts.OnMouseDown(f, "LeftButton") end
    if f.scripts.OnDragStart then f.scripts.OnDragStart(f, "LeftButton") end
    Mock.Drop(f, point, relTo, relPoint, x, y)
    if f.scripts.OnMouseUp then f.scripts.OnMouseUp(f, "LeftButton") end
end

-- The end of a drag: the frame is at the given point only when it was really moving (StartMoving). The game sends
-- OnDragStop either way.
function Mock.Drop(f, point, relTo, relPoint, x, y)
    if f.moving then f.points = { { point, relTo, relPoint, x, y } } end
    if f.scripts.OnDragStop then f.scripts.OnDragStop(f) end
end

-- A whole drag with shift held (so a locked orb moves too), ending with the frame at the given point.
function Mock.Drag(f, ...)
    local shift = Mock.shift
    Mock.shift = true
    if f.scripts.OnDragStart then f.scripts.OnDragStart(f, "LeftButton") end
    Mock.shift = shift
    Mock.Drop(f, ...)
end

---------------------------------------------------------------------------
-- Chat output
---------------------------------------------------------------------------
print = function(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    Mock.prints[#Mock.prints + 1] = table.concat(parts, " ")
end

---------------------------------------------------------------------------
-- Bags and the cursor
---------------------------------------------------------------------------
-- Sets one bag: its bag family (0 for a normal bag, Shards.SOUL_BAG_FLAG bit for a soul bag), its slot
-- count and the stacks in order: items = { {itemID, count}, ... } placed in slots 1, 2, ...
function Mock.SetBag(bag, family, numSlots, items)
    local slots = {}
    for i, it in ipairs(items or {}) do
        slots[i] = { itemID = it[1], stackCount = it[2] }
    end
    Mock.bags[bag] = { family = family, numSlots = numSlots, items = slots }
    if Mock.onBags then Mock.onBags() end -- set in testlib.lua: the addon then reads the bags again
end

-- Clears the world between tests. Frames are kept: the addon's event frame must keep listening.
function Mock.Reset()
    Mock.prints = {}
    Mock.timers = {}
    Mock.now = 0
    Mock.pickupLimit = nil   -- nil: the game takes every pick-up; a number: only that many succeed
    Mock.pickups = 0
    Mock.bags = {}
    Mock.cursor = nil
    Mock.inCombat = false
    Mock.deleted = 0
    Mock.protectedWrites = 0
    Mock.targetName = nil -- name of the target, for UnitName("target")
    Mock.targetFriendly, Mock.targetDead = true, false -- the target, for the Soulstone macro's [@target,help,nodead]
    Mock.chatBlocked = false -- true: SendChatMessage raises, as the game may in combat
    Mock.spells = {}   -- spell ID -> the name the game gives it, for spells the character knows
    Mock.auras = {}    -- names of the player's buffs, in order
    Mock.pet = nil     -- creature family of the active pet, or nil
    Mock.health = { 4000, 4000 } -- the player's health and mana, { current, most }: the current value is always secret
    Mock.mana = { 3000, 5000 }
    Mock.spellPower = { [2] = 100, [3] = 150, [4] = 100, [5] = 100, [6] = 300, [7] = 100 } -- per school
    Mock.group, Mock.raid, Mock.near = nil, false, {}  -- the summon queue: party or raid, and who is in range
    Mock.groupSize = nil -- the group's size when it is not simply everyone in Mock.group (members still loading)
    Mock.playerName, Mock.playerClass = "Ada Lovelace", "WARLOCK"
    Mock.sent = {}
    Mock.itemNames = {}
    Mock.unusable = {}  -- spell ID -> true when the spell lacks a reagent or mana (C_Spell.IsSpellUsable says no)
    Mock.cooldowns = {} -- spell ID -> seconds of cooldown running
    Mock.book = nil     -- the spellbook as { {name, id}, ... }; nil leaves the spellbook functions out
    Mock.shift, Mock.mouseOver = false, nil
    Mock.secrets = true -- in combat, some values come back secret (see Mock.Secret)
    Mock.UseModernApi()
end

---------------------------------------------------------------------------
-- Spells, auras and the pet (the rows read these)
---------------------------------------------------------------------------
function UnitExists(unit)
    if unit == "target" then return Mock.targetName ~= nil end
    return unit == "pet" and Mock.pet ~= nil
end
function UnitIsFriend(_, unit) if unit == "target" then return Mock.targetName ~= nil and Mock.targetFriendly end end
function UnitIsDeadOrGhost(unit) if unit == "target" then return Mock.targetDead end return false end
-- Like WoW Forever: the current health and mana are secret in and out of combat; the player's maximum can be read.
local function vital(v) if Mock.secrets then return Mock.Secret(v) end return v end
function UnitHealth(unit) if unit == "player" then return vital(Mock.health[1]) end end
function UnitHealthMax(unit) if unit == "player" then return Mock.health[2] end end
function UnitPower(unit, kind) if unit == "player" and kind == 0 then return vital(Mock.mana[1]) end end
function UnitPowerMax(unit, kind) if unit == "player" and kind == 0 then return Mock.mana[2] end end
function GetSpellBonusDamage(school) return Mock.Maybe(Mock.spellPower[school] or 0) end
function UnitCreatureFamily(unit) if unit == "pet" then return Mock.Maybe(Mock.pet) end end

-- The game functions the addon reads through Shardkeeper's Compat layer come in shapes. WoW Forever has
-- the namespaced one (C_Spell and friends) and lacks GetSpellInfo; an older client has the global one.
-- Every test starts with the modern shape (Mock.Reset); a test can switch.
local function clearApi()
    IsSpellKnown, IsPlayerSpell, GetSpellInfo, GetSpellTexture, UnitBuff = nil, nil, nil, nil, nil
    C_Spell, C_SpellBook, C_UnitAuras, C_Item = nil, nil, nil, nil
end

function Mock.UseModernApi()
    clearApi()
    C_Spell = {
        -- By ID, or by name (as the game allows for spells the character knows).
        GetSpellInfo = function(id)
            if type(id) == "string" then
                for sid, n in pairs(Mock.spells) do
                    if n == id then return { name = n, spellID = sid } end
                end
                return nil
            end
            local name = Mock.spells[id]
            if name then return { name = name, spellID = id } end
        end,
        IsSpellUsable = function(id) return Mock.Maybe(not Mock.unusable[id]) end,
        GetSpellCooldown = function(id)
            local cd = Mock.cooldowns[id]
            return { startTime = Mock.Maybe(cd and 1 or 0), duration = Mock.Maybe(cd or 0), isEnabled = true }
        end,
        GetSpellTexture = function(id) return "spell-" .. tostring(id) end,
    }
    C_SpellBook = { IsSpellKnown = function(id) return Mock.spells[id] ~= nil end }
    -- The spellbook, as one skill line, only when a test sets Mock.book.
    C_SpellBook.GetNumSpellBookSkillLines = function() return Mock.book and 1 or 0 end
    C_SpellBook.GetSpellBookSkillLineInfo = function()
        return { name = "Warlock", itemIndexOffset = 0, numSpellBookItems = Mock.book and #Mock.book or 0 }
    end
    C_SpellBook.GetSpellBookItemInfo = function(i)
        local e = Mock.book and Mock.book[i]
        if e then return { name = e[1], spellID = e[2] } end
    end
    C_UnitAuras = {
        -- Like WoW Forever: refused outright in combat, not handed out as a secret.
        GetAuraDataByIndex = function(unit, i)
            if Mock.inCombat and Mock.secrets then
                error("GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted by 'Shardkeeper'")
            end
            local name = unit == "player" and Mock.auras[i]
            if name then return { name = Mock.Maybe(name) } end
        end,
    }
    C_Item = {
        GetItemNameByID = function(id) return Mock.itemNames[id] end,
    }
end

function Mock.UseOldApi()
    clearApi()
    IsSpellKnown = function(id) return Mock.spells[id] ~= nil end
    GetSpellInfo = function(id) return Mock.spells[id] end
    GetSpellTexture = function(id) return "spell-" .. tostring(id) end
    UnitBuff = function(unit, i) if unit == "player" then return Mock.auras[i] end end
end

-- A client with none of the spell, buff or item functions.
function Mock.UseBareApi()
    clearApi()
end

Mock.UseModernApi()

-- Timers run by Mock.Flush(seconds): every timer due within that time, in order.
C_Timer = {
    After = function(delay, fn)
        Mock.timers[#Mock.timers + 1] = { due = Mock.now + (delay or 0), fn = fn }
    end,
}

function Mock.Flush(seconds)
    local limit = Mock.now + (seconds or 0)
    for _ = 1, 1000 do
        local best, bi
        for i, t in ipairs(Mock.timers) do
            if t.due <= limit and (not best or t.due < best.due) then best, bi = t, i end
        end
        if not best then break end
        table.remove(Mock.timers, bi)
        if best.due > Mock.now then Mock.now = best.due end
        best.fn()
    end
    if Mock.now < limit then Mock.now = limit end
end

-- Whether the game lets this pick-up through (see Mock.pickupLimit).
local function pickupAllowed()
    if Mock.pickupLimit and Mock.pickups >= Mock.pickupLimit then return false end
    Mock.pickups = Mock.pickups + 1
    return true
end

C_Container = {
    GetContainerNumSlots = function(bag)
        local b = Mock.bags[bag]
        return b and b.numSlots or 0
    end,
    GetContainerNumFreeSlots = function(bag)
        local b = Mock.bags[bag]
        if not b then return 0, 0 end
        local used = 0
        for _ in pairs(b.items) do used = used + 1 end
        return b.numSlots - used, b.family
    end,
    GetContainerItemInfo = function(bag, slot)
        local b = Mock.bags[bag]
        local it = b and b.items[slot]
        if not it then return nil end
        return { itemID = it.itemID, stackCount = it.stackCount, hyperlink = it.hyperlink }
    end,
    -- Picks up a whole stack onto the cursor (only when the cursor is empty).
    PickupContainerItem = function(bag, slot)
        local b = Mock.bags[bag]
        local it = b and b.items[slot]
        if not it or Mock.cursor or not pickupAllowed() then return end
        Mock.cursor = { itemID = it.itemID, count = it.stackCount }
        b.items[slot] = nil
    end,
    -- Splits n items off a stack onto the cursor (only when the cursor is empty).
    SplitContainerItem = function(bag, slot, n)
        local b = Mock.bags[bag]
        local it = b and b.items[slot]
        if not it or Mock.cursor or n <= 0 or n > it.stackCount or not pickupAllowed() then return end
        Mock.cursor = { itemID = it.itemID, count = n }
        if n == it.stackCount then
            b.items[slot] = nil
        else
            it.stackCount = it.stackCount - n
        end
    end,
}

function GetCursorInfo()
    if Mock.cursor then return "item", Mock.cursor.itemID end
    return nil
end

function ClearCursor() Mock.cursor = nil end

function DeleteCursorItem()
    if Mock.cursor then
        Mock.deleted = Mock.deleted + Mock.cursor.count
        Mock.cursor = nil
    end
end

function InCombatLockdown() return Mock.inCombat end
