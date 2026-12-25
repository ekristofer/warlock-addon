-- One place that knows which game functions this client has. WoW Forever has the newer namespaced
-- functions (C_Spell, C_SpellBook, C_UnitAuras, C_Item) and lacks some old globals such as GetSpellInfo.
-- Each call looks for the new function first, then the old one, and gives nil, false or 0 when neither is
-- there, so a missing function never raises an error. The lookup happens on every call, not once at load.

local ADDON, ns = ...
local SK = ns.SK
local Compat = {}
SK.Compat = Compat

-- Secret values. In combat this client hands addons some values as "secret" (a cooldown's start, a buff's name, a
-- cast's spell ID): they can be shown by the game's own widgets, but comparing them, doing arithmetic on them or
-- testing them raises "attempt to compare ... (a secret number value, while execution tainted by 'Shardkeeper')"
-- (Kristofer's error, 1.0.0-beta2, 58 times in one fight). Every value that may be secret is checked with this before
-- it is used; a secret one is treated as "can't tell" and the last known state is kept.
function Compat.Secret(v)
    return issecretvalue ~= nil and issecretvalue(v) == true
end
local Secret = Compat.Secret

-- The game's name for a spell ID, or nil when the game has no such spell.
function Compat.SpellName(id)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(id)
        if Secret(info) or type(info) ~= "table" or Secret(info.name) then return nil end
        return info.name
    end
    if GetSpellInfo then return (GetSpellInfo(id)) end
    return nil
end

function Compat.SpellTexture(id)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    if GetSpellTexture then return GetSpellTexture(id) end
    return nil
end

-- Whether the character knows the spell. The namespaced function is asked first; when it says no (or is missing)
-- the older ones are asked too, so a client where one of them is incomplete still finds the spell. False when this
-- client has no way to ask.
function Compat.IsSpellKnown(id)
    -- Each answer is checked for a hidden (secret) value before it is tested; a hidden answer counts as "no".
    local function yes(v) return not Secret(v) and v == true end
    if C_SpellBook and C_SpellBook.IsSpellKnown and yes(C_SpellBook.IsSpellKnown(id)) then return true end
    if IsSpellKnown and yes(IsSpellKnown(id)) then return true end
    if IsPlayerSpell and yes(IsPlayerSpell(id)) then return true end
    return false
end

-- A spell name without a rank or quality in brackets at the end: "Create Healthstone (Major)" and
-- "Shadow Ward (Rank 3)" become "Create Healthstone" and "Shadow Ward". Older clients name the stone spells this way.
function Compat.BaseName(name)
    if type(name) ~= "string" then return nil end
    return (name:gsub("%s*%b()%s*$", ""))
end

-- The game's name for a listed spell { id, name } when the character knows it and the game's name matches the list
-- (with or without a rank in brackets). Nil otherwise. The rows, the gem and the stones all check spells this way.
function Compat.KnownName(v)
    if not v or not Compat.IsSpellKnown(v.id) then return nil end
    local name = Compat.SpellName(v.id)
    if name and (name == v.name or Compat.BaseName(name) == v.name) then return name end
    return nil
end

-- The rank in a name or a spellbook line, as a number to compare: "Shadow Ward (Rank 3)" is 3, and the stones go
-- Minor, Lesser, (no word), Greater, Major, Master.
local QUALITY = { minor = 1, lesser = 2, greater = 4, major = 5, master = 6 }
function Compat.Rank(text)
    if type(text) ~= "string" then return 3 end
    local n = text:match("%d+")
    if n then return tonumber(n) end
    for word in text:lower():gmatch("%a+") do
        if QUALITY[word] then return QUALITY[word] end
    end
    return 3
end

-- The spells in the character's spellbook, as { name, id, sub }, sub being the rank line under the name when the client
-- keeps it apart, read with whichever spellbook functions this client has.
-- Empty when it has none. Read once and kept until the spells change (Compat.ForgetSpellBook, on SPELLS_CHANGED).
local book
function Compat.ForgetSpellBook()
    book = nil
end

function Compat.SpellBook()
    if book then return book end
    local list = {}
    book = list
    local function add(name, id, sub)
        if Secret(name) or Secret(id) then return end
        if Secret(sub) or sub == "" then sub = nil end
        if name and id then list[#list + 1] = { name = name, id = id, sub = sub } end
    end
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo
        and C_SpellBook.GetSpellBookItemInfo then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        for line = 1, C_SpellBook.GetNumSpellBookSkillLines() or 0 do
            local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
            if info then
                local first = (info.itemIndexOffset or 0) + 1
                for i = first, first + (info.numSpellBookItems or 0) - 1 do
                    local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
                    if type(item) == "table" then add(item.name, item.spellID or item.actionID, item.subName) end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo then
        for tab = 1, GetNumSpellTabs() or 0 do
            local _, _, offset, count = GetSpellTabInfo(tab)
            for i = (offset or 0) + 1, (offset or 0) + (count or 0) do
                local name, id, sub
                if GetSpellBookItemName then name, sub = GetSpellBookItemName(i, "spell") end
                if GetSpellBookItemInfo then
                    local _, sid = GetSpellBookItemInfo(i, "spell")
                    id = sid
                end
                add(name, id, sub)
            end
        end
    end
    return list
end

-- The ID of a known spell with this name (or this name plus a rank in brackets), found by the name alone: the game's
-- lookup by name first, then the highest rank in the spellbook. For spells whose IDs on this client are not in our lists (WoW Forever has
-- some the old lists lack). Nil when the character does not have it.
function Compat.SpellIdByName(name)
    if not name then return nil end
    local id
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(name)
        id = (not Secret(info) and type(info) == "table") and info.spellID or nil
    elseif GetSpellInfo then
        id = select(7, GetSpellInfo(name))
    end
    if Secret(id) then id = nil end
    if id and Compat.IsSpellKnown(id) then return id end
    local best, bestRank
    for _, s in ipairs(Compat.SpellBook()) do
        if (s.name == name or Compat.BaseName(s.name) == name) and Compat.IsSpellKnown(s.id) then
            -- with equal or no ranks the later line wins: the spellbook lists the ranks upwards
            local rank = Compat.Rank(s.sub or s.name:match("%b()%s*$"))
            if not best or rank >= bestRank then best, bestRank = s.id, rank end
        end
    end
    return best
end

-- The first variant in the list that KnownName accepts, and the game's name for it. Lists are written highest rank
-- first, so the best known rank wins. When no listed ID is known, each name in the list is looked up by name
-- (SpellIdByName), so a spell this client files under another ID still gets its button; the variant returned then
-- carries the ID the game gave and byName = true.
function Compat.Resolve(variants)
    for _, v in ipairs(variants or {}) do
        local name = Compat.KnownName(v)
        if name then return v, name end
    end
    local tried = {}
    for _, v in ipairs(variants or {}) do
        if not tried[v.name] then
            tried[v.name] = true
            local id = Compat.SpellIdByName(v.name)
            if id then
                local found = { id = id, name = v.name, byName = true }
                local name = Compat.KnownName(found)
                if name then return found, name end
            end
        end
    end
    return nil
end

-- Why a listed spell is shown or not, for /sk rows: "ok", "not known" or what the game calls it instead.
function Compat.SpellState(v)
    if not Compat.IsSpellKnown(v.id) then return "not known" end
    if Compat.KnownName(v) then return "ok" end
    local name = Compat.SpellName(v.id)
    return "the game calls it " .. (name and ("'" .. name .. "'") or "nothing")
end

-- Whether a spell can be cast now: false when it lacks a reagent or mana, or is on a cooldown longer than the global
-- one. True when this client has no way to ask, so nothing is dimmed by mistake. Nil when the answer is secret (in
-- combat): the caller keeps what it showed before.
function Compat.IsUsable(id)
    local usable
    if C_Spell and C_Spell.IsSpellUsable then
        usable = C_Spell.IsSpellUsable(id)
    elseif IsUsableSpell then
        usable = IsUsableSpell(id)
    else
        usable = true
    end
    if Secret(usable) then return nil end
    if not usable then return false end
    local start, duration
    if C_Spell and C_Spell.GetSpellCooldown then
        local cd = C_Spell.GetSpellCooldown(id)
        if Secret(cd) then return nil end
        if type(cd) == "table" then start, duration = cd.startTime, cd.duration end
    elseif GetSpellCooldown then
        start, duration = GetSpellCooldown(id)
    end
    if Secret(start) or Secret(duration) then return nil end
    if start and duration and start > 0 and duration > 1.5 then return false end
    return true
end

-- The game's name for an item, or nil while the client has not loaded it.
local itemNames = {}
function Compat.ItemName(id)
    if not id then return nil end
    if itemNames[id] then return itemNames[id] end
    local name
    if C_Item and C_Item.GetItemNameByID then name = C_Item.GetItemNameByID(id) end
    if Secret(name) then return nil end
    if not name and GetItemInfo then name = GetItemInfo(id) end
    if Secret(name) then return nil end
    if name then itemNames[id] = name end
    return name
end

-- True or false when the player has a buff with this name; nil when this client has no way to look.
-- In combat WoW Forever refuses aura lookups from an addon outright ("Auras cannot be accessed when secret while
-- tainted", Kristofer, 1.0.0-beta4), so nothing is asked then: nil, "secret", and the caller keeps what it showed.
-- The pcall is a second guard in case the game starts refusing outside combat too.
function Compat.HasBuff(name)
    if InCombatLockdown and InCombatLockdown() then return nil, "secret" end
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok then return nil, "secret" end
            if Secret(aura) then return nil, "secret" end
            if not aura then return false end
            if Secret(aura.name) then return nil, "secret" end
            if aura.name == name then return true end
        end
        return false
    end
    if UnitBuff then
        for i = 1, 40 do
            local n = UnitBuff("player", i)
            if Secret(n) then return nil, "secret" end
            if not n then return false end
            if n == name then return true end
        end
        return false
    end
    return nil
end

-- The player's health or mana as current, most, hidden, or nil when this client has no way to ask. kind is "health"
-- or "mana". WoW Forever makes the current value secret, out of combat too, so when hidden is true the two may only
-- be handed to the game's own widgets (StatusBar, text): never compare them, calculate with them or test them.
function Compat.Vital(kind)
    local cur, max
    if kind == "health" then
        if not (UnitHealth and UnitHealthMax) then return nil end
        cur, max = UnitHealth("player"), UnitHealthMax("player")
    else
        if not (UnitPower and UnitPowerMax) then return nil end
        cur, max = UnitPower("player", 0), UnitPowerMax("player", 0) -- 0: mana
    end
    if Secret(cur) or Secret(max) then return cur, max, true end
    if type(cur) ~= "number" or type(max) ~= "number" then return nil end
    return cur, max, false
end

-- Spell damage bonus ("spell power") for a school: 2 holy, 3 fire, 4 nature, 5 frost, 6 shadow, 7 arcane. With no
-- school, the general bonus: the lowest of those six, the part every school gets. nil, "secret" when hidden; nil when
-- this client has no GetSpellBonusDamage.
function Compat.SpellPower(school)
    if not GetSpellBonusDamage then return nil end
    if school then
        local v = GetSpellBonusDamage(school)
        if Secret(v) then return nil, "secret" end
        return type(v) == "number" and v or nil
    end
    local low
    for s = 2, 7 do
        local v, why = Compat.SpellPower(s)
        if why then return nil, why end
        if v and (not low or v < low) then low = v end
    end
    return low
end

-- The creature family of the active pet, or nil.
-- The second result is "secret" when the game hides the answer in combat; the caller keeps what it showed.
function Compat.PetFamily()
    if not (UnitExists and UnitCreatureFamily) then return nil end
    local exists = UnitExists("pet")
    if Secret(exists) then return nil, "secret" end
    if not exists then return nil end
    local family = UnitCreatureFamily("pet")
    if Secret(family) then return nil, "secret" end
    return family
end

-- Which function each lookup uses on this client, as lines for /sk rows.
function Compat.Report()
    local function pick(...)
        local args = { ... }
        for i = 1, #args, 2 do
            if args[i] then return args[i + 1] end
        end
        return "MISSING"
    end
    return {
        "spell names: " .. pick(C_Spell and C_Spell.GetSpellInfo, "C_Spell.GetSpellInfo", GetSpellInfo, "GetSpellInfo"),
        "spell known: " .. pick(C_SpellBook and C_SpellBook.IsSpellKnown, "C_SpellBook.IsSpellKnown",
            IsSpellKnown, "IsSpellKnown", IsPlayerSpell, "IsPlayerSpell"),
        "usable and cooldown: " .. pick(C_Spell and C_Spell.IsSpellUsable, "C_Spell.IsSpellUsable", IsUsableSpell,
            "IsUsableSpell"),
        "buffs: " .. pick(C_UnitAuras and C_UnitAuras.GetAuraDataByIndex, "C_UnitAuras.GetAuraDataByIndex",
            UnitBuff, "UnitBuff"),
    }
end
