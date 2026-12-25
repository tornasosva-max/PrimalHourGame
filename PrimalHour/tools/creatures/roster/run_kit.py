# run_kit.py - v178: the creatures of a survival run, in the same style as the rest of the roster (dino_kit + creature_kit).
# Two families:
#   the Husks   the pack of the Stalker. All of them carry his marks: a bone skull over the face, burning red eyes,
#               branching horns with glowing tips, violet glowing ribs and red rags (the cult's colour)
#   wild ones   ordinary animals of the forest: hare, goat, boar, wolf, bear and the rare moon fox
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
            return self.skull(a[0], a[1], a[2], horns=self.T.get('HornSize', 1.0), points=self.T.get('Points', 2))
        return super().head(*a, **kw)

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

    # ================================================================== pieces of the wild animals
    def side_eye(self, x, y0, z0, s, glow=False, bone='head', lid='A4'):
        """one eye on each side of a head: rim, iris, pupil toward the front, two shines"""
        side = self.side
        side(y0, y0 + s, x, x + 0.012, z0, z0 + s, 'EY', bone)
        if glow:
            side(y0 + s * 0.16, y0 + s * 0.84, x + 0.012, x + 0.018, z0 + s * 0.28, z0 + s * 0.72, 'GE', bone)
            side(y0 + s * 0.28, y0 + s * 0.72, x + 0.012, x + 0.018, z0 + s * 0.16, z0 + s * 0.84, 'GE', bone)
        else:
            side(y0 + s * 0.1, y0 + s * 0.9, x + 0.012, x + 0.016, z0 + s * 0.1, z0 + s * 0.9, 'IR', bone)
            side(y0 + s * 0.1, y0 + s * 0.6, x + 0.016, x + 0.020, z0 + s * 0.22, z0 + s * 0.8, 'EY', bone)
            side(y0 + s * 0.42, y0 + s * 0.66, x + 0.020, x + 0.023, z0 + s * 0.62, z0 + s * 0.86, 'WH', bone)
        side(y0 - s * 0.12, y0 + s * 1.12, x - 0.02, x + 0.024, z0 + s, z0 + s * 1.22, lid, bone)

    def muzzle(self, py, pz, f, w, h, Ls, sn, eyes='side', es=0.075, glow=False, ks='A1', low='BE', nose='A4', fangs=False, brow='angry'):
        """the head of a mammal: skull, cheeks, a stepped muzzle sn = (length, half width, height), nose, jaw, eyes"""
        L, side = self.L, self.side
        yb = py + 0.07 * f
        yf = yb - Ls * f
        z0, skW = pz - 0.10 * f, w * f
        z1 = z0 + h * f
        L(yf, yb, skW, z0 + 0.01 * f, z1, 'A1', 'head')
        L(yf + 0.04 * f, yb - 0.03 * f, skW + 0.02 * f, z0 + 0.03 * f, z1 - 0.05 * f, 'A3', 'head')
        L(yf + 0.02 * f, yb - 0.03 * f, skW * 0.75, z1, z1 + 0.025 * f, 'A2', 'head')
        nl, nw, nh = sn[0] * f, sn[1] * f, sn[2] * f
        ysn = yf - nl
        L(yf - nl * 0.30, yf + 0.01, nw * 1.18, z0, z0 + nh + 0.045 * f, 'A1', 'head')              # the step from brow to nose
        L(ysn, yf, nw, z0 + nh * 0.4, z0 + nh, ks, 'head')
        L(ysn, yf + 0.03 * f, nw + 0.003, z0, z0 + nh * 0.45, low, 'head')
        L(ysn + 0.03 * f, yf - nl * 0.28, nw * 0.7, z0 + nh, z0 + nh + 0.022 * f, 'A2', 'head')
        if nose:
            L(ysn - 0.018 * f, ysn + 0.035 * f, nw * 0.62, z0 + nh * 0.58, z0 + nh + 0.014 * f, nose, 'head')
        L(ysn + 0.02 * f, py, nw * 0.8, z0 - 0.006 * f, z0 + 0.004 * f, 'MO', 'head')
        s = es * f
        if eyes == 'side':
            self.side_eye(skW, yf + 0.035 * f, z1 - 0.035 * f - s, s, glow=glow)
        else:
            zc = z0 + nh + 0.045 * f + (z1 - z0 - nh - 0.045 * f) * 0.5
            self.eyes_front(yf, skW * 0.60, zc - s * 0.46, zc + s * 0.46, s * 0.52, 'head', glow=glow, brow=brow, d=0.012)
        yj = ysn + 0.02 * f
        L(yj, py + 0.03 * f, nw * 0.92, z0 - 0.065 * f, z0 - 0.006 * f, low, 'jaw')
        L(yf - nl * 0.2, py + 0.03 * f, nw * 1.1, z0 - 0.055 * f, z0 - 0.006 * f, 'A3', 'jaw')
        L(yj + 0.02 * f, py, nw * 0.66, z0 - 0.007 * f, z0 - 0.003 * f, 'MO', 'jaw')
        if fangs:
            side(ysn + 0.02 * f, ysn + 0.05 * f, nw * 0.62, nw * 0.98, z0 - 0.045 * f, z0 + 0.012 * f, 'TE', 'head')
            side(ysn + 0.09 * f, ysn + 0.11 * f, nw * 0.75, nw * 1.0, z0 - 0.022 * f, z0 + 0.012 * f, 'TE', 'head')
            side(yj + 0.045 * f, yj + 0.068 * f, nw * 0.55, nw * 0.85, z0 - 0.01 * f, z0 + 0.028 * f, 'TE', 'jaw')
        return dict(yf=yf, yb=yb, z0=z0, z1=z1, skW=skW, ysn=ysn, nw=nw, nh=nh, f=f, yj=yj)

    def ears(self, H, x0, x1, y, hgt, k='A1', inner='BE', tip='A4', depth=0.05):
        """pointed ears in three steps, light inside, dark tip"""
        f, z1, w = H['f'], H['z1'], H['skW']
        a, b = x0 * w, x1 * w
        m = (b - a) * 0.16
        self.side(y, y + depth * f, a, b, z1 - 0.01, z1 + hgt * 0.45 * f, k, 'head')
        self.side(y, y + depth * f, a + m, b - m * 0.4, z1 + hgt * 0.45 * f, z1 + hgt * 0.78 * f, k, 'head')
        self.side(y, y + depth * f, a + m * 2.4, b - m * 1.2, z1 + hgt * 0.78 * f, z1 + hgt * f, tip, 'head')
        self.side(y - 0.006, y, a + m * 1.4, b - m * 1.4, z1 + 0.012, z1 + hgt * 0.62 * f, inner, 'head')

    def foreleg(self, nm, x, y, t, ztop, zknee, hoof=False, kup='A1', klow='A3', kfoot='A2', sock=None):
        """front leg: shoulder muscle, slim lower leg, paw or cloven hoof"""
        sx = -1 if nm.endswith('R') else 1
        b = 'leg.' + nm
        sp = lambda y0, y1, a, c, z0, z1, k: self.K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
        sp(y - t * 0.75, y + t * 0.8, x - t * 0.5, x + t * 0.62, zknee + (ztop - zknee) * 0.35, ztop, kup)
        sp(y - t * 0.55, y + t * 0.55, x - t * 0.46, x + t * 0.5, zknee, zknee + (ztop - zknee) * 0.4, kup)
        sp(y - t * 0.42, y + t * 0.42, x - t * 0.38, x + t * 0.40, 0.05, zknee + 0.02, klow)
        if sock:
            sp(y - t * 0.45, y + t * 0.45, x - t * 0.41, x + t * 0.43, 0.05, zknee * 0.55, sock)
        self.foot(sp, x, y - t * 0.12, t, hoof, kfoot)

    def hindleg(self, nm, x, y, t, ztop, zhock, hoof=False, kup='A1', klow='A3', kfoot='A2', sock=None):
        """back leg: big thigh, the hock set back, then down and forward to the foot"""
        sx = -1 if nm.endswith('R') else 1
        b = 'leg.' + nm
        sp = lambda y0, y1, a, c, z0, z1, k: self.K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
        zm = zhock + (ztop - zhock) * 0.45
        sp(y - t * 1.05, y + t * 1.05, x - t * 0.5, x + t * 0.66, zm, ztop, kup)
        sp(y - t * 0.75, y + t * 0.85, x + t * 0.66, x + t * 0.76, zm + (ztop - zm) * 0.15, ztop - (ztop - zm) * 0.18, klow)
        sp(y - t * 0.35, y + t * 1.05, x - t * 0.45, x + t * 0.55, zhock, zm + 0.02, kup)
        sp(y + t * 0.35, y + t * 1.1, x - t * 0.36, x + t * 0.40, zhock * 0.42, zhock + 0.03, klow)
        sp(y + t * 0.12, y + t * 0.85, x - t * 0.36, x + t * 0.40, 0.045, zhock * 0.5, sock or klow)
        self.foot(sp, x, y + t * 0.38, t, hoof, kfoot)

    def foot(self, sp, x, y, t, hoof, k):
        if hoof:
            sp(y - t * 0.62, y + t * 0.42, x - t * 0.46, x - t * 0.03, 0.0, 0.07, 'X4')
            sp(y - t * 0.62, y + t * 0.42, x + t * 0.05, x + t * 0.48, 0.0, 0.07, 'X4')
        else:
            sp(y - t * 0.80, y + t * 0.45, x - t * 0.52, x + t * 0.56, 0.0, 0.065, k)
            if not self.lite:
                for dx in (-0.34, 0.02, 0.38):
                    sp(y - t * 0.80 - 0.022, y - t * 0.80, x + t * dx - 0.014, x + t * dx + 0.014, 0.0, 0.035, 'X4')

    # ================================================================== HARE
    def geo_hare(self):
        self.zc = self.hz = z = 0.42
        self.hf = 1.15
        self.hp = (-0.34, z + 0.20)
        legs = [('FL', 0.085, -0.22, z - 0.04), ('FR', 0.085, -0.22, z - 0.04), ('BL', 0.13, 0.18, z + 0.0), ('BR', 0.13, 0.18, z + 0.0)]
        self.bones = _rig(z, (-0.24, z + 0.10), self.hp, self.hf, legs, tail=[(0.36, z + 0.02), (0.46, z + 0.06)])
        self.pivot = (0, *self.hp)

    def build_hare(self):
        K, L, side = self.K, self.L, self.side
        z = self.zc
        L(-0.30, 0.0, 0.135, z - 0.13, z + 0.12, 'A1', 'body')                                       # slim chest
        L(-0.06, 0.36, 0.175, z - 0.17, z + 0.17, 'A1', 'body')                                      # round rump
        L(-0.02, 0.31, 0.195, z - 0.11, z + 0.11, 'A3', 'body')
        L(-0.26, 0.02, 0.095, z + 0.12, z + 0.15, 'A2', 'body')
        L(-0.02, 0.32, 0.125, z + 0.17, z + 0.205, 'A2', 'body')
        L(0.36, 0.40, 0.12, z - 0.11, z + 0.10, 'A1', 'body')
        L(-0.33, -0.28, 0.105, z - 0.10, z + 0.07, 'BE', 'body')
        L(-0.26, 0.28, 0.11, z - 0.19, z - 0.13, 'BE', 'body')
        for nm in ('FL', 'FR'):
            self.foreleg(nm, 0.085, -0.22, 0.10, z + 0.0, 0.17, kfoot='BE')
        for nm, sx in (('BL', 1), ('BR', -1)):                                                       # jumping legs
            b = 'leg.' + nm
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(0.02, 0.32, 0.10, 0.225, 0.16, z + 0.07, 'A1')
            sp(0.06, 0.28, 0.225, 0.24, 0.20, z + 0.02, 'A2')
            sp(0.20, 0.36, 0.11, 0.21, 0.05, 0.20, 'A3')
            sp(-0.06, 0.36, 0.10, 0.22, 0.0, 0.07, 'A1')
            sp(-0.10, -0.06, 0.105, 0.215, 0.0, 0.055, 'BE')
        L(-0.36, -0.20, 0.095, z + 0.02, z + 0.20, 'A1', 'neck')
        py, pz = self.hp
        f = self.hf
        H = self.muzzle(py, pz, f, 0.098, 0.20, 0.20, (0.09, 0.07, 0.10), es=0.085, nose='X2')
        side(H['ysn'] - 0.004, H['ysn'] + 0.02, 0.0, 0.026 * f, H['z0'] - 0.045 * f, H['z0'] + 0.01 * f, 'TE', 'head')     # front teeth
        side(H['yf'] - 0.03 * f, H['yf'] + 0.05 * f, H['skW'] * 0.8, H['skW'] + 0.024 * f, H['z0'] + 0.01 * f, H['z0'] + 0.075 * f, 'BE', 'head')
        for sx in (1, -1):                                                                            # long ears, one a bit bent
            lean = 0.12 if sx > 0 else 0.30
            a = (0.045 * f * sx, H['yb'] - 0.055 * f, H['z1'])
            m = ((0.045 + 0.05 * lean / 0.12 * 0.6) * f * sx, a[1] + 0.03 * f, H['z1'] + 0.17 * f)
            t = ((0.055 + 0.42 * lean) * f * sx, a[1] + 0.09 * f, H['z1'] + (0.36 if sx > 0 else 0.32) * f)
            K.limb(a, m, 0.075 * f, 0.040 * f, 'A1', 'head', extend=0.03)
            K.limb(m, t, 0.066 * f, 0.036 * f, 'A1', 'head', extend=0.03)
            K.limb((a[0], a[1] - 0.019 * f, a[2] + 0.03 * f), (m[0], m[1] - 0.019 * f, m[2]), 0.042 * f, 0.012 * f, 'X2', 'head', extend=0.02)
            d = [q - p for p, q in zip(m, t)]
            tip = tuple(p + 0.72 * q for p, q in zip(m, d))
            K.limb(tip, t, 0.069 * f, 0.039 * f, 'A4', 'head', extend=0.034)
        L(0.39, 0.49, 0.07, z - 0.02, z + 0.11, 'WH', 'tail1')
        L(0.41, 0.47, 0.05, z + 0.11, z + 0.14, 'WH', 'tail1')

    # ================================================================== MOUNTAIN GOAT
    def geo_goat(self):
        self.zc = self.hz = z = 0.72
        self.hf = 1.05
        self.hp = (-0.60, z + 0.30)
        legs = [(n, 0.12, -0.28 if n[0] == 'F' else 0.28, z - 0.04) for n in ('FL', 'FR', 'BL', 'BR')]
        self.bones = _rig(z, (-0.38, z + 0.08), self.hp, self.hf, legs, tail=[(0.42, z + 0.12), (0.52, z + 0.18)])
        self.pivot = (0, *self.hp)

    def build_goat(self):
        K, L, side = self.K, self.L, self.side
        z = self.zc
        self.layers('body', [(-0.42, 0.42, 0.175, z - 0.17, z + 0.17, 'A1'), (-0.36, 0.36, 0.20, z - 0.12, z + 0.10, 'A3'),
                             (-0.38, 0.37, 0.12, z + 0.17, z + 0.205, 'A2')], 'body')
        L(-0.38, -0.08, 0.13, z + 0.19, z + 0.245, 'A1', 'body')                                      # withers
        L(-0.40, 0.40, 0.028, z + 0.20, z + 0.262, 'A4', 'body')                                      # dark line on the back
        L(-0.48, -0.40, 0.145, z - 0.14, z + 0.14, 'A1', 'body')
        for i, y in enumerate((-0.40, -0.26, -0.12, 0.02, 0.16, 0.29)):                              # long shaggy belly hair
            d = (0.17, 0.12, 0.15, 0.10, 0.13, 0.09)[i]
            side(y, y + 0.125, 0.07, 0.185, z - 0.17 - d * 0.6, z - 0.15, 'BE' if i % 2 == 0 else 'A2', 'body')
        L(-0.505, -0.47, 0.10, z - 0.24, z + 0.10, 'BE', 'body')                                     # chest beard
        L(-0.515, -0.49, 0.055, z - 0.31, z - 0.10, 'BE', 'body')
        for nm in ('FL', 'FR'):
            self.foreleg(nm, 0.12, -0.28, 0.145, z + 0.02, 0.34, hoof=True, sock='A4')
        for nm in ('BL', 'BR'):
            self.hindleg(nm, 0.12, 0.27, 0.145, z + 0.04, 0.32, hoof=True, sock='A4')
        for t, w in ((0.0, 0.13), (0.45, 0.115), (0.85, 0.10)):                                      # neck in three steps
            y, zz = -0.42 - 0.17 * t, z + 0.10 + 0.17 * t
            L(y - 0.09, y + 0.09, w, zz - 0.13, zz + 0.12, 'A1', 'neck')
            L(y - 0.10, y - 0.05, w * 0.75, zz - 0.17, zz + 0.0, 'BE', 'neck')
        py, pz = self.hp
        f = self.hf
        H = self.muzzle(py, pz, f, 0.095, 0.20, 0.20, (0.17, 0.07, 0.115), es=0.07, ks='BE')
        side(H['yf'] - 0.10 * f, H['yf'] + 0.10 * f, H['skW'] * 0.55, H['skW'] + 0.004, H['z0'] + 0.055 * f, H['z0'] + 0.085 * f, 'A4', 'head')   # face stripe
        side(H['yb'] - 0.09 * f, H['yb'] - 0.02 * f, H['skW'], H['skW'] + 0.115 * f, H['z1'] - 0.075 * f, H['z1'] - 0.035 * f, 'A1', 'head')      # ears out
        side(H['yb'] - 0.095 * f, H['yb'] - 0.088 * f, H['skW'], H['skW'] + 0.095 * f, H['z1'] - 0.068 * f, H['z1'] - 0.042 * f, 'X2', 'head')
        L(H['yj'] + 0.03 * f, H['yj'] + 0.10 * f, 0.034 * f, H['z0'] - 0.20 * f, H['z0'] - 0.05 * f, 'BE', 'jaw')                                  # goatee
        L(H['yj'] + 0.05 * f, H['yj'] + 0.09 * f, 0.02 * f, H['z0'] - 0.25 * f, H['z0'] - 0.19 * f, 'BE', 'jaw')
        for sx in (1, -1):                                                                            # big ringed horns that curl back
            pts = [(0.045, 0.0, -0.01), (0.062, 0.045, 0.13), (0.088, 0.145, 0.225), (0.120, 0.265, 0.235), (0.148, 0.35, 0.165)]
            pts = [(x * f * sx, H['yb'] - 0.10 * f + y * f, H['z1'] + zz * f) for x, y, zz in pts]
            for i in range(4):
                t = (0.072 - 0.010 * i) * f
                K.limb(pts[i], pts[i + 1], t, t * 1.15, 'HO', 'head', extend=0.018)
                mid = tuple((p + q) / 2 for p, q in zip(pts[i], pts[i + 1]))
                d = [q - p for p, q in zip(pts[i], pts[i + 1])]
                K.limb(tuple(m - 0.12 * v for m, v in zip(mid, d)), tuple(m + 0.12 * v for m, v in zip(mid, d)), t * 1.16, t * 1.32, 'X6', 'head')
            self.spike(pts[4], (0.15 * sx, 0.55, -1), 0.10 * f, 0.036 * f, 'HO', 'HT', 'head')
        L(0.41, 0.50, 0.045, z + 0.06, z + 0.17, 'A1', 'tail1')
        L(0.46, 0.53, 0.035, z + 0.15, z + 0.22, 'A4', 'tail1')

    # ================================================================== WILD BOAR
    def geo_boar(self):
        self.zc = self.hz = z = 0.56
        self.hf = 1.15
        self.hp = (-0.50, z + 0.0)
        legs = [(n, 0.13, -0.26 if n[0] == 'F' else 0.28, z - 0.08) for n in ('FL', 'FR', 'BL', 'BR')]
        self.bones = _rig(z, (-0.36, z + 0.05), self.hp, self.hf, legs, tail=[(0.42, z + 0.08), (0.52, z - 0.02)])
        self.pivot = (0, *self.hp)

    def build_boar(self):
        K, L, side = self.K, self.L, self.side
        z = self.zc
        self.layers('body', [(-0.40, 0.40, 0.19, z - 0.19, z + 0.17, 'A1'), (-0.36, 0.34, 0.215, z - 0.13, z + 0.10, 'A3')], 'body')
        L(-0.40, 0.02, 0.20, z - 0.12, z + 0.23, 'A1', 'body')                                        # high heavy shoulders
        L(-0.36, -0.02, 0.225, z - 0.08, z + 0.15, 'A3', 'body')
        L(-0.38, 0.0, 0.13, z + 0.23, z + 0.27, 'A2', 'body')
        L(0.0, 0.36, 0.12, z + 0.17, z + 0.20, 'A2', 'body')
        L(-0.34, 0.32, 0.13, z - 0.22, z - 0.19, 'BE', 'body')
        for i, y in enumerate((-0.40, -0.32, -0.24, -0.16, -0.08, 0.0, 0.09, 0.18, 0.27)):           # bristles, standing up
            zt = z + (0.26 if y < 0 else 0.19)
            self.spike((0, y + 0.03, zt - 0.01), (0, 0.5, 1), 0.15 - 0.008 * i, 0.055, 'A4', 'LV', 'body')
        for y, zz in ((-0.20, 0.02), (0.06, -0.05), (0.22, 0.02), (-0.05, 0.10)):                    # tufts on the flanks
            side(y, y + 0.09, 0.20 if y > 0 else 0.212, 0.232 if y <= 0 else 0.222, z + zz - 0.05, z + zz + 0.01, 'A4', 'body')
        for nm in ('FL', 'FR'):
            self.foreleg(nm, 0.13, -0.26, 0.155, z - 0.02, 0.25, hoof=True, klow='A4')
        for nm in ('BL', 'BR'):
            self.hindleg(nm, 0.13, 0.26, 0.15, z + 0.02, 0.25, hoof=True, klow='A4')
        L(-0.54, -0.34, 0.16, z - 0.13, z + 0.19, 'A1', 'neck')
        L(-0.52, -0.38, 0.175, z - 0.09, z + 0.12, 'A3', 'neck')
        py, pz = self.hp
        f = self.hf
        H = self.muzzle(py, pz, f, 0.125, 0.22, 0.24, (0.22, 0.082, 0.125), es=0.062, nose=None)
        yn = H['ysn']
        L(yn - 0.035 * f, yn + 0.012 * f, H['nw'] * 1.14, H['z0'] + 0.004 * f, H['z0'] + 0.145 * f, 'X2', 'head')      # the flat snout
        side(yn - 0.040 * f, yn - 0.034 * f, 0.018 * f, 0.055 * f, H['z0'] + 0.045 * f, H['z0'] + 0.095 * f, 'EY', 'head')
        self.ears(H, 0.45, 1.05, H['yb'] - 0.11 * f, 0.13, k='A3', inner='X2', tip='A4')
        for sx in (1, -1):                                                                            # tusks
            self.spike((H['nw'] * 1.0 * sx, yn + 0.075 * f, H['z0'] - 0.03 * f), (0.65 * sx, -0.35, 1), 0.19 * f, 0.055 * f, 'HO', 'HT', 'jaw')
            self.spike((H['nw'] * 0.98 * sx, yn + 0.135 * f, H['z0'] + 0.0 * f), (0.8 * sx, -0.2, 0.7), 0.10 * f, 0.042 * f, 'HO', 'HT', 'head')
        side(H['yf'] + 0.06 * f, H['yf'] + 0.17 * f, H['skW'] + 0.015 * f, H['skW'] + 0.045 * f, H['z0'] - 0.03 * f, H['z0'] + 0.08 * f, 'A4', 'head')   # whiskers
        L(0.40, 0.46, 0.025, z - 0.02, z + 0.10, 'A3', 'tail1')
        L(0.42, 0.48, 0.04, z - 0.13, z - 0.02, 'A4', 'tail1')

    # ================================================================== WOLF / MOON FOX share a build
    def geo_wolf(self):
        fox = self.T.get('Fox')
        self.zc = self.hz = z = 0.54 if fox else 0.68
        self.hf = 1.08 if fox else 1.05
        self.hp = (-0.50, z + 0.17) if fox else (-0.60, z + 0.16)
        x = 0.095 if fox else 0.115
        legs = [(n, x, -0.27 if n[0] == 'F' else 0.27, z - 0.04) for n in ('FL', 'FR', 'BL', 'BR')]
        tail = [(0.38, z + 0.07), (0.56, z + 0.12), (0.76, z + 0.24), (0.92, z + 0.42)] if fox else [(0.42, z + 0.07), (0.60, z - 0.02), (0.76, z - 0.13), (0.90, z - 0.24)]
        self.tail = tail
        self.bones = _rig(z, (-0.38, z + 0.06), self.hp, self.hf, legs, tail=tail)
        self.pivot = (0, *self.hp)

    def build_wolf(self):
        K, L, side, fox = self.K, self.L, self.side, self.T.get('Fox')
        z = self.zc
        q = 0.80 if fox else 1.0
        hw, hh = 0.155 * q, 0.17 * q
        self.layers('body', [(-0.38, 0.38, hw * 0.92, z - hh * 0.75, z + hh * 0.85, 'A1')], 'body')
        L(-0.42, 0.02, hw * 1.08, z - hh * 1.05, z + hh, 'A1', 'body')                                # deep chest
        L(-0.36, -0.02, hw * 1.22, z - hh * 0.70, z + hh * 0.60, 'A3', 'body')
        L(0.02, 0.34, hw * 1.0, z - hh * 0.50, z + hh * 0.50, 'A3', 'body')
        L(-0.40, 0.36, hw * 0.70, z + hh * 0.85, z + hh * 1.12, 'LV', 'body')                         # dark saddle
        L(-0.36, 0.30, hw * 0.95, z + hh * 0.72, z + hh * 0.92, 'LV', 'body')
        for i, y in enumerate((-0.33, -0.18, -0.03, 0.12)):                                          # saddle hangs down in tufts
            side(y, y + 0.09, hw * 0.9, hw * 1.25, z + hh * (0.22 if i % 2 == 0 else 0.42), z + hh * 0.78, 'LV', 'body')
        L(-0.35, 0.05, hw * 0.75, z - hh * 1.17, z - hh * 1.0, 'BE', 'body')
        L(0.05, 0.34, hw * 0.62, z - hh * 0.88, z - hh * 0.72, 'BE', 'body')
        L(-0.47, -0.41, hw * 0.92, z - hh * 0.95, z + hh * 0.6, 'BE', 'body')
        x = 0.095 if fox else 0.115
        t = 0.105 if fox else 0.135
        for nm in ('FL', 'FR'):
            self.foreleg(nm, x, -0.27, t, z + 0.0, z * 0.48, kfoot='A4' if fox else 'A2', sock='A4' if fox else None, klow='A2' if not fox else 'A1')
        for nm in ('BL', 'BR'):
            self.hindleg(nm, x, 0.25, t, z + 0.03, z * 0.46, kfoot='A4' if fox else 'A2', sock='A4' if fox else None, klow='A3')
        # neck with a thick ruff
        ny, nz = self.hp[0], self.hp[1]
        for tt, w in ((0.05, 1.0), (0.45, 0.92), (0.85, 0.8)):
            y, zz = -0.40 + (ny + 0.42) * tt, z + 0.05 + (nz - z - 0.05) * tt
            L(y - 0.09 * q, y + 0.10 * q, hw * w, zz - 0.15 * q, zz + 0.13 * q, 'A1', 'neck')
            side(y - 0.02, y + 0.07 * q, hw * w, hw * w + 0.022, zz - 0.12 * q, zz + 0.06 * q, 'A2' if tt != 0.45 else 'A3', 'neck')
            L(y - 0.115 * q, y - 0.07 * q, hw * w * 0.74, zz - 0.18 * q, zz + 0.02, 'BE', 'neck')
            L(y - 0.03, y + 0.09 * q, hw * w * 0.6, zz + 0.13 * q, zz + 0.155 * q, 'LV', 'neck')
        py, pz = self.hp
        f = self.hf * (0.88 if fox else 1.0)
        H = self.muzzle(py, pz, f, 0.112, 0.20, 0.21, (0.20 if fox else 0.21, 0.052 if fox else 0.064, 0.09 if fox else 0.105), eyes='front',
                        es=0.062, glow=bool(self.T.get('GlowEyes')), nose='X4', fangs=not fox, brow='flat' if fox else 'angry')
        side(H['yf'] + 0.02 * f, H['yb'] - 0.03 * f, H['skW'] + 0.012 * f, H['skW'] + 0.05 * f, H['z0'] - 0.035 * f, H['z0'] + 0.085 * f, 'BE', 'head')  # cheek fur
        side(H['yf'] + 0.05 * f, H['yb'] - 0.02 * f, H['skW'] + 0.03 * f, H['skW'] + 0.068 * f, H['z0'] - 0.055 * f, H['z0'] + 0.03 * f, 'BE', 'head')
        L(H['yf'] - 0.07 * f, H['yb'] - 0.03 * f, 0.022 * f, H['z1'] - 0.055 * f, H['z1'] + 0.032 * f, 'LV', 'head')     # stripe on the brow
        self.ears(H, 0.22, 1.08, H['yb'] - 0.09 * f, 0.21 if fox else 0.15, tip='A4', inner='X2' if not fox else 'BE')
        T = self.tail
        ws = (0.055, 0.085, 0.10) if fox else (0.050, 0.068, 0.062)
        ks = ('A1', 'A1', 'A2') if fox else ('A1', 'LV', 'A1')
        for i in range(3):
            a, b = (0, *T[i]), (0, *T[i + 1])
            K.limb(a, b, ws[i] * 2, ws[i] * 1.9, ks[i], 'tail%d' % (i + 1), extend=0.05)
        d = [q2 - p2 for p2, q2 in zip(T[2], T[3])]
        a2 = (0, T[2][0] + d[0] * 0.8, T[2][1] + d[1] * 0.8)
        b2 = (0, T[3][0] + d[0] * 0.35, T[3][1] + d[1] * 0.35)
        K.limb(a2, b2, ws[2] * 1.6, ws[2] * 1.5, 'GC' if fox else 'A4', 'tail3', extend=0.03)
        if fox:                                                                                       # moon marks that shine
            for a, b, c, e in ((-0.030, -0.014, 0.030, 0.066), (-0.022, 0.012, 0.022, 0.034), (-0.022, 0.012, 0.062, 0.074)):
                L2 = H['z1'] + 0.022 * f
                K.span(H['yf'] + 0.02 * f + c * f * 1.2, H['yf'] + 0.02 * f + e * f * 1.2, a * f * 1.6, b * f * 1.6, L2, L2 + 0.014 * f, 'GC', 'head')
            for y, zz in ((-0.26, 0.02), (-0.12, 0.05), (0.10, 0.0), (0.22, 0.04)):
                side(y, y + 0.035, hw * 1.0 if y > 0 else hw * 1.22, hw * 1.07 if y > 0 else hw * 1.28, z + zz - 0.018, z + zz + 0.018, 'GC', 'body')

    # ================================================================== BEAR
    def geo_bear(self):
        self.zc = self.hz = z = 0.64
        self.hf = 1.15
        self.hp = (-0.62, z + 0.12)
        legs = [(n, 0.18, -0.30 if n[0] == 'F' else 0.32, z - 0.06) for n in ('FL', 'FR', 'BL', 'BR')]
        self.bones = _rig(z, (-0.42, z + 0.08), self.hp, self.hf, legs, tail=[(0.50, z + 0.10), (0.58, z + 0.06)])
        self.pivot = (0, *self.hp)

    def build_bear(self):
        K, L, side = self.K, self.L, self.side
        z = self.zc
        L(-0.46, 0.46, 0.25, z - 0.24, z + 0.22, 'A1', 'body')
        L(-0.40, 0.40, 0.285, z - 0.18, z + 0.14, 'A3', 'body')
        L(-0.40, 0.40, 0.18, z + 0.22, z + 0.27, 'A2', 'body')
        L(-0.46, -0.08, 0.20, z + 0.24, z + 0.36, 'A1', 'body')                                      # the hump of a grizzly
        L(-0.40, -0.14, 0.13, z + 0.36, z + 0.41, 'A2', 'body')
        L(0.44, 0.50, 0.20, z - 0.18, z + 0.16, 'A1', 'body')
        L(-0.52, -0.44, 0.20, z - 0.20, z + 0.14, 'A1', 'body')
        L(-0.40, 0.38, 0.18, z - 0.28, z - 0.24, 'A4', 'body')
        for i, y in enumerate((-0.38, -0.22, -0.06, 0.10, 0.26)):                                    # shaggy flanks
            zz = z - (0.18, 0.14, 0.20, 0.13, 0.17)[i]
            side(y, y + 0.13, 0.24, 0.30, zz - 0.06, zz + 0.05, 'A1' if i % 2 == 0 else 'A3', 'body')
            side(y + 0.03, y + 0.11, 0.285, 0.302, z + (0.02, 0.06, 0.0, 0.05, 0.01)[i], z + 0.10, 'A2', 'body')
        for nm, sx in (('FL', 1), ('FR', -1), ('BL', 1), ('BR', -1)):
            b = 'leg.' + nm
            fr = nm[0] == 'F'
            y = -0.30 if fr else 0.31
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(y - 0.13, y + 0.13, 0.07, 0.30, 0.30, z + (0.02 if fr else 0.05), 'A1')
            if not fr:
                sp(y - 0.16, y + 0.15, 0.08, 0.31, 0.38, z - 0.0, 'A1')
            sp(y - 0.11, y + 0.12, 0.08, 0.285, 0.06, 0.33, 'A3')
            sp(y - 0.12, y + 0.125, 0.075, 0.292, 0.24, 0.31, 'A1')
            sp(y - 0.19, y + 0.12, 0.07, 0.30, 0.0, 0.09, 'A4')
            for i in range(4):
                xx = 0.10 + i * 0.056
                sp(y - 0.255, y - 0.185, xx - 0.013, xx + 0.013, 0.0, 0.035, 'CL')
        L(-0.62, -0.40, 0.19, z - 0.12, z + 0.26, 'A1', 'neck')
        L(-0.60, -0.42, 0.21, z - 0.06, z + 0.18, 'A3', 'neck')
        L(-0.60, -0.44, 0.12, z + 0.26, z + 0.30, 'A2', 'neck')
        py, pz = self.hp
        f = self.hf
        H = self.muzzle(py, pz, f, 0.145, 0.235, 0.23, (0.17, 0.078, 0.125), eyes='front', es=0.058, ks='BE', nose='X4', fangs=True, brow='angry')
        side(H['yf'] + 0.04 * f, H['yb'] - 0.03 * f, H['skW'] + 0.015 * f, H['skW'] + 0.045 * f, H['z0'] - 0.02 * f, H['z0'] + 0.11 * f, 'A1', 'head')
        yb, z1, w = H['yb'], H['z1'], H['skW']
        side(yb - 0.13 * f, yb - 0.06 * f, w * 0.50, w * 1.08, z1 - 0.02 * f, z1 + 0.065 * f, 'A1', 'head')                       # round ears
        side(yb - 0.13 * f, yb - 0.06 * f, w * 0.60, w * 0.98, z1 + 0.065 * f, z1 + 0.09 * f, 'A1', 'head')
        side(yb - 0.137 * f, yb - 0.13 * f, w * 0.63, w * 0.95, z1 + 0.0, z1 + 0.06 * f, 'A4', 'head')
        L(0.49, 0.56, 0.06, z + 0.0, z + 0.12, 'A1', 'tail1')


def setup(g, spec):
    creature_kit.Creature, old = RunCreature, creature_kit.Creature
    try:
        creature_kit.setup(g, spec)
    finally:
        creature_kit.Creature = old
    g['PREVIEW']['target'] = (0, spec.get('look_y', 0.0), spec.get('look_z', 0.6))