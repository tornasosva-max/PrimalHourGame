# Ashborn Carnotaurus, CARTOONY version (PRIMAL HOUR, Magma Fields night mutant with a fire charge).
# Box rig (the skill's critter method, copied from examples/duck.py + arctic_fox.py), built at game size:
# STUDS 5 -> ~12 studs tall, ~19 long. Owner asked for "more cartoony" after the realistic brick test.
# Signature traits: big blunt head (scaled 1.3), two chunky bull horns with hot tips, big eyes under a grumpy brow,
# ash-grey hide with orange lava stripes, lava belly, tiny stub arms (the Carnotaurus joke), thick legs,
# ember tail tip, molten throat that glows when the jaw opens (FireCharge).
# Units: metres, Z up, front = -Y, left = +X.
import math
S, TAU = math.sin, math.tau
EASE = lambda u: u * u * (3 - 2 * u)

NAME = 'AshbornCarnotaurus'
STUDS = 5.0
# ash hide, 4 tones with fixed jobs: A2 tops (light), A1 main, A3 side steps, A4 underside / dark bits.
# accents: lava (BE belly, BL chest light, LV stripes, LY hot tip), horns (HO dark, HT hot tip), eyes, teeth, claws, mouth.
PALETTE = dict(A1='9c96a0', A2='beb8c2', A3='847e8a', A4='625c69',   # light on purpose: the stud overlay darkens ~25%
               BE='ffa040', BL='ffc670', LV='ff8c2a', LY='ffe27a',
               HO='564d5e', HT='ffc04d', EY='1a1418', IR='ffc22e', WH='ffffff',
               TE='fff4e2', CL='f2e4c6', MO='8a2a24', GL='ff7a1a')
GLOW = {'GL'}                                   # only the throat glows (shows when the jaw opens)
NOSTUD = ('EY', 'IR', 'WH', 'TE', 'CL', 'MO')

BONES = [('root', (0, 0, 0), (0, 0, 0.3), None),
         ('body', (0, 0.15, 1.0), (0, 0.15, 1.3), 'root'),
         ('head', (0, -0.55, 1.30), (0, -0.55, 1.7), 'body'),
         ('jaw', (0, -0.70, 1.28), (0, -1.15, 1.24), 'head'),
         ('tail1', (0, 0.55, 1.12), (0, 1.05, 1.12), 'body'),
         ('tail2', (0, 1.05, 1.12), (0, 1.55, 1.12), 'tail1'),
         ('tail3', (0, 1.55, 1.12), (0, 2.05, 1.12), 'tail2')]
for s, sx in (('L', 1), ('R', -1)):
    BONES += [(f'leg.{s}', (0.42 * sx, 0.15, 1.0), (0.42 * sx, 0.15, 0.0), 'root'),
              (f'arm.{s}', (0.30 * sx, -0.62, 1.0), (0.30 * sx, -0.80, 0.92), 'body')]
# cartoony: head + jaw built at normal size, then scaled 1.3x around the neck
HEAD = dict(scale=1.3, pivot=(0, -0.55, 1.30), bones=('head', 'jaw'))

# cross-section layers (y0, y1, x half-width, z0, z1) of each stepped part: the lava stripes repaint slices of them
BODY = [(-0.58, 0.56, 0.40, 0.76, 1.40), (-0.46, 0.46, 0.46, 0.84, 1.30), (-0.48, 0.50, 0.30, 1.40, 1.48),
        (-0.34, 0.36, 0.18, 1.48, 1.52)]
TAIL1 = [(0.56, 1.05, 0.30, 0.84, 1.38), (0.58, 1.00, 0.34, 0.90, 1.32), (0.56, 1.00, 0.22, 1.38, 1.44)]
TAIL2 = [(1.05, 1.55, 0.21, 0.94, 1.30), (1.08, 1.50, 0.24, 0.98, 1.26), (1.05, 1.50, 0.14, 1.30, 1.35)]
TAIL3 = [(1.55, 1.95, 0.13, 1.02, 1.24), (1.55, 1.92, 0.08, 1.24, 1.27)]
SKULL = [(-1.02, -0.62, 0.32, 1.30, 1.78), (-0.98, -0.66, 0.36, 1.34, 1.72), (-0.98, -0.66, 0.26, 1.78, 1.84)]


def build(K):
    span, sym = K.span, K.sym

    def layers(L, keys, bone):
        for (y0, y1, h, z0, z1), k in zip(L, keys):
            span(y0, y1, -h, h, z0, z1, k, bone)

    def stripe(L, y0, y1, zmin, bone):
        """lava stripe: repaint the slice y0..y1 of every layer above zmin (later boxes win the shared faces)"""
        for ly0, ly1, h, z0, z1 in L:
            a, b, c = max(y0, ly0), min(y1, ly1), max(z0, zmin)
            if a < b and c < z1:
                span(a, b, -h, h, c, z1, 'LV', bone)

    # ---- body: chunky stepped egg, held level
    span(-0.50, 0.50, -0.32, 0.32, 0.68, 0.76, 'BE', 'body')        # lava belly plate
    layers(BODY, ('A1', 'A3', 'A2', 'A2'), 'body')                   # core, side step, back top, back cap
    span(-0.68, -0.58, -0.30, 0.30, 0.80, 1.36, 'BE', 'body')       # lava chest
    span(-0.72, -0.68, -0.20, 0.20, 0.86, 1.28, 'BL', 'body')       # chest front (lighter)
    for z0 in (0.95, 1.12):                                          # chest grooves
        span(-0.725, -0.72, -0.16, 0.16, z0, z0 + 0.03, 'BE', 'body')
    span(-0.72, -0.46, -0.30, 0.30, 1.20, 1.44, 'A1', 'body')       # shoulders / neck root
    for y0, y1, zm in ((-0.32, -0.20, 1.10), (0.02, 0.14, 1.00), (0.34, 0.45, 1.10)):
        stripe(BODY, y0, y1, zm, 'body')
    for y in (-0.42, -0.09, 0.24):                            # low back bumps (osteoderms), between the stripes
        span(y - 0.06, y + 0.06, -0.07, 0.07, 1.52, 1.59, 'A4', 'body')

    # ---- neck + head (head + jaw boxes get the 1.3 cartoon scale)
    span(-0.78, -0.48, -0.26, 0.26, 1.16, 1.48, 'A1', 'head')       # neck
    layers(SKULL, ('A1', 'A3', 'A2'), 'head')                        # skull (short, deep), cheek step, crown
    stripe(SKULL, -0.76, -0.68, 1.56, 'head')                        # one stripe over the back of the skull
    span(-1.40, -1.02, -0.27, 0.27, 1.32, 1.58, 'A1', 'head')       # blunt snout, long enough to read as a dino
    span(-1.38, -1.02, -0.21, 0.21, 1.58, 1.62, 'A2', 'head')       # snout top
    span(-1.40, -1.30, -0.16, 0.16, 1.58, 1.64, 'A1', 'head')       # nose bump
    for sx in (1, -1):
        span(-1.405, -1.40, 0.07 * sx, 0.14 * sx, 1.50, 1.56, 'A4', 'head')   # nostrils
    span(-1.36, -0.72, -0.24, 0.24, 1.30, 1.32, 'MO', 'head')       # palate (shows when open)
    span(-0.80, -0.72, -0.17, 0.17, 1.26, 1.30, 'GL', 'head')       # molten throat glow, deep in the mouth
    for x, L in ((0.19, 0.08), (0.08, 0.05), (-0.08, 0.05), (-0.19, 0.08)):   # upper teeth: 2 fangs + 2 small
        span(-1.395, -1.34, x - 0.035, x + 0.035, 1.32 - L, 1.32, 'TE', 'head')
    for sx in (1, -1):
        span(-1.24, -1.18, 0.22 * sx, 0.26 * sx, 1.26, 1.32, 'TE', 'head')   # side teeth
    # eyes: big corner eyes wrapping the skull's front-top corners (read from the front AND the side)
    for sx in (1, -1):
        span(-1.045, -0.82, 0.16 * sx, 0.385 * sx, 1.60, 1.79, 'EY', 'head')       # dark eye block, proud of both faces
        span(-1.05, -1.045, 0.20 * sx, 0.34 * sx, 1.63, 1.765, 'IR', 'head')       # front: iris
        span(-1.055, -1.05, 0.23 * sx, 0.31 * sx, 1.655, 1.74, 'EY', 'head')       # front: pupil
        span(-1.06, -1.055, 0.27 * sx, 0.32 * sx, 1.70, 1.75, 'WH', 'head')        # front: big shine
        span(-1.06, -1.055, 0.205 * sx, 0.23 * sx, 1.635, 1.66, 'WH', 'head')      # front: small shine
        span(-1.00, -0.86, 0.385 * sx, 0.39 * sx, 1.63, 1.765, 'IR', 'head')       # side: iris
        span(-0.98, -0.90, 0.39 * sx, 0.395 * sx, 1.655, 1.74, 'EY', 'head')       # side: pupil
        span(-0.995, -0.95, 0.395 * sx, 0.40 * sx, 1.70, 1.75, 'WH', 'head')       # side: shine
        # grumpy brow: dark ledge over each eye, lower at the inner end
        span(-1.07, -0.80, 0.04 * sx, 0.18 * sx, 1.79, 1.83, 'A4', 'head')
        span(-1.07, -0.80, 0.18 * sx, 0.40 * sx, 1.81, 1.86, 'A4', 'head')
    # chunky bull horns over the eyes: tapered, angled out and up (not ears), hot tips
    for sx in (1, -1):
        span(-0.87, -0.69, 0.16 * sx, 0.34 * sx, 1.78, 1.90, 'HO', 'head')         # root block on the crown
        K.spike((0.27 * sx, -0.78, 1.82), (0.78 * sx, 0, 0.62), 0.38, 0.18, 'HO', 'HT', 'head')
    # lower jaw (opens for Roar / FireCharge)
    span(-1.34, -0.66, -0.28, 0.28, 1.14, 1.27, 'A1', 'jaw')
    span(-1.30, -0.70, -0.22, 0.22, 1.10, 1.14, 'BE', 'jaw')        # lava chin
    span(-1.30, -0.72, -0.20, 0.20, 1.27, 1.28, 'MO', 'jaw')        # tongue / floor
    for x in (-0.15, 0.15):
        span(-1.33, -1.27, x - 0.03, x + 0.03, 1.27, 1.32, 'TE', 'jaw')

    # ---- tiny stub arms (the Carnotaurus joke): sticking out of the chest, 2 claws each
    for sx, s in K.sides():
        b = f'arm.{s}'
        span(-0.82, -0.62, 0.22 * sx, 0.36 * sx, 0.90, 1.04, 'A2', b)       # light, so it reads against the legs
        span(-0.92, -0.82, 0.235 * sx, 0.345 * sx, 0.87, 0.97, 'A2', b)
        for dx in (0.265, 0.325):
            span(-0.97, -0.92, (dx - 0.02) * sx, (dx + 0.02) * sx, 0.87, 0.92, 'CL', b)

    # ---- legs: big drumstick thigh, shin, wide foot, 3 toes with claws
    for sx, s in K.sides():
        b = f'leg.{s}'
        span(-0.08, 0.42, 0.30 * sx, 0.56 * sx, 0.70, 1.18, 'A1', b)          # thigh
        span(-0.04, 0.38, 0.56 * sx, 0.60 * sx, 0.76, 1.12, 'A3', b)          # thigh side step
        span(-0.02, 0.36, 0.32 * sx, 0.54 * sx, 1.18, 1.22, 'A2', b)          # thigh top
        span(0.10, 0.20, 0.60 * sx, 0.612 * sx, 0.84, 1.08, 'LV', b)          # lava stripe on the thigh
        span(0.04, 0.32, 0.32 * sx, 0.53 * sx, 0.18, 0.70, 'A3', b)          # shin (thick)
        span(0.32, 0.34, 0.36 * sx, 0.49 * sx, 0.24, 0.62, 'A4', b)          # back of the shin
        span(-0.28, 0.28, 0.29 * sx, 0.56 * sx, 0.00, 0.18, 'A4', b)          # foot
        span(-0.22, 0.24, 0.31 * sx, 0.54 * sx, 0.18, 0.22, 'A3', b)          # foot top
        for dx in (0.34, 0.425, 0.51):                                         # toes + claws
            span(-0.42, -0.28, (dx - 0.038) * sx, (dx + 0.038) * sx, 0.00, 0.13, 'A4', b)
            span(-0.48, -0.42, (dx - 0.026) * sx, (dx + 0.026) * sx, 0.00, 0.09, 'CL', b)

    # ---- tail: thick and tapering, lava underside, stripes, ember tip
    layers(TAIL1, ('A1', 'A3', 'A2'), 'tail1')
    span(0.56, 1.00, -0.22, 0.22, 0.80, 0.84, 'BE', 'tail1')
    layers(TAIL2, ('A1', 'A3', 'A2'), 'tail2')
    span(1.05, 1.50, -0.14, 0.14, 0.91, 0.94, 'BE', 'tail2')
    layers(TAIL3, ('A1', 'A2'), 'tail3')
    for L, y0, y1, zm, b in ((TAIL1, 0.74, 0.85, 1.02, 'tail1'), (TAIL2, 1.22, 1.32, 1.04, 'tail2'),
                             (TAIL3, 1.70, 1.78, 1.08, 'tail3')):
        stripe(L, y0, y1, zm, b)
    span(1.95, 2.08, -0.10, 0.10, 1.04, 1.22, 'LV', 'tail3')          # ember tail tip
    span(2.08, 2.13, -0.06, 0.06, 1.08, 1.18, 'LY', 'tail3')


# ---- clips: fn(frame) -> {bone: (rx, ry, rz) world degrees, 'root_loc': (x, y, z) metres}; rx+ = forward/down
def idle(f):
    ph = TAU * f / 90
    return {'body': (1.5 * S(ph), 0, 0), 'head': (-3 * S(ph + 0.6), 0, 12 * S(TAU * f / 180)),
            'jaw': (2 * max(0.0, S(ph)), 0, 0),
            'tail1': (0, 0, 6 * S(ph)), 'tail2': (0, 0, 8 * S(ph - 0.6)), 'tail3': (0, 0, 10 * S(ph - 1.2)),
            'arm.L': (6 * S(2 * ph), 0, 0), 'arm.R': (-6 * S(2 * ph), 0, 0)}


def walk(f):   # stomp: legs out of phase, body roll + yaw, head counter-bob, tail swings late
    ph = TAU * f / 24; c = math.cos(ph)
    return {'leg.L': (-28 * S(ph), 0, 0), 'leg.R': (28 * S(ph), 0, 0),
            'body': (2, 4 * S(ph), 3 * c), 'head': (-4 * abs(S(ph)), -4 * S(ph), -3 * c),
            'jaw': (4 * abs(S(ph)), 0, 0),
            'tail1': (0, 0, -10 * S(ph - 0.5)), 'tail2': (0, 0, -12 * S(ph - 1.0)), 'tail3': (0, 0, -14 * S(ph - 1.5)),
            'arm.L': (10 * S(ph), 0, 0), 'arm.R': (-10 * S(ph), 0, 0),
            'root_loc': (0, 0, 0.05 * abs(S(ph)))}


def roar(f):   # wind-up (head down) -> head up, jaw wide, shake -> settle
    if f < 10: a, o, sh = EASE(f / 10), 0.0, 0.0
    elif f < 28: a, o, sh = 1.0, EASE(min((f - 10) / 5, 1)), S(TAU * (f - 10) / 6)
    else: a = 1 - EASE(min((f - 28) / 12, 1)); o, sh = a, 0.0
    return {'body': (4 * a - 6 * o, 0, 0), 'head': (8 * a - 24 * o + 3 * sh * o, 4 * sh * o, 0), 'jaw': (40 * o, 0, 0),
            'tail1': (-12 * o, 0, 0), 'tail2': (-8 * o, 0, 0), 'tail3': (-6 * o, 0, 0),
            'arm.L': (-25 * o, 0, 0), 'arm.R': (-25 * o, 0, 0)}


def firecharge(f):   # crouch -> lunge forward, jaw open (throat glow) -> recover
    if f < 8: cr, lg = EASE(f / 8), 0.0
    elif f < 20: u = (f - 8) / 12; cr, lg = 1 - EASE(min(u * 2, 1)), S(math.pi * u)
    else: cr, lg = 0.0, 0.0
    return {'body': (10 * cr + 8 * lg, 0, 0), 'head': (-4 * cr - 6 * lg, 0, 0), 'jaw': (10 * cr + 34 * lg, 0, 0),
            'leg.L': (-32 * lg + 12 * cr, 0, 0), 'leg.R': (26 * lg - 8 * cr, 0, 0),
            'tail1': (-10 * lg + 6 * cr, 0, 0), 'tail2': (-6 * lg, 0, 0),
            'arm.L': (-30 * lg, 0, 0), 'arm.R': (-30 * lg, 0, 0),
            'root_loc': (0, -0.5 * lg, 0.15 * lg - 0.08 * cr)}


CLIPS = {'Idle': (90, idle), 'Walk': (24, walk), 'Roar': (40, roar), 'FireCharge': (32, firecharge)}
PREVIEW = dict(target=(0, 0.35, 1.12), ortho=4.9, shots=[('Roar', 20), ('FireCharge', 14)], loop='Walk')
