"""PRIMAL HOUR - sun / moon / Blood Moon sky textures (v148).

These go in the Sky's own sun and moon slots (Sky.SunTextureId / MoonTextureId), which the engine draws
behind everything, so hills, buildings, clouds and characters cover exactly the part of the disc they are
in front of. The engine ADDS sky textures onto the sky colour (black = nothing), so they are drawn as
light on black, with alpha = brightness as well.

    py PrimalHour/tools/sky_textures.py [out_dir]

Output: sun.png, moon.png, bloodmoon.png (512 x 512, default PrimalHour/assets/sky).
Disc size as a share of the texture width (SkyBodies uses these to set the angular size):
    sun 0.36, moon 0.62
"""

import math
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "assets", "sky")
os.makedirs(OUT, exist_ok=True)

N = 512
SS = 2  # supersampling for clean edges


def grid(n):
    c = (np.arange(n) + 0.5) / n * 2 - 1
    u, v = np.meshgrid(c, c)  # v down
    return u, v


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def save(name, rgb):
    """rgb: float array (n, n, 3) in 0..1 of LIGHT. Downsample, alpha = brightest channel."""
    rgb = np.clip(rgb, 0, 1)
    n = rgb.shape[0] // SS
    rgb = rgb.reshape(n, SS, n, SS, 3).mean(axis=(1, 3))
    a = rgb.max(axis=2, keepdims=True)
    out = np.concatenate([rgb, a], axis=2)
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, name))
    print("wrote", name)


def col(r, g, b):
    return np.array([r, g, b], dtype=np.float64) / 255


# ---------------------------------------------------------------------------------------------- SUN
def sun():
    n = N * SS
    u, v = grid(n)
    r = np.hypot(u, v)
    ang = np.arctan2(v, u)
    RD = 0.36  # disc radius

    img = np.zeros((n, n, 3))
    # soft warm glow all round
    glow = np.exp(-((r / 0.55) ** 2)) * (1 - smooth(0.8, 1.0, r))
    img += glow[..., None] * col(255, 170, 70) * 0.55

    # 12 chunky rounded cartoon rays, long and short in turn
    rays = np.zeros_like(r)
    for k in range(12):
        a0 = k * math.tau / 12
        d = np.angle(np.exp(1j * (ang - a0)))  # angle to the ray's centre line
        long = k % 2 == 0
        r1 = 0.46 if long else 0.44
        r2 = 0.86 if long else 0.70
        half = (0.085 if long else 0.07)  # half width (in units of r) near the root, tapering
        t = np.clip((r - r1) / (r2 - r1), 0, 1)
        width = half * (1 - 0.45 * t) / np.maximum(r, 0.05)
        across = smooth(width, width * 0.6, np.abs(d))
        along = smooth(r1 - 0.02, r1 + 0.02, r) * (1 - smooth(r2 - 0.05, r2, r))
        rays = np.maximum(rays, across * along * (1 - 0.35 * t))
    img = img * (1 - rays[..., None] * 0.5) + rays[..., None] * col(255, 205, 95) * 0.95

    # the disc: hot near-white middle, warm gold edge, a slightly darker "ink" rim for a cartoon edge
    disc = 1 - smooth(RD - 0.006, RD + 0.006, r)
    core = col(255, 246, 205) * (1 - smooth(0, RD, r))[..., None] + col(255, 196, 80) * smooth(0, RD, r)[..., None]
    rim = smooth(RD - 0.05, RD - 0.025, r) * (1 - smooth(RD - 0.006, RD, r))
    discCol = core * (1 - 0.45 * rim[..., None])
    # shine
    sh = 1 - smooth(0.05, 0.09, np.hypot(u + 0.12, v + 0.13))
    discCol = discCol + sh[..., None] * 0.35
    img = img * (1 - disc[..., None]) + discCol * disc[..., None]
    save("sun.png", img)


# --------------------------------------------------------------------------------------------- MOON
CRATERS = [(-0.24, -0.2, 0.15), (0.22, -0.3, 0.1), (0.12, 0.2, 0.17), (-0.3, 0.3, 0.08), (0.36, 0.02, 0.07), (-0.06, -0.44, 0.06)]


def moon(name, base, edge, crater, lip, glowCol, glowAmt, corona=False):
    n = N * SS
    u, v = grid(n)
    r = np.hypot(u, v)
    RD = 0.62

    img = np.zeros((n, n, 3))
    halo = np.exp(-(((r - RD) / 0.16) ** 2)) * (r > RD) + (r <= RD)
    glow = halo * (1 - smooth(0.85, 1.0, r))
    img += glow[..., None] * glowCol * glowAmt

    if corona:
        ring = np.exp(-(((r - 0.8) / 0.025) ** 2)) * (1 - smooth(0.9, 1.0, r))
        # broken into soft arcs so it reads as a corona, not a plain circle
        ang = np.arctan2(v, u)
        ring *= 0.55 + 0.45 * np.cos(ang * 5) ** 2
        img += ring[..., None] * glowCol * 0.9

    # disc with soft shading (lit from the upper left)
    t = np.clip((u * 0.6 + v * 0.8) / RD * 0.5 + 0.5, 0, 1)
    discCol = base[None, None, :] * (1 - t[..., None]) + edge[None, None, :] * t[..., None]
    for cx, cy, cr in CRATERS:
        d = np.hypot(u - cx, v - cy)
        inside = 1 - smooth(cr - 0.012, cr + 0.004, d)
        discCol = discCol * (1 - inside[..., None]) + crater * inside[..., None]
        # lit lower-right lip
        dl = np.hypot(u - cx - cr * 0.18, v - cy - cr * 0.2)
        lipm = inside * smooth(cr * 0.55, cr * 0.85, dl) * (u - cx + v - cy > 0)
        discCol = discCol * (1 - 0.6 * lipm[..., None]) + lip * 0.6 * lipm[..., None]
    rim = smooth(RD - 0.045, RD - 0.02, r)
    discCol = discCol * (1 - 0.45 * rim[..., None])
    sh = 1 - smooth(0.05, 0.085, np.hypot(u + 0.3, v + 0.34))
    discCol = discCol + sh[..., None] * 0.22
    disc = 1 - smooth(RD - 0.006, RD + 0.006, r)
    img = img * (1 - disc[..., None]) + discCol * disc[..., None]
    save(name, img)


if __name__ == "__main__":
    sun()
    moon("moon.png", col(236, 242, 255), col(150, 166, 214), col(168, 180, 222), col(240, 246, 255), col(140, 170, 255), 0.32)
    moon("bloodmoon.png", col(255, 108, 80), col(150, 22, 18), col(150, 30, 22), col(255, 150, 120), col(255, 50, 30), 0.5, corona=True)
