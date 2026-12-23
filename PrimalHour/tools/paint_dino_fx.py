# paint_dino_fx.py (v168): the comic-book sprites for the dino player's attacks (client/Controllers/DinoFx).
#   py paint_dino_fx.py <outdir>
# White art with a thick ink outline: Roblox tints it (ImageColor3) and the ink stays dark. "...In" = the
# lighter heart of the same shape without ink, laid on top in a paler tint.
import sys, os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
INK = (18, 16, 43)
K = 3  # supersampling


def poly(size, shapes):
    """a mask from polygons in 0..1 space"""
    im = Image.new("L", (size[0] * K, size[1] * K), 0)
    d = ImageDraw.Draw(im)
    for pts, v in shapes:
        d.polygon([(x * size[0] * K, y * size[1] * K) for x, y in pts], fill=v)
    return im


def fat(mask, r):
    a = mask.filter(ImageFilter.GaussianBlur(r * K * 0.62))
    return a.point(lambda v: max(0, min(255, int((v - 18) * 6))))


def done(im, name, bleed=INK):
    im = im.resize((im.width // K, im.height // K), Image.LANCZOS)
    n = np.array(im)
    n[n[..., 3] == 0, :3] = bleed
    Image.fromarray(n).save(os.path.join(OUT, name + ".png"))


def sticker(size, layers, ink):
    """layers = [(mask, colour)], first = the silhouette that gets the outline"""
    out = Image.new("RGBA", (size[0] * K, size[1] * K), (*INK, 0))
    out.putalpha(fat(layers[0][0], ink))
    for m, c in layers:
        flat = Image.new("RGBA", out.size, (*c, 255))
        flat.putalpha(m)
        out.alpha_composite(flat)
    return out


def inside(mask, name):
    im = Image.new("RGBA", mask.size, (255, 255, 255, 0))
    im.putalpha(mask)
    done(im, name, (255, 255, 255))


def curve(p0, p1, p2, n=24):
    return [((1 - t) ** 2 * p0[0] + 2 * t * (1 - t) * p1[0] + t * t * p2[0], (1 - t) ** 2 * p0[1] + 2 * t * (1 - t) * p1[1] + t * t * p2[1]) for t in [i / n for i in range(n + 1)]]


# the upper jaw: a gum arch with seven fangs (the lower jaw is the same picture upside down)
W, H = 1024, 512
arch = [(0.03 + 0.94 * i / 60, 0.36 - 0.27 * math.sin(math.pi * i / 60)) for i in range(61)]
low = [(0.97 - 0.94 * i / 60, 0.52 - 0.24 * math.sin(math.pi * i / 60)) for i in range(61)]
gum = poly((W, H), [(arch + low, 255)])
teeth, shade = [], []
for i, (w, h) in enumerate(((0.052, 0.36), (0.062, 0.56), (0.05, 0.36), (0.058, 0.4), (0.05, 0.36), (0.062, 0.56), (0.052, 0.36))):
    x = 0.12 + 0.76 * i / 6
    t = (x - 0.03) / 0.94
    y = 0.47 - 0.24 * math.sin(math.pi * t)
    lean = (0.5 - x) * 0.10
    tip = (x + lean, min(0.96, y + h))
    left = curve((x - w, y - 0.03), (x - w * 0.95 + lean * 0.3, y + h * 0.55), tip)
    right = curve(tip, (x + w * 0.95 + lean * 0.3, y + h * 0.55), (x + w, y - 0.03))
    teeth.append((left + right, 255))
    shade.append((curve((x + w * 0.2, y - 0.03), (x + w * 0.45 + lean * 0.4, y + h * 0.5), tip) + right, 255))
tm = poly((W, H), teeth)
sm = poly((W, H), shade)
body = ImageChops.lighter(gum, tm)
hi = poly((W, H), [([(x, y + 0.03) for x, y in arch[8:53]] + [(x, y + 0.075) for x, y in reversed(arch[8:53])], 255)])
im = sticker((W, H), [(body, (255, 255, 255)), (gum, (255, 62, 92)), (hi, (255, 140, 160))], 15)
ink = Image.new("RGBA", im.size, (*INK, 255))
ink.putalpha(ImageChops.multiply(fat(tm, 6), body))
im.alpha_composite(ink)
for m, c in ((tm, (255, 255, 255)), (sm, (214, 222, 250))):
    f = Image.new("RGBA", im.size, (*c, 255))
    f.putalpha(m)
    im.alpha_composite(f)
done(im, "Jaw")

# three fat claw slashes, top right to bottom left
def slash(x0, y0, x1, y1, w, bend):
    mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    dx, dy = x1 - x0, y1 - y0
    n = math.hypot(dx, dy)
    nx, ny = -dy / n, dx / n
    return curve((x0, y0), (mx + nx * (bend + w), my + ny * (bend + w)), (x1, y1)) + curve((x1, y1), (mx + nx * (bend - w), my + ny * (bend - w)), (x0, y0))

S = (512, 512)
rows = [(0.56, 0.05, 0.10, 0.70), (0.80, 0.06, 0.20, 0.94), (0.95, 0.26, 0.48, 0.95)]
outer = poly(S, [(slash(*r, 0.105, 0.05), 255) for r in rows])
inner = poly(S, [(slash(r[0] - 0.02, r[1] + 0.06, r[2] + 0.04, r[3] - 0.06, 0.045, 0.05), 255) for r in rows])
done(sticker(S, [(outer, (255, 255, 255))], 14), "Claws")
inside(inner, "ClawsIn")

# a comic impact star: uneven spikes, a smaller one inside
def burst(n, R, r, seed, squash=1.0):
    g = random.Random(seed)
    pts = []
    for i in range(n * 2):
        a = math.pi * i / n + g.uniform(-0.05, 0.05)
        k = (R * g.uniform(0.78, 1.0)) if i % 2 == 0 else r * g.uniform(0.9, 1.08)
        pts.append((0.5 + k * math.cos(a), 0.5 + k * squash * math.sin(a)))
    return pts

done(sticker(S, [(poly(S, [(burst(13, 0.47, 0.27, 4), 255)]), (255, 255, 255))], 14), "Pow")
inside(poly(S, [(burst(13, 0.33, 0.18, 4), 255)]), "PowIn")

# a shout: a jagged ring with a hole
big, hole = burst(20, 0.475, 0.385, 9), burst(20, 0.36, 0.29, 9)
done(sticker(S, [(poly(S, [(big, 255), (hole, 0)]), (255, 255, 255))], 10), "Shout")

# the tail swoosh, lying flat: a crescent that starts as a hair and ends fat, with two speed streaks
def crescent(R0, R1, a0, a1, power=1.0, n=90):
    out, inn = [], []
    for i in range(n + 1):
        t = i / n
        a = math.radians(a0 + (a1 - a0) * t)
        k = t ** power
        if t > 0.9:
            k *= math.sqrt(max(0, 1 - ((t - 0.9) / 0.1) ** 2))
        out.append((0.5 + R1 * math.cos(a), 0.5 + R1 * math.sin(a)))
        r = R1 - (R1 - R0) * k
        inn.append((0.5 + r * math.cos(a), 0.5 + r * math.sin(a)))
    return out + inn[::-1]

B = (1024, 1024)
main = poly(B, [(crescent(0.25, 0.475, 0, 290, 0.9), 255)])
mid = poly(B, [(crescent(0.33, 0.455, 30, 284, 0.9), 255)])
white = poly(B, [(crescent(0.39, 0.44, 60, 278, 0.9), 255)])
streak = poly(B, [(crescent(0.195, 0.215, 60, 250, 0.7), 255), (crescent(0.14, 0.155, 110, 240, 0.7), 255)])
done(sticker(B, [(ImageChops.lighter(main, streak), (255, 255, 255))], 11), "Swoosh")
inside(ImageChops.lighter(mid.point(lambda v: v * 150 // 255), white), "SwooshIn")

# speed lines round the edge of the screen (no ink: soft white wedges)
Z = (1024, 576)
g = random.Random(5)
wedges = []
for i in range(74):
    a = 2 * math.pi * (i + g.uniform(-0.35, 0.35)) / 74
    w = g.uniform(0.006, 0.02)
    r0 = g.uniform(0.62, 0.9)
    f = lambda r, da: (0.5 + 0.62 * r * math.cos(a + da), 0.5 + 0.62 * r * math.sin(a + da))
    wedges.append(([f(r0, 0), f(1.5, w), f(1.5, -w)], g.choice((255, 210, 170))))
m = poly(Z, wedges).filter(ImageFilter.GaussianBlur(K * 0.7))
im = Image.new("RGBA", m.size, (255, 255, 255, 0))
im.putalpha(m)
done(im, "SpeedLines", (255, 255, 255))

# a cartoon puff of dust
Q = (256, 256)
def balls(k):
    return [([(x + r * k * math.cos(a / 20 * math.pi), y + r * k * math.sin(a / 20 * math.pi)) for a in range(40)], 255) for x, y, r in ((0.5, 0.52, 0.25), (0.28, 0.58, 0.17), (0.72, 0.6, 0.18), (0.38, 0.36, 0.17), (0.64, 0.36, 0.19), (0.5, 0.72, 0.16))]
big = poly(Q, balls(1))
lit = ImageChops.multiply(ImageChops.offset(poly(Q, balls(0.86)), -4 * K, -6 * K), big)
done(sticker(Q, [(big, (205, 205, 205)), (lit, (255, 255, 255))], 8), "Puff")

# contact sheet on grass green, tinted
names = [("Jaw", None, 0), ("Claws", (255, 70, 40), (255, 215, 90)), ("Pow", (255, 110, 30), (255, 232, 90)), ("Shout", (90, 215, 255), None), ("Swoosh", (255, 120, 30), (255, 226, 110)), ("SpeedLines", None, 0), ("Puff", (245, 226, 190), None)]
sh = Image.new("RGB", (1300, 660), (92, 170, 70))
x = y = 0
for n, c, c2 in names:
    for m, col in ((n, c), (n + "In", c2)):
        p = os.path.join(OUT, m + ".png")
        if not os.path.exists(p):
            continue
        im = Image.open(p).convert("RGBA")
        im.thumbnail((320, 320))
        a = np.array(im).astype(float)
        a[..., :3] *= np.array(col or (255, 255, 255)) / 255
        im = Image.fromarray(a.astype("uint8"))
        if m == n and x + im.width > 1300:
            x, y = 0, y + 330
        sh.paste(im, (x, y), im)
    x += 325
sh.save(os.path.join(OUT, "_look.png"))
