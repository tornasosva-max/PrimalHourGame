"""Voxel kit for PRIMAL HOUR's blocky restyle (see PrimalHour/RESTYLE_PLAN.md).

Run inside Blender (Blender MCP or the Text editor):
    exec(open(r"<repo>/PrimalHour/tools/blender/voxel_kit.py").read())

A Shape is a list of boxes in ROBLOX space: 1 unit = 1 stud, +Y up, -Z forward.
build_object() turns it into one mesh object with:
  * flat-shaded faces, vertex colours (tops a touch lighter, sides/bottoms darker),
  * hidden faces culled (faces buried inside another box),
  * real classic studs (small hexagonal bumps) on every exposed top face,
so that one MeshPart per prop carries all its colours and studs.
In Roblox, set every kit MeshPart's Color to white (vertex colours are multiplied by it).
Export with export_glb(); glTF +Y-up output = Roblox axes, 1 m = 1 stud.
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

STUD_R = 0.27      # stud radius (studs are 1 stud apart, like classic Roblox)
STUD_H = 0.11
STUD_SIDES = 6
TOP_F, SIDE_F, BOTTOM_F = 1.05, 0.93, 0.72


def rgb(r, g, b):
    return (r / 255.0, g / 255.0, b / 255.0)


def shade(c, f):
    return tuple(max(0.0, min(1.0, v * f)) for v in c)


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def _rot(rx=0.0, ry=0.0, rz=0.0):
    """Rotation in Roblox axes, degrees, applied X then Y then Z (like CFrame.Angles)."""
    return (Matrix.Rotation(math.radians(rz), 3, 'Z') @ Matrix.Rotation(math.radians(ry), 3, 'Y')
            @ Matrix.Rotation(math.radians(rx), 3, 'X'))


class Box:
    __slots__ = ("c", "h", "R", "Rt", "col", "studs", "name", "r2")

    def __init__(self, center, size, col, rot=None, studs=True):
        self.c = Vector(center)
        self.h = Vector((size[0] / 2, size[1] / 2, size[2] / 2))
        self.R = rot if rot is not None else Matrix.Identity(3)
        self.Rt = self.R.transposed()
        self.col = col
        self.studs = studs
        self.r2 = (self.h.length + 0.05) ** 2

    def contains(self, p, eps=1e-3):
        d = p - self.c
        if d.length_squared > self.r2:
            return False
        q = self.Rt @ d
        return abs(q.x) < self.h.x + eps and abs(q.y) < self.h.y + eps and abs(q.z) < self.h.z + eps

    def contains_strict(self, p, eps=1e-3):
        q = self.Rt @ (Vector(p) - self.c)
        return abs(q.x) < self.h.x - eps and abs(q.y) < self.h.y - eps and abs(q.z) < self.h.z - eps


class Shape:
    def __init__(self, name):
        self.name = name
        self.boxes = []

    # min/max corners (axis aligned)
    def box(self, x0, y0, z0, x1, y1, z1, col, studs=True):
        self.boxes.append(Box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), col, None, studs))
        return self

    # centre + size, optional rotation (degrees, Roblox axes)
    def cbox(self, cx, cy, cz, sx, sy, sz, col, rx=0.0, ry=0.0, rz=0.0, studs=True):
        rot = _rot(rx, ry, rz) if (rx or ry or rz) else None
        self.boxes.append(Box((cx, cy, cz), (sx, sy, sz), col, rot, studs))
        return self

    def extend(self, other, offset=(0, 0, 0), ry=0.0):
        """Copy another shape's boxes in, moved by offset and turned ry degrees around Y."""
        R = _rot(0, ry, 0)
        off = Vector(offset)
        for b in other.boxes:
            nb = Box(R @ b.c + off, (b.h.x * 2, b.h.y * 2, b.h.z * 2), b.col, R @ b.R, b.studs)
            self.boxes.append(nb)
        return self


# ---------------------------------------------------------------------------------------------
# Mesh building

# Roblox (x, y, z) -> Blender (x, -z, y); glTF export (+Y up) maps it back to Roblox axes.
def _to_bl(v):
    return Vector((v.x, -v.z, v.y))


_FACES = [  # (normal axis index, sign, the four corner sign patterns, counter-clockwise seen from outside)
    ((1, 0, 0), [(1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)]),
    ((-1, 0, 0), [(-1, -1, 1), (-1, 1, 1), (-1, 1, -1), (-1, -1, -1)]),
    ((0, 1, 0), [(-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)]),
    ((0, -1, 0), [(-1, -1, 1), (-1, -1, -1), (1, -1, -1), (1, -1, 1)]),
    ((0, 0, 1), [(1, -1, 1), (1, 1, 1), (-1, 1, 1), (-1, -1, 1)]),
    ((0, 0, -1), [(-1, -1, -1), (-1, 1, -1), (1, 1, -1), (1, -1, -1)]),
]


def _face_hidden(boxes, me, pts, normal):
    # hidden if every corner and the centre (nudged outward) sits inside some other box
    nudge = normal * 0.02
    centre = sum(pts, Vector()) / 4
    for p in pts + [centre]:
        q = p + nudge + (centre - p) * 0.02
        if not any(o is not me and o.contains(q) for o in boxes):
            return False
    return True


def build_object(shape, collection=None, location=(0, 0, 0), studs=True):
    bm = bmesh.new()
    # FLOAT colours are exported to glTF untouched. Roblox shows vertex colours as plain display
    # (sRGB) values multiplied by MeshPart.Color, so we store the sRGB value we want to see and the
    # game sets MeshPart.Color to white. (Byte colours get linearised on export -> far too dark.)
    col_layer = bm.loops.layers.float_color.new("Col")
    tris = 0

    def add_face(pts_rb, color):
        nonlocal tris
        verts = [bm.verts.new(_to_bl(p)) for p in pts_rb]
        f = bm.faces.new(verts)
        for loop in f.loops:
            loop[col_layer] = (color[0], color[1], color[2], 1.0)
        tris += len(pts_rb) - 2
        return f

    boxes = shape.boxes
    stud_seen = set()
    for b in boxes:
        for normal_t, corners in _FACES:
            n_local = Vector(normal_t)
            n = b.R @ n_local
            pts = [b.c + b.R @ Vector((sx * b.h.x, sy * b.h.y, sz * b.h.z)) for sx, sy, sz in corners]
            if _face_hidden(boxes, b, pts, n):
                continue
            f = TOP_F if n.y > 0.7 else (BOTTOM_F if n.y < -0.7 else SIDE_F)
            add_face(pts, shade(b.col, f))
        # studs on an exposed, upward-facing top face
        if studs and b.studs:
            up = b.R @ Vector((0, 1, 0))
            if up.y > 0.95:
                sx, sz = b.h.x * 2, b.h.z * 2
                nx, nz = int(round(sx)), int(round(sz))
                if nx >= 1 and nz >= 1 and abs(sx - nx) < 0.3 and abs(sz - nz) < 0.3:
                    stud_col = shade(b.col, TOP_F * 1.04)
                    for ix in range(nx):
                        for iz in range(nz):
                            lp = Vector((-b.h.x + (ix + 0.5) * sx / nx, b.h.y, -b.h.z + (iz + 0.5) * sz / nz))
                            wp = b.c + b.R @ lp
                            probe = wp + Vector((0, STUD_H * 0.5, 0))
                            key = (round(wp.x * 4), round(wp.y * 4), round(wp.z * 4))
                            if key in stud_seen or any(o is not b and o.contains(probe) for o in boxes):
                                continue
                            stud_seen.add(key)
                            # hexagonal stud
                            ring_lo, ring_hi = [], []
                            for k in range(STUD_SIDES):
                                a = 2 * math.pi * k / STUD_SIDES + math.pi / STUD_SIDES
                                d = b.R @ Vector((math.cos(a) * STUD_R, 0, math.sin(a) * STUD_R))
                                ring_lo.append(wp + d)
                                ring_hi.append(wp + d + Vector((0, STUD_H, 0)))
                            for k in range(STUD_SIDES):
                                k2 = (k + 1) % STUD_SIDES
                                add_face([ring_lo[k], ring_hi[k], ring_hi[k2], ring_lo[k2]], shade(stud_col, SIDE_F))
                            add_face(list(reversed(ring_hi)), stud_col)
    bm.normal_update()
    me = bpy.data.meshes.new(shape.name)
    bm.to_mesh(me)
    bm.free()
    me.color_attributes.active_color_name = "Col"
    for p in me.polygons:
        p.use_smooth = False
    me.materials.append(vc_material())
    obj = bpy.data.objects.new(shape.name, me)
    obj.location = _to_bl(Vector(location))
    (collection or bpy.context.scene.collection).objects.link(obj)
    return obj, tris


def vc_material():
    mat = bpy.data.materials.get("PH_VertexColor")
    if mat:
        return mat
    mat = bpy.data.materials.new("PH_VertexColor")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    return mat


def get_collection(name, clear=True):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(col)
    elif clear:
        for o in list(col.objects):
            me = o.data
            bpy.data.objects.remove(o, do_unlink=True)
            if me and me.users == 0:
                bpy.data.meshes.remove(me)
    return col


def kit_manifest(objs, path):
    """Per mesh: bounding-box centre and size in Roblox axes, relative to the object's origin.
    Roblox imports a MeshPart centred on its bounding box, so the game sets
    PivotOffset = CFrame.new(-centre) (props) or CFrame = CFrame.new(centre) (dino pieces)."""
    import json
    out = {}
    for o in objs:
        vs = o.data.vertices
        xs = [v.co.x for v in vs]
        ys = [v.co.z for v in vs]       # Blender z -> Roblox y
        zs = [-v.co.y for v in vs]      # Blender -y -> Roblox z
        lo = (min(xs), min(ys), min(zs))
        hi = (max(xs), max(ys), max(zs))
        out[o.name] = {
            "centre": [round((lo[i] + hi[i]) / 2, 4) for i in range(3)],
            "size": [round(hi[i] - lo[i], 4) for i in range(3)],
            "tris": sum(len(p.vertices) - 2 for p in o.data.polygons),
        }
    with open(path, "w") as f:
        json.dump(out, f, indent=1)
    return out


def export_glb(objects, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True,
                              export_apply=True, export_vertex_color='ACTIVE', export_materials='EXPORT')
    return path
