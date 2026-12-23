# paint_ui_kit.py (v167): the building blocks of the comic-arcade UI. White / grey, tinted in the game.
#   py paint_ui_kit.py <outdir>
# Names match Icons.Pre. Everything is drawn with signed distances, so edges are clean at any size.
import sys, os
import numpy as np
from PIL import Image

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
INK = np.array([18, 16, 43]) / 255


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    return x + 0.5, y + 0.5


def rr(x, y, x0, y0, x1, y1, r):
    """distance to a rounded box (negative inside)"""
    cx, cy, hw, hh = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2 - r, (y1 - y0) / 2 - r
    dx, dy = np.abs(x - cx) - hw, np.abs(y - cy) - hh
    return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - r


def cov(d, soft=1.0):
    return np.clip(0.5 - d / soft, 0, 1)


class Art:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3)) + INK
        self.a = np.zeros((h, w))
        self.x, self.y = grid(w, h)

    def lay(self, mask, col, k=1.0):
        """paint col (grey 0..1, array or rgb) through mask"""
        m = np.clip(mask * k, 0, 1)
        c = np.asarray(col, float)
        c = np.repeat(np.broadcast_to(c, (self.h, self.w))[..., None], 3, 2) if c.ndim in (0, 2) else np.broadcast_to(c, (self.h, self.w, 3))
        na = m + self.a * (1 - m)
        s = np.where(na > 0, m / np.maximum(na, 1e-6), 0)[..., None]
        self.rgb = c * s + self.rgb * (1 - s)
        self.a = na

    def save(self, name):
        im = np.dstack([self.rgb, self.a])
        Image.fromarray((np.clip(im, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"))


def slab(name, w, h, r, ink, lip, rim, face=(0.95, 0.88), lipc=0.66, pad=2, shine=0.0):
    """ink line, a darker lip at the bottom (3D), a bright rim along the top"""
    a = Art(w, h)
    x, y = a.x, a.y
    o = rr(x, y, pad, pad, w - pad, h - pad, r)
    a.lay(cov(o), INK)
    inn = rr(x, y, pad + ink, pad + ink, w - pad - ink, h - pad - ink, r - ink)
    a.lay(cov(inn), lipc)
    top = rr(x, y, pad + ink, pad + ink, w - pad - ink, h - pad - ink - lip, r - ink)
    f = face[0] + (face[1] - face[0]) * np.clip((y - ink) / (h - 2 * ink), 0, 1)
    a.lay(np.minimum(cov(top), cov(inn)), f)
    if rim:
        under = rr(x, y - rim, pad + ink, pad + ink, w - pad - ink, h - pad - ink - lip, r - ink)
        a.lay(np.minimum(cov(top), 1 - cov(under)), 1.0)
    if shine:
        t = np.clip(1 - (y - ink - pad) / (h * 0.5 - ink), 0, 1)
        half = rr(x, y, pad + ink + 7, pad + ink + 7, w - pad - ink - 7, h * 0.5, r - ink - 7)
        a.lay(cov(half), 1.0, shine)
    a.save(name)


slab("Card", 256, 256, 46, 9, 9, 6)
slab("Btn", 256, 256, 52, 10, 26, 7, (0.99, 0.9), 0.6, shine=0.35)
slab("Window", 256, 256, 60, 10, 12, 9, (0.92, 0.86), 0.62)
# a flat see-through panel for things over the game world
a = Art(256, 256)
a.lay(cov(rr(a.x, a.y, 1, 1, 255, 255, 48)), 1.0)
a.save("Soft")

# bar track / fill
a = Art(128, 64)
a.lay(cov(rr(a.x, a.y, 1, 1, 127, 63, 31)), INK)
inn = cov(rr(a.x, a.y, 7, 7, 121, 57, 25))
a.lay(inn, np.where(a.y < 34, 0.96, 0.84))
a.lay(cov(rr(a.x, a.y, 20, 13, 108, 23, 5)), 1.0, 0.85)
a.save("Pill")

# round bubble behind a picture
a = Art(256, 256)
d = np.hypot(a.x - 128, a.y - 128)
a.lay(cov(d - 126), INK)
a.lay(cov(d - 115), 0.66)
a.lay(cov(np.maximum(d - 115, np.hypot(a.x - 128, a.y - 118) - 111)), 0.95 - 0.12 * np.clip(d / 115, 0, 1))
a.lay(cov(np.abs(np.hypot(a.x - 128, a.y - 118) - 105) - 3.5), 1.0, 0.9)
a.save("Medallion")

# slanted name banner (9-slice: 120..392)
a = Art(512, 128)
sx = a.x + (a.y - 64) * 0.32
o = rr(sx, a.y, 26, 5, 486, 123, 22)
a.lay(cov(o), INK)
a.lay(cov(rr(sx, a.y, 36, 15, 476, 113, 14)), 0.62)
a.lay(cov(rr(sx, a.y, 36, 15, 476, 98, 14)), 0.97 - 0.1 * a.y / 128)
a.lay(cov(rr(sx, a.y, 46, 20, 466, 27, 3)), 1.0, 0.9)
a.save("Ribbon")

# sticker: chunky burst with a white rim
a = Art(256, 256)
t = np.arctan2(a.y - 128, a.x - 128)
d = np.hypot(a.x - 128, a.y - 128)
wob = 8.5 * np.cos(12 * t)
a.lay(cov(d - 114 - wob, 1.4), INK)
a.lay(cov(d - 104 - wob, 1.4), 1.0)
a.lay(cov(d - 93 - wob * 0.9, 1.4), 0.86)
a.lay(cov(d - 84 - wob * 0.7, 1.4), 0.94)
a.save("Sticker")

# sun rays, fading out
a = Art(512, 512)
t = np.arctan2(a.y - 256, a.x - 256)
d = np.hypot(a.x - 256, a.y - 256)
ray = np.clip(np.cos(t * 12) * 0.5 * (d * 2 * np.pi / 12) / 3.0 + 0.5, 0, 1)
a.rgb[:] = 1
a.a = ray * np.clip((252 - d) / 200, 0, 1) ** 1.1 * np.clip(d / 24, 0, 1)
a.save("Burst")

# soft round glow
a = Art(256, 256)
d = np.hypot(a.x - 128, a.y - 128) / 126
a.rgb[:] = 1
a.a = np.clip(1 - d, 0, 1) ** 1.8
a.save("Glow")

# comic dots: big at the top, shrinking downwards (goes over window headers)
a = Art(512, 128)
a.rgb[:] = 1
c = 16
best = np.zeros((128, 512))
for ox, oy in ((0, 0), (c / 2, c / 2)):
    gx, gy = (a.x - ox) % c - c / 2, (a.y - oy) % c - c / 2
    row = np.floor((a.y - oy) / c) * c + oy + c / 2
    r = 6.0 * np.clip(1 - row / 118, 0, 1) ** 0.75
    best = np.maximum(best, cov(np.hypot(gx, gy) - r) * (r > 0.4))
a.a = best
a.save("Dots")

# speed lines corner sweep for the loading screen / rewards: diagonal stripes tile
a = Art(128, 128)
a.rgb[:] = 1
s = ((a.x + a.y) % 128)
a.a = np.clip(np.minimum(s - 0, 64 - s) + 0.5, 0, 1)
a.save("StripesWide")

# faint pattern tile: footprints, eggs, bolts and bones (used at ~92 % see-through)
a = Art(256, 256)
a.rgb[:] = 1
acc = np.zeros((256, 256))


def foot(cx, cy, s, ang):
    global acc
    for ox in (-256, 0, 256):
        for oy in (-256, 0, 256):
            ca, sa = np.cos(np.radians(ang)), np.sin(np.radians(ang))
            X, Y = a.x - cx - ox, a.y - cy - oy
            u, v = (X * ca + Y * sa) / s, (-X * sa + Y * ca) / s
            d = np.hypot(u / 0.95, (v - 0.62) / 0.85) - 0.52
            for tx, ta in ((-0.62, -26), (0, 0), (0.62, 26)):
                k, l = np.cos(np.radians(ta)), np.sin(np.radians(ta))
                p, q = (u - tx) * k + (v + 0.35) * l, -(u - tx) * l + (v + 0.35) * k
                w = 0.25 * np.clip((q + 0.85) / 0.8, 0.0, 1) ** 0.6
                d = np.minimum(d, np.maximum(np.abs(p) - w, np.abs(q) - 0.85) * 0.9)
            acc = np.maximum(acc, cov(d * s, 1.3))


def eggp(cx, cy, s, ang):
    global acc
    ca, sa = np.cos(np.radians(ang)), np.sin(np.radians(ang))
    X, Y = a.x - cx, a.y - cy
    u, v = (X * ca + Y * sa) / s, (-X * sa + Y * ca) / s
    d = np.hypot(u / (0.72 + 0.14 * v), v) - 1
    m = cov(d * s * 0.8, 1.3)
    for px, py, r in ((-0.25, -0.35, 0.17), (0.25, 0.05, 0.2), (-0.2, 0.45, 0.16)):
        m = m * (1 - cov((np.hypot(u - px, v - py) - r) * s, 1.3))
    acc = np.maximum(acc, m)


foot(64, 62, 27, -18)
foot(192, 190, 27, 16)
eggp(192, 62, 27, 14)
eggp(64, 190, 27, -12)
a.a = acc
a.save("Pattern")
print("ok")
