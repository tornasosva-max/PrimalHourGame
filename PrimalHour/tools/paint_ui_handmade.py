"""PRIMAL HOUR v165 "handmade" UI art: the tintable shapes every screen is built from, repainted so they
look cut out and inked by a person. Drop-in replacements (same sizes and 9-slice rects as before):

  card.png       256x256  slice (48,48,208,208)
  slab.png       256x96   slice (40,30,216,66)   (was btn_stone)
  pill.png       128x64   slice (32,31,96,33)
  ribbon.png     512x128  slice (120,20,392,108)
  sticker.png    256x256
  medallion.png  128x128  now with a BRIGHT painted middle (it was dark grey: icons looked muddy)

The rules: every corner has its own radius, the ink line swells and thins like a brush pen (heavier at
the bottom), the paint has dry-brush streaks, and the shine is two little hand-drawn strokes in the
top-left corner instead of a perfect gloss bar. White/grey art, tinted with ImageColor3.
Usage: py tools/paint_ui_handmade.py <outdir>
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

INK = (38, 20, 24)
S = 4  # supersampling


def wave(seed, n, octaves=(1, 2, 3, 5)):
    """Smooth looping noise, about -1..1."""
    r = np.random.default_rng(seed)
    t = np.linspace(0, 2 * math.pi, n, endpoint=False)
    out = np.zeros(n)
    for o in octaves:
        out += np.sin(o * t + r.uniform(0, 6.28)) * r.uniform(0.5, 1) / math.sqrt(o)
    return out / np.abs(out).max()


def round_rect(x0, y0, x1, y1, radii):
    """Outline points; radii = top-left, top-right, bottom-right, bottom-left."""
    tl, tr, br, bl = radii
    pts = []

    def arc(cx, cy, r, a0):
        for k in range(25):
            a = math.radians(a0 + 90 * k / 24)
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))

    def side(a, b):
        for k in range(1, 24):
            pts.append((a[0] + (b[0] - a[0]) * k / 24, a[1] + (b[1] - a[1]) * k / 24))

    arc(x0 + tl, y0 + tl, tl, 180)
    side((x0 + tl, y0), (x1 - tr, y0))
    arc(x1 - tr, y0 + tr, tr, 270)
    side((x1, y0 + tr), (x1, y1 - br))
    arc(x1 - br, y1 - br, br, 0)
    side((x1 - br, y1), (x0 + bl, y1))
    arc(x0 + bl, y1 - bl, bl, 90)
    side((x0, y1 - bl), (x0, y0 + tl))
    return np.array(pts)


def wobble(pts, amount, seed):
    c = (pts.min(0) + pts.max(0)) / 2
    d = pts - c
    d = d / (np.linalg.norm(d, axis=1, keepdims=True) + 1e-6)
    return pts + d * (wave(seed, len(pts)) * amount)[:, None]


def mask(size, polys):
    m = Image.new("L", (size[0] * S, size[1] * S), 0)
    d = ImageDraw.Draw(m)
    for p in polys:
        d.polygon([(x * S, y * S) for x, y in p], fill=255)
    return m.filter(ImageFilter.GaussianBlur(S * 0.7)).point(lambda v: max(0, min(255, (v - 96) * 4)))


def streaks(w, h, seed, strength):
    """Dry-brush streaks running sideways (they stretch well in a 9-slice)."""
    r = np.random.default_rng(seed)
    small = Image.fromarray((r.random((max(4, h // 3), max(4, w // 44))) * 255).astype("uint8"))
    a = np.asarray(small.resize((w * S, h * S), Image.BICUBIC), float) / 255 - 0.5
    broad = Image.fromarray((r.random((max(3, h // 14), max(3, w // 60))) * 255).astype("uint8"))
    b = np.asarray(broad.resize((w * S, h * S), Image.BICUBIC), float) / 255 - 0.5
    return (a + b) * strength


def paint(size, ink, body, lip=0, seed=1, top=252, bottom=240, lip_value=168, strength=16):
    """ink / body: masks. The lip (a darker painted edge along the bottom) has a wavy top."""
    w, h = size
    W, H = w * S, h * S
    v = np.linspace(top, bottom, H)[:, None] * np.ones((1, W)) + streaks(w, h, seed, strength)
    b = np.asarray(body, float) / 255
    if lip:
        up = np.zeros_like(b)
        shift = (lip + wave(seed + 5, W, (1, 2, 4)) * lip * 0.22) * S
        rows = np.arange(H)[:, None] + shift.astype(int)[None, :]
        ok = rows < H
        up = np.where(ok, b[np.minimum(rows, H - 1), np.arange(W)[None, :]], 0)
        k = np.clip(b - up, 0, 1)
        v = v * (1 - k) + (lip_value + streaks(w, h, seed + 9, strength)) * k
    v = np.clip(v, 0, 255)
    rgb = np.stack([v, v, v], -1) * b[..., None] + np.array(INK)[None, None] * (1 - b[..., None])
    a = np.maximum(np.asarray(ink, float), np.asarray(body, float))
    return Image.fromarray(np.dstack([rgb, a]).astype("uint8"), "RGBA")


def stroke(img, pts, w0, alpha=255):
    """A brush stroke that starts and ends thin."""
    layer = Image.new("RGBA", img.size, (255, 255, 255, 0))
    d = ImageDraw.Draw(layer)
    n = 40
    for i in range(n + 1):
        t = i / n
        a, b, c = pts
        x = (1 - t) ** 2 * a[0] + 2 * t * (1 - t) * b[0] + t * t * c[0]
        y = (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * b[1] + t * t * c[1]
        r = w0 * (0.3 + 0.7 * math.sin(math.pi * min(1, t * 0.9 + 0.08))) / 2
        d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=(255, 255, 255, alpha))
    return Image.alpha_composite(img, layer)


def done(img, size):
    return img.resize(size, Image.LANCZOS)


def card():
    n = (256, 256)
    outer = wobble(round_rect(4, 4, 252, 251, (38, 50, 40, 54)), 2.5, 3)
    inner = wobble(round_rect(12, 10, 242, 237, (31, 42, 30, 45)), 2.5, 8)
    img = paint(n, mask(n, [outer]), mask(n, [inner]), lip=13, seed=4)
    return done(img, n)


def slab():
    n = (256, 96)
    outer = wobble(round_rect(3, 3, 253, 93, (19, 27, 20, 28)), 1.8, 13)
    inner = wobble(round_rect(9.5, 8.5, 245, 83, (12, 19, 12, 20)), 2, 19)
    img = paint(n, mask(n, [outer]), mask(n, [inner]), lip=6, seed=21, lip_value=155, top=245, bottom=225)
    img = stroke(img, ((13, 25), (14, 13), (28, 12.5)), 4, 255)
    return done(img, n)


def pill():
    n = (128, 64)
    outer = wobble(round_rect(2, 2, 126, 62, (28, 30, 27, 30)), 1.2, 31)
    inner = wobble(round_rect(7, 6, 121, 55, (23, 25, 22, 24)), 1.2, 33)
    img = paint(n, mask(n, [outer]), mask(n, [inner]), lip=6, seed=35, strength=12)
    img = stroke(img, ((13, 27), (15, 14), (29, 12.5)), 5)
    return done(img, n)


def ribbon():
    n = (512, 128)
    left = [(7, 44), (112, 36), (114, 118), (10, 123), (42, 83)]
    right = [(506, 38), (400, 38), (398, 120), (503, 118), (474, 79)]

    def shrink(p, k):
        c = np.mean(p, 0)
        return [tuple(c + (np.array(q) - c) * k) for q in p]

    tails = paint(n, mask(n, [left, right]), mask(n, [shrink(left, 0.85), shrink(right, 0.85)]), seed=41, top=160, bottom=140)
    outer = wobble(round_rect(68, 7, 443, 107, (15, 21, 14, 20)), 2.2, 43)
    inner = wobble(round_rect(76, 14, 434, 96, (10, 15, 9, 14)), 2, 47)
    band = paint(n, mask(n, [outer]), mask(n, [inner]), lip=9, seed=49)
    band = stroke(band, ((84, 38), (84, 22), (104, 21)), 6)
    return done(Image.alpha_composite(tails, band), n)


def sticker():
    n = (256, 256)
    r = np.random.default_rng(53)
    pts, spikes = [], 13
    for i in range(spikes * 2):
        a = (i + r.uniform(-0.16, 0.16)) / (spikes * 2) * 2 * math.pi
        rad = r.uniform(112, 124) if i % 2 == 0 else r.uniform(91, 98)
        pts.append((math.cos(a) * rad, math.sin(a) * rad))
    pts = np.array(pts)
    img = paint(n, mask(n, [pts + 128]), mask(n, [pts * 0.9 + (127, 125)]), lip=9, seed=55)
    img = stroke(img, ((56, 100), (64, 68), (92, 56)), 8)
    return done(img, n)


def medallion():
    n = (128, 128)
    t = np.linspace(0, 2 * math.pi, 160, endpoint=False)

    def blob(r, seed, amount, c=(64, 64)):
        rr = r + wave(seed, 160) * amount
        return np.stack([c[0] + np.cos(t) * rr, c[1] + np.sin(t) * rr], 1)

    rim = paint(n, mask(n, [blob(61, 61, 1.6)]), mask(n, [blob(55, 63, 1.6, (63, 62))]), lip=5, seed=65, top=165, bottom=150, lip_value=112)
    # the bright middle: a painted dab with its own thin edge
    mid = paint(n, mask(n, [blob(46, 67, 1.5, (63.5, 62))]), mask(n, [blob(45.5, 67, 1.5, (63.5, 62))]), seed=69, top=255, bottom=240, strength=20)
    img = Image.alpha_composite(rim, mid)
    img = stroke(img, ((14, 52), (20, 26), (42, 14)), 4.5)
    return done(img, n)


def shine():
    """The hand-drawn shine for a card's top-left corner. Its own layer, so it stays white."""
    n = (64, 64)
    img = Image.new("RGBA", (64 * S, 64 * S), (255, 255, 255, 0))
    img = stroke(img, ((9, 36), (10, 12), (34, 9)), 8)
    img = stroke(img, ((44, 8), (48, 7.5), (52, 8)), 6.5)
    return done(img, n)


ART = {"shine": shine, "card": card, "slab": slab, "pill": pill, "ribbon": ribbon, "sticker": sticker, "medallion": medallion}

SLICE = {"card": (48, 48, 208, 208), "slab": (40, 30, 216, 66), "pill": (32, 31, 96, 33), "ribbon": (120, 20, 392, 108)}


def tint(img, c):
    a = np.asarray(img, float).copy()
    a[..., :3] *= np.array(c) / 255
    return Image.fromarray(a.astype("uint8"), "RGBA")


def nine(img, rect, scale, w, h):
    """What Roblox does with a 9-slice, for the preview."""
    out = Image.new("RGBA", (w, h))
    x0, y0, x1, y1 = rect
    sx, sy = [0, x0, x1, img.width], [0, y0, y1, img.height]
    dx = [0, round(x0 * scale), w - round((img.width - x1) * scale), w]
    dy = [0, round(y0 * scale), h - round((img.height - y1) * scale), h]
    for i in range(3):
        for j in range(3):
            tw, th = dx[i + 1] - dx[i], dy[j + 1] - dy[j]
            if tw > 0 and th > 0:
                out.paste(img.crop((sx[i], sy[j], sx[i + 1], sy[j + 1])).resize((tw, th), Image.BICUBIC), (dx[i], dy[j]))
    return out


def preview(art):
    p = Image.new("RGBA", (1000, 560), (96, 170, 92, 255))
    p.alpha_composite(nine(tint(art["slab"], (120, 72, 44)), SLICE["slab"], 0.6, 420, 300), (20, 20))
    for i, c in enumerate([(255, 178, 20), (36, 148, 255), (255, 72, 72), (60, 205, 80), (165, 85, 255), (255, 85, 165)]):
        p.alpha_composite(nine(tint(art["card"], c), SLICE["card"], 0.3, 150, 46), (480 + (i % 3) * 165, 20 + (i // 3) * 60))
        p.alpha_composite(tint(art["medallion"], tuple(int(v + (255 - v) * 0.45) for v in c)).resize((64, 64), Image.LANCZOS), (480 + i * 80, 160))
        p.alpha_composite(nine(tint(art["card"], c), SLICE["card"], 0.4, 70, 74), (480 + i * 80, 240))
    p.alpha_composite(nine(tint(art["pill"], (60, 205, 80)), SLICE["pill"], 0.35, 230, 22), (480, 340))
    p.alpha_composite(nine(tint(art["ribbon"], (165, 85, 255)), SLICE["ribbon"], 0.4, 280, 52), (480, 380))
    p.alpha_composite(tint(art["sticker"], (255, 72, 120)).resize((110, 110), Image.LANCZOS), (790, 340))
    p.alpha_composite(tint(art["card"], (255, 178, 20)), (60, 330 - 40))
    p.alpha_composite(art["shine"], (72, 300))
    return p


def main(out):
    os.makedirs(out, exist_ok=True)
    art = {k: f() for k, f in ART.items()}
    for k, img in art.items():
        img.save(os.path.join(out, f"hm_{k}.png"))
    preview(art).save(os.path.join(out, "preview.png"))
    print("wrote", out)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
