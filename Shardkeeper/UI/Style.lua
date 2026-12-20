-- The look of the addon, taken from the design boards (design/project/Main and SummonQueue): the colours and a
-- few drawn shapes. Nothing here is art: circles are plain colour textures cut round with the game's own
-- round mask, buttons and panels are colour textures with a border. No game function is required: when the
-- client has no mask texture the shapes simply stay square.
-- Nothing here touches secure frames' attributes, size or position, so it is safe next to the secure buttons.

local ADDON, ns = ...
local SK = ns.SK
local Style = {}
SK.Style = Style

-- GUESS: this texture path is the round mask the game's own portraits use. Not yet seen working on WoW Forever.
Style.MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
Style.WHITE = "Interface\\Buttons\\WHITE8X8"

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
}
-- Category button fills (Main board: Buffs, Demons, Utility).
Style.CATEGORY = { buffs = hex("4a2f6b"), demons = hex("6b2f2f"), utility = hex("2f5a3a") }

-- Cuts a texture round with a mask. A mask belongs to the frame the texture is on and follows the texture's size.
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

-- A round colour disc. layer and sub say where it is drawn; the caller anchors it.
function Style.Disc(frame, layer, sub, size, c, alpha)
    local t = frame:CreateTexture(nil, layer, nil, sub or 0)
    t:SetSize(size, size)
    t:SetColorTexture(c[1], c[2], c[3], alpha or 1)
    Style.Round(t)
    return t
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

-- A clean symbol drawn from plain colour shapes (no art): "shield", "horns" or "gem", in colour c on the fill
-- colour bg (the outline look is a smaller copy in the fill colour). Centred on the frame. Needs Texture:SetRotation;
-- without it nothing is drawn and the caller keeps its plain disc. Returns the list of textures, or nil.
function Style.Glyph(frame, kind, c, bg)
    local probe = frame:CreateTexture(nil, "ARTWORK", nil, 1)
    if not probe.SetRotation then probe:Hide() return nil end
    local list = {}
    local function bar(w, h, x, y, deg, col, sub)
        local t = (#list == 0) and probe or frame:CreateTexture(nil, "ARTWORK", nil, sub or 1)
        t:SetSize(w, h)
        t:SetPoint("CENTER", frame, "CENTER", x, y)
        t:SetColorTexture(col[1], col[2], col[3], 1)
        t:SetRotation(math.rad(deg or 0))
        list[#list + 1] = t
        return t
    end
    if kind == "shield" then
        bar(13, 9, 0, 4, 0, c, 1)             -- outer: a block and a diamond for the point
        bar(9.2, 9.2, 0, -1, 45, c, 1)
        bar(9, 6, 0, 4.5, 0, bg, 2)           -- inner, in the fill colour
        bar(6.3, 6.3, 0, -0.5, 45, bg, 2)
    elseif kind == "horns" then
        bar(2.6, 12, -5, 3, 28, c, 1)         -- two horns leaning out, and a stem
        bar(2.6, 12, 5, 3, -28, c, 1)
        bar(2.6, 8, 0, -4, 0, c, 1)
        bar(8, 2.6, 0, -0.5, 0, c, 1)
    else                                       -- gem
        bar(11.5, 11.5, 0, 0, 45, c, 1)
        bar(6.5, 6.5, 0, 0, 45, bg, 2)
    end
    return list
end
