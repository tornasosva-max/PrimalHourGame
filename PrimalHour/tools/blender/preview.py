"""Preview renders of kit pieces (Workbench, vertex colours). Run after voxel_kit.py.
    preview(objs, path)   lays the objects out in a row/grid and renders a 3/4 view to path.
Moves the objects (their location does not matter for export: the kit manifest uses mesh-local
coordinates and the game places every MeshPart from the manifest).
"""
import bpy, mathutils, math


def _bounds(o):
    vs = o.data.vertices
    xs = [v.co.x for v in vs]
    ys = [v.co.y for v in vs]
    zs = [v.co.z for v in vs]
    return min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)


def preview(objs, path, cols=None, gap=3.0, res=(1600, 900), elev=0.55, only=None, group=None, az=0.0, zoom=1.0):
    """group: dict name -> slot key, so multi-piece props (Titan, Cake) stay assembled.
    az: camera turn around the layout in degrees (0 looks from Roblox +Z, 180 from -Z, the
    side most props face). zoom > 1 moves the camera closer."""
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.view_settings.view_transform = 'Standard'
    sh = scene.display.shading
    sh.light = 'STUDIO'
    sh.color_type = 'VERTEX'
    sh.show_shadows = False
    sh.show_cavity = True
    sh.cavity_type = 'WORLD'
    sh.background_type = 'VIEWPORT'
    sh.background_color = (0.66, 0.80, 0.92)
    scene.render.resolution_x, scene.render.resolution_y = res
    names = {o.name for o in objs}
    for o in scene.objects:
        if o.type == 'MESH':
            o.hide_render = o.name not in names
    # slots
    slots, order = {}, []
    for o in objs:
        key = (group or {}).get(o.name, o.name)
        if key not in slots:
            slots[key] = []
            order.append(key)
        slots[key].append(o)
    n = len(order)
    cols = cols or max(1, math.ceil(math.sqrt(n * 1.8)))
    widths = []
    for key in order:
        x0 = min(_bounds(o)[0] for o in slots[key]); x1 = max(_bounds(o)[1] for o in slots[key])
        y0 = min(_bounds(o)[2] for o in slots[key]); y1 = max(_bounds(o)[3] for o in slots[key])
        widths.append((x0, x1, y0, y1))
    cell = max(max(w[1] - w[0], w[3] - w[2]) for w in widths) + gap
    top = 0.0
    for i, key in enumerate(order):
        r, c = divmod(i, cols)
        x0, x1, y0, y1 = widths[i]
        for o in slots[key]:
            o.location = (c * cell - (x0 + x1) / 2, -r * cell - (y0 + y1) / 2, 0)
        top = max(top, max(_bounds(o)[5] for o in slots[key]))
    rows = math.ceil(n / cols)
    cx, cy = (cols - 1) * cell / 2, -(rows - 1) * cell / 2
    span = max(cols, rows * 1.3) * cell
    cam = bpy.data.objects.get("PH_PreviewCam")
    if cam is None:
        cam = bpy.data.objects.new("PH_PreviewCam", bpy.data.cameras.new("PH_PreviewCam"))
        scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.lens = 40
    dist = span * 1.05 / zoom
    a = math.radians(az)
    ox, oy = math.sin(a) * dist * 0.85, -math.cos(a) * dist * 0.85
    pos = mathutils.Vector((cx + ox, cy + oy, dist * elev + top * 0.5))
    target = mathutils.Vector((cx, cy, top * 0.25))
    cam.location = pos
    cam.rotation_euler = (target - pos).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path
