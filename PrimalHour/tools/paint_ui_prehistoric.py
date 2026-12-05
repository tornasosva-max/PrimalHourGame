"""Prehistoric UI kit for PRIMAL HOUR (v95): carved stone, bone and jungle pieces for the tablet.

Outputs (to <outdir>):
  btn_stone.png     256x96  light grey chiselled stone slab (tinted per button in Roblox), 9-slice
  frame_stone.png   512x512 the tablet body: carved brown stone border around a dark earth centre, 9-slice
  fossil_tile.png   256x256 tileable dark clay with faint fern / ammonite / footprint / bone imprints
  bone_corner.png   192x192 two bones lashed into an L bracket with a leaf (top-left corner)
  vine.png          512x128 a hanging vine with leaves (hangs from a top edge)
  plank.png         512x80  wooden header plank with grain and bone pegs, 9-slice
  medallion.png     128x128 round carved stone disc (icon backdrop, light grey, tinted)
  claws.png         128x128 three claw slashes (selected marker)
  fern_big.png      256x256 a big fern cluster with a fossil bone (corner decor)
Usage: py tools/paint_ui_prehistoric.py <outdir>
"""
import math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

INK = (34, 22, 16, 255)
R = random.Random(7)


def rgba(c, a=255):
    return (int(c[0]), int(c[1]), int(c[2]), a)


def noise_layer(size, scale, lo, hi, seed):
    """Smooth value noise as an L image."""
    rnd = random.Random(seed)
    w, h = size
    small = Image.new("L", (max(2, w // scale), max(2, h // scale)))
    small.putdata([rnd.randint(lo, hi) for _ in range(small.size[0] * small.size[1])])
    return small.resize(size, Image.BICUBIC)


def tile_noise(size, scale, lo, hi, seed):
    """Tileable noise: wrap the small grid so edges match."""
    rnd = random.Random(seed)
    w, h = size
    sw, sh = w // scale, h // scale
    grid = [[rnd.randint(lo, hi) for _ in range(sw)] for _ in range(sh)]
    big = Image.new("L", (sw + 2, sh + 2))
    data = []
    for y in range(sh + 2):
        for x in range(sw + 2):
            data.append(grid[y % sh][x % sw])
    big.putdata(data)
    big = big.resize(((sw + 2) * scale, (sh + 2) * scale), Image.BICUBIC)
    return big.crop((scale, scale, scale + w, scale + h))


def rough_rect_mask(w, h, inset, chip, seed, radius):
    """A rounded rect whose edge is chipped (irregular), as an L mask."""
    rnd = random.Random(seed)
    pts = []
    steps = 64
    cx, cy = w / 2, h / 2
    hw, hh = w / 2 - inset, h / 2 - inset
    for i in range(steps * 4):
        t = i / (steps * 4) * math.tau
        # superellipse-ish rounded rectangle
        c, s = math.cos(t), math.sin(t)
        e = 8.0
        x = hw * (abs(c) ** (2 / e)) * (1 if c >= 0 else -1)
        y = hh * (abs(s) ** (2 / e)) * (1 if s >= 0 else -1)
        j = rnd.uniform(-chip, chip * 0.4)
        nx, ny = (c, s)
        pts.append((cx + x + nx * j, cy + y + ny * j))
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return m.filter(ImageFilter.GaussianBlur(0.6))


def outline_from(mask, width):
    return mask.filter(ImageFilter.MaxFilter(width))


def cracks(draw, box, n, col, rnd, width=3):
    x0, y0, x1, y1 = box
    for _ in range(n):
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        a = rnd.uniform(0, math.tau)
        pts = [(x, y)]
        for _ in range(rnd.randint(3, 6)):
            a += rnd.uniform(-0.8, 0.8)
            l = rnd.uniform(8, 22)
            x, y = x + math.cos(a) * l, y + math.sin(a) * l
            pts.append((x, y))
        draw.line(pts, fill=col, width=width, joint="curve")


# ------------------------------------------------------------------------------------------- pieces

def btn_stone():
    S = 2
    w, h = 256 * S, 96 * S
    mask = rough_rect_mask(w, h, 14, 7, 11, 22)
    base = noise_layer((w, h), 10, 170, 225, 3)
    fine = noise_layer((w, h), 3, -0 + 100, 155, 4)
    stone = ImageChops.add(ImageChops.multiply(base, Image.new("L", (w, h), 255)), Image.new("L", (w, h), 0))
    stone = Image.blend(stone, fine.point(lambda v: v + 70), 0.25)
    img = Image.merge("RGBA", (stone, stone, stone, Image.new("L", (w, h), 255)))
    d = ImageDraw.Draw(img)
    rnd = random.Random(5)
    # chisel strokes
    for _ in range(40):
        x, y = rnd.uniform(30, w - 30), rnd.uniform(30, h - 30)
        l = rnd.uniform(10, 26)
        a = rnd.choice([-0.5, -0.4, 0.4, 0.5]) + rnd.uniform(-0.1, 0.1)
        d.line([(x, y), (x + math.cos(a) * l, y + math.sin(a) * l)], fill=(150, 150, 150, 255), width=3)
    cracks(d, (40, 40, w - 40, h - 40), 3, (120, 120, 120, 255), rnd, 3)
    # speckles
    for _ in range(260):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        r = rnd.uniform(1, 2.5)
        v = rnd.choice([120, 245])
        d.ellipse((x - r, y - r, x + r, y + r), fill=(v, v, v, 255))
    # bevel: light along top-left, dark along bottom
    inner = mask.filter(ImageFilter.MinFilter(15))
    top = ImageChops.subtract(mask, ImageChops.offset(inner, 0, 8))
    bottom = ImageChops.subtract(mask, ImageChops.offset(inner, 0, -10))
    hi = Image.new("RGBA", (w, h), (255, 255, 255, 255))
    lo = Image.new("RGBA", (w, h), (90, 90, 90, 255))
    img.paste(hi, (0, 0), top.point(lambda v: v * 0.75))
    img.paste(lo, (0, 0), bottom.point(lambda v: v * 0.85))
    # ink outline
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ol = outline_from(mask, 9)
    out.paste(Image.new("RGBA", (w, h), INK), (0, 0), ol)
    img.putalpha(mask)
    out = Image.alpha_composite(out, img)
    return out.resize((256, 96), Image.LANCZOS)


def frame_stone():
    S = 2
    w = h = 512 * S
    B = 56 * S  # border width
    base = noise_layer((w, h), 14, 95, 140, 21)
    fine = noise_layer((w, h), 4, 70, 160, 22)
    stone = Image.blend(base, fine, 0.3)
    r = stone.point(lambda v: min(255, v + 18))
    g = stone.point(lambda v: v + 2)
    b = stone.point(lambda v: max(0, v - 14))
    img = Image.merge("RGBA", (r, g, b, Image.new("L", (w, h), 255)))
    d = ImageDraw.Draw(img)
    rnd = random.Random(9)
    # dark earth centre
    centre = noise_layer((w, h), 12, 20, 34, 23)
    cimg = Image.merge("RGBA", (centre.point(lambda v: v + 6), centre.point(lambda v: v + 3), centre, Image.new("L", (w, h), 255)))
    cm = Image.new("L", (w, h), 0)
    ImageDraw.Draw(cm).rounded_rectangle((B, B, w - B, h - B), 18 * S, fill=255)
    img.paste(cimg, (0, 0), cm)
    # carved groove just outside the centre + inner bevel
    d.rounded_rectangle((B - 10 * S, B - 10 * S, w - B + 10 * S, h - B + 10 * S), 24 * S, outline=(50, 38, 28, 255), width=5 * S)
    d.rounded_rectangle((B - 4 * S, B - 4 * S, w - B + 4 * S, h - B + 4 * S), 20 * S, outline=(190, 165, 130, 255), width=3 * S)
    d.rounded_rectangle((B, B, w - B, h - B), 18 * S, outline=(20, 14, 10, 255), width=4 * S)
    # chisel notches along the border
    for side in range(4):
        for k in range(18):
            t = (k + 0.5) / 18
            off = rnd.uniform(14, 40) * S
            if side == 0:
                x, y = t * w, off
            elif side == 1:
                x, y = t * w, h - off
            elif side == 2:
                x, y = off, t * h
            else:
                x, y = w - off, t * h
            if B < x < w - B and B < y < h - B:
                continue
            a = rnd.uniform(0, math.tau)
            l = rnd.uniform(6, 14) * S
            d.line([(x, y), (x + math.cos(a) * l, y + math.sin(a) * l)], fill=(70, 55, 40, 255), width=2 * S)
    # cracks in the border
    for box in ((0, 0, w, B), (0, h - B, w, h), (0, 0, B, h), (w - B, 0, w, h)):
        cracks(d, box, 3, (60, 46, 34, 255), rnd, 2 * S)
    # moss on the corners
    for (cx, cy) in ((0, 0), (w, 0), (0, h), (w, h)):
        for _ in range(70):
            a = rnd.uniform(0, math.tau)
            rr = rnd.uniform(0, 70 * S)
            x, y = cx + math.cos(a) * rr, cy + math.sin(a) * rr
            s = rnd.uniform(3, 8) * S
            gcol = (rnd.randint(60, 100), rnd.randint(120, 160), rnd.randint(40, 70), 255)
            d.ellipse((x - s, y - s, x + s, y + s), fill=gcol)
    # outer rounded silhouette with ink
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((6 * S, 6 * S, w - 6 * S, h - 6 * S), 34 * S, fill=255)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    full = Image.new("L", (w, h), 0)
    ImageDraw.Draw(full).rounded_rectangle((0, 0, w - 1, h - 1), 38 * S, fill=255)
    out.paste(Image.new("RGBA", (w, h), INK), (0, 0), full)
    img.putalpha(mask)
    out = Image.alpha_composite(out, img)
    return out.resize((512, 512), Image.LANCZOS)


def fossil_tile():
    w = h = 256
    S = 2
    W = w * S
    n = tile_noise((W, W), 16, 28, 44, 31)
    f = tile_noise((W, W), 4, 22, 52, 32)
    base = Image.blend(n, f, 0.35)
    img = Image.merge("RGBA", (base.point(lambda v: v + 10), base.point(lambda v: v + 6), base, Image.new("L", (W, W), 255)))
    imprint = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(imprint)

    def wrap_draw(fn):
        # draw at 9 offsets so imprints across the edge tile seamlessly
        for ox in (-W, 0, W):
            for oy in (-W, 0, W):
                fn(ox, oy)

    def fern(ox, oy, x, y, ang, L):
        pts = []
        for i in range(12):
            t = i / 11
            px = x + math.cos(ang) * L * t
            py = y + math.sin(ang) * L * t
            pts.append((px + ox, py + oy))
            ll = (1 - t) * 26 * S + 6
            for sgn in (-1, 1):
                a2 = ang + sgn * 1.0
                d.line([(px + ox, py + oy), (px + ox + math.cos(a2) * ll, py + oy + math.sin(a2) * ll)], fill=255, width=3 * S)
        d.line(pts, fill=255, width=4 * S)

    def ammonite(ox, oy, x, y, r):
        pts = []
        for i in range(120):
            t = i / 119 * 4.2 * math.pi
            rr = r * (t / (4.2 * math.pi))
            pts.append((x + ox + math.cos(t) * rr, y + oy + math.sin(t) * rr))
        d.line(pts, fill=255, width=4 * S)
        for i in range(14):
            t = 2.4 * math.pi + i / 13 * 1.8 * math.pi
            rr = r * (t / (4.2 * math.pi))
            d.line([(x + ox + math.cos(t) * rr * 0.75, y + oy + math.sin(t) * rr * 0.75), (x + ox + math.cos(t) * rr, y + oy + math.sin(t) * rr)], fill=255, width=2 * S)

    def foot(ox, oy, x, y, ang, s):
        d.ellipse((x + ox - 12 * s, y + oy - 10 * s, x + ox + 12 * s, y + oy + 12 * s), fill=255)
        for k in (-1, 0, 1):
            a = ang + k * 0.5
            ex, ey = x + math.cos(a) * 34 * s, y + math.sin(a) * 34 * s
            d.line([(x + ox, y + oy), (ex + ox, ey + oy)], fill=255, width=int(9 * s))
            d.ellipse((ex + ox - 5 * s, ey + oy - 5 * s, ex + ox + 5 * s, ey + oy + 5 * s), fill=255)

    def bone(ox, oy, x, y, ang, L):
        ex, ey = x + math.cos(ang) * L, y + math.sin(ang) * L
        d.line([(x + ox, y + oy), (ex + ox, ey + oy)], fill=255, width=8 * S)
        for (bx, by) in ((x, y), (ex, ey)):
            for k in (-1, 1):
                px = bx + math.cos(ang + math.pi / 2) * 6 * S * k
                py = by + math.sin(ang + math.pi / 2) * 6 * S * k
                d.ellipse((px + ox - 7 * S, py + oy - 7 * S, px + ox + 7 * S, py + oy + 7 * S), fill=255)

    wrap_draw(lambda ox, oy: fern(ox, oy, 40 * S, 200 * S, -0.9, 150 * S))
    wrap_draw(lambda ox, oy: ammonite(ox, oy, 190 * S, 70 * S, 40 * S))
    wrap_draw(lambda ox, oy: foot(ox, oy, 170 * S, 205 * S, -1.9, 1.6))
    wrap_draw(lambda ox, oy: bone(ox, oy, 30 * S, 40 * S, 0.5, 60 * S))
    imprint = imprint.filter(ImageFilter.GaussianBlur(1.2 * S))
    # engraved look: dark groove with a light lip below
    dark = Image.new("RGBA", (W, W), (14, 10, 8, 255))
    light = Image.new("RGBA", (W, W), (80, 66, 50, 255))
    img.paste(light, (0, 0), ImageChops.offset(imprint, 0, 2 * S).point(lambda v: v * 0.35))
    img.paste(dark, (0, 0), imprint.point(lambda v: v * 0.9))
    return img.resize((w, h), Image.LANCZOS)


BONE = (236, 226, 198)
BONE_D = (196, 180, 146)


def draw_bone(d, x0, y0, x1, y1, t):
    d.line([(x0, y0), (x1, y1)], fill=rgba(BONE), width=t)
    ang = math.atan2(y1 - y0, x1 - x0)
    for (bx, by) in ((x0, y0), (x1, y1)):
        for k in (-1, 1):
            px = bx + math.cos(ang + math.pi / 2) * t * 0.55 * k
            py = by + math.sin(ang + math.pi / 2) * t * 0.55 * k
            r = t * 0.62
            d.ellipse((px - r, py - r, px + r, py + r), fill=rgba(BONE))


def finish_ink(img, width=13, shadow=True):
    a = img.split()[3]
    ol = a.filter(ImageFilter.MaxFilter(width))
    base = Image.new("RGBA", img.size, (0, 0, 0, 0))
    if shadow:
        sh = ol.filter(ImageFilter.GaussianBlur(6))
        base.paste(Image.new("RGBA", img.size, (0, 0, 0, 120)), (0, 8), sh)
    base.paste(Image.new("RGBA", img.size, INK), (0, 0), ol)
    return Image.alpha_composite(base, img)


def bone_corner():
    S = 3
    w = 192 * S
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # (no leaf: it would cover the app headings in the screen's corners)
    draw_bone(d, 34 * S, 34 * S, 176 * S, 34 * S, 22 * S)
    draw_bone(d, 34 * S, 34 * S, 34 * S, 176 * S, 22 * S)
    # shading line on the bones
    d.line([(52 * S, 40 * S), (160 * S, 40 * S)], fill=rgba(BONE_D), width=5 * S)
    d.line([(40 * S, 52 * S), (40 * S, 160 * S)], fill=rgba(BONE_D), width=5 * S)
    # rope lashing at the joint
    for k in range(4):
        o = (k - 1.5) * 9 * S
        d.line([(18 * S + o, 56 * S), (56 * S + o, 18 * S)], fill=(170, 120, 60, 255), width=6 * S)
        d.line([(18 * S + o + 2 * S, 56 * S), (56 * S + o + 2 * S, 18 * S)], fill=(120, 80, 40, 255), width=2 * S)
    img = finish_ink(img, 15 * 3 // 2 * 2 + 1)
    return img.resize((192, 192), Image.LANCZOS)


def leaf(d, x, y, ang, L, col):
    pts = []
    for i in range(21):
        t = i / 20
        wdt = math.sin(t * math.pi) * L * 0.28
        px = x + math.cos(ang) * L * t
        py = y + math.sin(ang) * L * t
        pts.append((px + math.cos(ang - math.pi / 2) * wdt, py + math.sin(ang - math.pi / 2) * wdt))
    for i in range(20, -1, -1):
        t = i / 20
        wdt = math.sin(t * math.pi) * L * 0.28
        px = x + math.cos(ang) * L * t
        py = y + math.sin(ang) * L * t
        pts.append((px + math.cos(ang + math.pi / 2) * wdt, py + math.sin(ang + math.pi / 2) * wdt))
    d.polygon(pts, fill=rgba(col))
    dark = tuple(int(c * 0.7) for c in col)
    d.line([(x, y), (x + math.cos(ang) * L * 0.95, y + math.sin(ang) * L * 0.95)], fill=rgba(dark), width=max(2, int(L * 0.04)))


def vine():
    S = 2
    w, h = 512 * S, 128 * S
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rnd = random.Random(41)
    # main vine sags along the top
    pts = [(x, 18 * S + math.sin(x / w * math.pi) * 26 * S + math.sin(x / 40) * 4 * S) for x in range(0, w + 1, 8)]
    d.line(pts, fill=(70, 110, 40, 255), width=8 * S, joint="curve")
    # hanging strands + leaves
    for k in range(9):
        x = (k + 0.5) / 9 * w + rnd.uniform(-20, 20) * S
        y = 18 * S + math.sin(x / w * math.pi) * 26 * S
        L = rnd.uniform(30, 90) * S
        d.line([(x, y), (x + rnd.uniform(-8, 8) * S, y + L)], fill=(80, 120, 45, 255), width=4 * S)
        for j in range(int(L / (16 * S)) + 1):
            yy = y + j * 16 * S + 8 * S
            side = 1 if j % 2 == 0 else -1
            leaf(d, x, yy, math.pi / 2 + side * 0.9, rnd.uniform(18, 28) * S, (rnd.randint(70, 110), rnd.randint(150, 190), rnd.randint(50, 80)))
    for k in range(26):
        x = rnd.uniform(0, w)
        y = 18 * S + math.sin(x / w * math.pi) * 26 * S
        leaf(d, x, y, rnd.choice([0.6, 2.5, 1.2, 1.9]) + rnd.uniform(-0.3, 0.3), rnd.uniform(22, 34) * S, (rnd.randint(70, 120), rnd.randint(150, 200), rnd.randint(50, 90)))
    img = finish_ink(img, 7, shadow=True)
    return img.resize((512, 128), Image.LANCZOS)


def plank():
    S = 2
    w, h = 512 * S, 80 * S
    grain = noise_layer((w, h), 6, 0, 255, 51).resize((w // 12, h), Image.BICUBIC).resize((w, h), Image.BICUBIC)
    base = Image.new("RGBA", (w, h), (120, 78, 44, 255))
    darker = Image.new("RGBA", (w, h), (86, 54, 30, 255))
    base.paste(darker, (0, 0), grain.point(lambda v: int(v * 0.6)))
    d = ImageDraw.Draw(base)
    rnd = random.Random(52)
    for k in range(10):
        y = rnd.uniform(10, h - 10)
        d.line([(0, y), (w, y + rnd.uniform(-6, 6))], fill=(70, 44, 24, 255), width=2 * S)
    # knots
    for _ in range(3):
        x, y = rnd.uniform(80, w - 80) * 1.0, rnd.uniform(20, h - 20)
        d.ellipse((x - 14, y - 8, x + 14, y + 8), fill=(70, 42, 22, 255))
        d.ellipse((x - 7, y - 4, x + 7, y + 4), fill=(110, 70, 40, 255))
    # top highlight, bottom shade
    d.rectangle((0, 0, w, 6 * S), fill=(170, 120, 74, 255))
    d.rectangle((0, h - 8 * S, w, h), fill=(60, 36, 20, 255))
    # bone pegs near the ends
    for x in (26 * S, w - 26 * S):
        d.ellipse((x - 11 * S, h / 2 - 11 * S, x + 11 * S, h / 2 + 11 * S), fill=rgba(INK))
        d.ellipse((x - 8 * S, h / 2 - 8 * S, x + 8 * S, h / 2 + 8 * S), fill=rgba(BONE))
        d.ellipse((x - 3 * S, h / 2 - 5 * S, x + 2 * S, h / 2 - 1 * S), fill=(255, 255, 255, 255))
    mask = rough_rect_mask(w, h, 4, 4, 53, 10)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(Image.new("RGBA", (w, h), INK), (0, 0), mask)
    base.putalpha(mask.filter(ImageFilter.MinFilter(9)))
    out = Image.alpha_composite(out, base)
    return out.resize((512, 80), Image.LANCZOS)


def medallion():
    S = 4
    w = 128 * S
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = w / 2
    rnd = random.Random(61)
    pts = []
    for i in range(48):
        a = i / 48 * math.tau
        rr = 58 * S + rnd.uniform(-2.5, 1.5) * S
        pts.append((c + math.cos(a) * rr, c + math.sin(a) * rr))
    d.polygon(pts, fill=(205, 205, 205, 255))
    d.ellipse((c - 46 * S, c - 46 * S, c + 46 * S, c + 46 * S), fill=(120, 120, 120, 255))
    d.ellipse((c - 42 * S, c - 40 * S, c + 42 * S, c + 44 * S), fill=(70, 70, 70, 255))
    # rim notches
    for i in range(12):
        a = i / 12 * math.tau
        d.line([(c + math.cos(a) * 49 * S, c + math.sin(a) * 49 * S), (c + math.cos(a) * 56 * S, c + math.sin(a) * 56 * S)], fill=(150, 150, 150, 255), width=3 * S)
    # rim highlight
    d.arc((c - 55 * S, c - 55 * S, c + 55 * S, c + 55 * S), 200, 320, fill=(250, 250, 250, 255), width=4 * S)
    img = finish_ink(img, 17, shadow=False)
    return img.resize((128, 128), Image.LANCZOS)


def claws():
    S = 4
    w = 128 * S
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for k in range(3):
        x0 = (34 + k * 26) * S
        pts = []
        for i in range(17):
            t = i / 16
            x = x0 + t * 30 * S + math.sin(t * math.pi) * 6 * S
            y = (16 + t * 96) * S
            pts.append((x, y))
        for i, p in enumerate(pts[:-1]):
            t = i / 16
            wd = int((2 + math.sin(t * math.pi) * 10) * S)
            d.line([p, pts[i + 1]], fill=(255, 255, 255, 255), width=wd)
    img = finish_ink(img, 13, shadow=False)
    return img.resize((128, 128), Image.LANCZOS)


def fern_big():
    S = 2
    w = 256 * S
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rnd = random.Random(71)
    base = (104 * S, w - 28 * S)
    for k in range(7):
        ang = -math.pi / 2 + (k - 3) * 0.36 + rnd.uniform(-0.06, 0.06)
        L = rnd.uniform(105, 150) * S
        col = (rnd.randint(55, 95), rnd.randint(140, 185), rnd.randint(45, 75))
        dark = tuple(int(c * 0.65) for c in col)
        prev = base
        for i in range(1, 25):
            t = i / 24
            bend = ang + t * 0.45
            x = base[0] + math.cos(ang) * L * t + math.cos(bend) * 6 * t * S
            y = base[1] + math.sin(ang) * L * t + t * t * 22 * S
            ll = (1 - t) * 26 * S + 5 * S
            for sgn in (-1, 1):
                a2 = ang + sgn * 1.15
                leaf(d, x, y, a2, ll, col)
            d.line([prev, (x, y)], fill=rgba(dark), width=4 * S)
            prev = (x, y)
    # a fossil bone at the base
    draw_bone(d, 140 * S, w - 26 * S, 226 * S, w - 44 * S, 15 * S)
    img = finish_ink(img, 9, shadow=True)
    return img.resize((256, 256), Image.LANCZOS)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out, exist_ok=True)
    for name, fn in (("btn_stone", btn_stone), ("frame_stone", frame_stone), ("fossil_tile", fossil_tile),
                     ("bone_corner", bone_corner), ("vine", vine), ("plank", plank), ("medallion", medallion),
                     ("claws", claws), ("fern_big", fern_big)):
        fn().save(os.path.join(out, name + ".png"))
        print("wrote", name)


if __name__ == "__main__":
    main()
