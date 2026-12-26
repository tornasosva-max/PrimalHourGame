# extras (v181): what the studded models get on top of the plain blocks: which bricks a material becomes, the look of the
# windows, brighter colours, and hand-made details per building (EXTRA[key](v, parts), v = vox.Vox, everything in studs).
import math
import numpy as np
SIZE, PAD, WINDOWS, EXTRA, COLOURS, DROP = {}, {}, {}, {}, {}, {}
LEAF, LEAFD, LEAFL = '4FA83C', '37802F', '7CC94E'
BONE, BONED, INK = 'F0E6CC', 'CBBB98', '23202C'
AMBER, AMBERL = 'F08A1C', 'FFC04A'


def pattern(key, a, pat):
    if a['m'] == 'Concrete' and a['s'][1] > 1.6 and min(a['s']) < 3: return 'panel'
    return pat


def extra(key, pad=(4, 14, 4), **k):
    def deco(fn): EXTRA[key] = fn; PAD[key] = pad; return fn
    return deco


# --- little helpers -------------------------------------------------------------------------------------------------------
def rnd(*a): return abs(math.sin(sum((i + 1) * 12.9898 * x for i, x in enumerate(a))) * 43758.5453) % 1


def bx(v, x0, y0, z0, x1, y1, z1, c, pat='', k=1): v.box(min(x0, x1), y0, min(z0, z1), max(x0, x1), y1, max(z0, z1), c, pat, k)


SKULL = ['....WWWWWWWW.....', '..WWWWWWWWWWWW...', '.WWWWWWWKKWWWWW..', 'WWWWWWWKRKWWWWWW.', 'WKWWWWWKKKWWKKWWW', 'WWWWWWWWKWWKKKWWW', 'WWWWWWWWWWWWKWWW.',
         '.wTwTwTwTwWWWWWW.', '..T.T.T.T..WWWW..', '....t.t.t.tWWW...', '..WwWwWwWwWWWW...', '...WWWWWWWWWW....']
PAW = ['..W...W...W..', '.WWW.WWW.WWW.', '.WWW.WWW.WWW.', '..W...W...W..', '...WWWWWWW...', '..WWWWWWWWW..', '..WWWWWWWWW..', '...WWW.WWW...']
WAVES = ['W...........W', 'W.W.......W.W', 'W.W..WWW..W.W', 'W.W..WWW..W.W', 'W.W..WWW..W.W', 'W.W...W...W.W', 'W.....W.....W', '......W......', '.....WWW.....']
PAL = {'W': BONE, 'w': BONED, 'K': INK, 'T': 'FFFFFF', 't': 'FFFFFF', 'R': 'FF4A3C'}


def stamp(v, rows, x, y, z, axis='z', face=-1, depth=1, u=1.0, pal=None, glow=''):
    """a picture out of bricks on a wall. (x, y, z) = middle of its lower edge on the wall; it stands `depth` proud towards face"""
    pal = pal or PAL; H, W = len(rows), max(map(len, rows))
    for i, r in enumerate(rows):
        for j, ch in enumerate(r):
            if ch == '.': continue
            y0 = y + (H - 1 - i) * u; a0 = (j - W / 2) * u
            q = (z if axis == 'z' else x); q0, q1 = q, q + face * depth * (1 if ch not in 'K' else .5)
            k = 2 if ch in glow else 1
            if axis == 'z': bx(v, x + a0, y0, q0, x + a0 + u, y0 + u, q1, pal[ch], k=k)
            else: bx(v, q0, y0, z + a0, q1, y0 + u, z + a0 + u, pal[ch], k=k)


def vine(v, x, y1, z, axis, face, drop, seed=0):
    """leaves hanging down a wall: axis = the way the wall runs ('x' or 'z'), face = which way it looks"""
    for i in range(3):
        d = drop * (.55 + .45 * rnd(seed, i)); o = (i - 1) * 1.0
        for k in range(int(d / v.b)):
            y = y1 - (k + 1) * v.b; w = o + math.sin(k * .6 + seed + i) * .7
            c = (LEAF, LEAFD, LEAFL)[int(rnd(seed, i, k) * 3)]
            if axis == 'x': bx(v, x + w - .5, y, z, x + w + .5, y + v.b, z + face * v.b, c)
            else: bx(v, x, y, z + w - .5, x + face * v.b, y + v.b, z + w + .5, c)


def bush(v, x, z, r, y=0, flowers=None, seed=0):
    v.blob(x, y + r * .75, z, r, r * .95, r, LEAF, seed)
    v.blob(x + r * .6, y + r * .5, z - r * .3, r * .6, r * .55, r * .6, LEAFL, seed + 1)
    if flowers:
        for i in range(7):
            a = i * 2.4 + seed; q = r * .8
            px, pz, py = x + math.cos(a) * q, z + math.sin(a) * q, y + r * (.7 + .5 * rnd(seed, i))
            bx(v, px - v.b / 2, py, pz - v.b / 2, px + v.b / 2, py + v.b, pz + v.b / 2, flowers)


def planter(v, x0, z0, x1, z1, y, c, flowers, seed=0):
    bx(v, x0, y, z0, x1, y + 1.5, z1, c, 'plank')
    for i, x in enumerate(np.arange(x0 + 1, x1, 2)): v.blob(x, y + 2, (z0 + z1) / 2, 1.3, 1.2, 1.2, (LEAF, LEAFL)[i % 2], seed + i)
    for i in range(int((x1 - x0) / 1.5)): bx(v, x0 + .5 + i * 1.5, y + 2.6 + (i % 2) * .6, z0 + .2 + i % 2, x0 + 1.5 + i * 1.5, y + 3.6 + (i % 2) * .6, z0 + 1.2 + i % 2, flowers)


def barrel(v, x, z, y, c, h=4, r=1.6, band='4A5270'):
    v.fn((x - r - 1, y, z - r - 1), (x + r + 1, y + h, z + r + 1), lambda X, Y, Z: (X - x) ** 2 + (Z - z) ** 2 <= (r + .1) ** 2, c)
    for q in (.0, h - v.b): v.fn((x - r - 1, y + q, z - r - 1), (x + r + 1, y + q + v.b, z + r + 1), lambda X, Y, Z: (X - x) ** 2 + (Z - z) ** 2 <= (r + .1) ** 2, band)


def pipe(v, pts, r, c, band=None):
    for a, b in zip(pts, pts[1:]):
        a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d)
        def f(X, Y, Z):
            t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z - a[2]) * d[2]) / L ** 2, 0, 1)
            return (X - a[0] - t * d[0]) ** 2 + (Y - a[1] - t * d[1]) ** 2 + (Z - a[2] - t * d[2]) ** 2 <= r * r
        v.fn(np.minimum(a, b) - r - 1, np.maximum(a, b) + r + 1, f, c)


def crystal(v, x, y, z, h, w, lean=(0, 0), c=AMBER, tip=AMBERL, glow=True):
    """a pointed crystal: four sides, bright on one of them, leaning"""
    def f(X, Y, Z):
        t = (Y - y) / h; cx, cz = x + lean[0] * (Y - y), z + lean[1] * (Y - y)
        s = w * np.where(t < .65, .82 + .28 * t / .65, 1.1 * (1 - (t - .65) / .37)); return (t >= 0) & (t <= 1) & (np.abs(X - cx) + np.abs(Z - cz) <= np.maximum(s, .5 * v.b))
    lo, hi = (x - w * 1.3 - abs(lean[0]) * h, y, z - w * 1.3 - abs(lean[1]) * h), (x + w * 1.3 + abs(lean[0]) * h, y + h, z + w * 1.3 + abs(lean[1]) * h)
    base, light = np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)]) / 255, np.array([int(tip[i:i + 2], 16) for i in (0, 2, 4)]) / 255
    v.fn(lo, hi, f, lambda X, Y, Z: np.where((((X - x - lean[0] * (Y - y)) < 0) ^ ((Y - y) / h > .72))[..., None], light, base))
    if glow: v.fn(lo, hi, lambda X, Y, Z: f(X, Y, Z) & (np.abs((Y - y) / h - .35) < .12) & (X - x - lean[0] * (Y - y) > 0), tip, k=2)


def vent(v, x, z, y, c='8C97AE'):
    bx(v, x - 3, y, z - 3, x + 3, y + 3, z + 3, c)
    for i in range(-2, 3, 2): bx(v, x + i - .5, y + 1, z - 4, x + i + .5, y + 3, z - 3, INK)
    bx(v, x - 3, y + 3, z - 3, x + 3, y + 4, z + 3, '5B6680'); v.fn((x - 2, y + 4, z - 2), (x + 2, y + 5, z + 2), lambda X, Y, Z: (X - x) ** 2 + (Z - z) ** 2 < 4.6, INK)


def edge(v, x0, z0, x1, z1, y, h, c, cap, t=1.0):
    """a low wall round a flat roof"""
    for a in ((x0, z0, x1, z0 + t), (x0, z1 - t, x1, z1), (x0, z0, x0 + t, z1), (x1 - t, z0, x1, z1)):
        bx(v, a[0], y, a[1], a[2], y + h, a[3], c); bx(v, a[0], y + h, a[1], a[2], y + h + v.b, a[3], cap)


# --- the dino lab ----------------------------------------------------------------------------------------------------------
COLOURS['HallLab'] = {'686A74': 'CDD0DA', '868A94': 'E2E6F0', '4E5262': '46507A', '684E86': '8E4CE0', '707480': '8A95B4', '6A6A74': 'B4BBD0', '9699A6': 'C9CFDF', '96 9AA6': 'C9CFDF', '7A56A0': '8E4CE0', '686C7C': '5A668C',
                      '969AA6': 'D2D8E6'}
WINDOWS['HallLab'] = dict(frame='FFFFFF', glass='35A7B8', every=3, sill='46507A')


@extra('HallLab')
def lab(v, parts):
    P, D, G = '8E4CE0', '46507A', '3DF0C8'
    for s in (-1, 1):
        for z in (-39, -20, -3, 10, 23, 38):
            top = 15 if z < -5 else 27
            bx(v, s * 38, 0, z - 1.5, s * 40, top, z + 1.5, D); bx(v, s * 38, top - 3, z - 1.5, s * 40, top - 2, z + 1.5, P)
        bx(v, s * 38, 0, -38, s * 39, 2, 38, D, 'panel'); bx(v, s * 38, 12, -38, s * 39, 13, 38, P)
        bx(v, s * 15, 0, -40, s * 39, 2, -39, D, 'panel')
        for x in (16, 34): bx(v, s * x, 0, -41, s * (x + 3), 15, -39, D); bx(v, s * x, 12, -41, s * (x + 3), 13, -39, P)
        for z in (-28, -12): bx(v, s * 38, 22, z, s * 38, 22, z, D)
        # yellow and black stripes round the door, a lamp on each gate house
        for i in range(10): bx(v, s * 6, i, -41, s * 7.6, i + 1, -39, 'F5C02E' if i % 2 else INK)
        bx(v, s * 9, 9, -44, s * 13, 10, -41, D); bx(v, s * 10, 10, -43, s * 12, 12, -42, G, k=2); bx(v, s * 10, 12, -43, s * 12, 13, -42, D)
        # green tanks on the low roof
        for z in (-30, -20):
            x = s * 30; v.fn((x - 5, 15, z - 5), (x + 5, 25, z + 5), lambda X, Y, Z: (X - x) ** 2 + (Z - z) ** 2 < 11.5, 'BFEFD8')
            for y in (15, 19, 24): v.fn((x - 5, y, z - 5), (x + 5, y + 1, z + 5), lambda X, Y, Z: (X - x) ** 2 + (Z - z) ** 2 < 15, D)
            v.fn((x - 5, 16, z - 5), (x + 5, 24, z + 5), lambda X, Y, Z: ((X - x) ** 2 + (Z - z) ** 2 < 11.5) & (Y < 18.5 + s) , G, k=2)
            v.fn((x - 4, 25, z - 4), (x + 4, 26, z + 4), lambda X, Y, Z: (X - x) ** 2 + (Z - z) ** 2 < 6, D)
        pipe(v, [(s * 30, 16, -25), (s * 21, 16, -25), (s * 21, 16, -5), (s * 21, 24, -4)], 1, P)
        vent(v, s * 14, -26, 15); vent(v, s * 28, -9, 15)
        vine(v, s * 39, 27, 31, 'z', s, 17, 3 + s); vine(v, s * 39, 15, -26, 'z', s, 9, 5 + s); bush(v, s * 42, 30, 2.6, seed=s); bush(v, s * 42, -34, 2.2, flowers='C98BFF', seed=2 * s)
        bush(v, s * 21, -43, 2.2, flowers='FF8AD0', seed=5 * s)
        # inside: racks with little lamps against the walls of the wings, a purple line on every wall
        bx(v, s * 36, 4, -37, s * 37, 5, -3, P)
        for z in (-33, -8):
            bx(v, s * 35, 0, z - 2, s * 37, 9, z + 2, D)
            for y in (2, 4, 6): bx(v, s * 34, y, z - 1, s * 35, y + 1, z + 1, G if y != 4 else 'FF5A6A', k=2)
        bx(v, s * 36, 4, 0, s * 37, 5, 15, G); bx(v, s * 36, 20, -1, s * 37, 21, 38, P)
        for z in (-20,): bx(v, s * 14, 13, -38, s * 37, 14, -36, D)
    edge(v, -39, -40, 39, -3, 15, 1, 'C9CFDF', D); edge(v, -39, -3, 39, 40, 27, 1, 'C9CFDF', D)
    bx(v, -10, 15, -41, 10, 20, -39, D)
    for x in (-12, 11): bx(v, x, 15, -41, x + 1, 22, -39, P); bx(v, x - 1, 22, -42, x + 2, 23, -38, G)
    # the skull of a rex on the wall over the entrance, a frame of light round it
    bx(v, -12, 16, -4, 12, 32, -3, '2C3354'); edge_z(v, -12, 16, 12, 32, -5, P)
    stamp(v, SKULL, 0, 18, -4, depth=2, glow='R')
    # the ring under the glass dome with ribs
    for k in range(12):
        a = k / 12 * math.tau; pipe(v, [(math.cos(a) * 14, 27, 16 + math.sin(a) * 14), (math.cos(a) * 13.4, 33, 16 + math.sin(a) * 13.4), (math.cos(a) * 8, 40, 16 + math.sin(a) * 8), (math.cos(a) * 1, 43.5, 16 + math.sin(a) * 1)], .72, 'F4F6FB')
    v.fn((-16, 27, 0), (16, 30, 32), lambda X, Y, Z: (np.hypot(X, Z - 16) < 15.6) & (np.hypot(X, Z - 16) > 12.4), D)
    v.fn((-4, 43, 12), (4, 45, 20), lambda X, Y, Z: np.hypot(X, Z - 16) < 3, P)


def edge_z(v, x0, y0, x1, y1, z, c):
    for a in ((x0, y0, x1, y0 + 1), (x0, y1 - 1, x1, y1), (x0, y0, x0 + 1, y1), (x1 - 1, y0, x1, y1)): bx(v, a[0], a[1], z, a[2], a[3], z + 1, c)


# --- the hangar --------------------------------------------------------------------------------------------------------------
COLOURS['HallPlane'] = {'78848E': 'B9CBD8', '424C58': '4B5C78', 'C49E3E': 'F0B22E', '6C7078': 'BFBAB0', '687682': '9AA3B2', '5C6A76': '9AA3B2', 'CED2D6': 'FFFFFF', 'BA5C32': 'F0662E', 'C6CACE': 'FFFFFF', 'C1C5C9': 'F2F4F8', 'C3C7CB': 'F2F4F8'}
WINDOWS['HallPlane'] = dict(frame='F0B22E', glass='4FA6C8', every=5, sill='4B5C78')


@extra('HallPlane', pad=(4, 22, 4))
def plane(v, parts):
    Y, D, O, W = 'F0B22E', '4B5C78', 'F0662E', 'F4F6FB'
    # a round roof of tin with ribs instead of flat steps
    v.cut(-40, 22.5, -42, 40, 40, 42); v.cut(-33, 19, -38, 33, 22.6, 38)
    R = lambda X, Y: (X / 38.5) ** 2 + ((Y - 20) / 15.5) ** 2
    r2 = lambda X, Y: (X / 36.4) ** 2 + ((Y - 20) / 13.6) ** 2
    tin = lambda X, Y, Z: np.where((np.floor(Z / 2) % 2 == 0)[..., None], np.array([.42, .55, .68]), np.array([.47, .60, .73]))
    v.fn((-40, 20, -41), (40, 37, 41), lambda X, Y_, Z: (R(X, Y_) <= 1) & (r2(X, Y_) > 1), tin)
    for z in (-41, -21, -1, 19, 39): v.fn((-41, 20, z), (41, 38, z + 2), lambda X, Y_, Z: (R(X, Y_) <= 1.09) & (r2(X, Y_) > .93), Y)
    for z in (-39, 38): v.fn((-38, 20, z), (38, 36, z + 1), lambda X, Y_, Z: r2(X, Y_) <= 1, 'A9BDCC', 'panel')
    # a round window in the gable, wings of the pilots under it
    v.fn((-8, 22, -41), (8, 38, -38), lambda X, Y_, Z: (X ** 2 + (Y_ - 28) ** 2 < 25), 'FFD98A', k=2)
    v.fn((-8, 22, -41), (8, 38, -39), lambda X, Y_, Z: (X ** 2 + (Y_ - 28) ** 2 < 36) & (X ** 2 + (Y_ - 28) ** 2 >= 20), Y)
    bx(v, -.5, 23, -40, .5, 33, -39, Y); bx(v, -5, 27.5, -40, 5, 28.5, -39, Y)
    for s in (-1, 1):
        for i, L in enumerate((13, 10, 7)): bx(v, s * 7, 29 - i * 2, -41, s * (7 + L), 30.5 - i * 2, -39, W if i % 2 == 0 else O)
        for z in range(-36, 40, 18): bx(v, s * 35, 0, z - 1, s * 38, 20, z + 1, D); bx(v, s * 35, 16, z - 1, s * 38, 17, z + 1, Y)
        bx(v, s * 35, 0, -38, s * 37, 2, 38, D, 'panel')
        for i in range(24): bx(v, s * 36, 7, -36 + i * 3, s * 36.9, 8.5, -34.5 + i * 3, O)
        # stripes at the big doors
        for i in range(12): bx(v, s * 24, i * 1.4, -42, s * 26, i * 1.4 + 1.4, -39, Y if i % 2 else INK)
        bush(v, s * 40, 20, 2.5, seed=s); vine(v, s * 37, 20, -27, 'z', s, 12, s + 9)
        barrel(v, s * 30, -44, 0, 'E5452E' if s > 0 else '2F7FD0'); barrel(v, s * 34, -43, 0, 'F0B22E')
        for z in range(-30, 40, 12): bx(v, s * 33, 9, z - 3, s * 34, 10, z + 3, Y)
    # the control tower on the corner of the roof
    bx(v, 22, 22, 22, 34, 40, 34, W, 'panel'); bx(v, 21, 30, 21, 35, 31, 35, O); bx(v, 20, 40, 20, 36, 42, 36, D)
    bx(v, 21, 42, 21, 35, 48, 35, '3C93BC'); bx(v, 22, 43, 20, 34, 47, 21, 'FFE09A', k=2); bx(v, 20, 43, 22, 21, 47, 34, 'FFE09A', k=2)
    for q in (21, 25.5, 30, 34): bx(v, q, 42, 20, q + 1, 48, 21, W); bx(v, 20, 42, q, 21, 48, q + 1, W)
    bx(v, 19, 48, 19, 37, 50, 37, O); bx(v, 22, 50, 22, 34, 51, 34, D); bx(v, 27.5, 51, 27.5, 28.5, 58, 28.5, D); bx(v, 27, 58, 27, 29, 60, 29, 'FF4A3C', k=2)
    # a wind sock
    bx(v, -30, 28, -30, -29, 44, -29, D)
    for i in range(8): r = 2.2 - i * .16; v.fn((-29 + i * 1.5, 38, -34), (-27.5 + i * 1.5, 45, -25), lambda X, Y_, Z: (Y_ - 41.6 + i * .25) ** 2 + (Z + 29.5) ** 2 < r * r, O if i % 2 == 0 else W)


# --- the old temple ------------------------------------------------------------------------------------------------------------
COLOURS['HallTemple'] = {'8E8674': 'C9B88C', '605A50': '9A8762', 'B08E42': 'F0B22E', '888070': 'D8C79C', '7E7668': 'C4B184', '6C6458': '8E7C5A', 'ACA08A': 'E2D3AA', '4A683A': '5DB03F', 'CEA448': 'FFC93C', '9E762E': 'D8902A', 'C8821A': 'E0A030'}


@extra('HallTemple', pad=(4, 12, 4))
def temple(v, parts):
    S, SD, SL, G, T = 'C9B88C', '9A8762', 'E8DAB2', 'F0B22E', '3BC4AE'
    for s in (-1, 1):
        # broken battlements and a band of teal stones along the walls of the court
        for i, z in enumerate(range(-39, 38, 4)):
            top = 12 if -36 <= z < -26 else 9 if z < -10 else 11
            if rnd(i, s) > .25: bx(v, s * 34, top, z, s * 36, top + 1 + int(rnd(i, s, 3) * 3), z + 2, S)
            bx(v, s * 35, top - 3, z, s * 36, top - 2, z + 2, T if i % 2 else G)
        for i, x in enumerate(range(10, 36, 4)):
            if rnd(i, s, 7) > .3: bx(v, s * x, 9, -42, s * (x + 2), 10 + int(rnd(i, s) * 2), -40, S)
            bx(v, s * x, 6, -42, s * (x + 2), 7, -41, T if i % 2 else G)
        for z in (-30, -14, 4, 22): bx(v, s * 35, 0, z - 2, s * 37, 5, z + 2, SD, 'stone')
        # columns: rings, a wide head, ivy
        for (x, z, y0, h) in ((9.6, -41, 1.8, 14), (27, 8, 7, 13 if s < 0 else 7), (27, -18, 0, 6 if s < 0 else 12), (21.5, 19, 14, 11)):
            for y in (y0, y0 + h - 1.5): v.fn((s * x - 4, y, z - 4), (s * x + 4, y + 1, z + 4), lambda X, Y, Z: np.hypot(X - s * x, Z - z) < (3 if x < 10 else 2.5), G if x < 10 else SL)
            for k in range(int(h * .7)): a = k * .7; bx(v, s * x + math.cos(a) * 2 - .7, y0 + h - k - 1, z + math.sin(a) * 2 - .7, s * x + math.cos(a) * 2 + .7, y0 + h - k, z + math.sin(a) * 2 + .7, (LEAF, LEAFL, LEAFD)[k % 3])
        # two stone raptors guard the gate
        X0 = s * 19
        bx(v, X0 - 3, 0, -49, X0 + 3, 2, -43, SD, 'stone'); v.blob(X0, 5.4, -45.5, 1.9, 2.4, 2.4, SL, 1, .05); pipe(v, [(X0, 6.5, -46.5), (X0, 9.5, -47.5)], 1.2, SL); bx(v, X0 - 1.5, 9, -51, X0 + 1.5, 11.5, -46, SL)
        bx(v, X0 - 1.5, 8.4, -51, X0 + 1.5, 9, -48, SD); bx(v, X0 - 2, 10, -49, X0 + 2, 11, -48, T, k=2)
        for q in (-1, 1): bx(v, X0 + q * 1.5 - .5, 2, -47, X0 + q * 1.5 + .5, 4.6, -45, SL)
        pipe(v, [(X0, 5, -43.5), (X0, 3.4, -41.6)], .9, SL)
        for z, d in ((-34, 6), (-22, 8), (0, 9), (20, 10)): vine(v, s * 36, 9, z, 'z', s, d, z + s)
        vine(v, s * 24, 26, 38, 'x', -1, 14, s); vine(v, s * 14, 26, 38, 'x', -1, 9, s + 4); bush(v, s * 38, -8, 2.6, seed=s); bush(v, s * 26, -45, 2.2, flowers='FF6FA8', seed=s + 2)
        # steps up to the back wall, like a pyramid
        for i in range(5): bx(v, s * (34 - i * 4), 26 + i * 3, 38, s * 0, 29 + i * 3, 40, S if i % 2 else SL, 'stone')
        bx(v, s * 7.4, 0, -24, s * 8.4, 4.4, -10, SL, 'stone'); bx(v, s * 6, 10.4, 0, s * 7.4, 11.4, 14, G)
    # carved bands on the giant steps, a sun over the gate and one on the back wall
    for i, x in enumerate(range(-33, 33, 3)):
        if abs(x + 1) > 8: bx(v, x, 2 + i % 2, -11, x + 2, 4 + i % 2, -10, T if i % 2 else S)
    for i, x in enumerate(range(-27, 27, 3)):
        if abs(x + 1) > 7: bx(v, x, 9 + i % 2, 13, x + 2, 11 + i % 2, 14, G if i % 2 else SD)
    v.fn((-12, 27, 36), (12, 45, 38), lambda X, Y, Z: (np.hypot(X, Y - 35) < 7) & (np.hypot(X, Y - 35) > 5), G)
    stamp(v, PAW, 0, 31, 38, depth=1, u=.8, pal={'W': G})
    for k in range(12): a = k / 12 * math.tau; pipe(v, [(math.cos(a) * 8, 35 + math.sin(a) * 8, 37.5), (math.cos(a) * 10.4, 35 + math.sin(a) * 10.4, 37.5)], .7, G)
    bx(v, -10, 20.6, -43, 10, 25, -39, S, 'stone'); bx(v, -8, 25, -43, 8, 27, -39, SL, 'stone'); bx(v, -11, 24, -44, 11, 25, -38, G)
    stamp(v, SKULL, 0, 27, -42, depth=2, u=1, pal={'W': 'FFC93C', 'w': 'D8902A', 'K': INK, 'T': 'FFF1C0', 't': 'FFF1C0', 'R': '3BF0D8'}, glow='R')
    for i in range(26): x, z = -32 + 64 * rnd(i, 1), -38 + 26 * rnd(i, 2); bx(v, x, -.9, z, x + 1 + rnd(i) * 3, .1, z + 1 + rnd(i, 5) * 3, (LEAF, LEAFD)[i % 2])


# --- the radio station ------------------------------------------------------------------------------------------------------------
COLOURS['HallTower'] = {'6E7C64': '9DB27A', '465042': '56694A', 'ACB0A0': 'F0E9D2', '525C4E': '64785A', '686052': 'B8A985', '60584C': 'A89A78', '5C6842': 'C9A96A', '525E3A': 'B8965A', 'B24232': 'F04A34', 'D6D6CE': 'FFFFFF'}


@extra('HallTower', pad=(4, 8, 4))
def tower(v, parts):
    O, OD, R, W, SA, SB = '9DB27A', '56694A', 'F04A34', 'FFFFFF', 'DDBE82', 'C4A165'
    camo = ('7C9660', 'B7C68C', '6A8052')
    for i in range(34):                                     # spots of paint on the walls
        s = -1 if i % 2 else 1; z, y, r = -34 + 68 * rnd(i, 3), 5 + 5 * rnd(i, 4), 1.6 + 2 * rnd(i, 5); x = -30 + 60 * rnd(i, 6)
        m = v._sl((s * 32 - 2, y - r, z - r * 1.6), (s * 32 + 2, y + r, z + r * 1.6)); v.c[m][v.kind[m] == 1] = [int(camo[i % 3][k:k + 2], 16) / 255 for k in (0, 2, 4)]
        for zz in (-37, 36):
            if abs(x) > 9: m = v._sl((x - r * 1.6, y - r, zz - 1), (x + r * 1.6, y + r, zz + 1.5)); v.c[m][v.kind[m] == 1] = [int(camo[(i + 1) % 3][k:k + 2], 16) / 255 for k in (0, 2, 4)]
    def bags(x0, x1, z, axis='x', rows=3, y=0):
        for j in range(rows):
            n = int((x1 - x0) / 3)
            for i in range(n + (0 if j % 2 else 0)):
                a = x0 + i * 3 + (1.5 if j % 2 else 0)
                if a + 2.9 > x1 + .1: continue
                c = SA if (i + j) % 2 else SB
                if axis == 'x': bx(v, a, y + j * 1.3, z - 1, a + 2.8, y + (j + 1) * 1.3, z + 1, c); bx(v, a + 2, y + j * 1.3, z - 1, a + 2.8, y + (j + 1) * 1.3, z + 1, 'A98C54')
                else: bx(v, z - 1, y + j * 1.3, a, z + 1, y + (j + 1) * 1.3, a + 2.8, c); bx(v, z - 1, y + j * 1.3, a + 2, z + 1, y + (j + 1) * 1.3, a + 2.8, 'A98C54')
    bags(-30, -8, -39, rows=4); bags(8, 30, -39, rows=4)
    for s in (-1, 1):
        bags(-37, 37, s * 31, 'z', rows=2, y=15)
        for z in (-34, -20, 0, 20, 34): bx(v, s * 31, 0, z - 1, s * 33, 13, z + 1, OD)
        for i in range(9): bx(v, s * 6, i, -39, s * 7.5, i + 1, -37, 'F5C02E' if i % 2 else INK)
        # a flag with a paw, a searchlight
        bx(v, s * 29, 15, -37, s * 30, 32, -36, W); bx(v, s * 21, 23, -37, s * 29, 31, -36, R)
        for (px, py) in ((0, 0), (1, 0), (0, 1), (1, 1), (-1, 2), (.5, 3), (2, 2)): bx(v, s * 25 + px - .5, 24.5 + py, -38, s * 25 + px + .5, 25.5 + py, -37, W)
        bush(v, s * 36, 24, 2.6, seed=s); bush(v, s * 36, -22, 2, seed=s + 3); vine(v, s * 31, 12, 12, 'z', s, 9, s)
        barrel(v, s * 12, -42, 0, R if s > 0 else '3F7FC8')
    bx(v, -10, 12, -39, 10, 17, -38, OD); edge_z(v, -11, 11, 11, 18, -39, 'F0E9D2')
    stamp(v, WAVES, 0, 18, -37, depth=1, u=1.0, pal={'W': 'F5C02E'}); bx(v, -8, 17, -38, 8, 18, -36, OD)
    bx(v, -30, 11, -38, 30, 12, -37, 'F0E9D2')
    # lamps up the mast, a crow's nest
    for y in (21, 30, 39, 48): bx(v, -4, y, -6, 4, y + 1, 2, '56694A')
    for q in (-1, 1): bx(v, q * 3 - .5, 40, -2.5, q * 3 + .5, 42, -1.5, 'FF5A3C', k=2)
    pipe(v, [(0, 48, -2), (0, 57, -2)], .7, W)
    for s in (-1, 1): pipe(v, [(0, 46, -2), (s * 29, 13, 34)], .45, INK); pipe(v, [(0, 46, -2), (s * 29, 13, -34)], .45, INK)


# --- the amber factory --------------------------------------------------------------------------------------------------------------
COLOURS['HallCrystals'] = {'8E5642': 'D2694A', '543A34': '7A3B36', 'B0A490': 'F3E3BF', '4C4648': '5B5470', '706862': 'B5A48E', '665E5A': 'A59480', '544E50': '6A6284', 'A85C34': 'E08038', '70767C': '6E93B0', '6060 60': '7FC0C8', '606862': '7FC0C8'}
WINDOWS['HallCrystals'] = dict(frame='F3E3BF', glass='3E7F92', every=2, sill='F3E3BF')


@extra('HallCrystals', pad=(4, 8, 5))
def crystals(v, parts):
    B, BD, CR, D = 'D2694A', '7A3B36', 'F3E3BF', '5B5470'
    for s in (-1, 1):
        for z in (-39, 38):                                 # light stones at the corners
            for i in range(12): L = 3 if i % 2 else 2; bx(v, s * 36.4, i * 2, z - (0 if z > 0 else 1), s * (36.4 - L), i * 2 + 2, z + (2 if z > 0 else 1), CR); bx(v, s * 34.4, i * 2, z - (L if z > 0 else 1), s * 36.4, i * 2 + 2, z + (1 if z > 0 else L), CR)
        for z in (-22, -6, 10, 25): bx(v, s * 35, 0, z - 1.4, s * 37, 22, z + 1.4, BD); bx(v, s * 35, 22, z - 2, s * 37.6, 23, z + 2, CR)
        bx(v, s * 35, 0, -38, s * 36.4, 2, 38, BD, 'brick'); bx(v, s * 35, 23, -39, s * 37, 24, 39, CR)
        for i in range(19): bx(v, s * 35, 22, -38 + i * 4, s * 36.4, 23, -36 + i * 4, CR)
        for z in (-30, -14, 2, 18, 32): bx(v, s * 35, 20, z - 4, s * 36.4, 21, z + 4, CR); bx(v, s * 35, 21, z - 2, s * 36.4, 22, z + 2, CR)
        for x in (12, 28): bx(v, s * x - 4, 20, -40, s * x + 4, 21, -39, CR); bx(v, s * x - 2, 21, -40, s * x + 2, 22, -39, CR)
        bx(v, s * 7, 0, -41, s * 9, 12, -39, CR); bx(v, s * 20 - 1.4, 0, -41, s * 20 + 1.4, 22, -39, BD); bx(v, s * 9, 0, -40, s * 35, 2, -39, BD, 'brick')
        # the chimneys: rings, soot at the top, a ladder
        x = s * 26; H = 45 + (3 if s > 0 else 0)
        for y, r, c in ((24, 4.6, CR), (32, 3.9, CR), (H - 1, 4.4, CR)): v.fn((x - 6, y, 36), (x + 6, y + 1.4, 48), lambda X, Y, Z: np.hypot(X - x, Z - 41.5) < r, c)
        v.fn((x - 5, H - 6, 36), (x + 5, H - 1, 48), lambda X, Y, Z: (np.hypot(X - x, Z - 41.5) < 3.4), '4A3A40')
        # pipes on the wall, amber that breaks through the bricks
        pipe(v, [(s * 38, 1, -34), (s * 38, 17, -34), (s * 38, 17, -10), (s * 38, 26, -10)], 1.1, 'E08038')
        for y in (5, 11): v.fn((s * 38 - 2, y, -36), (s * 38 + 2, y + 1, -32), lambda X, Y, Z: np.hypot(X - s * 38, Z + 34) < 1.8, D)
        for (z, h, w) in ((10, 12, 2.6), (14, 8, 2), (6, 7, 1.8), (30, 9, 2.2)): crystal(v, s * 36.5, 0, z, h, w, (s * .22, .05 * (z - 10)))
        crystal(v, s * 30, 0, -42, 10, 2.4, (s * .1, -.12)); crystal(v, s * 33.5, 0, -42, 6, 1.7, (s * .3, -.1)); crystal(v, s * 27, 0, -42.5, 5, 1.6, (-s * .2, -.15))
        crystal(v, s * 20, 26, -20 + s * 6, 13, 3, (s * .2, .1)); crystal(v, s * 24, 26, -16 + s * 6, 8, 2.2, (s * .35, .2)); crystal(v, s * 17, 26, -22 + s * 6, 8, 2.2, (-s * .25, -.1))
        bush(v, s * 40, -20, 2.2, seed=s)
        # inside: crystals grow in the corners and hang from the roof
        for (x, z, h) in ((32, -36, 9), (30, -37, 6), (32.5, 36, 8)): crystal(v, s * x, .1 if z < 0 else 8.1, z, h, 1.8, (-s * .15, .1 if z < 0 else -.1))
        for z in (-36, -20, -4, 12, 28): bx(v, s * 20, 22, z, s * 34, 24, z + 2, D)
    for z in (-36, -20, -4, 12, 28): bx(v, -20, 23, z, 20, 24, z + 2, D)
    bx(v, -10, 11, -41, 10, 17, -39, BD); edge_z(v, -11, 11, 11, 18, -41, CR)
    # a cog wheel with an amber heart over the name
    cog = lambda X, Y: (np.hypot(X, Y - 26) < 6.2 + 1.3 * (np.cos(8 * np.arctan2(Y - 26, X)) > .1))
    bx(v, -9, 18, -40, 9, 27, -39, B, 'brick')
    v.fn((-9, 17, -42), (9, 35, -40), lambda X, Y, Z: cog(X, Y), 'F0B22E'); v.fn((-9, 17, -43), (9, 35, -41), lambda X, Y, Z: np.hypot(X, Y - 26) < 4.4, D)
    v.fn((-4, 21, -44), (4, 31, -42), lambda X, Y, Z: np.abs(X) * 1.25 + np.abs(Y - 26) < 3.9, AMBERL, k=2)
    # snow of dust off: ridges of the saw roof in light stone
    for k in range(5): z = -36 + k * 15; bx(v, -35, 32, z + 7.5, 35, 33, z + 10.5, CR)


# --- the lost hotel ------------------------------------------------------------------------------------------------------------------
COLOURS['HallNest'] = {'B08E70': 'F2CF94', '684A3E': 'B4553C', 'D6CAB0': 'FFF6E0', '5C423A': '8A3B44', '7E5C42': 'B98556', '76563E': 'A97648', '7A2C2E': 'C93A46', 'CCBEA0': 'FFF6E0', '963430': 'E5453C', 'A08066': 'E8C084', '6A4A3E': 'B4553C'}
WINDOWS['HallNest'] = dict(frame='FFF6E0', glass='3C7E9A', every=3, sill='FFF6E0', shutter='2F9C8E')


@extra('HallNest', pad=(5, 10, 5))
def nest(v, parts):
    W, C, B, R, T, FL = 'F2CF94', 'FFF6E0', 'B4553C', '8A3B44', '2F9C8E', ('FF6FA8', 'FFD23C', 'FF7A3C')
    for s in (-1, 1):
        for z in (-19, 0, 19):                              # flat pillars between the windows
            bx(v, s * 33.4, 0, z - 1.4, s * 35, 48, z + 1.4, C)
        for y in (15, 31, 47): bx(v, s * 33, y, -40, s * 35.4, y + 1, 40, C); [bx(v, s * 33, y - 1, -38 + i * 4, s * 35, y, -36 + i * 4, C) for i in range(19)]
        bx(v, s * 33, 0, -39, s * 34.6, 5, 39, B, 'brick'); bx(v, s * 9, 0, -41, s * 34, 5, -39, B, 'brick')
        for i in range(24):                                 # big corner stones
            L = 4 if i % 2 else 3; bx(v, s * 35, i * 2, -41, s * (35 - L), i * 2 + 2, -39, C if i % 2 else 'E9DCBC')
        for x in (16,): bx(v, s * x - 1.4, 5, -41, s * x + 1.4, 48, -39.4, C)
        # flower boxes on the balconies, bushes and lamps at the door
        for y in (16, 32):
            for x in (8, 24): planter(v, s * x - 4, -43, s * x + 4, -41, y + 1, T, FL[(x + y) % 3], x)
        planter(v, s * 11, -47, s * 21, -44, 0, B, FL[0], 3); bush(v, s * 25, -45, 2.6, flowers=FL[1], seed=s)
        bush(v, s * 38, -30, 2.6, seed=s); bush(v, s * 38, 24, 3, flowers=FL[2], seed=s + 4)
        vine(v, s * 34.6, 47, 33, 'z', s, 34, s); vine(v, s * 29, 47, -40, 'x', -1, 26, s + 2); vine(v, s * 34.6, 31, -33, 'z', s, 20, s + 7)
        for i in range(10): bx(v, s * 6, i, -41, s * 7, i + 1, -39, C)
        # inside: panelling and a light line on the walls of every floor
        for y in (0, 16, 32): bx(v, s * 31, y, -38, s * 32, y + 4, 38, 'A0562F', 'plank'); bx(v, s * 31, y + 4, -38, s * 32, y + 5, 38, C)
    for y in (15, 31, 47):
        bx(v, -34, y, -42, 34, y + 1, -39, C); bx(v, -34, y, 39, 34, y + 1, 41, C)
        for i in range(17): bx(v, -33 + i * 4, y - 1, -41, -31 + i * 4, y, -39, C)
    for y in (0, 16, 32): bx(v, -32, y, 37, 32, y + 4, 38, 'A0562F', 'plank'); bx(v, -32, y + 4, 37, 32, y + 5, 38, C)
    # a slanting roof of red shingles all round the flat top, little windows in it
    for i in range(5):
        q = 34.4 - i; z = 40.4 - i; c = R if i % 2 else 'A24A52'
        for a in ((-q, -z, q, -z + 1.6), (-q, z - 1.6, q, z), (-q, -z, -q + 1.6, z), (q - 1.6, -z, q, z)): bx(v, a[0], 48 + i, a[1], a[2], 49 + i, a[3], c)
    for x in (-18, 0, 18):
        bx(v, x - 3.4, 48, -41, x + 3.4, 54, -36, W, 'plank'); bx(v, x - 1.6, 49, -42, x + 1.6, 53, -41, 'FFCF7A', k=2); edge_z(v, x - 2.6, 48, x + 2.6, 54, -42, C)
        for i in range(5): bx(v, x - 4.6 + i, 54 + i, -43, x + 4.6 - i, 55 + i, -35, R if i % 2 else 'A24A52')
    for z in (-10, 12):                                     # the two bays on the side: a little tower room with windows
        bx(v, 33, 30, z - 5, 40, 43, z + 5, W, 'plank'); bx(v, 33, 30, z - 6, 41, 31, z + 6, C); bx(v, 33, 33, z - 5.4, 40.4, 34, z + 5.4, C); bx(v, 33, 42, z - 6, 41, 43, z + 6, C)
        for q in (-5, 4): bx(v, 39, 31, z + q, 41, 42, z + q + 1, C)
        v.window((40, 38, z), ((0, 0, -1), (0, 1, 0), (1, 0, 0)), 5, 5, 1.4, C, '3C7E9A', lit=z > 0)
        for i in range(4): bx(v, 33, 43 + i, z - 6 + i, 41 - i * 1.5, 44 + i, z + 6 - i, R if i % 2 else 'A24A52')
        for i in range(3): bx(v, 33, 27 + i, z - 1 - i, 34 + i * 2, 28 + i, z + 1 + i, B)
    # striped awning over the entrance with round bulbs
    for i, x in enumerate(np.arange(-9, 9, 2)):
        c = 'E5453C' if i % 2 == 0 else C
        bx(v, x, 12, -44, x + 2, 13, -41, c); bx(v, x, 11, -48, x + 2, 12, -44, c); bx(v, x + .5, 10, -48.4, x + 1.5, 11, -47.4, 'FFE09A', k=2)


# --- the small places ------------------------------------------------------------------------------------------------------------------
def fresh(key, c):
    """a little more colour than the plain blocks had"""
    if key.startswith('Hall'): return c
    import colorsys
    h, s, v = colorsys.rgb_to_hsv(*[int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    if v < .16 or key.startswith('Prop') and s < .12: return c
    s, v = min(1, s * 1.18), min(1, v * (1.16 if key.startswith('Place') else 1.05))
    return '%02X%02X%02X' % tuple(round(x * 255) for x in colorsys.hsv_to_rgb(h, s, v))


def ivy(v, side, at, y1, drop, wide=2.4, seed=0, flowers=None):
    """leaves on whatever wall there is: side = '-x' '+x' '-z' '+z', at = where along that side, grown on the first bricks from outside"""
    ax = 0 if side[1] == 'x' else 2; other = 2 - ax; pos = side[0] == '+'
    K = v.kind if ax == 0 else v.kind.transpose(2, 1, 0); Cc = v.c if ax == 0 else v.c.transpose(2, 1, 0, 3)
    j0 = lambda q, k: int(math.floor(q / v.b)) - v.lo[k]
    for j in range(j0(at - wide / 2, other), j0(at + wide / 2, other) + 1):
        L = drop * (.45 + .55 * rnd(seed, j)); 
        for y in range(j0(y1, 1), j0(y1 - L, 1), -1):
            if not (0 <= y < K.shape[1] and 0 <= j < K.shape[2]) or rnd(seed, j, y) < .22: continue
            hit = np.flatnonzero(K[:, y, j] == 1)
            if not len(hit): continue
            i = hit[-1] + 1 if pos else hit[0] - 1
            if 0 <= i < K.shape[0]:
                c = flowers if flowers and rnd(j, y, seed + 9) > .9 else (LEAF, LEAFD, LEAFL)[int(rnd(y, j, seed) * 3)]
                K[i, y, j] = 1; Cc[i, y, j] = [int(c[k:k + 2], 16) / 255 for k in (0, 2, 4)]


def tufts(v, box, n, seed=0, flowers=('FFD23C', 'FF6FA8', 'FFFFFF')):
    """grass and flowers on the ground round something: box = x0, z0, x1, z1 (kept free inside)"""
    x0, z0, x1, z1 = box
    for i in range(n):
        s, t = i % 4, rnd(seed, i); o = .6 + 1.6 * rnd(i, seed, 2)
        x, z = ((x0 + (x1 - x0) * t, z0 - o), (x1 + o, z0 + (z1 - z0) * t), (x0 + (x1 - x0) * t, z1 + o), (x0 - o, z0 + (z1 - z0) * t))[s]
        for k in range(3): q = k * 2.1 + i; h = .8 + rnd(i, k); bx(v, x + math.cos(q) * .6 - .25, -.5, z + math.sin(q) * .6 - .25, x + math.cos(q) * .6 + .25, h, z + math.sin(q) * .6 + .25, (LEAF, LEAFL)[k % 2])
        if i % 3 == 0: bx(v, x - .25, -.5, z - .25, x + .25, 1.4, z + .25, LEAFD); bx(v, x - .75, 1.4, z - .25, x + .75, 1.9, z + .25, flowers[i // 3 % 3]); bx(v, x - .25, 1.4, z - .75, x + .25, 1.9, z + .75, flowers[i // 3 % 3])


WINDOWS['PlaceCabin'] = dict(frame='F0DDB4', glass='3C7E9A', every=2, sill='B4553C', shutter='C8553A')
WINDOWS['PlaceBarn'] = dict(frame='FFF6E0', glass='3C7E9A', every=3, sill='FFF6E0')
WINDOWS['PlaceGas'] = dict(frame='E5453C', glass='4FA6C8', every=3, sill='FFFFFF')


@extra('PlaceCabin', pad=(3, 2, 3))
def cabin(v, parts):
    ivy(v, '+x', 6, 12, 10, 4, 1, 'FF6FA8'); ivy(v, '-x', 5, 12, 9, 4, 2); ivy(v, '+z', -6, 11, 9, 5, 3, 'FFD23C')
    for x, z in ((-12, 13), (0, 13.4), (10, 13)): bush(v, x, z, 1.7, flowers='FF6FA8' if x else None, seed=x)
    tufts(v, (-16, -11, 15, 11), 14, 1)


@extra('PlaceBarn', pad=(3, 2, 3))
def barn(v, parts):
    for s in ('-x', '+x'): ivy(v, s, 15, 12, 11, 4, 4, 'FFFFFF'); ivy(v, s, -16, 12, 7, 3, 5)
    ivy(v, '+z', 8, 18, 15, 5, 6)
    tufts(v, (-16, -18, 16, 18), 18, 2)


@extra('PlaceBus', pad=(1, 2, 1))
def bus(v, parts):
    for z, x in ((0, 0),): ivy(v, '+z', -6, 11, 6, 6, 7); ivy(v, '-z', 3, 11, 5, 4, 8, 'FFFFFF')
    tufts(v, (-13, -5, 13, 5), 12, 3)


@extra('PlaceGas', pad=(1, 2, 1))
def gas(v, parts): ivy(v, '+x', 12, 14, 11, 5, 9); ivy(v, '-x', 14, 14, 9, 4, 10, 'FFD23C'); tufts(v, (-18.5, -18, 18.5, 18.5), 12, 4)


@extra('PlaceLightTower', pad=(1, 1, 1))
def lighttower(v, parts):
    ivy(v, '-x', -7, 18, 14, 3, 11); ivy(v, '+z', 8, 16, 13, 3, 12, 'FFFFFF'); tufts(v, (-9, -9, 9, 9), 12, 5)


@extra('PlaceTents', pad=(1, 2, 1))
def tents(v, parts): tufts(v, (-17, -16, 17, 15), 16, 6)


def mine(v, parts):
    for s, z, y in (('-x', 4, 16), ('+x', -4, 16), ('-x', -10, 10), ('+x', 12, 12)): ivy(v, s, z, y, 9, 4, z + y, 'FFD23C')
    ivy(v, '-z', -10, 15, 8, 4, 13); ivy(v, '-z', 11, 14, 9, 4, 14, 'FF6FA8')
    for x, z, h in ((-14, -13, 5), (-16.4, -12, 3.4), (15, -13, 4.4)): crystal(v, x, -.5, z, h, 1.1, (x * .012, -.1))
    tufts(v, (-17, -13, 17, 16), 12, 7)


for k_ in ('PlaceMineA', 'PlaceMineB'): extra(k_, pad=(1, 2, 1))(mine)


@extra('PlaceCage1', pad=(1, 1, 1))
def cage(v, parts): tufts(v, (-9, -6, 9, 9), 10, 8, ('C98BFF', '8E4CE0', 'FFFFFF'))


def skip(where, a):
    """plain blocks the extras make themselves"""
    return where == 'HallLab/Tank1' and a['sh'] == 'B'


@extra('HallLab/Tank1', pad=(0, 0, 0))
def tank(v, parts):
    """a little raptor asleep in the green water (its two red eyes are blocks of the game, at x +-.6, y 7.4, z 12.4)"""
    G, GD, GL, P = '4FA85E', '2F6E48', 'BFE39A', 'F3F0D8'
    v.blob(0, 5.3, 14.9, 1.25, 1.9, 1.5, G, 1, .06); v.blob(0, 4.9, 14.0, .85, 1.5, 1.0, GL, 1, .04)
    pipe(v, [(0, 6.3, 14.6), (0, 7.3, 13.7)], .72, G)
    bx(v, -.9, 6.75, 12.5, .9, 8.25, 14.25, G); bx(v, -.65, 8.25, 12.75, .65, 8.5, 14.25, GD); bx(v, -.65, 6.25, 11.25, .65, 7.05, 13, G); bx(v, -.55, 6, 11.5, .55, 6.25, 13.25, GL)
    for x in (-.55, -.05, .4): bx(v, x, 6, 11.2, x + .25, 6.3, 11.5, P)
    for i, (y, z) in enumerate(((8.4, 14.2), (7.8, 14.9), (7, 15.7), (6, 16.3), (5, 16.4))): bx(v, -.25, y, z - .25, .25, y + .75, z + .35, GD)
    pipe(v, [(0, 4.6, 16), (.3, 3.3, 16.6), (1.4, 2.6, 15.9), (2.2, 2.6, 14.2), (1.8, 2.7, 12.8)], .42, G)
    for s in (-1, 1):
        pipe(v, [(s * 1.1, 4.9, 15), (s * 1.6, 3.8, 14), (s * 1.3, 3, 14.8)], .55, G); bx(v, s * .9, 2.25, 13.5, s * 1.7, 2.75, 15.2, GD)
        pipe(v, [(s * .95, 6, 13.9), (s * 1.15, 5.4, 13.1), (s * .75, 5.5, 12.4)], .3, G); bx(v, s * .6, 5.25, 12, s * .9, 5.5, 12.4, P)


# --- the backs: nobody should see a bare wall ----------------------------------------------------------------------------------------------
BACK = ((-1, 0, 0), (0, 1, 0), (0, 0, -1))


def then(key, fn):
    first = EXTRA[key]
    def both(v, parts): first(v, parts); fn(v, parts)
    EXTRA[key] = both


def fake(v, x, y, z, w, h, frame, glass, lit=False, shutter=None):
    """a window on the outside of a back wall only"""
    v.window((x, y, z + .4), BACK, w, h, .8, frame, glass, lit=lit, shutter=shutter)


def lab_back(v, parts):
    P, D, G = '8E4CE0', '46507A', '3DF0C8'
    for x in (-37, -25, -13, 11, 23, 35): bx(v, x, 0, 39, x + 2.6, 27, 41, D); bx(v, x, 24, 39, x + 2.6, 25, 41, P)
    bx(v, -38, 0, 39, 38, 2, 41, D, 'panel'); bx(v, -38, 12, 39, 38, 13, 41, P)
    v.fn((-10, 13, 39), (10, 28, 42), lambda X, Y, Z: np.abs(np.hypot(X, Y - 18.5) - 7.6) < .9, P); v.fn((-10, 11, 39), (10, 27, 41), lambda X, Y, Z: np.hypot(X, Y - 18.5) < 7, '2C3354')
    stamp(v, PAW, 0, 15, 41, depth=1, face=1, u=1, pal={'W': G}, glow='W')
    for s in (-1, 1): pipe(v, [(s * 18, 0, 41.5), (s * 18, 9, 41.5), (s * 30, 9, 41.5), (s * 30, 28, 41.5)], 1, 'C9CFDF'); fake(v, s * 19, 19, 40, 6, 5, 'FFFFFF', '35A7B8', s > 0); ivy(v, '+z', s * 33, 26, 18, 6, 20 + s); bush(v, s * 24, 43, 2.4, flowers='C98BFF', seed=s)


def plane_back(v, parts):
    Y, D, O, W = 'F0B22E', '4B5C78', 'F0662E', 'F4F6FB'
    bx(v, -36, 0, 39, 36, 2, 41, D, 'panel')
    for x in (-35, -20, 18, 33): bx(v, x, 0, 39, x + 2, 22, 41, D)
    bx(v, -36, 12, 39, 36, 13.5, 40.6, O); bx(v, -36, 14, 39, 36, 15, 40.6, W)
    v.fn((-9, 17, 39), (9, 35, 41), lambda X, Y_, Z: np.hypot(X, Y_ - 26) < 6.6, D); v.fn((-9, 17, 39), (9, 35, 42), lambda X, Y_, Z: np.abs(np.hypot(X, Y_ - 26) - 7) < .9, Y)
    for s in (-1, 1):
        for i, L in enumerate((13, 10, 7)): bx(v, s * 7.6, 27 - i * 2, 39, s * (7.6 + L), 28.5 - i * 2, 41, W if i % 2 == 0 else O)
        fake(v, s * 27, 7, 40, 7, 5, Y, '4FA6C8', s > 0); ivy(v, '+z', s * 12, 22, 14, 5, 30 + s); bush(v, s * 24, 42.6, 2.2, seed=s + 1); barrel(v, s * 31, 43, 0, O if s > 0 else '2F7FD0')
    stamp(v, PAW, 0, 22.4, 41, depth=1, face=1, u=.9, pal={'W': W})


def crystals_back(v, parts):
    B, BD, CR, D = 'D2694A', '7A3B36', 'F3E3BF', '5B5470'
    bx(v, -35, 0, 39, 35, 2, 40.6, BD, 'brick')
    for x in (-13, -1, 11): bx(v, x, 0, 39, x + 2.4, 22, 40.6, BD)
    for x in (-7, 5.4): fake(v, x + .6, 12, 40, 6, 9, CR, '3E7F92', x > 0)
    for s in (-1, 1):
        crystal(v, s * 17.5, 0, 42, 12, 2.6, (s * .1, .14)); crystal(v, s * 14, 0, 42, 7, 1.9, (-s * .15, .15)); ivy(v, '+z', s * 32, 22, 15, 5, 40 + s); bush(v, s * 34, 43, 2.2, seed=s)


def nest_back(v, parts):
    C, T = 'FFF6E0', '2F9C8E'
    for y in (8, 24, 40):
        for i, x in enumerate((-26, -13, 13, 26)): fake(v, x, y, 40, 5, 6.5, C, '3C7E9A', (i + y // 8) % 3 == 0, T)
    for x in (-20.6, -.7, 19.2): bx(v, x, 0, 39, x + 1.6, 48, 41, C)
    bx(v, -34, 0, 39, 34, 5, 40.6, 'B4553C', 'brick')
    for y in (16, 32):                                      # an iron fire escape
        bx(v, -9, y, 40, 9, y + 1, 44, '3A3F52'); bx(v, -9, y + 3, 43, 9, y + 4, 44, '3A3F52')
        for x in range(-9, 10, 3): bx(v, x, y, 43, x + 1, y + 4, 44, '3A3F52')
        pipe(v, [(-7, y - 15, 42), (7, y, 42)], .8, '3A3F52')
    ivy(v, '+z', -31, 47, 36, 5, 50, 'FF6FA8'); ivy(v, '+z', 31, 47, 26, 5, 51)
    for x in (-26, -14, 16, 28): bush(v, x, 43, 2.3, flowers=('FFD23C', 'FF6FA8')[x % 4 // 2], seed=x)


def temple_back(v, parts):
    for x, d in ((-24, 20), (-8, 28), (9, 24), (25, 18)): ivy(v, '+z', x, 38, d, 6, x + 60, 'FF6FA8')
    for i, x in enumerate(range(-33, 33, 4)): bx(v, x, 9, 39, x + 2, 10, 41.4, '3BC4AE' if i % 2 else 'F0B22E')
    for x in (-28, -10, 12, 30): bush(v, x, 43, 2.5, seed=x)


def tower_back(v, parts):
    for s in (-1, 1): ivy(v, '+z', s * 20, 13, 11, 6, 70 + s); bush(v, s * 27, 40, 2.4, seed=s); bx(v, s * 10, 0, 37, s * 12, 13, 39, '56694A')
    bx(v, -30, 11, 37, 30, 12, 38.4, 'F0E9D2'); stamp(v, PAW, 0, 2.4, 37.4, depth=1, face=1, u=1, pal={'W': 'F04A34'})


for k_, f_ in (('HallLab', lab_back), ('HallPlane', plane_back), ('HallCrystals', crystals_back), ('HallNest', nest_back), ('HallTemple', temple_back), ('HallTower', tower_back)): then(k_, f_)
