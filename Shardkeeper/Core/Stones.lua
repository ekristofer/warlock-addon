-- The warlock stones the gem can track: the items the bags hold for each one, and the spell that creates it.
-- No frames here: the gem (UI/Gem.lua) and the tests call these.

local ADDON, ns = ...
local SK = ns.SK
local Compat = SK.Compat
local Stones = {}
SK.Stones = Stones

-- GUESSED: the item IDs for each stone (the ranks the bags can hold) and the create spell IDs. Only the
-- Healthstone's ID (5512) and the create spells already on the rows are used elsewhere. None are checked in
-- WoW Forever yet; a wrong item ID only means that stone is not counted, and the create spell is matched by its name.
Stones.LIST = {
    { key = "healthstone", title = "Healthstone",
      items = { 5512, 5511, 5509, 9421, 19004 },
      create = { id = 6201, name = "Create Healthstone" } },
    { key = "soulstone", title = "Soulstone",
      items = { 5232, 5233, 5234, 5235, 16895, 16896, 22116 },
      create = { id = 693, name = "Create Soulstone" } },
    { key = "spellstone", title = "Spellstone",
      items = { 41196, 41197 },
      create = { id = 2362, name = "Create Spellstone" } },
    { key = "firestone", title = "Firestone",
      items = { 1254, 13699, 13700, 13701, 13702 },
      create = { id = 6366, name = "Create Firestone" } },
}
Stones.DEFAULT = "soulstone"

local byKey = {}
for _, s in ipairs(Stones.LIST) do
    byKey[s.key] = s
    s.itemSet = {}
    for _, id in ipairs(s.items) do s.itemSet[id] = true end
end

-- The stone with this key ("healthstone", ...), or nil.
function Stones.Get(key)
    return byKey[key]
end

-- The key of the stone the gem tracks. The saved choice when it is a known stone, else the default.
function Stones.Choice()
    local key = SK.db and SK.db.gemStone
    if key and byKey[key] then return key end
    return Stones.DEFAULT
end

-- Counts how many of this stone are in the backpack and bags.
function Stones.Count(key, api)
    local stone = byKey[key]
    if not stone then return 0 end
    api = api or C_Container
    local count = 0
    for _, bag in ipairs(SK.Shards.Bags()) do
        for slot = 1, api.GetContainerNumSlots(bag) or 0 do
            local info = api.GetContainerItemInfo(bag, slot)
            if info and stone.itemSet[info.itemID] then
                count = count + (info.stackCount or 1)
            end
        end
    end
    return count
end

-- The name of the spell that creates this stone, when this character knows it (and the game's name for
-- it matches). Nil otherwise, so the gem's click does nothing.
function Stones.CreateName(stone)
    if not stone then return nil end
    local c = stone.create
    if Compat.IsSpellKnown(c.id) and Compat.SpellName(c.id) == c.name then return c.name end
    return nil
end

-- The keys, for messages: "healthstone, soulstone, spellstone, firestone".
function Stones.KeyList()
    local keys = {}
    for i, s in ipairs(Stones.LIST) do keys[i] = s.key end
    return table.concat(keys, ", ")
end
