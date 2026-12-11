# creature_kit (v135): the biome creatures that are NOT dinosaurs, on top of dino_kit's helpers (same cartoony stud
# look: stepped boxes in 4 tones, light belly, big friendly eyes, black outline in game).
# Each creature keeps the bone names of the game form it uses in Config/Dinos, so Voxel/BoxDino and DinoClient
# animate it like the rest of the roster:
#   Quad   (Glyptodon, Smilodon, GummyBear, SqueakyToad, WoollyRhino, EmberHog): body, neck, head, jaw, tail1..3,
#          leg.FL/FR/BL/BR (tail bones only where there is a tail)
#   Flyer  (JellyBat): body, neck, head, jaw, wing.L/R, leg.L/R
#   Biped  (TinRobot, Yeti, MagmaGolem) stand UPRIGHT: body (hips), neck, head, jaw, arm.L/R, leg.L/R (no tail)
# Specs live in species.py with creature=True; the spec's form names the builder (geo_<form> / build_<form>).
# Units: metres, Z up, front = -Y, left = +X (STUDS = the creature's Size, so it comes out at game size).
import math
import dino_kit
from dino_kit import tone, palette, GLOW_KEYS


def _rig(zc, neck_base, head_pivot, hf, legs, tail=None, extra=None, jaw_drop=0.09):
    """bone list for a four-legged creature. legs: (name, x, y, z_top); tail: points along the tail."""
    py, pz = head_pivot
    jz = pz - jaw_drop * hf
    B = [('root', (0, 0, 0), (0, 0, 0.3), None),
         ('body', (0, 0, zc), (0, 0, zc + 0.3), 'root'),
         ('neck', (0, *neck_base), (0, py, pz), 'body'),
         ('head', (0, py, pz), (0, py, pz + 0.3), 'neck'),
         ('jaw', (0, py, jz), (0, py - 0.35 * hf, jz - 0.04), 'head')]
    if tail:
        for i in range(len(tail) - 1):
            B.append(('tail%d' % (i + 1), (0, *tail[i]), (0, *tail[i + 1]), 'body' if i == 0 else 'tail%d' % i))
    for nm, x, y, zt in legs:
        sx = -1 if nm.endswith('R') else 1
        B.append(('leg.' + nm, (x * sx, y, zt), (x * sx, y, 0.0), 'root'))
    return B + list(extra or [])


def _upright(hip, neck, head_pivot, shoulder, arm_len, leg_x, extra=None):
    """bone list for a creature that stands up like a person (Biped bones, no tail)"""
    hy, hz = head_pivot
    sx_, sz = shoulder
    B = [('root', (0, 0, 0), (0, 0, 0.3), None),
         ('body', (0, 0, hip), (0, 0, hip + 0.3), 'root'),
         ('neck', (0, *neck[0]), (0, *neck[1]), 'body'),
         ('head', (0, hy, hz), (0, hy, hz + 0.3), 'neck'),
         ('jaw', (0, hy, hz - 0.06), (0, hy - 0.3, hz - 0.09), 'head')]
    for s, sx in (('L', 1), ('R', -1)):
        B += [('arm.' + s, (sx_ * sx, 0, sz), (sx_ * sx, 0, sz - arm_len), 'body'),
              ('leg.' + s, (leg_x * sx, 0, hip), (leg_x * sx, 0, 0.0), 'root')]
    return B + list(extra or [])


class Creature(dino_kit.Dino):
    # ================================================================== shared pieces
    def eyes_front(self, yface, ex, ez0, ez1, ew, bone='head', glow=False, brow='flat', d=0.02):
        """two eyes on the FRONT of a face (mammals / upright creatures): dark rim, iris, pupil, two shines.
        brow: 'flat' (friendly), 'angry' (inner end low) or None. glow: one flat glow colour in a dark socket."""
        K = self.K
        for sx in (1, -1):
            x = ex * sx
            a, b = sorted((x - ew, x + ew))
            if glow:
                K.span(yface - d, yface, a, b, ez0, ez1, 'EY', bone)
                K.span(yface - d - 0.006, yface - d, a + ew * 0.25, b - ew * 0.25, ez0 + (ez1 - ez0) * 0.12, ez1 - (ez1 - ez0) * 0.12, 'GE', bone)
                K.span(yface - d - 0.006, yface - d, a + ew * 0.1, b - ew * 0.1, ez0 + (ez1 - ez0) * 0.28, ez1 - (ez1 - ez0) * 0.28, 'GE', bone)
            else:
                m = ew * 0.16
                K.span(yface - d, yface, a, b, ez0, ez1, 'EY', bone)                                   # dark rim
                K.span(yface - d - 0.005, yface - d, a + m, b - m, ez0 + m, ez1 - m, 'IR', bone)        # iris
                # pupil: lower half, nudged toward the nose so both eyes look ahead at you
                pa, pb = (a + ew * 0.55, b - ew * 0.25) if sx > 0 else (a + ew * 0.25, b - ew * 0.55)
                K.span(yface - d - 0.009, yface - d - 0.005, pa, pb, ez0 + m * 1.6, ez0 + (ez1 - ez0) * 0.62, 'EY', bone)
                oa, ob = (b - ew * 0.62, b - ew * 0.3) if sx > 0 else (a + ew * 0.3, a + ew * 0.62)
                K.span(yface - d - 0.012, yface - d - 0.009, oa, ob, ez1 - (ez1 - ez0) * 0.36, ez1 - m * 1.4, 'WH', bone)
                if not self.lite:
                    ia, ib = (a + m * 1.5, a + m * 2.6) if sx > 0 else (b - m * 2.6, b - m * 1.5)
                    K.span(yface - d - 0.012, yface - d - 0.009, ia, ib, ez0 + m * 1.4, ez0 + m * 2.4, 'WH', bone)
            if brow == 'flat':
                K.span(yface - d * 0.8, yface + 0.02, a - ew * 0.15, b + ew * 0.15, ez1, ez1 + (ez1 - ez0) * 0.22, 'A4', bone)
            elif brow == 'angry':      # stepped: low over the nose, high at the outer end
                inner = (a - ew * 0.1, x) if sx < 0 else (x, b + ew * 0.1)
                outer = (x, b + ew * 0.15) if sx < 0 else (a - ew * 0.15, x)
                K.span(yface - d * 0.8, yface + 0.02, inner[0], inner[1], ez1 - (ez1 - ez0) * 0.12, ez1 + (ez1 - ez0) * 0.12, 'A4', bone)
                K.span(yface - d * 0.8, yface + 0.02, outer[0], outer[1], ez1, ez1 + (ez1 - ez0) * 0.22, 'A4', bone)

    def mface(self, py, pz, f, w=0.15, h=0.24, L=0.24, muzzle=(0.09, 0.09, 0.11), mcol='BE', nose='A4',
              eye=(0.075, 0.07, 0.05), brow='flat', glow=False, jaw=True, bone='head'):
        """a mammal head with its eyes on the FRONT (cat, bear, bat): skull, light muzzle, button nose, jaw.
        eye = (eye centre x, eye half-height, eye half-width) in units of f."""
        Lb, side = self.L, self.side
        yb = py + 0.06 * f
        yf = yb - L * f
        z0 = pz - 0.10 * f
        z1 = z0 + h * f
        skW = w * f
        Lb(yf, yb, skW, z0, z1, 'A1', bone)                                                       # skull
        Lb(yf + 0.03 * f, yb - 0.03 * f, skW + 0.02 * f, z0 + 0.02 * f, z1 - 0.04 * f, 'A3', bone)   # cheeks
        Lb(yf + 0.03 * f, yb - 0.02 * f, skW * 0.78, z1, z1 + 0.03 * f, 'A2', bone)                # top of the head
        mL, mw, mh = muzzle[0] * f, muzzle[1] * f, muzzle[2] * f
        ym = yf - mL
        Lb(ym, yf, mw, z0, z0 + mh, mcol, bone)                                                    # muzzle
        Lb(ym + 0.01 * f, yf, mw * 0.72, z0 + mh, z0 + mh + 0.02 * f, mcol, bone)
        if nose:
            Lb(ym - 0.012 * f, ym + 0.03 * f, mw * 0.45, z0 + mh - 0.035 * f, z0 + mh + 0.012 * f, nose, bone)
        Lb(ym + 0.02 * f, py, min(skW, mw) * 0.8, z0 - 0.005 * f, z0 + 0.008 * f, 'MO', bone)        # mouth line
        ex, eh, ew = eye[0] * f, eye[1] * f, eye[2] * f
        ezc = z0 + mh + (z1 - z0 - mh) * 0.45
        self.eyes_front(yf, ex, ezc - eh, ezc + eh, ew, bone, glow=glow, brow=brow, d=0.02 * f)
        H = dict(yf=yf, yb=yb, z0=z0, z1=z1, skW=skW, ym=ym, mw=mw, mh=mh, f=f, ysn=ym, sw=mw)
        if jaw:
            yj = ym + 0.012 * f
            Lb(yj, py + 0.02 * f, mw * 0.95, z0 - 0.08 * f, z0 - 0.005 * f, 'A1', 'jaw')
            Lb(yj + 0.03 * f, py, mw * 0.7, z0 - 0.10 * f, z0 - 0.08 * f, 'BE', 'jaw')            # chin
            Lb(yj + 0.02 * f, py - 0.02 * f, mw * 0.68, z0 - 0.005 * f, z0, 'MO', 'jaw')           # tongue
            H.update(yj=yj, zj=z0 - 0.08 * f)
        return H

    def key(self, y, zb, sc, bone='key'):
        """a toy wind-up key standing up from the back (DinoClient turns the WindKey joint round the shaft)"""
        K = self.K
        t = 0.035 * sc
        K.span(y - t, y + t, -t, t, zb - 0.02, zb + 0.14 * sc, 'X5', bone)                       # shaft
        zc2 = zb + 0.27 * sc
        r, bw = 0.14 * sc, 0.045 * sc
        for sx in (1, -1):
            cx = sx * (r + 0.02 * sc)
            K.span(y - t, y + t, cx - r, cx + r, zc2 + r - bw, zc2 + r, 'X1', bone)
            K.span(y - t, y + t, cx - r, cx + r, zc2 - r, zc2 - r + bw, 'X1', bone)
            K.span(y - t, y + t, cx + sx * (r - bw), cx + sx * r, zc2 - r, zc2 + r, 'X1', bone)
        K.span(y - t, y + t, -0.06 * sc, 0.06 * sc, zc2 - r, zc2 + r, 'X1', bone)
        K.span(y - t * 1.4, y + t * 1.4, -0.05 * sc, 0.05 * sc, zb + 0.12 * sc, zb + 0.17 * sc, 'X3', bone)

    def paw_leg(self, nm, x, y, t, z_top, z_knee, kfoot='A2', toes='A4', kleg='A1', klow='A3', foot_len=1.0):
        """a padded mammal leg: upper leg, lower leg, wide paw with 3 toe bumps at the front"""
        sx = -1 if nm.endswith('R') else 1
        b = 'leg.' + nm
        K = self.K
        sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
        sp(y - t * 0.6, y + t * 0.6, x - t * 0.6, x + t * 0.6, z_knee, z_top, kleg)
        sp(y - t * 0.48, y + t * 0.48, x - t * 0.48, x + t * 0.48, 0.07, z_knee + 0.02, klow)
        sp(y - t * 0.75 * foot_len, y + t * 0.55, x - t * 0.62, x + t * 0.62, 0.0, 0.075, kfoot)
        if not self.lite:
            for dx in (-0.36, 0.0, 0.36):
                sp(y - t * 0.75 * foot_len - 0.022, y - t * 0.75 * foot_len, x + t * dx - 0.022, x + t * dx + 0.022, 0.0, 0.05, toes)

    # ================================================================== GLYPTODON (Fernwood Jungle, day)
    # a giant armoured armadillo: a tall domed shell of light plates, a small helmeted head, a ringed spiky tail
    def geo_glyptodon(self):
        self.zc = self.hz = 0.48
        self.hf = self.f_head or 0.9
        legs = [(n, 0.27, -0.30 if n[0] == 'F' else 0.30, 0.34) for n in ('FL', 'FR', 'BL', 'BR')]
        self.hp = (-0.55, 0.33)
        self.bones = _rig(self.zc, (-0.44, 0.38), self.hp, self.hf, legs,
                          tail=[(0.48, 0.36), (0.66, 0.33), (0.85, 0.30), (1.04, 0.28)])
        self.pivot = (0, *self.hp)

    def build_glyptodon(self):
        K, L, side, lite = self.K, self.L, self.side, self.lite
        rows = [(-0.52, 0.52, 0.45, 0.20, 0.28, 'A4'),           # dark rim skirt
                (-0.50, 0.50, 0.465, 0.28, 0.46, 'A1'),
                (-0.47, 0.47, 0.435, 0.46, 0.62, 'A1'),
                (-0.41, 0.41, 0.37, 0.62, 0.75, 'A2'),
                (-0.32, 0.32, 0.28, 0.75, 0.85, 'A2'),
                (-0.19, 0.19, 0.16, 0.85, 0.91, 'A2')]
        self.layers('body', rows, 'body')
        L(-0.40, 0.40, 0.32, 0.17, 0.20, 'BE', 'body')                                             # belly
        # the shell's mosaic: rows of raised light plates, offset like a honeycomb
        bands = ((0.30, 0.44, 0.465, (-0.38, -0.23, -0.08, 0.08, 0.23, 0.38)),
                 (0.48, 0.60, 0.435, (-0.31, -0.155, 0.0, 0.155, 0.31)),
                 (0.64, 0.73, 0.37, (-0.25, -0.08, 0.08, 0.25)))
        for z0, z1, hw, ys in bands:
            for y in ys:
                side(y - 0.055, y + 0.055, hw, hw + 0.014, z0 + 0.015, z1 - 0.015, 'CR', 'body')
        for y, x, z in ((-0.25, 0.0, 0.85), (0.25, 0.0, 0.85), (0.0, 0.21, 0.85), (0.0, -0.21, 0.85), (0.0, 0.0, 0.91),
                        (-0.365, 0.0, 0.75), (0.365, 0.0, 0.75)):                                   # plates on top
            K.span(y - 0.045, y + 0.045, x - 0.045, x + 0.045, z, z + 0.015, 'CR', 'body')
        for y in (-0.53, 0.53):                                                                    # front / back lip
            L(y - 0.02, y + 0.02, 0.36, 0.24, 0.42, 'A3', 'body')
        # legs: short pillars under the rim
        for nm, x, y, zt in [(b[0][4:], abs(b[1][0]), b[1][1], b[1][2]) for b in self.bones if b[0].startswith('leg.')]:
            sx = -1 if nm.endswith('R') else 1
            sp = lambda y0, y1, a, c, z0, z1, k, b='leg.' + nm: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(y - 0.09, y + 0.09, x - 0.09, x + 0.09, 0.06, 0.30, 'A3')
            sp(y - 0.11, y + 0.09, x - 0.11, x + 0.11, 0.0, 0.07, 'A4')
            for dx in (-0.06, 0.0, 0.06):
                sp(y - 0.13, y - 0.11, x + dx - 0.02, x + dx + 0.02, 0.0, 0.04, 'CL')
        # neck + small helmeted head
        L(-0.58, -0.40, 0.11, 0.24, 0.42, 'A3', 'neck')
        py, pz = self.hp
        f = self.hf
        H = self.head(py, pz, f, 'blunt', w=0.15, h=0.22, L=0.26, teeth=False, ef=1.05)
        yf, yb, z1, skW = H['yf'], H['yb'], H['z1'], H['skW']
        L(yf + 0.03 * f, yb + 0.01 * f, skW + 0.014 * f, z1 - 0.02 * f, z1 + 0.05 * f, 'CR', 'head')   # bony cap
        for y in (yf + 0.09 * f, yf + 0.18 * f):
            L(y - 0.03 * f, y + 0.03 * f, skW * 0.5, z1 + 0.05 * f, z1 + 0.07 * f, 'CS', 'head')
        side(yb - 0.07 * f, yb - 0.02 * f, skW * 0.55, skW * 0.95, z1 + 0.01 * f, z1 + 0.08 * f, 'A3', 'head')   # ears
        # ringed tail and its spiky club
        for name, y0, y1, w, z0, z1 in (('tail1', 0.46, 0.67, 0.12, 0.27, 0.45), ('tail2', 0.66, 0.86, 0.095, 0.24, 0.39)):
            L(y0, y1, w, z0, z1, 'A1', name)
            L(y1 - 0.07, y1 - 0.01, w + 0.012, z0 - 0.01, z1 + 0.01, 'CR', name)
        L(0.85, 1.07, 0.12, 0.20, 0.38, 'A4', 'tail3')
        L(0.87, 1.05, 0.145, 0.23, 0.35, 'A3', 'tail3')
        for base, d in (((0.145, 0.96, 0.29), (1, 0.15, 0.25)), ((-0.145, 0.96, 0.29), (-1, 0.15, 0.25)),
                        ((0, 0.96, 0.38), (0, 0.15, 1)), ((0, 1.07, 0.29), (0, 1, 0.2))):
            self.spike(base, d, 0.11, 0.065, 'HO', 'HT', 'tail3')

    # ================================================================== SMILODON (Fernwood Jungle, night)
    # a sabre-toothed cat: high shoulders, sloping back, heavy front legs, huge fangs, bobtail
    def geo_sabre(self):
        self.zc = self.hz = 0.64
        self.hh, self.hw = 0.19, 0.17
        self.hf = self.f_head or 1.0
        z = self.zc
        legs = [('FL', 0.12, -0.30, z - 0.06), ('FR', 0.12, -0.30, z - 0.06), ('BL', 0.12, 0.30, z - 0.06), ('BR', 0.12, 0.30, z - 0.06)]
        self.hp = (-0.62, z + 0.16)
        self.bones = _rig(z, (-0.42, z + 0.08), self.hp, self.hf, legs, tail=[(0.42, z + 0.10), (0.62, z + 0.02)])
        self.pivot = (0, *self.hp)

    def build_sabre(self):
        K, L, side, lite = self.K, self.L, self.side, self.lite
        zc, hh, hw = self.zc, self.hh, self.hw
        self.layers('body', [(-0.44, 0.42, hw, zc - hh, zc + hh, 'A1'), (-0.38, 0.36, hw + 0.025, zc - hh * 0.7, zc + hh * 0.6, 'A3'),
                             (-0.40, 0.36, hw * 0.75, zc + hh, zc + hh + 0.04, 'A2')], 'body')
        L(-0.44, -0.10, hw * 0.92, zc + hh, zc + hh + 0.08, 'A1', 'body')                          # shoulder hump
        L(-0.40, -0.14, hw * 0.6, zc + hh + 0.08, zc + hh + 0.11, 'A2', 'body')
        L(-0.50, -0.42, hw * 0.85, zc - hh * 0.9, zc + hh * 0.8, 'A1', 'body')                     # chest
        L(-0.51, -0.44, hw * 0.6, zc - hh * 0.95, zc + hh * 0.3, 'BE', 'body')
        L(-0.36, 0.30, hw * 0.7, zc - hh - 0.03, zc - hh, 'BE', 'body')                            # belly
        for y0, y1 in ((-0.30, -0.24), (-0.10, -0.04), (0.10, 0.16), (0.28, 0.33)):               # dark stripes
            self.stripe('body', y0, y1, zc, 'body')
            L(y0 + 0.005, y1 - 0.005, hw * 0.55, zc + hh + (0.08 if y1 < -0.1 else 0.04), zc + hh + (0.09 if y1 < -0.1 else 0.05), 'LV', 'body')
        # legs: big front paws, back legs with a set-back hock
        for nm in ('FL', 'FR'):
            self.paw_leg(nm, 0.12, -0.30, 0.13, zc - 0.02, 0.32, kfoot='A2', foot_len=1.15)
        for nm in ('BL', 'BR'):
            sx = -1 if nm.endswith('R') else 1
            b = 'leg.' + nm
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(0.18, 0.44, 0.04, 0.20, 0.36, zc + 0.04, 'A1')                                      # thigh
            sp(0.32, 0.42, 0.06, 0.18, 0.08, 0.38, 'A3')                                           # hock, set back
            sp(0.20, 0.42, 0.05, 0.19, 0.0, 0.075, 'A2')                                           # paw
            if not lite:
                for dx in (0.07, 0.12, 0.17):
                    sp(0.18, 0.20, dx - 0.02, dx + 0.02, 0.0, 0.05, 'A4')
        L(-0.64, -0.38, 0.12, zc - 0.06, zc + 0.21, 'A1', 'neck')
        L(-0.62, -0.42, 0.085, zc - 0.09, zc - 0.06, 'BE', 'neck')
        py, pz = self.hp
        f = self.hf
        H = self.mface(py, pz, f, w=0.15, h=0.22, L=0.22, muzzle=(0.10, 0.10, 0.11), mcol='BE', nose='A4',
                       eye=(0.072, 0.045, 0.05), brow='angry')
        yf, yb, z0, z1, skW, ym = H['yf'], H['yb'], H['z0'], H['z1'], H['skW'], H['ym']
        for x0, x1, z, k in ((0.35, 0.85, 0.0, 'A1'), (0.45, 0.75, 0.05, 'A1')):                  # pointed ears
            side(yb - 0.10 * f, yb - 0.03 * f, skW * x0, skW * x1, z1 + z * f, z1 + (z + 0.05) * f, k, 'head')
        side(yb - 0.105 * f, yb - 0.10 * f, skW * 0.5, skW * 0.7, z1 + 0.01 * f, z1 + 0.06 * f, 'BE', 'head')
        side(yf + 0.05 * f, yb - 0.05 * f, skW + 0.02 * f, skW + 0.045 * f, z0 - 0.02 * f, z0 + 0.09 * f, 'BE', 'head')   # cheek ruff
        for sx in (1, -1):                                                                          # the sabres
            x = 0.055 * sx * f
            K.span(ym + 0.012 * f, ym + 0.052 * f, x - 0.022 * f, x + 0.022 * f, z0 - 0.15 * f, z0 + 0.01 * f, 'TE', 'head')
            K.span(ym + 0.020 * f, ym + 0.046 * f, x - 0.013 * f, x + 0.013 * f, z0 - 0.21 * f, z0 - 0.15 * f, 'TE', 'head')
        L(0.40, 0.60, 0.05, zc - 0.03, zc + 0.11, 'A1', 'tail1')                                   # bobtail
        L(0.58, 0.65, 0.04, zc - 0.05, zc + 0.05, 'A4', 'tail1')

    # ================================================================== GUMMY BEAR (Candy Land, day)
    # a big chunky jelly bear on all fours: round body, round ears, button nose, glossy highlights
    def geo_gummy(self):
        self.zc = self.hz = 0.56
        self.hf = self.f_head or 1.2
        z = self.zc
        legs = [('FL', 0.20, -0.25, z - 0.10), ('FR', 0.20, -0.25, z - 0.10), ('BL', 0.20, 0.25, z - 0.10), ('BR', 0.20, 0.25, z - 0.10)]
        self.hp = (-0.47, z + 0.18)
        self.bones = _rig(z, (-0.36, z + 0.10), self.hp, self.hf, legs, tail=[(0.40, z + 0.05), (0.50, z + 0.03)])
        self.pivot = (0, *self.hp)

    def build_gummy(self):
        K, L, side, lite = self.K, self.L, self.side, self.lite
        zc = self.zc
        self.layers('body', [(-0.40, 0.40, 0.26, zc - 0.27, zc + 0.22, 'A1'), (-0.35, 0.35, 0.295, zc - 0.21, zc + 0.14, 'A3'),
                             (-0.34, 0.34, 0.20, zc + 0.22, zc + 0.29, 'A2'), (-0.22, 0.22, 0.12, zc + 0.29, zc + 0.32, 'A2')], 'body')
        L(-0.445, -0.40, 0.20, zc - 0.20, zc + 0.15, 'A1', 'body')
        L(0.40, 0.445, 0.20, zc - 0.20, zc + 0.15, 'A1', 'body')
        L(-0.30, 0.30, 0.18, zc - 0.30, zc - 0.27, 'BE', 'body')                                   # belly
        L(-0.455, -0.445, 0.13, zc - 0.17, zc + 0.05, 'BE', 'body')                                # chest
        side(-0.22, -0.12, 0.295, 0.30, zc + 0.03, zc + 0.12, 'X3', 'body')                          # glossy shine
        side(-0.09, -0.05, 0.295, 0.30, zc + 0.08, zc + 0.12, 'X3', 'body')
        K.span(-0.18, -0.06, 0.06, 0.14, zc + 0.29, zc + 0.295, 'X3', 'body')
        for nm in ('FL', 'FR', 'BL', 'BR'):
            y = -0.25 if nm[0] == 'F' else 0.25
            self.paw_leg(nm, 0.20, y, 0.20, zc - 0.08, 0.20, kfoot='A3', toes='A4', kleg='A1', klow='A1')
            sx = -1 if nm.endswith('R') else 1
            K.span(y - 0.155, y - 0.15, 0.13 * sx, 0.27 * sx, 0.01, 0.06, 'BE', 'leg.' + nm)       # paw pad
        L(-0.50, -0.34, 0.15, zc - 0.10, zc + 0.24, 'A1', 'neck')
        py, pz = self.hp
        f = self.hf
        H = self.mface(py, pz, f, w=0.17, h=0.26, L=0.24, muzzle=(0.08, 0.09, 0.10), mcol='BE', nose='A4',
                       eye=(0.078, 0.05, 0.052), brow='flat')
        yb, z1, skW = H['yb'], H['z1'], H['skW']
        for sx in (1, -1):                                                                          # round ears (crossed boxes)
            cx = 0.12 * sx * f
            K.span(yb - 0.10 * f, yb - 0.03 * f, cx - 0.05 * f, cx + 0.05 * f, z1 - 0.01 * f, z1 + 0.09 * f, 'A1', 'head')
            K.span(yb - 0.09 * f, yb - 0.04 * f, cx - 0.065 * f, cx + 0.065 * f, z1 + 0.01 * f, z1 + 0.07 * f, 'A1', 'head')
            K.span(yb - 0.105 * f, yb - 0.10 * f, cx - 0.03 * f, cx + 0.03 * f, z1 + 0.01 * f, z1 + 0.06 * f, 'BE', 'head')
        K.span(H['yf'] + 0.05 * f, H['yf'] + 0.11 * f, -0.10 * f, -0.04 * f, z1 + 0.03 * f, z1 + 0.035 * f, 'X3', 'head')   # shine
        L(0.40, 0.49, 0.075, zc - 0.03, zc + 0.10, 'A2', 'tail1')

    # ================================================================== JELLY BAT (Candy Land, night)
    # a grape-gummy vampire bat: round furry body, huge ears, little fangs, ribbed membrane wings
    def geo_bat(self):
        self.hz = self.zc = 0.35
        self.hh, self.hw = 0.12, 0.12
        zc = self.zc
        self.nb = (-0.16, zc + 0.05)
        self.nt = (-0.23, zc + 0.08)
        self.hf = self.f_head or 1.1
        py, pz = self.nt
        jz = pz - 0.09 * self.hf
        B = [('root', (0, 0, 0), (0, 0, 0.3), None),
             ('body', (0, 0, zc), (0, 0, zc + 0.15), 'root'),
             ('neck', (0, *self.nb), (0, py, pz), 'body'),
             ('head', (0, py, pz), (0, py, pz + 0.2), 'neck'),
             ('jaw', (0, py, jz), (0, py - 0.3 * self.hf, jz - 0.03), 'head')]
        for s, sx in (('L', 1), ('R', -1)):
            B += [('wing.' + s, (self.hw * sx, -0.04, zc + 0.05), ((self.hw + 0.8) * sx, -0.04, zc + 0.05), 'body'),
                  ('leg.' + s, (0.05 * sx, 0.10, zc - 0.06), (0.05 * sx, 0.10, zc - 0.28), 'root')]
        self.bones = B
        self.pivot = (0, py, pz)

    def build_bat(self):
        K, L, side, lite = self.K, self.L, self.side, self.lite
        zc, hh, hw = self.zc, self.hh, self.hw
        self.layers('body', [(-0.18, 0.18, hw, zc - hh, zc + hh, 'A1'), (-0.15, 0.15, hw + 0.015, zc - hh * 0.6, zc + hh * 0.6, 'A3'),
                             (-0.14, 0.13, hw * 0.7, zc + hh, zc + hh + 0.025, 'A2')], 'body')
        L(-0.19, -0.10, hw * 0.75, zc - hh * 0.8, zc + hh * 0.5, 'BE', 'body')                     # fluffy chest
        L(-0.12, 0.10, hw * 0.7, zc - hh - 0.02, zc - hh, 'BE', 'body')
        L(0.16, 0.21, hw * 0.4, zc - hh * 0.5, zc + hh * 0.2, 'A3', 'body')                         # stub tail
        L(-0.22, -0.12, 0.06, zc - 0.03, zc + 0.10, 'A1', 'neck')
        py, pz = self.nt
        f = self.hf
        H = self.mface(py, pz, f, w=0.13, h=0.21, L=0.18, muzzle=(0.05, 0.065, 0.075), mcol='A1', nose='A4',
                       eye=(0.068, 0.05, 0.05), brow=None)
        yf, yb, z0, z1, skW, ym = H['yf'], H['yb'], H['z0'], H['z1'], H['skW'], H['ym']
        L(ym - 0.02 * f, ym + 0.01 * f, 0.03 * f, z0 + 0.05 * f, z0 + 0.10 * f, 'A4', 'head')         # leaf nose, turned up
        for x0, x1, za, zb_ in ((0.25, 0.95, 0.0, 0.07), (0.35, 0.88, 0.07, 0.12), (0.48, 0.80, 0.12, 0.155)):   # big ears
            side(yb - 0.09 * f, yb - 0.02 * f, skW * x0, skW * x1, z1 + za * f, z1 + zb_ * f, 'A1', 'head')
        side(yb - 0.095 * f, yb - 0.09 * f, skW * 0.45, skW * 0.78, z1 + 0.02 * f, z1 + 0.11 * f, 'WM', 'head')
        for sx in (1, -1):                                                                          # little fangs
            x = 0.03 * sx * f
            K.span(ym + 0.005 * f, ym + 0.025 * f, x - 0.012 * f, x + 0.012 * f, z0 - 0.06 * f, z0 + 0.005 * f, 'TE', 'head')
        # wings: arm along the front edge, three long fingers fanned back, membrane between, scalloped back edge
        segs = ((0.00, 0.22, 0.34), (0.22, 0.42, 0.29), (0.42, 0.58, 0.22), (0.58, 0.72, 0.12))
        fingers = (0.22, 0.42, 0.58)
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'wing.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.09, -0.01, hw - 0.01, hw + 0.24, zc + 0.02, zc + 0.08, 'A1')                     # arm
            sp(-0.08, -0.01, hw + 0.24, hw + 0.46, zc + 0.03, zc + 0.07, 'A3')                     # forearm
            sp(-0.07, -0.02, hw + 0.46, hw + 0.74, zc + 0.035, zc + 0.065, 'A3')                   # long finger
            sp(-0.12, -0.08, hw + 0.40, hw + 0.46, zc + 0.03, zc + 0.07, 'CL')                     # thumb claw
            for x0, x1, ch in segs:
                sp(-0.01, ch - 0.04, hw + x0, hw + x1, zc + 0.04, zc + 0.058, 'WM')
                sp(ch - 0.04, ch, hw + x0 + 0.02, hw + x1 - 0.02, zc + 0.039, zc + 0.059, 'WE')   # scallops
            for x in fingers:
                ch = max(c for x0, x1, c in segs if x0 <= x + 1e-6 <= x1 + 1e-6)
                sp(-0.01, ch, hw + x - 0.012, hw + x + 0.012, zc + 0.036, zc + 0.062, 'A3')
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'leg.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(0.06, 0.13, 0.03, 0.08, zc - 0.17, zc - 0.05, 'A3')
            sp(0.03, 0.13, 0.025, 0.085, zc - 0.20, zc - 0.17, 'A4')
            sp(0.0, 0.03, 0.035, 0.075, zc - 0.20, zc - 0.185, 'CL')

    # ================================================================== SQUEAKY TOAD (Toy Box, day)
    # a rubber toy toad with a wind-up key: wide squat body, bulging eyes on top, big folded back legs, painted spots
    def geo_toad(self):
        self.zc = self.hz = 0.30
        self.hf = self.f_head or 1.0
        z = self.zc
        legs = [('FL', 0.24, -0.18, z - 0.04), ('FR', 0.24, -0.18, z - 0.04), ('BL', 0.29, 0.20, z), ('BR', 0.29, 0.20, z)]
        self.hp = (-0.30, z + 0.07)
        ztop = z + 0.22
        self.bones = _rig(z, (-0.22, z + 0.05), self.hp, self.hf, legs, jaw_drop=0.06,
                          extra=[('key', (0, 0.10, ztop), (0, 0.10, ztop + 0.3), 'body')])
        self.pivot = (0, *self.hp)

    def build_toad(self):
        K, L, side, lite = self.K, self.L, self.side, self.lite
        zc = self.zc
        ztop = zc + 0.22
        self.layers('body', [(-0.34, 0.36, 0.32, zc - 0.16, zc + 0.12, 'A1'), (-0.29, 0.32, 0.35, zc - 0.12, zc + 0.06, 'A3'),
                             (-0.28, 0.32, 0.24, zc + 0.12, zc + 0.19, 'A2'), (-0.12, 0.25, 0.14, zc + 0.19, ztop, 'A2')], 'body')
        L(-0.30, 0.30, 0.26, zc - 0.19, zc - 0.16, 'BE', 'body')                                   # belly
        for y, x, w, z in ((-0.06, 0.07, 0.035, ztop), (0.18, -0.06, 0.035, ztop), (-0.20, 0.13, 0.05, zc + 0.19),
                           (0.04, -0.19, 0.045, zc + 0.19), (0.26, 0.18, 0.04, zc + 0.19), (-0.18, -0.17, 0.04, zc + 0.19)):
            K.span(y - w, y + w, x - w, x + w, z, z + 0.008, 'LV', 'body')                         # painted spots
        for sx in (1, -1):
            K.span(-0.08, 0.04, (0.35) * sx, (0.356) * sx, zc - 0.06, zc + 0.02, 'LV', 'body')
        self.key(0.10, ztop, 0.7)
        # front legs: small, splayed
        for nm in ('FL', 'FR'):
            sx = -1 if nm.endswith('R') else 1
            b = 'leg.' + nm
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.22, -0.14, 0.20, 0.28, 0.04, zc - 0.04, 'A3')
            sp(-0.26, -0.12, 0.18, 0.32, 0.0, 0.04, 'A2')
            for dx in (0.19, 0.25, 0.31):
                sp(-0.29, -0.26, dx - 0.018, dx + 0.018, 0.0, 0.03, 'A3')
        # back legs: big folded thigh, shin tucked under, long webbed foot
        for nm in ('BL', 'BR'):
            sx = -1 if nm.endswith('R') else 1
            b = 'leg.' + nm
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(0.10, 0.34, 0.24, 0.40, 0.08, zc + 0.06, 'A1')                                      # thigh
            sp(0.12, 0.32, 0.40, 0.41, 0.12, zc + 0.02, 'A3')
            sp(0.04, 0.30, 0.30, 0.44, 0.03, 0.10, 'A3')                                           # shin
            sp(-0.10, 0.14, 0.32, 0.46, 0.0, 0.035, 'A2')                                          # long foot
            for dx in (0.30, 0.39, 0.48):
                sp(-0.15, -0.10, dx - 0.025, dx + 0.025, 0.0, 0.03, 'A2')
        side(-0.25, 0.28, 0.32, 0.352, zc - 0.16, zc - 0.10, 'BE', 'body')                         # yellow belly band
        L(-0.30, -0.20, 0.18, zc - 0.10, zc + 0.10, 'A1', 'neck')
        # head: wide and flat, two big bulging eyes on top, a huge smile, rosy cheeks
        yf, yb = -0.47, -0.22
        z0, z1 = 0.27, 0.43
        L(yf, yb, 0.25, z0, z1, 'A1', 'head')
        L(yf + 0.03, yb - 0.02, 0.22, z1, z1 + 0.025, 'A2', 'head')
        L(yf + 0.02, yb - 0.02, 0.26, z0 + 0.02, z1 - 0.04, 'A3', 'head')
        L(yf - 0.004, yb - 0.08, 0.255, z0 + 0.035, z0 + 0.05, 'MO', 'head')                       # big wide smile
        for sx in (1, -1):
            K.span(yf - 0.008, yf - 0.004, 0.03 * sx, 0.06 * sx, z1 - 0.06, z1 - 0.035, 'EY', 'head')     # nostrils
            K.span(yf - 0.006, yf - 0.002, 0.16 * sx, 0.225 * sx, z0 + 0.06, z0 + 0.10, 'X2', 'head')      # rosy cheeks
            ex = 0.15 * sx
            K.span(-0.41, -0.27, ex - 0.095, ex + 0.095, z1, z1 + 0.13, 'A1', 'head')                     # eye bumps
            K.span(-0.40, -0.28, ex - 0.08, ex + 0.08, z1 + 0.13, z1 + 0.155, 'A2', 'head')
        self.eyes_front(-0.41, 0.15, z1 + 0.025, z1 + 0.125, 0.068, 'head', brow=None, d=0.016)
        L(yf + 0.005, yb, 0.24, 0.20, z0 + 0.03, 'BE', 'jaw')                                       # lower lip + squeaky throat
        L(yf + 0.06, yb - 0.02, 0.18, 0.17, 0.20, 'BE', 'jaw')

    # ================================================================== shared UPRIGHT body (robot, yeti, golem)
    def upright_legs(self, lx, hip, tw, kth='A1', ksh='A3', kfoot='A2', foot=(0.13, 0.09, 0.09), toes=None, cuff=None):
        K = self.K
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'leg.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-tw, tw, lx - tw, lx + tw, hip * 0.42, hip + 0.02, kth)                              # thigh
            sp(-tw * 0.85, tw * 0.85, lx - tw * 0.85, lx + tw * 0.85, foot[2] - 0.01, hip * 0.45, ksh)   # shin
            if cuff:
                sp(-tw * 1.05, tw * 1.05, lx - tw * 1.05, lx + tw * 1.05, hip * 0.38, hip * 0.5, cuff)
            sp(-foot[0] - 0.04, foot[1], lx - tw * 1.1, lx + tw * 1.1, 0.0, foot[2], kfoot)          # foot
            if toes:
                for dx in (-0.6, 0.0, 0.6):
                    sp(-foot[0] - 0.065, -foot[0] - 0.04, lx + tw * dx - 0.02, lx + tw * dx + 0.02, 0.0, 0.04, toes)

    # ================================================================== TIN ROBOT (Toy Box, night)
    # a wind-up tin robot: boxy body with a dial chest, square head with glowing eyes and an antenna, clamp hands
    def geo_robot(self):
        self.hz = self.zc = hip = 0.42
        self.hip = hip
        self.hf = 1.0
        self.hp = (-0.02, 1.07)
        self.bones = _upright(hip, ((0.0, 0.99), (-0.02, 1.07)), self.hp, (0.30, 0.95), 0.50, 0.12,
                              extra=[('key', (0, 0.20, 1.0), (0, 0.20, 1.3), 'body')])
        self.pivot = (0, *self.hp)

    def build_robot(self):
        K, L, side, lite = self.K, self.L, self.side, self.lite
        hip = self.hip
        L(-0.12, 0.12, 0.18, hip - 0.07, hip + 0.08, 'A3', 'body')                                 # hips
        L(-0.17, 0.15, 0.25, hip + 0.08, 0.98, 'A1', 'body')                                       # torso
        L(-0.15, 0.13, 0.265, hip + 0.14, 0.92, 'A3', 'body')
        L(-0.175, 0.155, 0.27, hip + 0.06, hip + 0.13, 'A4', 'body')                              # belt
        L(-0.185, -0.17, 0.19, 0.60, 0.93, 'BE', 'body')                                           # chest plate
        L(-0.19, -0.185, 0.10, 0.70, 0.86, 'CR', 'body')                                           # dial
        L(-0.195, -0.19, 0.06, 0.74, 0.82, 'CS', 'body')
        K.span(-0.20, -0.195, -0.006, 0.006, 0.76, 0.84, 'X2', 'body')                             # dial needle
        for z in (0.50, 0.535, 0.57):                                                             # grille
            L(-0.18, -0.17, 0.12, z, z + 0.018, 'A4', 'body')
        for x in (-0.16, 0.16):                                                                    # rivets
            for z in (0.63, 0.90):
                K.span(-0.193, -0.185, x - 0.012, x + 0.012, z - 0.012, z + 0.012, 'A4', 'body')
        side(-0.11, 0.11, 0.25, 0.33, 0.85, 1.00, 'A3', 'body')                                   # shoulder caps
        side(-0.09, 0.09, 0.25, 0.32, 1.00, 1.02, 'A2', 'body')
        L(0.15, 0.17, 0.16, 0.55, 0.88, 'A3', 'body')                                              # back plate
        self.key(0.20, 0.98, 0.95)
        L(-0.05, 0.05, 0.06, 0.98, 1.06, 'A4', 'neck')                                             # neck
        # square head: glowing eyes, mouth grille on the jaw, ear bolts, antenna with a glowing ball
        L(-0.14, 0.12, 0.15, 1.08, 1.30, 'A1', 'head')
        L(-0.12, 0.10, 0.13, 1.30, 1.32, 'A2', 'head')
        L(-0.12, 0.10, 0.155, 1.10, 1.28, 'A3', 'head')
        self.eyes_front(-0.14, 0.065, 1.17, 1.25, 0.042, 'head', glow=True, brow=None, d=0.018)
        L(-0.145, -0.14, 0.13, 1.255, 1.27, 'A4', 'head')                                         # visor brow
        side(-0.04, 0.04, 0.15, 0.18, 1.15, 1.23, 'X1', 'head')                                   # ear bolts
        side(-0.025, 0.025, 0.18, 0.195, 1.17, 1.21, 'X1', 'head')
        L(-0.01, 0.01, 0.01, 1.32, 1.43, 'A4', 'head')                                             # antenna
        L(-0.028, 0.028, 0.028, 1.43, 1.486, 'GX', 'head')
        L(-0.145, 0.10, 0.13, 1.04, 1.10, 'A3', 'jaw')                                             # jaw with the grille
        for x in (-0.07, -0.025, 0.025, 0.07):
            K.span(-0.15, -0.145, x - 0.012, x + 0.012, 1.055, 1.09, 'TE', 'jaw')
        # arms: shoulder ball, upper arm, elbow, forearm with a red band, clamp hand
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'arm.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.05, 0.05, 0.27, 0.36, 0.68, 0.90, 'A1')
            sp(-0.055, 0.055, 0.265, 0.365, 0.62, 0.68, 'A4')                                     # elbow
            sp(-0.06, 0.06, 0.27, 0.36, 0.44, 0.62, 'A3')
            sp(-0.065, 0.065, 0.265, 0.365, 0.52, 0.56, 'X2')                                     # red band
            sp(-0.08, 0.06, 0.26, 0.37, 0.34, 0.44, 'A2')                                          # hand
            sp(-0.10, -0.06, 0.26, 0.29, 0.26, 0.36, 'A4')                                         # clamp fingers
            sp(-0.10, -0.06, 0.34, 0.37, 0.26, 0.36, 'A4')
        self.upright_legs(0.12, hip, 0.065, kth='A3', ksh='A1', kfoot='A2', foot=(0.13, 0.09, 0.09))
        for sx in (1, -1):                                                                          # knees + red toe caps
            K.span(-0.07, 0.07, (0.12 - 0.07) * sx, (0.12 + 0.07) * sx, 0.17, 0.21, 'A4', 'leg.' + ('L' if sx > 0 else 'R'))
            K.span(-0.18, -0.13, (0.12 - 0.07) * sx, (0.12 + 0.07) * sx, 0.0, 0.095, 'X2', 'leg.' + ('L' if sx > 0 else 'R'))

    # ================================================================== WOOLLY RHINO (Ice Age, day)
    # shaggy shoulder hump, fur skirt, long low head with a huge front horn, snow on its back
    def geo_rhino(self):
        self.zc = self.hz = 0.58
        self.hf = self.f_head or 1.12
        z = self.zc
        legs = [(n, 0.21, -0.30 if n[0] == 'F' else 0.30, z - 0.10) for n in ('FL', 'FR', 'BL', 'BR')]
        self.hp = (-0.62, z - 0.04)
        self.bones = _rig(z, (-0.46, z + 0.06), self.hp, self.hf, legs, tail=[(0.50, z + 0.06), (0.66, z - 0.04)])
        self.pivot = (0, *self.hp)

    def build_rhino(self):
        K, L, side, lite = self.K, self.L, self.side, self.lite
        zc = self.zc
        self.layers('body', [(-0.50, 0.50, 0.29, zc - 0.25, zc + 0.24, 'A1'), (-0.44, 0.46, 0.32, zc - 0.19, zc + 0.14, 'A3'),
                             (-0.46, 0.46, 0.21, zc + 0.24, zc + 0.29, 'A2')], 'body')
        L(-0.46, -0.06, 0.23, zc + 0.29, zc + 0.39, 'A1', 'body')                                  # woolly hump
        L(-0.40, -0.12, 0.15, zc + 0.39, zc + 0.43, 'A2', 'body')
        L(-0.37, -0.15, 0.12, zc + 0.43, zc + 0.455, 'X2', 'body')                                 # snow on the hump
        L(0.0, 0.40, 0.16, zc + 0.29, zc + 0.305, 'X2', 'body')
        side(-0.48, 0.48, 0.30, 0.335, zc - 0.33, zc - 0.08, 'X1', 'body')                         # fur skirt
        for y in (-0.34, -0.10, 0.14, 0.38):
            side(y - 0.06, y + 0.06, 0.31, 0.345, zc - 0.37, zc - 0.30, 'X1', 'body')
        L(-0.57, -0.48, 0.20, zc - 0.36, zc + 0.12, 'X1', 'body')                                  # chest beard
        L(-0.40, 0.40, 0.21, zc - 0.28, zc - 0.25, 'BE', 'body')
        for nm in ('FL', 'FR', 'BL', 'BR'):
            y = -0.30 if nm[0] == 'F' else 0.30
            sx = -1 if nm.endswith('R') else 1
            b = 'leg.' + nm
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(y - 0.11, y + 0.11, 0.10, 0.32, 0.24, zc - 0.15, 'A1')
            sp(y - 0.13, y + 0.13, 0.08, 0.34, 0.22, 0.30, 'X1')                                    # fur cuff
            sp(y - 0.09, y + 0.09, 0.12, 0.30, 0.06, 0.24, 'A3')
            sp(y - 0.11, y + 0.10, 0.10, 0.32, 0.0, 0.07, 'A4')
            for dx in (0.14, 0.21, 0.28):
                sp(y - 0.13, y - 0.11, dx - 0.025, dx + 0.025, 0.0, 0.045, 'CL')
        L(-0.66, -0.44, 0.16, zc - 0.20, zc + 0.20, 'A1', 'neck')
        L(-0.64, -0.46, 0.17, zc + 0.05, zc + 0.22, 'X1', 'neck')
        py, pz = self.hp
        f = self.hf
        H = self.head(py, pz, f, 'blunt', w=0.14, h=0.24, L=0.36, teeth=False, ef=1.05)
        yb, z0, z1, skW, ysn = H['yb'], H['z0'], H['z1'], H['skW'], H['ysn']
        self.spike((0, ysn + 0.07 * f, z0 + 0.17 * f), (0, -0.42, 1), 0.52 * f, 0.15 * f, 'HO', 'HT', 'head')   # the big horn
        self.spike((0, ysn + 0.24 * f, z0 + 0.21 * f), (0, -0.2, 1), 0.17 * f, 0.085 * f, 'HO', 'HT', 'head')
        side(yb - 0.07 * f, yb, skW * 0.45, skW * 1.0, z1, z1 + 0.08 * f, 'A3', 'head')            # ears
        side(yb - 0.06 * f, yb - 0.01 * f, skW * 0.55, skW * 0.9, z1 + 0.08 * f, z1 + 0.11 * f, 'X1', 'head')
        L(yb - 0.12 * f, yb + 0.02 * f, skW * 0.55, z1, z1 + 0.06 * f, 'X1', 'head')                 # fur tuft + snow
        L(yb - 0.09 * f, yb - 0.01 * f, skW * 0.35, z1 + 0.06 * f, z1 + 0.08 * f, 'X2', 'head')
        L(0.48, 0.66, 0.05, zc - 0.06, zc + 0.08, 'A1', 'tail1')
        L(0.64, 0.72, 0.06, zc - 0.12, zc + 0.02, 'X1', 'tail1')

    # ================================================================== YETI (Ice Age, night)
    # a big friendly-scary snow ape: shaggy white fur, pale blue face, hands and feet, little horns, two big teeth
    def geo_yeti(self):
        self.hz = self.zc = hip = 0.40
        self.hip = hip
        self.hf = 1.0
        self.hp = (-0.06, 0.98)
        self.bones = _upright(hip, ((-0.02, 0.88), (-0.06, 0.98)), self.hp, (0.33, 0.90), 0.60, 0.14)
        self.pivot = (0, *self.hp)

    def build_yeti(self):
        K, L, side, lite = self.K, self.L, self.side, self.lite
        hip = self.hip
        L(-0.16, 0.16, 0.24, hip - 0.10, hip + 0.10, 'A1', 'body')
        L(-0.20, 0.18, 0.30, hip + 0.05, 0.90, 'A1', 'body')                                       # barrel chest
        L(-0.16, 0.14, 0.33, hip + 0.14, 0.80, 'A3', 'body')
        L(-0.215, -0.20, 0.20, hip + 0.06, 0.40, 'A2', 'body')                                     # shaggy belly fringe
        for x in (-0.14, 0.0, 0.14):
            K.span(-0.22, -0.20, x - 0.05, x + 0.05, hip - 0.02, hip + 0.06, 'A2', 'body')
        L(-0.19, 0.17, 0.32, 0.84, 0.97, 'A2', 'body')                                             # shaggy mantle
        for y, z in ((-0.12, 0.62), (0.04, 0.50), (0.10, 0.72)):                                 # fur tufts sticking out
            side(y - 0.05, y + 0.05, 0.33, 0.36, z - 0.06, z + 0.03, 'A3', 'body')
        L(-0.10, 0.10, 0.20, 0.97, 1.0, 'A2', 'body')
        L(-0.12, 0.04, 0.12, 0.86, 0.96, 'A1', 'neck')
        # head: fur skull, pale blue face, eyes, brow, horns; the jaw has two big teeth
        L(-0.17, 0.06, 0.15, 0.94, 1.19, 'A1', 'head')
        L(-0.15, 0.04, 0.12, 1.19, 1.23, 'A2', 'head')
        L(-0.18, -0.17, 0.115, 0.98, 1.13, 'BE', 'head')                                           # face
        self.eyes_front(-0.18, 0.055, 1.05, 1.11, 0.042, 'head', brow=None, d=0.016)
        L(-0.20, -0.18, 0.13, 1.115, 1.15, 'A2', 'head')                                           # fur brow
        L(-0.19, -0.18, 0.025, 1.01, 1.04, 'A4', 'head')                                           # nose
        for sx in (1, -1):
            self.spike((0.11 * sx, -0.06, 1.19), (0.7 * sx, 0.1, 0.8), 0.13, 0.06, 'HO', 'HT', 'head')
        L(-0.185, -0.02, 0.105, 0.90, 0.98, 'BE', 'jaw')                                           # lower face
        L(-0.186, -0.175, 0.08, 0.968, 0.976, 'MO', 'jaw')
        for sx in (1, -1):
            K.span(-0.19, -0.18, (0.04) * sx, (0.075) * sx, 0.976, 1.01, 'TE', 'jaw')               # two big teeth
        # long shaggy arms with big pale hands and dark claws
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'arm.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.08, 0.08, 0.29, 0.43, 0.62, 0.93, 'A1')
            sp(-0.09, 0.09, 0.30, 0.45, 0.56, 0.66, 'A3')                                          # elbow fur
            sp(-0.08, 0.08, 0.30, 0.44, 0.38, 0.58, 'A1')
            sp(-0.10, 0.07, 0.29, 0.45, 0.22, 0.38, 'BE')                                          # hand
            for dx in (0.31, 0.37, 0.43):
                sp(-0.12, -0.08, dx - 0.018, dx + 0.018, 0.20, 0.25, 'CL')
        self.upright_legs(0.14, hip, 0.11, kth='A1', ksh='A1', kfoot='BE', foot=(0.18, 0.10, 0.07), toes='CL', cuff='A3')

    # ================================================================== EMBER HOG (Magma Fields, day)
    # an entelodont "hell pig": huge warty head, tusks, humped shoulders with a mane of hot bristles, lava cracks
    def geo_hog(self):
        self.zc = self.hz = 0.60
        self.hf = self.f_head or 1.3
        z = self.zc
        legs = [(n, 0.14, -0.28 if n[0] == 'F' else 0.28, z - 0.08) for n in ('FL', 'FR', 'BL', 'BR')]
        self.hp = (-0.56, z + 0.02)
        self.bones = _rig(z, (-0.42, z + 0.08), self.hp, self.hf, legs, tail=[(0.42, z + 0.10), (0.58, z + 0.0)])
        self.pivot = (0, *self.hp)

    def build_hog(self):
        K, L, side, lite = self.K, self.L, self.side, self.lite
        zc = self.zc
        self.layers('body', [(-0.44, 0.42, 0.20, zc - 0.20, zc + 0.18, 'A1'), (-0.38, 0.36, 0.225, zc - 0.14, zc + 0.10, 'A3'),
                             (-0.40, 0.36, 0.14, zc + 0.18, zc + 0.22, 'A2')], 'body')
        L(-0.44, -0.04, 0.17, zc + 0.22, zc + 0.32, 'A1', 'body')                                  # shoulder hump
        L(-0.40, -0.08, 0.11, zc + 0.32, zc + 0.36, 'A2', 'body')
        for i, y in enumerate((-0.38, -0.29, -0.20, -0.11, -0.02, 0.08)):                         # mane of hot bristles
            ztop = zc + (0.36 if -0.40 < y < -0.08 else 0.22 if y > 0.0 else 0.32)
            self.spike((0, y, ztop - 0.01), (0, 0.45, 1), 0.13 if i < 5 else 0.09, 0.055, 'LV', 'LY', 'body')
        for y0, y1 in ((-0.26, -0.21), (-0.02, 0.03), (0.20, 0.25)):                              # lava cracks
            self.stripe('body', y0, y1, zc - 0.12, 'body')
        L(-0.34, 0.30, 0.14, zc - 0.23, zc - 0.20, 'BE', 'body')
        for nm in ('FL', 'FR', 'BL', 'BR'):
            y = -0.28 if nm[0] == 'F' else 0.28
            sx = -1 if nm.endswith('R') else 1
            b = 'leg.' + nm
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(y - 0.09, y + 0.09, 0.05, 0.23, 0.28, zc - 0.06, 'A1')
            sp(y - 0.07, y + 0.07, 0.07, 0.21, 0.06, 0.30, 'A3')
            sp(y - 0.09, y + 0.07, 0.06, 0.135, 0.0, 0.07, 'A4')                                   # cloven hoof
            sp(y - 0.09, y + 0.07, 0.145, 0.22, 0.0, 0.07, 'A4')
        L(-0.60, -0.40, 0.13, zc - 0.12, zc + 0.20, 'A1', 'neck')
        py, pz = self.hp
        f = self.hf
        H = self.head(py, pz, f, 'normal', w=0.13, h=0.24, L=0.30, teeth=False, glow=True, ef=1.0)
        yf, z0, z1, skW, ysn, sw = H['yf'], H['z0'], H['z1'], H['skW'], H['ysn'], H['sw']
        L(ysn - 0.045 * f, ysn + 0.01 * f, sw * 1.05, z0 + 0.02 * f, z0 + 0.19 * f, 'BE', 'head')   # pig snout
        side(ysn - 0.05 * f, ysn - 0.045 * f, sw * 0.22, sw * 0.62, z0 + 0.07 * f, z0 + 0.13 * f, 'EY', 'head')
        side(yf + 0.08 * f, yf + 0.20 * f, skW, skW + 0.045 * f, z0 - 0.05 * f, z0 + 0.07 * f, 'A3', 'head')   # warty cheek knobs
        side(yf - 0.08 * f, yf + 0.0 * f, sw, sw + 0.03 * f, z0 + 0.10 * f, z0 + 0.16 * f, 'A3', 'head')
        side(H['yb'] - 0.08 * f, H['yb'] - 0.01 * f, skW * 0.5, skW * 0.9, z1, z1 + 0.07 * f, 'A3', 'head')   # small ears
        for sx in (1, -1):                                                                          # tusks
            self.spike((sw * 0.95 * sx, ysn + 0.05 * f, z0 - 0.03 * f), (0.35 * sx, -0.25, 1), 0.22 * f, 0.075 * f, 'HO', 'HT', 'jaw')
        L(0.40, 0.56, 0.035, zc + 0.0, zc + 0.10, 'A1', 'tail1')
        L(0.54, 0.62, 0.05, zc - 0.06, zc + 0.04, 'LV', 'tail1')

    # ================================================================== MAGMA GOLEM (Magma Fields, night)
    # a walking heap of basalt: glowing core in its chest, lava cracks, a small head under a heavy brow, huge fists
    def geo_golem(self):
        self.hz = self.zc = hip = 0.36
        self.hip = hip
        self.hf = 1.0
        self.hp = (-0.08, 0.98)
        self.bones = _upright(hip, ((-0.02, 0.90), (-0.08, 0.98)), self.hp, (0.38, 0.92), 0.74, 0.15)
        self.pivot = (0, *self.hp)

    def build_golem(self):
        K, L, side, lite = self.K, self.L, self.side, self.lite
        hip = self.hip
        L(-0.15, 0.15, 0.22, hip - 0.08, hip + 0.10, 'A3', 'body')
        L(-0.22, 0.20, 0.30, hip + 0.06, 0.92, 'A1', 'body')                                       # rock torso
        L(-0.24, -0.20, 0.27, 0.62, 0.88, 'A2', 'body')                                            # chest slab
        L(-0.235, -0.20, 0.22, hip + 0.10, 0.60, 'A3', 'body')
        L(-0.25, -0.24, 0.095, 0.68, 0.84, 'LV', 'body')                                           # core ring
        L(-0.255, -0.25, 0.06, 0.71, 0.81, 'GX', 'body')                                           # glowing core
        L(-0.255, -0.25, 0.08, 0.73, 0.79, 'GX', 'body')
        for x0, x1, z0, z1 in ((0.0, 0.016, 0.44, 0.68), (0.10, 0.116, 0.50, 0.62), (-0.14, -0.124, 0.46, 0.60)):   # cracks down the front
            K.span(-0.243, -0.235, x0 - 0.008, x1 - 0.008, z0, z1, 'LV', 'body')
        for y0, y1, z0, z1 in ((-0.10, -0.084, 0.48, 0.80), (0.06, 0.076, 0.56, 0.84)):          # cracks on the sides
            side(y0, y1, 0.30, 0.305, z0, z1, 'LV', 'body')
        side(-0.15, 0.15, 0.26, 0.45, 0.82, 1.04, 'A1', 'body')                                   # boulder shoulders
        side(-0.12, 0.12, 0.28, 0.42, 1.04, 1.08, 'A2', 'body')
        side(-0.02, 0.0, 0.40, 0.452, 0.86, 1.0, 'LV', 'body')
        for y, h in ((0.02, 0.14), (0.12, 0.11)):                                                 # obsidian back spikes
            for x in (-0.12, 0.12):
                self.spike((x, y + 0.08, 0.92), (x * 2, 0.6, 1), h, 0.07, 'A4', 'A4', 'body')
        L(-0.10, 0.06, 0.12, 0.86, 0.98, 'A3', 'neck')
        # head: a small block sunk between the shoulders, heavy brow, glowing eye slits, a molten mouth
        L(-0.16, 0.04, 0.12, 0.94, 1.12, 'A1', 'head')
        L(-0.14, 0.02, 0.10, 1.12, 1.15, 'A2', 'head')
        L(-0.185, -0.16, 0.13, 1.065, 1.11, 'A4', 'head')                                          # brow
        self.eyes_front(-0.16, 0.055, 1.025, 1.06, 0.04, 'head', glow=True, brow=None, d=0.014)
        L(-0.155, -0.10, 0.07, 0.945, 0.955, 'GL', 'head')                                         # molten mouth
        L(-0.165, 0.02, 0.11, 0.88, 0.945, 'A3', 'jaw')
        # massive arms and fists
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'arm.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.10, 0.10, 0.32, 0.48, 0.60, 0.94, 'A1')
            sp(-0.02, 0.0, 0.48, 0.485, 0.66, 0.86, 'LV')
            sp(-0.12, 0.12, 0.31, 0.50, 0.33, 0.60, 'A3')
            sp(-0.14, 0.12, 0.29, 0.52, 0.12, 0.34, 'A1')                                          # fist
            sp(-0.155, -0.14, 0.30, 0.51, 0.20, 0.32, 'A4')                                        # knuckles
            sp(-0.145, -0.13, 0.40, 0.41, 0.13, 0.20, 'LV')
        self.upright_legs(0.15, hip, 0.12, kth='A1', ksh='A3', kfoot='A4', foot=(0.17, 0.13, 0.09))


def setup(g, spec):
    d = Creature(spec)
    g['NAME'] = spec['name']
    g['STUDS'] = float(spec['size'])
    g['PALETTE'] = palette(spec['col'])
    g['GLOW'] = set(GLOW_KEYS)
    g['NOSTUD'] = ('EY', 'IR', 'WH', 'TE', 'CL', 'MO')
    g['BONES'] = d.bones
    g['HEAD'] = dict(scale=spec.get('head_scale', 1.15), pivot=d.pivot, bones=('head', 'jaw'))
    g['build'] = d.build
    g['CLIPS'] = dino_kit._clips('Quad', d.bones)
    g['PREVIEW'] = dict(target=(0, 0.15, d.hz * 0.9), ortho=spec.get('ortho', 3.6), shots=[], loop=None)
    g['DINO'] = d
