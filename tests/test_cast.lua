-- What a click on a spell button is set up to do. On WoW Forever the standard SecureActionButtonTemplate
-- buttons did not cast, so the rows use SecureUnitButtonTemplate with numbered click attributes (type1,
-- spell1 for the left click, type2, spell2 for the right click) next to the plain ones.

local function known(list)
    for id, name in pairs(list) do Mock.spells[id] = name end
    Mock.Fire("SPELLS_CHANGED")
end

local function button(key, spellId)
    for _, rf in ipairs(SK.Rows.rows) do
        if rf.key == key then
            for _, b in ipairs(rf.buttons) do
                for _, v in ipairs(b.item.variants) do
                    if v.id == spellId then return b end
                end
            end
        end
    end
    error("no button for spell " .. spellId .. " in row " .. key)
end

test("every spell button is a SecureUnitButtonTemplate button", function()
    eq(SK.Rows.TEMPLATE, "SecureUnitButtonTemplate")
    local count = 0
    for _, rf in ipairs(SK.Rows.rows) do
        for _, b in ipairs(rf.buttons) do
            eq(b.template, "SecureUnitButtonTemplate", b.name)
            count = count + 1
        end
    end
    check(count > 0, "there are buttons")
end)

test("the category buttons stay ordinary buttons", function()
    for _, rf in ipairs(SK.Rows.rows) do
        check(not tostring(rf.cat.template):find("Secure"), rf.key .. " is not a secure button")
        check(rf.cat.scripts.OnClick ~= nil, rf.key .. " folds on click")
    end
end)

test("a spell is set on the left click, numbered and plain", function()
    known({ [688] = "Summon Imp" })
    local b = button("demons", 688)
    eq(b:GetAttribute("type1"), "spell")
    eq(b:GetAttribute("spell1"), "Summon Imp")
    eq(b:GetAttribute("helpbutton1"), "spell1", "a friendly target uses the same spell")
    eq(b:GetAttribute("type"), "spell", "plain form kept")
    eq(b:GetAttribute("spell"), "Summon Imp", "plain form kept")
    eq(b:GetAttribute("item1"), nil, "no item on a spell button")
end)

test("a demon button casts Fel Domination on the right click, numbered", function()
    known({ [688] = "Summon Imp", [18708] = "Fel Domination" })
    local b = button("demons", 688)
    eq(b:GetAttribute("type2"), "spell")
    eq(b:GetAttribute("spell2"), "Fel Domination")
end)

test("a buff button has no right-click action", function()
    known({ [28176] = "Fel Armor" })
    local b = button("buffs", 28176)
    eq(b:GetAttribute("type1"), "spell")
    eq(b:GetAttribute("type2"), "none", "with no type of its own a right click would use the plain one and cast too")
    eq(b:GetAttribute("spell2"), nil)
end)

test("the Healthstone is an item on the left click, and the spell attributes are cleared", function()
    known({ [6201] = "Create Healthstone" })
    local b = button("stones", 6201)
    eq(b:GetAttribute("type1"), "spell")
    eq(b:GetAttribute("spell1"), "Create Healthstone")

    T.Healthstones(3)
    T.Bags()
    eq(b:GetAttribute("type1"), "item")
    eq(b:GetAttribute("item1"), "item:5512", "the stone is used by its item ID")
    eq(b:GetAttribute("type"), "item", "plain form follows")
    eq(b:GetAttribute("item"), "item:5512")
    eq(b:GetAttribute("spell1"), nil, "the spell is cleared")
    eq(b:GetAttribute("spell"), nil, "the plain spell is cleared")
    eq(b:GetAttribute("helpbutton1"), nil, "no help button for an item")

    T.Healthstones(0)
    T.Bags()
    eq(b:GetAttribute("type1"), "spell", "back to making one")
    eq(b:GetAttribute("item1"), nil, "the item is cleared")
end)

test("a click setup change in combat touches no secure frame and lands after combat", function()
    known({ [6201] = "Create Healthstone" })
    local b = button("stones", 6201)
    Mock.inCombat = true
    T.Healthstones(2)
    T.Bags()
    eq(b:GetAttribute("type1"), "spell", "unchanged in combat")
    eq(Mock.protectedWrites, 0)
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(b:GetAttribute("type1"), "item", "changed after combat")
    eq(b:GetAttribute("item1"), "item:5512")
end)
