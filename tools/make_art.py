"""Draws Shardkeeper's textures (Shardkeeper/Media/*.tga) and docs/icon.png. Never shipped.

Every shape is drawn 4 times larger and scaled down, so edges are smooth (anti-aliased). Shapes are white with an
alpha edge, so the game can tint them with SetVertexColor; only the orb core and the icon carry their own colours.
Sizes are powers of two so the game can make mipmaps and filter them smoothly when it scales them.

Run from the repo root:  python3 -I tools/make_art.py   (needs Pillow)
"""
import math
import os
import sys

from PIL import Image, ImageDraw

OUT = os.path.join("Shardkeeper", "Media")
SS = 4  # supersampling


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def finish(img, size):
    return img.resize((size, size), Image.LANCZOS)


def save(img, name):
    img.save(os.path.join(OUT, name + ".tga"))


def circle(size):
    W = size * SS
    img = Image.new("RGBA", (W, W), (255, 255, 255, 0))
    ImageDraw.Draw(img).ellipse((SS, SS, W - 1 - SS, W - 1 - SS), fill=(255, 255, 255, 255))
    return finish(img, size)


def ring(size, inner, half=False):
    """A band from radius `inner` (0..1 of the outer radius) to the edge. half: only the right half (x >= centre)."""
    W = size * SS
    img = Image.new("RGBA", (W, W), (255, 255, 255, 0))
    d = ImageDraw.Draw(img)
    pad = SS
    d.ellipse((pad, pad, W - 1 - pad, W - 1 - pad), fill=(255, 255, 255, 255))
    r = (W / 2 - pad) * inner
    c = W / 2
    d.ellipse((c - r, c - r, c + r, c + r), fill=(255, 255, 255, 0))
    if half:
        d.rectangle((0, 0, W // 2 - 1, W), fill=(255, 255, 255, 0))
    return finish(img, size)


def core(size):
    """The orb's core as on the Main board: radial-gradient(circle at 40% 35%, #5b3c8f 0%, #2a1840 60%, #140b20 100%)."""
    light, mid, dark = hexc("5b3c8f"), hexc("2a1840"), hexc("140b20")
    W = size * SS
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    px = img.load()
    c = W / 2
    R = W / 2 - SS
    fx, fy = 0.40 * W, 0.35 * W
    far = math.hypot(W - fx, W - fy)  # CSS "farthest-corner"
    for y in range(W):
        for x in range(W):
            if math.hypot(x + 0.5 - c, y + 0.5 - c) > R:
                continue
            t = math.hypot(x + 0.5 - fx, y + 0.5 - fy) / far
            if t < 0.6:
                a, b, u = light, mid, t / 0.6
            else:
                a, b, u = mid, dark, min(1, (t - 0.6) / 0.4)
            px[x, y] = tuple(int(a[i] + (b[i] - a[i]) * u) for i in range(3)) + (255,)
    return finish(img, size)


def glow(size):
    """A soft gold-white halo: clear in the middle, brightest just inside the edge, fading out."""
    W = size
    img = Image.new("RGBA", (W, W), (255, 255, 255, 0))
    px = img.load()
    c = W / 2
    for y in range(W):
        for x in range(W):
            r = math.hypot(x + 0.5 - c, y + 0.5 - c) / c
            a = max(0.0, 1 - abs(r - 0.78) / 0.22) if r < 1 else 0
            px[x, y] = (255, 255, 255, int(255 * a ** 1.5))
    return img


def tick(w, h):
    """A short bar with rounded ends, upright: the gaps that cut the orb's ring into sections."""
    W, H = w * SS, h * SS
    img = Image.new("RGBA", (W, H), (255, 255, 255, 0))
    r = W / 2 - SS
    ImageDraw.Draw(img).rounded_rectangle((SS, SS, W - 1 - SS, H - 1 - SS), radius=r, fill=(255, 255, 255, 255))
    return img.resize((w, h), Image.LANCZOS)


def cubic(p0, p1, p2, p3, n=24):
    pts = []
    for i in range(1, n + 1):
        t = i / n
        u = 1 - t
        pts.append(tuple(u ** 3 * p0[k] + 3 * u * u * t * p1[k] + 3 * u * t * t * p2[k] + t ** 3 * p3[k] for k in (0, 1)))
    return pts


# The Main board's symbols (design/project/Main.dc.html), in its 24 by 24 box, stroke width 2, round caps and joins.
def shield():
    p = [(12, 3), (19, 6), (19, 12)]
    p += cubic((19, 12), (19, 16), (16, 19), (12, 21))
    p += cubic((12, 21), (8, 19), (5, 16), (5, 12))
    p += [(5, 6), (12, 3)]
    return [p]


def horns():
    bowl = [(5, 4)] + cubic((5, 4), (5, 9), (8, 11), (12, 11)) + cubic((12, 11), (16, 11), (19, 9), (19, 4))
    dome = [(12 + 5 * math.cos(math.pi - i * math.pi / 24), 20 - 5 * math.sin(math.pi - i * math.pi / 24)) for i in range(25)]
    return [bowl, dome, [(12, 11), (12, 15)]]


def gem():
    return [[(6, 4), (18, 4), (21, 9), (12, 20), (3, 9), (6, 4)], [(3, 9), (21, 9)]]


def symbol(lines, size, width=2.0):
    W = size * SS
    k = W / 24
    img = Image.new("RGBA", (W, W), (255, 255, 255, 0))
    d = ImageDraw.Draw(img)
    w = width * k
    for line in lines:
        pts = [(x * k, y * k) for x, y in line]
        d.line(pts, fill=(255, 255, 255, 255), width=int(round(w)), joint="curve")
        for x, y in pts:  # round caps and joins
            d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=(255, 255, 255, 255))
    return finish(img, size)


def main():
    os.makedirs(OUT, exist_ok=True)
    save(circle(128), "Circle")
    # The orb: 120 across, the ring band from 55 to 60 (the board's thin ring), the core 105 across.
    save(ring(256, 55 / 60), "Ring")
    save(ring(256, 55 / 60, half=True), "RingHalf")
    save(core(256), "Core")
    # The inner gauge (health, mana): a thinner band, drawn 94 across in the orb, from 43 to 47.
    save(ring(256, 43 / 47), "Thin")
    save(ring(256, 43 / 47, half=True), "ThinHalf")
    save(tick(16, 64), "Tick")
    save(glow(128), "Glow")
    save(symbol(shield(), 64), "Shield")
    save(symbol(horns(), 64), "Horns")
    save(symbol(gem(), 64), "Gem")
    print("wrote", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    sys.exit(main())
