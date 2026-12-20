-- One place that knows which game functions this client has. WoW Forever has the newer namespaced
-- functions (C_Spell, C_SpellBook, C_UnitAuras, C_Item) and lacks some old globals such as GetSpellInfo.
-- Each call looks for the new function first, then the old one, and gives nil, false or 0 when neither is
-- there, so a missing function never raises an error. The lookup happens on every call, not once at load.

local ADDON, ns = ...
local SK = ns.SK
local Compat = {}
SK.Compat = Compat

-- The game's name for a spell ID, or nil when the game has no such spell.
function Compat.SpellName(id)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(id)
        return type(info) == "table" and info.name or nil
    end
    if GetSpellInfo then return (GetSpellInfo(id)) end
    return nil
end

function Compat.SpellTexture(id)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    if GetSpellTexture then return GetSpellTexture(id) end
    return nil
end

-- Whether the character knows the spell. False when this client has no way to ask.
function Compat.IsSpellKnown(id)
    if IsSpellKnown then return IsSpellKnown(id) and true or false end
    if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(id) and true or false end
    if IsPlayerSpell then return IsPlayerSpell(id) and true or false end
    return false
end

-- True or false when the player has a buff with this name; nil when this client has no way to look.
function Compat.HasBuff(name)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
            if not aura then return false end
            if aura.name == name then return true end
        end
        return false
    end
    if UnitBuff then
        for i = 1, 40 do
            local n = UnitBuff("player", i)
            if not n then return false end
            if n == name then return true end
        end
        return false
    end
    return nil
end

function Compat.ItemCount(id)
    if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id) or 0 end
    if GetItemCount then return GetItemCount(id) or 0 end
    return 0
end

-- The creature family of the active pet, or nil.
function Compat.PetFamily()
    if UnitExists and UnitExists("pet") and UnitCreatureFamily then return UnitCreatureFamily("pet") end
    return nil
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
        "spell known: " .. pick(IsSpellKnown, "IsSpellKnown", C_SpellBook and C_SpellBook.IsSpellKnown,
            "C_SpellBook.IsSpellKnown", IsPlayerSpell, "IsPlayerSpell"),
        "buffs: " .. pick(C_UnitAuras and C_UnitAuras.GetAuraDataByIndex, "C_UnitAuras.GetAuraDataByIndex",
            UnitBuff, "UnitBuff"),
        "item counts: " .. pick(C_Item and C_Item.GetItemCount, "C_Item.GetItemCount", GetItemCount, "GetItemCount"),
    }
end
