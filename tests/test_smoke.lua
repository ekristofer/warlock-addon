-- The addon loads, the saved settings get their defaults and the orb is built at login.

test("the addon loads and builds the orb at login", function()
    check(SK.orb, "orb exists")
    check(SK.orb:IsShown(), "shown by default")
    eq(SK.orb.delete:IsShown(), false, "no delete button with no shards")
end)

test("saved settings get their defaults", function()
    eq(ShardkeeperCharDB.limit, SK.DEFAULTS.limit)
    eq(ShardkeeperCharDB.shown, true)
    eq(SK.DEFAULTS.limit, 10, "default limit")
end)

test("the orb starts in the centre of the screen", function()
    local point = SK.orb:GetPoint(1)
    eq(point, "CENTER")
end)

test("the slash command is registered", function()
    check(type(SlashCmdList.SHARDKEEPER) == "function", "handler")
    eq(SLASH_SHARDKEEPER1, "/sk")
end)

test("the TOC names the icon and the compartment function, and the icon file ships", function()
    local toc = io.open("Shardkeeper/Shardkeeper.toc"):read("a")
    check(toc:find("## IconTexture: Interface\\AddOns\\Shardkeeper\\Media\\Icon", 1, true), "IconTexture")
    check(toc:find("## AddonCompartmentFunc: Shardkeeper_OnAddonCompartmentClick", 1, true), "compartment")
    check(type(Shardkeeper_OnAddonCompartmentClick) == "function", "the function exists")
    local f = io.open("Shardkeeper/Media/Icon.blp", "rb")
    check(f ~= nil, "Media/Icon.blp is there")
    if f then f:close() end
end)
