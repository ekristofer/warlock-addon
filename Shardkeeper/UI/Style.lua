-- The look of the addon, taken from the design boards (design/project/Main and SummonQueue): the colours and the
-- round shapes. Since 1.0 the shapes are small high-resolution textures shipped in Media/ (drawn smooth by
-- tools/make_art.py as BLP with mipmaps, so they stay clean when drawn small): white with soft edges, tinted with SetVertexColor and filtered smoothly when the game scales
-- them, so circles, the orb's ring and the symbols have clean edges at any UI scale. Buttons and panels are colour
-- textures with a border.
-- Nothing here touches secure frames' attributes, size or position, so it is safe next to the secure buttons.

local ADDON, ns = ...
local SK = ns.SK
local Style = {}
SK.Style = Style

Style.WHITE = "Interface\\Buttons\\WHITE8X8"
local MEDIA = "Interface\\AddOns\\Shardkeeper\\Media\\"
Style.ART = {
    circle = MEDIA .. "Circle",     -- a filled circle; also the mask that cuts spell icons round
    ring = MEDIA .. "Ring",         -- the orb's thin ring band
    ringHalf = MEDIA .. "RingHalf", -- its right half, turned to fill the ring (see UI/Orb.lua)
    core = MEDIA .. "Core",         -- the orb's purple core with the board's gradient, in its own colours
    glow = MEDIA .. "Glow",         -- a soft halo (armour missing, demon out)
    thin = MEDIA .. "Thin",         -- the inner gauge's thinner band (health, mana)
    thinHalf = MEDIA .. "ThinHalf", -- its right half, turned like the ring's
    tick = MEDIA .. "Tick",         -- a short rounded bar: the gaps between the ring's sections
    shield = MEDIA .. "Shield", horns = MEDIA .. "Horns", gem = MEDIA .. "Gem", star = MEDIA .. "Star", -- the board's symbols, and a star for Utility
}
Style.MASK = Style.ART.circle

-- The boards' typefaces (Media/Fonts, SIL Open Font License): Cinzel for the shard count, Inter for the small
-- capitals and the stone line. Text that can hold a character's name keeps the game's font.
Style.FONTS = {
    display = MEDIA .. "Fonts\\Cinzel-Bold.ttf",
    label = MEDIA .. "Fonts\\Inter-SemiBold.ttf",
}

-- Sets a shipped font; where the game won't take it (it was copied in without a restart), the game's own font at the
-- same size, so the text is never blank.
function Style.Font(fs, kind, size)
    if not fs.SetFont then return end
    local ok, set = pcall(fs.SetFont, fs, Style.FONTS[kind], size, "")
    if (not ok or set == false) and STANDARD_TEXT_FONT then fs:SetFont(STANDARD_TEXT_FONT, size, "") end
end

-- A thin dark edge just outside a round shape `size` across, centred on `on` (the frame when nil): it sets the
-- shape off from a busy game world.
function Style.Outline(frame, layer, sub, size, on)
    local t = Style.Disc(frame, layer, sub, size + 2, Style.C.ink, 0.85)
    t:SetPoint("CENTER", on or frame, "CENTER", 0, 0)
    return t
end

-- Colours from the boards, as { r, g, b } in 0..1.
local function hex(h)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 }
end
Style.hex = hex
Style.C = {
    ink      = hex("120c09"), -- dark rings and badges
    edge     = hex("1a1010"), -- the dark rim round the orb
    bronze   = hex("5a4636"), -- thin outer ring and quiet borders
    gold     = hex("e8c873"), -- titles, category buttons
    goldText = hex("fff4d6"),
    ringOn   = hex("b07cff"), -- orb ring, filled part
    ringOff  = hex("3a2a4d"), -- orb ring, empty part
    orbDark  = hex("140b20"),
    orbMid   = hex("2a1840"),
    orbLight = hex("5b3c8f"),
    orbText  = hex("f3eaff"),
    orbSub   = hex("c8b5e6"),
    muted    = hex("a89c8a"),
    dim      = hex("9c907f"), -- quiet second lines ("on yourself")
    text     = hex("e9e2d6"),
    redBg    = hex("6b1f1a"), -- Delete
    redEdge  = hex("ff8a7a"),
    redText  = hex("ffe1dc"),
    purpleBg = hex("3b2350"), -- Summon
    purpleEdge = hex("b07cff"),
    purpleText = hex("f3eaff"),
    link     = hex("c9a2ff"),
    panelEdge = hex("8a6a2e"), -- summon queue frame
    panelBg  = hex("15100c"),
    panelHead = hex("2c2016"),
    divider  = hex("2a2017"),
    health   = hex("6fd47f"), -- the inner gauge
    healthOff = hex("24402a"),
    mana     = hex("5aa6ff"),
    manaOff  = hex("1f2a4a"),
    gaugeOff = hex("2a2236"), -- the inner gauge's empty band
}
-- Category button fills (Main board: Buffs, Demons, Utility).
Style.CATEGORY = { buffs = hex("4a2f6b"), demons = hex("6b2f2f"), stones = hex("2f5a3a"), utility = hex("1f5a63") }

-- Sets a shipped texture with smooth (trilinear) filtering, so it stays clean when the game scales it.
function Style.Art(tex, kind)
    local path = Style.ART[kind] or kind
    local ok = pcall(tex.SetTexture, tex, path, "CLAMP", "CLAMP", "TRILINEAR")
    if not ok then tex:SetTexture(path) end
    if tex.SetSnapToPixelGrid then
        tex:SetSnapToPixelGrid(false)
        tex:SetTexelSnappingBias(0)
    end
    return tex
end

-- Tints a shipped (white) texture. t.colour keeps the colour for the tests and for reading back.
function Style.Paint(tex, c, alpha)
    local a = alpha or c[4] or 1
    tex:SetVertexColor(c[1], c[2], c[3], a)
    tex.colour = { c[1], c[2], c[3], a }
    return tex
end

-- Cuts a texture round with the shipped circle as its mask (the spell icons). A mask belongs to the frame the texture
-- is on and follows the texture's size.
function Style.Round(tex)
    local parent = tex:GetParent()
    if not (parent and parent.CreateMaskTexture and tex.AddMaskTexture) then return tex end
    local m = parent:CreateMaskTexture()
    m:SetTexture(Style.MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(tex)
    tex:AddMaskTexture(m)
    tex.mask = m
    return tex
end

-- A smooth round shape of the shipped art (a circle by default) in colour c. layer and sub say where it is drawn;
-- the caller anchors it. Sizes are whole pixels.
function Style.Disc(frame, layer, sub, size, c, alpha, kind)
    local t = frame:CreateTexture(nil, layer, nil, sub or 0)
    size = math.floor(size + 0.5)
    t:SetSize(size, size)
    Style.Art(t, kind or "circle")
    return Style.Paint(t, c, alpha)
end

-- A round hover highlight on a button: the circle, added softly, `size` across (the button's size when nil). Replaces
-- the game's square highlight.
function Style.RoundHighlight(b, size, alpha)
    if not b.SetHighlightTexture then return nil end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    Style.Art(hl, "circle")
    if size then
        hl:SetSize(size, size)
        hl:SetPoint("CENTER", b, "CENTER", 0, 0)
    else
        hl:SetAllPoints(b)
    end
    if hl.SetBlendMode then hl:SetBlendMode("ADD") end
    hl:SetVertexColor(1, 1, 1, alpha or 0.18)
    b:SetHighlightTexture(hl)
    b.roundHighlight = hl
    return hl
end

-- A rectangle: border colour all round, fill inside it, both plain textures on the frame.
function Style.Box(frame, border, fill, inset, fillAlpha)
    inset = inset or 1
    frame.border = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
    frame.border:SetAllPoints(frame)
    frame.border:SetColorTexture(border[1], border[2], border[3], border[4] or 1)
    frame.fill = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    frame.fill:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
    frame.fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
    frame.fill:SetColorTexture(fill[1], fill[2], fill[3], fillAlpha or fill[4] or 1)
end

-- Repaints a Style.Box (or a Style.Button) in new colours.
function Style.SetBox(frame, border, fill, fillAlpha)
    frame.border:SetColorTexture(border[1], border[2], border[3], border[4] or 1)
    frame.fill:SetColorTexture(fill[1], fill[2], fill[3], fillAlpha or fill[4] or 1)
end

-- A flat button with its own drawn border, fill and label (no game button template). look = { border, fill,
-- text, fillAlpha, inset, font }. SetText and GetText are the button's own, so no game font string is needed.
-- Hover lightens it with the game's own highlight, which needs no script.
function Style.Button(parent, name, w, h, look)
    local b = CreateFrame("Button", name, parent)
    b:SetSize(w, h)
    Style.Box(b, look.border, look.fill, look.inset or 1, look.fillAlpha)
    b.label = b:CreateFontString(nil, "OVERLAY", look.font or "GameFontNormalSmall")
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    local t = look.text
    b.label:SetTextColor(t[1], t[2], t[3], 1)
    b.look = look
    if b.SetHighlightTexture then
        b:SetHighlightTexture(Style.WHITE, "ADD")
        local hl = b.GetHighlightTexture and b:GetHighlightTexture()
        if hl and hl.SetAlpha then hl:SetAlpha(0.15) end
    end
    local nativeEnable = b.SetEnabled
    function b:SetText(s) self.text = s self.label:SetText(s or "") end
    function b:GetText() return self.text end
    function b:SetEnabled(on)
        nativeEnable(self, on)
        self.label:SetTextColor(t[1], t[2], t[3], on and 1 or 0.45)
        self.fill:SetAlpha(on and 1 or 0.6)
    end
    return b
end

-- The board's symbols (shield, horns, gem), drawn smooth in Media/ from its own SVG paths, `size` pixels across, in
-- colour c, centred on (x, y) from the frame's centre. One texture; recolour it with Style.Recolor.
function Style.Symbol(frame, kind, size, c, layer, sub, x, y)
    local t = frame:CreateTexture(nil, layer or "ARTWORK", nil, sub or 1)
    t:SetSize(size, size)
    t:SetPoint("CENTER", frame, "CENTER", x or 0, y or 0)
    Style.Art(t, kind)
    t.kind = kind
    return Style.Paint(t, c)
end

function Style.Recolor(tex, c, alpha)
    if tex then Style.Paint(tex, c, alpha) end
end

-- The group buttons' symbol: the board's shield, horns or gem in colour c.
function Style.Glyph(frame, kind, c)
    return Style.Symbol(frame, kind, 16, c, "ARTWORK", 1)
end
