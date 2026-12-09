"""Shipwreck Bay prop kit (biome key Riverbend, v124). Run in Blender after voxel_kit.py and kit_shapes.py:
    objs, report = build_pirate_kit()
A pirate cove on a tropical beach: young palms, big-leaf bushes, agaves, barrels, crates, treasure
chests, gold piles, cannons, cannonballs, anchors, rowboats, wreck ribs, fallen masts, sandstone rocks
with barnacles, shells and starfish, skulls, skull flags, rope fences, driftwood, bottles, tiki torches.
Heroes: a beach shack on stilts, a broken sloop. Landmarks: the galleon (hull + rig), Skull Rock and
the lighthouse. Front = -Z, ground at y = 0, 1 unit = 1 stud (Roblox axes).
The torch flames and the lighthouse lamp are Neon parts added in Luau.
"""
import math, random

PK = {
    "wood": rgb(150, 104, 66), "wood_d": rgb(114, 78, 50), "wood_l": rgb(182, 134, 88), "plank": rgb(166, 120, 78),
    "hull": rgb(96, 64, 44), "hull_d": rgb(70, 48, 36), "hull_top": rgb(54, 44, 40),
    "drift": rgb(204, 190, 160), "drift_d": rgb(176, 160, 130),
    "iron": rgb(66, 68, 74), "iron_l": rgb(96, 98, 106), "rust": rgb(150, 92, 58),
    "gold": rgb(246, 198, 64), "gold_d": rgb(218, 162, 40), "gold_l": rgb(255, 226, 120),
    "ruby": rgb(222, 58, 72), "sapph": rgb(70, 140, 232), "emer": rgb(66, 196, 112),
    "sail": rgb(242, 234, 212), "sail_d": rgb(220, 208, 182), "red": rgb(198, 58, 52), "red_d": rgb(160, 44, 42),
    "black": rgb(40, 38, 44), "white": rgb(246, 244, 236),
    "rope": rgb(210, 182, 124), "rope_d": rgb(184, 156, 102),
    "sand": rgb(234, 214, 162), "sand_d": rgb(214, 190, 136),
    "stone": rgb(206, 170, 118), "stone_d": rgb(178, 142, 98), "stone_l": rgb(224, 192, 142), "stone_dd": rgb(150, 116, 80),
    "barn": rgb(228, 224, 210), "barn_d": rgb(196, 190, 176),
    "palm": rgb(78, 166, 70), "palm_d": rgb(58, 138, 56), "palm_l": rgb(112, 188, 80),
    "bark": rgb(188, 154, 106), "bark_d": rgb(158, 126, 86), "coco": rgb(112, 78, 46),
    "pink": rgb(242, 116, 150), "hibis": rgb(226, 52, 74), "orange": rgb(242, 140, 62), "yellow": rgb(252, 214, 80),
    "teal": rgb(58, 186, 178), "straw": rgb(216, 182, 110), "straw_d": rgb(190, 154, 88),
    "bone": rgb(242, 236, 216), "bone_d": rgb(214, 204, 180), "hole": rgb(34, 30, 32),
    "glass": rgb(255, 236, 160), "cream": rgb(246, 238, 222), "brass": rgb(214, 172, 82),
}


def P(k):
    return PK[k]


# ------------------------------------------------------------------------------------------------
# helpers

def _R(yaw=0.0, pitch=0.0, roll=0.0):
    """roll about Z first, then pitch about X, then yaw about Y (degrees, Roblox axes)"""
    return (Matrix.Rotation(math.radians(yaw), 3, 'Y') @ Matrix.Rotation(math.radians(pitch), 3, 'X')
            @ Matrix.Rotation(math.radians(roll), 3, 'Z'))


def rbox(s, c, size, col, yaw=0.0, pitch=0.0, roll=0.0, studs=False):
    s.boxes.append(Box(c, size, col, _R(yaw, pitch, roll), studs))


def blade(s, p0, p1, w, t, col):
    """a flat blade (leaf, plank, beam) from p0 to p1, w wide across, t thick"""
    dx, dy, dz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
    hl = math.hypot(dx, dz)
    L = math.sqrt(dx * dx + dy * dy + dz * dz)
    yaw = -math.degrees(math.atan2(dz, dx))
    roll = math.degrees(math.atan2(dy, hl))
    c = ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, (p0[2] + p1[2]) / 2)
    rbox(s, c, (L + min(w, t) * 0.5, t, w), col, yaw=yaw, roll=roll)


def rod(s, p0, p1, w, col):
    blade(s, p0, p1, w, w, col)


def place_rot(dst, src, offset, yaw=0.0, pitch=0.0, roll=0.0):
    R = _R(yaw, pitch, roll)
    off = Vector(offset)
    for b in src.boxes:
        dst.boxes.append(Box(R @ b.c + off, (b.h.x * 2, b.h.y * 2, b.h.z * 2), b.col, R @ b.R, b.studs))


def octo(s, cx, y0, cz, w, h, col, i=None, studs=False):
    """an upright octagonal column (barrels, towers): a full-width band and a narrower cross band"""
    i = w * 0.28 if i is None else i
    s.box(cx - w / 2, y0, cz - w / 2 + i, cx + w / 2, y0 + h, cz + w / 2 - i, col, studs=studs)
    s.box(cx - w / 2 + i, y0, cz - w / 2, cx + w / 2 - i, y0 + h, cz + w / 2, col, studs=studs)


def octo_z(s, x, y, z0, z1, w, col, i=None):
    """an octagonal rod along Z (cannon barrels, logs, masts lying down)"""
    i = w * 0.28 if i is None else i
    s.box(x - w / 2, y - w / 2 + i, z0, x + w / 2, y + w / 2 - i, z1, col, studs=False)
    s.box(x - w / 2 + i, y - w / 2, z0, x + w / 2 - i, y + w / 2, z1, col, studs=False)


def octo_x(s, x0, x1, y, z, w, col, i=None):
    i = w * 0.28 if i is None else i
    s.box(x0, y - w / 2 + i, z - w / 2, x1, y + w / 2 - i, z + w / 2, col, studs=False)
    s.box(x0, y - w / 2, z - w / 2 + i, x1, y + w / 2, z + w / 2 - i, col, studs=False)


def frond(s, top, ang, L, cols, droop=0.35, w=1.5):
    """a palm frond: three blades out from the crown, rising a little then drooping"""
    d = (math.cos(ang), math.sin(ang))
    pts = [top]
    for f, up in ((0.38, 0.16), (0.72, 0.02), (1.0, -droop)):
        pts.append((top[0] + d[0] * L * f, top[1] + L * up, top[2] + d[1] * L * f))
    for k in range(3):
        blade(s, pts[k], pts[k + 1], w * (1 - k * 0.22), 0.35, cols[k % len(cols)])
    # leaflets: little side blades on the middle segment
    mx, my, mz = pts[1]
    nx, nz = -d[1], d[0]
    for sgn in (-1, 1):
        tip = (mx + nx * sgn * w * 0.9 + d[0] * L * 0.12, my - 0.3, mz + nz * sgn * w * 0.9 + d[1] * L * 0.12)
        blade(s, (mx, my, mz), tip, 0.7, 0.25, cols[-1])


def barnacles(s, rng, pts, size=0.35):
    for (x, y, z) in pts:
        s.box(x - size, y - size * 0.6, z - size, x + size, y + size * 0.6, z + size, P("barn") if rng.random() < 0.6 else P("barn_d"), studs=False)


def skull_face(s, x, y, z, size, face="-z", col=None, hole=None):
    """a pixel skull (2 eyes, nose, teeth) on a vertical face at (x, y, z), facing `face`"""
    col = col or P("white")
    hole = hole or P("black")
    u = size / 6
    t = 0.1
    pix = []
    for r in range(6):
        for c in range(6):
            pix.append((c, r, col))
    holes = {(1, 3), (4, 3), (1, 2), (4, 2), (2, 1), (3, 1), (1, 0), (3, 0), (5, 0), (0, 0), (0, 5), (5, 5)}
    for (c, r, cc) in pix:
        cc = hole if (c, r) in holes else cc
        if (c, r) in ((0, 0), (5, 0)):
            continue
        cx = x + (c - 2.5) * u
        cy = y + (r - 2.5) * u
        if face == "-z":
            s.box(cx - u / 2, cy - u / 2, z - t, cx + u / 2, cy + u / 2, z, cc, studs=False)
        elif face == "+z":
            s.box(cx - u / 2, cy - u / 2, z, cx + u / 2, cy + u / 2, z + t, cc, studs=False)


# ------------------------------------------------------------------------------------------------
# plants

def palm(name, seed, h=12, lean=3.0, n=7, L=6.0, coconuts=3):
    rng = random.Random(seed)
    s = Shape(name)
    a = rng.uniform(0, 2 * math.pi)
    dx, dz = math.cos(a), math.sin(a)
    y, k = 0.0, 0
    while y < h - 0.01:
        f = y / h
        off = lean * f * f
        ww = 1.5 - 0.45 * f
        col = P("bark") if k % 2 == 0 else P("bark_d")
        s.box(dx * off - ww / 2, y, dz * off - ww / 2, dx * off + ww / 2, y + 1.0, dz * off + ww / 2, col, studs=False)
        # a ring of rough bark every other block
        if k % 2 == 0:
            s.box(dx * off - ww / 2 - 0.12, y + 0.8, dz * off - ww / 2 - 0.12, dx * off + ww / 2 + 0.12, y + 1.0, dz * off + ww / 2 + 0.12, P("bark_d"), studs=False)
        y += 1.0
        k += 1
    top = (dx * lean, h + 0.4, dz * lean)
    s.box(top[0] - 0.9, h - 0.4, top[2] - 0.9, top[0] + 0.9, h + 0.9, top[2] + 0.9, P("palm_d"), studs=False)
    a0 = rng.uniform(0, 2 * math.pi)
    cols = [P("palm"), P("palm_l"), P("palm_d")]
    for i in range(n):
        fa = a0 + i * 2 * math.pi / n + rng.uniform(-0.2, 0.2)
        frond(s, top, fa, L * rng.uniform(0.85, 1.1), cols if i % 2 == 0 else [P("palm_l"), P("palm"), P("palm_d")], droop=rng.uniform(0.3, 0.45))
    for i in range(coconuts):
        ca = a0 + i * 2.1 + 0.5
        cx, cz = top[0] + math.cos(ca) * 0.9, top[2] + math.sin(ca) * 0.9
        s.box(cx - 0.45, h - 1.1, cz - 0.45, cx + 0.45, h - 0.2, cz + 0.45, P("coco"), studs=False)
    return s


def bush(name, seed, r=2.6, flowers=True):
    rng = random.Random(seed)
    s = Shape(name)
    dome(s, 0, 0, 0, r, P("palm_d"), layers=3, cols=[P("palm_d"), P("palm"), P("palm")])
    # big elephant-ear leaves fanning out
    n = 9
    for i in range(n):
        a = i * 2 * math.pi / n + rng.uniform(-0.2, 0.2)
        L = r * rng.uniform(1.1, 1.5)
        base = (math.cos(a) * r * 0.3, r * 0.5, math.sin(a) * r * 0.3)
        tip = (math.cos(a) * L, r * rng.uniform(0.6, 1.3), math.sin(a) * L)
        blade(s, base, tip, rng.uniform(1.2, 1.7), 0.3, P("palm_l") if i % 2 else P("palm"))
    if flowers:
        cols = [P("hibis"), P("pink"), P("yellow"), P("orange")]
        for _ in range(rng.randint(4, 6)):
            a = rng.uniform(0, 2 * math.pi)
            d = r * rng.uniform(0.3, 0.8)
            x, z = math.cos(a) * d, math.sin(a) * d
            y = r * rng.uniform(0.7, 1.05)
            col = cols[rng.randrange(len(cols))]
            s.box(x - 0.5, y, z - 0.5, x + 0.5, y + 0.35, z + 0.5, col, studs=False)
            s.box(x - 0.15, y + 0.35, z - 0.15, x + 0.15, y + 0.6, z + 0.15, P("yellow"), studs=False)
    return s


def agave(name, seed, n=11, h=3.4):
    rng = random.Random(seed)
    s = Shape(name)
    s.box(-0.7, 0, -0.7, 0.7, 0.8, 0.7, P("palm_d"), studs=False)
    for i in range(n):
        a = i * 2 * math.pi / n + rng.uniform(-0.15, 0.15)
        L = h * rng.uniform(0.8, 1.15)
        up = rng.uniform(0.6, 0.95)
        tip = (math.cos(a) * L * (1 - up * 0.6), L * up, math.sin(a) * L * (1 - up * 0.6))
        blade(s, (0, 0.4, 0), tip, 0.55, 0.3, rgb(96, 160, 120) if i % 2 else rgb(110, 176, 130))
    return s


# ------------------------------------------------------------------------------------------------
# cargo and treasure

def barrel(s, cx, y0, cz, w=2.6, h=3.2, col=None):
    col = col or P("wood")
    octo(s, cx, y0, cz, w * 0.9, h * 0.22, shade(col, 0.95))
    octo(s, cx, y0 + h * 0.22, cz, w, h * 0.56, col)
    octo(s, cx, y0 + h * 0.78, cz, w * 0.9, h * 0.22, shade(col, 0.95))
    for t, ww in ((0.1, w * 0.9), (0.36, w), (0.64, w), (0.9, w * 0.9)):
        octo(s, cx, y0 + h * t - 0.15, cz, ww + 0.16, 0.3, P("iron"))
    octo(s, cx, y0 + h - 0.02, cz, w * 0.7, 0.1, shade(col, 0.75))


def barrels(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    barrel(s, 0, 0, 0, col=P("wood"))
    barrel(s, 2.9, 0, 0.6, col=P("wood_l"))
    barrel(s, 1.4, 3.2, 0.3, w=2.4, h=2.9, col=P("wood"))
    lying = Shape("tmp")
    barrel(lying, 0, -1.3, 0, col=P("wood_l"))
    place_rot(s, lying, (-0.6, 1.3, 3.4), yaw=rng.uniform(-30, 30), roll=90)
    return s


def crate(s, x, y, z, w, col=None, ry=0.0):
    c = Shape("tmp")
    h = w / 2
    c.box(-h, 0, -h, h, w, h, col or P("wood_l"))
    e = 0.2
    dk = P("wood_d")
    for sx in (-1, 1):
        for sz in (-1, 1):
            c.box(sx * h - e, 0, sz * h - e, sx * h + e, w, sz * h + e, dk, studs=False)
        for yy in (0, w):
            c.box(sx * h - e, yy - e, -h, sx * h + e, yy + e, h, dk, studs=False)
            c.box(-h, yy - e, sx * h - e, h, yy + e, sx * h + e, dk, studs=False)
    # a plank seam all round (kept off the face centres: the culling tests corners + centre)
    c.box(-h - 0.06, w * 0.64, -h - 0.06, h + 0.06, w * 0.68, h + 0.06, dk, studs=False)
    s.extend(c, (x, y, z), ry)


def crates(name, seed):
    s = Shape(name)
    crate(s, 0, 0, 0, 3)
    crate(s, 3.3, 0, 0.4, 3, P("plank"), 8)
    crate(s, 1.6, 3, 0.2, 3, P("plank"), -12)
    # a coil of rope on the ground
    ring_y(s, -2.8, 0, 2.2, 1.6, 0.7, 0.5, P("rope"), studs=False)
    ring_y(s, -2.8, 0.5, 2.2, 1.3, 0.6, 0.4, P("rope_d"), studs=False)
    return s


def coins(s, rng, cx, cz, r, y0, n):
    for _ in range(n):
        a = rng.uniform(0, 2 * math.pi)
        d = r * math.sqrt(rng.random())
        x, z = cx + math.cos(a) * d, cz + math.sin(a) * d
        s.cbox(x, y0 + 0.08, z, 0.6, 0.16, 0.6, P("gold") if rng.random() < 0.7 else P("gold_l"), ry=rng.uniform(0, 90), studs=False)


def chest(name, seed, open_lid=True):
    rng = random.Random(seed)
    s = Shape(name)
    W, D, H = 4.0, 2.8, 2.2
    s.box(-W / 2, 0, -D / 2, W / 2, H, D / 2, P("wood"), studs=False)
    # gold bands and corners
    for x in (-W / 2 + 0.6, W / 2 - 0.6):
        s.box(x - 0.25, -0.02, -D / 2 - 0.08, x + 0.25, H + 0.02, D / 2 + 0.08, P("gold_d"), studs=False)
    s.box(-W / 2 - 0.08, H - 0.3, -D / 2 - 0.08, W / 2 + 0.08, H + 0.02, D / 2 + 0.08, P("gold_d"), studs=False)
    s.box(-0.35, H - 1.0, -D / 2 - 0.16, 0.35, H - 0.2, -D / 2, P("gold"), studs=False)  # lock
    s.box(-0.1, H - 0.75, -D / 2 - 0.2, 0.1, H - 0.45, -D / 2 - 0.16, P("black"), studs=False)
    if open_lid:
        # heaped gold inside with gems
        dome(s, 0, H - 0.3, 0, 1.6, P("gold"), layers=2, studs=False, cols=[P("gold"), P("gold_l")])
        for col, (x, z) in ((P("ruby"), (-0.8, -0.3)), (P("sapph"), (0.7, 0.2)), (P("emer"), (0.1, -0.6))):
            s.cbox(x, H + 0.8, z, 0.5, 0.5, 0.5, col, ry=45, studs=False)
        # lid thrown open backwards (hinged at the back top edge)
        lid = Shape("tmp")
        lid.box(-W / 2, 0, -D, W / 2, 0.6, 0, P("wood"), studs=False)
        lid.box(-W / 2 + 0.2, 0.6, -D + 0.2, W / 2 - 0.2, 1.0, -0.2, P("wood_l"), studs=False)
        for x in (-W / 2 + 0.6, W / 2 - 0.6):
            lid.box(x - 0.25, -0.02, -D - 0.06, x + 0.25, 1.04, 0.06, P("gold_d"), studs=False)
        place_rot(s, lid, (0, H, D / 2), pitch=110)
        coins(s, rng, 0, -D / 2 - 1.2, 1.6, 0, 9)
    else:
        s.box(-W / 2, H, -D / 2, W / 2, H + 0.6, D / 2, P("wood"), studs=False)
        s.box(-W / 2 + 0.2, H + 0.6, -D / 2 + 0.2, W / 2 - 0.2, H + 1.0, D / 2 - 0.2, P("wood_l"), studs=False)
    return s


def gold_pile(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    dome(s, 0, 0, 0, 2.6, P("gold"), layers=3, studs=False, cols=[P("gold_d"), P("gold"), P("gold_l")])
    coins(s, rng, 0, 0, 4.0, 0, 16)
    # a goblet and a crown
    s.box(1.8, 0, -1.6, 2.4, 0.3, -1.0, P("gold_d"), studs=False)
    s.box(1.95, 0.3, -1.45, 2.25, 1.2, -1.15, P("gold_d"), studs=False)
    s.box(1.6, 1.2, -1.8, 2.6, 2.0, -0.8, P("gold"), studs=False)
    s.box(1.7, 1.9, -1.7, 2.5, 2.0, -0.9, P("ruby"), studs=False)
    for k in range(4):
        x = -1.1 + (k % 2) * 0.9
        s.box(x - 0.3, 2.3, -0.3 + (k // 2) * 0.6, x + 0.3, 2.9, 0.0 + (k // 2) * 0.6, P("gold_l"), studs=False)
    for col in (P("ruby"), P("sapph"), P("emer"), P("sapph")):
        a = rng.uniform(0, 2 * math.pi)
        s.cbox(math.cos(a) * 1.4, 1.9 + rng.uniform(0, 0.4), math.sin(a) * 1.4, 0.55, 0.55, 0.55, col, ry=45, studs=False)
    return s


# ------------------------------------------------------------------------------------------------
# guns and ironmongery

def cannon(name, seed):
    s = Shape(name)
    # carriage: two stepped cheeks, axles, four wheels
    for sx in (-1, 1):
        x = sx * 1.1
        s.box(x - 0.3, 0.6, -1.6, x + 0.3, 1.6, 2.2, P("wood"), studs=False)
        s.box(x - 0.3, 1.6, -1.6, x + 0.3, 2.4, 0.8, P("wood"), studs=False)
        s.box(x - 0.3, 2.4, -1.6, x + 0.3, 2.9, -0.2, P("wood"), studs=False)
        for z in (-1.2, 1.8):
            disc_x(s, sx * 1.6, 0.75, z, 0.8, 0.4, P("wood_d"))
            s.box(sx * 1.6 - 0.25, 0.55, z - 0.2, sx * 1.6 + 0.25, 0.95, z + 0.2, P("iron"), studs=False)
    for z in (-1.2, 1.8):
        s.box(-1.8, 0.6, z - 0.2, 1.8, 0.9, z + 0.2, P("iron"), studs=False)
    s.box(-0.8, 0.6, -1.5, 0.8, 1.0, 2.1, P("wood_d"), studs=False)
    # iron barrel pointing forward (-Z), thicker at the breech, muzzle ring, cascabel knob behind
    octo_z(s, 0, 2.7, -1.0, 2.6, 1.7, P("iron"))
    octo_z(s, 0, 2.7, -3.6, -1.0, 1.4, P("iron"))
    octo_z(s, 0, 2.7, -4.4, -3.6, 1.6, P("iron_l"))
    s.box(-0.35, 2.35, -4.46, 0.35, 3.05, -4.4, P("black"), studs=False)
    octo_z(s, 0, 2.7, 2.6, 3.1, 0.8, P("iron"))
    octo_z(s, 0, 2.7, 3.1, 3.5, 1.0, P("iron_l"))
    for z in (-0.2, 1.4):
        octo_z(s, 0, 2.7, z, z + 0.3, 1.95, P("iron_l"))
    s.box(-1.4, 2.5, 0.4, 1.4, 2.9, 0.8, P("iron_l"), studs=False)   # trunnions
    return s


def cannonballs(name, seed):
    s = Shape(name)
    u = 1.0
    for layer, n in enumerate((3, 2, 1)):
        off = (3 - n) * u / 2
        for i in range(n):
            for j in range(n):
                x, z = -u + off + i * u, -u + off + j * u
                y = layer * 0.86
                s.box(x - 0.45, y, z - 0.45, x + 0.45, y + 0.9, z + 0.45, P("iron") if (i + j + layer) % 2 else P("iron_l"), studs=False)
    return s


def anchor(name, seed):
    a = Shape("tmp")
    I, L = P("iron"), P("iron_l")
    a.box(-0.6, 0, -0.6, 0.6, 9.5, 0.6, I, studs=False)                      # shank
    # ring at the top
    a.box(-1.2, 9.5, -0.3, 1.2, 9.9, 0.3, L, studs=False)
    a.box(-1.2, 11.7, -0.3, 1.2, 12.1, 0.3, L, studs=False)
    a.box(-1.2, 9.5, -0.3, -0.8, 12.1, 0.3, L, studs=False)
    a.box(0.8, 9.5, -0.3, 1.2, 12.1, 0.3, L, studs=False)
    a.box(-3.2, 8.0, -0.5, 3.2, 8.8, 0.5, P("wood"), studs=False)           # wooden stock
    a.box(-3.4, 8.0, -0.55, -3.0, 8.8, 0.55, I, studs=False)
    a.box(3.0, 8.0, -0.55, 3.4, 8.8, 0.55, I, studs=False)
    # arms: a stepped U from the crown, flukes at the tips
    for sx in (-1, 1):
        for k, (x0, y0, x1, y1) in enumerate(((0.4, 0.0, 1.8, 1.0), (1.6, 0.6, 2.8, 1.8), (2.5, 1.5, 3.4, 3.0))):
            a.box(sx * x0, y0, -0.55, sx * x1, y1, 0.55, I, studs=False)
        a.box(sx * 2.3, 2.6, -0.7, sx * 4.0, 4.2, 0.7, L, studs=False)        # fluke
        a.box(sx * 2.9, 4.2, -0.5, sx * 3.6, 4.8, 0.5, L, studs=False)
    a.box(-0.8, -0.3, -0.7, 0.8, 0.6, 0.7, I, studs=False)                  # crown
    # rust streaks
    for (x0, y0, x1, y1) in ((0.6, 3, 0.66, 5.5), (-0.66, 6, -0.6, 7.6), (-2.5, 1.6, -2.0, 2.6)):
        a.box(x0, y0, -0.62, x1, y1, 0.62, P("rust"), studs=False)
    s = Shape(name)
    place_rot(s, a, (0, -1.4, 0), yaw=20, roll=14, pitch=6)                 # half sunk, leaning
    # a little sand heap where it went in
    disc_y(s, 0, 0, 0, 2.2, 0.4, P("sand_d"), studs=False)
    return s


# ------------------------------------------------------------------------------------------------
# boats and wrecks

def hull(s, L, W, H, y0=0.0, bow=0.35, rows=1.0, deck=0.72, cols=None, rail=None, stern=0.85, wall=0.8, keel=0.38):
    """A stepped ship hull, bow toward -Z. 1-stud layers get wider from the keel up; along Z the bow
    tapers in steps and the stern is a flat transom. Above the deck only a shell (bulwark) is built.
    cols(k, n) -> colour of layer k of n. Returns the deck height."""
    n = int(round(H))
    zf, zb = -L / 2, L / 2
    deck_k = int(n * deck)
    nz = int(math.ceil(L / rows))
    for k in range(n):
        t = (k + 1) / n
        wk = W * (keel + (1 - keel) * math.sqrt(t))
        lk = L * (0.78 + 0.22 * t)
        z0 = zb - lk                     # the front (bow) of this layer: lower layers are shorter
        col = cols(k, n) if cols else P("hull")
        y = y0 + k
        for r in range(nz):
            za = zf + r * rows
            zc = za + rows / 2
            if zc < z0 or za >= zb:
                continue
            # bow taper over the front `bow` fraction of the layer
            f = min(1.0, (zc - z0) / (lk * bow))
            hw = max(0.5, round(wk / 2 * math.sqrt(f) * 2) / 2)
            if k < deck_k or hw <= wall * 1.6:
                s.box(-hw, y, za, hw, y + 1, za + rows, col, studs=False)
            else:
                s.box(-hw, y, za, -hw + wall, y + 1, za + rows, col, studs=False)
                s.box(hw - wall, y, za, hw, y + 1, za + rows, col, studs=False)
                if r == nz - 1 or za + rows >= zb:
                    s.box(-hw, y, zb - wall, hw, y + 1, zb, col, studs=False)   # transom
    top = y0 + n
    if rail:
        # a rail along the top of the bulwark
        t = 1.0
        wk = W * (keel + (1 - keel))
        for r in range(nz):
            za = zf + r * rows
            zc = za + rows / 2
            f = min(1.0, (zc - (zb - L)) / (L * bow))
            hw = max(0.5, round(wk / 2 * math.sqrt(f) * 2) / 2)
            s.box(-hw - 0.1, top, za, -hw + wall + 0.1, top + 0.3, za + rows, rail, studs=False)
            s.box(hw - wall - 0.1, top, za, hw + 0.1, top + 0.3, za + rows, rail, studs=False)
    return y0 + deck_k


def boat_layer(s, L, W, y0, h, col, wall=None, sharp=2.0):
    """one layer of a pointed boat in plan (bow -Z sharper, stern +Z rounder), 1-stud rows along Z;
    wall: only the sides (and the closed ends)"""
    n = int(math.ceil(L))
    for r in range(n):
        za = -L / 2 + r
        zc = za + 0.5
        t = abs(zc) / (L / 2)
        p = sharp if zc < 0 else 4.0
        hw = W / 2 * math.sqrt(max(0.0, 1 - t ** p))
        hw = round(hw * 4) / 4
        if hw < 0.25:
            continue
        if wall is None or hw <= wall * 1.5 or r in (0, n - 1):
            s.box(-hw, y0, za, hw, y0 + h, za + 1, col, studs=False)
        else:
            s.box(-hw, y0, za, -hw + wall, y0 + h, za + 1, col, studs=False)
            s.box(hw - wall, y0, za, hw, y0 + h, za + 1, col, studs=False)


def rowboat(name, seed):
    s = Shape(name)
    b = Shape("tmp")
    boat_layer(b, 7.0, 1.4, 0.0, 0.5, P("wood_d"))                       # keel
    boat_layer(b, 8.6, 3.0, 0.5, 0.7, P("wood"))                         # bottom
    boat_layer(b, 9.4, 3.8, 1.2, 0.7, P("wood_l"), wall=0.45)             # sides
    boat_layer(b, 9.8, 4.1, 1.9, 0.5, P("wood"), wall=0.4)                # gunwale
    b.box(-0.6, 1.9, -5.3, 0.6, 2.7, -4.6, P("wood_d"), studs=False)      # stem post
    for z in (-1.4, 1.6):
        b.box(-1.7, 1.75, z - 0.45, 1.7, 2.0, z + 0.45, P("plank"), studs=False)  # thwarts
    # two oars lying across, a rope trailing off the bow
    rod(b, (-3.2, 2.5, -0.4), (3.0, 2.3, 1.2), 0.3, P("wood_l"))
    blade(b, (2.4, 2.3, 1.0), (4.0, 2.0, 1.4), 0.9, 0.2, P("wood_l"))
    rod(b, (0, 2.4, -5.0), (0.8, 0.2, -8.0), 0.25, P("rope"))
    place_rot(s, b, (0, 0.15, 0), roll=8, yaw=10)
    return s


def wreck_ribs(name, seed, L=14):
    rng = random.Random(seed)
    s = Shape(name)
    s.box(-0.7, 0, -L / 2, 0.7, 1.0, L / 2, P("drift_d"), studs=False)        # keel
    n = 6
    for i in range(n):
        z = -L / 2 + 1.5 + i * (L - 3) / (n - 1)
        h = 5.5 + 1.5 * math.sin(math.pi * (i + 0.5) / n) + rng.uniform(-0.6, 0.6)
        for sx in (-1, 1):
            if i == 4 and sx == 1:
                continue                                                      # a broken rib
            p0 = (sx * 0.6, 0.6, z)
            p1 = (sx * 2.6, h * 0.45, z)
            p2 = (sx * 3.2, h, z + rng.uniform(-0.3, 0.3))
            rod(s, p0, p1, 0.7, P("drift"))
            rod(s, p1, p2, 0.6, P("drift") if (i + sx) % 2 else P("drift_d"))
    # a few hull planks left on one side
    for k in range(3):
        y = 1.2 + k * 1.0
        x = -2.1 - k * 0.35
        blade(s, (x, y, -L / 2 + 1.2 + k * 0.6), (x - 0.2, y + 0.2, L / 2 - 2.5 - k), 0.9, 0.35, P("hull") if k % 2 else P("hull_d"))
    barnacles(s, rng, [(0.5, 1.0, -2), (-0.6, 0.9, 3), (2.6, 2.4, 0.2)])
    return s


def fallen_mast(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    m = Shape("tmp")
    octo_x(m, -9, 9, 0.9, 0, 1.6, P("wood"))
    for x in (-5, 0, 5):
        octo_x(m, x - 0.3, x + 0.3, 0.9, 0, 1.8, P("iron"))
    # crow's nest at one end
    m.box(5.8, 0.0, -1.6, 8.6, 3.2, 1.6, P("wood_d"), studs=False)
    m.box(6.2, 0.4, -1.2, 8.2, 3.3, 1.2, P("hull_d"), studs=False)
    # the sail draped over the sand, torn
    for k in range(5):
        x0 = -7 + k * 2.6
        L = rng.uniform(4.5, 7)
        m.box(x0, 0.0, 0.8, x0 + 2.4, 0.25 + (k % 2) * 0.1, 0.8 + L, P("sail") if k % 2 else P("sail_d"), studs=False)
        if k == 2:
            m.box(x0 + 0.2, 0.26, 2.2, x0 + 2.2, 0.36, 3.2, P("red"), studs=False)
    # rope trailing off
    rod(m, (-8.5, 1.4, 0), (-11, 0.2, -2.5), 0.3, P("rope"))
    place_rot(s, m, (0, 0, 0), yaw=rng.uniform(-20, 20))
    return s


def log(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    octo_x(s, -4.5, 4.5, 0.75, 0, 1.5, P("drift"))
    octo_x(s, -4.8, -4.5, 0.75, 0, 1.2, P("drift_d"))
    rod(s, (1.2, 1.2, 0), (2.6, 2.8, -1.2), 0.5, P("drift_d"))
    rod(s, (-2.0, 1.1, 0), (-3.2, 1.3, 1.8), 0.45, P("drift_d"))
    barnacles(s, rng, [(3.4, 0.4, 0.7), (-1.0, 0.3, -0.7)], 0.25)
    return s


# ------------------------------------------------------------------------------------------------
# rocks, shells, bones

def rock(name, seed, w=6, h=4, d=5):
    rng = random.Random(seed)
    s = Shape(name)
    cols = [P("stone"), P("stone_l"), P("stone_d")]
    # a lumpy cluster: one main block, then blocks of every size leaning on it at random heights,
    # each in a sandstone strata shade (whole studs so the tops get studs)
    s.box(-round(w * 0.35), 0, -round(d * 0.35), round(w * 0.35), round(h * 0.7), round(d * 0.35), cols[0])
    for k in range(7):
        a = rng.uniform(0, 2 * math.pi)
        bw, bd = rng.randint(2, max(2, int(w * 0.55))), rng.randint(2, max(2, int(d * 0.55)))
        bh = rng.randint(1, max(1, int(h * (0.9 if k < 2 else 0.6))))
        x = round(math.cos(a) * w * 0.32)
        z = round(math.sin(a) * d * 0.32)
        y = 0 if k < 5 else round(h * 0.5)
        s.box(x - bw / 2, y, z - bd / 2, x + bw / 2, y + bh, z + bd / 2, cols[(k + 1) % 3])
    pts = []
    for _ in range(6):
        a = rng.uniform(0, 2 * math.pi)
        pts.append((math.cos(a) * w * 0.52, rng.uniform(0.3, 1.2), math.sin(a) * d * 0.52))
    barnacles(s, rng, pts, 0.3)
    return s


def starfish(s, x, z, r, col, rot=0.0):
    for i in range(5):
        a = rot + i * 2 * math.pi / 5
        blade(s, (x, 0.12, z), (x + math.cos(a) * r, 0.12, z + math.sin(a) * r), 0.45, 0.24, col)
    s.box(x - 0.3, 0, z - 0.3, x + 0.3, 0.3, z + 0.3, col, studs=False)


def shell(s, x, z, col, rot=0.0):
    """a stepped scallop shell lying on the sand"""
    c = Shape("tmp")
    for k, (w, d) in enumerate(((1.4, 0.4), (1.1, 0.4), (0.7, 0.35))):
        c.box(-w / 2, 0, k * 0.4, w / 2, 0.35 - k * 0.06, k * 0.4 + d, col if k % 2 == 0 else shade(col, 0.88), studs=False)
    c.box(-0.25, 0, -0.3, 0.25, 0.25, 0.0, shade(col, 0.8), studs=False)
    s.extend(c, (x, 0, z), rot)


def shells(name, seed):
    rng = random.Random(seed)
    s = Shape(name)
    starfish(s, 0, 0, 1.2, P("orange"), rng.uniform(0, 1))
    shell(s, 1.8, 1.2, P("pink"), rng.uniform(0, 360))
    shell(s, -1.6, 1.4, P("cream"), rng.uniform(0, 360))
    shell(s, 0.8, -1.8, P("cream"), rng.uniform(0, 360))
    starfish(s, -1.4, -1.3, 0.8, P("red"), rng.uniform(0, 1))
    return s


def skull(name, seed):
    s = Shape(name)
    B = P("bone")
    s.box(-1.0, 0.0, -1.0, 1.0, 1.7, 1.1, B, studs=False)
    s.box(-0.8, 1.7, -0.8, 0.8, 2.0, 0.9, B, studs=False)
    for sx in (-1, 1):
        s.box(sx * 0.55 - 0.3, 0.8, -1.06, sx * 0.55 + 0.3, 1.35, -1.0, P("hole"), studs=False)   # eyes
    s.box(-0.15, 0.5, -1.06, 0.15, 0.75, -1.0, P("hole"), studs=False)
    s.box(-0.7, -0.0, -1.2, 0.7, 0.4, -0.6, P("bone_d"), studs=False)                       # jaw
    for k in range(4):
        x = -0.45 + k * 0.3
        s.box(x - 0.1, 0.4, -1.08, x + 0.1, 0.58, -1.0, P("white"), studs=False)
    for yaw in (35, -35):
        b = Shape("tmp")
        b.box(-2.0, 0, -0.25, 2.0, 0.45, 0.25, B, studs=False)
        for x in (-2.0, 2.0):
            b.box(x - 0.35, 0, -0.45, x + 0.35, 0.55, 0.45, P("bone_d"), studs=False)
        place_rot(s, b, (0, 0, 0.9), yaw=yaw)
    return s


def bottle(name, seed):
    s = Shape(name)
    b = Shape("tmp")
    b.box(-0.45, -0.45, -0.9, 0.45, 0.45, 0.9, rgb(110, 190, 150))
    b.box(-0.22, -0.22, -1.5, 0.22, 0.22, -0.9, rgb(110, 190, 150), studs=False)
    b.box(-0.25, -0.25, -1.75, 0.25, 0.25, -1.5, P("wood_l"), studs=False)
    b.box(-0.3, -0.3, -0.6, 0.3, 0.3, 0.6, P("cream"), studs=False)   # the rolled-up note inside
    place_rot(s, b, (0, 0.3, 0), yaw=30, pitch=-12)
    return s


# ------------------------------------------------------------------------------------------------
# camp bits

def flag(name, seed, h=13):
    s = Shape(name)
    s.box(-0.3, 0, -0.3, 0.3, h, 0.3, P("wood_d"), studs=False)
    s.box(-0.45, h, -0.45, 0.45, h + 0.5, 0.45, P("gold_d"), studs=False)
    # a black flag with a wave (three panels stepping), a white skull on both sides
    W, Hh = 5.0, 3.4
    for k in range(3):
        x0 = 0.3 + k * W / 3
        dz = (0, 0.35, 0.1)[k]
        s.box(x0, h - Hh, -0.1 + dz, x0 + W / 3, h - 0.2, 0.1 + dz, P("black"), studs=False)
    skull_face(s, 0.3 + W * 0.42, h - Hh / 2 - 0.1, -0.1 + 0.35 - 0.0, 1.9, "-z")
    skull_face(s, 0.3 + W * 0.42, h - Hh / 2 - 0.1, 0.1 + 0.35, 1.9, "+z")
    disc_y(s, 0, 0, 0, 1.2, 0.4, P("stone_d"), studs=False)
    return s


def rope_fence(name, seed, L=12):
    s = Shape(name)
    for k in range(3):
        x = -L / 2 + k * L / 2
        s.box(x - 0.4, 0, -0.4, x + 0.4, 3.2, 0.4, P("drift_d"), studs=False)
        s.box(x - 0.5, 3.2, -0.5, x + 0.5, 3.5, 0.5, P("drift"), studs=False)
    for k in range(2):
        x0, x1 = -L / 2 + k * L / 2, -L / 2 + (k + 1) * L / 2
        xm = (x0 + x1) / 2
        rod(s, (x0, 2.8, 0), (xm, 2.1, 0), 0.25, P("rope"))
        rod(s, (xm, 2.1, 0), (x1, 2.8, 0), 0.25, P("rope"))
    return s


def torch(name, seed):
    s = Shape(name)
    s.box(-0.3, 0, -0.3, 0.3, 5.4, 0.3, P("bark_d"), studs=False)
    for y in (1.5, 3.0, 4.4):
        s.box(-0.38, y, -0.38, 0.38, y + 0.3, 0.38, P("rope_d"), studs=False)
    octo(s, 0, 5.4, 0, 1.4, 0.6, P("bark"))
    octo(s, 0, 6.0, 0, 1.0, 0.15, P("hole"))
    return s


# ------------------------------------------------------------------------------------------------
# heroes

def hut(name, seed):
    """a beach shack on stilts: plank deck, three walls with a window, a thatched roof, steps and
    a little skull flag on the ridge"""
    rng = random.Random(seed)
    s = Shape(name)
    W, D, Y = 12.0, 10.0, 4.0
    for x in (-W / 2 + 0.6, 0, W / 2 - 0.6):
        for z in (-D / 2 + 0.6, D / 2 - 0.6):
            s.box(x - 0.5, 0, z - 0.5, x + 0.5, Y, z + 0.5, P("bark_d"), studs=False)
    for k in range(int(W)):
        x = -W / 2 + k
        s.box(x, Y, -D / 2 - 1.5, x + 1, Y + 0.5, D / 2, P("plank") if k % 2 else P("wood_l"), studs=False)   # deck (porch in front)
    # walls: back, two sides (with a window), plank lines
    s.box(-W / 2, Y + 0.5, D / 2 - 0.6, W / 2, Y + 6.0, D / 2, P("wood"), studs=False)
    for sx in (-1, 1):
        x0 = sx * W / 2
        s.box(min(x0, x0 - sx * 0.6), Y + 0.5, -D / 2 + 1, max(x0, x0 - sx * 0.6), Y + 6.0, D / 2, P("wood"), studs=False)
        s.box(min(x0, x0 + sx * 0.06), Y + 2.4, -0.6, max(x0, x0 + sx * 0.06), Y + 4.2, 1.4, P("hole"), studs=False)
    # front wall with a doorway
    s.box(-W / 2, Y + 0.5, -D / 2 + 1, -1.5, Y + 6.0, -D / 2 + 1.6, P("wood"), studs=False)
    s.box(1.5, Y + 0.5, -D / 2 + 1, W / 2, Y + 6.0, -D / 2 + 1.6, P("wood"), studs=False)
    s.box(-1.5, Y + 4.4, -D / 2 + 1, 1.5, Y + 6.0, -D / 2 + 1.6, P("wood"), studs=False)
    for y in (Y + 2.0, Y + 3.6, Y + 5.2):
        s.box(-W / 2 - 0.05, y, -D / 2 + 0.95, -1.5, y + 0.15, -D / 2 + 1.65, P("wood_d"), studs=False)
        s.box(1.5, y, -D / 2 + 0.95, W / 2 + 0.05, y + 0.15, -D / 2 + 1.65, P("wood_d"), studs=False)
    # thatched roof: stepped layers, overhanging
    for k in range(5):
        ww = W + 2.5 - k * 2.6
        dd = D + 3.5 - k * 2.2
        s.box(-ww / 2, Y + 6 + k * 0.9, -dd / 2 - 0.6, ww / 2, Y + 6.9 + k * 0.9, dd / 2, P("straw") if k % 2 == 0 else P("straw_d"), studs=False)
    # fringe of straw hanging off the eaves
    for k in range(14):
        x = -W / 2 - 1 + k * (W + 2) / 13
        s.box(x - 0.35, Y + 5.3, -D / 2 - 2.35, x + 0.35, Y + 6.0, -D / 2 - 2.1, P("straw_d"), studs=False)
    # steps down from the porch
    for k in range(4):
        s.box(-1.6, Y - (k + 1) * 1.0, -D / 2 - 1.5 - (k + 1) * 1.0, 1.6, Y - k * 1.0, -D / 2 - 1.5 - k * 1.0, P("plank"), studs=False)
        s.box(-1.6, 0, -D / 2 - 1.5 - (k + 1) * 1.0, 1.6, max(0.0, Y - (k + 1) * 1.0), -D / 2 - 1.5 - k * 1.0, P("wood_d"), studs=False)
    # porch rail posts + a hanging lantern frame
    for x in (-W / 2 + 0.3, W / 2 - 0.3):
        s.box(x - 0.25, Y + 0.5, -D / 2 - 1.4, x + 0.25, Y + 3.0, -D / 2 - 0.9, P("wood_d"), studs=False)
    rod(s, (-W / 2 + 0.3, Y + 2.8, -D / 2 - 1.15), (-1.6, Y + 2.8, -D / 2 - 1.15), 0.25, P("rope"))
    rod(s, (1.6, Y + 2.8, -D / 2 - 1.15), (W / 2 - 0.3, Y + 2.8, -D / 2 - 1.15), 0.25, P("rope"))
    # barrels under the deck and a flag on the roof ridge
    barrel(s, -3.5, 0, 1.0, w=2.2, h=2.8)
    barrel(s, -1.2, 0, 2.0, w=2.2, h=2.8, col=P("wood_l"))
    top = Y + 6 + 5 * 0.9
    s.box(W * 0.3 - 0.2, top, -0.2, W * 0.3 + 0.2, top + 4, 0.2, P("wood_d"), studs=False)
    s.box(W * 0.3 + 0.2, top + 2.2, -0.08, W * 0.3 + 2.8, top + 3.9, 0.08, P("black"), studs=False)
    s.box(W * 0.3 + 1.1, top + 2.7, -0.12, W * 0.3 + 1.9, top + 3.4, 0.12, P("white"), studs=False)
    return s


def sloop(name, seed):
    """a small two-tone ship broken in half and beached at a tilt"""
    rng = random.Random(seed)
    s = Shape(name)
    b = Shape("tmp")

    def cols(k, n):
        if k == n - 1:
            return P("wood_l")
        if k == n - 3:
            return P("gold_d")
        return P("hull") if k < n - 3 else P("hull_top")
    dk = hull(b, 24, 9, 7, cols=cols, rail=P("wood_l"), bow=0.4, keel=0.32)
    for k in range(24):
        z = -12 + k
        b.box(-3.4, dk, z, 3.4, dk + 0.3, z + 1, P("plank") if k % 2 else P("wood_l"), studs=False)
    # the stern cabin
    b.box(-3.2, dk + 0.3, 6.5, 3.2, dk + 3.6, 11.5, P("wood"), studs=False)
    b.box(-3.5, dk + 3.6, 6.2, 3.5, dk + 4.1, 11.8, P("wood_d"), studs=False)
    for x in (-1.6, 1.6):
        b.box(x - 0.6, dk + 1.6, 6.44, x + 0.6, dk + 2.8, 6.5, P("glass"), studs=False)
    # the mast, snapped off, and its stump
    octo(b, 0, dk, -2, 1.4, 6, P("wood"))
    b.box(-0.8, dk + 6, -2.8, 0.6, dk + 6.6, -1.4, P("drift"), studs=False)
    # the break: the stern half is torn open at the middle (dark hole + jagged planks)
    for x in (-4.0, 4.0):
        b.box(x - 0.08, 1.5, 0.5, x + 0.08, 4.5, 3.5, P("hole"), studs=False)
        for k in range(4):
            y = 1.6 + k * 0.8
            rod(b, (x, y, 0.8 + k * 0.5), (x * 1.18, y + rng.uniform(-0.3, 0.6), 0.0 - k * 0.2), 0.35, P("drift_d"))
    # bowsprit
    rod(b, (0, dk + 0.6, -11), (0, dk + 2.6, -16), 0.7, P("wood"))
    barnacles(b, rng, [(3.2, 1.0, -6), (-3.0, 1.4, 2), (2.4, 0.6, 7), (-2.6, 0.8, -4)])
    place_rot(s, b, (0, -1.0, 0), roll=-13, pitch=4)
    return s


# ------------------------------------------------------------------------------------------------
# landmarks

def galleon_hull(name, seed):
    """A big three-masted galleon washed up on the beach. Bow toward -Z. Gun ports with muzzles on
    both sides, gold stripes, a stern castle with lit windows and lanterns, a forecastle and a bowsprit."""
    rng = random.Random(seed)
    s = Shape(name)
    L, W, H = 56, 17, 13

    def cols(k, n):
        if k == n - 1:
            return P("wood_l")
        if k in (n - 5, n - 9):
            return P("gold_d")
        if k >= n - 4:
            return P("hull_top")
        if k < 3:
            return P("hull_d")
        return P("hull")
    dk = hull(s, L, W, H, cols=cols, rail=P("wood_l"), bow=0.3, keel=0.34, rows=2.0, wall=1.0)
    # deck planks (no studs on the big deck: too many triangles)
    for k in range(int(L * 0.85)):
        z = -L / 2 + 6 + k
        if z > L / 2 - 1.5:
            break
        s.box(-W / 2 + 1.0, dk, z, W / 2 - 1.0, dk + 0.3, z + 1, P("plank") if k % 2 else P("wood_l"), studs=False)
    # gun ports: dark squares with iron muzzles poking out, two rows on each side
    for row, y in enumerate((H - 6.5, H - 2.6)):
        kk = int(y - 0.7)
        half = W / 2 * (0.34 + 0.66 * math.sqrt((kk + 1) / H))     # the hull's half-width at that layer
        half = round(half * 2) / 2
        for i in range(6):
            z = -9 + i * 5.0 + row * 2.5
            for sx in (-1, 1):
                x = sx * (half - 0.2)
                s.box(min(x, x + sx * 0.3), y - 0.7, z - 0.7, max(x, x + sx * 0.3), y + 0.7, z + 0.7, P("hole"), studs=False)
                s.box(min(x, x + sx * 0.3) - 0.05, y - 0.95, z - 0.95, max(x, x + sx * 0.3) + 0.05, y - 0.75, z + 0.95, P("gold_d"), studs=False)
                octo_x(s, min(x + sx * 0.3, x + sx * 1.3), max(x + sx * 0.3, x + sx * 1.3), y, z, 0.8, P("iron"))
    # stern castle: three more storeys over the back 14 studs
    zb = L / 2
    for k in range(5):
        y = dk + 0.3 + k
        w = W - 2.0 - k * 0.2
        s.box(-w / 2, y, zb - 14, w / 2, y + 1, zb - 0.4, P("hull_top") if k not in (2,) else P("gold_d"), studs=False)
    sc = dk + 5.3
    s.box(-W / 2 + 0.6, sc, zb - 14.5, W / 2 - 0.6, sc + 0.5, zb, P("wood_l"), studs=False)
    for x in range(-6, 7, 3):
        s.box(x - 0.2, sc + 0.5, zb - 14.4, x + 0.2, sc + 1.7, zb - 14.0, P("wood_l"), studs=False)        # rail posts
    s.box(-W / 2 + 0.6, sc + 1.7, zb - 14.5, W / 2 - 0.6, sc + 2.0, zb - 14.0, P("wood_l"), studs=False)
    # stern windows (lit) and gold frames on the transom
    for row in range(2):
        for i in range(4):
            x = -5.1 + i * 3.4
            y = dk - 2.5 + row * 3.6
            s.box(x - 1.2, y - 0.1, zb - 0.02, x + 1.2, y + 2.1, zb + 0.18, P("gold_d"), studs=False)
            s.box(x - 0.9, y + 0.15, zb + 0.18, x + 0.9, y + 1.85, zb + 0.28, P("glass"), studs=False)
    # forecastle: a raised deck at the bow
    for k in range(2):
        y = dk + 0.3 + k
        s.box(-W / 2 + 2.2, y, -L / 2 + 7, W / 2 - 2.2, y + 1, -L / 2 + 15, P("hull_top"), studs=False)
    s.box(-W / 2 + 2.0, dk + 2.3, -L / 2 + 6.5, W / 2 - 2.0, dk + 2.7, -L / 2 + 15, P("wood_l"), studs=False)
    # bowsprit and a figurehead (a gold mermaid-ish block figure)
    rod(s, (0, dk + 1.0, -L / 2 + 6), (0, dk + 6.5, -L / 2 - 8), 1.2, P("wood"))
    s.box(-0.9, dk - 3.0, -L / 2 + 2.2, 0.9, dk + 0.6, -L / 2 + 4.0, P("gold"), studs=False)
    s.box(-0.7, dk + 0.6, -L / 2 + 2.4, 0.7, dk + 1.9, -L / 2 + 3.8, P("gold_l"), studs=False)
    # mast steps (the rig sits on them), hatches, barrels and a cannon on deck
    for z in (-14, 0, 13):
        octo(s, 0, dk + 0.3, z, 2.6, 1.2, P("wood_d"))
    for z in (-6, 6):
        s.box(-2.0, dk + 0.3, z - 1.5, 2.0, dk + 0.8, z + 1.5, P("wood_d"), studs=False)
        s.box(-1.6, dk + 0.8, z - 1.1, 1.6, dk + 0.9, z + 1.1, P("hole"), studs=False)
    barrel(s, 5.0, dk + 0.3, -3.5, w=2.2, h=2.8)
    barrel(s, 5.2, dk + 0.3, -1.0, w=2.2, h=2.8, col=P("wood_l"))
    crate(s, -5.2, dk + 0.3, 4.0, 3)
    # stern lanterns
    for x in (-W / 2 + 1.2, W / 2 - 1.2):
        s.box(x - 0.2, sc + 0.5, zb - 0.7, x + 0.2, sc + 2.0, zb - 0.3, P("black"), studs=False)
        s.box(x - 0.5, sc + 2.0, zb - 1.0, x + 0.5, sc + 3.2, zb, P("glass"), studs=False)
        s.box(x - 0.6, sc + 3.2, zb - 1.1, x + 0.6, sc + 3.5, zb + 0.1, P("black"), studs=False)
    # barnacles low on the hull (it has sat here a long time), stuck on the hull's side
    pts = []
    for _ in range(14):
        y = rng.uniform(1.2, 3.8)
        half = round(W / 2 * (0.34 + 0.66 * math.sqrt((int(y) + 1) / H)) * 2) / 2
        pts.append((rng.choice((-1, 1)) * half, y, rng.uniform(-10, 22)))
    barnacles(s, rng, pts, 0.4)
    return s


def galleon_rig(name, seed, dk=9.0):
    """the masts, yards, crow's nests and sails of the galleon (placed on the same origin). One
    sail hangs torn; the main mast flies the skull flag."""
    rng = random.Random(seed)
    s = Shape(name)
    for z, h, sails in ((-14, 30, 2), (0, 38, 3), (13, 28, 2)):
        octo(s, 0, dk, z, 1.6, h, P("wood"))
        for k in range(int(h // 6)):
            octo(s, 0, dk + 2 + k * 6, z, 1.9, 0.35, P("iron"))
        # crow's nest
        ny = dk + h * 0.78
        s.box(-1.6, ny, z - 1.6, 1.6, ny + 0.4, z + 1.6, P("wood_d"), studs=False)
        for sx in (-1, 1):
            s.box(sx * 1.6 - 0.2, ny + 0.4, z - 1.6, sx * 1.6 + 0.2, ny + 1.6, z + 1.6, P("wood_d"), studs=False)
        s.box(-1.6, ny + 0.4, z - 1.6, 1.6, ny + 1.6, z - 1.4, P("wood_d"), studs=False)
        s.box(-1.6, ny + 0.4, z + 1.4, 1.6, ny + 1.6, z + 1.6, P("wood_d"), studs=False)
        # yards and square sails, bellied forward (-Z) in two steps
        for k in range(sails):
            yy = dk + 6 + k * (h * 0.7 / sails)
            sw = 16 - k * 3.2 - (2 if z != 0 else 0)
            sh = h * 0.7 / sails - 1.2
            octo_x(s, -sw / 2 - 1, sw / 2 + 1, yy + sh, z, 0.8, P("wood_d"))
            torn = (z == 13 and k == 0)
            for j, (dz, f) in enumerate(((0.3, 1.0), (-0.5, 0.8), (-0.9, 0.55))):
                yb = yy + sh * (1 - (j + 1) / 3)
                yt = yy + sh * (1 - j / 3)
                ww = sw * (0.98 if j == 1 else 0.94)
                col = P("sail") if j != 1 else P("sail_d")
                if z == 0 and k == 1 and j == 1:
                    col = P("red")
                if torn and j == 2:
                    for t in range(4):
                        x0 = -ww / 2 + t * ww / 4
                        if t % 2 == 0:
                            s.box(x0, yb - rng.uniform(0.5, 1.5), z + dz - 0.15, x0 + ww / 4, yt, z + dz + 0.15, col, studs=False)
                    continue
                s.box(-ww / 2, yb, z + dz - 0.15, ww / 2, yt, z + dz + 0.15, col, studs=False)
        # rigging: shrouds down to the rails
        for sx in (-1, 1):
            for dz in (-2.0, 2.0):
                rod(s, (0, dk + h * 0.7, z), (sx * 8.0, dk + 1.6, z + dz), 0.22, P("rope_d"))
    # the jolly roger on the main mast
    top = dk + 38
    for k in range(3):
        x0 = 0.8 + k * 2.2
        dz = (0, 0.4, 0.1)[k]
        s.box(x0, top - 4.6, -0.12 + dz, x0 + 2.2, top - 0.6, 0.12 + dz, P("black"), studs=False)
    skull_face(s, 0.8 + 3.3, top - 2.6, -0.12 + 0.4, 2.6, "-z")
    skull_face(s, 0.8 + 3.3, top - 2.6, 0.12 + 0.4, 2.6, "+z")
    # stays from the masts to the bowsprit
    rod(s, (0, dk + 26, -14), (0, dk + 6.5, -36), 0.25, P("rope_d"))
    rod(s, (0, dk + 34, 0), (0, dk + 28, -14), 0.25, P("rope_d"))
    return s


def skull_rock(name, seed):
    """a giant sandstone skull: stepped dome cranium, two dark eye caves, a nose hole and a row of
    teeth over a walk-in mouth where the pirates left their gold (the glow is added in Luau)."""
    rng = random.Random(seed)
    s = Shape(name)
    R = 13.0
    cols = [P("stone"), P("stone_l"), P("stone"), P("stone_d")]
    # jaw / base: a wide stepped block with the mouth cave cut as an opening at the front
    for k in range(5):
        y = k * 1.6
        w = R * 2 - k * 0.6
        d = R * 1.6 - k * 0.4
        if k < 4:
            # leave the mouth open: left, right and back parts
            s.box(-w / 2, y, -d / 2, -4.5, y + 1.6, d / 2, cols[k % 4], studs=False)
            s.box(4.5, y, -d / 2, w / 2, y + 1.6, d / 2, cols[k % 4], studs=False)
            s.box(-4.5, y, -d / 2 + 7, 4.5, y + 1.6, d / 2, cols[k % 4], studs=False)
        else:
            s.box(-w / 2, y, -d / 2, w / 2, y + 1.6, d / 2, cols[k % 4], studs=False)
    # teeth hanging over the mouth and standing on the bottom lip
    for i in range(6):
        x = -3.75 + i * 1.5
        s.box(x - 0.55, 4.6, -R * 0.8 + 0.1, x + 0.55, 6.4, -R * 0.8 + 1.2, P("bone"), studs=False)
    for i in range(5):
        x = -3.0 + i * 1.5
        s.box(x - 0.5, 0, -R * 0.8 - 0.4, x + 0.5, 1.2, -R * 0.8 + 0.6, P("bone_d"), studs=False)
    # cranium: stacked layers forming a dome, set back over the jaw
    y = 8.0
    layers = 9
    for k in range(layers):
        f = k / layers
        r = R * math.sqrt(max(0.05, 1 - f * f * 0.95))
        w = r * 2
        d = r * 1.75
        s.box(-w / 2, y, -d / 2 + 1.0, w / 2, y + 1.6, d / 2 + 1.0, cols[k % 4], studs=(k == layers - 1))
        # cheekbones stick out
        if k == 1:
            for sx in (-1, 1):
                s.box(sx * w / 2 - 1.2, y - 0.4, -d / 2 + 2, sx * w / 2 + 1.2, y + 1.2, -d / 2 + 5, P("stone_d"), studs=False)
        y += 1.6
    # eye caves (dark) and a nose hole on the face (-Z)
    face_z = -(R * math.sqrt(1 - (3 / layers) ** 2 * 0.95)) * 1.75 / 2 + 1.0
    for sx in (-1, 1):
        x = sx * 4.8
        s.box(x - 2.8, 12.6, face_z - 0.3, x + 2.8, 17.2, face_z + 0.6, P("hole"), studs=False)
        s.box(x - 3.3, 17.2, face_z - 0.6, x + 3.3, 18.2, face_z + 0.6, P("stone_d"), studs=False)   # brows
    s.box(-1.2, 9.8, face_z - 0.3, 1.2, 12.2, face_z + 0.6, P("hole"), studs=False)
    s.box(-0.6, 12.2, face_z - 0.3, 0.6, 12.8, face_z + 0.6, P("hole"), studs=False)
    # cracks, barnacles and a few palm-scrub tufts on top
    for _ in range(5):
        x = rng.uniform(-8, 8)
        yy = rng.uniform(9, 20)
        s.box(x - 0.15, yy, face_z - 0.25, x + 0.15, yy + rng.uniform(1.5, 3), face_z + 0.3, P("stone_dd"), studs=False)
    pts = [(rng.uniform(-11, 11), rng.uniform(0.3, 2.5), -R * 0.8 + rng.uniform(-0.2, 0.4)) for _ in range(10)]
    barnacles(s, rng, pts, 0.4)
    for _ in range(4):
        a = rng.uniform(0, 2 * math.pi)
        x, z = math.cos(a) * 4, math.sin(a) * 4 + 1
        for j in range(5):
            b = a + j * 1.25
            blade(s, (x, y - 0.2, z), (x + math.cos(b) * 2.2, y + 1.2, z + math.sin(b) * 2.2), 0.8, 0.3, P("palm") if j % 2 else P("palm_l"))
    # gold heaped inside the mouth
    dome(s, 0, 0, -R * 0.8 + 4.5, 2.8, P("gold"), layers=2, studs=False, cols=[P("gold_d"), P("gold")])
    coins(s, rng, 0, -R * 0.8 + 3.0, 3.0, 0, 18)
    return s


def lighthouse(name, seed):
    """a red-and-white striped lighthouse on a sandstone base, a gallery with a rail, a glass lamp
    room (the lamp + turning beam are added in Luau) and a red cap."""
    s = Shape(name)
    # base: stepped stone plinth and a door
    octo(s, 0, 0, 0, 16, 1.5, P("stone_d"), i=4.4)
    octo(s, 0, 1.5, 0, 14, 1.5, P("stone"), i=3.9)
    s.box(-1.6, 1.5, -7.1, 1.6, 3.0, -6.4, P("stone_l"), studs=False)
    H = 30
    y = 3.0
    band = 3.0
    k = 0
    while y < H + 3 - 0.01:
        f = (y - 3) / H
        w = 10 - 3.4 * f
        octo(s, 0, y, 0, w, band, P("red") if k % 2 == 0 else P("white"), i=w * 0.3)
        y += band
        k += 1
    # door and little windows up the tower
    s.box(-1.3, 3.0, -5.05, 1.3, 7.4, -4.9, P("wood_d"), studs=False)
    s.box(-1.5, 7.4, -5.1, 1.5, 7.8, -4.85, P("stone_l"), studs=False)
    for k2, yy in enumerate((12, 19, 26)):
        f = (yy - 3) / H
        w = 10 - 3.4 * f
        z = -w / 2 - 0.05
        s.box(-0.6, yy, z, 0.6, yy + 1.6, z + 0.1, P("hole"), studs=False)
    top = y
    # gallery deck with a rail
    octo(s, 0, top, 0, 10.5, 0.8, P("iron"), i=3)
    for a in range(16):
        ang = a / 16 * 2 * math.pi
        x, z = math.cos(ang) * 4.8, math.sin(ang) * 4.8
        s.box(x - 0.15, top + 0.8, z - 0.15, x + 0.15, top + 2.4, z + 0.15, P("iron_l"), studs=False)
    ring_y(s, 0, top + 2.4, 0, 5.2, 4.4, 0.3, P("iron_l"), studs=False)
    # lamp room: glass panes between iron posts, then the red cap and a ball finial
    octo(s, 0, top + 0.8, 0, 5.4, 4.6, P("glass"), i=1.5)
    for (x, z) in ((2.7, 0), (-2.7, 0), (0, 2.7), (0, -2.7)):
        s.box(x - 0.3, top + 0.8, z - 0.3, x + 0.3, top + 5.4, z + 0.3, P("iron"), studs=False)
    cone_y(s, 0, top + 5.4, 0, 3.8, 0.8, 3.6, P("red"), steps=4, studs=False)
    octo(s, 0, top + 9.0, 0, 1.0, 1.0, P("gold_d"))
    return s


# ------------------------------------------------------------------------------------------------

def build_pirate_kit():
    col = get_collection("PH_Kit_Pirate")
    shapes = [
        palm("PK_Palm_A", 1, h=12, lean=3.2, n=7, L=6.0),
        palm("PK_Palm_B", 2, h=15, lean=4.2, n=8, L=6.8, coconuts=4),
        palm("PK_Palm_S", 3, h=7, lean=1.6, n=6, L=4.2, coconuts=2),
        bush("PK_Bush_A", 4, r=2.6),
        bush("PK_Bush_B", 5, r=2.0, flowers=True),
        agave("PK_Agave", 6),
        barrels("PK_Barrels", 7),
        crates("PK_Crates", 8),
        chest("PK_Chest_A", 9, True),
        chest("PK_Chest_B", 10, False),
        gold_pile("PK_Gold", 11),
        cannon("PK_Cannon", 12),
        cannonballs("PK_Balls", 13),
        anchor("PK_Anchor", 14),
        rowboat("PK_Rowboat", 15),
        wreck_ribs("PK_Wreck", 16),
        fallen_mast("PK_Mast", 17),
        log("PK_Log", 18),
        rock("PK_Rock_A", 19, 6, 4, 5),
        rock("PK_Rock_B", 20, 8, 6, 7),
        shells("PK_Shells", 21),
        skull("PK_Skull", 22),
        bottle("PK_Bottle", 23),
        flag("PK_Flag", 24),
        rope_fence("PK_Fence", 25),
        torch("PK_Torch", 26),
        hut("PK_Hut", 27),
        sloop("PK_Sloop", 28),
        galleon_hull("PK_Galleon_Hull", 29),
        galleon_rig("PK_Galleon_Rig", 30),
        skull_rock("PK_SkullRock", 31),
        lighthouse("PK_Lighthouse", 32),
    ]
    objs, report = [], {}
    for i, sh in enumerate(shapes):
        obj, tris = build_object(sh, col)
        obj.location.x = (i % 8) * 40
        obj.location.y = -900 - (i // 8) * 60
        objs.append(obj)
        report[sh.name] = tris
    return objs, report
