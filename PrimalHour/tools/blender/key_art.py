# key_art.py (v167): the loading-screen stars and the chunky 3D logo, with the same toy look as icon_studio.py.
#   blender -b -P key_art.py -- <outdir> [Name ...]
import sys, os

HERE = os.path.dirname(os.path.abspath(__file__))
_argv = sys.argv[:]
src = open(os.path.join(HERE, "icon_studio.py"), encoding="utf-8").read()
exec(src[:src.rindex("main()")])  # its shapes, materials, lights and camera (not its own run)

argv = _argv[_argv.index("--") + 1:]
OUT = argv[0]
LUCKY = None
for base in (os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Versions"),):
    for d, _, fs in os.walk(base):
        if "LuckiestGuy-Regular.ttf" in fs:
            LUCKY = os.path.join(d, "LuckiestGuy-Regular.ttf")
            break


def blob(parts, c, voxel=0.045, smooth=14):
    """many balls melted into one smooth body. parts: (centre, (rx, ry, rz)) or (points, [radii]) for a limb"""
    import bmesh
    bm = bmesh.new()

    def ball(p, r):
        rr = (r, r, r) if isinstance(r, (int, float)) else r
        bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=1, matrix=Matrix.Translation(p) @ Matrix.Diagonal((*rr, 1)))

    for a, r in parts:
        if isinstance(a[0], (tuple, list)):
            for i in range(len(a) - 1):
                p, q = Vector(a[i]), Vector(a[i + 1])
                n = max(2, int((q - p).length / 0.07))
                for k in range(n + 1):
                    t = k / n
                    ball(p.lerp(q, t), r[i] * (1 - t) + r[i + 1] * t)
        else:
            ball(a, r)
    m = bpy.data.meshes.new("blob")
    bm.to_mesh(m)
    bm.free()
    o = put(m, c)
    md = o.modifiers.new("r", "REMESH")
    md.mode, md.voxel_size, md.use_smooth_shade = "VOXEL", voxel, True
    s = o.modifiers.new("s", "SMOOTH")
    s.factor, s.iterations = 0.5, smooth
    return o


def eye(p, side, r=0.2, look=(0.75, 0.5)):
    """eyeball on the side of a head that faces +x (side = -1 is the camera's side)"""
    x, y, z = p
    S(r, p, "white", (0.9, 0.7, 1.1))
    S(r * 0.66, (x + r * 0.38 * look[0] / 0.75, y + side * r * 0.42, z), "black", (0.9, 0.7, 1.15))
    S(r * 0.22, (x + r * 0.5, y + side * r * 0.86, z + r * 0.42), "white")


def claws(x, y, z, n=3, w=0.15, s=0.09, c="white"):
    for i in range(n):
        S(s, (x, y + (i - (n - 1) / 2) * w, z), c, (1.5, 0.8, 0.9))


def Rex():
    with at((0, 0, 0), (0, 0, -42)):
        g, b = "green", "lime"
        blob([((0, 0, 0), (0.74, 0.62, 0.84)), ((0.24, 0, 0.62), (0.55, 0.5, 0.6)), ((0.5, 0, 1.2), (0.7, 0.64, 0.6)), ((1.08, 0, 1.16), (0.52, 0.5, 0.36)),
              ([(-0.4, 0, -0.25), (-1.0, 0.0, -0.42), (-1.6, 0.05, -0.2), (-2.05, 0.1, 0.3)], [0.55, 0.4, 0.25, 0.08]),
              ((0.02, -0.5, -0.5), (0.42, 0.3, 0.46)), ((0.02, 0.5, -0.5), (0.42, 0.3, 0.46)),
              ([(0.02, -0.56, -0.7), (0.1, -0.58, -1.0)], [0.26, 0.24]), ([(0.02, 0.56, -0.7), (0.1, 0.58, -1.0)], [0.26, 0.24]),
              ((0.28, -0.58, -1.08), (0.4, 0.28, 0.17)), ((0.28, 0.58, -1.08), (0.4, 0.28, 0.17)),
              ([(0.5, -0.46, 0.4), (0.82, -0.6, 0.18), (1.02, -0.52, 0.3)], [0.16, 0.13, 0.12]), ([(0.5, 0.46, 0.4), (0.82, 0.6, 0.18), (1.02, 0.52, 0.3)], [0.16, 0.13, 0.12])], g)
        S(0.62, (0.2, 0, 0.02), b, (0.95, 0.86, 1.15))
        blob([([(0.35, 0, 0.78), (0.85, 0, 0.66), (1.35, 0, 0.74)], [0.34, 0.33, 0.24])], b)
        S(0.42, (0.88, 0, 0.92), "dred", (1.1, 0.95, 0.4))
        S(0.3, (0.98, 0, 0.84), "pink", (1.3, 0.8, 0.34))
        for y in (-1, 1):
            for x, k in ((0.62, 0.36), (0.86, 0.44), (1.1, 0.44), (1.32, 0.36)):
                C(0.075, 0.2, (x, y * k, 0.92), "white", (180, 0, 0), 0.01, 0.012, 16)
            eye((0.66, y * 0.5, 1.5), y, 0.27)
            blob([([(0.42, y * 0.6, 1.84), (0.9, y * 0.6, 1.72)], [0.09, 0.07])], "dgreen", 0.03, 4)
            S(0.055, (1.5, y * 0.16, 1.34), "dgreen")
            claws(0.64, y * 0.58, -1.12)
            claws(1.1, y * 0.52, 0.27, 2, 0.12, 0.06)
        for i, (x, z, a, s) in enumerate(((-0.02, 1.62, -26, 0.9), (-0.3, 1.12, -48, 1.1), (-0.62, 0.55, -52, 1.2), (-0.95, 0.1, -38, 1.0), (-1.38, 0.08, -18, 0.8), (-1.76, 0.24, 8, 0.6))):
            C(0.17 * s, 0.42 * s, (x, 0, z), "orange", (0, a, 0), 0.03, 0.02, 24)
        for x, y, z, r in ((-0.42, -0.5, 0.22, 0.13), (-0.2, -0.56, 0.5, 0.09), (-0.75, -0.36, -0.2, 0.1), (0.2, -0.58, 1.12, 0.08)):
            S(r, (x, y, z), "dgreen", (1, 0.5, 1))
        # the ranger hat
        with at((0.42, 0, 1.82), (0, -9, 0)):
            L([(0.001, -0.05), (0.86, 0.0), (0.9, 0.06), (0.84, 0.1), (0.5, 0.08), (0.001, 0.1)], "brown", scale=(1.05, 0.92, 1))
            L([(0.52, 0.06), (0.48, 0.42), (0.36, 0.56), (0.18, 0.54), (0.001, 0.46)], "tan")
            L([(0.54, 0.06), (0.525, 0.24), (0.001, 0.25)], "red")


def Raptor():
    with at((0, 0, 0), (0, 0, 218)):
        b, l = "blue", "ice"
        blob([((0, 0, 0), (0.62, 0.44, 0.5)), ([(0.3, 0, 0.15), (0.62, 0, 0.7), (0.72, 0, 1.12)], [0.38, 0.27, 0.27]), ((0.8, 0, 1.3), (0.44, 0.38, 0.38)), ((1.2, 0, 1.2), (0.42, 0.27, 0.2)),
              ([(-0.4, 0, 0.0), (-1.1, 0, 0.12), (-1.95, 0, 0.55)], [0.36, 0.2, 0.06]),
              ((0.0, 0.36, -0.28), (0.32, 0.22, 0.36)), ((0.0, -0.36, -0.28), (0.32, 0.22, 0.36)),
              ([(0.02, 0.4, -0.5), (-0.12, 0.42, -0.8), (0.04, 0.42, -1.12)], [0.2, 0.13, 0.12]), ([(0.02, -0.4, -0.5), (-0.12, -0.42, -0.8), (0.04, -0.42, -1.12)], [0.2, 0.13, 0.12]),
              ((0.2, 0.42, -1.18), (0.32, 0.2, 0.12)), ((0.2, -0.42, -1.18), (0.32, 0.2, 0.12)),
              ([(0.42, 0.34, 0.2), (0.72, 0.42, 0.0), (0.92, 0.38, 0.12)], [0.13, 0.1, 0.09]), ([(0.42, -0.34, 0.2), (0.72, -0.42, 0.0), (0.92, -0.38, 0.12)], [0.13, 0.1, 0.09])], b)
        S(0.46, (0.16, 0, -0.08), l, (1.05, 0.84, 0.95))
        blob([([(0.8, 0, 1.06), (1.42, 0, 1.0)], [0.2, 0.15])], l, 0.035, 8)
        for y in (-1, 1):
            for x in (1.0, 1.18, 1.36):
                C(0.05, 0.13, (x, y * 0.21, 1.07), "white", (180, 0, 0), 0.01, 0.01, 14)
            eye((0.86, y * 0.31, 1.42), y, 0.2)
            blob([([(0.66, y * 0.38, 1.68), (1.04, y * 0.36, 1.56)], [0.07, 0.05])], "dblue", 0.03, 4)
            claws(0.48, y * 0.42, -1.2, 3, 0.12, 0.07)
            claws(0.98, y * 0.38, 0.1, 2, 0.1, 0.05)
        for i, (x, z, a, s) in enumerate(((0.62, 1.72, -14, 1.2), (0.42, 1.6, -36, 1.1), (0.32, 1.36, -56, 0.95))):
            with at((x, 0, z), (0, a, 0), s):
                P([(0, -0.2), (-0.13, 0.12), (0, 0.5), (0.13, 0.12)], 0.12, ("orange", "yellow", "orange")[i], r=0.08)
        for i in range(4):
            x = -0.7 - i * 0.3
            T(0.22 - i * 0.035, 0.05, (x, 0, 0.07 + i * i * 0.035), "dblue", (0, 6 + i * 6, 90))


def Trike():
    with at((0, 0, 0), (0, 0, 212)):
        c, l = "orange", "cream"
        blob([((0, 0, 0), (0.95, 0.66, 0.62)), ((0.95, 0, 0.22), (0.5, 0.48, 0.46)), ((1.35, 0, 0.02), (0.4, 0.32, 0.3)), ([(-0.7, 0, -0.1), (-1.25, 0, -0.25), (-1.6, 0, -0.1)], [0.45, 0.24, 0.07])]
             + [((x, y * 0.42, -0.62), (0.28, 0.26, 0.42)) for x in (-0.45, 0.5) for y in (-1, 1)], c)
        S(0.62, (0, 0, -0.14), l, (1.32, 0.95, 0.8))
        with at((0.68, 0, 0.62), (0, -24, 0)):
            with at((0, 0, 0), (0, 0, 90)):
                P(circ(0.98, 40, 0, 0.1), 0.24, "purple", r=0, b=0.1)
                P(circ(0.74, 40, 0, 0.1), 0.2, "pink", (0, -0.1, 0), r=0, b=0.06)
                for i in range(9):
                    a = math.radians(-10 + i * 25)
                    S(0.13, (0.96 * math.cos(a), 0, 0.1 + 0.96 * math.sin(a)), "yellow")
        for y in (-1, 1):
            tube([(1.0, y * 0.3, 0.5), (1.35, y * 0.36, 0.78), (1.72, y * 0.34, 0.86)], 0.13, "bone", radii=[1.1, 0.8, 0.1], smooth=True)
            eye((1.12, y * 0.4, 0.3), y, 0.18)
            for x in (-0.45, 0.5):
                claws(x + 0.24, y * 0.42, -0.94, 3, 0.15, 0.08)
        C(0.13, 0.34, (1.56, 0, 0.3), "bone", (0, 30, 0), 0.02, 0.02, 24)
        for x, y, z, r in ((-0.35, 0.52, 0.3, 0.15), (0.05, 0.6, 0.2, 0.1), (-0.6, 0.4, 0.25, 0.09)):
            S(r, (x, y, z), "red", (1, 0.6, 1))


def Baby():
    """a baby dino popping out of its egg"""
    prof = [(0.001, -0.95)] + [(0.82 * math.sin(math.pi * (0.06 + 0.5 * i / 12)), -0.95 + 0.95 * i / 12) for i in range(1, 13)]
    L(prof, "cream", (0, 0, 0))
    for i in range(12):
        a = 2 * math.pi * i / 12
        with at((0.8 * math.cos(a), 0.8 * math.sin(a), 0.0), (0, 0, math.degrees(a) + 90)):
            P([(-0.23, -0.1), (0, 0.24), (0.23, -0.1)], 0.07, "cream", r=0.02, b=0.02)
    for a, z, r in ((-115, -0.4, 0.17), (-70, -0.55, 0.2), (-45, -0.25, 0.13), (-140, -0.62, 0.12)):
        k = 0.82 * math.sqrt(max(0, 1 - (z / 1.0) ** 2))
        t = math.radians(a)
        S(r, (k * math.cos(t), k * math.sin(t), z), "pink", (1, 0.3, 1), (0, 0, a + 90))
    with at((0, 0, 0.35), (0, 0, 238)):
        blob([((0, 0, 0), (0.56, 0.56, 0.6)), ((0.12, 0, 0.55), (0.6, 0.56, 0.5)), ((0.55, 0, 0.42), (0.36, 0.38, 0.27))], "pink")
        blob([([(0.3, 0, 0.2), (0.78, 0, 0.24)], [0.26, 0.2])], "rose", 0.035, 8)
        for y in (-1, 1):
            S(0.25, (0.5, y * 0.25, 0.82), "white", (0.8, 0.9, 1.1))
            S(0.165, (0.62, y * 0.22, 0.81), "black", (0.75, 0.9, 1.15))
            S(0.06, (0.735, y * 0.22 - 0.06, 0.9), "white")
            S(0.04, (0.88, y * 0.12, 0.52), "dred")
            blob([([(0.3, y * 0.5, 0.0), (0.62, y * 0.62, 0.02)], [0.12, 0.11])], "pink", 0.03, 4)
        for x, z, a in ((-0.12, 1.06, -10), (-0.38, 0.86, -40), (-0.52, 0.55, -64)):
            C(0.12, 0.28, (x, 0, z), "yellow", (0, a, 0), 0.02, 0.02, 20)


def grad(name, stops, zmin, zmax):
    """a material that changes colour with height"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Roughness"].default_value = 0.3
    p.inputs["Coat Weight"].default_value = 0.6
    p.inputs["Coat Roughness"].default_value = 0.08
    geo, sep, mr, ramp = (nt.nodes.new("ShaderNode" + n) for n in ("NewGeometry", "SeparateXYZ", "MapRange", "ValToRGB"))
    nt.links.new(geo.outputs["Position"], sep.inputs[0])
    nt.links.new(sep.outputs[2], mr.inputs[0])
    mr.inputs[1].default_value, mr.inputs[2].default_value = zmin, zmax
    nt.links.new(mr.outputs[0], ramp.inputs[0])
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = stops[0][0], (*lin(stops[0][1]), 1)
    e[1].position, e[1].color = stops[-1][0], (*lin(stops[-1][1]), 1)
    for pos, h in stops[1:-1]:
        x = e.new(pos)
        x.color = (*lin(h), 1)
    nt.links.new(ramp.outputs[0], p.inputs["Base Color"])
    mats[name] = m


def word(chars, mat, side, size=2.0, gap=0.11, lift=0.0, clock=False):
    """chunky letters side by side, each a little turned, on a dark thick back"""
    x = 0
    widths = []
    items = []
    for ch in chars:
        if ch == "@":
            widths.append(1.42)
            items.append(None)
            continue
        cu = bpy.data.curves.new("t", "FONT")
        cu.body, cu.size = ch, size
        cu.font = bpy.data.fonts.load(LUCKY, check_existing=True)
        cu.align_x, cu.align_y = "CENTER", "CENTER"
        o = bpy.data.objects.new("tmp", cu)
        bpy.context.collection.objects.link(o)
        bpy.context.view_layer.update()
        widths.append(o.dimensions.x)
        bpy.data.objects.remove(o)
        items.append(cu)
    total = sum(widths) + gap * (len(chars) - 1)
    x = -total / 2
    for i, (ch, w, cu) in enumerate(zip(chars, widths, items)):
        cx = x + w / 2
        u = cx / (total / 2)
        z = -lift * u * u
        tilt = (-5, 4, -3, 5, -4, 4)[i % 6] * 0.6 + u * 3
        if cu is None:
            with at((cx, 0, z + 0.02)):
                clockface(0.74)
        else:
            back = cu.copy()
            back.extrude, back.bevel_depth, back.bevel_resolution = 0.1, 0.05, 2
            put(back, side, (cx, 0.3, z - 0.13), (0, tilt, 0), pre=rad(FRONT))
            line = cu.copy()
            line.extrude, line.bevel_depth, line.bevel_resolution = 0.02, 0.1, 3
            put(line, "ink", (cx, 0.1, z), (0, tilt, 0), pre=rad(FRONT))
            cu.extrude, cu.bevel_depth, cu.bevel_resolution = 0.1, 0.035, 4
            put(cu, mat, (cx, -0.2, z), (0, tilt, 0), pre=rad(FRONT))
        x += w + gap


def clockface(r, hands=True):
    disc(r, 0.2, (0, 0.3, -0.13), "sideo", 0.05)
    disc(r + 0.07, 0.1, (0, 0.05, 0), "ink", 0.03)
    disc(r, 0.3, (0, -0.2, 0), "logo2", 0.1)
    disc(r * 0.76, 0.1, (0, -0.36, 0), "white", 0.03)
    for i in range(12):
        a = math.radians(i * 30)
        k = i % 3 == 0
        B((0.075 if k else 0.045, 0.06, 0.13 if k else 0.07), (r * 0.62 * math.sin(a), -0.42, r * 0.62 * math.cos(a)), "ink", (0, i * 30, 0), b=0.015)
    if hands:
        tube([(0, -0.46, 0), (0, -0.46, r * 0.46)], 0.055, "ink")
        tube([(0, -0.48, 0), (r * 0.3, -0.48, r * 0.14)], 0.06, "ink")
        S(0.09, (0, -0.5, 0), "red")


def Primal():
    word("PRIMAL", "logo1", "side1", lift=0.16)


def Hour():
    word("H@UR", "logo2", "sideo", size=1.9, gap=0.13, lift=0.0)


def Clockface():
    clockface(0.74, False)


ART = dict(Rex=(Rex, 1000), Raptor=(Raptor, 800), Trike=(Trike, 800), Baby=(Baby, 700), Primal=(Primal, 1300), Hour=(Hour, 1000), Clockface=(Clockface, 420))


def run():
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats.clear()
    s, co = setup()
    s.cycles.samples = 16
    for o in s.objects:
        if o.type == "LIGHT":
            o.data.energy *= 0.62
    grad("logo1", ((0.12, "ff7a00"), (0.5, "ffb800"), (0.62, "ffdf2e"), (1.0, "fff27a")), -0.85, 0.8)
    grad("logo2", ((0.12, "ff2f6a"), (0.5, "ff5a4a"), (0.62, "ff8a3a"), (1.0, "ffc04a")), -0.8, 0.75)
    grad("side1", ((0.0, "b03a00"), (1.0, "e06a00")), -0.9, 0.8)
    grad("sideo", ((0.0, "7a1050"), (1.0, "b8204a")), -0.9, 0.8)
    for n in argv[1:] or list(ART):
        fn, res = ART[n]
        t0 = time.time()
        fn()
        bpy.context.view_layer.update()
        frame(co)
        if n in ("Primal", "Hour", "Clockface"):  # the logo is seen straight on, a touch from below
            d = Vector((0, -1, 0.0)).normalized()
            q = (-d).to_track_quat("-Z", "Y")
            co.rotation_euler = q.to_euler()
            co.location = d * 12 + Vector((0, 0, -0.03))
        s.render.resolution_x = res
        wide = n in ("Primal", "Hour")
        s.render.resolution_y = int(res * 0.42) if n == "Primal" else int(res * 0.5) if n == "Hour" else res
        s.render.filepath = os.path.join(OUT, n + ".png")
        bpy.ops.render.render(write_still=True)
        print(f"ART {n} {time.time() - t0:.0f}s", flush=True)
        for o in list(s.objects):
            if o.type in ("MESH", "CURVE", "FONT"):
                bpy.data.objects.remove(o, do_unlink=True)
        GROUP[:] = [Matrix.Identity(4)]


run()
