"""Procedural hand-painted textures in a graphic-novel style.

Look: flat painted value bands with mottled patches, dark ink linework (cracks, seams, outlines),
crosshatching clusters in the shadows, and strong value contrast. Every texture tiles seamlessly
(periodic noise + wrap-around drawing). Also writes a normal map per texture.

Usage:  py tools/paint_textures.py <outdir> [name ...]
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 1024
INK = (24, 20, 18)


# ---------------------------------------------------------------- helpers

def periodic_noise(rng, scale):
    """Gaussian-filtered white noise via FFT: smooth, zero-mean, unit-std, and seamlessly periodic."""
    w = rng.standard_normal((S, S))
    fx = np.fft.fftfreq(S)[:, None]
    fy = np.fft.fftfreq(S)[None, :]
    r2 = fx * fx + fy * fy
    filt = np.exp(-r2 * (scale ** 2) * 6.0)
    n = np.real(np.fft.ifft2(np.fft.fft2(w) * filt))
    n -= n.mean()
    n /= n.std() + 1e-9
    return n


def fbm(rng, scales, weights=None):
    weights = weights or [1.0 / (i + 1) for i in range(len(scales))]
    out = sum(periodic_noise(rng, s) * w for s, w in zip(scales, weights))
    out -= out.mean()
    return out / (out.std() + 1e-9)


def bands(v, levels):
    """Posterize a field (any range) into `levels` flat painted values 0..1."""
    lo, hi = np.percentile(v, 2), np.percentile(v, 98)
    t = np.clip((v - lo) / (hi - lo + 1e-9), 0, 0.9999)
    return np.floor(t * levels) / (levels - 1)


def palette(t, colors):
    """Map 0..1 to a list of RGB colors (piecewise linear)."""
    colors = np.array(colors, dtype=np.float32)
    t = np.clip(t, 0, 1) * (len(colors) - 1)
    i = np.clip(np.floor(t).astype(int), 0, len(colors) - 2)
    f = (t - i)[..., None]
    return colors[i] * (1 - f) + colors[i + 1] * f


def soften(img_arr, radius=1.2):
    im = Image.fromarray(np.clip(img_arr, 0, 255).astype(np.uint8))
    # blur with wrap: tile 3x3, blur, crop center
    big = Image.new("RGB", (S * 3, S * 3))
    for i in range(3):
        for j in range(3):
            big.paste(im, (i * S, j * S))
    big = big.filter(ImageFilter.GaussianBlur(radius))
    return np.asarray(big.crop((S, S, 2 * S, 2 * S))).astype(np.float32)


def brush_grain(rng, rgb, amount=6):
    """Fine painterly grain so flat areas don't look digital."""
    g = periodic_noise(rng, 1.5)[..., None] * amount
    return rgb + g


class Ink:
    """Wrap-around drawing layer (alpha mask) for linework, composited as dark ink."""

    def __init__(self):
        self.im = Image.new("L", (S, S), 0)
        self.d = ImageDraw.Draw(self.im)

    def _offsets(self):
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                yield dx, dy

    def line(self, pts, width, alpha=255):
        for dx, dy in self._offsets():
            self.d.line([(x + dx, y + dy) for x, y in pts], fill=alpha, width=max(2, int(round(width * 1.5))), joint="curve")

    def ellipse(self, cx, cy, rx, ry, width=2, alpha=255, fill=None):
        for dx, dy in self._offsets():
            box = (cx - rx + dx, cy - ry + dy, cx + rx + dx, cy + ry + dy)
            self.d.ellipse(box, outline=alpha, width=max(1, int(width)), fill=fill)

    def polygon(self, pts, alpha=255, fill=None, width=2):
        for dx, dy in self._offsets():
            p = [(x + dx, y + dy) for x, y in pts]
            if fill is not None:
                self.d.polygon(p, fill=fill)
            self.d.line(p + [p[0]], fill=alpha, width=max(1, int(width)))

    def mask(self):
        return np.asarray(self.im).astype(np.float32) / 255.0


def apply_ink(rgb, mask, color=INK, strength=1.0):
    m = (mask * strength)[..., None]
    return rgb * (1 - m) + np.array(color, dtype=np.float32) * m


def apply_light(rgb, mask, color, strength=1.0):
    m = (mask * strength)[..., None]
    return rgb * (1 - m) + np.array(color, dtype=np.float32) * m


def hatch_mask(rng, spacing=7, width=2, angle=1, cluster_scale=40, coverage=0.18, region=None):
    """Graphic-novel crosshatch clusters. angle 1 = '/', -1 = '\\', 0 = both (cross)."""
    spacing = int(round(spacing * 1.5))  # bolder, more readable hatching at game scale
    width = width + 1
    y, x = np.mgrid[0:S, 0:S]
    lines = np.zeros((S, S), np.float32)
    if angle in (1, 0):
        lines = np.maximum(lines, ((x + y) % spacing < width).astype(np.float32))
    if angle in (-1, 0):
        lines = np.maximum(lines, ((x - y) % spacing < width).astype(np.float32))
    clusters = periodic_noise(rng, cluster_scale)
    thr = np.percentile(clusters, 100 * (1 - coverage))
    cm = np.clip((clusters - thr) * 3, 0, 1)
    if region is not None:
        cm = cm * region
    # break strokes up a little so it reads hand-drawn
    jitter = (periodic_noise(rng, 3) > -0.6).astype(np.float32)
    return lines * cm * jitter


def wobble_path(rng, x0, y0, angle, length, step=10, wiggle=0.35):
    pts = [(x0, y0)]
    a = angle
    for _ in range(int(length / step)):
        a += rng.normal(0, wiggle)
        x0 += math.cos(a) * step
        y0 += math.sin(a) * step
        pts.append((x0, y0))
    return pts


def draw_cracks(rng, ink, count, length=(80, 260), width=(2, 5), branch=0.35):
    for _ in range(count):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        a = rng.uniform(0, 2 * math.pi)
        L = rng.uniform(*length)
        w = rng.uniform(*width)
        pts = wobble_path(rng, x, y, a, L)
        # taper: draw segments with decreasing width
        for i in range(len(pts) - 1):
            k = 1 - i / len(pts)
            ink.line([pts[i], pts[i + 1]], w * (0.4 + 0.6 * k))
            if rng.random() < branch * 0.15:
                b = wobble_path(rng, *pts[i], a + rng.choice([-1, 1]) * rng.uniform(0.6, 1.2), L * 0.35)
                for j in range(len(b) - 1):
                    ink.line([b[j], b[j + 1]], max(1, w * 0.5 * (1 - j / len(b))))


def voronoi(rng, n=None, points=None):
    """Toroidal Voronoi: returns (d1, d2, cell_id, (dxc, dyc)) where dxc/dyc point from the cell site."""
    if points is None:
        # well-spaced sites (no near-duplicates -> no thin sliver cells / wedge artifacts)
        min_d = 0.7 * S / math.sqrt(n)
        pts = []
        tries = 0
        while len(pts) < n and tries < n * 400:
            tries += 1
            p = rng.uniform(0, S, 2)
            ok = True
            for q in pts:
                dx = abs(p[0] - q[0]); dx = min(dx, S - dx)
                dy = abs(p[1] - q[1]); dy = min(dy, S - dy)
                if dx * dx + dy * dy < min_d * min_d:
                    ok = False
                    break
            if ok:
                pts.append(p)
        points = np.array(pts)
    y, x = np.mgrid[0:S, 0:S].astype(np.float32)
    d1 = np.full((S, S), 1e9, np.float32)
    d2 = np.full((S, S), 1e9, np.float32)
    cid = np.zeros((S, S), np.int32)
    vx = np.zeros((S, S), np.float32)
    vy = np.zeros((S, S), np.float32)
    for i, (px, py) in enumerate(points):
        dx = x - px
        dx = (dx + S / 2) % S - S / 2
        dy = y - py
        dy = (dy + S / 2) % S - S / 2
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        d1 = np.where(closer, d, d1)
        cid = np.where(closer, i, cid)
        vx = np.where(closer, dx, vx)
        vy = np.where(closer, dy, vy)
    return d1, d2, cid, (vx, vy), points


def facets(d1, d2, cid, vx, vy, rim=20, spread=0.45, base=0.35):
    """Flat-painted facet values: each cell one tone, with a lit rim on its top-left border and a
    shadowed rim on its bottom-right border (chiselled look, no radial streaks)."""
    tone = base + ((np.sin(cid * 12.9898) * 43758.5453) % 1) * spread
    t = np.clip(1 - (d2 - d1) / rim, 0, 1)
    side = np.where(vx + vy > 0, -1.0, 1.0)  # bottom-right of the site -> shadow side
    v = tone + t * side * 0.32
    return np.where(v > 0.66, 1.0, np.where(v > 0.44, 0.66, np.where(v > 0.26, 0.38, 0.12)))


def finish(rgb):
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))


def normal_from(img, strength=2.5):
    g = np.asarray(img.convert("L").filter(ImageFilter.GaussianBlur(1.0))).astype(np.float32) / 255.0
    dx = (np.roll(g, -1, 1) - np.roll(g, 1, 1)) * strength
    dy = (np.roll(g, -1, 0) - np.roll(g, 1, 0)) * strength
    nz = np.ones_like(g)
    l = np.sqrt(dx * dx + dy * dy + nz * nz)
    nm = np.stack([-dx / l, dy / l, nz / l], axis=2) * 0.5 + 0.5
    return Image.fromarray((nm * 255).astype(np.uint8))


# ---------------------------------------------------------------- textures
# Colors are painted fairly light/neutral where the game tints the material (parts / terrain);
# Config.Materials.Tint controls how much of the part color still shows.

def tex_metal(rng):
    """Painted corrugated wall panels: vertical ribs, panel seams with rivets, grime, scratches."""
    y, x = np.mgrid[0:S, 0:S].astype(np.float32)
    rib = np.sin(x / S * 2 * math.pi * 10)  # 10 ribs per tile
    rib_t = np.where(rib > 0.45, 1.0, np.where(rib > -0.35, 0.62, 0.32))  # light ridge / mid / dark groove
    mott = bands(fbm(rng, [110, 40]), 3)
    value = rib_t * 0.62 + mott * 0.38
    # grime pooling at the bottom of each panel (panels are 512 tall)
    py = (y % 512) / 512
    grime = np.clip((py - 0.55) * 2.2, 0, 1) * (bands(fbm(rng, [40, 12]), 3) * 0.6 + 0.4)
    value = value * (1 - grime * 0.45)
    rgb = palette(value, [(88, 90, 92), (150, 152, 150), (196, 198, 194), (226, 226, 220)])
    rgb = brush_grain(rng, rgb, 5)
    ink = Ink()
    # groove ink lines
    for i in range(10):
        gx = (i + 0.75) * S / 10
        ink.line([(gx, 0), (gx, S)], 3, 210)
    # panel seams + rivets
    for sy in (0, 512):
        ink.line([(0, sy), (S, sy)], 5)
        for i in range(32):
            rx = (i + 0.5) * S / 32
            ink.ellipse(rx, sy + 14, 5, 5, width=2)
            ink.ellipse(rx, sy - 14, 5, 5, width=2)
    hl = Ink()  # light scratches + ridge highlights
    for _ in range(70):
        sx, sy = rng.uniform(0, S), rng.uniform(0, S)
        a = rng.uniform(-0.5, 0.5) + math.pi * rng.choice([0, 1])
        L = rng.uniform(15, 60)
        hl.line([(sx, sy), (sx + math.cos(a) * L, sy + math.sin(a) * L)], 2)
    rgb = apply_light(rgb, hl.mask(), (240, 240, 232), 0.55)
    # dark scratches and dings
    for _ in range(40):
        sx, sy = rng.uniform(0, S), rng.uniform(0, S)
        a = rng.uniform(0, math.pi)
        L = rng.uniform(10, 34)
        ink.line([(sx, sy), (sx + math.cos(a) * L, sy + math.sin(a) * L)], 2, 200)
    draw_cracks(rng, ink, 4, length=(30, 70), width=(1.5, 2.5))
    h = hatch_mask(rng, spacing=8, width=2, angle=1, cluster_scale=45, coverage=0.28, region=np.clip(grime * 2 + (mott < 0.4), 0, 1))
    rgb = apply_ink(rgb, h, strength=0.6)
    rgb = apply_ink(rgb, ink.mask())
    return finish(soften(rgb, 0.6))


def tex_roof(rng):
    """Corrugated roof sheets (ribs run across), rust streaks dripping down, overlapping sheet seams."""
    y, x = np.mgrid[0:S, 0:S].astype(np.float32)
    rib = np.sin(y / S * 2 * math.pi * 14)
    rib_t = np.where(rib > 0.4, 1.0, np.where(rib > -0.4, 0.6, 0.28))
    rust_n = fbm(rng, [70, 20])
    streak = periodic_noise(rng, 6)  # vertical-ish streaks: stretch by sampling
    streak = np.roll(streak, 0, 0)
    rust = np.clip((rust_n + 0.2 * np.sin(x / S * 2 * math.pi * 9)) - 0.35, 0, 1)
    rust = bands(rust, 3)
    base = palette(rib_t * 0.8 + bands(fbm(rng, [100]), 3) * 0.2, [(70, 72, 70), (132, 132, 126), (186, 184, 176)])
    rust_col = palette(rib_t, [(70, 34, 18), (128, 64, 30), (176, 96, 46)])
    m = (rust * 0.85)[..., None]
    rgb = base * (1 - m) + rust_col * m
    rgb = brush_grain(rng, rgb, 6)
    ink = Ink()
    for i in range(14):
        gy = (i + 0.75) * S / 14
        ink.line([(0, gy), (S, gy)], 2, 140)
    for sx in (0, 512):  # sheet overlaps
        ink.line([(sx, 0), (sx, S)], 5)
        for i in range(14):
            ink.ellipse(sx + 12, (i + 0.25) * S / 14, 4, 4, width=2)
    h = hatch_mask(rng, spacing=7, width=2, angle=-1, cluster_scale=35, coverage=0.22, region=np.clip(rust * 1.5, 0, 1))
    rgb = apply_ink(rgb, h, strength=0.5)
    rgb = apply_ink(rgb, ink.mask())
    return finish(soften(rgb, 0.6))


def tex_road(rng):
    """Painted asphalt: mottled dark tones, aggregate flecks, branching cracks, patched repairs."""
    v = bands(fbm(rng, [150, 50]), 3)
    rgb = palette(v, [(46, 46, 48), (60, 60, 62), (76, 75, 74)])
    # patch repairs: slightly darker rectangles with ink outline
    ink = Ink()
    patch = Image.new("L", (S, S), 0)
    pd = ImageDraw.Draw(patch)
    for _ in range(3):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        w, h = rng.uniform(120, 260), rng.uniform(70, 160)
        pts = [(cx, cy), (cx + w, cy + rng.uniform(-8, 8)), (cx + w + rng.uniform(-8, 8), cy + h), (cx + rng.uniform(-8, 8), cy + h)]
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                pd.polygon([(px + dx, py + dy) for px, py in pts], fill=255)
        ink.polygon(pts, width=3)
    pm = (np.asarray(patch).astype(np.float32) / 255)[..., None]
    rgb = rgb * (1 - pm * 0.3)
    # aggregate flecks (light + dark specks)
    flecks = Image.new("L", (S, S), 0)
    fd = ImageDraw.Draw(flecks)
    for _ in range(1500):
        fx, fy = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(0.8, 2.2)
        fd.ellipse((fx - r, fy - r, fx + r, fy + r), fill=int(rng.uniform(120, 255)))
    fm = np.asarray(flecks).astype(np.float32) / 255
    rgb = apply_light(rgb, fm, (140, 138, 132), 0.4)
    draw_cracks(rng, ink, 10, length=(140, 320), width=(3, 6), branch=0.6)
    h = hatch_mask(rng, spacing=8, width=2, angle=1, cluster_scale=50, coverage=0.18)
    rgb = apply_ink(rgb, h, strength=0.55)
    rgb = apply_ink(rgb, ink.mask(), color=(12, 12, 12))
    return finish(soften(brush_grain(rng, rgb, 5), 0.6))


def tex_brick(rng):
    """Running-bond bricks: each brick its own painted tone, ink mortar, chipped corners, shadow hatching."""
    rows, cols = 8, 4
    bh, bw = S / rows, S / cols
    rgb = np.zeros((S, S, 3), np.float32)
    mott = bands(fbm(rng, [25, 8]), 3)
    y, x = np.mgrid[0:S, 0:S].astype(np.float32)
    row = np.floor(y / bh)
    off = (row % 2) * bw / 2
    col = np.floor(((x + off) % S) / bw)
    seed_tone = (np.sin(row * 12.9898 + col * 78.233) * 43758.5453) % 1
    lb = ((x + off) % bw) / bw  # 0..1 inside brick
    tb = (y % bh) / bh
    shade = np.where(tb > 0.78, 0.0, np.where(tb < 0.18, 1.0, 0.5))  # top lit, bottom shadow
    value = 0.35 + seed_tone * 0.35 + shade * 0.2 + mott * 0.12
    rgb = palette(np.clip(value, 0, 1), [(90, 44, 32), (138, 70, 48), (176, 98, 66), (206, 140, 102)])
    rgb = brush_grain(rng, rgb, 6)
    ink = Ink()
    for r in range(rows + 1):
        ink.line([(0, r * bh), (S, r * bh)], 6)
    for r in range(rows):
        o = (r % 2) * bw / 2
        for c in range(cols + 1):
            bx = (c * bw - o) % S
            ink.line([(bx, r * bh), (bx, (r + 1) * bh)], 6)
    # chips
    for _ in range(26):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        pts = [(cx + rng.uniform(-14, 14), cy + rng.uniform(-10, 10)) for _ in range(4)]
        ink.polygon(pts, width=2)
    draw_cracks(rng, ink, 5, length=(40, 110), width=(1.5, 3))
    shadow = (tb > 0.7).astype(np.float32)
    h = hatch_mask(rng, spacing=6, width=2, angle=1, cluster_scale=30, coverage=0.45, region=shadow)
    rgb = apply_ink(rgb, h, strength=0.5)
    rgb = apply_ink(rgb, ink.mask())
    return finish(soften(rgb, 0.6))


def tex_grass(rng, leafy=False):
    """Painted grass: mottled greens, inked blade strokes, light highlight strokes, hatched shade."""
    v = bands(fbm(rng, [110, 35, 12]), 4)
    rgb = palette(v, [(64, 92, 40), (92, 128, 52), (122, 158, 66), (156, 188, 86)] if not leafy else [(46, 78, 36), (70, 108, 46), (98, 138, 58), (130, 168, 74)])
    rgb = brush_grain(rng, rgb, 7)
    ink = Ink()
    hl = Ink()
    n = 1400 if not leafy else 700
    for _ in range(n):
        bx, by = rng.uniform(0, S), rng.uniform(0, S)
        L = rng.uniform(14, 30)
        lean = rng.normal(0, 0.35)
        tip = (bx + math.sin(lean) * L, by - math.cos(lean) * L)
        mid = (bx + math.sin(lean) * L * 0.5 + rng.normal(0, 2), by - L * 0.5)
        if rng.random() < 0.6:
            ink.line([(bx, by), mid, tip], rng.uniform(1.5, 2.6), 220)
        else:
            hl.line([(bx, by), mid, tip], rng.uniform(1.5, 2.4))
    if leafy:
        for _ in range(170):
            cx, cy = rng.uniform(0, S), rng.uniform(0, S)
            rx, ry = rng.uniform(10, 20), rng.uniform(5, 9)
            a = rng.uniform(0, math.pi)
            pts = [(cx + math.cos(t) * rx * math.cos(a) - math.sin(t) * ry * math.sin(a),
                    cy + math.cos(t) * rx * math.sin(a) + math.sin(t) * ry * math.cos(a)) for t in np.linspace(0, 2 * math.pi, 14)]
            ink.polygon(pts, width=2)
            ink.line([pts[0], pts[7]], 1.5, 200)
    rgb = apply_light(rgb, hl.mask(), (196, 222, 120), 0.7)
    shade = (v < 0.34).astype(np.float32)
    h = hatch_mask(rng, spacing=7, width=2, angle=1, cluster_scale=40, coverage=0.3, region=shadow_blur(shade))
    rgb = apply_ink(rgb, h, color=(28, 40, 18), strength=0.5)
    rgb = apply_ink(rgb, ink.mask(), color=(26, 38, 16))
    return finish(soften(rgb, 0.5))


def shadow_blur(m):
    im = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(6))
    return np.asarray(im).astype(np.float32) / 255


def tex_ground(rng):
    """Dirt: banded browns, inked pebbles with lit tops, small cracks, hatching."""
    v = bands(fbm(rng, [100, 30, 10]), 4)
    rgb = palette(v, [(96, 74, 52), (128, 100, 70), (156, 126, 90), (184, 154, 116)])
    rgb = brush_grain(rng, rgb, 7)
    ink = Ink()
    hl = Ink()
    for _ in range(140):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx, ry = rng.uniform(5, 16), rng.uniform(4, 11)
        pts = [(cx + math.cos(t) * rx * rng.uniform(0.85, 1.1), cy + math.sin(t) * ry * rng.uniform(0.85, 1.1)) for t in np.linspace(0, 2 * math.pi, 9)[:-1]]
        ink.polygon(pts, width=2)
        hl.line([(cx - rx * 0.5, cy - ry * 0.3), (cx + rx * 0.3, cy - ry * 0.55)], 2)
    rgb = apply_light(rgb, hl.mask(), (214, 192, 150), 0.7)
    draw_cracks(rng, ink, 9, length=(40, 130), width=(1.5, 3.5))
    h = hatch_mask(rng, spacing=7, width=2, angle=-1, cluster_scale=35, coverage=0.2)
    rgb = apply_ink(rgb, h, color=(46, 32, 20), strength=0.45)
    rgb = apply_ink(rgb, ink.mask(), color=(40, 28, 18))
    return finish(soften(rgb, 0.5))


def tex_rock(rng, colors=None, cells=26, strata=False):
    """Faceted rock: Voronoi faces lit from the top-left in 3 flat values, inked edges, hatched dark faces."""
    d1, d2, cid, (vx, vy), pts = voronoi(rng, cells)
    value = facets(d1, d2, cid, vx, vy, rim=24)
    value = value * 0.88 + bands(fbm(rng, [90, 30]), 3) * 0.12
    colors = colors or [(70, 70, 72), (112, 110, 106), (154, 150, 142), (196, 192, 182)]
    rgb = palette(value, colors)
    rgb = brush_grain(rng, rgb, 6)
    ink = Ink()
    edges = np.clip(1 - (d2 - d1) / 5.0, 0, 1)  # cell borders
    draw_cracks(rng, ink, 10, length=(30, 100), width=(1.5, 3))
    if strata:
        for i in range(9):
            yy = (i + rng.uniform(0, 1)) * S / 9
            pts2 = [(xx, yy + 6 * math.sin(xx / S * 2 * math.pi * 2 + i)) for xx in np.linspace(0, S, 40)]
            ink.line(pts2, 3, 200)
    dark = (value < 0.4).astype(np.float32)
    h = hatch_mask(rng, spacing=6, width=2, angle=0, cluster_scale=30, coverage=0.65, region=shadow_blur(dark))
    rgb = apply_ink(rgb, h, strength=0.5)
    rgb = apply_ink(rgb, np.maximum(edges, ink.mask()))
    return finish(soften(rgb, 0.6))


def tex_mud(rng):
    """Wet mud: dark browns, glossy highlight blobs outlined in ink, swirling ink strokes, puddle rings."""
    v = bands(fbm(rng, [90, 28]), 4)
    rgb = palette(v, [(46, 34, 24), (66, 50, 34), (88, 68, 46), (112, 88, 60)])
    rgb = brush_grain(rng, rgb, 6)
    gloss = periodic_noise(rng, 20)
    gl = np.clip((gloss - 1.4) * 4, 0, 1)
    rgb = apply_light(rgb, gl, (168, 150, 120), 0.75)
    ink = Ink()
    for _ in range(40):
        x0, y0 = rng.uniform(0, S), rng.uniform(0, S)
        pts = wobble_path(rng, x0, y0, rng.uniform(0, 6.28), rng.uniform(40, 120), step=8, wiggle=0.25)
        ink.line(pts, rng.uniform(1.5, 3), 200)
    for _ in range(10):
        ink.ellipse(rng.uniform(0, S), rng.uniform(0, S), rng.uniform(25, 60), rng.uniform(12, 30), width=3)
    h = hatch_mask(rng, spacing=7, width=2, angle=1, cluster_scale=45, coverage=0.25)
    rgb = apply_ink(rgb, h, color=(20, 14, 10), strength=0.5)
    rgb = apply_ink(rgb, ink.mask(), color=(18, 12, 8))
    return finish(soften(rgb, 0.6))


def tex_basalt(rng):
    """Basalt columns from above: inked hex tops, dark stone in flat values, hatched shadows."""
    pts = []
    cols, rows = 8, 10
    for r in range(rows):
        for c in range(cols):
            px = (c + (0.5 if r % 2 else 0)) * S / cols + rng.uniform(-6, 6)
            py = r * S / rows + rng.uniform(-6, 6)
            pts.append((px % S, py % S))
    d1, d2, cid, (vx, vy), _ = voronoi(rng, points=np.array(pts))
    r = np.sqrt(vx * vx + vy * vy) + 1e-3
    rim = np.clip(d1 / 40, 0, 1)
    light = (-vx - vy) / r
    face = np.where(light * rim > 0.35, 1.0, np.where(light * rim > -0.35, 0.55, 0.2))
    tone = (np.sin(cid * 3.7) * 0.5 + 0.5) * 0.25
    value = np.clip(face * 0.7 + tone + bands(fbm(rng, [30]), 3) * 0.15, 0, 1)
    rgb = palette(value, [(30, 30, 34), (52, 52, 58), (80, 80, 86), (112, 112, 118)])
    rgb = brush_grain(rng, rgb, 5)
    ink = Ink()
    draw_cracks(rng, ink, 8, length=(20, 60), width=(1.5, 2.5))
    edges = np.clip(1 - (d2 - d1) / 7.0, 0, 1)
    dark = (value < 0.35).astype(np.float32)
    h = hatch_mask(rng, spacing=6, width=2, angle=-1, cluster_scale=25, coverage=0.6, region=shadow_blur(dark))
    rgb = apply_ink(rgb, h, color=(8, 8, 10), strength=0.5)
    rgb = apply_ink(rgb, np.maximum(edges, ink.mask()), color=(6, 6, 8))
    return finish(soften(rgb, 0.6))


def tex_lava(rng):
    """Cracked lava: dark crust plates (inked, hatched) with bright molten cracks between them."""
    d1, d2, cid, (vx, vy), _ = voronoi(rng, 34)
    gap = d2 - d1
    crack = np.clip(1 - gap / 14.0, 0, 1)
    hot = np.clip(1 - gap / 6.0, 0, 1)
    crack = np.clip(1 - gap / 18.0, 0, 1)
    hot = np.clip(1 - gap / 8.0, 0, 1)
    value = facets(d1, d2, cid, vx, vy, rim=22, spread=0.4, base=0.3) * 0.8 + bands(fbm(rng, [60, 20]), 3) * 0.2
    crust = palette(value, [(26, 22, 22), (48, 40, 38), (74, 62, 56), (98, 84, 74)])
    glow = palette(hot, [(150, 40, 10), (240, 110, 20), (255, 210, 90)])
    m = crack[..., None]
    rgb = crust * (1 - m) + glow * m
    rgb = brush_grain(rng, rgb, 5)
    # ink outlines just inside the plates (the glowing gap stays bright)
    outline = np.clip(1 - np.abs(gap - 19) / 2.5, 0, 1)
    dark = (value < 0.4).astype(np.float32) * (1 - crack)
    h = hatch_mask(rng, spacing=6, width=2, angle=1, cluster_scale=28, coverage=0.6, region=shadow_blur(dark))
    rgb = apply_ink(rgb, h, color=(6, 4, 4), strength=0.55)
    rgb = apply_ink(rgb, outline, color=(6, 4, 4))
    return finish(soften(rgb, 0.6))


def tex_crystal(rng):
    """Fracture ground (Salt / Pavement): pale crystal facets with ink edges and sparkle highlights."""
    d1, d2, cid, (vx, vy), _ = voronoi(rng, 40)
    value = facets(d1, d2, cid, vx, vy, rim=22, spread=0.5, base=0.4)
    rgb = palette(value, [(120, 110, 140), (168, 160, 190), (208, 202, 226), (240, 236, 250)])
    rgb = brush_grain(rng, rgb, 5)
    edges = np.clip(1 - (d2 - d1) / 5.0, 0, 1)
    hl = Ink()
    for _ in range(60):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        L = rng.uniform(5, 12)
        hl.line([(cx - L, cy), (cx + L, cy)], 2)
        hl.line([(cx, cy - L), (cx, cy + L)], 2)
    rgb = apply_light(rgb, hl.mask(), (255, 255, 255), 0.85)
    dark = (value < 0.45).astype(np.float32)
    h = hatch_mask(rng, spacing=6, width=2, angle=-1, cluster_scale=25, coverage=0.55, region=shadow_blur(dark))
    rgb = apply_ink(rgb, h, color=(40, 30, 60), strength=0.45)
    rgb = apply_ink(rgb, edges, color=(36, 26, 56))
    return finish(soften(rgb, 0.6))


def tex_bone(rng):
    """Old fossil bone (Limestone): ivory with long fibrous grain, porous pits, hairline cracks,
    stained patches and hatched shadow bands."""
    y, x = np.mgrid[0:S, 0:S].astype(np.float32)
    # fibrous grain running along the bone (stretched noise: sample a low-freq field + fine streaks)
    streak = periodic_noise(rng, 2.5)
    streak = (np.roll(streak, 1, 0) + np.roll(streak, 2, 0) + np.roll(streak, 3, 0) + streak) / 4
    long_n = fbm(rng, [120, 45])
    v = bands(long_n * 0.5 + streak * 0.5, 4)
    rgb = palette(v, [(176, 158, 126), (202, 186, 152), (222, 210, 180), (238, 230, 206)])
    stain = np.clip(fbm(rng, [70, 25]) - 1.5, 0, 1)
    rgb = apply_light(rgb, np.clip(stain * 2, 0, 1), (130, 96, 60), 0.35)
    rgb = brush_grain(rng, rgb, 6)
    ink = Ink()
    # long grain lines
    for _ in range(160):
        x0, y0 = rng.uniform(0, S), rng.uniform(0, S)
        pts = wobble_path(rng, x0, y0, -math.pi / 2 + rng.normal(0, 0.06), rng.uniform(120, 380), step=12, wiggle=0.04)
        ink.line(pts, rng.uniform(1.2, 2.4), 170)
    # porous pits
    for _ in range(140):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(1.5, 5)
        ink.ellipse(cx, cy, r, r * rng.uniform(0.6, 1.0), width=2, alpha=220, fill=200)
    draw_cracks(rng, ink, 10, length=(40, 160), width=(1.5, 3), branch=0.5)
    shade = (v < 0.3).astype(np.float32)
    h = hatch_mask(rng, spacing=7, width=2, angle=1, cluster_scale=35, coverage=0.3, region=shadow_blur(shade))
    rgb = apply_ink(rgb, h, color=(60, 44, 28), strength=0.45)
    rgb = apply_ink(rgb, ink.mask(), color=(48, 34, 22))
    return finish(soften(rgb, 0.6))


def tex_granite(rng):
    """Speckled granite (amber host rock): faceted stone with mineral flecks and inked fractures."""
    d1, d2, cid, (vx, vy), _ = voronoi(rng, 14)
    value = facets(d1, d2, cid, vx, vy, rim=30) * 0.55 + bands(fbm(rng, [80, 25]), 3) * 0.45
    rgb = palette(value, [(62, 56, 54), (100, 92, 86), (140, 130, 120), (182, 172, 160)])
    flecks = Image.new("L", (S, S), 0)
    dark = Image.new("L", (S, S), 0)
    fd, dd = ImageDraw.Draw(flecks), ImageDraw.Draw(dark)
    for _ in range(2600):
        fx, fy = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(1, 3.2)
        (fd if rng.random() < 0.55 else dd).polygon(
            [(fx + math.cos(a) * r * rng.uniform(0.6, 1.3), fy + math.sin(a) * r * rng.uniform(0.6, 1.3)) for a in np.linspace(0, 6.28, 6)[:-1]],
            fill=255)
    rgb = apply_light(rgb, np.asarray(flecks).astype(np.float32) / 255, (226, 214, 196), 0.7)
    rgb = apply_light(rgb, np.asarray(dark).astype(np.float32) / 255, (30, 26, 26), 0.7)
    # warm amber-ish mineral veins
    veins = Ink()
    for _ in range(6):
        pts = wobble_path(rng, rng.uniform(0, S), rng.uniform(0, S), rng.uniform(0, 6.28), rng.uniform(120, 300), step=10, wiggle=0.2)
        veins.line(pts, rng.uniform(2, 4))
    rgb = apply_light(rgb, veins.mask(), (200, 130, 50), 0.6)
    rgb = brush_grain(rng, rgb, 6)
    ink = Ink()
    draw_cracks(rng, ink, 8, length=(40, 140), width=(1.5, 3))
    edges = np.clip(1 - (d2 - d1) / 3.5, 0, 1) * (periodic_noise(rng, 30) > -0.3)
    sh = (value < 0.4).astype(np.float32)
    h = hatch_mask(rng, spacing=6, width=2, angle=-1, cluster_scale=30, coverage=0.55, region=shadow_blur(sh))
    rgb = apply_ink(rgb, h, strength=0.5)
    rgb = apply_ink(rgb, np.maximum(edges, ink.mask()))
    return finish(soften(rgb, 0.6))


def tex_carpaint(rng):
    """Worn vehicle paint (tinted by the part color): near-white base so the paint color shows,
    chipped edges showing dark primer, scratches, mud spatter and light hatching."""
    v = bands(fbm(rng, [160, 60]), 3)
    rgb = palette(v, [(226, 226, 222), (236, 236, 232), (246, 246, 242)])
    rgb = brush_grain(rng, rgb, 4)
    ink = Ink()
    # paint chips (primer showing through)
    chips = Image.new("L", (S, S), 0)
    cd = ImageDraw.Draw(chips)
    for _ in range(28):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        n = rng.integers(5, 9)
        r = rng.uniform(3, 10)
        pts = [(cx + math.cos(a) * r * rng.uniform(0.5, 1.3), cy + math.sin(a) * r * rng.uniform(0.5, 1.3)) for a in np.linspace(0, 6.28, n + 1)[:-1]]
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                cd.polygon([(px + dx, py + dy) for px, py in pts], fill=255)
        ink.polygon(pts, width=2, alpha=200)
    rgb = apply_ink(rgb, np.asarray(chips).astype(np.float32) / 255, color=(70, 68, 64), strength=0.85)
    # scratches
    for _ in range(90):
        sx, sy = rng.uniform(0, S), rng.uniform(0, S)
        a = rng.uniform(-0.4, 0.4) + rng.choice([0, math.pi])
        L = rng.uniform(15, 70)
        ink.line([(sx, sy), (sx + math.cos(a) * L, sy + math.sin(a) * L)], 1.5, 170)
    # mud spatter
    mud = Image.new("L", (S, S), 0)
    md = ImageDraw.Draw(mud)
    for _ in range(260):
        mx, my = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.exponential(1.6) + 0.5
        md.ellipse((mx - r, my - r, mx + r, my + r), fill=int(rng.uniform(150, 255)))
    region = np.clip((fbm(rng, [90]) - 0.8) * 2, 0, 1)
    rgb = apply_ink(rgb, (np.asarray(mud).astype(np.float32) / 255) * region, color=(96, 74, 50), strength=0.8)
    h = hatch_mask(rng, spacing=9, width=2, angle=1, cluster_scale=50, coverage=0.12)
    rgb = apply_ink(rgb, h, strength=0.25)
    rgb = apply_ink(rgb, ink.mask(), strength=0.8)
    return finish(soften(rgb, 0.5))


def tex_gunmetal(rng):
    """Parkerized gun steel: dark matte with fine brushed grain, worn bright edges, light hatching."""
    y, x = np.mgrid[0:S, 0:S].astype(np.float32)
    grain = periodic_noise(rng, 1.2)
    grain = (grain + np.roll(grain, 1, 1) + np.roll(grain, 2, 1) + np.roll(grain, 3, 1) + np.roll(grain, 4, 1)) / 5
    v = bands(fbm(rng, [100, 30]) * 0.35 + grain * 0.65, 4)
    rgb = palette(v, [(170, 172, 176), (186, 188, 192), (202, 204, 208), (220, 222, 224)])
    rgb = brush_grain(rng, rgb, 4)
    hl = Ink()
    for _ in range(120):
        sx, sy = rng.uniform(0, S), rng.uniform(0, S)
        L = rng.uniform(10, 50)
        hl.line([(sx, sy), (sx + L, sy + rng.uniform(-3, 3))], 1.5)
    rgb = apply_light(rgb, hl.mask(), (250, 250, 250), 0.5)
    ink = Ink()
    for _ in range(40):
        sx, sy = rng.uniform(0, S), rng.uniform(0, S)
        a = rng.uniform(0, math.pi)
        L = rng.uniform(6, 24)
        ink.line([(sx, sy), (sx + math.cos(a) * L, sy + math.sin(a) * L)], 1.5, 160)
    sh = (v < 0.3).astype(np.float32)
    h = hatch_mask(rng, spacing=7, width=2, angle=1, cluster_scale=35, coverage=0.25, region=shadow_blur(sh))
    rgb = apply_ink(rgb, h, strength=0.35)
    rgb = apply_ink(rgb, ink.mask(), strength=0.7)
    return finish(soften(rgb, 0.5))


def tex_dino_scales(rng):
    """Cartoon dinosaur scales (tinted by the part color): near-white rounded scales, each with a
    lit top-left rim and an inked outline, a few bigger knobbly scutes, darker mottled patches
    and light hatching in the shadows."""
    n = 110
    d1, d2, cid, (vx, vy), pts = voronoi(rng, n=n)
    tone = 0.55 + ((np.sin(cid * 12.9898) * 43758.5453) % 1) * 0.35
    rim = np.clip(1 - (d2 - d1) / 16, 0, 1)
    side = np.where(vx + vy > 0, -1.0, 1.0)  # bottom-right of each scale = shadow side
    # each scale bulges: lighter in the middle, darker towards its edge
    bulge = np.clip(d1 / (S / math.sqrt(n)) - 0.25, 0, 1)
    v = tone + rim * side * 0.3 - bulge * 0.35
    v = np.where(v > 0.74, 1.0, np.where(v > 0.54, 0.72, np.where(v > 0.36, 0.45, 0.2)))
    rgb = palette(v, [(178, 178, 172), (212, 212, 206), (236, 236, 230), (252, 252, 246)])
    # darker dino spots / blotches (clusters of whole scales), still tinted by the part color
    spots = periodic_noise(rng, 55)
    spot_cells = np.isin(cid, np.unique(cid[spots > np.percentile(spots, 80)]))
    rgb = apply_ink(rgb, spot_cells.astype(np.float32), color=(120, 116, 110), strength=0.32)
    rgb = brush_grain(rng, rgb, 4)
    # bold cartoon outlines around every scale
    edges = np.clip(1 - (d2 - d1) / 4.5, 0, 1)
    sh = (v < 0.45).astype(np.float32)
    h = hatch_mask(rng, spacing=6, width=2, angle=1, cluster_scale=40, coverage=0.3, region=shadow_blur(sh))
    rgb = apply_ink(rgb, h, strength=0.3)
    rgb = apply_ink(rgb, edges, strength=0.85)
    return finish(soften(rgb, 0.6))


def tex_dino_hide(rng):
    """Cartoon dino underbelly / soft hide (tinted): pale skin with long wrinkle folds drawn in ink,
    soft lit ridges above each fold and tiny pores."""
    y, x = np.mgrid[0:S, 0:S].astype(np.float32)
    v = bands(fbm(rng, [120, 40]), 3)
    rgb = palette(v, [(214, 212, 206), (230, 228, 222), (244, 242, 236)])
    rgb = brush_grain(rng, rgb, 4)
    ink = Ink()
    lit = Ink()
    # wavy horizontal wrinkle folds
    for row in range(16):
        yy = row * S / 16 + rng.uniform(-8, 8)
        xx = rng.uniform(0, S)
        pts = []
        L = rng.uniform(260, 620)
        for i in range(int(L / 12)):
            px = xx + i * 12
            py = yy + math.sin((px / S) * math.pi * 6 + row) * 10 + rng.normal(0, 1.5)
            pts.append((px, py))
        for i in range(len(pts) - 1):
            k = math.sin(math.pi * i / max(1, len(pts) - 1))
            ink.line([pts[i], pts[i + 1]], 1.2 + 2.6 * k, 220)
            lit.line([(pts[i][0], pts[i][1] - 5), (pts[i + 1][0], pts[i + 1][1] - 5)], 1 + 2 * k, 180)
    rgb = apply_light(rgb, lit.mask(), (252, 252, 248), 0.6)
    pores = Image.new("L", (S, S), 0)
    pd = ImageDraw.Draw(pores)
    for _ in range(700):
        px, py = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(0.8, 2.0)
        pd.ellipse((px - r, py - r, px + r, py + r), fill=170)
    rgb = apply_ink(rgb, np.asarray(pores).astype(np.float32) / 255, strength=0.5)
    rgb = apply_ink(rgb, ink.mask(), strength=0.75)
    return finish(soften(rgb, 0.6))


TEXTURES = {
    "PaintBone": (tex_bone, 2.5),
    "PaintGranite": (tex_granite, 3.0),
    "PaintCarPaint": (tex_carpaint, 1.5),
    "PaintGunMetal": (tex_gunmetal, 1.5),
    "PaintMetal": (tex_metal, 3.0),
    "PaintRoof": (tex_roof, 3.0),
    "PaintRoad": (tex_road, 2.0),
    "PaintBrick": (tex_brick, 3.0),
    "PaintGrass": (lambda r: tex_grass(r, False), 2.0),
    "PaintLeafyGrass": (lambda r: tex_grass(r, True), 2.0),
    "PaintGround": (tex_ground, 2.5),
    "PaintRock": (tex_rock, 3.0),
    "PaintSlate": (lambda r: tex_rock(r, [(50, 54, 60), (78, 82, 90), (108, 112, 120), (140, 144, 150)], cells=18, strata=True), 3.0),
    "PaintMud": (tex_mud, 2.0),
    "PaintBasalt": (tex_basalt, 3.0),
    "PaintLava": (tex_lava, 2.5),
    "PaintCrystal": (tex_crystal, 2.5),
    "PaintDinoScales": (tex_dino_scales, 2.5),
    "PaintDinoHide": (tex_dino_hide, 2.0),
}


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    names = sys.argv[2:] or list(TEXTURES)
    for i, name in enumerate(names):
        fn, strength = TEXTURES[name]
        rng = np.random.default_rng(1000 + i * 17 + len(name))
        img = fn(rng)
        img.save(os.path.join(out, f"{name}_color.png"))
        normal_from(img, strength).save(os.path.join(out, f"{name}_normal.png"))
        sm = img.resize((384, 384), Image.LANCZOS)
        t = Image.new("RGB", (768, 768))
        for a in range(2):
            for b in range(2):
                t.paste(sm, (a * 384, b * 384))
        t.save(os.path.join(out, f"preview_{name}.png"))
        print("made", name)


if __name__ == "__main__":
    main()
