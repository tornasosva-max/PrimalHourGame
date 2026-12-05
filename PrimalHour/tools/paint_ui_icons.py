"""Cartoon UI icons for PRIMAL HOUR (v94): bright, chunky, thick dark outline, glossy highlight,
so younger players can read every button at a glance.

Outputs (to <outdir>):
  ui_sheet.png   8x4 grid of 128px full-colour icons (order = ICONS, transparent background)
  stripes.png    128px tileable diagonal white stripes (overlaid on buttons at low opacity)
Usage: py tools/paint_ui_icons.py <outdir>
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

SS = 512          # supersampled working size per icon
CELL = 128
INK = (34, 22, 16, 255)
C = SS / 2

ICONS = ["Map", "Journal", "Armory", "Gear", "Garage", "Skills", "GeneLab", "Quests",
         "Store", "Settings", "Inventory", "Crafting", "Weapons", "Gadgets", "Consumables", "Backpacks",
         "Melee", "Guns", "Boss", "All", "Bone", "Leaf", "Ammonite", "Footprint",
         "Fern", "Coin", "Amber", "Heart", "Scrap", "Armor", "Egg", "Lock"]


def rgba(c, a=255):
    return (c[0], c[1], c[2], a)


def shade(c, k):
    """k < 1 darker, k > 1 lighter."""
    if k <= 1:
        return tuple(int(v * k) for v in c[:3])
    return tuple(int(v + (255 - v) * (k - 1)) for v in c[:3])


class Pen:
    """Draws on a colour layer. Everything drawn adds to the silhouette that gets the ink outline."""

    def __init__(self):
        self.img = Image.new("RGBA", (SS, SS), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def poly(self, pts, col, line=None, w=10):
        self.d.polygon(pts, fill=rgba(col))
        if line:
            self.d.line(pts + [pts[0]], fill=rgba(line), width=w, joint="curve")

    def rect(self, box, col, r=0, line=None, w=10):
        if r:
            self.d.rounded_rectangle(box, r, fill=rgba(col), outline=rgba(line) if line else None, width=w if line else 0)
        else:
            self.d.rectangle(box, fill=rgba(col), outline=rgba(line) if line else None, width=w if line else 0)

    def ellipse(self, box, col, line=None, w=10):
        self.d.ellipse(box, fill=rgba(col), outline=rgba(line) if line else None, width=w if line else 0)

    def line(self, pts, col, w=14):
        self.d.line(pts, fill=rgba(col), width=w, joint="curve")
        for p in (pts[0], pts[-1]):
            self.d.ellipse((p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2), fill=rgba(col))

    def arc(self, box, a0, a1, col, w=14):
        self.d.arc(box, a0, a1, fill=rgba(col), width=w)


def finish(pen: Pen) -> Image.Image:
    """Ink outline around the silhouette, soft drop shadow, glossy top highlight."""
    art = pen.img
    alpha = art.split()[3]
    outline = alpha.filter(ImageFilter.MaxFilter(29))
    shadow = outline.filter(ImageFilter.GaussianBlur(10))
    base = Image.new("RGBA", (SS, SS), (0, 0, 0, 0))
    sh = Image.new("RGBA", (SS, SS), (0, 0, 0, 110))
    base.paste(sh, (0, 14), shadow)
    ink = Image.new("RGBA", (SS, SS), INK)
    base.paste(ink, (0, 0), outline)
    base = Image.alpha_composite(base, art)
    # gloss: white band over the upper part of the silhouette
    gloss = Image.new("L", (SS, SS), 0)
    gd = ImageDraw.Draw(gloss)
    gd.ellipse((-SS * 0.2, -SS * 0.75, SS * 1.2, SS * 0.42), fill=70)
    gloss = ImageChops.multiply(gloss, alpha.filter(ImageFilter.MinFilter(9)))
    white = Image.new("RGBA", (SS, SS), (255, 255, 255, 255))
    base.paste(white, (0, 0), gloss)
    return base.resize((CELL, CELL), Image.LANCZOS)


# ------------------------------------------------------------------------------------- the icons

def i_map(p):
    cols = [(240, 214, 150), (222, 190, 120), (240, 214, 150)]
    xs = [70, 194, 318, 442]
    for i in range(3):
        y0 = 110 if i % 2 == 0 else 80
        p.poly([(xs[i], y0), (xs[i + 1], 190 - y0 + 0), (xs[i + 1], 190 - y0 + 300), (xs[i], y0 + 300)], cols[i], INK[:3], 8)
    p.line([(120, 330), (170, 280), (230, 300), (290, 240)], (90, 140, 70), 12)   # trail
    p.line([(310, 200), (370, 260)], (220, 50, 40), 22)                              # red X
    p.line([(370, 200), (310, 260)], (220, 50, 40), 22)


def i_journal(p):
    p.rect((110, 70, 410, 440), (120, 80, 50), 26)
    p.rect((150, 90, 400, 420), (246, 232, 200), 14)
    p.rect((110, 70, 170, 440), (90, 58, 36), 20)
    # dino footprint on the page
    p.ellipse((240, 250, 320, 350), (120, 80, 50))
    for dx, dy in ((-40, -60), (0, -85), (40, -60)):
        p.poly([(280 + dx - 16, 260 + dy + 40), (280 + dx, 260 + dy - 10), (280 + dx + 16, 260 + dy + 40)], (120, 80, 50))


def i_gun(p, body=(70, 76, 84), accent=(255, 140, 40)):
    p.rect((80, 190, 400, 260), body, 16)            # receiver
    p.rect((380, 205, 460, 240), shade(body, 0.8), 8)  # barrel
    p.rect((90, 150, 300, 200), accent, 14)           # top plate
    p.poly([(140, 255), (220, 255), (190, 380), (120, 380)], (120, 78, 46))  # grip
    p.rect((210, 255, 300, 300), shade(body, 0.8), 10)  # mag
    p.ellipse((300, 160, 340, 190), (120, 220, 255))   # sight lens


def i_armory(p):
    p.poly([(256, 40), (440, 110), (420, 300), (256, 460), (92, 300), (72, 110)], (200, 60, 50))  # shield
    p.poly([(256, 80), (400, 135), (385, 290), (256, 415), (127, 290), (112, 135)], (235, 90, 70))
    # crossed swords: steel blades with gold guards and brown grips
    for s in (-1, 1):
        p.poly([(256 - s * 150, 95), (256 - s * 120, 85), (256 + s * 60, 300), (256 + s * 35, 320)], (225, 230, 240))
        p.line([(256 + s * 10, 330), (256 + s * 95, 260)], (240, 190, 60), 26)
        p.line([(256 + s * 55, 300), (256 + s * 120, 390)], (130, 80, 45), 30)
        p.ellipse((256 + s * 120 - 22, 368, 256 + s * 120 + 22, 412), (240, 190, 60))


def i_backpack(p, col=(70, 150, 80)):
    p.rect((130, 120, 382, 440), col, 60)
    p.rect((165, 290, 347, 420), shade(col, 1.25), 30)
    p.arc((180, 50, 332, 200), 180, 360, shade(col, 0.7), 26)
    p.rect((190, 160, 322, 210), shade(col, 0.75), 18)
    p.rect((240, 320, 272, 370), (240, 190, 60), 8)


def i_garage(p):
    p.rect((70, 200, 440, 330), (240, 150, 40), 30)    # jeep body
    p.poly([(150, 200), (190, 120), (330, 120), (370, 200)], (120, 200, 240))
    p.rect((180, 135, 250, 195), (190, 235, 255), 8)
    p.rect((270, 135, 340, 195), (190, 235, 255), 8)
    for x in (150, 360):
        p.ellipse((x - 62, 270, x + 62, 394), (40, 40, 44))
        p.ellipse((x - 28, 304, x + 28, 360), (170, 170, 176))


def star_pts(cx, cy, r1, r2, n=5):
    pts = []
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = -math.pi / 2 + i * math.pi / n
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def i_skills(p):
    p.poly(star_pts(C, C + 15, 215, 95), (255, 200, 40))
    p.poly(star_pts(C, C + 15, 130, 58), (255, 230, 120))


def i_genelab(p):
    for k in range(9):
        t = k / 8
        y = 70 + t * 370
        x1 = C + math.sin(t * math.pi * 2) * 110
        x2 = C - math.sin(t * math.pi * 2) * 110
        p.line([(x1, y), (x2, y)], (200, 120, 255) if k % 2 else (120, 220, 200), 16)
    pts1 = [(C + math.sin(t / 30 * math.pi * 2) * 110, 70 + t / 30 * 370) for t in range(31)]
    pts2 = [(C - math.sin(t / 30 * math.pi * 2) * 110, 70 + t / 30 * 370) for t in range(31)]
    p.line(pts1, (170, 80, 230), 34)
    p.line(pts2, (60, 180, 160), 34)


def i_quests(p):
    p.rect((120, 90, 392, 430), (246, 232, 200), 20)
    p.ellipse((100, 60, 412, 130), (220, 190, 140))
    p.ellipse((100, 395, 412, 465), (220, 190, 140))
    p.line([(170, 260), (230, 320), (350, 180)], (60, 180, 80), 40)   # big tick


def i_store(p):
    p.poly([(110, 180), (402, 180), (430, 450), (82, 450)], (240, 80, 120))
    p.arc((170, 80, 342, 260), 180, 360, (170, 40, 80), 26)
    p.ellipse((190, 250, 322, 382), (255, 210, 60))
    p.ellipse((222, 282, 290, 350), (255, 236, 140))


def gear_pts(cx, cy, r1, r2, teeth=8):
    pts = []
    for i in range(teeth * 4):
        a = i / (teeth * 4) * math.pi * 2
        r = r1 if (i % 4) in (0, 1) else r2
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def i_settings(p):
    p.poly(gear_pts(C, C, 200, 160), (150, 160, 175))
    p.ellipse((C - 70, C - 70, C + 70, C + 70), (60, 66, 76))


def i_inventory(p):
    p.rect((80, 210, 432, 430), (160, 100, 50), 24)     # chest
    p.poly([(80, 230), (110, 120), (402, 120), (432, 230)], (190, 120, 60))
    p.rect((80, 215, 432, 245), (240, 190, 60), 6)
    p.rect((230, 200, 282, 290), (240, 190, 60), 10)    # lock
    for x in (120, 392):
        p.rect((x - 14, 130, x + 14, 425), (240, 190, 60), 6)


def i_crafting(p):
    # anvil
    p.poly([(90, 250), (420, 250), (380, 310), (300, 320), (330, 430), (180, 430), (210, 320), (130, 310)], (90, 96, 110))
    p.poly([(60, 250), (90, 220), (420, 220), (420, 250)], (120, 128, 140))
    # hammer
    p.line([(250, 70), (380, 200)], (150, 100, 60), 30)
    p.rect((180, 40, 300, 110), (200, 205, 215), 14)
    # spark
    p.poly(star_pts(150, 170, 55, 20, 4), (255, 200, 60))


def i_gadgets(p):
    p.rect((130, 120, 380, 440), (60, 150, 200), 40)
    p.rect((165, 160, 345, 330), (20, 40, 40), 20)
    p.arc((190, 190, 320, 320), 200, 340, (120, 255, 160), 12)
    p.arc((220, 220, 290, 290), 200, 340, (120, 255, 160), 12)
    p.ellipse((245, 245, 265, 265), (120, 255, 160))
    p.line([(330, 120), (380, 50)], (60, 66, 76), 20)
    p.ellipse((360, 30, 400, 70), (255, 80, 60))
    p.ellipse((190, 360, 240, 410), (255, 200, 60))
    p.ellipse((270, 360, 320, 410), (255, 90, 80))


def i_consumables(p):
    p.rect((90, 150, 422, 430), (235, 60, 60), 40)       # med kit
    p.arc((180, 80, 332, 230), 180, 360, (150, 30, 30), 26)
    p.rect((216, 200, 296, 390), (255, 255, 255), 10)
    p.rect((161, 255, 351, 335), (255, 255, 255), 10)


def i_melee(p):
    p.poly([(330, 60), (380, 80), (220, 330), (180, 300)], (220, 226, 235))   # blade
    p.poly([(330, 60), (380, 80), (360, 100)], (255, 255, 255))
    p.line([(130, 280), (270, 370)], (240, 190, 60), 30)                          # guard
    p.line([(190, 330), (110, 440)], (150, 90, 50), 38)                           # handle
    p.ellipse((80, 420, 130, 470), (240, 190, 60))


def i_guns(p):
    # long rifle with a wooden stock and a scope
    p.poly([(40, 250), (150, 215), (170, 290), (60, 330)], (150, 95, 55))      # stock
    p.rect((140, 215, 360, 275), (70, 90, 70), 14)                            # receiver
    p.rect((340, 228, 480, 252), (55, 60, 66), 8)                             # barrel
    p.rect((190, 160, 320, 200), (40, 44, 50), 16)                            # scope
    p.ellipse((300, 158, 340, 202), (120, 220, 255))
    p.poly([(190, 270), (240, 270), (225, 350), (180, 350)], (150, 95, 55))   # grip
    p.rect((250, 270, 300, 330), (55, 60, 66), 8)                             # mag


def i_boss(p):
    # cartoon T-rex skull
    p.poly([(80, 230), (150, 120), (330, 100), (440, 170), (450, 260), (380, 300), (200, 310), (110, 300)], (240, 230, 205))
    p.ellipse((260, 140, 340, 220), (40, 30, 26))
    p.ellipse((285, 160, 315, 190), (255, 70, 50))
    p.poly([(110, 300), (200, 310), (380, 300), (360, 380), (150, 390)], (225, 212, 185))
    for x in range(140, 380, 40):
        p.poly([(x, 300), (x + 20, 340), (x + 40, 300)], (255, 255, 255))
    p.ellipse((120, 200, 160, 240), (40, 30, 26))


def i_all(p):
    cols = [(240, 90, 80), (90, 180, 240), (110, 210, 110), (255, 200, 60)]
    for k, (x, y) in enumerate(((90, 90), (276, 90), (90, 276), (276, 276))):
        p.rect((x, y, x + 146, y + 146), cols[k], 30)


def i_bone(p):
    p.line([(140, 370), (372, 140)], (246, 238, 220), 70)
    for (x, y) in ((140, 370), (372, 140)):
        for ox, oy in ((-40, -10), (10, 40)) if (x, y) == (140, 370) else ((-10, -40), (40, 10)):
            p.ellipse((x + ox - 52, y + oy - 52, x + ox + 52, y + oy + 52), (246, 238, 220))


def i_leaf(p):
    p.poly([(256, 40), (380, 140), (400, 290), (300, 420), (256, 470), (212, 420), (112, 290), (132, 140)], (90, 190, 70))
    p.line([(256, 80), (256, 460)], (50, 130, 50), 14)
    for k in range(4):
        y = 150 + k * 70
        p.line([(256, y + 30), (330, y - 20)], (50, 130, 50), 10)
        p.line([(256, y + 30), (182, y - 20)], (50, 130, 50), 10)


def i_ammonite(p):
    p.ellipse((70, 70, 442, 442), (220, 170, 110))
    pts = []
    for k in range(240):
        t = k / 240 * math.pi * 6
        r = 180 * (1 - k / 260)
        pts.append((C + math.cos(t) * r, C + math.sin(t) * r))
    p.line(pts, (150, 100, 60), 14)
    for k in range(16):
        a = k / 16 * math.pi * 2
        p.line([(C + math.cos(a) * 120, C + math.sin(a) * 120), (C + math.cos(a) * 178, C + math.sin(a) * 178)], (180, 130, 80), 8)


def i_footprint(p):
    p.ellipse((165, 260, 347, 440), (120, 200, 90))
    for dx, dy in ((-110, 30), (0, -20), (110, 30)):
        cx, cy = C + dx, 190 + dy
        p.ellipse((cx - 48, cy - 70, cx + 48, cy + 70), (120, 200, 90))
        p.poly([(cx - 22, cy - 60), (cx, cy - 120), (cx + 22, cy - 60)], (240, 236, 220))  # claw


def i_fern(p):
    stem = [(256 + math.sin(t / 20 * 1.2) * 40, 470 - t / 20 * 420) for t in range(21)]
    for k in range(1, 20, 2):
        x, y = stem[k]
        s = 1 - k / 22
        p.poly([(x, y), (x - 150 * s, y - 40 * s), (x - 20, y + 30 * s)], (80, 180, 70))
        p.poly([(x, y), (x + 150 * s, y - 40 * s), (x + 20, y + 30 * s)], (100, 200, 80))
    p.line(stem, (50, 120, 40), 14)


def i_coin(p):
    p.ellipse((70, 70, 442, 442), (240, 180, 40))
    p.ellipse((120, 120, 392, 392), (255, 215, 80))
    p.rect((226, 170, 286, 342), (240, 180, 40), 12)


def i_amber(p):
    p.poly([(256, 50), (420, 190), (360, 440), (152, 440), (92, 190)], (255, 150, 30))
    p.poly([(256, 50), (330, 190), (256, 440), (182, 190)], (255, 190, 80))
    p.ellipse((230, 250, 290, 300), (120, 70, 20))   # bug inside


def i_heart(p):
    p.ellipse((80, 110, 270, 300), (240, 60, 80))
    p.ellipse((242, 110, 432, 300), (240, 60, 80))
    p.poly([(92, 240), (420, 240), (256, 440)], (240, 60, 80))


def i_scrap(p):
    p.poly(gear_pts(200, 300, 130, 100, 7), (150, 160, 175))
    p.ellipse((165, 265, 235, 335), (60, 66, 76))
    p.rect((260, 90, 430, 160), (200, 120, 60), 10)     # rusty plate
    p.line([(280, 200), (420, 330)], (120, 128, 140), 30)  # bolt
    p.rect((390, 300, 450, 360), (120, 128, 140), 10)


def i_armor(p):
    p.poly([(140, 90), (372, 90), (440, 160), (400, 220), (380, 440), (132, 440), (112, 220), (72, 160)], (90, 140, 200))
    p.poly([(200, 90), (312, 90), (256, 170)], (40, 60, 90))
    p.rect((190, 230, 322, 380), (130, 180, 235), 20)
    p.ellipse((236, 280, 276, 320), (255, 200, 60))


def i_egg(p):
    p.ellipse((130, 60, 382, 450), (130, 210, 120))
    for (x, y, r) in ((200, 180, 30), (300, 260, 40), (210, 340, 26), (320, 150, 22)):
        p.ellipse((x - r, y - r, x + r, y + r), (80, 160, 80))


def i_lock(p):
    p.arc((160, 70, 352, 280), 180, 360, (170, 176, 186), 40)
    p.rect((130, 200, 382, 440), (240, 190, 60), 30)
    p.ellipse((226, 270, 286, 330), (90, 60, 20))
    p.rect((246, 300, 266, 380), (90, 60, 20), 6)


DRAW = {
    "Map": i_map, "Journal": i_journal, "Armory": i_armory, "Gear": i_backpack, "Garage": i_garage,
    "Skills": i_skills, "GeneLab": i_genelab, "Quests": i_quests, "Store": i_store, "Settings": i_settings,
    "Inventory": i_inventory, "Crafting": i_crafting, "Weapons": lambda p: i_gun(p), "Gadgets": i_gadgets,
    "Consumables": i_consumables, "Backpacks": lambda p: i_backpack(p, (200, 110, 50)), "Melee": i_melee,
    "Guns": i_guns, "Boss": i_boss, "All": i_all, "Bone": i_bone, "Leaf": i_leaf, "Ammonite": i_ammonite,
    "Footprint": i_footprint, "Fern": i_fern, "Coin": i_coin, "Amber": i_amber, "Heart": i_heart,
    "Scrap": i_scrap, "Armor": i_armor, "Egg": i_egg, "Lock": i_lock,
}


def stripes():
    img = Image.new("RGBA", (CELL * 4, CELL * 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    n = CELL * 4
    step = n // 4
    for k in range(-4, 9):
        x = k * step
        d.polygon([(x, n), (x + step // 2, n), (x + step // 2 + n, 0), (x + n, 0)], fill=(255, 255, 255, 255))
    return img.resize((CELL, CELL), Image.LANCZOS)


def main(outdir):
    os.makedirs(outdir, exist_ok=True)
    sheet = Image.new("RGBA", (CELL * 8, CELL * 4), (0, 0, 0, 0))
    for i, name in enumerate(ICONS):
        pen = Pen()
        DRAW[name](pen)
        sheet.paste(finish(pen), ((i % 8) * CELL, (i // 8) * CELL))
    sheet.save(os.path.join(outdir, "ui_sheet.png"))
    stripes().save(os.path.join(outdir, "stripes.png"))
    print("wrote", outdir)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
