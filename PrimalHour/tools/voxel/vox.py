# vox (v181): turns the plain blocks of the survival buildings and props into studded brick models, in the way of the
# skill lihfolk-stud-voxel (scripts/bld.py + brick_rig.py): a grid of bricks with patterns (planks, stone, shingles, logs),
# real windows, hand-made extras per building (extras.py), greedy meshes with vertex colours x the square stud texture.
#   build.ps1 extract                reads workspace.VoxSource out of places/Survival.rbxlx -> out/source.json
#   build.ps1 make [names] / kit     models (+ pictures with "render"), and the kits in exports/ + RunSkinData.luau
import json, math, os, sys, zlib
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..')
SKILL = os.path.join(ROOT, '..', '.claude', 'skills', 'lihfolk-stud-voxel')
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(SKILL, 'scripts'))
from brick_rig import _quads
import brick_rig
MAX_TRIS = 9000


def hx(h): return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
def col(c): return hx(c) if isinstance(c, str) else np.asarray(c, float)


class Vox:
    """a grid of bricks (b studs) in the space of the model: x right, y up, front = -z"""
    def __init__(self, b, lo, hi):
        self.b = b
        self.lo = np.floor(np.asarray(lo, float) / b - 3).astype(int)
        self.n = np.ceil(np.asarray(hi, float) / b + 3).astype(int) - self.lo
        self.kind = np.zeros(self.n, np.int8); self.c = np.zeros((*self.n, 3), np.float32)
        self.glow = {}

    def _sl(self, lo, hi):
        a = np.maximum(np.ceil(np.asarray(lo, float) / self.b - .5 - 1e-6).astype(int) - self.lo, 0)
        z = np.minimum(np.ceil(np.asarray(hi, float) / self.b - .5 - 1e-6).astype(int) - self.lo, self.n)
        return tuple(slice(p, max(p, q)) for p, q in zip(a, z))

    def centres(self, s): return [(np.arange(q.start, q.stop) + self.lo[k] + .5) * self.b for k, q in enumerate(s)]
    def cells(self, s): return np.meshgrid(*[np.arange(q.start, q.stop) + self.lo[k] for k, q in enumerate(s)], indexing='ij')

    def k_of(self, k, c):
        if k == 1: return 1
        key = '%02X%02X%02X' % tuple((col(c) * 255).round().astype(int))
        for i, v in self.glow.items():
            if v == key: return i
        self.glow[len(self.glow) + 2] = key
        return len(self.glow) + 1

    # one shape: 'B' box, 'C' cylinder along x, 'S' ball. r = 3x3 rotation, rows = world axes
    def shape(self, sh, size, pos, r, c, pat='', k=1, only=None):
        size, pos, r = np.asarray(size, float), np.asarray(pos, float), np.asarray(r, float).reshape(3, 3)
        flat = np.abs(np.abs(r).max(0) - 1).max() < .02
        h = np.maximum(size / 2, self.b * (.5 if flat else .62))
        ext = np.abs(r) @ h
        s = self._sl(pos - ext - self.b, pos + ext + self.b)
        X, Y, Z = np.meshgrid(*self.centres(s), indexing='ij')
        d = np.stack([X - pos[0], Y - pos[1], Z - pos[2]], -1) @ r + 1e-5
        if sh == 'B': m = (np.abs(d) <= h).all(-1)
        elif sh == 'C': m = (np.abs(d[..., 0]) <= h[0]) & ((d[..., 1] / h[1]) ** 2 + (d[..., 2] / h[2]) ** 2 <= 1.02)
        else: m = ((d / h) ** 2).sum(-1) <= 1.03
        if only is not None: m &= only(X, Y, Z)
        if not m.any() and k == 1:
            return
        self.paint(s, m, c, pat, k, r, size)

    def box(self, x0, y0, z0, x1, y1, z1, c, pat='', k=1):
        s = self._sl((x0, y0, z0), (x1, y1, z1))
        m = np.ones([q.stop - q.start for q in s], bool)
        self.paint(s, m, c, pat, k, np.eye(3), np.array((x1 - x0, y1 - y0, z1 - z0), float))

    def cut(self, x0, y0, z0, x1, y1, z1): self.kind[self._sl((x0, y0, z0), (x1, y1, z1))] = 0

    def fn(self, lo, hi, f, c, pat='', k=1):
        """any mask: f(x, y, z) -> bool (studs); c = colour or fn(x, y, z) -> (..., 3)"""
        s = self._sl(lo, hi); X, Y, Z = np.meshgrid(*self.centres(s), indexing='ij')
        m = f(X, Y, Z)
        if callable(c):
            self.kind[s][m] = self.k_of(k, '000000'); self.c[s][m] = c(X, Y, Z)[m]
        else: self.paint(s, m, c, pat, k, np.eye(3), np.array(hi, float) - np.array(lo, float))

    def blob(self, x, y, z, rx, ry, rz, c, seed=0, lumpy=.2):
        def f(X, Y, Z):
            n = np.sin(X * 1.7 / rx * 2 + seed) * np.sin(Y * 1.5 / ry * 2 + 2 * seed) * np.sin(Z * 1.6 / rz * 2 + 3 * seed)
            return ((X - x) / rx) ** 2 + ((Y - y) / ry) ** 2 + ((Z - z) / rz) ** 2 < 1 + lumpy * n
        c = col(c)
        def shade(X, Y, Z):
            t = np.clip((Y - y) / ry, -1, 1)
            q = np.where(t > .45, 1.14, np.where(t < -.25, .8, 1.0))
            return np.clip(c * q[..., None], 0, 1)
        self.fn((x - rx * 1.2, y - ry * 1.2, z - rz * 1.2), (x + rx * 1.2, y + ry * 1.2, z + rz * 1.2), f, shade)

    def paint(self, s, m, c, pat, k, r, size):
        """colour by the job of the material (whole bricks, few tones, so faces still merge)"""
        self.kind[s][m] = self.k_of(k, c)
        base = np.broadcast_to(col(c), (*m.shape, 3))
        mul = np.ones(m.shape)
        if pat and k == 1:
            I, J, K = self.cells(s)
            ax = np.abs(np.asarray(r)).argmax(0)          # world axis of every own axis
            thin = ax[int(np.argmin(size))]; long = ax[int(np.argmax(size))]
            q = max(1, round(1 / self.b))                 # bricks per stud
            G = (I, J, K)
            if pat == 'plank':
                run = 1 if thin != 1 else (0 if long == 2 else 2)     # boards lie on top of each other / next to each other
                w = 3 if q > 1 else 2
                row = G[run] // w
                mul = np.where(G[run] % w == 0, .8, 1 + .05 * ((row * 7 + 3) % 3 - 1))
            elif pat == 'log':
                o = [a for a in (0, 1, 2) if a != long]
                ring = G[long] % (6 * q) == 0
                mul = np.where((G[o[0]] + G[o[1]]) % 4 == 0, .86, 1.0) * np.where(ring, .84, 1)
            elif pat in ('stone', 'brick'):
                h, w = (2, 4) if pat == 'stone' else (1, 3)
                row = J // h; along = (I + K) if thin == 1 or size.min() > 3 else (K if thin == 0 else I)
                if thin == 1: row = K // h; along = I
                bl = (along + (row % 2) * (w // 2)) // w
                hsh = (bl * 73 + row * 151 + 19) % 11
                mul = np.where(hsh < 2, .86, np.where(hsh > 8, 1.09, np.where(hsh == 5, .93, 1)))
            elif pat == 'tile':
                mul = np.where(((I // 4) + (K // 4)) % 2 == 0, 1.0, .92)
            elif pat == 'shingle':
                row = J // 2 if q > 1 else J
                mul = np.where(row % 2 == 0, .84, 1) * np.where((I + K + (row % 2) * 2) % 5 == 0, .9, 1)
            elif pat == 'panel':
                a = G[2] if thin == 0 else G[0]
                e = G[1] if thin != 1 else G[2]
                mul = np.where((a % 10 == 0) | (e % 8 == 0), .86, 1)
            elif pat == 'rust':
                n = np.sin(I * .61 + J * .4) + np.sin(J * .83 - K * .5) + np.sin(K * .57 + I * .3)
                mul = np.where(n > 1.1, .78, np.where(n < -1.2, 1.12, 1))
            elif pat == 'grass':
                hsh = ((I // 2) * 13 + (J // 2) * 29 + (K // 2) * 7) % 7
                mul = np.where(hsh == 0, 1.16, np.where(hsh == 3, .84, 1))
        self.c[s][m] = np.clip(base * mul[..., None], 0, 1)[m]

    # a window in the wall. at = 4x4 (looking out along -z), w x h, frame colour. Pane set back, frame, cross, sill, shutters
    def window(self, pos, r, w, h, d, frame, glass='4A6470', lit=False, shutter=None, cross=True, sill=None):
        b, r, pos = self.b, np.asarray(r, float), np.asarray(pos, float)
        def bx(x0, y0, z0, x1, y1, z1, c, pat='', k=1):
            ce = pos + r @ np.array(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
            self.shape('B', (x1 - x0, y1 - y0, z1 - z0), ce, r, c, pat, k)
        e = d / 2                                          # (half the wall)
        for s in (-1, 1):                                  # outside and inside alike
            z0, z1 = (-e - b, -e + b * .2) if s < 0 else (e - b * .2, e + b)
            for q in (-1, 1): bx(min(q * w / 2, q * (w / 2 + b)), -h / 2 - b, z0, max(q * w / 2, q * (w / 2 + b)), h / 2 + b, z1, frame)
            bx(-w / 2 - b, h / 2, z0, w / 2 + b, h / 2 + b, z1, frame)
        bx(-w / 2, -h / 2, -e, w / 2, h / 2, e, 'FFCF7A' if lit else glass, k=2 if lit else 1)
        if not lit:                                        # a bright streak over the glass
            st = np.clip(col(glass) * 1.5 + .08, 0, 1)
            for i in range(int(h / b)):
                x = -w * .32 + i * b * .7
                if x + b * 2 < w / 2: bx(x, -h / 2 + i * b, -e, x + b * 1.6, -h / 2 + (i + 1) * b, e, st)
        if cross:
            bx(-b / 2, -h / 2, -e - b * .2, b / 2, h / 2, e + b * .2, frame); bx(-w / 2, -b / 2, -e - b * .2, w / 2, b / 2, e + b * .2, frame)
        bx(-w / 2 - 2 * b, -h / 2 - b, -e - 2 * b, w / 2 + 2 * b, -h / 2, e + b, sill if sill is not None else frame)
        if shutter is not None:
            for q in (-1, 1): bx(min(q * (w / 2 + b), q * (w / 2 + b + w * .36)), -h / 2, -e - b, max(q * (w / 2 + b), q * (w / 2 + b + w * .36)), h / 2, -e, shutter, 'plank')

    # finished: soft light from above, bright edges on top, dark undersides
    def finish(self):
        on = self.kind == 1
        up = np.zeros_like(on); up[:, :-1] = on[:, 1:] | (self.kind[:, 1:] > 0)
        top = on & ~up
        self.c[top] = np.clip(self.c[top] * 1.1 + .015, 0, 1)
        dn = np.zeros_like(on); dn[:, 1:] = self.kind[:, :-1] > 0
        self.c[on & ~dn & up] *= .88


PAT = {'WoodPlanks': 'plank', 'Wood': 'log', 'Slate': 'stone', 'Rock': 'stone', 'Cobblestone': 'stone', 'Brick': 'brick', 'Concrete': 'panel',
       'CorrodedMetal': 'rust', 'RoofShingles': 'shingle', 'Grass': 'grass', 'LeafyGrass': 'grass', 'DiamondPlate': 'panel', 'Metal': ''}


def meshes(v, stud):
    """[(suffix, P(n,4,3) roblox studs, UV, colours)] split into pieces"""
    brick_rig.S, brick_rig.UVD = v.b, stud / v.b
    solid = v.kind > 0
    q = np.round(v.c * 31).astype(int)                     # few colours: faces merge
    code = (v.kind.astype(np.int64) << 15) | (q[..., 0] << 10) | (q[..., 1] << 5) | q[..., 2]
    code[v.kind > 1] &= ~0x7fff
    u, cid = np.unique(np.where(solid, code, -1), return_inverse=True); cid = cid.reshape(v.kind.shape)
    uc = np.stack([(u >> 10) & 31, (u >> 5) & 31, u & 31], 1) / 31.0
    out = []
    for kk in np.unique(v.kind[solid]):
        P, U, K = _quads(solid, np.where(v.kind == kk, cid, -1), v.lo.astype(float))
        if not len(P): continue
        P = P[..., [0, 2, 1]]                              # blender (x, z, y) -> roblox (x, y, z); winding is turned below
        def split(P, U, C, name, depth=0):
            if 2 * len(P) > MAX_TRIS:
                cen = P.mean(1); ax = int(np.argmax(np.ptp(cen, 0))); o = np.argsort(cen[:, ax], kind='stable'); h = len(o) // 2
                split(P[o[:h]], U[o[:h]], C[o[:h]], name, depth + 1); split(P[o[h:]], U[o[h:]], C[o[h:]], name, depth + 1); return
            out.append((None if kk == 1 else v.glow[int(kk)], P, U, C))
        split(P, U, uc[np.maximum(K, 0)] if kk == 1 else np.ones((len(K), 3)), '')
    return out

# ---- reading the blocks out of the place file ----------------------------------------------------------------------------
MATS = {256: 'Plastic', 272: 'SmoothPlastic', 288: 'Neon', 512: 'Wood', 528: 'WoodPlanks', 784: 'Marble', 788: 'Basalt', 800: 'Slate', 804: 'CrackedLava', 816: 'Concrete',
        820: 'Limestone', 832: 'Granite', 836: 'Pavement', 848: 'Brick', 864: 'Pebble', 880: 'Cobblestone', 896: 'Rock', 912: 'Sandstone', 1040: 'CorrodedMetal',
        1056: 'DiamondPlate', 1072: 'Foil', 1088: 'Metal', 1280: 'Grass', 1284: 'LeafyGrass', 1312: 'Fabric', 1568: 'Glass', 2309: 'Leather', 2311: 'Rubber', 2308: 'RoofShingles', 1296: 'Sand', 2305: 'Carpet'}


def extract(place):
    import xml.etree.ElementTree as ET
    root = ET.parse(place).getroot()
    def name(it): return it.find("Properties/string[@name='Name']").text or ''
    src = None
    for ws in root.findall('Item'):
        if ws.get('class') == 'Workspace':
            for it in ws.findall('Item'):
                if name(it) == 'VoxSource': src = it
    assert src is not None, 'no VoxSource in the file'
    data = {}
    def part(it):
        P = it.find('Properties'); g = lambda t, n: P.find(f"{t}[@name='{n}']")
        cf = {e.tag: float(e.text) for e in g('CoordinateFrame', 'CFrame')}; sz = [float(e.text) for e in g('Vector3', 'size')]
        cu = g('Color3uint8', 'Color3uint8'); rgb = int(cu.text) & 0xffffff
        sh = g('token', 'shape'); kids = [c.get('class') for c in it.findall('Item')]
        mat = MATS.get(int(g('token', 'Material').text), 'Plastic')
        shape = {'0': 'S', '1': 'B', '2': 'C'}.get(sh.text if sh is not None else '1', 'B')
        if 'SpecialMesh' in kids: shape = 'S'
        nm = name(it); tr = float(g('float', 'Transparency').text)
        plain = nm in ('Block', 'Trim') and it.get('class') == 'Part' and tr <= 0 and mat != 'Neon' and not any(k in ('SurfaceGui', 'PointLight', 'SpotLight', 'ParticleEmitter') for k in kids)
        return dict(n=nm, sh=shape, s=sz, p=[cf['X'], cf['Y'], cf['Z']], r=[cf[f'R{i}{j}'] for i in range(3) for j in range(3)], c='%06X' % rgb, m=mat, t=tr, skin=plain,
                    solid=g('bool', 'CanCollide').text == 'true')
    def walk(it, path, units):
        parts = units.setdefault(path, []); seen = {}
        def inner(at):
            for c in at.findall('Item'):
                k = c.get('class')
                if k in ('Part', 'WedgePart'): parts.append(part(c))
                elif k == 'Folder': inner(c)
                elif k == 'Model' and name(c) != 'Item' and 'S' != 'skip':
                    seen[name(c)] = seen.get(name(c), 0) + 1
                    walk(c, f'{path}/{name(c)}{seen[name(c)]}', units)
        inner(it)
    for holder in src.findall('Item'):
        m = [c for c in holder.findall('Item') if c.get('class') == 'Model']
        if not m: print('EMPTY', name(holder)); continue
        units = {}; walk(m[0], '', units); data[name(holder)] = units
    os.makedirs(os.path.join(HERE, 'out'), exist_ok=True)
    json.dump(data, open(os.path.join(HERE, 'out', 'source.json'), 'w'))
    print('EXTRACT_OK', {k: sum(len(p) for p in u.values()) for k, u in data.items()})


# ---- making one model --------------------------------------------------------------------------------------------------------
def size_of(key): return 1.0 if key.startswith('Hall') else .5 if key.startswith('Place') else .25


def order(parts):                                          # big things first, small things on top of them
    plate = lambda a: a['s'][0] * a['s'][2] > 3000 and a['s'][1] < .8 and a['p'][1] < 0   # (what the house stands on: under the floor)
    return sorted(parts, key=lambda a: (not plate(a), -a['s'][0] * a['s'][1] * a['s'][2]))


def build(key, units):
    """-> [(path, Vox)]"""
    import extras
    out = []
    for path, parts in units.items():
        skin = [a for a in parts if a['skin'] and not extras.skip(key + path, a)]; wins = [a for a in parts if a['n'] == 'Window']
        if not skin and not wins: continue
        ex = extras.EXTRA.get(key + path); paint = extras.COLOURS.get(key, {})
        lo = np.min([np.array(a['p']) - np.abs(np.array(a['r']).reshape(3, 3)) @ np.array(a['s']) / 2 for a in skin + wins], 0)
        hi = np.max([np.array(a['p']) + np.abs(np.array(a['r']).reshape(3, 3)) @ np.array(a['s']) / 2 for a in skin + wins], 0)
        pad = extras.PAD.get(key, (0, 0, 0)) if path == '' else (0, 0, 0)
        b = extras.SIZE.get(key, size_of(key))
        if path and key.startswith('Hall'): b = .25 if ex else .5          # gates and little things finer than the house
        v = Vox(b, lo - np.array((pad[0], 0, pad[2])), hi + np.array(pad))
        if ex and hasattr(ex, 'before'): skin = ex.before(v, skin, parts) or skin
        paint = extras.COLOURS.get(key, {})
        for a in order(skin):
            a = dict(a, c=paint.get(a['c']) or extras.fresh(key, a['c']))
            pat = extras.pattern(key, a, PAT.get(a['m'], ''))
            v.shape(a['sh'], a['s'], a['p'], a['r'], a['c'], pat)
        look = extras.WINDOWS.get(key, {})
        for i, a in enumerate(wins):
            s = a['s']; v.window(a['p'], np.array(a['r']).reshape(3, 3), s[0], s[1], s[2] if b < 1 else 1.4, look.get('frame', 'D8CDB4'), look.get('glass', '4A6470'),
                                 lit=a['m'] == 'Neon' or i % look.get('every', 4) == 1, shutter=look.get('shutter') if s[0] < 8 else None, sill=look.get('sill'))
        if ex: ex(v, parts)
        for a in parts:                                    # signs: nothing in them and nothing in front of them
            if a['n'] == 'Block' and not a['skin'] and a['t'] <= 0 and a['m'] != 'Neon' and a['s'][2] < 1 and a['s'][0] > 2:
                r = np.array(a['r']).reshape(3, 3); s = a['s']; c = np.array(a['p']) + r @ np.array((0, 0, -2.0)); h = np.abs(r) @ np.array((s[0] / 2, s[1] / 2, s[2] / 2 + 2.0))
                v.cut(*(c - h), *(c + h))
        v.finish(); out.append((path, v))
    return out


MK = {'wood': 'Wood', 'planks': 'WoodPlanks', 'metal': 'Metal', 'rust': 'CorrodedMetal', 'plate': 'Metal', 'stone': 'Slate', 'concrete': 'Concrete',
      'cloth': 'Fabric', 'leather': 'Leather', 'neon': 'Neon', 'glass': 'Glass', 'smooth': 'SmoothPlastic', 'grass': 'Grass', 'ice': 'Ice'}


def props():
    """the things of tools/props (props.py -- dump) as units: one per moving group and part name"""
    out = {}
    for name, bits in json.load(open(os.path.join(HERE, 'out', 'props.json'))).items():
        units = {}
        for a in bits:
            if a['t'] > 0 or a['m'] in ('neon', 'glass') or a['n'] not in ('', 'Door'): continue
            units.setdefault(a['g'], []).append(dict(a, n='Block', m=MK[a['m']], t=0, skin=True))
        out['Prop' + name] = units
    return out

# ---- glb -----------------------------------------------------------------------------------------------------------------------
def glb(path, items, png):
    """items = [(name, P, U, C, glow)], every mesh round its own middle"""
    import struct
    bins, views, acc, nodes, ms = [], [], [], [], []
    def put(a, target=None):
        raw = a.tobytes(); raw += b'\0' * (-len(raw) % 4); off = sum(map(len, bins)); bins.append(raw)
        views.append(dict(buffer=0, byteOffset=off, byteLength=len(raw), **(dict(target=target) if target else {}))); return len(views) - 1
    def ac(a, ct, ty, **k): acc.append(dict(bufferView=put(a, k.pop('target', 34962)), componentType=ct, count=len(a), type=ty, **k)); return len(acc) - 1
    for name, P, U, C, gl in items:
        V = P.reshape(-1, 3).astype('<f4'); n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True)
        N = np.repeat(n, 4, 0).astype('<f4'); q = np.arange(len(P)) * 4
        I = np.stack([q, q + 1, q + 2, q, q + 2, q + 3], 1).ravel().astype('<u4')
        cc = np.concatenate([np.repeat(C, 4, 0), np.ones((len(V), 1))], 1).astype('<f4')
        at = dict(POSITION=ac(V, 5126, 'VEC3', min=V.min(0).tolist(), max=V.max(0).tolist()), NORMAL=ac(N, 5126, 'VEC3'), COLOR_0=ac(cc, 5126, 'VEC4'))
        if not gl: uv = U.reshape(-1, 2).astype('<f4'); at['TEXCOORD_0'] = ac(uv, 5126, 'VEC2')
        ms.append(dict(name=name, primitives=[dict(attributes=at, indices=ac(I, 5125, 'SCALAR', target=34963), material=1 if gl else 0)]))
        nodes.append(dict(name=name, mesh=len(ms) - 1))
    img = put(np.frombuffer(open(png, 'rb').read(), np.uint8))
    j = dict(asset=dict(version='2.0', generator='PrimalHour vox'), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=ms, accessors=acc, bufferViews=views,
             buffers=[dict(byteLength=sum(map(len, bins)))], images=[dict(bufferView=img, mimeType='image/png')], textures=[dict(source=0)],
             materials=[dict(name='Studs', pbrMetallicRoughness=dict(baseColorTexture=dict(index=0), metallicFactor=0, roughnessFactor=.8)), dict(name='Glow', pbrMetallicRoughness=dict(metallicFactor=0))])
    js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); body = b''.join(bins)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 12 + 8 + len(js) + 8 + len(body))); f.write(struct.pack('<I4s', len(js), b'JSON') + js); f.write(struct.pack('<I4s', len(body), b'BIN\0') + body)


def stud_png():
    """2 x the square stud (overlay baked into a multiply texture)"""
    p = os.path.join(HERE, 'out', 'stud_mul.png')
    if not os.path.exists(p):
        from PIL import Image
        a = np.asarray(Image.open(os.path.join(SKILL, 'assets', 'roblox_square_studs.png')).convert('RGB').resize((256, 256), Image.LANCZOS), float) / 255
        m = np.clip(2 * a, 0, 1); m = np.where(m > .0031308, 1.055 * m ** (1 / 2.4) - .055, 12.92 * m)
        Image.fromarray((m * 255).astype(np.uint8)).save(p)
    return p


def make(key, units):
    """one model -> out/<key>.npz (meshes) ; returns the manifest rows"""
    import extras, pickle
    items, rows, n, tris = [], [], 0, 0
    stud = 16 if key.startswith('Hall') else 8
    for path, v in build(key, units):
        for gl, P, U, C in meshes(v, stud):
            n += 1; name = f'{key}_{n}' + (f'_g{gl}' if gl else '')
            P = P[:, ::-1]; U = U[:, ::-1]; mid = (P.reshape(-1, 3).min(0) + P.reshape(-1, 3).max(0)) / 2
            items.append((name, P - mid, U, C, gl, mid)); rows.append((name, path, *[round(float(x), 3) for x in mid])); tris += 2 * len(P)
    pickle.dump((items, rows), open(os.path.join(HERE, 'out', key + '.pkl'), 'wb'))
    print('MADE_OK', key, 'meshes', len(items), 'tris', tris, flush=True)


KITS = {'HallsA': ('HallLab', 'HallPlane', 'HallTemple', 'HallTower'), 'HallsB': ('HallCrystals', 'HallNest'), 'Places': ('Place',), 'Things': ('Prop', 'Chest', 'Cover', 'Totem', 'Board')}


def kits():
    """out/*.pkl -> exports/RunVox<Kit>.glb + where every mesh goes (RunSkinData, PropSkinData)"""
    import glob, pickle
    data = {os.path.basename(f)[:-4]: pickle.load(open(f, 'rb')) for f in sorted(glob.glob(os.path.join(HERE, 'out', '*.pkl')))}
    for kit, heads in KITS.items():
        items = [(n, P, U, C, gl) for k, (its, _) in data.items() if k.startswith(heads) for n, P, U, C, gl, mid in its]
        p = os.path.join(ROOT, 'exports', f'RunVox{kit}.glb'); glb(p, items, stud_png())
        print('KIT_OK', kit, len(items), 'meshes', sum(2 * len(i[1]) for i in items), 'tris', round(os.path.getsize(p) / 1e6, 1), 'MB')
    def write(path, head, keys, cut):
        L = [head, 'return {']
        for k in keys:
            L.append(f'\t{k[cut:]} = {{'); L += ['\t\t{ "%s", "%s", %g, %g, %g },' % r for r in data[k][1]]; L.append('\t},')
        open(path, 'w', encoding='utf-8', newline='\n').write('\n'.join(L + ['} :: { [string]: { any } }', '']))
    write(os.path.join(ROOT, 'src', 'build', 'Run', 'RunSkinData.luau'), '-- RunSkinData (v181): made by tools/voxel/vox.py. { mesh, model inside, x, y, z }', [k for k in data if not k.startswith('Prop')], 0)
    write(os.path.join(ROOT, 'src', 'shared', 'Modules', 'PropSkinData.luau'), '-- PropSkinData (v181): made by tools/voxel/vox.py. { mesh, moving group, x, y, z }', [k for k in data if k.startswith('Prop')], 4)


def main():
    argv = sys.argv[1:]
    mode, names = argv[0], argv[1:]
    if mode == 'extract': return extract(os.path.join(ROOT, 'places', 'Survival.rbxlx'))
    if mode == 'kits': return kits()
    src = json.load(open(os.path.join(HERE, 'out', 'source.json')))
    if mode == 'make':
        if not names or any(n.startswith('Prop') for n in names): src.update(props())
        for k in names or list(src): make(k, src[k])
        print('ALL_OK')


if __name__ == '__main__': main()
