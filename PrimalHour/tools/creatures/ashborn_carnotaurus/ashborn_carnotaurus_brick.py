# Ashborn Carnotaurus (PRIMAL HOUR, Magma Fields night mutant, fire charge). Copied from the skill's examples/brick/tyrant_rex_brick.py.
# GLOW: subtle   (no strong halo: it tinted the whole head orange)
# Charcoal ash hide split by bright lava cracks, pale ash belly, short deep bulldog skull with two thick obsidian bull horns over
# the eyes (hot tips), molten glowing throat, amber eyes, tiny stub arms, long legs, low obsidian scutes along the back.
# Run: blender -b --factory-startup --python tyrant_rex_brick.py -- render
# Design coords: x right, y up, z back (front = -z). 1 voxel = 1 unit (= 2.5 studs in game).
import bpy, math, os, sys
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
SKILL = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..', '.claude', 'skills', 'lihfolk-stud-voxel'))
sys.path.insert(0, os.path.join(SKILL, 'scripts'))
import brick_rig
OUT = os.path.join(HERE, 'out_' + os.path.splitext(os.path.basename(__file__))[0]); REN = os.path.join(OUT, 'render'); os.makedirs(REN, exist_ok=True)
ID = 'AshbornCarnotaurus'

lo = np.array((-36.0, -0.5, -94.0)); hi = np.array((36.0, 116.5, 112.0))
n = (hi - lo).astype(int)
cx = lo[0] + .5 + np.arange(n[0]); cy = lo[1] + .5 + np.arange(n[1]); cz = lo[2] + .5 + np.arange(n[2])
X, Y, Z = np.meshgrid(cx, cy, cz, indexing='ij'); AX = np.abs(X)
col = np.zeros((*n, 3)); kind = np.zeros(n, np.int8); stud = np.zeros(n, bool)      # kind 0 empty, 1 solid, 2+ glow
pid = np.zeros(n, np.int32); lvl = np.zeros(n); skin = np.zeros(n, bool)           # plate id / level / red hide (gets stripes)

def hx(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
RL = hx('5c5458'); RM = hx('3e383b'); RS = hx('2c2729'); RD = hx('1e1a1c')                     # charcoal ash hide
STRIPE = hx('ff6d1a'); CREAM = hx('a8988c'); CREAMS = hx('857669'); BONE = hx('f1e4c6'); BONES = hx('cab993')
MOUTH = hx('7a2224'); MOUTHD = hx('3a0b0e'); BLACK = hx('0b0909'); SCAR = hx('b5360f'); CREAMD = hx('857669')
LAVA = hx('ff6d1a'); EMBER = hx('b5360f'); OBS = hx('171315'); HOT = hx('ffa83a')                   # lava cracks / obsidian horns + scutes
GLOW = {2: hx('ffe23a'), 3: hx('ff5a12')}   # yellow-hot eyes (stand out from the orange lava) / molten throat

def put(m, rgb, k=1, st=True, p=0, l=0.0, sk=False):
    col[m] = rgb; kind[m] = k; stud[m] = st; pid[m] = p; lvl[m] = l; skin[m] = sk

def sd_ell(c, r):                                    # ellipsoid signed distance (iq's estimate), symmetric in x
    px, py, pz = (AX - c[0]) / r[0], (Y - c[1]) / r[1], (Z - c[2]) / r[2]
    k0 = np.sqrt(px * px + py * py + pz * pz)
    k1 = np.sqrt((px / r[0]) ** 2 + (py / r[1]) ** 2 + (pz / r[2]) ** 2) + 1e-9
    return k0 * (k0 - 1) / k1
def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def box(x0, x1, y0, y1, z0, z1):                    # symmetric in x (uses |x|)
    return (AX > x0) & (AX < x1) & (Y > y0) & (Y < y1) & (Z > z0) & (Z < z1)
def cap(a, b, ra, rb):                               # capsule a->b (symmetric in x)
    a = np.array(a, float); b = np.array(b, float); ab = b - a
    t = np.clip(((AX - a[0]) * ab[0] + (Y - a[1]) * ab[1] + (Z - a[2]) * ab[2]) / ab.dot(ab), 0, 1)
    d = np.sqrt((AX - a[0] - ab[0] * t) ** 2 + (Y - a[1] - ab[1] * t) ** 2 + (Z - a[2] - ab[2] * t) ** 2)
    return d <= ra + (rb - ra) * t
def chain(pts, radii):
    m = np.zeros(n, bool)
    for i in range(len(pts) - 1): m |= cap(pts[i], pts[i + 1], radii[i], radii[i + 1])
    return m
def prof(z, P): return [np.interp(z, P[:, 0], P[:, i]) for i in (1, 2, 3)]

rng = np.random.RandomState(11)
NEXT = [10]
def newid(): NEXT[0] += 1; return NEXT[0]
def hsh(a, b, c=0): return ((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) & 0xffff
tone = hsh(np.floor(X / 3).astype(np.int64) + 99, np.floor(Y / 3).astype(np.int64) * 7 + np.floor(Z / 3).astype(np.int64)) % 4

tone6 = hsh(np.floor(X / 6).astype(np.int64) + 99, np.floor(Y / 6).astype(np.int64) * 7 + np.floor(Z / 6).astype(np.int64)) % 3
def hide(m, p, l, mid):                              # 3-tone crimson hide: light tops, main, darker lower flanks, random 3x3 tiles
    put(m, RM, p=p, l=l, sk=True)                                                  # big-block tones only (6-brick cells), clean back
    put(m & (Y > mid - 4) & (Y <= mid + 6) & (tone6 == 0), RL, p=p, l=l, sk=True)
    put(m & (Y < mid - 4), RS, p=p, l=l, sk=True)
    put(m & (Y < mid - 4) & (tone6 == 1), RD, p=p, l=l, sk=True)

Yg = Y; YO = 15.0; Y = Yg - YO        # everything above the legs is designed 5 lower, then lifted (legs use real Y)
# ---------------------------------------------------------------- body: deep chest, thick neck, shoulders, hips, huge thighs (pitched forward)
d = sd_ell((0, 34, -38), (18, 17.5, 14))                          # deep chest (lowest front, keel ~26)
d = smin(d, sd_ell((0, 42, -42), (19.5, 12, 10)), 5)
d = smin(d, sd_ell((0, 46, -45), (14.5, 12, 9)), 4)
d = smin(d, sd_ell((0, 54, -48), (13.5, 12, 9)), 4)                  # tall neck: head held high over the chest                  # shoulder / neck root
d = smin(d, sd_ell((0, 59, -52), (14, 12, 9)), 4)                  # neck rising ...
d = smin(d, sd_ell((0, 62, -57), (11.5, 11.5, 9)), 4)               # ... into the raised skull
d = smin(d, sd_ell((0, 38, -24), (16.5, 16.5, 15)), 6)                  # barrel
d = smin(d, sd_ell((0, 43, -10), (15, 15, 13)), 6)                  # hips (back top ~59)
d = smin(d, sd_ell((0, 41, 4), (12.5, 11.5, 13)), 6)                    # tail root
for sx in (1,):
    pass
BID = 2000
BODY = d < 0
# tail: long, heavy, held level, tapering to a point (z, bottom, top, half width)
TP = np.array([(-6, 28, 54, 15), (8, 30.5, 51, 12.5), (22, 32.5, 48, 9.8), (38, 34, 45, 7.4), (54, 35, 43, 6),
               (70, 35.8, 41.2, 4.5), (84, 36.4, 40, 3.1), (96, 37, 39.2, 1.8), (106, 37.4, 38.6, .7)])
tb, tt, tw = prof(Z, TP); tm = (tb + tt) / 2; th = (tt - tb) / 2
def tsup(a=0.0): return ((AX / (tw + a)) ** 2.4 + (np.abs(Y - tm) / (th + a)) ** 2.4 < 1) & (Z > -6) & (Z < 107)
TAIL = tsup()
hide(BODY | TAIL, BID, 1, 38)
put(TAIL & (Z > 10) & (Y < tm - .55 * th), RS, p=BID, l=1, sk=True)                # tail underside darker
put(TAIL & (Z > -4) & (Z < 96) & (Y < tm - .5 * th) & (AX < .62 * tw + .5), CREAM, p=BID, l=1)   # cream strip under the tail
put(TAIL & (Z > -4) & (Z < 96) & (Y < tm - .5 * th) & (AX < .62 * tw + .5) & ((np.floor(Z) % 4) == 0), CREAMS, p=BID, l=1)
# scute shell: raised 3x3 tiles (1 gaps, rows offset) over the back + tail top: every tile edge is a brick step
shell = (((d >= 0) & (d < 1.2) & (Y > 47)) | (tsup(1.0) & ~TAIL & (Y > tm + .2 * th) & (Z > 2))) & (kind == 0)
zt = np.floor((Z + 300) / 4); xt = np.floor((X + 300 + 2 * (zt % 2)) / 4)
tilem = shell & (((X + 300 + 2 * (zt % 2)) % 4) < 3) & (((Z + 300) % 4) < 3)
tid = (xt * 1000 + zt).astype(np.int64)
for t in []:                                                                       # (raised tiles off: they read as speckle)
    m_ = tilem & (tid == t)
    put(m_, (RL, RM, RM)[hsh(int(t), 3) % 3], p=newid(), l=2, sk=True)

# ---------------------------------------------------------------- belly: cream plates in horizontal bands, throat to belly
BL = np.array([(-62, 54.0), (-54, 48.0), (-46, 34.0), (-38, 27.5), (-28, 25.0), (-16, 27.0), (-6, 31.5)])
bline = np.interp(Z, BL[:, 0], BL[:, 1])
belly = (kind == 1) & (pid == BID) & (Z < -14) & ((Y < bline) | ((AX < 8.5) & (Y < 46) & (Z < -26)) | ((Y < bline + 4) & (AX < 12.5 - .3 * np.maximum(0, Z + 20))))
put(belly, CREAM, p=BID, l=1)
put(belly & (((Y - .55 * Z) % 3.4) < 1.2), CREAMD, p=BID, l=1)                         # band lines

# ---------------------------------------------------------------- thigh: huge drumstick, its own raised mass
TH = (sd_ell((15, 27, -6), (11.5, 16, 13)) < 0) & ((kind == 0) | (AX > 9))
THID = newid(); hide(TH, THID, 1.6, 40)
Pj = (TH & (X > 0)).any(0); Ej = np.zeros_like(Pj)                             # silhouette of the drumstick seen from the side
for ax_ in (0, 1):
    for s_ in (1, -1): Ej |= Pj & ~np.roll(Pj, s_, axis=ax_)
put(TH & Ej[None] & (AX > 13), RD, p=THID, l=1.6)                   # outline it (reads from the side)                                    # outline the drumstick (reads from the side)
Y = Yg
# ---------------------------------------------------------------- legs: digitigrade shin + metatarsus, 3 big toes with bone claws
LX = 14
for (a, b, ra, rb) in (((16, 38, -7), (LX + 5, 25, -4), 9.6, 7.4), ((LX + 5, 25, -4), (LX, 10, 5), 6.2, 5.2), ((LX, 10, 5), (LX, 5.5, -4), 5.2, 5.0)):
    m_ = cap(a, b, ra, rb) & ((kind != 1) | (pid == BID)); p_ = newid()
    put(m_, RM, p=p_, l=1.5, sk=True); LEG = (LEG | m_) if 'LEG' in dir() else m_
put(cap((LX + 5, 25, -4), (LX + 5, 25, -4), 7.8, 7.8) & (kind == 0), RL, p=newid(), l=2, sk=True)    # knee cap
fx, fz = LX, -4
put(box(fx - 7, fx + 7, -1, 4.5, fz - 4, fz + 10), RS, p=newid(), l=1.5)                      # foot pad (lower tier)
put(box(fx - 5.5, fx + 5.5, 4.5, 7.5, fz - 3, fz + 8) & (kind == 0), RM, p=newid(), l=1.6)  # heel (upper tier)
for a_, L in ((-14, 12), (12, 15), (38, 12)):                                       # 3 toes splayed, foot turned out; separate cream claws
    dr = np.array((math.sin(math.radians(a_)), 0, -math.cos(math.radians(a_))))
    s0 = np.array((fx + 4.5 * dr[0], 3.0, fz - 1)); e0 = s0 + L * dr; p_ = newid()
    tm_ = cap(s0, e0, 3.2, 2.7) & (kind == 0) | cap(s0, e0, 3.2, 2.7) & (pid > 0) & ~(cap(s0, e0, 3.2, 2.7) & (kind == 1) & (pid == BID))
    put(tm_, RS, p=p_, l=2); put(tm_ & (Y > 3.5), RM, p=p_, l=2)
    mid = s0 + .55 * L * dr; put(tm_ & (np.abs((X if fx > 0 else X) * 0 + (AX - mid[0]) * dr[0] + (Z - mid[2]) * dr[2]) < .6), RD, p=p_, l=2)   # toe tile joint
    put(cap(e0 + (0, -.5, 0), e0 + 7.5 * dr + (0, -2.5, 0), 2.8, .8), BONE, st=False)    # claw
    put(cap(e0 + 5.5 * dr + (0, -2.0, 0), e0 + 7.5 * dr + (0, -2.5, 0), 1.4, .8), BONES, st=False)
LEGS = LEG & (kind == 1) & skin                                                     # shaped lower legs: lit fronts, shaded backs, ankle crease
put(LEGS & ~np.roll(kind > 0, 1, axis=2) & (Y < 32), RL, p=0, l=1.5, sk=True)
put(LEGS & ~np.roll(kind > 0, -1, axis=2) & (Y < 32), RS, p=0, l=1.5, sk=True)
put(LEGS & (np.abs(Y - 11) < .6), RD, st=False)


Y = Yg - YO
# ---------------------------------------------------------------- arms: small, clawed, held in front of the chest
AR = chain([(14, 27, -46), (16.5, 23.5, -49), (16, 22.5, -52)], [3.2, 2.6, 2.0]) & (kind == 0); ARID = newid()   # Carnotaurus: tiny stubs
put(AR, RM, p=ARID, l=2, sk=True); put(AR & (Y > 26.5), RL, p=ARID, l=2, sk=True)
for dx in (-1.0, 1.0):
    put(chain([(16 + dx, 22, -53.5), (16 + dx, 20.5, -55)], [1.0, .5]), BONE, st=False)

Zg = Z; HO = 8.0; Yw = Yg - YO - HO
Y = Yw; Z = Zg + 5.0                                                               # head pushed 5 forward along a forward-leaning neck
#                                                        # head held 10 higher over the chest
# ---------------------------------------------------------------- head: huge skull, jaws wide open (z, bottom = upper teeth line, top, half width)
UP = np.array([(-70.5, 49.5, 60.0, 8.6), (-68.5, 48.5, 63.5, 11.0), (-64, 47.5, 66.5, 12.6), (-58, 46.5, 69.5, 13.8), (-52, 45.5, 71.0, 14.5), (-45, 44.5, 68.0, 14.0)])   # short deep skull
ub, ut, uw = prof(Z, UP); um = (ub + ut) / 2; uh = (ut - ub) / 2
pw = np.interp(Z, [-70, -60], [2.4, 4.0])                                           # rounded snout corners head-on
upper = ((AX / uw) ** pw + (np.abs(Y - um) / uh) ** np.minimum(pw, 3) < 1) & (Z > -71) & (Z < -44)
HU = newid()
hide(upper, HU, 1.2, 61)
put(upper & (Y < ub + 1.2) & (AX > uw - 1.6), RD, p=HU, l=1.2)                     # dark lip line
put(upper & (Y < ub + 1.2) & (AX <= uw - 1.6), MOUTHD, st=False)                    # palate
# lower jaw: tilted down, red outer, cream chin/throat underside
LP = np.array([(-66, 25.0, 31.5, 10.4), (-60, 26.0, 34.0, 11.8), (-54, 29.0, 37.5, 12.6), (-49, 32.5, 41.0, 12.9), (-45, 35.0, 44.0, 13.0)])
lb, lt, lw = prof(Z, LP); lm = (lb + lt) / 2; lh = (lt - lb) / 2
lower = ((AX / lw) ** pw + (np.abs(Y - lm) / lh) ** pw < 1) & (Z > -66.5) & (Z < -44)
HL = newid()
hide(lower, HL, 1.2, 35)
put(lower & (Y < lm + .5) & (AX < lw - 1.5), CREAM, p=HL, l=1.2)
put(lower & (Y < lm + .5) & (AX < lw - 1.5) & ((np.floor(Z) % 4) == 0), CREAMS, p=HL, l=1.2)
put(lower & (Y > lt - 1.2) & (AX <= lw - 1.6), MOUTH, st=False)                     # tongue / floor
put((AX < 3.0) & (Z > -62) & (Z < -50) & (np.abs(Y - (lt + .5)) < .6) & ~upper, MOUTH, st=False)   # tongue ridge
cav = (Y < ub) & (Y > lt - .5) & ~upper & ~lower & (Z > -72) & (Z < -45)
put(cav & (Z > -58) & (AX < np.minimum(uw, lw) - 1.5), MOUTHD, st=False)          # dark throat behind the teeth
put(cav & (Z > -58) & (Z < -55) & (AX < np.minimum(uw, lw) - 5.5) & (Y > lt + 2) & (Y < ub - 2), GLOW[3], k=3, st=False)   # molten throat (fire charge), inset in the dark throat's front face
put(cav & (Z > -57) & (AX >= np.minimum(uw, lw) - 1.5) & (AX < np.minimum(uw, lw)), RS, p=HU, l=1.2, sk=True)   # cheek / mouth corner
throat = lower & (Z > -55) & (Y < lm + .3 * (Z + 55))                        # cream throat behind the jaw (reads from the side)
put(throat, CREAM, p=HL, l=1.2)
chin = lower & (Z < -57) & (Y < lt - 1.5) & (AX < lw - 1)
put(chin, CREAM, p=HL, l=1.2); put(chin & ((np.floor(Y) % 3) == 0), CREAMS, p=HL, l=1.2)
put(throat & (((Y - .55 * Z) % 3.2) < .9), CREAMS, p=HL, l=1.2)
# nostrils + snout plates
put(box(3.5, 5.5, 57.5, 59.0, -71.5, -69.5), BLACK, st=False)   # two small nostrils, wide apart
# claw scars: 3 slashes across the upper snout side (outer surface only)
# (no claw scars: the lava cracks carry the head)
# eyes: recessed and flush on the skull side; dark socket, slit with the rear corner high, hot centre, glint
sb_ = upper & (AX > uw - 2.6) & box(7.0, 30, 59.5, 65.5, -66, -50)            # eye: clean slanted almond (rear corner high)
alm = np.zeros(n, bool)
for (za, zb, y) in ((-63, -55, 61), (-63, -52, 62), (-61, -51, 63)):   # front end wraps 2 bricks round the skull corner
    alm |= (np.abs(Y - y) < .5) & (Z > za) & (Z < zb)
ring = np.zeros(n, bool)
for dy_, dz_ in ((1, 0), (-1, 0), (0, 1), (0, -1)): ring |= np.roll(np.roll(alm, dy_, 1), dz_, 2)
put(sb_ & alm, GLOW[2], k=2, st=False)
put(sb_ & ring & ~alm & (kind == 1), BLACK, st=False)   # dark socket round the eye                                             # orange rim
# EYEFIX: one flat amber eye (GLOW[2]), no hot centre / glint
# angry brow: steps down toward the snout, hangs over the eye
BR = newid()
put(box(7.0, 15.5, 65.5, 70.5, -62, -48) & (AX < uw + 1.5), RL, p=BR, l=4, sk=True)              # heavy brow ridge
put(box(5.0, 11.5, 64.5, 69.5, -64, -57) & (AX < uw + 1.5), RL, p=BR, l=4, sk=True)
put(box(7.0, 15.5, 65.5, 66.5, -62.2, -61) & (kind == 1), RD, st=False)
# Carnotaurus bull horns: thick obsidian cones over the eyes, out to the side and up, hot tips
HN = chain([(8.5, 69.0, -55), (17.0, 70.0, -55), (22.5, 73.0, -56.5), (24.0, 76.5, -57.5)], [3.8, 2.9, 2.0, 0.9])   # out, then curving up and a little forward
put(HN, OBS, st=False, p=newid(), l=5)
put(HN & (AX > 19.0) & (AX <= 21.5), EMBER, st=False)
put(HN & (AX > 21.5), HOT, st=False)
# teeth: rows of bone-white teeth, half outside the jaw edge. Upper point down, lower point up.
def tooth(xc, zc, y0, L, down):
    for k in range(L):
        y = y0 - k if down else y0 + k
        w = 1.1 if k < L * .5 else .6                                               # cone: 3x3 base -> 1x1 point
        m_ = (np.abs(AX - (xc - .5)) < w) & (np.abs(Y - y) < .5) & (np.abs(Z - (zc + .5)) < w)
        put(m_, BONE if k < L - 1 else BONES, st=False)
def edge(P, zc, y, up=True):                                                       # real half width of the rounded jaw at height y
    b_, t_, w_ = prof(zc, P); m_ = (b_ + t_) / 2; h_ = (t_ - b_) / 2; p_ = np.interp(zc, [-70, -60], [2.4, 4.0])
    q = 1 - (abs(y - m_) / h_) ** (min(p_, 3) if up else p_)
    return w_ * max(q, 0) ** (1 / p_)
for i, zc in enumerate(range(-66, -44, 5)):
    b_, t_, w_ = prof(zc, UP); w_ = edge(UP, zc, np.floor(b_) + 1) + .8; L = (6, 6, 6, 5, 4)[i]; L = max(3, min(L, int(b_ - prof(zc, LP)[1]) + 1))   # never past the lower jaw
    tooth(int(round(w_ - .8)), zc, int(np.floor(b_)), L, True)
for i, zc in enumerate(range(-63, -46, 5)):
    b_, t_, w_ = prof(zc, LP); w_ = edge(LP, zc, np.ceil(t_) - 1, False) + .8; L = (5, 5, 4, 4)[i]; L = max(3, min(L, int(prof(zc, UP)[0] - t_) + 1))
    tooth(int(round(w_ - .8)), zc, int(np.ceil(t_)), L, False)
ub0 = prof(-68, UP)[0]; lt0 = prof(-64, LP)[1]                                     # front fangs on the rounded snout + chin
eu = edge(UP, -68, np.ceil(ub0)); el = edge(LP, -64, np.floor(lt0), False)
for f, L in ((.3, 5), (.75, 6)):
    tooth(max(2, int(round(eu * f))), -68, int(np.ceil(ub0)), L, True)
    tooth(max(2, int(round(el * f))), -64, int(np.floor(lt0)), L - 2, False)

Y = Yg - YO; Z = Zg
# ---------------------------------------------------------------- tiger stripes: black chevron bars across back, neck, head top + tail
def colmax(x, z):
    xi = int(np.floor(x - lo[0])); zi = int(np.floor(z - lo[2])); ys = np.where(kind[xi, :, zi] == 1)[0]
    return lo[1] + .5 + ys.max() if len(ys) else None
nb6 = np.ones(n, bool)
for ax_ in range(3):
    for s_ in (1, -1): nb6 &= np.roll(kind > 0, s_, axis=ax_)
surf = skin & (kind == 1) & ~nb6                                                 # outer hide cells only
Pc = np.argwhere(surf); Pw = (lo + .5 + Pc).astype(np.float64); Pw[:, 0] = np.abs(Pw[:, 0])   # mirrored: same cracks both sides
SP = 12.0; ci = np.floor(Pw / SP).astype(np.int64)
b1 = np.full(len(Pw), 1e9); b2 = np.full(len(Pw), 1e9)
for ddx in (-1, 0, 1):
    for ddy in (-1, 0, 1):
        for ddz in (-1, 0, 1):
            c_ = ci + np.array((ddx, ddy, ddz))
            h_ = ((c_[:, 0] * 73856093) ^ (c_[:, 1] * 19349663) ^ (c_[:, 2] * 83492791)) & 0xffffff
            jit = np.stack([(h_ % 97) / 97.0, ((h_ // 97) % 89) / 89.0, ((h_ // 8633) % 83) / 83.0], 1)
            dd_ = np.sqrt((((c_ + jit) * SP - Pw) ** 2).sum(1))
            b2 = np.minimum(b2, np.maximum(b1, dd_)); b1 = np.minimum(b1, dd_)
ce = b2 - b1                                                                     # ~0 on the cell borders = the cracks
LAVAM = np.zeros(n, bool); ix = tuple(Pc.T)
cc_ = col[ix]; cc_[ce < 1.25] = EMBER; cc_[ce < .6] = LAVA; col[ix] = cc_
LAVAM[ix] = ce < 1.25
sol_ = kind > 0; zlast = n[2] - 1 - np.argmax(sol_[:, :, ::-1], axis=2)              # rearmost solid brick per (x, y) = what the back view sees
rear = np.zeros(n, bool); ii, jj = np.nonzero(sol_.any(2)); rear[ii, jj, zlast[ii, jj]] = True
isc = (np.abs(col - CREAM).sum(-1) < .05) | (np.abs(col - CREAMS).sum(-1) < .05)
col[rear & isc & (Z > -30)] = RS                                                  # no cream patch between the legs from behind

# ---------------------------------------------------------------- spine spikes: bone-white, raked back, neck to tail tip
def pyramid(zc, a, b, H, tz=.7):
    yt = colmax(0.5, zc)
    if yt is None: return
    yt -= YO
    y0 = int(round(yt)) - 1; p_ = newid()
    for k in range(H):
        s = k / max(H, 1); ak = max(a * (1 - .6 * s), .6); bk = max(b * (1 - tz * s), .6)
        m_ = (AX < ak) & (np.abs(Y - (y0 + k)) < .5) & (np.abs(Z - (zc + .55 * k)) < bk)
        put(m_, OBS if k < H - 1 else EMBER, st=False, p=p_, l=5)
for zc in list(range(-48, -2, 5)) + list(range(3, 100, 6)):                        # low osteoderm scutes (Carnotaurus)
    pyramid(zc, 2.0 if zc < 20 else 1.2, 2.2 if zc < 20 else 1.6, 3 if zc < 40 else 2, tz=.4)

Y = Yg
# ---------------------------------------------------------------- audit: drop any brick not 6-connected to the body (no floaters)
sol_ = kind > 0; reach = np.zeros(n, bool); reach[tuple(np.argwhere(sol_ & (pid == BID))[0])] = True
while True:
    g = reach | np.roll(reach, 1, 0) | np.roll(reach, -1, 0) | np.roll(reach, 1, 1) | np.roll(reach, -1, 1) | np.roll(reach, 1, 2) | np.roll(reach, -1, 2)
    g &= sol_
    if g.sum() == reach.sum(): break
    reach = g
print('PALETTE-AUDIT floating bricks removed:', int((sol_ & ~reach).sum()))
kind[sol_ & ~reach] = 0
LAVCOL = col.copy()
# ---------------------------------------------------------------- seams: the lower plate darkens where it meets a higher neighbour
solid = kind > 0
dark = np.zeros(n, bool)
for ax in range(3):
    for s in (1, -1):
        np_ = np.roll(pid, s, axis=ax); nl = np.roll(lvl, s, axis=ax)
        dark |= (pid > 0) & (np_ > 0) & (np_ != pid) & ((nl > lvl) | ((nl == lvl) & (np_ > pid)))
col[dark & (kind == 1)] *= .6
col *= np.clip(.68 + .5 * (Y / 55.0), .68, 1.15)[..., None]                       # lit tops, dark underside
col = np.clip(col, 0, 1)
col[LAVAM & (kind == 1)] = LAVCOL[LAVAM & (kind == 1)]                          # lava cracks stay bright
# voxel-style: PALETTE <= 16: snap every solid brick to its nearest entry.
PAL = np.array([hx(h) for h in ('5c5458', '3e383b', '2c2729', '1e1a1c', '120f11',      # ash light / main / side / dark / seam
                                 'ff6d1a', 'b5360f', 'ffa83a',                        # lava crack / ember rim / hot horn tip
                                 'a8988c', '857669',                                  # pale ash belly / band
                                 'f1e4c6', 'cab993',                                  # teeth / tooth shade
                                 '7a2224', '3a0b0e', '0b0909', '171315')])            # mouth / mouth dark / black / obsidian
sol = kind == 1
cs = col[sol]; dd = ((cs[:, None, :] - PAL[None]) ** 2).sum(-1)
col[sol] = PAL[np.argmin(dd, 1)]
print('PALETTE', len(PAL), 'colours in use:', len(np.unique(np.argmin(dd, 1))))

# ---------------------------------------------------------------- mesh: exposed faces (vertex colours) + studs
def lin(c): return np.where(c > .04045, ((c + .055) / 1.055) ** 2.4, c / 12.92)
def exposed(mask, ax, s):
    nb = np.roll(solid, -s, axis=ax)
    sl = [slice(None)] * 3; sl[ax] = -1 if s > 0 else 0; nb[tuple(sl)] = False
    return mask & ~nb

STUD_PNG = os.path.join(SKILL, 'assets', 'roblox_square_studs.png')
def build(name, mask, with_studs):
    """exposed brick faces as flat quads; UVs = brick coords / 16 (one stud per 2x2 bricks)"""
    verts = []; faces = []; cols = []; uvs = []; nv = 0
    for ax in range(3):
        u, w = [k for k in range(3) if k != ax]
        for s in (1, -1):
            e = np.argwhere(exposed(mask, ax, s))
            if not len(e): continue
            base = lo + e; off = np.zeros(3); off[ax] = 1 if s > 0 else 0
            q = []; t = []
            for du, dw in ((0, 0), (1, 0), (1, 1), (0, 1)):
                dd = off.copy(); dd[u] = du; dd[w] = dw; q.append(base + dd)
                t.append(np.stack([(e[:, u] + du) / 16.0, (e[:, w] + dw) / 16.0], 1))
            q = np.stack(q, 1); t = np.stack(t, 1); k = len(e)
            idx = nv + np.arange(4 * k).reshape(k, 4)
            if not ((s > 0) != (ax == 1)): idx = idx[:, ::-1]; t = t[:, ::-1]; q = q[:, ::-1]; idx = nv + np.arange(4 * k).reshape(k, 4)
            verts.append(q.reshape(-1, 3)); faces.append(idx); nv += 4 * k; uvs.append(t.reshape(-1, 2))
            cols.append(np.repeat(col[e[:, 0], e[:, 1], e[:, 2]], 4, axis=0))
    Vt = np.concatenate(verts); Cv = np.concatenate(cols); UV = np.concatenate(uvs)
    Vb = np.stack([Vt[:, 0], Vt[:, 2], Vt[:, 1]], 1)
    me = bpy.data.meshes.new(name); me.from_pydata(Vb.tolist(), [], np.concatenate(faces).tolist())
    ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
    ca.data.foreach_set('color', np.concatenate([lin(np.clip(Cv, 0, 1)), np.ones((len(Cv), 1))], 1).ravel())
    ul = me.uv_layers.new(name='UVMap')
    li = np.zeros(len(me.loops), np.int64); me.loops.foreach_get('vertex_index', li)
    ul.data.foreach_set('uv', UV[li].ravel())
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); return ob

for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
body = build('Carno', kind == 1, True)
m = bpy.data.materials.new('Brick'); m.use_nodes = True
nt = m.node_tree; bs = nt.nodes['Principled BSDF']; at = nt.nodes.new('ShaderNodeAttribute'); at.attribute_name = 'Col'
bs.inputs['Roughness'].default_value = .6
tx = nt.nodes.new('ShaderNodeTexImage'); tx.image = bpy.data.images.load(STUD_PNG); tx.interpolation = 'Linear'
tx.image.colorspace_settings.name = 'Non-Color'
mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'OVERLAY'; mx.inputs['Factor'].default_value = 1
nt.links.new(at.outputs['Color'], mx.inputs[6]); nt.links.new(tx.outputs['Color'], mx.inputs[7]); nt.links.new(mx.outputs[2], bs.inputs['Base Color'])
body.data.materials.append(m); body['glow'] = False
GL = []
for k, c in GLOW.items():
    if not (kind == k).any(): continue
    o = build('Glow%d' % k, kind == k, False)
    gm = bpy.data.materials.new('Glow%d' % k); gm.use_nodes = True; b2 = gm.node_tree.nodes['Principled BSDF']
    cl = (*lin(c), 1); b2.inputs['Base Color'].default_value = cl; b2.inputs['Emission Color'].default_value = cl
    b2.inputs['Emission Strength'].default_value = 5.0; gm.diffuse_color = cl
    o.data.materials.append(gm); o.color = cl; GL.append(o)
print('VOX_OK', int((kind > 0).sum()), 'bricks', len(body.data.polygons), 'faces')

def B(x, y, z): return Vector((x, z, y))
def render_all():
    sc = bpy.context.scene
    ENG = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items.keys() else 'BLENDER_EEVEE_NEXT'
    for sx in (1, -1):                                                         # eye lights: amber spill on brow + snout
        L = bpy.data.objects.new('EyeLight%d' % sx, bpy.data.lights.new('EyeLight%d' % sx, 'POINT')); sc.collection.objects.link(L)
        L.data.energy = 1600; L.data.color = (1.0, .76, .045)   # = GLOW[2] ffe23a (linear)
        L.location = B(18.0 * sx, 86.0, -60.0)
    T = bpy.data.objects.new('ThroatLight', bpy.data.lights.new('ThroatLight', 'POINT')); sc.collection.objects.link(T)
    T.data.energy = 1500; T.data.color = (1.0, .10, .006); T.location = B(0, 64.0, -68.0)   # molten throat spill
    for nm, e, rot, an in (('Sun', 2.5, (52, 0, -12), 22), ('FillL', 2.3, (62, 0, -80), 40), ('FillR', 2.5, (62, 0, 80), 40), ('Back', 2.6, (55, 0, 170), 40), ('Under', 1.4, (108, 0, 0), 40)):
        L = bpy.data.objects.new(nm, bpy.data.lights.new(nm, 'SUN')); sc.collection.objects.link(L)
        L.data.energy = e; L.data.angle = math.radians(an); L.rotation_euler = tuple(math.radians(v) for v in rot)
    U = bpy.data.objects.new('ChinLight', bpy.data.lights.new('ChinLight', 'POINT')); sc.collection.objects.link(U)   # fill under the head: cream throat reads cream
    U.data.energy = 9000; U.data.color = (1, .95, .88); U.data.shadow_soft_size = 6; U.location = B(0, 40, -92)
    sh = sc.display.shading; sc.view_settings.view_transform = 'Standard'
    sc.render.resolution_x = sc.render.resolution_y = 900
    sc.world = sc.world or bpy.data.worlds.new('W'); sc.world.color = (.75, .78, .82)
    for attr in ('use_gtao', 'use_raytracing'):
        try: setattr(sc.eevee, attr, True)
        except Exception: pass
    me = bpy.data.meshes.new('G'); s = 3000
    me.from_pydata([(-s, -s, -.5), (s, -s, -.5), (s, s, -.5), (-s, s, -.5)], [], [(0, 1, 2, 3)])
    g = bpy.data.objects.new('Ground', me); sc.collection.objects.link(g)
    gm = bpy.data.materials.new('Gnd'); gm.use_nodes = True; gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.42, .42, .44, 1)
    me.materials.append(gm)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_end = 5000
    def view(name, tgt, dist, az, el, lens=50, ortho=None):
        t = B(*tgt)
        dv = Vector((math.cos(math.radians(el)) * math.sin(math.radians(az)), -math.cos(math.radians(el)) * math.cos(math.radians(az)), math.sin(math.radians(el))))
        cam.location = t + dv * dist; cam.rotation_euler = (t - cam.location).to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = lens
        cam.data.type = 'ORTHO' if ortho else 'PERSP'
        if ortho: cam.data.ortho_scale = ortho
        p = os.path.join(REN, '%s_%s.png' % (ID, name))
        sc.render.engine = ENG; sc.render.film_transparent = False; sc.render.filepath = p; bpy.ops.render.render(write_still=True)
        sc.render.engine = 'BLENDER_WORKBENCH'; sh.light = 'FLAT'; sh.color_type = 'OBJECT'; sh.show_shadows = False; sh.show_cavity = False
        g.hide_render = True; sc.render.film_transparent = True; sc.render.filepath = p[:-4] + '_mask.png'; bpy.ops.render.render(write_still=True)
        sc.render.film_transparent = False; keep = tuple(sc.world.color); sc.world.color = (0, 0, 0); sh.background_type = 'WORLD'
        body.color = (0, 0, 0, 1)
        sc.render.filepath = p[:-4] + '_glow.png'; bpy.ops.render.render(write_still=True)
        sc.world.color = keep; g.hide_render = False
    for nm, az, el, os_, tg in (('ortho_front', 0, 0, 120, (0, 58, 0)), ('ortho_side', 90, 0, 216, (0, 58, 8)),
                                ('ortho_back', 180, 0, 120, (0, 58, 0)), ('ortho_top', 0, 89.9, 212, (0, 35, 8))):
        if not ONLY or nm in ONLY: view(nm, tg, 400, az, el, ortho=os_)
    for nm, a in (('rest_34', ((0, 52, 4), 320, 48, 12)), ('rest_side', ((0, 56, 8), 310, 90, 4)), ('rest_front', ((0, 58, -20), 245, 0, 6)),
                  ('rest_back', ((0, 38, 28), 230, 165, 16)),
                  ('face', ((0, 70, -68), 130, 0, 4)), ('headside', ((0, 78, -64), 115, 90, 4)), ('head34', ((0, 79, -64), 105, 42, 8)),
                  ('footfront', ((-14, 6, -14), 46, 0, 6)), ('footside', ((-14, 6, -12), 50, -90, 4))):
        if ONLY and nm not in ONLY: continue
        view(nm, *a)

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
ONLY = [a for a in argv if a != 'render']
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, ID + '.blend'))
if 'render' in argv: render_all()
# ---------------------------------------------------------------- rig (always): digitigrade biped + jaw + small arms + tail chain; L = +x
Zd = Z + 5.0; Yd = Y - YO - HO                                                     # head design frame (upper / lower jaw split)
mid = (np.interp(Zd, UP[:, 0], UP[:, 1]) + np.interp(Zd, LP[:, 0], LP[:, 2])) / 2
HEADZ = (Zd < -44.5) & (Y > 44)
RIG = [('root', None, (0, 0, 0), (0, 6, 0)), ('hips', 'root', (0, 56, 0), (0, 58, -22)), ('chest', 'hips', (0, 58, -22), (0, 64, -44)),
       ('neck', 'chest', (0, 64, -44), (0, 74, -56)), ('head', 'neck', (0, 74, -56), (0, 80, -76)), ('jaw', 'head', (0, 64, -50), (0, 52, -70))]
TB = [(0, 55, 8), (0, 55, 30), (0, 54, 54), (0, 53.5, 80), (0, 53, 107)]
TAILB = [('tail%d' % (i + 1), 'hips' if i == 0 else 'tail%d' % i, TB[i], TB[i + 1]) for i in range(4)]
RIG += TAILB
OVR = [((kind > 0) & (Z < -26), 'chest'), ((kind > 0) & (Z < -44) & (Y > 62), 'neck'), (HEADZ & (Yd >= mid), 'head'), (HEADZ & (Yd < mid), 'jaw'), ((Y > 86) & (Z < -30) & (Z > -66), 'head')]
OVR += brick_rig.limb(X, Y, Z, (Z > 12) & (kind > 0), TAILB)
for sx, sd in ((1, 'L'), (-1, 'R')):
    ch = [('thigh' + sd, 'hips', (15 * sx, 46, -6), (19 * sx, 25, -4)), ('shin' + sd, 'thigh' + sd, (19 * sx, 25, -4), (14 * sx, 10, 5)),
          ('foot' + sd, 'shin' + sd, (14 * sx, 10, 5), (14 * sx, 2, -16))]
    ar = [('upperarm' + sd, 'chest', (14 * sx, 42, -46), (16.5 * sx, 38.5, -49)), ('forearm' + sd, 'upperarm' + sd, (16.5 * sx, 38.5, -49), (16 * sx, 35.5, -55))]
    RIG += ch + ar
    side = X * sx > 0
    leg = side & (kind > 0) & ((TH & (Z > -22)) | ((X * sx > 5) & (Y < 37) & (Z > -32) & (Z < 13)))
    arm = side & (kind > 0) & (AR | ((X * sx > 13) & (X * sx < 18.5) & (Z < -52) & (Z > -57) & (Y > 33) & (Y < 39)))   # arm bricks + claws
    OVR += brick_rig.limb(X, Y, Z, leg, ch) + brick_rig.limb(X, Y, Z, arm, ar)
brick_rig.export(ID, OUT, lo, kind, col, RIG, OVR, glow=GLOW,
                 pose={'jaw': (-20, 0, 0), 'head': (15, 0, 0), 'thighL': (35, 0, 0), 'shinL': (-30, 0, 0), 'upperarmR': (-40, 0, 0),
                       'tail2': (0, 0, 20), 'tail3': (0, 0, 25)},
                 render='render' in argv)
print('BL_OK')
