"""Render each group of objects on its own and tile the renders into one contact sheet PNG.
Run after preview.py:  contact_sheet(groups, path, cols=3, tile=(480, 360), az=140, elev=0.3)
groups: list of (label, [objects]).  Uses numpy (bundled with Blender) to tile the images."""
import os
import bpy
import numpy as np


def contact_sheet(groups, path, cols=3, tile=(480, 360), az=140, elev=0.3, zoom=1.0):
    tmp = os.path.join(os.path.dirname(path), "_tiles")
    os.makedirs(tmp, exist_ok=True)
    tw, th = tile
    rows = (len(groups) + cols - 1) // cols
    sheet = np.ones((rows * th, cols * tw, 4), dtype=np.float32)
    for i, (label, objs) in enumerate(groups):
        p = os.path.join(tmp, f"t{i}.png")
        grp = {o.name: label for o in objs}
        preview(objs, p, cols=1, group=grp, az=az, elev=elev, res=tile, zoom=zoom)
        img = bpy.data.images.load(p, check_existing=False)
        px = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)
        bpy.data.images.remove(img)
        r, c = i // cols, i % cols
        # numpy rows go bottom-up like Blender's pixel buffer: row 0 of the sheet is the bottom
        y0 = (rows - 1 - r) * th
        sheet[y0:y0 + th, c * tw:(c + 1) * tw] = px[:th, :tw]
    out = bpy.data.images.new("contact_sheet", width=cols * tw, height=rows * th, alpha=True)
    out.pixels[:] = sheet.ravel()
    out.filepath_raw = path
    out.file_format = 'PNG'
    out.save()
    bpy.data.images.remove(out)
    return path
