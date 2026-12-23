# icon_studio.py (v167): every picture in the UI, modelled as a chunky glossy toy and rendered in Blender.
#
#   blender -b -P icon_studio.py -- <outdir> [Name Name ...]      (no names = all that aren't rendered yet)
#
# One recipe (a small function) per picture. Pictures face -Y: x = right, z = up, about 2 units tall.
# tools/pack_icons.py then trims them, draws the ink outline and packs the sheets for Roblox.
import bpy, sys, os, math, random, time, shutil
from mathutils import Matrix, Vector, Euler

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "icons"
RES = 256

PAL = dict(
    ink="20245c", dark="3a4280", black="181b3a", white="ffffff", cream="fff0cf", bone="fff1d2", tan="f0bd78",
    gold="ffc61a", dgold="ff9a0a", orange="ff8412", red="ff2f3d", dred="c4142e", pink="ff5aa6", rose="ff9ac8",
    purple="9440ff", dpurple="5f22c4", lilac="c79bff", blue="1f7dff", dblue="1a4fd0", sky="4cc4ff", ice="b4ecff",
    cyan="16dbe6", teal="0ab79a", green="2fcb45", lime="a4ea2c", dgreen="12883c", brown="b9652a", dbrown="7c3f1a",
    steel="c3d0e8", dsteel="7a8ab4", stone="98a4c4", dstone="6b7699", yellow="ffe13a",
)
GLOW = dict(lava=("ff5a0a", 2.2), hot=("ffb020", 2.4), neon=("38f5ff", 1.8), void=("b03cff", 1.8), acid=("8bff3a", 1.6),
            flame=("ff7a10", 1.6), core=("ffe45c", 2.2), blood=("ff2038", 1.4), pinkglow=("ff5ad0", 1.6))
GLASS = dict(glass="bfefff", amberglass="ffa01a", redglass="ff4a5a", greenglass="6bff7a", blueglass="58b8ff", purpleglass="b86bff")
mats = {}


def lin(h):
    v = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4) for c in v)


def M(name):
    if name in mats:
        return mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Roughness"].default_value = 0.34
    p.inputs["Coat Weight"].default_value = 0.35
    p.inputs["Coat Roughness"].default_value = 0.12
    if name in GLOW:
        h, e = GLOW[name]
        p.inputs["Base Color"].default_value = (*lin(h), 1)
        p.inputs["Emission Color"].default_value = (*lin(h), 1)
        p.inputs["Emission Strength"].default_value = e * 0.45
    elif name in GLASS:
        p.inputs["Base Color"].default_value = (*lin(GLASS[name]), 1)
        p.inputs["Emission Color"].default_value = (*lin(GLASS[name]), 1)
        p.inputs["Emission Strength"].default_value = 0.22
        p.inputs["Roughness"].default_value = 0.08
        p.inputs["Coat Weight"].default_value = 1
    else:
        p.inputs["Base Color"].default_value = (*lin(PAL.get(name, name)), 1)
        if name in ("steel", "dsteel"):
            p.inputs["Metallic"].default_value = 0.2
            p.inputs["Roughness"].default_value = 0.24
    mats[name] = m
    return m


def rad(r):
    return Euler([math.radians(a) for a in r]).to_matrix().to_4x4()


GROUP = [Matrix.Identity(4)]


class at:  # with at(loc, rot, scale): everything inside moves together
    def __init__(self, loc=(0, 0, 0), rot=(0, 0, 0), s=1):
        self.m = Matrix.Translation(loc) @ rad(rot) @ Matrix.Diagonal((s, s, s, 1))

    def __enter__(self):
        GROUP.append(GROUP[-1] @ self.m)

    def __exit__(self, *a):
        GROUP.pop()


def put(data, c, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), pre=None, smooth=True, bevel=0):
    o = bpy.data.objects.new("o", data)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(M(c))
    if isinstance(scale, (int, float)):
        scale = (scale,) * 3
    o.matrix_world = GROUP[-1] @ Matrix.Translation(loc) @ rad(rot) @ Matrix.Diagonal((*scale, 1)) @ (pre or Matrix.Identity(4))
    if data.id_type == "MESH":
        for f in data.polygons:
            f.use_smooth = smooth
        if bevel:
            b = o.modifiers.new("b", "BEVEL")
            b.width, b.segments, b.limit_method = bevel, 4, "ANGLE"
            b.harden_normals = True
    return o


def mesh(v, f):
    m = bpy.data.meshes.new("m")
    m.from_pydata([tuple(p) for p in v], [], f)
    m.update()
    return m


def B(size, loc=(0, 0, 0), c="steel", rot=(0, 0, 0), b=0.07, top=1.0):
    """box; top < 1 tapers it upward"""
    x, y, z = [s / 2 for s in size]
    v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z)]
    v += [(a * top, d * top, z) for a, d in ((-x, -y), (x, -y), (x, y), (-x, y))]
    f = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return put(mesh(v, f), c, loc, rot, bevel=min(b, min(size) * 0.45))


def L(prof, c="white", loc=(0, 0, 0), rot=(0, 0, 0), n=48, scale=(1, 1, 1), smooth=True, bevel=0):
    """lathe: profile [(radius, z)] bottom to top, spun round z"""
    v, f = [], []
    for r, z in prof:
        for i in range(n):
            a = 2 * math.pi * i / n
            v.append((r * math.cos(a), r * math.sin(a), z))
    for j in range(len(prof) - 1):
        for i in range(n):
            k = (i + 1) % n
            f.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
    f.append(tuple(reversed(range(n))))
    f.append(tuple(range((len(prof) - 1) * n, len(prof) * n)))
    return put(mesh(v, f), c, loc, rot, scale, smooth=smooth, bevel=bevel)


def C(r, h, loc=(0, 0, 0), c="steel", rot=(0, 0, 0), b=0.05, r2=None, n=48):
    """cylinder / cone along z"""
    r2 = r if r2 is None else r2
    return L([(r, -h / 2), (max(r2, 0.001), h / 2)], c, loc, rot, n, smooth=n > 12, bevel=b)


FRONT = (90, 0, 0)  # turns a cylinder's face to the camera


def disc(r, d, loc=(0, 0, 0), c="gold", b=0.06, n=64):
    return C(r, d, loc, c, FRONT, b, n=n)


def S(r, loc=(0, 0, 0), c="white", s=(1, 1, 1), rot=(0, 0, 0)):
    n = 14
    return L([(max(r * math.cos(a), 0.0005), r * math.sin(a)) for a in [math.pi * (i / n - 0.5) for i in range(n + 1)]], c, loc, rot, 32, s)


def T(R, r, loc=(0, 0, 0), c="gold", rot=(0, 0, 0), arc=360, start=0, s=(1, 1, 1)):
    """ring facing the camera (in the xz plane)"""
    n = max(8, int(arc / 7))
    pts = [(R * math.cos(math.radians(start + arc * i / n)), 0, R * math.sin(math.radians(start + arc * i / n))) for i in range(n + (0 if arc >= 360 else 1))]
    return tube(pts, r, c, loc, rot, closed=arc >= 360, scale=s)


def tube(pts, r, c="steel", loc=(0, 0, 0), rot=(0, 0, 0), radii=None, closed=False, smooth=False, scale=(1, 1, 1)):
    cu = bpy.data.curves.new("c", "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution, cu.use_fill_caps = "3D", r, 6, True
    if smooth:
        sp = cu.splines.new("BEZIER")
        sp.bezier_points.add(len(pts) - 1)
        for i, p in enumerate(pts):
            q = sp.bezier_points[i]
            q.co = p
            q.handle_left_type = q.handle_right_type = "AUTO"
            q.radius = radii[i] if radii else 1
        sp.resolution_u = 14
    else:
        sp = cu.splines.new("POLY")
        sp.points.add(len(pts) - 1)
        for i, p in enumerate(pts):
            sp.points[i].co = (*p, 1)
            sp.points[i].radius = radii[i] if radii else 1
        sp.use_smooth = True
    sp.use_cyclic_u = closed
    o = put(cu, c, loc, rot, scale)
    if not closed:
        for i in (0, -1):  # round ends
            k = r * (radii[i] if radii else 1)
            if k > 0.012:
                with at(loc, rot):
                    S(k, pts[i], c)
    return o


def rnd(pts, r):
    """round the corners of a 2D outline"""
    if r <= 0:
        return pts
    out, n = [], len(pts)
    for i in range(n):
        p0, p, p1 = Vector(pts[i - 1]), Vector(pts[i]), Vector(pts[(i + 1) % n])
        a, b = (p0 - p), (p1 - p)
        k = min(r, a.length * 0.48, b.length * 0.48)
        s, e = p + a.normalized() * k, p + b.normalized() * k
        for j in range(7):
            t = j / 6
            out.append(tuple(s * (1 - t) ** 2 + p * 2 * t * (1 - t) + e * t * t))
    return out


def P(pts, d=0.3, c="gold", loc=(0, 0, 0), rot=(0, 0, 0), r=0.08, b=0.07, scale=(1, 1, 1), holes=()):
    """flat shape [(x, z)] with thickness d and soft edges, facing the camera"""
    cu = bpy.data.curves.new("p", "CURVE")
    cu.dimensions, cu.fill_mode = "2D", "BOTH"
    b = min(b, d * 0.48)
    cu.extrude, cu.bevel_depth, cu.bevel_resolution, cu.offset = max(d / 2 - b, 0.001), b, 4, 0.0  # (an inward offset cracks at sharp corners)
    for ring in [rnd(pts, r)] + [rnd(h, r) for h in holes]:
        sp = cu.splines.new("POLY")
        sp.points.add(len(ring) - 1)
        for i, p in enumerate(ring):
            sp.points[i].co = (p[0], p[1], 0, 1)
        sp.use_cyclic_u = True
    return put(cu, c, loc, rot, scale, pre=rad(FRONT))


def puff(pts, d=0.6, c="red", loc=(0, 0, 0), rot=(0, 0, 0), mid=(0, 0)):
    """a pillow: the outline blown up like a balloon (outline must be seen whole from mid)"""
    v, f, n, k = [], [], len(pts), 9
    for j in range(k):
        a = math.pi * (j / (k - 1) - 0.5) * 0.985
        s, y = max(0.02, math.cos(a)) ** 0.62, math.sin(a) * d / 2
        v += [(mid[0] + (x - mid[0]) * s, y, mid[1] + (z - mid[1]) * s) for x, z in pts]
    for j in range(k - 1):
        for i in range(n):
            e = (i + 1) % n
            f.append((j * n + i, j * n + e, (j + 1) * n + e, (j + 1) * n + i))
    f += [tuple(reversed(range(n))), tuple(range((k - 1) * n, k * n))]
    m = mesh(v, f)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(m)
    bm.free()
    return put(m, c, loc, rot)


def TXT(s, size, loc=(0, 0, 0), c="white", d=0.2, rot=(0, 0, 0)):
    cu = bpy.data.curves.new("t", "FONT")
    cu.body, cu.size, cu.align_x, cu.align_y = s, size, "CENTER", "CENTER"
    cu.extrude, cu.bevel_depth, cu.bevel_resolution = d / 2, 0.035, 3
    try:
        cu.font = bpy.data.fonts.load(r"C:\Windows\Fonts\ariblk.ttf", check_existing=True)
    except Exception:
        pass
    return put(cu, c, loc, rot, pre=rad(FRONT))


def circ(r, n=40, cx=0, cz=0, sx=1, sz=1, a0=0, a1=360):
    k = n if a1 - a0 >= 360 else n + 1
    return [(cx + r * sx * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * sz * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(k)]


def star(n, R, r, a=90):
    return [((R if i % 2 == 0 else r) * math.cos(math.radians(a + 180 * i / n)), (R if i % 2 == 0 else r) * math.sin(math.radians(a + 180 * i / n))) for i in range(2 * n)]


def heart(s=1):
    o = []
    for i in range(48):
        t = 2 * math.pi * i / 48
        o.append((s * 0.062 * 16 * math.sin(t) ** 3, s * 0.062 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) + 0.08))
    return o


def rock(r, loc=(0, 0, 0), c="stone", s=(1, 1, 1), seed=1, sub=2, jag=0.16, rot=(0, 0, 0)):
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    g = random.Random(seed)
    for v in bm.verts:
        v.co *= 1 + g.uniform(-jag, jag)
    m = bpy.data.meshes.new("r")
    bm.to_mesh(m)
    return put(m, c, loc, rot, s, smooth=False, bevel=r * 0.05)


def crystal(h, r, loc=(0, 0, 0), c="purpleglass", rot=(0, 0, 0), n=6):
    """a pointed crystal standing on loc"""
    return L([(r * 0.8, 0), (r, h * 0.62), (0.001, h)], c, loc, rot, n, smooth=False, bevel=0.02)


def cut(r, c, loc=(0, 0, 0), rot=(0, 0, 0), sz=1.0):
    """a cut gem (brilliant), point down"""
    return L([(0.001, -r * 0.95 * sz), (r, r * 0.12 * sz), (r * 0.62, r * 0.55 * sz)], c, loc, rot, 8, smooth=False, bevel=0.02)


def eyes(x, z, y, r=0.14, gap=None, pup="black"):
    for sx in ((-1, 1) if gap else (0,)):
        px = x + (gap or 0) * sx
        S(r, (px, y, z), "white")
        S(r * 0.6, (px + r * 0.12, y - r * 0.62, z), pup)
        S(r * 0.2, (px - r * 0.12, y - r * 1.15, z + r * 0.28), "white")


# families --------------------------------------------------------------------------------------------
def coin(r=0.95, face="paw", c="gold", d="dgold"):
    disc(r, 0.32, (0, 0, 0), c, 0.09)
    T(r * 0.83, 0.05, (0, -0.17, 0), "yellow")
    disc(r * 0.76, 0.05, (0, -0.15, 0), d, 0.02)
    if face == "paw":
        paw(r * 0.52, "yellow", -0.24, 0.16)


def paw(s, c, y=0, d=0.3):
    P(rnd([(-0.62 * s, -0.55 * s), (-0.3 * s, 0.18 * s), (0.3 * s, 0.18 * s), (0.62 * s, -0.55 * s), (0.2 * s, -0.8 * s), (-0.2 * s, -0.8 * s)], 0.3 * s), d, c, (0, y, -0.02), r=0.02, b=d * 0.4)
    for x, z, a in ((-0.62, 0.32, 24), (0, 0.62, 0), (0.62, 0.32, -24)):
        P(circ(0.27 * s, 24, 0, 0, 0.82, 1.15), d, c, (x * s, y, z * s), (0, a, 0), r=0, b=d * 0.4)


def pick(head, handle="brown", edge="white", gem=None, wrap="dbrown"):
    with at((0, 0, 0), (0, 40, 0)):
        tube([(0, 0, -1.25), (0, 0, 0.8)], 0.13, handle)
        for z in (-1.1, -0.92, -0.74):
            T(0.135, 0.045, (0, 0, z), wrap, (90, 0, 0))
        top = [(x, 0.98 - 0.42 * abs(x) ** 1.7) for x in [i / 10 * 1.25 for i in range(-10, 11)]]
        low = [(x * 0.96, 0.56 - 0.18 * abs(x) ** 1.8) for x in [i / 10 * 1.05 for i in range(10, -11, -1)]]
        P(top + low, 0.34, head, (0, 0, 0), r=0.03, b=0.11)
        B((0.42, 0.46, 0.5), (0, 0, 0.77), wrap if not gem else "gold", b=0.08)
        if gem:
            cut(0.2, gem, (0, -0.28, 0.8), (90, 0, 0))
        else:
            S(0.09, (0, -0.24, 0.77), "steel")


def rod(pole, grip="brown", reel="red", tip="white", deco=None):
    with at((0.05, 0, 0)):
        tube([(-0.95, 0, -1.1), (0.0, 0, 0.1), (0.72, 0, 0.98), (1.02, 0, 1.12)], 0.095, pole, radii=[1.25, 1.0, 0.7, 0.45], smooth=True)
        tube([(-1.02, 0, -1.19), (-0.6, 0, -0.64)], 0.16, grip)
        disc(0.29, 0.22, (-0.3, -0.16, -0.42), reel, 0.05)
        disc(0.13, 0.12, (-0.3, -0.31, -0.42), "steel", 0.03)
        S(0.08, (-0.12, -0.36, -0.56), "white")
        tube([(1.02, 0, 1.12), (1.08, 0, 0.5), (0.98, 0, -0.18)], 0.02, "white", smooth=True)
        S(0.21, (0.98, 0, -0.36), "red")
        L([(0.2145, 0), (0.18, 0.12), (0.1, 0.19), (0.001, 0.215)], "white", (0.98, 0, -0.36))
        T(0.12, 0.035, (0.92, 0, -0.76), "steel", arc=230, start=150)
        if deco:
            deco()


def fish(body, belly, fin, long=1.0, tall=1.0, tilt=-10, extra=None, eye=0.17, stripes=None):
    with at((0.05, 0, 0), (0, tilt, 0)):
        S(0.72, (0, 0, 0), body, (1.28 * long, 0.62, 0.92 * tall))
        S(0.66, (0.06, -0.035, -0.14 * tall), belly, (1.18 * long, 0.62, 0.72 * tall))
        k = 0.92 * long
        P([(-k + 0.12, 0), (-k - 0.62, 0.62 * tall), (-k - 0.42, 0), (-k - 0.62, -0.62 * tall)], 0.2, fin, r=0.16)
        P([(-0.45 * long, 0.5 * tall), (-0.15, 1.02 * tall), (0.42 * long, 0.5 * tall)], 0.16, fin, (0, 0.02, 0), r=0.16)
        P([(0, 0), (-0.42, -0.36), (-0.12, -0.42), (0.16, -0.08)], 0.12, fin, (0.1, -0.44, -0.1), (20, 0, 0), r=0.12)
        if stripes:
            for i, x in enumerate((-0.42, -0.12, 0.18)):
                S(0.735 - abs(x) * 0.1, (x * long, -0.005, 0.12 * tall), stripes, (0.11, 0.625, 0.78 * tall))
        eyes(0.6 * long, 0.16 * tall, -0.33, eye)
        tube([(0.62 * long, -0.4, -0.2 * tall), (0.74 * long, -0.33, -0.17 * tall), (0.86 * long, -0.2, -0.1 * tall)], 0.025, "ink", smooth=True)
        if extra:
            extra()


def eel(body, spot, fin):
    pts = [(-1.15, 0, -0.55), (-0.75, 0, 0.1), (-0.25, 0, -0.35), (0.25, 0, 0.12), (0.72, 0, 0.42)]
    tube(pts, 0.3, body, radii=[0.15, 0.62, 0.86, 1.0, 1.05], smooth=True)
    S(0.4, (0.82, 0, 0.5), body, (1.15, 0.85, 0.85), (0, -20, 0))
    P([(-0.95, 0), (-0.3, 0.42), (0.35, 0.05), (0.1, -0.2)], 0.1, fin, (0.2, 0.05, 0.3), r=0.15)
    for x, z in ((-0.68, 0.0), (-0.28, -0.3), (0.1, -0.02), (0.42, 0.24)):
        S(0.11, (x, -0.24, z), spot)
    eyes(0.9, 0.62, -0.28, 0.14)


def ore(c, glow=False, n=5, seed=3):
    rock(0.86, (0, 0.1, -0.18), "stone", (1.12, 0.85, 0.86), seed)
    rock(0.4, (0.72, -0.25, -0.62), "dstone", (1, 0.9, 0.8), seed + 1)
    g = random.Random(seed)
    spots = [(-0.38, -0.5, 0.28, -20), (0.3, -0.52, 0.32, 18), (-0.02, -0.68, -0.24, 0), (0.62, -0.42, -0.12, 34), (-0.66, -0.42, -0.3, -34)][:n]
    for x, y, z, a in spots:
        rock(0.25 + g.uniform(-0.03, 0.05), (x, y, z), c, (1, 0.8, 1.05), g.randint(1, 99), 1, 0.12)


def shards(c, c2, base="stone", hs=(1.75, 1.2, 1.05, 0.7)):
    for (x, a, r), h in zip(((0, -4, 0.36), (-0.42, -26, 0.27), (0.44, 24, 0.27), (0.75, 46, 0.19)), hs):
        crystal(h, r, (x, 0.0 if x == 0 else -0.16, -0.72), c if x == 0 or x > 0.5 else c2, (0, a, 0))
    crystal(0.6, 0.18, (-0.72, -0.2, -0.72), c, (0, -48, 0))
    rock(0.5, (0, -0.05, -0.8), base, (1.75, 1.0, 0.5), 7)


def armor(c, trim, gem, dark, spikes=False):
    body = [(-0.5, 0.86), (-0.92, 0.7), (-0.98, 0.28), (-0.72, 0.18), (-0.66, -0.82), (0, -1.02), (0.66, -0.82), (0.72, 0.18), (0.98, 0.28), (0.92, 0.7), (0.5, 0.86), (0.3, 0.55), (-0.3, 0.55)]
    P(body, 0.55, c, r=0.14, b=0.16)
    P([(-0.52, 0.3), (0, 0.12), (0.52, 0.3), (0.46, -0.18), (0, -0.4), (-0.46, -0.18)], 0.2, trim, (0, -0.27, 0), r=0.1)
    for z in (-0.5, -0.74):
        P([(-0.6, z + 0.09), (0, z - 0.1), (0.6, z + 0.09), (0.6, z - 0.06), (0, z - 0.25), (-0.6, z - 0.06)], 0.12, dark, (0, -0.27, 0), r=0.04)
    for s in (-1, 1):
        S(0.36, (0.84 * s, -0.02, 0.62), trim, (1, 0.95, 0.75), (0, 20 * s, 0))
        if spikes:
            C(0.14, 0.5, (0.98 * s, -0.04, 1.0), dark, (0, 24 * s, 0), 0.02, 0.01, 24)
    cut(0.21, gem, (0, -0.42, -0.02), (90, 0, 0))


def gun(body, accent, glow, dark="dark", long=1.0, scope=True, fat=1.0, drum=False, fin=None):
    with at((0, 0, 0.05), (0, -14, 0)):
        B((1.25 * long, 0.42, 0.5 * fat), (-0.05, 0, 0.12), body, b=0.12)
        B((0.72 * long, 0.47, 0.17), (0.02, 0, 0.12), accent, b=0.05)
        C(0.17 * fat, 0.75 * long, (0.62 * long + 0.28, 0, 0.16), dark, (0, 90, 0), 0.03)
        C(0.235 * fat, 0.24, (0.62 * long + 0.62 * long, 0, 0.16), accent, (0, 90, 0), 0.05)
        S(0.12 * fat, (0.62 * long + 0.62 * long + 0.1, 0, 0.16), glow)
        P([(-0.14, 0.1), (0.2, 0.1), (0.06, -0.62), (-0.28, -0.62)], 0.32, dark, (-0.32, 0, -0.18), r=0.08)
        P([(-0.3, 0.2), (-0.62, 0.26), (-0.66, -0.36), (-0.36, -0.22)], 0.3, dark, (-0.38 * long, 0, 0.02), r=0.08)
        T(0.15, 0.04, (0.05, 0, -0.26), dark, arc=200, start=170)
        if drum:
            C(0.3, 0.34, (0.32, 0, -0.26), glow, FRONT, 0.06)
        else:
            for i in range(3):
                S(0.085, (-0.28 + i * 0.26, -0.24, 0.24), glow)
        if scope:
            C(0.13, 0.62, (0.0, 0, 0.56 * fat + 0.02), dark, (0, 90, 0), 0.03)
            C(0.17, 0.12, (0.33, 0, 0.56 * fat + 0.02), accent, (0, 90, 0), 0.03)
            B((0.14, 0.14, 0.16), (0, 0, 0.42 * fat), dark, b=0.03)
        if fin:
            P([(-0.4, 0), (-0.1, 0.42), (0.1, 0.12), (0.34, 0.34), (0.45, 0)], 0.12, fin, (0.2, 0, 0.36 * fat), r=0.05)


def book(c, page="cream"):
    with at((0, 0, 0), (0, 8, 0)):
        B((1.3, 0.5, 1.65), (0, 0.02, 0), c, b=0.09)
        B((1.2, 0.36, 1.5), (0.08, 0, 0), page, b=0.03)
        B((1.3, 0.1, 1.65), (0, -0.22, 0), c, b=0.045)
        B((0.2, 0.54, 1.67), (-0.58, 0, 0), "gold", b=0.07)


def bottle(c, cap="brown", glow=None):
    L([(0.001, -0.95), (0.55, -0.93), (0.7, -0.7), (0.7, -0.25), (0.5, 0.12), (0.26, 0.34), (0.24, 0.62), (0.32, 0.64), (0.32, 0.76), (0.001, 0.77)], c, bevel=0)
    C(0.2, 0.34, (0, 0, 0.86), cap, b=0.05)


def bagpack(c, pocket, strap, buckle="gold"):
    P([(-0.72, -0.9), (-0.78, 0.3), (-0.5, 0.86), (0.5, 0.86), (0.78, 0.3), (0.72, -0.9)], 0.75, c, r=0.3, b=0.22)
    T(0.24, 0.07, (0, 0.1, 0.92), strap, arc=180)
    P([(-0.72, 0.22), (-0.48, 0.84), (0.48, 0.84), (0.72, 0.22), (0.4, -0.02), (-0.4, -0.02)], 0.24, pocket, (0, -0.4, 0), r=0.2, b=0.1)
    P([(-0.46, -0.76), (-0.46, -0.24), (0.46, -0.24), (0.46, -0.76)], 0.3, pocket, (0, -0.44, 0), r=0.12, b=0.1)
    B((0.24, 0.12, 0.32), (0, -0.56, 0.0), buckle, b=0.04)
    for s in (-1, 1):
        B((0.2, 0.6, 0.62), (0.82 * s, 0, -0.5), strap, b=0.08)


def fossil_scale(c, c2, glow=None):
    for x, z, s in ((0.42, 0.28, 0.82), (-0.42, 0.18, 0.86), (0.02, -0.28, 1.0)):
        y = -0.14 if z < 0 else 0.1
        P([(-0.6 * s, 0.5 * s), (0, 0.72 * s), (0.6 * s, 0.5 * s), (0.5 * s, -0.25 * s), (0, -0.8 * s), (-0.5 * s, -0.25 * s)], 0.26, c, (x, y, z), (0, 0, 0), r=0.18, b=0.11)
        P([(-0.32 * s, 0.32 * s), (0, 0.46 * s), (0.32 * s, 0.32 * s), (0, -0.42 * s)], 0.1, glow or c2, (x, y - 0.14, z), r=0.1, b=0.045)


def pelt(c, c2, spot):
    P([(-0.3, 1.0), (-0.42, 0.62), (-1.02, 0.86), (-0.92, 0.4), (-0.62, 0.16), (-0.66, -0.3), (-1.0, -0.62), (-0.72, -0.9), (-0.36, -0.62), (0, -1.05),
       (0.36, -0.62), (0.72, -0.9), (1.0, -0.62), (0.66, -0.3), (0.62, 0.16), (0.92, 0.4), (1.02, 0.86), (0.42, 0.62), (0.3, 1.0)], 0.24, c, r=0.16, b=0.1)
    P([(-0.3, 0.56), (-0.36, 0), (-0.3, -0.42), (0, -0.62), (0.3, -0.42), (0.36, 0), (0.3, 0.56)], 0.12, c2, (0, -0.12, 0), r=0.16, b=0.05)
    for x, z, r in ((-0.1, 0.3, 0.1), (0.14, 0.02, 0.12), (-0.1, -0.28, 0.09)):
        disc(r, 0.06, (x, -0.19, z), spot, 0.02)


def tooth(c, root, h=1.9, bend=0.5, ring="gold"):
    n = 9
    pts = [(-0.35 + bend * (i / (n - 1)) ** 2 * 1.5, 0, 0.85 - h * i / (n - 1)) for i in range(n)]
    tube(pts, 0.42, c, radii=[1.0, 1.02, 0.97, 0.88, 0.76, 0.6, 0.43, 0.24, 0.03])
    C(0.47, 0.3, (-0.35, 0, 0.78), root, b=0.08)
    if ring:
        T(0.47, 0.06, (-0.35, 0, 0.62), ring, (90, 0, 0))


def skull(c="bone", eye="ink", glow=None):
    S(0.78, (0, 0, 0.25), c, (1.05, 0.9, 0.95))
    B((0.86, 0.72, 0.5), (0, -0.16, -0.42), c, b=0.16)
    for s in (-1, 1):
        S(0.25, (0.33 * s, -0.56, 0.15), eye, (1, 0.6, 1.1))
        if glow:
            S(0.11, (0.33 * s, -0.7, 0.15), glow)
    P([(0, 0.16), (-0.1, -0.06), (0.1, -0.06)], 0.1, eye, (0, -0.68, -0.14), r=0.03)
    for x in (-0.27, -0.09, 0.09, 0.27):
        B((0.15, 0.2, 0.26), (x, -0.5, -0.68), "white", b=0.05)


def dinohead(c, c2, eye="yellow"):
    with at((0, 0, 0), (0, 0, -14)):
        S(0.62, (-0.32, 0, 0.3), c, (1.05, 0.78, 0.9))
        B((1.25, 0.68, 0.5), (0.36, 0, 0.18), c, b=0.2)
        B((1.05, 0.58, 0.26), (0.3, 0, -0.32), c2, (0, 10, 0), b=0.11)
        for x in (0.06, 0.3, 0.54, 0.78):
            C(0.085, 0.22, (x, -0.29, -0.12), "white", (180, 0, 0), 0.01, 0.01, 20)
        B((0.5, 0.62, 1.0), (-0.55, 0, -0.42), c, (0, 14, 0), b=0.2)
        for i, (x, z) in enumerate(((-0.92, 0.2), (-0.78, 0.62), (-0.42, 0.9))):
            C(0.17, 0.42, (x, 0, z), c2, (0, -70 + i * 32, 0), 0.02, 0.01, 24)
        eyes(-0.02, 0.5, -0.4, 0.19)
        B((0.42, 0.14, 0.12), (0.0, -0.46, 0.72), c, (0, 16, 0), b=0.05)
        S(0.06, (0.86, -0.3, 0.34), "ink")


def shield(c, c2, d=0.36):
    s = [(-0.85, 0.78), (0, 1.02), (0.85, 0.78), (0.8, -0.1), (0.46, -0.68), (0, -1.05), (-0.46, -0.68), (-0.8, -0.1)]
    P(s, d, c, r=0.16, b=0.12)
    P([(x * 0.74, z * 0.74) for x, z in s], 0.16, c2, (0, -d / 2, 0), r=0.12, b=0.06)


def gear(R, c, n=8, d=0.34, hole="ink", y=0, x=0, z=0):
    pts = []
    for i in range(n):
        a = 360 / n * i
        for da, r in ((-0.30, 0.76), (-0.2, 1.0), (0.2, 1.0), (0.30, 0.76)):
            t = math.radians(a + da * 360 / n)
            pts.append((R * r * math.cos(t), R * r * math.sin(t)))
    P(pts, d, c, (x, y, z), r=0.05, b=0.09)
    disc(R * 0.32, d + 0.04, (x, y - 0.02, z), hole, 0.03)
    T(R * 0.38, 0.05, (x, y - d / 2, z), "white")


def bill(z, a, y):
    with at((0, y, z), (0, a, 0)):
        B((1.6, 0.12, 0.8), (0, 0, 0), "green", b=0.05)
        B((1.36, 0.08, 0.58), (0, -0.05, 0), "lime", b=0.03)


def flame(s=1, c="flame", c2="hot", c3="core", loc=(0, 0, 0)):
    out = [(0.05, 1.12), (-0.18, 0.62), (-0.44, 0.78), (-0.72, 0.1), (-0.72, -0.45), (-0.4, -0.88), (0.02, -0.98), (0.44, -0.86), (0.74, -0.4), (0.66, 0.16), (0.42, 0.5), (0.34, 0.2), (0.22, 0.7)]
    with at(loc, s=s):
        P(out, 0.42, c, r=0.2, b=0.18)
        P([(x * 0.66, z * 0.62 - 0.3) for x, z in out], 0.2, c2, (0, -0.22, 0), r=0.14, b=0.09)
        P([(0, 0.1), (-0.24, -0.4), (0, -0.78), (0.24, -0.4)], 0.14, c3, (0, -0.34, -0.02), r=0.14, b=0.06)


def moon(c, crater, y=0, s=1):
    outer = circ(1.0 * s, 40, 0, 0, a0=48, a1=312)
    inner = circ(0.82 * s, 30, 0.42 * s, 0, a0=283, a1=77)
    P(outer + inner, 0.46, c, (0.12, y, 0), (0, -18, 0), r=0.02, b=0.17)
    for x, z, r in ((-0.62, 0.22, 0.12), (-0.5, -0.38, 0.15), (-0.18, 0.72, 0.08)):
        disc(r * s, 0.05, (x * s + 0.12, y - 0.23, z * s), crater, 0.02)


def cloud(c, loc, s=1):
    for x, z, r in ((-0.55, 0, 0.32), (-0.12, 0.2, 0.44), (0.38, 0.08, 0.36), (0.72, -0.04, 0.24), (0.1, -0.06, 0.34)):
        S(r * s, (loc[0] + x * s, loc[1], loc[2] + z * s), c)


def syringe(liquid):
    with at((0, 0, 0), (0, 45, 0)):
        C(0.3, 1.15, (0, 0, 0), "glass", b=0.05)
        C(0.315, 0.62, (0, 0, -0.26), liquid, b=0.05)
        for z in (-0.02, 0.18, 0.38):
            B((0.24, 0.05, 0.05), (0.02, -0.31, z), "ink", b=0.02)
        C(0.42, 0.12, (0, 0, 0.62), "white", b=0.04)
        C(0.1, 0.5, (0, 0, 0.86), "steel", b=0.02)
        C(0.32, 0.14, (0, 0, 1.12), "red", b=0.05)
        C(0.17, 0.2, (0, 0, -0.66), "white", b=0.04)
        C(0.045, 0.5, (0, 0, -0.98), "steel", b=0.0, r2=0.012)


def egg(c, spot, loc=(0, 0, 0), s=1):
    pf = []
    for i in range(25):
        t = math.pi * (i / 24 - 0.5)
        pf.append((max(0.001, 0.74 * math.cos(t) * (1 - 0.16 * math.sin(t))), 0.98 * math.sin(t)))
    with at(loc, (0, 8, 0), s):
        L(pf, c)
        for a, z, r in ((-28, 0.4, 0.19), (30, 0.12, 0.23), (-36, -0.3, 0.2), (12, -0.55, 0.17), (4, 0.7, 0.13), (62, -0.36, 0.17), (-68, 0.06, 0.16)):
            k = 0.74 * math.sqrt(max(0, 1 - (z / 0.98) ** 2)) * (1 - 0.16 * z / 0.98)
            t = math.radians(a - 90)
            S(r, (k * math.cos(t) * 0.955, k * math.sin(t) * 0.955, z), spot, (1, 0.3, 1.05), (0, 0, a))


def star5(R, c, d=0.36, y=0):
    P(star(5, R, R * 0.52), d, c, (0, y, 0), r=0.16 * R, b=0.14 * min(1, R))


def leaf(c, vein, rot=30, loc=(0, 0, 0), s=1):
    with at(loc, (0, rot, 0), s):
        P([(0, 1.15), (-0.34, 0.8), (-0.58, 0.2), (-0.46, -0.42), (0, -0.82), (0.46, -0.42), (0.58, 0.2), (0.34, 0.8)], 0.2, c, r=0.22, b=0.09)
        tube([(0, -0.12, -1.15), (0, -0.12, 0.85)], 0.05, vein, radii=[1.4, 0.5])
        for z in (-0.35, 0.0, 0.35):
            for s2 in (-1, 1):
                tube([(0, -0.12, z), (0.3 * s2, -0.1, z + 0.24)], 0.032, vein)


# the recipes --------------------------------------------------------------------------------------
R = {}


def icon(f):
    R[f.__name__] = f
    return f


@icon
def Map():
    for i, (x, a) in enumerate(((-0.66, 24), (0, -24), (0.66, 24))):
        B((0.76, 0.1, 1.5), (x, 0, 0.08 if i == 1 else 0), "cream", (0, 0, a), b=0.04)
        B((0.74, 0.04, 0.62 if i != 1 else 0.86), (x, -0.06, -0.34 if i != 1 else 0.24), "green" if i != 1 else "sky", (0, 0, a), b=0.02)
    tube([(-0.78, -0.24, -0.1), (-0.42, -0.1, 0.24), (0.0, -0.18, -0.2)], 0.045, "red", smooth=True)
    L([(0.001, -0.72), (0.15, -0.35), (0.36, 0.05), (0.42, 0.28), (0.36, 0.52), (0.2, 0.66), (0.001, 0.7)], "red", (0.42, -0.45, 0.5))
    S(0.17, (0.42, -0.82, 0.8), "white")


@icon
def Journal():
    book("orange")
    with at((0.06, -0.3, 0.05), (0, 8, 0)):
        paw(0.5, "cream", 0, 0.14)


@icon
def Melee():
    for s in (-1, 1):
        with at((0, 0.12 * s, 0), (0, 42 * s, 0)):
            P([(-0.17, -0.5), (-0.17, 0.95), (0, 1.3), (0.17, 0.95), (0.17, -0.5)], 0.16, "steel", r=0.03, b=0.06)
            B((0.05, 0.2, 1.3), (0, 0, 0.22), "white", b=0.02)
            B((0.72, 0.24, 0.17), (0, 0, -0.52), "gold", b=0.07)
            tube([(0, 0, -0.6), (0, 0, -1.0)], 0.1, "brown" if s < 0 else "dblue")
            S(0.15, (0, 0, -1.12), "red" if s < 0 else "cyan")


@icon
def Guns():
    gun("orange", "yellow", "neon")


@icon
def Armory():
    with at((0, 0.3, 0.05)):
        shield("red", "dred")
    with at((0, -0.1, -0.05), s=0.92):
        gun("orange", "yellow", "neon", scope=False)


@icon
def Weapons():
    gun("red", "gold", "neon", drum=True)


@icon
def Gear():
    bagpack("green", "lime", "dgreen")


@icon
def Backpacks():
    bagpack("orange", "yellow", "brown", "white")


@icon
def Backpack():
    bagpack("blue", "sky", "dblue")


@icon
def Garage():
    with at((0, 0, 0), (0, 0, 32)):
        B((1.75, 0.95, 0.42), (0, 0, -0.18), "orange", b=0.14)
        B((0.85, 0.86, 0.5), (-0.2, 0, 0.26), "orange", b=0.14, top=0.86)
        B((0.6, 0.9, 0.3), (-0.2, 0, 0.29), "ice", b=0.06)
        B((0.3, 0.98, 0.16), (0.72, 0, -0.32), "white", b=0.06)
        for x in (-0.55, 0.55):
            for y in (-0.5, 0.5):
                C(0.34, 0.26, (x, y, -0.42), "ink", FRONT, 0.09)
                C(0.16, 0.3, (x, y, -0.42), "white", FRONT, 0.05)
        for y in (-0.3, 0.3):
            S(0.12, (0.86, y, -0.1), "yellow")
        for y in (-0.28, 0.28):
            tube([(-0.46, y, 0.56), (0.06, y, 0.56)], 0.05, "white")


@icon
def Skills():
    star5(1.08, "gold", 0.42)
    star5(0.62, "yellow", 0.16, -0.24)


@icon
def XP():
    star5(1.08, "purple", 0.42)
    TXT("XP", 0.72, (0, -0.24, -0.06), "white", 0.14)


@icon
def DNA():
    for i in range(9):
        t = i / 8
        a = t * math.pi * 2.1
        x, y, z = 0.52 * math.cos(a), 0.4 * math.sin(a), -1.05 + 2.1 * t
        tube([(-x, -y, z), (x, y, z)], 0.055, ("yellow", "pink", "lime")[i % 3])
    for k, c in ((0, "cyan"), (math.pi, "purple")):
        tube([(0.52 * math.cos(t / 30 * math.pi * 2.1 + k), 0.4 * math.sin(t / 30 * math.pi * 2.1 + k), -1.05 + 2.1 * t / 30) for t in range(31)], 0.13, c)


@icon
def GeneLab():
    L([(0.001, -0.95), (0.8, -0.93), (0.86, -0.78), (0.3, 0.2), (0.28, 0.82), (0.36, 0.86), (0.36, 0.96), (0.001, 0.97)], "glass")
    L([(0.001, -0.9), (0.8, -0.9), (0.885, -0.77), (0.55, -0.22), (0.001, -0.2)], "greenglass", scale=(1.02, 1.02, 1))
    for x, z, r in ((-0.2, -0.45, 0.12), (0.25, -0.62, 0.15), (0.0, 0.1, 0.09), (0.1, 0.45, 0.07)):
        S(r, (x, -0.55 if z < 0 else -0.28, z), "lime")
    S(0.13, (0.18, 0, 1.18), "lime")


@icon
def Quests():
    B((1.35, 0.14, 1.65), (0, 0, 0), "brown", b=0.1)
    B((1.12, 0.1, 1.36), (0, -0.08, -0.05), "white", b=0.05)
    B((0.62, 0.24, 0.24), (0, -0.08, 0.8), "gold", b=0.08)
    for i, z in enumerate((0.36, -0.04, -0.44)):
        B((0.24, 0.08, 0.24), (-0.34, -0.14, z), ("green", "green", "steel")[i], b=0.05)
        B((0.52, 0.06, 0.11), (0.16, -0.14, z), "dsteel", b=0.03)
    P([(-0.62, 0.06), (-0.4, 0.26), (-0.14, -0.04), (0.5, 0.66), (0.72, 0.44), (-0.12, -0.52)], 0.26, "green", (0.28, -0.42, -0.42), r=0.07)


@icon
def Store():
    P([(-0.8, 0.42), (0.8, 0.42), (0.92, -0.95), (-0.92, -0.95)], 0.75, "pink", r=0.14, b=0.12)
    T(0.36, 0.08, (0, -0.2, 0.45), "white", arc=180, s=(1, 1, 1.35))
    star5(0.44, "yellow", 0.2, -0.44)
    B((1.62, 0.78, 0.16), (0, 0, 0.36), "rose", b=0.06)


@icon
def Settings():
    gear(1.05, "steel", 8, 0.42, "blue")


@icon
def Inventory():
    Chest()


@icon
def Chest():
    with at((0, 0, 0), (0, 0, 20)):
        B((1.75, 1.1, 0.8), (0, 0, -0.42), "brown", b=0.08)
        with at((0, 0, 0.0)):
            P(circ(0.58, 20, 0, 0, 1, 0.95, 0, 180), 1.75, "orange", (0, 0, 0), (0, 0, 90), r=0.02, b=0.07)
        for x in (-0.66, 0.66):
            B((0.24, 1.18, 0.84), (x, 0, -0.42), "gold", b=0.06)
            P(circ(0.63, 20, 0, 0, 1, 0.95, 0, 180), 0.24, "gold", (x, 0, 0), (0, 0, 90), r=0.02, b=0.05)
        B((1.8, 1.14, 0.14), (0, 0, -0.03), "gold", b=0.05)
        B((0.36, 0.2, 0.44), (0, -0.6, -0.1), "yellow", b=0.08)
        S(0.08, (0, -0.72, -0.08), "ink")


@icon
def Crafting():
    with at((0, 0, 0), (0, 38, 0)):
        tube([(0, 0, -1.15), (0, 0, 0.55)], 0.13, "brown")
        B((1.15, 0.5, 0.52), (0, 0, 0.72), "steel", b=0.12)
        B((0.2, 0.56, 0.58), (-0.42, 0, 0.72), "blue", b=0.07)
        B((0.2, 0.56, 0.58), (0.42, 0, 0.72), "blue", b=0.07)
    P(star(4, 0.34, 0.1), 0.14, "yellow", (-0.75, -0.2, 0.75), r=0.03)
    P(star(4, 0.22, 0.07), 0.12, "yellow", (-0.92, -0.2, 0.2), r=0.02)


@icon
def Gadgets():
    B((1.0, 0.42, 1.5), (0, 0, -0.1), "blue", b=0.18)
    B((0.76, 0.1, 0.62), (0, -0.2, 0.2), "ink", b=0.08)
    T(0.2, 0.035, (0, -0.27, 0.2), "acid")
    S(0.07, (0.08, -0.27, 0.27), "acid")
    for x, c in ((-0.26, "red"), (0, "yellow"), (0.26, "green")):
        S(0.1, (x, -0.22, -0.4), c)
    B((0.6, 0.08, 0.12), (0, -0.21, -0.64), "sky", b=0.04)
    tube([(0.34, 0, 0.6), (0.34, 0, 1.05)], 0.05, "steel")
    S(0.12, (0.34, 0, 1.12), "red")


@icon
def Consumables():
    B((1.65, 0.7, 1.15), (0, 0, -0.12), "red", b=0.18)
    T(0.3, 0.075, (0, 0, 0.46), "white", arc=180)
    P([(-0.13, 0.4), (0.13, 0.4), (0.13, 0.13), (0.4, 0.13), (0.4, -0.13), (0.13, -0.13), (0.13, -0.4), (-0.13, -0.4), (-0.13, -0.13), (-0.4, -0.13), (-0.4, 0.13), (-0.13, 0.13)], 0.16, "white", (0, -0.36, -0.12), r=0.04)


@icon
def FieldMedic():
    Consumables()


@icon
def Boss():
    skull("bone", "ink", "blood")
    for s in (-1, 1):
        tube([(0.6 * s, 0, 0.65), (0.98 * s, 0, 0.85), (1.0 * s, 0, 1.25)], 0.17, "red", radii=[1.1, 0.8, 0.1], smooth=True)


@icon
def Skull():
    skull()


@icon
def All():
    for x, z, c in ((-0.48, 0.48, "blue"), (0.48, 0.48, "yellow"), (-0.48, -0.48, "green"), (0.48, -0.48, "pink")):
        B((0.8, 0.36, 0.8), (x, 0, z), c, b=0.14)


@icon
def Bone():
    with at((0, 0, 0), (0, 45, 0)):
        tube([(0, 0, -0.75), (0, 0, 0.75)], 0.2, "bone")
        for z in (-0.88, 0.88):
            for x in (-0.23, 0.23):
                S(0.29, (x, 0, z), "bone")


@icon
def Leaf():
    leaf("green", "lime", 32)


@icon
def Fern():
    for a, s in ((-42, 0.8), (42, 0.8), (0, 1.0)):
        with at((0, 0.05 if a else -0.1, -0.95), (0, a, 0), s):
            tube([(0, 0, 0), (0, 0, 1.9)], 0.06, "dgreen", radii=[1.3, 0.4])
            for i in range(6):
                w = 0.62 - 0.085 * i
                for d in (-1, 1):
                    P([(0, 0), (w * 0.5, 0.16), (w, 0.12), (w * 0.5, -0.06)], 0.1, "green" if i % 2 else "lime", (0, 0, 0.4 + i * 0.27), (0, 0 if d > 0 else 180, 0) if d > 0 else (0, 0, 180), r=0.05, b=0.04)


@icon
def Ammonite():
    pts, rr = [], []
    for i in range(80):
        t = i / 79
        a = t * math.pi * 5
        r = 0.05 + 0.78 * t ** 1.15
        pts.append((r * math.cos(a), 0, r * math.sin(a)))
        rr.append(0.3 + 0.95 * t)
    tube(pts, 0.25, "cyan", radii=rr)
    for i in range(26, 80, 6):
        t = i / 79
        a = t * math.pi * 5
        r = 0.05 + 0.78 * t ** 1.15
        T(0.255 * (0.3 + 0.95 * t), 0.04, (r * math.cos(a), 0, r * math.sin(a)), "white", (0, -math.degrees(a), 90))


@icon
def Footprint():
    for a, x in ((-26, -0.42), (0, 0), (26, 0.42)):
        with at((x, 0, -0.1), (0, a, 0)):
            P([(-0.2, -0.2), (-0.25, 0.45), (0, 1.1), (0.25, 0.45), (0.2, -0.2)], 0.32, "lime", r=0.18, b=0.13)
    P(circ(0.5, 30, 0, -0.5, 1.05, 0.95), 0.4, "green", r=0, b=0.16)


@icon
def Coin():
    coin()


@icon
def Credits():
    coin()


@icon
def CoinStack():
    for i, (x, y) in enumerate(((-0.02, 0), (0.06, 0.02), (-0.04, 0), (0.04, 0.0))):
        C(0.74, 0.26, (x - 0.28, y, -0.86 + i * 0.27), "gold" if i % 2 == 0 else "yellow", b=0.07)
    with at((0.5, -0.55, -0.3), (0, 0, 0), 0.66):
        coin()


@icon
def Amber():
    pf = [(0.001, -0.95), (0.42, -0.82), (0.66, -0.45), (0.66, -0.08), (0.46, 0.4), (0.2, 0.82), (0.001, 1.1)]
    fine = []
    for i in range(len(pf) - 1):
        for k in range(5):
            t = k / 5
            fine.append((pf[i][0] * (1 - t) + pf[i + 1][0] * t, pf[i][1] * (1 - t) + pf[i + 1][1] * t))
    L([(0.001, -0.95)] + [(max(0.02, 0.7 * math.sin(math.pi * (i / 30) ** 0.8) * (1 - 0.18 * i / 30)), -0.95 + 2.05 * i / 30) for i in range(1, 30)] + [(0.001, 1.1)], "amberglass", rot=(0, 8, 0))
    with at((0, -0.62, -0.18), s=0.72):
        S(0.2, (0, 0, 0), "dbrown", (0.8, 0.5, 1.3))
        S(0.15, (0, 0, 0.32), "dbrown", (1, 0.6, 0.9))
        for s in (-1, 1):
            for z in (-0.12, 0.05, 0.2):
                tube([(0.1 * s, 0, z), (0.36 * s, -0.02, z + 0.08), (0.44 * s, 0, z - 0.1)], 0.03, "dbrown")
    S(0.13, (-0.3, -0.52, 0.42), "white", (0.7, 0.3, 1.3), (0, 18, 0))


@icon
def Heart():
    puff(heart(1.05), 0.95, "red")
    S(0.17, (-0.5, -0.42, 0.45), "white", (1, 0.4, 0.7), (0, -35, 0))


@icon
def MaxHealth():
    Heart()


@icon
def Scrap():
    gear(0.72, "steel", 7, 0.3, "ink", 0, -0.26, 0.28)
    gear(0.5, "orange", 6, 0.28, "ink", -0.22, 0.52, -0.4)
    with at((-0.42, -0.25, -0.62), (0, 62, 0)):
        C(0.13, 0.75, (0, 0, 0), "dsteel", b=0.02)
        for z in (-0.2, -0.05, 0.1):
            T(0.135, 0.03, (0, 0, z), "steel", (90, 0, 0))
        C(0.27, 0.18, (0, 0, 0.42), "steel", b=0.03, n=6)


@icon
def Armor():
    armor("blue", "sky", "yellow", "dblue")


@icon
def Egg():
    egg("lime", "green")


@icon
def Nursery():
    egg("cream", "orange", (0, 0.05, 0.16), 0.86)
    for i in range(3):
        T(0.8 - i * 0.03, 0.13, (0, 0, -0.62 - i * 0.17), "brown" if i % 2 else "tan", (90, 0, 0))


@icon
def Lock():
    T(0.44, 0.13, (0, 0, 0.32), "steel", arc=180, s=(1, 1, 1.25))
    B((1.35, 0.6, 1.1), (0, 0, -0.32), "gold", b=0.18)
    disc(0.17, 0.12, (0, -0.32, -0.2), "ink", 0.03)
    P([(-0.08, 0), (0.08, 0), (0.13, -0.34), (-0.13, -0.34)], 0.12, "ink", (0, -0.32, -0.24), r=0.03)


@icon
def Crown():
    P([(-0.95, -0.55), (-1.05, 0.5), (-0.5, 0.05), (0, 0.85), (0.5, 0.05), (1.05, 0.5), (0.95, -0.55)], 0.5, "gold", r=0.07, b=0.12)
    B((1.94, 0.6, 0.3), (0, 0, -0.62), "dgold", b=0.09)
    for x, z, c in ((-1.03, 0.58, "red"), (0, 0.95, "cyan"), (1.03, 0.58, "red")):
        S(0.16, (x, 0, z), c)
    for x, c in ((-0.55, "cyan"), (0, "pink"), (0.55, "cyan")):
        S(0.13, (x, -0.3, -0.62), c)


@icon
def Gem():
    cut(1.02, "purpleglass", (0, 0, 0.08))


@icon
def Gift():
    with at((0, 0, 0), (0, 0, 22)):
        B((1.4, 1.2, 1.05), (0, 0, -0.42), "pink", b=0.08)
        B((1.56, 1.36, 0.34), (0, 0, 0.2), "rose", b=0.08)
        B((0.32, 1.4, 1.42), (0, 0, -0.26), "yellow", b=0.05)
        B((1.6, 0.32, 1.42), (0, 0, -0.26), "yellow", b=0.05)
        for s in (-1, 1):
            T(0.27, 0.1, (0.34 * s, -0.1, 0.62), "yellow", (0, 24 * s, 0), s=(1.2, 1, 0.8))
        S(0.17, (0, -0.1, 0.5), "gold")


@icon
def Lightning():
    P([(0.22, 1.15), (-0.72, -0.12), (-0.1, -0.12), (-0.32, -1.15), (0.74, 0.24), (0.1, 0.24), (0.5, 1.15)], 0.44, "yellow", r=0.09, b=0.14)


@icon
def RedMoon():
    BloodMoon()


@icon
def BloodMoon():
    S(1.0, (0, 0, 0), "blood")
    for x, z, r in ((-0.4, 0.4, 0.24), (0.38, -0.12, 0.3), (-0.3, -0.45, 0.2), (0.32, 0.6, 0.14)):
        y = -math.sqrt(max(0, 1 - x * x - z * z))
        S(r, (x * 0.93, y * 0.93, z * 0.93), "8a0a2a", (1, 0.4, 1), (math.degrees(math.asin(-z)), 0, math.degrees(math.asin(x))))


@icon
def Ticket():
    with at((0, 0, 0), (0, -18, 0)):
        o = [(-1.1, 0.58), (1.1, 0.58), (1.1, 0.2), (0.95, 0.1), (0.95, -0.1), (1.1, -0.2), (1.1, -0.58), (-1.1, -0.58), (-1.1, -0.2), (-0.95, -0.1), (-0.95, 0.1), (-1.1, 0.2)]
        P(o, 0.22, "gold", r=0.07, b=0.06)
        B((1.4, 0.06, 0.8), (0, -0.11, 0), "orange", b=0.03)
        star5(0.36, "white", 0.12, -0.15)


@icon
def Sparkle():
    P(star(4, 1.0, 0.27), 0.36, "yellow", (-0.12, 0, -0.1), r=0.09, b=0.12)
    P(star(4, 0.46, 0.13), 0.24, "white", (0.72, -0.1, 0.72), r=0.05)
    P(star(4, 0.32, 0.1), 0.2, "white", (0.72, -0.1, -0.75), r=0.04)


@icon
def TwoX():
    disc(1.02, 0.4, (0, 0, 0), "green", 0.12)
    T(0.9, 0.06, (0, -0.2, 0), "lime")
    TXT("2X", 1.0, (0, -0.24, -0.02), "white", 0.18)


@icon
def Magnet():
    with at((0, 0, 0), (0, -28, 0)):
        T(0.62, 0.27, (0, 0, 0.18), "red", arc=180)
        for s in (-1, 1):
            C(0.27, 0.6, (0.62 * s, 0, -0.1), "red", b=0.0)
            C(0.285, 0.36, (0.62 * s, 0, -0.52), "white", b=0.05)


@icon
def Blueprint():
    with at((0, 0, 0), (0, -10, 0)):
        B((1.6, 0.1, 1.25), (0, 0, 0), "blue", b=0.05)
        for z in (-0.68, 0.68):
            C(0.15, 1.75, (0, -0.02, z), "sky", (0, 90, 0), 0.04)
        T(0.3, 0.04, (0, -0.08, 0), "white")
        for a in (0, 60, 120):
            B((0.9, 0.05, 0.07), (0, -0.07, 0), "white", (0, a, 0), b=0.02)


@icon
def Paw():
    paw(1.12, "orange", 0, 0.42)


@icon
def Beastmaster():
    paw(1.12, "pink", 0, 0.42)
    puff(heart(0.42), 0.3, "white", (0, -0.24, -0.38))


@icon
def Loadouts():
    for i, c in enumerate(("sky", "blue", "purple")):
        with at((0.24 * (i - 1), -0.24 * i, 0.22 * (1 - i)), (0, 0, 0)):
            B((1.35, 0.16, 1.25), (0, 0, 0), c, b=0.07)
    star5(0.42, "yellow", 0.16, -0.62)


@icon
def ThumbsUp():
    B((0.42, 0.7, 0.95), (-0.72, 0, -0.35), "blue", b=0.1)
    B((0.95, 0.62, 0.98), (0.12, 0, -0.32), "tan", b=0.2)
    for z in (0.02, -0.22, -0.46, -0.7):
        tube([(0.35, -0.3, z), (0.62, -0.18, z)], 0.14, "tan")
    tube([(-0.18, 0, 0.05), (-0.02, 0, 0.5), (0.06, 0, 0.95)], 0.23, "tan", radii=[1.2, 1.05, 0.85], smooth=True)


@icon
def Check():
    P([(-1.02, 0.02), (-0.68, 0.36), (-0.24, -0.1), (0.68, 0.84), (1.02, 0.5), (-0.24, -0.78)], 0.44, "green", r=0.1, b=0.14)


@icon
def Close():
    for a in (45, -45):
        B((0.44, 0.44, 2.15), (0, 0.005 * a / 45, 0), "white", (0, a, 0), b=0.14)


@icon
def Clock():
    disc(1.0, 0.42, (0, 0, 0), "red", 0.13)
    disc(0.8, 0.1, (0, -0.2, 0), "white", 0.03)
    for i in range(12):
        a = math.radians(i * 30)
        B((0.07, 0.05, 0.15 if i % 3 == 0 else 0.08), (0.65 * math.sin(a), -0.26, 0.65 * math.cos(a)), "ink", (0, i * 30, 0), b=0.02)
    tube([(0, -0.28, 0), (0, -0.28, 0.46)], 0.05, "ink")
    tube([(0, -0.3, 0), (0.3, -0.3, 0.12)], 0.055, "ink")
    S(0.09, (0, -0.31, 0), "red")
    for s in (-1, 1):
        S(0.27, (0.62 * s, 0, 0.95), "gold", (1, 1, 0.7), (0, 35 * s, 0))


@icon
def GadgetCooldown():
    Clock()


@icon
def Calendar():
    B((1.6, 0.4, 1.5), (0, 0, -0.08), "white", b=0.12)
    B((1.64, 0.46, 0.45), (0, 0, 0.5), "red", b=0.12)
    for x in (-0.42, 0.42):
        tube([(x, -0.1, 0.55), (x, -0.1, 0.95)], 0.08, "steel")
    for i in range(3):
        for j in range(2):
            B((0.28, 0.06, 0.26), (-0.42 + i * 0.42, -0.2, -0.04 - j * 0.38), "green" if (i, j) == (1, 0) else "sky", b=0.04)


@icon
def Fire():
    flame()


@icon
def FireDamage():
    flame()


@icon
def Revive():
    puff(heart(1.02), 0.9, "pink")
    P([(-0.16, 0.44), (0.16, 0.44), (0.16, 0.16), (0.44, 0.16), (0.44, -0.16), (0.16, -0.16), (0.16, -0.44), (-0.16, -0.44), (-0.16, -0.16), (-0.44, -0.16), (-0.44, 0.16), (-0.16, 0.16)], 0.18, "white", (0, -0.45, 0.08), r=0.04)


@icon
def ReviveSpeed():
    Revive()


@icon
def Bell():
    L([(0.001, -0.62), (0.92, -0.6), (0.92, -0.45), (0.7, -0.2), (0.6, 0.3), (0.4, 0.68), (0.001, 0.8)], "gold", rot=(0, 10, 0))
    S(0.22, (0.1, 0, -0.76), "dgold")
    T(0.14, 0.06, (0.14, 0, 0.92), "dgold")


@icon
def Keyboard():
    with at((0, 0, 0), (38, 0, 0)):
        B((2.0, 0.24, 1.1), (0, 0, 0), "dark", b=0.1)
        for j in range(3):
            for i in range(5):
                if j == 2 and 0 < i < 4:
                    continue
                B((0.29, 0.2, 0.25), (-0.72 + i * 0.36, -0.16, 0.3 - j * 0.31), "white" if (i + j) % 4 else "orange", b=0.06)
        B((1.0, 0.2, 0.25), (0, -0.16, -0.32), "white", b=0.06)


@icon
def Info():
    disc(1.0, 0.4, (0, 0, 0), "blue", 0.12)
    S(0.19, (0, -0.24, 0.5), "white", (1, 0.6, 1))
    B((0.32, 0.18, 0.85), (0, -0.22, -0.22), "white", b=0.08)


@icon
def Warning():
    P([(0, 1.05), (-1.12, -0.85), (1.12, -0.85)], 0.42, "yellow", r=0.26, b=0.12)
    P([(-0.13, 0.48), (0.13, 0.48), (0.09, -0.24), (-0.09, -0.24)], 0.14, "ink", (0, -0.22, -0.05), r=0.04)
    S(0.13, (0, -0.24, -0.52), "ink", (1, 0.6, 1))


@icon
def Hourglass():
    for z in (-0.95, 0.95):
        C(0.75, 0.24, (0, 0, z), "gold", b=0.08)
    L([(0.001, -0.85), (0.56, -0.84), (0.58, -0.5), (0.1, 0), (0.58, 0.5), (0.56, 0.84), (0.001, 0.85)], "glass")
    L([(0.001, -0.84), (0.575, -0.83), (0.59, -0.55), (0.3, -0.28), (0.001, -0.2)], "hot", scale=(1.02, 1.02, 1))
    L([(0.04, 0.03), (0.4, 0.33), (0.001, 0.36)], "hot", scale=(1.08, 1.08, 1))
    for s in (-1, 1):
        tube([(0.66 * s, -0.1, -0.9), (0.66 * s, -0.1, 0.9)], 0.07, "dgold")


@icon
def Chronoshifter():
    Hourglass()


@icon
def BleedOutTime():
    Hourglass()


@icon
def Speaker():
    B((0.42, 0.6, 0.62), (-0.72, 0, 0), "blue", b=0.1)
    C(0.32, 0.62, (-0.28, 0, 0), "sky", (0, 90, 0), 0.05, 0.8)
    for r in (0.42, 0.78):
        T(r, 0.085, (0.12, 0, 0), "yellow", arc=90, start=-45)


@icon
def DinoHead():
    dinohead("green", "lime")


@icon
def ApexDamage():
    dinohead("red", "orange")


@icon
def ApexHunter():
    dinohead("purple", "pink")


@icon
def Target():
    for r, c, y in ((1.02, "red", 0), (0.76, "white", -0.05), (0.5, "red", -0.1), (0.23, "white", -0.15)):
        disc(r, 0.36, (0, y, 0), c, 0.07)
    with at((0.02, -0.4, 0.02), (0, 0, 0)):
        tube([(0, 0, 0), (0.75, -0.5, 0.72)], 0.06, "yellow")
        for s in ((0.86, 0.62), (0.62, 0.86)):
            P([(0, 0), (0.24, 0.05), (0.34, 0.34), (0.05, 0.24)], 0.06, "blue", (0.6, -0.5, 0.58), r=0.03)


@icon
def WeakPointDamage():
    Target()


@icon
def Ranger():
    L([(0.001, -0.42), (1.15, -0.36), (1.2, -0.28), (1.12, -0.22), (0.72, -0.2), (0.001, -0.2)], "brown", rot=(-14, 6, 0))
    L([(0.66, -0.25), (0.62, 0.32), (0.5, 0.56), (0.28, 0.58), (0.001, 0.48)], "tan", rot=(-14, 6, 0))
    L([(0.69, -0.24), (0.665, 0.03), (0.001, 0.04)], "red", rot=(-14, 6, 0))
    with at((0.02, -0.68, 0.02), (-14, 6, 0)):
        star5(0.26, "yellow", 0.12)


@icon
def Rocket():
    with at((0, 0, 0), (0, 35, 0)):
        L([(0.001, -0.72), (0.36, -0.7), (0.5, -0.1), (0.42, 0.5), (0.22, 0.92), (0.001, 1.15)], "white")
        L([(0.385, 0.6), (0.23, 0.92), (0.001, 1.17)], "red", scale=(1.03, 1.03, 1))
        S(0.21, (0, -0.42, 0.18), "sky", (1, 0.6, 1))
        T(0.21, 0.05, (0, -0.47, 0.18), "gold")
        for a in (-90, 30, 150):
            with at((0, 0, 0), (0, 0, a + 90)):
                P([(0.36, -0.1), (0.85, -0.62), (0.82, -0.98), (0.3, -0.66)], 0.12, "red", r=0.08)
        L([(0.001, -1.35), (0.16, -1.1), (0.28, -0.75), (0.001, -0.7)], "hot")


@icon
def Trophy():
    L([(0.001, -0.02), (0.36, 0.04), (0.62, 0.35), (0.72, 0.98), (0.62, 0.98), (0.001, 0.9)], "gold")
    for s in (-1, 1):
        T(0.32, 0.08, (0.72 * s, 0, 0.56), "dgold")
    C(0.13, 0.4, (0, 0, -0.2), "dgold", b=0.03)
    C(0.42, 0.18, (0, 0, -0.42), "gold", b=0.05)
    B((1.05, 0.8, 0.42), (0, 0, -0.74), "purple", b=0.08)
    star5(0.27, "white", 0.12, -0.72)


@icon
def Fossil():
    rock(0.95, (0, 0.1, 0), "tan", (1.1, 0.5, 0.95), 5, 3, 0.05)
    with at((0, -0.42, 0), s=0.72):
        pts, rr = [], []
        for i in range(60):
            t = i / 59
            a = t * math.pi * 4.2
            r = 0.06 + 0.72 * t
            pts.append((r * math.cos(a), 0, r * math.sin(a)))
            rr.append(0.4 + 0.8 * t)
        tube(pts, 0.2, "bone", radii=rr)


@icon
def Shard():
    crystal(2.1, 0.48, (-0.1, 0, -1.05), "purpleglass", (0, 10, 0))
    crystal(1.15, 0.27, (0.42, -0.2, -0.95), "pinkglow", (0, 30, 0))
    crystal(0.9, 0.24, (-0.52, -0.2, -0.95), "blueglass", (0, -28, 0))


@icon
def Hide():
    pelt("brown", "tan", "dbrown")


@icon
def Scales():
    fossil_scale("green", "lime")


@icon
def AncientResin():
    bottle("amberglass", "brown")
    P(circ(0.36, 24, 0, 0, 1, 0.8), 0.1, "cream", (0, -0.7, -0.45), r=0, b=0.03)
    leaf("green", "lime", 20, (0, -0.78, -0.45), 0.26)


@icon
def ApexTooth():
    tooth("bone", "brown")


@icon
def KingFang():
    tooth("white", "purple", 2.0, 0.62)
    with at((-0.35, -0.02, 1.12), s=0.42):
        Crown()


@icon
def ColossusPlate():
    P([(-0.95, -0.7), (-0.85, 0.35), (-0.3, 0.98), (0.3, 0.98), (0.85, 0.35), (0.95, -0.7), (0.35, -0.98), (-0.35, -0.98)], 0.5, "dstone", r=0.18, b=0.18)
    P([(-0.6, -0.5), (-0.52, 0.22), (0, 0.66), (0.52, 0.22), (0.6, -0.5), (0, -0.7)], 0.22, "stone", (0, -0.24, 0), r=0.14, b=0.09)
    for x, z in ((-0.68, -0.6), (0.68, -0.6), (-0.6, 0.42), (0.6, 0.42)):
        S(0.11, (x, -0.26, z), "gold")
    tube([(-0.1, -0.38, 0.4), (0.08, -0.38, 0.12), (-0.08, -0.38, -0.1), (0.1, -0.38, -0.4)], 0.04, "lava")


@icon
def EmberScale():
    fossil_scale("red", "orange", "hot")


@icon
def ShadowPelt():
    pelt("dpurple", "purple", "neon")


@icon
def LureCrystal():
    crystal(1.5, 0.42, (0, 0, -0.75), "neon", (0, 6, 0))
    T(0.5, 0.075, (0.02, 0, -0.42), "gold", (90, 0, 0))
    T(0.13, 0.045, (0.13, 0, 0.92), "gold")
    for s in (-1, 1):
        crystal(0.7, 0.18, (0.35 * s, -0.2, -0.8), "blueglass", (0, 32 * s, 0))


@icon
def IronShell():
    L([(0.001, -0.42), (1.08, -0.4), (1.1, -0.26), (0.98, 0.08), (0.7, 0.42), (0.35, 0.62), (0.001, 0.68)], "dsteel")
    for a in range(-60, 61, 40):
        for r, z in ((0.92, 0.12), (0.58, 0.46)):
            t = math.radians(a - 90)
            C(0.13, 0.24, (r * math.cos(t), r * math.sin(t), z), "steel", (0, 0, 0), 0.02, 0.02, 6)
    T(1.09, 0.09, (0, 0, -0.34), "gold", (90, 0, 0))


@icon
def MagmaHorn():
    tube([(-0.55, 0, -0.85), (-0.42, 0, -0.1), (0.0, 0, 0.5), (0.72, 0, 0.95)], 0.42, "dark", radii=[1.05, 0.9, 0.6, 0.06], smooth=True)
    for i, (x, z, r) in enumerate(((-0.5, -0.5, 0.41), (-0.4, -0.08, 0.37), (-0.2, 0.28, 0.31), (0.1, 0.56, 0.23))):
        T(r, 0.055, (x, 0, z), "lava", (90, 10 + 14 * i, 0))
    C(0.5, 0.2, (-0.56, 0, -0.9), "gold", (0, 6, 0), 0.06)


@icon
def WraithVeil():
    L([(0.72, -0.72), (0.66, -0.1), (0.6, 0.42), (0.38, 0.8), (0.001, 0.95)], "ice")
    for i in range(7):
        a = math.radians(-180 + i * 30)
        S(0.21, (0.6 * math.cos(a), 0.6 * math.sin(a), -0.75), "ice", (1, 1, 1.3))
    for s in (-1, 1):
        S(0.15, (0.24 * s, -0.56, 0.32), "ink", (0.9, 0.5, 1.35))
    S(0.12, (0, -0.64, 0.0), "ink", (1, 0.5, 1.2))
    for s in (-1, 1):
        S(0.09, (0.42 * s, -0.5, 0.1), "rose", (1.2, 0.5, 0.8))


@icon
def PrimalCore():
    S(0.6, (0, 0, 0), "core")
    for a, c in ((25, "orange"), (-35, "red"), (90, "gold")):
        T(0.92, 0.085, (0, 0, 0), c, (62, a, 0))
    for x, z in ((0.85, 0.42), (-0.62, 0.72), (-0.3, -0.92)):
        S(0.11, (x, -0.3, z), "hot")


@icon
def Sun():
    P(star(12, 1.15, 0.82), 0.26, "orange", (0, 0.14, 0), r=0.06)
    S(0.76, (0, 0, 0), "core", (1, 0.6, 1))
    for s in (-1, 1):
        S(0.09, (0.25 * s, -0.46, 0.1), "ink", (0.9, 0.5, 1.4))
        S(0.1, (0.42 * s, -0.4, -0.1), "orange", (1.2, 0.4, 0.8))
    tube([(-0.17, -0.47, -0.1), (0, -0.48, -0.2), (0.17, -0.47, -0.1)], 0.035, "ink", smooth=True)


@icon
def Moon():
    moon("ice", "sky")
    P(star(4, 0.3, 0.09), 0.14, "yellow", (0.62, -0.1, 0.42), r=0.03)
    P(star(4, 0.2, 0.06), 0.12, "yellow", (0.32, -0.1, -0.1), r=0.02)


@icon
def Dusk():
    P(star(12, 1.05, 0.76), 0.24, "red", (0, 0.2, 0.1), r=0.06)
    S(0.7, (0, 0.1, 0.1), "flame", (1, 0.6, 1))
    for i, (z, c) in enumerate(((-0.4, "purple"), (-0.72, "dpurple"))):
        P([(-1.15, -0.32), (-1.15, 0.12), (-0.6, 0.26), (-0.1, 0.08), (0.5, 0.28), (1.15, 0.08), (1.15, -0.32)], 0.5, c, (0, -0.2 - 0.3 * i, z), r=0.14, b=0.1)


@icon
def Dawn():
    P(star(12, 1.05, 0.76), 0.24, "yellow", (0, 0.2, 0.18), r=0.06)
    S(0.7, (0, 0.1, 0.18), "core", (1, 0.6, 1))
    cloud("rose", (-0.32, -0.42, -0.62), 0.85)
    cloud("white", (0.42, -0.7, -0.78), 0.62)


@icon
def Ammo():
    for i, (x, c) in enumerate(((-0.52, "gold"), (0, "gold"), (0.52, "gold"))):
        y = -0.12 if i == 1 else 0.05
        C(0.24, 1.05, (x, y, -0.4), c, b=0.04)
        L([(0.24, 0), (0.22, 0.28), (0.12, 0.62), (0.001, 0.75)], "red", (x, y, 0.14))
        C(0.27, 0.12, (x, y, -0.92), "dgold", b=0.03)


@icon
def RangedDamage():
    Ammo()


@icon
def Unknown():
    B((1.6, 0.6, 1.6), (0, 0, 0), "purple", b=0.2)
    TXT("?", 1.5, (0, -0.34, 0), "white", 0.2)


@icon
def WindupKey():
    with at((0, 0, 0), (0, 40, 0)):
        for s in (-1, 1):
            T(0.36, 0.15, (0.42 * s, 0, 0.62), "gold")
        C(0.13, 1.4, (0, 0, -0.2), "gold", b=0.03)
        B((0.36, 0.2, 0.2), (0.2, 0, -0.78), "gold", b=0.05)
        S(0.18, (0, -0.05, 0.62), "red")


@icon
def SpringCoil():
    pts = [(0.52 * math.cos(t / 12 * 2 * math.pi), 0.52 * math.sin(t / 12 * 2 * math.pi), -0.78 + 1.56 * t / 60) for t in range(61)]
    with at((0, 0, 0), (0, 12, 0)):
        tube(pts, 0.11, "sky")
        for z in (-0.92, 0.92):
            C(0.66, 0.18, (0, 0, z), "red", b=0.06)


@icon
def MammothTusk():
    tube([(0.75, 0, 0.75), (0.1, 0, 0.62), (-0.52, 0, 0.0), (-0.42, 0, -0.72), (0.3, 0, -0.98), (0.85, 0, -0.62)], 0.34, "bone", radii=[1.1, 1.05, 0.95, 0.75, 0.45, 0.04], smooth=True)
    C(0.44, 0.28, (0.78, 0, 0.76), "brown", (0, 82, 0), 0.07)
    T(0.36, 0.06, (0.4, 0, 0.74), "gold", (0, 0, 90))


@icon
def FrostFeather():
    with at((0, 0, 0), (0, 32, 0)):
        P([(0, 1.2), (-0.36, 0.75), (-0.46, 0.1), (-0.32, -0.55), (0, -0.75), (0.32, -0.55), (0.46, 0.1), (0.36, 0.75)], 0.18, "sky", r=0.2, b=0.08)
        P([(0, 0.8), (-0.2, 0.4), (-0.24, -0.1), (0, -0.5), (0.24, -0.1), (0.2, 0.4)], 0.1, "ice", (0, -0.1, 0), r=0.12, b=0.04)
        tube([(0, -0.14, -1.2), (0, -0.14, 0.9)], 0.05, "white", radii=[1.4, 0.5])


# fish ------------------------------------------------------------------------------------------------
@icon
def PebbleMinnow():
    fish("stone", "white", "sky", 0.95, 0.72)


@icon
def MudSkipper():
    def x():
        for s in (0, 0.22):
            S(0.16, (0.55 + s, -0.12 - s * 0.2, 0.62), "white")
            S(0.09, (0.58 + s, -0.24 - s * 0.2, 0.64), "black")
    fish("brown", "tan", "orange", 1.0, 0.8, extra=x, eye=0.001)


@icon
def SpottedGar():
    def x():
        P([(0, 0.17), (0.72, 0.06), (0.72, -0.06), (0, -0.17)], 0.2, "lime", (0.85, 0, -0.02), r=0.05)
        for a, z in ((-0.5, 0.18), (-0.2, 0.3), (0.1, 0.2), (-0.35, -0.02)):
            S(0.085, (a, -0.42, z), "dgreen", (1, 0.4, 1))
    fish("green", "lime", "dgreen", 1.12, 0.62, extra=x, eye=0.14)


@icon
def Armorfish():
    def x():
        P([(-0.05, 0.6), (0.55, 0.52), (0.98, 0.05), (0.55, -0.42), (-0.05, -0.55)], 1.0, "dsteel", r=0.16, b=0.2)
        eyes(0.52, 0.16, -0.52, 0.16)
        for z in (-0.3, 0.36):
            S(0.07, (0.12, -0.52, z), "gold")
    fish("steel", "white", "blue", 0.95, 0.9, extra=x, eye=0.001)


@icon
def Coelacanth():
    def x():
        for a, z in ((-0.5, 0.15), (-0.2, 0.32), (0.05, 0.05), (-0.3, -0.12), (0.28, 0.34)):
            S(0.075, (a, -0.44, z), "white", (1, 0.4, 1))
        P([(0, 0), (-0.32, -0.42), (0.05, -0.36)], 0.12, "sky", (-0.4, -0.1, -0.45), r=0.1)
    fish("dblue", "blue", "sky", 1.02, 0.95, extra=x)


@icon
def GlowgillEel():
    eel("teal", "acid", "cyan")


@icon
def Dunkleosteus():
    def x():
        P([(0.0, 0.62), (0.7, 0.5), (1.02, 0.12), (0.72, 0.02), (1.0, -0.24), (0.5, -0.5), (0.0, -0.56)], 1.02, "dark", r=0.08, b=0.16)
        eyes(0.5, 0.26, -0.54, 0.15)
        for zz, a in ((0.02, 180), (-0.16, 0)):
            C(0.09, 0.24, (0.8, -0.38, zz), "white", (a, 0, 0), 0.01, 0.01, 16)
    fish("purple", "lilac", "pink", 1.0, 1.0, extra=x, eye=0.001)


@icon
def TitanSturgeon():
    def x():
        for i in range(5):
            C(0.1, 0.24, (-0.6 + i * 0.28, 0, 0.55 - abs(i - 2) * 0.05), "gold", b=0.01, r2=0.01, n=4)
        P([(0, 0.18), (0.5, 0.12), (0.5, 0), (0, -0.14)], 0.24, "dblue", (0.88, 0, 0.02), r=0.05)
    fish("dblue", "ice", "gold", 1.18, 0.72, extra=x, eye=0.14)


@icon
def SoggyBoot():
    P([(-0.5, 1.0), (0.22, 1.0), (0.24, 0.0), (0.95, -0.28), (1.02, -0.78), (-0.5, -0.78)], 0.72, "brown", r=0.18, b=0.2)
    P([(-0.56, -0.68), (1.06, -0.68), (1.06, -0.95), (-0.56, -0.95)], 0.8, "ink", r=0.09, b=0.08)
    B((0.86, 0.82, 0.24), (-0.14, 0, 0.94), "tan", b=0.1)
    for z in (0.5, 0.22):
        B((0.3, 0.1, 0.08), (0.1, -0.36, z), "cream", b=0.03)
    for x, z in ((0.72, -0.05), (0.95, 0.22)):
        L([(0.001, -0.14), (0.1, -0.08), (0.1, 0.02), (0.001, 0.2)], "sky", (x, -0.3, z + 0.3))


@icon
def EmberMinnow():
    fish("orange", "yellow", "red", 0.95, 0.72)


@icon
def CinderEel():
    eel("dark", "lava", "red")


@icon
def MagmaPuffer():
    S(0.78, (0, 0, 0), "red")
    S(0.7, (0.05, -0.12, -0.16), "hot", (1, 0.95, 0.85))
    for a in range(0, 360, 36):
        t = math.radians(a)
        C(0.13, 0.36, (0.86 * math.cos(t), 0, 0.86 * math.sin(t)), "yellow", (0, 90 - a, 0), 0.01, 0.01, 20)
    P([(-0.8, 0), (-1.25, 0.34), (-1.12, 0), (-1.25, -0.34)], 0.18, "orange", r=0.1)
    eyes(0.22, 0.22, -0.66, 0.19, 0.24)
    S(0.1, (0.24, -0.84, -0.18), "ink", (1.2, 0.5, 0.9))


@icon
def ObsidianPike():
    def x():
        P([(0, 0.18), (0.62, 0.05), (0.62, -0.08), (0, -0.2)], 0.24, "black", (0.86, 0, 0), r=0.04)
        tube([(-0.6, -0.4, 0.1), (-0.3, -0.45, -0.05), (0.0, -0.46, 0.12), (0.3, -0.43, 0.0)], 0.035, "void")
    fish("black", "dpurple", "purple", 1.12, 0.66, extra=x, eye=0.14)


@icon
def PhoenixKoi():
    def x():
        P([(-0.1, 0), (-0.5, 0.75), (-0.05, 0.5), (0.1, 0.95), (0.3, 0.45), (0.45, 0)], 0.14, "hot", (-0.1, 0.04, 0.45), r=0.08)
        for a, z in ((-0.35, 0.2), (0.15, 0.32)):
            S(0.2, (a, -0.33, z), "white", (1.1, 0.4, 0.8))
    fish("red", "yellow", "hot", 1.0, 0.86, extra=x)


@icon
def MeltedHelmet():
    L([(0.85, -0.42), (0.86, 0.0), (0.7, 0.5), (0.38, 0.82), (0.001, 0.92)], "dsteel")
    P([(-0.52, 0.14), (0.52, 0.14), (0.45, -0.3), (-0.45, -0.3)], 0.2, "ink", (0, -0.78, 0), r=0.12)
    for x, z in ((-0.72, -0.62), (-0.3, -0.85), (0.22, -0.66), (0.66, -0.9)):
        y = -math.sqrt(max(0.01, 0.75 - x * x))
        tube([(x, y, -0.35), (x, y, z)], 0.13, "dsteel")
    T(0.86, 0.07, (0, 0, -0.38), "lava", (90, 0, 0))
    P([(-0.1, 0), (0, 0.42), (0.1, 0)], 0.5, "red", (0, -0.2, 0.88), r=0.04)


@icon
def SunkenChest():
    Chest()
    with at((0, 0, 0), (0, 0, 20)):
        for x, y, z in ((-0.72, -0.62, 0.1), (0.62, -0.62, -0.62), (0.3, -0.4, 0.5)):
            star5
            P(star(5, 0.24, 0.13), 0.1, "rose", (x, y, z), r=0.05)
        for x, h in ((-0.95, 0.7), (0.98, 0.9)):
            tube([(x, -0.5, -0.85), (x + 0.1, -0.5, -0.5), (x - 0.06, -0.5, -0.85 + h)], 0.07, "green", radii=[1.2, 1, 0.4], smooth=True)


@icon
def FishBone():
    with at((0, 0, 0), (0, -28, 0)):
        tube([(-0.85, 0, 0), (0.45, 0, 0)], 0.09, "bone")
        for i, x in enumerate((-0.55, -0.25, 0.05, 0.32)):
            h = 0.3 + 0.1 * i
            tube([(x - 0.12, 0, h), (x, 0, 0), (x - 0.12, 0, -h)], 0.07, "bone")
        P([(0.45, 0.45), (1.12, 0.05), (1.12, -0.08), (0.45, -0.45)], 0.42, "bone", r=0.14, b=0.13)
        disc(0.1, 0.1, (0.72, -0.2, 0.1), "ink", 0.02)
        P([(-0.8, 0), (-1.2, 0.42), (-1.05, 0), (-1.2, -0.42)], 0.16, "bone", r=0.06)


@icon
def ShimmerScale():
    fossil_scale("cyan", "white", "ice")


@icon
def RiverPearl():
    L([(0.001, 0), (0.6, 0.04), (0.95, 0.24), (1.02, 0.38), (0.9, 0.36), (0.001, 0.2)], "pink", (0, 0, -0.75))
    with at((0, 0.45, -0.35), (-62, 0, 0)):
        L([(0.001, 0), (0.6, 0.04), (0.95, 0.24), (1.02, 0.38), (0.9, 0.36), (0.001, 0.2)], "rose", (0, 0, 0))
    S(0.42, (0, -0.15, -0.18), "white")
    S(0.1, (-0.14, -0.5, 0.02), "white")


@icon
def LeviathanScale():
    fossil_scale("dblue", "cyan", "neon")


@icon
def MoltenScale():
    fossil_scale("dark", "lava", "lava")


@icon
def MagmaPearl():
    S(0.72, (0, 0, 0.1), "lava")
    S(0.15, (-0.26, -0.6, 0.38), "white", (1, 0.5, 0.8))
    for a in range(0, 360, 60):
        t = math.radians(a)
        tube([(0.72 * math.cos(t), 0.72 * math.sin(t), -0.85), (0.84 * math.cos(t), 0.84 * math.sin(t), -0.3), (0.62 * math.cos(t), 0.62 * math.sin(t), 0.1)], 0.13, "dark", radii=[1.3, 1, 0.3], smooth=True)
    C(0.85, 0.2, (0, 0, -0.9), "dark", b=0.07)


@icon
def ReedRod():
    rod("green", "brown", "red")


@icon
def BoneRod():
    rod("bone", "brown", "orange")


@icon
def ObsidianRod():
    rod("dark", "purple", "void")


@icon
def AmberRod():
    rod("orange", "dbrown", "amberglass")


@icon
def LeviathanRod():
    rod("dblue", "gold", "neon")


@icon
def RiftRod():
    rod("purple", "ink", "pinkglow")


@icon
def EternityRod():
    rod("gold", "white", "core")


@icon
def ReefRepeater():
    gun("pink", "yellow", "neon", "dblue", drum=True, scope=False, fin="orange")


@icon
def RiptideRifle():
    gun("blue", "ice", "neon", "dblue", long=1.12, fin="cyan", scope=False)


@icon
def LeviathanRailgun():
    gun("dblue", "gold", "neon", "ink", long=1.22, fat=1.1, fin="cyan", scope=False)


@icon
def Fishing():
    T(0.52, 0.12, (0.02, 0, -0.35), "steel", arc=215, start=165)
    tube([(0.54, 0, -0.35), (0.54, 0, 0.75)], 0.12, "steel")
    T(0.17, 0.08, (0.54, 0, 0.98), "steel")
    P([(-0.5, -0.3), (-0.78, -0.42), (-0.42, 0.06)], 0.16, "steel", r=0.02)
    with at((-0.45, -0.3, 0.2), (0, 0, 0), 0.55):
        fish("sky", "white", "blue", 1.0, 0.85, tilt=-40)


@icon
def LavaFishing():
    T(0.52, 0.12, (0.02, 0, -0.35), "dark", arc=215, start=165)
    tube([(0.54, 0, -0.35), (0.54, 0, 0.75)], 0.12, "dark")
    T(0.17, 0.08, (0.54, 0, 0.98), "gold")
    with at((-0.45, -0.3, 0.2), (0, 0, 0), 0.55):
        fish("red", "yellow", "hot", 1.0, 0.85, tilt=-40)


# mining ----------------------------------------------------------------------------------------------
@icon
def IronOre():
    ore("orange", seed=3)


@icon
def JadeShard():
    shards("greenglass", "green")


@icon
def Sapphire():
    cut(0.95, "blueglass", (0, 0, 0.05), (0, 0, 22), 1.05)


@icon
def Amethyst():
    shards("purpleglass", "purple", hs=(1.6, 1.35, 1.15, 0.8))


@icon
def Sunstone():
    P(star(8, 1.05, 0.74), 0.3, "orange", (0, 0.1, 0), r=0.05)
    cut(0.66, "core", (0, -0.2, 0), (90, 0, 0))


@icon
def VoidCrystal():
    shards("void", "black", "dark", (1.9, 1.15, 1.25, 0.7))


@icon
def Pickaxe():
    pick("steel")


@icon
def Mining():
    pick("sky", "orange")


@icon
def StonePick():
    pick("stone", "brown")


@icon
def IronPick():
    pick("steel", "red", wrap="ink")


@icon
def SapphirePick():
    pick("blue", "brown", gem="blueglass")


@icon
def AmethystPick():
    pick("purple", "dark", gem="purpleglass")


@icon
def SunstonePick():
    pick("orange", "dbrown", gem="core")


@icon
def VoidPick():
    pick("black", "purple", gem="void", wrap="ink")


@icon
def RiftPick():
    pick("pinkglow", "ink", gem="neon", wrap="purple")


@icon
def EternityPick():
    pick("gold", "white", gem="neon", wrap="gold")


@icon
def FencePost():
    for x in (-0.68, 0, 0.68):
        P([(-0.23, -1.0), (-0.23, 0.7), (0, 1.0), (0.23, 0.7), (0.23, -1.0)], 0.28, "tan", (x, 0, 0), r=0.05)
    for z in (0.32, -0.42):
        B((2.05, 0.2, 0.26), (0, -0.2, z), "brown", b=0.06)
        for x in (-0.68, 0, 0.68):
            S(0.06, (x, -0.32, z), "steel")


@icon
def Flashbang():
    C(0.52, 1.25, (0, 0, -0.25), "dgreen", b=0.12)
    C(0.535, 0.26, (0, 0, -0.2), "yellow", b=0.03)
    C(0.3, 0.3, (0, 0, 0.5), "steel", b=0.05)
    B((0.2, 0.3, 0.85), (0.46, 0, 0.35), "steel", (0, -12, 0), b=0.06)
    T(0.2, 0.05, (-0.42, 0, 0.66), "red")
    P(star(4, 0.4, 0.12), 0.14, "yellow", (0.78, -0.3, 0.9), r=0.03)


@icon
def GeodeCarbine():
    gun("purple", "pink", "pinkglow", "ink", scope=True)


@icon
def PrismScatter():
    gun("cyan", "pink", "core", "dpurple", fat=1.2, drum=True, scope=False)


@icon
def SunstoneSaber():
    with at((0, 0, 0), (0, 42, 0)):
        P([(-0.2, -0.4), (-0.24, 0.5), (0.05, 1.35), (0.24, 0.6), (0.2, -0.4)], 0.2, "hot", r=0.08, b=0.08)
        P([(-0.08, -0.3), (-0.08, 0.5), (0.03, 0.95), (0.08, 0.5), (0.08, -0.3)], 0.26, "core", r=0.04, b=0.05)
        B((0.85, 0.3, 0.2), (0, 0, -0.48), "gold", b=0.08)
        cut(0.17, "redglass", (0, -0.18, -0.46), (90, 0, 0))
        tube([(0, 0, -0.55), (0, 0, -1.05)], 0.12, "dred")
        S(0.18, (0, 0, -1.18), "gold")


@icon
def VoidheartRailgun():
    gun("black", "purple", "void", "dpurple", long=1.2, fat=1.1)


@icon
def MedSyringe():
    syringe("redglass")


@icon
def Adrenaline():
    syringe("greenglass")
    P([(0.1, 0.5), (-0.3, -0.05), (-0.04, -0.05), (-0.14, -0.5), (0.32, 0.1), (0.05, 0.1), (0.22, 0.5)], 0.18, "yellow", (0.68, -0.4, -0.62), r=0.03)


@icon
def AutoTurret():
    for a in (-90, 30, 150):
        t = math.radians(a)
        tube([(0, 0, -0.3), (0.72 * math.cos(t), 0.6 * math.sin(t), -0.95)], 0.1, "dark")
    C(0.36, 0.24, (0, 0, -0.24), "dsteel", b=0.05)
    B((0.95, 0.72, 0.62), (-0.1, 0, 0.22), "yellow", (0, 0, 20), b=0.14)
    with at((0, 0, 0.22), (0, 0, 20)):
        for y in (-0.18, 0.18):
            C(0.11, 0.8, (0.7, y, 0), "dark", (0, 90, 0), 0.03)
        S(0.16, (-0.05, -0.36, 0.06), "red")
    tube([(-0.3, 0, 0.5), (-0.3, 0, 0.95)], 0.035, "dark")
    S(0.09, (-0.3, 0, 0.98), "blood")


@icon
def TurretPower():
    AutoTurret()


@icon
def OreCart():
    with at((0, 0, 0), (0, 0, 24)):
        B((1.35, 0.95, 0.75), (0, 0, -0.18), "dsteel", b=0.08, top=1.22)
        for x in (-0.42, 0.42):
            C(0.27, 0.16, (x, -0.5, -0.72), "ink", FRONT, 0.04)
            C(0.1, 0.2, (x, -0.52, -0.72), "steel", FRONT, 0.03)
        g = random.Random(4)
        for i, c in enumerate(("blueglass", "greenglass", "core", "purpleglass", "stone", "redglass")):
            rock(0.3, (-0.5 + (i % 3) * 0.48, -0.2 + (i // 3) * 0.4, 0.36 + g.uniform(0, 0.12)), c, (1, 1, 1), i + 2, 1, 0.12)


@icon
def IroncladVest():
    armor("dsteel", "steel", "redglass", "dark")


@icon
def JadeguardPlate():
    armor("dgreen", "green", "greenglass", "lime")


@icon
def GeodeCuirass():
    armor("purple", "lilac", "purpleglass", "dpurple")


@icon
def SunforgedMail():
    armor("orange", "gold", "core", "red", True)


@icon
def VoidcrystalAegis():
    armor("black", "dpurple", "void", "purple", True)


# classes + skills --------------------------------------------------------------------------------------
@icon
def Wrangler():
    T(0.72, 0.11, (0, 0, 0.32), "tan", (0, 0, 0), s=(1.2, 1, 0.8))
    tube([(0.1, -0.1, -0.24), (0.0, -0.16, -0.5), (0.32, -0.16, -0.75), (-0.1, -0.16, -1.05)], 0.11, "tan", smooth=True)
    for a in range(0, 360, 24):
        t = math.radians(a)
        S(0.055, (0.87 * math.cos(t), -0.1, 0.32 + 0.58 * math.sin(t)), "brown")
    C(0.17, 0.3, (0.08, -0.1, -0.3), "red", b=0.05)


@icon
def PaleoEngineer():
    gear(0.95, "gold", 8, 0.3, "ink", 0.15, 0.05, 0.05)
    with at((0, -0.25, 0), (0, 45, 0)):
        tube([(0, 0, -0.95), (0, 0, 0.55)], 0.15, "blue")
        T(0.3, 0.14, (0, 0, 0.85), "blue", arc=250, start=145)
        T(0.2, 0.1, (0, 0, -1.02), "blue")


@icon
def Tracker():
    with at((0.12, 0.1, 0.1), s=0.72):
        Footprint()
    T(0.62, 0.11, (-0.08, -0.42, 0.14), "blue")
    disc(0.56, 0.04, (0.1, 0.45, 0.1), "ice", 0.01)
    tube([(0.38, -0.42, -0.32), (0.92, -0.42, -0.92)], 0.15, "orange")


@icon
def ScanRadius():
    disc(1.0, 0.36, (0, 0, 0), "dark", 0.1)
    for r in (0.34, 0.66):
        T(r, 0.035, (0, -0.19, 0), "green")
    P([(0, 0)] + circ(0.88, 12, 0, 0, a0=30, a1=85), 0.06, "acid", (0, -0.19, 0), r=0.0, b=0.02)
    for x, z in ((-0.4, 0.3), (0.3, -0.42)):
        S(0.1, (x, -0.22, z), "red")
    T(0.98, 0.08, (0, -0.12, 0), "steel")


@icon
def PyroVulcanist():
    L([(0.001, -0.9), (1.15, -0.88), (0.85, -0.4), (0.5, 0.3), (0.36, 0.42), (0.001, 0.3)], "dark", n=9, smooth=False)
    L([(0.33, 0.28), (0.39, 0.43), (0.3, 0.46), (0.001, 0.46)], "lava")
    for a, h in ((-120, -0.35), (-80, -0.7), (-45, -0.2)):
        t = math.radians(a)
        tube([(0.36 * math.cos(t), 0.36 * math.sin(t), 0.42), (0.62 * math.cos(t), 0.62 * math.sin(t), 0.02), (0.86 * math.cos(t), 0.86 * math.sin(t), h)], 0.11, "lava", smooth=True)
    for x, z, r in ((0, 0.86, 0.2), (-0.36, 1.05, 0.12), (0.38, 0.98, 0.14)):
        S(r, (x, 0, z), "hot")


@icon
def WeaponDamage():
    gun("red", "gold", "neon", scope=False)


@icon
def MeleeDamage():
    Melee()


@icon
def ScopedDamage():
    T(0.86, 0.13, (0, 0, 0), "ink")
    disc(0.8, 0.1, (0, 0.05, 0), "ice", 0.03)
    for a in (0, 90, 180, 270):
        with at((0, -0.08, 0), (0, a, 0)):
            B((0.12, 0.12, 0.62), (0, 0, 0.72), "red", b=0.04)
    S(0.11, (0, -0.1, 0), "red")


@icon
def UnawareDamage():
    P([(-1.12, 0), (-0.55, 0.5), (0, 0.66), (0.55, 0.5), (1.12, 0), (0.55, -0.5), (0, -0.66), (-0.55, -0.5)], 0.34, "white", r=0.2, b=0.12)
    S(0.44, (0, -0.08, 0), "purple", (1, 0.5, 1))
    S(0.23, (0, -0.24, 0), "black", (1, 0.5, 1))
    S(0.08, (-0.13, -0.36, 0.16), "white")


@icon
def PetDamage():
    Paw()


@icon
def SedationPower():
    TXT("Z", 1.3, (-0.28, 0, -0.3), "sky", 0.3)
    TXT("z", 1.0, (0.5, -0.1, 0.35), "blue", 0.26)
    TXT("z", 0.7, (0.95, -0.1, 0.95), "purple", 0.22)


@icon
def KillCredits():
    CoinStack()


@icon
def CaptureCredits():
    T(0.6, 0.09, (0.2, 0, 0.42), "gold", (0, 0, 0))
    L([(0.001, 0), (0.3, 0.06), (0.5, 0.4), (0.58, 0.9)], "ice", (0.2, 0.3, 0.42), (-68, 0, 0))
    for i in (-0.3, 0, 0.3):
        tube([(0.2 + i, -0.05, 0.42 - math.sqrt(0.34 - i * i)), (0.2 + i, -0.05, 0.42 + math.sqrt(0.34 - i * i))], 0.028, "white")
        tube([(0.2 - math.sqrt(0.34 - i * i), -0.05, 0.42 + i), (0.2 + math.sqrt(0.34 - i * i), -0.05, 0.42 + i)], 0.028, "white")
    tube([(-0.22, 0, 0.0), (-0.95, 0, -1.0)], 0.13, "brown")


@icon
def XPGain():
    XP()


@icon
def AmberYield():
    Amber()


@icon
def HealthRegen():
    P([(-0.32, 0.95), (0.32, 0.95), (0.32, 0.32), (0.95, 0.32), (0.95, -0.32), (0.32, -0.32), (0.32, -0.95), (-0.32, -0.95), (-0.32, -0.32), (-0.95, -0.32), (-0.95, 0.32), (-0.32, 0.32)], 0.46, "green", r=0.13, b=0.15)


@icon
def DamageReduction():
    shield("blue", "sky")


@icon
def SprintSpeed():
    P([(-0.85, 0.75), (-0.25, 0.75), (0.0, 0.25), (0.75, -0.05), (0.98, -0.5), (-0.85, -0.5)], 0.72, "red", r=0.18, b=0.2)
    P([(-0.92, -0.42), (1.04, -0.42), (0.98, -0.75), (-0.85, -0.75)], 0.8, "white", r=0.12, b=0.09)
    for x, z in ((-0.02, 0.22), (0.2, 0.1), (0.42, 0.02)):
        B((0.1, 0.5, 0.06), (x, -0.12, z), "white", (0, -30, 0), b=0.02)
    P([(0, 0), (-0.5, 0.42), (-0.3, 0.08), (-0.62, 0.08), (-0.28, -0.16)], 0.12, "yellow", (-0.25, -0.42, 0.05), r=0.04)


@icon
def MaxStamina():
    Lightning()


@icon
def StaminaRegen():
    battery("green")


def battery(c):
    B((0.95, 0.7, 1.65), (0, 0, -0.1), "dark", b=0.16)
    B((0.42, 0.42, 0.2), (0, 0, 0.82), "steel", b=0.06)
    B((0.72, 0.1, 1.38), (0, -0.33, -0.1), c, b=0.08)
    P([(0.1, 0.5), (-0.3, -0.05), (-0.04, -0.05), (-0.14, -0.5), (0.32, 0.1), (0.05, 0.1), (0.22, 0.5)], 0.14, "yellow", (0, -0.42, -0.1), r=0.03)


@icon
def UltCharge():
    battery("purple")


@icon
def Stealth():
    P([(-0.95, 0.35), (-0.5, 0.52), (0, 0.32), (0.5, 0.52), (0.95, 0.35), (0.82, -0.2), (0.45, -0.42), (0, -0.12), (-0.45, -0.42), (-0.82, -0.2)], 0.4, "dpurple", r=0.16, b=0.14)
    for s in (-1, 1):
        S(0.2, (0.42 * s, -0.17, 0.06), "white", (1.25, 0.5, 0.8), (0, 18 * s, 0))
        S(0.09, (0.42 * s, -0.27, 0.05), "black")


@icon
def ConsumableHeal():
    bottle("redglass", "brown")
    P([(-0.1, 0.3), (0.1, 0.3), (0.1, 0.1), (0.3, 0.1), (0.3, -0.1), (0.1, -0.1), (0.1, -0.3), (-0.1, -0.3), (-0.1, -0.1), (-0.3, -0.1), (-0.3, 0.1), (-0.1, 0.1)], 0.14, "white", (0, -0.7, -0.48), r=0.03)


@icon
def Ultimate():
    P(star(8, 1.1, 0.66), 0.3, "orange", (0, 0.12, 0), r=0.06)
    star5(0.78, "yellow", 0.34, -0.12)


# armour, kits, gadgets, backpacks, eggs (the last things that still showed a blocky 3D model) ------------
def emblem(f):  # draws something small on the chest of a suit
    with at((0, -0.44, -0.02), s=0.3):
        f()


@icon
def HideVest():
    armor("brown", "tan", "cream", "dbrown")
    for x, z, r in ((-0.36, -0.5, 0.1), (0.3, -0.68, 0.12), (0.42, 0.42, 0.08)):
        disc(r, 0.06, (x, -0.33, z), "dbrown", 0.02)


@icon
def BonePlate():
    armor("dbrown", "bone", "red", "bone", True)


@icon
def ScaleMail():
    armor("dgreen", "gold", "amberglass", "green")


@icon
def ApexHarness():
    armor("dbrown", "brown", "redglass", "tan", True)
    for x in (-0.36, -0.18, 0, 0.18, 0.36):
        C(0.08, 0.3, (x, -0.38, 0.3 - 0.14 * (1 - abs(x) * 2)), "white", (180, 0, 0), 0.01, 0.01, 20)


@icon
def TidescaleVest():
    armor("dblue", "sky", "blueglass", "cyan")


@icon
def MagmafinPlate():
    armor("black", "orange", "lava", "red", True)


@icon
def LeviathanScalemail():
    armor("teal", "cyan", "greenglass", "dblue", True)


@icon
def ShadowWeave():
    armor("dgreen", "lime", "pinkglow", "green")
    for s in (-1, 1):
        leaf("lime", "green", 40 * s, (0.9 * s, -0.2, 0.95), 0.4)


@icon
def ColossusBulwark():
    armor("brown", "dbrown", "greenglass", "lime")
    for x, z, r in ((-0.84, 0.86, 0.24), (0.84, 0.86, 0.24), (-0.6, 0.98, 0.15), (0.6, 0.98, 0.15)):
        S(r, (x, -0.04, z), "lime", (1.2, 1, 0.7))


@icon
def AbyssCarapace():
    armor("dpurple", "red", "core", "gold")
    for z in (0.44, -0.56, -0.8):
        for s in (-1, 1):
            S(0.075, (0.22 * s, -0.36, z), "gold")
    for s in (-1, 1):
        for i in range(4):
            C(0.05, 0.26, ((0.66 + i * 0.13) * s, -0.16, 0.36), "gold", b=0.02)


@icon
def WraithShroud():
    armor("teal", "ice", "acid", "cyan")
    for s in (-1, 1):
        P([(0, 0), (0.3 * s, 0.1), (0.42 * s, -0.7), (0.24 * s, -0.55), (0.1 * s, -0.85)], 0.14, "ice", (0.66 * s, 0.1, -0.1), r=0.05)


@icon
def KingsMantle():
    armor("red", "rose", "core", "gold")
    for i in range(7):
        a = math.radians(200 + i * 140 / 6)
        S(0.17, (0.72 * math.cos(a), -0.2, 0.98 + 0.5 * math.sin(a)), "white")


@icon
def IronAegis():
    armor("pink", "white", "blueglass", "sky")
    for s in (-1, 1):
        with at((0.84 * s, -0.36, 0.64)):
            T(0.17, 0.05, (0, 0, 0), "red")
            S(0.09, (0, 0, 0), "red")


@icon
def ClockworkPlate():
    armor("blue", "yellow", "redglass", "dblue")
    with at((0, -0.2, 0), s=0.42):
        gear(0.75, "gold", 8, 0.4, "red", -0.75, 0, -0.05)


@icon
def BouncePadding():
    armor("orange", "blue", "core", "yellow")
    for s in (-1, 1):
        for i in range(4):
            T(0.2, 0.05, (0.84 * s, -0.02, 0.86 + i * 0.13), "steel", (90, 0, 0))
        S(0.2, (0.84 * s, -0.02, 1.34), "red", (1, 1, 0.6))


@icon
def WoollyCoat():
    armor("brown", "dbrown", "blueglass", "tan")
    g = random.Random(2)
    for i in range(15):
        a = math.radians(180 + i * 180 / 14)
        S(0.17, (0.6 * math.cos(a), -0.18 + g.uniform(-0.05, 0.05), 0.92 + 0.42 * math.sin(a)), "cream")
    for s in (-1, 1):
        tube([(0.8 * s, -0.2, 0.7), (1.12 * s, -0.4, 0.72), (1.24 * s, -0.42, 1.1)], 0.12, "bone", radii=[1, 0.8, 0.2], smooth=True)


@icon
def FrostfeatherMail():
    armor("sky", "white", "blueglass", "ice")
    for s in (-1, 1):
        for i in range(3):
            P([(0, 0), (0.12, 0.3), (0, 0.72), (-0.12, 0.3)], 0.1, ("white", "ice", "sky")[i], (0.8 * s, 0.05 * i, 0.72), (0, (14 + i * 30) * s, 0), r=0.05, b=0.04)


@icon
def WarlordPlate():
    armor("black", "dred", "lava", "flame", False)
    for s in (-1, 1):
        tube([(0.8 * s, 0, 0.8), (1.15 * s, -0.05, 0.95), (1.12 * s, -0.05, 1.45)], 0.17, "bone", radii=[1, 0.75, 0.1], smooth=True)


@icon
def CinderMail():
    armor("black", "dark", "hot", "flame", True)


@icon
def PrimalWarplate():
    armor("dred", "gold", "neon", "gold", True)
    with at((0, -0.3, 0.98), s=0.5):
        P([(-0.6, -0.2), (-0.7, 0.42), (-0.3, 0.12), (0, 0.6), (0.3, 0.12), (0.7, 0.42), (0.6, -0.2)], 0.24, "gold", r=0.04)


def chrono(body, trim, dark, spikes, n=8):
    armor(body, trim, "neon", dark, spikes)
    disc(0.36, 0.16, (0, -0.42, -0.02), "gold", 0.05)
    disc(0.28, 0.1, (0, -0.5, -0.02), "white", 0.03)
    tube([(0, -0.58, 0.16), (0, -0.58, -0.02), (0.13, -0.58, -0.08)], 0.035, "ink")


@icon
def ChronoVest():
    chrono("dblue", "cyan", "ink", False)


@icon
def ChronoPlate():
    chrono("steel", "white", "gold", True)
    for s in (-1, 1):
        with at((0.88 * s, -0.36, 0.58), s=0.34):
            gear(0.8, "gold", 8, 0.36, "ink")


@icon
def InfinityArmour():
    chrono("ink", "neon", "purple", True)
    for s in (-1, 1):
        crystal(0.7, 0.16, (0.7 * s, 0.1, 0.86), "neon", (0, 12 * s, 0))


@icon
def Bandage():
    C(0.8, 0.8, (-0.12, 0, 0.08), "white", FRONT, 0.14)
    T(0.66, 0.035, (-0.12, -0.4, 0.08), "ice")
    B((1.25, 0.78, 0.2), (0.68, 0, -0.66), "white", b=0.08)
    for size in ((0.86, 0.14, 0.3), (0.3, 0.16, 0.86)):
        B(size, (-0.12, -0.42, 0.08), "red", b=0.06)

@icon
def MeatBait():
    with at((0, 0, 0), (0, 38, 0)):
        S(0.72, (0, 0, 0.3), "brown", (0.95, 0.85, 1.1))
        S(0.5, (0, -0.3, 0.42), "red", (0.95, 0.75, 1.0))
        tube([(0, 0, -0.3), (0, 0, -1.05)], 0.15, "bone")
        for s in (-1, 1):
            S(0.2, (0.14 * s, 0, -1.14), "bone")
    for x in (-0.5, 0, 0.5):
        tube([(x, -0.3, 1.0), (x + 0.1, -0.3, 1.18), (x - 0.06, -0.3, 1.34), (x + 0.05, -0.3, 1.5)], 0.05, "lime", smooth=True)


@icon
def FernBundle():
    for a, c in ((-38, "green"), (38, "green"), (-14, "lime"), (16, "lime")):
        with at((0, 0.08 if c == "green" else -0.1, -0.7), (0, a, 0)):
            tube([(0, 0, -0.3), (0, 0, 1.7)], 0.05, "dgreen", radii=[1.4, 0.5])
            for i in range(6):
                z, k = 0.42 + i * 0.22, 1 - i * 0.12
                for s in (-1, 1):
                    P([(0, 0), (0.24 * s * k, 0.13), (0.46 * s * k, 0.2), (0.24 * s * k, -0.04)], 0.1, c, (0, 0, z), r=0.04, b=0.04)
    C(0.25, 0.3, (0, -0.05, -0.62), "red", b=0.08)
    S(0.13, (0, -0.32, -0.62), "yellow")


@icon
def SmokeBomb():
    S(0.72, (0, 0, -0.3), "dark")
    C(0.26, 0.26, (0.2, 0, 0.38), "steel", (0, 18, 0), 0.06)
    cloud("white", (0.25, 0.05, 0.86), 0.85)
    cloud("steel", (-0.35, 0.15, 0.7), 0.5)
    eyes(-0.05, -0.2, -0.62, 0.17, 0.24)


@icon
def TarGrenade():
    S(0.74, (0, 0, -0.18), "black")
    C(0.3, 0.3, (0, 0, 0.58), "orange", b=0.07)
    T(0.2, 0.05, (0.36, 0, 0.74), "gold")
    for x, z, l in ((-0.44, 0.0, 0.62), (-0.1, 0.1, 0.9), (0.28, 0.05, 0.5)):
        tube([(x, -0.6, z), (x, -0.68, z - l)], 0.12, "purple")
        S(0.16, (x, -0.68, z - l), "purple")
    S(0.62, (0, -0.12, 0.08), "purple", (1.1, 1.0, 0.6))


@icon
def TripwireSnare():
    for s in (-1, 1):
        B((0.24, 0.24, 1.5), (0.82 * s, 0, 0), "brown", b=0.06, top=0.8)
        B((0.34, 0.34, 0.22), (0.82 * s, 0, 0.55), "red", b=0.06)
    tube([(-0.8, -0.1, 0.2), (0, -0.1, 0.02), (0.8, -0.1, 0.2)], 0.05, "yellow", smooth=True)
    T(0.42, 0.075, (0, -0.15, -0.36), "tan")
    S(0.13, (0, -0.15, 0.06), "tan")


@icon
def FossilBrush():
    with at((0, 0, 0), (0, 40, 0)):
        tube([(0, 0, 0.1), (0, 0, 1.25)], 0.16, "red", radii=[1.1, 0.8])
        B((0.9, 0.34, 0.34), (0, 0, 0.02), "gold", b=0.07)
        P([(-0.42, 0), (0.42, 0), (0.56, -0.86), (0.28, -0.72), (0.1, -0.95), (-0.12, -0.74), (-0.34, -0.95), (-0.54, -0.8)], 0.3, "tan", (0, 0, -0.12), r=0.04)
        for x in (-0.25, 0, 0.25):
            tube([(x, -0.16, -0.24), (x * 1.2, -0.16, -0.76)], 0.03, "brown")


@icon
def NightVision():
    T(0.95, 0.1, (0, 0.3, 0.05), "dark", (0, 0, 0), s=(1.05, 1, 0.75))
    for s in (-1, 1):
        C(0.42, 0.62, (0.46 * s, -0.16, 0), "dark", FRONT, 0.08)
        T(0.38, 0.07, (0.46 * s, -0.48, 0), "steel")
        disc(0.33, 0.1, (0.46 * s, -0.46, 0), "acid", 0.04)
        S(0.08, (0.46 * s - 0.12, -0.55, 0.13), "white")
    B((0.4, 0.4, 0.24), (0, -0.1, 0.16), "steel", b=0.07)


@icon
def MotionScanner():
    B((1.35, 0.4, 1.5), (0, 0, -0.12), "orange", b=0.14)
    disc(0.56, 0.12, (0, -0.2, 0.05), "ink", 0.04)
    for r in (0.5, 0.33, 0.16):
        T(r, 0.025, (0, -0.28, 0.05), "green")
    tube([(0, -0.29, 0.05), (0.34, -0.29, 0.38)], 0.035, "acid")
    S(0.09, (-0.2, -0.29, 0.22), "blood")
    for x, c in ((-0.35, "red"), (0, "yellow"), (0.35, "lime")):
        S(0.1, (x, -0.22, -0.66), c)
    tube([(0.48, 0, 0.6), (0.48, 0, 1.1)], 0.05, "dark")
    S(0.11, (0.48, 0, 1.14), "red")


@icon
def ScentMask():
    P(circ(0.8, 40, 0, 0.1, 1, 1.12), 0.6, "dgreen", r=0, b=0.25)
    for s in (-1, 1):
        disc(0.29, 0.16, (0.34 * s, -0.36, 0.32), "ink", 0.04)
        disc(0.23, 0.1, (0.34 * s, -0.42, 0.32), "glass", 0.04)
        C(0.26, 0.34, (0.62 * s, -0.32, -0.55), "orange", (90, 0, 35 * s), 0.07)
    C(0.3, 0.36, (0, -0.42, -0.35), "dark", FRONT, 0.08)
    for z in (-0.45, -0.35, -0.25):
        B((0.34, 0.06, 0.05), (0, -0.62, z), "steel", b=0.02)


@icon
def DinoCall():
    tube([(-0.95, 0, -0.5), (-0.35, 0, -0.62), (0.3, 0, -0.2), (0.72, 0, 0.62)], 0.5, "tan", radii=[0.3, 0.45, 0.75, 1.15], smooth=True)
    with at((0.78, 0, 0.74), (0, 28, 0)):
        C(0.6, 0.14, (0, 0, 0), "gold", b=0.05)
        C(0.46, 0.06, (0, 0, 0.07), "dbrown", b=0.02)
    for x, z in ((-0.42, -0.6), (0.22, -0.26)):
        T(0.3 if x < 0 else 0.42, 0.06, (x, 0, z), "red", (90, 0, 0) if x < 0 else (90, 0, 0))
    S(0.19, (-1.0, 0, -0.5), "gold")
    for i in range(3):
        T(0.3 + i * 0.22, 0.05, (0.95, -0.1, 0.95), "core", arc=60, start=30)


@icon
def GrappleHook():
    with at((0, 0, 0), (0, 32, 0)):
        tube([(0, 0, -0.5), (0, 0, 0.7)], 0.13, "steel")
        for s in (-1, 1):
            tube([(0, 0, 0.62), (0.5 * s, 0, 0.72), (0.74 * s, 0, 0.3), (0.62 * s, 0, 0.02)], 0.12, "steel", radii=[1, 1, 0.8, 0.12], smooth=True)
        tube([(0, 0, 0.62), (0, -0.45, 0.7), (0, -0.62, 0.3)], 0.12, "steel", radii=[1, 0.95, 0.15], smooth=True)
        S(0.2, (0, 0, 0.68), "red")
        T(0.15, 0.05, (0, 0, -0.62), "gold")
    tube([(-0.36, 0, -0.55), (-0.7, 0, -0.85), (0.1, 0, -1.1), (0.75, 0, -0.75), (0.95, 0, -1.05)], 0.09, "orange", smooth=True)


@icon
def FieldSatchel():
    bagpack("tan", "brown", "dbrown")


@icon
def RangerPack():
    bagpack("dgreen", "green", "brown")


@icon
def ExpeditionPack():
    bagpack("blue", "sky", "orange")
    C(0.24, 1.5, (0, -0.05, 1.08), "red", (0, 90, 0), 0.08)
    for x in (-0.4, 0.4):
        C(0.26, 0.12, (x, -0.05, 1.08), "gold", (0, 90, 0), 0.03)


@icon
def HaulerFrame():
    for s in (-1, 1):
        tube([(0.98 * s, 0.15, -1.1), (0.98 * s, 0.15, 1.15)], 0.08, "steel")
    tube([(-0.98, 0.15, 1.15), (0.98, 0.15, 1.15)], 0.08, "steel")
    with at(s=0.94):
        bagpack("orange", "yellow", "dark", "steel")
    B((0.9, 0.5, 0.36), (0, 0, 1.0), "brown", b=0.08)


@icon
def ChronosVault():
    bagpack("dpurple", "purple", "gold", "neon")
    disc(0.32, 0.14, (0, -0.62, -0.5), "gold", 0.05)
    disc(0.23, 0.08, (0, -0.7, -0.5), "neon", 0.03)
    tube([(0, -0.76, -0.36), (0, -0.76, -0.5), (0.1, -0.76, -0.55)], 0.03, "ink")


def nest(z=-0.62):
    for i in range(3):
        T(0.84 - i * 0.04, 0.14, (0, 0, z - i * 0.17), "brown" if i % 2 else "tan", (90, 0, 0))
    for i in range(9):
        a = math.radians(i * 40 + 8)
        tube([(0.7 * math.cos(a), 0.7 * math.sin(a), z), (1.02 * math.cos(a + 0.25), 1.02 * math.sin(a + 0.25), z + 0.14)], 0.045, "gold")


@icon
def Nest():
    nest(-0.2)
    C(0.8, 0.1, (0, 0, -0.3), "dbrown", b=0.02)


EGGS = dict(Compsognathus=("lime", "green"), Gallimimus=("cream", "brown"), Velociraptor=("sky", "blue"), Pachycephalosaurus=("teal", "yellow"),
            Triceratops=("orange", "red"), Utahraptor=("purple", "pink"), TyrannusRex=("red", "gold"))


def _eggs():
    for k, (c, spot) in EGGS.items():
        def plain(c=c, spot=spot):
            egg(c, spot)

        def nested(c=c, spot=spot):
            egg(c, spot, (0, 0.05, 0.2), 0.86)
            nest()
        R["Egg" + k], R["Nest" + k] = plain, nested


_eggs()

# rendering -------------------------------------------------------------------------------------------
def setup():
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 14
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 4
    s.cycles.diffuse_bounces, s.cycles.glossy_bounces, s.cycles.transmission_bounces = 2, 2, 2
    s.cycles.caustics_reflective = s.cycles.caustics_refractive = False
    s.render.resolution_x = s.render.resolution_y = RES
    s.render.film_transparent = True
    s.render.use_persistent_data = False
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    tc, sep, ramp = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeSeparateXYZ"), nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs[1].default_value, mr.inputs[2].default_value = -1, 1
    nt.links.new(sep.outputs[2], mr.inputs[0])
    nt.links.new(mr.outputs[0], ramp.inputs[0])
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.3, (0.36, 0.34, 0.75, 1)
    e[1].position, e[1].color = 0.78, (1.0, 0.98, 0.95, 1)
    nt.links.new(ramp.outputs[0], bg.inputs[0])
    bg.inputs[1].default_value = 0.84
    for loc, size, power, col in (((-3.4, -4.6, 5.2), 3.2, 420, (1, 0.96, 0.9)), ((4.6, -2.5, 0.6), 3, 85, (0.7, 0.8, 1)), ((1.5, 4.2, 4.4), 3, 480, (1, 1, 1))):
        l = bpy.data.lights.new("l", "AREA")
        l.energy, l.size, l.color = power, size, col
        o = bpy.data.objects.new("l", l)
        s.collection.objects.link(o)
        o.location = loc
        o.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("c", cam)
    s.collection.objects.link(co)
    s.camera = co
    return s, co


def frame(co):
    """aim the camera from the front, a bit left and above, and fit everything in"""
    d = Vector((-0.36, -1, 0.34)).normalized()
    q = (-d).to_track_quat("-Z", "Y")
    co.rotation_euler = q.to_euler()
    inv = q.inverted()
    dg = bpy.context.evaluated_depsgraph_get()
    lo, hi = [1e9] * 2, [-1e9] * 2
    for o in bpy.context.scene.objects:
        if o.type in ("MESH", "CURVE", "FONT"):
            ev = o.evaluated_get(dg)
            m = ev.to_mesh()
            for v in m.vertices:
                p = inv @ (o.matrix_world @ v.co)
                for k in (0, 1):
                    lo[k], hi[k] = min(lo[k], p[k]), max(hi[k], p[k])
            ev.to_mesh_clear()
    c = Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, 0))
    co.data.ortho_scale = max(hi[0] - lo[0], hi[1] - lo[1]) * 1.1
    co.location = q @ c + d * 12


# v168 the dino player's attack buttons --------------------------------------------------------------
def jaws(open=0.0, rot=0):
    """a red cartoon mouth full of teeth, seen from the front"""
    with at((0, 0, 0), (0, rot, 0)):
        P(circ(1.0, 40, 0, 0, 1.08, 0.86 + open), 0.3, "dred", r=0, b=0.12)
        P(circ(0.72, 40, 0, 0, 1.14, 0.8 + open), 0.12, "black", (0, -0.16, 0), r=0, b=0.03)
        P(circ(0.42, 30, 0, -0.42, 1.2, 0.6), 0.18, "pink", (0, -0.2, 0), r=0, b=0.08)
        for i, x in enumerate((-0.72, -0.37, 0, 0.37, 0.72)):
            h = 0.62 if i % 2 else 0.78 - abs(x) * 0.25
            top = 0.74 - 0.42 * abs(x) ** 2 + open * 0.8
            P([(-0.21, 0), (0.21, 0), (0.0, -h)], 0.26, "white", (x, -0.3, top), r=0.05, b=0.1)
            P([(-0.19, 0), (0.19, 0), (0.0, h * 0.8)], 0.26, "white", (x, -0.3, -top), r=0.05, b=0.1)


def horn(pts, c="white", r=0.2):
    tube(pts, r, c, radii=[1.0, 0.8, 0.5, 0.12], smooth=True)


@icon
def AbBite():
    jaws()


@icon
def AbShake():
    jaws(0, 14)
    for s in (-1, 1):
        for k in (0, 1):
            T(1.34 + 0.24 * k, 0.075, (0, -0.1, 0), "yellow", arc=44 - 10 * k, start=(-22 + 5 * k) if s > 0 else 158 + 5 * k)


@icon
def AbRoar():
    with at((-0.42, 0, -0.1), (0, 0, 0), 0.86):
        dinohead("red", "orange")
    for i, c in enumerate(("yellow", "gold", "orange")):
        T(0.62 + 0.3 * i, 0.09, (0.55, -0.2, -0.2), c, arc=84, start=-42)


@icon
def AbTail():
    tube([(-0.95, 0, -0.75), (-0.2, 0, -0.85), (0.6, 0, -0.35), (0.7, 0, 0.55)], 0.36, "green", radii=[1.15, 0.9, 0.6, 0.2], smooth=True)
    for x, z, a in ((-0.35, -0.42, -10), (0.2, -0.22, -34), (0.5, 0.22, -70)):
        P([(-0.17, 0), (0.17, 0), (0, 0.36)], 0.16, "orange", (x, 0, z), (0, a, 0), r=0.04)
    for k in (0, 1):
        T(1.12 - 0.26 * k, 0.08, (-0.3, -0.1, -0.12), "white" if k else "yellow", arc=74 - 14 * k, start=62 + 8 * k)


@icon
def AbStomp():
    P(star(9, 1.2, 0.8), 0.2, "gold", (0, 0.3, -0.4), r=0.05)
    B((0.86, 0.8, 1.3), (0, 0, 0.45), "red", b=0.3, top=0.86)
    P(circ(0.72, 30, 0, -0.35, 1.15, 0.62), 0.9, "red", r=0, b=0.24)
    for x in (-0.55, 0, 0.55):
        P([(-0.17, 0), (0.17, 0), (0, -0.42)], 0.3, "white", (x, -0.52, -0.42), r=0.05, b=0.11)
    for x, z, r in ((-1.05, -0.8, 0.2), (1.08, -0.78, 0.23), (-0.8, -1.02, 0.14), (0.76, -1.04, 0.15)):
        rock(r, (x, -0.3, z), "stone", seed=int(r * 100))


@icon
def AbCharge():
    P(circ(1.0, 40, 0, 0.12, 1.1, 0.9), 0.24, "orange", (0, 0.3, 0), r=0, b=0.1)
    for a in range(-80, 81, 32):
        S(0.13, (1.04 * math.sin(math.radians(a)), 0.2, 0.12 + 0.9 * math.cos(math.radians(a))), "yellow")
    S(0.62, (0, -0.05, -0.2), "red", (0.95, 0.9, 1.08))
    for s in (-1, 1):
        horn([(0.34 * s, -0.4, 0.2), (0.52 * s, -0.75, 0.5), (0.62 * s, -0.95, 0.85), (0.6 * s, -1.05, 1.25)])
    horn([(0, -0.55, -0.4), (0, -0.8, -0.32), (0, -0.95, -0.1), (0, -1.0, 0.16)], r=0.15)
    eyes(0, -0.08, -0.5, 0.13, 0.32)


@icon
def AbPounce():
    for x, k in ((-0.62, 0.86), (0, 1.0), (0.62, 0.86)):
        with at((x, 0, 0), (0, 24, 0), k):
            P([(0.02, 1.15), (0.24, 0.45), (0.23, -0.35), (-0.04, -1.2), (-0.2, -0.35), (-0.2, 0.45)], 0.3, "red", r=0.1, b=0.12)
            P([(0.03, 0.75), (0.1, 0.35), (0.09, -0.3), (-0.02, -0.75), (-0.07, -0.3), (-0.06, 0.35)], 0.1, "white", (0, -0.2, 0), r=0.05, b=0.04)


@icon
def AbSpit():
    L([(0.001, -0.95), (0.42, -0.86), (0.7, -0.55), (0.76, -0.2), (0.6, 0.2), (0.3, 0.62), (0.001, 1.1)], "lime", rot=(0, 28, 0))
    S(0.16, (-0.3, -0.68, 0.0), "white", (0.7, 0.4, 1.3), (0, 24, 0))
    for x, z, r in ((-0.85, -0.7, 0.2), (0.98, -0.25, 0.17), (-0.72, 0.6, 0.15), (0.75, -0.95, 0.24)):
        S(r, (x, 0, z), "green")


def wing(c="orange", c2="yellow"):
    P([(-1.1, 0.55), (-0.2, 1.0), (1.15, 0.72), (0.9, 0.1), (0.52, -0.1), (0.42, -0.55), (0.0, -0.4), (-0.25, -0.86), (-0.62, -0.5), (-1.0, -0.7)], 0.18, c2, r=0.1, b=0.08)
    tube([(-1.1, -0.12, 0.5), (-0.2, -0.12, 0.95), (1.15, -0.12, 0.7)], 0.13, c, radii=[1.3, 1.0, 0.5], smooth=True)
    for p in ((0.5, -0.12, -0.5), (-0.24, -0.12, -0.78), (0.95, -0.12, 0.12)):
        tube([(-0.25, -0.12, 0.92), p], 0.08, c, radii=[1.0, 0.5])


@icon
def AbFly():
    wing()


@icon
def AbDive():
    with at((0.1, 0.2, 0.45), (0, 0, 0), 0.92):
        wing("dblue", "sky")
    P([(-0.27, 0.8), (0.27, 0.8), (0.27, -0.1), (0.72, -0.1), (0, -1.15), (-0.72, -0.1), (-0.27, -0.1)], 0.34, "red", (0, -0.3, -0.05), r=0.09, b=0.12)


@icon
def AbSnatch():
    B((0.7, 0.6, 0.7), (0, 0, 0.95), "orange", b=0.24, top=0.8)
    S(0.52, (0, -0.02, 0.55), "orange")
    for s in (-1, 1):
        horn([(0.35 * s, -0.1, 0.45), (0.95 * s, -0.1, 0.1), (0.9 * s, -0.1, -0.55), (0.3 * s, -0.1, -0.95)], r=0.24)
    horn([(0, -0.4, 0.45), (0, -0.75, 0.05), (0, -0.8, -0.4), (0, -0.6, -0.8)], r=0.22)
    with at((0, 0.1, -0.42), (0, 0, 0), 0.62):
        star5(0.8, "yellow")


@icon
def AbPack():
    for x, z, y, c, c2 in ((-0.62, 0.42, 0.7, "blue", "sky"), (0.66, 0.36, 0.7, "purple", "lilac"), (0, -0.4, 0, "red", "orange")):
        with at((x, y, z), (0, 0, 0), 0.66):
            dinohead(c, c2)


# pictures that are simply another picture
SAME = dict(Credits="Coin", FieldMedic="Consumables", RedMoon="BloodMoon", Inventory="Chest", MaxHealth="Heart", GadgetCooldown="Clock",
            FireDamage="Fire", ReviveSpeed="Revive", Chronoshifter="Hourglass", BleedOutTime="Hourglass", WeakPointDamage="Target",
            PetDamage="Paw", KillCredits="CoinStack", XPGain="XP", AmberYield="Amber", MaxStamina="Lightning", MeleeDamage="Melee",
            RangedDamage="Ammo", TurretPower="AutoTurret")


def main():
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s, co = setup()
    names = argv[1:] or [n for n in R if n not in SAME and not os.path.exists(os.path.join(OUT, n + ".png"))]
    t0 = time.time()
    for i, n in enumerate(names):
        try:
            R[n]()
            bpy.context.view_layer.update()
            frame(co)
            s.render.filepath = os.path.join(OUT, n + ".png")
            bpy.ops.render.render(write_still=True)
            print(f"ICON {i + 1}/{len(names)} {n} {time.time() - t0:.0f}s", flush=True)
        except Exception as ex:
            print("ICONFAIL", n, repr(ex), flush=True)
        for o in list(s.objects):
            if o.type in ("MESH", "CURVE", "FONT"):
                bpy.data.objects.remove(o, do_unlink=True)
        for coll in (bpy.data.meshes, bpy.data.curves):
            for x in list(coll):
                if x.users == 0:
                    coll.remove(x)
        GROUP[:] = [Matrix.Identity(4)]
    for a, b in SAME.items():
        if os.path.exists(os.path.join(OUT, b + ".png")):
            shutil.copy(os.path.join(OUT, b + ".png"), os.path.join(OUT, a + ".png"))


main()
