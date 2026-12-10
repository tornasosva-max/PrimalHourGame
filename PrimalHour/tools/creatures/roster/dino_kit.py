# dino_kit: shared box-rig generator for the PRIMAL HOUR dino roster (LihFolk stud-voxel skill, box rig method).
# One builder per DinoBuilder form (Biped, Quad, Croc, Flyer, Sauropod) with the SAME proportions as the game's own
# dinos (src/shared/Modules/DinoBuilder.luau, units of Size s; here s = 1 metre and STUDS = Size, so every model
# comes out at its game size), the cartoony look the owner approved on the Ashborn Carnotaurus (v125): stepped
# boxes in 4 tones with fixed jobs, a light belly, a real neck, ONE big eye per side (dark rim, iris, pupil looking
# ahead, 2 shines), friendly bigger head. Species traits come from the Look table in Config/Dinos (Crest, Frill,
# Horns, Sail, Feathers, Plates, Club, Crystals, GlowLure ...).
# Used by dino_box.py (one species per Blender run, picked by the PH_DINO environment variable); specs in species.py.
# Units: metres, Z up, front = -Y, left = +X.
import math, colorsys

S, TAU = math.sin, math.tau
EASE = lambda u: u * u * (3 - 2 * u)


# ---------------------------------------------------------------- colours
def _rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def _hex(c):
    return '%02x%02x%02x' % tuple(int(round(max(0.0, min(1.0, v)) * 255)) for v in c)


def tone(h, v=1.0, s=1.0):
    H, Sa, V = colorsys.rgb_to_hsv(*_rgb(h))
    return _hex(colorsys.hsv_to_rgb(H, min(1.0, Sa * s), min(1.0, V * v)))


GLOW_KEYS = ('GL', 'GE', 'GC', 'GD', 'GP', 'GU', 'GX')


def palette(c):
    """c: M main hide, B belly, A accent (+ optional S stripes, C crest, H horn, K beak, W wing membrane, I iris,
    G glow (throat / crystals / lure), E glow eyes, D/P extra gem colours)"""
    M, B, A = c['M'], c['B'], c['A']
    St, Cr, Ho, W = c.get('S', A), c.get('C', A), c.get('H', 'efe3c4'), c.get('W', A)
    G = c.get('G', A)
    return dict(A1=M, A2=tone(M, 1.16, 0.88), A3=tone(M, 0.86), A4=tone(M, 0.64, 1.05),
                BE=B, BL=tone(B, 1.08, 0.75), LV=St, LY=tone(St, 1.2, 0.65),
                CR=Cr, CS=tone(Cr, 0.74, 1.05), HO=Ho, HT=c.get('HT', tone(Ho, 1.08, 0.55)),
                BK=c.get('K', 'f0d79a'), WM=W, WE=c.get('WE', tone(W, 0.7, 1.05)),
                EY='1a1418', IR=c.get('I', 'ffc22e'), WH='ffffff', TE='fff4e2', CL=c.get('CL', 'f2e4c6'), MO='8a2a24',
                GL=c.get('GT', 'ff7a1a'), GE=c.get('E', A), GC=G, GD=c.get('D', G), GP=c.get('P', G), GU=G,
                # v131 night-boss accessories (crowns, hats, keys, trees ...): X1..X6 solid, GX glowing
                X1=c.get('X1', 'f2c230'), X2=c.get('X2', 'e8403a'), X3=c.get('X3', 'ffffff'), X4=c.get('X4', '1a1418'),
                X5=c.get('X5', 'efe3c4'), X6=c.get('X6', 'fff4e2'), GX=c.get('GX', c.get('E', A)))


# ---------------------------------------------------------------- the kit
class Dino:
    def __init__(self, spec):
        self.spec, self.T, self.lite = spec, spec.get('traits', {}), spec.get('lite', False)
        self.form = spec['form']
        self.f_head = spec.get('hf')
        getattr(self, 'geo_' + self.form.lower())()

    # -- helpers (set in build)
    def L(self, y0, y1, hw, z0, z1, k, b):
        self.K.span(y0, y1, -hw, hw, z0, z1, k, b)

    def side(self, y0, y1, x0, x1, z0, z1, k, b):
        for sx, s in ((1, 'L'), (-1, 'R')):
            self.K.span(y0, y1, x0 * sx, x1 * sx, z0, z1, k, b.replace('%', s))

    def layers(self, name, rows, b):
        self.parts[name] = rows
        for y0, y1, hw, z0, z1, k in rows:
            self.L(y0, y1, hw, z0, z1, k, b)

    def stripe(self, name, y0, y1, zmin, b, k='LV'):
        """repaint the slice y0..y1 of every layer of a part above zmin (later boxes win the shared faces)"""
        for ly0, ly1, hw, z0, z1, _ in self.parts[name]:
            a, c, d = max(y0, ly0), min(y1, ly1), max(z0, zmin)
            if a < c and d < z1:
                self.L(a, c, hw, d, z1, k, b)

    def spike(self, base, d, L, w, k, tip, b):
        self.K.spike(base, d, L, w, k, tip, b)

    def build(self, K):
        self.K, self.parts = K, {}
        getattr(self, 'build_' + self.form.lower())()

    # ================================================================== HEAD (shared)
    def head(self, py, pz, f, kind='normal', w=0.13, h=0.26, L=0.34, ef=None, teeth=True, glow=None, bone='head',
             jawb='jaw', eye_y=0.05, top_eyes=False):
        """skull + snout + jaw + eyes around the head pivot (py, pz). Returns the numbers traits need."""
        Lb, T, lite = self.L, self.T, self.lite
        glow = T.get('GlowEyes') if glow is None else glow
        ef = ef or max(f, 0.95)
        wf = w / 0.13
        skL, skH, skW = L * f, h * f, w * f
        yb = py + 0.06 * f
        yf = yb - skL
        z0 = pz - 0.08 * f
        z1 = z0 + skH
        Lb(yf, yb, skW, z0, z1, 'A1', bone)                                               # skull core
        Lb(yf + 0.04 * f, yb - 0.04 * f, skW + 0.02 * f, z0 + 0.03 * f, z1 - 0.04 * f, 'A3', bone)   # cheeks
        Lb(yf + 0.04 * f, yb - 0.04 * f, skW * 0.75, z1, z1 + 0.03 * f, 'A2', bone)          # head top
        # ---- snout
        if kind == 'normal':
            snL, sw = 0.20 * f, 0.115 * f * wf
            Lb(yf - snL, yf, sw, z0 + 0.02 * f, z0 + 0.18 * f, 'A1', bone)
            Lb(yf - snL + 0.01 * f, yf, sw * 0.78, z0 + 0.18 * f, z0 + 0.20 * f, 'A2', bone)
            Lb(yf - snL, yf - snL + 0.07 * f, sw * 0.6, z0 + 0.18 * f, z0 + 0.22 * f, 'A1', bone)     # nose bump
        elif kind == 'long':
            snL, sw = 0.40 * f, 0.085 * f * wf
            Lb(yf - snL, yf, sw, z0 + 0.01 * f, z0 + 0.12 * f, 'A1', bone)
            Lb(yf - snL * 0.75, yf, sw * 0.75, z0 + 0.12 * f, z0 + 0.15 * f, 'A2', bone)
            Lb(yf - snL - 0.03 * f, yf - snL + 0.08 * f, sw * 1.2, z0, z0 + 0.135 * f, 'A1', bone)  # rosette tip
        elif kind == 'beak':
            snL, sw = 0.24 * f, 0.09 * f * wf
            Lb(yf - snL * 0.5, yf, sw, z0 + 0.03 * f, z0 + 0.16 * f, 'BK', bone)
            Lb(yf - snL, yf - snL * 0.5, sw * 0.7, z0 + 0.04 * f, z0 + 0.12 * f, 'BK', bone)
            Lb(yf - snL - 0.025 * f, yf - snL, sw * 0.35, z0 + 0.0, z0 + 0.09 * f, 'BK', bone)     # hooked tip
        elif kind == 'spear':      # pterosaur: long pointed beak
            snL, sw = 0.42 * f, 0.075 * f * wf
            Lb(yf - snL * 0.45, yf, sw, z0 + 0.03 * f, z0 + 0.16 * f, 'BK', bone)
            Lb(yf - snL * 0.8, yf - snL * 0.45, sw * 0.68, z0 + 0.05 * f, z0 + 0.13 * f, 'BK', bone)
            Lb(yf - snL, yf - snL * 0.8, sw * 0.4, z0 + 0.07 * f, z0 + 0.11 * f, 'BK', bone)
        elif kind == 'duck':       # hadrosaur: wide flat bill
            snL, sw = 0.24 * f, 0.11 * f * wf
            Lb(yf - snL * 0.55, yf, sw, z0 + 0.02 * f, z0 + 0.17 * f, 'A1', bone)
            Lb(yf - snL * 0.6, yf - snL * 0.25, sw * 0.8, z0 + 0.17 * f, z0 + 0.20 * f, 'A2', bone)
            Lb(yf - snL, yf - snL * 0.45, sw * 1.12, z0, z0 + 0.09 * f, 'BK', bone)
            Lb(yf - snL - 0.03 * f, yf - snL, sw * 0.9, z0 + 0.01 * f, z0 + 0.08 * f, 'BK', bone)
        elif kind == 'parrot':     # ceratopsian: deep face + hooked beak
            snL, sw = 0.20 * f, 0.11 * f * wf
            Lb(yf - snL * 0.7, yf, sw, z0 + 0.0, z0 + 0.20 * f, 'A1', bone)
            Lb(yf - snL * 0.7, yf - snL * 0.2, sw * 0.75, z0 + 0.20 * f, z0 + 0.23 * f, 'A2', bone)
            Lb(yf - snL, yf - snL * 0.7, sw * 0.62, z0 - 0.05 * f, z0 + 0.17 * f, 'BK', bone)
            Lb(yf - snL - 0.03 * f, yf - snL, sw * 0.4, z0 - 0.07 * f, z0 + 0.10 * f, 'BK', bone)
        else:                      # 'blunt': short round muzzle (sauropod, ankylosaur, geodon)
            snL, sw = 0.13 * f, 0.12 * f * wf
            Lb(yf - snL, yf, sw, z0 + 0.0, z0 + 0.17 * f, 'A1', bone)
            Lb(yf - snL + 0.02 * f, yf, sw * 0.78, z0 + 0.17 * f, z0 + 0.20 * f, 'A2', bone)
            Lb(yf - snL - 0.02 * f, yf - snL, sw * 0.8, z0 + 0.01 * f, z0 + 0.13 * f, 'BK' if kind == 'blunt_beak' else 'A1', bone)
        ysn = yf - snL - (0.03 * f if kind in ('long', 'duck', 'parrot') else 0)
        beaky = kind in ('beak', 'spear', 'duck', 'parrot', 'blunt_beak')
        if kind in ('normal', 'blunt', 'long') and not lite:                                    # nostrils
            nz = z0 + (0.12 if kind == 'normal' else 0.08) * f
            self.side(ysn - 0.005, ysn + 0.0, 0.03 * f * wf, 0.06 * f * wf, nz, nz + 0.03 * f, 'A4', bone)
        # mouth inside (shows when the jaw opens)
        Lb(ysn + 0.02 * f, py, min(skW, sw) * 0.85, z0, z0 + 0.02 * f, 'MO', bone)
        if T.get('Fire'):
            Lb(py - 0.08 * f, py, 0.07 * f, z0 - 0.03 * f, z0, 'GL', bone)                     # molten throat
        # teeth (carnivores)
        if teeth and not beaky:
            if kind == 'long':
                for i in range(3 if lite else 4):
                    y = ysn + 0.07 * f + i * 0.08 * f
                    self.side(y, y + 0.025 * f, sw * 0.72, sw * 0.95, z0 - 0.025 * f, z0 + 0.01 * f, 'TE', bone)
            else:
                fangs = ((0.08, 0.035), (-0.08, 0.035)) if lite else ((0.08, 0.035), (0.035, 0.02), (-0.035, 0.02), (-0.08, 0.035))
                for x, lt in fangs:
                    x *= f * wf
                    self.K.span(ysn + 0.002 * f, ysn + 0.03 * f, x - 0.015 * f, x + 0.015 * f, z0 + 0.02 * f - lt * f, z0 + 0.02 * f, 'TE', bone)
                if not lite:
                    self.side(ysn + 0.12 * f, ysn + 0.15 * f, sw * 0.83, sw, z0 - 0.01 * f, z0 + 0.02 * f, 'TE', bone)
        # ---- eyes: ONE per side, big, on the side of the skull near the top
        eL, eH = 0.16 * ef, 0.14 * ef
        ey0 = yf + eye_y * f
        ez1 = z1 - 0.01 * f + (0.06 * ef if top_eyes else 0)
        ez0 = ez1 - eH
        xF = skW - (0.03 * ef if top_eyes else 0)
        if top_eyes:   # crocs: eyes bulge on top of the head, a bump under each
            self.side(ey0 - 0.01 * f, ey0 + eL + 0.01 * f, skW * 0.35, xF, z1, ez0 + 0.02 * ef, 'A1', bone)
        if glow:   # glowing eye: smaller dark socket + ONE flat glow colour as 2 crossed boxes (round, not a visor)
            self.side(ey0 + 0.02 * ef, ey0 + eL - 0.02 * ef, xF, xF + 0.035 * ef, ez0 + 0.02 * ef, ez1 - 0.01 * ef, 'EY', bone)
            self.side(ey0 + 0.035 * ef, ey0 + eL - 0.035 * ef, xF + 0.035 * ef, xF + 0.045 * ef, ez0 + 0.05 * ef, ez1 - 0.04 * ef, 'GE', bone)
            self.side(ey0 + 0.055 * ef, ey0 + eL - 0.055 * ef, xF + 0.035 * ef, xF + 0.045 * ef, ez0 + 0.035 * ef, ez1 - 0.025 * ef, 'GE', bone)
        else:
            self.side(ey0, ey0 + eL, xF, xF + 0.035 * ef, ez0, ez1, 'EY', bone)                # dark rim
            self.side(ey0 + 0.01 * ef, ey0 + eL - 0.01 * ef, xF + 0.035 * ef, xF + 0.04 * ef, ez0 + 0.01 * ef, ez1 - 0.01 * ef, 'IR', bone)
            self.side(ey0 + 0.01 * ef, ey0 + 0.07 * ef, xF + 0.04 * ef, xF + 0.045 * ef, ez0 + 0.03 * ef, ez1 - 0.03 * ef, 'EY', bone)
            self.side(ey0 + 0.058 * ef, ey0 + 0.085 * ef, xF + 0.045 * ef, xF + 0.05 * ef, ez1 - 0.05 * ef, ez1 - 0.02 * ef, 'WH', bone)
            if not lite:
                self.side(ey0 + 0.115 * ef, ey0 + 0.13 * ef, xF + 0.04 * ef, xF + 0.045 * ef, ez0 + 0.02 * ef, ez0 + 0.035 * ef, 'WH', bone)
        if T.get('BrowRidges'):
            self.side(ey0 - 0.04 * ef, ey0 + eL + 0.04 * ef, skW * 0.45, xF + 0.05 * ef, ez1, ez1 + 0.05 * ef, 'A4', bone)
            self.side(ey0 - 0.01 * ef, ey0 + eL + 0.01 * ef, skW * 0.5, xF + 0.03 * ef, ez1 + 0.05 * ef, ez1 + 0.07 * ef, 'A3', bone)
        else:
            self.side(ey0 - 0.03 * ef, ey0 + eL + 0.03 * ef, skW * 0.69, xF + 0.04 * ef, ez1, ez1 + 0.035 * ef, 'A4', bone)
        # ---- lower jaw (opens for roars / bites / breath)
        yj = ysn + 0.04 * f
        jw = max(sw, skW * 0.7) * 1.04
        zj = z0 - 0.10 * f
        Lb(yj, py + 0.04 * f, jw, zj, z0 - 0.01 * f, 'A1', jawb)
        if beaky:
            Lb(yj - 0.02 * f, yf, jw * 0.85, zj + 0.01 * f, z0 - 0.005 * f, 'BK', jawb)
        Lb(yj + 0.04 * f, py, jw * 0.75, zj - 0.03 * f, zj, 'BE', jawb)                        # chin / throat
        Lb(yj + 0.04 * f, py - 0.02 * f, jw * 0.7, z0 - 0.01 * f, z0 - 0.005 * f, 'MO', jawb)  # tongue
        if teeth and not beaky:
            for x in ((0.065,) if not lite else (0.065,)):
                self.side(yj + 0.01 * f, yj + 0.04 * f, (x - 0.0125) * f * wf, (x + 0.0125) * f * wf, z0 - 0.01 * f, z0 + 0.015 * f, 'TE', jawb)
        return dict(yf=yf, yb=yb, z0=z0, z1=z1, skW=skW, ysn=ysn, sw=sw, yj=yj, zj=zj, f=f, ey0=ey0, eL=eL, ez1=ez1)

    def head_traits(self, H, bone='head'):
        """crests, domes, horns, lures from the Look table"""
        T, Lb, lite = self.T, self.L, self.lite
        f, yf, yb, z0, z1, skW = H['f'], H['yf'], H['yb'], H['z0'], H['z1'], H['skW']
        crest = T.get('Crest')
        if crest == 'Tube':        # Parasaurolophus: long hollow tube sweeping back over the neck
            for i in range(5):
                y0 = yb - 0.15 * f + i * 0.09 * f
                z = z1 - 0.01 * f + i * 0.045 * f
                Lb(y0, y0 + 0.13 * f, 0.06 * f - i * 0.003 * f, z, z + 0.10 * f, 'CR' if i < 4 else 'CS', bone)
            Lb(yf + 0.06 * f, yb - 0.10 * f, 0.05 * f, z1 - 0.01 * f, z1 + 0.05 * f, 'CR', bone)     # rises off the brow
        elif crest == 'Back':      # pterosaur blade
            rows = ((-0.10, 0.02, -0.02, 0.07), (0.0, 0.14, 0.02, 0.10), (0.12, 0.26, 0.05, 0.12), (0.24, 0.36, 0.08, 0.13))
            for i, (a, b, c, d) in enumerate(rows):
                Lb(yb + a * f, yb + b * f, 0.025 * f, z1 + c * f, z1 + d * f, 'CS' if i == 3 else 'CR', bone)
        if T.get('Dome'):          # Pachycephalosaurus: thick bone dome ringed with knobs
            Lb(yf + 0.02 * f, yb + 0.03 * f, skW + 0.015 * f, z1 - 0.01 * f, z1 + 0.06 * f, 'CR', bone)
            Lb(yf + 0.05 * f, yb, skW * 0.82, z1 + 0.06 * f, z1 + 0.115 * f, 'CR', bone)
            Lb(yf + 0.09 * f, yb - 0.04 * f, skW * 0.5, z1 + 0.115 * f, z1 + 0.145 * f, 'CS', bone)
            for y in ((yb - 0.02 * f, yb + 0.05 * f), (yf + 0.12 * f, yf + 0.19 * f)) if not lite else ((yb - 0.02 * f, yb + 0.05 * f),):
                self.side(y[0], y[1], skW * 0.6, skW + 0.04 * f, z1 - 0.03 * f, z1 + 0.03 * f, 'A4', bone)
        if T.get('DoubleCrest'):   # Dilophosaurus: two half-moon plates
            for i, (a, b, hgt) in enumerate(((-0.05, 0.05, 0.06), (0.04, 0.14, 0.11), (0.13, 0.23, 0.13), (0.22, 0.30, 0.09))):
                self.side(yf + a * f, yf + b * f, 0.025 * f, 0.05 * f, z1, z1 + hgt * f, 'CR', bone)
                if i in (1, 2):
                    self.side(yf + a * f + 0.02 * f, yf + b * f - 0.02 * f, 0.05 * f, 0.055 * f, z1 + 0.02 * f, z1 + hgt * f - 0.02 * f, 'CS', bone)
        if T.get('Horns') == 2:    # short thick horns over the eyes, out and up, hot tips
            for sx in (1, -1):
                self.K.span(yf + 0.14 * f, yf + 0.24 * f, 0.06 * sx * f, 0.15 * sx * f, z1 + 0.01 * f, z1 + 0.055 * f, 'HO', bone)
                self.spike((0.12 * sx * f, yf + 0.19 * f, z1 + 0.04 * f), (0.8 * sx, 0.05, 0.6), 0.17 * f, 0.075 * f, 'HO', 'HT', bone)
        if T.get('Feathers') and not lite:   # little feather tuft on the back of the head
            Lb(yb - 0.10 * f, yb + 0.02 * f, 0.03 * f, z1 + 0.02 * f, z1 + 0.07 * f, 'CR', bone)
            Lb(yb - 0.04 * f, yb + 0.06 * f, 0.025 * f, z1 + 0.06 * f, z1 + 0.10 * f, 'CS', bone)
        if T.get('GlowLure'):      # dangling glow lure under the chin
            jb = 'jaw'
            y = H['yj'] + 0.10 * f
            zj = H['zj']
            Lb(y - 0.015 * f, y + 0.015 * f, 0.015 * f, zj - 0.12 * f, zj, 'A4', jb)
            Lb(y - 0.045 * f, y + 0.045 * f, 0.035 * f, zj - 0.21 * f, zj - 0.12 * f, 'GU', jb)
            Lb(y - 0.03 * f, y + 0.03 * f, 0.05 * f, zj - 0.195 * f, zj - 0.135 * f, 'GU', jb)

    # ================================================================== BIPED
    def geo_biped(self):
        T = self.T
        self.sl = sl = T.get('SlimF', 0.75 if T.get('Slim') else 1.0)
        self.legLen = 1.0 if T.get('Slim') else 0.85
        self.lf = self.legLen / 0.85
        self.hh, self.hw = 0.24 * sl * T.get('Bulk', 1), 0.22 * sl * T.get('Bulk', 1)
        self.hz = self.legLen + 2 * self.hh * 0.15
        self.zc = zc = self.hz + 0.02
        n = T.get('Neck', 1.0)
        a = math.radians(35 + (n - 1) * 25)
        self.nl = nl = 0.4 * n
        self.nb = (-0.52, zc + 0.12 * sl)
        self.nt = (self.nb[0] - nl * math.cos(a), self.nb[1] + nl * math.sin(a))
        self.hf = self.f_head or (1.35 if T.get('BigHead') else 0.8 if T.get('Slim') else 1.0)
        self.tl = T.get('TailLen', 1.0)
        self.armLen = 0.62 if T.get('BigClaws') else 0.24 if T.get('BigHead') else 0.4 if T.get('Slim') else 0.5
        self.armT = (0.10 if T.get('BigClaws') else 0.07 if T.get('BigHead') else 0.085) * sl
        self.kind = 'beak' if T.get('Beak') else 'long' if T.get('LongSnout') else 'duck' if T.get('Duck') else 'normal'
        hz, tl = self.hz, self.tl
        ty = lambda v: 0.48 + (v - 0.48) * tl
        self.ty = ty
        py, pz = self.nt
        jz = pz - 0.08 * self.hf - 0.01 * self.hf
        B = [('root', (0, 0, 0), (0, 0, 0.3), None),
             ('body', (0, 0, hz), (0, 0, hz + 0.28), 'root'),
             ('neck', (0, *self.nb), (0, *self.nt), 'body'),
             ('head', (0, py, pz), (0, py, pz + 0.3), 'neck'),
             ('jaw', (0, py, jz), (0, py - 0.42 * self.hf, jz - 0.04), 'head'),
             ('tail1', (0, ty(0.48), zc + 0.05 * sl), (0, ty(0.90), zc + 0.03 * sl), 'body'),
             ('tail2', (0, ty(0.90), zc + 0.03 * sl), (0, ty(1.30), zc), 'tail1'),
             ('tail3', (0, ty(1.30), zc), (0, ty(1.70), zc - 0.03 * sl), 'tail2')]
        for s, sx in (('L', 1), ('R', -1)):
            B += [(f'leg.{s}', (0.21 * sl * sx, 0.14, hz - 0.06), (0.21 * sl * sx, 0.14, 0.0), 'root'),
                  (f'arm.{s}', ((self.hw - 0.01) * sx, -0.40, zc - 0.03 * sl), ((self.hw - 0.01) * sx, -0.50, zc - 0.15), 'body')]
        if T.get('WindKey'):       # v131 Wind-Up Tyrant: the key on its back is its own bone (the game spins it)
            kz = zc + self.hh + 0.07 * sl
            B.append(('key', (0, 0.06, kz), (0, 0.06, kz + 0.3), 'body'))
        self.bones = B
        self.pivot = (0, py, pz)

    def build_biped(self):
        K, L, T, lite = self.K, self.L, self.T, self.lite
        sl, zc, hh, hw, hz, lf = self.sl, self.zc, self.hh, self.hw, self.hz, self.lf
        ztop = zc + hh + 0.07 * sl
        # ---- body: long level theropod torso, deepest at the chest, light belly
        L(-0.50, 0.34, hw * 0.73, zc - hh - 0.055 * sl, zc - hh, 'BE', 'body')
        self.layers('body', [(-0.54, 0.50, hw, zc - hh, zc + hh, 'A1'), (-0.44, 0.42, hw + 0.03 * sl, zc - hh * 0.75, zc + hh * 0.75, 'A3'),
                             (-0.46, 0.46, hw * 0.72, zc + hh, zc + hh + 0.05 * sl, 'A2'), (-0.30, 0.34, hw * 0.36, zc + hh + 0.05 * sl, ztop, 'A2')], 'body')
        L(-0.60, -0.54, hw * 0.77, zc - hh * 0.83, zc + hh * 0.67, 'BE', 'body')                # chest
        if not lite:
            L(-0.62, -0.60, hw * 0.55, zc - hh * 0.58, zc + hh * 0.42, 'BL', 'body')
        L(-0.60, -0.40, hw * 0.77, zc + hh * 0.25, zc + hh * 1.17, 'A1', 'body')                # shoulders / neck root
        if T.get('Stripes') or T.get('GlowCracks'):
            for y0, y1, zm in ((-0.30, -0.20, zc - hh * 0.17), (-0.02, 0.07, zc + hh * 0.17), (0.30, 0.39, zc - hh * 0.08)):
                self.stripe('body', y0, y1, zm, 'body')
        if T.get('Bumps') and not lite:
            for y in (-0.36, -0.08, 0.20):
                L(y - 0.04, y + 0.04, 0.05 * sl, ztop, ztop + 0.04 * sl, 'A4', 'body')
        if T.get('Sail'):          # Spinosaurus sail: stepped columns, darker top edge, a light band
            for i, hgt in enumerate((0.18, 0.30, 0.40, 0.46, 0.42, 0.32, 0.20)):
                y0 = -0.42 + i * 0.12
                L(y0, y0 + 0.12, 0.03 * sl, ztop - 0.02, ztop + hgt * sl, 'CR', 'body')
                L(y0 + 0.01, y0 + 0.11, 0.032 * sl, ztop + hgt * sl - 0.045 * sl, ztop + hgt * sl, 'CS', 'body')
                L(y0 + 0.01, y0 + 0.11, 0.034 * sl, ztop + hgt * sl * 0.45, ztop + hgt * sl * 0.45 + 0.04 * sl, 'LY', 'body')
        if T.get('Shards'):        # cave crystals growing out of the spine
            for y, hgt in ((-0.30, 0.13), (-0.08, 0.17), (0.16, 0.14)) if not lite else ((-0.20, 0.15), (0.10, 0.14)):
                self.spike((0, y, ztop - 0.02), (0, 0.35, 1), hgt * sl, 0.07 * sl, 'GC', 'GC', 'body')
        if T.get('Feathers'):      # feather crest down the back
            ys = (-0.40, -0.16, 0.10, 0.34) if not lite else (-0.30, 0.0, 0.28)
            for y in ys:
                if lite:
                    L(y - 0.04, y + 0.06, 0.035 * sl, ztop - 0.01, ztop + 0.06 * sl, 'CR', 'body')
                else:
                    self.spike((0, y, ztop - 0.01), (0, 0.7, 1), 0.11 * sl, 0.06 * sl, 'CR', 'CS', 'body')
        # ---- neck: stair-steps rising forward, light throat
        nb, nt = self.nb, self.nt
        k = 3 if self.nl <= 0.45 else 4 if self.nl <= 0.6 else 5
        nk = 1.2 if T.get('BigHead') else 1.0
        for i in range(k):
            t = 0.2 + 0.7 * i / (k - 1)
            cy, cz = nb[0] + (nt[0] - nb[0]) * t, nb[1] + (nt[1] - nb[1]) * t
            yh = max(0.07, 0.11 - 0.04 * i / (k - 1)) * max(sl, 0.85) * nk
            zh = (0.14 - 0.02 * i / (k - 1)) * sl * nk
            nw = (0.14 - 0.015 * i / (k - 1)) * sl * nk
            L(cy - yh, cy + yh, nw, cz - zh, cz + zh, 'A1', 'neck')
            L(cy - yh * 0.7, cy + yh * 0.7, nw * 0.72, cz - zh - 0.03 * sl, cz - zh, 'BE', 'neck')
            if T.get('Feathers') and not lite and i < k - 1:
                L(cy - 0.03, cy + 0.04, 0.03 * sl, cz + zh, cz + zh + 0.045 * sl, 'CR', 'neck')
        # ---- head
        H = self.head(nt[0], nt[1], self.hf, self.kind, teeth=self.spec.get('teeth', True),
                      ef=self.spec.get('ef'))
        if T.get('GlowCracks') and not lite:
            self.side(H['yf'] + 0.05 * H['f'], H['yb'] - 0.05 * H['f'], H['skW'] + 0.02 * H['f'], H['skW'] + 0.025 * H['f'],
                      H['z0'] + 0.05 * H['f'], H['z0'] + 0.08 * H['f'], 'LV', 'head')
        self.head_traits(H)
        # ---- arms
        al, t = self.armLen, self.armT
        x0 = hw - 0.02 * sl
        sy, sz = -0.40, zc - 0.03 * sl
        fz = sz - al * 0.45
        hy = sy - t * 0.6 - al * 0.35
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'arm.' + s
            K.span(sy - t * 0.6, sy + t * 0.6, x0 * sx, (x0 + t * 1.1) * sx, fz, sz + t * 0.5, 'A1', b)          # upper arm
            K.span(hy, sy + t * 0.3, (x0 + 0.005) * sx, (x0 + t) * sx, fz - t * 0.9, fz + 0.01, 'A3', b)       # forearm
            if T.get('BigClaws'):
                for dx in (0.2, 0.5, 0.8):
                    self.spike(((x0 + t * dx) * sx, hy + 0.02, fz - t * 0.8), (0, -0.5, -1), 0.40, 0.065, 'CL', 'CL', b)
            else:
                for dx in ((0.25, 0.75) if lite or T.get('BigHead') else (0.2, 0.5, 0.8)):
                    xc = x0 + t * dx
                    K.span(hy - 0.035 * sl, hy, (xc - 0.012 * sl) * sx, (xc + 0.012 * sl) * sx, fz - t * 0.9 - 0.035 * sl, fz - t * 0.9 + 0.02 * sl, 'CL', b)
            if T.get('Feathers'):
                K.span(hy + 0.02, sy + t * 0.3, (x0 + 0.01) * sx, (x0 + t * 0.8) * sx, fz - t * 0.9 - 0.07 * sl, fz - t * 0.9, 'CR', b)
        # ---- legs (digitigrade zig-zag): big thigh, shin set back, ankle forward, wide foot, 3 clawed toes
        xs, fs = sl, max(sl, 0.85)
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'leg.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.04, 0.32, 0.12 * xs, 0.31 * xs, 0.52 * lf, hz + 0.10 * sl, 'A1')               # thigh
            if not lite:
                sp(0.00, 0.28, 0.31 * xs, 0.33 * xs, 0.58 * lf, hz + 0.04 * sl, 'A3')            # thigh side step
            sp(0.02, 0.26, 0.14 * xs, 0.29 * xs, hz + 0.10 * sl, hz + 0.13 * sl, 'A2')           # thigh top
            if T.get('Stripes') or T.get('GlowCracks'):
                sp(0.10, 0.17, 0.33 * xs if not lite else 0.31 * xs, 0.335 * xs, 0.66 * lf, 0.92 * lf, 'LV')
            sp(0.12, 0.28, 0.15 * xs, 0.28 * xs, 0.20 * lf, 0.54 * lf, 'A3')                     # shin, set back
            sp(0.06, 0.22, 0.16 * xs, 0.27 * xs, 0.07, 0.22 * lf, 'A3')                          # ankle forward
            sp(-0.16, 0.20, 0.12 * fs, 0.31 * fs, 0.00, 0.07, 'A4')                              # foot
            if not lite:
                sp(-0.12, 0.16, 0.14 * fs, 0.29 * fs, 0.07, 0.09, 'A3')                          # foot top
            for i, dx in enumerate((0.145, 0.215, 0.285)):
                dx *= fs
                sp(-0.24, -0.16, dx - 0.025 * fs, dx + 0.025 * fs, 0.00, 0.06, 'A4')
                if T.get('Claws') and i == 0:     # raptor sickle claw on the inner toe, held up
                    sp(-0.20, -0.14, dx - 0.018 * fs, dx + 0.018 * fs, 0.06, 0.13, 'CL')
                    sp(-0.24, -0.20, dx - 0.014 * fs, dx + 0.014 * fs, 0.10, 0.135, 'CL')
                else:
                    sp(-0.28, -0.24, dx - 0.017 * fs, dx + 0.017 * fs, 0.00, 0.04, 'CL')
        # ---- tail: long, tapering, held out level; light underside, stripes, tip
        ty = self.ty
        self.layers('tail1', [(ty(0.48), ty(0.90), 0.15 * sl, zc - 0.10 * sl, zc + 0.20 * sl, 'A1'),
                              (ty(0.50), ty(0.86), 0.17 * sl, zc - 0.06 * sl, zc + 0.16 * sl, 'A3'),
                              (ty(0.50), ty(0.86), 0.10 * sl, zc + 0.20 * sl, zc + 0.23 * sl, 'A2')], 'tail1')
        L(ty(0.50), ty(0.86), 0.10 * sl, zc - 0.12 * sl, zc - 0.10 * sl, 'BE', 'tail1')
        self.layers('tail2', [(ty(0.90), ty(1.30), 0.11 * sl, zc - 0.10 * sl, zc + 0.12 * sl, 'A1'),
                              (ty(0.92), ty(1.26), 0.125 * sl, zc - 0.07 * sl, zc + 0.09 * sl, 'A3'),
                              (ty(0.92), ty(1.26), 0.07 * sl, zc + 0.12 * sl, zc + 0.14 * sl, 'A2')], 'tail2')
        L(ty(0.92), ty(1.26), 0.07 * sl, zc - 0.115 * sl, zc - 0.10 * sl, 'BE', 'tail2')
        self.layers('tail3', [(ty(1.30), ty(1.68), 0.075 * sl, zc - 0.10 * sl, zc + 0.05 * sl, 'A1'),
                              (ty(1.32), ty(1.64), 0.045 * sl, zc + 0.05 * sl, zc + 0.065 * sl, 'A2')], 'tail3')
        if T.get('Stripes') or T.get('GlowCracks'):
            for name, y0, y1, zm in (('tail1', 0.62, 0.70, -0.02), ('tail2', 1.06, 1.13, -0.04), ('tail3', 1.44, 1.50, -0.06)):
                self.stripe(name, ty(y0), ty(y1), zc + zm * sl, name)
        if T.get('GlowCracks'):
            L(ty(1.68), ty(1.76), 0.055 * sl, zc - 0.09 * sl, zc + 0.03 * sl, 'LV', 'tail3')
            L(ty(1.76), ty(1.79), 0.03 * sl, zc - 0.06 * sl, zc + 0.0, 'LY', 'tail3')
        elif T.get('Feathers'):    # feather fan at the tail tip
            L(ty(1.62), ty(1.80), 0.10 * sl, zc - 0.07 * sl, zc + 0.03 * sl, 'CR', 'tail3')
            if not lite:
                L(ty(1.74), ty(1.86), 0.06 * sl, zc - 0.05 * sl, zc + 0.01 * sl, 'CS', 'tail3')
        if T.get('Sail'):          # the sail runs on as a low ridge onto the tail
            L(ty(0.50), ty(0.88), 0.03 * sl, zc + 0.23 * sl, zc + 0.31 * sl, 'CR', 'tail1')
        self.extras(H, ztop, (-0.46, 0.46), sl)

    # ================================================================== QUAD
    def geo_quad(self):
        T = self.T
        low = T.get('LowBody')
        self.h, self.w = 0.55 * (0.75 if low else 1), 0.6 * (1.15 if low else 1)
        self.legLen = 0.35 if low else 0.5
        self.hz = self.zc = self.legLen + self.h * 0.2
        self.hh, self.hw = self.h / 2, self.w / 2
        zc, hh, hw = self.zc, self.hh, self.hw
        self.hf = self.f_head or 1.25
        py, pz = -0.68, zc + (0.0 if low else 0.04)
        self.hp = (py, pz)
        jz = pz - 0.09 * self.hf
        B = [('root', (0, 0, 0), (0, 0, 0.3), None),
             ('body', (0, 0, self.hz), (0, 0, self.hz + 0.3), 'root'),
             ('neck', (0, -0.50, zc + 0.02), (0, py, pz), 'body'),
             ('head', (0, py, pz), (0, py, pz + 0.3), 'neck'),
             ('jaw', (0, py, jz), (0, py - 0.4 * self.hf, jz - 0.04), 'head'),
             ('tail1', (0, 0.50, zc + 0.02), (0, 0.80, zc - 0.03), 'body'),
             ('tail2', (0, 0.80, zc - 0.03), (0, 1.08, zc - 0.07), 'tail1'),
             ('tail3', (0, 1.08, zc - 0.07), (0, 1.38, zc - 0.11), 'tail2')]
        self.legs = []
        for nm, sx, y, t in (('FL', 1, -0.32, 0.19), ('FR', -1, -0.32, 0.19), ('BL', 1, 0.32, 0.22), ('BR', -1, 0.32, 0.22)):
            t *= 1.08 if low else 1
            xc = hw - t * 0.45
            self.legs.append((nm, sx, y, t, xc))
            B.append(('leg.' + nm, (xc * sx, y, zc - hh * 0.5), (xc * sx, y, 0.0), 'root'))
        self.bones = B
        self.pivot = (0, py, pz)

    def build_quad(self):
        K, L, T, lite = self.K, self.L, self.T, self.lite
        zc, hh, hw, legLen = self.zc, self.hh, self.hw, self.legLen
        ztop = zc + hh + 0.09
        # ---- body: deep barrel, higher over the hips, light belly
        L(-0.42, 0.42, hw * 0.72, zc - hh - 0.04, zc - hh, 'BE', 'body')
        self.layers('body', [(-0.52, 0.52, hw, zc - hh, zc + hh, 'A1'), (-0.44, 0.46, hw + 0.03, zc - hh * 0.7, zc + hh * 0.55, 'A3'),
                             (-0.46, 0.48, hw * 0.78, zc + hh, zc + hh + 0.05, 'A2'), (-0.26, 0.40, hw * 0.5, zc + hh + 0.05, ztop, 'A2')], 'body')
        L(-0.57, -0.52, hw * 0.72, zc - hh * 0.75, zc + hh * 0.55, 'A1', 'body')                # chest
        L(-0.575, -0.55, hw * 0.5, zc - hh * 0.7, zc + hh * 0.2, 'BE', 'body')
        if T.get('Stripes') or T.get('GlowCracks'):
            for y0, y1, zm in ((-0.30, -0.22, zc), (-0.04, 0.05, zc + hh * 0.2), (0.24, 0.32, zc)):
                self.stripe('body', y0, y1, zm, 'body')
        if T.get('Plates'):        # Ankylosaurus: rows of raised armour knobs (2 steps each, never flat tiles) + flank spikes
            for y in (-0.30, 0.0, 0.30):
                for x in (-0.17, 0.0, 0.17):
                    zb = zc + hh + (0.07 if x == 0 else 0.03)
                    K.span(y - 0.055, y + 0.055, x - 0.055, x + 0.055, zb - 0.02, zb + 0.04, 'CS', 'body')
                    K.span(y - 0.03, y + 0.03, x - 0.03, x + 0.03, zb + 0.04, zb + 0.075, 'HO', 'body')
            for y in (-0.32, -0.06, 0.20, 0.42):
                for sx in (1, -1):
                    self.spike((hw * sx, y, zc + hh * 0.35), (sx, 0.15, 0.35), 0.16, 0.075, 'HO', 'HT', 'body')
        if T.get('Crystals'):      # glowing gems growing out of the back
            gems = (((-0.30, 0.0, 0.30), 'GC'), ((-0.04, 0.0, 0.38), 'GD'), ((0.24, 0.0, 0.30), 'GP'),
                    ((-0.18, 0.15, 0.22), 'GD'), ((0.10, -0.15, 0.24), 'GC'), ((-0.18, -0.15, 0.20), 'GP'), ((0.12, 0.15, 0.22), 'GC'))
            for (y, x, hgt), k in (gems if not lite else gems[:3]):
                self.spike((x, y, zc + hh + 0.03), (x * 3.0, 0.1, 1), hgt * 1.45, 0.13, k, k, 'body')
        # ---- legs: pillar legs, thick upper leg, foot with 3 nails
        for nm, sx, y, t, xc in self.legs:
            b = 'leg.' + nm
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(y - t * 0.62, y + t * 0.62, xc - t * 0.58, xc + t * 0.58, legLen * 0.42, zc - hh * 0.2, 'A1')
            sp(y - t * 0.5, y + t * 0.5, xc - t * 0.46, xc + t * 0.46, 0.07, legLen * 0.42, 'A3')
            if not lite:
                sp(y - t * 0.55, y + t * 0.55, xc - t * 0.62, xc + t * 0.62, legLen * 0.42 - 0.03, legLen * 0.42 + 0.04, 'A1')   # knee
            sp(y - t * 0.62 - 0.02, y + t * 0.55, xc - t * 0.58, xc + t * 0.58, 0.0, 0.07, 'A4')
            for dx in (-0.32, 0.0, 0.32):
                sp(y - t * 0.62 - 0.045, y - t * 0.62 - 0.02, xc + t * dx - 0.03, xc + t * dx + 0.03, 0.0, 0.045, 'CL')
        # ---- neck: short and thick
        py, pz = self.hp
        L(-0.70, -0.48, hw * 0.55, zc - hh * 0.6, zc + hh * 0.72, 'A1', 'neck')
        L(-0.66, -0.50, hw * 0.4, zc - hh * 0.6 - 0.035, zc - hh * 0.6, 'BE', 'neck')
        # ---- head
        f = self.hf
        kind = 'parrot' if T.get('Frill') else 'blunt_beak' if T.get('Plates') else 'blunt'
        wide = 0.16 if T.get('Plates') else 0.14
        H = self.head(py, pz, f, kind, w=wide, h=0.24 if T.get('LowBody') else 0.26, teeth=False, ef=self.spec.get('ef', 1.1))
        yf, yb, z0, z1, skW = H['yf'], H['yb'], H['z0'], H['z1'], H['skW']
        if T.get('Frill'):         # big stepped frill leaning back over the neck, two big spots on the front
            # leans well back over the neck (from the side it must read as a shield, not a fin)
            rows = ((0.00, 0.09, 0.20, -0.10, 0.05), (0.07, 0.17, 0.28, 0.03, 0.15), (0.15, 0.25, 0.26, 0.13, 0.24), (0.23, 0.32, 0.17, 0.22, 0.30))
            for a, c, hw_, za, zb in rows:
                L(yb + a * f, yb + c * f, hw_ * f, z1 + za * f, z1 + zb * f, 'CR', 'head')
            for sx in (1, -1):   # two big spots on the front face
                K.span(yb + 0.045 * f, yb + 0.05 * f, 0.08 * sx * f, 0.19 * sx * f, z1 + 0.06 * f, z1 + 0.17 * f, 'CS', 'head')
                K.span(yb + 0.04 * f, yb + 0.045 * f, 0.11 * sx * f, 0.16 * sx * f, z1 + 0.09 * f, z1 + 0.14 * f, 'LY', 'head')
            if not lite:
                for x in (-0.22, -0.11, 0.0, 0.11, 0.22):     # little knobs round the frill's top edge
                    inner = abs(x) <= 0.17
                    ya, za = (0.24, 0.30) if inner else (0.16, 0.24)
                    K.span(yb + ya * f, yb + (ya + 0.06) * f, (x - 0.028) * f, (x + 0.028) * f, z1 + za * f, z1 + (za + 0.045) * f, 'CS', 'head')
        if T.get('Horns') == 3:    # two long brow horns + a short nose horn
            for sx in (1, -1):
                self.spike((0.08 * sx * f, yf + 0.12 * f, z1 - 0.02 * f), (0.12 * sx, -0.8, 0.6), 0.36 * f, 0.08 * f, 'HO', 'HT', 'head')
            self.spike((0, H['ysn'] + 0.10 * f, z0 + 0.20 * f), (0, -0.35, 1), 0.14 * f, 0.07 * f, 'HO', 'HT', 'head')
        if T.get('Plates'):        # ankylosaur head armour: corner horns + bumps
            for sx in (1, -1):
                self.spike((skW * sx, yb - 0.04 * f, z1 - 0.02 * f), (sx, 0.6, 0.2), 0.12 * f, 0.06 * f, 'HO', 'HT', 'head')
                self.spike((skW * sx, yf + 0.18 * f, z0 + 0.04 * f), (sx, -0.1, -0.5), 0.10 * f, 0.05 * f, 'HO', 'HT', 'head')
            for y in (yf + 0.10 * f, yf + 0.22 * f):
                L(y - 0.03 * f, y + 0.03 * f, skW * 0.5, z1 + 0.03 * f, z1 + 0.06 * f, 'CS', 'head')
        if T.get('Crystals') and not T.get('Frill'):
            for sx in (1, -1):
                self.spike((0.06 * sx * f, yb - 0.10 * f, z1 + 0.02 * f), (sx * 0.5, 0.3, 1), 0.12 * f, 0.06 * f, 'GD', 'GD', 'head')
        # ---- tail: thick base, droops toward the ground
        for name, y0, y1, w, zm, za in (('tail1', 0.50, 0.81, 0.16, zc - 0.01, 0.13), ('tail2', 0.80, 1.09, 0.115, zc - 0.05, 0.10), ('tail3', 1.08, 1.38, 0.075, zc - 0.09, 0.07)):
            w *= hw / 0.30
            self.layers(name, [(y0, y1, w, zm - za, zm + za, 'A1'), (y0 + 0.02, y1 - 0.02, w + 0.02, zm - za * 0.6, zm + za * 0.6, 'A3'),
                               (y0 + 0.02, y1 - 0.02, w * 0.6, zm + za, zm + za + 0.03, 'A2')], name)
            L(y0 + 0.02, y1 - 0.02, w * 0.65, zm - za - 0.02, zm - za, 'BE', name)
        if T.get('Stripes') or T.get('GlowCracks'):
            for name, y0, y1, zm in (('tail1', 0.62, 0.69, zc - 0.03), ('tail2', 0.92, 0.98, zc - 0.07)):
                self.stripe(name, y0, y1, zm, name)
        if T.get('Club'):          # Ankylosaurus tail club
            zm = zc - 0.09
            L(1.34, 1.56, 0.12, zm - 0.10, zm + 0.08, 'A4', 'tail3')
            L(1.37, 1.53, 0.17, zm - 0.07, zm + 0.05, 'CS', 'tail3')
            L(1.37, 1.53, 0.09, zm + 0.08, zm + 0.11, 'A3', 'tail3')
        self.extras(H, ztop, (-0.44, 0.46), 1.0)

    # ================================================================== CROC
    def geo_croc(self):
        self.legLen, self.h, self.w = 0.16, 0.22, 0.38
        self.hh, self.hw = 0.11, 0.19
        self.hz = self.zc = self.legLen + self.h * 0.3
        zc = self.zc
        py, pz = -0.55, zc + 0.0
        self.hp = (py, pz)
        B = [('root', (0, 0, 0), (0, 0, 0.3), None),
             ('body', (0, 0, self.hz), (0, 0, self.hz + 0.2), 'root'),
             ('head', (0, py, pz), (0, py, pz + 0.2), 'body'),
             ('jaw', (0, py + 0.02, pz - 0.06), (0, py - 0.6, pz - 0.08), 'head'),
             ('tail1', (0, 0.55, zc), (0, 0.86, zc - 0.01), 'body'),
             ('tail2', (0, 0.86, zc - 0.01), (0, 1.19, zc - 0.03), 'tail1'),
             ('tail3', (0, 1.19, zc - 0.03), (0, 1.55, zc - 0.05), 'tail2')]
        self.legs = []
        for nm, sx, y in (('FL', 1, -0.33), ('FR', -1, -0.33), ('BL', 1, 0.33), ('BR', -1, 0.33)):
            self.legs.append((nm, sx, y))
            B.append(('leg.' + nm, (self.hw * sx, y, zc - 0.04), (self.hw * sx + 0.15 * sx, y, 0.0), 'root'))
        self.bones = B
        self.pivot = (0, py, pz)

    def build_croc(self):
        K, L, T, lite = self.K, self.L, self.T, self.lite
        zc, hh, hw = self.zc, self.hh, self.hw
        ztop = zc + hh + 0.03
        L(-0.48, 0.48, hw * 0.75, zc - hh - 0.02, zc - hh, 'BE', 'body')
        self.layers('body', [(-0.56, 0.56, hw, zc - hh, zc + hh, 'A1'), (-0.48, 0.48, hw + 0.025, zc - hh * 0.65, zc + hh * 0.5, 'A3'),
                             (-0.50, 0.50, hw * 0.74, zc + hh, ztop, 'A2')], 'body')
        for i in range(7 if not lite else 5):           # back scutes: two rows of armour bumps
            y = -0.42 + i * (0.84 / (6 if not lite else 4))
            self.side(y - 0.04, y + 0.04, 0.03, 0.09, ztop, ztop + 0.035, 'A4', 'body')
        if T.get('Shards'):
            for y, hgt in ((-0.20, 0.12), (0.06, 0.15), (0.30, 0.11)):
                self.spike((0, y, ztop - 0.01), (0, 0.3, 1), hgt, 0.06, 'GC', 'GC', 'body')
        # ---- sprawling legs
        for nm, sx, y in self.legs:
            b = 'leg.' + nm
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(y - 0.06, y + 0.06, hw - 0.03, hw + 0.12, zc - 0.09, zc + 0.02, 'A1')          # upper leg, out sideways
            sp(y - 0.05, y + 0.05, hw + 0.06, hw + 0.15, 0.03, zc - 0.07, 'A3')               # lower leg, down
            sp(y - 0.09, y + 0.06, hw + 0.04, hw + 0.19, 0.0, 0.035, 'A4')                    # foot, flat
            for dx in (0.06, 0.115, 0.17):
                sp(y - 0.115, y - 0.09, hw + dx - 0.012, hw + dx + 0.012, 0.0, 0.025, 'CL')
        # ---- head: flat skull, long snout, bulging eyes on top, toothy grin
        py, pz = self.hp
        f = 1.0
        Lb = L
        Lb(py - 0.24, py + 0.05, 0.15, pz - 0.07, pz + 0.07, 'A1', 'head')                    # skull
        Lb(py - 0.22, py + 0.03, 0.165, pz - 0.04, pz + 0.04, 'A3', 'head')
        Lb(py - 0.22, py + 0.03, 0.11, pz + 0.07, pz + 0.09, 'A2', 'head')
        Lb(py - 0.66, py - 0.24, 0.10, pz - 0.06, pz + 0.03, 'A1', 'head')                    # long snout
        Lb(py - 0.62, py - 0.24, 0.07, pz + 0.03, pz + 0.045, 'A2', 'head')
        Lb(py - 0.70, py - 0.58, 0.11, pz - 0.06, pz + 0.025, 'A1', 'head')                   # wide tip
        Lb(py - 0.68, py - 0.62, 0.06, pz + 0.025, pz + 0.065, 'A1', 'head')                  # nostril bump
        if not lite:
            self.side(py - 0.665, py - 0.635, 0.015, 0.045, pz + 0.065, pz + 0.07, 'A4', 'head')
        Lb(py - 0.66, py, 0.085, pz - 0.06, pz - 0.045, 'MO', 'head')
        for i in range(5 if not lite else 4):                                                # upper teeth (grin)
            y = py - 0.66 + i * 0.09
            self.side(y, y + 0.025, 0.075 if i else 0.09, 0.10 if i else 0.11, pz - 0.085, pz - 0.055, 'TE', 'head')
        ex = 0.13
        self.side(py - 0.20, py - 0.04, 0.05, ex, pz + 0.07, pz + 0.12, 'A1', 'head')         # eye bumps
        self.side(py - 0.19, py - 0.05, ex, ex + 0.03, pz + 0.06, pz + 0.18, 'EY', 'head')
        if T.get('GlowEyes'):
            self.side(py - 0.175, py - 0.065, ex + 0.03, ex + 0.04, pz + 0.085, pz + 0.155, 'GE', 'head')
        else:
            self.side(py - 0.18, py - 0.06, ex + 0.03, ex + 0.035, pz + 0.07, pz + 0.17, 'IR', 'head')
            self.side(py - 0.18, py - 0.13, ex + 0.035, ex + 0.04, pz + 0.09, pz + 0.15, 'EY', 'head')
            self.side(py - 0.14, py - 0.115, ex + 0.04, ex + 0.045, pz + 0.135, pz + 0.16, 'WH', 'head')
        self.side(py - 0.21, py - 0.03, 0.06, ex + 0.035, pz + 0.18, pz + 0.205, 'A4', 'head')  # lids
        # lower jaw
        Lb(py - 0.68, py + 0.02, 0.095, pz - 0.12, pz - 0.06, 'A1', 'jaw')
        Lb(py - 0.60, py - 0.02, 0.075, pz - 0.135, pz - 0.12, 'BE', 'jaw')
        Lb(py - 0.64, py - 0.02, 0.08, pz - 0.06, pz - 0.055, 'MO', 'jaw')
        for i in range(4 if not lite else 3):
            y = py - 0.62 + i * 0.09 + 0.045
            self.side(y, y + 0.025, 0.075, 0.095, pz - 0.075, pz - 0.045, 'TE', 'jaw')
        # ---- tail: thick, tapering, armour ridge on top
        for name, y0, y1, w, za, zm in (('tail1', 0.55, 0.87, 0.15, 0.10, zc - 0.01), ('tail2', 0.86, 1.20, 0.11, 0.08, zc - 0.025),
                                        ('tail3', 1.19, 1.56, 0.07, 0.06, zc - 0.04)):
            self.layers(name, [(y0, y1, w, zm - za, zm + za, 'A1'), (y0 + 0.02, y1 - 0.02, w + 0.02, zm - za * 0.6, zm + za * 0.5, 'A3')], name)
            L(y0 + 0.02, y1 - 0.02, w * 0.6, zm - za - 0.02, zm - za, 'BE', name)
            for i in range(2):
                y = y0 + (i + 0.5) * (y1 - y0) / 2
                if name == 'tail3':
                    L(y - 0.04, y + 0.04, 0.02, zm + za, zm + za + 0.05, 'A4', name)
                else:
                    self.side(y - 0.04, y + 0.04, 0.02, 0.06, zm + za, zm + za + 0.04, 'A4', name)
        self.extras(dict(f=1.0, yf=py - 0.24, yb=py + 0.05, z0=pz - 0.07, z1=pz + 0.09, skW=0.15, ysn=py - 0.66, croc=True),
                    ztop, (-0.46, 0.46), 1.0)

    # ================================================================== FLYER
    def geo_flyer(self):
        T = self.T
        self.hz = self.zc = 0.35
        self.hh, self.hw = 0.09, 0.09
        zc = self.zc
        n = T.get('Neck', 1.0)
        a = math.radians(20 + (n - 1) * 18)
        nl = 0.15 * n
        self.nb = (-0.18, zc + 0.05)
        self.nt = (self.nb[0] - nl * math.cos(a), self.nb[1] + nl * math.sin(a))
        self.hf = self.f_head or 0.75
        py, pz = self.nt
        jz = pz - 0.09 * self.hf
        B = [('root', (0, 0, 0), (0, 0, 0.3), None),
             ('body', (0, 0, self.hz), (0, 0, self.hz + 0.15), 'root'),
             ('neck', (0, *self.nb), (0, py, pz), 'body'),
             ('head', (0, py, pz), (0, py, pz + 0.2), 'neck'),
             ('jaw', (0, py, jz), (0, py - 0.4 * self.hf, jz - 0.03), 'head')]
        for s, sx in (('L', 1), ('R', -1)):
            B += [(f'wing.{s}', (self.hw * sx, -0.04, zc + 0.05), ((self.hw + 0.8) * sx, -0.04, zc + 0.05), 'body'),
                  (f'leg.{s}', (0.05 * sx, 0.10, zc - 0.06), (0.05 * sx, 0.10, zc - 0.28), 'root')]
        self.bones = B
        self.pivot = (0, py, pz)

    def build_flyer(self):
        K, L, T, lite = self.K, self.L, self.T, self.lite
        zc, hh, hw = self.zc, self.hh, self.hw
        L(-0.16, 0.14, hw * 0.75, zc - hh - 0.02, zc - hh, 'BE', 'body')
        self.layers('body', [(-0.20, 0.20, hw, zc - hh, zc + hh, 'A1'), (-0.16, 0.16, hw + 0.015, zc - hh * 0.6, zc + hh * 0.6, 'A3'),
                             (-0.18, 0.16, hw * 0.7, zc + hh, zc + hh + 0.025, 'A2')], 'body')
        L(-0.23, -0.08, hw + 0.02, zc - hh * 0.8, zc + hh * 0.9, 'A1', 'body')               # deep chest / wing roots
        L(-0.235, -0.10, hw * 0.7, zc - hh * 0.8, zc + hh * 0.3, 'BE', 'body')
        L(0.20, 0.27, hw * 0.4, zc - hh * 0.4, zc + hh * 0.3, 'A3', 'body')                   # stubby tail
        if T.get('GlowCracks'):
            for y0, y1 in ((-0.12, -0.08), (0.02, 0.06)):
                self.stripe('body', y0, y1, zc, 'body')
        # ---- neck
        nb, nt = self.nb, self.nt
        k = 2 if T.get('Neck', 1) < 1.5 else 4
        for i in range(k):
            t = 0.25 + 0.6 * i / max(1, k - 1)
            cy, cz = nb[0] + (nt[0] - nb[0]) * t, nb[1] + (nt[1] - nb[1]) * t
            L(cy - 0.055, cy + 0.055, 0.05, cz - 0.05, cz + 0.05, 'A1', 'neck')
            L(cy - 0.04, cy + 0.04, 0.035, cz - 0.065, cz - 0.05, 'BE', 'neck')
        # ---- head: small skull, long spear beak, crest
        H = self.head(nt[0], nt[1], self.hf, 'spear', w=0.12, h=0.24, L=0.30, teeth=False, ef=self.spec.get('ef', 0.85))
        self.head_traits(H)
        # ---- wings: arm bar on the leading edge, stepped membrane behind it, wrist claw, darker trailing edge
        segs = ((0.00, 0.26, 0.30), (0.26, 0.50, 0.23), (0.50, 0.68, 0.14), (0.68, 0.80, 0.06))
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'wing.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.09, -0.01, hw - 0.01, hw + 0.30, zc + 0.02, zc + 0.08, 'A1')                # arm
            sp(-0.08, -0.01, hw + 0.30, hw + 0.52, zc + 0.03, zc + 0.07, 'A3')                # forearm
            sp(-0.07, -0.02, hw + 0.52, hw + 0.81, zc + 0.035, zc + 0.065, 'A2')              # long finger
            sp(-0.11, -0.07, hw + 0.46, hw + 0.50, zc + 0.03, zc + 0.06, 'CL')                # wrist claw
            for x0, x1, ch in segs:
                sp(-0.01, ch - 0.035, hw + x0, hw + x1, zc + 0.035, zc + 0.055, 'WM')
                sp(ch - 0.035, ch, hw + x0, hw + x1, zc + 0.034, zc + 0.056, 'WE')
            if T.get('GlowCracks') and not lite:
                for x0, x1, ch in segs[:3]:
                    sp(0.04, ch - 0.06, hw + x0 + 0.08, hw + x0 + 0.10, zc + 0.033, zc + 0.057, 'LV')
        # ---- legs: small, tucked
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'leg.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(0.06, 0.14, 0.03, 0.08, zc - 0.18, zc - 0.04, 'A3')
            sp(0.03, 0.14, 0.025, 0.085, zc - 0.21, zc - 0.18, 'A4')
            sp(0.0, 0.03, 0.035, 0.075, zc - 0.21, zc - 0.19, 'CL')
        if T.get('WingIcicles'):   # v131 Frostwing: icicles hanging off the wings' trailing edge
            for sx, s in ((1, 'L'), (-1, 'R')):
                for x, ch, ln in ((0.10, 0.27, 0.07), (0.22, 0.27, 0.05), (0.34, 0.21, 0.06), (0.46, 0.21, 0.045), (0.58, 0.13, 0.05)):
                    K.span(ch - 0.04, ch - 0.01, (hw + x - 0.012) * sx, (hw + x + 0.012) * sx, zc + 0.035 - ln, zc + 0.036, 'X5', 'wing.' + s)
        self.extras(H, zc + hh + 0.025, (-0.16, 0.16), 0.45)

    # ================================================================== SAUROPOD
    def geo_sauropod(self):
        self.legLen = 0.38
        self.hh, self.hw = 0.21, 0.19
        self.hz = self.zc = self.legLen + 0.35 * 0.2
        zc = self.zc
        a = math.radians(45)
        self.nb = (-0.27, zc + 0.08)
        self.nt = (self.nb[0] - 0.95 * math.cos(a), self.nb[1] + 0.95 * math.sin(a))
        self.hf = self.f_head or 0.5
        py, pz = self.nt
        jz = pz - 0.09 * self.hf
        B = [('root', (0, 0, 0), (0, 0, 0.3), None),
             ('body', (0, 0, self.hz), (0, 0, self.hz + 0.25), 'root'),
             ('neck', (0, *self.nb), (0, py, pz), 'body'),
             ('head', (0, py, pz), (0, py, pz + 0.15), 'neck'),
             ('jaw', (0, py, jz), (0, py - 0.2, jz - 0.03), 'head'),
             ('tail1', (0, 0.28, zc + 0.04), (0, 0.62, zc + 0.02), 'body'),
             ('tail2', (0, 0.62, zc + 0.02), (0, 0.95, zc - 0.03), 'tail1'),
             ('tail3', (0, 0.95, zc - 0.03), (0, 1.30, zc - 0.08), 'tail2')]
        self.legs = []
        for nm, sx, y, t in (('FL', 1, -0.19, 0.14), ('FR', -1, -0.19, 0.14), ('BL', 1, 0.19, 0.155), ('BR', -1, 0.19, 0.155)):
            xc = 0.12
            self.legs.append((nm, sx, y, t, xc))
            B.append(('leg.' + nm, (xc * sx, y, zc - 0.08), (xc * sx, y, 0.0), 'root'))
        self.bones = B
        self.pivot = (0, py, pz)

    def build_sauropod(self):
        K, L, T, lite = self.K, self.L, self.T, self.lite
        zc, hh, hw, legLen = self.zc, self.hh, self.hw, self.legLen
        ztop = zc + hh + 0.06
        L(-0.24, 0.24, hw * 0.75, zc - hh - 0.03, zc - hh, 'BE', 'body')
        self.layers('body', [(-0.31, 0.31, hw, zc - hh, zc + hh, 'A1'), (-0.26, 0.27, hw + 0.025, zc - hh * 0.7, zc + hh * 0.55, 'A3'),
                             (-0.27, 0.29, hw * 0.78, zc + hh, zc + hh + 0.04, 'A2'), (-0.14, 0.22, hw * 0.45, zc + hh + 0.04, ztop, 'A2')], 'body')
        if T.get('GlowCracks') or T.get('Stripes'):
            for y0, y1, zm in ((-0.18, -0.12, zc), (0.0, 0.06, zc + hh * 0.2), (0.17, 0.23, zc)):
                self.stripe('body', y0, y1, zm, 'body')
        for nm, sx, y, t, xc in self.legs:
            b = 'leg.' + nm
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(y - t * 0.6, y + t * 0.6, xc - t * 0.55, xc + t * 0.55, legLen * 0.45, zc - hh * 0.2, 'A1')
            sp(y - t * 0.5, y + t * 0.5, xc - t * 0.48, xc + t * 0.48, 0.06, legLen * 0.45, 'A3')
            sp(y - t * 0.6 - 0.015, y + t * 0.55, xc - t * 0.6, xc + t * 0.6, 0.0, 0.06, 'A4')
            for dx in (-0.3, 0.0, 0.3):
                sp(y - t * 0.6 - 0.035, y - t * 0.6 - 0.015, xc + t * dx - 0.022, xc + t * dx + 0.022, 0.0, 0.035, 'CL')
            if T.get('GlowCracks'):
                sp(y - t * 0.51, y + t * 0.51, xc - t * 0.49, xc + t * 0.49, legLen * 0.22, legLen * 0.27, 'LV')
        # ---- long neck: many stair steps, light underside, a glow stripe on every other step
        nb, nt = self.nb, self.nt
        k = 7
        for i in range(k):
            t = 0.08 + 0.86 * i / (k - 1)
            cy, cz = nb[0] + (nt[0] - nb[0]) * t, nb[1] + (nt[1] - nb[1]) * t
            zh = 0.12 - 0.04 * i / (k - 1)
            nw = 0.11 - 0.04 * i / (k - 1)
            L(cy - 0.075, cy + 0.075, nw, cz - zh, cz + zh, 'A1', 'neck')
            L(cy - 0.055, cy + 0.055, nw * 0.7, cz - zh - 0.02, cz - zh, 'BE', 'neck')
            if T.get('GlowCracks') and i % 2 == 1:
                L(cy - 0.02, cy + 0.02, nw + 0.003, cz - zh * 0.3, cz + zh + 0.002, 'LV', 'neck')
        # ---- small head (scaled up for the friendly look)
        H = self.head(nt[0], nt[1], self.hf, 'blunt', w=0.14, h=0.26, L=0.30, teeth=False, ef=self.spec.get('ef', 0.75))
        self.head_traits(H)
        # ---- whip tail
        for name, y0, y1, w, za, zm in (('tail1', 0.28, 0.63, 0.11, 0.10, zc + 0.03), ('tail2', 0.62, 0.96, 0.075, 0.07, zc - 0.005),
                                        ('tail3', 0.95, 1.32, 0.045, 0.045, zc - 0.055)):
            self.layers(name, [(y0, y1, w, zm - za, zm + za, 'A1'), (y0 + 0.02, y1 - 0.02, w * 0.6, zm + za, zm + za + 0.025, 'A2')], name)
            L(y0 + 0.02, y1 - 0.02, w * 0.6, zm - za - 0.015, zm - za, 'BE', name)
        if T.get('GlowCracks'):
            for name, y0, y1, zm in (('tail1', 0.42, 0.47, zc), ('tail2', 0.76, 0.80, zc - 0.03)):
                self.stripe(name, y0, y1, zm, name)
        if T.get('Stripes'):
            for name, y0, y1, zm in (('tail1', 0.40, 0.46, zc), ('tail2', 0.74, 0.80, zc - 0.03), ('tail3', 1.08, 1.14, zc - 0.07)):
                self.stripe(name, y0, y1, zm, name)
        self.extras(H, ztop, (-0.26, 0.26), 0.7)


    # ================================================================== NIGHT-BOSS EXTRAS (v131)
    # Goofy accessories that make each night boss its own creature: crowns, a pirate hat + eye patch, a propeller
    # beanie, a wind-up key, a volcano or a whole tree on the back, candy canes, sprinkles, a leaf mane, spikes,
    # a mammoth's trunk + tusks + fur, a ship's mast with a skull on the sail. Colours X1..X6 (solid), GX (glow).
    EXTRA_KEYS = ('Crown', 'PirateHat', 'EyePatch', 'Beanie', 'WindKey', 'Volcano', 'TreeBack', 'CandyCanes',
                  'Sprinkles', 'LeafMane', 'BackSpikes', 'Mammoth', 'Mast', 'Jawbreaker')

    def extras(self, H, ztop, body, sl):
        T = self.T
        if not any(T.get(k) for k in self.EXTRA_KEYS):
            return
        f, yf, yb, z1, skW = H['f'], H['yf'], H['yb'], H['z1'], H['skW']
        yc = (yf + yb) / 2 + 0.02 * f
        croc = H.get('croc')
        if T.get('Crown'):
            self.crown(yc, z1 + 0.03 * f, skW * 0.8, f, T['Crown'])
        if T.get('PirateHat'):
            if croc:   # a croc head is long and flat: a big hat so it reads from far away
                self.pirate_hat(yb - 0.04, z1 + 0.02, 0.2, 1.7)
            else:
                self.pirate_hat(yc + 0.03 * f, z1 + 0.03 * f, skW * 0.85, f)
        if T.get('EyePatch') and croc:
            py, pz = yf + 0.24, z1 - 0.09
            self.K.span(py - 0.195, py - 0.045, 0.163, 0.182, pz + 0.062, pz + 0.178, 'X4', 'head')
            self.K.span(py - 0.13, py - 0.105, -0.17, 0.182, pz + 0.205, pz + 0.218, 'X4', 'head')       # strap
            self.K.span(py - 0.13, py - 0.105, 0.163, 0.182, pz + 0.178, pz + 0.218, 'X4', 'head')
        if T.get('Beanie'):
            self.beanie(yc, z1 + 0.03 * f, skW * 0.85, f)
        if T.get('Mast'):
            self.mast(ztop, sl)
        if T.get('WindKey'):
            self.wind_key(ztop, sl)
        if T.get('Volcano'):
            self.volcano(ztop, sl)
        if T.get('TreeBack'):
            self.tree_back(ztop)
        if T.get('CandyCanes'):
            self.candy_canes(ztop)
        if T.get('Jawbreaker'):
            self.jawbreaker()
        if T.get('Sprinkles'):
            self.sprinkles(ztop, sl)
        if T.get('LeafMane'):
            self.leaf_mane(sl)
        if T.get('BackSpikes'):
            k, tip, h, n = T['BackSpikes']
            y0, y1 = body
            for i in range(n):
                y = y0 + 0.08 + (y1 - y0 - 0.16) * (i / max(1, n - 1))
                hh = h * (1.0 if 0 < i < n - 1 else 0.75)
                self.spike((0, y, ztop - 0.015), (0, 0.45, 1), hh * sl if sl < 1 else hh, 0.075 * min(sl, 1.0), k, tip, 'body')
        if T.get('Mammoth'):
            self.mammoth(H, ztop)

    def crown(self, yc, zb, w, f, style):
        K, L = self.K, self.L
        d = 0.10 * f
        if style == 'flower':      # leafy band with big flowers (Thornjaw Rex)
            L(yc - d, yc + d, w, zb, zb + 0.035 * f, 'X1', 'head')
            spots = ((-1, -1), (1, -1), (0, -1), (-1, 1), (1, 1), (-1, 0), (1, 0), (0, 1))
            for i, (px, py_) in enumerate(spots):
                x, y = px * (w - 0.03 * f), yc + py_ * (d - 0.03 * f)
                pk = 'X2' if i % 2 == 0 else 'X3'
                K.span(y - 0.04 * f, y + 0.04 * f, x - 0.014 * f, x + 0.014 * f, zb + 0.035 * f, zb + 0.062 * f, pk, 'head')
                K.span(y - 0.014 * f, y + 0.014 * f, x - 0.04 * f, x + 0.04 * f, zb + 0.035 * f, zb + 0.062 * f, pk, 'head')
                K.span(y - 0.016 * f, y + 0.016 * f, x - 0.016 * f, x + 0.016 * f, zb + 0.062 * f, zb + 0.075 * f, 'X4', 'head')
            return
        L(yc - d, yc + d, w, zb, zb + 0.055 * f, 'X1', 'head')                                     # gold band
        L(yc - d - 0.008 * f, yc + d + 0.008 * f, w + 0.008 * f, zb, zb + 0.016 * f, 'X5', 'head')   # darker rim
        for px in (-1, 0, 1):      # points front + back, the middle ones tallest, a jewel on each tip
            for py_ in (-1, 1):
                x, y = px * (w - 0.026 * f), yc + py_ * (d - 0.026 * f)
                h = 0.11 if px == 0 else 0.075
                K.span(y - 0.026 * f, y + 0.026 * f, x - 0.026 * f, x + 0.026 * f, zb + 0.055 * f, zb + (0.055 + h) * f, 'X1', 'head')
                K.span(y - 0.017 * f, y + 0.017 * f, x - 0.017 * f, x + 0.017 * f, zb + (0.055 + h) * f, zb + (0.075 + h) * f,
                       'X2' if px == 0 else 'X6', 'head')
        for px in (-1, 1):         # side points
            x = px * (w - 0.026 * f)
            K.span(yc - 0.026 * f, yc + 0.026 * f, x - 0.026 * f, x + 0.026 * f, zb + 0.055 * f, zb + 0.13 * f, 'X1', 'head')
        K.span(yc - d - 0.014 * f, yc - d + 0.004 * f, -0.032 * f, 0.032 * f, zb + 0.012 * f, zb + 0.047 * f, 'X2', 'head')  # big jewel
        for px in (-1, 1):
            x = px * 0.075 * f
            K.span(yc - d - 0.01 * f, yc - d + 0.004 * f, x - 0.016 * f, x + 0.016 * f, zb + 0.018 * f, zb + 0.04 * f, 'X3', 'head')

    def pirate_hat(self, yc, zb, w, f):
        K, L = self.K, self.L
        L(yc - 0.15 * f, yc + 0.13 * f, w + 0.07 * f, zb, zb + 0.03 * f, 'X1', 'head')                # brim
        L(yc - 0.10 * f, yc + 0.08 * f, w * 0.82, zb + 0.03 * f, zb + 0.15 * f, 'X1', 'head')          # crown
        L(yc - 0.104 * f, yc + 0.084 * f, w * 0.83, zb + 0.03 * f, zb + 0.055 * f, 'X3', 'head')       # gold band
        L(yc - 0.08 * f, yc + 0.06 * f, w * 0.6, zb + 0.15 * f, zb + 0.175 * f, 'X1', 'head')          # top
        L(yc - 0.15 * f, yc - 0.12 * f, w + 0.05 * f, zb + 0.03 * f, zb + 0.115 * f, 'X1', 'head')     # front fold (tricorn)
        self.side(yc - 0.10 * f, yc + 0.11 * f, w + 0.03 * f, w + 0.07 * f, zb + 0.03 * f, zb + 0.10 * f, 'X1', 'head')
        L(yc - 0.153 * f, yc - 0.145 * f, w + 0.05 * f, zb + 0.105 * f, zb + 0.118 * f, 'X3', 'head')  # gold trim
        sy = yc - 0.15 * f
        K.span(sy - 0.008 * f, sy, -0.034 * f, 0.034 * f, zb + 0.05 * f, zb + 0.098 * f, 'X2', 'head')   # skull
        K.span(sy - 0.008 * f, sy, -0.02 * f, 0.02 * f, zb + 0.036 * f, zb + 0.05 * f, 'X2', 'head')     # its jaw
        for x in (-0.016, 0.016):
            K.span(sy - 0.012 * f, sy - 0.008 * f, (x - 0.01) * f, (x + 0.01) * f, zb + 0.068 * f, zb + 0.086 * f, 'X4', 'head')
        K.span(sy - 0.006 * f, sy, -0.062 * f, 0.062 * f, zb + 0.039 * f, zb + 0.047 * f, 'X2', 'head')   # crossbones

    def beanie(self, yc, zb, w, f):
        K, L = self.K, self.L
        L(yc - 0.10 * f, yc + 0.10 * f, w, zb, zb + 0.05 * f, 'X1', 'head')
        K.span(yc - 0.10 * f, yc, 0, w, zb, zb + 0.05 * f, 'X2', 'head')                 # two-tone quarters
        K.span(yc, yc + 0.10 * f, -w, 0, zb, zb + 0.05 * f, 'X2', 'head')
        L(yc - 0.07 * f, yc + 0.07 * f, w * 0.7, zb + 0.05 * f, zb + 0.08 * f, 'X1', 'head')
        K.span(yc - 0.07 * f, yc, 0, w * 0.7, zb + 0.05 * f, zb + 0.08 * f, 'X2', 'head')
        K.span(yc, yc + 0.07 * f, -w * 0.7, 0, zb + 0.05 * f, zb + 0.08 * f, 'X2', 'head')
        L(yc - 0.17 * f, yc - 0.10 * f, w * 0.8, zb, zb + 0.016 * f, 'X2', 'head')         # visor
        L(yc - 0.014 * f, yc + 0.014 * f, 0.014 * f, zb + 0.08 * f, zb + 0.11 * f, 'X3', 'head')  # button + stalk
        K.span(yc - 0.016 * f, yc + 0.016 * f, -0.17 * f, 0.17 * f, zb + 0.11 * f, zb + 0.124 * f, 'X3', 'head')  # propeller
        for sx in (1, -1):
            K.span(yc - 0.034 * f, yc + 0.034 * f, 0.10 * f * sx, 0.17 * f * sx, zb + 0.11 * f, zb + 0.124 * f, 'X3', 'head')

    def mast(self, ztop, sl):
        K, L, side = self.K, self.L, self.side
        b = 'body'
        L(-0.475, -0.435, 0.03 * sl, ztop - 0.02, ztop + 0.64 * sl, 'X1', b)                    # mast in front of the sail
        L(-0.47, -0.44, 0.20 * sl, ztop + 0.53 * sl, ztop + 0.555 * sl, 'X1', b)                 # yard
        L(-0.49, -0.42, 0.055 * sl, ztop + 0.57 * sl, ztop + 0.61 * sl, 'X1', b)                 # crow's nest
        K.span(-0.455, -0.31, -0.006 * sl, 0.006 * sl, ztop + 0.60 * sl, ztop + 0.64 * sl, 'X4', b)  # black pennant
        # skull + crossbones painted on both sides of the sail, a few dark holes where it's torn
        w0, w1 = 0.03 * sl, 0.036 * sl
        side(-0.08, 0.08, w0, w1, ztop + 0.20 * sl, ztop + 0.34 * sl, 'X2', b)
        side(-0.05, 0.05, w0, w1, ztop + 0.16 * sl, ztop + 0.20 * sl, 'X2', b)
        for y in ((-0.06, -0.015), (0.015, 0.06)):
            side(y[0], y[1], w1, w1 + 0.004 * sl, ztop + 0.25 * sl, ztop + 0.30 * sl, 'X4', b)
        side(-0.15, 0.15, w0, w1, ztop + 0.115 * sl, ztop + 0.14 * sl, 'X2', b)
        for y0, z0 in ((0.24, 0.10), (-0.30, 0.08), (0.12, 0.36)):
            side(y0, y0 + 0.05, w0, w1, ztop + z0 * sl, ztop + (z0 + 0.05) * sl, 'A4', b)

    def wind_key(self, ztop, sl):
        K = self.K
        y, t = 0.06, 0.035 * sl
        K.span(y - t, y + t, -t, t, ztop - 0.03, ztop + 0.14 * sl, 'X5', 'key')                 # shaft
        zc2 = ztop + 0.27 * sl
        r, bw = 0.14 * sl, 0.045 * sl
        for sx in (1, -1):         # the two loops of the bow (it turns round the shaft in game)
            cx = sx * (r + 0.02 * sl)
            K.span(y - t, y + t, cx - r, cx + r, zc2 + r - bw, zc2 + r, 'X1', 'key')
            K.span(y - t, y + t, cx - r, cx + r, zc2 - r, zc2 - r + bw, 'X1', 'key')
            K.span(y - t, y + t, cx + sx * (r - bw), cx + sx * r, zc2 - r, zc2 + r, 'X1', 'key')
        K.span(y - t, y + t, -0.06 * sl, 0.06 * sl, zc2 - r, zc2 + r, 'X1', 'key')
        K.span(y - t * 1.4, y + t * 1.4, -0.05 * sl, 0.05 * sl, ztop + 0.12 * sl, ztop + 0.17 * sl, 'X3', 'key')   # collar

    def volcano(self, ztop, sl):
        K, L, side = self.K, self.L, self.side
        b = 'body'
        y0, y1 = -0.18, 0.34
        L(y0, y1, 0.22 * sl, ztop - 0.03, ztop + 0.08 * sl, 'X1', b)
        L(y0 + 0.06, y1 - 0.06, 0.165 * sl, ztop + 0.08 * sl, ztop + 0.17 * sl, 'X1', b)
        L(y0 + 0.11, y1 - 0.11, 0.12 * sl, ztop + 0.17 * sl, ztop + 0.26 * sl, 'X2', b)
        cy, rz, rd, rw = (y0 + y1) / 2, ztop + 0.26 * sl, 0.12, 0.105 * sl
        L(cy - rd, cy - rd + 0.045, rw, rz, rz + 0.05 * sl, 'X2', b)                            # crater rim
        L(cy + rd - 0.045, cy + rd, rw, rz, rz + 0.05 * sl, 'X2', b)
        side(cy - rd, cy + rd, rw - 0.04 * sl, rw, rz, rz + 0.05 * sl, 'X2', b)
        L(cy - rd + 0.045, cy + rd - 0.045, rw - 0.04 * sl, rz - 0.02, rz + 0.03 * sl, 'GX', b)  # lava pool
        for yy in (cy - 0.05, cy + 0.06):                                                        # lava running down
            side(yy - 0.02, yy + 0.02, 0.12 * sl, 0.125 * sl, ztop + 0.17 * sl, rz + 0.01, 'LV', b)
            side(yy - 0.02 + 0.03, yy + 0.02 + 0.03, 0.165 * sl, 0.17 * sl, ztop + 0.08 * sl, ztop + 0.17 * sl, 'LV', b)
            side(yy - 0.02 + 0.05, yy + 0.02 + 0.05, 0.22 * sl, 0.225 * sl, ztop, ztop + 0.08 * sl, 'LV', b)
        L(y0 + 0.11 - 0.005, y0 + 0.11, 0.02 * sl, ztop + 0.17 * sl, rz, 'LV', b)                # front drip
        for yy, sx in ((y0 + 0.02, 1), (y1 - 0.06, -1), (y0 + 0.08, -1)):                       # boulders at the foot
            K.span(yy, yy + 0.06, sx * 0.20 * sl, sx * 0.27 * sl, ztop - 0.03, ztop + 0.05 * sl, 'X2', b)

    def tree_back(self, ztop):
        K, L = self.K, self.L
        b = 'body'
        for y, x, w, d, h in ((-0.36, 0.10, 0.10, 0.08, 0.04), (0.30, -0.12, 0.12, 0.09, 0.05),
                              (0.12, 0.17, 0.08, 0.07, 0.035), (-0.14, -0.18, 0.08, 0.06, 0.03)):
            K.span(y - d, y + d, x - w, x + w, ztop - 0.03, ztop + h, 'X3', b)                  # moss mounds
        L(-0.11, 0.11, 0.11, ztop - 0.03, ztop + 0.05, 'X1', b)                                  # root flare
        L(-0.065, 0.065, 0.065, ztop + 0.05, ztop + 0.38, 'X1', b)                               # trunk
        K.span(-0.04, 0.04, 0.06, 0.15, ztop + 0.20, ztop + 0.245, 'X1', b)                      # branch
        L(-0.27, 0.29, 0.25, ztop + 0.31, ztop + 0.41, 'X5', b)                                  # leaves, dark underside
        L(-0.21, 0.23, 0.31, ztop + 0.34, ztop + 0.43, 'X2', b)
        K.span(-0.32, 0.12, -0.20, 0.16, ztop + 0.41, ztop + 0.51, 'X2', b)
        K.span(-0.12, 0.27, -0.14, 0.24, ztop + 0.43, ztop + 0.53, 'X2', b)
        L(-0.17, 0.15, 0.15, ztop + 0.53, ztop + 0.61, 'X3', b)                                  # light top
        L(-0.07, 0.07, 0.075, ztop + 0.61, ztop + 0.66, 'X3', b)
        for y, x, s in ((-0.40, -0.15, 1.0), (0.37, 0.15, 0.85), (-0.22, 0.23, 0.7)):           # red mushrooms
            K.span(y - 0.022 * s, y + 0.022 * s, x - 0.022 * s, x + 0.022 * s, ztop - 0.02, ztop + 0.07 * s, 'X6', b)
            K.span(y - 0.065 * s, y + 0.065 * s, x - 0.065 * s, x + 0.065 * s, ztop + 0.07 * s, ztop + 0.10 * s, 'X4', b)
            K.span(y - 0.038 * s, y + 0.038 * s, x - 0.038 * s, x + 0.038 * s, ztop + 0.10 * s, ztop + 0.125 * s, 'X4', b)
            K.span(y - 0.02 * s, y + 0.01 * s, x + 0.02 * s, x + 0.05 * s, ztop + 0.10 * s, ztop + 0.106 * s, 'X6', b)
            K.span(y + 0.015 * s, y + 0.04 * s, x - 0.045 * s, x - 0.02 * s, ztop + 0.10 * s, ztop + 0.106 * s, 'X6', b)

    def candy_canes(self, ztop):
        K = self.K
        b = 'body'
        for y, x in ((-0.30, 0.17), (-0.30, -0.17), (0.02, 0.20), (0.02, -0.20), (0.32, 0.16), (0.32, -0.16)):
            sx = 1 if x > 0 else -1
            for i in range(5):                                                                  # red / white stripes
                K.span(y - 0.03, y + 0.03, x - 0.03, x + 0.03, ztop - 0.02 + i * 0.05, ztop + 0.03 + i * 0.05, 'X1' if i % 2 == 0 else 'X2', b)
            zt = ztop + 0.23
            K.span(y - 0.03, y + 0.03, x - 0.03, x + sx * 0.11, zt, zt + 0.055, 'X2', b)          # hook over the top
            K.span(y - 0.03, y + 0.03, x + sx * 0.05, x + sx * 0.11, zt - 0.07, zt, 'X1', b)

    def jawbreaker(self):
        L = self.L
        b, zm, yc = 'tail3', self.zc - 0.09, 1.47
        L(yc - 0.13, yc + 0.13, 0.13, zm - 0.13, zm + 0.13, 'X1', b)                             # stepped ball
        L(yc - 0.10, yc + 0.10, 0.175, zm - 0.10, zm + 0.10, 'X1', b)
        L(yc - 0.17, yc + 0.17, 0.10, zm - 0.10, zm + 0.10, 'X1', b)
        L(yc - 0.10, yc + 0.10, 0.10, zm - 0.17, zm + 0.17, 'X1', b)
        L(yc - 0.135, yc + 0.135, 0.18, zm - 0.025, zm + 0.025, 'X3', b)                         # rainbow bands
        L(yc - 0.175, yc + 0.175, 0.105, zm + 0.04, zm + 0.075, 'X4', b)
        L(yc - 0.175, yc + 0.175, 0.105, zm - 0.075, zm - 0.04, 'X5', b)
        L(yc - 0.03, yc + 0.03, 0.135, zm + 0.10, zm + 0.175, 'X2', b)

    def sprinkles(self, ztop, sl):
        K, hw = self.K, self.hw
        cols = ('X3', 'X4', 'X6', 'X2')
        spots = ((-0.38, 0.55, 0), (-0.30, -0.62, 1), (-0.18, 0.66, 1), (-0.08, -0.50, 0), (0.04, 0.58, 0),
                 (0.12, -0.66, 1), (0.22, 0.48, 1), (0.30, -0.56, 0), (0.38, 0.62, 0), (-0.24, -0.44, 0), (0.30, 0.66, 1))
        z = ztop - 0.02 * sl
        for i, (y, xf, rot) in enumerate(spots):
            x = xf * hw
            ly, lx = (0.05, 0.016) if rot == 0 else (0.016, 0.05)
            K.span(y - ly, y + ly, x - lx * sl, x + lx * sl, z - 0.004, z + 0.016 * sl, cols[i % 4], 'body')

    def leaf_mane(self, sl):
        hw, zc, hh = self.hw, self.zc, self.hh
        b = 'body'
        for sx in (1, -1):
            for y, z, dz in ((-0.58, zc + hh * 0.9, 0.5), (-0.50, zc + hh * 0.35, 0.1), (-0.56, zc - hh * 0.2, -0.4)):
                self.spike((hw * 0.72 * sx, y, z), (sx, 0.45, dz), 0.22 * sl, 0.10 * sl, 'X1', 'A4', b)
        self.spike((0, -0.50, zc + hh * 1.15), (0, 0.5, 1), 0.20 * sl, 0.10 * sl, 'X1', 'A4', b)
        self.spike((0, -0.61, zc - hh * 0.4), (0, -0.35, -1), 0.16 * sl, 0.09 * sl, 'X1', 'A4', b)

    def mammoth(self, H, ztop):
        K, L, side = self.K, self.L, self.side
        zc, hh, hw = self.zc, self.hh, self.hw
        b = 'body'
        L(-0.42, -0.04, hw * 0.76, zc + hh, ztop + 0.09, 'A1', b)                                # shoulder hump
        L(-0.37, -0.09, hw * 0.52, ztop + 0.09, ztop + 0.14, 'A2', b)
        L(-0.40, 0.42, hw * 0.62, ztop - 0.005, ztop + 0.03, 'X2', b)                            # snow on the back
        L(-0.34, -0.12, hw * 0.45, ztop + 0.14, ztop + 0.165, 'X2', b)
        side(-0.48, 0.48, hw - 0.02, hw + 0.045, zc - hh - 0.13, zc - hh * 0.15, 'X1', b)         # shaggy fur skirt
        for y in (-0.36, -0.12, 0.12, 0.36):                                                       # fur tufts
            side(y - 0.06, y + 0.06, hw + 0.02, hw + 0.05, zc - hh - 0.17, zc - hh - 0.10, 'X1', b)
        L(-0.62, -0.50, hw * 0.7, zc - hh - 0.15, zc + hh * 0.35, 'X1', b)                        # chest beard
        f, ysn, z0, z1, skW, yb = H['f'], H['ysn'], H['z0'], H['z1'], H['skW'], H['yb']
        hb = 'head'
        L(ysn - 0.06 * f, ysn + 0.05 * f, 0.06 * f, z0 - 0.10 * f, z0 + 0.13 * f, 'A1', hb)        # trunk
        L(ysn - 0.08 * f, ysn + 0.01 * f, 0.052 * f, z0 - 0.24 * f, z0 - 0.10 * f, 'A3', hb)
        L(ysn - 0.10 * f, ysn - 0.02 * f, 0.045 * f, z0 - 0.35 * f, z0 - 0.24 * f, 'A1', hb)
        L(ysn - 0.16 * f, ysn - 0.04 * f, 0.042 * f, z0 - 0.41 * f, z0 - 0.35 * f, 'A4', hb)       # curled tip
        for sx in (1, -1):                                                                        # tusks: down, forward, up
            x0, x1 = 0.10 * f, 0.155 * f
            K.span(ysn + 0.02 * f, ysn + 0.10 * f, x0 * sx, (x0 + 0.06 * f) * sx, z0 - 0.13 * f, z0 + 0.02 * f, 'X3', hb)
            K.span(ysn - 0.10 * f, ysn + 0.05 * f, (x0 + 0.005 * f) * sx, (x0 + 0.06 * f) * sx, z0 - 0.21 * f, z0 - 0.11 * f, 'X3', hb)
            K.span(ysn - 0.24 * f, ysn - 0.08 * f, x0 * sx, x1 * sx, z0 - 0.21 * f, z0 - 0.14 * f, 'X3', hb)
            K.span(ysn - 0.33 * f, ysn - 0.21 * f, (x0 + 0.005 * f) * sx, (x1 - 0.005 * f) * sx, z0 - 0.17 * f, z0 - 0.03 * f, 'X3', hb)
            K.span(ysn - 0.33 * f, ysn - 0.27 * f, (x0 + 0.01 * f) * sx, (x1 - 0.01 * f) * sx, z0 - 0.03 * f, z0 + 0.06 * f, 'X3', hb)
        side(yb - 0.15 * f, yb - 0.03 * f, skW, skW + 0.035 * f, z0 + 0.03 * f, z1 - 0.02 * f, 'A3', hb)   # big flat ears
        side(yb - 0.13 * f, yb - 0.05 * f, skW + 0.035 * f, skW + 0.04 * f, z0 + 0.06 * f, z1 - 0.05 * f, 'A4', hb)
        L(yb - 0.14 * f, yb + 0.02 * f, skW * 0.6, z1, z1 + 0.07 * f, 'X1', hb)                   # hair tuft
        L(yb - 0.10 * f, yb - 0.02 * f, skW * 0.4, z1 + 0.07 * f, z1 + 0.10 * f, 'X2', hb)        # snow on it


# ---------------------------------------------------------------- clips (preview only; in game DinoClient animates)
def _clips(form, bones):
    names = {b[0] for b in bones}

    def idle(f):
        ph = TAU * f / 90
        p = {'body': (1.5 * S(ph), 0, 0), 'neck': (-2 * S(ph + 0.4), 0, 5 * S(TAU * f / 180)),
             'head': (-2 * S(ph + 0.8), 0, 5 * S(TAU * f / 180 - 0.5)), 'jaw': (3 * max(0.0, S(ph)), 0, 0),
             'tail1': (0, 0, 5 * S(ph)), 'tail2': (0, 0, 7 * S(ph - 0.6)), 'tail3': (0, 0, 9 * S(ph - 1.2))}
        if 'wing.L' in names:
            p.update({'wing.L': (0, 12 * S(ph), 0), 'wing.R': (0, -12 * S(ph), 0)})
        return {k: v for k, v in p.items() if k in names}

    def walk(f):
        ph = TAU * f / 24
        c = math.cos(ph)
        p = {'body': (0, 3 * S(ph), 3 * c), 'tail1': (0, 0, -8 * S(ph - 0.5)), 'tail2': (0, 0, -10 * S(ph - 1.0)),
             'tail3': (0, 0, -12 * S(ph - 1.5)), 'neck': (-3 * abs(S(ph)), 0, -3 * c), 'head': (-3 * abs(S(ph)), 0, -2 * c),
             'leg.L': (-26 * S(ph), 0, 0), 'leg.R': (26 * S(ph), 0, 0), 'arm.L': (12 * S(ph), 0, 0), 'arm.R': (-12 * S(ph), 0, 0),
             'leg.FL': (-22 * S(ph), 0, 0), 'leg.BR': (-22 * S(ph), 0, 0), 'leg.FR': (22 * S(ph), 0, 0), 'leg.BL': (22 * S(ph), 0, 0),
             'wing.L': (0, 30 * S(ph), 0), 'wing.R': (0, -30 * S(ph), 0), 'root_loc': (0, 0, 0.03 * abs(S(ph)))}
        return {k: v for k, v in p.items() if k in names or k == 'root_loc'}

    return {'Idle': (90, idle), 'Walk': (24, walk)}


# ---------------------------------------------------------------- module setup for studlib
def setup(g, spec):
    d = Dino(spec)
    g['NAME'] = spec['name']
    g['STUDS'] = float(spec['size'])
    g['PALETTE'] = palette(spec['col'])
    g['GLOW'] = set(GLOW_KEYS)
    g['NOSTUD'] = ('EY', 'IR', 'WH', 'TE', 'CL', 'MO')
    g['BONES'] = d.bones
    g['HEAD'] = dict(scale=spec.get('head_scale', 1.2), pivot=d.pivot, bones=('head', 'jaw'))
    g['build'] = d.build
    g['CLIPS'] = _clips(d.form, d.bones)
    g['PREVIEW'] = dict(target=(0, 0.15, d.hz * 0.9), ortho=spec.get('ortho', 3.6), shots=[], loop=None)
    g['DINO'] = d
