# Ashborn Carnotaurus, CARTOONY version (PRIMAL HOUR, Cinder / Magma Fields night mutant with a fire charge).
# Box rig (the skill's critter method), but with the REAL dinosaur body of the game's own dinos
# (src/shared/Modules/DinoBuilder.luau forms.Biped, all in units of Size s):
#   body 1.0 long x 0.5 tall x 0.45 wide, hip height ~0.92, legs 0.85, neck 0.4 angled up ~35 deg,
#   head ~0.42 + snout, tail 1.15.  Here s = 1 metre and STUDS = 15, so the model comes out at the
#   game's Ashborn size (Size 15 -> body 15 studs long, ~24 studs tall).
# Owner feedback v2: no "four eyes" (one eye per side, on the side of the head), a real neck, real dino
# proportions, but still friendly / readable for younger players (big eyes, chunky steps, bright lava stripes).
# Units: metres, Z up, front = -Y, left = +X.
import math
S, TAU = math.sin, math.tau
EASE = lambda u: u * u * (3 - 2 * u)

NAME = 'AshbornCarnotaurus'
STUDS = 15.0
# ash hide, 4 tones with fixed jobs: A2 tops (light), A1 main, A3 side steps, A4 underside / dark bits.
# Light on purpose: the stud overlay darkens ~25%.
# Tuned for the GAME (Roblox studs + sunlight read much lighter than the Blender preview, which shows it darker).
PALETTE = dict(A1='857e8e', A2='a29bab', A3='726b7b', A4='575160',
               BE='ff9a3a', BL='ffbf6a', LV='ff8c2a', LY='ffd45a',
               HO='564d5e', HT='ffc04d', EY='1a1418', IR='ffc22e', WH='ffffff',
               TE='fff4e2', CL='f2e4c6', MO='8a2a24', GL='ff7a1a')
GLOW = {'GL'}                                   # only the throat glows (shows when the jaw opens)
NOSTUD = ('EY', 'IR', 'WH', 'TE', 'CL', 'MO')

BONES = [('root', (0, 0, 0), (0, 0, 0.3), None),
         ('body', (0, 0.0, 0.92), (0, 0.0, 1.2), 'root'),
         ('neck', (0, -0.52, 1.06), (0, -0.84, 1.30), 'body'),
         ('head', (0, -0.84, 1.30), (0, -0.84, 1.6), 'neck'),
         ('jaw', (0, -0.84, 1.21), (0, -1.26, 1.17), 'head'),
         ('tail1', (0, 0.48, 0.99), (0, 0.90, 0.97), 'body'),
         ('tail2', (0, 0.90, 0.97), (0, 1.30, 0.94), 'tail1'),
         ('tail3', (0, 1.30, 0.94), (0, 1.70, 0.91), 'tail2')]
for s, sx in (('L', 1), ('R', -1)):
    BONES += [(f'leg.{s}', (0.21 * sx, 0.14, 0.86), (0.21 * sx, 0.14, 0.0), 'root'),
              (f'arm.{s}', (0.20 * sx, -0.51, 0.88), (0.20 * sx, -0.64, 0.80), 'body')]
# friendlier: head + jaw built at normal size, then scaled 1.2x around the top of the neck
HEAD = dict(scale=1.2, pivot=(0, -0.84, 1.30), bones=('head', 'jaw'))

# cross-section layers (y0, y1, x half-width, z0, z1) of each stepped part: the lava stripes repaint slices of them
BODY = [(-0.54, 0.50, 0.22, 0.70, 1.18), (-0.44, 0.42, 0.25, 0.76, 1.12), (-0.46, 0.46, 0.16, 1.18, 1.23),
        (-0.30, 0.34, 0.08, 1.23, 1.25)]
NECK = [(-0.70, -0.48, 0.14, 0.96, 1.24), (-0.80, -0.62, 0.13, 1.06, 1.32), (-0.88, -0.74, 0.125, 1.14, 1.38)]
SKULL = [(-1.12, -0.78, 0.13, 1.22, 1.48), (-1.08, -0.82, 0.15, 1.25, 1.44), (-1.08, -0.82, 0.10, 1.48, 1.51)]
TAIL1 = [(0.48, 0.90, 0.15, 0.84, 1.14), (0.50, 0.86, 0.17, 0.88, 1.10), (0.50, 0.86, 0.10, 1.14, 1.17)]
TAIL2 = [(0.90, 1.30, 0.11, 0.84, 1.06), (0.92, 1.26, 0.125, 0.87, 1.03), (0.92, 1.26, 0.07, 1.06, 1.08)]
TAIL3 = [(1.30, 1.68, 0.075, 0.84, 0.99), (1.32, 1.64, 0.045, 0.99, 1.005)]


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

    # ---- body: long, level theropod torso, deepest at the chest
    span(-0.50, 0.34, -0.16, 0.16, 0.645, 0.70, 'BE', 'body')      # lava belly
    layers(BODY, ('A1', 'A3', 'A2', 'A2'), 'body')                   # core, side step, back top, back cap
    span(-0.60, -0.54, -0.17, 0.17, 0.74, 1.10, 'BE', 'body')       # lava chest
    span(-0.62, -0.60, -0.12, 0.12, 0.80, 1.04, 'BL', 'body')       # chest front (lighter)
    span(-0.60, -0.40, -0.17, 0.17, 1.00, 1.22, 'A1', 'body')       # shoulders / neck root
    for y0, y1, zm in ((-0.30, -0.20, 0.90), (-0.02, 0.07, 0.98), (0.30, 0.39, 0.92)):
        stripe(BODY, y0, y1, zm, 'body')
    for y in (-0.36, -0.08, 0.20):                                  # low back bumps (osteoderms)
        span(y - 0.04, y + 0.04, -0.05, 0.05, 1.25, 1.29, 'A4', 'body')

    # ---- neck: 3 stair-steps rising forward (~35 deg), lava throat underneath
    layers(NECK, ('A1', 'A1', 'A1'), 'neck')
    for y0, y1, z0 in ((-0.70, -0.56, 0.93), (-0.80, -0.70, 1.03), (-0.88, -0.80, 1.11)):
        span(y0, y1, -0.10, 0.10, z0, z0 + 0.03, 'BE', 'neck')
    stripe(NECK, -0.70, -0.64, 1.12, 'neck')
    for y, z in ((-0.58, 1.24), (-0.70, 1.32)):                     # neck bumps
        span(y - 0.03, y + 0.03, -0.04, 0.04, z, z + 0.03, 'A4', 'neck')

    # ---- head (head + jaw boxes get the 1.2 scale): short deep Carnotaurus skull, blunt snout
    layers(SKULL, ('A1', 'A3', 'A2'), 'head')
    stripe(SKULL, -0.87, -0.82, 1.36, 'head')
    span(-1.32, -1.12, -0.115, 0.115, 1.24, 1.40, 'A1', 'head')     # snout
    span(-1.31, -1.12, -0.09, 0.09, 1.40, 1.42, 'A2', 'head')       # snout top
    span(-1.32, -1.25, -0.07, 0.07, 1.40, 1.44, 'A1', 'head')       # nose bump
    for sx in (1, -1):
        span(-1.325, -1.32, 0.03 * sx, 0.06 * sx, 1.34, 1.37, 'A4', 'head')   # nostrils
    span(-1.30, -0.84, -0.10, 0.10, 1.22, 1.24, 'MO', 'head')       # palate (shows when open)
    span(-0.92, -0.84, -0.07, 0.07, 1.19, 1.22, 'GL', 'head')       # molten throat glow, deep in the mouth
    for x, L in ((0.08, 0.035), (0.035, 0.02), (-0.035, 0.02), (-0.08, 0.035)):   # upper teeth: 2 fangs + 2 small
        span(-1.318, -1.29, x - 0.015, x + 0.015, 1.24 - L, 1.24, 'TE', 'head')
    for sx in (1, -1):
        span(-1.20, -1.17, 0.095 * sx, 0.115 * sx, 1.21, 1.24, 'TE', 'head')   # side teeth
    # eyes: ONE per side, on the side of the skull near the top; big amber iris, pupil looking forward, shines
    for sx in (1, -1):
        span(-1.07, -0.91, 0.13 * sx, 0.165 * sx, 1.33, 1.47, 'EY', 'head')       # dark rim, proud of the cheek
        span(-1.06, -0.92, 0.165 * sx, 0.170 * sx, 1.34, 1.46, 'IR', 'head')      # iris
        span(-1.06, -1.00, 0.170 * sx, 0.175 * sx, 1.36, 1.44, 'EY', 'head')      # pupil (front half = looks ahead)
        span(-1.012, -0.985, 0.175 * sx, 0.180 * sx, 1.42, 1.45, 'WH', 'head')    # big shine
        span(-0.955, -0.94, 0.170 * sx, 0.175 * sx, 1.35, 1.365, 'WH', 'head')    # small shine
        span(-1.10, -0.88, 0.09 * sx, 0.17 * sx, 1.47, 1.505, 'A4', 'head')      # brow ridge over the eye
    # Carnotaurus horns: short, thick, out to the side and up from above the eyes, hot tips
    for sx in (1, -1):
        span(-0.98, -0.88, 0.06 * sx, 0.15 * sx, 1.49, 1.535, 'HO', 'head')      # horn root
        K.spike((0.12 * sx, -0.93, 1.52), (0.8 * sx, 0.05, 0.6), 0.17, 0.075, 'HO', 'HT', 'head')
    # lower jaw (opens for Roar / FireCharge)
    span(-1.28, -0.80, -0.12, 0.12, 1.12, 1.21, 'A1', 'jaw')
    span(-1.24, -0.84, -0.09, 0.09, 1.09, 1.12, 'BE', 'jaw')        # lava chin
    span(-1.24, -0.86, -0.085, 0.085, 1.21, 1.215, 'MO', 'jaw')     # tongue / floor
    for x in (-0.065, 0.065):
        span(-1.27, -1.24, x - 0.0125, x + 0.0125, 1.21, 1.235, 'TE', 'jaw')

    # ---- tiny arms (the Carnotaurus joke), out of the front of the chest, 2 claws each
    for sx, s in K.sides():
        b = f'arm.{s}'
        span(-0.58, -0.46, 0.15 * sx, 0.23 * sx, 0.80, 0.92, 'A2', b)
        span(-0.65, -0.58, 0.155 * sx, 0.225 * sx, 0.77, 0.85, 'A2', b)
        for dx in (0.172, 0.208):
            span(-0.68, -0.65, (dx - 0.012) * sx, (dx + 0.012) * sx, 0.77, 0.80, 'CL', b)

    # ---- legs (digitigrade zig-zag): big drumstick thigh, shin set back, ankle forward, wide foot, 3 clawed toes
    for sx, s in K.sides():
        b = f'leg.{s}'
        span(-0.04, 0.32, 0.12 * sx, 0.31 * sx, 0.52, 1.02, 'A1', b)          # thigh
        span(0.00, 0.28, 0.31 * sx, 0.33 * sx, 0.58, 0.96, 'A3', b)           # thigh side step
        span(0.02, 0.26, 0.14 * sx, 0.29 * sx, 1.02, 1.05, 'A2', b)           # thigh top
        span(0.10, 0.17, 0.33 * sx, 0.335 * sx, 0.66, 0.92, 'LV', b)          # lava stripe on the thigh
        span(0.12, 0.28, 0.15 * sx, 0.28 * sx, 0.20, 0.54, 'A3', b)           # shin, set back
        span(0.06, 0.22, 0.16 * sx, 0.27 * sx, 0.07, 0.22, 'A3', b)           # ankle, forward again
        span(-0.16, 0.20, 0.12 * sx, 0.31 * sx, 0.00, 0.07, 'A4', b)          # foot
        span(-0.12, 0.16, 0.14 * sx, 0.29 * sx, 0.07, 0.09, 'A3', b)          # foot top
        for dx in (0.145, 0.215, 0.285):                                       # toes + claws
            span(-0.24, -0.16, (dx - 0.025) * sx, (dx + 0.025) * sx, 0.00, 0.06, 'A4', b)
            span(-0.28, -0.24, (dx - 0.017) * sx, (dx + 0.017) * sx, 0.00, 0.04, 'CL', b)

    # ---- tail: long, tapering, held out level with a slight droop; lava underside, stripes, ember tip
    layers(TAIL1, ('A1', 'A3', 'A2'), 'tail1')
    span(0.50, 0.86, -0.10, 0.10, 0.82, 0.84, 'BE', 'tail1')
    layers(TAIL2, ('A1', 'A3', 'A2'), 'tail2')
    span(0.92, 1.26, -0.07, 0.07, 0.825, 0.84, 'BE', 'tail2')
    layers(TAIL3, ('A1', 'A2'), 'tail3')
    for L, y0, y1, zm, b in ((TAIL1, 0.62, 0.70, 0.92, 'tail1'), (TAIL2, 1.06, 1.13, 0.90, 'tail2'),
                             (TAIL3, 1.44, 1.50, 0.88, 'tail3')):
        stripe(L, y0, y1, zm, b)
    span(1.68, 1.76, -0.055, 0.055, 0.85, 0.97, 'LV', 'tail3')        # ember tail tip
    span(1.76, 1.79, -0.03, 0.03, 0.88, 0.94, 'LY', 'tail3')


# ---- clips: fn(frame) -> {bone: (rx, ry, rz) world degrees, 'root_loc': (x, y, z) metres}; rx+ = forward/down
def idle(f):
    ph = TAU * f / 90
    return {'body': (1.5 * S(ph), 0, 0), 'neck': (-2 * S(ph + 0.4), 0, 6 * S(TAU * f / 180)),
            'head': (-2 * S(ph + 0.8), 0, 6 * S(TAU * f / 180 - 0.5)), 'jaw': (3 * max(0.0, S(ph)), 0, 0),
            'tail1': (0, 0, 5 * S(ph)), 'tail2': (0, 0, 7 * S(ph - 0.6)), 'tail3': (0, 0, 9 * S(ph - 1.2)),
            'arm.L': (6 * S(2 * ph), 0, 0), 'arm.R': (-6 * S(2 * ph), 0, 0)}


def walk(f):   # stomp: legs out of phase, body roll + yaw, neck/head counter-bob, tail swings late
    ph = TAU * f / 24; c = math.cos(ph)
    return {'leg.L': (-26 * S(ph), 0, 0), 'leg.R': (26 * S(ph), 0, 0),
            'body': (0, 3 * S(ph), 3 * c), 'neck': (-3 * abs(S(ph)), -2 * S(ph), -3 * c),
            'head': (-3 * abs(S(ph)), -2 * S(ph), -2 * c), 'jaw': (3 * abs(S(ph)), 0, 0),
            'tail1': (0, 0, -8 * S(ph - 0.5)), 'tail2': (0, 0, -10 * S(ph - 1.0)), 'tail3': (0, 0, -12 * S(ph - 1.5)),
            'arm.L': (12 * S(ph), 0, 0), 'arm.R': (-12 * S(ph), 0, 0),
            'root_loc': (0, 0, 0.04 * abs(S(ph)))}


def roar(f):   # wind-up (head down) -> neck + head up, jaw wide, shake -> settle
    if f < 10: a, o, sh = EASE(f / 10), 0.0, 0.0
    elif f < 28: a, o, sh = 1.0, EASE(min((f - 10) / 5, 1)), S(TAU * (f - 10) / 6)
    else: a = 1 - EASE(min((f - 28) / 12, 1)); o, sh = a, 0.0
    return {'body': (4 * a - 5 * o, 0, 0), 'neck': (10 * a - 22 * o, 3 * sh * o, 0),
            'head': (6 * a - 16 * o + 3 * sh * o, 5 * sh * o, 0), 'jaw': (38 * o, 0, 0),
            'tail1': (-10 * o, 0, 0), 'tail2': (-6 * o, 0, 0), 'tail3': (-4 * o, 0, 0),
            'arm.L': (-25 * o, 0, 0), 'arm.R': (-25 * o, 0, 0)}


def firecharge(f):   # crouch -> lunge forward, neck straight out, jaw open (throat glow) -> recover
    if f < 8: cr, lg = EASE(f / 8), 0.0
    elif f < 20: u = (f - 8) / 12; cr, lg = 1 - EASE(min(u * 2, 1)), S(math.pi * u)
    else: cr, lg = 0.0, 0.0
    return {'body': (8 * cr + 6 * lg, 0, 0), 'neck': (6 * cr + 16 * lg, 0, 0), 'head': (-4 * cr - 18 * lg, 0, 0),
            'jaw': (10 * cr + 34 * lg, 0, 0),
            'leg.L': (-30 * lg + 10 * cr, 0, 0), 'leg.R': (24 * lg - 8 * cr, 0, 0),
            'tail1': (-8 * lg + 6 * cr, 0, 0), 'tail2': (-6 * lg, 0, 0),
            'arm.L': (-30 * lg, 0, 0), 'arm.R': (-30 * lg, 0, 0),
            'root_loc': (0, -0.35 * lg, 0.10 * lg - 0.06 * cr)}


CLIPS = {'Idle': (90, idle), 'Walk': (24, walk), 'Roar': (40, roar), 'FireCharge': (32, firecharge)}
PREVIEW = dict(target=(0, 0.18, 0.82), ortho=3.7, shots=[('Roar', 20), ('FireCharge', 14)], loop='Walk')
