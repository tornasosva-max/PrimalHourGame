"""Ice Age prop kit (biome key Mirelight). Run in Blender after voxel_kit.py, kit_shapes.py,
fernwood_kit.py:
    objs, report = build_ice_kit()
Snowy pines, snow-capped rocks, ice spikes, snowmen, igloos and mammoth bones. A calm, cold
palette: snow whites, ice blues, deep pine green, grey-blue stone, warm wood and bone as the only
warm notes. The glowing crystal cores are Neon parts added in Luau (Scatter / LandmarkBuilder).
"""
import random, math

IC = {
    "snow": rgb(244, 247, 251), "snow_s": rgb(224, 233, 243), "snow_b": rgb(206, 220, 236),
    "ice": rgb(166, 210, 236), "ice_d": rgb(124, 180, 218), "ice_l": rgb(204, 232, 247),
    "pine": rgb(58, 100, 90), "pine_d": rgb(44, 82, 76), "pine_l": rgb(80, 124, 106),
    "bark": rgb(108, 82, 66), "bark_d": rgb(86, 64, 52),
    "stone": rgb(134, 146, 162), "stone_d": rgb(108, 120, 138), "stone_l": rgb(162, 172, 186),
    "bone": rgb(232, 222, 198), "bone_d": rgb(204, 190, 162),
    "wood": rgb(158, 118, 84), "wood_d": rgb(126, 92, 64), "wood_l": rgb(184, 146, 106),
    "red": rgb(196, 78, 72), "orange": rgb(232, 140, 70), "char": rgb(52, 58, 66),
    "frost": rgb(150, 182, 170), "frost_l": rgb(186, 210, 204), "berry": rgb(190, 60, 70),
    "lamp": rgb(250, 214, 140),
}


def I(k):
    return IC[k]


def olayer(s, cx, y0, cz, r, col, h, studs=False):
    """Octagonal slab (like fernwood layer) with studs off by default (big pine tiers)."""
    if r <= 1:
        s.box(cx - r, y0, cz - r, cx + r, y0 + h, cz + r, col, studs=studs)
        return
    s.box(cx - r, y0, cz - r + 1, cx + r, y0 + h, cz + r - 1, col, studs=studs)
    s.box(cx - r + 1, y0, cz - r, cx + r - 1, y0 + h, cz + r, col, studs=studs)
    if r >= 4:
        s.box(cx - r + 2, y0, cz - r, cx + r - 2, y0 + h, cz + r, col, studs=studs)


def place_tilted(dst, src, offset, rx=0.0, rz=0.0):
    """Copy src's boxes into dst, tilted rx/rz degrees about src's origin, then moved by offset."""
    R = _rot(rx, 0, rz)
    off = Vector(offset)
    for b in src.boxes:
        dst.boxes.append(Box(R @ b.c + off, (b.h.x * 2, b.h.y * 2, b.h.z * 2), b.col, R @ b.R, False))


# ------------------------------------------------------------------------------------------------
# trees

def snowy_pine(name, seed, trunk_h=3, r=5.5, tiers=5, step=2.6, trunk_w=1.6):
    """Stacked octagonal pine tiers, each with a snow cap and a snowy rim, a snow tip on top."""
    rng = random.Random(seed)
    s = Shape(name)
    s.box(-trunk_w / 2, 0, -trunk_w / 2, trunk_w / 2, trunk_h + 1, trunk_w / 2, I("bark"), studs=False)
    s.box(-trunk_w / 2 - 0.2, 0, -0.4, -trunk_w / 2, trunk_h * 0.7, 0.3, I("bark_d"), studs=False)
    y = trunk_h
    for k in range(tiers):
        t = k / tiers
        rr = max(1, int(round(1 + (r - 1) * (1 - t) ** 1.15)))
        G = I("pine") if k % 2 == 0 else I("pine_l")
        olayer(s, 0, y, 0, rr, I("pine_d"), 1)                   # drooping dark lower branches
        olayer(s, 0, y + 1, 0, max(1, rr - 1), G, 1.2)            # upper needles
        # snow lies on the outer ring of each tier (on the droop) and on the needle top
        olayer(s, 0, y + 1, 0, rr, I("snow_s"), 0.35)
        olayer(s, 0, y + 2.2, 0, max(1, rr - 2), I("snow"), 0.45, studs=(rr <= 4))
        # needle tufts poking out of the tier edge, some with snow
        for _ in range(4):
            a = rng.uniform(0, 2 * math.pi)
            px, pz = round(math.cos(a) * (rr + 0.3)), round(math.sin(a) * (rr + 0.3))
            s.box(px - 0.5, y - 0.4, pz - 0.5, px + 0.5, y + 0.6, pz + 0.5, I("pine_d"), studs=False)
        y += step
    s.box(-0.5, y, -0.5, 0.5, y + 1.6, 0.5, I("pine"), studs=False)
    s.box(-0.6, y + 1.6, -0.6, 0.6, y + 2.2, 0.6, I("snow"))
    return s


def dead_tree(name, seed, h=11):
    """A bare frosted tree: stepped branches with snow on top and icicles hanging below."""
    rng = random.Random(seed)
    s = Shape(name)
    trunk(s, 1.6, h, rng, cols=[I("bark"), I("bark_d")])
    s.box(-0.8, h - 0.6, -0.8, 0.8, h, 0.8, I("snow"), studs=False)
    dirs = [(1, 0), (0, 1), (-1, 0), (0, -1), (1, 0)]
    for i, (dx, dz) in enumerate(dirs):
        by = 3.5 + i * (h - 5) / len(dirs)
        L = rng.randint(3, 5) - (1 if i > 2 else 0)
        for st in range(L):
            a = 0.8 + st
            y = by + st * 0.6
            x, z = dx * a, dz * a
            s.box(x - 0.45, y, z - 0.45, x + 0.45, y + 0.9, z + 0.45, I("bark_d") if st % 2 else I("bark"), studs=False)
            s.box(x - 0.45, y + 0.9, z - 0.45, x + 0.45, y + 1.2, z + 0.45, I("snow"), studs=False)
            if rng.random() < 0.55:
                L2 = rng.uniform(0.6, 1.6)
                s.box(x - 0.15, y - L2, z - 0.15, x + 0.15, y, z + 0.15, I("ice_l"), studs=False)
        # a forked twig at the branch end
        ex, ez = dx * (L + 0.4), dz * (L + 0.4)
        ey = by + L * 0.6
        s.box(ex - 0.3, ey, ez - 0.3, ex + 0.3, ey + 1.6, ez + 0.3, I("bark"), studs=False)
        s.box(ex - 0.3, ey + 1.6, ez - 0.3, ex + 0.3, ey + 1.8, ez + 0.3, I("snow"), studs=False)
    # snow heaped around the foot
    disc_y(s, 0, 0, 0, 2.4, 0.6, I("snow_s"))
    return s


def birch(name, seed, h=12):
    """A white winter birch: banded white trunk, small frosty canopy."""
    rng = random.Random(seed)
    s = Shape(name)
    y, k = 0.0, 0
    while y < h:
        yy = min(h, y + rng.choice((1.0, 1.5, 2.0)))
        s.box(-0.7, y, -0.7, 0.7, yy, 0.7, I("bone") if k % 3 else I("snow_s"), studs=False)
        if rng.random() < 0.6:
            sx = rng.choice((-1, 1))
            s.box(sx * 0.7 - (0.1 if sx < 0 else 0), y + 0.3, -0.3, sx * 0.7 + (0.1 if sx > 0 else 0), y + 0.6, 0.3, I("char"), studs=False)
        y, k = yy, k + 1
    canopy(s, 0, h - 4, 0, 4.5, rng, profile=(0.75, 1.0, 1.0, 0.8, 0.45), cols=[I("ice_d"), I("ice"), I("ice_l"), I("snow")], clumps=6, hang=4)
    return s


# ------------------------------------------------------------------------------------------------
# rocks, ice and snow

def snow_rock(name, seed, w=6, h=4, d=5):
    rng = random.Random(seed)
    s = Shape(name)
    S = [I("stone"), I("stone_d"), I("stone_l")]
    s.box(-w / 2, 0, -d / 2, w / 2, h * 0.6, d / 2, S[0], studs=False)
    tops = [(-w / 2, -d / 2, w / 2, d / 2, h * 0.6)]
    for _ in range(3):
        bw, bd = rng.uniform(w * 0.4, w * 0.7), rng.uniform(d * 0.4, d * 0.7)
        bx, bz = rng.uniform(-w / 2 + bw / 2, w / 2 - bw / 2), rng.uniform(-d / 2 + bd / 2, d / 2 - bd / 2)
        bh = rng.uniform(h * 0.7, h)
        s.box(bx - bw / 2, 0, bz - bd / 2, bx + bw / 2, bh, bz + bd / 2, S[rng.randrange(3)], studs=False)
        tops.append((bx - bw / 2, bz - bd / 2, bx + bw / 2, bz + bd / 2, bh))
    # snow caps on every top, with a little overhang and a drip of snow down one side
    for (x0, z0, x1, z1, y) in tops:
        s.box(x0 + 0.2, y, z0 + 0.2, x1 - 0.2, y + 0.6, z1 - 0.2, I("snow"))
        s.box(x0 - 0.1, y - 0.5, z0 + 0.6, x0 + 0.1, y, z1 - 0.6, I("snow_s"), studs=False)
    disc_y(s, 0, 0, 0, max(w, d) * 0.62, 0.4, I("snow_s"), studs=False)
    return s


def ice_chunk(name, seed, n=4):
    """Blocks of clear blue ice, tilted, with lighter tops."""
    rng = random.Random(seed)
    s = Shape(name)
    for i in range(n):
        x, z = rng.uniform(-2.5, 2.5), rng.uniform(-2.5, 2.5)
        w, h = rng.uniform(1.8, 3.2), rng.uniform(1.6, 4.0)
        col = I("ice") if i % 2 == 0 else I("ice_d")
        s.cbox(x, h / 2 - 0.3, z, w, h, w * 0.9, col, ry=rng.uniform(0, 90), rz=rng.uniform(-12, 12), studs=False)
        s.cbox(x, h - 0.2, z, w * 0.8, 0.4, w * 0.7, I("ice_l"), ry=rng.uniform(0, 90), studs=False)
    return s


def ice_spikes(name, seed, n=6, hmax=8):
    """A cluster of ice crystals: square prisms with stepped points, leaning outward."""
    rng = random.Random(seed)
    s = Shape(name)
    disc_y(s, 0, 0, 0, 2.6, 0.6, I("snow_s"))
    for i in range(n):
        a = 2 * math.pi * i / n + rng.uniform(-0.3, 0.3)
        d = 0.4 + (i % 3) * 0.7
        x, z = math.cos(a) * d, math.sin(a) * d
        h = hmax * rng.uniform(0.45, 1.0) * (1.0 if i == 0 else 0.85)
        w = rng.uniform(1.0, 1.7)
        lean = 0 if i == 0 else 16
        col = [I("ice"), I("ice_l"), I("ice_d")][i % 3]
        c = Shape("tmp")
        c.box(-w / 2, -0.5, -w / 2, w / 2, h, w / 2, col, studs=False)
        c.box(-w * 0.32, h, -w * 0.32, w * 0.32, h + w * 0.7, w * 0.32, shade(col, 1.05), studs=False)
        c.box(-w * 0.14, h + w * 0.7, -w * 0.14, w * 0.14, h + w * 1.2, w * 0.14, I("ice_l"), studs=False)
        # lean each crystal outward around its foot (tilt toward its direction from the centre)
        place_tilted(s, c, (x, 0.3, z), rx=lean * math.sin(a), rz=-lean * math.cos(a))
    return s


def snow_drift(name, seed, L=10, W=6):
    """A long low drift of snow: stepped soft mound, slightly blue in the shade."""
    rng = random.Random(seed)
    s = Shape(name)
    for k, (f, hh) in enumerate(((1.0, 0.6), (0.78, 0.6), (0.55, 0.6), (0.3, 0.5))):
        c = I("snow_s") if k == 0 else I("snow")
        s.box(-L / 2 * f, k * 0.6, -W / 2 * f, L / 2 * f, k * 0.6 + hh, W / 2 * f, c, studs=(k == 3))
        s.box(-L / 2 * f + 0.6 + rng.uniform(0, 1), k * 0.6, -W / 2 * f - 0.5, L / 2 * f - 0.6 - rng.uniform(0, 1), k * 0.6 + hh, W / 2 * f + 0.5, c, studs=False)
    return s


def snow_lumps(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    for i in range(5):
        x, z = rng.uniform(-3, 3), rng.uniform(-3, 3)
        r = rng.uniform(0.8, 1.6)
        dome(s, x, 0, z, r, I("snow"), layers=2, cols=[I("snow_s"), I("snow")])
    # a couple of snowballs
    for i in range(2):
        x, z = rng.uniform(-3, 3), rng.uniform(-3, 3)
        s.box(x - 0.5, 0, z - 0.5, x + 0.5, 1, z + 0.5, I("snow"), studs=False)
    return s


def frozen_log(name, seed, L=9):
    rng = random.Random(seed)
    s = Shape(name)
    for k in range(int(L)):
        x = -L / 2 + k
        s.box(x, 0, -1.1, x + 1, 2.2, 1.1, I("bark") if (k + seed) % 3 else I("bark_d"), studs=False)
    for sx in (-1, 1):
        x0 = sx * L / 2 + (0 if sx > 0 else -0.1)
        s.box(x0, 0.2, -0.9, x0 + 0.1, 2.0, 0.9, I("wood_l"), studs=False)
        s.box(x0 + (0.1 if sx > 0 else -0.1), 0.8, -0.3, x0 + (0.2 if sx > 0 else 0.0), 1.4, 0.3, I("wood_d"), studs=False)
    s.box(-L / 2 + 0.3, 2.2, -0.8, L / 2 - 0.5, 2.8, 0.8, I("snow"))
    for k in range(4):
        x = rng.uniform(-L / 2 + 1, L / 2 - 1)
        s.box(x - 0.15, 1.2, -1.25, x + 0.15, 2.2, -1.1, I("ice_l"), studs=False)
    s.box(1.5, 2.2, -0.3, 2.3, 3.4, 0.3, I("bark_d"), studs=False)             # broken branch stub
    s.box(1.5, 3.4, -0.3, 2.3, 3.7, 0.3, I("snow"), studs=False)
    return s


def snowy_bush(name, seed, r=2.6, berries=True):
    rng = random.Random(seed)
    s = Shape(name)
    dome(s, 0, 0, 0, r, I("pine"), layers=3, cols=[I("pine_d"), I("pine"), I("pine_l")])
    dome(s, 0, r * 0.65, 0, r * 0.75, I("snow"), layers=2)
    if berries:
        for _ in range(6):
            a = rng.uniform(0, 2 * math.pi)
            y = rng.uniform(0.6, r * 0.7)
            rr = r * math.sqrt(max(0.0, 1 - (y / r) ** 2)) + 0.1
            x, z = math.cos(a) * rr, math.sin(a) * rr
            s.box(x - 0.3, y, z - 0.3, x + 0.3, y + 0.6, z + 0.3, I("berry"), studs=False)
    return s


def frost_grass(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    for _ in range(9):
        x, z = rng.uniform(-2.6, 2.6), rng.uniform(-2.6, 2.6)
        h = rng.uniform(0.8, 1.8)
        col = I("frost") if rng.random() < 0.6 else I("frost_l")
        s.box(x - 0.2, 0, z - 0.2, x + 0.2, h, z + 0.2, col, studs=False)
        s.box(x - 0.2, h, z - 0.2, x + 0.2, h + 0.3, z + 0.2, I("snow"), studs=False)
        if rng.random() < 0.5:
            s.box(x + 0.2, 0, z - 0.15, x + 0.5, h * 0.7, z + 0.15, col, studs=False)
    return s


def frost_flowers(name, seed, key="ice_l"):
    """Snowdrops: white bells on pale stems, plus a few icy blue ones."""
    rng = random.Random(seed)
    s = Shape(name)
    for i in range(7):
        x, z = rng.uniform(-2.4, 2.4), rng.uniform(-2.4, 2.4)
        h = rng.uniform(1.0, 1.8)
        s.box(x - 0.12, 0, z - 0.12, x + 0.12, h, z + 0.12, I("frost"), studs=False)
        s.box(x - 0.12, h - 0.2, z - 0.12, x + 0.5, h, z + 0.12, I("frost"), studs=False)
        c = I("snow") if i % 3 else I(key)
        s.box(x + 0.2, h - 0.7, z - 0.3, x + 0.8, h - 0.1, z + 0.3, c, studs=False)
        s.box(x - 0.3, 0, z - 0.4, x + 0.3, 0.5, z + 0.4, I("frost_l"), studs=False)    # leaves
    return s


# ------------------------------------------------------------------------------------------------
# things

def snowman(name, seed, scale=1.0):
    s = Shape(name)
    k = scale

    def ball(y0, r):
        n = 4
        for i in range(n):
            y = (i + 0.5) / n * 2 * r - r
            rr = math.sqrt(max(0.0, r * r - y * y))
            disc_y(s, 0, y0 + r + y - r / n, 0, max(0.6, rr + 0.25), 2 * r / n, I("snow") if i % 2 else I("snow_s"), studs=False)

    ball(0, 2.6 * k)
    ball(4.4 * k, 1.9 * k)
    ball(7.6 * k, 1.4 * k)
    hy = 7.6 * k + 1.4 * k
    # coal eyes + buttons, carrot nose, red scarf, stick arms, a dark top hat
    for sx in (-0.5, 0.5):
        s.box(sx * k - 0.2, hy + 0.3 * k, -1.65 * k, sx * k + 0.2, hy + 0.7 * k, -1.4 * k, I("char"), studs=False)
    s.box(-0.25, hy - 0.3 * k, -3.0 * k, 0.25, hy + 0.2 * k, -1.4 * k, I("orange"), studs=False)
    for j in range(3):
        y = 4.4 * k + 1.1 * k + j * 0.9 * k
        s.box(-0.25, y, -2.15 * k, 0.25, y + 0.5, -1.9 * k, I("char"), studs=False)
    disc_y(s, 0, 7.4 * k, 0, 1.7 * k, 0.8 * k, I("red"), studs=False)
    s.box(0.6 * k, 6.4 * k, -1.8 * k, 1.4 * k, 7.6 * k, -1.4 * k, I("red"), studs=False)
    for sx in (-1, 1):
        s.box(min(sx * 1.6, sx * 4.2) * k, 5.6 * k, -0.2, max(sx * 1.6, sx * 4.2) * k, 6.0 * k, 0.2, I("wood_d"), studs=False)
        s.box(sx * 3.6 * k - 0.2, 6.0 * k, -0.2, sx * 3.6 * k + 0.2, 6.9 * k, 0.2, I("wood_d"), studs=False)
    top = 7.6 * k + 2.8 * k
    disc_y(s, 0, top - 0.2, 0, 1.6 * k, 0.4, I("char"), studs=False)
    disc_y(s, 0, top + 0.2, 0, 1.0 * k, 2.0 * k, I("char"))
    disc_y(s, 0, top + 0.4, 0, 1.05 * k, 0.4, I("red"), studs=False)
    return s


def igloo(name, seed, r=6.0):
    s = Shape(name)
    layers = 6
    lh = r / layers
    for i in range(layers):
        rr = r * math.sqrt(max(0.0, 1 - (i / layers) ** 2))
        ring_y(s, 0, i * lh, 0, max(0.8, rr), max(0.0, rr - 1.6), lh, I("snow") if i % 2 == 0 else I("snow_s"), studs=(i == layers - 1))
    disc_y(s, 0, r - lh, 0, 1.4, lh, I("snow"))
    # block seams: thin darker vertical joints staggered per row
    for i in range(layers - 1):
        rr = r * math.sqrt(max(0.0, 1 - ((i + 0.5) / layers) ** 2))
        for j in range(8):
            a = 2 * math.pi * (j + (0.5 if i % 2 else 0)) / 8
            x, z = math.cos(a) * (rr + 0.02), math.sin(a) * (rr + 0.02)
            s.cbox(x, i * lh + lh / 2, z, 0.16, lh * 0.9, 0.5, I("snow_b"), ry=-math.degrees(a), studs=False)
    # entrance tunnel facing -Z with a dark doorway
    s.box(-2.2, 0, -r - 2.6, 2.2, 3.6, -r + 1.0, I("snow"))
    s.box(-1.4, 3.6, -r - 2.6, 1.4, 4.2, -r + 1.0, I("snow_s"))
    s.box(-1.3, 0, -r - 2.7, 1.3, 2.8, -r - 2.6, I("char"), studs=False)
    s.box(-1.6, 2.8, -r - 2.75, 1.6, 3.1, -r - 2.6, I("ice_l"), studs=False)
    return s


def sled(name, seed):
    s = Shape(name)
    for sx in (-1.2, 1.2):
        s.box(sx - 0.2, 0, -3.0, sx + 0.2, 0.3, 3.0, I("red"), studs=False)
        s.box(sx - 0.2, 0.3, -3.6, sx + 0.2, 1.4, -3.0, I("red"), studs=False)          # curled front
        for z in (-2.0, 0.0, 2.0):
            s.box(sx - 0.15, 0.3, z - 0.15, sx + 0.15, 1.0, z + 0.15, I("wood_d"), studs=False)
    for k in range(6):
        z = -2.7 + k * 1.0
        s.box(-1.6, 1.0, z, 1.6, 1.3, z + 0.8, I("wood_l") if k % 2 else I("wood"))
    s.box(-1.4, 1.3, 0.5, 1.4, 2.0, 2.6, I("snow"), studs=False)                          # snow on the back
    return s


def snow_fence(name, seed):
    s = Shape(name)
    for k in range(4):
        x = -4.5 + k * 3
        s.box(x - 0.35, 0, -0.35, x + 0.35, 3.2, 0.35, I("wood"), studs=False)
        s.box(x - 0.45, 3.2, -0.45, x + 0.45, 3.7, 0.45, I("snow"))
    for y in (1.0, 2.3):
        s.box(-5, y, 0.35, 5, y + 0.4, 0.6, I("wood_d"), studs=False)
        s.box(-4.8, y + 0.4, 0.3, 4.8, y + 0.6, 0.65, I("snow"), studs=False)
    disc_y(s, 0, 0, 0, 1.0, 0.2, I("snow_s"), studs=False)
    s.box(-5.5, 0, -1.4, 5.5, 0.8, 1.6, I("snow_s"))                                       # drift along the foot
    return s


def tusks(name, seed):
    """A pair of huge curved mammoth tusks rising from the snow - a natural arch."""
    s = Shape(name)
    for sx in (-1, 1):
        n = 18
        for j in range(n):
            t = j / (n - 1)
            a = math.pi * 0.47 * t
            x = sx * (7 * math.cos(a) - 0.6 * t)
            y = 9.5 * math.sin(a) + max(0.0, t - 0.8) * 4
            z = -math.sin(a) * 1.5 + sx * max(0.0, t - 0.75) * 3
            w = 2.2 - 1.4 * t
            s.cbox(x, y + w / 2, z, w, w, w, I("bone") if j % 3 else I("bone_d"), studs=False)
    disc_y(s, -7, 0, 0, 2.4, 0.8, I("snow"))
    disc_y(s, 7, 0, 0, 2.4, 0.8, I("snow"))
    return s


def bones_snow(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    disc_y(s, 0, 0, 0, 3.4, 0.4, I("snow_s"), studs=False)
    # a long bone, a rib arc and a small skull half in the snow
    s.box(-3.2, 0.4, -0.4, 2.4, 1.1, 0.4, I("bone"), studs=False)
    s.box(-3.6, 0.3, -0.7, -2.6, 1.4, 0.7, I("bone_d"), studs=False)
    s.box(2.0, 0.3, -0.7, 3.0, 1.4, 0.7, I("bone_d"), studs=False)
    for j in range(7):
        a = math.pi * j / 6
        s.cbox(-1 + math.cos(a) * 2.2, 0.4 + math.sin(a) * 2.6, 2.0, 0.6, 0.7, 0.6, I("bone"), studs=False)
    s.box(0.6, 0.4, -2.8, 3.0, 2.0, -1.0, I("bone"))
    s.box(1.0, 1.0, -2.85, 1.6, 1.5, -2.8, I("char"), studs=False)
    s.box(2.0, 1.0, -2.85, 2.6, 1.5, -2.8, I("char"), studs=False)
    s.box(0.6, 2.0, -2.6, 2.6, 2.5, -1.2, I("snow"), studs=False)
    return s


# ------------------------------------------------------------------------------------------------
# heroes / landmarks

def giant_pine(seed):
    s = snowy_pine("IC_GiantPine", seed, trunk_h=6, r=12, tiers=11, step=3.4, trunk_w=3.4)
    rng = random.Random(seed)
    roots(s, 3.4, rng, reach=2, cols=[I("bark"), I("bark_d")])
    disc_y(s, 0, 0, 0, 5, 0.6, I("snow_s"))
    return s


def crystal_big(seed):
    """Crystal Grove centrepiece: a tall cluster of ice crystals on a snowy rock."""
    rng = random.Random(seed)
    s = Shape("IC_Crystal_Big")
    S = [I("stone"), I("stone_d"), I("stone_l")]
    for k, (r, h) in enumerate(((7, 1.2), (5.5, 1.2), (3.8, 1.0))):
        disc_y(s, 0, k * 1.2, 0, r, h, S[k % 3], studs=False)
    disc_y(s, 0, 3.4, 0, 3.0, 0.4, I("snow"))
    specs = [(0, 0, 22, 3.0, 0, 0), (2.6, 1.0, 15, 2.2, 0, -16), (-2.4, 1.6, 13, 2.0, 14, 12),
             (0.8, -2.8, 12, 2.0, -15, -6), (-1.8, -1.8, 9, 1.6, -10, 18), (3.2, -1.8, 8, 1.4, -12, -20),
             (-3.6, 0.0, 7, 1.4, 0, 22), (1.6, 3.2, 9, 1.6, 18, -8)]
    cols = [I("ice"), I("ice_l"), I("ice_d")]
    for i, (x, z, h, w, rx, rz) in enumerate(specs):
        col = cols[i % 3]
        c = Shape("tmp")
        c.box(-w / 2, -1, -w / 2, w / 2, h, w / 2, col, studs=False)
        c.box(-w * 0.34, h, -w * 0.34, w * 0.34, h + w * 0.9, w * 0.34, shade(col, 1.05), studs=False)
        c.box(-w * 0.15, h + w * 0.9, -w * 0.15, w * 0.15, h + w * 1.6, w * 0.15, I("ice_l"), studs=False)
        place_tilted(s, c, (x, 3.4, z), rx=rx, rz=rz)
    # small spikes scattered around the base
    for k in range(7):
        a = 2 * math.pi * k / 7 + 0.3
        x, z = math.cos(a) * 6.2, math.sin(a) * 6.2
        h = rng.uniform(2, 4.5)
        s.box(x - 0.6, 0, z - 0.6, x + 0.6, h, z + 0.6, cols[k % 3], studs=False)
        s.box(x - 0.3, h, z - 0.3, x + 0.3, h + 0.9, z + 0.3, I("ice_l"), studs=False)
    return s


def outpost(seed):
    """Frozen Outpost: a log research hut with a heavy snow roof, icicles, a radio mast and
    ice crystals growing up one corner. The sign/glow are added in Luau."""
    rng = random.Random(seed)
    hut = Shape("IC_Outpost_Hut")
    W, D, H = 14, 10, 7
    # log walls: horizontal courses, ends sticking out at the corners
    for k in range(int(H)):
        y = k
        c = I("wood") if k % 2 == 0 else I("wood_d")
        hut.box(-W / 2, y, -D / 2, W / 2, y + 1, -D / 2 + 1, c, studs=False)
        hut.box(-W / 2, y, D / 2 - 1, W / 2, y + 1, D / 2, c, studs=False)
        hut.box(-W / 2, y, -D / 2, -W / 2 + 1, y + 1, D / 2, c, studs=False)
        hut.box(W / 2 - 1, y, -D / 2, W / 2, y + 1, D / 2, c, studs=False)
        for sx in (-1, 1):
            for sz in (-1, 1):
                hut.box(sx * W / 2 - 0.7, y + 0.1, sz * D / 2 - 0.7, sx * W / 2 + 0.7, y + 0.9, sz * D / 2 + 0.7, I("wood_l"), studs=False)
    hut.box(-W / 2 + 1, 0, -D / 2 + 1, W / 2 - 1, 0.4, D / 2 - 1, I("wood_d"), studs=False)
    # door (front, -Z) and windows with warm light
    hut.box(-1.4, 0, -D / 2 - 0.15, 1.4, 4.6, -D / 2, I("bark_d"), studs=False)
    hut.box(-1.7, 4.6, -D / 2 - 0.25, 1.7, 5.0, -D / 2, I("wood_l"), studs=False)
    for x in (-4.5, 4.5):
        hut.box(x - 1.2, 2.4, -D / 2 - 0.12, x + 1.2, 4.4, -D / 2, I("lamp"), studs=False)
        hut.box(x - 1.4, 2.2, -D / 2 - 0.25, x + 1.4, 2.4, -D / 2, I("wood_l"), studs=False)
        hut.box(x - 0.1, 2.4, -D / 2 - 0.18, x + 0.1, 4.4, -D / 2, I("wood_d"), studs=False)
    # gable roof along X: stepped dark plank courses, a thick snow layer on top, icicles under the eaves
    roof = Shape("IC_Outpost_Roof")
    steps = 6
    for k in range(steps):
        z0 = -D / 2 - 1.5 + k * ((D / 2 + 1.5) / steps)
        y = H + k * 1.1
        # each course: a thin dark eave line under a thick snow course (reads as a snow roof)
        roof.box(-W / 2 - 1, y, z0, W / 2 + 1, y + 0.3, -z0, I("bark_d"), studs=False)
        roof.box(-W / 2 - 1.2, y + 0.3, z0 - 0.2, W / 2 + 1.2, y + 1.1, -z0 + 0.2, I("snow") if k % 2 == 0 else I("snow_s"), studs=False)
        # gable boards on both ends
        for sx in (-1, 1):
            roof.box(sx * (W / 2 + 1.2) - 0.15, y, z0, sx * (W / 2 + 1.2) + 0.15, y + 1.1, -z0, I("bark"), studs=False)
    roof.box(-W / 2 - 1.2, H + steps * 1.1, -1.0, W / 2 + 1.2, H + steps * 1.1 + 0.8, 1.0, I("snow"))
    for sz in (-1, 1):
        zz = sz * (D / 2 + 1.5)
        for k in range(14):
            x = -W / 2 - 0.5 + k * (W + 1) / 13
            L = rng.uniform(0.6, 2.2)
            roof.box(x - 0.18, H - L, zz - 0.18, x + 0.18, H, zz + 0.18, I("ice_l"), studs=False)
    # chimney (stone, snow cap) and radio mast
    roof.box(3.5, H + 2, 1.5, 5.5, H + 9, 3.5, I("stone"), studs=False)
    roof.box(3.3, H + 9, 1.3, 5.7, H + 9.6, 3.7, I("snow"))
    roof.box(-5.4, H + 2, 1.0, -5.0, H + 16, 1.4, I("grey") if "grey" in IC else I("stone_l"), studs=False)
    for y in (H + 10, H + 13):
        roof.box(-6.6, y, 1.1, -3.8, y + 0.25, 1.3, I("stone_l"), studs=False)
    roof.box(-5.5, H + 16, 0.9, -4.9, H + 16.6, 1.5, I("red"), studs=False)
    # ice growing up one corner + crates and a snow drift against the side
    ice = Shape("IC_Outpost_Ice")
    for (x, z, h, w, rz) in ((W / 2 + 0.5, D / 2 + 0.5, 11, 2.6, -10), (W / 2 + 2.2, D / 2 - 1.5, 7, 2.0, -22),
                             (W / 2 - 1.5, D / 2 + 2.2, 6, 1.8, 8), (W / 2 + 2.6, D / 2 + 2.4, 4, 1.4, -30)):
        ice.cbox(x, h / 2, z, w, h, w, I("ice"), rz=rz, studs=False)
        ice.cbox(x + math.sin(math.radians(-rz)) * h / 2, h, z, w * 0.6, 1.4, w * 0.6, I("ice_l"), rz=rz, studs=False)
    for (x, z, sz) in ((-W / 2 - 2.2, -D / 2 - 1.2, 2.4), (-W / 2 - 2.0, -D / 2 + 1.6, 2.0), (-W / 2 - 2.2, -D / 2 - 1.0, 1.6)):
        y0 = 0 if sz > 1.8 else 2.4
        ice.box(x - sz / 2, y0, z - sz / 2, x + sz / 2, y0 + sz, z + sz / 2, I("wood"), studs=False)
        ice.box(x - sz / 2 - 0.05, y0 + sz * 0.4, z - sz / 2 - 0.05, x + sz / 2 + 0.05, y0 + sz * 0.55, z + sz / 2 + 0.05, I("wood_d"), studs=False)
        ice.box(x - sz / 2 + 0.1, y0 + sz, z - sz / 2 + 0.1, x + sz / 2 - 0.1, y0 + sz + 0.4, z + sz / 2 - 0.1, I("snow"), studs=False)
    for k, (f, hh) in enumerate(((1.0, 1.0), (0.7, 1.0), (0.4, 1.0))):
        ice.box(-W / 2 - 1.5 * f - 1, k, D / 2 - 6 * f, -W / 2, k + hh, D / 2 + 1 + 2 * f, I("snow") if k else I("snow_s"), studs=(k == 2))
    return [hut, roof, ice]


def mammoth(seed):
    """Mammoth Graveyard: a giant mammoth skeleton half-buried in snow - domed skull, huge
    curling tusks, a sloping spine, rib arcs and pillar legs, drifts heaped against it."""
    rng = random.Random(seed)
    B = [I("bone"), I("bone_d")]
    sk = Shape("IC_Mammoth")

    def spine_y(z):
        # high shoulders at z ~ -8, sloping back toward the low hips and a short tail
        if z < -8:
            return 17 - (-8 - z) * 0.45
        return 17 - (z + 8) * 0.28

    z, i = -14.0, 0
    while z < 18:
        y = spine_y(z)
        w = 1.6 + 1.2 * max(0.0, 1 - abs(z + 6) / 20)
        sk.cbox(0, y, z, w, w * 0.9, 2.05, B[i % 2], studs=False)
        if z < 8:
            sk.cbox(0, y + w * 0.45 + 0.8 + max(0.0, (-z - 2) * 0.12), z, 0.6, 1.6 + max(0.0, (-z - 2) * 0.25), 0.9, B[0], studs=False)
        z += 2.0
        i += 1
    # skull: a high domed head at the front, eye holes, tusks curling out and up
    hy = spine_y(-14) + 1
    sk.box(-3.2, hy - 6, -21, 3.2, hy + 2, -14, B[0], studs=False)
    sk.box(-2.6, hy + 2, -20, 2.6, hy + 3.4, -15, B[0], studs=False)
    sk.box(-2.0, hy - 9, -21.5, 2.0, hy - 6, -18, B[1], studs=False)                 # trunk root
    for sx in (-1, 1):
        sk.box(sx * 3.2 - (0.15 if sx < 0 else 0), hy - 2.6, -19, sx * 3.2 + (0.15 if sx > 0 else 0), hy - 0.8, -17, I("char"), studs=False)
        n = 18
        for j in range(n):
            t = j / (n - 1)
            a = math.pi * 1.15 * t
            x = sx * (2.6 + 3.0 * math.sin(a * 0.6))
            y = hy - 6 - math.sin(a) * 4 + t * 7
            zz = -21 - math.sin(min(a, math.pi / 2)) * 7 + max(0.0, a - math.pi / 2) * 2.4
            w = 1.9 - 1.1 * t
            sk.cbox(x, y, zz, w, w, w, B[j % 2] if j > 2 else B[0], studs=False)
    # ribs
    for k in range(8):
        z = -8 + k * 2.4
        top_y = spine_y(z) - 0.8
        depth = 9.5 - abs(k - 3) * 0.7
        width = 6.0 - abs(k - 3) * 0.25
        for sx in (-1, 1):
            n = 12
            for j in range(n + 1):
                a = math.pi * 0.5 * (1 - j / n) - math.pi * 0.5 * (j / n) * 0.5
                x = sx * width * math.cos(a) * (0.35 + 0.65 * min(1, j / 4))
                y = top_y - depth * (1 - math.sin(a)) * 0.5 - (j / n) * depth * 0.5
                if y > 1.2:
                    sk.cbox(x, y, z, 1.0, 1.2, 0.9, B[(k + j // 4) % 2], studs=False)
    # pillar legs (front pair under the shoulders, back pair under the hips)
    for (z, sx) in ((-8, -1), (-8, 1), (12, -1), (12, 1)):
        x = sx * 4.6
        hip = spine_y(z) - 1
        sk.cbox(x, hip * 0.72, z, 2.6, hip * 0.56, 2.6, B[0], studs=False)
        sk.cbox(x, hip * 0.44, z, 3.0, 1.8, 3.0, B[1], studs=False)
        sk.cbox(x, hip * 0.22, z, 2.2, hip * 0.44, 2.2, B[0], studs=False)
    # snow: drifts heaped against the feet and in the belly, the skeleton half buried
    for (x, z, L, W) in ((-5, -8, 8, 6), (5, -8, 8, 6), (-5, 12, 8, 6), (5, 12, 8, 6), (0, 3, 10, 16), (0, -19, 9, 8)):
        for k, f in enumerate((1.0, 0.7, 0.4)):
            sk.box(x - L / 2 * f, k * 0.9, z - W / 2 * f, x + L / 2 * f, k * 0.9 + 0.9, z + W / 2 * f, I("snow") if k else I("snow_s"), studs=(k == 2))
    for k in range(6):
        x, z = rng.uniform(-12, 12), rng.uniform(-20, 20)
        if abs(x) < 7:
            x = 9 if x >= 0 else -9
        sk.box(x - 0.8, 0, z - 0.4, x + 0.8, 0.8, z + 0.4, I("bone_d"), studs=False)
    return sk


def build_ice_kit():
    col = get_collection("PH_Kit_Ice")
    shapes = [
        snowy_pine("IC_Pine_A", 1, trunk_h=3, r=5, tiers=6, step=2.6),
        snowy_pine("IC_Pine_B", 2, trunk_h=4, r=6.5, tiers=7, step=2.8, trunk_w=2),
        snowy_pine("IC_Pine_C", 3, trunk_h=2, r=3.5, tiers=4, step=2.4, trunk_w=1.2),
        dead_tree("IC_DeadTree", 4, h=11),
        birch("IC_Birch_A", 5, h=12),
        birch("IC_Birch_B", 6, h=9),
        snow_rock("IC_Rock_A", 7, 6, 4, 5),
        snow_rock("IC_Rock_B", 8, 9, 6, 7),
        snow_rock("IC_Rock_C", 9, 3.5, 2.5, 3),
        ice_chunk("IC_IceRock", 10),
        ice_spikes("IC_Spikes_A", 11, n=6, hmax=8),
        ice_spikes("IC_Spikes_B", 12, n=4, hmax=5),
        snow_drift("IC_Drift_A", 13, 10, 6),
        snow_drift("IC_Drift_B", 14, 7, 4),
        snow_lumps("IC_Lumps", 15),
        frozen_log("IC_Log", 16),
        snowy_bush("IC_Bush_A", 17, 2.6, True),
        snowy_bush("IC_Bush_B", 18, 1.8, False),
        frost_grass("IC_Grass", 19),
        frost_flowers("IC_Flowers_A", 20, "ice_l"),
        frost_flowers("IC_Flowers_B", 21, "ice"),
        snowman("IC_Snowman", 22),
        igloo("IC_Igloo", 23),
        sled("IC_Sled", 24),
        snow_fence("IC_Fence", 25),
        tusks("IC_Tusks", 26),
        bones_snow("IC_Bones", 27),
        giant_pine(28),
        crystal_big(29),
    ] + outpost(30) + [mammoth(31)]
    objs, report = [], {}
    for i, sh in enumerate(shapes):
        obj, tris = build_object(sh, col)
        obj.location.x = (i % 8) * 34
        obj.location.y = -1000 - (i // 8) * 44
        objs.append(obj)
        report[sh.name] = tris
    return objs, report
