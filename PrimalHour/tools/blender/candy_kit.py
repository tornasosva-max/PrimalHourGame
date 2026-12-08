"""Candy Land prop kit (biome key TarPits). Run in Blender after voxel_kit.py, kit_shapes.py and
fernwood_kit.py (for canopy/layer):
    objs, report = build_candy_kit()
Every prop is one mesh object, base centred on (0, 0, 0) in Roblox axes, 1 unit = 1 stud.
Palette: soft pastels (strawberry pink, mint, lemon, lavender), cream, biscuit and milk chocolate.
Kept calm on purpose: pastel neighbours, the same few candy colours everywhere.
"""
import random, math

CD = {
    "pink": rgb(238, 146, 182), "pink_l": rgb(248, 188, 212), "pink_d": rgb(214, 112, 150),
    "mint": rgb(146, 218, 192), "mint_l": rgb(186, 236, 216), "mint_d": rgb(104, 190, 160),
    "lemon": rgb(250, 222, 124), "lemon_d": rgb(232, 196, 96),
    "lav": rgb(190, 164, 228), "lav_l": rgb(214, 198, 242), "lav_d": rgb(160, 132, 204),
    "cream": rgb(252, 240, 222), "white": rgb(255, 250, 246),
    "choc": rgb(124, 76, 52), "choc_d": rgb(94, 56, 38), "choc_l": rgb(156, 102, 70),
    "bisc": rgb(226, 172, 110), "bisc_d": rgb(198, 144, 86), "bisc_l": rgb(242, 200, 144),
    "red": rgb(226, 74, 88), "red_d": rgb(194, 52, 68),
    "caramel": rgb(218, 148, 72),
    "leaf": rgb(120, 200, 140),
}
SPRINKLES = [CD["pink_d"], CD["mint_d"], CD["lemon_d"], CD["lav_d"], CD["white"], CD["red"]]


# ------------------------------------------------------------------------------------------------
# trees

def lollipop(name, seed, h=10, r=4.0, cols=("pink", "white"), stick=0.8):
    rng = random.Random(seed)
    s = Shape(name)
    # frosting mound at the foot, stick, swirl disc (rings stand proud toward the middle)
    disc_y(s, 0, 0, 0, 1.6, 0.5, CD["cream"])
    s.box(-stick / 2, 0.5, -stick / 2, stick / 2, h, stick / 2, CD["white"], studs=False)
    cy = h + r - 0.5
    rings = int(round(r))
    for i in range(rings):
        rr = r - i
        t = 1.0 + i * 0.3
        disc_z(s, 0, cy, 0, rr, t, CD[cols[i % len(cols)]])
    # a bow where the stick meets the candy
    bow = CD["red"] if cols[0] != "red" else CD["mint"]
    s.box(-0.7, h - 0.8, -0.5, 0.7, h - 0.2, 0.5, bow, studs=False)
    s.cbox(-1.0, h - 0.5, 0, 0.9, 0.8, 0.5, bow, rz=20, studs=False)
    s.cbox(1.0, h - 0.5, 0, 0.9, 0.8, 0.5, bow, rz=-20, studs=False)
    return s


def cotton_tree(name, seed, cols, trunk_h=9, r=5):
    rng = random.Random(seed)
    s = Shape(name)
    # candy-cane striped trunk with a frosting skirt
    column_bands(s, 0, 0, 2, 0, trunk_h + 1, [CD["white"], CD["red"]], band=1.0)
    disc_y(s, 0, 0, 0, 2.2, 0.6, CD["cream"])
    # cotton-candy puff: Fernwood's layered canopy, in candy floss colours
    canopy(s, 0, trunk_h, 0, r, rng, profile=(0.85, 1.0, 1.0, 0.75, 0.4), cols=cols, clumps=9, hang=5)
    return s


def candy_cane(name, seed, h=12, w=1.4, cols=("white", "red")):
    s = Shape(name)
    c = [CD[cols[0]], CD[cols[1]]]
    column_bands(s, 0, 0, w, 0, h, c, band=1.0)
    # the hook: over the top and down the other side, bands carrying on
    path = [(0.6, h + 0.6), (1.6, h + 1.2), (2.8, h + 1.4), (3.9, h + 1.0), (4.6, h + 0.1), (4.7, h - 1.0)]
    for k, (x, y) in enumerate(path):
        s.cbox(x, y, 0, w, w, w, c[k % 2], studs=False)
    disc_y(s, 0, 0, 0, 1.4, 0.4, CD["cream"])
    return s


def ice_cream(name, seed, scoops=("pink", "mint", "cream")):
    rng = random.Random(seed)
    s = Shape(name)
    # waffle cone: stepped, with darker grid lines
    cone_y(s, 0, 0, 0, 0.8, 2.8, 7, CD["bisc"], steps=7, studs=False, cols=[CD["bisc"], CD["bisc_d"]])
    y = 7.0
    rs = (3.0, 2.6, 2.1)
    for i, key in enumerate(scoops):
        r = rs[i]
        col = CD[key]
        dome(s, 0, y, 0, r, col, layers=3)
        drips(s, rng, 0, y + 0.3, 0, r, col, n=7, lmax=1.4)
        y += r * 0.85
    s.box(-0.5, y, -0.5, 0.5, y + 1, 0.5, CD["red"], studs=False)            # cherry
    s.box(-0.1, y + 1, -0.1, 0.1, y + 1.8, 0.1, CD["leaf"], studs=False)
    sprinkle_top(s, rng, 0, y - 0.2, 0, 1.4, SPRINKLES, n=6, size=0.5)
    # melted puddle at the foot
    disc_y(s, 0, 0, 0, 2.2, 0.25, CD[scoops[0]] if scoops[0] != "cream" else CD["pink_l"], studs=False)
    return s


# ------------------------------------------------------------------------------------------------
# bushes / ground cover

def gumdrops(name, seed, keys):
    rng = random.Random(seed)
    s = Shape(name)
    spots = [(0, 0, 2.4), (2.6, 1.0, 1.7), (-1.8, 2.0, 1.4)]
    for i, (x, z, r) in enumerate(spots[: len(keys)]):
        col = CD[keys[i]]
        dome(s, x, 0, z, r, col, layers=3, cols=[shade(col, 0.95), col, shade(col, 1.06)])
        # sugar crystals
        for _ in range(int(r * 4)):
            a = rng.uniform(0, 2 * math.pi)
            d = rng.uniform(0.3, r * 0.9)
            yy = r * math.sqrt(max(0, 1 - (d / r) ** 2)) * 0.95
            s.cbox(x + math.cos(a) * d, yy, z + math.sin(a) * d, 0.3, 0.3, 0.3, CD["white"], studs=False)
    return s


def cupcake(name, seed, wrap, frost, choc=False):
    rng = random.Random(seed)
    s = Shape(name)
    W = [CD[wrap], shade(CD[wrap], 0.86)]
    # pleated wrapper: an octagon of panels, alternating shades
    for k in range(12):
        a = 2 * math.pi * k / 12
        s.cbox(math.cos(a) * 2.2, 1.6, math.sin(a) * 2.2, 1.3, 3.2, 0.7, W[k % 2], ry=-math.degrees(a) + 90, studs=False)
    disc_y(s, 0, 0, 0, 2.2, 3.2, CD["choc"] if choc else CD["bisc"], studs=False)
    # frosting swirl tiers + drips
    F = CD[frost]
    disc_y(s, 0, 3.2, 0, 3.0, 1.2, F)
    drips(s, rng, 0, 3.3, 0, 3.0, F, n=9, lmax=1.2)
    disc_y(s, 0, 4.4, 0, 2.3, 1.0, shade(F, 1.04))
    disc_y(s, 0, 5.4, 0, 1.5, 1.0, F)
    disc_y(s, 0, 6.4, 0, 0.8, 0.8, shade(F, 1.04))
    s.box(-0.5, 7.2, -0.5, 0.5, 8.2, 0.5, CD["red"], studs=False)
    s.box(-0.1, 8.2, -0.1, 0.1, 9.0, 0.1, CD["leaf"], studs=False)
    sprinkle_top(s, rng, 0, 4.4, 0, 2.9, SPRINKLES, n=10)
    sprinkle_top(s, rng, 0, 5.4, 0, 2.2, SPRINKLES, n=6)
    return s


def donut(name, seed, frost, r_out=4.0, r_in=1.6):
    rng = random.Random(seed)
    s = Shape(name)
    ring_y(s, 0, 0, 0, r_out, r_in, 1.0, CD["bisc_d"], studs=False)
    ring_y(s, 0, 1.0, 0, r_out - 0.2, r_in + 0.2, 1.0, CD["bisc"], studs=False)
    F = CD[frost]
    ring_y(s, 0, 2.0, 0, r_out - 0.4, r_in + 0.4, 0.6, F)
    drips(s, rng, 0, 2.1, 0, r_out - 0.25, F, n=10, lmax=1.1, w=0.7)
    for _ in range(18):
        a = rng.uniform(0, 2 * math.pi)
        d = rng.uniform(r_in + 0.6, r_out - 0.7)
        s.cbox(math.cos(a) * d, 2.68, math.sin(a) * d, 0.55, 0.18, 0.2, SPRINKLES[rng.randrange(len(SPRINKLES))], ry=rng.uniform(0, 180), studs=False)
    return s


def sprinkles_patch(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    for _ in range(26):
        x, z = rng.uniform(-3, 3), rng.uniform(-3, 3)
        s.cbox(x, 0.1, z, 0.6, 0.2, 0.22, SPRINKLES[rng.randrange(len(SPRINKLES))], ry=rng.uniform(0, 180), studs=False)
    return s


def wrapped_candies(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    keys = ["pink", "mint", "lemon", "lav"]
    for i in range(3):
        x, z = rng.uniform(-2, 2), rng.uniform(-2, 2)
        ry = rng.uniform(0, 180)
        col = CD[keys[(i + seed) % 4]]
        sub = Shape("tmp")
        sub.box(-0.7, 0, -0.5, 0.7, 0.9, 0.5, col, studs=False)
        sub.box(-0.72, 0.3, -0.52, 0.72, 0.5, 0.52, CD["white"], studs=False)   # stripe
        for sx in (-1, 1):
            sub.box(sx * 0.7, 0.2, -0.15, sx * 1.0, 0.7, 0.15, col, studs=False)     # twist
            sub.box(sx * 1.0, 0.05, -0.45, sx * 1.4, 0.85, 0.45, shade(col, 1.06), studs=False)  # fan
        s.extend(sub, (x, 0, z), ry)
    return s


def peppermints(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    for (x, z, r) in ((0, 0, 1.6), (2.4, 1.2, 1.1)):
        disc_y(s, x, 0, z, r, 0.5, CD["white"], studs=False)
        for k in range(3):
            s.cbox(x, 0.52, z, r * 1.7, 0.08, 0.45, CD["red"], ry=k * 60 + seed, studs=False)
    return s


def candy_flowers(name, seed, keys):
    rng = random.Random(seed)
    s = Shape(name)
    for i in range(6):
        x, z = rng.uniform(-2.3, 2.3), rng.uniform(-2.3, 2.3)
        h = rng.uniform(1.0, 1.9)
        s.box(x - 0.1, 0, z - 0.1, x + 0.1, h, z + 0.1, CD["white"], studs=False)
        col = CD[keys[i % len(keys)]]
        s.box(x - 0.45, h, z - 0.15, x + 0.45, h + 0.9, z + 0.15, col, studs=False)
        s.box(x - 0.25, h + 0.2, z - 0.2, x + 0.25, h + 0.7, z + 0.2, CD["white"], studs=False)
        if rng.random() < 0.6:
            s.cbox(x + 0.3, h * 0.4, z, 0.6, 0.15, 0.3, CD["leaf"], rz=-20, studs=False)
    return s


def marshmallows(name, seed):
    s = Shape(name)
    disc_y(s, 0, 0, 0, 1.3, 1.8, CD["white"])
    disc_y(s, 0, 1.8, 0, 1.3, 1.8, CD["pink_l"])
    disc_y(s, 2.4, 0, 0.8, 1.2, 1.7, CD["pink_l"])
    disc_y(s, -1.6, 0, 1.9, 1.0, 1.4, CD["mint_l"])
    return s


# ------------------------------------------------------------------------------------------------
# rocks

def choco_bar(name, seed):
    s = Shape(name)
    s.box(-3.6, 0, -2.2, 3.6, 1.2, 2.2, CD["choc_d"], studs=False)
    for ix in range(4):
        for iz in range(2):
            if ix == 3 and iz == 1:
                continue                       # bitten corner
            x0 = -3.4 + ix * 1.75
            z0 = -2.0 + iz * 2.05
            s.box(x0, 1.2, z0, x0 + 1.55, 1.8, z0 + 1.85, CD["choc"])
    s.box(1.85, 1.2, 0.05, 3.0, 1.5, 1.4, CD["choc_l"], studs=False)    # bite mark
    # caramel drizzle
    for k in range(3):
        s.cbox(-1.8 + k * 1.6, 1.85, 0, 0.35, 0.1, 4.6, CD["caramel"], ry=20 - k * 15, studs=False)
    return s


def _bar_slab(col, colt, w=4, h=6):
    """A chocolate bar standing up: back slab + a grid of raised squares on the front (-Z)."""
    sub = Shape("tmp")
    sub.box(-w / 2, 0, -0.6, w / 2, h, 0.6, col, studs=False)
    for ix in range(int(w // 2)):
        for iy in range(int(h // 2)):
            x0 = -w / 2 + 0.2 + ix * 2
            y0 = 0.2 + iy * 2
            sub.box(x0, y0, -0.95, x0 + 1.6, y0 + 1.6, -0.6, colt, studs=False)
    return sub


def choco_rock(name, seed):
    """Broken chocolate-bar slabs stuck in the ground at angles, with a caramel puddle."""
    rng = random.Random(seed)
    s = Shape(name)
    s.extend(_bar_slab(CD["choc_d"], CD["choc"], 4, 6), (0, 0, 0), 0)
    s.extend(_bar_slab(CD["choc"], CD["choc_l"], 4, 4), (2.6, 0, 1.4), 35)
    s.extend(_bar_slab(CD["choc_d"], CD["choc"], 2, 4), (-2.4, 0, 1.0), -40)
    disc_y(s, 0, 0, 0.8, 3.0, 0.3, CD["caramel"], studs=False)
    s.box(-0.4, 3.5, -1.0, 0.2, 6.0, -0.9, CD["caramel"], studs=False)       # drip over the top
    s.box(-1.0, 6.0, -0.9, 0.8, 6.3, 0.7, CD["caramel"], studs=False)
    return s


def cookie(name, seed, r=3.0, stack=False):
    rng = random.Random(seed)
    s = Shape(name)
    disc_y(s, 0, 0, 0, r, 1.0, CD["bisc"])
    for _ in range(int(r * 3)):
        a = rng.uniform(0, 2 * math.pi)
        d = rng.uniform(0, r - 0.6)
        s.box(math.cos(a) * d - 0.3, 1.0, math.sin(a) * d - 0.3, math.cos(a) * d + 0.3, 1.35, math.sin(a) * d + 0.3, CD["choc_d"], studs=False)
    if stack:
        disc_y(s, 0.8, 1.0, 0.5, r * 0.9, 1.0, CD["bisc_l"])
        for _ in range(6):
            a = rng.uniform(0, 2 * math.pi)
            d = rng.uniform(0, r * 0.9 - 0.6)
            s.box(0.8 + math.cos(a) * d - 0.3, 2.0, 0.5 + math.sin(a) * d - 0.3, 0.8 + math.cos(a) * d + 0.3, 2.35, 0.5 + math.sin(a) * d + 0.3, CD["choc_d"], studs=False)
    return s


def cookie_stand(name, seed, r=4.0):
    """A big cookie standing on its edge, sunk a stud into the ground."""
    rng = random.Random(seed)
    s = Shape(name)
    disc_z(s, 0, r - 1, 0, r, 1.4, CD["bisc"])
    for _ in range(9):
        a = rng.uniform(0, 2 * math.pi)
        d = rng.uniform(0, r - 0.8)
        x, y = math.cos(a) * d, r - 1 + math.sin(a) * d
        if y > 0.3:
            for sz in (-1, 1):
                s.box(x - 0.35, y - 0.35, sz * 0.7, x + 0.35, y + 0.35, sz * 0.7 + sz * 0.3, CD["choc_d"], studs=False)
    disc_y(s, 0, 0, 0, 2.0, 0.4, CD["cream"])
    return s


# ------------------------------------------------------------------------------------------------
# heroes

def ginger_house(seed):
    rng = random.Random(seed)
    s = Shape("CD_GingerHouse")
    G, Gd = CD["bisc_d"], shade(CD["bisc_d"], 0.88)
    W = CD["white"]
    # walls 14 x 7 x 12, icing trim on every edge
    s.box(-7, 0, -6, 7, 7, 6, G, studs=False)
    s.box(-7.2, 0, -6.2, 7.2, 0.8, 6.2, W)                     # icing skirt
    for x in (-7, 7):
        for z in (-6, 6):
            s.box(x - 0.3, 0, z - 0.3, x + 0.3, 7, z + 0.3, W, studs=False)
    # roof: stepped gable along X, chocolate tiles with snow-white icing ridge + gumdrops
    for k in range(6):
        y0 = 7 + k * 1.0
        hz = 7.2 - k * 1.15
        s.box(-7.8, y0, -hz, 7.8, y0 + 1.0, hz, CD["choc"] if k % 2 == 0 else CD["choc_l"], studs=(k == 5))
        for sz in (-1, 1):
            s.box(-7.8, y0 - 0.2, sz * hz - 0.2, 7.8, y0 + 0.2, sz * hz + 0.2, W, studs=False)   # icing edge
    s.box(-8, 13, -0.9, 8, 13.7, 0.9, W)
    for i, key in enumerate(("pink", "mint", "lemon", "lav", "pink", "mint")):
        x = -6.5 + i * 2.6
        dome(s, x, 13.7, 0, 0.8, CD[key], layers=2)
    # chimney with a marshmallow puff
    s.box(3.5, 10, -3.5, 5.5, 16, -1.5, CD["red_d"], studs=False)
    s.box(3.3, 16, -3.7, 5.7, 16.6, -1.3, W)
    disc_y(s, 4.5, 16.6, -2.5, 1.2, 1.4, W)
    # door: chocolate with candy-cane posts, a round lemon window on each side
    s.box(-1.6, 0, -6.15, 1.6, 4.4, -6.0, CD["choc_d"], studs=False)
    s.box(-1.2, 4.4, -6.15, 1.2, 4.9, -6.0, CD["choc_d"], studs=False)
    for x in (-2.1, 2.1):
        column_bands(s, x, -6.2, 0.6, 0, 5.2, [CD["white"], CD["red"]], band=0.6)
    s.box(0.7, 2.0, -6.3, 1.1, 2.4, -6.1, CD["lemon"], studs=False)   # door knob
    for x in (-4.6, 4.6):
        for z in (-6.1, 6.1):
            zz0, zz1 = (z - 0.1, z) if z < 0 else (z, z + 0.1)
            s.box(x - 1.3, 2.6, zz0, x + 1.3, 5.0, zz1, CD["lemon"], studs=False)
            s.box(x - 0.15, 2.6, zz0 - 0.05, x + 0.15, 5.0, zz1 + 0.05, W, studs=False)
            s.box(x - 1.3, 3.65, zz0 - 0.05, x + 1.3, 3.95, zz1 + 0.05, W, studs=False)
            s.box(x - 1.5, 2.3, zz0 - 0.05, x + 1.5, 2.6, zz1 + 0.05, W, studs=False)
    for z in (-6.1, 6.1):   # side windows
        pass
    for x in (-7.1, 7.1):
        xx0, xx1 = (x - 0.1, x) if x < 0 else (x, x + 0.1)
        s.box(xx0, 2.6, -1.3, xx1, 5.0, 1.3, CD["lemon"], studs=False)
        s.box(xx0 - 0.05, 3.65, -1.3, xx1 + 0.05, 3.95, 1.3, W, studs=False)
    # gumdrop path stones in front
    for i, key in enumerate(("pink", "mint", "lemon")):
        disc_y(s, 0.6 * (i % 2) - 0.3, 0, -8 - i * 2.2, 0.9, 0.4, CD[key])
    return s


def cake(seed):
    """Hero: giant three-tier layer cake with candles."""
    rng = random.Random(seed)
    base = Shape("CD_Cake_Base")
    top = Shape("CD_Cake_Top")
    tiers = ((12, 7, base), (8.5, 6, top), (5.5, 5, top))
    y = 0
    for i, (r, h, sh) in enumerate(tiers):
        # sponge with a cream filling line and a jam line
        disc_y(sh, 0, y, 0, r, h * 0.4, CD["bisc_l"], studs=False)
        disc_y(sh, 0, y + h * 0.4, 0, r + 0.15, h * 0.12, CD["pink_d"], studs=False)
        disc_y(sh, 0, y + h * 0.52, 0, r, h * 0.3, CD["bisc_l"], studs=False)
        disc_y(sh, 0, y + h * 0.82, 0, r + 0.25, h * 0.18, CD["cream"], studs=(i == 2))
        drips(sh, rng, 0, y + h * 0.83, 0, r + 0.25, CD["pink"] if i % 2 == 0 else CD["cream"], n=int(r * 2.2), lmax=h * 0.35, w=0.9)
        # piped cream dots around the rim
        for k in range(int(r * 2)):
            a = 2 * math.pi * k / int(r * 2)
            sh.cbox(math.cos(a) * (r - 0.6), y + h + 0.4, math.sin(a) * (r - 0.6), 1.0, 0.8, 1.0, CD["white"], studs=False)
        y += h
    # strawberries on the middle tier, candles on top
    for k in range(6):
        a = 2 * math.pi * k / 6 + 0.3
        top.box(math.cos(a) * 7 - 0.6, 13, math.sin(a) * 7 - 0.6, math.cos(a) * 7 + 0.6, 14.2, math.sin(a) * 7 + 0.6, CD["red"], studs=False)
    for k in range(5):
        a = 2 * math.pi * k / 5
        cx, cz = math.cos(a) * 3, math.sin(a) * 3
        column_bands(top, cx, cz, 0.6, y, y + 3.5, [CD["white"], [CD["pink"], CD["mint"], CD["lemon"], CD["lav"], CD["pink"]][k]], band=0.7)
        top.box(cx - 0.25, y + 3.5, cz - 0.25, cx + 0.25, y + 4.3, cz + 0.25, CD["lemon"], studs=False)
    return [base, top]


def titan(seed):
    """Landmark 'Rock Candy Titan': a giant dinosaur skeleton made of rock-candy crystal."""
    rng = random.Random(seed)
    C = [CD["lav_l"], CD["pink_l"], CD["mint_l"], CD["lav"]]
    spine = Shape("CD_Titan_Spine")

    def spine_y(z):
        # tail tip low at +Z, over the hips (z ~ 6), along the back, up the long neck to the skull
        if z > 6:
            return 16.5 - (z - 6) * 0.42
        if z > -16:
            return 16.5 + (6 - z) * 0.09
        return 18.5 + (-16 - z) * 0.55

    # spine: touching vertebra blocks (alternating candy shades) with a spike on each
    z = 36.0
    i = 0
    pts = []
    while z > -34:
        y = spine_y(z)
        w = 1.2 + 1.8 * max(0.0, 1 - abs(z + 4) / 40)
        col = C[i % 3]
        spine.cbox(0, y, z, w, w * 0.9, 2.05, col, studs=False)
        if -20 < z < 30:
            spine.cbox(0, y + w * 0.45 + 0.7, z, 0.6, 1.4 + w * 0.3, 0.9, shade(col, 1.04), studs=False)
        pts.append((z, y))
        z -= 2.0
        i += 1
    # skull at the neck end
    z, y = pts[-1]
    sk = Shape("tmp")
    sk.box(-3, -2, -7, 3, 2.5, 0, C[0], studs=False)
    sk.box(-2.2, -2.2, -10, 2.2, 1.2, -7, C[1], studs=False)
    sk.box(-3.1, 0, -5, -2.9, 1.6, -3, rgb(120, 90, 160), studs=False)
    sk.box(2.9, 0, -5, 3.1, 1.6, -3, rgb(120, 90, 160), studs=False)
    sk.box(-2, -4, -9.5, 2, -2.6, -3, C[2], studs=False)          # lower jaw
    for k in range(5):
        for sx in (-1, 1):
            sk.box(sx * 1.6 - 0.25, -2.6, -9 + k * 1.3, sx * 1.6 + 0.25, -2.0, -8.5 + k * 1.3, CD["white"], studs=False)
    spine.extend(sk, (0, y, z - 0.5))
    ribs = Shape("CD_Titan_Ribs")
    for k in range(8):
        z = 4 - k * 2.6
        top_y = spine_y(z) - 0.6
        depth = 10.5 - abs(k - 3.5) * 0.8          # deepest in the middle of the ribcage
        width = 6.5 - abs(k - 3.5) * 0.25
        for sx in (-1, 1):
            # an arc: out from the spine, round the side and in toward the belly, 1-stud steps
            n = 14
            for j in range(n + 1):
                a = math.pi * 0.5 * (1 - j / n) - math.pi * 0.5 * (j / n) * 0.55
                x = sx * width * math.cos(a) * (0.35 + 0.65 * min(1, j / 4))
                y = top_y - depth * (1 - math.sin(a)) * 0.5 - (j / n) * depth * 0.5
                ribs.cbox(x, y, z, 1.1, 1.3, 0.9, C[(k + (j // 5)) % 3], studs=False)
    legs = Shape("CD_Titan_Legs")
    for (z, sx) in ((6, -1), (6, 1), (-14, -1), (-14, 1)):
        x = sx * 4.2
        hip = spine_y(z) - 1.0
        knee = hip * 0.5
        # thigh (angled out a little), knee joint, shin, foot with rock-candy toes
        legs.cbox(x + sx * 0.8, (hip + knee) / 2, z, 2.4, hip - knee + 0.6, 2.4, C[0], rz=sx * 6, studs=False)
        legs.cbox(x + sx * 1.6, knee, z, 3.0, 2.2, 3.0, C[3], studs=False)
        legs.cbox(x + sx * 1.6, knee / 2, z - 0.4, 2.0, knee, 2.0, C[1], studs=False)
        fx = x + sx * 1.6
        legs.box(fx - 1.8, 0, z - 3.5, fx + 1.8, 0.9, z + 1.4, C[2])
        for k in range(3):
            legs.box(fx - 1.6 + k * 1.2, 0, z - 4.6, fx - 0.9 + k * 1.2, 0.7, z - 3.5, CD["white"], studs=False)
    # a few big rock-candy crystals growing around the bones
    for (x, z, h) in ((-12, 2, 7), (11, -6, 6), (-9, -20, 5), (13, 18, 8), (-14, 22, 4)):
        col = C[rng.randrange(4)]
        legs.box(x - 1.2, 0, z - 1.2, x + 1.2, h, z + 1.2, col, studs=False)
        legs.box(x - 0.8, h, z - 0.8, x + 0.8, h + 1.5, z + 0.8, shade(col, 1.05), studs=False)
        legs.cbox(x + 1.6, h * 0.35, z, 1.4, h * 0.7, 1.4, shade(col, 0.95), rz=-20, studs=False)
    return [spine, ribs, legs]


def soda_geyser(seed):
    """Landmark 'Soda Geyser': a giant soda bottle stuck in the ground, fizzing over."""
    rng = random.Random(seed)
    body = Shape("CD_Geyser_Bottle")
    GL = rgb(132, 204, 186)
    GLd = rgb(112, 184, 166)
    cone_y(body, 0, 0, 0, 6, 6, 16, GL, steps=4, studs=False, cols=[GL, GLd])
    disc_y(body, 0, 6, 0, 6.25, 5, CD["red"], studs=False)                  # label
    disc_y(body, 0, 7.6, 0, 6.35, 1.8, CD["white"], studs=False)
    cone_y(body, 0, 16, 0, 5.6, 2.6, 7, GL, steps=7, studs=False)
    disc_y(body, 0, 23, 0, 2.5, 6, GL, studs=False)
    disc_y(body, 0, 29, 0, 3.0, 1.2, GLd, studs=False)
    foam = Shape("CD_Geyser_Foam")
    # fizz spilling out of the neck and down the sides, a foamy puddle at the foot
    for k in range(10):
        a = 2 * math.pi * k / 10
        r = 2.4 + rng.uniform(0, 1.2)
        L = rng.uniform(4, 12)
        foam.box(math.cos(a) * r - 0.8, 30 - L, math.sin(a) * r - 0.8, math.cos(a) * r + 0.8, 30.5, math.sin(a) * r + 0.8, CD["cream"], studs=False)
    dome(foam, 0, 30, 0, 3.6, CD["white"], layers=3)
    for _ in range(14):
        x, z, y = rng.uniform(-3, 3), rng.uniform(-3, 3), rng.uniform(32, 38)
        r = rng.uniform(0.3, 0.8)
        foam.box(x - r, y - r, z - r, x + r, y + r, z + r, CD["white"] if rng.random() < 0.6 else CD["pink_l"], studs=False)
    ring_y(foam, 0, 0, 0, 11, 6.2, 0.6, CD["pink_l"])
    for _ in range(8):
        a = rng.uniform(0, 2 * math.pi)
        d = rng.uniform(7, 10)
        dome(foam, math.cos(a) * d, 0.5, math.sin(a) * d, rng.uniform(0.8, 1.4), CD["white"], layers=2)
    # bottle caps lying around
    for (x, z) in ((13, 4), (-12, -6), (5, -13)):
        disc_y(foam, x, 0, z, 1.6, 0.6, CD["red"])
    return [body, foam]


def cookie_dig(seed):
    """Landmark 'Cookie Dig Site': a giant cookie half-sunk in a chocolate pool."""
    rng = random.Random(seed)
    s = Shape("CD_CookieDig")
    R = 11
    disc_z(s, 0, R * 0.45, 0, R, 3.0, CD["bisc"])
    disc_z(s, 0, R * 0.45, 0, R - 1.2, 3.4, CD["bisc_l"])
    for _ in range(18):
        a = rng.uniform(0, 2 * math.pi)
        d = rng.uniform(0, R - 1.6)
        x, y = math.cos(a) * d, R * 0.45 + math.sin(a) * d
        if y > 0.8:
            for sz in (-1, 1):
                s.box(x - 0.6, y - 0.6, sz * 1.7, x + 0.6, y + 0.6, sz * 1.7 + sz * 0.5, CD["choc_d"], studs=False)
    # a bite out of the top
    # chocolate pool around the foot (glossy in game via a separate part)
    ring_y(s, 0, 0, 0, 14, 0, 0.5, CD["choc"], studs=False)
    for k in range(8):
        a = 2 * math.pi * k / 8
        s.box(math.cos(a) * 14 - 1, 0, math.sin(a) * 14 - 1, math.cos(a) * 14 + 1, 0.8, math.sin(a) * 14 + 1, CD["choc_l"], studs=False)
    # crumbs
    for _ in range(10):
        a = rng.uniform(0, 2 * math.pi)
        d = rng.uniform(8, 16)
        c = rng.uniform(0.5, 1.1)
        s.box(math.cos(a) * d - c, 0, math.sin(a) * d - c, math.cos(a) * d + c, c * 1.2, math.sin(a) * d + c, CD["bisc_d"], studs=False)
    return s


def cane_fence(name, seed):
    s = Shape(name)
    for x in (-4, 0, 4):
        column_bands(s, x, 0, 0.6, 0, 3.2, [CD["white"], CD["red"]], band=0.6)
        s.cbox(x + 0.4, 3.4, 0, 0.6, 0.6, 0.6, CD["red"], studs=False)
    for y in (1.2, 2.4):
        s.box(-4.3, y, -0.2, 4.3, y + 0.4, 0.2, CD["pink"], studs=False)
    return s


def build_candy_kit():
    col = get_collection("PH_Kit_Candy")
    shapes = [
        lollipop("CD_Lollipop_A", 1, h=10, r=4.0, cols=("pink", "white")),
        lollipop("CD_Lollipop_B", 2, h=8, r=3.4, cols=("mint", "white")),
        lollipop("CD_Lollipop_C", 3, h=6, r=2.6, cols=("lemon", "pink")),
        cotton_tree("CD_Cotton_A", 4, [CD["pink_d"], CD["pink"], CD["pink_l"]], trunk_h=9, r=5),
        cotton_tree("CD_Cotton_B", 5, [CD["lav_d"], CD["lav"], CD["lav_l"]], trunk_h=11, r=6),
        cotton_tree("CD_Cotton_C", 6, [CD["mint_d"], CD["mint"], CD["mint_l"]], trunk_h=6, r=3),
        candy_cane("CD_Cane_A", 7, h=12),
        candy_cane("CD_Cane_B", 8, h=7, w=1.0, cols=("white", "mint_d")),
        ice_cream("CD_IceCream_A", 9, ("pink", "mint", "cream")),
        ice_cream("CD_IceCream_B", 10, ("lemon", "lav", "pink_l")),
        gumdrops("CD_Gumdrop_A", 11, ["pink", "mint", "lemon"]),
        gumdrops("CD_Gumdrop_B", 12, ["lav", "pink"]),
        gumdrops("CD_Gumdrop_C", 13, ["mint", "lemon", "lav"]),
        cupcake("CD_Cupcake_A", 14, "pink", "cream"),
        cupcake("CD_Cupcake_B", 15, "mint", "pink", choc=True),
        donut("CD_Donut_A", 16, "pink"),
        donut("CD_Donut_B", 17, "choc", r_out=3.2, r_in=1.2),
        choco_bar("CD_ChocoBar", 18),
        choco_rock("CD_ChocoRock", 19),
        cookie("CD_Cookie_A", 20, r=3.0),
        cookie("CD_Cookie_B", 21, r=2.4, stack=True),
        cookie_stand("CD_CookieStand", 22, r=4.0),
        marshmallows("CD_Marshmallows", 23),
        sprinkles_patch("CD_Sprinkles", 24),
        wrapped_candies("CD_Wrapped", 25),
        peppermints("CD_Peppermints", 26),
        candy_flowers("CD_Flowers_A", 27, ["pink", "lemon"]),
        candy_flowers("CD_Flowers_B", 28, ["mint", "lav"]),
        cane_fence("CD_Fence", 29),
        ginger_house(30),
    ] + cake(31) + titan(32) + soda_geyser(33) + [cookie_dig(34)]
    objs, report = [], {}
    for i, sh in enumerate(shapes):
        obj, tris = build_object(sh, col)
        obj.location.x = (i % 8) * 34
        obj.location.y = -200 - (i // 8) * 44
        objs.append(obj)
        report[sh.name] = tris
    return objs, report
