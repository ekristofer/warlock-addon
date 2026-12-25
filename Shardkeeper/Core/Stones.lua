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
-- The items are written by rank, lowest first: Minor, Lesser, (no word), Greater, Major, Master.
local CREATE = SK.Spells.CREATE
Stones.LIST = {
    { key = "healthstone", title = "Healthstone",
      items = { { 5512, 19004, 19005 }, { 5511, 19006, 19007 }, { 5509, 19008, 19009 }, { 5510, 19010, 19011 },
                { 9421, 19012, 19013 }, { 22103, 22104, 22105 } },
      create = CREATE.healthstone },
    { key = "soulstone", title = "Soulstone",
      items = { { 5232 }, { 16892 }, { 16893 }, { 16895 }, { 16896 }, { 22116 } },
      create = CREATE.soulstone },
    { key = "spellstone", title = "Spellstone",
      items = { {}, {}, { 5522 }, { 13602 }, { 13603 }, { 22646 } },
      create = CREATE.spellstone },
    { key = "firestone", title = "Firestone",
      items = { {}, { 1254 }, { 13699 }, { 13700 }, { 13701 }, { 22128 } },
      create = CREATE.firestone },
}
Stones.DEFAULT = "soulstone"

local byKey = {}
for _, s in ipairs(Stones.LIST) do
    byKey[s.key] = s
    s.itemRank = {} -- item ID -> rank; an improved stone (from a talent) counts a little over the plain one
    for rank, ids in ipairs(s.items) do
        for i, id in ipairs(ids) do s.itemRank[id] = rank + (i - 1) / 10 end
    end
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
    if stone.itemRank[itemID] then return true end
    local name = SK.Compat.ItemName(itemID)
    if not name then return false end
    return name == stone.title or name:sub(-(#stone.title + 1)) == " " .. stone.title
end

-- Counts all the stones in one go: stone key -> { count, id }, id being the item of the highest rank found.
local function tally(api)
    local result, unnamed = {}, false
    for _, s in ipairs(Stones.LIST) do result[s.key] = { count = 0 } end
    SK.Shards.Walk(function(_, _, info, id)
        if not id then return end
        for _, stone in ipairs(Stones.LIST) do
            if Stones.Is(stone, id) then
                local n = info.stackCount
                if SK.Compat.Secret(n) or not n then n = 1 end
                local t = result[stone.key]
                t.count = t.count + n
                local rank = stone.itemRank[id] or SK.Compat.Rank(SK.Compat.ItemName(id))
                if not t.id or rank > t.rank then t.id, t.rank = id, rank end
                return
            end
        end
        if not SK.Compat.ItemName(id) then unnamed = true end
    end, api)
    return result, unnamed
end

-- How many of this stone are in the bags, and the item ID of the best one (for the buttons and the gem to use). The
-- count is kept with the bags as last read, so asking again costs nothing until they change; not while an item's name
-- is still loading, since it may turn out to be a stone.
function Stones.Find(key, api)
    if not byKey[key] then return 0, nil end
    local t
    if api then
        t = tally(api)
    else
        local bags = SK.Shards.Snapshot()
        t = bags.stones
        if not t then
            local unnamed
            t, unnamed = tally()
            if not unnamed then bags.stones = t end
        end
    end
    return t[key].count, t[key].id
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
