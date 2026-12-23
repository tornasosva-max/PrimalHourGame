# paint_backdrop.py (v167): the loading screen's painted world, in three layers that drift apart.
#   py paint_backdrop.py <outdir>       sky.png (1024x576), hills.png (1024x576, see-through sky), jungle.png (1024x576)
import sys, os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
W, H, K = 1024, 576, 2  # painted twice as big, then shrunk


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def canvas():
    return Image.new("RGBA", (W * K, H * K), (0, 0, 0, 0))


def poly(im, pts, col):
    ImageDraw.Draw(im).polygon([(x * K, y * K) for x, y in pts], fill=(*rgb(col), 255))


def ell(im, x, y, rx, ry, col, a=255):
    ImageDraw.Draw(im).ellipse([(x - rx) * K, (y - ry) * K, (x + rx) * K, (y + ry) * K], fill=(*rgb(col), a))


def save(im, name):
    im = im.resize((W, H), Image.LANCZOS)
    n = np.array(im)
    if name != "sky":  # colour under see-through pixels: no pale rims
        solid = n[..., 3] > 0
        n[~solid, :3] = (40, 30, 110)
        Image.fromarray(n).save(os.path.join(OUT, name + ".png"))
    else:
        im.convert("RGB").save(os.path.join(OUT, name + ".png"))


# sky: night blue -> violet -> hot pink -> orange, in comic bands
stops = [(0, "2a1f9e"), (0.28, "5a2fd6"), (0.52, "c23fd0"), (0.72, "ff5f8f"), (0.88, "ff9a4d"), (1, "ffd257")]
sky = canvas()
d = ImageDraw.Draw(sky)
for y in range(H * K):
    t = min(1, y / (H * K) / 0.78)
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        if t <= b:
            k = (t - a) / (b - a)
            d.line([(0, y), (W * K, y)], fill=tuple(round(p + (q - p) * k) for p, q in zip(rgb(ca), rgb(cb))) + (255,))
            break
SX, SY = 512, 330
for r, c, a in ((330, "ffb060", 40), (250, "ffc870", 60), (185, "ffe08a", 90)):
    lay = canvas()
    ell(lay, SX, SY, r, r, c, a)
    sky.alpha_composite(lay)
ell(sky, SX, SY, 128, 128, "fff0a0")
ell(sky, SX, SY, 112, 112, "fffbe0")
g = random.Random(5)
for _ in range(70):
    x, y = g.uniform(0, W), g.uniform(0, 190)
    r = g.choice((0.9, 1.2, 1.8, 2.4))
    ell(sky, x, y, r, r, "ffffff", int(220 * (1 - y / 230)))


def cloud(im, x, y, s, top, low):
    for col, dy in ((low, 6 * s), (top, 0)):
        for dx, dz, r in ((-58, 4, 20), (-32, -8, 28), (4, -16, 34), (40, -6, 28), (68, 5, 18)):
            ell(im, x + dx * s, y + dz * s + dy, r * s, r * s * 0.86, col)
        ImageDraw.Draw(im).rounded_rectangle([(x - 78 * s) * K, (y + 0 * s + dy) * K, (x + 86 * s) * K, (y + 22 * s + dy) * K], 11 * s * K, fill=(*rgb(col), 255))


for x, y, s in ((150, 150, 0.9), (880, 120, 1.1), (330, 235, 0.55), (735, 250, 0.6), (40, 290, 0.7), (985, 285, 0.75)):
    cloud(sky, x, y, s, "ffc2e6", "e07ad8")
save(sky, "sky")


def ridge(im, base, amp, seed, col, lit=None, step=8, freq=1.0):
    g = random.Random(seed)
    ph = [g.uniform(0, 6.28) for _ in range(4)]

    def f(x):
        u = x / W * 6.28 * freq
        return base - amp * (0.5 * math.sin(u * 1.0 + ph[0]) + 0.3 * math.sin(u * 2.3 + ph[1]) + 0.2 * math.sin(u * 4.1 + ph[2]))

    xs = range(-20, W + 21, step)
    if lit:
        poly(im, [(x, f(x)) for x in xs] + [(W + 20, H), (-20, H)], lit)
        poly(im, [(x, f(x) + 7) for x in xs] + [(W + 20, H), (-20, H)], col)
    else:
        poly(im, [(x, f(x)) for x in xs] + [(W + 20, H), (-20, H)], col)
    return f


hills = canvas()
# the volcano, off to the right, with a lava river
v = [(640, 470), (752, 262), (772, 250), (836, 250), (856, 262), (985, 470)]
poly(hills, v, "5b2a9e")
poly(hills, [(752, 262), (772, 250), (800, 250), (770, 330), (700, 470), (640, 470)], "7a3cc4")
poly(hills, [(752, 264), (772, 251), (836, 251), (856, 264), (846, 286), (832, 274), (822, 330), (806, 282), (792, 366), (780, 290), (766, 306)], "ff6a2a")
poly(hills, [(770, 258), (838, 258), (828, 268), (812, 266), (794, 300), (786, 268)], "ffd23a")
for x, y, r, c in ((800, 222, 26, "b06ae6"), (826, 196, 32, "c488f0"), (796, 164, 38, "d8a4f8"), (842, 140, 30, "e8c0ff")):
    ell(hills, x, y, r, r * 0.86, c)
# table mountains on the left
poly(hills, [(40, 470), (92, 300), (196, 292), (232, 470)], "6a34b4")
poly(hills, [(40, 470), (92, 300), (130, 298), (104, 470)], "8a4cd4")
poly(hills, [(210, 470), (246, 350), (322, 346), (356, 470)], "5b2a9e")
poly(hills, [(210, 470), (246, 350), (274, 348), (256, 470)], "7a3cc4")
ridge(hills, 418, 26, 3, "3c3fb4", "5f6be0", freq=1.2)
ridge(hills, 452, 22, 8, "1f7f8f", "35b9a8", freq=1.4)


def palm(im, x, y, s, lean, trunk="7a3f8f", leaf="1c9a6c", lit="3fd07c"):
    pts = [(x + lean * s * (i / 8) ** 1.6, y - 120 * s * i / 8) for i in range(9)]
    for i, (px, py) in enumerate(pts):
        ell(im, px, py, (8 - i * 0.4) * s, 9 * s, trunk)
    tx, ty = pts[-1]
    for a in (-165, -130, -95, -55, -20, 12, 192):
        for col, k in ((leaf, 1.0), (lit, 0.72)):
            t = math.radians(a)
            L = 66 * s
            up, dn = [], []
            for i in range(9):
                u = i / 8
                cx, cy = tx + math.cos(t) * L * u, ty + math.sin(t) * L * u * 0.8 + 46 * s * u * u
                w = 12 * s * math.sin(math.pi * min(1, u * 0.93 + 0.07)) * k
                up.append((cx, cy - w))
                dn.append((cx, cy + w * 0.5))
            poly(im, up + dn[::-1], col)
    for dx in (-5, 6):
        ell(im, tx + dx * s, ty + 6 * s, 6 * s, 6 * s, "ff8a3a")


for x, y, s, l in ((300, 450, 0.75, 20), (368, 446, 0.55, -14), (640, 452, 0.62, 12), (706, 448, 0.8, -18)):
    palm(hills, x, y, s, l)
ridge(hills, 492, 15, 21, "17a55c", "4fe07a", freq=1.7)
save(hills, "hills")

jungle = canvas()
f = ridge(jungle, 512, 12, 33, "0f7f58", "2fcf72", freq=1.3)
ridge(jungle, 548, 8, 40, "0b5f52", "159a68", freq=2.0)


def bush(im, x, y, s, c, lit):
    for dx, dy, r in ((-34, 6, 24), (-10, -10, 30), (22, -4, 28), (44, 8, 20)):
        ell(im, x + dx * s, y + dy * s, r * s, r * s, c)
    for dx, dy, r in ((-14, -18, 15), (20, -12, 13), (-38, -1, 10)):
        ell(im, x + dx * s, y + dy * s, r * s, r * s * 0.8, lit)


g = random.Random(9)
for x in range(-10, W + 60, 74):
    bush(jungle, x + g.uniform(-14, 14), 556 + g.uniform(-6, 8), g.uniform(0.8, 1.15), "0b5f52", "17a86c")


def bigleaf(im, x, y, ang, s, c, lit):
    t = math.radians(ang)
    ca, sa = math.cos(t), math.sin(t)

    def at(u, v):
        return x + (u * ca - v * sa) * s, y + (u * sa + v * ca) * s

    pts = [(0, 0), (50, -44), (130, -56), (215, -30), (262, 0), (215, 30), (130, 56), (50, 44)]
    sm = []
    for i in range(len(pts)):
        a, b, c2, d2 = pts[i - 1], pts[i], pts[(i + 1) % len(pts)], pts[(i + 2) % len(pts)]
        for k in range(8):
            q = k / 8
            sm.append(tuple(0.5 * (2 * b[j] + (c2[j] - a[j]) * q + (2 * a[j] - 5 * b[j] + 4 * c2[j] - d2[j]) * q * q + (3 * b[j] - a[j] - 3 * c2[j] + d2[j]) * q ** 3) for j in (0, 1)))
    poly(im, [at(*p) for p in sm], c)
    poly(im, [at(u, v * 0.9 - 4) for u, v in sm if v <= 0.5], lit)
    ImageDraw.Draw(im).line([tuple(k * K for k in at(0, 0)), tuple(k * K for k in at(246, 0))], fill=(*rgb(c), 255), width=int(6 * s * K))


for x, y, a, s in ((-30, 610, -78, 0.95), (-40, 600, -44, 0.95), (-30, 600, -16, 0.8), (1054, 610, -102, 0.95), (1064, 600, -136, 0.95), (1054, 600, -164, 0.8)):
    bigleaf(jungle, x, y, a, s, "0a4f58", "14907a")
save(jungle, "jungle")

look = Image.open(os.path.join(OUT, "sky.png")).convert("RGBA")
look.alpha_composite(Image.open(os.path.join(OUT, "hills.png")))
look.alpha_composite(Image.open(os.path.join(OUT, "jungle.png")))
look.convert("RGB").save(os.path.join(OUT, "_look.png"))
