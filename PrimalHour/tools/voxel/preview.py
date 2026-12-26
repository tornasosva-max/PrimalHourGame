# pictures of the studded models: blender -b --factory-startup --python preview.py -- <size> <key[:view]> ...
# views: a front corner, b back corner, f front, i inside from the front (roof cut away), t from above
import bpy, math, os, pickle, sys
import numpy as np
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
argv = sys.argv[sys.argv.index('--') + 1:]
size, jobs = int(argv[0]), argv[1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items.keys() else 'BLENDER_EEVEE_NEXT'
sc.render.resolution_x, sc.render.resolution_y = int(size * 1.35), size
sc.eevee.taa_render_samples = 16
sc.view_settings.view_transform = 'Standard'
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (.5, .62, .78, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .8
img = bpy.data.images.load(os.path.join(HERE, 'out', 'stud_mul.png'))


def mat(glow=None):
    m = bpy.data.materials.new('m'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = .8
    if glow:
        c = tuple((int(glow[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)
        b.inputs['Base Color'].default_value = c; b.inputs['Emission Color'].default_value = c; b.inputs['Emission Strength'].default_value = 1.3; return m
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = img; a = nt.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Col'
    x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs['Factor'].default_value = 1
    nt.links.new(t.outputs['Color'], x.inputs['A']); nt.links.new(a.outputs['Color'], x.inputs['B']); nt.links.new(x.outputs['Result'], b.inputs['Base Color'])
    return m


def show(key, cut):
    items, rows = pickle.load(open(os.path.join(HERE, 'out', key + '.pkl'), 'rb')); lo, hi = np.full(3, 1e9), np.full(3, -1e9)
    for name, P, U, C, gl, mid in items:
        P = P + mid; keep = np.ones(len(P), bool) if cut is None else P[:, :, 1].mean(1) < cut
        P, U, C = P[keep], U[keep], C[keep]
        if not len(P): continue
        lo = np.minimum(lo, P.reshape(-1, 3).min(0)); hi = np.maximum(hi, P.reshape(-1, 3).max(0))
        V = P.reshape(-1, 3)[:, [0, 2, 1]] * (1, -1, 1); n = len(P)
        me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], np.arange(4 * n).reshape(n, 4).tolist())
        ul = me.uv_layers.new(name='UVMap'); ul.data.foreach_set('uv', U.reshape(-1, 2).ravel())
        ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); cc = np.repeat(np.concatenate([C ** 2.2, np.ones((n, 1))], 1), 4, 0); ca.data.foreach_set('color', cc.ravel())
        me.materials.append(mat(gl)); sc.collection.objects.link(bpy.data.objects.new(name, me))
    return lo, hi


for job in jobs:
    key, _, views = job.partition(':')
    for view in views or 'a':
        for o in list(sc.collection.objects): bpy.data.objects.remove(o)
        items, rows = pickle.load(open(os.path.join(HERE, 'out', key + '.pkl'), 'rb'))
        lo, hi = show(key, {'HallNest': 14.5, 'HallLab': 13.5, 'HallPlane': 19, 'HallCrystals': 23, 'HallTower': 10.5}.get(key, 9) if view == 'i' else None)
        g = bpy.data.meshes.new('g'); g.from_pydata([(-400, -400, -.02), (400, -400, -.02), (400, 400, -.02), (-400, 400, -.02)], [], [(0, 1, 2, 3)])
        gm = bpy.data.materials.new('g'); gm.use_nodes = True; gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.1, .38, .06, 1); g.materials.append(gm)
        sc.collection.objects.link(bpy.data.objects.new('g', g))
        s = bpy.data.lights.new('s', 'SUN'); s.energy, s.angle = 3.4, .03; so = bpy.data.objects.new('s', s); so.rotation_euler = (math.radians(48), 0, math.radians(-38)); sc.collection.objects.link(so)
        c = (lo + hi) / 2; box = float(np.linalg.norm(hi - lo)); d = {'a': (-.75, .5, -1), 'b': (.8, .5, 1), 'f': (0, .22, -1), 'i': (-.35, 1.1, -.8), 't': (0, 1, -.01)}[view]
        cam = bpy.data.cameras.new('c'); cam.lens = 60; cam.clip_end = 5000; co = bpy.data.objects.new('c', cam); D = Vector((d[0], -d[2], d[1])).normalized()
        m = Vector((c[0], -c[2], c[1])); co.location = m + D * box * 1.5; co.rotation_euler = (-D).to_track_quat('-Z', 'Y').to_euler(); sc.collection.objects.link(co); sc.camera = co
        sc.render.filepath = os.path.join(HERE, 'out', f'{key}_{view}.png'); bpy.ops.render.render(write_still=True)
print('PREVIEW_OK')
