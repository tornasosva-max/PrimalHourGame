"""PRIMAL HOUR v141 UI art: a second sheet of 32 cartoon icons in the same style as
paint_ui_icons.py (thick ink outline, soft drop shadow, glossy top), plus tintable shapes for the
new cartoon panels:

  ui_sheet2.png   8x4 grid of 128px icons (order = ICONS2)
  card.png        256px rounded "plastic" card, 9-slice (48,48,208,208): ink outline, gloss, darker lip
  pill.png        128x64 stadium bar, 9-slice (32,31,96,33)
  ribbon.png      512x128 banner with folded tails, 9-slice (120,20,392,108)
  sticker.png     256px starburst badge (BEST VALUE, +15%)
  burst.png       512px sunburst rays (white, fades out), sits behind featured things
  glow.png        256px soft round glow
White/grey art so ImageColor3 tints it. Usage: py tools/paint_ui_v141.py <outdir>
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_ui_icons import Pen, finish, star_pts, gear_pts, shade, INK, SS, C, CELL  # noqa: E402

ICONS2 = ["Crown", "Gem", "Gift", "CoinStack", "Chest", "Lightning", "RedMoon", "Ticket",
          "Sparkle", "TwoX", "Magnet", "Blueprint", "Paw", "Loadouts", "ThumbsUp", "Check",
          "Close", "Clock", "Calendar", "Fire", "Skull", "Revive", "Bell", "Keyboard",
          "Info", "Warning", "Hourglass", "Speaker", "DinoHead", "Target", "Rocket", "Trophy"]

INKC = INK[:3]
CLEAR = (0, 0, 0, 0)


def rot(pts, cx, cy, deg):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * ca - (y - cy) * sa, cy + (x - cx) * sa + (y - cy) * ca) for x, y in pts]


def cut_ellipse(p, box):
    p.d.ellipse(box, fill=CLEAR)


def outlined_line(p, pts, col, w, ink_w=None):
    """A thick stroke with its own ink edge (for glyphs drawn on top of a filled shape)."""
    p.line(pts, INKC, ink_w or (w + 22))
    p.line(pts, col, w)


# ------------------------------------------------------------------------------------- icons

def i_crown(p):
    gold, deep, light = (255, 196, 40), (225, 150, 25), (255, 232, 130)
    p.poly([(84, 350), (100, 150), (178, 250), (256, 100), (334, 250), (412, 150), (428, 350)], gold)
    p.poly([(130, 330), (138, 220), (186, 290), (256, 175), (326, 290), (374, 220), (382, 330)], light)
    p.rect((90, 318, 422, 412), deep, 22)
    p.rect((104, 330, 408, 360), gold, 12)
    for (x, y) in ((100, 150), (256, 100), (412, 150)):
        p.ellipse((x - 32, y - 32, x + 32, y + 32), light)
        p.ellipse((x - 14, y - 22, x + 6, y - 4), (255, 255, 255))
    p.ellipse((222, 336, 290, 404), (230, 40, 70))
    p.ellipse((236, 346, 258, 368), (255, 150, 170))
    for x in (150, 362):
        p.ellipse((x - 26, 344, x + 26, 396), (60, 170, 255))
        p.ellipse((x - 12, 352, x + 2, 366), (190, 235, 255))


def i_gem(p):
    p.poly([(150, 100), (362, 100), (452, 205), (256, 456), (60, 205)], (70, 190, 255))
    p.poly([(150, 100), (256, 100), (200, 205)], (200, 245, 255))
    p.poly([(256, 100), (362, 100), (312, 205)], (140, 225, 255))
    p.poly([(150, 100), (200, 205), (60, 205)], (120, 215, 255))
    p.poly([(362, 100), (452, 205), (312, 205)], (60, 160, 240))
    p.poly([(60, 205), (200, 205), (256, 456)], (40, 130, 225))
    p.poly([(312, 205), (452, 205), (256, 456)], (55, 155, 240))
    p.poly([(200, 205), (312, 205), (256, 456)], (90, 200, 255))
    p.poly(star_pts(178, 150, 34, 10, 4), (255, 255, 255))


def i_gift(p):
    p.rect((92, 236, 420, 452), (225, 55, 95), 22)
    p.rect((92, 236, 420, 270), (190, 40, 75), 10)
    p.rect((70, 176, 442, 256), (250, 90, 125), 20)
    p.rect((222, 176, 290, 452), (255, 205, 55), 8)
    p.rect((234, 176, 254, 452), (255, 235, 140), 4)
    # bow: two loops and a knot
    for s in (-1, 1):
        p.poly([(256, 176), (256 + s * 150, 80), (256 + s * 170, 150), (256 + s * 60, 186)], (255, 205, 55))
        p.poly([(256, 176), (256 + s * 120, 105), (256 + s * 130, 145), (256 + s * 50, 180)], (255, 230, 120))
    p.ellipse((222, 146, 290, 206), (240, 170, 30))


def coin(p, cx, cy, rx=92, ry=34, edge=(205, 140, 25), face=(255, 205, 55), shine=(255, 232, 140)):
    p.rect((cx - rx, cy, cx + rx, cy + 22), edge)
    p.ellipse((cx - rx, cy - ry + 22, cx + rx, cy + ry + 22), edge)
    p.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), face)
    p.ellipse((cx - rx * 0.62, cy - ry * 0.62, cx + rx * 0.62, cy + ry * 0.62), shine)


def i_coinstack(p):
    for k in range(4):
        coin(p, 150, 400 - k * 34, 84, 30)
    for k in range(6):
        coin(p, 340, 410 - k * 34, 84, 30)
    for k in range(3):
        coin(p, 245, 440 - k * 34, 84, 30)
    p.poly(star_pts(110, 150, 46, 14, 4), (255, 255, 255))


def i_chest(p):
    wood, dark, gold = (170, 100, 50), (120, 68, 34), (255, 200, 50)
    # coins spilling out the top
    for (x, y) in ((150, 200), (220, 170), (300, 180), (360, 205), (260, 140), (190, 140), (330, 140)):
        p.ellipse((x - 50, y - 30, x + 50, y + 30), (255, 205, 55))
        p.ellipse((x - 28, y - 16, x + 28, y + 16), (255, 232, 140))
    p.poly([(250, 70), (290, 110), (250, 160), (210, 110)], (90, 210, 255))  # a gem on top
    p.rect((70, 220, 442, 450), wood, 26)
    p.rect((70, 210, 442, 280), dark, 20)
    for x in (110, 402):
        p.rect((x - 18, 212, x + 18, 448), gold, 8)
    p.rect((70, 268, 442, 292), gold, 6)
    p.rect((216, 260, 296, 360), gold, 14)
    p.ellipse((242, 290, 270, 318), (90, 50, 20))
    p.rect((250, 305, 262, 340), (90, 50, 20), 4)


def i_lightning(p):
    p.poly([(300, 36), (110, 286), (236, 286), (180, 476), (412, 206), (284, 206), (352, 36)], (255, 205, 30))
    p.poly([(296, 80), (160, 262), (262, 262), (226, 400), (370, 228), (262, 228), (320, 80)], (255, 240, 140))


def i_redmoon(p):
    p.ellipse((70, 70, 442, 442), (210, 30, 45))
    p.ellipse((96, 84, 420, 408), (240, 60, 70))
    for (x, y, r) in ((190, 190, 46), (320, 290, 60), (200, 330, 30), (330, 160, 24)):
        p.ellipse((x - r, y - r, x + r, y + r), (175, 20, 35))
        p.ellipse((x - r + 8, y - r + 8, x + r - 10, y + r - 10), (200, 35, 50))
    p.ellipse((130, 120, 190, 170), (255, 140, 140))


def i_ticket(p):
    body = rot([(70, 170), (442, 170), (442, 342), (70, 342)], C, C, -18)
    p.poly(body, (255, 190, 40))
    inner = rot([(100, 196), (412, 196), (412, 316), (100, 316)], C, C, -18)
    p.poly(inner, (255, 220, 110))
    # notches cut out of both ends
    for (x, y) in rot([(70, 256), (442, 256)], C, C, -18):
        cut_ellipse(p, (x - 34, y - 34, x + 34, y + 34))
    # perforation + a star
    for k in range(6):
        a, b = rot([(330, 190 + k * 24), (330, 202 + k * 24)], C, C, -18)
        p.line([a, b], (215, 140, 20), 10)
    sx, sy = rot([(210, 256)], C, C, -18)[0]
    p.poly(star_pts(sx, sy, 72, 30), (240, 90, 60))


def i_sparkle(p):
    p.poly(star_pts(220, 280, 200, 48, 4), (255, 236, 120))
    p.poly(star_pts(220, 280, 110, 26, 4), (255, 255, 230))
    p.poly(star_pts(392, 122, 92, 24, 4), (255, 255, 255))
    p.poly(star_pts(400, 392, 62, 17, 4), (255, 210, 80))


def i_twox(p):
    p.poly(star_pts(C, C, 236, 196, 16), (235, 55, 60))
    p.ellipse((86, 86, 426, 426), (250, 80, 80))
    w = 46
    # "2"
    outlined_line(p, [(118, 208), (140, 170), (180, 152), (222, 162), (244, 200), (236, 240), (124, 352), (254, 352)], (255, 255, 255), w)
    # "X"
    outlined_line(p, [(288, 214), (396, 352)], (255, 255, 255), w)
    outlined_line(p, [(396, 214), (288, 352)], (255, 255, 255), w)


def i_magnet(p):
    red, dark = (225, 45, 50), (175, 25, 35)
    p.arc((96, 96, 416, 416), 180, 360, red, 96)
    p.rect((96, 250, 192, 380), red)
    p.rect((320, 250, 416, 380), red)
    p.arc((96, 96, 416, 416), 200, 250, (255, 120, 120), 24)
    for x in (96, 320):
        p.rect((x, 370, x + 96, 446), (225, 228, 238), 10)
        p.rect((x + 8, 378, x + 30, 438), (255, 255, 255), 6)
    _ = dark
    # little amber bits being pulled in
    for (x, y, s) in ((256, 470 - 60, 1.0), (200, 300, 0.7), (312, 310, 0.8)):
        p.poly([(x, y - 34 * s), (x + 24 * s, y), (x, y + 34 * s), (x - 24 * s, y)], (255, 160, 40))


def i_blueprint(p):
    sheet = rot([(80, 110), (432, 110), (432, 420), (80, 420)], C, C, -6)
    p.poly(sheet, (50, 110, 210))
    for k in range(1, 7):
        a = rot([(80 + k * 50, 116), (80 + k * 50, 414)], C, C, -6)
        p.line(a, (90, 150, 235), 6)
    for k in range(1, 6):
        a = rot([(86, 110 + k * 52), (426, 110 + k * 52)], C, C, -6)
        p.line(a, (90, 150, 235), 6)
    gun = rot([(140, 250), (330, 250), (330, 230), (390, 230), (390, 262), (300, 262), (290, 320), (250, 320), (250, 282), (140, 282)], C, C, -6)
    p.poly(gun, (235, 245, 255))
    p.ellipse((96, 84, 176, 140), (35, 85, 175))
    # pencil
    p.line([(330, 440), (452, 318)], (255, 190, 40), 40)
    p.poly([(330, 440), (306, 470), (346, 456)], (250, 220, 170))


def i_paw(p):
    brown, pad = (170, 105, 60), (245, 175, 140)
    p.ellipse((150, 230, 362, 430), brown)
    p.ellipse((190, 280, 322, 400), pad)
    for (x, y, rx, ry) in ((110, 220, 52, 66), (200, 130, 54, 70), (312, 130, 54, 70), (402, 220, 52, 66)):
        p.ellipse((x - rx, y - ry, x + rx, y + ry), brown)
        p.ellipse((x - rx * 0.55, y - ry * 0.55, x + rx * 0.55, y + ry * 0.55), pad)


def i_loadouts(p):
    cols = [(120, 130, 150), (150, 110, 200), (200, 140, 255)]
    for k in range(3):
        x0, y0 = 70 + k * 46, 90 + k * 58
        p.rect((x0, y0, x0 + 300, y0 + 190), shade(cols[k], 0.8), 28)
        p.rect((x0 + 16, y0 + 16, x0 + 284, y0 + 174), cols[k], 20)
    # a sword + gun silhouette on the front card
    p.line([(200, 360), (330, 250)], (235, 240, 250), 18)
    p.line([(190, 330), (230, 370)], (255, 200, 60), 16)
    p.ellipse((340, 330, 470, 460), (80, 200, 90))
    p.line([(405, 360), (405, 430)], (255, 255, 255), 24)
    p.line([(370, 395), (440, 395)], (255, 255, 255), 24)


def i_thumbsup(p):
    skin, dark = (255, 200, 90), (225, 150, 50)
    p.rect((84, 236, 170, 446), (60, 140, 230), 16)
    p.rect((150, 222, 410, 446), skin, 60)
    p.line([(250, 250), (282, 82)], skin, 92)
    for y in (300, 350, 400):
        p.line([(300, y), (408, y)], dark, 10)
    p.ellipse((262, 92, 300, 130), (255, 235, 170))


def i_check(p):
    p.ellipse((56, 56, 456, 456), (60, 185, 80))
    p.ellipse((80, 70, 432, 420), (90, 210, 100))
    p.line([(150, 266), (226, 344), (366, 178)], (255, 255, 255), 64)


def i_close(p):
    p.ellipse((56, 56, 456, 456), (200, 40, 45))
    p.ellipse((80, 70, 432, 420), (235, 70, 70))
    p.line([(176, 176), (336, 336)], (255, 255, 255), 64)
    p.line([(336, 176), (176, 336)], (255, 255, 255), 64)


def i_clock(p):
    p.ellipse((56, 56, 456, 456), (60, 150, 235))
    p.ellipse((96, 96, 416, 416), (250, 250, 245))
    for k in range(12):
        a = k / 12 * math.pi * 2
        r0 = 128 if k % 3 else 112
        p.line([(C + math.cos(a) * r0, C + math.sin(a) * r0), (C + math.cos(a) * 146, C + math.sin(a) * 146)], (60, 70, 90), 12)
    p.line([(C, C), (C, 160)], (40, 44, 56), 26)
    p.line([(C, C), (346, 300)], (230, 60, 60), 20)
    p.ellipse((C - 22, C - 22, C + 22, C + 22), (40, 44, 56))
    # bells on top
    p.ellipse((84, 46, 168, 120), (60, 150, 235))
    p.ellipse((344, 46, 428, 120), (60, 150, 235))


def i_calendar(p):
    p.rect((76, 106, 436, 450), (250, 248, 240), 30)
    p.rect((76, 106, 436, 200), (230, 60, 70), 30)
    p.rect((76, 170, 436, 200), (230, 60, 70))
    for x in (160, 352):
        p.rect((x - 18, 62, x + 18, 150), (120, 128, 140), 14)
    for r in range(3):
        for c in range(4):
            x0, y0 = 106 + c * 78, 222 + r * 74
            col = (255, 170, 40) if (r, c) == (1, 2) else (220, 222, 230)
            p.rect((x0, y0, x0 + 60, y0 + 56), col, 12)
    p.poly(star_pts(292, 324, 36, 15), (255, 255, 255))


def teardrop(cx, cy, w, h, m=1.3, lean=0.0):
    """Round bottom, pointed top; `lean` bends the tip sideways (in widths)."""
    pts = []
    for k in range(96):
        t = k / 96 * math.pi * 2
        x = math.sin(t) * (abs(math.sin(t / 2)) ** m)
        y = -math.cos(t)
        top = (1 - y) / 2
        x += lean * top ** 2
        pts.append((cx + x * w, cy + y * h))
    return pts


def i_fire(p):
    p.poly(teardrop(330, 250, 70, 110, 1.2, 0.5), (240, 80, 30))     # second tongue
    p.poly(teardrop(250, 290, 190, 170, 1.3, 0.3), (240, 80, 30))
    p.poly(teardrop(258, 330, 122, 122, 1.3, 0.25), (255, 160, 30))
    p.poly(teardrop(264, 372, 66, 78, 1.3, 0.15), (255, 236, 120))


def i_skull(p):
    bone = (245, 240, 225)
    p.ellipse((96, 60, 416, 360), bone)
    p.rect((160, 290, 352, 440), bone, 40)
    p.ellipse((150, 170, 246, 270), (40, 30, 30))
    p.ellipse((266, 170, 362, 270), (40, 30, 30))
    p.ellipse((176, 196, 206, 226), (255, 90, 80))
    p.ellipse((306, 196, 336, 226), (255, 90, 80))
    p.poly([(256, 280), (236, 320), (276, 320)], (40, 30, 30))
    for x in (208, 256, 304):
        p.line([(x, 372), (x, 432)], (180, 170, 150), 12)


def i_revive(p):
    p.ellipse((70, 100, 266, 296), (235, 50, 75))
    p.ellipse((246, 100, 442, 296), (235, 50, 75))
    p.poly([(84, 236), (428, 236), (256, 450)], (235, 50, 75))
    p.ellipse((110, 130, 200, 210), (255, 130, 150))
    p.rect((226, 170, 286, 370), (255, 255, 255), 12)
    p.rect((156, 240, 356, 300), (255, 255, 255), 12)


def i_bell(p):
    gold, deep = (255, 196, 40), (225, 150, 25)
    p.ellipse((226, 46, 286, 106), deep)
    p.poly([(256, 80), (360, 130), (392, 330), (450, 390), (62, 390), (120, 330), (152, 130)], gold)
    p.ellipse((150, 80, 362, 250), gold)
    p.rect((62, 370, 450, 410), deep, 18)
    p.ellipse((214, 392, 298, 466), deep)
    p.arc((166, 120, 260, 300), 200, 260, (255, 240, 170), 24)


def i_keyboard(p):
    p.rect((50, 140, 462, 400), (90, 96, 110), 34)
    p.rect((66, 150, 446, 380), (130, 138, 152), 26)
    for r in range(3):
        for c in range(6):
            x0, y0 = 84 + c * 60, 170 + r * 62
            col = (255, 150, 40) if (r, c) == (0, 2) else (240, 242, 248)
            p.rect((x0, y0, x0 + 48, y0 + 48), col, 10)
    p.rect((150, 320, 362, 362), (240, 242, 248), 10)


def i_info(p):
    p.ellipse((56, 56, 456, 456), (40, 130, 230))
    p.ellipse((80, 70, 432, 420), (70, 160, 250))
    p.ellipse((222, 112, 290, 180), (255, 255, 255))
    p.rect((224, 210, 288, 390), (255, 255, 255), 20)


def i_warning(p):
    tri = [(256, 64), (466, 430), (46, 430)]
    p.poly(tri, (255, 196, 30))
    p.line(tri + [tri[0]], (255, 196, 30), 60)
    p.poly([(256, 120), (420, 410), (92, 410)], (255, 222, 90))
    p.rect((232, 180, 280, 330), (40, 30, 26), 18)
    p.ellipse((230, 350, 282, 402), (40, 30, 26))


def i_hourglass(p):
    gold = (230, 170, 50)
    p.rect((96, 56, 416, 108), gold, 18)
    p.rect((96, 404, 416, 456), gold, 18)
    glass = (200, 235, 255)
    p.poly([(140, 108), (372, 108), (282, 256), (372, 404), (140, 404), (230, 256)], glass)
    p.poly([(170, 404), (342, 404), (256, 300)], (255, 160, 40))
    p.poly([(200, 150), (312, 150), (256, 236)], (255, 160, 40))
    p.line([(256, 236), (256, 330)], (255, 160, 40), 10)
    for x in (112, 400):
        p.rect((x - 12, 100, x + 12, 412), shade(gold, 0.8), 8)


def i_speaker(p):
    p.rect((70, 196, 170, 316), (110, 118, 132), 12)
    p.poly([(150, 196), (290, 90), (290, 422), (150, 316)], (140, 148, 162))
    for k, r in enumerate((80, 140, 200)):
        p.arc((300 - r, C - r, 300 + r, C + r), -45, 45, (70, 170, 250), 26)


def i_dinohead(p):
    green, light, dark = (100, 195, 80), (175, 230, 140), (60, 140, 55)
    p.rect((110, 260, 250, 470), green, 50)                 # neck
    p.ellipse((110, 70, 380, 310), green)                   # cranium
    p.rect((230, 150, 470, 300), green, 60)                 # snout
    p.rect((230, 290, 440, 370), light, 40)                 # lower jaw
    p.line([(250, 296), (450, 290)], dark, 14)              # mouth line
    for x in range(282, 440, 38):
        p.poly([(x, 290), (x + 14, 322), (x + 28, 290)], (255, 255, 255))
    p.ellipse((250, 120, 340, 210), (255, 255, 255))        # eye
    p.ellipse((282, 140, 330, 196), (30, 26, 30))
    p.ellipse((290, 148, 306, 164), (255, 255, 255))
    p.line([(236, 110), (330, 104)], dark, 20)              # brow
    p.ellipse((430, 186, 456, 210), dark)                   # nostril
    for (x, y, r) in ((160, 150, 22), (190, 110, 16), (150, 220, 14)):
        p.ellipse((x - r, y - r, x + r, y + r), dark)
    p.ellipse((150, 330, 220, 380), light)


def i_target(p):
    for k, col in enumerate(((220, 45, 50), (255, 255, 255), (220, 45, 50), (255, 255, 255), (220, 45, 50))):
        r = 200 - k * 42
        p.ellipse((C - r, C - r, C + r, C + r), col)
    # arrow stuck in the middle
    p.line([(C, C), (440, 90)], (140, 90, 50), 22)
    p.poly([(440, 90), (400, 70), (470, 40), (450, 110)], (80, 200, 90))


def i_rocket(p):
    q = Pen()
    body = (245, 245, 250)
    q.poly([(256, 40), (330, 140), (330, 360), (182, 360), (182, 140)], body)
    q.ellipse((182, 60, 330, 200), body)
    q.ellipse((216, 160, 296, 240), (80, 180, 255))
    q.ellipse((232, 176, 260, 204), (200, 240, 255))
    q.poly([(182, 270), (110, 380), (182, 360)], (230, 60, 60))
    q.poly([(330, 270), (402, 380), (330, 360)], (230, 60, 60))
    q.rect((206, 300, 306, 330), (230, 60, 60), 8)
    q.poly([(200, 360), (312, 360), (256, 480)], (255, 160, 40))
    q.poly([(226, 360), (286, 360), (256, 440)], (255, 236, 120))
    p.img = q.img.rotate(-38, resample=Image.BICUBIC, center=(256, 260))
    p.d = ImageDraw.Draw(p.img)


def i_trophy(p):
    gold, deep, light = (255, 196, 40), (220, 145, 25), (255, 232, 130)
    p.arc((60, 100, 200, 280), 90, 270, deep, 30)
    p.arc((312, 100, 452, 280), 270, 450, deep, 30)
    p.poly([(120, 80), (392, 80), (372, 230), (300, 300), (212, 300), (140, 230)], gold)
    p.ellipse((140, 180, 372, 320), gold)
    p.rect((226, 300, 286, 380), deep)
    p.rect((150, 370, 362, 450), (140, 90, 50), 16)
    p.rect((176, 384, 336, 414), (255, 220, 110), 8)
    p.poly(star_pts(256, 190, 66, 28), light)
    p.line([(160, 100), (170, 200)], (255, 245, 200), 16)


DRAW2 = {
    "Crown": i_crown, "Gem": i_gem, "Gift": i_gift, "CoinStack": i_coinstack, "Chest": i_chest,
    "Lightning": i_lightning, "RedMoon": i_redmoon, "Ticket": i_ticket, "Sparkle": i_sparkle,
    "TwoX": i_twox, "Magnet": i_magnet, "Blueprint": i_blueprint, "Paw": i_paw, "Loadouts": i_loadouts,
    "ThumbsUp": i_thumbsup, "Check": i_check, "Close": i_close, "Clock": i_clock, "Calendar": i_calendar,
    "Fire": i_fire, "Skull": i_skull, "Revive": i_revive, "Bell": i_bell, "Keyboard": i_keyboard,
    "Info": i_info, "Warning": i_warning, "Hourglass": i_hourglass, "Speaker": i_speaker,
    "DinoHead": i_dinohead, "Target": i_target, "Rocket": i_rocket, "Trophy": i_trophy,
}


# ------------------------------------------------------------------------------------- shapes

def vgrad(size, top, bottom):
    w, h = size
    g = Image.new("L", (1, h))
    for y in range(h):
        t = y / max(1, h - 1)
        g.putpixel((0, y), int(top + (bottom - top) * t))
    return g.resize((w, h))


def plastic(mask, ink_w, lip, gloss_box, gloss_alpha=95, top=255, bottom=200):
    """mask: L image of the full silhouette (supersampled). Returns RGBA: ink outline, white-to-grey
    body, darker lip along the bottom, soft gloss band near the top."""
    w, h = mask.size
    inner = mask.filter(ImageFilter.MinFilter(ink_w * 2 + 1))
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(Image.new("RGBA", (w, h), INK), (0, 0), mask)
    body_l = vgrad((w, h), top, bottom)
    body = Image.merge("RGBA", (body_l, body_l, body_l, Image.new("L", (w, h), 255)))
    out.paste(body, (0, 0), inner)
    if lip:
        # the lip = inner shape minus the inner shape moved up by `lip` px
        moved = Image.new("L", (w, h), 0)
        moved.paste(inner.crop((0, lip, w, h)), (0, 0))
        lip_mask = ImageChops.subtract(inner, moved)
        out.paste(Image.new("RGBA", (w, h), (150, 150, 150, 255)), (0, 0), lip_mask)
    if gloss_box:
        g = Image.new("L", (w, h), 0)
        ImageDraw.Draw(g).rounded_rectangle(gloss_box, radius=(gloss_box[3] - gloss_box[1]) // 2, fill=gloss_alpha)
        g = ImageChops.multiply(g, inner)
        out.paste(Image.new("RGBA", (w, h), (255, 255, 255, 255)), (0, 0), g)
    return out


def card():
    S = 4
    n = 256 * S
    m = Image.new("L", (n, n), 0)
    ImageDraw.Draw(m).rounded_rectangle((4 * S, 4 * S, n - 4 * S, n - 4 * S), radius=40 * S, fill=255)
    img = plastic(m, 7 * S, 9 * S, (16 * S, 12 * S, n - 16 * S, 40 * S), 80)
    return img.resize((256, 256), Image.LANCZOS)


def pill():
    S = 4
    w, h = 128 * S, 64 * S
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle((2 * S, 2 * S, w - 2 * S, h - 2 * S), radius=30 * S, fill=255)
    img = plastic(m, 5 * S, 6 * S, (18 * S, 9 * S, w - 18 * S, 24 * S), 90)
    return img.resize((128, 64), Image.LANCZOS)


def ribbon():
    S = 4
    w, h = 512 * S, 128 * S
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    # tails (behind) and the band
    d.polygon([(6 * S, 40 * S), (110 * S, 40 * S), (110 * S, 122 * S), (6 * S, 122 * S), (40 * S, 81 * S)], fill=255)
    d.polygon([(w - 6 * S, 40 * S), (w - 110 * S, 40 * S), (w - 110 * S, 122 * S), (w - 6 * S, 122 * S), (w - 40 * S, 81 * S)], fill=255)
    tails = m.copy()
    band = Image.new("L", (w, h), 0)
    ImageDraw.Draw(band).rounded_rectangle((70 * S, 8 * S, w - 70 * S, 104 * S), radius=14 * S, fill=255)
    tails_img = plastic(tails, 6 * S, 0, None, top=170, bottom=140)
    band_img = plastic(band, 6 * S, 8 * S, (90 * S, 16 * S, w - 90 * S, 40 * S), 90)
    # fold shadows where the band meets the tails
    out = Image.alpha_composite(tails_img, band_img)
    return out.resize((512, 128), Image.LANCZOS)


def sticker():
    S = 4
    n = 256 * S
    m = Image.new("L", (n, n), 0)
    pts = star_pts(n / 2, n / 2, 124 * S, 104 * S, 18)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    m = m.filter(ImageFilter.GaussianBlur(2 * S)).point(lambda v: 255 if v > 127 else 0)
    img = plastic(m, 7 * S, 8 * S, (60 * S, 34 * S, n - 60 * S, 80 * S), 80)
    return img.resize((256, 256), Image.LANCZOS)


def burst():
    n = 1024
    img = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(img)
    rays = 18
    for k in range(rays):
        a0 = (k / rays) * math.pi * 2
        a1 = a0 + math.pi / rays
        d.polygon([(n / 2, n / 2), (n / 2 + math.cos(a0) * n, n / 2 + math.sin(a0) * n), (n / 2 + math.cos(a1) * n, n / 2 + math.sin(a1) * n)], fill=255)
    # fade out towards the edge
    fade = Image.new("L", (n, n), 0)
    fd = ImageDraw.Draw(fade)
    for r in range(n // 2, 0, -4):
        v = int(255 * (1 - r / (n / 2)) ** 0.8)
        fd.ellipse((n / 2 - r, n / 2 - r, n / 2 + r, n / 2 + r), fill=v)
    alpha = ImageChops.multiply(img, fade)
    out = Image.merge("RGBA", (Image.new("L", (n, n), 255),) * 3 + (alpha,))
    return out.resize((512, 512), Image.LANCZOS)


def glow():
    n = 256
    a = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(a)
    for r in range(n // 2, 0, -1):
        v = int(255 * (1 - r / (n / 2)) ** 1.6)
        d.ellipse((n / 2 - r, n / 2 - r, n / 2 + r, n / 2 + r), fill=v)
    return Image.merge("RGBA", (Image.new("L", (n, n), 255),) * 3 + (a,))


def main(outdir):
    os.makedirs(outdir, exist_ok=True)
    sheet = Image.new("RGBA", (CELL * 8, CELL * 4), (0, 0, 0, 0))
    for i, name in enumerate(ICONS2):
        pen = Pen()
        DRAW2[name](pen)
        sheet.paste(finish(pen), ((i % 8) * CELL, (i // 8) * CELL))
    sheet.save(os.path.join(outdir, "ui_sheet2.png"))
    card().save(os.path.join(outdir, "card.png"))
    pill().save(os.path.join(outdir, "pill.png"))
    ribbon().save(os.path.join(outdir, "ribbon.png"))
    sticker().save(os.path.join(outdir, "sticker.png"))
    burst().save(os.path.join(outdir, "burst.png"))
    glow().save(os.path.join(outdir, "glow.png"))
    # a preview of the sheet on a dark and a light background, to check it by eye
    prev = Image.new("RGBA", (CELL * 8, CELL * 8), (60, 46, 38, 255))
    prev.paste(Image.new("RGBA", (CELL * 8, CELL * 4), (225, 215, 195, 255)), (0, CELL * 4))
    prev.alpha_composite(sheet, (0, 0))
    prev.alpha_composite(sheet, (0, CELL * 4))
    prev.save(os.path.join(outdir, "preview_sheet2.png"))
    print("wrote", outdir)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
