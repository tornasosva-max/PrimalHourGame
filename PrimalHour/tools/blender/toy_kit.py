"""Toy Box prop kit (biome key Redstone). Run in Blender after voxel_kit.py, kit_shapes.py,
fernwood_kit.py:
    objs, report = build_toy_kit()
A playroom: wooden toy trees, ABC blocks, building bricks, crayons, dominoes, a castle, a train,
a tin rocket. Toy colours are MUTED (owner: calm palettes) - the same four toy colours
(red, blue, yellow, green) plus beech wood, white and charcoal everywhere.
"""
import random, math

TY = {
    "red": rgb(204, 88, 82), "blue": rgb(86, 130, 188), "yellow": rgb(234, 198, 88), "green": rgb(102, 166, 110),
    "wood": rgb(224, 192, 142), "wood_d": rgb(196, 160, 112), "wood_l": rgb(238, 212, 168),
    "white": rgb(246, 244, 238), "grey": rgb(156, 160, 166), "char": rgb(58, 62, 70),
    "skin": rgb(242, 212, 172), "brown": rgb(150, 104, 70), "brown_l": rgb(186, 140, 98),
    "orange": rgb(230, 146, 76), "brass": rgb(214, 172, 82), "glass": rgb(150, 196, 226),
}
TOYS = ["red", "blue", "yellow", "green"]


def T(k):
    return TY[k]


# ------------------------------------------------------------------------------------------------
# trees (wooden toy trees on round stands)

def toy_tree_ball(name, seed, h=6, r=3.4, col="green"):
    s = Shape(name)
    disc_y(s, 0, 0, 0, 1.8, 0.6, T("wood_d"))
    s.box(-0.6, 0.6, -0.6, 0.6, h, 0.6, T("wood"), studs=False)
    G = T(col)
    # voxel ball: lower half (inverted dome) + upper dome
    n = 4
    for i in range(n):
        rr = r * math.sqrt(max(0.0, 1 - ((n - i - 0.5) / n) ** 2))
        disc_y(s, 0, h + i * r / n, 0, max(0.8, rr), r / n, shade(G, 0.92), studs=False)
    dome(s, 0, h + r, 0, r, G, layers=4, cols=[G, G, shade(G, 1.06), shade(G, 1.1)])
    return s


def toy_tree_cone(name, seed, h=2.5, r=3.6, tiers=4, col="green"):
    s = Shape(name)
    disc_y(s, 0, 0, 0, 1.8, 0.6, T("wood_d"))
    s.box(-0.6, 0.6, -0.6, 0.6, h + 1, 0.6, T("wood"), studs=False)
    G = T(col)
    y = h
    for k in range(tiers):
        rr = r * (1 - k / (tiers + 0.6))
        cone_y(s, 0, y, 0, rr, rr * 0.55, 2.2, G if k % 2 == 0 else shade(G, 1.08), steps=2)
        y += 1.8
    s.box(-0.4, y + 0.4, -0.4, 0.4, y + 1.2, 0.4, T("yellow"), studs=False)
    return s


def toy_tree_topiary(name, seed):
    s = Shape(name)
    disc_y(s, 0, 0, 0, 2.0, 0.8, T("red"))
    s.box(-0.5, 0.8, -0.5, 0.5, 11, 0.5, T("wood"), studs=False)
    G = T("green")
    for (y, r) in ((3.2, 2.2), (6.6, 1.9), (9.6, 1.5)):
        dome(s, 0, y, 0, r, shade(G, 0.94), layers=2)
        for i in range(2):
            rr = r * math.sqrt(max(0.0, 1 - ((2 - i - 0.5) / 2) ** 2))
            disc_y(s, 0, y - r + i * r / 2, 0, max(0.7, rr), r / 2, shade(G, 0.88), studs=False)
    return s


# ------------------------------------------------------------------------------------------------
# blocks, bricks and toys

def abc_block(sub, x, y, z, size, face_col, seed, ry=0.0):
    """One wooden ABC block (beech cube, coloured inset panel + simple raised letter on each side)."""
    b = Shape("tmp")
    h = size / 2
    b.box(-h, 0, -h, h, size, h, T("wood"))
    rng = random.Random(seed)
    p = h * 0.78
    for nx, nz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        col = T(face_col)
        if nx:
            x0 = h if nx > 0 else -h - 0.08
            b.box(x0, size / 2 - p, -p, x0 + 0.08, size / 2 + p, p, col, studs=False)
            b.box(x0 + (0.08 if nx > 0 else -0.08), size / 2 - p * 0.6, -0.15, x0 + (0.16 if nx > 0 else 0.0), size / 2 + p * 0.6, 0.15, T("white"), studs=False)
            b.box(x0 + (0.08 if nx > 0 else -0.08), size / 2 + p * 0.45, -p * 0.5, x0 + (0.16 if nx > 0 else 0.0), size / 2 + p * 0.6, p * 0.5, T("white"), studs=False)
        else:
            z0 = h if nz > 0 else -h - 0.08
            b.box(-p, size / 2 - p, z0, p, size / 2 + p, z0 + 0.08, col, studs=False)
            b.box(-p * 0.5, size / 2 - p * 0.6, z0 + (0.08 if nz > 0 else -0.08), -p * 0.2, size / 2 + p * 0.6, z0 + (0.16 if nz > 0 else 0.0), T("white"), studs=False)
            b.box(p * 0.2, size / 2 - p * 0.6, z0 + (0.08 if nz > 0 else -0.08), p * 0.5, size / 2 + p * 0.6, z0 + (0.16 if nz > 0 else 0.0), T("white"), studs=False)
            b.box(-p * 0.5, size / 2 - 0.15, z0 + (0.08 if nz > 0 else -0.08), p * 0.5, size / 2 + 0.15, z0 + (0.16 if nz > 0 else 0.0), T("white"), studs=False)
    sub.extend(b, (x, y, z), ry)


def abc_stack(name, seed, layout):
    s = Shape(name)
    for i, (x, y, z, ry) in enumerate(layout):
        abc_block(s, x, y, z, 3, TOYS[(i + seed) % 4], seed * 10 + i, ry)
    return s


def brick(sub, x, y, z, w, d, col, ry=0.0, h=1.2):
    b = Shape("tmp")
    b.box(-w / 2, 0, -d / 2, w / 2, h, d / 2, col)
    sub.extend(b, (x, y, z), ry)


def brick_pile(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    brick(s, 0, 0, 0, 4, 2, T(TOYS[seed % 4]))
    brick(s, 1, 1.2, 0, 4, 2, T(TOYS[(seed + 1) % 4]))
    brick(s, -1, 1.2, 0, 2, 2, T(TOYS[(seed + 2) % 4]))
    brick(s, 3, 0, 2, 2, 4, T(TOYS[(seed + 3) % 4]))
    brick(s, -2.5, 0, 2.5, 2, 2, T(TOYS[(seed + 1) % 4]))
    brick(s, 0, 2.4, 0, 2, 2, T(TOYS[(seed + 2) % 4]))
    return s


def spinning_top(name, seed):
    s = Shape(name)
    cone_y(s, 0, 0, 0, 0.4, 3.0, 2.6, T("red"), steps=4, studs=False, cols=[T("red"), T("white")])
    disc_y(s, 0, 2.6, 0, 3.1, 0.6, T("yellow"), studs=False)
    cone_y(s, 0, 3.2, 0, 2.8, 1.0, 1.6, T("red"), steps=2, studs=False)
    s.box(-0.35, 4.8, -0.35, 0.35, 6.4, 0.35, T("wood"), studs=False)
    s.box(-0.6, 6.4, -0.6, 0.6, 6.9, 0.6, T("red"), studs=False)
    return s


def soldier(name, seed, coat="red"):
    s = Shape(name)
    C = T(coat)
    # stand, boots, white trousers, coat, belt, head, tall hat
    s.box(-1.4, 0, -1.4, 1.4, 0.5, 1.4, T("green"))
    for sx in (-0.5, 0.5):
        s.box(sx - 0.45, 0.5, -0.5, sx + 0.45, 1.6, 0.5, T("char"), studs=False)
        s.box(sx - 0.45, 1.6, -0.45, sx + 0.45, 3.4, 0.45, T("white"), studs=False)
    s.box(-1.0, 3.4, -0.65, 1.0, 5.6, 0.65, C, studs=False)
    s.box(-1.05, 3.7, -0.7, 1.05, 4.0, 0.7, T("white"), studs=False)        # belt
    s.box(-0.25, 4.0, -0.75, 0.25, 5.6, -0.65, T("brass"), studs=False)     # buttons line
    for sx in (-1, 1):
        s.box(min(sx * 1.0, sx * 1.6), 3.6, -0.4, max(sx * 1.0, sx * 1.6), 5.5, 0.4, C, studs=False)          # arms
        s.box(min(sx * 1.0, sx * 1.6), 3.2, -0.35, max(sx * 1.0, sx * 1.6), 3.6, 0.35, T("skin"), studs=False)  # hands
        s.box(min(sx * 1.0, sx * 1.6), 5.2, -0.45, max(sx * 1.0, sx * 1.6), 5.7, 0.45, T("brass"), studs=False)   # epaulettes
    s.box(-0.75, 5.6, -0.7, 0.75, 7.0, 0.7, T("skin"), studs=False)
    for sx in (-0.3, 0.3):
        s.box(sx - 0.12, 6.4, -0.75, sx + 0.12, 6.7, -0.7, T("char"), studs=False)
    s.box(-0.35, 5.9, -0.78, 0.35, 6.05, -0.7, T("red"), studs=False)       # cheeks/mouth
    s.box(-0.85, 6.9, -0.8, 0.85, 9.0, 0.8, T("char"))                       # bearskin hat
    s.box(-0.9, 6.9, -0.85, 0.9, 7.2, 0.85, T("brass"), studs=False)
    # a wooden rifle on the shoulder
    s.box(1.65, 3.0, -0.15, 1.95, 7.6, 0.15, T("brown"), studs=False)
    return s


def toy_car(name, seed, col="blue"):
    s = Shape(name)
    C = T(col)
    s.box(-1.8, 0.9, -3.4, 1.8, 2.4, 3.4, C)
    s.box(-1.6, 2.4, -1.6, 1.6, 3.8, 1.8, C)
    s.box(-1.65, 2.6, -1.4, 1.65, 3.5, 1.6, T("glass"), studs=False)
    s.box(-1.5, 2.6, -1.65, 1.5, 3.5, -1.55, T("glass"), studs=False)
    s.box(-1.5, 2.6, 1.75, 1.5, 3.5, 1.85, T("glass"), studs=False)
    s.box(-1.2, 1.4, -3.5, 1.2, 1.9, -3.4, T("white"), studs=False)         # grille
    for sx in (-1.3, 1.3):
        s.box(sx - 0.3, 1.9, -3.5, sx + 0.3, 2.3, -3.4, T("yellow"), studs=False)   # headlights
    for (x, z) in ((-1.9, -2.2), (1.9, -2.2), (-1.9, 2.2), (1.9, 2.2)):
        disc_x(s, x, 0.9, z, 1.0, 0.9, T("char"))
        disc_x(s, x + (0.1 if x > 0 else -0.1), 0.9, z, 0.45, 0.9, T("grey"))
    return s


def rubber_duck(name, seed):
    s = Shape(name)
    Y = T("yellow")
    disc_y(s, 0, 0, 0.3, 2.4, 1.0, shade(Y, 0.92), studs=False)
    disc_y(s, 0, 1.0, 0.3, 2.6, 1.4, Y, studs=False)
    disc_y(s, 0, 2.4, 0.6, 2.0, 0.8, Y)
    s.box(-0.6, 2.6, 2.0, 0.6, 3.6, 3.0, Y)                                  # tail
    s.box(-1.4, 3.0, -1.8, 1.4, 5.6, 0.8, Y)                                 # head
    s.box(-0.9, 3.6, -2.8, 0.9, 4.3, -1.8, T("orange"), studs=False)         # beak
    for sx in (-1, 1):
        s.box(sx * 1.4 - (0.1 if sx < 0 else 0), 4.4, -1.2, sx * 1.4 + (0.1 if sx > 0 else 0), 5.0, -0.6, T("char"), studs=False)
        s.box(sx * 2.4 - 0.4, 1.6, -0.6, sx * 2.4 + 0.4, 2.8, 1.4, shade(Y, 0.95), studs=False)   # wings
    return s


def stack_rings(name, seed):
    s = Shape(name)
    disc_y(s, 0, 0, 0, 2.6, 0.8, T("wood"))
    s.box(-0.4, 0.8, -0.4, 0.4, 7.4, 0.4, T("wood_l"), studs=False)
    y = 0.8
    for i, (r, key) in enumerate(((2.4, "red"), (2.0, "orange"), (1.7, "yellow"), (1.4, "green"), (1.1, "blue"))):
        ring_y(s, 0, y, 0, r, 0.5, 1.1, T(key), studs=False)
        y += 1.1
    dome(s, 0, y, 0, 1.1, T("red"), layers=2)
    return s


def crayon(name, seed, col, standing=True, L=12):
    s = Shape(name)
    C = T(col)
    if standing:
        disc_y(s, 0, 0, 0, 1.3, L * 0.7, C, studs=False)
        disc_y(s, 0, L * 0.12, 0, 1.4, L * 0.5, T("white"), studs=False)      # paper label
        disc_y(s, 0, L * 0.15, 0, 1.45, 0.4, C, studs=False)
        disc_y(s, 0, L * 0.58, 0, 1.45, 0.4, C, studs=False)
        cone_y(s, 0, L * 0.7, 0, 1.3, 0.3, L * 0.3, C, steps=4, studs=False)
    else:
        # lying on its side along X (rows along Y-Z)
        for k in range(-1, 1):
            pass
        s.box(-L / 2, 0, -1.2, L * 0.3, 2.4, 1.2, C, studs=False)
        s.box(-L * 0.38, 0, -1.3, L * 0.18, 2.5, 1.3, T("white"), studs=False)
        s.box(L * 0.3, 0.3, -0.9, L * 0.4, 2.1, 0.9, C, studs=False)
        s.box(L * 0.4, 0.6, -0.6, L * 0.48, 1.8, 0.6, C, studs=False)
        s.box(L * 0.48, 0.9, -0.3, L * 0.52, 1.5, 0.3, C, studs=False)
    return s


def dice(name, seed, size=4):
    s = Shape(name)
    h = size / 2
    s.box(-h, 0, -h, h, size, h, T("white"))
    pip = size * 0.13
    K = T("char")
    pats = {1: [(0, 0)], 2: [(-1, -1), (1, 1)], 3: [(-1, -1), (0, 0), (1, 1)], 4: [(-1, -1), (1, 1), (-1, 1), (1, -1)],
            5: [(-1, -1), (1, 1), (-1, 1), (1, -1), (0, 0)], 6: [(-1, -1), (-1, 0), (-1, 1), (1, -1), (1, 0), (1, 1)]}
    o = size * 0.27
    for face, n in (("+x", 3), ("-x", 4), ("+z", 2), ("-z", 5)):
        for (a, b) in pats[n]:
            if face[1] == "x":
                x0 = h if face[0] == "+" else -h - 0.06
                s.box(x0, h + a * o - pip, b * o - pip, x0 + 0.06, h + a * o + pip, b * o + pip, K, studs=False)
            else:
                z0 = h if face[0] == "+" else -h - 0.06
                s.box(a * o - pip, h + b * o - pip, z0, a * o + pip, h + b * o + pip, z0 + 0.06, K, studs=False)
    return s


def domino(name, seed):
    s = Shape(name)
    s.box(-1.25, 0, -0.5, 1.25, 5, 0.5, T("char"), studs=False)
    s.box(-1.0, 2.45, -0.56, 1.0, 2.55, 0.56, T("white"), studs=False)
    rng = random.Random(seed)
    for half in (0, 1):
        n = rng.randint(1, 4)
        for k in range(n):
            x = -0.6 + (k % 2) * 1.2
            y = 0.8 + half * 2.5 + (k // 2) * 0.9
            for zf in (-0.56, 0.5):
                s.box(x - 0.2, y - 0.2, zf, x + 0.2, y + 0.2, zf + 0.06, T("white"), studs=False)
    return s


def robot(name, seed):
    s = Shape(name)
    G, Gd = T("grey"), shade(T("grey"), 0.85)
    for sx in (-0.7, 0.7):
        s.box(sx - 0.5, 0, -0.8, sx + 0.5, 0.7, 0.8, T("char"))
        s.box(sx - 0.4, 0.7, -0.4, sx + 0.4, 2.2, 0.4, Gd, studs=False)
    s.box(-1.5, 2.2, -1.0, 1.5, 5.4, 1.0, G, studs=False)
    s.box(-1.0, 3.4, -1.05, 1.0, 4.8, -1.0, T("blue"), studs=False)            # chest panel
    for k, key in enumerate(("red", "yellow", "green")):
        s.box(-0.7 + k * 0.6, 3.7, -1.1, -0.4 + k * 0.6, 4.0, -1.05, T(key), studs=False)
    for sx in (-1, 1):
        s.box(min(sx * 1.5, sx * 2.2), 3.0, -0.35, max(sx * 1.5, sx * 2.2), 5.2, 0.35, Gd, studs=False)
        s.box(min(sx * 1.5, sx * 2.3), 2.4, -0.55, max(sx * 1.5, sx * 2.3), 3.0, 0.55, T("red"), studs=False)   # claw hands
    s.box(-1.1, 5.4, -0.9, 1.1, 7.2, 0.9, G)
    for sx in (-0.5, 0.5):
        s.box(sx - 0.3, 6.1, -0.95, sx + 0.3, 6.7, -0.9, T("yellow"), studs=False)
    s.box(-0.6, 5.7, -0.95, 0.6, 5.9, -0.9, T("char"), studs=False)
    s.box(-0.08, 7.2, -0.08, 0.08, 8.2, 0.08, T("char"), studs=False)
    s.box(-0.3, 8.2, -0.3, 0.3, 8.6, 0.3, T("red"), studs=False)
    # the wind-up key on its back
    s.box(-0.15, 3.8, 1.0, 0.15, 4.2, 1.8, T("brass"), studs=False)
    s.box(-1.0, 3.4, 1.8, 1.0, 4.6, 2.1, T("brass"), studs=False)
    return s


def teddy(name, seed):
    s = Shape(name)
    B, Bl = T("brown_l"), T("wood_l")
    s.box(-1.8, 0, -1.3, 1.8, 3.2, 1.5, B)                                    # body (sitting)
    s.box(-1.2, 0.4, -1.35, 1.2, 2.6, -1.3, Bl, studs=False)                  # tummy
    for sx in (-1, 1):
        s.box(sx * 1.0 - 0.8, 0, -3.2, sx * 1.0 + 0.8, 1.4, -1.0, B, studs=False)   # legs forward
        s.box(sx * 1.0 - 0.6, 0.1, -3.3, sx * 1.0 + 0.6, 1.2, -3.2, Bl, studs=False)  # paw pads
        s.box(min(sx * 1.8, sx * 2.6), 1.0, -0.8, max(sx * 1.8, sx * 2.6), 3.0, 0.4, B, studs=False)   # arms
    s.box(-1.6, 3.2, -1.3, 1.6, 6.0, 1.3, B)                                  # head
    s.box(-0.8, 3.6, -1.9, 0.8, 4.8, -1.3, Bl, studs=False)                   # muzzle
    s.box(-0.3, 4.4, -2.0, 0.3, 4.8, -1.9, T("char"), studs=False)
    for sx in (-0.7, 0.7):
        s.box(sx - 0.2, 5.0, -1.35, sx + 0.2, 5.4, -1.3, T("char"), studs=False)
        s.box(sx * 1.6 - 0.6, 5.8, -0.4, sx * 1.6 + 0.6, 6.8, 0.4, B)          # ears
    s.box(-1.0, 3.0, -1.45, 1.0, 3.5, -1.3, T("red"), studs=False)            # bow tie
    return s


def ball(name, seed, r=2.2):
    s = Shape(name)
    cols = [T("white"), T("red"), T("white"), T("blue")]
    n = 5
    for i in range(n):
        y = (i + 0.5) / n * 2 * r - r
        rr = math.sqrt(max(0.0, r * r - y * y))
        disc_y(s, 0, r + y - r / n, 0, max(0.6, rr + 0.25), 2 * r / n, cols[i % 4], studs=False)
    return s


def picket_fence(name, seed):
    s = Shape(name)
    for k in range(5):
        x = -4 + k * 2
        s.box(x - 0.35, 0, -0.2, x + 0.35, 2.8, 0.2, T("white"), studs=False)
        s.box(x - 0.2, 2.8, -0.2, x + 0.2, 3.2, 0.2, T("white"), studs=False)
    for y in (0.8, 2.0):
        s.box(-4.5, y, 0.2, 4.5, y + 0.4, 0.45, T("white"), studs=False)
    return s


def brick_flowers(name, seed, keys):
    rng = random.Random(seed)
    s = Shape(name)
    for i in range(5):
        x, z = rng.uniform(-2.3, 2.3), rng.uniform(-2.3, 2.3)
        h = rng.choice((1.2, 1.6, 2.0))
        s.box(x - 0.15, 0, z - 0.15, x + 0.15, h, z + 0.15, T("green"), studs=False)
        s.box(x - 1.0, h, z - 1.0, x + 1.0, h + 0.4, z + 1.0, T(keys[i % len(keys)]))   # 2x2 plate, studded
        s.box(x - 0.5, h * 0.5, z - 0.1, x + 0.1, h * 0.5 + 0.3, z + 0.5, T("green"), studs=False)
    return s


def toy_bits(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    for i in range(7):
        x, z = rng.uniform(-2.6, 2.6), rng.uniform(-2.6, 2.6)
        col = T(TOYS[rng.randrange(4)])
        if rng.random() < 0.5:
            brick(s, x, 0, z, 1, 1, col, ry=rng.choice((0, 90)), h=1.2)
        else:
            brick(s, x, 0, z, 2, 1, col, ry=rng.choice((0, 90)), h=0.4)
    return s


def puzzle_piece(name, seed, col):
    s = Shape(name)
    C = T(col)
    s.box(-2.5, 0, -2.5, 2.5, 0.6, 2.5, C)
    s.box(2.5, 0, -0.8, 3.7, 0.6, 0.8, C)          # knobs
    s.box(-0.8, 0, 2.5, 0.8, 0.6, 3.7, C)
    s.box(-2.5, 0.02, -0.7, -1.7, 0.62, 0.7, shade(C, 0.8), studs=False)  # sockets (darker dents)
    s.box(-0.7, 0.02, -2.5, 0.7, 0.62, -1.7, shade(C, 0.8), studs=False)
    return s


def rocking_horse(name, seed):
    s = Shape(name)
    W, Wd = T("wood"), T("wood_d")
    # rockers: a shallow stepped arc each side
    for sz in (-1, 1):
        for k in range(9):
            x = -4 + k
            y = 0.35 * ((x / 4) ** 2) * 4
            s.box(x - 0.5, y, sz * 1.0 - 0.25, x + 0.5, y + 0.5, sz * 1.0 + 0.25, Wd, studs=False)
    for x in (-2.5, 2.5):
        for sz in (-1, 1):
            s.box(x - 0.3, 0.5, sz * 1.0 - 0.25, x + 0.3, 3.0, sz * 1.0 + 0.25, W, studs=False)
    s.box(-3.2, 3.0, -1.0, 3.0, 5.0, 1.0, W)                                   # body
    s.box(-1.2, 5.0, -1.05, 0.8, 5.4, 1.05, T("red"), studs=False)              # saddle
    s.box(2.6, 4.6, -0.7, 3.8, 7.6, 0.7, W, studs=False)                        # neck
    s.box(3.0, 6.6, -0.75, 5.4, 8.0, 0.75, W, studs=False)                      # head
    s.box(2.2, 5.4, -0.2, 2.8, 8.2, 0.2, T("brown"), studs=False)               # mane
    s.box(4.1, 7.4, -0.8, 4.5, 7.8, 0.8, T("char"), studs=False)                # eyes
    s.box(-3.8, 3.6, -0.2, -3.2, 5.2, 0.2, T("brown"), studs=False)             # tail
    return s


# ------------------------------------------------------------------------------------------------
# heroes / landmarks

def castle():
    keep = Shape("TY_Castle_Keep")
    towers = Shape("TY_Castle_Towers")
    BL = [T("blue"), shade(T("blue"), 0.9)]
    # keep: brick courses in two blues, 18 x 16 x 18, battlements, gate
    for k in range(9):
        y0 = k * 2
        keep.box(-9, y0, -8, 9, y0 + 2, 8, BL[k % 2], studs=False)
    for x in range(-9, 9, 2):
        for z in (-8, 7):
            keep.box(x, 18, z, x + 1, 19.4, z + 1, T("yellow"))
    for z in range(-8, 8, 2):
        for x in (-9, 8):
            keep.box(x, 18, z, x + 1, 19.4, z + 1, T("yellow"))
    keep.box(-9, 17.6, -8, 9, 18, 8, T("yellow"), studs=False)
    keep.box(-8, 17.5, -7, 8, 17.7, 7, BL[0])
    # gate: a dark arch with a wooden door and a portcullis frame
    keep.box(-3, 0, -8.15, 3, 7, -8.0, T("char"), studs=False)
    keep.box(-2, 7, -8.15, 2, 8, -8.0, T("char"), studs=False)
    keep.box(-2.6, 0, -8.25, 2.6, 6.4, -8.15, T("wood_d"), studs=False)
    for x in (-1.6, 0, 1.6):
        keep.box(x - 0.1, 0, -8.3, x + 0.1, 6.4, -8.25, T("brown"), studs=False)
    keep.box(-3.4, 7, -8.3, 3.4, 8.4, -8.0, T("red"), studs=False)              # lintel
    # windows
    for x in (-5.5, 5.5):
        for z0 in (-8.15, 8.0):
            keep.box(x - 1, 10, z0, x + 1, 13, z0 + 0.15, T("char"), studs=False)
            keep.box(x - 1.2, 9.6, z0 - 0.05, x + 1.2, 10, z0 + 0.2, T("yellow"), studs=False)
    # flag on top
    keep.box(-0.2, 18, -0.2, 0.2, 26, 0.2, T("white"), studs=False)
    keep.box(0.2, 23.4, -0.1, 3.6, 25.8, 0.1, T("red"), studs=False)
    # towers: round, stacked brick rings, a pointy roof each
    for i, (x, z) in enumerate(((-10, -9), (10, -9), (-10, 9), (10, 9))):
        roof = T("red") if i % 2 == 0 else T("green")
        Y = [shade(T("yellow"), 0.94), T("yellow")]
        for k in range(12):
            disc_y(towers, x, k * 2, z, 3.6, 2, Y[k % 2], studs=False)
        ring_y(towers, x, 24, z, 4.2, 0.0, 1.2, T("blue"))
        for k in range(8):
            a = 2 * math.pi * k / 8
            towers.box(x + math.cos(a) * 3.7 - 0.5, 25.2, z + math.sin(a) * 3.7 - 0.5, x + math.cos(a) * 3.7 + 0.5, 26.4, z + math.sin(a) * 3.7 + 0.5, T("blue"))
        cone_y(towers, x, 25.2, z, 3.0, 0.4, 8, roof, steps=8, studs=False, cols=[roof, shade(roof, 0.9)])
        wz0 = z - 3.75 if z < 0 else z + 3.55
        towers.box(x - 0.6, 14, wz0, x + 0.6, 16.4, wz0 + 0.2, T("char"), studs=False)
        towers.box(x - 0.6, 6, wz0, x + 0.6, 8.4, wz0 + 0.2, T("char"), studs=False)
    return [keep, towers]


def train():
    eng = Shape("TY_Train_Engine")
    R, B = T("red"), T("blue")
    eng.box(-1.8, 1.0, -5, 1.8, 2.2, 5, T("char"), studs=False)                # chassis
    disc_z(eng, 0, 3.6, -1.2, 1.9, 7.6, R)                                      # boiler (along Z)
    eng.box(-2.0, 2.2, 1.6, 2.0, 7.0, 5, B)                                     # cab
    eng.box(-2.3, 7.0, 1.2, 2.3, 7.6, 5.4, R)                                   # roof
    eng.box(-2.05, 4.6, 2.2, 2.05, 6.0, 4.4, T("glass"), studs=False)
    eng.box(-0.7, 5.4, -4.4, 0.7, 7.8, -3.0, T("char"), studs=False)            # chimney
    eng.box(-1.0, 7.8, -4.7, 1.0, 8.4, -2.7, T("char"), studs=False)
    eng.box(-0.6, 5.5, -1.6, 0.6, 6.4, -0.4, T("brass"), studs=False)           # dome
    eng.box(-1.6, 1.0, -5.6, 1.6, 2.0, -5, T("yellow"), studs=False)            # buffer
    for z in (-3.5, -0.5, 3.2):
        for sx in (-1, 1):
            disc_x(eng, sx * 2.0, 1.1, z, 1.1, 0.5, T("yellow"))
            disc_x(eng, sx * 2.2, 1.1, z, 0.4, 0.3, T("char"))
    eng.box(-2.3, 0.9, -3.6, -2.1, 1.3, 3.3, T("grey"), studs=False)            # coupling rods
    eng.box(2.1, 0.9, -3.6, 2.3, 1.3, 3.3, T("grey"), studs=False)
    wag = Shape("TY_Train_Wagon")
    wag.box(-1.8, 1.0, -3.6, 1.8, 2.0, 3.6, T("char"), studs=False)
    wag.box(-2.0, 2.0, -3.4, 2.0, 4.2, 3.4, T("green"))
    for z in (-2.2, 2.2):
        for sx in (-1, 1):
            disc_x(wag, sx * 2.0, 1.0, z, 1.0, 0.5, T("yellow"))
            disc_x(wag, sx * 2.2, 1.0, z, 0.4, 0.3, T("char"))
    # cargo: ABC blocks
    abc_block(wag, -0.8, 4.2, -1.6, 2, "red", 5)
    abc_block(wag, 0.9, 4.2, 0.2, 2, "blue", 6, 20)
    abc_block(wag, -0.5, 4.2, 2.0, 2, "yellow", 7, -15)
    track = Shape("TY_Track")
    for z in range(-4, 4, 1):
        if z % 2 == 0:
            track.box(-2.2, 0, z, 2.2, 0.4, z + 1, T("wood_d"), studs=False)
    for sx in (-1.3, 1.3):
        track.box(sx - 0.35, 0.4, -4, sx + 0.35, 0.8, 4, T("wood_l"), studs=False)
    return [eng, wag, track]


def domino_arch():
    s = Shape("TY_DominoArch")
    cols = [T("red"), T("blue"), T("yellow"), T("green")]
    # two pillars of stacked big bricks + a stepped arch of blocks across the top
    for sx in (-1, 1):
        for k in range(6):
            w = 5 if k % 2 == 0 else 4.4
            s.box(sx * 10 - w / 2, k * 3, -2.5, sx * 10 + w / 2, k * 3 + 3, 2.5, cols[(k + (sx > 0)) % 4], studs=(k == 5))
    for i in range(9):
        a = math.pi * (i + 0.5) / 9
        x = -math.cos(a) * 10
        y = 18 + math.sin(a) * 6
        s.box(x - 1.4, y - 1.2, -2.5, x + 1.4, y + 1.2, 2.5, cols[i % 4])
    return s


def rocket():
    s = Shape("TY_Rocket")
    W, R = T("white"), T("red")
    for k in range(10):
        disc_y(s, 0, 3 + k * 1.8, 0, 3.4, 1.8, W if k not in (3, 7) else R, studs=False)
    cone_y(s, 0, 21, 0, 3.2, 0.5, 8, R, steps=8, studs=False)
    s.box(-0.4, 29, -0.4, 0.4, 30, 0.4, T("yellow"), studs=False)
    for a in (0, 120, 240):
        fin = Shape("tmp")
        fin.box(2.4, 0, -0.4, 6.0, 7, 0.4, R, studs=False)
        fin.box(2.4, 7, -0.4, 4.4, 9, 0.4, R, studs=False)
        fin.box(5.2, 0, -0.5, 6.2, 1.2, 0.5, T("char"), studs=False)
        s.extend(fin, (0, 0, 0), a)
    disc_y(s, 0, 0, 0, 2.4, 3, T("grey"), studs=False)                         # nozzle
    for y in (12.5, 17.5):
        s.box(-1.4, y, -3.55, 1.4, y + 2.6, -3.35, T("blue"), studs=False)       # portholes
        s.box(-1.7, y - 0.3, -3.5, 1.7, y + 2.9, -3.3, T("brass"), studs=False)
    # wind-up key on the side
    s.box(3.3, 14.5, -0.25, 4.4, 15.1, 0.25, T("brass"), studs=False)
    s.box(4.4, 13.2, -0.3, 4.8, 16.4, 0.3, T("brass"), studs=False)
    disc_y(s, 0, 0, 0, 7.5, 0.5, T("grey"))                                     # launch pad
    return s


def jack_box():
    s = Shape("TY_JackBox")
    s.box(-4, 0, -4, 4, 8, 4, T("blue"), studs=False)
    for sx in (-1, 1):
        for sz in (-1, 1):
            s.box(sx * 4 - 0.4, 0, sz * 4 - 0.4, sx * 4 + 0.4, 8, sz * 4 + 0.4, T("yellow"), studs=False)
    s.box(-4.2, 8, -4.2, 4.2, 8.6, 4.2, T("yellow"))
    s.cbox(0, 12, 5.0, 8.4, 0.6, 8.4, T("blue"), rx=70, studs=False)         # lid flipped open
    s.box(4.0, 3.5, -0.3, 5.4, 4.5, 0.3, T("brass"), studs=False)             # crank
    s.box(5.4, 3.0, -1.6, 5.8, 5.0, 1.6, T("brass"), studs=False)
    for k in range(6):
        disc_y(s, 0, 8.6 + k * 1.2, 0, 1.6, 0.6, T("grey"), studs=False)      # spring
    s.box(-2, 15.8, -2, 2, 19.8, 2, T("white"))                                # clown head
    s.box(-0.5, 17, -2.5, 0.5, 18, -2.0, T("red"), studs=False)                # nose
    for sx in (-0.9, 0.9):
        s.box(sx - 0.3, 18.4, -2.05, sx + 0.3, 19.0, -2.0, T("char"), studs=False)
    s.box(-1.2, 16.3, -2.05, 1.2, 16.7, -2.0, T("red"), studs=False)
    cone_y(s, 0, 19.8, 0, 2.2, 0.4, 4, T("green"), steps=4, studs=False, cols=[T("green"), T("yellow")])
    disc_y(s, 0, 15.4, 0, 2.8, 0.6, T("red"), studs=False)                    # collar
    return s


def giant_blocks():
    s = Shape("TY_GiantBlocks")
    abc_block(s, 0, 0, 0, 8, "red", 1)
    abc_block(s, 7.6, 0, 1, 8, "blue", 2, 12)
    abc_block(s, 3.6, 8, 0.4, 8, "yellow", 3, -8)
    abc_block(s, -6.5, 0, -2.0, 6, "green", 4, 25)
    return s


def build_toy_kit():
    col = get_collection("PH_Kit_Toy")
    shapes = [
        toy_tree_ball("TY_Tree_Ball", 1, h=6, r=3.4),
        toy_tree_ball("TY_Tree_BallS", 2, h=4, r=2.4, col="green"),
        toy_tree_cone("TY_Tree_Cone", 3),
        toy_tree_cone("TY_Tree_ConeS", 4, h=1.6, r=2.6, tiers=3),
        toy_tree_topiary("TY_Tree_Topiary", 5),
        abc_stack("TY_Blocks_A", 6, [(0, 0, 0, 0), (3.2, 0, 0.3, 10), (1.6, 3, 0.1, -8)]),
        abc_stack("TY_Blocks_B", 7, [(0, 0, 0, 0), (0.2, 3, -0.1, 15), (-0.1, 6, 0.2, -10)]),
        abc_stack("TY_Blocks_C", 8, [(0, 0, 0, 20), (3.6, 0, 2.0, -30)]),
        brick_pile("TY_Bricks_A", 9),
        brick_pile("TY_Bricks_B", 10),
        spinning_top("TY_Top", 11),
        soldier("TY_Soldier_A", 12, "red"),
        soldier("TY_Soldier_B", 13, "blue"),
        toy_car("TY_Car_A", 14, "blue"),
        toy_car("TY_Car_B", 15, "red"),
        rubber_duck("TY_Duck", 16),
        stack_rings("TY_Rings", 17),
        crayon("TY_Crayon_A", 18, "blue", True, 12),
        crayon("TY_Crayon_B", 19, "red", True, 9),
        crayon("TY_Crayon_C", 20, "green", False, 10),
        dice("TY_Dice", 21),
        domino("TY_Domino", 22),
        robot("TY_Robot", 23),
        teddy("TY_Teddy", 24),
        ball("TY_Ball", 25),
        picket_fence("TY_Fence", 26),
        brick_flowers("TY_Flowers_A", 27, ["red", "yellow"]),
        brick_flowers("TY_Flowers_B", 28, ["blue", "yellow"]),
        toy_bits("TY_Bits", 29),
        puzzle_piece("TY_Puzzle_A", 30, "blue"),
        puzzle_piece("TY_Puzzle_B", 31, "yellow"),
        rocking_horse("TY_Horse", 32),
    ] + castle() + train() + [domino_arch(), rocket(), jack_box(), giant_blocks()]
    objs, report = [], {}
    for i, sh in enumerate(shapes):
        obj, tris = build_object(sh, col)
        obj.location.x = (i % 8) * 34
        obj.location.y = -600 - (i // 8) * 44
        objs.append(obj)
        report[sh.name] = tris
    return objs, report
