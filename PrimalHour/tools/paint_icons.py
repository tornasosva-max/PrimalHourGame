"""Class emblems + skill icons in the game's graphic-novel style (ink outline, hatching).

Outputs (to <outdir>):
  class_sheet.png  3x3 grid of 256px class emblems (order = CLASSES)
  skill_sheet.png  8x4 grid of 128px skill icons (order = SKILLS), transparent background
  hex_fill.png     256px white hexagon (tinted in game), hex_ring.png glowing outline
Usage: py tools/paint_icons.py <outdir>
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

SS = 512  # supersampled working size per icon
INK = (22, 18, 16, 255)
CREAM = (246, 238, 220, 255)

CLASSES = ["Ranger", "FieldMedic", "Wrangler", "PaleoEngineer", "Tracker", "PyroVulcanist", "ApexHunter", "Chronoshifter", "Beastmaster"]
CLASS_COLORS = {
    "Ranger": ((96, 140, 70), (40, 60, 30)), "FieldMedic": ((200, 60, 60), (80, 20, 24)), "Wrangler": ((50, 150, 150), (18, 60, 64)),
    "PaleoEngineer": ((220, 170, 50), (90, 64, 16)), "Tracker": ((70, 100, 70), (24, 36, 26)), "PyroVulcanist": ((240, 110, 30), (100, 30, 10)),
    "ApexHunter": ((170, 30, 40), (60, 10, 14)), "Chronoshifter": ((70, 120, 220), (20, 36, 90)), "Beastmaster": ((140, 80, 190), (50, 24, 80)),
}
SKILLS = ["WeaponDamage", "RangedDamage", "MeleeDamage", "WeakPointDamage", "ScopedDamage", "FireDamage", "ApexDamage", "UnawareDamage",
          "PetDamage", "SedationPower", "KillCredits", "CaptureCredits", "XPGain", "AmberYield", "MaxHealth", "HealthRegen",
          "DamageReduction", "SprintSpeed", "MaxStamina", "StaminaRegen", "ReviveSpeed", "BleedOutTime", "GadgetCooldown", "ScanRadius",
          "Stealth", "ConsumableHeal", "TurretPower", "UltCharge", "Ultimate"]

C = SS / 2


def mask():
    m = Image.new("L", (SS, SS), 0)
    return m, ImageDraw.Draw(m)


def poly_star(cx, cy, r1, r2, n, rot=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = rot + i * math.pi / n
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def hexagon(cx, cy, r, rot=0):
    return [(cx + math.cos(rot + i * math.pi / 3) * r, cy + math.sin(rot + i * math.pi / 3) * r) for i in range(6)]


# ---------------------------------------------------------------- symbols (white on black masks)

def sym_bullet(d):
    d.rounded_rectangle((C - 50, C - 40, C + 50, C + 170), 18, fill=255)
    d.pieslice((C - 50, C - 170, C + 50, C - 10), 180, 360, fill=255)
    d.polygon([(C - 50, C - 90), (C, C - 190), (C + 50, C - 90)], fill=255)
    d.rectangle((C - 62, C + 120, C + 62, C + 150), fill=0)


def sym_blade(d):
    d.polygon([(C - 30, C + 120), (C - 30, C - 140), (C + 10, C - 200), (C + 40, C - 150), (C + 40, C + 120)], fill=255)
    d.rectangle((C - 100, C + 110, C + 110, C + 145), fill=255)
    d.rounded_rectangle((C - 20, C + 140, C + 30, C + 220), 10, fill=255)


def sym_target(d):
    for r, f in ((190, 255), (150, 0), (110, 255), (70, 0), (32, 255)):
        d.ellipse((C - r, C - r, C + r, C + r), fill=f)


def sym_scope(d):
    d.ellipse((C - 180, C - 180, C + 180, C + 180), fill=255)
    d.ellipse((C - 140, C - 140, C + 140, C + 140), fill=0)
    for a in range(4):
        ang = a * math.pi / 2
        x1, y1 = C + math.cos(ang) * 40, C + math.sin(ang) * 40
        x2, y2 = C + math.cos(ang) * 190, C + math.sin(ang) * 190
        d.line((x1, y1, x2, y2), fill=255, width=26)
    d.ellipse((C - 14, C - 14, C + 14, C + 14), fill=255)


def sym_flame(d):
    d.polygon([(C, C - 210), (C + 70, C - 100), (C + 150, C - 20), (C + 140, C + 110), (C + 60, C + 190), (C - 60, C + 190), (C - 150, C + 110),
               (C - 140, C), (C - 80, C - 60), (C - 40, C - 130)], fill=255)
    d.polygon([(C, C - 40), (C + 60, C + 60), (C + 50, C + 150), (C, C + 175), (C - 50, C + 150), (C - 60, C + 70)], fill=0)
    d.polygon([(C, C + 30), (C + 30, C + 100), (C, C + 150), (C - 30, C + 100)], fill=255)


def sym_skull(d):
    d.ellipse((C - 170, C - 200, C + 170, C + 110), fill=255)
    d.rounded_rectangle((C - 110, C + 40, C + 110, C + 170), 30, fill=255)
    d.ellipse((C - 120, C - 70, C - 30, C + 30), fill=0)
    d.ellipse((C + 30, C - 70, C + 120, C + 30), fill=0)
    d.polygon([(C, C + 40), (C - 25, C + 90), (C + 25, C + 90)], fill=0)
    for i in range(-2, 3):
        d.rectangle((C + i * 42 - 6, C + 120, C + i * 42 + 6, C + 175), fill=0)


def sym_dagger_eye(d):
    d.chord((C - 200, C - 120, C + 200, C + 120), 180, 360, fill=255)
    d.ellipse((C - 60, C - 60, C + 60, C + 60), fill=0)
    d.line((C - 200, C, C + 200, C), fill=255, width=28)
    d.line((C - 160, C + 30, C - 200, C + 90), fill=255, width=22)
    d.line((C, C + 40, C, C + 110), fill=255, width=22)
    d.line((C + 160, C + 30, C + 200, C + 90), fill=255, width=22)


def sym_paw(d):
    d.ellipse((C - 110, C - 10, C + 110, C + 180), fill=255)
    for (x, y) in ((-150, -70), (-60, -170), (60, -170), (150, -70)):
        d.ellipse((C + x - 50, C + y - 60, C + x + 50, C + y + 60), fill=255)


def sym_syringe(d):
    d.polygon([(C - 150, C + 150), (C + 80, C - 80), (C + 130, C - 30), (C - 100, C + 200)], fill=255)
    d.line((C - 150, C + 175, C - 200, C + 225), fill=255, width=16)
    d.line((C + 105, C - 55, C + 190, C - 140), fill=255, width=30)
    d.line((C + 150, C - 200, C + 230, C - 120), fill=255, width=30)
    for k in range(3):
        d.line((C - 90 + k * 50, C + 110 - k * 50, C - 60 + k * 50, C + 140 - k * 50), fill=0, width=14)


def sym_coin(d):
    d.ellipse((C - 190, C - 190, C + 190, C + 190), fill=255)
    d.ellipse((C - 150, C - 150, C + 150, C + 150), fill=0)
    d.ellipse((C - 130, C - 130, C + 130, C + 130), fill=255)
    d.polygon(hexagon(C, C, 80, math.pi / 6), fill=0)


def sym_net_coin(d):
    sym_coin(d)
    for k in range(-2, 3):
        d.line((C + k * 60 - 120, C - 120, C + k * 60 + 120, C + 120), fill=0, width=10)


def sym_star(d):
    d.polygon(poly_star(C, C + 10, 200, 85, 5), fill=255)


def sym_gem(d):
    d.polygon([(C - 170, C - 60), (C - 90, C - 170), (C + 90, C - 170), (C + 170, C - 60), (C, C + 200)], fill=255)
    d.line((C - 170, C - 60, C + 170, C - 60), fill=0, width=16)
    d.line((C - 90, C - 170, C - 50, C - 60), fill=0, width=12)
    d.line((C + 90, C - 170, C + 50, C - 60), fill=0, width=12)
    d.line((C - 50, C - 60, C, C + 200), fill=0, width=12)
    d.line((C + 50, C - 60, C, C + 200), fill=0, width=12)


def heart(d, s=1.0, ox=0, oy=0):
    d.ellipse((C + ox - 190 * s, C + oy - 150 * s, C + ox + 10 * s, C + oy + 50 * s), fill=255)
    d.ellipse((C + ox - 10 * s, C + oy - 150 * s, C + ox + 190 * s, C + oy + 50 * s), fill=255)
    d.polygon([(C + ox - 180 * s, C + oy - 10 * s), (C + ox + 180 * s, C + oy - 10 * s), (C + ox, C + oy + 200 * s)], fill=255)


def sym_heart(d):
    heart(d)


def sym_heart_plus(d):
    heart(d, 0.85, -20, 10)
    d.rectangle((C + 110, C + 30, C + 150, C + 200), fill=0)
    d.rectangle((C + 40, C + 95, C + 220, C + 135), fill=0)
    d.rectangle((C + 120, C + 40, C + 140, C + 190), fill=255)
    d.rectangle((C + 50, C + 105, C + 210, C + 125), fill=255)


def sym_shield(d):
    d.polygon([(C, C - 200), (C + 170, C - 130), (C + 150, C + 60), (C, C + 210), (C - 150, C + 60), (C - 170, C - 130)], fill=255)
    d.polygon([(C, C - 150), (C + 120, C - 100), (C + 105, C + 40), (C, C + 150)], fill=0)


def sym_chevrons(d):
    for k in range(3):
        x = C - 170 + k * 120
        d.polygon([(x, C - 170), (x + 90, C - 170), (x + 200, C), (x + 90, C + 170), (x, C + 170), (x + 110, C)], fill=255)


def sym_bolt(d):
    d.polygon([(C + 40, C - 210), (C - 130, C + 30), (C - 10, C + 30), (C - 60, C + 210), (C + 140, C - 40), (C + 20, C - 40)], fill=255)


def sym_bolt_arrow(d):
    sym_bolt(d)
    d.arc((C - 200, C - 200, C + 200, C + 200), 200, 330, fill=255, width=28)
    d.polygon([(C + 150, C - 175), (C + 210, C - 70), (C + 100, C - 90)], fill=255)


def sym_hand_plus(d):
    d.rounded_rectangle((C - 150, C - 40, C + 120, C + 200), 60, fill=255)
    for k in range(4):
        x = C - 140 + k * 65
        d.rounded_rectangle((x, C - 170, x + 50, C), 25, fill=255)
    d.rectangle((C - 30, C + 20, C + 10, C + 160), fill=0)
    d.rectangle((C - 80, C + 70, C + 60, C + 110), fill=0)


def sym_hourglass(d):
    d.rectangle((C - 160, C - 210, C + 160, C - 170), fill=255)
    d.rectangle((C - 160, C + 170, C + 160, C + 210), fill=255)
    d.polygon([(C - 130, C - 170), (C + 130, C - 170), (C + 20, C), (C + 130, C + 170), (C - 130, C + 170), (C - 20, C)], fill=255)
    d.polygon([(C - 90, C - 140), (C + 90, C - 140), (C, C - 40)], fill=0)
    d.polygon([(C - 20, C + 120), (C + 20, C + 120), (C + 90, C + 140), (C - 90, C + 140)], fill=0)


def sym_gear(d):
    d.polygon(poly_star(C, C, 200, 150, 8, 0), fill=255)
    d.ellipse((C - 150, C - 150, C + 150, C + 150), fill=255)
    d.ellipse((C - 65, C - 65, C + 65, C + 65), fill=0)


def sym_radar(d):
    for r in (190, 130, 70):
        d.arc((C - r, C - r, C + r, C + r), 200, 340, fill=255, width=26)
    d.ellipse((C - 30, C - 30, C + 30, C + 30), fill=255)
    d.polygon([(C, C), (C + 160, C - 110), (C + 180, C - 60)], fill=255)
    d.rectangle((C - 15, C + 20, C + 15, C + 190), fill=255)
    d.rectangle((C - 90, C + 170, C + 90, C + 200), fill=255)


def sym_eye_slash(d):
    d.chord((C - 200, C - 130, C + 200, C + 130), 0, 360, fill=255)
    d.ellipse((C - 70, C - 70, C + 70, C + 70), fill=0)
    d.ellipse((C - 30, C - 30, C + 30, C + 30), fill=255)
    d.line((C - 190, C + 170, C + 190, C - 170), fill=0, width=70)
    d.line((C - 190, C + 170, C + 190, C - 170), fill=255, width=34)


def sym_medcross(d):
    d.rounded_rectangle((C - 190, C - 190, C + 190, C + 190), 40, fill=255)
    d.rectangle((C - 45, C - 140, C + 45, C + 140), fill=0)
    d.rectangle((C - 140, C - 45, C + 140, C + 45), fill=0)


def sym_turret(d):
    d.polygon([(C - 150, C + 200), (C - 90, C + 40), (C + 90, C + 40), (C + 150, C + 200)], fill=255)
    d.rounded_rectangle((C - 110, C - 90, C + 110, C + 60), 30, fill=255)
    d.rectangle((C + 60, C - 50, C + 220, C - 10), fill=255)
    d.ellipse((C - 40, C - 50, C + 20, C + 10), fill=0)


def sym_battery(d):
    d.rounded_rectangle((C - 120, C - 170, C + 120, C + 210), 24, fill=255)
    d.rectangle((C - 50, C - 210, C + 50, C - 170), fill=255)
    d.rectangle((C - 80, C - 130, C + 80, C + 170), fill=0)
    for k in range(3):
        d.rectangle((C - 60, C + 110 - k * 90, C + 60, C + 150 - k * 90), fill=255)


def sym_burst(d):
    d.polygon(poly_star(C, C, 215, 95, 8), fill=255)
    d.ellipse((C - 70, C - 70, C + 70, C + 70), fill=0)
    d.polygon(poly_star(C, C, 60, 25, 4), fill=255)


SKILL_SYMBOLS = {
    "WeaponDamage": sym_bullet, "RangedDamage": sym_bullet, "MeleeDamage": sym_blade, "WeakPointDamage": sym_target,
    "ScopedDamage": sym_scope, "FireDamage": sym_flame, "ApexDamage": sym_skull, "UnawareDamage": sym_dagger_eye,
    "PetDamage": sym_paw, "SedationPower": sym_syringe, "KillCredits": sym_coin, "CaptureCredits": sym_net_coin,
    "XPGain": sym_star, "AmberYield": sym_gem, "MaxHealth": sym_heart, "HealthRegen": sym_heart_plus,
    "DamageReduction": sym_shield, "SprintSpeed": sym_chevrons, "MaxStamina": sym_bolt, "StaminaRegen": sym_bolt_arrow,
    "ReviveSpeed": sym_hand_plus, "BleedOutTime": sym_hourglass, "GadgetCooldown": sym_gear, "ScanRadius": sym_radar,
    "Stealth": sym_eye_slash, "ConsumableHeal": sym_medcross, "TurretPower": sym_turret, "UltCharge": sym_battery,
    "Ultimate": sym_burst,
}

# class symbols
def cls_ranger(d):
    sym_scope(d)
    d.polygon(poly_star(C, C, 60, 22, 4), fill=255)

def cls_medic(d):
    d.rectangle((C - 55, C - 170, C + 55, C + 170), fill=255)
    d.rectangle((C - 170, C - 55, C + 170, C + 55), fill=255)

def cls_wrangler(d):
    d.arc((C - 180, C - 190, C + 120, C + 70), 0, 360, fill=255, width=30)
    sym_syringe(d)

def cls_engineer(d):
    sym_gear(d)
    d.line((C - 170, C + 170, C + 60, C - 60), fill=0, width=70)
    d.line((C - 170, C + 170, C + 60, C - 60), fill=255, width=40)
    d.ellipse((C + 30, C - 130, C + 150, C - 10), fill=255)
    d.ellipse((C + 70, C - 110, C + 130, C - 50), fill=0)

def cls_tracker(d):
    # three-toed theropod track: heel pad + three long tapered toes with claw tips
    d.ellipse((C - 75, C + 30, C + 75, C + 200), fill=255)
    for ang in (-28, 0, 28):
        a = math.radians(ang - 90)
        bx, by = C + math.cos(a) * 40, C + 70 + math.sin(a) * 40
        tx, ty = C + math.cos(a) * 230, C + 70 + math.sin(a) * 250
        px, py = -math.sin(a), math.cos(a)
        w = 42
        d.polygon([(bx + px * w, by + py * w), (tx + px * 8, ty + py * 8), (tx + math.cos(a) * 40, ty + math.sin(a) * 40), (tx - px * 8, ty - py * 8), (bx - px * w, by - py * w)], fill=255)
def cls_pyro(d):
    sym_flame(d)

def cls_apex(d):
    # T-rex skull in profile
    d.polygon([(C - 200, C - 40), (C - 120, C - 150), (C + 60, C - 170), (C + 200, C - 90), (C + 210, C - 10), (C + 60, C + 10), (C - 200, C + 20)], fill=255)
    d.polygon([(C - 170, C + 40), (C + 180, C + 20), (C + 160, C + 90), (C - 100, C + 140)], fill=255)
    d.ellipse((C - 110, C - 120, C - 40, C - 50), fill=0)
    d.polygon([(C + 20, C - 110), (C + 120, C - 100), (C + 80, C - 40)], fill=0)
    for k in range(6):
        x = C - 140 + k * 55
        d.polygon([(x, C + 15), (x + 22, C + 60), (x + 44, C + 15)], fill=255)
        d.polygon([(x + 10, C + 25), (x + 32, C - 20), (x + 54, C + 25)], fill=255)

def cls_chrono(d):
    sym_hourglass(d)
    d.arc((C - 220, C - 220, C + 220, C + 220), 300, 240, fill=255, width=20)

def cls_beast(d):
    # three raking claw slashes, thick in the middle and tapering at both ends
    for k in range(3):
        ox = (k - 1) * 105
        pts = []
        for i in range(21):
            t = i / 20
            y = C - 210 + t * 420
            x = C + ox + (t - 0.5) * 160 + math.sin(t * math.pi) * 30
            pts.append((x, y))
        left = [(x - 38 * math.sin(i / 20 * math.pi), y) for i, (x, y) in enumerate(pts)]
        right = [(x + 38 * math.sin(i / 20 * math.pi), y) for i, (x, y) in enumerate(pts)]
        d.polygon(left + right[::-1], fill=255)
CLASS_SYMBOLS = {"Ranger": cls_ranger, "FieldMedic": cls_medic, "Wrangler": cls_wrangler, "PaleoEngineer": cls_engineer,
                 "Tracker": cls_tracker, "PyroVulcanist": cls_pyro, "ApexHunter": cls_apex, "Chronoshifter": cls_chrono,
                 "Beastmaster": cls_beast}

# ---------------------------------------------------------------- rendering

def inked(symbol_fn, scale=0.82, hatch=True, fill=CREAM):
    """Returns RGBA 512 image of the symbol with a thick ink outline and hatch shading."""
    m, d = mask()
    symbol_fn(d)
    m = m.resize((int(SS * scale), int(SS * scale)), Image.LANCZOS)
    full = Image.new("L", (SS, SS), 0)
    o = (SS - m.width) // 2
    full.paste(m, (o, o))
    m = full.point(lambda v: 255 if v > 127 else 0)
    outline = m.filter(ImageFilter.MaxFilter(25))
    img = Image.new("RGBA", (SS, SS), (0, 0, 0, 0))
    img.paste(Image.new("RGBA", (SS, SS), INK), (0, 0), outline)
    img.paste(Image.new("RGBA", (SS, SS), fill), (0, 0), m)
    if hatch:
        # shade the lower-right part of the symbol with diagonal ink hatching
        h = Image.new("L", (SS, SS), 0)
        hd = ImageDraw.Draw(h)
        for k in range(-SS, SS * 2, 22):
            hd.line((k, SS, k + SS, 0), fill=255, width=7)
        grad = Image.linear_gradient("L").rotate(-45, expand=False).resize((SS, SS))
        region = ImageChops.multiply(m, grad.point(lambda v: 255 if v > 150 else 0))
        hatchm = ImageChops.multiply(region, h)
        img.paste(Image.new("RGBA", (SS, SS), (60, 50, 40, 255)), (0, 0), hatchm.point(lambda v: int(v * 0.55)))
    return img


def emblem(cls):
    """Hex badge with class color, inner shadow, ink rim and the class symbol."""
    light, dark = CLASS_COLORS[cls]
    img = Image.new("RGBA", (SS, SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon(hexagon(C, C, 250, math.pi / 6), fill=INK)
    # vertical gradient fill
    grad = Image.linear_gradient("L").resize((SS, SS))
    col = Image.composite(Image.new("RGBA", (SS, SS), dark + (255,)), Image.new("RGBA", (SS, SS), light + (255,)), grad)
    hm, hd = mask()
    hd.polygon(hexagon(C, C, 226, math.pi / 6), fill=255)
    img.paste(col, (0, 0), hm)
    # inner ring
    d.line(hexagon(C, C, 196, math.pi / 6) + [hexagon(C, C, 196, math.pi / 6)[0]], fill=(255, 255, 255, 60), width=6)
    # crosshatch in the lower half of the badge
    hm2, hd2 = mask()
    for k in range(-SS, SS * 2, 26):
        hd2.line((k, SS, k + SS, 0), fill=255, width=5)
        hd2.line((k, 0, k + SS, SS), fill=255, width=5)
    lower = Image.new("L", (SS, SS), 0)
    ImageDraw.Draw(lower).rectangle((0, C + 60, SS, SS), fill=255)
    hmask = ImageChops.multiply(ImageChops.multiply(hm, lower), hm2).point(lambda v: int(v * 0.35))
    img.paste(Image.new("RGBA", (SS, SS), INK), (0, 0), hmask)
    sym = inked(CLASS_SYMBOLS[cls], 0.62)
    img.alpha_composite(sym)
    return img


def hex_fill():
    img = Image.new("RGBA", (SS, SS), (0, 0, 0, 0))
    ImageDraw.Draw(img).polygon(hexagon(C, C, 248, math.pi / 6), fill=(255, 255, 255, 255))
    return img


def hex_ring():
    img = Image.new("RGBA", (SS, SS), (0, 0, 0, 0))
    glow = Image.new("L", (SS, SS), 0)
    ImageDraw.Draw(glow).line(hexagon(C, C, 228, math.pi / 6) + [hexagon(C, C, 228, math.pi / 6)[0]], fill=255, width=26)
    glow = glow.filter(ImageFilter.GaussianBlur(10))
    img.paste(Image.new("RGBA", (SS, SS), (255, 255, 255, 255)), (0, 0), glow)
    ImageDraw.Draw(img).line(hexagon(C, C, 228, math.pi / 6) + [hexagon(C, C, 228, math.pi / 6)[0]], fill=(255, 255, 255, 255), width=12)
    return img


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    sheet = Image.new("RGBA", (768, 768), (0, 0, 0, 0))
    for i, cls in enumerate(CLASSES):
        e = emblem(cls).resize((256, 256), Image.LANCZOS)
        sheet.alpha_composite(e, ((i % 3) * 256, (i // 3) * 256))
    sheet.save(os.path.join(out, "class_sheet.png"))
    sk = Image.new("RGBA", (1024, 512), (0, 0, 0, 0))
    for i, name in enumerate(SKILLS):
        ic = inked(SKILL_SYMBOLS[name], 0.78).resize((128, 128), Image.LANCZOS)
        sk.alpha_composite(ic, ((i % 8) * 128, (i // 8) * 128))
    sk.save(os.path.join(out, "skill_sheet.png"))
    hex_fill().resize((256, 256), Image.LANCZOS).save(os.path.join(out, "hex_fill.png"))
    hex_ring().resize((256, 256), Image.LANCZOS).save(os.path.join(out, "hex_ring.png"))
    # preview on dark background
    prev = Image.new("RGBA", (1024, 768 + 512), (30, 32, 28, 255))
    prev.alpha_composite(sheet, (128, 0))
    prev.alpha_composite(sk, (0, 768))
    prev.convert("RGB").save(os.path.join(out, "_icons_preview.png"))
    print("ok")


if __name__ == "__main__":
    main()
