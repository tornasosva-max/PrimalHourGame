"""Stepped (voxel) round shapes for the prop kits. Run after voxel_kit.py:
    exec(open(r"<repo>/PrimalHour/tools/blender/voxel_kit.py").read())
    exec(open(r"<repo>/PrimalHour/tools/blender/kit_shapes.py").read())
Everything is built from axis-aligned boxes in 1-stud rows, so curves read as stepped blocks
(blocks only, no smooth shapes - see RESTYLE_PLAN.md).
"""
import math, random


def _half(r, c):
    """Half-width of a circle of radius r at row centre c (rounded to 0.5 studs)."""
    v = r * r - c * c
    if v <= 0:
        return 0.0
    return max(0.5, round(math.sqrt(v) * 2) / 2)


def disc_y(s, cx, y0, cz, r, h, col, studs=True):
    """Flat round slab (axis Y) of radius r, from y0 to y0+h."""
    n = int(math.ceil(r))
    for k in range(-n, n):
        hw = _half(r, k + 0.5)
        if hw > 0:
            s.box(cx - hw, y0, cz + k, cx + hw, y0 + h, cz + k + 1, col, studs=studs)


def ring_y(s, cx, y0, cz, r_out, r_in, h, col, studs=True):
    """Flat ring (donut) of outer radius r_out and hole radius r_in."""
    n = int(math.ceil(r_out))
    for k in range(-n, n):
        c = k + 0.5
        ho = _half(r_out, c)
        if ho <= 0:
            continue
        hi = _half(r_in, c)
        if hi <= 0:
            s.box(cx - ho, y0, cz + k, cx + ho, y0 + h, cz + k + 1, col, studs=studs)
        elif ho > hi:
            s.box(cx - ho, y0, cz + k, cx - hi, y0 + h, cz + k + 1, col, studs=studs)
            s.box(cx + hi, y0, cz + k, cx + ho, y0 + h, cz + k + 1, col, studs=studs)


def disc_z(s, cx, cy, cz, r, t, col, studs=False):
    """Upright round plate facing +-Z (a lollipop, a cookie on its edge), centred on (cx, cy, cz)."""
    n = int(math.ceil(r))
    for k in range(-n, n):
        hw = _half(r, k + 0.5)
        if hw > 0:
            s.box(cx - hw, cy + k, cz - t / 2, cx + hw, cy + k + 1, cz + t / 2, col, studs=studs)


def disc_x(s, cx, cy, cz, r, t, col, studs=False):
    """Upright round plate facing +-X (wheels on the side of a toy), centred on (cx, cy, cz)."""
    n = int(math.ceil(r))
    for k in range(-n, n):
        hw = _half(r, k + 0.5)
        if hw > 0:
            s.box(cx - t / 2, cy + k, cz - hw, cx + t / 2, cy + k + 1, cz + hw, col, studs=studs)


def dome(s, cx, y0, cz, r, col, layers=None, studs=True, cols=None):
    """Stepped half-dome: stacked discs shrinking toward the top. cols: per-layer colours."""
    layers = layers or max(2, int(round(r)))
    lh = r / layers
    for i in range(layers):
        rr = r * math.sqrt(max(0.0, 1 - (i / layers) ** 2))
        c = cols[min(i, len(cols) - 1)] if cols else col
        disc_y(s, cx, y0 + i * lh, cz, max(0.6, rr), lh, c, studs=studs)
    return y0 + r


def cone_y(s, cx, y0, cz, r0, r1, h, col, steps=None, studs=True, cols=None):
    """Stepped cone/frustum from radius r0 at y0 to r1 at y0+h."""
    steps = steps or max(2, int(round(h)))
    sh = h / steps
    for i in range(steps):
        t = (i + 0.5) / steps
        rr = r0 + (r1 - r0) * t
        c = cols[i % len(cols)] if cols else col
        disc_y(s, cx, y0 + i * sh, cz, max(0.55, rr), sh, c, studs=studs)


def column_bands(s, cx, cz, w, y0, y1, cols, band=1.0, studs=False):
    """Square column with horizontal colour bands (candy canes, crayons, posts)."""
    y, k = y0, 0
    while y < y1 - 1e-4:
        yy = min(y1, y + band)
        s.box(cx - w / 2, y, cz - w / 2, cx + w / 2, yy, cz + w / 2, cols[k % len(cols)], studs=studs)
        y, k = yy, k + 1


def sprinkle_top(s, rng, cx, y, cz, r, cols, n=10, size=0.55):
    """Little sprinkle rods lying on a round top of radius r at height y."""
    for _ in range(n):
        a = rng.uniform(0, 2 * math.pi)
        d = r * math.sqrt(rng.random()) * 0.85
        x, z = cx + math.cos(a) * d, cz + math.sin(a) * d
        s.cbox(x, y + 0.09, z, size, 0.18, 0.2, cols[rng.randrange(len(cols))], ry=rng.uniform(0, 180), studs=False)


def drips(s, rng, cx, y, cz, r, col, n=8, lmax=1.6, w=0.6):
    """Icing / melt drips hanging over the edge of a round top (radius r) whose underside is at y."""
    for k in range(n):
        a = 2 * math.pi * (k + rng.uniform(-0.25, 0.25)) / n
        L = rng.uniform(0.5, lmax)
        x, z = cx + math.cos(a) * (r - w * 0.3), cz + math.sin(a) * (r - w * 0.3)
        s.cbox(x, y - L / 2 + 0.05, z, w, L, w, col, ry=-math.degrees(a), studs=False)
