"""Fishing icons for PRIMAL HOUR (v107): one unique cartoon picture for every fish, fishing material,
rod, fishing-only gun and fishing extra. Same look as paint_item_icons.py (chunky shapes, thick ink
outline, glossy highlight).

Output: fish_sheet.png, 8x4 grid of 128px icons in the order of ITEMS (= Icons.FishSheet order).
Usage: py tools/paint_fish_icons.py <outdir>
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_ui_icons import Pen, finish, star_pts, shade, C, CELL  # noqa: E402
from PIL import Image  # noqa: E402

ITEMS = ["PebbleMinnow", "MudSkipper", "SpottedGar", "Armorfish", "Coelacanth", "GlowgillEel", "Dunkleosteus", "TitanSturgeon",
         "SoggyBoot", "EmberMinnow", "CinderEel", "MagmaPuffer", "ObsidianPike", "PhoenixKoi", "MeltedHelmet", "SunkenChest",
         "FishBone", "ShimmerScale", "RiverPearl", "LeviathanScale", "MoltenScale", "MagmaPearl", "ReedRod", "BoneRod",
         "ObsidianRod", "AmberRod", "LeviathanRod", "ReefRepeater", "RiptideRifle", "LeviathanRailgun", "Fishing", "LavaFishing"]


def circle(p, cx, cy, r, col):
    p.ellipse((cx - r, cy - r, cx + r, cy + r), col)


def glow_bg(p, col):
    circle(p, C, C, 220, shade(col, 0.55))
    circle(p, C, C, 185, shade(col, 0.75))


# --- a generic cartoon fish, facing left -------------------------------------------------------------

def fish(p, body, belly, fin, length=1.0, height=1.0, spots=None, stripes=None, eye=(30, 20, 20), tail_col=None, cy=C):
    L = 170 * length
    H = 105 * height
    x0, x1 = C - L, C + L * 0.75
    tc = tail_col or fin
    # tail
    p.poly([(x1 - 20, cy), (x1 + 115, cy - H * 0.95), (x1 + 80, cy), (x1 + 115, cy + H * 0.95)], tc)
    # top + bottom fins
    p.poly([(C - L * 0.2, cy - H * 0.8), (C + L * 0.15, cy - H * 1.45), (C + L * 0.45, cy - H * 0.7)], fin)
    p.poly([(C, cy + H * 0.8), (C + L * 0.2, cy + H * 1.25), (C + L * 0.4, cy + H * 0.7)], fin)
    # body
    p.ellipse((x0, cy - H, x1 + 30, cy + H), body)
    p.ellipse((x0 + 40, cy + H * 0.05, x1, cy + H * 0.85), belly)
    if stripes:
        for k in range(3):
            x = C - L * 0.25 + k * L * 0.35
            p.line([(x, cy - H * 0.85), (x - 12, cy + H * 0.6)], stripes, 18)
    if spots:
        for (dx, dy, r) in ((-0.3, -0.4, 18), (0.05, -0.5, 14), (0.3, -0.3, 16), (-0.05, -0.15, 12), (0.45, 0.05, 12)):
            circle(p, C + dx * L, cy + dy * H, r, spots)
    # side fin
    p.poly([(C - L * 0.35, cy + H * 0.1), (C - L * 0.05, cy + H * 0.05), (C - L * 0.12, cy + H * 0.55)], shade(fin, 0.9))
    # gill line + eye + smile
    p.arc((x0 + L * 0.35, cy - H * 0.6, x0 + L * 0.65, cy + H * 0.6), 300, 60, shade(body, 0.6), 10)
    circle(p, x0 + L * 0.25, cy - H * 0.28, 26, (255, 255, 255))
    circle(p, x0 + L * 0.22, cy - H * 0.28, 14, eye)
    circle(p, x0 + L * 0.19, cy - H * 0.34, 5, (255, 255, 255))
    p.arc((x0 + 6, cy + H * 0.05, x0 + L * 0.22, cy + H * 0.45), 30, 150, shade(body, 0.45), 8)


def i_pebbleminnow(p):
    fish(p, (150, 190, 215), (225, 240, 245), (110, 160, 200), 0.8, 0.8)


def i_mudskipper(p):
    fish(p, (150, 125, 85), (215, 195, 150), (120, 95, 60), 0.95, 0.85, spots=(110, 85, 55))


def i_spottedgar(p):
    # long thin body with a needle snout
    fish(p, (120, 150, 90), (215, 225, 170), (90, 115, 70), 1.15, 0.6, spots=(60, 80, 45))
    p.poly([(C - 195, C - 8), (C - 250, C), (C - 195, C + 10)], (120, 150, 90))


def i_armorfish(p):
    fish(p, (110, 125, 140), (200, 205, 210), (80, 90, 110), 0.95, 0.95)
    # bony head plate
    p.poly([(C - 165, C - 70), (C - 60, C - 100), (C - 40, C + 70), (C - 150, C + 60)], (175, 180, 190))
    for (x, y) in ((C - 120, C - 50), (C - 80, C - 60), (C - 100, C + 20)):
        circle(p, x, y, 10, (120, 125, 135))


def i_coelacanth(p):
    fish(p, (55, 80, 140), (110, 140, 200), (45, 65, 115), 1.0, 1.0, spots=(220, 230, 255))


def i_glowgilleel(p):
    glow_bg(p, (90, 230, 200))
    pts = [(80 + t * 5.5, C + math.sin(t / 9) * 70) for t in range(0, 64)]
    p.line(pts, (40, 120, 110), 64)
    p.line(pts, (90, 230, 200), 30)
    circle(p, 80, C, 40, (40, 120, 110))
    circle(p, 70, C - 12, 13, (255, 255, 255))
    circle(p, 66, C - 12, 7, (20, 30, 30))
    for t in (12, 28, 44, 58):
        circle(p, 80 + t * 5.5, C + math.sin(t / 9) * 70, 9, (230, 255, 240))


def i_dunkleosteus(p):
    glow_bg(p, (190, 110, 230))
    fish(p, (95, 100, 120), (170, 175, 185), (70, 75, 95), 1.0, 1.05)
    # huge armoured jaw with bone fangs
    p.poly([(C - 180, C - 90), (C - 40, C - 110), (C - 30, C + 90), (C - 180, C + 80)], (150, 150, 165))
    p.poly([(C - 190, C + 10), (C - 120, C - 5), (C - 120, C + 30)], (60, 30, 40))
    p.poly([(C - 175, C - 5), (C - 160, C + 25), (C - 145, C - 5)], (250, 245, 230))
    p.poly([(C - 150, C + 30), (C - 135, C + 5), (C - 125, C + 30)], (250, 245, 230))


def i_titansturgeon(p):
    glow_bg(p, (255, 200, 60))
    fish(p, (200, 160, 70), (250, 225, 150), (170, 120, 40), 1.1, 0.85, tail_col=(255, 210, 80))
    for k in range(5):
        x = C - 120 + k * 55
        p.poly([(x - 14, C - 75), (x, C - 98), (x + 14, C - 75)], (255, 240, 170))  # golden back scutes
    p.poly(star_pts(380, 110, 40, 16), (255, 250, 200))


def i_soggyboot(p):
    p.poly([(170, 90), (300, 90), (300, 300), (420, 330), (430, 420), (150, 420), (150, 300)], (120, 85, 55))
    p.rect((150, 400, 430, 440), (70, 50, 35), 10)
    p.rect((165, 90, 305, 130), (90, 65, 45), 8)
    for y in (170, 220, 270):
        p.line([(185, y), (285, y)], (200, 180, 140), 8)
    for (x, y) in ((120, 120), (100, 200), (440, 250)):
        p.ellipse((x - 14, y - 22, x + 14, y + 22), (120, 190, 255))  # drips
    p.poly([(330, 300), (360, 250), (390, 300)], (90, 170, 90))  # weed


def lava_fish(p, body, belly, fin, length=1.0, height=1.0, cy=C):
    fish(p, body, belly, fin, length, height, cy=cy)
    for (dx, dy) in ((-40, -40), (30, -60), (70, -10), (0, 0)):
        p.line([(C + dx, C + dy), (C + dx + 30, C + dy + 26)], (255, 230, 120), 7)  # glowing cracks


def i_emberminnow(p):
    lava_fish(p, (230, 90, 30), (255, 190, 90), (200, 60, 20), 0.8, 0.8)


def i_cindereel(p):
    pts = [(80 + t * 5.5, C + math.sin(t / 8) * 75) for t in range(0, 64)]
    p.line(pts, (60, 40, 40), 66)
    p.line(pts, (255, 110, 30), 22)
    circle(p, 80, C, 42, (60, 40, 40))
    circle(p, 70, C - 12, 13, (255, 220, 120))
    circle(p, 66, C - 12, 6, (60, 20, 10))


def i_magmapuffer(p):
    glow_bg(p, (255, 140, 40))
    for i in range(14):
        a = i / 14 * math.pi * 2
        p.poly([(C + math.cos(a - 0.15) * 140, C + math.sin(a - 0.15) * 140), (C + math.cos(a) * 205, C + math.sin(a) * 205),
                (C + math.cos(a + 0.15) * 140, C + math.sin(a + 0.15) * 140)], (90, 50, 40))
    circle(p, C, C, 150, (240, 100, 30))
    circle(p, C, C + 40, 100, (255, 190, 90))
    circle(p, 200, 220, 30, (255, 255, 255))
    circle(p, 312, 220, 30, (255, 255, 255))
    circle(p, 205, 225, 15, (40, 20, 10))
    circle(p, 307, 225, 15, (40, 20, 10))
    p.ellipse((230, 300, 282, 340), (120, 40, 20))


def i_obsidianpike(p):
    glow_bg(p, (190, 110, 230))
    fish(p, (45, 40, 55), (90, 80, 105), (30, 25, 40), 1.15, 0.7, tail_col=(255, 100, 40))
    p.poly([(C - 200, C - 5), (C - 255, C + 5), (C - 200, C + 18)], (45, 40, 55))
    for (dx, dy) in ((-60, -30), (20, -40), (80, -10)):
        p.line([(C + dx, C + dy), (C + dx + 30, C + dy + 30)], (255, 120, 40), 9)


def i_phoenixkoi(p):
    glow_bg(p, (255, 200, 60))
    fish(p, (255, 120, 40), (255, 220, 140), (255, 70, 40), 0.95, 0.9, spots=(255, 240, 200), tail_col=(255, 200, 60))
    for k in range(3):
        p.poly([(390 + k * 12, C - 40 - k * 40), (470, C - 130 - k * 30), (430 + k * 10, C - 10 - k * 40)], (255, 220 - k * 50, 60))  # fire tail


def i_meltedhelmet(p):
    p.ellipse((110, 120, 400, 380), (120, 125, 120))
    p.rect((95, 290, 420, 330), (90, 95, 90), 10)
    p.poly([(150, 320), (170, 420), (190, 330), (230, 450), (250, 330)], (110, 115, 110))  # melted drips
    p.poly([(300, 320), (320, 400), (340, 330)], (110, 115, 110))
    p.ellipse((180, 160, 260, 220), (170, 175, 170))
    p.line([(130, 250), (390, 230)], (255, 120, 40), 10)


def i_sunkenchest(p):
    p.rect((90, 230, 422, 430), (150, 95, 50), 18)
    p.ellipse((90, 130, 422, 330), (170, 110, 60))
    p.rect((90, 220, 422, 250), (110, 70, 35))
    for x in (140, 372):
        p.rect((x - 16, 140, x + 16, 430), (230, 190, 70), 6)
    p.rect((228, 230, 284, 300), (255, 215, 80), 10)
    circle(p, 256, 262, 10, (110, 70, 35))
    for (x, y, r) in ((150, 130, 24), (220, 105, 20), (330, 115, 22), (380, 140, 16)):
        circle(p, x, y, r, (255, 210, 60))  # coins spilling out
    circle(p, 420, 90, 18, (170, 220, 255))  # bubbles
    circle(p, 450, 50, 11, (170, 220, 255))


# --- fishing materials ---------------------------------------------------------------------------------

def i_fishbone(p):
    bone = (245, 238, 220)
    p.line([(80, C), (380, C)], bone, 24)
    for k in range(6):
        x = 130 + k * 45
        p.line([(x, C), (x + 30, C - 90 + k * 4)], bone, 14)
        p.line([(x, C), (x + 30, C + 90 - k * 4)], bone, 14)
    p.poly([(380, C), (460, C - 80), (440, C), (460, C + 80)], bone)
    circle(p, 75, C, 50, bone)
    circle(p, 62, C - 10, 14, (90, 80, 70))


def i_shimmerscale(p):
    for (cx, cy, s) in ((200, 220, 1.0), (310, 270, 0.85), (230, 340, 0.7)):
        p.ellipse((cx - 95 * s, cy - 120 * s, cx + 95 * s, cy + 120 * s), (140, 210, 240))
        p.ellipse((cx - 60 * s, cy - 85 * s, cx + 60 * s, cy + 85 * s), (200, 240, 255))
        p.ellipse((cx - 50 * s, cy - 80 * s, cx - 10 * s, cy - 20 * s), (255, 255, 255))
    for (x, y) in ((380, 130), (120, 380)):
        p.poly(star_pts(x, y, 30, 12), (255, 255, 220))


def i_riverpearl(p):
    p.ellipse((70, 260, 442, 440), (110, 140, 170))  # open clam
    p.ellipse((90, 90, 422, 300), (150, 180, 210))
    p.ellipse((110, 280, 402, 420), (190, 210, 230))
    circle(p, C, 300, 85, (245, 240, 255))
    circle(p, 230, 275, 25, (255, 255, 255))


def i_leviathanscale(p):
    glow_bg(p, (255, 200, 60))
    p.poly([(256, 60), (410, 200), (360, 430), (152, 430), (102, 200)], (30, 110, 140))
    p.poly([(256, 110), (365, 215), (325, 390), (187, 390), (147, 215)], (60, 200, 220))
    p.poly([(256, 170), (310, 240), (280, 340), (232, 340), (202, 240)], (200, 255, 250))
    p.poly(star_pts(390, 110, 34, 14), (255, 250, 200))


def i_moltenscale(p):
    glow_bg(p, (255, 120, 40))
    p.ellipse((110, 80, 402, 440), (70, 40, 35))
    p.ellipse((150, 120, 362, 400), (240, 90, 30))
    p.ellipse((200, 170, 312, 330), (255, 200, 90))
    p.line([(160, 260), (230, 240), (290, 280), (350, 250)], (70, 40, 35), 12)


def i_magmapearl(p):
    glow_bg(p, (190, 110, 230))
    circle(p, C, C, 160, (200, 50, 20))
    circle(p, C, C, 125, (255, 110, 30))
    circle(p, C + 15, C + 15, 80, (255, 200, 80))
    circle(p, 205, 200, 32, (255, 250, 220))
    for (x, y) in ((110, 110), (410, 140), (400, 400)):
        p.poly(star_pts(x, y, 26, 10), (255, 220, 120))


# --- rods ------------------------------------------------------------------------------------------

def rod(p, pole, grip, reel, line_col=(240, 240, 240), bobber=(230, 50, 50), extra=None):
    p.line([(90, 450), (420, 70)], pole, 26)
    p.line([(90, 450), (170, 360)], grip, 40)
    circle(p, 175, 330, 46, reel)
    circle(p, 175, 330, 18, shade(reel, 0.6))
    p.line([(175, 330), (215, 375)], shade(reel, 0.6), 10)
    p.line([(420, 70), (430, 300)], line_col, 6)
    circle(p, 430, 320, 28, bobber)
    p.rect((402, 318, 458, 330), (255, 255, 255))
    if extra:
        extra(p)


def i_reedrod(p):
    rod(p, (170, 190, 90), (120, 90, 55), (150, 150, 140))
    for t in (0.3, 0.55, 0.8):
        x, y = 90 + 330 * t, 450 - 380 * t
        p.line([(x - 18, y - 4), (x + 18, y + 4)], (110, 130, 60), 10)  # reed knots


def i_bonerod(p):
    rod(p, (240, 232, 210), (140, 100, 65), (200, 190, 170))
    circle(p, 420, 70, 22, (240, 232, 210))


def i_obsidianrod(p):
    rod(p, (50, 45, 60), (90, 60, 45), (110, 100, 130), bobber=(255, 120, 40))
    for t in (0.35, 0.6, 0.85):
        x, y = 90 + 330 * t, 450 - 380 * t
        circle(p, x, y, 10, (255, 140, 50))


def i_amberrod(p):
    rod(p, (230, 140, 30), (120, 80, 45), (255, 200, 70), bobber=(255, 180, 40))
    p.poly([(400, 40), (450, 95), (410, 130), (370, 80)], (255, 200, 60))  # amber gem tip


def i_leviathanrod(p):
    glow_bg(p, (255, 200, 60))
    rod(p, (40, 140, 170), (40, 60, 80), (255, 210, 80), line_col=(180, 255, 250), bobber=(60, 230, 220))
    p.poly(star_pts(175, 330, 30, 12), (255, 250, 200))


# --- guns ------------------------------------------------------------------------------------------

def gun_body(p, body, trim, glow):
    p.rect((80, 210, 400, 290), body, 20)  # receiver
    p.rect((380, 225, 480, 265), shade(body, 0.75), 12)  # barrel
    p.poly([(120, 280), (200, 280), (180, 420), (110, 420)], shade(body, 0.8))  # grip
    p.poly([(60, 220), (110, 210), (110, 300), (40, 330)], shade(body, 0.9))  # stock
    p.rect((160, 180, 330, 215), trim, 10)  # top rail
    p.rect((200, 230, 360, 255), glow, 10)  # glow strip


def i_reefrepeater(p):
    glow_bg(p, (60, 140, 255))
    gun_body(p, (40, 130, 150), (255, 130, 110), (120, 240, 255))
    p.poly([(230, 290), (300, 290), (290, 400), (240, 400)], (255, 140, 120))  # coral magazine
    for (x, y) in ((250, 330), (275, 360)):
        circle(p, x, y, 10, (255, 200, 190))


def i_riptiderifle(p):
    glow_bg(p, (255, 200, 60))
    gun_body(p, (25, 70, 120), (240, 220, 160), (90, 220, 255))
    p.arc((360, 150, 480, 330), 270, 90, (120, 230, 255), 14)  # wave swirl at the muzzle
    p.poly([(250, 140), (300, 100), (320, 180)], (240, 220, 160))  # fin sight


def i_leviathanrailgun(p):
    glow_bg(p, (255, 70, 90))
    gun_body(p, (20, 40, 60), (255, 210, 80), (60, 255, 230))
    for x in (390, 420, 450):
        p.rect((x - 6, 205, x + 6, 285), (60, 255, 230), 4)  # rail coils
    p.poly([(150, 170), (210, 110), (240, 180)], (250, 245, 230))  # fang fins
    p.poly([(250, 170), (300, 100), (320, 180)], (250, 245, 230))
    p.poly(star_pts(420, 110, 38, 15), (255, 240, 170))


# --- extras ----------------------------------------------------------------------------------------

def i_fishing(p):
    # a fishing hook with a worm, on a blue water ring
    circle(p, C, C, 200, (60, 140, 220))
    circle(p, C, C, 165, (110, 190, 250))
    p.line([(300, 70), (300, 300)], (230, 230, 235), 22)
    p.arc((180, 230, 320, 380), 0, 180, (230, 230, 235), 22)
    p.poly([(180, 300), (160, 250), (205, 290)], (230, 230, 235))
    circle(p, 300, 70, 22, (230, 230, 235))
    p.arc((170, 260, 260, 330), 180, 360, (255, 140, 170), 20)  # worm


def i_lavafishing(p):
    circle(p, C, C, 200, (190, 60, 20))
    circle(p, C, C, 165, (255, 140, 40))
    p.line([(300, 70), (300, 300)], (60, 50, 60), 22)
    p.arc((180, 230, 320, 380), 0, 180, (60, 50, 60), 22)
    p.poly([(180, 300), (160, 250), (205, 290)], (60, 50, 60))
    circle(p, 300, 70, 22, (60, 50, 60))
    for (x, y) in ((150, 140), (380, 380), (130, 360)):
        p.poly(star_pts(x, y, 26, 10), (255, 240, 150))


DRAW = {
    "PebbleMinnow": i_pebbleminnow, "MudSkipper": i_mudskipper, "SpottedGar": i_spottedgar, "Armorfish": i_armorfish,
    "Coelacanth": i_coelacanth, "GlowgillEel": i_glowgilleel, "Dunkleosteus": i_dunkleosteus, "TitanSturgeon": i_titansturgeon,
    "SoggyBoot": i_soggyboot, "EmberMinnow": i_emberminnow, "CinderEel": i_cindereel, "MagmaPuffer": i_magmapuffer,
    "ObsidianPike": i_obsidianpike, "PhoenixKoi": i_phoenixkoi, "MeltedHelmet": i_meltedhelmet, "SunkenChest": i_sunkenchest,
    "FishBone": i_fishbone, "ShimmerScale": i_shimmerscale, "RiverPearl": i_riverpearl, "LeviathanScale": i_leviathanscale,
    "MoltenScale": i_moltenscale, "MagmaPearl": i_magmapearl, "ReedRod": i_reedrod, "BoneRod": i_bonerod,
    "ObsidianRod": i_obsidianrod, "AmberRod": i_amberrod, "LeviathanRod": i_leviathanrod, "ReefRepeater": i_reefrepeater,
    "RiptideRifle": i_riptiderifle, "LeviathanRailgun": i_leviathanrailgun, "Fishing": i_fishing, "LavaFishing": i_lavafishing,
}


def main(outdir):
    os.makedirs(outdir, exist_ok=True)
    sheet = Image.new("RGBA", (CELL * 8, CELL * 4), (0, 0, 0, 0))
    for i, name in enumerate(ITEMS):
        pen = Pen()
        DRAW[name](pen)
        sheet.paste(finish(pen), ((i % 8) * CELL, (i // 8) * CELL))
    path = os.path.join(outdir, "fish_sheet.png")
    sheet.save(path)
    print("wrote", path)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
