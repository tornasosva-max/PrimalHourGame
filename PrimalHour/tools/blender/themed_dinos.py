"""Themed blocky dinos for the fantasy biomes (v122). Run in Blender after voxel_kit.py and dino_kit.py:
    objs, rigs = build_theme("Candy")        # Candy / Toy / Ice
    export_theme("Candy", objs, rigs, base_dir)

One parametric blocky dino (Biped / Quad / Flyer / Croc, shaped by the species' Look flags from
Config.Dinos) dressed per theme:
  Candy  "Gummy"  glossy gummy colours, frosting stripe with drips, gumdrop spikes, sprinkles,
                  candy-cane horns, a lollipop tail club
  Toy    "Toy"    painted wooden/plastic toy: studded back plate, joint rivets, painted stripes,
                  a brass wind-up key on its back (its own piece, the client spins it)
  Ice    "Woolly" shaggy fur coat with fringes, frosted backs, ice crystals for spikes and plates
Authored in ROOT space at the species' real Size (Roblox axes, studs): origin = Root (body centre),
forward = -Z, ground at y = -HipHeight. Piece names <Theme>_<Species>_<Piece>; motors match
DinoBuilder (Neck, Head, Jaw, Tail1..3, LegL/LegR, ArmL/ArmR, LegFL.., WingL/WingR) plus WindKey.
A "Glow" piece (eyes / lure) is set to Neon in Roblox, coloured GlowColor.
"""
import json, math, random

SPECIES = {
    "Ankylosaurus": {"Form": "Quad", "Size": 12, "Look": {"Plates": 1, "Club": 1, "LowBody": 1, "Beak": 1}},
    "Triceratops": {"Form": "Quad", "Size": 14, "Look": {"Frill": 1, "Horns": 3, "Beak": 1}},
    "Dilophosaurus": {"Form": "Biped", "Size": 6, "Look": {"DoubleCrest": 1, "Teeth": 1}},
    "ShadowbackAllosaurus": {"Form": "Biped", "Size": 18, "Look": {"BrowRidges": 1, "GlowEyes": 1, "Teeth": 1, "Big": 1}},
    "Utahraptor": {"Form": "Biped", "Size": 6, "Look": {"Feathers": 1, "Claws": 1, "Stripes": 1, "Teeth": 1, "Raptor": 1}},
    "MireWraith": {"Form": "Biped", "Size": 5, "Look": {"Feathers": 1, "Claws": 1, "GlowEyes": 1, "Slim": 1, "Teeth": 1, "Raptor": 1}},
    "Pteranodon": {"Form": "Flyer", "Size": 6, "Look": {"Crest": 1}},
    "Pachycephalosaurus": {"Form": "Biped", "Size": 5, "Look": {"Dome": 1}},
    "Velociraptor": {"Form": "Biped", "Size": 3, "Look": {"Feathers": 1, "Claws": 1, "Stripes": 1, "Teeth": 1, "Raptor": 1}},
    "Therizinosaurus": {"Form": "Biped", "Size": 16, "Look": {"Feathers": 1, "BigClaws": 1, "Neck": 1.3, "Beak": 1}},
    "Compsognathus": {"Form": "Biped", "Size": 1.5, "Look": {"Slim": 1, "Teeth": 1}},
    "GlowjawSpinosaurus": {"Form": "Biped", "Size": 22, "Look": {"Sail": 1, "LongSnout": 1, "GlowLure": 1, "Teeth": 1, "Big": 1}},
    "Deinosuchus": {"Form": "Croc", "Size": 12, "Look": {"Teeth": 1}},
}

THEME_SPECIES = {
    "Candy": ["Ankylosaurus", "Triceratops", "Dilophosaurus", "ShadowbackAllosaurus", "Utahraptor", "MireWraith"],
    "Toy": ["Pteranodon", "Pachycephalosaurus", "Velociraptor", "Utahraptor", "ShadowbackAllosaurus", "Therizinosaurus"],
    "Ice": ["Dilophosaurus", "Compsognathus", "Ankylosaurus", "GlowjawSpinosaurus", "MireWraith", "Deinosuchus"],
}

W_, K_ = rgb(250, 250, 246), rgb(28, 26, 30)

# per theme + species: P primary, P2 darker, B belly, A accent, A2 second accent, G glow colour
PAL = {
    "Candy": {
        "Ankylosaurus": dict(P=rgb(112, 210, 164), B=rgb(250, 238, 214), A=rgb(240, 116, 160), A2=rgb(250, 246, 240)),
        "Triceratops": dict(P=rgb(240, 116, 148), B=rgb(250, 236, 220), A=rgb(222, 58, 78), A2=rgb(250, 246, 240)),
        "Dilophosaurus": dict(P=rgb(250, 204, 76), B=rgb(250, 240, 214), A=rgb(240, 116, 160), A2=rgb(140, 218, 186), F=rgb(250, 246, 240)),
        "ShadowbackAllosaurus": dict(P=rgb(164, 106, 68), B=rgb(214, 160, 112), A=rgb(246, 160, 196), A2=rgb(250, 240, 230), G=rgb(150, 255, 214)),
        "Utahraptor": dict(P=rgb(150, 92, 200), B=rgb(222, 202, 242), A=rgb(250, 246, 240), A2=rgb(246, 160, 196), F=rgb(250, 246, 240)),
        "MireWraith": dict(P=rgb(212, 58, 72), B=rgb(246, 170, 176), A=rgb(250, 246, 240), A2=rgb(140, 218, 186), G=rgb(255, 236, 160)),
    },
    "Toy": {
        "Pteranodon": dict(P=rgb(204, 88, 82), B=rgb(238, 230, 210), A=rgb(234, 198, 88), A2=rgb(86, 130, 188)),
        "Pachycephalosaurus": dict(P=rgb(86, 130, 188), B=rgb(238, 230, 210), A=rgb(234, 198, 88), A2=rgb(204, 88, 82)),
        "Velociraptor": dict(P=rgb(102, 166, 110), B=rgb(238, 230, 210), A=rgb(234, 198, 88), A2=rgb(58, 62, 70)),
        "Utahraptor": dict(P=rgb(204, 88, 82), B=rgb(238, 230, 210), A=rgb(86, 130, 188), A2=rgb(234, 198, 88)),
        "ShadowbackAllosaurus": dict(P=rgb(66, 70, 80), B=rgb(110, 114, 124), A=rgb(204, 88, 82), A2=rgb(234, 198, 88), G=rgb(255, 214, 110)),
        "Therizinosaurus": dict(P=rgb(234, 198, 88), B=rgb(238, 230, 210), A=rgb(102, 166, 110), A2=rgb(204, 88, 82)),
    },
    "Ice": {
        "Dilophosaurus": dict(P=rgb(178, 138, 100), B=rgb(236, 222, 198), A=rgb(130, 196, 236), A2=rgb(200, 232, 248)),
        "Compsognathus": dict(P=rgb(234, 232, 224), B=rgb(250, 250, 246), A=rgb(112, 146, 180), A2=rgb(200, 232, 248)),
        "Ankylosaurus": dict(P=rgb(122, 86, 60), B=rgb(178, 138, 102), A=rgb(156, 208, 240), A2=rgb(222, 240, 250)),
        "GlowjawSpinosaurus": dict(P=rgb(136, 98, 72), B=rgb(204, 174, 142), A=rgb(150, 210, 242), A2=rgb(222, 240, 250), G=rgb(120, 240, 255)),
        "MireWraith": dict(P=rgb(226, 228, 230), B=rgb(246, 246, 248), A=rgb(120, 146, 176), A2=rgb(200, 232, 248), G=rgb(170, 255, 150)),
        "Deinosuchus": dict(P=rgb(104, 122, 142), B=rgb(206, 216, 226), A=rgb(156, 208, 240), A2=rgb(222, 240, 250)),
    },
}

PREFIX = {"Candy": "Gummy", "Toy": "Toy", "Ice": "Woolly"}


class Dino:
    def __init__(self, theme, species):
        self.theme, self.sp = theme, species
        d = SPECIES[species]
        self.form, self.s, self.look = d["Form"], d["Size"], d["Look"]
        pal = PAL[theme][species]
        self.P = pal["P"]
        self.P2 = pal.get("P2", shade(pal["P"], 0.82))
        self.B, self.A, self.A2 = pal["B"], pal["A"], pal["A2"]
        self.G = pal.get("G")
        self.F = pal.get("F", pal["A2"])      # frosting colour (Candy)
        self.rng = random.Random(hash((theme, species)) & 0xffff)
        self.pieces = {}
        self.rig = {}
        self.name = f"{theme}_{species}"

    def piece(self, key, parent, zone, motor=None, pivot=None):
        sh = Shape(f"{self.name}_{key}")
        self.pieces[key] = sh
        e = {"Parent": parent, "Motor": motor, "Zone": zone}
        if motor:
            e["Pivot"] = [round(v, 4) for v in pivot]
        self.rig[key] = e
        return sh


def cb(sh, cx, cy, cz, sx, sy, sz, col, studs=False):
    """centre/size box"""
    sh.box(cx - sx / 2, cy - sy / 2, cz - sz / 2, cx + sx / 2, cy + sy / 2, cz + sz / 2, col, studs=studs)


def stud_plate(sh, x0, x1, z0, z1, y_top, col):
    """a plate whose top lands on a whole stud so it gets modelled studs (toy look)"""
    yt = math.ceil(y_top + 0.05)
    sh.box(x0, y_top - 0.2, z0, x1, yt, z1, col, studs=True)


def big_eye(sh, side, x_face, yc, zc, size, white=W_, black=K_):
    """a friendly block eye on the side of a head: white, pupil toward the front, a shine dot"""
    t = max(0.04, size * 0.12)
    o = side
    if side > 0:
        sh.box(x_face, yc - size / 2, zc - size / 2, x_face + t, yc + size / 2, zc + size / 2, white)
        sh.box(x_face + t, yc - size * 0.35, zc - size * 0.45, x_face + t * 1.6, yc + size * 0.25, zc, black)
        sh.box(x_face + t * 1.6, yc + size * 0.05, zc - size * 0.35, x_face + t * 1.9, yc + size * 0.2, zc - size * 0.2, white)
    else:
        sh.box(x_face - t, yc - size / 2, zc - size / 2, x_face, yc + size / 2, zc + size / 2, white)
        sh.box(x_face - t * 1.6, yc - size * 0.35, zc - size * 0.45, x_face - t, yc + size * 0.25, zc, black)
        sh.box(x_face - t * 1.9, yc + size * 0.05, zc - size * 0.35, x_face - t * 1.6, yc + size * 0.2, zc - size * 0.2, white)


# ------------------------------------------------------------------------------------------------
# theme dressing helpers

def sprinkles(d, sh, x0, x1, y, z0, z1, n):
    cols = [rgb(250, 246, 240), rgb(240, 150, 184), rgb(176, 226, 204), rgb(250, 222, 130), rgb(190, 164, 228)]
    s = d.s
    for _ in range(n):
        x, z = d.rng.uniform(x0, x1), d.rng.uniform(z0, z1)
        L = s * 0.06
        sh.cbox(x, y + s * 0.008, z, L, s * 0.016, s * 0.018, cols[d.rng.randrange(len(cols))], ry=d.rng.uniform(0, 180), studs=False)


def frosting(d, sh, W, H, z0, z1, y_top, col):
    """a frosting band over the back with drips down both sides"""
    s = d.s
    sh.box(-W * 0.42, y_top - s * 0.02, z0, W * 0.42, y_top + s * 0.035, z1, col)
    n = max(3, int((z1 - z0) / (s * 0.12)))
    for k in range(n):
        z = z0 + (k + 0.5) * (z1 - z0) / n
        L = s * d.rng.uniform(0.04, 0.12)
        for sx in (-1, 1):
            x = sx * W * 0.42
            sh.box(min(x, x + sx * s * 0.02), y_top - L, z - s * 0.025, max(x, x + sx * s * 0.02), y_top, z + s * 0.025, col)


def fur_fringe(d, sh, x0, x1, y, z0, z1, col, side_x=None):
    """shaggy fur: hanging tufts of different lengths under an edge (along Z at height y)"""
    s = d.s
    n = max(3, int((z1 - z0) / (s * 0.07)))
    w = (z1 - z0) / n * 0.56
    for k in range(n):
        z = z0 + (k + 0.5) * (z1 - z0) / n
        L = s * (0.08 + 0.1 * ((k * 7 + 3) % 4) / 3)
        sh.box(x0, y - L, z - w, x1, y + s * 0.02, z + w, col if k % 2 else shade(col, 0.84))


def frost_back(d, sh, W, z0, z1, y_top):
    s = d.s
    sh.box(-W * 0.36, y_top - s * 0.01, z0, W * 0.36, y_top + s * 0.03, z1, rgb(244, 247, 251))
    for _ in range(4):
        z = d.rng.uniform(z0, z1)
        sh.box(-W * 0.2, y_top + s * 0.03, z - s * 0.05, W * 0.2, y_top + s * 0.05, z + s * 0.05, rgb(232, 240, 248))


def spike_row(d, sh, z0, z1, y_base, n, h, col_a, col_b):
    """spikes / plates along the spine: gumdrops (Candy), studded bricks (Toy), ice crystals (Ice)"""
    s = d.s
    for k in range(n):
        z = z0 + (k + 0.5) * (z1 - z0) / n
        hh = h * (0.7 + 0.3 * math.sin(math.pi * (k + 0.5) / n))
        col = col_a if k % 2 == 0 else col_b
        w = s * 0.1
        if d.theme == "Candy":   # gumdrops: stepped domes
            sh.box(-w, y_base, z - w, w, y_base + hh * 0.55, z + w, col)
            sh.box(-w * 0.65, y_base + hh * 0.55, z - w * 0.65, w * 0.65, y_base + hh * 0.85, z + w * 0.65, col)
            sh.box(-w * 0.3, y_base + hh * 0.85, z - w * 0.3, w * 0.3, y_base + hh, z + w * 0.3, col)
        elif d.theme == "Toy":   # little 1x2 bricks standing up
            sh.box(-w * 0.6, y_base, z - w * 0.9, w * 0.6, y_base + hh * 0.8, z + w * 0.9, col)
        else:                    # ice crystals: square prisms with a pointed tip
            sh.box(-w * 0.55, y_base, z - w * 0.55, w * 0.55, y_base + hh * 0.75, z + w * 0.55, col)
            sh.box(-w * 0.3, y_base + hh * 0.75, z - w * 0.3, w * 0.3, y_base + hh, z + w * 0.3, shade(col, 1.06))


def stripes_band(d, sh, W, H, z, y_c, col, t=None):
    s = d.s
    t = t or s * 0.06
    sh.box(-W / 2 - s * 0.005, y_c - H * 0.35, z - t / 2, W / 2 + s * 0.005, y_c + H / 2 + s * 0.004, z + t / 2, col)


# ------------------------------------------------------------------------------------------------
# heads

def head(d, parent_key, pivot, length, height, width, beak=False, long_snout=False):
    """Skull (Head motor) + Jaw (Jaw motor). pivot = neck/head joint (root space)."""
    s, L = d.s, d.look
    px, py, pz = pivot
    sk = d.piece("Skull", parent_key, "Head", "Head", pivot)
    # cranium (behind) + snout (front, narrower)
    zb, zf = pz + length * 0.15, pz - length
    cran_z1 = pz - length * 0.45
    cb(sk, 0, py + height * 0.45, (zb + cran_z1) / 2, width, height, zb - cran_z1, d.P)
    sn_len = (cran_z1 - zf) * (1.6 if long_snout else 1.0)
    zf = cran_z1 - sn_len
    sn_w, sn_h = width * (0.62 if long_snout else 0.78), height * (0.5 if long_snout else 0.66)
    cb(sk, 0, py + height * 0.2 + sn_h / 2 - height * 0.05, cran_z1 - sn_len / 2, sn_w, sn_h, sn_len, d.P if not beak else d.A2 if d.theme == "Toy" else d.B)
    # nostrils
    for sx in (-1, 1):
        sk.box(sx * sn_w * 0.22 - s * 0.012, py + height * 0.15 + sn_h - s * 0.004, zf + s * 0.03, sx * sn_w * 0.22 + s * 0.012, py + height * 0.15 + sn_h + s * 0.004, zf + s * 0.06, shade(d.P, 0.5))
    # brow / top stripe
    cb(sk, 0, py + height * 0.95 + s * 0.012, (zb + cran_z1) / 2, width * 0.6, s * 0.025, (zb - cran_z1) * 0.8, d.P2)
    # eyes: big and friendly, on the cranium sides
    eye_size = max(s * 0.09, height * 0.34)
    ey, ez = py + height * 0.6, (zb + cran_z1) / 2 - length * 0.03
    glow = None
    if L.get("GlowEyes"):
        glow = d.piece("Glow", "Skull", "Head")
        for sx in (-1, 1):
            glow.box(sx * width / 2 - (0 if sx > 0 else s * 0.03), ey - eye_size * 0.4, ez - eye_size * 0.5, sx * width / 2 + (s * 0.03 if sx > 0 else 0), ey + eye_size * 0.4, ez + eye_size * 0.5, W_)
    else:
        for sx in (-1, 1):
            big_eye(sk, sx, sx * width / 2, ey, ez, eye_size)
    if L.get("BrowRidges"):
        for sx in (-1, 1):
            cb(sk, sx * width * 0.36, py + height * 0.98, ez, width * 0.26, height * 0.18, length * 0.35, d.P2)
    # jaw
    jp = (0, py + height * 0.08, pz - length * 0.1)
    jw = d.piece("Jaw", "Skull", "Head", "Jaw", jp)
    jl = (jp[2] - zf) * 0.95
    cb(jw, 0, jp[1] - height * 0.1, jp[2] - jl / 2, sn_w * 0.92, height * 0.22, jl, d.B)
    cb(jw, 0, jp[1] - height * 0.02, jp[2] - jl * 0.12, width * 0.8, height * 0.22, jl * 0.3, d.B)
    if L.get("Teeth"):
        n = max(3, int(jl / (s * 0.06)))
        for k in range(n):
            z = jp[2] - jl * 0.25 - k * (jl * 0.7 / n)
            for sx in (-1, 1):
                sk.box(sx * sn_w * 0.36 - s * 0.012, py + height * 0.2 - s * 0.03 - height * 0.05, z - s * 0.012, sx * sn_w * 0.36 + s * 0.012, py + height * 0.2 - height * 0.05 + s * 0.002, z + s * 0.012, W_)
    if L.get("GlowLure"):
        # the glowing lure hangs from the lower jaw tip
        lure = d.piece("Glow", "Jaw", "Head")
        lure.box(-s * 0.012, jp[1] - height * 0.5, zf + s * 0.04, s * 0.012, jp[1] - height * 0.18, zf + s * 0.06, W_)
        lure.box(-s * 0.035, jp[1] - height * 0.62, zf + s * 0.02, s * 0.035, jp[1] - height * 0.5, zf + s * 0.09, W_)
    return sk, (zb, zf, height, width, cran_z1)


# ------------------------------------------------------------------------------------------------
# forms

def tail(d, base, length, h0, w0, droop=0.15, club=False):
    """3 segments from base (pivot) backwards (+Z), tapering"""
    s = d.s
    x, y, z = base
    seg = length / 3
    parent = "Pelvis"
    for i in range(3):
        key = f"Tail{i + 1}"
        t = d.piece(key, parent, "Tail", key, (x, y, z))
        f = 1 - i * 0.3
        hh, ww = h0 * f, w0 * f
        cb(t, 0, y - hh * 0.05, z + seg / 2, ww, hh, seg + s * 0.02, d.P)
        cb(t, 0, y - hh * 0.5 + s * 0.01, z + seg / 2, ww * 0.7, s * 0.03, seg * 0.9, d.B)          # pale underside
        if d.theme == "Toy":
            cb(t, 0, y + hh * 0.05, z + seg * 0.5, ww + s * 0.01, hh * 0.35, seg * 0.22, d.A)        # painted band
        elif d.theme == "Candy":
            if i < 2:
                cb(t, 0, y + hh * 0.45 + s * 0.012, z + seg / 2, ww * 0.6, s * 0.03, seg * 0.9, d.A2 if d.sp != "Triceratops" else d.B)
                sprinkles(d, t, -ww * 0.35, ww * 0.35, y + hh * 0.45 + s * 0.03, z + seg * 0.1, z + seg * 0.9, 3)
        else:
            fur_fringe(d, t, -ww * 0.5, ww * 0.5, y - hh * 0.5, z + seg * 0.1, z + seg * 0.9, shade(d.P, 0.9))
            frost_back(d, t, ww, z + seg * 0.15, z + seg * 0.85, y + hh * 0.45)
        if i == 2:
            cb(t, 0, y - hh * 0.1, z + seg + s * 0.04, ww * 0.6, hh * 0.6, s * 0.1, d.P2)
            if club:
                cz = z + seg + s * 0.1
                if d.theme == "Candy":        # a lollipop swirl club
                    disc_z(t, 0, y, cz, s * 0.17, s * 0.09, d.A)
                    disc_z(t, 0, y, cz, s * 0.11, s * 0.1, d.A2)
                    disc_z(t, 0, y, cz, s * 0.05, s * 0.11, d.A)
                elif d.theme == "Ice":        # a lump of ice
                    cb(t, 0, y, cz, s * 0.3, s * 0.22, s * 0.22, d.A)
                    cb(t, 0, y + s * 0.06, cz, s * 0.2, s * 0.2, s * 0.26, d.A2)
                else:
                    cb(t, 0, y, cz, s * 0.3, s * 0.22, s * 0.22, d.A)
        parent = key
        z += seg
        y -= droop * seg


def body_dress(d, b, W, H, L, zf, zb, y_top):
    s, look = d.s, d.look
    if d.theme == "Candy":
        frosting(d, b, W, H, zf + L * 0.1, zb - L * 0.08, y_top, d.F)
        sprinkles(d, b, -W * 0.3, W * 0.3, y_top + s * 0.035, zf + L * 0.15, zb - L * 0.15, 10)
        # glossy highlight dots on the flanks (gummy shine)
        for sx in (-1, 1):
            b.box(sx * W / 2 - (s * 0.006 if sx < 0 else 0), H * 0.12, zf + L * 0.25, sx * W / 2 + (s * 0.006 if sx > 0 else 0), H * 0.25, zf + L * 0.4, shade(d.P, 1.18))
    elif d.theme == "Toy":
        stud_plate(b, -W * 0.32, W * 0.32, zf + L * 0.18, zb - L * 0.18, y_top, d.A)
        # painted stripes
        for k in range(3):
            stripes_band(d, b, W, H, zf + L * (0.3 + k * 0.18), 0, d.A2 if look.get("Stripes") else shade(d.P, 0.85), s * 0.05)
    else:
        frost_back(d, b, W, zf + L * 0.12, zb - L * 0.12, y_top)
        for sx in (-1, 1):
            x0 = sx * W / 2
            # a shaggy coat: a thick fur layer over the flank, with long tufts hanging under it
            b.box(min(x0, x0 + sx * s * 0.05), -H * 0.22, zf + L * 0.1, max(x0, x0 + sx * s * 0.05), H * 0.42, zb - L * 0.1, shade(d.P, 0.94))
            fur_fringe(d, b, min(x0, x0 + sx * s * 0.07), max(x0, x0 + sx * s * 0.07), -H * 0.22, zf + L * 0.08, zb - L * 0.08, shade(d.P, 0.86))
            fur_fringe(d, b, min(x0, x0 + sx * s * 0.06), max(x0, x0 + sx * s * 0.06), H * 0.18, zf + L * 0.14, zb - L * 0.14, shade(d.P, 1.06))
        fur_fringe(d, b, -W * 0.45, W * 0.45, -H / 2, zf + L * 0.1, zb - L * 0.1, shade(d.P, 0.8))


def wind_key(d, y_top, z):
    """Toy theme: brass wind-up key on the back (own piece; the client spins the WindKey motor)."""
    s = d.s
    k = d.piece("Key", "Body", "Body", "WindKey", (0, y_top, z))
    brass = rgb(214, 172, 82)
    cb(k, 0, y_top + s * 0.06, z, s * 0.04, s * 0.12, s * 0.04, brass)
    cb(k, 0, y_top + s * 0.17, z, s * 0.03, s * 0.12, s * 0.22, brass)
    cb(k, 0, y_top + s * 0.17, z - s * 0.1, s * 0.035, s * 0.16, s * 0.05, brass)
    cb(k, 0, y_top + s * 0.17, z + s * 0.1, s * 0.035, s * 0.16, s * 0.05, brass)


def rivets(d, sh, pts):
    s = d.s
    for (x, y, z, sx) in pts:
        sh.box(min(x, x + sx * s * 0.02), y - s * 0.05, z - s * 0.05, max(x, x + sx * s * 0.02), y + s * 0.05, z + s * 0.05, rgb(156, 160, 166))


def biped(d):
    s, look = d.s, d.look
    slim = 0.78 if look.get("Slim") else 1.0
    big = look.get("Big")
    L = s * (1.1 if not look.get("Raptor") else 1.0)
    W = s * 0.52 * slim
    H = s * 0.52 * slim
    leg_len = s * (0.9 if not look.get("Raptor") else 0.82) * (1.05 if look.get("Slim") else 1)
    hip = leg_len
    d.hip = hip
    zf, zb = -L / 2, L / 2
    # body: main block, chest and hips steps, back ridge
    b = d.piece("Body", "Pelvis", "Body")
    cb(b, 0, 0, 0, W, H, L * 0.8, d.P)
    cb(b, 0, -H * 0.05, zf + L * 0.08, W * 0.86, H * 0.86, L * 0.16, d.P)
    cb(b, 0, H * 0.04, zb - L * 0.08, W * 0.9, H * 0.86, L * 0.16, d.P)
    y_top = H / 2
    if not (d.theme == "Toy"):
        cb(b, 0, y_top + s * 0.03, 0, W * 0.5, s * 0.06, L * 0.6, d.P2)
    body_dress(d, b, W, H, L, zf, zb, y_top + (s * 0.06 if d.theme != "Toy" else 0))
    if look.get("Sail"):
        # a tall stepped sail along the spine
        n = 7
        for k in range(n):
            z = zf + L * 0.1 + k * L * 0.8 / n
            h = s * 0.42 * math.sin(math.pi * (k + 0.5) / n) + s * 0.08
            col = d.A if k % 2 == 0 else d.A2
            b.box(-s * 0.03, y_top, z, s * 0.03, y_top + h, z + L * 0.8 / n + s * 0.005, col)
    elif look.get("Feathers"):
        # a crest of feathers along the back (sprinkle bands / painted / frosted)
        spike_row(d, b, zf + L * 0.1, zb - L * 0.2, y_top + s * 0.04, 5, s * 0.12, d.A, d.A2)
    elif not look.get("Dome"):
        spike_row(d, b, zf + L * 0.15, zb - L * 0.2, y_top + s * 0.04, 4, s * 0.09, d.A, d.A2)
    be = d.piece("Belly", "Body", "Belly")
    cb(be, 0, -H / 2 - s * 0.02, 0, W * 0.72, s * 0.06, L * 0.7, d.B)
    cb(be, 0, -H * 0.25, zf + L * 0.02, W * 0.6, H * 0.5, s * 0.04, d.B)
    if d.theme == "Toy":
        wind_key(d, y_top, zb - L * 0.22)
        rivets(d, b, [(W / 2, -H * 0.15, zb - L * 0.25, 1), (-W / 2, -H * 0.15, zb - L * 0.25, -1), (W / 2, -H * 0.1, zf + L * 0.2, 1), (-W / 2, -H * 0.1, zf + L * 0.2, -1)])
    # neck: two stepped blocks rising forward
    nf = look.get("Neck", 1.0)
    np_ = (0, H * 0.18, zf + L * 0.06)
    n = d.piece("NeckPart", "Pelvis", "Body", "Neck", np_)
    nw = W * 0.56
    nl = s * 0.3
    cb(n, 0, H * 0.25, zf - nl * 0.3, nw, H * 0.6, nl, d.P)
    n2y = H * 0.25 + s * 0.22 * nf
    cb(n, 0, n2y, zf - nl * 0.7, nw * 0.92, s * 0.32 * nf, nl * 0.8, d.P)
    cb(n, 0, H * 0.1, zf - nl * 0.55 - s * 0.005, nw * 0.7, H * 0.4, nl * 0.4, d.B)
    if d.theme == "Ice":
        # a woolly ruff round the neck base
        cb(n, 0, H * 0.28, zf - nl * 0.35, nw * 1.3, H * 0.62, nl * 0.62, shade(d.P, 1.06))
        fur_fringe(d, n, -nw * 0.62, nw * 0.62, H * 0.0, zf - nl * 0.68, zf - nl * 0.04, shade(d.P, 0.9))
    elif d.theme == "Toy":
        stripes_band(d, n, nw, s * 0.3, zf - nl * 0.5, n2y, d.A, s * 0.05)
    # head
    hl = s * (0.5 if not big else 0.55) * (0.85 if look.get("Slim") else 1) * (0.8 if look.get("Beak") else 1)
    hh = s * 0.27 * (0.85 if look.get("LongSnout") else 1)
    hw = max(nw * 1.05, s * 0.3)
    hp = (0, n2y + s * 0.1 * nf, zf - nl * 0.85)
    sk, (hzb, hzf, _, _, cranz) = head(d, "NeckPart", hp, hl, hh, hw, beak=look.get("Beak"), long_snout=look.get("LongSnout"))
    top = hp[1] + hh * 0.95
    if look.get("DoubleCrest"):
        for sx in (-1, 1):
            for k in range(3):
                z = hzb - (k + 0.5) * (hzb - hzf) * 0.22 - (hzb - hzf) * 0.1
                h = s * (0.1 + 0.05 * (2 - abs(k - 1)))
                c = d.A if k % 2 == 0 else d.A2
                sk.box(sx * hw * 0.22 - s * 0.025, top - s * 0.02, z - s * 0.05, sx * hw * 0.22 + s * 0.025, top + h, z + s * 0.05, c)
    if look.get("Dome"):
        # the bone dome: a big stepped helmet with a band of knobs
        cb(sk, 0, top + s * 0.06, (hzb + cranz) / 2, hw * 1.02, s * 0.14, (hzb - cranz) * 0.95, d.A)
        cb(sk, 0, top + s * 0.17, (hzb + cranz) / 2, hw * 0.8, s * 0.09, (hzb - cranz) * 0.75, d.A)
        cb(sk, 0, top + s * 0.24, (hzb + cranz) / 2, hw * 0.5, s * 0.06, (hzb - cranz) * 0.5, d.A)
        for k in range(5):
            z = hzb - (k + 0.5) * (hzb - cranz) / 5
            for sx in (-1, 1):
                sk.box(sx * hw * 0.51 - s * 0.02, top - s * 0.01, z - s * 0.03, sx * hw * 0.51 + s * 0.02, top + s * 0.05, z + s * 0.03, d.A2)
    if d.theme == "Candy" and not look.get("Dome"):
        sprinkles(d, sk, -hw * 0.3, hw * 0.3, top + s * 0.012, cranz, hzb, 4)
    if d.theme == "Ice":
        frost_back(d, sk, hw, cranz, hzb, top)
    # legs
    lw = s * 0.22 * slim
    for side, key in ((-1, "LegL"), (1, "LegR")):
        px = side * W * 0.36
        lp = (px, -H * 0.1, zb - L * 0.32)
        g = d.piece(key, "Pelvis", "Body", key, lp)
        cx = side * (W / 2 - lw * 0.2)
        # thigh, shin, ankle, foot, toes + claws
        cb(g, cx, -H * 0.15 - hip * 0.16, lp[2], lw * 1.05, hip * 0.46, lw * 1.6, d.P)
        cb(g, cx, -hip * 0.55, lp[2] + lw * 0.3, lw * 0.75, hip * 0.36, lw * 0.8, d.P2 if d.theme != "Candy" else d.P)
        cb(g, cx, -hip * 0.82, lp[2] + lw * 0.1, lw * 0.7, hip * 0.2, lw * 0.7, d.P2 if d.theme != "Candy" else d.P)
        cb(g, cx, -hip + hip * 0.045, lp[2] - lw * 0.35, lw * 1.0, hip * 0.09, lw * 1.6, d.P2)
        for k in (-1, 0, 1):
            tx = cx + k * lw * 0.32
            g.box(tx - lw * 0.13, -hip, lp[2] - lw * 1.35, tx + lw * 0.13, -hip + hip * 0.07, lp[2] - lw * 1.15, W_ if d.theme != "Ice" else rgb(232, 240, 248))
        if look.get("Raptor") or look.get("Claws"):
            # the sickle claw, held up off the ground
            g.box(cx + side * lw * 0.32 - lw * 0.08, -hip + hip * 0.09, lp[2] - lw * 1.05, cx + side * lw * 0.32 + lw * 0.08, -hip + hip * 0.2, lp[2] - lw * 0.75, W_)
        if d.theme == "Ice":
            fur_fringe(d, g, cx - lw * 0.55, cx + lw * 0.55, -H * 0.15 - hip * 0.38, lp[2] - lw * 0.7, lp[2] + lw * 0.7, shade(d.P, 0.88))
        elif d.theme == "Toy":
            rivets(d, g, [(cx + side * lw * 0.53, -H * 0.15 - hip * 0.05, lp[2], side)])
    # arms
    big_claws = look.get("BigClaws")
    al = s * (0.55 if big_claws else 0.3 if look.get("Dome") else 0.38)
    at = max(s * (0.09 if big_claws else 0.075) * slim, 0.12)
    for side, key in ((-1, "ArmL"), (1, "ArmR")):
        ap = (side * W * 0.44, -H * 0.05, zf + L * 0.2)
        a = d.piece(key, "Pelvis", "Body", key, ap)
        cx = side * (W / 2 + at * 0.3)
        cb(a, cx, ap[1] - al * 0.25, ap[2], at * 1.2, al * 0.5, at * 1.3, d.P)
        cb(a, cx, ap[1] - al * 0.5, ap[2] - al * 0.22, at, at, al * 0.45, d.P2 if d.theme != "Candy" else d.P)
        n_cl = 3 if not look.get("Dome") else 2
        cl = s * 0.19 if big_claws else at * 1.1
        for k in range(n_cl):
            ox = cx + (k - (n_cl - 1) / 2) * at * 0.38
            a.box(ox - at * 0.12, ap[1] - al * 0.5 - cl, ap[2] - al * 0.42 - at * 0.15, ox + at * 0.12, ap[1] - al * 0.5 + at * 0.2, ap[2] - al * 0.42 + at * 0.15,
                  d.A if (big_claws and d.theme == "Toy") else W_)
        if d.theme == "Ice":
            fur_fringe(d, a, cx - at * 0.7, cx + at * 0.7, ap[1] - al * 0.3, ap[2] - at * 0.6, ap[2] + at * 0.6, shade(d.P, 0.88))
    # tail
    tail(d, (0, H * 0.12, zb - L * 0.04), s * (1.15 if not look.get("Raptor") else 1.25), H * 0.72, W * 0.66, droop=0.1)


def quad(d):
    s, look = d.s, d.look
    L, W, H = s * 1.15, s * 0.62, s * 0.55
    if look.get("LowBody"):
        H *= 0.78
        W *= 1.12
    leg_len = s * (0.34 if look.get("LowBody") else 0.46)
    hip = leg_len + H * 0.25
    d.hip = hip
    zf, zb = -L / 2, L / 2
    b = d.piece("Body", "Pelvis", "Body")
    cb(b, 0, 0, 0, W, H, L * 0.84, d.P)
    cb(b, 0, -H * 0.04, zf + L * 0.07, W * 0.88, H * 0.88, L * 0.14, d.P)
    cb(b, 0, -H * 0.02, zb - L * 0.07, W * 0.9, H * 0.9, L * 0.14, d.P)
    cb(b, 0, H / 2 + s * 0.03, 0, W * 0.7, s * 0.06, L * 0.7, d.P2 if d.theme != "Toy" else d.P)
    y_top = H / 2 + s * 0.06
    body_dress(d, b, W, H, L, zf, zb, y_top if d.theme != "Toy" else H / 2)
    if look.get("Plates"):
        # armour: two rows of plates/spikes along the back + a spike row along each flank
        for sx in (-1, 1):
            for k in range(5):
                z = zf + L * 0.14 + k * L * 0.72 / 5
                c = d.A if k % 2 == 0 else d.A2
                x = sx * W * 0.26
                if d.theme == "Ice":
                    b.box(x - s * 0.05, y_top, z - s * 0.05, x + s * 0.05, y_top + s * 0.12, z + s * 0.05, c)
                    b.box(x - s * 0.025, y_top + s * 0.12, z - s * 0.025, x + s * 0.025, y_top + s * 0.18, z + s * 0.025, shade(c, 1.05))
                elif d.theme == "Candy":
                    b.box(x - s * 0.06, y_top, z - s * 0.06, x + s * 0.06, y_top + s * 0.07, z + s * 0.06, c)
                    b.box(x - s * 0.035, y_top + s * 0.07, z - s * 0.035, x + s * 0.035, y_top + s * 0.11, z + s * 0.035, c)
                else:
                    b.box(x - s * 0.06, y_top, z - s * 0.06, x + s * 0.06, y_top + s * 0.1, z + s * 0.06, c)
                xs = sx * (W / 2 + s * 0.04)
                b.box(min(sx * W / 2, xs), -H * 0.05, z - s * 0.04, max(sx * W / 2, xs), H * 0.12, z + s * 0.04, d.A if d.theme != "Candy" else d.A2)
    be = d.piece("Belly", "Body", "Belly")
    cb(be, 0, -H / 2 - s * 0.02, 0, W * 0.74, s * 0.06, L * 0.72, d.B)
    if d.theme == "Toy":
        wind_key(d, H / 2, zb - L * 0.25)
    # four pillar legs
    lw = s * 0.21
    for key, sx, sz in (("LegFL", -1, -1), ("LegFR", 1, -1), ("LegBL", -1, 1), ("LegBR", 1, 1)):
        lp = (sx * W * 0.34, -H * 0.25, sz * L * 0.32)
        g = d.piece(key, "Pelvis", "Body", key, lp)
        top_y = -H * 0.1
        cb(g, lp[0], (top_y + (-hip)) / 2 + hip * 0.05, lp[2], lw, top_y + hip - hip * 0.1, lw * 1.1, d.P)
        cb(g, lp[0], -hip + hip * 0.06, lp[2] - lw * 0.08, lw * 1.2, hip * 0.12, lw * 1.3, d.P2)
        for k in (-1, 0, 1):
            g.box(lp[0] + k * lw * 0.36 - lw * 0.12, -hip, lp[2] - lw * 0.75 - lw * 0.08, lp[0] + k * lw * 0.36 + lw * 0.12, -hip + hip * 0.08, lp[2] - lw * 0.55, W_ if d.theme != "Ice" else rgb(232, 240, 248))
        if d.theme == "Ice":
            fur_fringe(d, g, lp[0] - lw * 0.6, lp[0] + lw * 0.6, -H * 0.2 - hip * 0.25, lp[2] - lw * 0.6, lp[2] + lw * 0.6, shade(d.P, 0.88))
        elif d.theme == "Toy":
            rivets(d, g, [(lp[0] + sx * lw * 0.5, -H * 0.2, lp[2], sx)])
    # short neck + big head
    np_ = (0, 0, zf + L * 0.04)
    n = d.piece("NeckPart", "Pelvis", "Body", "Neck", np_)
    cb(n, 0, s * 0.02, zf - s * 0.06, W * 0.56, H * 0.62, s * 0.2, d.P)
    if d.theme == "Ice":
        fur_fringe(d, n, -W * 0.28, W * 0.28, -H * 0.28, zf - s * 0.15, zf + s * 0.02, shade(d.P, 0.88))
    hp = (0, -s * 0.04, zf - s * 0.12)
    hl, hh, hw = s * 0.46, s * 0.3, s * 0.36
    sk, (hzb, hzf, _, _, cranz) = head(d, "NeckPart", hp, hl, hh, hw, beak=look.get("Beak"))
    top = hp[1] + hh * 0.95
    if look.get("Frill"):
        # a big frill behind the head with a trim, and (Candy) sprinkles on it
        fz = hzb + s * 0.02
        fr_w, fr_h = s * 0.66, s * 0.5
        sk.box(-fr_w / 2, top - s * 0.12, fz - s * 0.05, fr_w / 2, top - s * 0.12 + fr_h, fz + s * 0.03, d.A)
        sk.box(-fr_w / 2 - s * 0.03, top - s * 0.12 + fr_h * 0.6, fz - s * 0.045, fr_w / 2 + s * 0.03, top - s * 0.12 + fr_h + s * 0.03, fz + s * 0.025, d.A2)
        for k in range(5):
            x = -fr_w / 2 + (k + 0.5) * fr_w / 5
            sk.box(x - s * 0.04, top - s * 0.12 + fr_h + s * 0.03, fz - s * 0.04, x + s * 0.04, top - s * 0.12 + fr_h + s * 0.09, fz + s * 0.02, d.A2)
        if d.theme == "Candy":
            for _ in range(8):
                x, y = d.rng.uniform(-fr_w * 0.4, fr_w * 0.4), d.rng.uniform(top, top + fr_h * 0.45)
                cols = [rgb(176, 226, 204), rgb(250, 222, 130), rgb(190, 164, 228), rgb(240, 150, 184)]
                sk.box(x - s * 0.03, y - s * 0.008, fz - s * 0.065, x + s * 0.03, y + s * 0.008, fz - s * 0.05, cols[d.rng.randrange(4)])
    if look.get("Horns"):
        # brow horns forward-up (candy-cane bands in Candy), and a nose horn
        def horn(x, y, z, length, w):
            n_seg = 5
            for k in range(n_seg):
                t = k / n_seg
                c = (rgb(222, 58, 78) if k % 2 == 0 else W_) if d.theme == "Candy" else (d.A if d.theme == "Toy" else rgb(232, 236, 240))
                ww = w * (1 - t * 0.55)
                sk.box(x - ww / 2, y + t * length * 0.55, z - t * length * 0.85 - ww / 2, x + ww / 2, y + t * length * 0.55 + length * 0.14, z - t * length * 0.85 + ww / 2, c)
        for sx in (-1, 1):
            horn(sx * hw * 0.3, top - s * 0.02, cranz + (hzb - cranz) * 0.3, s * 0.42, s * 0.08)
        horn(0, hp[1] + hh * 0.55, hzf + s * 0.1, s * 0.18, s * 0.07)
    # tail (+ club)
    tail(d, (0, H * 0.05, zb - L * 0.03), s * 0.85, H * 0.62, W * 0.5, droop=0.12, club=look.get("Club"))


def flyer(d):
    s, look = d.s, d.look
    L, W, H = s * 0.5, s * 0.24, s * 0.22
    hip = s * 0.38
    d.hip = hip
    zf, zb = -L / 2, L / 2
    b = d.piece("Body", "Pelvis", "Body")
    cb(b, 0, 0, 0, W, H, L, d.P)
    cb(b, 0, H / 2 + s * 0.015, 0, W * 0.6, s * 0.03, L * 0.7, d.P2)
    be = d.piece("Belly", "Body", "Belly")
    cb(be, 0, -H / 2 - s * 0.012, 0, W * 0.7, s * 0.03, L * 0.75, d.B)
    if d.theme == "Toy":
        wind_key(d, H / 2, zb - L * 0.3)
        stripes_band(d, b, W, H, 0, 0, d.A2, s * 0.05)
    # wings: a bony leading edge + a stepped membrane tapering to the tip (own pieces, flapped)
    span, chord = s * 0.92, s * 0.36
    for side, key in ((-1, "WingL"), (1, "WingR")):
        wp = (side * W / 2, s * 0.03, zf + L * 0.35)
        wg = d.piece(key, "Pelvis", "Body", key, wp)
        n = 6
        for k in range(n):
            x0 = wp[0] + side * k * span / n
            x1 = wp[0] + side * (k + 1) * span / n
            c = chord * (1 - k / n * 0.75)
            col = d.A if (d.theme != "Toy" or k < n - 1) else d.A2
            if d.theme == "Ice" and k % 2:
                col = shade(d.A, 0.95)
            wg.box(min(x0, x1), wp[1] - s * 0.015, wp[2] - s * 0.04, max(x0, x1), wp[1] + s * 0.015, wp[2] - s * 0.04 + c, col)
            wg.box(min(x0, x1), wp[1] - s * 0.01, wp[2] - s * 0.06, max(x0, x1), wp[1] + s * 0.04, wp[2] - s * 0.02, d.P)        # arm bone
        if d.theme == "Toy":
            # painted roundel on each wing
            cx = wp[0] + side * span * 0.45
            wg.box(cx - s * 0.06, wp[1] + s * 0.015, wp[2] + s * 0.05, cx + s * 0.06, wp[1] + s * 0.022, wp[2] + s * 0.17, d.A2)
        elif d.theme == "Ice":
            fur_fringe(d, wg, min(wp[0], wp[0] + side * span * 0.4), max(wp[0], wp[0] + side * span * 0.4), wp[1] - s * 0.015, wp[2] + chord * 0.5, wp[2] + chord * 0.95, shade(d.A, 0.9))
    # neck + head with a long beak and a back crest
    np_ = (0, s * 0.04, zf)
    n = d.piece("NeckPart", "Pelvis", "Body", "Neck", np_)
    cb(n, 0, s * 0.07, zf - s * 0.07, W * 0.5, s * 0.16, s * 0.16, d.P)
    hp = (0, s * 0.1, zf - s * 0.14)
    sk, (hzb, hzf, _, _, cranz) = head(d, "NeckPart", hp, s * 0.42, s * 0.12, s * 0.14, beak=True, long_snout=True)
    top = hp[1] + s * 0.12 * 0.95
    # back crest
    for k in range(4):
        sk.box(-s * 0.02, top - s * 0.01 + k * s * 0.03, hzb - s * 0.02 + k * s * 0.07, s * 0.02, top + s * 0.06 + k * s * 0.03, hzb + s * 0.08 + k * s * 0.07, d.A2 if d.theme != "Ice" else d.A)
    # little legs
    for side, key in ((-1, "LegL"), (1, "LegR")):
        lp = (side * W * 0.3, -H * 0.4, zb - L * 0.2)
        g = d.piece(key, "Pelvis", "Body", key, lp)
        cb(g, lp[0], (-H * 0.4 - hip) / 2, lp[2], s * 0.05, hip - H * 0.4, s * 0.05, d.P2)
        cb(g, lp[0], -hip + s * 0.015, lp[2] - s * 0.04, s * 0.08, s * 0.03, s * 0.12, d.P2)
    t = d.piece("Tail1", "Pelvis", "Tail", "Tail1", (0, 0, zb))
    cb(t, 0, 0, zb + s * 0.06, s * 0.06, s * 0.06, s * 0.14, d.P)


def croc(d):
    s, look = d.s, d.look
    L, W, H = s * 1.0, s * 0.42, s * 0.24
    leg_len = s * 0.14
    hip = leg_len + H * 0.32
    d.hip = hip
    zf, zb = -L / 2, L / 2
    b = d.piece("Body", "Pelvis", "Body")
    cb(b, 0, 0, 0, W, H, L, d.P)
    # scutes: two rows of ridges (ice crystals in the Ice theme)
    for k in range(7):
        z = zf + L * 0.08 + k * L * 0.84 / 7
        for sx in (-1, 1):
            c = d.A if d.theme == "Ice" else d.P2
            b.box(sx * W * 0.2 - s * 0.03, H / 2, z, sx * W * 0.2 + s * 0.03, H / 2 + s * 0.05, z + s * 0.06, c)
    if d.theme == "Ice":
        frost_back(d, b, W, zf + L * 0.1, zb - L * 0.1, H / 2)
        for sx in (-1, 1):
            x0 = sx * W / 2
            fur_fringe(d, b, min(x0, x0 + sx * s * 0.05), max(x0, x0 + sx * s * 0.05), H * 0.1, zf + L * 0.1, zb - L * 0.1, shade(d.P, 0.88))
    be = d.piece("Belly", "Body", "Belly")
    cb(be, 0, -H / 2 - s * 0.01, 0, W * 0.8, s * 0.03, L * 0.85, d.B)
    lw = s * 0.11
    for key, sx, sz in (("LegFL", -1, -1), ("LegFR", 1, -1), ("LegBL", -1, 1), ("LegBR", 1, 1)):
        lp = (sx * W * 0.48, -H * 0.1, sz * L * 0.3)
        g = d.piece(key, "Pelvis", "Body", key, lp)
        cb(g, sx * (W / 2 + lw * 0.6), -H * 0.15, lp[2], lw * 1.4, lw * 0.9, lw, d.P)                  # upper leg out sideways
        cb(g, sx * (W / 2 + lw * 1.1), (-H * 0.15 - hip) / 2, lp[2], lw * 0.8, hip - H * 0.15, lw * 0.8, d.P2)
        cb(g, sx * (W / 2 + lw * 1.1), -hip + s * 0.015, lp[2] - lw * 0.3, lw * 1.2, s * 0.03, lw * 1.4, d.P2)
    hp = (0, s * 0.0, zf)
    sk, (hzb, hzf, _, _, cranz) = head(d, "Pelvis", hp, s * 0.38, s * 0.15, s * 0.32, long_snout=True)
    if d.theme == "Ice":
        # icicles hanging off the jaw line
        for k in range(5):
            z = cranz - k * s * 0.06
            for sx in (-1, 1):
                sk.box(sx * s * 0.08 - s * 0.01, hp[1] - s * 0.06, z - s * 0.01, sx * s * 0.08 + s * 0.01, hp[1], z + s * 0.01, d.A2)
    tail(d, (0, 0, zb), s * 0.95, H * 0.8, W * 0.6, droop=0.02)


FORMS = {"Biped": biped, "Quad": quad, "Flyer": flyer, "Croc": croc}


def build_dino(theme, species, collection):
    d = Dino(theme, species)
    FORMS[d.form](d)
    objs, tris = [], {}
    for key, sh in d.pieces.items():
        obj, t = build_object(sh, collection)
        objs.append(obj)
        tris[key] = t
    rig = {
        "Species": d.name, "BaseSpecies": species, "Theme": theme, "Form": d.form, "Size": d.s,
        "HipHeight": round(d.hip, 4), "Pieces": d.rig, "Tris": tris,
    }
    if d.G:
        rig["GlowColor"] = [round(c * 255) for c in d.G[:3]]
    return objs, rig


def build_theme(theme):
    col = get_collection(f"PH_Dinos_{theme}")
    all_objs, rigs = [], {}
    for i, sp in enumerate(THEME_SPECIES[theme]):
        objs, rig = build_dino(theme, sp, col)
        for o in objs:
            o.location.x = i * 30
            o.location.y = 200
        all_objs += objs
        rigs[sp] = rig
    return all_objs, rigs


def export_theme(theme, objs, rigs, base_dir):
    export_glb(objs, f"{base_dir}/dinos_{theme}.glb")
    man = kit_manifest(objs, f"{base_dir}/dinos_{theme}_pieces.json")
    for sp, rig in rigs.items():
        pre = rig["Species"] + "_"
        rig["Centres"] = {k[len(pre):]: v["centre"] for k, v in man.items() if k.startswith(pre)}
        rig["Sizes"] = {k[len(pre):]: v["size"] for k, v in man.items() if k.startswith(pre)}
    with open(f"{base_dir}/dinos_{theme}_rigs.json", "w") as f:
        json.dump(rigs, f, indent=1)
    return rigs
