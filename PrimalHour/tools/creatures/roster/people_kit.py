# people_kit.py - v180: the people of a survival run, made with the same kit as the dinosaurs (dino_kit / creature_kit):
#   Doc     the four lost scientists: one body, everybody with an own head, job and thing in the hand (traits Who = ...)
#   Trader  an old Oviraptor merchant with a hat, a poncho and a huge pack
# Metres, Z up, front -Y, span(y, x, z). Bones like every upright creature, so Voxel/BoxDino rigs them as well.
# Colours: M coat, B skin, K skin in the shade, X1 hair, X2 shirt, X3 trousers, X4 boots, X5 metal, X6 light things,
# C the colour of the job, GX light.
import creature_kit
import run_kit
from creature_kit import _upright


class People(run_kit.RunCreature):
    # ================================================================== SCIENTIST
    def geo_doc(self):
        self.hip = hip = 0.42
        self.hz = self.zc = hip
        self.hf = 1.0
        self.hp = (0.0, 0.90)
        self.sh = (0.215, 0.82)
        self.bones = _upright(hip, ((0.0, 0.84), self.hp), self.hp, self.sh, 0.44, 0.09)
        self.pivot = (0, *self.hp)

    def build_doc(self):
        K, L, side = self.K, self.L, self.side
        who, hip = self.T['Who'], self.hip
        shx, shz = self.sh
        # legs: trousers with a cuff, chunky boots with a sole
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'leg.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.075, 0.075, 0.015, 0.165, 0.13, hip + 0.01, 'X3')
            sp(-0.085, 0.082, 0.010, 0.172, 0.13, 0.175, 'X4')
            sp(-0.080, 0.085, 0.012, 0.170, 0.03, 0.135, 'X4')
            sp(-0.150, -0.075, 0.018, 0.164, 0.03, 0.095, 'X4')
            sp(-0.160, 0.095, 0.006, 0.176, 0.0, 0.035, 'X5')
            sp(-0.128, -0.082, 0.045, 0.137, 0.095, 0.106, 'X6')                                    # laces
        # body: the shirt, over it an open coat down to the knees
        L(-0.105, 0.10, 0.165, hip - 0.03, hip + 0.07, 'X3', 'body')
        L(-0.112, 0.105, 0.172, hip + 0.055, hip + 0.095, 'X4', 'body')                              # belt
        K.span(-0.124, -0.11, -0.032, 0.032, hip + 0.055, hip + 0.097, 'X5', 'body')
        L(-0.108, 0.10, 0.165, hip + 0.09, shz + 0.035, 'X2', 'body')
        side(-0.128, 0.115, 0.085, 0.198, hip - 0.02, shz + 0.045, 'A1', 'body')                     # the two halves
        L(0.095, 0.135, 0.198, hip - 0.02, shz + 0.045, 'A1', 'body')
        side(-0.128, 0.13, 0.10, 0.212, 0.20, hip - 0.005, 'A1', 'body')                             # its long tails
        L(0.09, 0.145, 0.10, 0.20, hip - 0.005, 'A3', 'body')
        side(-0.134, 0.136, 0.098, 0.217, 0.20, 0.228, 'A3', 'body')                                 # hem
        side(-0.142, -0.12, 0.078, 0.112, hip + 0.13, shz + 0.03, 'A2', 'body')                      # lapels, stepped
        side(-0.146, -0.12, 0.088, 0.142, shz - 0.13, shz - 0.02, 'A2', 'body')
        side(-0.10, 0.12, 0.075, 0.155, shz + 0.04, shz + 0.075, 'A2', 'body')                       # collar
        L(0.085, 0.13, 0.155, shz + 0.03, shz + 0.085, 'A2', 'body')
        side(-0.142, -0.12, 0.105, 0.185, hip - 0.005, hip + 0.085, 'A3', 'body')                    # pockets
        side(-0.146, -0.12, 0.100, 0.190, hip + 0.075, hip + 0.098, 'A2', 'body')
        for z in (hip + 0.16, hip + 0.235):
            K.span(-0.140, -0.12, -0.108, -0.088, z, z + 0.02, 'X5', 'body')                          # buttons
        K.span(-0.150, -0.12, 0.118, 0.178, shz - 0.125, shz - 0.045, 'X6', 'body')                   # badge
        K.span(-0.153, -0.149, 0.126, 0.150, shz - 0.115, shz - 0.075, 'CR', 'body')
        K.span(-0.153, -0.149, 0.155, 0.171, shz - 0.108, shz - 0.098, 'X4', 'body')
        K.span(-0.153, -0.149, 0.155, 0.171, shz - 0.088, shz - 0.078, 'X4', 'body')
        L(-0.05, 0.05, 0.06, shz + 0.02, 0.92, 'BK', 'neck')
        # arms: sleeve, turned up cuff, hand with a thumb
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'arm.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.075, 0.075, shx - 0.012, shx + 0.118, shz - 0.17, shz + 0.040, 'A1')
            sp(-0.068, 0.068, shx - 0.004, shx + 0.110, shz - 0.30, shz - 0.16, 'A1')
            sp(-0.080, 0.080, shx - 0.016, shx + 0.122, shz - 0.315, shz - 0.255, 'A2')
            sp(-0.055, 0.055, shx + 0.006, shx + 0.100, shz - 0.405, shz - 0.31, 'BE')
            sp(-0.085, -0.040, shx + 0.004, shx + 0.040, shz - 0.385, shz - 0.33, 'BE')
        self.face()
        getattr(self, 'who_' + who.lower())()

    def face(self):
        """a friendly face: stepped head, ears, nose, eyes, cheeks, mouth"""
        K, L, side = self.K, self.L, self.side
        z0 = 0.90
        L(-0.125, 0.115, 0.118, z0, z0 + 0.04, 'BE', 'head')                                          # chin
        L(-0.145, 0.130, 0.145, z0 + 0.035, z0 + 0.245, 'BE', 'head')
        side(-0.03, 0.035, 0.145, 0.170, z0 + 0.09, z0 + 0.155, 'BK', 'head')                          # ears
        L(-0.180, -0.14, 0.022, z0 + 0.088, z0 + 0.128, 'BK', 'head')                                 # nose
        self.eyes_front(-0.145, 0.066, z0 + 0.105, z0 + 0.180, 0.034, brow=None, d=0.008)
        side(-0.149, -0.145, 0.088, 0.128, z0 + 0.068, z0 + 0.088, 'BL', 'head')
        if self.T['Who'] not in ('Finn', 'Otto'):
            L(-0.151, -0.145, 0.032, z0 + 0.046, z0 + 0.056, 'MO', 'head')
            side(-0.151, -0.145, 0.030, 0.042, z0 + 0.054, z0 + 0.064, 'MO', 'head')

    def brows(self, dz=0.0, k='X1', w=0.036):
        z0 = 0.90
        for sx in (1, -1):
            a, b = sorted(((0.066 - w) * sx, (0.066 + w) * sx))
            self.K.span(-0.162, -0.14, a, b, z0 + 0.192 + dz, z0 + 0.210 + dz, k, 'head')

    def glasses(self, k='X4', w=0.046):
        K = self.K
        z0 = 0.90
        for sx in (1, -1):
            c = 0.066 * sx
            for x0, x1, a, b in ((c - w, c + w, 0.182, 0.194), (c - w, c + w, 0.088, 0.100),
                                 (c - w, c - w + 0.012, 0.088, 0.194), (c + w - 0.012, c + w, 0.088, 0.194)):
                K.span(-0.172, -0.158, x0, x1, z0 + a, z0 + b, k, 'head')
            a, b = sorted((0.112 * sx, 0.150 * sx))
            K.span(-0.172, -0.158, a, b, z0 + 0.150, z0 + 0.164, k, 'head')
            a, b = sorted((0.145 * sx, 0.156 * sx))
            K.span(-0.170, 0.0, a, b, z0 + 0.150, z0 + 0.164, k, 'head')
        K.span(-0.172, -0.158, -0.022, 0.022, z0 + 0.150, z0 + 0.164, k, 'head')

    # the doctor: red hair with a big pony tail, a stethoscope, her bag
    def who_rosa(self):
        K, L, side = self.K, self.L, self.side
        z = 0.90
        shz, shx = self.sh[1], self.sh[0]
        L(-0.150, 0.150, 0.160, z + 0.215, z + 0.290, 'X1', 'head')
        L(-0.120, 0.120, 0.130, z + 0.285, z + 0.318, 'X1', 'head')
        L(0.020, 0.160, 0.165, z + 0.03, z + 0.240, 'X1', 'head')
        side(-0.120, 0.05, 0.142, 0.170, z + 0.14, z + 0.250, 'X1', 'head')
        side(-0.165, -0.125, 0.10, 0.160, z + 0.095, z + 0.250, 'X1', 'head')                          # locks beside the face
        K.span(-0.170, -0.135, -0.10, 0.045, z + 0.205, z + 0.262, 'X1', 'head')                       # fringe to one side
        K.span(-0.168, -0.135, 0.040, 0.105, z + 0.225, z + 0.262, 'X1', 'head')
        L(0.150, 0.200, 0.052, z + 0.185, z + 0.265, 'CR', 'head')                                    # the tie
        L(0.180, 0.300, 0.080, z + 0.10, z + 0.280, 'X1', 'head')
        L(0.215, 0.315, 0.066, z - 0.06, z + 0.120, 'X1', 'head')
        L(0.225, 0.300, 0.046, z - 0.13, z - 0.05, 'X1', 'head')
        self.brows()
        # stethoscope
        side(-0.160, -0.10, 0.060, 0.080, shz - 0.02, shz + 0.075, 'X4', 'body')
        side(-0.162, -0.142, 0.045, 0.063, shz - 0.13, shz - 0.01, 'X4', 'body')
        L(-0.162, -0.142, 0.055, shz - 0.145, shz - 0.127, 'X4', 'body')
        K.span(-0.162, -0.142, -0.009, 0.009, shz - 0.215, shz - 0.14, 'X4', 'body')
        K.span(-0.170, -0.142, -0.027, 0.027, shz - 0.262, shz - 0.21, 'X5', 'body')
        # red cross on both arms, bag in the hand
        side(-0.030, 0.030, shx + 0.110, shx + 0.124, shz - 0.115, shz - 0.055, 'X6', 'arm.%')
        side(-0.010, 0.010, shx + 0.122, shx + 0.128, shz - 0.110, shz - 0.060, 'CR', 'arm.%')
        side(-0.025, 0.025, shx + 0.122, shx + 0.128, shz - 0.095, shz - 0.075, 'CR', 'arm.%')
        x, zz = -(shx + 0.053), shz - 0.41
        K.span(-0.05, 0.05, x - 0.016, x + 0.016, zz - 0.02, zz + 0.015, 'X4', 'arm.R')
        K.span(-0.140, 0.140, x - 0.058, x + 0.058, zz - 0.200, zz - 0.02, 'CR', 'arm.R')
        K.span(-0.145, 0.145, x - 0.063, x + 0.063, zz - 0.075, zz - 0.055, 'CS', 'arm.R')
        for side_x in (x - 0.066, x + 0.058):
            K.span(-0.018, 0.018, side_x, side_x + 0.008, zz - 0.175, zz - 0.085, 'X6', 'arm.R')
            K.span(-0.045, 0.045, side_x, side_x + 0.008, zz - 0.148, zz - 0.112, 'X6', 'arm.R')

    # the fire engineer: black curls, a full beard, goggles on the forehead, a scarf and a burning lantern
    def who_finn(self):
        K, L, side = self.K, self.L, self.side
        z = 0.90
        shz, shx = self.sh[1], self.sh[0]
        L(-0.140, 0.165, 0.165, z + 0.205, z + 0.300, 'X1', 'head')
        L(0.030, 0.175, 0.172, z + 0.05, z + 0.240, 'X1', 'head')
        for i, (x, y, h) in enumerate(((-0.12, -0.10, 0.02), (-0.04, -0.12, 0.045), (0.05, -0.11, 0.03), (0.125, -0.09, 0.015), (-0.13, 0.02, 0.04),
                                       (-0.045, 0.0, 0.075), (0.045, 0.02, 0.065), (0.13, 0.03, 0.035), (-0.09, 0.115, 0.025), (0.0, 0.12, 0.05), (0.09, 0.115, 0.02))):
            K.span(y - 0.052, y + 0.052, x - 0.052, x + 0.052, z + 0.265, z + 0.305 + h, 'X1', 'head')     # curls
        # goggles with a strap
        L(-0.176, 0.180, 0.176, z + 0.222, z + 0.250, 'X4', 'head')
        side(-0.205, -0.165, 0.014, 0.104, z + 0.198, z + 0.278, 'X5', 'head')
        side(-0.212, -0.200, 0.028, 0.090, z + 0.212, z + 0.264, 'CR', 'head')
        side(-0.215, -0.210, 0.034, 0.050, z + 0.242, z + 0.256, 'WH', 'head')
        self.brows(-0.006, w=0.040)
        # the beard
        L(-0.165, 0.02, 0.130, z - 0.045, z + 0.060, 'X1', 'head')
        side(-0.155, 0.03, 0.110, 0.155, z + 0.02, z + 0.115, 'X1', 'head')
        L(-0.158, -0.04, 0.090, z - 0.085, z - 0.040, 'X1', 'head')
        L(-0.172, -0.14, 0.070, z + 0.058, z + 0.084, 'X1', 'head')                                   # moustache
        L(-0.171, -0.16, 0.034, z + 0.036, z + 0.050, 'MO', 'head')
        # scarf
        L(-0.125, 0.125, 0.140, shz + 0.035, shz + 0.095, 'CR', 'body')
        L(-0.135, 0.135, 0.125, shz + 0.050, shz + 0.080, 'CS', 'body')
        K.span(-0.172, -0.128, 0.030, 0.095, shz - 0.20, shz + 0.06, 'CR', 'body')
        K.span(-0.176, -0.128, 0.028, 0.097, shz - 0.165, shz - 0.135, 'CS', 'body')
        K.span(-0.176, -0.128, 0.028, 0.097, shz - 0.10, shz - 0.07, 'CS', 'body')
        # lantern: a cage with a flame in it
        x, zz = -(shx + 0.053), shz - 0.405
        K.span(-0.018, 0.018, x - 0.040, x + 0.040, zz - 0.022, zz + 0.012, 'X5', 'arm.R')
        for dx in (-0.044, 0.030):
            K.span(-0.010, 0.010, x + dx, x + dx + 0.014, zz - 0.07, zz - 0.01, 'X5', 'arm.R')
        K.span(-0.070, 0.070, x - 0.070, x + 0.070, zz - 0.100, zz - 0.062, 'X4', 'arm.R')
        K.span(-0.045, 0.045, x - 0.045, x + 0.045, zz - 0.066, zz - 0.048, 'X4', 'arm.R')
        K.span(-0.070, 0.070, x - 0.070, x + 0.070, zz - 0.250, zz - 0.215, 'X4', 'arm.R')
        for dx in (-0.062, 0.062):
            for dy in (-0.062, 0.062):
                K.span(dy - 0.010, dy + 0.010, x + dx - 0.010, x + dx + 0.010, zz - 0.22, zz - 0.09, 'X4', 'arm.R')
        K.span(-0.040, 0.040, x - 0.040, x + 0.040, zz - 0.217, zz - 0.160, 'GX', 'arm.R')
        K.span(-0.026, 0.026, x - 0.026, x + 0.026, zz - 0.165, zz - 0.118, 'GX', 'arm.R')

    # the mechanic: hard hat with a lamp, a black bob, a tool belt and a huge wrench
    def who_mei(self):
        K, L, side = self.K, self.L, self.side
        z = 0.90
        shz, shx, hip = self.sh[1], self.sh[0], self.hip
        L(0.010, 0.165, 0.172, z - 0.01, z + 0.230, 'X1', 'head')                                     # bob
        side(-0.115, 0.12, 0.146, 0.182, z + 0.005, z + 0.230, 'X1', 'head')
        side(-0.165, -0.10, 0.130, 0.178, z + 0.030, z + 0.230, 'X1', 'head')
        L(-0.166, -0.13, 0.150, z + 0.195, z + 0.240, 'X1', 'head')
        # hat: rim, two steps, a ridge, a lamp
        L(-0.215, 0.185, 0.196, z + 0.222, z + 0.250, 'CR', 'head')
        L(-0.160, 0.165, 0.176, z + 0.245, z + 0.320, 'CR', 'head')
        L(-0.125, 0.130, 0.140, z + 0.315, z + 0.358, 'CR', 'head')
        L(-0.170, 0.175, 0.030, z + 0.250, z + 0.378, 'CS', 'head')
        L(-0.200, -0.155, 0.046, z + 0.252, z + 0.330, 'X4', 'head')
        L(-0.208, -0.196, 0.032, z + 0.266, z + 0.316, 'GX', 'head')
        self.brows(-0.012, w=0.032)
        side(-0.152, -0.145, 0.100, 0.130, z + 0.050, z + 0.066, 'X4', 'head')                         # oil on the cheek
        # tool belt: pouch, hammer, screwdriver
        L(-0.145, 0.150, 0.222, hip + 0.045, hip + 0.082, 'X4', 'body')
        K.span(-0.175, -0.13, 0.125, 0.215, hip - 0.055, hip + 0.060, 'X4', 'body')
        K.span(-0.166, -0.14, 0.138, 0.158, hip + 0.05, hip + 0.125, 'CR', 'body')
        K.span(-0.166, -0.14, 0.178, 0.198, hip + 0.05, hip + 0.105, 'X5', 'body')
        K.span(-0.02, 0.02, -0.262, -0.222, hip - 0.15, hip + 0.08, 'CS', 'body')
        K.span(-0.055, 0.045, -0.270, -0.214, hip + 0.07, hip + 0.115, 'X5', 'body')
        # a wrench as long as her arm, held up over the shoulder side
        x, zz = -(shx + 0.053), shz - 0.355
        K.span(-0.120, -0.075, x - 0.026, x + 0.026, zz - 0.20, zz + 0.36, 'X5', 'arm.R')
        K.span(-0.126, -0.069, x - 0.070, x + 0.070, zz + 0.33, zz + 0.405, 'X5', 'arm.R')
        for a, b in ((-0.092, -0.032), (0.032, 0.092)):
            K.span(-0.126, -0.069, x + a, x + b, zz + 0.385, zz + 0.490, 'X5', 'arm.R')
        K.span(-0.130, -0.065, x - 0.034, x + 0.034, zz - 0.13, zz - 0.03, 'CR', 'arm.R')
        K.span(-0.124, -0.071, x - 0.050, x + 0.050, zz - 0.245, zz - 0.175, 'X5', 'arm.R')
        K.span(-0.135, -0.05, x - 0.045, x + 0.045, zz - 0.045, zz + 0.030, 'BE', 'arm.R')               # the fist round it

    # the old professor: bald on top with wild white hair at the sides, a big moustache, thick glasses, a light staff
    def who_otto(self):
        K, L, side = self.K, self.L, self.side
        z = 0.90
        shz, shx = self.sh[1], self.sh[0]
        L(-0.120, 0.110, 0.120, z + 0.240, z + 0.275, 'BE', 'head')                                    # the shiny top
        K.span(-0.075, -0.030, 0.030, 0.070, z + 0.272, z + 0.279, 'BL', 'head')
        L(0.090, 0.170, 0.160, z + 0.04, z + 0.215, 'X1', 'head')
        side(-0.060, 0.15, 0.142, 0.200, z + 0.10, z + 0.215, 'X1', 'head')
        side(-0.030, 0.17, 0.185, 0.240, z + 0.125, z + 0.200, 'X1', 'head')
        side(0.030, 0.20, 0.160, 0.215, z + 0.195, z + 0.262, 'X1', 'head')
        side(0.050, 0.12, 0.225, 0.268, z + 0.150, z + 0.185, 'X1', 'head')
        L(0.150, 0.205, 0.110, z + 0.08, z + 0.235, 'X1', 'head')
        self.brows(0.004, w=0.044)
        self.glasses('CR', 0.050)
        L(-0.200, -0.14, 0.075, z + 0.050, z + 0.092, 'X1', 'head')                                    # moustache
        side(-0.190, -0.13, 0.065, 0.125, z + 0.028, z + 0.074, 'X1', 'head')
        side(-0.180, -0.13, 0.115, 0.150, z + 0.055, z + 0.092, 'X1', 'head')
        # bow tie
        side(-0.150, -0.105, 0.012, 0.062, shz + 0.0, shz + 0.050, 'CR', 'body')
        L(-0.155, -0.105, 0.014, shz + 0.010, shz + 0.040, 'CS', 'body')
        # the light staff: brass rings, a crystal in a claw
        x, zz = -(shx + 0.053), shz - 0.355
        y = -0.105
        K.span(y - 0.020, y + 0.020, x - 0.020, x + 0.020, 0.0, zz + 0.42, 'X4', 'arm.R')
        for q in (0.02, zz - 0.12, zz + 0.20, zz + 0.39):
            K.span(y - 0.030, y + 0.030, x - 0.030, x + 0.030, q, q + 0.035, 'CR', 'arm.R')
        for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            K.limb((x + ax * 0.02, y + ay * 0.02, zz + 0.41), (x + ax * 0.062, y + ay * 0.062, zz + 0.50), 0.020, 0.020, 'CR', 'arm.R')
            K.limb((x + ax * 0.062, y + ay * 0.062, zz + 0.50), (x + ax * 0.040, y + ay * 0.040, zz + 0.575), 0.018, 0.018, 'CR', 'arm.R')
        K.span(y - 0.034, y + 0.034, x - 0.034, x + 0.034, zz + 0.45, zz + 0.54, 'GX', 'arm.R')
        self.spike((x, y, zz + 0.53), (0, 0, 1), 0.10, 0.060, 'GX', 'GX', 'arm.R')
        K.span(y - 0.045, y + 0.050, x - 0.045, x + 0.045, zz - 0.045, zz + 0.030, 'BE', 'arm.R')

    # ================================================================== TRADER: an old Oviraptor on two legs
    # M hide, B belly, X1 poncho, X2 its stripes, X3 leather, X4 dark, X5 metal, X6 cloth, C crest, K beak, S wood
    def geo_trader(self):
        self.hip = hip = 0.44
        self.hz = self.zc = hip
        self.hf = 1.0
        self.hp = (-0.12, 1.02)
        self.sh = (0.20, 0.80)
        self.bones = _upright(hip, ((-0.04, 0.84), self.hp), self.hp, self.sh, 0.44, 0.10,
                              extra=[('tail1', (0, 0.12, hip), (0, 0.36, hip - 0.04), 'body'), ('tail2', (0, 0.36, hip - 0.04), (0, 0.62, hip - 0.10), 'tail1'),
                                     ('tail3', (0, 0.62, hip - 0.10), (0, 0.85, hip - 0.10), 'tail2')])
        self.pivot = (0, *self.hp)

    def build_trader(self):
        K, L, side = self.K, self.L, self.side
        hip, (shx, shz) = self.hip, self.sh
        # bird legs with three toes
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'leg.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.090, 0.095, 0.025, 0.190, hip * 0.48, hip + 0.04, 'A1')
            sp(-0.095, 0.100, 0.020, 0.195, hip * 0.48, hip * 0.58, 'A3')
            sp(0.010, 0.085, 0.060, 0.150, hip * 0.14, hip * 0.52, 'BK')
            sp(-0.085, 0.085, 0.050, 0.160, 0.0, 0.060, 'BK')
            for dx in (0.050, 0.105, 0.160):
                sp(-0.185, -0.075, dx - 0.024, dx + 0.024, 0.0, 0.045, 'BK')
                sp(-0.225, -0.180, dx - 0.016, dx + 0.016, 0.0, 0.032, 'CL')
        # body and tail with a feather fan
        L(-0.150, 0.150, 0.180, hip - 0.04, shz - 0.10, 'A1', 'body')
        L(-0.162, 0.10, 0.130, hip - 0.02, shz - 0.10, 'BE', 'body')
        L(-0.130, 0.120, 0.165, shz - 0.12, shz + 0.05, 'A1', 'body')
        L(0.10, 0.38, 0.100, hip - 0.07, hip + 0.070, 'A1', 'tail1')
        L(0.12, 0.36, 0.070, hip + 0.065, hip + 0.085, 'A3', 'tail1')
        L(0.34, 0.64, 0.070, hip - 0.11, hip - 0.005, 'A1', 'tail2')
        L(0.60, 0.80, 0.045, hip - 0.13, hip - 0.05, 'A3', 'tail3')
        for x0, x1, y1, k in ((-0.030, 0.030, 1.00, 'CR'), (-0.095, -0.032, 0.94, 'CS'), (0.032, 0.095, 0.94, 'CS'), (-0.155, -0.097, 0.86, 'CR'), (0.097, 0.155, 0.86, 'CR')):
            K.span(0.66, y1, x0, x1, hip - 0.105, hip - 0.075, k, 'tail3')
            K.span(y1 - 0.05, y1 + 0.01, x0 + 0.008, x1 - 0.008, hip - 0.112, hip - 0.068, 'X6', 'tail3')
        # poncho: three wide steps with stripes and a zigzag hem
        L(-0.170, 0.155, 0.205, shz - 0.02, shz + 0.085, 'X1', 'body')
        L(-0.200, 0.185, 0.255, shz - 0.150, shz + 0.00, 'X1', 'body')
        L(-0.215, 0.200, 0.280, shz - 0.270, shz - 0.130, 'X1', 'body')
        L(-0.206, 0.191, 0.262, shz - 0.055, shz - 0.025, 'X2', 'body')
        L(-0.206, 0.191, 0.262, shz - 0.110, shz - 0.095, 'X6', 'body')
        L(-0.222, 0.207, 0.287, shz - 0.185, shz - 0.155, 'X2', 'body')
        L(-0.222, 0.207, 0.287, shz - 0.215, shz - 0.200, 'X6', 'body')
        for i in range(7):
            x = -0.24 + i * 0.08
            K.span(-0.222, -0.160, x - 0.026, x + 0.026, shz - 0.315, shz - 0.262, 'X2' if i % 2 else 'X6', 'body')
            K.span(0.150, 0.207, x - 0.026, x + 0.026, shz - 0.315, shz - 0.262, 'X2' if i % 2 else 'X6', 'body')
        for i in range(4):
            y = -0.14 + i * 0.095
            side(y - 0.028, y + 0.028, 0.225, 0.287, shz - 0.315, shz - 0.262, 'X6' if i % 2 else 'X2', 'body')
        # belt with a coin bag
        L(-0.172, 0.160, 0.192, hip + 0.045, hip + 0.085, 'X3', 'body')
        K.span(-0.215, -0.165, 0.050, 0.140, hip - 0.050, hip + 0.060, 'X3', 'body')
        K.span(-0.222, -0.213, 0.075, 0.115, hip - 0.020, hip + 0.022, 'X5', 'body')
        K.span(-0.184, -0.165, -0.040, 0.040, hip + 0.036, hip + 0.094, 'X5', 'body')
        # neck feathers and a tooth necklace
        L(-0.125, 0.045, 0.075, shz + 0.06, 1.02, 'A1', 'neck')
        L(-0.145, 0.060, 0.115, shz + 0.075, shz + 0.135, 'BE', 'neck')
        for i, x in enumerate((-0.075, 0.0, 0.075)):
            K.span(-0.186, -0.168, x - 0.014, x + 0.014, shz + 0.0, shz + 0.075 - (0.02 if i == 1 else 0), 'X6', 'body')
        # head: short and high, a hooked beak, half-moon glasses, a bone crest that lifts the hat
        py, pz = self.hp
        L(py - 0.135, py + 0.115, 0.118, pz - 0.02, pz + 0.250, 'A1', 'head')
        L(py - 0.125, py + 0.120, 0.128, pz + 0.02, pz + 0.120, 'BE', 'head')
        L(py - 0.215, py - 0.125, 0.092, pz + 0.025, pz + 0.150, 'BK', 'head')
        L(py - 0.270, py - 0.205, 0.066, pz + 0.010, pz + 0.115, 'BK', 'head')
        L(py - 0.295, py - 0.255, 0.040, pz - 0.030, pz + 0.075, 'CL', 'head')
        side(py - 0.232, py - 0.205, 0.028, 0.050, pz + 0.105, pz + 0.125, 'X4', 'head')
        L(py - 0.225, py + 0.02, 0.075, pz - 0.065, pz - 0.012, 'BK', 'jaw')
        L(py - 0.210, py + 0.0, 0.050, pz - 0.014, pz - 0.004, 'MO', 'jaw')
        L(py - 0.190, py - 0.05, 0.050, pz - 0.150, pz - 0.060, 'X6', 'jaw')                           # a white beard of feathers
        L(py - 0.165, py - 0.07, 0.030, pz - 0.205, pz - 0.145, 'X6', 'jaw')
        for sx in (1, -1):                                                                              # eyes on the sides, looking ahead
            a, b = sorted((0.116 * sx, 0.134 * sx))
            K.span(py - 0.118, py - 0.030, a, b, pz + 0.105, pz + 0.185, 'EY', 'head')
            a, b = sorted((0.132 * sx, 0.139 * sx))
            K.span(py - 0.110, py - 0.040, a, b, pz + 0.113, pz + 0.170, 'IR', 'head')
            a, b = sorted((0.138 * sx, 0.143 * sx))
            K.span(py - 0.102, py - 0.070, a, b, pz + 0.118, pz + 0.155, 'EY', 'head')
            a, b = sorted((0.142 * sx, 0.147 * sx))
            K.span(py - 0.074, py - 0.058, a, b, pz + 0.146, pz + 0.163, 'WH', 'head')
            a, b = sorted((0.114 * sx, 0.142 * sx))
            K.span(py - 0.126, py - 0.022, a, b, pz + 0.172, pz + 0.192, 'A3', 'head')                 # a sleepy lid
        self.eyes_front(py - 0.135, 0.076, pz + 0.150, pz + 0.232, 0.036, brow=None, d=0.012)
        # the hat: a wide brim, a band with a feather, a dent on top
        zt = pz + 0.245
        L(py - 0.235, py + 0.215, 0.225, zt, zt + 0.028, 'X3', 'head')
        side(py - 0.170, py + 0.150, 0.220, 0.262, zt + 0.010, zt + 0.050, 'X3', 'head')
        L(py - 0.125, py + 0.115, 0.125, zt + 0.025, zt + 0.135, 'X3', 'head')
        L(py - 0.131, py + 0.121, 0.131, zt + 0.030, zt + 0.062, 'X2', 'head')
        side(py - 0.110, py + 0.100, 0.030, 0.108, zt + 0.130, zt + 0.165, 'X3', 'head')
        K.limb((0.135, py + 0.03, zt + 0.04), (0.190, py + 0.10, zt + 0.21), 0.050, 0.016, 'CR', 'head')
        K.limb((0.190, py + 0.10, zt + 0.21), (0.200, py + 0.13, zt + 0.27), 0.034, 0.014, 'X6', 'head')
        # arms: feathered, three fingers; the left one holds out a coin, the right one a lantern stick
        for sx, s in ((1, 'L'), (-1, 'R')):
            b = 'arm.' + s
            sp = lambda y0, y1, a, c, z0, z1, k: K.span(y0, y1, a * sx, c * sx, z0, z1, k, b)
            sp(-0.070, 0.070, shx + 0.030, shx + 0.140, shz - 0.33, shz - 0.02, 'A1')
            sp(0.040, 0.120, shx + 0.050, shx + 0.120, shz - 0.40, shz - 0.12, 'CR')
            sp(0.100, 0.150, shx + 0.060, shx + 0.110, shz - 0.44, shz - 0.22, 'CS')
            sp(-0.140, 0.050, shx + 0.038, shx + 0.132, shz - 0.40, shz - 0.32, 'A3')
            for dx in (0.050, 0.085, 0.120):
                sp(-0.210, -0.135, shx + dx - 0.013, shx + dx + 0.013, shz - 0.395, shz - 0.355, 'CL')
        x = shx + 0.085
        K.span(-0.215, -0.135, x - 0.040, x + 0.040, shz - 0.352, shz - 0.335, 'X5', 'arm.L')
        x, y = -(shx + 0.085), -0.165
        K.span(y - 0.018, y + 0.018, x - 0.018, x + 0.018, 0.0, shz + 0.52, 'LV', 'arm.R')                 # stick
        K.span(y - 0.200, y + 0.018, x - 0.016, x + 0.016, shz + 0.49, shz + 0.522, 'LV', 'arm.R')
        ly = y - 0.175
        K.span(ly - 0.008, ly + 0.008, x - 0.008, x + 0.008, shz + 0.42, shz + 0.50, 'X4', 'arm.R')
        K.span(ly - 0.060, ly + 0.060, x - 0.060, x + 0.060, shz + 0.385, shz + 0.425, 'X4', 'arm.R')
        K.span(ly - 0.060, ly + 0.060, x - 0.060, x + 0.060, shz + 0.235, shz + 0.265, 'X4', 'arm.R')
        for dx in (-0.052, 0.052):
            for dy in (-0.052, 0.052):
                K.span(ly + dy - 0.009, ly + dy + 0.009, x + dx - 0.009, x + dx + 0.009, shz + 0.26, shz + 0.39, 'X4', 'arm.R')
        K.span(ly - 0.036, ly + 0.036, x - 0.036, x + 0.036, shz + 0.265, shz + 0.330, 'GX', 'arm.R')
        K.span(ly - 0.022, ly + 0.022, x - 0.022, x + 0.022, shz + 0.325, shz + 0.370, 'GX', 'arm.R')
        # the pack: a wooden frame, bags, a rolled blanket, a pan, bones and an egg on top
        side(0.200, 0.240, 0.170, 0.205, hip + 0.05, shz + 0.52, 'LV', 'body')
        for z in (hip + 0.10, shz + 0.10, shz + 0.46):
            L(0.205, 0.245, 0.225, z, z + 0.032, 'LV', 'body')
        L(0.240, 0.470, 0.200, hip + 0.12, shz + 0.10, 'X3', 'body')
        L(0.230, 0.485, 0.210, shz + 0.06, shz + 0.135, 'X4', 'body')
        side(0.470, 0.500, 0.075, 0.120, hip + 0.12, shz + 0.12, 'X4', 'body')
        side(0.495, 0.512, 0.070, 0.125, shz - 0.10, shz - 0.05, 'X5', 'body')
        side(0.280, 0.430, 0.200, 0.262, hip + 0.14, hip + 0.33, 'X6', 'body')                          # side pockets
        side(0.275, 0.435, 0.198, 0.268, hip + 0.30, hip + 0.345, 'X3', 'body')
        L(0.250, 0.440, 0.170, shz + 0.135, shz + 0.300, 'X1', 'body')
        L(0.245, 0.446, 0.176, shz + 0.195, shz + 0.225, 'X2', 'body')
        L(0.245, 0.446, 0.055, shz + 0.135, shz + 0.306, 'X6', 'body')
        L(0.230, 0.400, 0.275, shz + 0.300, shz + 0.430, 'BE', 'body')                                  # the rolled pelt
        L(0.250, 0.380, 0.283, shz + 0.320, shz + 0.410, 'X6', 'body')
        side(0.224, 0.406, 0.120, 0.160, shz + 0.294, shz + 0.436, 'X4', 'body')
        K.span(0.300, 0.330, -0.330, -0.268, shz - 0.06, shz + 0.16, 'X4', 'body')                     # a pan
        K.span(0.235, 0.395, -0.300, -0.268, shz - 0.20, shz - 0.05, 'X5', 'body')
        K.span(0.258, 0.372, -0.306, -0.298, shz - 0.18, shz - 0.07, 'X4', 'body')
        K.span(0.270, 0.390, 0.005, 0.115, shz + 0.430, shz + 0.570, 'CL', 'body')                     # an egg with spots
        K.span(0.290, 0.370, 0.025, 0.095, shz + 0.565, shz + 0.610, 'CL', 'body')
        K.span(0.264, 0.300, 0.020, 0.055, shz + 0.500, shz + 0.540, 'CR', 'body')
        K.span(0.264, 0.290, 0.070, 0.100, shz + 0.455, shz + 0.485, 'CR', 'body')
        K.limb((-0.150, 0.330, shz + 0.44), (-0.085, 0.310, shz + 0.64), 0.040, 0.040, 'X6', 'body')      # a bone
        K.span(0.280, 0.345, -0.125, -0.045, shz + 0.620, shz + 0.670, 'X6', 'body')


def setup(g, spec):
    creature_kit.Creature, old = People, creature_kit.Creature
    try:
        creature_kit.setup(g, spec)
    finally:
        creature_kit.Creature = old
    g['PREVIEW']['target'] = (0, spec.get('look_y', 0.0), spec.get('look_z', 0.6))
