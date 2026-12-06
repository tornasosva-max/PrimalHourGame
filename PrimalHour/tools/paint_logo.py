"""PRIMAL HOUR logo for the loading screen (v113).

Chunky slab letters with a hot amber gradient, stone grain, a gloss band, a thick dark ink outline,
a cream rim, a soft drop shadow and three raptor-claw scratches torn through the word.

Output: logo.png (1024x384, transparent). Usage: py tools/paint_logo.py <outdir>
"""
import math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops

W, H = 1024, 384
S = 2  # supersample
FONT = "C:/Windows/Fonts/ROCKEB.TTF"


def text_mask(text, size, box_w):
    font = ImageFont.truetype(FONT, size)
    while font.getbbox(text)[2] - font.getbbox(text)[0] > box_w and size > 20:
        size -= 4
        font = ImageFont.truetype(FONT, size)
    return font


def main(outdir):
    os.makedirs(outdir, exist_ok=True)
    w, h = W * S, H * S
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    # two lines: PRIMAL (big) over HOUR (wide-tracked)
    f1 = text_mask("PRIMAL", 250 * S, w * 0.9)
    b1 = f1.getbbox("PRIMAL")
    x1 = (w - (b1[2] - b1[0])) / 2 - b1[0]
    d.text((x1, 18 * S - b1[1]), "PRIMAL", font=f1, fill=255)
    f2 = text_mask("HOUR", 150 * S, w * 0.6)
    letters = "HOUR"
    track = 30 * S
    widths = [f2.getbbox(c)[2] - f2.getbbox(c)[0] for c in letters]
    total = sum(widths) + track * (len(letters) - 1)
    x = (w - total) / 2
    y2 = (18 + 196) * S
    for c, cw in zip(letters, widths):
        bb = f2.getbbox(c)
        d.text((x - bb[0], y2 - bb[1]), c, font=f2, fill=255)
        x += cw + track

    # raptor claw scratches torn through the letters
    scratch = Image.new("L", (w, h), 0)
    sd = ImageDraw.Draw(scratch)
    # (tapered slashes across the right end of PRIMAL only; cut through the finished art at the end)
    for k in range(3):
        cx = w * 0.79 + k * 34 * S
        y0, y1 = (14 + k * 8) * S, (190 - k * 6) * S
        sd.polygon([
            (cx - 46 * S, y0), (cx - 40 * S, y0 - 2 * S),
            (cx + 30 * S, y1 - 30 * S), (cx + 38 * S, y1),
            (cx + 22 * S, y1 - 26 * S),
        ], fill=255)
    scratch = scratch.filter(ImageFilter.GaussianBlur(1.2 * S))
    letters_cut = mask

    # gradient fill: pale yellow top -> amber -> deep orange -> red-brown
    grad = Image.new("RGB", (w, h))
    gd = ImageDraw.Draw(grad)
    stops = [(0.0, (255, 240, 150)), (0.3, (255, 196, 60)), (0.55, (255, 128, 22)), (0.8, (214, 70, 20)), (1.0, (150, 40, 20))]
    # each line gets its own gradient so both words read hot at the top
    def band(y0, y1):
        for yy in range(int(y0), int(y1)):
            t = (yy - y0) / max(1, (y1 - y0))
            for i in range(len(stops) - 1):
                if stops[i][0] <= t <= stops[i + 1][0]:
                    a = (t - stops[i][0]) / (stops[i + 1][0] - stops[i][0])
                    c0, c1 = stops[i][1], stops[i + 1][1]
                    col = tuple(int(c0[j] + (c1[j] - c0[j]) * a) for j in range(3))
                    gd.line([(0, yy), (w, yy)], fill=col)
                    break
    band(0, 205 * S)
    band(205 * S, h)

    # stone grain + speckles
    rnd = random.Random(7)
    grain = Image.effect_noise((w, h), 40).filter(ImageFilter.GaussianBlur(1.2))
    grad = Image.blend(grad, Image.merge("RGB", (grain, grain, grain)), 0.12)
    gd = ImageDraw.Draw(grad)
    for _ in range(260):
        px, py = rnd.random() * w, rnd.random() * h
        r = (0.8 + rnd.random() * 1.8) * S
        gd.ellipse((px - r, py - r, px + r, py + r), fill=(170, 80, 25))

    # gloss band on the upper part of each word
    gloss = Image.new("L", (w, h), 0)
    gl = ImageDraw.Draw(gloss)
    gl.ellipse((-w * 0.1, -150 * S, w * 1.1, 95 * S), fill=70)
    gl.ellipse((-w * 0.1, 150 * S, w * 1.1, 262 * S), fill=55)
    gloss = gloss.filter(ImageFilter.GaussianBlur(10 * S))
    white = Image.new("RGB", (w, h), (255, 255, 230))
    grad = Image.composite(white, grad, ImageChops.multiply(gloss, letters_cut))

    # inner shade along the bottom edge of the letters (bevel)
    shifted = ImageChops.offset(letters_cut, 0, -10 * S)
    bevel = ImageChops.subtract(letters_cut, shifted).filter(ImageFilter.GaussianBlur(2 * S))
    dark = Image.new("RGB", (w, h), (110, 30, 10))
    grad = Image.composite(dark, grad, bevel.point(lambda v: int(v * 0.7)))
    # top inner highlight
    shifted = ImageChops.offset(letters_cut, 0, 8 * S)
    hl = ImageChops.subtract(letters_cut, shifted).filter(ImageFilter.GaussianBlur(1.5 * S))
    grad = Image.composite(Image.new("RGB", (w, h), (255, 255, 220)), grad, hl.point(lambda v: int(v * 0.8)))

    # outlines: thick ink, then a cream rim, then the ink again on the very outside
    def grow(m, r):
        return m.filter(ImageFilter.MaxFilter(r * 2 + 1)) if r < 13 else m.filter(ImageFilter.GaussianBlur(r / 2)).point(lambda v: 255 if v > 20 else 0)
    ink = grow(letters_cut, 7 * S)
    rim = grow(ink, 3 * S)
    outer = grow(rim, 4 * S)
    shadow = outer.filter(ImageFilter.GaussianBlur(9 * S))

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sh = Image.new("RGBA", (w, h), (20, 8, 4, 0))
    sh.putalpha(shadow.point(lambda v: int(v * 0.75)))
    out.alpha_composite(sh, (0, 14 * S))
    layer = Image.new("RGBA", (w, h), (34, 16, 10, 0))
    layer.putalpha(outer)
    out.alpha_composite(layer)
    layer = Image.new("RGBA", (w, h), (255, 228, 170, 0))
    layer.putalpha(rim)
    out.alpha_composite(layer)
    layer = Image.new("RGBA", (w, h), (40, 18, 10, 0))
    layer.putalpha(ink)
    out.alpha_composite(layer)
    fill = grad.convert("RGBA")
    fill.putalpha(letters_cut)
    out.alpha_composite(fill)

    # the claw marks rip through everything (letters, outline, shadow), with a dark torn edge
    a = out.getchannel("A")
    edge = scratch.filter(ImageFilter.MaxFilter(5 * S // 2 * 2 + 1))
    rimc = Image.new("RGBA", (w, h), (60, 20, 8, 255))
    rimc.putalpha(ImageChops.multiply(edge, a))
    out.alpha_composite(rimc)
    out.putalpha(ImageChops.subtract(out.getchannel("A"), scratch))

    out = out.resize((W, H), Image.LANCZOS)
    path = os.path.join(outdir, "logo.png")
    out.save(path)
    print("wrote", path)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
