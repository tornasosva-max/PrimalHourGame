# prop_kit (v180): models of the survival camp (things you build, traps, machines), made in Blender.
# A prop = boxes, pipes and balls with a colour and a material. Coordinates are Roblox studs: x right, y up, front = -z,
# origin = the ground in the middle. render() draws a sheet, export() writes src/shared/Modules/PropData.luau, which
# Shared.Modules.PropModel turns into parts (no meshes to upload, works as preview, picture and real thing).
import math, os, sys
import bpy
from mathutils import Matrix, Vector, Quaternion

MATS = {  # key: (Roblox material, roughness, metallic, bump)
    'wood': ('Wood', .8, 0, .5), 'planks': ('WoodPlanks', .8, 0, .5), 'metal': ('Metal', .35, .8, .05), 'rust': ('CorrodedMetal', .8, .4, .6),
    'plate': ('DiamondPlate', .4, .7, .2), 'stone': ('Slate', .9, 0, .7), 'concrete': ('Concrete', .9, 0, .3), 'cloth': ('Fabric', 1, 0, .3),
    'leather': ('Leather', .7, 0, .3), 'neon': ('Neon', .5, 0, 0), 'glass': ('Glass', .08, 0, 0), 'smooth': ('SmoothPlastic', .5, 0, 0),
    'grass': ('Grass', 1, 0, .6), 'ice': ('Ice', .2, 0, .2),
}
CONV = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))  # Roblox -> Blender axes


def angles(rx=0, ry=0, rz=0):  # = CFrame.Angles
    return Matrix.Rotation(rx, 3, 'X') @ Matrix.Rotation(ry, 3, 'Y') @ Matrix.Rotation(rz, 3, 'Z')


def rgb(c):
    if isinstance(c, str):
        c = c.lstrip('#')
        return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))
    return c


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in rgb(c))


class Prop:
    def __init__(self, name):
        self.name, self.bits, self._g = name, [], None

    def group(self, name):  # following parts belong to this moving piece (None = the body)
        self._g = name
        return self

    def add(self, shape, size, pos, rot, col, mat, solid, name, t):
        self.bits.append(dict(sh=shape, s=tuple(size), p=Vector(pos), r=rot, c=rgb(col), m=mat, solid=solid, n=name, g=self._g, t=t))

    def box(self, x0, y0, z0, x1, y1, z1, col, mat='wood', solid=True, name=None, t=0):
        self.add('B', (x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), angles(), col, mat, solid, name, t)

    def at(self, size, pos, col, mat='wood', rot=(0, 0, 0), solid=False, name=None, t=0):
        self.add('B', size, pos, angles(*rot), col, mat, solid, name, t)

    def ball(self, size, pos, col, mat='smooth', rot=(0, 0, 0), name=None, t=0):
        self.add('S', size, pos, angles(*rot), col, mat, False, name, t)

    def pipe(self, a, b, d, col, mat='metal', solid=False, name=None, t=0):
        a, b = Vector(a), Vector(b)
        v = b - a
        q = Vector((1, 0, 0)).rotation_difference(v.normalized())
        self.add('C', (v.length, d, d), (a + b) / 2, q.to_matrix(), col, mat, solid, name, t)

    def bar(self, a, b, w, col, mat='wood', solid=False, name=None, d=None):
        a, b = Vector(a), Vector(b)
        v = b - a
        q = Vector((1, 0, 0)).rotation_difference(v.normalized())
        self.add('B', (v.length, w, d or w), (a + b) / 2, q.to_matrix(), col, mat, solid, name, 0)

    def spike(self, a, b, d, col, tip=None, mat='wood', tipmat=None, n=3):  # a cone out of steps
        a, b = Vector(a), Vector(b)
        for k in range(n):
            last = k == n - 1
            self.pipe(a.lerp(b, k / n), a.lerp(b, (k + 1) / n + (0 if last else .04)), d * (1 - k / n) ** .9 * (1 if not last else .8),
                      (tip or col) if last else col, (tipmat or mat) if last else mat)

    def ring(self, n, r, y, fn, start=0):
        for k in range(n):
            a = start + k / n * math.tau
            fn(k, a, math.cos(a) * r, y, math.sin(a) * r)


_cache = {}


def material(col, key):
    k = (col, key)
    if k in _cache:
        return _cache[k]
    _, rough, metal, bump = MATS[key]
    m = bpy.data.materials.new(f'{key}_{col}')
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes['Principled BSDF']
    lin = tuple(((v / 255) ** 2.2) for v in col) + (1,)
    b.inputs['Base Color'].default_value = lin
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal * .6
    if key == 'neon':
        b.inputs['Emission Color'].default_value = lin
        b.inputs['Emission Strength'].default_value = 1.6
    if key == 'glass':
        b.inputs['Alpha'].default_value = .55
    if bump:
        n = nt.nodes.new('ShaderNodeTexNoise')
        n.inputs['Scale'].default_value = 3
        n.inputs['Detail'].default_value = 6
        u = nt.nodes.new('ShaderNodeBump')
        u.inputs['Strength'].default_value = bump * .5
        nt.links.new(n.outputs['Fac'], u.inputs['Height'])
        nt.links.new(u.outputs['Normal'], b.inputs['Normal'])
    _cache[k] = m
    return m


def _mesh(sh):
    name = 'M_' + sh
    if name in bpy.data.meshes:
        return bpy.data.meshes[name]
    if sh == 'B':
        bpy.ops.mesh.primitive_cube_add(size=1)
    elif sh == 'C':
        bpy.ops.mesh.primitive_cylinder_add(radius=.5, depth=1, vertices=20)
        bpy.context.object.data.transform(Matrix.Rotation(math.pi / 2, 4, 'Y'))
    else:
        bpy.ops.mesh.primitive_uv_sphere_add(radius=.5, segments=20, ring_count=12)
    o = bpy.context.object
    if sh != 'B':
        for p in o.data.polygons:
            p.use_smooth = sh == 'S' or abs(p.normal.x) < .9
    me = o.data.copy()
    me.name = name
    bpy.data.objects.remove(o)
    return me


def place(prop, dx, dy):
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for b in prop.bits:
        me = _mesh(b['sh']).copy()
        me.materials.clear()
        me.materials.append(material(b['c'], b['m']))
        o = bpy.data.objects.new(prop.name, me)
        # local axes stay Roblox axes, the whole thing is turned into Blender's
        M = (CONV @ b['r']).to_4x4() @ Matrix.Diagonal((*b['s'], 1))
        M.translation = CONV @ b['p'] + Vector((dx, dy, 0))
        o.matrix_world = M
        bpy.context.scene.collection.objects.link(o)
        if b['sh'] == 'B':
            v = o.modifiers.new('b', 'BEVEL')
            v.width, v.segments = .035, 2
        for c in ((x, y, z) for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)):
            w = M @ Vector(c)
            lo, hi = Vector(map(min, lo, w)), Vector(map(max, hi, w))
    return lo, hi


def render(props, path, cols=4, cell=440):
    from PIL import Image
    raise NotImplementedError


def shots(props, folder, size=440):
    os.makedirs(folder, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE_NEXT' if 'BLENDER_EEVEE_NEXT' in {e.identifier for e in sc.render.bl_rna.properties['engine'].enum_items} else 'BLENDER_EEVEE'
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w')
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (.55, .62, .7, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = .75
    for p in props:
        for o in list(sc.collection.objects):
            bpy.data.objects.remove(o)
        lo, hi = place(p, 0, 0)
        mid, box = (lo + hi) / 2, (hi - lo).length
        me = bpy.data.meshes.new('g')
        me.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)])
        me.materials.append(material((104, 142, 84), 'grass'))
        sc.collection.objects.link(bpy.data.objects.new('g', me))
        sun = bpy.data.lights.new('s', 'SUN')
        sun.energy, sun.angle = 3.2, .06
        so = bpy.data.objects.new('s', sun)
        so.rotation_euler = (math.radians(-42), math.radians(18), math.radians(18))
        sc.collection.objects.link(so)
        cam = bpy.data.cameras.new('c')
        cam.lens = 60
        co = bpy.data.objects.new('c', cam)
        co.location = mid + Vector((.72, 1, .62)).normalized() * box * 1.95
        co.rotation_euler = (mid - co.location).to_track_quat('-Z', 'Y').to_euler()
        sc.collection.objects.link(co)
        sc.camera = co
        sc.render.filepath = os.path.join(folder, p.name + '.png')
        bpy.ops.render.render(write_still=True)
    print('SHOTS_OK', len(props))


def num(v):
    s = f'{v:.3f}'.rstrip('0').rstrip('.')
    return '0' if s in ('-0', '') else s


def export(props, path):
    out = ['-- PropData (v180): made by tools/props/props.py in Blender. Do not edit by hand.',
           '-- { shape, sx, sy, sz, x, y, z, qx, qy, qz, qw, colour, material, solid, name, group, see-through }', 'return {']
    names = sorted({MATS[b['m']][0] for p in props for b in p.bits})
    out.append('\tMats = { ' + ', '.join(f'"{n}"' for n in names) + ' },')
    out.append('\tProps = {')
    for p in props:
        out.append(f'\t\t{p.name} = {{')
        for b in p.bits:
            q = b['r'].to_quaternion()
            row = [f'"{b["sh"]}"'] + [num(v) for v in b['s']] + [num(v) for v in b['p']] + [f'{v:.4f}'.rstrip('0').rstrip('.') or '0' for v in (q.x, q.y, q.z, q.w)]
            row += ['"%02X%02X%02X"' % b['c'], str(names.index(MATS[b['m']][0]) + 1), '1' if b['solid'] else '0']
            tail = [f'"{b["n"]}"' if b['n'] else 'false', f'"{b["g"]}"' if b['g'] else 'false', num(b['t'])]
            while tail and tail[-1] in ('false', '0'):
                tail.pop()
            out.append('\t\t\t{ ' + ', '.join(row + tail) + ' },')
        out.append('\t\t},')
    out += ['\t},', '}', '']
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(out).replace('-0,', '0,'))
    print('EXPORT_OK', {p.name: len(p.bits) for p in props})
