"""Item / reward icons for PRIMAL HOUR (v104): one unique cartoon picture per thing you can pick up
(currencies, cargo, crafting materials, boss trophies) plus the day/night phase icons.
Same look as the UI sheet (paint_ui_icons.py): chunky shapes, thick ink outline, glossy highlight.

Output: item_sheet.png, 8x4 grid of 128px icons in the order of ITEMS (= Icons.ItemSheet order).
Usage: py tools/paint_item_icons.py <outdir>
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_ui_icons import Pen, finish, star_pts, gear_pts, shade, C, CELL  # noqa: E402
from PIL import Image  # noqa: E402

ITEMS = ["Credits", "Amber", "Fossil", "Shard", "Hide", "Bone", "Scales", "AncientResin",
         "ApexTooth", "Scrap", "KingFang", "ColossusPlate", "EmberScale", "ShadowPelt", "LureCrystal", "IronShell",
         "MagmaHorn", "WraithVeil", "PrimalCore", "XP", "Egg", "DNA", "Sun", "Moon",
         "Dusk", "BloodMoon", "Dawn", "Backpack", "Heart", "Ammo", "Trophy", "Unknown"]


def circle(p, cx, cy, r, col):
    p.ellipse((cx - r, cy - r, cx + r, cy + r), col)


def ring_pts(cx, cy, r, n, a0=0.0):
    return [(cx + math.cos(a0 + i / n * math.pi * 2) * r, cy + math.sin(a0 + i / n * math.pi * 2) * r) for i in range(n)]


# --- currencies & cargo ---------------------------------------------------------------------------

def i_credits(p):
    # a stack of gold coins with a dino footprint stamped on the top one
    for k, y in enumerate((360, 300, 240)):
        p.ellipse((90, y - 40, 422, y + 60), (215, 150, 30))
        p.rect((90, y - 20, 422, y + 20), (215, 150, 30))
        p.ellipse((90, y - 80, 422, y + 20), (255, 200, 60) if k == 2 else (240, 180, 45))
    p.ellipse((150, 175, 362, 250), (255, 222, 110))
    circle(p, C, 222, 22, (200, 130, 30))
    for dx in (-40, 0, 40):
        p.poly([(C + dx - 10, 205), (C + dx * 1.4, 178), (C + dx + 10, 205)], (200, 130, 30))


def i_amber(p):
    # a fat glowing honey drop of amber with a mosquito inside
    p.poly([(256, 40), (380, 200), (420, 320), (370, 430), (256, 470), (142, 430), (92, 320), (132, 200)], (245, 135, 20))
    p.poly([(256, 80), (350, 210), (380, 320), (330, 410), (256, 440), (182, 410), (132, 320), (162, 210)], (255, 175, 50))
    p.ellipse((180, 120, 250, 230), (255, 230, 150))  # shine
    p.line([(230, 330), (300, 300)], (110, 60, 20), 14)  # mosquito body
    p.line([(260, 320), (230, 270)], (110, 60, 20), 6)
    p.line([(275, 312), (320, 270)], (110, 60, 20), 6)
    p.line([(300, 300), (330, 290)], (110, 60, 20), 5)


def i_fossil(p):
    # a rock slab with a little dino skeleton fossil pressed into it
    p.poly([(60, 160), (190, 80), (420, 100), (460, 300), (380, 440), (110, 430), (50, 300)], (200, 175, 135))
    p.poly([(90, 180), (200, 115), (400, 130), (425, 300), (360, 405), (130, 400), (85, 300)], (225, 205, 165))
    bone = (110, 85, 60)
    spine = [(130, 330), (190, 290), (260, 270), (330, 260), (390, 230)]
    p.line(spine, bone, 16)
    for (x, y) in spine[1:4]:
        p.line([(x, y - 45), (x, y + 45)], bone, 10)
    p.ellipse((370, 190, 430, 245), bone)  # skull
    p.line([(130, 330), (100, 370)], bone, 12)  # tail


def i_shard(p):
    # three sharp pale-blue fossil shards
    p.poly([(150, 420), (120, 220), (200, 120), (230, 410)], (170, 190, 215))
    p.poly([(240, 440), (230, 160), (300, 50), (330, 430)], (205, 220, 240))
    p.poly([(330, 420), (340, 220), (410, 170), (400, 410)], (150, 170, 200))
    p.poly([(250, 300), (285, 110), (300, 300)], (235, 245, 255))


# --- crafting materials ------------------------------------------------------------------------

def i_hide(p):
    # stretched dino hide with stitches
    p.poly([(90, 120), (190, 150), (256, 80), (322, 150), (422, 120), (400, 260), (440, 400), (320, 380),
            (256, 450), (192, 380), (72, 400), (112, 260)], (175, 120, 75))
    p.poly([(140, 170), (220, 190), (256, 140), (292, 190), (372, 170), (355, 270), (380, 360), (300, 345),
            (256, 400), (212, 345), (132, 360), (157, 270)], (200, 145, 95))
    for (x, y) in ((200, 240), (300, 240), (256, 300), (210, 330), (300, 330)):
        circle(p, x, y, 16, (150, 100, 60))


def i_bone(p):
    p.line([(130, 380), (382, 130)], (246, 236, 214), 80)
    for (x, y), offs in (((130, 380), ((-45, -5), (5, 45))), ((382, 130), ((-5, -45), (45, 5)))):
        for ox, oy in offs:
            circle(p, x + ox, y + oy, 56, (246, 236, 214))
    p.line([(170, 330), (330, 170)], (255, 250, 238), 18)


def i_scales(p):
    # overlapping green scales
    for row in range(3):
        for col in range(3 - (row % 2)):
            cx = 150 + col * 106 + (row % 2) * 53
            cy = 150 + row * 95
            p.poly([(cx - 60, cy), (cx, cy - 70), (cx + 60, cy), (cx, cy + 80)], (80 + row * 25, 160 + row * 15, 100))
            p.poly([(cx - 25, cy), (cx, cy - 40), (cx + 25, cy), (cx, cy + 40)], (150 + row * 20, 220, 150))


def i_resin(p):
    # a dripping glob of sticky orange resin on a twig
    p.line([(70, 150), (440, 120)], (130, 90, 55), 34)
    p.poly([(170, 140), (340, 130), (360, 240), (320, 330), (290, 460), (250, 330), (200, 300), (160, 230)], (255, 160, 30))
    p.poly([(200, 150), (300, 145), (320, 230), (285, 300), (270, 400), (240, 300), (205, 270), (190, 220)], (255, 200, 80))
    circle(p, 230, 200, 22, (255, 240, 180))


def i_apextooth(p):
    # a huge curved serrated tooth
    p.poly([(140, 70), (380, 70), (360, 180), (300, 330), (230, 460), (200, 330), (160, 190)], (245, 240, 220))
    p.poly([(140, 70), (380, 70), (370, 120), (150, 120)], (200, 120, 110))  # gum
    for k in range(6):
        y = 170 + k * 45
        x = 345 - k * 22
        p.poly([(x, y), (x + 22, y + 14), (x - 4, y + 26)], (215, 205, 180))
    p.line([(220, 150), (215, 330)], (255, 255, 250), 14)


def i_scrap(p):
    p.poly(gear_pts(200, 300, 140, 108, 8), (155, 165, 180))
    circle(p, 200, 300, 40, (70, 76, 86))
    p.poly([(270, 70), (440, 100), (420, 190), (250, 160)], (205, 120, 60))  # rusty plate
    circle(p, 300, 120, 12, (120, 70, 40))
    circle(p, 400, 140, 12, (120, 70, 40))
    p.line([(310, 230), (440, 360)], (130, 138, 150), 34)  # bolt
    p.rect((410, 330, 470, 390), (130, 138, 150), 10)


# --- boss trophies (epic / legendary) ---------------------------------------------------------------

def glow_bg(p, col):
    circle(p, C, C, 220, shade(col, 0.55))
    circle(p, C, C, 185, shade(col, 0.75))


def i_kingfang(p):
    glow_bg(p, (230, 50, 40))
    p.poly([(190, 90), (330, 90), (300, 250), (260, 440), (215, 250)], (250, 245, 230))
    p.poly([(190, 90), (330, 90), (320, 130), (200, 130)], (230, 50, 40))
    p.poly(star_pts(256, 110, 40, 18), (255, 210, 60))  # crown jewel


def i_colossusplate(p):
    glow_bg(p, (130, 125, 140))
    p.poly([(120, 120), (392, 120), (430, 250), (370, 410), (142, 410), (82, 250)], (150, 145, 160))
    p.poly([(160, 160), (352, 160), (385, 250), (335, 370), (177, 370), (127, 250)], (180, 175, 192))
    p.line([(180, 200), (330, 330)], (110, 105, 120), 12)  # crack
    p.line([(330, 210), (250, 270)], (110, 105, 120), 10)


def i_emberscale(p):
    glow_bg(p, (255, 110, 30))
    p.poly([(256, 60), (400, 220), (340, 420), (172, 420), (112, 220)], (240, 80, 20))
    p.poly([(256, 110), (360, 230), (315, 380), (197, 380), (152, 230)], (255, 150, 40))
    p.poly([(256, 220), (300, 300), (256, 360), (212, 300)], (255, 230, 120))  # flame core


def i_shadowpelt(p):
    glow_bg(p, (120, 80, 170))
    p.poly([(100, 130), (256, 90), (412, 130), (390, 300), (430, 420), (256, 380), (82, 420), (122, 300)], (55, 40, 80))
    for k in range(4):
        x = 160 + k * 65
        p.line([(x, 150), (x + 30, 350)], (110, 80, 160), 16)  # shimmering stripes


def i_lurecrystal(p):
    glow_bg(p, (60, 230, 220))
    p.line([(256, 470), (256, 330)], (60, 90, 110), 22)
    p.poly([(256, 60), (360, 200), (256, 340), (152, 200)], (60, 230, 220))
    p.poly([(256, 100), (310, 200), (256, 290), (202, 200)], (190, 255, 250))


def i_ironshell(p):
    glow_bg(p, (110, 120, 130))
    p.ellipse((80, 110, 432, 430), (110, 120, 132))
    p.ellipse((120, 150, 392, 390), (150, 160, 172))
    for (x, y) in ring_pts(C, 270, 90, 6):
        circle(p, x, y, 18, (90, 98, 110))
    circle(p, C, 270, 30, (200, 205, 215))


def i_magmahorn(p):
    glow_bg(p, (255, 70, 20))
    pts = [(150, 440), (130, 300), (170, 170), (260, 80), (360, 60), (300, 120), (250, 220), (250, 330), (270, 440)]
    p.poly(pts, (60, 40, 40))
    p.line([(170, 380), (240, 380)], (255, 110, 30), 12)  # glowing cracks
    p.line([(175, 280), (250, 260)], (255, 110, 30), 12)
    p.line([(210, 180), (270, 160)], (255, 140, 40), 10)


def i_wraithveil(p):
    glow_bg(p, (150, 220, 160))
    p.poly([(130, 100), (382, 100), (400, 300), (360, 440), (320, 380), (280, 450), (240, 380), (200, 450), (160, 380), (112, 300)], (200, 250, 210))
    circle(p, 210, 220, 26, (40, 70, 50))
    circle(p, 302, 220, 26, (40, 70, 50))


def i_primalcore(p):
    glow_bg(p, (255, 220, 90))
    p.poly(star_pts(C, C, 200, 120, 8), (255, 190, 50))
    circle(p, C, C, 110, (255, 120, 60))
    circle(p, C, C, 70, (255, 220, 120))
    circle(p, 225, 225, 22, (255, 255, 230))


# --- misc ---------------------------------------------------------------------------------------

def i_xp(p):
    p.poly(star_pts(C, C + 10, 220, 100), (110, 200, 255))
    p.poly(star_pts(C, C + 10, 130, 60), (190, 235, 255))


def i_egg(p):
    p.ellipse((130, 60, 382, 450), (240, 230, 200))
    for (x, y, r) in ((200, 180, 30), (300, 260, 40), (210, 340, 26), (320, 150, 22)):
        circle(p, x, y, r, (150, 190, 110))
    p.line([(160, 280), (210, 250), (240, 290), (290, 255), (340, 285)], (160, 140, 110), 10)  # crack


def i_dna(p):
    for k in range(9):
        t = k / 8
        y = 70 + t * 370
        x1 = C + math.sin(t * math.pi * 2) * 110
        x2 = C - math.sin(t * math.pi * 2) * 110
        p.line([(x1, y), (x2, y)], (255, 210, 80) if k % 2 else (255, 120, 160), 16)
    p.line([(C + math.sin(t / 30 * math.pi * 2) * 110, 70 + t / 30 * 370) for t in range(31)], (240, 80, 140), 34)
    p.line([(C - math.sin(t / 30 * math.pi * 2) * 110, 70 + t / 30 * 370) for t in range(31)], (90, 200, 120), 34)


def sun_rays(p, cx, cy, r1, r2, col, n=12):
    for i in range(n):
        a = i / n * math.pi * 2
        a1, a2 = a - 0.12, a + 0.12
        p.poly([(cx + math.cos(a1) * r1, cy + math.sin(a1) * r1), (cx + math.cos(a) * r2, cy + math.sin(a) * r2),
                (cx + math.cos(a2) * r1, cy + math.sin(a2) * r1)], col)


def i_sun(p):
    sun_rays(p, C, C, 140, 230, (255, 180, 40))
    circle(p, C, C, 150, (255, 205, 50))
    circle(p, C, C, 110, (255, 230, 110))
    # happy face
    circle(p, 215, 235, 14, (150, 90, 20))
    circle(p, 297, 235, 14, (150, 90, 20))
    p.arc((200, 230, 312, 320), 20, 160, (150, 90, 20), 12)


def moon(p, col, crater):
    # crescent: big disc minus an offset disc (ImageDraw writes pixels directly, so a transparent
    # ellipse cuts the bite out)
    p.d.ellipse((70, 70, 442, 442), fill=col + (255,))
    p.d.ellipse((190, 30, 520, 360), fill=(0, 0, 0, 0))
    circle(p, 170, 300, 28, crater)
    circle(p, 230, 380, 18, crater)
    circle(p, 140, 210, 16, crater)
    for (x, y, r) in ((380, 360, 22), (430, 300, 14), (330, 430, 12)):
        p.poly(star_pts(x, y, r, r * 0.45), (255, 240, 150))


def i_moon_(p):
    moon(p, (225, 230, 255), (170, 180, 225))


def i_bloodmoon(p):
    circle(p, C, C, 200, (120, 20, 30))
    circle(p, C, C, 170, (220, 50, 50))
    for (x, y, r) in ((200, 200, 34), (310, 290, 44), (210, 330, 22), (320, 170, 20)):
        circle(p, x, y, r, (170, 30, 40))


def i_dusk(p):
    # sun sinking behind hills, orange-pink
    sun_rays(p, C, 300, 130, 210, (255, 120, 70), 10)
    circle(p, C, 300, 140, (255, 140, 60))
    p.poly([(40, 330), (160, 280), (280, 320), (380, 270), (470, 320), (470, 470), (40, 470)], (110, 70, 120))
    p.poly([(40, 400), (200, 360), (330, 400), (470, 370), (470, 470), (40, 470)], (80, 50, 95))


def i_dawn(p):
    sun_rays(p, C, 300, 130, 210, (255, 210, 90), 10)
    circle(p, C, 300, 140, (255, 225, 100))
    p.poly([(40, 330), (160, 280), (280, 320), (380, 270), (470, 320), (470, 470), (40, 470)], (90, 160, 90))
    p.poly([(40, 400), (200, 360), (330, 400), (470, 370), (470, 470), (40, 470)], (70, 130, 70))


def i_backpack(p):
    col = (165, 105, 60)
    p.rect((120, 120, 392, 450), col, 70)
    p.rect((155, 290, 357, 430), shade(col, 1.25), 34)
    p.arc((180, 50, 332, 200), 180, 360, shade(col, 0.65), 28)
    p.rect((180, 150, 332, 220), shade(col, 0.75), 22)
    p.rect((238, 320, 274, 372), (240, 190, 60), 8)
    p.poly([(330, 140), (400, 60), (420, 150)], (90, 180, 70))  # fern sticking out
    circle(p, 150, 200, 30, (255, 160, 40))  # amber charm


def i_heart(p):
    circle(p, 175, 205, 95, (240, 60, 80))
    circle(p, 337, 205, 95, (240, 60, 80))
    p.poly([(92, 240), (420, 240), (256, 440)], (240, 60, 80))
    circle(p, 165, 185, 30, (255, 170, 180))


def i_ammo(p):
    for k, x in enumerate((150, 256, 362)):
        p.rect((x - 40, 200, x + 40, 440), (200, 150, 50), 10)
        p.poly([(x - 40, 210), (x, 90 + (k % 2) * 20), (x + 40, 210)], (190, 120, 70))
        p.rect((x - 46, 410, x + 46, 440), (160, 110, 40), 6)


def i_trophy(p):
    p.poly([(140, 80), (372, 80), (350, 230), (300, 290), (212, 290), (162, 230)], (255, 200, 50))
    p.arc((60, 100, 200, 240), 90, 270, (230, 170, 40), 26)
    p.arc((312, 100, 452, 240), 270, 90, (230, 170, 40), 26)
    p.rect((226, 290, 286, 370), (230, 170, 40), 8)
    p.rect((160, 370, 352, 440), (140, 90, 50), 14)
    p.poly(star_pts(C, 170, 50, 22), (255, 245, 180))


def i_unknown(p):
    p.rect((110, 110, 402, 402), (120, 130, 150), 50)
    p.arc((190, 150, 322, 280), 180, 70, (255, 255, 255), 30)
    p.line([(290, 260), (256, 300), (256, 320)], (255, 255, 255), 30)
    circle(p, 256, 365, 20, (255, 255, 255))


DRAW = {
    "Credits": i_credits, "Amber": i_amber, "Fossil": i_fossil, "Shard": i_shard, "Hide": i_hide, "Bone": i_bone,
    "Scales": i_scales, "AncientResin": i_resin, "ApexTooth": i_apextooth, "Scrap": i_scrap, "KingFang": i_kingfang,
    "ColossusPlate": i_colossusplate, "EmberScale": i_emberscale, "ShadowPelt": i_shadowpelt,
    "LureCrystal": i_lurecrystal, "IronShell": i_ironshell, "MagmaHorn": i_magmahorn, "WraithVeil": i_wraithveil,
    "PrimalCore": i_primalcore, "XP": i_xp, "Egg": i_egg, "DNA": i_dna, "Sun": i_sun, "Moon": i_moon_,
    "Dusk": i_dusk, "BloodMoon": i_bloodmoon, "Dawn": i_dawn, "Backpack": i_backpack, "Heart": i_heart,
    "Ammo": i_ammo, "Trophy": i_trophy, "Unknown": i_unknown,
}


def main(outdir):
    os.makedirs(outdir, exist_ok=True)
    sheet = Image.new("RGBA", (CELL * 8, CELL * 4), (0, 0, 0, 0))
    for i, name in enumerate(ITEMS):
        pen = Pen()
        DRAW[name](pen)
        sheet.paste(finish(pen), ((i % 8) * CELL, (i // 8) * CELL))
    path = os.path.join(outdir, "item_sheet.png")
    sheet.save(path)
    print("wrote", path)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
