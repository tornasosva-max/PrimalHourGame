# props (v180): every thing of the survival camp. Run with build_props.ps1 (all | render | export) [names ...]
import math, os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from prop_kit import Prop, shade, shots, export

HERE = os.path.dirname(os.path.abspath(__file__))
WOOD, DARK, LIGHT, BARK = '8A5E3C', '5C3F2A', 'C09464', '6B4630'
STEEL, SDARK, INK = '8E98A6', '4C5462', '20202A'
RUST, RED, GOLD, CREAM = '96562F', 'B4382E', 'D9A53A', 'E9DDC2'
STONE, STONED, MOSS = '8C877C', '67635B', '5E8042'
BONE, BONED = 'E6DCC4', 'B9AB8C'
AMBER, AMBERD, AMBERT = 'E8911E', 'B0600F', 'FFC75A'
ROPE, HAY = 'B89A68', 'DDB95A'
PROPS = []


def prop(fn):
    p = Prop(fn.__name__)
    random.seed(fn.__name__)
    fn(p)
    p.group(None)
    PROPS.append(p)
    return fn


def rope(p, a, b, d=.22):
    p.pipe(a, b, d, ROPE, 'cloth')


def nails(p, pts, z=(0, 0, -1), d=.24):
    for q in pts:
        p.ball((d, d, d * .7), q, STEEL, 'metal')


# WALLS ------------------------------------------------------------------------------------------------------------------

@prop
def Wall(p):  # sharpened trunks tied together with rope
    for i in range(6):
        x = -3.33 + i * 1.333
        h = 5.9 + (.45 if i % 2 else 0)
        p.pipe((x, 0, 0), (x, h, 0), 1.36, WOOD if i % 2 else shade(WOOD, .86), 'wood', solid=True)
        p.pipe((x, h, 0), (x, h + .55, 0), .95, LIGHT, 'wood')
        p.pipe((x, h + .55, 0), (x, h + 1, 0), .45, shade(LIGHT, 1.12), 'wood')
    for y in (1.5, 4.6):
        p.box(-4, y - .3, -.86, 4, y + .3, -.6, DARK, 'planks', solid=False)
        p.box(-4, y - .3, .6, 4, y + .3, .86, DARK, 'planks', solid=False)


@prop
def Gate(p):  # two trunks, a beam with a skull, a door of planks with iron bands
    for s in (-1, 1):
        p.pipe((s * 3.5, 0, 0), (s * 3.5, 8.2, 0), 1.2, DARK, 'wood', solid=True)
        p.pipe((s * 3.5, 8.2, 0), (s * 3.5, 8.8, 0), .7, LIGHT, 'wood')
    p.pipe((-4, 7.4, 0), (4, 7.4, 0), 1, WOOD, 'wood', solid=True)
    for s in (-1, 1):
        rope(p, (s * 3.5 - .3, 7, -.55), (s * 3.5 + .3, 7.8, -.55), .3)
    # the skull of a raptor over the door
    p.ball((1.5, 1.1, .9), (0, 7.6, -.6), BONE)
    p.ball((.9, .7, 1.2), (0, 7.3, -1), BONE)
    for s in (-1, 1):
        p.ball((.34, .4, .3), (s * .42, 7.7, -1), INK)
        p.spike((s * .6, 8, -.5), (s * 1.3, 8.7, -.6), .3, BONED, n=2, mat='smooth')
    for i in range(5):
        p.at((1.14, 6.5, .34), (-2.36 + i * 1.18, 3.4, 0), LIGHT if i % 2 else WOOD, 'planks', name='Door')
    for y in (1.2, 5.6):
        p.at((5.9, .55, .5), (0, y, 0), SDARK, 'metal', name='Door')
    p.at((6.4, .5, .42), (0, 3.4, 0), DARK, 'planks', rot=(0, 0, .62), name='Door')
    p.pipe((1.9, 3.4, -.5), (1.9, 3.4, .5), .6, GOLD, 'metal', name='Door')


@prop
def Strong(p):  # welded steel plates with rivets, stripes and spikes on top
    p.box(-4, 0, -.45, 4, 6.8, .45, STEEL, 'plate')
    for x in (-3.65, 0, 3.65):
        p.box(x - .35, 0, -.75, x + .35, 7.1, .75, SDARK, 'metal', solid=False)
    for y in (.5, 6.4):
        p.box(-4, y - .3, -.66, 4, y + .3, .66, SDARK, 'metal', solid=False)
    for s in (-1, 1):
        p.at((2.6, .7, .1), (s * 1.8, 3.6, -.5), GOLD, 'smooth', rot=(0, 0, .5))
        p.at((2.6, .7, .1), (s * 1.8, 2.2, -.5), GOLD, 'smooth', rot=(0, 0, .5))
        p.at((2.6, .7, .1), (s * 1.8, 5, -.5), GOLD, 'smooth', rot=(0, 0, .5))
    for i in range(4):
        p.spike((-3 + i * 2, 6.7, 0), (-3 + i * 2, 8, -.5), .55, STEEL, mat='metal', n=2)


# TRAPS ------------------------------------------------------------------------------------------------------------------

@prop
def Spikes(p):  # a ring of mud and stones full of crossed stakes; more stakes shoot up out of it (group Pop)
    p.pipe((0, 0, 0), (0, .3, 0), 6, '5A4230', 'smooth')
    p.pipe((0, 0, 0), (0, .36, 0), 5, '3B2B20', 'smooth')
    for k in range(10):
        a = k / 10 * math.tau + .15
        s = 1.2 + (k * 7 % 4) * .16
        p.ball((s, .9 + (k % 3) * .2, s * .9), (math.cos(a) * 2.9, .2, math.sin(a) * 2.9), STONE if k % 2 else STONED, 'stone')
    for k in range(6):  # stakes that lean outwards all the time
        a = k / 6 * math.tau + .5
        x, z = math.cos(a), math.sin(a)
        p.spike((x * 1.5, .1, z * 1.5), (x * 2.8, 2.1 + k % 2 * .4, z * 2.8), .55, WOOD if k % 2 else LIGHT, BONE, tipmat='smooth', n=3)
        p.pipe((x * 1.85, .55, z * 1.85), (x * 2.1, .95, z * 2.1), .72, ROPE, 'cloth')
    p.group('Pop')
    for x, z, h in ((0, 0, 3.4), (1.1, .5, 2.7), (-1, .7, 2.8), (.3, -1.2, 2.7), (-.9, -.8, 2.5)):
        p.spike((x, .1, z), (x * 1.25, h, z * 1.25), .72, WOOD, STEEL, tipmat='metal', n=3)

@prop
def Tar(p):  # a black pool with bubbles, bones sticking out
    p.pipe((0, 0, 0), (0, .16, 0), 9.6, '17141A', 'smooth')
    p.pipe((2.4, 0, 1.8), (2.4, .2, 1.8), 5, '1E1A22', 'smooth')
    p.pipe((-2.6, 0, -1.6), (-2.6, .2, -1.6), 4.6, '1E1A22', 'smooth')
    for k in range(9):
        a = k / 9 * math.tau + .2
        r = 4.9 + (k % 3) * .25
        p.ball((1.3 + k % 2 * .4, .8, 1.1), (math.cos(a) * r, .15, math.sin(a) * r), STONE if k % 2 else STONED, 'stone', rot=(0, -a, 0))
    for s in (-1, 1):  # ribs
        for k in range(3):
            p.pipe((s * .3 - 1.6, .1, 1 + k * .7), (s * .9 - 1.6, 1.1 - k * .15, 1 + k * .7), .22, BONE, 'smooth')
            p.pipe((s * .9 - 1.6, 1.1 - k * .15, 1 + k * .7), (s * .5 - 1.6, 1.7 - k * .2, 1 + k * .7), .17, BONE, 'smooth')
    p.group('Bubble')
    for x, z, s in ((1.2, -1.4, 1), (-.6, -2.6, .7), (2.8, .8, .8), (.3, .6, 1.2), (-2.9, -.4, .6)):
        p.ball((s, s * .8, s), (x, .2, z), '2C2733', 'smooth')


@prop
def Boom(p):  # a red barrel full of trouble, with a fuse and a warning face
    p.pipe((0, .1, 0), (0, 3.2, 0), 2.5, RED, 'metal', solid=True)
    for y in (.3, 1.65, 3):
        p.pipe((0, y - .14, 0), (0, y + .14, 0), 2.7, SDARK, 'metal')
    p.pipe((0, 3.2, 0), (0, 3.34, 0), 2.2, shade(RED, .7), 'metal')
    p.at((1.5, 1.5, .1), (0, 1.9, -1.24), GOLD, 'smooth', rot=(0, 0, math.pi / 4))
    p.ball((.8, .66, .16), (0, 2, -1.3), INK)
    p.at((.44, .3, .14), (0, 1.62, -1.3), INK, 'smooth')
    for s in (-1, 1):
        p.ball((.2, .22, .1), (s * .17, 2, -1.38), GOLD)
    p.pipe((.5, 3.3, 0), (.62, 3.9, .1), .16, ROPE, 'cloth')
    p.pipe((.62, 3.9, .1), (.95, 4.3, .1), .16, ROPE, 'cloth')
    p.ball((.36, .36, .36), (1, 4.4, .1), AMBERT, 'neon', name='Lamp')
    for s in (-1, 1):  # sticks tied to the side
        for k in range(2):
            p.pipe((s * 1.35, .5, -.3 + k * .6), (s * 1.35, 2.2, -.3 + k * .6), .5, shade(RED, 1.2), 'smooth')
        p.at((.16, .3, 1.3), (s * 1.6, 1.4, 0), INK, 'leather')


@prop
def Log(p):  # two A-frames; a trunk full of spikes swings between them (group Swing, turns round the beam at y = 8.4)
    for s in (-1, 1):
        for t in (-1, 1):
            p.bar((s * 4.4, 0, t * 2.2), (s * 4.1, 8.8, t * .15), .62, DARK, 'wood')
        p.bar((s * 4.35, 3, -1.6), (s * 4.35, 3, 1.6), .4, WOOD, 'wood')
        p.ball((1.2, .9, 1.2), (s * 4.1, 8.5, 0), ROPE, 'cloth')
        p.ball((1.4, .7, 1.4), (s * 4.45, .2, -2.2), STONE, 'stone')
        p.ball((1.4, .7, 1.4), (s * 4.45, .2, 2.2), STONED, 'stone')
    p.pipe((-4.9, 8.4, 0), (4.9, 8.4, 0), .7, WOOD, 'wood')
    p.group('Swing')
    for s in (-1, 1):
        rope(p, (s * 2.4, 8.4, 0), (s * 2.4, 2.6, 0), .28)
        p.pipe((s * 2.4 - .3, 2.4, 0), (s * 2.4 + .3, 2.4, 0), 2.05, SDARK, 'metal')
    p.pipe((-3.2, 2.4, 0), (3.2, 2.4, 0), 1.8, BARK, 'wood')
    for s in (-1, 1):
        p.pipe((s * 3.2, 2.4, 0), (s * 3.28, 2.4, 0), 1.5, LIGHT, 'wood')
    for k in range(4):
        x = -1.5 + k
        for z in (-1, 1):
            p.spike((x, 2.4, z * .7), (x, 2.2, z * 1.9), .5, STEEL, mat='metal', n=2)


@prop
def Saw(p):  # a rail with a big saw blade that runs up and down (group Blade, slides along x)
    p.box(-4.4, 0, -1.1, 4.4, .5, -.3, SDARK, 'plate', solid=False)
    p.box(-4.4, 0, .3, 4.4, .5, 1.1, SDARK, 'plate', solid=False)
    for s in (-1, 1):
        p.box(s * 4.4 - .45, 0, -1.4, s * 4.4 + .45, 1.1, 1.4, RUST, 'rust', solid=False)
        p.ball((.5, .5, .5), (s * 4.4, 1.3, 0), RED, 'neon')
        for k in range(3):
            p.at((.5, .06, .5), (s * (1 + k * 1.2), .52, -.7), GOLD, 'smooth', rot=(0, .5, 0))
    p.group('Blade')
    p.pipe((0, 1.2, -.12), (0, 1.2, .12), 3.1, STEEL, 'metal')
    p.pipe((0, 1.2, -.2), (0, 1.2, .2), 1.3, RED, 'metal')
    p.pipe((0, 1.2, -.42), (0, 1.2, .42), .5, INK, 'metal')
    for k in range(12):
        a = k / 12 * math.tau
        p.at((.62, .5, .2), (math.cos(a) * 1.62, 1.2 + math.sin(a) * 1.62, 0), 'C9D0D8', 'metal', rot=(0, 0, a + .6))


@prop
def Flame(p):  # a grate over a fire pit with four dragon-like nozzles
    p.box(-3.2, 0, -3.2, 3.2, .4, 3.2, STONED, 'stone', solid=False)
    p.at((5.2, .1, 5.2), (0, .42, 0), INK, 'metal')
    p.at((4.4, .1, 4.4), (0, .46, 0), AMBERD, 'neon', name='Coals')
    for k in range(5):
        p.pipe((-2.6, .62, -2 + k), (2.6, .62, -2 + k), .26, SDARK, 'metal')
    for s in (-1, 1):
        for t in (-1, 1):
            p.box(s * 2.8 - .55, .4, t * 2.8 - .55, s * 2.8 + .55, 1.3, t * 2.8 + .55, RUST, 'rust', solid=False)
            p.spike((s * 2.8, 1.3, t * 2.8), (s * 2.3, 2.3, t * 2.3), .7, SDARK, mat='metal', n=2)
        p.pipe((s * 3.3, .5, -2.6), (s * 3.3, .5, 2.6), .4, RED, 'metal')
    p.ball((.7, .7, .7), (0, .7, 0), AMBER, 'neon', name='Nozzle')


@prop
def Darts(p):  # a stone totem with an angry face: darts fly out of its mouth
    p.box(-1.7, 0, -1.7, 1.7, .8, 1.7, STONED, 'stone')
    p.box(-1.3, .8, -1.3, 1.3, 3.2, 1.3, STONE, 'stone')
    p.box(-1.55, 3.2, -1.55, 1.55, 6.4, 1.55, shade(STONE, 1.08), 'stone')
    p.at((3.5, .7, 3.5), (0, 6.6, 0), STONED, 'stone')
    p.at((2.6, .6, 2.6), (0, 7.2, 0), MOSS, 'grass')
    p.at((1.9, 1, .5), (0, 4, -1.5), INK, 'smooth', name='Mouth')
    for k in range(4):
        p.at((.3, .36, .3), (-.68 + k * .45, 4.4, -1.72), BONE, 'smooth')
        p.at((.3, .36, .3), (-.68 + k * .45, 3.6, -1.72), BONE, 'smooth')
    for s in (-1, 1):
        p.at((.8, .5, .2), (s * .72, 5.4, -1.56), AMBER, 'neon', rot=(0, 0, s * .25))
        p.at((1.2, .4, .5), (s * .75, 5.85, -1.66), STONED, 'stone', rot=(0, 0, s * .3))
        p.at((.5, 1.4, .9), (s * 1.75, 5, -.2), STONED, 'stone')
        p.at((.2, 1.6, .5), (s * 1.34, 2, -1), '4FA39A', 'neon')
    p.at((.6, 1, .7), (0, 4.9, -1.75), STONED, 'stone')
    p.pipe((0, 4, -1.6), (0, 4, -2.3), .4, SDARK, 'metal')


@prop
def Zapper(p):  # a coil that throws lightning
    p.box(-1.7, 0, -1.7, 1.7, .8, 1.7, SDARK, 'plate')
    for s in (-1, 1):
        for t in (-1, 1):
            p.pipe((s * 1.3, .8, t * 1.3), (s * .9, 4.6, t * .9), .3, RUST, 'rust')
    p.pipe((0, .8, 0), (0, 5.4, 0), 1.1, INK, 'metal', solid=True)
    for k in range(6):
        p.pipe((0, 1.3 + k * .6, 0), (0, 1.6 + k * .6, 0), 1.9 - k * .1, 'C77B34', 'metal')
    p.pipe((0, 5.2, 0), (0, 5.5, 0), 2.6, SDARK, 'metal')
    p.pipe((0, 5.5, 0), (0, 5.9, 0), .7, STEEL, 'metal')
    p.ball((2, 2, 2), (0, 6.8, 0), '7FD4FF', 'neon', name='Orb')
    for k in range(3):
        a = k / 3 * math.tau
        p.spike((math.cos(a) * .9, 6.9, math.sin(a) * .9), (math.cos(a) * 1.7, 7.6, math.sin(a) * 1.7), .34, STEEL, mat='metal', n=2)
    p.box(-.9, 1, -2, .9, 2.4, -1.4, GOLD, 'smooth', solid=False)
    p.at((.34, .7, .1), (.12, 1.95, -2.04), INK, 'smooth', rot=(0, 0, -.5))
    p.at((.34, .7, .1), (-.12, 1.5, -2.04), INK, 'smooth', rot=(0, 0, -.5))


@prop
def Freezer(p):  # a lump of old ice in an iron claw: every few seconds it breathes out
    p.pipe((0, 0, 0), (0, .5, 0), 4, SDARK, 'metal')
    p.pipe((0, .5, 0), (0, .8, 0), 3.2, STEEL, 'metal')
    for k in range(4):
        a = k / 4 * math.tau + math.pi / 4
        c, s = math.cos(a), math.sin(a)
        p.bar((c * 1.6, .5, s * 1.6), (c * 2, 2.6, s * 2), .4, SDARK, 'metal')
        p.bar((c * 2, 2.6, s * 2), (c * 1.2, 4.2, s * 1.2), .32, SDARK, 'metal')
        p.spike((c * 1.7, .6, s * 1.7), (c * 2.5, 1.5, s * 2.5), .5, 'BFE9FA', mat='ice', n=2)
    p.at((1.7, 3.2, 1.7), (0, 2.6, 0), '9FDDF6', 'ice', rot=(0, .4, 0), name='Orb')
    p.at((1.2, 1.1, 1.2), (0, 4.5, 0), 'D6F4FF', 'ice', rot=(.15, .9, .1))
    p.at((.9, 2, .9), (.9, 2, .5), 'BFE9FA', 'ice', rot=(.2, .3, -.4))
    p.at((.9, 1.8, .9), (-.8, 2, -.6), 'BFE9FA', 'ice', rot=(-.2, .3, .4))


# CAMP -------------------------------------------------------------------------------------------------------------------

@prop
def Crate(p):  # an open trunk look: planks, iron corners, a rope handle, a dino foot on the front
    p.box(-2, .2, -1.6, 2, 2.5, 1.6, WOOD, 'planks')
    for y in (.6, 2.1):
        p.at((4.12, .3, 3.32), (0, y, 0), DARK, 'wood')
    for s in (-1, 1):
        for t in (-1, 1):
            p.at((.46, 2.5, .46), (s * 1.9, 1.35, t * 1.5), SDARK, 'metal')
        rope(p, (s * 2.1, 1.7, -.6), (s * 2.45, 1.3, 0), .2)
        rope(p, (s * 2.45, 1.3, 0), (s * 2.1, 1.7, .6), .2)
    p.pipe((-2.05, 2.5, 0), (2.05, 2.5, 0), 3.1, LIGHT, 'planks')
    for x in (-1.3, 1.3):
        p.pipe((x - .2, 2.5, 0), (x + .2, 2.5, 0), 3.26, SDARK, 'metal')
    p.at((.9, 1, .3), (0, 2.4, -1.66), GOLD, 'metal')
    p.pipe((0, 2.35, -1.7), (0, 2.35, -1.9), .34, INK, 'metal')
    p.ball((.7, .6, .1), (0, 1.15, -1.62), CREAM)
    for k in (-1, 0, 1):
        p.ball((.24, .5, .1), (k * .3, 1.55, -1.62), CREAM, rot=(0, 0, -k * .4))


def _pillow(p, x, z, w=1.9, col=CREAM):
    p.ball((w, .7, 1.2), (x, 1.75, z), col, 'cloth')


@prop
def BedHay(p):  # a nest of straw with a fur
    p.ball((4.6, 1.3, 7.2), (0, .25, 0), shade(HAY, .86), 'grass')
    p.ball((3.9, 1.1, 6.4), (0, .55, 0), HAY, 'cloth')
    for k in range(12):
        a = k / 12 * math.tau
        p.pipe((math.cos(a) * 1.7, .5, math.sin(a) * 2.9), (math.cos(a + .5) * 2.3, .75, math.sin(a + .4) * 3.6), .16, shade(HAY, 1.12), 'grass')
    p.ball((3.3, .7, 3.7), (0, 1, -1.1), '8A6242', 'cloth')
    p.ball((2.9, .5, .9), (0, 1.15, .6), 'C9A57C', 'cloth')
    p.ball((2, .7, 1.1), (0, 1.15, 2.1), CREAM, 'cloth')


@prop
def Bed(p):  # a frame of round logs, a patchwork blanket
    for s in (-1, 1):
        for z, h in ((-3.3, 2), (3.3, 3.3)):
            p.pipe((s * 1.9, 0, z), (s * 1.9, h, z), .6, DARK, 'wood')
            p.ball((.7, .6, .7), (s * 1.9, h, z), LIGHT, 'wood')
        p.pipe((s * 1.9, .8, -3.3), (s * 1.9, .8, 3.3), .5, WOOD, 'wood')
    for y in (1.4, 2.1, 2.8):
        p.pipe((-1.9, y, 3.3), (1.9, y, 3.3), .5, WOOD, 'wood')
    p.pipe((-1.9, 1.5, -3.3), (1.9, 1.5, -3.3), .5, WOOD, 'wood')
    p.box(-1.75, .6, -3.1, 1.75, 1.3, 3.1, CREAM, 'cloth')
    for i in range(3):
        for j in range(4):
            c = [RED, 'D9A53A', '3F7F8C', 'B8563C'][(i + j * 2) % 4]
            p.at((1.24, .4, 1.06), (-1.24 + i * 1.24, 1.32, -2.5 + j * 1.06), c, 'cloth')
    p.at((3.8, .46, .7), (0, 1.36, 1.35), CREAM, 'cloth')
    _pillow(p, 0, 2.4, 2.4)


@prop
def BedBig(p):  # the king bed: tusks as posts, a roof of cloth, gold
    for s in (-1, 1):
        for z in (-3.3, 3.3):
            p.pipe((s * 2.9, 0, z), (s * 3.05, 2.4, z), .8, BONED, 'smooth')
            p.pipe((s * 3.05, 2.4, z), (s * 2.9, 4.8, z), .64, BONE, 'smooth')
            p.pipe((s * 2.9, 4.8, z), (s * 2.5, 6.6, z), .46, BONE, 'smooth')
            p.pipe((s * 3, 1.9, z), (s * 3.05, 2.4, z), 1, GOLD, 'metal')
        p.pipe((s * 2.5, 6.6, -3.5), (s * 2.5, 6.6, 3.5), .4, DARK, 'wood')
        p.at((.2, 2.2, 1.6), (s * 2.75, 5.5, 2.7), '7A3FA0', 'cloth', rot=(0, 0, s * .1))
    p.box(-2.8, .5, -3.3, 2.8, 1.1, 3.3, DARK, 'planks')
    p.box(-2.6, 1.1, -3.1, 2.6, 1.7, 3.1, CREAM, 'cloth')
    p.at((5.5, .5, 4.2), (0, 1.75, -1), '6E3A98', 'cloth')
    p.at((5.6, .54, .5), (0, 1.76, 1.1), GOLD, 'cloth')
    p.at((5.6, .54, .3), (0, 1.76, -2.9), GOLD, 'cloth')
    for x in (-1.3, 1.3):
        p.ball((2.2, .8, 1.3), (x, 2.05, 2.3), 'F4ECDC', 'cloth')
    p.box(-2.7, 1, 3, 2.7, 4.4, 3.4, '7A3FA0', 'cloth', solid=False)
    p.ball((1.7, 1.5, .8), (0, 4.4, 2.9), GOLD, 'metal')
    for s in (-1, 1):
        p.ball((.36, .44, .3), (s * .38, 4.5, 2.5), INK)
        p.at((3, .16, 7.1), (s * 1.3, 7, 0), '6E3A98' if s < 0 else '7F47AC', 'cloth', rot=(0, 0, s * -.28))
    p.pipe((0, 7.4, -3.6), (0, 7.4, 3.6), .36, GOLD, 'metal')


@prop
def Clock(p):  # a sun dial out of old stone with an amber pointer
    p.pipe((0, 0, 0), (0, .5, 0), 4, STONED, 'stone', solid=True)
    p.pipe((0, .5, 0), (0, 2.5, 0), 1.6, STONE, 'stone', solid=True)
    p.pipe((0, 2.5, 0), (0, 3, 0), 3.2, shade(STONE, 1.1), 'stone')
    p.pipe((0, 3, 0), (0, 3.08, 0), 2.7, 'D8C69A', 'stone')
    for k in range(8):
        a = k / 8 * math.tau
        p.at((.5 if k % 2 == 0 else .3, .1, .16), (math.cos(a) * 1.1, 3.12, math.sin(a) * 1.1), INK, 'smooth', rot=(0, -a, 0))
    p.at((.16, 1.5, .5), (0, 3.6, .2), AMBER, 'neon', rot=(.7, 0, 0))
    for k in range(3):
        a = k * 2.1 + .4
        p.ball((1.1, .5, .8), (math.cos(a) * 1.7, .4, math.sin(a) * 1.7), MOSS, 'grass', rot=(0, a, 0))


@prop
def Pot(p):  # a fat kettle on a chain over the coals, a spoon, stew
    for k in range(3):
        a = k / 3 * math.tau + .5
        p.pipe((math.cos(a) * 1.75, 0, math.sin(a) * 1.75), (math.cos(a) * -.15, 5.1, math.sin(a) * -.15), .3, DARK, 'wood')
        p.ball((1, .6, .9), (math.cos(a + 1) * 1.3, .2, math.sin(a + 1) * 1.3), STONED, 'stone')
        p.ball((1, .6, .9), (math.cos(a + .5) * 1.4, .2, math.sin(a + .5) * 1.4), STONE, 'stone')
    rope(p, (0, 4.9, 0), (0, 4.5, 0), .5)
    p.pipe((0, 4.6, 0), (0, 3, 0), .12, SDARK, 'metal')
    p.ball((2.8, 2.2, 2.8), (0, 1.9, 0), INK, 'metal')
    p.pipe((0, 2.5, 0), (0, 2.8, 0), 2.7, SDARK, 'metal')
    p.pipe((0, 2.74, 0), (0, 2.86, 0), 2.3, 'C8642A', 'smooth')
    p.ball((.6, .4, .5), (.5, 2.9, .3), '6FA04A')
    p.ball((.7, .4, .5), (-.4, 2.9, -.4), '9A5630')
    p.ball((.4, .3, .4), (-.3, 2.9, .5), CREAM)
    p.pipe((.5, 2.8, -.5), (1.4, 4.1, -1), .16, LIGHT, 'wood')
    p.pipe((0, .1, 0), (0, .35, 0), 1.7, AMBER, 'neon')


@prop
def Farm(p):  # a raised bed with berry bushes and a scarecrow (group Gem = the berries)
    p.box(-2.7, 0, -2.7, 2.7, .7, 2.7, '5A3C28', 'stone')
    for s in (-1, 1):
        p.pipe((-3, .45, s * 2.85), (3, .45, s * 2.85), .7, WOOD, 'wood')
        p.pipe((s * 2.85, .45, -3), (s * 2.85, .45, 3), .7, shade(WOOD, .86), 'wood')
    for i in range(3):
        for j in range(2):
            x, z = -1.7 + i * 1.7, -1.4 + j * 2.6
            p.ball((1.5, 1.4, 1.5), (x, 1.3, z), '4F8A3C', 'grass')
            p.ball((1, 1, 1), (x + .2, 1.8, z - .1), '66A34A', 'grass')
            for k in range(3):
                a = k * 2.1 + i
                p.ball((.38, .38, .38), (x + math.cos(a) * .66, 1.35 + k * .24, z + math.sin(a) * .66), 'E0305A', name='Gem')
    p.pipe((0, .5, 0), (0, 4.6, 0), .24, DARK, 'wood')
    p.pipe((-1.4, 3.4, 0), (1.4, 3.4, 0), .24, DARK, 'wood')
    p.at((1.5, 1.4, .6), (0, 3, 0), '8C4F32', 'cloth')
    p.ball((1, 1, 1), (0, 4.5, 0), HAY, 'cloth')
    p.pipe((0, 4.85, 0), (0, 4.95, 0), 1.9, '5C4630', 'cloth')
    p.pipe((0, 4.95, 0), (0, 5.5, 0), .9, '5C4630', 'cloth')
    for s in (-1, 1):
        p.ball((.14, .2, .1), (s * .2, 4.55, -.5), INK)


@prop
def Torch(p):  # a tall post with an iron basket
    p.ball((2.2, .9, 2), (0, .2, 0), STONE, 'stone')
    p.pipe((0, 0, 0), (0, 5.2, 0), .56, DARK, 'wood', solid=True)
    for y in (1.6, 3.6):
        rope(p, (0, y - .2, 0), (0, y + .2, 0), .72)
    p.pipe((0, 5, 0), (0, 5.3, 0), 1, SDARK, 'metal')
    p.pipe((0, 6.1, 0), (0, 6.25, 0), 1.8, SDARK, 'metal')
    for k in range(6):
        a = k / 6 * math.tau
        p.bar((math.cos(a) * .4, 5.2, math.sin(a) * .4), (math.cos(a) * 1, 6.9, math.sin(a) * 1), .16, SDARK, 'metal')
    p.ball((1.2, 1.5, 1.2), (0, 6.3, 0), AMBER, 'neon', name='Lamp', t=.15)
    p.ball((.7, 1.4, .7), (0, 6.9, 0), AMBERT, 'neon', t=.1)


@prop
def Radar(p):  # a dish on a little truck battery (group Dish turns)
    p.box(-1.5, 0, -1.3, 1.5, 1, 1.3, SDARK, 'plate')
    p.box(-1.1, 1, -1.35, 1.1, 2.3, -.4, INK, 'metal', solid=False)
    p.at((1.8, .9, .1), (0, 1.65, -1.38), '5FE08A', 'neon')
    p.pipe((0, 1, .4), (0, 4.2, .4), .5, STEEL, 'metal', solid=True)
    p.group('Dish')
    for k, r in enumerate((3.9, 3.1, 2)):
        p.pipe((0, 4.75 + k * -.12, .28 + k * .12), (0, 4.9 + k * -.12, .1 + k * .12), r, CREAM if k == 0 else shade(CREAM, .9 - k * .06), 'metal')
    p.pipe((0, 4.8, .2), (0, 6, -1.1), .16, SDARK, 'metal')
    p.ball((.5, .5, .5), (0, 6.05, -1.15), RED, 'neon')
    for s in (-1, 1):
        p.pipe((s * 1.4, 5, .1), (0, 6, -1.1), .1, SDARK, 'metal')


@prop
def Drill(p):  # a tower that digs amber (group Bit turns)
    for s in (-1, 1):
        for t in (-1, 1):
            p.bar((s * 2.3, 0, t * 1.7), (s * .7, 7.6, t * .6), .4, GOLD, 'metal')
        p.bar((s * 1.75, 2.6, -1.3), (s * 1.75, 2.6, 1.3), .28, shade(GOLD, .8), 'metal')
        p.bar((-1.75, 2.6, s * 1.3), (1.75, 2.6, s * 1.3), .28, shade(GOLD, .8), 'metal')
        p.bar((-1.15, 5.4, s * .9), (1.15, 5.4, s * .9), .24, shade(GOLD, .8), 'metal')
    p.box(-2.6, 0, -2, 2.6, .5, 2, SDARK, 'plate')
    p.box(-.9, 7.2, -.8, .9, 8.2, .8, RED, 'metal', solid=False)
    p.box(-.8, 4, -.8, .8, 5.4, .8, RED, 'metal', solid=True)
    p.pipe((.9, 4.7, 0), (1.5, 4.7, 0), .8, SDARK, 'metal')
    p.pipe((0, 5.4, 0), (0, 7.2, 0), .4, STEEL, 'metal')
    p.group('Bit')
    p.pipe((0, 4, 0), (0, 1.2, 0), .4, STEEL, 'metal')
    for k in range(4):
        p.at((1.5 - k * .28, .3, .5), (0, 3.4 - k * .65, 0), STEEL, 'metal', rot=(.35, k * .9, 0))
    p.group(None)
    for x, z, s in ((-1.6, -1.2, 1), (1.5, 1.2, .8), (1.7, -1.1, .6)):
        p.at((s * .9, s * 1.3, s * .9), (x, .5 + s * .5, z), AMBERD, 'neon', rot=(.3, x, .2))
        p.at((s * .5, s * .8, s * .5), (x + .4, .5 + s * .4, z + .2), AMBER, 'neon', rot=(-.3, x, -.4))


@prop
def Time(p):  # a ring of stone with the night in it (group Ring turns)
    p.pipe((0, 0, 0), (0, .4, 0), 5.4, '3E3566', 'stone')
    p.pipe((0, .4, 0), (0, .8, 0), 4.4, '54489A', 'stone', solid=True)
    for s in (-1, 1):
        p.box(s * 2.4 - .5, .4, -.6, s * 2.4 + .5, 3.2, .6, '4A4080', 'stone')
        p.spike((s * 2.4, 3.2, 0), (s * 2.9, 5, 0), .8, BONE, mat='smooth', n=3)
    p.pipe((0, 4, -.08), (0, 4, .08), 3.6, '2A1E58', 'glass', t=.25)
    p.group('Ring')
    for k in range(12):
        a = k / 12 * math.tau
        p.at((1.15, .6, .7), (math.cos(a) * 2, 4 + math.sin(a) * 2, 0), '8A5CE0' if k % 3 else 'E0B8FF', 'neon' if k % 3 == 0 else 'stone', rot=(0, 0, a + math.pi / 2))
    p.group(None)
    p.pipe((0, 4, -.1), (0, 5.3, -.1), .2, CREAM, 'neon')
    p.pipe((0, 4, -.1), (.8, 3.6, -.1), .2, CREAM, 'neon')
    p.ball((.44, .44, .3), (0, 4, -.1), GOLD, 'metal')


# THE THREE BIG THINGS -----------------------------------------------------------------------------------------------------

@prop
def FirePit(p):  # the ring round the camp fire (radius 2.7): boulders, bones and two forked sticks with a spit
    for k in range(11):
        a = k / 11 * math.tau
        s = 1.25 + (k * 7 % 3) * .2
        p.ball((s * 1.25, s, s * 1.1), (math.cos(a) * 2.75, s * .24, math.sin(a) * 2.75), STONE if k % 2 else STONED, 'stone', rot=(.1, -a, .1))
        if k % 3 == 1:
            p.ball((s * .9, s * .4, s * .8), (math.cos(a) * 2.8, s * .66, math.sin(a) * 2.8), MOSS, 'grass')
    for k in range(3):  # little skulls that look out
        a = k / 3 * math.tau + .55
        c, s = math.cos(a), math.sin(a)
        p.ball((.8, .66, .8), (c * 3.5, .4, s * 3.5), BONE, rot=(0, -a, 0))
        p.ball((.8, .44, .5), (c * 3.95, .28, s * 3.95), BONE, rot=(0, -a, 0))
        for t in (-1, 1):
            p.ball((.2, .24, .2), (c * 3.8 - s * t * .2, .52, s * 3.8 + c * t * .2), INK)
    for s in (-1, 1):
        p.pipe((s * 3.9, 0, 0), (s * 3.7, 4.2, 0), .4, DARK, 'wood')
        p.pipe((s * 3.7, 4.1, 0), (s * 3.7, 4.9, .45), .28, DARK, 'wood')
        p.pipe((s * 3.7, 4.1, 0), (s * 3.7, 4.9, -.45), .28, DARK, 'wood')
        p.ball((1.2, .7, 1.2), (s * 3.95, .15, 0), STONED, 'stone')
        rope(p, (s * 3.72, 3.8, 0), (s * 3.7, 4.2, 0), .52)


@prop
def Bench(p):  # the workbench. Groups L2, L3, L4 appear with its level (tools, a grindstone, a lamp and amber power)
    p.box(-3.4, 2.35, -1.4, 3.4, 2.85, 1.4, LIGHT, 'planks')
    p.box(-3.5, 2.2, -1.5, 3.5, 2.5, -1.3, DARK, 'wood', solid=False)
    for s in (-1, 1):
        for z in (-1, 1):
            p.pipe((s * 2.9, 0, z * 1.05), (s * 2.9, 2.4, z), .62, BARK, 'wood', solid=True)
        p.bar((s * 2.9, .4, -1), (s * 2.9, 2, 1), .26, WOOD, 'wood')
    p.box(-2.9, .5, -1, 2.9, .72, 1, WOOD, 'planks', solid=False)
    p.box(-2.5, .72, -.4, -1, 1.7, .8, '8C6B42', 'planks', solid=False)
    p.pipe((-.1, .72, .2), (-.1, 1.8, .2), 1.1, RUST, 'rust')
    # the board counts the bolts (Board)
    p.box(-1.6, .95, -1.56, 1.6, 2.15, -1.36, '2B322E', 'stone', solid=False, name='Board')
    for x in (-1.7, 1.7):
        p.box(x - .1, .85, -1.6, x + .1, 2.25, -1.32, DARK, 'wood', solid=False)
    # an anvil, a hammer, a vise
    p.box(1.5, 2.85, -.4, 2.5, 3.1, .4, INK, 'metal', solid=False)
    p.box(1.7, 3.1, -.25, 2.3, 3.45, .25, INK, 'metal', solid=False)
    p.box(1.2, 3.45, -.4, 2.7, 3.85, .4, SDARK, 'metal', solid=False)
    p.spike((1.3, 3.65, 0), (.4, 3.7, 0), .5, SDARK, mat='metal', n=2)
    p.pipe((-.2, 2.98, -.7), (1, 2.98, -.2), .2, WOOD, 'wood')
    p.at((.4, .4, .9), (-.35, 3, -.76), STEEL, 'metal', rot=(0, -.4, 0))
    p.box(-3, 2.85, -1.2, -2.1, 3.3, -.4, RED, 'metal', solid=False)
    p.pipe((-2.55, 3.1, -1.9), (-2.55, 3.1, -1.2), .2, STEEL, 'metal')
    # the back wall with a roof out of hides
    for k in range(3):
        p.box(-3.3, 2.85 + k * 1.05, 1.1, 3.3, 3.84 + k * 1.05, 1.32, WOOD if k % 2 else shade(WOOD, .88), 'planks', solid=False)
    for s in (-1, 1):
        p.pipe((s * 3.3, 0, 1.3), (s * 3.3, 7.3, 1.3), .5, DARK, 'wood')
        p.pipe((s * 3.3, 7.1, 1.4), (s * 3.3, 6.3, -1.4), .3, DARK, 'wood')
    p.at((7.4, .16, 3.2), (0, 6.95, 0), 'A5532F', 'cloth', rot=(-.29, 0, 0))
    for k in range(4):
        p.at((1, .5, .1), (-2.7 + k * 1.8, 6.15, -1.55), 'D9A53A' if k % 2 else 'A5532F', 'cloth')
    # tools on the wall
    p.at((1.8, .55, .08), (-1.8, 5.2, 1), 'B9C0CA', 'metal', rot=(0, 0, .15))
    p.at((.5, .7, .2), (-2.8, 5.05, .98), RED, 'wood', rot=(0, 0, .15))
    p.pipe((.2, 4, .98), (.2, 5.4, .98), .18, WOOD, 'wood')
    p.pipe((-.25, 5.45, .94), (.65, 5.45, .94), .4, SDARK, 'metal')
    p.at((.22, 1.6, .1), (1.3, 4.8, 1), STEEL, 'metal', rot=(0, 0, -.12))
    p.at((.55, .4, .12), (1.4, 5.65, 1), STEEL, 'metal', rot=(0, 0, -.12))
    p.group('L2')  # a grindstone beside it, a tool box
    for s in (-1, 1):
        p.bar((4.6 + s * .45, 0, -.8), (4.6 + s * .3, 2.3, 0), .26, DARK, 'wood')
        p.bar((4.6 + s * .45, 0, .8), (4.6 + s * .3, 2.3, 0), .26, DARK, 'wood')
    p.pipe((4.35, 2.2, 0), (4.85, 2.2, 0), 2.2, STONE, 'stone')
    p.pipe((4, 2.2, 0), (5.3, 2.2, 0), .24, SDARK, 'metal')
    p.box(-1.7, 2.85, -.1, -.3, 3.5, .7, '3A6C86', 'metal', solid=False)
    p.pipe((-1.4, 3.75, .3), (-.6, 3.75, .3), .16, SDARK, 'metal')
    p.group('L3')  # gears and pipes on the wall, a lamp
    for x, y, d in ((2.5, 5.6, 1.5), (2.9, 4.5, 1)):
        p.pipe((x, y, .85), (x, y, 1.1), d, 'B07A3A', 'metal')
        for k in range(4):
            p.at((d * 1.24, .26, .2), (x, y, .97), 'B07A3A', 'metal', rot=(0, 0, k * math.pi / 4))
    p.pipe((-3.6, .4, .8), (-3.6, 5.8, .8), .4, RUST, 'rust')
    p.pipe((0, 6.7, -.6), (0, 6.1, -.6), .08, INK, 'metal')
    p.pipe((0, 6.1, -.6), (0, 5.8, -.6), 1, SDARK, 'metal')
    p.ball((.5, .5, .5), (0, 5.7, -.6), AMBERT, 'neon')
    p.group('L4')  # an amber engine
    p.pipe((-4.6, 0, 0), (-4.6, .5, 0), 2, SDARK, 'metal')
    p.pipe((-4.6, .5, 0), (-4.6, 3, 0), 1.6, AMBER, 'glass', t=.35)
    p.at((.8, 1.8, .8), (-4.6, 1.7, 0), AMBERD, 'neon', rot=(.1, .6, .1))
    p.pipe((-4.6, 3, 0), (-4.6, 3.6, 0), 2, SDARK, 'metal')
    p.pipe((-4.6, 3.3, 0), (-3.4, 3.3, .8), .34, RUST, 'rust')
    p.pipe((-3.3, 6.9, 1.3), (-3.3, 8.3, 1.3), .5, SDARK, 'metal')
    p.ball((.8, .8, .8), (-3.3, 8.5, 1.3), AMBER, 'neon')


@prop
def Muncher(p):  # the scrap machine: a hungry iron dino head. Things go in at the open top (y 7), bolts come out at the front
    body, dark = '4E7A5E', '37584A'
    p.box(-3.5, 0, -2.7, 3.5, .7, 2.7, STONED, 'concrete')
    p.box(-2.7, .7, -1.9, 2.7, 4.3, 1.9, body, 'metal')
    for s in (-1, 1):
        for t in (-1, 1):
            p.box(s * 2.75 - .28, .7, t * 1.95 - .28, s * 2.75 + .28, 4.9, t * 1.95 + .28, dark, 'metal', solid=False)
    p.box(-2.95, 4.1, -2.15, 2.95, 4.6, 2.15, dark, 'metal', solid=False)
    # the jaws round the funnel, with teeth
    for s in (-1, 1):
        p.at((7, 2.3, .34), (0, 5.8, s * 2.5), body, 'metal', rot=(-s * -.42, 0, 0), solid=True)
        p.at((.34, 2.3, 5.3), (s * 3.05, 5.8, 0), dark, 'metal', rot=(0, 0, -s * .42), solid=True)
        p.pipe((-3.7, 6.9, s * 3), (3.7, 6.9, s * 3), .44, dark, 'metal')
        p.pipe((s * 3.6, 6.9, -3), (s * 3.6, 6.9, 3), .44, dark, 'metal')
    for k in range(6):
        for s in (-1, 1):
            p.spike((-3 + k * 1.2, 6.9, s * 3), (-3 + k * 1.2, 7.9, s * 2.7), .5, BONE, mat='smooth', n=2)
    # eyes over the chute, brows, nostrils, a rusty horn
    for s in (-1, 1):
        p.ball((1.2, 1.2, .8), (s * 1.6, 3.9, -2), CREAM)
        p.ball((.5, .8, .4), (s * 1.5, 3.85, -2.32), INK)
        p.at((1.6, .5, .6), (s * 1.6, 4.5, -2.25), dark, 'metal', rot=(0, 0, s * .3))
        p.spike((s * 2.9, 6, -2.4), (s * 4.2, 7.4, -3.2), .8, BONED, BONE, mat='smooth', n=3)
        for k in range(3):
            p.at((.4, .5, .1), (s * (1 + k * .55), 1, -1.95), GOLD if k % 2 == 0 else INK, 'smooth', rot=(0, 0, .4))
    # the mouth where the bolts come out, a crate for them
    p.at((2.7, 1.3, .2), (0, 2.4, -1.95), INK, 'smooth')
    for k in range(4):
        p.at((.4, .46, .24), (-.95 + k * .63, 2.95, -2.05), BONE, 'smooth')
    p.at((2.4, .2, 2), (0, 2, -2.8), RED, 'smooth', rot=(-.5, 0, 0), solid=True)
    p.box(-1.9, .7, -4.7, 1.9, .9, -2.8, DARK, 'planks')
    for z in (-4.7, -2.9):
        p.box(-1.9, .7, z - .1, 1.9, 1.6, z + .1, WOOD, 'planks')
    for x in (-1.9, 1.9):
        p.box(x - .1, .7, -4.7, x + .1, 1.6, -2.8, WOOD, 'planks')
    for x, y, z, r in ((-.9, 1.2, -3.8, .2), (.7, 1.2, -3.5, .9), (0, 1.5, -4.1, .5), (1.1, 1.3, -4.2, 1.4)):
        p.pipe((x, y - .13, z), (x + .1, y + .13, z), 1, 'C09A5A', 'metal')
        p.at((1.25, .22, .26), (x, y, z), 'A8844A', 'metal', rot=(0, r, .1))
    # a boiler and a chimney behind, a fly wheel at the side
    p.pipe((-3.2, 1.6, -1.3), (-3.2, 1.6, 1.3), 1.7, RUST, 'rust')
    p.pipe((-3.4, 2, 1.7), (-3.4, 8.4, 1.7), .7, RUST, 'rust')
    p.pipe((-3.4, 8.4, 1.7), (-3.4, 8.8, 1.7), 1.1, SDARK, 'metal')
    p.pipe((2.9, 2.6, .2), (3.4, 2.6, .2), 3, SDARK, 'metal')
    p.pipe((2.86, 2.6, .2), (3.44, 2.6, .2), 2.3, RED, 'metal')
    for k in range(3):
        p.at((.7, 2.6, .3), (3.15, 2.6, .2), STEEL, 'metal', rot=(k * math.pi / 3, 0, 0))
    # the two rollers with teeth (Roller1, Roller2: the client turns them round their Axle)
    for i, z in enumerate((-.9, .9)):
        p.group(f'Roller{i + 1}')
        p.pipe((-2.5, 5, z), (2.5, 5, z), 1.1, STEEL, 'metal', name='Axle')
        for k in range(4):
            p.at((.34, 1.8, .42), (-1.8 + k * 1.2, 5, z), SDARK, 'metal', rot=(k * .7 + i, 0, 0))
            p.at((.34, .42, 1.8), (-1.8 + k * 1.2, 5, z), SDARK, 'metal', rot=(k * .7 + i, 0, 0))


@prop
def Seat(p):  # half a trunk to sit on with a fur over it
    p.pipe((-2.6, .75, 0), (2.6, .75, 0), 1.7, BARK, 'wood', solid=True)
    for s in (-1, 1):
        p.pipe((s * 2.6, .75, 0), (s * 2.66, .75, 0), 1.4, LIGHT, 'wood')
        p.pipe((s * 2.66, .75, 0), (s * 2.7, .75, 0), .8, WOOD, 'wood')
        p.pipe((s * 1.7, .1, -.9), (s * 1.7, .1, .9), .7, DARK, 'wood')
    p.at((2, .2, 1.5), (-.2, 1.6, 0), 'A5532F', 'cloth')
    p.at((2.02, .9, .16), (-.2, 1.15, -.86), 'A5532F', 'cloth', rot=(.16, 0, 0))
    p.at((2.06, .2, .2), (-.2, .74, -.96), GOLD, 'cloth')
    p.ball((1.2, .4, .8), (1.5, 1.55, .1), MOSS, 'grass')


# THINGS YOU THROW DOWN FROM YOUR BAR (v181: they were plain blocks before) ----------------------------------------------

@prop
def Snare(p):  # a loop of thick rope between bent sticks, leaves over it
    for k in range(14):
        a, b = k / 14 * math.tau, (k + 1) / 14 * math.tau
        p.pipe((math.cos(a) * 1.75, .22, math.sin(a) * 1.75), (math.cos(b) * 1.75, .22, math.sin(b) * 1.75), .36, ROPE if k % 2 else shade(ROPE, .8), 'cloth')
    for k in range(4):  # pegs with a knot
        a = k / 4 * math.tau + .4
        x, z = math.cos(a), math.sin(a)
        p.pipe((x * 1.9, 0, z * 1.9), (x * 2.25, 1.15, z * 2.25), .36, WOOD, 'wood')
        p.pipe((x * 2.25, 1.15, z * 2.25), (x * 2.29, 1.3, z * 2.29), .28, LIGHT, 'wood')
        p.ball((.6, .5, .6), (x * 1.95, .38, z * 1.95), shade(ROPE, .75), 'cloth')
    p.pipe((-2.6, 0, .4), (-2.3, 2.4, .3), .4, BARK, 'wood')  # the bent stick that pulls it tight
    p.pipe((-2.3, 2.4, .3), (-1.4, 3.3, .1), .32, BARK, 'wood')
    rope(p, (-1.4, 3.3, .1), (-1.35, .3, 0), .16)
    p.ball((.5, .4, .5), (-1.4, 3.25, .1), ROPE, 'cloth')
    for k in range(7):  # leaves that hide it
        a = k * 2.4
        r = .35 + k * .17
        p.at((1.1, .1, .5), (math.cos(a) * r, .12 + k * .02, math.sin(a) * r), MOSS if k % 2 else '7FA84E', 'grass', rot=(0, a, .1))


@prop
def MeatBait(p):  # a big piece of meat on a bone, on a leaf
    for k in range(5):
        a = k / 5 * math.tau
        p.at((1.5, .1, .7), (math.cos(a) * .75, .08, math.sin(a) * .75), MOSS if k % 2 else '7FA84E', 'grass', rot=(0, -a, 0))
    p.ball((1.9, 1.3, 1.4), (-.15, .75, 0), 'B23A34')
    p.ball((1.3, 1, 1.1), (.55, .72, 0), 'C9524A')
    p.ball((.9, .5, 1), (-.4, 1.18, 0), 'E8B9A0')
    p.pipe((.8, .75, 0), (1.95, 1, 0), .32, BONE, 'smooth')
    for s in (-1, 1):
        p.ball((.46, .46, .46), (2.02, 1.02 + s * .08, s * .18), BONE)
    p.pipe((-1.05, .75, 0), (-1.35, .7, 0), .4, BONED, 'smooth')


@prop
def FernBundle(p):  # a bunch of fern tied with rope, berries in it
    for k in range(9):
        a = k / 9 * math.tau
        x, z = math.cos(a), math.sin(a)
        c = ('5E9A3E', '7CB84A', '4B8236')[k % 3]
        p.pipe((x * .15, .1, z * .15), (x * .55, 1.1, z * .55), .3, c, 'grass')
        p.pipe((x * .55, 1.1, z * .55), (x * 1.25, 1.7, z * 1.25), .42, c, 'grass')
        p.pipe((x * 1.25, 1.7, z * 1.25), (x * 1.75, 1.45, z * 1.75), .28, shade(c, 1.15), 'grass')
    p.pipe((0, .5, 0), (0, .85, 0), 1, ROPE, 'cloth')
    p.ball((.7, .7, .7), (0, 1.5, 0), '5E9A3E', 'grass')
    for k in range(5):
        a = k * 1.3
        p.ball((.36, .36, .36), (math.cos(a) * .7, 1.62 + k % 2 * .2, math.sin(a) * .7), 'D8453C')


@prop
def DinoLure(p):  # a horn on a little stand that calls them
    for k in range(3):
        a = k / 3 * math.tau
        p.pipe((math.cos(a) * .9, 0, math.sin(a) * .9), (0, 1.5, 0), .24, BARK, 'wood')
    p.pipe((0, 1.3, 0), (0, 1.6, 0), .5, ROPE, 'cloth')
    pts = [(.95, 1.55, .5), (.45, 1.6, .2), (-.1, 1.85, -.15), (-.55, 2.3, -.5), (-.75, 2.85, -.75)]
    for k in range(4):
        p.pipe(pts[k], pts[k + 1], .32 + k * .2, shade(BONE, .8 + k * .07), 'smooth')
    p.pipe(pts[4], (-.79, 2.95, -.79), 1.15, GOLD, 'metal')
    p.pipe((-.79, 2.95, -.79), (-.8, 2.98, -.8), .8, INK, 'smooth')


if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else ['all']
    mode, names = argv[0], argv[1:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pick = [p for p in PROPS if not names or p.name in names]
    if mode in ('all', 'export') and not (mode == 'all' and names):
        export(PROPS, os.path.join(HERE, '..', '..', 'src', 'shared', 'Modules', 'PropData.luau'))
    if mode == 'dump':  # (v181: for tools/voxel)
        import json
        json.dump({p.name: [dict(sh=b['sh'], s=list(b['s']), p=list(b['p']), r=[x for row in b['r'] for x in row], c='%02X%02X%02X' % tuple(b['c']), m=b['m'],
                                 solid=bool(b['solid']), n=b['n'] or '', g=b['g'] or '', t=b['t']) for b in p.bits] for p in PROPS}, open(os.path.join(HERE, '..', 'voxel', 'out', 'props.json'), 'w'))
        print('DUMP_OK')
    if mode in ('all', 'render'):
        shots(pick, os.path.join(HERE, 'out'))
