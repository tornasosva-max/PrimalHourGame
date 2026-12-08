"""Blocky dinos for the restyle. Run in Blender after voxel_kit.py:
    exec(open(r"<repo>/PrimalHour/tools/blender/voxel_kit.py").read())
    exec(open(r"<repo>/PrimalHour/tools/blender/dino_kit.py").read())
    objs, rig = build_parasaurolophus()

Every dino is authored in ROOT space (Roblox axes, studs): origin = the invisible Root at the body
centre, forward = -Z, ground at y = -HipHeight, at the species' Config.Dinos Size.
Pieces are separate meshes so the procedural animator (DinoClient) keeps working; each one is
named <Species>_<Piece>. The rig JSON lists, per piece: parent piece, joint (Motor6D name + pivot)
or weld, and the weak-point Zone. Motor names match DinoBuilder: Neck, Head, Jaw, Tail1..3,
LegL/LegR, ArmL/ArmR (+ LegFL.. for quadrupeds, WingL/WingR for flyers).
"""
import json


def mirror_x(shape, name):
    """Copy of a shape mirrored left/right (for the right leg/arm)."""
    m = Shape(name)
    for b in shape.boxes:
        c = b.c.copy()
        c.x = -c.x
        nb = Box(c, (b.h.x * 2, b.h.y * 2, b.h.z * 2), b.col, None, b.studs)
        m.boxes.append(nb)
    return m


def eye(s, side, x_face, y0, y1, z0, z1, white, black):
    """Big friendly eye on the side of the head: white, pupil toward the front, shine dot."""
    o = 0.15 * side
    if side > 0:
        s.box(x_face, y0, z0, x_face + o, y1, z1, white, studs=False)
        s.box(x_face + o, y0 + 0.1, z0 + 0.25, x_face + o + 0.1, y1 - 0.2, z0 + 0.75, black, studs=False)
        s.box(x_face + o + 0.1, y1 - 0.5, z0 + 0.3, x_face + o + 0.15, y1 - 0.3, z0 + 0.5, white, studs=False)
    else:
        s.box(x_face + o, y0, z0, x_face, y1, z1, white, studs=False)
        s.box(x_face + o - 0.1, y0 + 0.1, z0 + 0.25, x_face + o, y1 - 0.2, z0 + 0.75, black, studs=False)
        s.box(x_face + o - 0.15, y1 - 0.5, z0 + 0.3, x_face + o - 0.1, y1 - 0.3, z0 + 0.5, white, studs=False)


def build_parasaurolophus():
    SP = "Parasaurolophus"
    # v2: warm sandy body so it stands out from the green forest (v1 green blended in)
    P = rgb(206, 158, 94)      # body
    P2 = rgb(188, 140, 82)     # legs, a shade darker
    D = rgb(150, 102, 62)      # back stripes / ridges
    C = rgb(242, 228, 186)     # belly cream
    C2 = rgb(226, 206, 160)    # bill
    A = rgb(212, 80, 54)       # crest red-orange
    A2 = rgb(246, 194, 88)     # crest stripe
    W, K = rgb(250, 250, 246), rgb(28, 26, 30)
    CLAW = rgb(236, 228, 206)

    pieces = {}

    body = Shape(f"{SP}_Body")
    body.box(-2, -2, -4, 2, 2, 4, P)
    body.box(-1.5, 2, -3.5, 1.5, 3, 3.5, D)               # back ridge (studded)
    body.box(-1, 3, -2.5, 1, 3.5, 2.5, D)
    body.box(-2.5, -1.5, -3, -2, 1.5, 3, P)               # rounded flanks
    body.box(2, -1.5, -3, 2.5, 1.5, 3, P)
    body.box(-1.5, -1.5, -5, 1.5, 2.2, -4, P)             # chest
    body.box(-1.75, -1.5, 4, 1.75, 2.5, 5, P)             # hips
    for (x, y, z) in ((2.5, 0.6, -2.2), (2.5, -0.4, 0.4), (2.5, 0.8, 1.8), (-2.5, 0.4, -1.4), (-2.5, -0.5, 1.2), (-2.5, 0.9, 2.4)):
        sgn = 1 if x > 0 else -1
        body.box(min(x, x + 0.1 * sgn), y, z - 0.5, max(x, x + 0.1 * sgn), y + 0.7, z + 0.5, D, studs=False)  # spots
    pieces["Body"] = body

    belly = Shape(f"{SP}_Belly")
    belly.box(-1.9, -2.6, -3.6, 1.9, -2.0, 3.4, C, studs=False)
    belly.box(-1.2, -3.0, -2.6, 1.2, -2.6, 2.4, C, studs=False)
    pieces["Belly"] = belly

    neck = Shape(f"{SP}_NeckPart")
    neck.box(-1.3, 0.6, -6.2, 1.3, 3.6, -3.8, P)
    neck.box(-1.15, 3.6, -7.2, 1.15, 5.8, -5.0, P)
    neck.box(-0.5, 3.6, -4.8, 0.5, 4.0, -3.8, D)
    neck.box(-0.5, 5.8, -6.6, 0.5, 6.1, -5.6, D)
    neck.box(-1.0, 0.8, -6.35, 1.0, 3.4, -6.2, C, studs=False)    # throat
    neck.box(-0.9, 3.8, -7.35, 0.9, 5.6, -7.2, C, studs=False)
    pieces["NeckPart"] = neck

    # v2: head ~20% bigger with bigger eyes (younger audience), crest rooted on top of the head
    skull = Shape(f"{SP}_Skull")
    skull.box(-1.6, 5.6, -9.8, 1.6, 8.6, -6.2, P)
    skull.box(-1.0, 8.6, -9.2, 1.0, 9.0, -7.2, D)
    skull.box(-1.8, 5.8, -9.0, 1.8, 7.0, -7.0, P)               # cheeks
    skull.box(-1.25, 6.0, -12.6, 1.25, 7.4, -9.8, C2)           # duck bill
    skull.box(-1.0, 5.9, -13.1, 1.0, 7.1, -12.6, C2)
    skull.box(-0.8, 7.4, -12.2, -0.35, 7.5, -11.6, shade(C2, 0.45), studs=False)  # nostrils
    skull.box(0.35, 7.4, -12.2, 0.8, 7.5, -11.6, shade(C2, 0.45), studs=False)
    for side in (1, -1):
        eye(skull, side, 1.6 * side, 6.95, 8.35, -9.1, -7.5, W, K)
        skull.box(min(1.5 * side, 1.78 * side), 8.35, -9.2, max(1.5 * side, 1.78 * side), 8.6, -7.4, D, studs=False)  # brow
    pieces["Skull"] = skull

    crest = Shape(f"{SP}_Crest")
    crest.box(-0.7, 8.4, -8.6, 0.7, 9.6, -6.4, A)               # root, sunk into the top of the head
    crest.box(-0.65, 9.2, -6.8, 0.65, 10.3, -4.8, A)
    crest.box(-0.6, 9.8, -5.0, 0.6, 10.8, -3.4, A2)
    crest.box(-0.55, 10.3, -3.6, 0.55, 11.1, -2.6, A)
    crest.box(-0.72, 8.9, -7.4, 0.72, 9.65, -7.0, A2, studs=False)    # stripes
    crest.box(-0.67, 9.6, -5.9, 0.67, 10.35, -5.5, A2, studs=False)
    pieces["Crest"] = crest

    jaw = Shape(f"{SP}_Jaw")
    jaw.box(-1.05, 5.1, -12.8, 1.05, 6.0, -9.4, C2)
    jaw.box(-1.25, 5.2, -9.4, 1.25, 5.9, -7.6, C)
    jaw.box(-0.95, 6.0, -12.6, 0.95, 6.05, -9.6, shade(C2, 0.6), studs=False)  # inside of the mouth line
    pieces["Jaw"] = jaw

    t1 = Shape(f"{SP}_Tail1")
    t1.box(-1.5, -0.8, 4.4, 1.5, 2.2, 8.6, P)
    t1.box(-1.0, 2.2, 4.5, 1.0, 2.6, 8.5, D)
    t1.box(-1.55, 0.8, 6.0, 1.55, 2.25, 6.6, D, studs=False)          # band
    t1.box(-1.2, -1.0, 4.6, 1.2, -0.8, 8.0, C, studs=False)          # pale underside
    pieces["Tail1"] = t1
    t2 = Shape(f"{SP}_Tail2")
    t2.box(-1.15, -0.4, 8.4, 1.15, 1.8, 12.6, P)
    t2.box(-0.5, 1.8, 8.5, 0.5, 2.1, 12.5, D)
    t2.box(-1.2, 0.6, 10.2, 1.2, 1.85, 10.8, D, studs=False)
    pieces["Tail2"] = t2
    t3 = Shape(f"{SP}_Tail3")
    t3.box(-0.8, -0.2, 12.4, 0.8, 1.2, 16.4, P)
    t3.box(-0.5, 1.2, 12.5, 0.5, 1.4, 16.5, D)
    t3.box(-0.5, 0.1, 16.4, 0.5, 0.9, 17.8, D)
    t3.box(-0.85, 0.5, 14.0, 0.85, 1.25, 14.6, D, studs=False)
    pieces["Tail3"] = t3

    leg = Shape(f"{SP}_LegL")
    leg.box(-3.2, -4.6, 0.2, -0.9, -0.2, 3.4, P)                     # thigh
    leg.box(-2.8, -7.0, 1.6, -1.4, -4.2, 3.2, P2)                    # shin
    leg.box(-2.75, -7.4, 0.8, -1.45, -6.6, 2.4, P2)                  # ankle
    leg.box(-3.0, -8.0, -0.6, -1.2, -7.2, 2.2, P2)                   # foot
    for k, (x0, x1) in enumerate(((-3.0, -2.45), (-2.4, -1.8), (-1.75, -1.2))):
        leg.box(x0, -8.0, -1.3, x1, -7.5, -0.6, P2, studs=False)       # toes
        leg.box(x0 + 0.1, -8.0, -1.55, x1 - 0.1, -7.7, -1.3, CLAW, studs=False)
    pieces["LegL"] = leg
    pieces["LegR"] = mirror_x(leg, f"{SP}_LegR")

    arm = Shape(f"{SP}_ArmL")
    arm.box(-2.8, -2.6, -3.9, -2.0, -0.4, -3.0, P)
    arm.box(-2.75, -3.6, -4.7, -2.05, -2.4, -3.7, P)
    arm.box(-2.85, -4.0, -5.2, -1.95, -3.5, -4.4, P2)
    for x in (-2.75, -2.45, -2.15):
        arm.box(x, -4.2, -5.4, x + 0.2, -3.9, -5.2, CLAW, studs=False)
    pieces["ArmL"] = arm
    pieces["ArmR"] = mirror_x(arm, f"{SP}_ArmR")

    # rig: piece -> parent, joint (Motor6D name or None = weld) at a pivot, weak-point zone
    rig = {
        "Species": SP, "Form": "Biped", "Size": 9, "HipHeight": 8.0,
        "Pieces": {
            "Body": {"Parent": "Pelvis", "Motor": None, "Zone": "Body"},
            "Belly": {"Parent": "Body", "Motor": None, "Zone": "Belly"},
            "NeckPart": {"Parent": "Pelvis", "Motor": "Neck", "Pivot": [0, 1.6, -4.6], "Zone": "Body"},
            "Skull": {"Parent": "NeckPart", "Motor": "Head", "Pivot": [0, 5.8, -6.6], "Zone": "Head"},
            "Crest": {"Parent": "Skull", "Motor": None, "Zone": "Crest"},
            "Jaw": {"Parent": "Skull", "Motor": "Jaw", "Pivot": [0, 5.9, -7.6], "Zone": "Head"},
            "Tail1": {"Parent": "Pelvis", "Motor": "Tail1", "Pivot": [0, 1.0, 4.6], "Zone": "Tail"},
            "Tail2": {"Parent": "Tail1", "Motor": "Tail2", "Pivot": [0, 0.7, 8.6], "Zone": "Tail"},
            "Tail3": {"Parent": "Tail2", "Motor": "Tail3", "Pivot": [0, 0.4, 12.6], "Zone": "Tail"},
            "LegL": {"Parent": "Pelvis", "Motor": "LegL", "Pivot": [-2.0, -1.0, 1.6], "Zone": "Body"},
            "LegR": {"Parent": "Pelvis", "Motor": "LegR", "Pivot": [2.0, -1.0, 1.6], "Zone": "Body"},
            "ArmL": {"Parent": "Pelvis", "Motor": "ArmL", "Pivot": [-2.3, -0.7, -3.4], "Zone": "Body"},
            "ArmR": {"Parent": "Pelvis", "Motor": "ArmR", "Pivot": [2.3, -0.7, -3.4], "Zone": "Body"},
        },
    }
    col = get_collection(f"PH_Dino_{SP}")
    objs, tris = [], {}
    for key, sh in pieces.items():
        obj, t = build_object(sh, col)
        obj.location.x = -60      # park it beside the prop kit in Blender
        objs.append(obj)
        tris[key] = t
    rig["Tris"] = tris
    return objs, rig


def export_dino(objs, rig, base_dir):
    sp = rig["Species"]
    glb = export_glb(objs, f"{base_dir}/dino_{sp}.glb")
    man = kit_manifest(objs, f"{base_dir}/dino_{sp}_pieces.json")
    rig["Centres"] = {k.split("_", 1)[1]: v["centre"] for k, v in man.items()}
    rig["Sizes"] = {k.split("_", 1)[1]: v["size"] for k, v in man.items()}
    with open(f"{base_dir}/dino_{sp}_rig.json", "w") as f:
        json.dump(rig, f, indent=1)
    return glb
