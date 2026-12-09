# One-off: turns the skill's tyrant_rex_brick.py (copied here) into the Ashborn Carnotaurus.
# Every old string must occur exactly once, or nothing is written.
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
F = os.path.join(HERE, 'ashborn_carnotaurus_brick.py')
src = open(F, encoding='utf8').read()

R = []
def r(old, new): R.append((old, new))

# ---- header, paths, id
r("# GLOW: strong   (read by scripts/run_brick.ps1: strong = GLOW_STRONG=1 eye halo)", "# GLOW: subtle   (no strong halo: it tinted the whole head orange)")
r("# Giant Armored Tyrant Rex boss (stud-voxel, brick pipeline). Machinery copied from skill examples/brick/war_rhino_brick.py.",
  "# Ashborn Carnotaurus (PRIMAL HOUR, Magma Fields night mutant, fire charge). Copied from the skill's examples/brick/tyrant_rex_brick.py.")
r("# Reference = concept_sheet.jpg. Crimson 3-tone scaly hide with black tiger stripes, cream belly bands, huge open-jawed head,\n"
  "# bone teeth / brow horns / spine spikes, recessed amber eyes, tiny arms, digitigrade legs with 3 clawed toes, long level tail.",
  "# Charcoal ash hide split by bright lava cracks, pale ash belly, short deep bulldog skull with two thick obsidian bull horns over\n"
  "# the eyes (hot tips), molten glowing throat, amber eyes, tiny stub arms, long legs, low obsidian scutes along the back.")
r("sys.path.insert(0, next(p for p in (os.path.join(HERE, '..', '..', 'scripts'), os.path.expanduser('~/.claude/skills/stud-voxel-creatures/scripts')) if os.path.exists(os.path.join(p, 'brick_rig.py'))))",
  "SKILL = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..', '.claude', 'skills', 'lihfolk-stud-voxel'))\n"
  "sys.path.insert(0, os.path.join(SKILL, 'scripts'))")
r("ID = 'TyrantRex'", "ID = 'AshbornCarnotaurus'")
r("STUD_PNG = os.path.join(HERE, '..', '..', 'assets', 'roblox_square_studs.png')",
  "STUD_PNG = os.path.join(SKILL, 'assets', 'roblox_square_studs.png')")

# ---- palette
r("RL = hx('d8463f'); RM = hx('b52a2c'); RS = hx('8e1f24'); RD = hx('651419')\n"
  "STRIPE = hx('1c1214'); CREAM = hx('ecd9ad'); CREAMS = hx('c7ae7f'); BONE = hx('f4ecd6'); BONES = hx('cdbf9c')\n"
  "MOUTH = hx('9a2a30'); MOUTHD = hx('4a0d12'); BLACK = hx('0b0909'); SCAR = hx('e88b7e'); CREAMD = hx('a8875a')\n"
  "GLOW = {2: hx('ff8a0c'), 3: hx('ffd23a'), 4: hx('fff6dc')}   # amber edge / hot centre / white-hot glint",
  "RL = hx('5c5458'); RM = hx('3e383b'); RS = hx('2c2729'); RD = hx('1e1a1c')                     # charcoal ash hide\n"
  "STRIPE = hx('ff6d1a'); CREAM = hx('a8988c'); CREAMS = hx('857669'); BONE = hx('f1e4c6'); BONES = hx('cab993')\n"
  "MOUTH = hx('7a2224'); MOUTHD = hx('3a0b0e'); BLACK = hx('0b0909'); SCAR = hx('b5360f'); CREAMD = hx('857669')\n"
  "LAVA = hx('ff6d1a'); EMBER = hx('b5360f'); OBS = hx('171315'); HOT = hx('ffa83a')                   # lava cracks / obsidian horns + scutes\n"
  "GLOW = {2: hx('ffe23a'), 3: hx('ff5a12')}   # yellow-hot eyes (stand out from the orange lava) / molten throat")

# ---- thigh slimmer, outline colour
r("TH = (sd_ell((15, 27, -6), (12.5, 16, 14)) < 0)", "TH = (sd_ell((15, 27, -6), (11.5, 16, 13)) < 0)")
r("put(TH & Ej[None] & (AX > 13), hx('651419'), p=THID, l=1.6)", "put(TH & Ej[None] & (AX > 13), RD, p=THID, l=1.6)")

# ---- tiny stub arms
r("AR = chain([(14, 26, -47), (17, 20, -52), (15.5, 19, -58)], [4.2, 3.6, 3.0]) & (kind == 0); ARID = newid()\n"
  "put(AR, RM, p=ARID, l=2, sk=True); put(AR & (Y > 29), RL, p=ARID, l=2, sk=True)\n"
  "for dx in (-1.6, 0, 1.6):\n"
  "    put(chain([(15.5 + dx, 18.5, -60.5), (15.5 + dx, 15.5, -62.5), (15.5 + dx, 14, -62)], [1.6, 1.1, .5]), BONE, st=False)",
  "AR = chain([(14, 27, -46), (16.5, 23.5, -49), (16, 22.5, -52)], [3.2, 2.6, 2.0]) & (kind == 0); ARID = newid()   # Carnotaurus: tiny stubs\n"
  "put(AR, RM, p=ARID, l=2, sk=True); put(AR & (Y > 26.5), RL, p=ARID, l=2, sk=True)\n"
  "for dx in (-1.0, 1.0):\n"
  "    put(chain([(16 + dx, 22, -53.5), (16 + dx, 20.5, -55)], [1.0, .5]), BONE, st=False)")

# ---- head: short, deep bulldog skull
r("UP = np.array([(-77.5, 49.5, 58.5, 7.5), (-75, 48.5, 60.5, 9.8), (-68, 47.0, 64.0, 11.8), (-60, 46.0, 68.0, 13.3), (-53, 45.0, 70.0, 14.2), (-45, 44.5, 67.0, 13.5)])",
  "UP = np.array([(-70.5, 49.5, 60.0, 8.6), (-68.5, 48.5, 63.5, 11.0), (-64, 47.5, 66.5, 12.6), (-58, 46.5, 69.5, 13.8), (-52, 45.5, 71.0, 14.5), (-45, 44.5, 68.0, 14.0)])   # short deep skull")
r("pw = np.interp(Z, [-78, -66], [2.2, 4.0])", "pw = np.interp(Z, [-70, -60], [2.4, 4.0])")
r("(Z > -78) & (Z < -44)", "(Z > -71) & (Z < -44)")
r("LP = np.array([(-72, 22.0, 29.0, 9.8), (-64, 23.5, 32.0, 11.2), (-56, 27.0, 36.5, 12.3), (-50, 31.0, 40.0, 12.8), (-45, 35.0, 44.0, 13.0)])",
  "LP = np.array([(-66, 25.0, 31.5, 10.4), (-60, 26.0, 34.0, 11.8), (-54, 29.0, 37.5, 12.6), (-49, 32.5, 41.0, 12.9), (-45, 35.0, 44.0, 13.0)])")
r("(Z > -72.5) & (Z < -44)", "(Z > -66.5) & (Z < -44)")
r("(Z > -68) & (Z < -54) & (np.abs(Y - (lt + .5)) < .6)", "(Z > -62) & (Z < -50) & (np.abs(Y - (lt + .5)) < .6)")
r("cav = (Y < ub) & (Y > lt - .5) & ~upper & ~lower & (Z > -80) & (Z < -45)\n"
  "put(cav & (Z > -63) & (AX < np.minimum(uw, lw) - 1.5), MOUTHD, st=False)          # dark throat behind the teeth",
  "cav = (Y < ub) & (Y > lt - .5) & ~upper & ~lower & (Z > -72) & (Z < -45)\n"
  "put(cav & (Z > -58) & (AX < np.minimum(uw, lw) - 1.5), MOUTHD, st=False)          # dark throat behind the teeth\n"
  "put(cav & (Z > -58) & (Z < -55) & (AX < np.minimum(uw, lw) - 5.5) & (Y > lt + 2) & (Y < ub - 2), GLOW[3], k=3, st=False)   # molten throat (fire charge), inset in the dark throat's front face")
r("throat = lower & (Z > -60) & (Y < lm + .3 * (Z + 60))", "throat = lower & (Z > -55) & (Y < lm + .3 * (Z + 55))")
r("chin = lower & (Z < -63) & (Y < lt - 1.5) & (AX < lw - 1)", "chin = lower & (Z < -57) & (Y < lt - 1.5) & (AX < lw - 1)")
r("put(box(1.5, 4.5, 55.0, 57.0, -78.5, -75.5), BLACK, st=False)", "put(box(3.5, 5.5, 57.5, 59.0, -71.5, -69.5), BLACK, st=False)   # two small nostrils, wide apart")
r("sc_ = upper & (Z > -69) & (Z < -61) & (Y > 54) & (Y < 61) & (AX > uw - 1.6)\n"
  "tsc = Z + .9 * Y\n"
  "for c_ in (-16.5, -12.5, -8.5):                                                   # 3 claw slashes: pale cut + dark lower lip\n"
  "    put(sc_ & (np.abs(tsc - c_) < .75), SCAR, st=False)\n"
  "    put(sc_ & (tsc - c_ >= .75) & (tsc - c_ < 1.6), MOUTHD, st=False)",
  "# (no claw scars: the lava cracks carry the head)")
r("sb_ = upper & (AX > uw - 2.6) & box(7.0, 30, 58.5, 64.5, -69, -52)", "sb_ = upper & (AX > uw - 2.6) & box(7.0, 30, 59.5, 65.5, -66, -50)")
r("for (za, zb, y) in ((-67, -58, 60), (-67, -55, 61), (-65, -54, 62)):", "for (za, zb, y) in ((-63, -55, 61), (-63, -52, 62), (-61, -51, 63)):")
r("put(box(7.0, 15.5, 64.5, 69.5, -65, -50) & (AX < uw + 1.5), RL, p=BR, l=4, sk=True)\n"
  "for k_ in range(4):                                                                 # curved stepped bone brow plate rising back into the horn\n"
  "    put(box(7.5 + .4 * k_, 15.0 - .6 * k_, 68.5 + k_, 69.5 + k_, -64 + 2.5 * k_, -51 + .5 * k_), BONE if k_ < 3 else BONES, st=False, p=newid(), l=5 + k_)\n"
  "put(box(5.0, 11.5, 63.5, 68.5, -67, -60) & (AX < uw + 1.5), RL, p=BR, l=4, sk=True)\n"
  "put(box(7.0, 15.5, 64.5, 65.5, -65.2, -64) & (kind == 1), RD, st=False)\n"
  "# bone horns: brow horn over each eye + bigger horn at the back of the skull, raked back\n"
  "put(chain([(11, 70, -57), (12, 75, -53), (12.5, 79, -48)], [3.6, 2.4, .7]), BONE, st=False)\n"
  "put(chain([(11, 68, -48), (12.5, 74.5, -43), (13, 79, -35)], [4.8, 3.0, .8]), BONE, st=False)",
  "put(box(7.0, 15.5, 65.5, 70.5, -62, -48) & (AX < uw + 1.5), RL, p=BR, l=4, sk=True)              # heavy brow ridge\n"
  "put(box(5.0, 11.5, 64.5, 69.5, -64, -57) & (AX < uw + 1.5), RL, p=BR, l=4, sk=True)\n"
  "put(box(7.0, 15.5, 65.5, 66.5, -62.2, -61) & (kind == 1), RD, st=False)\n"
  "# Carnotaurus bull horns: thick obsidian cones over the eyes, out to the side and up, hot tips\n"
  "HN = chain([(8.5, 69.0, -55), (17.0, 70.0, -55), (22.5, 73.0, -56.5), (24.0, 76.5, -57.5)], [3.8, 2.9, 2.0, 0.9])   # out, then curving up and a little forward\n"
  "put(HN, OBS, st=False, p=newid(), l=5)\n"
  "put(HN & (AX > 19.0) & (AX <= 21.5), EMBER, st=False)\n"
  "put(HN & (AX > 21.5), HOT, st=False)")
r("for i, zc in enumerate(range(-71, -44, 5)):\n"
  "    b_, t_, w_ = prof(zc, UP); w_ = edge(UP, zc, np.floor(b_) + 1) + .8; L = (6, 7, 6, 6, 5, 4)[i];",
  "for i, zc in enumerate(range(-66, -44, 5)):\n"
  "    b_, t_, w_ = prof(zc, UP); w_ = edge(UP, zc, np.floor(b_) + 1) + .8; L = (6, 6, 6, 5, 4)[i];")
r("for i, zc in enumerate(range(-69, -46, 5)):\n"
  "    b_, t_, w_ = prof(zc, LP); w_ = edge(LP, zc, np.ceil(t_) - 1, False) + .8; L = (5, 5, 5, 4, 4)[i];",
  "for i, zc in enumerate(range(-63, -46, 5)):\n"
  "    b_, t_, w_ = prof(zc, LP); w_ = edge(LP, zc, np.ceil(t_) - 1, False) + .8; L = (5, 5, 4, 4)[i];")
r("p_ = np.interp(zc, [-78, -66], [2.2, 4.0])", "p_ = np.interp(zc, [-70, -60], [2.4, 4.0])")
r("ub0 = prof(-73, UP)[0]; lt0 = prof(-70, LP)[1]", "ub0 = prof(-68, UP)[0]; lt0 = prof(-64, LP)[1]")
r("eu = edge(UP, -73, np.ceil(ub0)); el = edge(LP, -70, np.floor(lt0), False)", "eu = edge(UP, -68, np.ceil(ub0)); el = edge(LP, -64, np.floor(lt0), False)")
r("    tooth(max(2, int(round(eu * f))), -73, int(np.ceil(ub0)), L, True)\n"
  "    tooth(max(2, int(round(el * f))), -70, int(np.floor(lt0)), L - 2, False)",
  "    tooth(max(2, int(round(eu * f))), -68, int(np.ceil(ub0)), L, True)\n"
  "    tooth(max(2, int(round(el * f))), -64, int(np.floor(lt0)), L - 2, False)")

r("put(sb_ & alm, GLOW[2], k=2, st=False)", "put(sb_ & alm, GLOW[2], k=2, st=False)\nput(sb_ & ring & ~alm & (kind == 1), BLACK, st=False)   # dark socket round the eye")

# ---- tiger stripes -> lava crack network (solid bright bricks, symmetric, Voronoi edges on the outer hide)
r("sz = Z + .2 * AX                                                                 # clean chevron bands\n"
  "SZ = list(range(-37, 0, 9)) + list(range(6, 44, 8)) + list(range(50, 104, 7))\n"
  "for k_, z0 in enumerate(SZ):\n"
  "    w_ = 4.0 if z0 < 44 else (3.6 if z0 < 80 else 2.8)\n"
  "    if z0 < -6: yb = np.interp(z0, BL[:, 0], BL[:, 1]) + 3 + (hsh(k_, 5) % 6)\n"
  "    else: yb = prof(z0, TP)[0] + .5 + (hsh(k_, 7) % 3) * (1.5 if z0 < 60 else .6)\n"
  "    m_ = skin & (np.abs(sz - z0) < w_ / 2) & (Y > yb) & ~((Z < -40) & (Y > 60 + HO))           # head top stays clean\n"
  "    col[m_] = STRIPE\n",
  "nb6 = np.ones(n, bool)\n"
  "for ax_ in range(3):\n"
  "    for s_ in (1, -1): nb6 &= np.roll(kind > 0, s_, axis=ax_)\n"
  "surf = skin & (kind == 1) & ~nb6                                                 # outer hide cells only\n"
  "Pc = np.argwhere(surf); Pw = (lo + .5 + Pc).astype(np.float64); Pw[:, 0] = np.abs(Pw[:, 0])   # mirrored: same cracks both sides\n"
  "SP = 12.0; ci = np.floor(Pw / SP).astype(np.int64)\n"
  "b1 = np.full(len(Pw), 1e9); b2 = np.full(len(Pw), 1e9)\n"
  "for ddx in (-1, 0, 1):\n"
  "    for ddy in (-1, 0, 1):\n"
  "        for ddz in (-1, 0, 1):\n"
  "            c_ = ci + np.array((ddx, ddy, ddz))\n"
  "            h_ = ((c_[:, 0] * 73856093) ^ (c_[:, 1] * 19349663) ^ (c_[:, 2] * 83492791)) & 0xffffff\n"
  "            jit = np.stack([(h_ % 97) / 97.0, ((h_ // 97) % 89) / 89.0, ((h_ // 8633) % 83) / 83.0], 1)\n"
  "            dd_ = np.sqrt((((c_ + jit) * SP - Pw) ** 2).sum(1))\n"
  "            b2 = np.minimum(b2, np.maximum(b1, dd_)); b1 = np.minimum(b1, dd_)\n"
  "ce = b2 - b1                                                                     # ~0 on the cell borders = the cracks\n"
  "LAVAM = np.zeros(n, bool); ix = tuple(Pc.T)\n"
  "cc_ = col[ix]; cc_[ce < 1.25] = EMBER; cc_[ce < .6] = LAVA; col[ix] = cc_\n"
  "LAVAM[ix] = ce < 1.25\n")
r("rear &= skin & (Y > 24) & (Z < 26)                                                          # rump, thigh backs, tail steps\n"
  "col[rear] = RM                                                                     # back view: plain hide, then whole-row bands\n"
  "col[rear & (((Y + .025 * AX * AX) % 7) < 2.6)] = STRIPE                          # bands curve around the body\n",
  "")

# ---- spine: low obsidian scutes with ember tips (no tall bone spikes, no head crest)
r("        put(m_, BONE if k < H - 1 else BONES, st=False, p=p_, l=5)", "        put(m_, OBS if k < H - 1 else EMBER, st=False, p=p_, l=5)")
r("for zc in list(range(-50, -2, 6)) + list(range(3, 104, 6)):\n"
  "    if zc < -2: H = int(round(5 + 3 * math.sin(math.pi * (zc + 54) / 56)))\n"
  "    else: H = int(round(7 - 4.5 * (zc - 2) / 100))\n"
  "    a = 2.2 if zc < 20 else 1.1\n"
  "    pyramid(zc, a, 3.0 if zc < 20 else 1.8, max(H, 2))\n"
  "for zc in (-57, -53):                                                              # head crest\n"
  "    pyramid(zc, 1.6, 2.0, 3)",
  "for zc in list(range(-48, -2, 5)) + list(range(3, 100, 6)):                        # low osteoderm scutes (Carnotaurus)\n"
  "    pyramid(zc, 2.0 if zc < 20 else 1.2, 2.2 if zc < 20 else 1.6, 3 if zc < 40 else 2, tz=.4)")

# ---- lava stays bright through seams / lighting
r("# ---------------------------------------------------------------- seams: the lower plate darkens",
  "LAVCOL = col.copy()\n# ---------------------------------------------------------------- seams: the lower plate darkens")
r("col = np.clip(col, 0, 1)\n# voxel-style", "col = np.clip(col, 0, 1)\ncol[LAVAM & (kind == 1)] = LAVCOL[LAVAM & (kind == 1)]                          # lava cracks stay bright\n# voxel-style")
r("PAL = np.array([hx(h) for h in ('de4a42', 'b52a2c', '8e1f24', '651419', '440c10',      # crimson light / main / side / dark / seam\n"
  "                                 '1c1214', '2e1e20',                                  # stripe black / stripe lit\n"
  "                                 'ecd9ad', 'c7ae7f',                                  # cream belly / band\n"
  "                                 'f4ecd6', 'cdbf9c',                                  # bone / bone shade\n"
  "                                 '9a2a30', '4a0d12', '0b0909', 'e88b7e', 'a8875a')])            # mouth / mouth dark / black / scar",
  "PAL = np.array([hx(h) for h in ('5c5458', '3e383b', '2c2729', '1e1a1c', '120f11',      # ash light / main / side / dark / seam\n"
  "                                 'ff6d1a', 'b5360f', 'ffa83a',                        # lava crack / ember rim / hot horn tip\n"
  "                                 'a8988c', '857669',                                  # pale ash belly / band\n"
  "                                 'f1e4c6', 'cab993',                                  # teeth / tooth shade\n"
  "                                 '7a2224', '3a0b0e', '0b0909', '171315')])            # mouth / mouth dark / black / obsidian")
r("body = build('TRex', kind == 1, True)", "body = build('Carno', kind == 1, True)")

# ---- lights: amber eyes + molten throat
r("        L.data.energy = 2200; L.data.color = (1.0, .254, .004)   # = GLOW[2] ff8a0c (linear); L.data.shadow_soft_size = 1.0\n"
  "        L.location = B(18.0 * sx, 85.0, -63.0)",
  "        L.data.energy = 1600; L.data.color = (1.0, .76, .045)   # = GLOW[2] ffe23a (linear)\n"
  "        L.location = B(18.0 * sx, 86.0, -60.0)\n"
  "    T = bpy.data.objects.new('ThroatLight', bpy.data.lights.new('ThroatLight', 'POINT')); sc.collection.objects.link(T)\n"
  "    T.data.energy = 1500; T.data.color = (1.0, .10, .006); T.location = B(0, 64.0, -68.0)   # molten throat spill")

# ---- rig: shorter head + jaw, tiny arms
r("('head', 'neck', (0, 74, -56), (0, 80, -82)), ('jaw', 'head', (0, 64, -50), (0, 50, -76))",
  "('head', 'neck', (0, 74, -56), (0, 80, -76)), ('jaw', 'head', (0, 64, -50), (0, 52, -70))")
r("ar = [('upperarm' + sd, 'chest', (14 * sx, 41, -47), (17 * sx, 35, -52)), ('forearm' + sd, 'upperarm' + sd, (17 * sx, 35, -52), (15.5 * sx, 31, -63))]",
  "ar = [('upperarm' + sd, 'chest', (14 * sx, 42, -46), (16.5 * sx, 38.5, -49)), ('forearm' + sd, 'upperarm' + sd, (16.5 * sx, 38.5, -49), (16 * sx, 35.5, -55))]")
r("arm = side & (kind > 0) & (AR | ((X * sx > 12) & (X * sx < 19.5) & (Z < -58) & (Z > -66) & (Y > 27) & (Y < 36)))   # arm bricks + bone claws",
  "arm = side & (kind > 0) & (AR | ((X * sx > 13) & (X * sx < 18.5) & (Z < -52) & (Z > -57) & (Y > 33) & (Y < 39)))   # arm bricks + claws")

bad = [(i, src.count(o)) for i, (o, _) in enumerate(R) if src.count(o) != 1]
if bad:
    for i, c in bad: print('PATCH FAIL', i, 'count', c, repr(R[i][0][:90]))
    sys.exit(1)
for o, nw in R: src = src.replace(o, nw)
open(F, 'w', encoding='utf8').write(src)
print('PATCH OK', len(R), 'edits')
