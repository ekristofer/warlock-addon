-- The warlock stones the gem can track: the items the bags hold for each one, and the spell that creates it.
-- No frames here: the gem (UI/Gem.lua) and the tests call these.

local ADDON, ns = ...
local SK = ns.SK
local Compat = SK.Compat
local Stones = {}
SK.Stones = Stones

-- GUESSED: the item IDs for each stone (every rank, and the improved ones from talents) and the create spells, one
-- per rank and highest rank first (in Core/Spells.lua), so the gem and the Healthstone button cast the best rank this character knows.
-- None are checked in WoW Forever yet (the soul shard's ID turned out different there), so a stone is also
-- recognised by its name: the item's name is the stone's title or ends with it ("Major Healthstone"). A wrong
-- create spell ID only hides that rank; the game's name for it is checked, with or without "(Major)" at the end.
local CREATE = SK.Spells.CREATE
Stones.LIST = {
    { key = "healthstone", title = "Healthstone",
      items = { 5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013,
                22103, 22104, 22105 },
      create = CREATE.healthstone },
    { key = "soulstone", title = "Soulstone",
      items = { 5232, 16892, 16893, 16895, 16896, 22116 },
      create = CREATE.soulstone },
    { key = "spellstone", title = "Spellstone",
      items = { 5522, 13602, 13603, 22646 },
      create = CREATE.spellstone },
    { key = "firestone", title = "Firestone",
      items = { 1254, 13699, 13700, 13701, 22128 },
      create = CREATE.firestone },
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

-- Whether an item is this stone: one of its listed IDs, or an item whose name is the stone's title or ends with it.
function Stones.Is(stone, itemID)
    if not stone or not itemID then return false end
    if stone.itemSet[itemID] then return true end
    local name = SK.Compat.ItemName(itemID)
    if not name then return false end
    return name == stone.title or name:sub(-(#stone.title + 1)) == " " .. stone.title
end

-- How many of this stone are in the bags, and the item ID of one of them (for the Healthstone button to use).
function Stones.Find(key, api)
    local stone = byKey[key]
    if not stone then return 0, nil end
    local count, found = 0, nil
    SK.Shards.Walk(function(_, _, info, id)
        if Stones.Is(stone, id) then
            local n = info.stackCount
            if SK.Compat.Secret(n) or not n then n = 1 end
            count = count + n
            found = found or id
        end
    end, api)
    return count, found
end

-- Counts how many of this stone are in the backpack and bags.
function Stones.Count(key, api)
    return (Stones.Find(key, api))
end

-- The game's name for the best rank of the spell that creates this stone, when this character knows one. Nil
-- otherwise, so the gem's click does nothing.
function Stones.CreateName(stone)
    if not stone then return nil end
    local _, name = Compat.Resolve(stone.create)
    return name
end

-- The keys, for messages: "healthstone, soulstone, spellstone, firestone".
function Stones.KeyList()
    local keys = {}
    for i, s in ipairs(Stones.LIST) do keys[i] = s.key end
    return table.concat(keys, ", ")
end
