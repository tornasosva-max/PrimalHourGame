"""PRIMAL HOUR v155 UI art: our own toy-brick studs for the blocky UI look.
White/grey art, tinted in game with ImageColor3 (Cartoon.StudTop / Cartoon.StudFace).

  stud_side.png  128x64  one stud seen from the front, sticking up from a brick's top edge: ink outline on
                         the top and sides only (its bottom joins the brick), glossy left, shaded right,
                         a lighter oval cap. Its bottom 16 px overlap the brick's own outline.
  stud_top.png   128x128 one stud seen from above, as a tile for surfaces: soft drop shadow, the round
                         side showing below the cap, a shiny cap with a highlight crescent.
Usage: py tools/paint_ui_studs.py <outdir>
"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter

SS = 4  # supersampling
INK = (34, 22, 16, 255)


def canvas(w, h):
    return Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))


def s(v):
    return [x * SS for x in v]


def down(img, w, h):
    return img.resize((w, h), Image.LANCZOS)


def stud_side():
    W, H = 128, 64
    img = canvas(W, H)
    d = ImageDraw.Draw(img)
    x0, x1 = 22, 106  # stud body
    top = 22  # top of the cap ellipse centre line
    cap_h = 26
    ink = 7
    # ink silhouette: cap ellipse + body down to the bottom edge
    d.ellipse(s((x0 - ink, top - cap_h / 2 - ink, x1 + ink, top + cap_h / 2 + ink)), fill=INK)
    d.rectangle(s((x0 - ink, top, x1 + ink, H)), fill=INK)
    # body: shaded cylinder (light left -> mid -> dark right), drawn as vertical strips
    for x in range(x0 * SS, x1 * SS):
        t = (x - x0 * SS) / ((x1 - x0) * SS)
        if t < 0.18:
            g = 255
        elif t < 0.30:
            g = 248
        elif t < 0.72:
            g = 228
        elif t < 0.86:
            g = 200
        else:
            g = 178
        d.line([(x, top * SS), (x, H * SS)], fill=(g, g, g, 255))
    # cap: lighter oval on top, with an inner rim line
    d.ellipse(s((x0, top - cap_h / 2, x1, top + cap_h / 2)), fill=(255, 255, 255, 255))
    d.ellipse(s((x0 + 3, top - cap_h / 2 + 3, x1 - 3, top + cap_h / 2 - 2)), fill=(246, 246, 246, 255))
    d.ellipse(s((x0 + 12, top - cap_h / 2 + 5, x0 + 44, top - 1)), fill=(255, 255, 255, 255))
    # a soft shadow line where the cap meets the body
    d.arc(s((x0, top - cap_h / 2, x1, top + cap_h / 2)), 10, 170, fill=(150, 150, 150, 255), width=3 * SS)
    # shiny streak down the left
    d.rounded_rectangle(s((x0 + 8, top + 10, x0 + 16, H - 22)), radius=4 * SS, fill=(255, 255, 255, 255))
    return down(img, W, H)


def stud_top():
    T = 128
    img = canvas(T, T)
    c = T / 2
    r = 36
    # drop shadow (down-right), blurred
    sh = canvas(T, T)
    ImageDraw.Draw(sh).ellipse(s((c - r + 8, c - r + 12, c + r + 8, c + r + 12)), fill=(0, 0, 0, 120))
    sh = sh.filter(ImageFilter.GaussianBlur(5 * SS))
    img.alpha_composite(sh)
    d = ImageDraw.Draw(img)
    # ink outline around side + cap
    d.ellipse(s((c - r - 4, c - r - 4, c + r + 4, c + r + 10)), fill=INK)
    # the round side showing below the cap
    d.ellipse(s((c - r, c - r + 4, c + r, c + r + 6)), fill=(165, 165, 165, 255))
    # cap
    d.ellipse(s((c - r, c - r, c + r, c + r)), fill=(238, 238, 238, 255))
    d.ellipse(s((c - r + 5, c - r + 5, c + r - 3, c + r - 3)), fill=(250, 250, 250, 255))
    # highlight crescent top-left
    d.arc(s((c - r + 9, c - r + 9, c + r - 9, c + r - 9)), 190, 265, fill=(255, 255, 255, 255), width=7 * SS)
    d.ellipse(s((c - r + 14, c - r + 14, c - r + 30, c - r + 28)), fill=(255, 255, 255, 255))
    # soft shade bottom-right of the cap
    d.arc(s((c - r + 4, c - r + 4, c + r - 4, c + r - 4)), 20, 100, fill=(215, 215, 215, 255), width=5 * SS)
    return down(img, T, T)


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out, exist_ok=True)
    stud_side().save(os.path.join(out, "stud_side.png"))
    stud_top().save(os.path.join(out, "stud_top.png"))
    print("ok", out)
