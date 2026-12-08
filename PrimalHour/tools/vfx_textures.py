"""PRIMAL HOUR - VFX texture generator (v119).

Makes every particle / beam / decal sprite the game's VFX library uses, from scratch, with
pure PIL (no numpy).  All sprites are original.  Most are white with alpha so the game can
tint them with ParticleEmitter.Color; a few (fire, explosion, scorch) bake their colours.

    py PrimalHour/tools/vfx_textures.py [out_dir]

Output: one PNG per sprite (default PrimalHour/assets/vfx).  Flipbooks are square sheets
(2x2 or 4x4 cells) for ParticleEmitter.FlipbookLayout.
"""

import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "assets", "vfx")
os.makedirs(OUT, exist_ok=True)
ONLY = set(sys.argv[2].split(",")) if len(sys.argv) > 2 else None

TAU = math.pi * 2


# ------------------------------------------------------------------------------------------ helpers
def clamp01(x):
    return 0.0 if x < 0 else (1.0 if x > 1 else x)


def smooth(e0, e1, x):
    t = clamp01((x - e0) / (e1 - e0))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def to_l(vals, w, h=None):
    h = h or w
    img = Image.new("L", (w, h))
    img.putdata([int(clamp01(v) * 255 + 0.5) for v in vals])
    return img


def field(w, fn, h=None):
    """fn(u, v) with u, v in [-1, 1] (v down)."""
    h = h or w
    out = []
    for y in range(h):
        v = (y + 0.5) / h * 2 - 1
        for x in range(w):
            u = (x + 0.5) / w * 2 - 1
            out.append(fn(u, v))
    return out


def field01(w, h, fn):
    """fn(u, v) with u, v in [0, 1]."""
    out = []
    for y in range(h):
        v = (y + 0.5) / h
        for x in range(w):
            u = (x + 0.5) / w
            out.append(fn(u, v))
    return out


WHITE_CACHE = {}


def white(w, h=None):
    h = h or w
    key = (w, h)
    if key not in WHITE_CACHE:
        WHITE_CACHE[key] = Image.new("L", (w, h), 255)
    return WHITE_CACHE[key]


def rgba_white(alpha):
    w = white(*alpha.size)
    return Image.merge("RGBA", (w, w, w, alpha))


def rgba_shade(shade, alpha):
    return Image.merge("RGBA", (shade, shade, shade, alpha))


def rgba_rgb(r, g, b, alpha):
    return Image.merge("RGBA", (r, g, b, alpha))


def noise_img(n, cells, seed):
    rnd = random.Random(seed)
    small = Image.new("L", (cells + 2, cells + 2))
    small.putdata([rnd.randint(0, 255) for _ in range((cells + 2) ** 2)])
    step = n / cells
    big = small.resize((int(round(step * (cells + 2))), int(round(step * (cells + 2)))), Image.BICUBIC)
    off = int(round(step))
    return big.crop((off, off, off + n, off + n))


def fbm_img(n, seed, base=4, octaves=5, persistence=0.55):
    acc = None
    total = 0.0
    amp = 1.0
    cells = base
    for o in range(octaves):
        layer = noise_img(n, max(2, cells), seed * 31 + o * 977)
        total += amp
        if acc is None:
            acc = layer
        else:
            acc = Image.blend(acc, layer, amp / total)
        amp *= persistence
        cells *= 2
    # stretch contrast
    lo, hi = acc.getextrema()
    if hi > lo:
        acc = acc.point(lambda p: int((p - lo) * 255 / (hi - lo)))
    return acc


def px(img):
    return list(img.get_flattened_data()) if hasattr(img, "get_flattened_data") else list(img.getdata())


def floats(img):
    return [p / 255 for p in px(img)]


def ramp(stops, t):
    t = clamp01(t)
    for i in range(len(stops) - 1):
        t0, c0 = stops[i]
        t1, c1 = stops[i + 1]
        if t <= t1:
            k = 0 if t1 == t0 else (t - t0) / (t1 - t0)
            return (lerp(c0[0], c1[0], k), lerp(c0[1], c1[1], k), lerp(c0[2], c1[2], k))
    return stops[-1][1]


def sheet(cells, grid):
    n = cells[0].size[0]
    out = Image.new("RGBA", (n * grid, n * grid), (255, 255, 255, 0))
    for i, c in enumerate(cells):
        out.paste(c, ((i % grid) * n, (i // grid) * n))
    return out


def save(name, img):
    path = os.path.join(OUT, name + ".png")
    img.save(path, optimize=True)
    print("wrote", name, img.size)


def supersample_mask(n, draw_fn, ss=4, blur=0):
    big = Image.new("L", (n * ss, n * ss), 0)
    draw_fn(ImageDraw.Draw(big), n * ss)
    if blur:
        big = big.filter(ImageFilter.GaussianBlur(blur * ss))
    return big.resize((n, n), Image.LANCZOS)


# ------------------------------------------------------------------------------------------ sprites
def glow():
    def f(u, v):
        d = math.hypot(u, v)
        a = 0.55 * math.exp(-((d / 0.2) ** 2)) + 0.45 * math.exp(-((d / 0.52) ** 2))
        return a * smooth(1.0, 0.82, d)

    save("glow", rgba_white(to_l(field(256, f), 256)))


def flare():
    def f(u, v):
        d = math.hypot(u, v)
        a = math.exp(-((d / 0.06) ** 2)) + 0.55 * math.exp(-((d / 0.2) ** 2)) + 0.2 * math.exp(-((d / 0.55) ** 2))
        return a * smooth(1.0, 0.85, d)

    save("flare", rgba_white(to_l(field(256, f), 256)))


def spark():
    def f(u, v):
        halo = math.exp(-((u / 0.09) ** 2) - ((v / 0.7) ** 2))
        core = math.exp(-((u / 0.03) ** 2) - ((v / 0.5) ** 2))
        return clamp01(0.55 * halo + 0.85 * core) * smooth(1.0, 0.85, abs(v))

    save("spark", rgba_white(to_l(field(256, f), 256)))


def star():
    def ray(a, b, w, length):
        k = 1 - abs(a) / length
        if k <= 0:
            return 0.0
        ww = w * (0.25 + 0.75 * k)
        return math.exp(-((b / ww) ** 2)) * k ** 1.6

    def f(u, v):
        d = math.hypot(u, v)
        main = max(ray(u, v, 0.045, 1.0), ray(v, u, 0.045, 1.0))
        p = (u + v) * 0.7071
        q = (u - v) * 0.7071
        diag = 0.5 * max(ray(p, q, 0.03, 0.5), ray(q, p, 0.03, 0.5))
        core = math.exp(-((d / 0.1) ** 2)) + 0.35 * math.exp(-((d / 0.32) ** 2))
        return clamp01(main + diag + core) * smooth(1.0, 0.9, d)

    save("star", rgba_white(to_l(field(256, f), 256)))


def impact():
    rnd = random.Random(7)
    rays = []
    count = 18
    for i in range(count):
        ang = i / count * TAU + rnd.uniform(-0.12, 0.12)
        length = rnd.uniform(0.55, 1.0) if i % 2 == 0 else rnd.uniform(0.35, 0.7)
        width = rnd.uniform(0.05, 0.1)
        rays.append((ang, length, width))

    def f(u, v):
        d = math.hypot(u, v)
        th = math.atan2(v, u)
        s = 0.0
        for ang, length, width in rays:
            if d >= length:
                continue
            da = (th - ang + math.pi) % TAU - math.pi
            if abs(da) > 1.2:
                continue
            lat = d * abs(math.sin(da))
            taper = width * (1 - d / length) + 0.004
            s = max(s, math.exp(-((lat / taper) ** 2)) * (1 - d / length) ** 0.7)
        core = math.exp(-((d / 0.2) ** 2)) + 0.25 * math.exp(-((d / 0.45) ** 2))
        return clamp01(0.95 * s + core) * smooth(1.0, 0.92, d)

    save("impact", rgba_white(to_l(field(256, f), 256)))


def ring():
    def f(u, v):
        d = math.hypot(u, v)
        rim = math.exp(-(((d - 0.84) / 0.05) ** 2))
        inner = 0.28 * smooth(0.25, 0.84, d) if d < 0.84 else 0.0
        return clamp01(rim + inner) * smooth(1.0, 0.94, d)

    save("ring", rgba_white(to_l(field(256, f), 256)))


def ring_thin():
    def f(u, v):
        d = math.hypot(u, v)
        rim = math.exp(-(((d - 0.88) / 0.03) ** 2)) + 0.35 * math.exp(-(((d - 0.86) / 0.09) ** 2))
        return clamp01(rim) * smooth(1.0, 0.96, d)

    save("ringThin", rgba_white(to_l(field(256, f), 256)))


def ring_dust():
    n = 512
    nz = floats(fbm_img(n, 41, base=6, octaves=6))
    nz2 = floats(fbm_img(n, 43, base=14, octaves=4))
    alpha = []
    shade = []
    i = 0
    for y in range(n):
        v = (y + 0.5) / n * 2 - 1
        for x in range(n):
            u = (x + 0.5) / n * 2 - 1
            d = math.hypot(u, v)
            a = nz[i]
            b = nz2[i]
            base = math.exp(-(((d - 0.7) / 0.2) ** 2)) + 0.35 * smooth(0.1, 0.6, d) * (d < 0.7)
            dens = base * (0.3 + 1.1 * a) + 0.12 * (b - 0.5)
            alpha.append(smooth(0.32, 0.85, dens) * smooth(1.0, 0.85, d) * 0.92)
            shade.append(0.66 + 0.26 * a + 0.1 * (b - 0.5))
            i += 1
    save("dustRing", rgba_shade(to_l(shade, n), to_l(alpha, n)))


def smoke():
    n = 256
    big = fbm_img(768, 11, base=3, octaves=6)
    big2 = fbm_img(768, 29, base=7, octaves=5)
    low = fbm_img(768, 13, base=2, octaves=3)
    cells = []
    for i in range(16):
        t = i / 15
        cs = int(560 * (1 - 0.38 * t))
        cx, cy = 384, 384 - int(70 * t)
        box = (cx - cs // 2, cy - cs // 2, cx + cs // 2, cy + cs // 2)
        n1 = floats(big.crop(box).resize((n, n), Image.BICUBIC))
        n2 = floats(big2.crop(box).resize((n, n), Image.BICUBIC))
        nl = floats(low.crop(box).resize((n, n), Image.BICUBIC))
        nb = floats(big.crop(box).resize((n, n), Image.BICUBIC).filter(ImageFilter.GaussianBlur(7)))
        R = 0.9 + 0.1 * (1 - (1 - t) ** 2)
        thr = 0.16 + 0.44 * t ** 1.35
        fade = 0.92 - 0.3 * t
        alpha = []
        shade = []
        k = 0
        last = n * n - 1
        for y in range(n):
            v = (y + 0.5) / n * 2 - 1
            for x in range(n):
                u = (x + 0.5) / n * 2 - 1
                d = math.hypot(u, v)
                dw = d / (0.62 + 0.6 * nl[k])
                radial = smooth(R, R * 0.3, dw)
                dens = radial * (0.16 + 1.1 * n1[k]) + 0.12 * (n2[k] - 0.5)
                alpha.append(smooth(thr, thr + 0.42, dens) * smooth(1.0, 0.92, d) * fade)
                # emboss: light from the upper left on the (blurred) noise height field
                lit = (nb[k] - nb[min(last, k + 9 * n + 9)]) * 4.0 + (n2[k] - 0.5) * 0.12
                shade.append(0.62 + 0.16 * (1 - v) * 0.5 + lit + 0.1 * radial)
                k += 1
        cells.append(rgba_shade(to_l(shade, n), to_l(alpha, n)))
    save("smoke", sheet(cells, 4))


def dust():
    n = 256
    nz = floats(fbm_img(n, 77, base=4, octaves=6))
    nz2 = floats(fbm_img(n, 78, base=9, octaves=4))
    alpha, shade = [], []
    k = 0
    for y in range(n):
        v = (y + 0.5) / n * 2 - 1
        for x in range(n):
            u = (x + 0.5) / n * 2 - 1
            d = math.hypot(u, v)
            dens = smooth(0.98, 0.4, d) * (0.38 + 0.9 * nz[k])
            alpha.append(smooth(0.24, 0.8, dens) * smooth(1.0, 0.9, d) * 0.9)
            shade.append(0.7 + 0.18 * (1 - v) * 0.5 + 0.2 * (nz2[k] - 0.5))
            k += 1
    save("dust", rgba_shade(to_l(shade, n), to_l(alpha, n)))


def flame_frames(baked):
    n = 256
    tall = fbm_img(1024, 101, base=5, octaves=6)
    warp = fbm_img(1024, 131, base=4, octaves=4)
    cells = []
    for i in range(16):
        t = i / 15
        oy = 1024 - 300 - int(i * 38)
        box = (300, oy - 300, 600, oy)
        n1 = floats(tall.crop(box).resize((n, n), Image.BICUBIC))
        n2 = floats(warp.crop(box).resize((n, n), Image.BICUBIC))
        scale = 0.7 + 0.3 * smooth(0.0, 0.25, t)
        thr = 0.24 + 0.36 * smooth(0.5, 1.0, t)
        lift = 0.3 * smooth(0.5, 1.0, t)
        al, cr, sh = [], [], []
        k = 0
        hb = 0.5 / 1.7
        for y in range(n):
            v = (y + 0.5) / n * 2 - 1
            for x in range(n):
                u = (x + 0.5) / n * 2 - 1
                vv = (v + lift) / scale
                h = (0.42 - vv) / 1.3
                uu = u / scale + 0.5 * (n2[k] - 0.5) * clamp01(h + 0.1) ** 0.8
                if h < 0:
                    hw = 0.5 * math.sqrt(clamp01(1 - (h / hb) ** 2))
                else:
                    hw = 0.5 * max(0.0, 1 - h) ** 0.7
                s = abs(uu) / hw if hw > 1e-4 else 9
                body = smooth(1.0, 0.0, s) * smooth(1.0, 0.85, h)
                hh = clamp01(h)
                dens = body * (1.0 - 0.6 * hh) + 0.95 * (n1[k] - 0.5) * (0.3 + 0.9 * hh)
                a = smooth(thr, thr + 0.2, dens) * smooth(1.0, 0.92, math.hypot(u, v))
                c = smooth(0.5, 0.92, dens)
                al.append(a)
                cr.append(c)
                k += 1
        alpha = to_l(al, n)
        if baked:
            stops = [(0, (190, 30, 4)), (0.3, (255, 96, 14)), (0.62, (255, 178, 52)), (1, (255, 250, 220))]
            rs, gs, bs = [], [], []
            for c, a in zip(cr, al):
                r, g, b = ramp(stops, 0.25 * a + 0.75 * c)
                rs.append(r / 255)
                gs.append(g / 255)
                bs.append(b / 255)
            cells.append(rgba_rgb(to_l(rs, n), to_l(gs, n), to_l(bs, n), alpha))
        else:
            cells.append(rgba_shade(to_l([0.62 + 0.38 * c for c in cr], n), alpha))
    return cells


def fire():
    save("fire", sheet(flame_frames(True), 4))


def flame():
    save("flame", sheet(flame_frames(False), 4))


def explosion():
    n = 256
    big = fbm_img(768, 211, base=4, octaves=6)
    big2 = fbm_img(768, 223, base=9, octaves=4)
    low = fbm_img(768, 227, base=2, octaves=3)
    stops = [
        (0.0, (48, 44, 42)),
        (0.18, (74, 60, 52)),
        (0.33, (140, 52, 16)),
        (0.5, (240, 100, 22)),
        (0.7, (255, 176, 60)),
        (0.88, (255, 236, 160)),
        (1.0, (255, 252, 236)),
    ]
    cells = []
    for i in range(16):
        t = i / 15
        cs = int(600 * (1 - 0.4 * t))
        cx, cy = 384, 384 - int(40 * t)
        n1 = floats(big.crop((cx - cs // 2, cy - cs // 2, cx + cs // 2, cy + cs // 2)).resize((n, n), Image.BICUBIC))
        n2 = floats(big2.crop((cx - cs // 2, cy - cs // 2, cx + cs // 2, cy + cs // 2)).resize((n, n), Image.BICUBIC))
        nl = floats(low.crop((cx - cs // 2, cy - cs // 2, cx + cs // 2, cy + cs // 2)).resize((n, n), Image.BICUBIC))
        nb = floats(big.crop((cx - cs // 2, cy - cs // 2, cx + cs // 2, cy + cs // 2)).resize((n, n), Image.BICUBIC).filter(ImageFilter.GaussianBlur(7)))
        R = 0.6 + 0.38 * (1 - (1 - t) ** 2.4)
        thr = 0.12 + 0.48 * t ** 1.6
        heat_k = 1.35 - 1.45 * t
        rs, gs, bs, al = [], [], [], []
        k = 0
        for y in range(n):
            v = (y + 0.5) / n * 2 - 1
            for x in range(n):
                u = (x + 0.5) / n * 2 - 1
                d = math.hypot(u, v)
                dw = d / (0.74 + 0.5 * nl[k])
                radial = smooth(R, R * 0.35, dw)
                dens = radial * (0.3 + 1.0 * n1[k]) + 0.1 * (n2[k] - 0.5)
                heat = clamp01(dens * heat_k + 0.4 * (1 - t) ** 2 * smooth(R * 0.8, 0, d))
                lit = (nb[k] - nb[min(n * n - 1, k + 9 * n + 9)]) * 3.5
                smoke_shade = 0.85 + 0.35 * (1 - v) * 0.5 + 0.25 * (n2[k] - 0.5) + lit * 1.4
                r, g, b = ramp(stops, clamp01(heat + lit * 0.5))
                if heat < 0.33:
                    r, g, b = r * smoke_shade, g * smoke_shade, b * smoke_shade
                rs.append(r / 255)
                gs.append(g / 255)
                bs.append(b / 255)
                al.append(smooth(thr, thr + 0.25, dens) * smooth(1.0, 0.9, d) * (1 - 0.35 * smooth(0.7, 1, t)))
                k += 1
        cells.append(rgba_rgb(to_l(rs, n), to_l(gs, n), to_l(bs, n), to_l(al, n)))
    save("explosion", sheet(cells, 4))


def muzzle():
    n = 256
    cells = []
    for variant in range(4):
        rnd = random.Random(300 + variant)
        petals = []
        count = rnd.choice([5, 6, 7])
        base = rnd.uniform(0, TAU)
        for i in range(count):
            ang = base + i / count * TAU + rnd.uniform(-0.2, 0.2)
            petals.append((ang, rnd.uniform(0.6, 1.0), rnd.uniform(0.13, 0.22)))

        def f(u, v):
            d = math.hypot(u, v)
            th = math.atan2(v, u)
            s = 0.0
            for ang, length, width in petals:
                if d >= length:
                    continue
                da = (th - ang + math.pi) % TAU - math.pi
                if abs(da) > 1.3:
                    continue
                along = d * math.cos(da)
                lat = d * abs(math.sin(da))
                k = 1 - along / length
                w = width * math.sin(math.pi * clamp01(along / length) * 0.9 + 0.25) * (0.4 + 0.6 * k)
                s = max(s, math.exp(-((lat / max(w, 0.01)) ** 2)) * k ** 0.5)
            core = math.exp(-((d / 0.22) ** 2)) + 0.3 * math.exp(-((d / 0.5) ** 2))
            return clamp01(0.85 * s + core) * smooth(1.0, 0.9, d)

        cells.append(rgba_white(to_l(field(n, f), n)))
    save("muzzle", sheet(cells, 2))


def beam_slash():
    w, h = 512, 128
    rnd = random.Random(19)
    lines = [rnd.random() for _ in range(h)]
    # smooth the streak noise a little
    sl = [(lines[max(0, i - 1)] + lines[i] * 2 + lines[min(h - 1, i + 1)]) / 4 for i in range(h)]

    def f(u, v):
        edge = math.exp(-(((v - 0.2) / 0.07) ** 2))
        body = 0.6 * smooth(0.98, 0.22, v) * smooth(0.04, 0.2, v)
        streak = 0.72 + 0.28 * sl[min(h - 1, int(v * h))]
        head = (u ** 1.7) * smooth(1.0, 0.94, u)
        return clamp01((edge + body * streak) * head * 1.15)

    save("slash", rgba_white(to_l(field01(w, h, f), w, h)))


def beam_tracer():
    w, h = 256, 64

    def f(u, v):
        core = math.exp(-(((v - 0.5) / 0.08) ** 2))
        halo = 0.45 * math.exp(-(((v - 0.5) / 0.26) ** 2))
        along = (0.3 + 0.7 * u ** 0.8) * smooth(1.0, 0.97, u) * smooth(0.0, 0.04, u)
        return clamp01((core + halo) * along)

    save("tracer", rgba_white(to_l(field01(w, h, f), w, h)))


def beam_trail():
    w, h = 256, 64
    rnd = random.Random(23)
    sl = [rnd.random() for _ in range(h)]

    def f(u, v):
        prof = math.exp(-(((v - 0.5) / 0.3) ** 2))
        streak = 0.65 + 0.35 * sl[min(h - 1, int(v * h))]
        return clamp01(prof * streak * smooth(0.0, 0.08, u) * smooth(1.0, 0.92, u))

    save("trail", rgba_white(to_l(field01(w, h, f), w, h)))


def beam_pillar():
    w, h = 256, 64

    def f(u, v):
        prof = math.exp(-(((v - 0.5) / 0.22) ** 2)) * 0.8 + 0.4 * math.exp(-(((v - 0.5) / 0.06) ** 2))
        return clamp01(prof * (1 - u) ** 1.4 * smooth(0.0, 0.05, u))

    save("pillar", rgba_white(to_l(field01(w, h, f), w, h)))


def lightning(name, seed):
    w, h = 512, 128
    ss = 2
    rnd = random.Random(seed)

    def bolt(p0, p1, amp, depth):
        pts = [p0, p1]
        for _ in range(depth):
            nxt = [pts[0]]
            for a, b in zip(pts, pts[1:]):
                mx = (a[0] + b[0]) / 2
                my = (a[1] + b[1]) / 2 + rnd.uniform(-amp, amp)
                nxt += [(mx, my), b]
            pts = nxt
            amp *= 0.55
        return pts

    main = bolt((0, h * ss / 2), (w * ss, h * ss / 2), h * ss * 0.32, 7)
    core = Image.new("L", (w * ss, h * ss), 0)
    halo = Image.new("L", (w * ss, h * ss), 0)
    dc = ImageDraw.Draw(core)
    dh = ImageDraw.Draw(halo)
    dc.line(main, fill=255, width=6, joint="curve")
    dh.line(main, fill=255, width=14, joint="curve")
    for _ in range(4):
        i = rnd.randint(10, len(main) - 30)
        sx, sy = main[i]
        ang = rnd.uniform(-0.9, 0.9)
        length = rnd.uniform(60, 180) * ss
        ex = sx + math.cos(ang) * length
        ey = sy + math.sin(ang) * length * 0.6
        ey = max(4, min(h * ss - 4, ey))
        br = bolt((sx, sy), (ex, ey), 20 * ss, 5)
        dc.line(br, fill=210, width=3, joint="curve")
        dh.line(br, fill=150, width=9, joint="curve")
    halo = halo.filter(ImageFilter.GaussianBlur(10 * ss))
    core = core.filter(ImageFilter.GaussianBlur(0.8 * ss))
    a = Image.eval(Image.blend(core, halo, 0.0), lambda p: p)
    combo = Image.new("L", core.size)
    combo.putdata([min(255, max(c, int(hh * 1.5))) for c, hh in zip(px(core), px(halo))])
    combo = combo.resize((w, h), Image.LANCZOS)
    # fade both ends slightly so chained beams blend
    vals = floats(combo)
    out = []
    for y in range(h):
        for x in range(w):
            u = (x + 0.5) / w
            out.append(vals[y * w + x] * smooth(0.0, 0.03, u) * smooth(1.0, 0.97, u))
    save(name, rgba_white(to_l(out, w, h)))


def rock_cells(shard):
    n = 256
    cells = []
    for variant in range(4):
        rnd = random.Random((900 if shard else 500) + variant)
        ss = 4
        N = n * ss
        c = N / 2
        if shard:
            tall = rnd.uniform(0.75, 0.92)
            wide = rnd.uniform(0.2, 0.32)
            tilt = rnd.uniform(-0.35, 0.35)
            raw = [(0, -tall), (wide, rnd.uniform(-0.1, 0.15)), (rnd.uniform(-0.05, 0.05), tall * rnd.uniform(0.7, 0.95)), (-wide * rnd.uniform(0.8, 1.1), rnd.uniform(-0.2, 0.1))]
            ca, sa = math.cos(tilt), math.sin(tilt)
            verts = [(c + (x * ca - y * sa) * c, c + (x * sa + y * ca) * c) for x, y in raw]
        else:
            k = rnd.randint(6, 8)
            verts = []
            for i in range(k):
                ang = i / k * TAU + rnd.uniform(-0.25, 0.25)
                r = rnd.uniform(0.55, 0.86) * c
                verts.append((c + math.cos(ang) * r, c + math.sin(ang) * r * rnd.uniform(0.75, 1.0)))
        mask = Image.new("L", (N, N), 0)
        ImageDraw.Draw(mask).polygon(verts, fill=255)
        shade = Image.new("L", (N, N), 0)
        ds = ImageDraw.Draw(shade)
        cx = sum(p[0] for p in verts) / len(verts) - 0.12 * c
        cy = sum(p[1] for p in verts) / len(verts) - 0.16 * c
        light = (-0.55, -0.83)
        for a, b in zip(verts, verts[1:] + verts[:1]):
            mx, my = (a[0] + b[0]) / 2 - cx, (a[1] + b[1]) / 2 - cy
            ln = math.hypot(mx, my) or 1
            dot = (mx / ln) * light[0] + (my / ln) * light[1]
            s = (0.62 + 0.36 * dot) if not shard else (0.72 + 0.28 * dot)
            ds.polygon([(cx, cy), a, b], fill=int(clamp01(s) * 255))
        if shard:
            ds.line([verts[0], (cx, cy), verts[2]], fill=255, width=int(3 * ss))
        else:
            inner = [(cx + (p[0] - cx) * 0.45, cy + (p[1] - cy) * 0.45) for p in verts]
            ds.polygon(inner, fill=int(0.9 * 255))
        ds.line(verts + [verts[0]], fill=int(0.3 * 255) if not shard else int(0.95 * 255), width=int(2.5 * ss))
        mask = mask.resize((n, n), Image.LANCZOS)
        shade = shade.resize((n, n), Image.LANCZOS)
        cells.append(rgba_shade(shade, mask))
    return cells


def debris():
    save("debris", sheet(rock_cells(False), 2))


def shards():
    save("shards", sheet(rock_cells(True), 2))


def splash():
    n = 256
    cells = []
    for variant in range(4):
        rnd = random.Random(600 + variant)

        def draw(d, N):
            c = N / 2
            base_y = N * 0.8
            d.ellipse((N * 0.12, base_y - N * 0.07, N * 0.88, base_y + N * 0.07), fill=200)
            spikes = rnd.randint(6, 9)
            for i in range(spikes):
                x = N * (0.18 + 0.64 * (i + rnd.uniform(-0.3, 0.3)) / (spikes - 1))
                lean = (x - c) / c
                height = N * rnd.uniform(0.3, 0.62) * (1 - 0.35 * abs(lean))
                tipx = x + lean * N * 0.12
                tipy = base_y - height
                wd = N * rnd.uniform(0.035, 0.06)
                d.polygon([(x - wd, base_y), (x + wd, base_y), (tipx, tipy)], fill=235)
                r = wd * rnd.uniform(0.7, 1.1)
                d.ellipse((tipx - r, tipy - r * 1.6 - r, tipx + r, tipy - r * 1.6 + r), fill=255)
                if rnd.random() < 0.6:
                    r2 = r * 0.6
                    yy = tipy - r * 5 - rnd.uniform(0, N * 0.06)
                    xx = tipx + lean * N * 0.05
                    d.ellipse((xx - r2, yy - r2, xx + r2, yy + r2), fill=255)

        mask = supersample_mask(n, draw, ss=4)
        shade = to_l(field(n, lambda u, v: 0.75 + 0.25 * (1 - v) * 0.5), n)
        cells.append(rgba_shade(shade, mask))
    save("splash", sheet(cells, 2))


def droplet():
    n = 128

    def draw(d, N):
        c = N / 2
        r = N * 0.26
        cy = N * 0.66
        d.ellipse((c - r, cy - r, c + r, cy + r), fill=255)
        d.polygon([(c - r * 0.92, cy - r * 0.35), (c + r * 0.92, cy - r * 0.35), (c, N * 0.08)], fill=255)

    mask = supersample_mask(n, draw)

    def sh(u, v):
        hl = math.exp(-(((u + 0.17) / 0.1) ** 2) - (((v - 0.2) / 0.14) ** 2))
        return 0.72 + 0.28 * hl + 0.1 * (1 - v) * 0.5

    save("droplet", rgba_shade(to_l(field(n, sh), n), mask))


def plus():
    n = 256

    def draw(d, N):
        c = N / 2
        arm = N * 0.13
        ln = N * 0.33
        d.rounded_rectangle((c - arm, c - ln, c + arm, c + ln), radius=arm * 0.6, fill=255)
        d.rounded_rectangle((c - ln, c - arm, c + ln, c + arm), radius=arm * 0.6, fill=255)

    shape = supersample_mask(n, draw)
    halo = shape.filter(ImageFilter.GaussianBlur(14))
    out = Image.new("L", (n, n))
    out.putdata([min(255, max(s, int(hh * 0.85))) for s, hh in zip(px(shape), px(halo))])
    save("plus", rgba_white(out))


def leaf():
    n = 256
    cells = []
    for variant in range(4):
        rnd = random.Random(700 + variant)
        ss = 4
        N = n * ss
        width = rnd.uniform(0.2, 0.32)
        bend = rnd.uniform(-0.12, 0.12)
        ang = rnd.uniform(-0.6, 0.6)
        ca, sa = math.cos(ang), math.sin(ang)

        def P(t, side):
            y = 0.8 - 1.6 * t
            x = bend * math.sin(math.pi * t) + side * width * max(0.0, math.sin(math.pi * t)) ** 0.75
            return (N / 2 + (x * ca - y * sa) * N / 2 * 0.92, N / 2 + (x * sa + y * ca) * N / 2 * 0.92)

        left = [P(i / 40, -1) for i in range(41)]
        right = [P(i / 40, 1) for i in range(41)]
        mid = [P(i / 40, 0) for i in range(41)]
        mask = Image.new("L", (N, N), 0)
        dm = ImageDraw.Draw(mask)
        dm.polygon(left + right[::-1], fill=255)
        stem_end = P(-0.12, 0)
        dm.line([mid[0], stem_end], fill=255, width=int(2.5 * ss))
        shade = Image.new("L", (N, N), 0)
        dsh = ImageDraw.Draw(shade)
        dsh.polygon(left + mid[::-1], fill=int(0.92 * 255))
        dsh.polygon(right + mid[::-1], fill=int(0.7 * 255))
        dsh.line(mid, fill=255, width=int(2 * ss))
        dsh.line([mid[0], stem_end], fill=int(0.8 * 255), width=int(2.5 * ss))
        for i in range(6, 36, 6):
            a = mid[i]
            dsh.line([a, left[min(40, i + 4)]], fill=int(0.98 * 255), width=int(1.2 * ss))
            dsh.line([a, right[min(40, i + 4)]], fill=int(0.82 * 255), width=int(1.2 * ss))
        cells.append(rgba_shade(shade.resize((n, n), Image.LANCZOS), mask.resize((n, n), Image.LANCZOS)))
    save("leaf", sheet(cells, 2))


def swirl():
    def f(u, v):
        d = math.hypot(u, v)
        th = math.atan2(v, u)
        arms = 0.5 + 0.5 * math.cos(3 * th - 9 * d)
        s = arms ** 5 * smooth(0.08, 0.35, d) * smooth(1.0, 0.6, d)
        core = 0.8 * math.exp(-((d / 0.16) ** 2))
        return clamp01(s + core) * smooth(1.0, 0.9, d)

    save("swirl", rgba_white(to_l(field(256, f), 256)))


def crack():
    n = 512
    ss = 2
    N = n * ss
    rnd = random.Random(1200)
    img = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(img)

    def walk(x, y, ang, length, width, depth):
        steps = int(length / (N * 0.02))
        for s in range(steps):
            ang += rnd.uniform(-0.45, 0.45)
            step = N * 0.02
            nx, ny = x + math.cos(ang) * step, y + math.sin(ang) * step
            w = max(1, int(width * (1 - s / steps) + 1))
            d.line([(x, y), (nx, ny)], fill=255, width=w)
            x, y = nx, ny
            if depth < 2 and rnd.random() < 0.12:
                walk(x, y, ang + rnd.choice([-1, 1]) * rnd.uniform(0.5, 1.0), length * 0.45 * (1 - s / steps), width * 0.6, depth + 1)
            if math.hypot(x - N / 2, y - N / 2) > N * 0.47:
                break

    count = 9
    for i in range(count):
        ang = i / count * TAU + rnd.uniform(-0.25, 0.25)
        start = N * 0.06
        walk(N / 2 + math.cos(ang) * start, N / 2 + math.sin(ang) * start, ang, N * rnd.uniform(0.3, 0.45), 9 * ss, 0)
    d.ellipse((N / 2 - N * 0.07, N / 2 - N * 0.07, N / 2 + N * 0.07, N / 2 + N * 0.07), fill=140)
    img = img.filter(ImageFilter.GaussianBlur(0.8 * ss)).resize((n, n), Image.LANCZOS)
    halo = img.filter(ImageFilter.GaussianBlur(5))
    out = Image.new("L", (n, n))
    out.putdata([min(255, max(a, int(b * 0.7))) for a, b in zip(px(img), px(halo))])
    save("crack", rgba_white(out))


def scorch():
    n = 512
    nz = floats(fbm_img(n, 1300, base=5, octaves=6))
    al, rs = [], []
    k = 0
    for y in range(n):
        v = (y + 0.5) / n * 2 - 1
        for x in range(n):
            u = (x + 0.5) / n * 2 - 1
            d = math.hypot(u, v)
            dens = smooth(1.0, 0.1, d) * (0.45 + 0.8 * nz[k])
            al.append(smooth(0.3, 0.8, dens) * 0.88 * smooth(1.0, 0.9, d))
            rs.append(0.1 + 0.08 * nz[k])
            k += 1
    r = to_l(rs, n)
    g = to_l([x * 0.85 for x in rs], n)
    b = to_l([x * 0.75 for x in rs], n)
    save("scorch", rgba_rgb(r, g, b, to_l(al, n)))


def claw():
    n = 256

    def draw(d, N):
        for i in range(3):
            off = (i - 1) * 0.24
            pts = []
            for s in range(240):
                t = s / 239
                x = -0.55 + 1.05 * t + off
                y = -0.7 + 1.4 * t
                bow = 0.12 * math.sin(math.pi * t)
                x, y = x - bow * 0.7, y + bow * 0.7
                r = 0.075 * math.sin(math.pi * t) ** 0.8 * (1.0 if i == 1 else 0.85)
                pts.append((x, y, r))
            for x, y, r in pts:
                px, py, pr = N / 2 + x * N / 2, N / 2 + y * N / 2, r * N / 2
                if pr > 0.5:
                    d.ellipse((px - pr, py - pr, px + pr, py + pr), fill=255)

    shape = supersample_mask(n, draw)
    halo = shape.filter(ImageFilter.GaussianBlur(8))
    out = Image.new("L", (n, n))
    out.putdata([min(255, max(s, int(hh * 0.9))) for s, hh in zip(px(shape), px(halo))])
    save("claw", rgba_white(out))


def bubble():
    def f(u, v):
        d = math.hypot(u, v)
        rim = math.exp(-(((d - 0.84) / 0.07) ** 2)) * 0.85
        fill = 0.12 * smooth(0.84, 0.3, d) + 0.18 * smooth(0.3, 0.84, d) * (d < 0.84)
        hl = math.exp(-(((u + 0.36) / 0.13) ** 2) - (((v + 0.36) / 0.1) ** 2))
        return clamp01(rim + fill + hl) * smooth(1.0, 0.95, d)

    save("bubble", rgba_white(to_l(field(128, f), 128)))


def orb():
    """Energy orb: bright core, crackling fbm shell."""
    n = 256
    nz = floats(fbm_img(n, 1500, base=6, octaves=5))
    out = []
    k = 0
    for y in range(n):
        v = (y + 0.5) / n * 2 - 1
        for x in range(n):
            u = (x + 0.5) / n * 2 - 1
            d = math.hypot(u, v)
            shell = math.exp(-(((d - 0.6) / 0.22) ** 2)) * (0.3 + 1.2 * nz[k] ** 2)
            core = math.exp(-((d / 0.3) ** 2))
            out.append(clamp01(shell * 0.8 + core) * smooth(1.0, 0.85, d))
            k += 1
    save("orb", rgba_white(to_l(out, n)))


def wisp():
    """Soft curled streak for wind / speed / ghost wisps."""
    n = 256

    def draw(d, N):
        pts = []
        for s in range(80):
            t = s / 79
            ang = -2.2 + 2.6 * t
            r = 0.75 - 0.25 * t
            pts.append((N / 2 + math.cos(ang) * r * N / 2, N / 2 + math.sin(ang) * r * N / 2 * 0.8, t))
        for x, y, t in pts:
            rr = N * 0.05 * math.sin(math.pi * t) ** 0.9
            if rr > 0.5:
                d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=int(255 * (0.4 + 0.6 * t)))

    shape = supersample_mask(n, draw, blur=2)
    save("wisp", rgba_white(shape))


SPRITES = {
    "glow": glow,
    "flare": flare,
    "spark": spark,
    "star": star,
    "impact": impact,
    "ring": ring,
    "ringThin": ring_thin,
    "dustRing": ring_dust,
    "smoke": smoke,
    "dust": dust,
    "fire": fire,
    "flame": flame,
    "explosion": explosion,
    "muzzle": muzzle,
    "slash": beam_slash,
    "tracer": beam_tracer,
    "trail": beam_trail,
    "pillar": beam_pillar,
    "lightning1": lambda: lightning("lightning1", 4001),
    "lightning2": lambda: lightning("lightning2", 4002),
    "debris": debris,
    "shards": shards,
    "splash": splash,
    "droplet": droplet,
    "plus": plus,
    "leaf": leaf,
    "swirl": swirl,
    "crack": crack,
    "scorch": scorch,
    "claw": claw,
    "bubble": bubble,
    "orb": orb,
    "wisp": wisp,
}

if __name__ == "__main__":
    for name, fn in SPRITES.items():
        if ONLY and name not in ONLY:
            continue
        fn()
