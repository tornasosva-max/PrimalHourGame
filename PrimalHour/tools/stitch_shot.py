# Joins small Studio captures into one sharp picture (the Studio view is small, the loading screen is not).
# Every tile is taken from the same spot with a narrow lens (TF degrees high), turned by yaw, then pitch:
#   camera = CFrame.lookAt(pos, target) * Angles(0, yaw, 0) * Angles(pitch, 0, 0)
# py stitch_shot.py <out folder> <name> <picture fov> <tile fov> <yaw>,<pitch>,<file> ...
# writes <name>.png (1820 x 1024) and its two halves <name>_l.png / <name>_r.png (910 x 1024: Roblox keeps
# pictures up to 1024 pixels).
import math, os, sys
import numpy as np
from PIL import Image

out, name, F, TF = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4])
W, H, K = 1820, 1024, 2  # sampled twice as fine, then shrunk
w, h = W * K, H * K
t = math.tan(math.radians(F / 2))
xs = ((np.arange(w) + 0.5) / w * 2 - 1) * t * W / H
ys = (1 - (np.arange(h) + 0.5) / h * 2) * t
X, Y = np.meshgrid(xs.astype(np.float32), ys.astype(np.float32))
total = np.zeros((h, w, 3), np.float32)
weight = np.zeros((h, w), np.float32)
for arg in sys.argv[5:]:
    yaw, pitch, path = arg.split(",", 2)
    a, b = math.radians(float(yaw)), math.radians(float(pitch))
    im = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    ih, iw = im.shape[:2]
    # undo the yaw, then the pitch (the view direction is x, y, -1)
    x1 = X * math.cos(a) + math.sin(a)
    z1 = X * math.sin(a) - math.cos(a)
    y2 = Y * math.cos(b) + z1 * math.sin(b)
    z2 = -Y * math.sin(b) + z1 * math.cos(b)
    tt = math.tan(math.radians(TF / 2))
    front = z2 < -0.05
    d = np.where(front, -z2, 1)
    u = (x1 / d / (tt * iw / ih) + 1) / 2 * iw - 0.5
    v = (1 - y2 / d / tt) / 2 * ih - 0.5
    ok = front & (u >= 1) & (u <= iw - 3) & (v >= 1) & (v <= ih - 3)
    edge = np.minimum(np.minimum(u, iw - 1 - u), np.minimum(v, ih - 1 - v))
    wt = np.where(ok, np.clip(edge / 24, 0.001, 1), 0).astype(np.float32)
    u0, v0 = np.clip(np.floor(u), 0, iw - 2).astype(int), np.clip(np.floor(v), 0, ih - 2).astype(int)
    fu, fv = np.clip(u - u0, 0, 1)[..., None], np.clip(v - v0, 0, 1)[..., None]
    s = (im[v0, u0] * (1 - fu) + im[v0, u0 + 1] * fu) * (1 - fv) + (im[v0 + 1, u0] * (1 - fu) + im[v0 + 1, u0 + 1] * fu) * fv
    total += s * wt[..., None]
    weight += wt
print("empty:", round(float((weight == 0).mean()) * 100, 2), "%")
pic = Image.fromarray(np.clip(total / np.maximum(weight, 1e-6)[..., None], 0, 255).astype(np.uint8)).resize((W, H), Image.LANCZOS)
os.makedirs(out, exist_ok=True)
pic.save(os.path.join(out, name + ".png"))
pic.crop((0, 0, W // 2, H)).save(os.path.join(out, name + "_l.png"))
pic.crop((W // 2, 0, W, H)).save(os.path.join(out, name + "_r.png"))
