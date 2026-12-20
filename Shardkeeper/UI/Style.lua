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

-- Symbols, traced from the Main board's own SVG paths (design/project/Main.dc.html, a 24 by 24 box, y down). Each is a
-- list of lines, each line a list of x, y points. Curves are cut into a few straight pieces.
local function cubic(pts, x0, y0, x1, y1, x2, y2, x3, y3, n)
    for i = 1, n do
        local t = i / n
        local u = 1 - t
        pts[#pts + 1] = u * u * u * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t * x3
        pts[#pts + 1] = u * u * u * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t * y3
    end
    return pts
end

local function shieldPath()
    -- M12 3 l7 3 v6 c0 4 -3 7 -7 9 c-4 -2 -7 -5 -7 -9 V6 z
    local p = { 12, 3, 19, 6, 19, 12 }
    cubic(p, 19, 12, 19, 16, 16, 19, 12, 21, 4)
    cubic(p, 12, 21, 8, 19, 5, 16, 5, 12, 4)
    p[#p + 1], p[#p + 2], p[#p + 3], p[#p + 4] = 5, 6, 12, 3
    return { p }
end

local function hornsPath()
    -- M5 4 c0 5 3 7 7 7 s7 -2 7 -7 / M7 20 a5 5 0 0 1 10 0 / M12 11 v4
    local bowl = { 5, 4 }
    cubic(bowl, 5, 4, 5, 9, 8, 11, 12, 11, 4)
    cubic(bowl, 12, 11, 16, 11, 19, 9, 19, 4, 4)
    local dome = {}
    for i = 0, 8 do
        local a = math.pi - i * math.pi / 8
        dome[#dome + 1] = 12 + 5 * math.cos(a)
        dome[#dome + 1] = 20 - 5 * math.sin(a)
    end
    return { bowl, dome, { 12, 11, 12, 15 } }
end

Style.PATHS = {
    shield = shieldPath(),
    horns = hornsPath(),
    gem = { { 6, 4, 18, 4, 21, 9, 12, 20, 3, 9, 6, 4 }, { 3, 9, 21, 9 } }, -- M6 4h12l3 5-9 11L3 9z M3 9h18
}

-- Draws a symbol from Style.PATHS as thin turned bars, size pixels across, centred on (x, y) from the frame's centre.
-- Needs Texture:SetRotation (the orb's ring uses it too); without it nothing is drawn and nil is returned.
function Style.Strokes(frame, kind, size, width, c, layer, sub, x, y)
    local probe = frame:CreateTexture(nil, layer or "ARTWORK", nil, sub or 1)
    if not probe.SetRotation then probe:Hide() return nil end
    local k, list = size / 24, {}
    x, y = x or 0, y or 0
    for _, line in ipairs(Style.PATHS[kind] or Style.PATHS.gem) do
        for i = 1, #line - 3, 2 do
            local ax, ay = (line[i] - 12) * k, (12 - line[i + 1]) * k
            local bx, by = (line[i + 2] - 12) * k, (12 - line[i + 3]) * k
            local dx, dy = bx - ax, by - ay
            local t = (#list == 0) and probe or frame:CreateTexture(nil, layer or "ARTWORK", nil, sub or 1)
            -- one stroke width longer than the piece, so the joins close
            t:SetSize(math.sqrt(dx * dx + dy * dy) + width, width)
            t:SetPoint("CENTER", frame, "CENTER", x + (ax + bx) / 2, y + (ay + by) / 2)
            t:SetColorTexture(c[1], c[2], c[3], 1)
            t:SetRotation(math.atan2 and math.atan2(dy, dx) or math.atan(dy, dx))
            list[#list + 1] = t
        end
    end
    return list
end

-- Recolours a symbol drawn by Style.Strokes.
function Style.Recolor(list, c, alpha)
    for _, t in ipairs(list or {}) do t:SetColorTexture(c[1], c[2], c[3], alpha or 1) end
end

-- The group buttons' symbol: the board's shield, horns or gem in colour c (bg is no longer needed; kept so callers
-- need not change). Returns the list of textures, or nil without Texture:SetRotation.
function Style.Glyph(frame, kind, c, bg)
    return Style.Strokes(frame, kind, 16, 1.6, c, "ARTWORK", 1)
end

-- A soft radial gradient as on the board (radial-gradient at 40% 35%: light, mid at 60%, dark at the edge), made of
-- `steps` round discs that shrink toward the light spot, each a shade lighter. Drawn on `layer`, sublevels from -7 up,
-- so steps can be at most 15. Returns the discs, the outermost (darkest) first; the caller anchors none of them.
function Style.Gradient(frame, layer, anchor, size, light, mid, dark, steps)
    steps = steps or 12
    local R = size / 2
    local fx, fy = -0.1 * size, 0.15 * size -- the light spot, from the centre (40% across, 35% down)
    local far = 0.885 * size                -- the farthest corner from the light spot: 100% of the gradient
    local function at(s)
        local a, b, t
        if s <= 0.6 then a, b, t = light, mid, s / 0.6 else a, b, t = mid, dark, math.min(1, (s - 0.6) / 0.4) end
        return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
    end
    local list = {}
    for i = 0, steps - 1 do
        local t = i / (steps - 1)
        local r = R * (1 - 0.85 * t)
        local ox, oy = fx * t, fy * t
        local d = r + math.sqrt((fx - ox) ^ 2 + (fy - oy) ^ 2) -- how far this disc's edge reaches from the light spot
        local disc = Style.Disc(frame, layer, -7 + i, 2 * r, at(d / far))
        disc:SetPoint("CENTER", anchor, "CENTER", ox, oy)
        list[#list + 1] = disc
    end
    return list
end
