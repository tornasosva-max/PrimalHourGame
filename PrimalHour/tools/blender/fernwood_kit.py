"""Fernwood prop kit (blocky restyle). Run in Blender after voxel_kit.py:
    exec(open(r"<repo>/PrimalHour/tools/blender/voxel_kit.py").read())
    exec(open(r"<repo>/PrimalHour/tools/blender/fernwood_kit.py").read())
    objs = build_fernwood_kit()
Every prop is one mesh object, base centred on (0, 0, 0) in Roblox axes (y up), 1 unit = 1 stud.
Palette is kept tight and calm (owner: "too many colours looks bad").
"""
import random, math

FW = {
    "leaf": [rgb(54, 118, 48), rgb(64, 132, 54), rgb(76, 146, 60), rgb(90, 160, 68)],  # dark -> light
    "bark": [rgb(138, 100, 66), rgb(124, 90, 58), rgb(148, 108, 72)],   # v2: v1 bark read as black in shade
    "bark_light": rgb(188, 152, 108),
    "bark_ring": rgb(160, 122, 82),
    "rock": [rgb(124, 122, 116), rgb(110, 108, 104), rgb(134, 130, 122)],
    "moss": rgb(84, 132, 56),
    "fern": [rgb(58, 124, 50), rgb(72, 142, 58)],
    "grass": [rgb(86, 150, 56), rgb(100, 162, 64)],
    "flower": [rgb(238, 212, 86), rgb(232, 140, 168), rgb(244, 244, 238)],
    "flower_mid": rgb(240, 186, 60),
    "stem": rgb(70, 130, 52),
    "mush_cap": rgb(196, 62, 50),
    "mush_stem": rgb(232, 224, 206),
    "dot": rgb(246, 242, 232),
    "egg": rgb(236, 226, 196),
    "egg_spot": rgb(170, 146, 108),
    "twig": [rgb(120, 88, 56), rgb(104, 76, 48)],
    "bone": rgb(232, 224, 200),
    "bone_dark": rgb(200, 190, 162),
    "berry": rgb(190, 50, 60),
}


# ------------------------------------------------------------------------------------------------
# building blocks

def trunk(s, w, h, rng, y0=0.0, cx=0.0, cz=0.0, cols=None, band=(2, 4)):
    cols = cols or FW["bark"]
    y, k = y0, rng.randrange(3)
    while y < h - 0.01:
        y1 = min(h, y + rng.randint(band[0], band[1]))
        s.box(cx - w / 2, y, cz - w / 2, cx + w / 2, y1, cz + w / 2, cols[k % len(cols)], studs=False)
        y, k = y1, k + 1
    # bark ridges: thin darker strips standing 0.2 proud of the trunk
    for side in range(4):
        if rng.random() < 0.7:
            off = rng.uniform(-w / 2 + 0.4, w / 2 - 0.4)
            y_a = y0 + rng.uniform(0.5, h * 0.3)
            y_b = min(h - 0.5, y_a + rng.uniform(2, h * 0.5))
            dark = shade(cols[1], 0.85)
            if side == 0:
                s.box(cx + w / 2, y_a, cz + off - 0.3, cx + w / 2 + 0.2, y_b, cz + off + 0.3, dark, studs=False)
            elif side == 1:
                s.box(cx - w / 2 - 0.2, y_a, cz + off - 0.3, cx - w / 2, y_b, cz + off + 0.3, dark, studs=False)
            elif side == 2:
                s.box(cx + off - 0.3, y_a, cz + w / 2, cx + off + 0.3, y_b, cz + w / 2 + 0.2, dark, studs=False)
            else:
                s.box(cx + off - 0.3, y_a, cz - w / 2 - 0.2, cx + off + 0.3, y_b, cz - w / 2, dark, studs=False)


def roots(s, w, rng, cx=0.0, cz=0.0, reach=2, cols=None):
    cols = cols or FW["bark"]
    for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        if rng.random() < 0.15:
            continue
        off = rng.uniform(-w / 2 + 0.6, w / 2 - 0.6)
        length = rng.randint(1, reach)
        for step in range(length):
            hgt = max(0.5, 1.6 - step * 0.7)
            a = w / 2 + step
            b = a + 1
            c = cols[(step + 1) % len(cols)]
            if dx:
                s.box(cx + dx * a, 0, cz + off - 0.5, cx + dx * b, hgt, cz + off + 0.5, c) if dx > 0 else \
                    s.box(cx - b, 0, cz + off - 0.5, cx - a, hgt, cz + off + 0.5, c)
            else:
                s.box(cx + off - 0.5, 0, cz + dz * a, cx + off + 0.5, hgt, cz + dz * b, c) if dz > 0 else \
                    s.box(cx + off - 0.5, 0, cz - b, cx + off + 0.5, hgt, cz - a, c)


def layer(s, cx, y0, cz, r, col, h=2):
    """Rounded square slab, 2r wide, corners cut (octagon-ish for big r)."""
    if r <= 1:
        s.box(cx - r, y0, cz - r, cx + r, y0 + h, cz + r, col)
        return
    s.box(cx - r, y0, cz - r + 1, cx + r, y0 + h, cz + r - 1, col)
    s.box(cx - r + 1, y0, cz - r, cx + r - 1, y0 + h, cz + r, col)
    if r >= 4:
        s.box(cx - r + 2, y0, cz - r - 0, cx + r - 2, y0 + h, cz + r + 0, col)


def canopy(s, cx, cy, cz, r, rng, profile=(0.8, 1.0, 0.95, 0.7, 0.4), cols=None, clumps=8, hang=6):
    cols = cols or FW["leaf"]
    n = len(profile)
    radii = []
    for k, f in enumerate(profile):
        rr = max(1, int(round(r * f)))
        radii.append(rr)
        ci = min(len(cols) - 1, int(k * len(cols) / n + (0.5 if k == n - 1 else 0)))
        layer(s, cx, cy + k * 2, cz, rr, cols[ci])
    # leaf clumps poking out of the sides (break up the silhouette)
    for _ in range(clumps):
        k = rng.randrange(0, max(1, n - 1))
        rr = radii[k]
        a = rng.uniform(0, 2 * math.pi)
        px = cx + round(math.cos(a) * (rr + 0.2))
        pz = cz + round(math.sin(a) * (rr + 0.2))
        y = cy + k * 2 + rng.choice((0, 1))
        c = cols[rng.randrange(len(cols))]
        s.box(px - 1, y, pz - 1, px + 1, y + 2, pz + 1, c)
    # leaves hanging under the edge
    rr = radii[0]
    for _ in range(hang):
        a = rng.uniform(0, 2 * math.pi)
        px = cx + math.floor(math.cos(a) * (rr - 0.5)) + 0.5
        pz = cz + math.floor(math.sin(a) * (rr - 0.5)) + 0.5
        L = rng.randint(1, 3)
        s.box(px - 0.5, cy - L, pz - 0.5, px + 0.5, cy, pz + 0.5, cols[0], studs=False)
    return radii


# ------------------------------------------------------------------------------------------------
# props

def tree_broad(name, seed, trunk_w, trunk_h, r, profile=(0.8, 1.0, 0.95, 0.7, 0.4)):
    rng = random.Random(seed)
    s = Shape(name)
    trunk(s, trunk_w, trunk_h + 1, rng)
    roots(s, trunk_w, rng, reach=2)
    # a side branch with its own little clump
    if trunk_h > 8:
        by = trunk_h * 0.6
        d = rng.choice(((1, 0), (-1, 0), (0, 1), (0, -1)))
        L = 3
        if d[0]:
            x0 = trunk_w / 2 if d[0] > 0 else -trunk_w / 2 - L
            s.box(x0, by, -0.5, x0 + L, by + 1, 0.5, FW["bark"][1], studs=False)
            ex = (trunk_w / 2 + L) * d[0]
            layer(s, ex, by + 1, 0, 2, FW["leaf"][1])
            s.box(ex - 1, by + 3, -1, ex + 1, by + 4, 1, FW["leaf"][2])
        else:
            z0 = trunk_w / 2 if d[1] > 0 else -trunk_w / 2 - L
            s.box(-0.5, by, z0, 0.5, by + 1, z0 + L, FW["bark"][1], studs=False)
            ez = (trunk_w / 2 + L) * d[1]
            layer(s, 0, by + 1, ez, 2, FW["leaf"][1])
            s.box(-1, by + 3, ez - 1, 1, by + 4, ez + 1, FW["leaf"][2])
    canopy(s, 0, trunk_h, 0, r, rng, profile=profile)
    return s


def tree_tall(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    trunk(s, 3, 21, rng)
    roots(s, 3, rng, reach=2)
    canopy(s, 0, 9, 0, 5, rng, profile=(0.8, 1.0, 0.7), clumps=6, hang=4)   # lower tier
    canopy(s, 0, 15, 0, 6, rng, profile=(0.85, 1.0, 0.9, 0.65, 0.35), clumps=8, hang=5)
    return s


def tree_fern(name, seed, h=11):
    rng = random.Random(seed)
    s = Shape(name)
    # ringed trunk (light/dark bands every stud), slightly thicker at the foot
    s.box(-1.5, 0, -1.5, 1.5, 1, 1.5, FW["bark"][1], studs=False)
    for y in range(1, h):
        c = FW["bark"][0] if y % 2 else FW["bark_ring"]
        s.box(-1, y, -1, 1, y + 1, 1, c, studs=False)
    s.box(-1.5, h, -1.5, 1.5, h + 1, 1.5, FW["fern"][0])
    # fronds: 3 segments each, drooping more toward the tip
    n = 8
    for k in range(n):
        ang = k * 360 / n + rng.uniform(-8, 8)
        a = math.radians(ang)
        dx, dz = math.cos(a), -math.sin(a)
        px, py, pz = 0.0, h + 0.8, 0.0
        for seg, (L, tilt, wdt) in enumerate(((2.6, -15, 1.4), (2.4, 10, 1.1), (2.2, 35, 0.8))):
            tilt += rng.uniform(-5, 5)
            t = math.radians(tilt)
            ex = px + dx * math.cos(t) * L
            ez = pz + dz * math.cos(t) * L
            ey = py - math.sin(t) * L
            c = FW["fern"][seg % 2]
            # box along its local -Z, rotated: pitch = tilt, yaw = ang - 90
            s.cbox((px + ex) / 2, (py + ey) / 2, (pz + ez) / 2, wdt, 0.35, L + 0.2, c, rx=-tilt, ry=ang - 90 + 180)
            px, py, pz = ex, ey, ez
    return s


def cycad(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    # chunky pineapple-like trunk with a checker of scale blocks
    for y in range(0, 3):
        w = 3 - (0.5 if y == 2 else 0)
        s.box(-w / 2, y, -w / 2, w / 2, y + 1, w / 2, FW["bark"][y % 2], studs=False)
    for y in range(3):
        for k in range(4):
            if (y + k) % 2 == 0:
                a = k * math.pi / 2
                s.cbox(math.cos(a) * 1.5, y + 0.5, math.sin(a) * 1.5, 0.8, 0.8, 0.8, FW["bark_light"], ry=k * 90 + 45, studs=False)
    s.box(-1, 3, -1, 1, 3.6, 1, FW["fern"][0])
    n = 9
    for k in range(n):
        ang = k * 360 / n + rng.uniform(-10, 10)
        tilt = -35 + rng.uniform(-8, 8)   # pointing up and out
        a, t = math.radians(ang), math.radians(tilt)
        L = 3.4
        dx, dz = math.cos(a), -math.sin(a)
        cx = dx * math.cos(t) * L / 2
        cz = dz * math.cos(t) * L / 2
        cy = 3.4 - math.sin(t) * L / 2
        s.cbox(cx, cy, cz, 0.9, 0.3, L, FW["fern"][k % 2], rx=-tilt, ry=ang + 90)
    return s


def bush(name, seed, r=3, berries=False):
    rng = random.Random(seed)
    s = Shape(name)
    canopy(s, 0, 0, 0, r, rng, profile=(1.0, 0.85, 0.5), cols=FW["leaf"][1:], clumps=6, hang=0)
    if berries:
        for _ in range(6):
            a = rng.uniform(0, 2 * math.pi)
            y = rng.choice((0.6, 1.6, 2.6))
            rr = r + 0.1 if y < 2 else r * 0.85 + 0.1
            s.cbox(math.cos(a) * rr, y, math.sin(a) * rr, 0.5, 0.5, 0.5, FW["berry"], studs=False)
    return s


def fern(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    s.box(-0.5, 0, -0.5, 0.5, 0.5, 0.5, FW["fern"][0], studs=False)
    n = 7
    for k in range(n):
        ang = k * 360 / n + rng.uniform(-12, 12)
        tilt = -30 + rng.uniform(-10, 10)
        a, t = math.radians(ang), math.radians(tilt)
        L = rng.uniform(2.2, 3.0)
        dx, dz = math.cos(a), -math.sin(a)
        s.cbox(dx * math.cos(t) * L / 2, 0.4 - math.sin(t) * L / 2, dz * math.cos(t) * L / 2, 0.7, 0.2, L,
               FW["fern"][k % 2], rx=-tilt, ry=ang + 90)
    return s


def boulder(name, seed, w, h, d, mossy=True):
    rng = random.Random(seed)
    s = Shape(name)
    c = FW["rock"]
    s.box(-w / 2, 0, -d / 2, w / 2, h * 0.55, d / 2, c[1])
    s.box(-w / 2 + 1, h * 0.55, -d / 2 + 0.5, w / 2 - 0.5, h * 0.85, d / 2 - 1, c[0])
    s.box(-w / 2 + 2, h * 0.85, -d / 2 + 1, w / 2 - 1.5, h, d / 2 - 1.5, c[2])
    # chunks off the sides
    s.box(w / 2 - 0.5, 0, -d / 4, w / 2 + 1, h * 0.35, d / 4, c[2])
    s.box(-w / 4, 0, d / 2 - 0.5, w / 4 + 1, h * 0.3, d / 2 + 0.8, c[0])
    if mossy:
        s.box(-w / 2 + 2, h, -d / 2 + 1, -w / 2 + 2 + max(1, round(w * 0.35)), h + 0.5, -d / 2 + 1 + max(1, round(d * 0.35)), FW["moss"])
        s.box(-w / 2 + 1, h * 0.85, d / 2 - 2, -w / 2 + 2, h * 0.85 + 0.4, d / 2 - 1, FW["moss"])
    # a crack line
    s.box(-0.2, h * 0.2, -d / 2 - 0.05, 0.2, h * 0.5, -d / 2 + 0.1, shade(c[1], 0.7), studs=False)
    return s


def flat_rock(name, seed):
    s = Shape(name)
    c = FW["rock"]
    s.box(-4, 0, -3, 4, 1.5, 3, c[1])
    s.box(-3, 1.5, -2, 3, 2, 2, c[0])
    s.box(-3, 2, -2, 0, 2.4, 0, FW["moss"])
    s.box(1, 2, 0, 2, 2.4, 2, FW["moss"])
    s.box(3.8, 0, -1, 5, 0.8, 1, c[2])
    return s


def log(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    L = 10
    x = -L / 2
    k = 0
    while x < L / 2 - 0.01:
        x1 = min(L / 2, x + rng.randint(2, 3))
        s.box(x, 0, -1.25, x1, 2.5, 1.25, FW["bark"][k % 3], studs=False)
        x, k = x1, k + 1
    # light cut ends with a darker ring inset
    for sx in (-1, 1):
        e = sx * L / 2
        s.box(min(e, e + sx * 0.1), 0.25, -1.0, max(e, e + sx * 0.1), 2.25, 1.0, FW["bark_ring"], studs=False)
        s.box(min(e, e + sx * 0.15), 0.75, -0.5, max(e, e + sx * 0.15), 1.75, 0.5, FW["bark_light"], studs=False)
    # moss along the top + a broken branch stub
    s.box(-3, 2.5, -1, 1, 2.9, 1, FW["moss"])
    s.box(2, 2.5, -0.5, 3, 4, 0.5, FW["bark"][1], studs=False)
    # mushrooms on the side
    for i, mx in enumerate((-1.5, 0.5)):
        s.box(mx - 0.25, 0.8, 1.25, mx + 0.25, 1.6 + i * 0.3, 1.75, FW["mush_stem"], studs=False)
        s.box(mx - 0.6, 1.6 + i * 0.3, 1.0, mx + 0.6, 2.0 + i * 0.3, 2.2, FW["mush_cap"], studs=False)
    return s


def stump(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    s.box(-1.75, 0, -1.75, 1.75, 2.5, 1.75, FW["bark"][0], studs=False)
    s.box(-1.5, 2.5, -1.5, 1.5, 2.7, 1.5, FW["bark_ring"], studs=False)
    s.box(-1, 2.5, -1, 1, 2.8, 1, FW["bark_light"], studs=False)
    s.box(-1.75, 2.5, 0.75, -0.75, 3.4, 1.75, FW["bark"][1], studs=False)  # jagged broken edge
    roots(s, 3.5, rng, reach=2)
    s.box(0.5, 2.7, -1.5, 1.5, 3.0, -0.5, FW["moss"])
    return s


def mushrooms(name, seed):
    s = Shape(name)
    for (x, z, h, r) in ((0, 0, 1.6, 0.9), (1.3, 0.6, 1.0, 0.6), (-1.0, 0.8, 0.8, 0.5)):
        s.box(x - r * 0.35, 0, z - r * 0.35, x + r * 0.35, h, z + r * 0.35, FW["mush_stem"], studs=False)
        s.box(x - r, h, z - r, x + r, h + r * 0.6, z + r, FW["mush_cap"], studs=False)
        s.box(x - r * 0.6, h + r * 0.6, z - r * 0.6, x + r * 0.6, h + r * 0.9, z + r * 0.6, FW["mush_cap"], studs=False)
        s.box(x - r * 0.3, h + r * 0.9, z - r * 0.5, x, h + r * 0.95, z - r * 0.2, FW["dot"], studs=False)
        s.box(x + 0.1, h + r * 0.6, z + r * 0.3, x + r * 0.45, h + r * 0.65, z + r * 0.62, FW["dot"], studs=False)
    return s


def flowers(name, seed, palette):
    rng = random.Random(seed)
    s = Shape(name)
    for _ in range(7):
        x, z = rng.uniform(-2.5, 2.5), rng.uniform(-2.5, 2.5)
        h = rng.uniform(0.8, 1.5)
        s.box(x - 0.12, 0, z - 0.12, x + 0.12, h, z + 0.12, FW["stem"], studs=False)
        s.box(x - 0.45, h, z - 0.45, x + 0.45, h + 0.35, z + 0.45, palette[rng.randrange(len(palette))], studs=False)
        s.box(x - 0.15, h + 0.35, z - 0.15, x + 0.15, h + 0.45, z + 0.15, FW["flower_mid"], studs=False)
        if rng.random() < 0.6:  # a leaf on the stem
            s.box(x, h * 0.4, z - 0.1, x + 0.5, h * 0.4 + 0.15, z + 0.2, FW["stem"], studs=False)
    for _ in range(4):
        grass_tuft(s, rng.uniform(-2.5, 2.5), rng.uniform(-2.5, 2.5), rng)
    return s


def grass_tuft(s, x, z, rng):
    for _ in range(3):
        h = rng.uniform(0.7, 1.4)
        ox, oz = rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35)
        s.cbox(x + ox, h / 2, z + oz, 0.22, h, 0.22, FW["grass"][rng.randrange(2)], rx=rng.uniform(-10, 10), rz=rng.uniform(-10, 10), studs=False)


def grass_patch(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    for _ in range(9):
        grass_tuft(s, rng.uniform(-3, 3), rng.uniform(-3, 3), rng)
    return s


def nest(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    s.box(-2, 0, -2, 2, 0.4, 2, FW["twig"][1], studs=False)
    # ring of twigs, two courses, lengths alternate so it looks woven
    for course in range(2):
        y0 = 0.3 + course * 0.6
        for k in range(10):
            a = k * 36 + course * 18
            r = 2.4 - course * 0.2
            s.cbox(math.cos(math.radians(a)) * r, y0 + 0.3, math.sin(math.radians(a)) * r, 1.8, 0.6, 0.6,
                   FW["twig"][(k + course) % 2], ry=-(a + 90), studs=False)
    for (x, z) in ((-0.6, -0.4), (0.7, -0.2), (0.0, 0.7)):
        s.box(x - 0.5, 0.4, z - 0.5, x + 0.5, 1.8, z + 0.5, FW["egg"], studs=False)
        s.box(x - 0.35, 1.8, z - 0.35, x + 0.35, 2.1, z + 0.35, FW["egg"], studs=False)
        s.box(x + 0.5, 1.0, z - 0.2, x + 0.55, 1.3, z + 0.1, FW["egg_spot"], studs=False)
        s.box(x - 0.2, 1.4, z + 0.5, x + 0.1, 1.6, z + 0.55, FW["egg_spot"], studs=False)
    return s


def bones(name, seed):
    s = Shape(name)
    B, D = FW["bone"], FW["bone_dark"]
    # spine
    for i in range(9):
        x = -4 + i
        s.box(x - 0.35, 0, -0.35, x + 0.35, 0.8 + (0.2 if i % 2 else 0), 0.35, B if i % 2 else D, studs=False)
    # ribs: arcs on both sides
    for i in range(5):
        x = -2.5 + i * 1.2
        for sz in (-1, 1):
            s.box(x - 0.2, 0.6, sz * 0.4, x + 0.2, 1.0, sz * 1.6, B, studs=False) if sz > 0 else \
                s.box(x - 0.2, 0.6, -1.6, x + 0.2, 1.0, -0.4, B, studs=False)
            z0 = sz * 1.6
            s.box(x - 0.2, 0, min(z0, z0 + sz * 0.4), x + 0.2, 1.0, max(z0, z0 + sz * 0.4), D, studs=False)
    # skull at the front end
    s.box(4.4, 0, -1.1, 6.6, 1.8, 1.1, B, studs=False)
    s.box(6.6, 0, -0.8, 8.0, 1.2, 0.8, B, studs=False)
    s.box(5.0, 1.0, -1.15, 5.6, 1.5, -1.05, shade(D, 0.5), studs=False)   # eye holes
    s.box(5.0, 1.0, 1.05, 5.6, 1.5, 1.15, shade(D, 0.5), studs=False)
    for i in range(3):
        s.box(6.8 + i * 0.4, -0.0, 0.8, 7.0 + i * 0.4, 0.4, 0.95, rgb(246, 242, 228), studs=False)
    return s


def giant_tree(seed):
    """Hero landmark: huge ancient tree. Returned as several shapes (mesh triangle budget)."""
    rng = random.Random(seed)
    trunk_s = Shape("FW_GiantTree_Trunk")
    W, H = 9, 34
    trunk(trunk_s, W, H + 2, rng, band=(3, 5))
    # flared, stepped buttress roots
    for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)):
        diag = dx != 0 and dz != 0
        steps = 2 if diag else 4
        for st in range(steps):
            hgt = (7 if not diag else 5) - st * 1.6
            a = W / 2 - (1 if diag else 0) + st * 1.5
            cxr = dx * (a + 0.75)
            czr = dz * (a + 0.75)
            sw = 2.5 if not diag else 2
            s_x = 1.5 if dx else sw
            s_z = 1.5 if dz else sw
            if diag:
                s_x = s_z = 2
            trunk_s.box(cxr - s_x / 2, 0, czr - s_z / 2, cxr + s_x / 2, hgt, czr + s_z / 2, FW["bark"][st % 3], studs=False)
    # big branches
    branches = []
    for k, (dx, dz) in enumerate(((1, 0), (-1, 0), (0, 1), (0, -1))):
        by = 22 + k * 2
        L = 9 + k % 2 * 2
        if dx:
            x0 = W / 2 if dx > 0 else -W / 2 - L
            trunk_s.box(x0, by, -1, x0 + L, by + 2, 1, FW["bark"][k % 3], studs=False)
            trunk_s.box(dx * (W / 2 + L - 1) - 1, by + 2, -1, dx * (W / 2 + L - 1) + 1, by + 5, 1, FW["bark"][(k + 1) % 3], studs=False)
            branches.append((dx * (W / 2 + L - 1), by + 5, 0))
        else:
            z0 = W / 2 if dz > 0 else -W / 2 - L
            trunk_s.box(-1, by, z0, 1, by + 2, z0 + L, FW["bark"][k % 3], studs=False)
            trunk_s.box(-1, by + 2, dz * (W / 2 + L - 1) - 1, 1, by + 5, dz * (W / 2 + L - 1) + 1, FW["bark"][(k + 1) % 3], studs=False)
            branches.append((0, by + 5, dz * (W / 2 + L - 1)))
    # a hollow in the trunk (dark) + mushrooms climbing it
    trunk_s.box(-1.5, 3, -W / 2 - 0.1, 1.5, 7, -W / 2 + 0.3, shade(FW["bark"][1], 0.45), studs=False)
    for i, y in enumerate((9, 12, 15)):
        trunk_s.box(W / 2, y, -2 + i, W / 2 + 1.4, y + 0.4, -0.6 + i, FW["mush_stem"])
    canopies = []
    main = Shape("FW_GiantTree_Crown")
    canopy(main, 0, H, 0, 13, rng, profile=(0.75, 0.95, 1.0, 0.9, 0.7, 0.45), clumps=16, hang=14)
    canopies.append(main)
    for k, (bx, by, bz) in enumerate(branches):
        c = Shape(f"FW_GiantTree_Crown{k + 1}")
        canopy(c, bx, by, bz, 6, rng, profile=(0.8, 1.0, 0.8, 0.45), clumps=6, hang=6)
        canopies.append(c)
    # hanging vines from the crown
    vines = Shape("FW_GiantTree_Vines")
    for _ in range(14):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(6, 12)
        x, z = math.floor(math.cos(a) * r) + 0.5, math.floor(math.sin(a) * r) + 0.5
        L = rng.randint(6, 14)
        vines.box(x - 0.3, H - L, z - 0.3, x + 0.3, H, z + 0.3, rgb(58, 110, 46), studs=False)
        for n in range(1, L // 3):
            vines.box(x - 0.6, H - n * 3, z - 0.6, x + 0.6, H - n * 3 + 0.6, z + 0.6, FW["leaf"][2], studs=False)
    return [trunk_s] + canopies + [vines]


def build_fernwood_kit():
    col = get_collection("PH_Kit_Fernwood")
    shapes = [
        tree_broad("FW_Tree_A", 11, 3, 10, 5),
        tree_broad("FW_Tree_B", 12, 3, 12, 6, profile=(0.85, 1.0, 1.0, 0.8, 0.5)),
        tree_broad("FW_Tree_C", 13, 2, 6, 3, profile=(0.9, 1.0, 0.6)),
        tree_tall("FW_Tree_Tall", 14),
        tree_fern("FW_TreeFern_A", 21, h=11),
        tree_fern("FW_TreeFern_B", 22, h=8),
        cycad("FW_Cycad", 31),
        bush("FW_Bush_A", 41, r=3),
        bush("FW_Bush_B", 42, r=2, berries=True),
        fern("FW_Fern_A", 51),
        fern("FW_Fern_B", 52),
        boulder("FW_Rock_A", 61, 6, 4, 5),
        boulder("FW_Rock_B", 62, 3, 2, 3, mossy=False),
        flat_rock("FW_Rock_Flat", 63),
        log("FW_Log", 71),
        stump("FW_Stump", 72),
        mushrooms("FW_Mushrooms", 81),
        flowers("FW_Flowers_A", 91, [FW["flower"][0], FW["flower"][2]]),
        flowers("FW_Flowers_B", 92, [FW["flower"][1], FW["flower"][2]]),
        grass_patch("FW_Grass", 95),
        nest("FW_Nest", 101),
        bones("FW_Bones", 111),
    ] + giant_tree(7)
    objs, report = [], {}
    slot = 0
    for sh in shapes:
        obj, tris = build_object(sh, col)
        # lay props out in a grid in Blender so they are easy to look at; the giant tree's pieces
        # share one slot so they stay assembled
        if sh.name.startswith("FW_GiantTree") and sh.name != "FW_GiantTree_Trunk":
            pass
        else:
            slot += 1
        obj.location.x = ((slot - 1) % 8) * 30
        obj.location.y = -((slot - 1) // 8) * 40
        objs.append(obj)
        report[sh.name] = tris
    return objs, report


