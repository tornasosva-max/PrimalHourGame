"""Shipwreck Bay creatures (v124). Run in Blender after voxel_kit.py, kit_shapes.py and themed_dinos.py:
    objs, rigs = build_pirate()
    export_theme("Pirate", objs, rigs, base_dir)      # -> dinos_Pirate.glb / _pieces.json / _rigs.json

They no longer have to be dinosaurs, just big prehistoric creatures. Each one keeps the rig of the
species it replaces (same motors, so the server AI and the client animation work unchanged), but the
body is its own:
  Parasaurolophus  -> Colossus Penguin   upright, flipper arms, orange beak, a captain's tricorn
  Gallimimus       -> Terror Bird        long legs, a huge hooked beak, a red bandana, a feather plume
  Triceratops      -> Archelon           a giant sea turtle with a little palm island on its shell
  Pteranodon       -> Giant Parrot       a macaw: red body, yellow and blue wings, a long tail
  Deinosuchus      -> Megalodon          a land shark on stubby legs: dorsal fin, teeth, an eye patch
  Utahraptor       -> Bone Buccaneer     a skeleton raptor with green glowing eyes, a bandana and a cutlass
  Therizinosaurus  -> Gigantopithecus    a giant pirate ape: knuckle-walker, tricorn, sash, gold earring
Same conventions as themed_dinos.py: root space, -Z forward, ground at y = -HipHeight, studs.
"""
import math

SPECIES.update({
    "Parasaurolophus": {"Form": "Biped", "Size": 9, "Look": {}},
    "Gallimimus": {"Form": "Biped", "Size": 5, "Look": {}},
})

PIRATE_SPECIES = ["Parasaurolophus", "Gallimimus", "Triceratops", "Pteranodon", "Deinosuchus", "Utahraptor", "Therizinosaurus"]

PIRATE_NAMES = {
    "Parasaurolophus": "Colossus Penguin", "Gallimimus": "Terror Bird", "Triceratops": "Archelon",
    "Pteranodon": "Giant Parrot", "Deinosuchus": "Megalodon", "Utahraptor": "Bone Buccaneer",
    "Therizinosaurus": "Gigantopithecus",
}

PAL["Pirate"] = {
    "Parasaurolophus": dict(P=rgb(46, 50, 62), B=rgb(248, 248, 244), A=rgb(250, 146, 40), A2=rgb(246, 202, 72)),
    "Gallimimus": dict(P=rgb(70, 112, 180), B=rgb(238, 226, 196), A=rgb(212, 56, 50), A2=rgb(250, 200, 60)),
    "Triceratops": dict(P=rgb(116, 152, 134), B=rgb(232, 214, 160), A=rgb(104, 128, 78), A2=rgb(80, 100, 60)),
    "Pteranodon": dict(P=rgb(214, 48, 44), B=rgb(248, 244, 236), A=rgb(250, 202, 50), A2=rgb(48, 108, 218)),
    "Deinosuchus": dict(P=rgb(104, 126, 148), B=rgb(242, 242, 238), A=rgb(30, 30, 34), A2=rgb(150, 40, 46)),
    "Utahraptor": dict(P=rgb(240, 232, 212), B=rgb(46, 50, 48), A=rgb(200, 44, 44), A2=rgb(250, 246, 236), G=rgb(120, 255, 150)),
    "Therizinosaurus": dict(P=rgb(176, 98, 50), B=rgb(228, 178, 128), A=rgb(70, 50, 44), A2=rgb(236, 190, 70)),
}

HAT, GOLD, RED, STEEL = rgb(40, 36, 44), rgb(236, 190, 70), rgb(204, 48, 46), rgb(196, 204, 212)


# ------------------------------------------------------------------------------------------------
# pirate gear

def tricorn(sh, cx, y, cz, w):
    """a captain's tricorn sitting on y, w wide: crown, three turned-up brims (point to the front),
    gold trim and a skull badge"""
    cb(sh, cx, y + w * 0.16, cz, w * 0.5, w * 0.3, w * 0.46, HAT)
    cb(sh, cx, y + w * 0.03, cz, w * 0.96, w * 0.06, w * 0.86, HAT)
    # back brim (along X) and the two side brims meeting in a point at the front, turned up high
    cb(sh, cx, y + w * 0.19, cz + w * 0.36, w * 1.08, w * 0.34, w * 0.08, HAT)
    cb(sh, cx, y + w * 0.37, cz + w * 0.36, w * 1.08, w * 0.03, w * 0.09, GOLD)
    for sx in (-1, 1):
        sh.cbox(cx + sx * w * 0.27, y + w * 0.19, cz - w * 0.1, w * 0.08, w * 0.34, w * 1.05, HAT, ry=sx * 32, studs=False)
        sh.cbox(cx + sx * w * 0.27, y + w * 0.37, cz - w * 0.1, w * 0.09, w * 0.03, w * 1.05, GOLD, ry=sx * 32, studs=False)
    # skull badge on the front point
    cb(sh, cx, y + w * 0.24, cz - w * 0.55, w * 0.14, w * 0.12, w * 0.03, W_)
    cb(sh, cx, y + w * 0.16, cz - w * 0.55, w * 0.09, w * 0.05, w * 0.03, W_)


def bandana(sh, cx, y_top, cz, w, l, u, col, dot=W_):
    """a head scarf with polka dots, knotted at the back with two tails"""
    cb(sh, cx, y_top + 0.02 * u, cz, w + 0.03 * u, 0.05 * u, l + 0.03 * u, col)
    for sx in (-1, 1):
        cb(sh, cx + sx * (w / 2 + 0.012 * u), y_top - 0.02 * u, cz + l * 0.1, 0.02 * u, 0.06 * u, l * 0.7, col)
    for (dx, dz) in ((-0.25, -0.25), (0.22, -0.1), (-0.05, 0.12), (0.26, 0.3), (-0.3, 0.32)):
        cb(sh, cx + dx * w, y_top + 0.048 * u, cz + dz * l, 0.05 * u, 0.008 * u, 0.05 * u, dot)
    kz = cz + l / 2 + 0.03 * u
    cb(sh, cx, y_top - 0.01 * u, kz, 0.08 * u, 0.07 * u, 0.06 * u, col)
    sh.cbox(cx - 0.035 * u, y_top - 0.09 * u, kz + 0.04 * u, 0.06 * u, 0.13 * u, 0.025 * u, col, rx=-30, ry=-15, studs=False)
    sh.cbox(cx + 0.035 * u, y_top - 0.1 * u, kz + 0.05 * u, 0.06 * u, 0.15 * u, 0.025 * u, col, rx=-40, ry=15, studs=False)


def front_eyes(sh, y, z_face, gap, size):
    """two eyes on a flat front face (apes look forward)"""
    for sx in (-1, 1):
        cb(sh, sx * gap, y, z_face - size * 0.08, size, size * 0.85, size * 0.16, W_)
        cb(sh, sx * gap, y - size * 0.06, z_face - size * 0.2, size * 0.5, size * 0.55, size * 0.1, K_)
        cb(sh, sx * gap + size * 0.12, y + size * 0.14, z_face - size * 0.27, size * 0.16, size * 0.16, size * 0.06, W_)


# ------------------------------------------------------------------------------------------------
# the creatures

def penguin(d):
    """Parasaurolophus -> Colossus Penguin"""
    u = d.s
    d.hip = 0.3 * u
    BLK, WHT, ORG, YEL = d.P, d.B, d.A, d.A2
    b = d.piece("Body", "Pelvis", "Body")
    cb(b, 0, 0.22 * u, 0.01 * u, 0.62 * u, 0.76 * u, 0.54 * u, BLK)
    cb(b, 0, 0.64 * u, 0.02 * u, 0.5 * u, 0.1 * u, 0.44 * u, BLK)
    cb(b, 0, -0.19 * u, 0.01 * u, 0.52 * u, 0.08 * u, 0.46 * u, BLK)
    be = d.piece("Belly", "Body", "Belly")
    cb(be, 0, 0.18 * u, -0.265 * u, 0.46 * u, 0.68 * u, 0.04 * u, WHT)
    cb(be, 0, -0.19 * u, -0.2 * u, 0.4 * u, 0.08 * u, 0.1 * u, WHT)
    cb(be, 0, 0.53 * u, -0.27 * u, 0.4 * u, 0.08 * u, 0.05 * u, YEL)
    # the captain's coat buttons
    for sx in (-1, 1):
        for k in range(3):
            cb(be, sx * 0.08 * u, 0.06 * u + k * 0.13 * u, -0.29 * u, 0.05 * u, 0.05 * u, 0.03 * u, GOLD)
    # neck + head
    n = d.piece("NeckPart", "Pelvis", "Body", "Neck", (0, 0.62 * u, 0))
    cb(n, 0, 0.71 * u, -0.02 * u, 0.42 * u, 0.08 * u, 0.38 * u, BLK)
    sk = d.piece("Skull", "NeckPart", "Head", "Head", (0, 0.7 * u, -0.02 * u))
    cb(sk, 0, 0.9 * u, -0.06 * u, 0.46 * u, 0.36 * u, 0.42 * u, BLK)
    for sx in (-1, 1):
        cb(sk, sx * 0.235 * u, 0.8 * u, 0.04 * u, 0.012 * u, 0.12 * u, 0.14 * u, YEL)
        big_eye(sk, sx, sx * 0.23 * u, 0.94 * u, -0.12 * u, 0.13 * u)
    cb(sk, 0, 0.86 * u, -0.37 * u, 0.14 * u, 0.08 * u, 0.22 * u, ORG)
    cb(sk, 0, 0.84 * u, -0.5 * u, 0.08 * u, 0.06 * u, 0.06 * u, shade(ORG, 0.88))
    jw = d.piece("Jaw", "Skull", "Head", "Jaw", (0, 0.8 * u, -0.26 * u))
    cb(jw, 0, 0.795 * u, -0.36 * u, 0.11 * u, 0.05 * u, 0.2 * u, shade(ORG, 0.84))
    tricorn(sk, 0, 1.08 * u, -0.06 * u, 0.5 * u)
    # flippers with gold epaulettes
    for side, key in ((-1, "ArmL"), (1, "ArmR")):
        a = d.piece(key, "Pelvis", "Body", key, (side * 0.3 * u, 0.52 * u, 0))
        a.cbox(side * 0.335 * u, 0.26 * u, 0, 0.07 * u, 0.52 * u, 0.2 * u, BLK, rz=side * 12, studs=False)
        a.cbox(side * 0.31 * u, 0.24 * u, 0, 0.03 * u, 0.4 * u, 0.14 * u, WHT, rz=side * 12, studs=False)
        cb(a, side * 0.33 * u, 0.56 * u, 0, 0.16 * u, 0.05 * u, 0.22 * u, GOLD)
        for k in range(3):
            cb(a, side * 0.41 * u, 0.515 * u, -0.07 * u + k * 0.07 * u, 0.02 * u, 0.05 * u, 0.025 * u, GOLD)
    # short orange legs, big flat feet
    for side, key in ((-1, "LegL"), (1, "LegR")):
        g = d.piece(key, "Pelvis", "Body", key, (side * 0.13 * u, -0.2 * u, 0))
        cb(g, side * 0.13 * u, -0.245 * u, 0, 0.1 * u, 0.07 * u, 0.1 * u, ORG)
        cb(g, side * 0.14 * u, -0.285 * u, -0.07 * u, 0.18 * u, 0.03 * u, 0.26 * u, ORG)
    t = d.piece("Tail1", "Pelvis", "Tail", "Tail1", (0, -0.15 * u, 0.27 * u))
    cb(t, 0, -0.17 * u, 0.33 * u, 0.2 * u, 0.05 * u, 0.12 * u, BLK)


def terror_bird(d):
    """Gallimimus -> Terror Bird"""
    u = d.s
    d.hip = 0.9 * u
    P, P2, B, RD, YL = d.P, d.P2, d.B, d.A, d.A2
    BEAK = rgb(244, 186, 64)
    b = d.piece("Body", "Pelvis", "Body")
    cb(b, 0, 0.04 * u, 0.02 * u, 0.44 * u, 0.42 * u, 0.62 * u, P)
    cb(b, 0, 0.0, -0.3 * u, 0.38 * u, 0.34 * u, 0.1 * u, P)
    cb(b, 0, 0.27 * u, 0.04 * u, 0.3 * u, 0.06 * u, 0.46 * u, P2)
    be = d.piece("Belly", "Body", "Belly")
    cb(be, 0, -0.18 * u, 0.0, 0.34 * u, 0.04 * u, 0.5 * u, B)
    cb(be, 0, -0.04 * u, -0.355 * u, 0.3 * u, 0.24 * u, 0.03 * u, B)
    n = d.piece("NeckPart", "Pelvis", "Body", "Neck", (0, 0.12 * u, -0.3 * u))
    cb(n, 0, 0.3 * u, -0.36 * u, 0.2 * u, 0.36 * u, 0.2 * u, P)
    cb(n, 0, 0.56 * u, -0.42 * u, 0.18 * u, 0.2 * u, 0.18 * u, P)
    cb(n, 0, 0.36 * u, -0.465 * u, 0.14 * u, 0.3 * u, 0.03 * u, B)
    sk = d.piece("Skull", "NeckPart", "Head", "Head", (0, 0.64 * u, -0.44 * u))
    cb(sk, 0, 0.76 * u, -0.46 * u, 0.26 * u, 0.26 * u, 0.3 * u, P)
    cb(sk, 0, 0.79 * u, -0.76 * u, 0.18 * u, 0.16 * u, 0.32 * u, BEAK)
    cb(sk, 0, 0.74 * u, -0.94 * u, 0.12 * u, 0.18 * u, 0.08 * u, shade(BEAK, 0.86))
    for sx in (-1, 1):
        cb(sk, sx * 0.05 * u, 0.872 * u, -0.86 * u, 0.03 * u, 0.006 * u, 0.04 * u, shade(BEAK, 0.5))
        big_eye(sk, sx, sx * 0.13 * u, 0.8 * u, -0.5 * u, 0.11 * u)
    jw = d.piece("Jaw", "Skull", "Head", "Jaw", (0, 0.7 * u, -0.58 * u))
    cb(jw, 0, 0.68 * u, -0.75 * u, 0.14 * u, 0.06 * u, 0.3 * u, shade(BEAK, 0.8))
    bandana(sk, 0, 0.89 * u, -0.46 * u, 0.26 * u, 0.3 * u, u, RD)
    for side, key in ((-1, "ArmL"), (1, "ArmR")):
        a = d.piece(key, "Pelvis", "Body", key, (side * 0.22 * u, 0.14 * u, -0.12 * u))
        a.cbox(side * 0.245 * u, 0.04 * u, 0.0, 0.05 * u, 0.26 * u, 0.3 * u, P2, rx=-15, studs=False)
        cb(a, side * 0.25 * u, -0.1 * u, 0.1 * u, 0.05 * u, 0.06 * u, 0.12 * u, YL)
    for side, key in ((-1, "LegL"), (1, "LegR")):
        g = d.piece(key, "Pelvis", "Body", key, (side * 0.13 * u, -0.1 * u, 0.08 * u))
        cx = side * 0.14 * u
        cb(g, cx, -0.26 * u, 0.08 * u, 0.15 * u, 0.34 * u, 0.2 * u, P)
        cb(g, cx, -0.63 * u, 0.12 * u, 0.07 * u, 0.42 * u, 0.07 * u, BEAK)
        cb(g, cx, -0.88 * u, 0.03 * u, 0.16 * u, 0.04 * u, 0.22 * u, BEAK)
        for k in (-1, 0, 1):
            cb(g, cx + k * 0.05 * u, -0.885 * u, -0.1 * u, 0.03 * u, 0.03 * u, 0.05 * u, W_)
    # a tail plume: blue, red, yellow feathers fanning up behind
    t1 = d.piece("Tail1", "Pelvis", "Tail", "Tail1", (0, 0.12 * u, 0.32 * u))
    cb(t1, 0, 0.14 * u, 0.42 * u, 0.3 * u, 0.12 * u, 0.2 * u, P2)
    t2 = d.piece("Tail2", "Tail1", "Tail", "Tail2", (0, 0.16 * u, 0.52 * u))
    t2.cbox(0, 0.2 * u, 0.6 * u, 0.34 * u, 0.06 * u, 0.2 * u, RD, rx=-20, studs=False)
    t3 = d.piece("Tail3", "Tail2", "Tail", "Tail3", (0, 0.22 * u, 0.68 * u))
    t3.cbox(-0.08 * u, 0.27 * u, 0.76 * u, 0.12 * u, 0.05 * u, 0.2 * u, YL, rx=-30, ry=-12, studs=False)
    t3.cbox(0.08 * u, 0.27 * u, 0.76 * u, 0.12 * u, 0.05 * u, 0.2 * u, YL, rx=-30, ry=12, studs=False)
    t3.cbox(0, 0.29 * u, 0.78 * u, 0.1 * u, 0.05 * u, 0.24 * u, P, rx=-34, studs=False)


def archelon(d):
    """Triceratops -> Archelon, a giant sea turtle with a small palm island on its shell"""
    u = d.s
    d.hip = 0.3 * u
    SKIN, PLAS, SHELL, SHELL2 = d.P, d.B, d.A, d.A2
    RIM = rgb(206, 186, 120)
    b = d.piece("Body", "Pelvis", "Body")
    cb(b, 0, -0.08 * u, 0, 0.84 * u, 0.06 * u, 1.04 * u, RIM)
    for k in range(10):
        z = -0.47 * u + k * 0.104 * u
        for sx in (-1, 1):
            cb(b, sx * 0.41 * u, -0.08 * u, z, 0.03 * u, 0.062 * u, 0.05 * u, shade(RIM, 0.85))
    cb(b, 0, 0.0, 0, 0.78 * u, 0.1 * u, 0.98 * u, SHELL)
    cb(b, 0, 0.1 * u, 0, 0.68 * u, 0.1 * u, 0.86 * u, SHELL)
    cb(b, 0, 0.19 * u, 0, 0.54 * u, 0.08 * u, 0.7 * u, SHELL)
    cb(b, 0, 0.26 * u, 0, 0.36 * u, 0.06 * u, 0.5 * u, SHELL)
    # darker plates on the dome
    for z in (-0.18, 0.0, 0.18):
        cb(b, 0, 0.297 * u, z * u, 0.2 * u, 0.015 * u, 0.13 * u, SHELL2)
    for sx in (-1, 1):
        for z in (-0.26, 0.0, 0.26):
            cb(b, sx * 0.23 * u, 0.235 * u, z * u, 0.1 * u, 0.015 * u, 0.15 * u, SHELL2)
        for z in (-0.32, -0.1, 0.12, 0.34):
            cb(b, sx * 0.3 * u, 0.155 * u, z * u, 0.08 * u, 0.015 * u, 0.13 * u, SHELL2)
    # barnacles round the edge of the shell
    for (x, z) in ((0.36, -0.3), (-0.35, 0.1), (0.33, 0.36), (-0.3, -0.38), (0.1, 0.46), (-0.14, -0.46)):
        cb(b, x * u, 0.06 * u, z * u, 0.035 * u, 0.04 * u, 0.035 * u, rgb(236, 232, 220))
    # the island: a patch of sand, a little palm, coconuts and a treasure chest
    sand = rgb(234, 214, 162)
    cb(b, 0.02 * u, 0.305 * u, 0.04 * u, 0.3 * u, 0.03 * u, 0.34 * u, sand)
    cb(b, -0.02 * u, 0.33 * u, 0.04 * u, 0.2 * u, 0.02 * u, 0.22 * u, sand)
    bark = (rgb(176, 136, 90), rgb(150, 112, 74))
    tx, tz, y = 0.04 * u, 0.1 * u, 0.34 * u
    for k in range(5):
        cb(b, tx + k * 0.012 * u, y + 0.03 * u, tz - k * 0.012 * u, 0.04 * u, 0.06 * u, 0.04 * u, bark[k % 2])
        y += 0.06 * u
    top = (tx + 0.06 * u, y, tz - 0.06 * u)
    cb(b, top[0], top[1] + 0.01 * u, top[2], 0.06 * u, 0.04 * u, 0.06 * u, rgb(78, 160, 70))
    Lf = 0.17 * u
    for k in range(7):
        phi = k / 7 * 360 + 10
        dx, dz = math.sin(math.radians(phi)), math.cos(math.radians(phi))
        cx = top[0] + dx * Lf / 2 * math.cos(math.radians(28))
        cz = top[2] + dz * Lf / 2 * math.cos(math.radians(28))
        cy = top[1] - Lf / 2 * math.sin(math.radians(28))
        b.cbox(cx, cy, cz, 0.055 * u, 0.012 * u, Lf, (rgb(74, 164, 66) if k % 2 else rgb(96, 182, 78)), rx=28, ry=phi, studs=False)
    for k in range(3):
        a = k * 2.1
        cb(b, top[0] + math.cos(a) * 0.03 * u, top[1] - 0.03 * u, top[2] + math.sin(a) * 0.03 * u, 0.025 * u, 0.025 * u, 0.025 * u, rgb(112, 78, 46))
    cb(b, -0.09 * u, 0.36 * u, -0.06 * u, 0.08 * u, 0.04 * u, 0.055 * u, rgb(140, 92, 54))
    cb(b, -0.09 * u, 0.385 * u, -0.06 * u, 0.085 * u, 0.012 * u, 0.06 * u, GOLD)
    be = d.piece("Belly", "Body", "Belly")
    cb(be, 0, -0.13 * u, 0, 0.66 * u, 0.04 * u, 0.84 * u, PLAS)
    # neck and head with a hooked beak
    n = d.piece("NeckPart", "Pelvis", "Body", "Neck", (0, -0.02 * u, -0.46 * u))
    cb(n, 0, -0.02 * u, -0.55 * u, 0.2 * u, 0.16 * u, 0.2 * u, SKIN)
    sk = d.piece("Skull", "NeckPart", "Head", "Head", (0, 0.0, -0.62 * u))
    cb(sk, 0, 0.03 * u, -0.72 * u, 0.26 * u, 0.2 * u, 0.24 * u, SKIN)
    cb(sk, 0, 0.02 * u, -0.87 * u, 0.16 * u, 0.1 * u, 0.08 * u, shade(SKIN, 0.72))
    cb(sk, 0, -0.02 * u, -0.9 * u, 0.1 * u, 0.06 * u, 0.04 * u, shade(SKIN, 0.6))
    for (x, z) in ((-0.06, -0.68), (0.05, -0.74), (0.0, -0.64), (-0.03, -0.79)):
        cb(sk, x * u, 0.132 * u, z * u, 0.05 * u, 0.01 * u, 0.04 * u, shade(SKIN, 0.82))
    for sx in (-1, 1):
        big_eye(sk, sx, sx * 0.13 * u, 0.06 * u, -0.76 * u, 0.08 * u)
    jw = d.piece("Jaw", "Skull", "Head", "Jaw", (0, -0.04 * u, -0.66 * u))
    cb(jw, 0, -0.08 * u, -0.76 * u, 0.22 * u, 0.04 * u, 0.2 * u, shade(SKIN, 0.9))
    # flippers: a broad paddle swept back and a stump it walks on
    for key, sx, sz in (("LegFL", -1, -1), ("LegFR", 1, -1), ("LegBL", -1, 1), ("LegBR", 1, 1)):
        front = sz < 0
        lp = (sx * (0.34 if front else 0.3) * u, -0.06 * u, (-0.3 if front else 0.34) * u)
        g = d.piece(key, "Pelvis", "Body", key, lp)
        pl = (0.38 if front else 0.24) * u
        g.cbox(lp[0] + sx * pl * 0.45, -0.1 * u, lp[2] + 0.03 * u, pl, 0.04 * u, (0.17 if front else 0.13) * u, SKIN, ry=sx * -20, studs=False)
        cb(g, lp[0] + sx * 0.08 * u, -0.2 * u, lp[2], 0.12 * u, 0.2 * u, 0.12 * u, SKIN)
        cb(g, lp[0] + sx * 0.08 * u, -0.29 * u, lp[2] - 0.02 * u, 0.15 * u, 0.02 * u, 0.16 * u, shade(SKIN, 0.82))
        cb(g, lp[0] + sx * pl * 0.6, -0.077 * u, lp[2] + 0.03 * u, 0.06 * u, 0.006 * u, 0.05 * u, shade(SKIN, 0.82))
    t = d.piece("Tail1", "Pelvis", "Tail", "Tail1", (0, -0.06 * u, 0.5 * u))
    cb(t, 0, -0.08 * u, 0.56 * u, 0.1 * u, 0.06 * u, 0.12 * u, SKIN)


def parrot(d):
    """Pteranodon -> Giant Parrot"""
    u = d.s
    L, W, H = 0.48 * u, 0.26 * u, 0.26 * u
    d.hip = 0.38 * u
    RD, FACE, YL, BL = d.P, d.B, d.A, d.A2
    BEAK = rgb(232, 224, 206)
    zf, zb = -L / 2, L / 2
    b = d.piece("Body", "Pelvis", "Body")
    cb(b, 0, 0, 0, W, H, L, RD)
    cb(b, 0, 0.02 * u, zf - 0.03 * u, W * 0.86, H * 0.86, 0.06 * u, RD)
    cb(b, 0, H / 2 + 0.01 * u, 0.04 * u, W * 0.6, 0.02 * u, L * 0.6, shade(RD, 0.86))
    be = d.piece("Belly", "Body", "Belly")
    cb(be, 0, -H / 2 - 0.01 * u, 0, W * 0.7, 0.02 * u, L * 0.7, shade(RD, 0.82))
    span, chord = 1.0 * u, 0.36 * u
    for side, key in ((-1, "WingL"), (1, "WingR")):
        wp = (side * W / 2, 0.04 * u, zf + L * 0.3)
        wg = d.piece(key, "Pelvis", "Body", key, wp)
        n = 6
        for k in range(n):
            x0 = wp[0] + side * k * span / n
            x1 = wp[0] + side * (k + 1) * span / n
            c = chord * (1 - k / n * 0.5)
            col = RD if k < 2 else (YL if k < 3 else BL)
            wg.box(min(x0, x1), wp[1] - 0.015 * u, wp[2] - 0.04 * u, max(x0, x1), wp[1] + 0.015 * u, wp[2] - 0.04 * u + c, col)
            wg.box(min(x0, x1), wp[1] - 0.01 * u, wp[2] - 0.06 * u, max(x0, x1), wp[1] + 0.035 * u, wp[2] - 0.02 * u, RD if k < 3 else shade(BL, 0.9))
            if k >= 2:
                # separate flight feathers along the trailing edge
                fx0, fx1 = min(x0, x1) + span / n * 0.12, max(x0, x1) - span / n * 0.12
                wg.box(fx0, wp[1] - 0.012 * u, wp[2] - 0.04 * u + c, fx1, wp[1] + 0.012 * u, wp[2] - 0.04 * u + c + 0.07 * u, shade(BL, 0.78) if k > 2 else YL)
    n = d.piece("NeckPart", "Pelvis", "Body", "Neck", (0, 0.06 * u, zf))
    cb(n, 0, 0.12 * u, zf - 0.06 * u, W * 0.62, 0.18 * u, 0.14 * u, RD)
    sk = d.piece("Skull", "NeckPart", "Head", "Head", (0, 0.14 * u, zf - 0.1 * u))
    cb(sk, 0, 0.24 * u, zf - 0.16 * u, 0.2 * u, 0.2 * u, 0.22 * u, RD)
    for sx in (-1, 1):
        cb(sk, sx * 0.104 * u, 0.22 * u, zf - 0.22 * u, 0.01 * u, 0.11 * u, 0.11 * u, FACE)
        for k in range(3):
            cb(sk, sx * 0.11 * u, 0.19 * u + k * 0.03 * u, zf - 0.25 * u + (k % 2) * 0.03 * u, 0.004 * u, 0.008 * u, 0.04 * u, shade(RD, 0.7))
        big_eye(sk, sx, sx * 0.109 * u, 0.25 * u, zf - 0.19 * u, 0.065 * u)
    cb(sk, 0, 0.23 * u, zf - 0.31 * u, 0.12 * u, 0.12 * u, 0.1 * u, BEAK)
    cb(sk, 0, 0.17 * u, zf - 0.36 * u, 0.08 * u, 0.1 * u, 0.04 * u, shade(BEAK, 0.85))
    jw = d.piece("Jaw", "Skull", "Head", "Jaw", (0, 0.17 * u, zf - 0.25 * u))
    cb(jw, 0, 0.15 * u, zf - 0.31 * u, 0.1 * u, 0.05 * u, 0.1 * u, K_)
    # a blue crown tuft
    cb(sk, 0, 0.35 * u, zf - 0.12 * u, 0.08 * u, 0.03 * u, 0.1 * u, shade(RD, 1.1))
    grey = rgb(110, 110, 118)
    for side, key in ((-1, "LegL"), (1, "LegR")):
        lp = (side * W * 0.3, -H * 0.4, zb - L * 0.2)
        g = d.piece(key, "Pelvis", "Body", key, lp)
        cb(g, lp[0], (-H * 0.4 - d.hip) / 2, lp[2], 0.05 * u, d.hip - H * 0.4, 0.05 * u, grey)
        cb(g, lp[0], -d.hip + 0.015 * u, lp[2] - 0.03 * u, 0.09 * u, 0.03 * u, 0.1 * u, grey)
        cb(g, lp[0], -d.hip + 0.015 * u, lp[2] + 0.04 * u, 0.06 * u, 0.03 * u, 0.06 * u, grey)
        cb(g, lp[0], -H * 0.4 - 0.01 * u, lp[2], 0.07 * u, 0.04 * u, 0.07 * u, GOLD)       # a gold leg ring
    t = d.piece("Tail1", "Pelvis", "Tail", "Tail1", (0, 0, zb))
    cb(t, 0, -0.01 * u, zb + 0.18 * u, 0.12 * u, 0.03 * u, 0.36 * u, RD)
    cb(t, 0, -0.005 * u, zb + 0.4 * u, 0.08 * u, 0.025 * u, 0.12 * u, BL)
    for sx in (-1, 1):
        cb(t, sx * 0.07 * u, -0.012 * u, zb + 0.14 * u, 0.04 * u, 0.02 * u, 0.2 * u, BL)


def land_shark(d):
    """Deinosuchus -> Megalodon, a land shark on stubby legs with an eye patch"""
    u = d.s
    W, H, L = 0.38 * u, 0.34 * u, 0.86 * u
    d.hip = 0.26 * u
    GREY, WHITE, DARK, MOUTH = d.P, d.B, d.A, d.A2
    FIN = shade(GREY, 0.9)
    zf, zb = -L / 2, L / 2
    b = d.piece("Body", "Pelvis", "Body")
    cb(b, 0, 0.0, 0.0, W, H, L * 0.7, GREY)
    cb(b, 0, 0.0, zf + 0.06 * u, W * 0.9, H * 0.9, 0.12 * u, GREY)
    cb(b, 0, 0.01 * u, zb - 0.06 * u, W * 0.8, H * 0.8, 0.12 * u, GREY)
    cb(b, 0, H / 2 + 0.005 * u, 0, W * 0.7, 0.01 * u, L * 0.6, shade(GREY, 0.84))
    cb(b, 0, H / 2 + 0.06 * u, -0.02 * u, 0.06 * u, 0.12 * u, 0.2 * u, FIN)
    cb(b, 0, H / 2 + 0.16 * u, 0.03 * u, 0.05 * u, 0.08 * u, 0.14 * u, FIN)
    cb(b, 0, H / 2 + 0.23 * u, 0.08 * u, 0.04 * u, 0.06 * u, 0.08 * u, FIN)
    for sx in (-1, 1):
        for k in range(3):
            cb(b, sx * (W / 2 + 0.003 * u), 0.03 * u, -0.27 * u + k * 0.045 * u, 0.008 * u, 0.12 * u, 0.014 * u, shade(GREY, 0.6))
    # a scar and a couple of old harpoon marks
    b.cbox(0.193 * u, 0.06 * u, 0.12 * u, 0.006 * u, 0.012 * u, 0.12 * u, shade(GREY, 0.7), rx=25, studs=False)
    be = d.piece("Belly", "Body", "Belly")
    cb(be, 0, -H / 2 + 0.04 * u, 0, W + 0.01 * u, 0.1 * u, L * 0.66, WHITE)
    cb(be, 0, -H / 2 + 0.035 * u, zf + 0.06 * u, W * 0.9 + 0.01 * u, 0.08 * u, 0.12 * u, WHITE)
    # the head: a blunt snout, rows of teeth (one gold), an eye patch
    sk = d.piece("Skull", "Pelvis", "Head", "Head", (0, 0.0, zf + 0.02 * u))
    cb(sk, 0, 0.04 * u, zf - 0.1 * u, 0.32 * u, 0.22 * u, 0.24 * u, GREY)
    cb(sk, 0, 0.06 * u, zf - 0.26 * u, 0.24 * u, 0.16 * u, 0.1 * u, GREY)
    cb(sk, 0, 0.07 * u, zf - 0.33 * u, 0.14 * u, 0.1 * u, 0.05 * u, GREY)
    cb(sk, 0, -0.05 * u, zf - 0.12 * u, 0.3 * u, 0.04 * u, 0.22 * u, WHITE)
    cb(sk, 0, -0.072 * u, zf - 0.12 * u, 0.26 * u, 0.012 * u, 0.2 * u, MOUTH)
    for k in range(4):
        z = zf - 0.2 * u + k * 0.05 * u
        for sx in (-1, 1):
            col = GOLD if (k == 1 and sx > 0) else W_
            cb(sk, sx * 0.13 * u, -0.095 * u, z, 0.03 * u, 0.045 * u, 0.03 * u, col)
    for k in range(5):
        cb(sk, (-0.1 + k * 0.05) * u, -0.095 * u, zf - 0.215 * u, 0.03 * u, 0.045 * u, 0.025 * u, W_)
    big_eye(sk, 1, 0.16 * u, 0.09 * u, zf - 0.12 * u, 0.07 * u)
    cb(sk, -0.165 * u, 0.09 * u, zf - 0.12 * u, 0.012 * u, 0.1 * u, 0.1 * u, DARK)
    sk.cbox(0, 0.152 * u, zf - 0.09 * u, 0.33 * u, 0.012 * u, 0.03 * u, DARK, ry=-25, studs=False)
    cb(sk, 0.162 * u, 0.11 * u, zf - 0.03 * u, 0.006 * u, 0.08 * u, 0.03 * u, DARK)
    jw = d.piece("Jaw", "Skull", "Head", "Jaw", (0, -0.06 * u, zf - 0.02 * u))
    cb(jw, 0, -0.1 * u, zf - 0.17 * u, 0.26 * u, 0.07 * u, 0.28 * u, WHITE)
    cb(jw, 0, -0.064 * u, zf - 0.17 * u, 0.22 * u, 0.005 * u, 0.24 * u, MOUTH)
    for k in range(4):
        for sx in (-1, 1):
            cb(jw, sx * 0.1 * u, -0.05 * u, zf - 0.26 * u + k * 0.05 * u, 0.025 * u, 0.035 * u, 0.025 * u, W_)
    # stubby legs; the front pair wear the pectoral fins
    for key, sx, sz in (("LegFL", -1, -1), ("LegFR", 1, -1), ("LegBL", -1, 1), ("LegBR", 1, 1)):
        lp = (sx * W * 0.48, -H * 0.1, sz * L * 0.3)
        g = d.piece(key, "Pelvis", "Body", key, lp)
        cb(g, sx * 0.17 * u, -0.2 * u, lp[2], 0.08 * u, 0.12 * u, 0.08 * u, GREY)
        cb(g, sx * 0.17 * u, -0.25 * u, lp[2] - 0.03 * u, 0.11 * u, 0.02 * u, 0.13 * u, shade(GREY, 0.8))
        if sz < 0:
            g.cbox(sx * 0.29 * u, -0.08 * u, lp[2] + 0.03 * u, 0.22 * u, 0.03 * u, 0.14 * u, FIN, rz=sx * -25, ry=sx * -15, studs=False)
        else:
            g.cbox(sx * 0.23 * u, -0.1 * u, lp[2] + 0.04 * u, 0.1 * u, 0.025 * u, 0.08 * u, FIN, rz=sx * -25, studs=False)
    # the tail ends in a tall crescent fin
    t1 = d.piece("Tail1", "Pelvis", "Tail", "Tail1", (0, 0.01 * u, zb - 0.02 * u))
    cb(t1, 0, 0.01 * u, zb + 0.06 * u, 0.2 * u, 0.2 * u, 0.18 * u, GREY)
    t2 = d.piece("Tail2", "Tail1", "Tail", "Tail2", (0, 0.02 * u, zb + 0.14 * u))
    cb(t2, 0, 0.02 * u, zb + 0.21 * u, 0.13 * u, 0.14 * u, 0.16 * u, GREY)
    t3 = d.piece("Tail3", "Tail2", "Tail", "Tail3", (0, 0.03 * u, zb + 0.28 * u))
    cb(t3, 0, 0.03 * u, zb + 0.33 * u, 0.08 * u, 0.1 * u, 0.12 * u, GREY)
    t3.cbox(0, 0.145 * u, zb + 0.44 * u, 0.04 * u, 0.28 * u, 0.08 * u, FIN, rx=35, studs=False)
    t3.cbox(0, -0.044 * u, zb + 0.41 * u, 0.04 * u, 0.18 * u, 0.07 * u, FIN, rx=-35, studs=False)


def bone_raptor(d):
    """Utahraptor -> Bone Buccaneer, a skeleton raptor"""
    u = d.s
    hip = 0.82 * u
    d.hip = hip
    BONE, CORE, RD, DOT = d.P, d.B, d.A, d.A2
    L, W, H = 1.0 * u, 0.44 * u, 0.44 * u
    zf, zb = -L / 2, L / 2
    b = d.piece("Body", "Pelvis", "Body")
    cb(b, 0, 0, 0, W * 0.7, H * 0.7, L * 0.7, CORE)
    cb(b, 0, H / 2 - 0.02 * u, 0, 0.08 * u, 0.06 * u, L * 0.82, BONE)
    for k in range(7):
        cb(b, 0, H / 2 + 0.03 * u, zf + L * 0.12 + k * L * 0.11, 0.1 * u, 0.04 * u, 0.06 * u, BONE)
    for k in range(5):
        z = zf + L * 0.22 + k * L * 0.1
        w = W * (1 - abs(k - 1.5) * 0.08)
        for sx in (-1, 1):
            cb(b, sx * w / 2, -0.02 * u, z, 0.05 * u, H * 0.8, 0.05 * u, BONE)
            cb(b, sx * w * 0.3, H / 2 - 0.03 * u, z, w * 0.4, 0.05 * u, 0.05 * u, BONE)
        if k < 3:
            cb(b, 0, -H * 0.42, z, w, 0.05 * u, 0.05 * u, BONE)
    cb(b, 0, 0.02 * u, zb - L * 0.18, W * 0.8, 0.12 * u, 0.12 * u, BONE)
    for sx in (-1, 1):
        cb(b, sx * W * 0.3, -0.06 * u, zb - L * 0.2, 0.06 * u, 0.2 * u, 0.16 * u, BONE)
    be = d.piece("Belly", "Body", "Belly")
    cb(be, 0, -H * 0.44, zf + L * 0.3, W * 0.5, 0.04 * u, L * 0.3, BONE)
    # neck vertebrae
    n = d.piece("NeckPart", "Pelvis", "Body", "Neck", (0, H * 0.18, zf + L * 0.06))
    cb(n, 0, H * 0.3, zf - 0.04 * u, 0.12 * u, 0.12 * u, 0.12 * u, BONE)
    cb(n, 0, H * 0.3 + 0.06 * u, zf - 0.07 * u, 0.08 * u, 0.08 * u, 0.08 * u, CORE)
    cb(n, 0, H * 0.3 + 0.12 * u, zf - 0.1 * u, 0.11 * u, 0.11 * u, 0.11 * u, BONE)
    # the skull: dark sockets with green fire inside, teeth, a red bandana
    sk = d.piece("Skull", "NeckPart", "Head", "Head", (0, 0.31 * u, zf - 0.14 * u))
    cb(sk, 0, 0.42 * u, zf - 0.2 * u, 0.26 * u, 0.2 * u, 0.22 * u, BONE)
    cb(sk, 0, 0.38 * u, zf - 0.42 * u, 0.18 * u, 0.12 * u, 0.24 * u, BONE)
    cb(sk, 0, 0.47 * u, zf - 0.29 * u, 0.2 * u, 0.06 * u, 0.06 * u, BONE)
    glow = d.piece("Glow", "Skull", "Head")
    for sx in (-1, 1):
        cb(sk, sx * 0.133 * u, 0.45 * u, zf - 0.22 * u, 0.008 * u, 0.1 * u, 0.1 * u, K_)
        cb(glow, sx * 0.138 * u, 0.45 * u, zf - 0.22 * u, 0.006 * u, 0.05 * u, 0.05 * u, W_)
        cb(sk, sx * 0.04 * u, 0.443 * u, zf - 0.5 * u, 0.04 * u, 0.006 * u, 0.04 * u, K_)
        for k in range(4):
            cb(sk, sx * 0.07 * u, 0.31 * u, zf - 0.33 * u - k * 0.045 * u, 0.025 * u, 0.04 * u, 0.025 * u, W_)
    bandana(sk, 0, 0.52 * u, zf - 0.2 * u, 0.26 * u, 0.22 * u, u, RD, DOT)
    jw = d.piece("Jaw", "Skull", "Head", "Jaw", (0, 0.33 * u, zf - 0.26 * u))
    cb(jw, 0, 0.3 * u, zf - 0.4 * u, 0.16 * u, 0.05 * u, 0.26 * u, BONE)
    for k in range(3):
        for sx in (-1, 1):
            cb(jw, sx * 0.06 * u, 0.335 * u, zf - 0.44 * u + k * 0.05 * u, 0.02 * u, 0.03 * u, 0.02 * u, W_)
    # bone legs with knobbly joints and the sickle claw
    for side, key in ((-1, "LegL"), (1, "LegR")):
        lp = (side * W * 0.36, -H * 0.1, zb - L * 0.32)
        g = d.piece(key, "Pelvis", "Body", key, lp)
        cx, z = side * W * 0.4, lp[2]
        cb(g, cx, -H * 0.1, z, 0.1 * u, 0.1 * u, 0.1 * u, BONE)
        cb(g, cx, -H * 0.15 - hip * 0.18, z, 0.06 * u, hip * 0.36, 0.06 * u, BONE)
        cb(g, cx, -hip * 0.4, z + 0.02 * u, 0.08 * u, 0.08 * u, 0.08 * u, BONE)
        cb(g, cx, -hip * 0.6, z + 0.05 * u, 0.05 * u, hip * 0.36, 0.05 * u, BONE)
        cb(g, cx, -hip * 0.8, z + 0.06 * u, 0.07 * u, 0.07 * u, 0.07 * u, BONE)
        cb(g, cx, -hip * 0.9, z + 0.03 * u, 0.05 * u, hip * 0.18, 0.05 * u, BONE)
        cb(g, cx, -hip + 0.02 * u, z - 0.06 * u, 0.14 * u, 0.04 * u, 0.2 * u, BONE)
        cb(g, cx + side * 0.05 * u, -hip + 0.07 * u, z - 0.12 * u, 0.03 * u, 0.08 * u, 0.04 * u, W_)
    # bony arms; the right claw holds a cutlass
    for side, key in ((-1, "ArmL"), (1, "ArmR")):
        ap = (side * W * 0.44, -H * 0.05, zf + L * 0.2)
        a = d.piece(key, "Pelvis", "Body", key, ap)
        cx = side * (W / 2 + 0.02 * u)
        cb(a, cx, ap[1] - 0.08 * u, ap[2], 0.05 * u, 0.18 * u, 0.05 * u, BONE)
        cb(a, cx, ap[1] - 0.17 * u, ap[2] - 0.08 * u, 0.05 * u, 0.05 * u, 0.16 * u, BONE)
        for k in (-1, 0, 1):
            cb(a, cx + k * 0.02 * u, ap[1] - 0.2 * u, ap[2] - 0.17 * u, 0.015 * u, 0.06 * u, 0.02 * u, W_)
        if side > 0:
            hz = ap[2] - 0.17 * u
            cb(a, cx, ap[1] - 0.17 * u, hz, 0.03 * u, 0.1 * u, 0.03 * u, rgb(90, 60, 40))
            cb(a, cx, ap[1] - 0.13 * u, hz, 0.04 * u, 0.02 * u, 0.1 * u, GOLD)
            a.cbox(cx, ap[1] - 0.08 * u, hz - 0.2 * u, 0.012 * u, 0.06 * u, 0.42 * u, STEEL, rx=-10, studs=False)
    # tail vertebrae
    seg = 1.2 * u / 3
    x, y, z = 0, H * 0.12, zb - L * 0.04
    parent = "Pelvis"
    for i in range(3):
        key = f"Tail{i + 1}"
        t = d.piece(key, parent, "Tail", key, (x, y, z))
        f = 1 - i * 0.28
        cb(t, 0, y, z + seg / 2, 0.04 * u * f, 0.04 * u * f, seg, CORE)
        for j in (0.25, 0.75):
            cb(t, 0, y, z + seg * j, 0.1 * u * f, 0.09 * u * f, 0.14 * u * f, BONE)
            cb(t, 0, y + 0.07 * u * f, z + seg * j, 0.03 * u * f, 0.06 * u * f, 0.05 * u * f, BONE)
        parent = key
        z += seg
        y -= 0.1 * seg


def pirate_ape(d):
    """Therizinosaurus -> Gigantopithecus, a giant pirate ape"""
    u = d.s
    d.hip = 0.46 * u
    FUR, FACE, SKIN, GLD = d.P, d.B, d.A, d.A2
    FUR2 = shade(FUR, 0.82)
    b = d.piece("Body", "Pelvis", "Body")
    cb(b, 0, 0.26 * u, -0.04 * u, 0.6 * u, 0.5 * u, 0.42 * u, FUR)
    cb(b, 0, 0.5 * u, -0.06 * u, 0.5 * u, 0.1 * u, 0.34 * u, FUR)
    cb(b, 0, -0.04 * u, 0.04 * u, 0.46 * u, 0.2 * u, 0.34 * u, FUR2)
    # shaggy fur hanging off the back and the flanks
    for k in range(6):
        z = -0.18 * u + k * 0.07 * u
        Lh = (0.06 + 0.05 * ((k * 5 + 1) % 3)) * u
        for sx in (-1, 1):
            cb(b, sx * 0.305 * u, 0.06 * u - Lh / 2, z, 0.03 * u, Lh + 0.04 * u, 0.05 * u, FUR if k % 2 else FUR2)
    for k in range(5):
        x = -0.2 * u + k * 0.1 * u
        cb(b, x, 0.36 * u, 0.185 * u, 0.07 * u, 0.2 * u + (k % 2) * 0.06 * u, 0.03 * u, FUR2)
    b.cbox(0, 0.24 * u, -0.27 * u, 0.1 * u, 0.62 * u, 0.02 * u, RED, rz=38, studs=False)
    cb(b, 0, 0.24 * u, -0.285 * u, 0.09 * u, 0.09 * u, 0.02 * u, GLD)
    cb(b, 0, 0.24 * u, -0.296 * u, 0.04 * u, 0.04 * u, 0.006 * u, shade(GLD, 0.7))
    cb(b, 0, 0.03 * u, -0.06 * u, 0.48 * u, 0.06 * u, 0.4 * u, rgb(96, 64, 40))
    cb(b, 0, 0.03 * u, -0.265 * u, 0.08 * u, 0.07 * u, 0.02 * u, GLD)
    be = d.piece("Belly", "Body", "Belly")
    cb(be, 0, 0.22 * u, -0.258 * u, 0.36 * u, 0.36 * u, 0.02 * u, FACE)
    n = d.piece("NeckPart", "Pelvis", "Body", "Neck", (0, 0.5 * u, -0.14 * u))
    cb(n, 0, 0.55 * u, -0.2 * u, 0.24 * u, 0.12 * u, 0.2 * u, FUR)
    sk = d.piece("Skull", "NeckPart", "Head", "Head", (0, 0.56 * u, -0.22 * u))
    cb(sk, 0, 0.72 * u, -0.28 * u, 0.34 * u, 0.32 * u, 0.3 * u, FUR)
    cb(sk, 0, 0.7 * u, -0.435 * u, 0.26 * u, 0.22 * u, 0.02 * u, FACE)
    cb(sk, 0, 0.64 * u, -0.47 * u, 0.2 * u, 0.1 * u, 0.07 * u, FACE)
    for sx in (-1, 1):
        cb(sk, sx * 0.035 * u, 0.665 * u, -0.507 * u, 0.03 * u, 0.025 * u, 0.006 * u, SKIN)
        cb(sk, sx * 0.18 * u, 0.72 * u, -0.27 * u, 0.04 * u, 0.08 * u, 0.06 * u, FACE)
    cb(sk, 0, 0.8 * u, -0.45 * u, 0.3 * u, 0.04 * u, 0.05 * u, FUR2)
    front_eyes(sk, 0.745 * u, -0.445 * u, 0.065 * u, 0.07 * u)
    # a gold hoop earring on the right ear
    ex, ey, ez = 0.205 * u, 0.64 * u, -0.27 * u
    cb(sk, ex, ey + 0.03 * u, ez, 0.012 * u, 0.012 * u, 0.05 * u, GLD)
    cb(sk, ex, ey - 0.02 * u, ez, 0.012 * u, 0.012 * u, 0.05 * u, GLD)
    for dz in (-0.025, 0.025):
        cb(sk, ex, ey + 0.005 * u, ez + dz * u, 0.012 * u, 0.06 * u, 0.012 * u, GLD)
    tricorn(sk, 0, 0.88 * u, -0.28 * u, 0.4 * u)
    jw = d.piece("Jaw", "Skull", "Head", "Jaw", (0, 0.6 * u, -0.38 * u))
    cb(jw, 0, 0.575 * u, -0.45 * u, 0.18 * u, 0.05 * u, 0.12 * u, FACE)
    for sx in (-1, 1):
        cb(jw, sx * 0.06 * u, 0.6 * u, -0.5 * u, 0.025 * u, 0.03 * u, 0.02 * u, W_)
    # long arms down to big knuckle fists
    for side, key in ((-1, "ArmL"), (1, "ArmR")):
        a = d.piece(key, "Pelvis", "Body", key, (side * 0.33 * u, 0.44 * u, -0.06 * u))
        cb(a, side * 0.38 * u, 0.4 * u, -0.06 * u, 0.16 * u, 0.2 * u, 0.2 * u, FUR)
        cb(a, side * 0.4 * u, 0.15 * u, -0.08 * u, 0.15 * u, 0.34 * u, 0.16 * u, FUR)
        cb(a, side * 0.41 * u, -0.17 * u, -0.12 * u, 0.17 * u, 0.32 * u, 0.18 * u, FUR2)
        for k in range(3):
            cb(a, side * 0.5 * u, -0.05 * u - k * 0.09 * u, -0.12 * u, 0.03 * u, 0.1 * u, 0.12 * u, FUR if k % 2 else FUR2)
        cb(a, side * 0.41 * u, -0.39 * u, -0.14 * u, 0.19 * u, 0.14 * u, 0.2 * u, SKIN)
        for k in range(4):
            cb(a, side * 0.41 * u + (k - 1.5) * 0.045 * u, -0.31 * u, -0.235 * u, 0.035 * u, 0.025 * u, 0.02 * u, shade(SKIN, 1.25))
    for side, key in ((-1, "LegL"), (1, "LegR")):
        g = d.piece(key, "Pelvis", "Body", key, (side * 0.15 * u, -0.1 * u, 0.06 * u))
        cb(g, side * 0.16 * u, -0.2 * u, 0.06 * u, 0.18 * u, 0.22 * u, 0.22 * u, FUR2)
        cb(g, side * 0.16 * u, -0.36 * u, 0.04 * u, 0.15 * u, 0.14 * u, 0.16 * u, FUR2)
        cb(g, side * 0.16 * u, -0.445 * u, 0.0, 0.18 * u, 0.03 * u, 0.26 * u, SKIN)


BUILDERS = {
    "Parasaurolophus": penguin, "Gallimimus": terror_bird, "Triceratops": archelon, "Pteranodon": parrot,
    "Deinosuchus": land_shark, "Utahraptor": bone_raptor, "Therizinosaurus": pirate_ape,
}


def build_pirate_creature(species, collection):
    d = Dino("Pirate", species)
    BUILDERS[species](d)
    objs, tris = [], {}
    for key, sh in d.pieces.items():
        obj, t = build_object(sh, collection)
        objs.append(obj)
        tris[key] = t
    rig = {
        "Species": d.name, "BaseSpecies": species, "Theme": "Pirate", "Form": d.form, "Size": d.s,
        "HipHeight": round(d.hip, 4), "Pieces": d.rig, "Tris": tris, "DisplayName": PIRATE_NAMES[species],
    }
    if d.G:
        rig["GlowColor"] = [round(c * 255) for c in d.G[:3]]
    return objs, rig


def build_pirate():
    col = get_collection("PH_Dinos_Pirate")
    all_objs, rigs = [], {}
    for i, sp in enumerate(PIRATE_SPECIES):
        objs, rig = build_pirate_creature(sp, col)
        all_objs += objs
        rigs[sp] = rig
    return all_objs, rigs
