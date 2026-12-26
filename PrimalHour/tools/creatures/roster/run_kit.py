# run_kit.py - v178: the creatures of a survival run, in the same style as the rest of the roster (dino_kit + creature_kit).
# Two families:
#   the Husks   the pack of the Stalker. All of them carry his marks: a bone skull over the face, burning red eyes,
#               branching horns with glowing tips, violet glowing ribs and red rags (the cult's colour)
#   wild ones   dinosaurs (v179): Microceratus, Ouranosaurus, Styracosaurus, Deinonychus, Stegosaurus and the rare Moon Raptor
# Same units and helpers as creature_kit: metres, Z up, front -Y, span(y, x, z).
import math
import creature_kit
import dino_kit
from creature_kit import _rig, _upright


class RunCreature(creature_kit.Creature):
    # ================================================================== pieces of the Husks
    def head(self, *a, **kw):
        """dino_kit's biped asks for its head here: the pack gets the skull instead"""
        if self.T.get('Husk'):
            self.H = self.skull(a[0], a[1], a[2], horns=self.T.get('HornSize', 1.0), points=self.T.get('Points', 2), sn=self.T.get('Snout', 0.24),
                                w=self.T.get('SkullW', 0.13), hood=self.T.get('Hood', True))
            return self.H
        self.H = super().head(*a, **kw)
        return self.H

    def head_traits(self, H, bone='head'):
        if not self.T.get('Husk'):
            super().head_traits(H, bone)

    def antler(self, x, y, z, s, points=2, bone='head', out=0.55):
        """a pair of branching horns: a stem that bends up, side points, every point with a glowing tip"""
        K = self.K
        for sx in (1, -1):
            a = (x * sx, y, z)
            b = ((x + out * 0.20 * s) * sx, y + 0.07 * s, z + 0.13 * s)
            c = ((x + out * 0.42 * s) * sx, y + 0.05 * s, z + 0.30 * s)
            t = 0.05 * s
            K.limb(a, b, t, t, 'HO', bone, extend=t * 0.5)
            K.limb(b, c, t * 0.86, t * 0.86, 'HO', bone, extend=t * 0.4)
            self.spike(c, (0.25 * sx, -0.15, 1), 0.17 * s, t * 0.8, 'HO', 'GX', bone)
            self.spike(b, (0.25 * sx, -0.9, 0.75), 0.15 * s, t * 0.75, 'HO', 'GX', bone)
            if points > 2:
                m = tuple((p + q) / 2 for p, q in zip(b, c))
                self.spike(m, (1.0 * sx, 0.15, 0.7), 0.16 * s, t * 0.72, 'HO', 'GX', bone)
            if points > 3:
                self.spike(c, (0.95 * sx, 0.3, 0.55), 0.17 * s, t * 0.75, 'HO', 'GX', bone)

    def skull(self, py, pz, f, horns=1.0, points=2, w=0.13, h=0.23, L=0.28, sn=0.24, hood=True, bone='head', jawb='jaw'):
        """the pack's face: a bone skull with deep eye holes and burning eyes, bare teeth, a dark head behind it"""
        Lb, side = self.L, self.side
        yb = py + 0.08 * f
        yf = yb - L * f
        z0 = pz - 0.09 * f
        z1 = z0 + h * f
        skW = w * f
        Lb(yf + 0.05 * f, yb, skW * 0.94, z0 - 0.01 * f, z1 - 0.01 * f, 'A3', bone)                  # the dark head
        Lb(yf, yb - 0.09 * f, skW, z0 + 0.05 * f, z1, 'X5', bone)                                    # brain case
        Lb(yf + 0.02 * f, yb - 0.11 * f, skW * 0.7, z1, z1 + 0.025 * f, 'X5', bone)
        Lb(yf + 0.03 * f, yb - 0.10 * f, 0.012 * f, z1 + 0.02 * f, z1 + 0.032 * f, 'X6', bone)       # the seam on top
        side(yf + 0.03 * f, yb - 0.12 * f, skW * 0.55, skW + 0.015 * f, z0 - 0.005 * f, z0 + 0.05 * f, 'X6', bone)   # cheek bone
        snL, sw = sn * f, skW * 0.72
        Lb(yf - snL * 0.55, yf + 0.02 * f, sw, z0 + 0.015 * f, z0 + 0.15 * f, 'X5', bone)            # snout, two steps
        Lb(yf - snL, yf - snL * 0.5, sw * 0.8, z0 + 0.015 * f, z0 + 0.115 * f, 'X5', bone)
        Lb(yf - snL * 0.9, yf + 0.02 * f, sw * 0.35, z0 + 0.115 * f, z0 + 0.165 * f, 'X6', bone)     # nose ridge
        ysn = yf - snL
        side(ysn - 0.006 * f, ysn + 0.05 * f, sw * 0.18, sw * 0.6, z0 + 0.065 * f, z0 + 0.10 * f, 'X4', bone)   # nose holes
        side(yf - snL * 0.45, yf - snL * 0.05, sw - 0.002, sw + 0.004 * f, z0 + 0.07 * f, z0 + 0.105 * f, 'X6', bone)
        # eyes: a deep dark hole round the corner of the skull and one flat burning colour in it
        ea, eb, za, zb = yf + 0.015 * f, yf + 0.125 * f, z0 + 0.085 * f, z0 + 0.185 * f
        side(ea, eb, skW, skW + 0.008 * f, za, zb, 'EY', bone)
        side(ea + 0.022 * f, eb - 0.022 * f, skW + 0.008 * f, skW + 0.016 * f, za + 0.028 * f, zb - 0.028 * f, 'GE', bone)
        side(ea + 0.034 * f, eb - 0.034 * f, skW + 0.008 * f, skW + 0.016 * f, za + 0.016 * f, zb - 0.016 * f, 'GE', bone)
        side(yf - 0.008 * f, yf, skW * 0.42, skW, za + 0.03 * f, zb, 'EY', bone)
        side(yf - 0.015 * f, yf - 0.008 * f, skW * 0.56, skW * 0.88, za + 0.05 * f, zb - 0.02 * f, 'GE', bone)
        side(yf - 0.03 * f, eb + 0.01 * f, skW * 0.42, skW + 0.028 * f, zb, zb + 0.03 * f, 'X6', bone)          # angry brow
        side(yf - 0.034 * f, yf + 0.0 * f, skW * 0.12, skW * 0.5, zb - 0.025 * f, zb + 0.012 * f, 'X6', bone)
        # teeth
        for i in range(3 if self.lite else 4):
            y = ysn + (0.03 + i * 0.055) * f
            q = sw * 0.8 if y < yf - snL * 0.5 else sw
            side(y, y + 0.026 * f, q * 0.8, q + 0.002, z0 - (0.035 if i == 0 else 0.018) * f, z0 + 0.02 * f, 'TE', bone)
        if hood:                                                                                       # red rag round the back
            Lb(yb - 0.10 * f, yb + 0.035 * f, skW + 0.03 * f, z0 - 0.05 * f, z1 + 0.012 * f, 'X2', bone)
            Lb(yb - 0.085 * f, yb + 0.02 * f, skW * 0.75, z1 + 0.012 * f, z1 + 0.04 * f, 'X2', bone)
            Lb(yb - 0.112 * f, yb - 0.095 * f, skW + 0.036 * f, z0 - 0.055 * f, z1 + 0.018 * f, 'X3', bone)
            side(yb - 0.07 * f, yb + 0.02 * f, skW * 0.4, skW + 0.02 * f, z0 - 0.12 * f, z0 - 0.05 * f, 'X3', bone)
        if horns:
            self.antler(skW * 0.62, yb - 0.12 * f, z1 + 0.0 * f, horns * f, points, bone)
        yj = ysn + 0.03 * f
        Lb(yj, py + 0.03 * f, sw * 0.86, z0 - 0.075 * f, z0 - 0.012 * f, 'X6', jawb)                 # jaw bone
        Lb(yj + 0.05 * f, py, sw * 0.6, z0 - 0.10 * f, z0 - 0.075 * f, 'A3', jawb)
        side(yj + 0.004 * f, yj + 0.03 * f, sw * 0.35, sw * 0.62, z0 - 0.02 * f, z0 + 0.018 * f, 'TE', jawb)
        Lb(yj + 0.03 * f, py, sw * 0.6, z0 - 0.013 * f, z0 - 0.006 * f, 'MO', jawb)
        return dict(yf=yf, yb=yb, z0=z0, z1=z1, skW=skW, ysn=ysn, sw=sw, yj=yj, zj=z0 - 0.10 * f, f=f)

    def ribs(self, ys, x, za, zb, s=1.0, bone='body'):
        """violet light between the ribs, each one a bent stripe"""
        zm = za + (zb - za) * 0.45
        for y in ys:
            self.side(y, y + 0.035 * s, x, x + 0.012 * s, zm, zb, 'GC', bone)
            self.side(y - 0.028 * s, y + 0.007 * s, x - 0.004 * s, x + 0.010 * s, za, zm + 0.01, 'GC', bone)

    def rags(self, y0, y1, xs, ztop, drops, bone='body', w=0.05):
        """a ragged hem: strips of cloth of different lengths. drops = lengths, repeated"""
        for i, x in enumerate(xs):
            d = drops[i % len(drops)]
            self.K.span(y0, y1, x - w / 2, x + w / 2, ztop - d, ztop, 'X2' if i % 2 == 0 else 'X3', bone)

    # ================================================================== PUP / RUNNER / HUNTER: raptors of the pack
    def geo_huskraptor(self):
        self.geo_biped()

    def build_huskraptor(self):
        K, L, side, T = self.K, self.L, self.side, self.T
        self.build_biped()
        sl, zc, hh, hw = self.sl, self.zc, self.hh, self.hw
        ztop = zc + hh + 0.07 * sl
        self.ribs((-0.36, -0.22, -0.08) if not self.lite else (-0.30, -0.10), hw + 0.03 * sl, zc - hh * 0.6, zc + hh * 0.5, sl)
        # the red scarf round the neck, its ends hanging over the chest
        L(-0.635, -0.50, hw * 0.86, zc + hh * 0.42, zc + hh * 1.02, 'X2', 'body')
        L(-0.645, -0.52, hw * 0.80, zc + hh * 0.30, zc + hh * 0.52, 'X3', 'body')
        self.rags(-0.655, -0.63, (-0.07 * sl, 0.0, 0.07 * sl), zc + hh * 0.4, (0.20 * sl, 0.12 * sl, 0.26 * sl), w=0.066 * sl)
        # bone spikes down the back
        ys = (-0.36, -0.18, 0.0, 0.18, 0.34) if not self.lite else (-0.28, 0.0, 0.26)
        for i, y in enumerate(ys):
            self.spike((0, y, ztop - 0.02), (0, 0.6, 1), (0.17 - 0.018 * i) * sl * T.get('Spikes', 1), 0.065 * sl, 'X6', 'X5', 'body')
        if T.get('Cape'):                                                                            # the hunter's torn cloth
            L(-0.40, 0.20, hw * 0.80, zc + hh + 0.045 * sl, zc + hh + 0.075 * sl, 'X2', 'body')
            for i, y in enumerate((-0.40, -0.28, -0.16, -0.04, 0.08)):
                d = (0.34, 0.22, 0.40, 0.18, 0.28)[i] * sl
                side(y, y + 0.115, hw * 0.78, hw + 0.045 * sl, zc + hh * 0.80, zc + hh + 0.06 * sl, 'X2' if i % 2 == 0 else 'X3', 'body')
                side(y, y + 0.115, hw + 0.03 * sl, hw + 0.05 * sl, zc + hh * 0.85 - d, zc + hh * 0.85, 'X2' if i % 2 == 0 else 'X3', 'body')
        # wraps round arms and shins
        t, x0 = self.armT, hw - 0.02 * sl
        sz = zc - 0.03 * sl
        fz = sz - self.armLen * 0.45
        lf = self.lf
        for sx, s in ((1, 'L'), (-1, 'R')):
            K.span(-0.40 - t * 0.7, -0.40 + t * 0.7, (x0 - 0.008) * sx, (x0 + t * 1.2) * sx, fz + 0.04 * sl, fz + 0.10 * sl, 'X2', 'arm.' + s)
            K.span(0.11, 0.29, 0.14 * sl * sx, 0.29 * sl * sx, 0.30 * lf, 0.36 * lf, 'X2', 'leg.' + s)
            K.span(0.112, 0.288, 0.142 * sl * sx, 0.288 * sl * sx, 0.40 * lf, 0.43 * lf, 'X3', 'leg.' + s)
        # a glowing thorn at the end of the tail
        ty = self.ty
        self.spike((0, ty(1.66), zc - 0.02 * sl), (0, 1, 0.35), 0.20 * sl, 0.07 * sl, 'X6', 'GX', 'tail3')

    # ================================================================== THROWER / WITCH: stooped, in robes
    def geo_huskrobe(self):
        w = self.T.get('Witch')
        self.hip = hip = 0.44 if w else 0.40
        self.hz = self.zc = hip
        self.hf = 0.88 if w else 0.92
        self.hp = (-0.20, 1.10) if w else (-0.22, 0.90)
        self.sh = (0.20, 0.98) if w else (0.20, 0.80)
        extra = None
        self.bones = _upright(hip, ((-0.08, self.hp[1] - 0.10), self.hp), self.hp, self.sh, 0.56 if w else 0.52, 0.10, extra)
        self.pivot = (0, *self.hp)

    def build_huskrobe(self):
        K, L, side = self.K, self.L, self.side
        w = self.T.get('Witch')
        hip, (shx, shz) = self.hip, self.sh
        # digitigrade legs under the cloth
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'leg.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.07, 0.08, 0.04, 0.17, hip * 0.50, hip + 0.03, 'A1')
            sp(0.02, 0.11, 0.055, 0.15, hip * 0.20, hip * 0.56, 'A3')
            sp(-0.03, 0.07, 0.06, 0.145, 0.05, hip * 0.28, 'A3')
            sp(-0.13, 0.07, 0.045, 0.165, 0.0, 0.055, 'A4')
            for dx in (0.065, 0.105, 0.145):
                sp(-0.18, -0.13, dx - 0.014, dx + 0.014, 0.0, 0.04, 'CL')
        # body: narrow waist, chest leaning forward, glowing ribs in the open robe
        L(-0.10, 0.12, 0.14, hip - 0.04, hip + 0.14, 'A3', 'body')
        L(-0.12, 0.12, 0.16, hip + 0.10, shz - 0.10, 'A1', 'body')
        L(-0.17, 0.10, 0.19, shz - 0.24, shz + 0.02, 'A1', 'body')
        for i, z in enumerate((shz - 0.09, shz - 0.155, shz - 0.22)):
            L(-0.182, -0.165, 0.105 - i * 0.015, z, z + 0.026, 'GC', 'body')
        L(-0.186, -0.16, 0.016, shz - 0.25, shz - 0.04, 'X6', 'body')
        # the robe: two front halves, a back, a wide collar, a rope belt, ragged hem
        zh = 0.16 if w else 0.24
        side(-0.19, 0.12, 0.115, 0.215, hip + 0.06, shz + 0.03, 'X2', 'body')
        L(0.08, 0.16, 0.20, hip, shz + 0.03, 'X2', 'body')
        side(-0.195, -0.17, 0.10, 0.125, hip + 0.06, shz + 0.02, 'X3', 'body')
        L(-0.21, 0.17, 0.235, shz + 0.0, shz + 0.07, 'X3', 'body')
        L(-0.17, 0.15, 0.19, shz + 0.07, shz + 0.12, 'X2', 'body')
        L(-0.20, 0.17, 0.222, hip + 0.09, hip + 0.135, 'X1', 'body')                                  # rope
        K.span(-0.225, -0.19, 0.05, 0.085, hip - 0.10, hip + 0.10, 'X1', 'body')
        K.span(-0.225, -0.19, 0.045, 0.09, hip - 0.13, hip - 0.09, 'X6', 'body')                      # a tooth on it
        side(-0.19, 0.14, 0.15, 0.235, zh + 0.10, hip + 0.09, 'X2', 'body')                           # skirt sides
        L(0.10, 0.19, 0.225, zh + 0.10, hip + 0.09, 'X2', 'body')
        for i, y in enumerate((-0.16, -0.075, 0.01, 0.095)):
            side(y - 0.038, y + 0.038, 0.17, 0.24, zh + (0.0, 0.06, -0.03, 0.04)[i], zh + 0.12, 'X3' if i % 2 else 'X2', 'body')
        for i, x in enumerate((-0.17, -0.085, 0.0, 0.085, 0.17)):
            K.span(0.12, 0.195, x - 0.04, x + 0.04, zh + (0.02, -0.03, 0.05, -0.05, 0.01)[i], zh + 0.12, 'X3' if i % 2 else 'X2', 'body')
        # crooked back with bone thorns
        L(0.06, 0.20, 0.13, shz - 0.18, shz + 0.05, 'X3', 'body')
        for i in range(3):
            self.spike((0, 0.17, shz + 0.03 - i * 0.14), (0, 1, 0.75), 0.13 - i * 0.02, 0.055, 'X6', 'X5', 'body')
        L(-0.20, 0.02, 0.085, shz + 0.03, self.hp[1] - 0.02, 'A3', 'neck')
        py, pz = self.hp
        H = self.skull(py, pz, self.hf, horns=1.25 if w else 0.7, points=4 if w else 2, sn=0.20)
        f = self.hf
        L(H['yb'] - 0.13 * f, H['yb'] + 0.07 * f, H['skW'] + 0.045 * f, H['z0'] - 0.10 * f, H['z1'] + 0.03 * f, 'X2', 'head')   # hood
        L(H['yb'] - 0.10 * f, H['yb'] + 0.05 * f, H['skW'] * 0.8, H['z1'] + 0.03 * f, H['z1'] + 0.075 * f, 'X2', 'head')
        L(H['yb'] + 0.06 * f, H['yb'] + 0.14 * f, H['skW'] * 0.7, H['z0'] - 0.02 * f, H['z1'] - 0.03 * f, 'X3', 'head')
        # arms: wide sleeves, thin forearms reaching forward, long claws
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'arm.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.09, 0.08, shx, shx + 0.13, shz - 0.24, shz + 0.05, 'X2')
            sp(-0.12, 0.09, shx - 0.01, shx + 0.145, shz - 0.32, shz - 0.22, 'X3')                 # sleeve
            sp(-0.25, 0.0, shx + 0.03, shx + 0.11, shz - 0.38, shz - 0.30, 'A3')                  # forearm, held forward
            sp(-0.34, -0.23, shx + 0.015, shx + 0.125, shz - 0.40, shz - 0.29, 'A1')              # hand
            if not (w and s == 'R') and not (not w and s == 'R'):
                for dx in (0.03, 0.07, 0.11):
                    sp(-0.41, -0.33, shx + dx - 0.013, shx + dx + 0.013, shz - 0.395, shz - 0.36, 'CL')
        x = -(shx + 0.07)
        if w:                                                                                        # staff through the fist
            y, z = -0.29, shz - 0.345
            K.span(y - 0.022, y + 0.022, x - 0.022, x + 0.022, 0.03, z + 0.55, 'X1', 'arm.R')
            for zz in (0.30, z + 0.30):
                K.span(y - 0.030, y + 0.030, x - 0.030, x + 0.030, zz, zz + 0.05, 'X2', 'arm.R')
            K.span(y - 0.045, y + 0.045, x - 0.045, x + 0.045, z + 0.52, z + 0.57, 'X6', 'arm.R')
            for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):                                      # a claw of bone holds the stone
                self.spike((x + ax * 0.05, y + ay * 0.05, z + 0.55), (ax * 0.45, ay * 0.45, 1), 0.19, 0.036, 'X6', 'X5', 'arm.R')
            self.spike((x, y, z + 0.57), (0, 0, 1), 0.17, 0.075, 'GX', 'GX', 'arm.R')
            for dy, dx in ((-0.056, 0.0), (0.03, -0.05), (0.03, 0.05)):                             # fingers round the shaft
                K.span(y + dy, y + dy + 0.028, x + dx - 0.03, x + dx + 0.03, z - 0.05, z + 0.05, 'CL', 'arm.R')
        else:                                                                                        # a burning stone, a sack of more
            K.span(-0.44, -0.31, x - 0.065, x + 0.065, shz - 0.40, shz - 0.27, 'X4', 'arm.R')
            K.span(-0.455, -0.295, x - 0.045, x + 0.045, shz - 0.38, shz - 0.29, 'GX', 'arm.R')
            K.span(-0.42, -0.33, x - 0.04, x + 0.04, shz - 0.415, shz - 0.255, 'X4', 'arm.R')
            for dx in (-0.07, 0.05):
                K.span(-0.40, -0.34, x + dx, x + dx + 0.022, shz - 0.41, shz - 0.30, 'CL', 'arm.R')
            L(0.15, 0.36, 0.15, hip + 0.04, shz - 0.10, 'X1', 'body')
            L(0.17, 0.34, 0.165, hip + 0.08, shz - 0.18, 'X1', 'body')
            L(0.18, 0.33, 0.11, shz - 0.10, shz - 0.05, 'X3', 'body')
            for xx, yy, zz in ((-0.06, 0.22, 0.0), (0.05, 0.27, 0.02), (0.0, 0.20, 0.03)):
                K.span(yy - 0.045, yy + 0.045, xx - 0.045, xx + 0.045, shz - 0.08, shz + zz - 0.01, 'X4', 'body')
                K.span(yy - 0.028, yy + 0.028, xx - 0.047, xx + 0.047, shz - 0.05, shz + zz - 0.025, 'GX', 'body')
            K.limb((0.17, -0.20, shz + 0.05), (-0.16, -0.205, hip + 0.14), 0.045, 0.02, 'X1', 'body')      # its strap

    # ================================================================== BRUTE: walks on huge fists
    def geo_huskbrute(self):
        self.zc = self.hz = 0.70
        self.hf = 1.15
        z = self.zc
        self.hp = (-0.50, z + 0.10)
        legs = [('FL', 0.36, -0.28, z + 0.14), ('FR', 0.36, -0.28, z + 0.14), ('BL', 0.17, 0.32, z - 0.18), ('BR', 0.17, 0.32, z - 0.18)]
        self.bones = _rig(z, (-0.36, z + 0.10), self.hp, self.hf, legs, tail=[(0.42, z - 0.08), (0.62, z - 0.16), (0.80, z - 0.24)])
        self.pivot = (0, *self.hp)

    def build_huskbrute(self):
        K, L, side = self.K, self.L, self.side
        z = self.zc
        # a slope of muscle: high wide shoulders, small hips
        L(-0.42, 0.02, 0.33, z - 0.14, z + 0.32, 'A1', 'body')
        L(-0.38, -0.02, 0.36, z - 0.06, z + 0.24, 'A3', 'body')
        L(-0.36, 0.06, 0.26, z + 0.32, z + 0.42, 'A2', 'body')
        L(-0.30, 0.0, 0.17, z + 0.42, z + 0.47, 'A2', 'body')
        L(-0.04, 0.26, 0.27, z - 0.18, z + 0.20, 'A1', 'body')
        L(0.0, 0.24, 0.20, z + 0.20, z + 0.28, 'A2', 'body')
        L(0.20, 0.46, 0.22, z - 0.22, z + 0.06, 'A1', 'body')
        L(0.22, 0.42, 0.15, z + 0.06, z + 0.12, 'A2', 'body')
        L(-0.45, -0.38, 0.25, z - 0.12, z + 0.14, 'A2', 'body')
        for i, zz in enumerate((z + 0.05, z - 0.015, z - 0.08)):                                     # glowing chest and flanks
            side(-0.462, -0.445, 0.03, 0.19 - i * 0.03, zz, zz + 0.028, 'GC', 'body')
        self.ribs((0.02, 0.10, 0.18), 0.27, z - 0.12, z + 0.12, 0.95)
        # bone armour on the shoulders, thorns down the back
        side(-0.36, -0.06, 0.24, 0.43, z + 0.27, z + 0.34, 'X6', 'body')
        side(-0.33, -0.09, 0.22, 0.39, z + 0.34, z + 0.39, 'X5', 'body')
        for sx in (1, -1):
            for y in (-0.29, -0.14):
                self.spike((0.36 * sx, y, z + 0.33), (0.75 * sx, 0.0, 1), 0.20, 0.085, 'X6', 'X5', 'body')
        for i, y in enumerate((-0.22, -0.06, 0.10, 0.25, 0.38)):
            zz = (z + 0.46, z + 0.41, z + 0.27, z + 0.18, z + 0.11)[i]
            self.spike((0, y, zz - 0.01), (0, 0.55, 1), 0.24 - i * 0.03, 0.10 - i * 0.008, 'X6', 'X5', 'body')
        # red cloth: a sash across, a torn loin cloth
        L(0.16, 0.27, 0.285, z - 0.19, z + 0.215, 'X2', 'body')
        L(0.15, 0.28, 0.292, z - 0.02, z + 0.03, 'X1', 'body')
        for i, y in enumerate((0.20, 0.29, 0.38)):
            side(y - 0.042, y + 0.042, 0.225, 0.25, z - (0.36, 0.26, 0.32)[i], z - 0.02, 'X2' if i % 2 == 0 else 'X3', 'body')
        self.rags(0.44, 0.47, (-0.14, -0.05, 0.05, 0.14), z - 0.02, (0.24, 0.34, 0.20, 0.30), w=0.085)
        # arms: thick, wrapped, ending in fists of black stone with glowing cracks
        for nm, sx in (('FL', 1), ('FR', -1)):
            b = 'leg.' + nm
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.42, -0.14, 0.26, 0.48, z - 0.18, z + 0.24, 'A1')
            sp(-0.38, -0.18, 0.48, 0.51, z - 0.10, z + 0.16, 'A3')
            sp(-0.40, -0.15, 0.27, 0.49, 0.30, z - 0.14, 'A3')
            sp(-0.415, -0.135, 0.262, 0.505, 0.44, 0.50, 'X2')
            sp(-0.41, -0.14, 0.265, 0.50, 0.36, 0.40, 'X3')
            sp(-0.47, -0.10, 0.23, 0.54, 0.05, 0.32, 'X4')
            sp(-0.44, -0.13, 0.25, 0.52, 0.0, 0.06, 'X4')
            sp(-0.42, -0.14, 0.26, 0.51, 0.32, 0.35, 'X4')
            sp(-0.476, -0.468, 0.28, 0.31, 0.12, 0.28, 'GC')
            sp(-0.476, -0.468, 0.31, 0.42, 0.18, 0.21, 'GC')
            sp(-0.476, -0.468, 0.42, 0.45, 0.08, 0.21, 'GC')
            sp(-0.36, -0.33, 0.538, 0.546, 0.10, 0.26, 'GC')
            sp(-0.33, -0.22, 0.538, 0.546, 0.17, 0.20, 'GC')
            for dx in (0.28, 0.385, 0.49):
                sp(-0.50, -0.46, dx - 0.038, dx + 0.038, 0.02, 0.10, 'X6')
        for nm, sx in (('BL', 1), ('BR', -1)):
            b = 'leg.' + nm
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(0.20, 0.44, 0.06, 0.28, 0.26, z - 0.12, 'A1')
            sp(0.25, 0.43, 0.08, 0.26, 0.07, 0.30, 'A3')
            sp(0.12, 0.43, 0.06, 0.28, 0.0, 0.08, 'A4')
            for dx in (0.095, 0.17, 0.245):
                sp(0.07, 0.12, dx - 0.022, dx + 0.022, 0.0, 0.055, 'CL')
        L(-0.54, -0.34, 0.17, z - 0.04, z + 0.20, 'A3', 'neck')
        L(-0.50, -0.38, 0.21, z + 0.10, z + 0.26, 'X2', 'neck')
        py, pz = self.hp
        self.skull(py, pz, self.hf, horns=0.0, w=0.15, h=0.24, L=0.27, sn=0.22, hood=False)
        f = self.hf
        z1 = pz + 0.15 * f
        for sx in (1, -1):                                                                            # ram-thick horns, sweeping forward
            a = (0.12 * f * sx, py - 0.02, z1 - 0.03)
            b = (0.30 * f * sx, py + 0.04, z1 + 0.03)
            c = (0.38 * f * sx, py - 0.10, z1 + 0.13)
            K.limb(a, b, 0.115, 0.115, 'HO', 'head', extend=0.05)
            K.limb(b, c, 0.095, 0.095, 'HO', 'head', extend=0.05)
            self.spike(c, (0.05 * sx, -0.75, 1), 0.25, 0.085, 'HO', 'GX', 'head')
            self.spike(b, (0.8 * sx, 0.1, 0.7), 0.19, 0.075, 'HO', 'GX', 'head')
        L(0.42, 0.63, 0.085, z - 0.20, z - 0.03, 'A1', 'tail1')
        L(0.61, 0.80, 0.055, z - 0.26, z - 0.13, 'A3', 'tail2')
        self.spike((0, 0.78, z - 0.20), (0, 1, -0.1), 0.18, 0.09, 'X6', 'X5', 'tail2')

    # ================================================================== v180: the night bosses of a run. One body each, all of the cult
    def banner(self, x, y, z, h, w, bone='body'):
        """a pole with a torn red flag"""
        K = self.K
        K.span(y - 0.018, y + 0.018, x - 0.018, x + 0.018, z, z + h, 'X1', bone)
        self.spike((x, y, z + h - 0.01), (0, 0, 1), 0.10, 0.05, 'X6', 'GX', bone)
        for i, (a, b, d) in enumerate(((0.02, 0.4, 0.34), (0.4, 0.75, 0.26), (0.75, 1.0, 0.38))):
            K.span(y + a * w, y + b * w, x - 0.012, x + 0.012, z + h * 0.92 - d, z + h * 0.92, 'X2' if i % 2 == 0 else 'X3', bone)
        K.span(y + 0.25 * w, y + 0.6 * w, x - 0.018, x + 0.018, z + h * 0.92 - 0.18, z + h * 0.92 - 0.08, 'X5', bone)

    def geo_husktyrant(self):
        self.geo_biped()

    def build_husktyrant(self):
        """Skull King / Blood Sail: a huge biped"""
        K, L, side, T = self.K, self.L, self.side, self.T
        self.build_biped()
        sl, zc, hh, hw = self.sl, self.zc, self.hh, self.hw
        ztop = zc + hh + 0.07 * sl
        self.ribs((-0.38, -0.27, -0.16, -0.05, 0.06), hw + 0.03 * sl, zc - hh * 0.65, zc + hh * 0.5, sl)
        for i, zz in enumerate((0.25, 0.0, -0.25)):                                                 # and in the chest
            side(-0.632, -0.618, 0.03, hw * (0.62 - i * 0.1), zc + zz * hh, zc + zz * hh + 0.03, 'GC', 'body')
        L(-0.66, -0.50, hw * 0.92, zc + hh * 0.55, zc + hh * 1.10, 'X2', 'body')                    # scarf
        self.rags(-0.675, -0.645, (-0.14, -0.05, 0.04, 0.13), zc + hh * 0.6, (0.26, 0.16, 0.32, 0.20), w=0.085)
        for sx, s in ((1, 'L'), (-1, 'R')):                                                         # bone knee plates, wraps
            K.span(-0.07, 0.10, 0.12 * sx, 0.33 * sx, 0.60 * self.lf, 0.80 * self.lf, 'X5', 'leg.' + s)
            self.spike((0.23 * sx, -0.05, 0.74 * self.lf), (0.2 * sx, -1, 0.5), 0.15, 0.07, 'X6', 'GX', 'leg.' + s)
            K.span(0.11, 0.29, 0.14 * sx, 0.29 * sx, 0.30, 0.37, 'X2', 'leg.' + s)
        if T.get('King'):
            H = self.H
            f = H['f']
            for x, y, d, n in ((0.0, 0.02, (0, 0.12, 1), 0.30), (0.075, 0.03, (0.35, 0.15, 1), 0.25), (0.135, 0.06, (0.8, 0.2, 0.9), 0.19)):   # crown
                for sx in ((1, -1) if x else (1,)):
                    self.spike((x * sx * f, H['yf'] + (0.08 + y) * f, H['z1'] + 0.01 * f), (d[0] * sx, d[1], d[2]), n * f, 0.06 * f, 'X1', 'GX', 'head')
            L(H['yf'] + 0.05 * f, H['yf'] + 0.16 * f, H['skW'] + 0.02 * f, H['z1'] - 0.005 * f, H['z1'] + 0.045 * f, 'X1', 'head')
            for sx in (1, -1):                                                                      # a mane of bones
                for y, z, dz, n in ((-0.46, 1.05, 0.9, 0.34), (-0.44, 0.55, 0.35, 0.32), (-0.42, 0.0, -0.1, 0.26)):
                    self.spike((hw * 0.95 * sx, y, zc + hh * z), (sx, 0.55, dz), n, 0.10, 'X6', 'X5', 'body')
            L(-0.34, 0.40, hw * 0.98, ztop - 0.045, ztop + 0.02, 'X2', 'body')                      # the king's cape
            for i, y in enumerate((-0.34, -0.215, -0.09, 0.035, 0.16, 0.285)):
                d = (0.30, 0.20, 0.38, 0.24, 0.42, 0.30)[i]
                side(y, y + 0.12, hw + 0.03, hw + 0.055, zc + hh * 0.9 - d, zc + hh + 0.06, 'X2' if i % 2 == 0 else 'X3', 'body')
            for i, y in enumerate((-0.26, -0.06, 0.14, 0.34)):
                self.spike((0, y, ztop), (0, 0.6, 1), 0.27 - 0.03 * i, 0.11, 'X6', 'X5', 'body')
        if T.get('Wreck'):
            for y, z0, z1 in ((-0.20, 0.10, 0.26), (0.05, 0.20, 0.38), (0.22, 0.06, 0.20)):         # light through the holes of the sail
                side(y, y + 0.045, 0.028, 0.038, ztop + z0, ztop + z1, 'GC', 'body')
            for i in range(7):                                                                      # bones between the cloth
                h = (0.18, 0.30, 0.40, 0.46, 0.42, 0.32, 0.20)[i]
                self.spike((0, -0.42 + i * 0.12, ztop + h - 0.03), (0, 0.3, 1), 0.13, 0.05, 'X6', 'GX', 'body')
            for sx in (1, -1):
                K.limb((hw * sx, -0.30, zc + 0.02), (hw * 1.02 * sx, 0.30, zc - 0.10), 0.05, 0.05, 'X1', 'body')      # chains of rope
                self.spike((hw * 0.98 * sx, -0.42, zc + hh * 0.7), (sx, 0.2, 0.7), 0.28, 0.09, 'X6', 'GX', 'body')
        ty = self.ty
        for i, v in enumerate((0.62, 0.84, 1.06, 1.28)):
            self.spike((0, ty(v), zc + (0.21, 0.19, 0.12, 0.11)[i]), (0, 0.7, 1), 0.17 - 0.02 * i, 0.075, 'X6', 'X5', ('tail1', 'tail1', 'tail2', 'tail2')[i])
        self.spike((0, ty(1.66), zc - 0.02), (0, 1, 0.35), 0.24, 0.10, 'X6', 'GX', 'tail3')

    def geo_huskbeast(self):
        self.geo_quad()

    def build_huskbeast(self):
        """Gravehorn / Tombback / Old Bonecoat: a heavy four-legged one"""
        K, L, side, T = self.K, self.L, self.side, self.T
        super().build_quad()
        zc, hh, hw = self.zc, self.hh, self.hw
        ztop = zc + hh + 0.09
        H = self.H
        f = H['f']
        self.ribs((-0.24, -0.13, -0.02, 0.09), hw + 0.03, zc - hh * 0.6, zc + hh * 0.4, 1.0)
        for nm, sx, y, tt, xc in self.legs:
            b = 'leg.' + nm
            K.span(y - tt * 0.68, y + tt * 0.68, (xc - tt * 0.64) * sx, (xc + tt * 0.64) * sx, 0.12, 0.17, 'X2', b)
            K.span(y - tt * 0.72, y - tt * 0.5, (xc - tt * 0.4) * sx, (xc + tt * 0.4) * sx, self.legLen * 0.45, self.legLen * 0.85, 'X5', b)
        if T.get('Rider'):                                                                          # Gravehorn: saddle cloth and two flags
            L(-0.22, 0.26, hw + 0.045, zc + hh * 0.2, ztop - 0.02, 'X2', 'body')
            L(-0.17, 0.21, hw * 0.8, ztop - 0.03, ztop + 0.02, 'X3', 'body')
            for i, y in enumerate((-0.18, -0.07, 0.04, 0.15)):
                side(y, y + 0.10, hw + 0.03, hw + 0.06, zc + hh * 0.25 - (0.18, 0.10, 0.22, 0.14)[i], zc + hh * 0.3, 'X3' if i % 2 else 'X2', 'body')
            for sx in (1, -1):
                self.banner(0.17 * sx, 0.12, ztop - 0.02, 0.62, 0.30)
            for x, z, d, n in ((0.0, 0.32, (0, 0.6, 1), 0.20), (0.12, 0.29, (0.45, 0.6, 1), 0.20), (0.23, 0.18, (1, 0.5, 0.7), 0.20), (0.27, 0.06, (1, 0.4, 0.1), 0.17)):
                for sx in ((1, -1) if x else (1,)):                                                 # thorns round the frill
                    self.spike((x * sx * f, H['yb'] + 0.20 * f, H['z1'] + z * f), (d[0] * sx, d[1], d[2]), n * f, 0.065 * f, 'X6', 'GX', 'head')
        if T.get('Graves'):                                                                         # Tombback: a graveyard on its back
            L(-0.40, 0.44, hw * 0.84, ztop - 0.05, ztop + 0.03, 'X1', 'body')
            stones = ((-0.26, 0.15, 0.24, 0.10), (-0.20, -0.17, 0.30, 0.10), (0.04, 0.02, 0.44, 0.13), (0.26, 0.18, 0.27, 0.10), (0.30, -0.14, 0.33, 0.10))
            for y, x, h, w in stones:
                K.span(y - 0.03, y + 0.03, x - w * 0.7, x + w * 0.7, ztop + 0.02, ztop + h * 0.8, 'X4', 'body')
                K.span(y - 0.028, y + 0.028, x - w * 0.48, x + w * 0.48, ztop + h * 0.8, ztop + h, 'X4', 'body')
                K.span(y - 0.042, y + 0.042, x - w * 0.85, x + w * 0.85, ztop + 0.02, ztop + 0.06, 'X6', 'body')
                K.span(y - 0.036, y + 0.036, x - 0.012, x + 0.012, ztop + h * 0.35, ztop + h * 0.8, 'GC', 'body')         # a glowing rune
                K.span(y - 0.036, y + 0.036, x - w * 0.34, x + w * 0.34, ztop + h * 0.58, ztop + h * 0.65, 'GC', 'body')
            for y, x in ((-0.04, 0.20), (0.14, -0.20), (-0.34, 0.0)):                                # candles
                K.span(y - 0.022, y + 0.022, x - 0.022, x + 0.022, ztop + 0.02, ztop + 0.10, 'X5', 'body')
                self.spike((x, y, ztop + 0.09), (0, 0, 1), 0.08, 0.034, 'GX', 'GX', 'body')
            L(-0.10, 0.06, hw + 0.042, zc - hh * 0.9, zc + hh * 0.95, 'X4', 'body')                  # iron bands
            L(-0.085, 0.045, hw + 0.05, zc - hh * 0.2, zc + hh * 0.1, 'X6', 'body')
        if T.get('Bones'):                                                                          # Old Bonecoat: great ribs grown over its fur
            for i, y in enumerate((-0.32, -0.12, 0.08, 0.28)):
                for sx in (1, -1):
                    a = (0.10 * sx, y, ztop + 0.10 - i * 0.02)
                    b_ = ((hw + 0.06) * sx, y + 0.02, zc + hh * 0.75)
                    c = ((hw + 0.09) * sx, y - 0.02, zc - hh * 0.35)
                    K.limb(a, b_, 0.055, 0.055, 'X5', 'body', extend=0.03)
                    K.limb(b_, c, 0.05, 0.05, 'X6', 'body', extend=0.02)
            for i, y in enumerate((-0.30, -0.12, 0.08, 0.28)):
                self.spike((0, y, ztop + 0.10 - i * 0.02), (0, 0.5, 1), 0.30 - i * 0.04, 0.11, 'X6', 'GX', 'body')

    def geo_husklord(self):
        self.geo_huskrobe()

    def build_husklord(self):
        """The Hollow Lord (night 30): the first of the cult. A tall robe, a burning crown behind the head, a great scythe"""
        K, L, side = self.K, self.L, self.side
        self.build_huskrobe()
        hip, (shx, shz) = self.hip, self.sh
        # broad shoulders of bone, each one a skull with burning eyes
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'arm.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.15, 0.12, shx - 0.03, shx + 0.20, shz - 0.02, shz + 0.12, 'X5')
            sp(-0.12, 0.09, shx, shx + 0.17, shz + 0.12, shz + 0.155, 'X6')
            sp(-0.165, -0.145, shx + 0.01, shx + 0.065, shz + 0.03, shz + 0.085, 'EY')
            sp(-0.165, -0.145, shx + 0.10, shx + 0.155, shz + 0.03, shz + 0.085, 'EY')
            sp(-0.172, -0.16, shx + 0.024, shx + 0.052, shz + 0.042, shz + 0.073, 'GE')
            sp(-0.172, -0.16, shx + 0.114, shx + 0.142, shz + 0.042, shz + 0.073, 'GE')
            for dx in (0.03, 0.075, 0.12):
                sp(-0.165, -0.13, shx + dx, shx + dx + 0.025, shz - 0.05, shz - 0.01, 'TE')
            self.spike(((shx + 0.18) * sx, -0.02, shz + 0.09), (sx, 0.1, 0.8), 0.26, 0.085, 'X6', 'GX', b)
            self.spike(((shx + 0.08) * sx, 0.04, shz + 0.14), (0.4 * sx, 0.3, 1), 0.20, 0.07, 'X6', 'GX', b)
        # the burning crown: a ring of black stone behind the head with flames
        zc, yb = shz + 0.24, 0.17
        n, r = 12, 0.33
        pts = [(math.sin(i * math.tau / n) * r, yb, zc + math.cos(i * math.tau / n) * r) for i in range(n)]
        for i in range(n):
            K.limb(pts[i], pts[(i + 1) % n], 0.05, 0.045, 'X4', 'body', extend=0.02)
            a = i * math.tau / n
            if math.cos(a) > -0.6:
                self.spike(pts[i], (math.sin(a), 0, math.cos(a)), 0.22 if i % 2 == 0 else 0.13, 0.065, 'GX', 'GC', 'body')
        K.limb((0, 0.14, shz - 0.12), (0, yb, zc - r), 0.07, 0.05, 'X4', 'body')
        # a long cape
        L(0.15, 0.20, 0.27, 0.22, shz + 0.04, 'X3', 'body')
        for i, x in enumerate((-0.24, -0.145, -0.05, 0.045, 0.14, 0.235)):
            K.span(0.145, 0.205, x - 0.045, x + 0.045, (0.06, 0.14, 0.04, 0.12, 0.05, 0.13)[i], 0.26, 'X2' if i % 2 == 0 else 'X3', 'body')
        # the scythe blade on top of the staff
        x, y, z = -(shx + 0.07), -0.29, shz - 0.345 + 0.50
        prev = (x, y, z)
        for i, (dy, dz, w) in enumerate(((-0.16, 0.10, 0.10), (-0.32, 0.12, 0.09), (-0.46, 0.06, 0.07), (-0.57, -0.05, 0.05))):
            nxt = (x, y + dy, z + dz)
            K.limb(prev, nxt, 0.028, w, 'X5' if i % 2 == 0 else 'X6', 'arm.R', extend=0.03)
            prev = nxt
        for dy, dz in ((-0.10, 0.02), (-0.25, 0.055), (-0.40, 0.03)):
            K.span(y + dy - 0.05, y + dy + 0.05, x - 0.019, x + 0.019, z + dz - 0.01, z + dz + 0.012, 'GC', 'arm.R')

    # ================================================================== the wild dinos (v179). dino_kit builds the body
    # (forms Quad and Biped), these traits make each one its own animal
    def build_quad(self):
        super().build_quad()
        T = self.T
        if T.get('Kites'):
            self.kites()
        if T.get('CrownFrill'):
            self.crown_frill()
        if T.get('CheekHorns'):
            H, f = self.H, self.H['f']
            for sx in (1, -1):
                self.spike((H['skW'] * 0.9 * sx, H['yb'] - 0.06 * f, H['z0'] + 0.06 * f), (sx, 0.35, -0.25), 0.15 * f, 0.07 * f, 'HO', 'HT', 'head')

    def build_biped(self):
        super().build_biped()
        if self.T.get('Wings'):
            self.folded_wings(self.T['Wings'])

    def kites(self):
        """Stegosaurus: two rows of big kite plates from the neck to the tail, one row half a step behind the other, and four
        long spikes at the end of the tail"""
        zc, hh = self.zc, self.hh
        top = zc + hh + 0.07
        self.L(-0.20, 0.36, self.hw * 0.62, zc + hh + 0.02, zc + hh + 0.12, 'A2', 'body')            # the high arched back
        rows = ((-0.60, 0.17, 0.060, zc + hh * 0.72, 'neck'), (-0.41, 0.26, 0.085, zc + hh + 0.03, 'body'), (-0.21, 0.37, 0.105, top, 'body'),
                (0.02, 0.45, 0.120, top + 0.03, 'body'), (0.25, 0.40, 0.110, top + 0.02, 'body'), (0.45, 0.29, 0.085, zc + hh + 0.02, 'body'),
                (0.65, 0.21, 0.065, zc + 0.13, 'tail1'), (0.92, 0.15, 0.050, zc + 0.05, 'tail2'))
        for y, h, w, z, b in rows:
            for sx, dy in ((1, -0.045), (-1, 0.045)):
                x = 0.075 if b in ('body', 'neck') else 0.05
                yy = y + dy
                sp = lambda ya, yb, x0, x1, za, zb, k: self.K.span(yy + ya, yy + yb, x0 * sx, x1 * sx, za, zb, k, b)
                for wa, za, zb, k in ((0.55, -0.02, 0.22, 'CS'), (1.0, 0.20, 0.58, 'CR'), (0.68, 0.56, 0.80, 'CR'), (0.32, 0.78, 1.0, 'HT')):
                    sp(-w * wa, w * wa, x - 0.022, x + 0.022, z + za * h, z + zb * h, k)
                sp(-w * 0.42, w * 0.42, x + 0.020, x + 0.032, z + 0.26 * h, z + 0.66 * h, 'LY')       # the light heart of the plate
        zt = zc - 0.05
        for y, L in ((1.16, 0.34), (1.30, 0.30)):
            for sx in (1, -1):
                self.spike((0.045 * sx, y, zt), (0.9 * sx, 0.55, 0.62), L, 0.085, 'HO', 'HT', 'tail3')

    def crown_frill(self):
        """Styracosaurus: a crown of long spikes round the frill and one huge nose horn"""
        H = self.H
        f, yb, z1 = H['f'], H['yb'], H['z1']
        for x, y, z, d, L in ((0.075, 0.27, 0.27, (0.22, 0.75, 1.0), 0.36), (0.175, 0.22, 0.22, (0.75, 0.70, 0.85), 0.32), (0.25, 0.14, 0.10, (1.0, 0.60, 0.30), 0.24)):
            for sx in (1, -1):
                self.spike((x * sx * f, yb + y * f, z1 + z * f), (d[0] * sx, d[1], d[2]), L * f, 0.075 * f, 'HO', 'HT', 'head')
        self.spike((0, H['ysn'] + 0.11 * f, H['z0'] + 0.17 * f), (0, -0.42, 1), 0.38 * f, 0.105 * f, 'HO', 'HT', 'head')

    def folded_wings(self, kind):
        """feathered arms: rows of feathers folded back along the body, each row a step lower and further back. 'Glow' = the last
        row, the legs and the end of the tail shine"""
        K, sl, zc, hw = self.K, self.sl, self.zc, self.hw
        end = 'GC' if kind == 'Glow' else 'CS'
        z = zc + 0.02 * sl
        x = hw + 0.135 * sl                                                                          # (outside the thigh)
        rows = ((-0.47, -0.08, 0.10, 0.00, 'A2'), (-0.45, 0.06, 0.02, -0.10, 'CR'), (-0.38, 0.19, -0.08, -0.19, 'CR'), (-0.29, 0.31, -0.17, -0.265, end))
        for sx, s in ((1, 'L'), (-1, 'R')):
            for i, (ya, yb, za, zb, k) in enumerate(rows):
                o = 0.012 * i * sl
                K.span(ya, yb, (x - o) * sx, (x + 0.032 * sl - o) * sx, z + zb * sl, z + za * sl, k, 'arm.' + s)
            if kind == 'Glow':
                lf = self.lf
                for ya, yb, za, zb, k in ((0.26, 0.36, 0.40, 0.62, 'CR'), (0.30, 0.44, 0.30, 0.48, 'CR'), (0.36, 0.50, 0.24, 0.36, 'GC')):
                    K.span(ya, yb, 0.17 * sl * sx, 0.27 * sl * sx, za * lf, zb * lf, k, 'leg.' + s)
        if kind == 'Glow':                                                                            # a kite at the end of the tail
            ty = self.ty
            for ya, yb, w, k in ((1.52, 1.66, 0.10, 'CR'), (1.62, 1.84, 0.17, 'CR'), (1.80, 1.98, 0.12, 'GC'), (1.95, 2.06, 0.06, 'GC')):
                self.L(ty(ya), ty(yb), w * sl, zc - 0.05 * sl, zc - 0.005 * sl, k, 'tail3')


def setup(g, spec):
    creature_kit.Creature, old = RunCreature, creature_kit.Creature
    try:
        creature_kit.setup(g, spec)
    finally:
        creature_kit.Creature = old
    g['PREVIEW']['target'] = (0, spec.get('look_y', 0.0), spec.get('look_z', 0.6))