"""Mining icons for PRIMAL HOUR (v113): ore materials, pickaxes, crystal weapons, ore kits and the
mining armour. Same cartoon look as paint_fish_icons.py.

Output: mine_sheet.png, 8x4 grid of 128px icons in the order of ITEMS (= Icons.MineSheet order).
Usage: py tools/paint_mine_icons.py <outdir>
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_ui_icons import Pen, finish, star_pts, shade, C, CELL  # noqa: E402
from PIL import Image  # noqa: E402

ITEMS = ["IronOre", "JadeShard", "Sapphire", "Amethyst", "Sunstone", "VoidCrystal", "Mining", "Pickaxe",
         "StonePick", "IronPick", "SapphirePick", "AmethystPick", "SunstonePick", "VoidPick", "FencePost", "Flashbang",
         "GeodeCarbine", "PrismScatter", "SunstoneSaber", "VoidheartRailgun", "MedSyringe", "Adrenaline", "AutoTurret", "OreCart",
         "IroncladVest", "JadeguardPlate", "GeodeCuirass", "SunforgedMail", "VoidcrystalAegis"]


def circle(p, cx, cy, r, col):
    p.ellipse((cx - r, cy - r, cx + r, cy + r), col)


def glow_bg(p, col):
    circle(p, C, C, 220, shade(col, 0.55))
    circle(p, C, C, 185, shade(col, 0.75))


def sparkle(p, pts, col=(255, 255, 230)):
    for (x, y, r) in pts:
        p.poly(star_pts(x, y, r, r * 0.4, 4), col)


def crystal(p, cx, cy, w, h, col, tilt=0.0):
    """One faceted crystal prism pointing up (tilted by `tilt` radians)."""
    ca, sa = math.cos(tilt), math.sin(tilt)

    def rot(x, y):
        return (cx + x * ca - y * sa, cy + x * sa + y * ca)
    p.poly([rot(-w, 0), rot(-w, -h * 0.7), rot(0, -h), rot(w, -h * 0.7), rot(w, 0), rot(0, h * 0.18)], col)
    p.poly([rot(0, -h), rot(w, -h * 0.7), rot(w, 0), rot(0, h * 0.18)], shade(col, 0.72))
    p.poly([rot(-w * 0.55, -h * 0.62), rot(-w * 0.1, -h * 0.88), rot(-w * 0.15, -h * 0.25), rot(-w * 0.55, -h * 0.12)], (255, 255, 255))


def cluster(p, col, rock, big=1.0):
    p.ellipse((90, 330, 422, 450), rock)
    crystal(p, 256, 380, 52 * big, 270 * big, col)
    crystal(p, 170, 395, 40 * big, 190 * big, shade(col, 0.9), -0.45)
    crystal(p, 345, 395, 40 * big, 200 * big, shade(col, 1.08) if False else col, 0.42)


# --- materials ------------------------------------------------------------------------------------------

def i_ironore(p):
    p.poly([(110, 300), (150, 160), (270, 100), (390, 170), (420, 320), (320, 420), (170, 410)], (95, 88, 92))
    p.poly([(150, 170), (270, 110), (380, 175), (300, 220), (190, 230)], (125, 118, 122))
    for (x, y, r) in ((210, 260, 34), (300, 300, 28), (250, 350, 22), (340, 220, 20)):
        circle(p, x, y, r, (200, 130, 95))
        circle(p, x - r * 0.3, y - r * 0.3, r * 0.35, (240, 190, 150))


def i_jadeshard(p):
    crystal(p, 220, 420, 70, 320, (70, 200, 120), -0.25)
    crystal(p, 330, 420, 50, 220, (50, 170, 100), 0.35)
    sparkle(p, [(400, 130, 30)])


def i_sapphire(p):
    glow_bg(p, (60, 120, 255))
    p.poly([(256, 70), (400, 190), (256, 450), (112, 190)], (40, 90, 230))
    p.poly([(256, 70), (400, 190), (256, 220), (112, 190)], (90, 150, 255))
    p.poly([(256, 220), (400, 190), (256, 450)], (30, 65, 190))
    p.poly([(170, 175), (256, 100), (230, 190)], (255, 255, 255))
    sparkle(p, [(420, 110, 30), (100, 380, 22)])


def i_amethyst(p):
    glow_bg(p, (170, 80, 245))
    cluster(p, (170, 80, 245), (80, 64, 90))
    sparkle(p, [(410, 120, 28)])


def i_sunstone(p):
    glow_bg(p, (255, 200, 60))
    for i in range(10):
        a = i / 10 * math.pi * 2
        p.poly([(C + math.cos(a - 0.18) * 120, C + math.sin(a - 0.18) * 120), (C + math.cos(a) * 205, C + math.sin(a) * 205),
                (C + math.cos(a + 0.18) * 120, C + math.sin(a + 0.18) * 120)], (255, 220, 90))
    p.poly([(C, 110), (370, 200), (370, 320), (C, 400), (142, 320), (142, 200)], (255, 175, 30))
    p.poly([(C, 110), (370, 200), (C, 255), (142, 200)], (255, 225, 110))
    p.poly([(190, 185), (C, 140), (240, 210)], (255, 255, 255))


def i_voidcrystal(p):
    glow_bg(p, (255, 60, 170))
    crystal(p, 256, 440, 80, 380, (40, 20, 60))
    p.poly([(256, 120), (300, 250), (256, 380), (212, 250)], (255, 70, 180))
    circle(p, 256, 250, 34, (255, 200, 240))
    sparkle(p, [(110, 120, 30), (410, 140, 26), (400, 400, 22)], (255, 170, 230))


def i_mining(p):
    circle(p, C, C, 200, (80, 60, 100))
    circle(p, C, C, 165, (120, 95, 150))
    cluster(p, (190, 120, 255), (70, 55, 80), 0.75)
    pick_shape(p, (150, 150, 160), (130, 90, 55), scale=0.7, ox=40, oy=-60)


def i_pickaxe(p):
    pick_shape(p, (170, 172, 180), (140, 95, 55))


# --- pickaxes --------------------------------------------------------------------------------------------

def pick_shape(p, head, handle, glow=None, scale=1.0, ox=0, oy=0):
    def P(x, y):
        return (C + (x - C) * scale + ox, C + (y - C) * scale + oy)
    p.line([P(130, 450), P(330, 150)], handle, int(34 * scale))
    p.line([P(130, 450), P(175, 383)], shade(handle, 0.6), int(44 * scale))  # grip wrap
    # curved head: a crescent with two points
    pts = [P(90, 140), P(190, 100), P(300, 105), P(420, 150), P(470, 230), P(400, 185), P(300, 165), P(200, 170), P(110, 200)]
    p.poly(pts, head)
    p.poly([P(190, 100), P(300, 105), P(420, 150), P(300, 140), P(200, 135)], shade(head, 1.0) if not glow else glow)
    p.rect((P(290, 110)[0], P(290, 110)[1], P(350, 200)[0], P(350, 200)[1]), shade(head, 0.7), int(10 * scale))
    if glow:
        sparkle(p, [P(440, 260) + (28 * scale,), P(110, 260) + (22 * scale,)], glow)


def i_stonepick(p):
    p.line([(130, 450), (330, 150)], (140, 100, 60), 34)
    p.poly([(150, 160), (250, 90), (380, 110), (420, 200), (330, 220), (230, 200)], (125, 120, 115))
    p.poly([(250, 90), (380, 110), (330, 150), (240, 140)], (160, 155, 150))
    p.line([(280, 130), (360, 210)], (170, 130, 80), 16)  # lashing
    p.line([(300, 110), (340, 230)], (170, 130, 80), 12)


def i_ironpick(p):
    pick_shape(p, (165, 170, 180), (130, 85, 50))


def i_sapphirepick(p):
    glow_bg(p, (60, 120, 255))
    pick_shape(p, (60, 120, 255), (60, 55, 70), (150, 200, 255))


def i_amethystpick(p):
    glow_bg(p, (170, 80, 245))
    pick_shape(p, (170, 80, 245), (60, 50, 70), (220, 160, 255))


def i_sunstonepick(p):
    glow_bg(p, (255, 200, 60))
    pick_shape(p, (255, 190, 40), (120, 70, 40), (255, 240, 160))


def i_voidpick(p):
    glow_bg(p, (255, 60, 170))
    pick_shape(p, (50, 25, 70), (30, 20, 40), (255, 110, 210))
    p.line([(120, 175), (440, 185)], (255, 80, 190), 10)


# --- crystal weapons ---------------------------------------------------------------------------------

def gun_body(p, body, trim, glow):
    p.rect((80, 210, 400, 290), body, 20)
    p.rect((380, 225, 480, 265), shade(body, 0.75), 12)
    p.poly([(120, 280), (200, 280), (180, 420), (110, 420)], shade(body, 0.8))
    p.poly([(60, 220), (110, 210), (110, 300), (40, 330)], shade(body, 0.9))
    p.rect((160, 180, 330, 215), trim, 10)
    p.rect((200, 230, 360, 255), glow, 10)


def i_geodecarbine(p):
    glow_bg(p, (70, 150, 245))
    gun_body(p, (70, 70, 85), (110, 170, 255), (140, 200, 255))
    crystal(p, 270, 185, 26, 110, (90, 150, 255))
    crystal(p, 320, 185, 20, 80, (70, 200, 130), 0.3)


def i_prismscatter(p):
    glow_bg(p, (180, 100, 245))
    gun_body(p, (60, 50, 80), (200, 130, 255), (255, 255, 255))
    for k, col in enumerate(((255, 80, 80), (255, 200, 60), (80, 220, 120), (80, 160, 255), (190, 100, 255))):
        p.line([(470, 245), (500, 150 + k * 45)], col, 12)  # rainbow spread
    crystal(p, 250, 185, 30, 110, (200, 140, 255))


def i_sunstonesaber(p):
    glow_bg(p, (255, 200, 60))
    p.poly([(250, 40), (300, 70), (290, 330), (222, 330), (212, 70)], (255, 190, 40))
    p.poly([(250, 40), (300, 70), (290, 330), (256, 330)], (255, 225, 120))
    p.rect((170, 330, 342, 365), (120, 80, 50), 12)
    p.rect((228, 365, 284, 470), (90, 60, 40), 10)
    circle(p, 256, 347, 22, (255, 120, 40))
    sparkle(p, [(380, 110, 34), (130, 160, 24)], (255, 245, 190))


def i_voidheartrailgun(p):
    glow_bg(p, (255, 60, 170))
    gun_body(p, (30, 20, 45), (255, 80, 190), (255, 140, 230))
    for x in (390, 420, 450):
        p.rect((x - 6, 205, x + 6, 285), (255, 90, 200), 4)
    circle(p, 250, 175, 36, (40, 20, 60))
    circle(p, 250, 175, 18, (255, 120, 220))
    sparkle(p, [(420, 110, 36)], (255, 200, 240))


# --- kits -------------------------------------------------------------------------------------------------

def i_fencepost(p):
    p.rect((210, 120, 300, 450), (110, 115, 125), 10)
    p.rect((190, 420, 320, 460), (80, 80, 90), 10)
    for y in (180, 260, 340):
        p.rect((300, y - 10, 440, y + 10), (210, 210, 80), 6)
    p.poly([(240, 40), (290, 40), (260, 100), (300, 100), (225, 190), (245, 120), (210, 120)], (255, 230, 60))


def i_flashbang(p):
    glow_bg(p, (255, 240, 160))
    p.rect((170, 160, 342, 430), (90, 100, 110), 30)
    p.rect((170, 230, 342, 260), (240, 240, 230))
    p.rect((220, 110, 292, 165), (70, 75, 85), 8)
    p.arc((280, 70, 360, 150), 180, 360, (200, 200, 210), 12)
    sparkle(p, [(400, 120, 40), (110, 150, 28)])


def i_medsyringe(p):
    p.line([(120, 400), (380, 140)], (230, 240, 245), 70)
    p.line([(150, 370), (330, 190)], (240, 70, 80), 40)
    p.line([(380, 140), (450, 70)], (190, 195, 205), 10)
    p.line([(90, 430), (130, 390)], (120, 130, 140), 40)
    p.rect((80, 230, 160, 250), (255, 255, 255))


def i_adrenaline(p):
    p.line([(120, 400), (380, 140)], (230, 240, 245), 70)
    p.line([(150, 370), (330, 190)], (255, 190, 40), 40)
    p.line([(380, 140), (450, 70)], (190, 195, 205), 10)
    p.poly([(330, 300), (380, 300), (350, 360), (390, 360), (300, 460), (325, 380), (290, 380)], (255, 230, 60))


def i_autoturret(p):
    p.poly([(140, 450), (256, 330), (372, 450)], (90, 95, 105))
    circle(p, 256, 290, 90, (110, 120, 130))
    p.rect((256, 260, 460, 300), (70, 75, 85), 10)
    circle(p, 230, 280, 26, (255, 90, 60))


def i_orecart(p):
    p.poly([(90, 200), (422, 200), (390, 380), (122, 380)], (110, 80, 55))
    p.rect((90, 190, 422, 220), (80, 80, 90), 6)
    circle(p, 170, 400, 40, (60, 60, 70))
    circle(p, 342, 400, 40, (60, 60, 70))
    crystal(p, 200, 200, 30, 120, (90, 150, 255), -0.3)
    crystal(p, 290, 200, 34, 150, (190, 110, 255), 0.2)


# --- armour ----------------------------------------------------------------------------------------------

def vest(p, body, trim, gem=None):
    p.poly([(140, 110), (210, 90), (256, 140), (302, 90), (372, 110), (410, 200), (380, 440), (132, 440), (102, 200)], body)
    p.poly([(210, 90), (256, 140), (302, 90), (290, 160), (222, 160)], shade(body, 0.7))
    p.rect((132, 400, 380, 440), trim, 10)
    p.line([(256, 170), (256, 400)], shade(body, 0.75), 10)
    for y in (220, 290, 360):
        circle(p, 230, y, 9, trim)
    if gem:
        crystal(p, 256, 330, 44, 150, gem)


def i_ironcladvest(p):
    vest(p, (150, 155, 165), (190, 130, 95))


def i_jadeguardplate(p):
    vest(p, (60, 150, 100), (210, 200, 150), (110, 230, 150))


def i_geodecuirass(p):
    glow_bg(p, (70, 150, 245))
    vest(p, (60, 80, 140), (170, 110, 245), (100, 160, 255))


def i_sunforgedmail(p):
    glow_bg(p, (255, 200, 60))
    vest(p, (200, 140, 40), (255, 230, 140), (255, 210, 80))


def i_voidcrystalaegis(p):
    glow_bg(p, (255, 60, 170))
    vest(p, (40, 25, 60), (255, 90, 200), (255, 110, 210))
    sparkle(p, [(410, 110, 30), (100, 130, 24)], (255, 190, 240))


DRAW = {name: globals()["i_" + name.lower()] for name in ITEMS}


def main(outdir):
    os.makedirs(outdir, exist_ok=True)
    sheet = Image.new("RGBA", (CELL * 8, CELL * 4), (0, 0, 0, 0))
    for i, name in enumerate(ITEMS):
        pen = Pen()
        DRAW[name](pen)
        sheet.paste(finish(pen), ((i % 8) * CELL, (i // 8) * CELL))
    path = os.path.join(outdir, "mine_sheet.png")
    sheet.save(path)
    print("wrote", path)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
