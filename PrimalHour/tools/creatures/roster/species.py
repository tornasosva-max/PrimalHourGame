# PRIMAL HOUR roster for dino_kit: one spec per species (the Ashborn Carnotaurus has its own hand-made file in
# tools/creatures/ashborn_carnotaurus). form + size = Config/Dinos (size = studs per metre, so the model is game size).
# traits = the species' Look table (+ a few cartoon extras); col = cartoony colours based on the Look colours:
#   M main hide, B belly, A accent, S stripes, C crest/feathers/sail, H horns, K beak, W wing membrane, I iris,
#   G glow (crystals / lure), E glowing eyes, D/P more gem colours, GT throat glow.
# lite = packs, herds and swarms: fewer, bigger blocks (many of them are alive at once).
SPECS = {}


def add(name, form, size, col, traits=None, **kw):
    SPECS[name] = dict(name=name, form=form, size=size, col=col, traits=traits or {}, **kw)


# ---------------------------------------------------------------- day roster
add('Parasaurolophus', 'Biped', 9, dict(M='7fa65a', B='efe2b4', A='e0703c', S='5f8a40', K='e9c98a', I='f2b23a'),
    dict(Crest='Tube', Neck=0.9, Duck=True, Stripes=True), teeth=False, lite=True)
add('Gallimimus', 'Biped', 5, dict(M='c9a46e', B='f3e8cc', A='8a5a36', S='a37a4c', K='f0d79a', I='e0a030'),
    dict(Neck=1.4, Slim=True, Beak=True, Stripes=True), teeth=False, lite=True, head_scale=1.3)
add('Pachycephalosaurus', 'Biped', 5, dict(M='b07e56', B='efd9b6', A='e9c48a', C='e9c48a', I='e8a838'),
    dict(Dome=True, Bulk=1.1), teeth=False, head_scale=1.25)
add('Dilophosaurus', 'Biped', 6, dict(M='8fa04e', B='eadf9a', A='e5532f', S='6a8038', I='ffd23a'),
    dict(DoubleCrest=True, Stripes=True))
add('Compsognathus', 'Biped', 1.5, dict(M='7ea84e', B='ecebb0', A='4e6b2e', I='ffcc3a'),
    dict(Slim=True), lite=True, head_scale=1.35)
add('Pteranodon', 'Flyer', 6, dict(M='b48a6a', B='f0dcc0', A='e2652e', K='f2c75a', W='d9966a', I='ffc22e'),
    dict(Crest='Back'), head_scale=1.2)
add('Velociraptor', 'Biped', 3, dict(M='b48654', B='f0dcb4', A='6a4028', C='d8743a', I='ffc22e'),
    dict(Stripes=True, Feathers=True, Claws=True), lite=True, head_scale=1.25)

# ---------------------------------------------------------------- night roster
add('Utahraptor', 'Biped', 6, dict(M='75697a', B='c2b2a0', A='d8452f', C='d8452f', I='ffcc33'),
    dict(Stripes=True, Feathers=True, Claws=True), lite=True)
add('ShadowbackAllosaurus', 'Biped', 18, dict(M='474b63', B='7b809a', A='6effc8', S='2f3246', E='6effc8'),
    dict(BrowRidges=True, GlowEyes=True, Stripes=True, Bumps=True))
add('GlowjawSpinosaurus', 'Biped', 22, dict(M='3f7275', B='a4c8bc', A='52ffd8', S='2f5a5c', C='4a55a8', G='5cffdc', I='7affe0'),
    dict(Sail=True, LongSnout=True, GlowLure=True, TailLen=1.15), head_scale=1.15)
add('Therizinosaurus', 'Biped', 16, dict(M='a8865a', B='e8d8b4', A='f2ead6', C='e3b06a', K='e6d3a0', CL='f6efe0', I='e8a838'),
    dict(Feathers=True, BigClaws=True, Neck=1.3, Beak=True, Bulk=1.12), teeth=False)
add('Deinosuchus', 'Croc', 12, dict(M='5e7a4a', B='d2cf9a', A='3e4e30', I='e8d23a'), {}, head_scale=1.0)
add('MireWraith', 'Biped', 5, dict(M='465e52', B='86a090', A='aaff8c', C='2f4a3c', E='aaff8c'),
    dict(Feathers=True, Claws=True, GlowEyes=True, Slim=True), lite=True, head_scale=1.3)

# ---------------------------------------------------------------- deep mines + biome caves
add('Gloomstalker', 'Biped', 4, dict(M='d2cbc2', B='f0ebe2', A='78c8ff', S='8f877e', E='78c8ff', G='8cd4ff'),
    dict(Slim=True, Claws=True, GlowEyes=True, BrowRidges=True, Shards=True, Stripes=True), lite=True, head_scale=1.3)
add('CrystalbackGeodon', 'Quad', 11, dict(M='6e6380', B='a69ab0', A='b06eff', S='8d63c9', G='b06eff', D='6aa8ff', P='ff7ad2'),
    dict(Crystals=True, LowBody=True, GlowCracks=True))
add('Grottosuchus', 'Croc', 9, dict(M='98aab4', B='dde8ec', A='5adcff', E='5adcff', G='7ae4ff'),
    dict(GlowEyes=True, Shards=True), head_scale=1.0)
add('Tarclaw', 'Biped', 4, dict(M='5e544e', B='96866f', A='ffaa3c', S='e8892a', C='b8641e', E='ffaa3c'),
    dict(Claws=True, Feathers=True, GlowEyes=True, Stripes=True), lite=True, head_scale=1.25)
add('Rubyhorn', 'Quad', 10, dict(M='8c4a3e', B='cca088', A='ff2846', C='b8384a', H='ff3a5c', HT='ffb0bc', G='ff3a5c', D='ff6a86', P='ff2846'),
    dict(Frill=True, Horns=3, Crystals=True))
add('Glowmaw', 'Biped', 7, dict(M='33566a', B='6c98a2', A='78ffaa', E='78ffaa', G='8affb8'),
    dict(GlowLure=True, LongSnout=True, GlowEyes=True, Slim=True, Shards=True), head_scale=1.3)
add('Emberfang', 'Biped', 4.5, dict(M='7a4434', B='c8743e', A='ff7a1e', S='ff8a2a', C='ff7a1e', E='ffb03a'),
    dict(Feathers=True, Claws=True, GlowCracks=True, GlowEyes=True), lite=True, head_scale=1.25)
add('Magmajaw', 'Biped', 13, dict(M='5a4038', B='ff8a2a', A='ff6a14', S='ff7a1e', H='4a3632', HT='ffc04d', E='ffb03a'),
    dict(BigHead=True, BrowRidges=True, Horns=2, GlowCracks=True, GlowEyes=True, Fire=True, Bulk=1.08), head_scale=1.08)

# ---------------------------------------------------------------- apex bosses
add('TyrannusRex', 'Biped', 30, dict(M='8a6a4e', B='dcc8a2', A='7a2e22', S='6a3a26', I='ffb02e'),
    dict(BrowRidges=True, BigHead=True, Stripes=True, Bumps=True, Bulk=1.1), head_scale=1.1, ef=1.15)
add('HollowTitan', 'Sauropod', 60, dict(M='7a756c', B='b8ae98', A='6effdc', S='5ce8cc', E='6effdc'),
    dict(GlowCracks=True, GlowEyes=True), head_scale=1.6)
add('Cinderwing', 'Flyer', 34, dict(M='5a3630', B='b06038', A='ff7a1e', S='ff8a2a', C='ff7a1e', K='3a2826', W='8a3424', WE='ff7a1e', E='ffb03a'),
    dict(Crest='Back', GlowCracks=True, GlowEyes=True, Neck=2.2), head_scale=1.15)

# ---------------------------------------------------------------- v131 night bosses: two per biome, goofy but cool
# (accessory traits + X1..X6 / GX colours: dino_kit "NIGHT-BOSS EXTRAS")
# Fernwood Jungle
add('ThornjawRex', 'Biped', 26, dict(M='4e8a3e', B='dfe6a8', A='e05a3a', S='2f5e2c', I='ffd23a', H='c9a25a', HT='f2e6b0',
                                     X1='3f9a3a', X2='ff7ab8', X3='fff0a0', X4='ffb03a', X5='c9a25a', X6='f2e6b0'),
    dict(BigHead=True, BrowRidges=True, Stripes=True, Bulk=1.1, Crown='flower', LeafMane=True, BackSpikes=('X5', 'X6', 0.15, 5)),
    head_scale=1.15, ef=1.15)
add('MossbackMatriarch', 'Quad', 20, dict(M='7d8f58', B='dcd3aa', A='5a6a3a', C='5f7a3c', H='e8dcc0', I='e8a838',
                                          X1='7a5236', X2='4f9a3e', X3='86c95a', X4='e8483a', X5='3a6e2e', X6='fff4e2'),
    dict(LowBody=True, Plates=True, Club=True, TreeBack=True), hf=1.05, head_scale=1.05)
# Shipwreck Bay
add('CaptainSnapjaw', 'Croc', 18, dict(M='62a055', B='e6dca6', A='44603a', I='ffd23a', X1='2a2430', X2='f0ece0', X3='e8b830', X4='15121a'),
    dict(PirateHat=True, EyePatch=True), head_scale=1.0)
add('GhostsailSpino', 'Biped', 24, dict(M='4a7072', B='aacabe', A='8affc8', S='34585a', C='e6dcc0', E='8affc8',
                                        X1='6a4a30', X2='f4f0e4', X4='1c1a20'),
    dict(Sail=True, LongSnout=True, GlowEyes=True, TailLen=1.15, Mast=True), head_scale=1.15)
# Candy Land
add('GummyKing', 'Biped', 24, dict(M='e8484e', B='ffc4cc', A='ffd23a', S='ff7f8e', I='ffd23a',
                                   X1='ffcf3a', X2='3ad8ff', X3='7ae07a', X4='6aa8ff', X5='d9a020', X6='ffffff'),
    dict(BigHead=True, Stripes=True, Bulk=1.12, Crown='gold', Sprinkles=True), head_scale=1.2, ef=1.2)
add('SirJawbreaker', 'Quad', 18, dict(M='ff9cc8', B='fff0f6', A='e05a9a', C='8ae0ff', H='ffffff', HT='ff4a6a', I='ffd23a',
                                      X1='ff3a4a', X2='ffffff', X3='ffd23a', X4='6ae06a', X5='8a6aff'),
    dict(Plates=True, Club=True, LowBody=True, CandyCanes=True, Jawbreaker=True), hf=1.0, head_scale=1.05)
# Toy Box
add('WindupTyrant', 'Biped', 24, dict(M='3a7ae0', B='ffd84a', A='e8402a', S='ffd84a', I='ffd23a', X1='f0c030', X3='e8402a', X5='9a9aa6'),
    dict(BigHead=True, Stripes=True, Bulk=1.08, WindKey=True), head_scale=1.2, ef=1.2)
add('BoingoBronto', 'Sauropod', 34, dict(M='ff8a3a', B='fff0c0', A='3a7ae0', S='3a7ae0', I='ffd23a', X1='e8402a', X2='3a7ae0', X3='ffd84a'),
    dict(Stripes=True, Beanie=True), head_scale=1.7)
# Ice Age
add('FrostbiteMammoth', 'Quad', 22, dict(M='9a6a48', B='c8a07a', A='5a3a28', I='7ae0ff', E='7ae0ff',
                                         X1='7a5236', X2='f2f8ff', X3='f4ecd8', X5='cfeeff', X6='ffffff'),
    dict(Mammoth=True, GlowEyes=True, BackSpikes=('X5', 'X6', 0.13, 3)), hf=1.15, head_scale=1.1)
add('Frostwing', 'Flyer', 30, dict(M='b8dcf2', B='f2fbff', A='6ae0ff', C='e8f8ff', K='d0ecff', W='8fd0f0', WE='5aa8e0', E='6ae8ff',
                                   X5='e6f8ff', X6='ffffff'),
    dict(Crest='Back', GlowEyes=True, Neck=1.8, WingIcicles=True, BackSpikes=('X5', 'X6', 0.10, 3)), head_scale=1.15)
# Magma Fields
add('VolcanoRex', 'Biped', 28, dict(M='6a4a42', B='a8704c', A='ff7a1e', S='ff8a2a', H='3a2a28', HT='ffb040', E='ffb03a',
                                    X1='8a7468', X2='aa968a', GX='ff8a20'),
    dict(BigHead=True, BrowRidges=True, Horns=2, GlowCracks=True, GlowEyes=True, Volcano=True, Bulk=1.1), head_scale=1.1)
add('ObsidianTrike', 'Quad', 20, dict(M='36303a', B='5e5058', A='ff7a1e', S='ff7a1e', C='3e3646', H='ff9a3a', HT='ffd080', E='ffb03a',
                                      X5='2a2430', X6='ff9a3a'),
    dict(Frill=True, Horns=3, GlowCracks=True, GlowEyes=True, BackSpikes=('X5', 'X6', 0.12, 4)))

# ---------------------------------------------------------------- v135 biome creatures (not dinosaurs): creature_kit.py
# form = the creature_kit builder (the game form in Config/Dinos is Quad / Flyer / Biped)
def creature(name, form, size, col, traits=None, **kw):
    add(name, form, size, col, traits, creature=True, **kw)


# Fernwood Jungle
creature('Glyptodon', 'Glyptodon', 10, dict(M='b08a5e', B='e6d2a8', A='6a4a30', C='e6c890', H='efe3c4', I='ffc22e'))
creature('Smilodon', 'Sabre', 8, dict(M='e3aa5c', B='f7e8c8', A='8a5a30', S='8a5428', I='c8ff3a'))
# Candy Land
creature('GummyBear', 'Gummy', 9, dict(M='ff5a6a', B='ffb8c0', A='c8303c', I='5ad0ff', X3='ffeef0'))
creature('JellyBat', 'Bat', 6, dict(M='a85ee2', B='dcb6ff', A='5a2a90', W='ff8ad8', WE='d04aa8', I='ff5ad0'))
# Toy Box
creature('SqueakyToad', 'Toad', 7, dict(M='5ad04a', B='ffe45a', A='2e7a2a', S='2e8a2a', I='ffd23a',
                                        X1='ffd23a', X2='ff7a9a', X3='ffffff', X5='9a9aa6'))
creature('TinRobot', 'Robot', 10, dict(M='b8c6d4', B='eef2f6', A='e8402a', C='3a7ae0', E='ff4a3a', GX='ffd84a',
                                       X1='ffd23a', X2='e8402a', X3='ffffff', X5='8a8a96'))
# Ice Age
creature('WoollyRhino', 'Rhino', 12, dict(M='b8835a', B='e2c49a', A='5a3a28', H='f4ecd8', HT='ffffff', I='e8a838',
                                          X1='dcae7a', X2='f2f8ff'))
creature('Yeti', 'Yeti', 12, dict(M='d8e4f2', B='a8dcff', A='5a8ab0', H='c8d0dc', HT='ffffff', I='5ad0ff', CL='3a4a5a'))
# Magma Fields
creature('EmberHog', 'Hog', 9, dict(M='86685c', B='e0a070', A='ff7a1e', S='ff8a2a', H='f2e6c8', HT='ffffff', E='ffd04a'))
creature('MagmaGolem', 'Golem', 13, dict(M='72666e', B='a8704c', A='ff7a1e', S='ff8a2a', E='ffd060', GX='ffb03a', GT='ff8a20'))

# ---------------------------------------------------------------- quad day roster
add('Triceratops', 'Quad', 14, dict(M='a39470', B='ddd1ae', A='d0583c', C='d0583c', K='5a4a3a', I='e8a838'),
    dict(Frill=True, Horns=3, Stripes=True))
add('Ankylosaurus', 'Quad', 12, dict(M='a08c64', B='d8caa4', A='6a5a48', C='7a6448', H='efe3c4', K='6a5a48', I='e8a838'),
    dict(Plates=True, Club=True, LowBody=True), hf=1.0, head_scale=1.0)

# ---------------------------------------------------------------- v178 survival run: the Stalker's pack and the wild dinos
# (run_kit.py). The game form in Config/Dinos: raptors + robes = Biped, everything else = Quad
def runner(name, form, size, col, traits=None, **kw):
    add(name, form, size, col, traits, creature=True, run=True, **kw)


HUSK = dict(M='4a4070', B='352d50', A='8a4cff', S='4a4070', H='6a5a80', HT='ff3340', E='ff2b36', G='9a5cff', GX='ff3340', CL='d8d2ea',
            X1='a5824e', X2='b8323f', X3='7c2230', X4='1b1728', X5='ece2ca', X6='c6b896')
runner('HuskPup', 'HuskRaptor', 2.4, HUSK, dict(Husk=True, Slim=True, SlimF=0.9, HornSize=0.75, TailLen=0.8), lite=True, head_scale=1.35, look_z=0.95, hf=0.9)
runner('HuskRunner', 'HuskRaptor', 3.9, HUSK, dict(Husk=True, Slim=True, Claws=True, HornSize=1.0, Points=3), head_scale=1.2, look_z=1.0)
runner('HuskHunter', 'HuskRaptor', 4.8, HUSK, dict(Husk=True, SlimF=0.9, Claws=True, HornSize=1.25, Points=4, Spikes=1.35, Cape=True), head_scale=1.15, look_z=1.0)
runner('HuskThrower', 'HuskRobe', 5.4, HUSK, dict(Husk=True), head_scale=1.15, look_z=0.62, ortho=2.4)
runner('HuskWitch', 'HuskRobe', 5.8, HUSK, dict(Husk=True, Witch=True), head_scale=1.1, look_z=0.8, ortho=2.6)
runner('HuskBrute', 'HuskBrute', 7.4, HUSK, dict(Husk=True), head_scale=1.1, look_z=0.62, ortho=2.8)

# v179: the wild ones are dinosaurs, each with its own job in a run
runner('Microceratus', 'Quad', 2.5, dict(M='d9a24e', B='fbeecb', A='8a5a2c', S='a8702f', C='f0c468', H='fff2d6', K='7a5230', I='5a3a1c'),
       dict(Frill=True, Stripes=True, CheekHorns=True), lite=True, head_scale=1.45, look_z=0.6, ortho=3.0)
runner('Ouranosaurus', 'Biped', 3.7, dict(M='5fae86', B='f3ecc4', A='e8743a', S='3f8a68', C='f0873c', K='e9c98a', I='f2b23a'),
       dict(Duck=True, Neck=0.95, Sail=True, Stripes=True, Bulk=1.05), teeth=False, head_scale=1.25, look_z=0.95)
runner('Styracosaurus', 'Quad', 4.0, dict(M='c9674a', B='f2d9b0', A='7a3428', S='9c4634', C='f0b64c', H='fff4dc', HT='ffffff', K='5a3a2a', I='ffd23a'),
       dict(Frill=True, CrownFrill=True, Stripes=True), head_scale=1.2, look_z=0.62)
runner('Deinonychus', 'Biped', 3.5, dict(M='3f88a0', B='f0e8cc', A='24505f', S='245a6e', C='ff8a34', I='ffe14a'),
       dict(Slim=True, SlimF=0.9, Feathers=True, Claws=True, Stripes=True, Wings='Plain'), head_scale=1.25, look_z=1.0)
runner('Stegosaurus', 'Quad', 5.6, dict(M='7f9a4c', B='e8e2b0', A='4f6630', S='5f7a38', C='ee7a3a', H='f4ead0', HT='ffd9a0', K='54442e', I='ffc22e'),
       dict(Kites=True, Stripes=True), hf=0.95, head_scale=1.15, look_z=0.75)
runner('MoonRaptor', 'Biped', 2.9, dict(M='8fb2ea', B='ffffff', A='4a5f9e', S='6a86cc', C='5a74d6', E='5fe3ff', G='7ae8ff', I='5fe3ff'),
       dict(Slim=True, Feathers=True, GlowEyes=True, Wings='Glow', TailLen=1.05), head_scale=1.35, look_z=1.05)

# ---------------------------------------------------------------- v180 the night bosses of a run (run_kit.py): one body and one light each
def boss(name, form, size, light, eye, col=None, traits=None, **kw):
    runner(name, form, size, {**HUSK, **dict(G=light, GX=light, HT=light, E=eye, A=light, C='c6b896'), **(col or {})}, dict(Husk=True, **(traits or {})), **kw)


boss('HuskKing', 'HuskTyrant', 9, 'ff7a2a', 'ffb03a', dict(M='4d3f52', B='3a2f40', X1='e0b040'), dict(BigHead=True, Bulk=1.12, HornSize=1.15, Points=4, King=True, SkullW=0.15),
     head_scale=1.12, look_z=1.05, ortho=4.4)
boss('HuskHorn', 'HuskBeast', 9, '4affb0', '8affd0', dict(M='3f4a5c', B='2f3646', H='ece2ca'), dict(Frill=True, Horns=3, HornSize=0, Rider=True, Hood=False), hf=1.35,
     head_scale=1.12, look_z=0.75, ortho=4.2)
boss('HuskSail', 'HuskTyrant', 9, 'ff3a5a', 'ff5a6a', dict(M='4a3a48', B='352a36', C='b8323f'), dict(Sail=True, HornSize=0.7, Points=3, Snout=0.42, TailLen=1.15, Wreck=True, Bulk=1.05), hf=1.15,
     head_scale=1.12, look_z=1.05, ortho=4.6)
boss('HuskTomb', 'HuskBeast', 9, '5ab4ff', '9ad4ff', dict(M='454b5a', B='333846', X4='5a6070', X1='4a4236'), dict(LowBody=True, Club=True, HornSize=1.1, Points=3, Graves=True, SkullW=0.16), hf=1.15,
     head_scale=1.12, look_z=0.62, ortho=4.2)
boss('HuskBone', 'HuskBeast', 9, 'b06aff', 'd0a0ff', dict(M='4a4468', B='352d50', X1='3a3454', X3='ece2ca'), dict(Mammoth=True, HornSize=0, Bones=True, Hood=False, SkullW=0.17), hf=1.25,
     head_scale=1.1, look_z=0.85, ortho=4.4)
boss('HuskLord', 'HuskLord', 9, 'ffc23a', 'ffe07a', dict(M='2e2840', B='221d30', X2='8e1f33', X3='5a1626'), dict(Witch=True), head_scale=1.12, look_z=0.85, ortho=3.4)

# ---------------------------------------------------------------- v180 the people of a run (people_kit.py). Not in Config/Dinos: PlaceSetup rigs them
def person(name, form, size, col, traits=None, **kw):
    add(name, form, size, col, traits, creature=True, people=True, **kw)


DOC = dict(A='8a90a0', X4='4a3630', X5='aab2be', X6='f6f2e8', HT='ffffff')
person('DocRosa', 'Doc', 4.3, dict(DOC, M='eef2f8', B='f2c8a4', K='dba27e', X1='c4502a', X2='5fa8c4', X3='4a5474', C='e2403c', I='4a9a6a'), dict(Who='Rosa'), head_scale=1.15, look_z=0.66, ortho=2.0)
person('DocFinn', 'Doc', 4.4, dict(DOC, M='b4d4ec', B='bd8a62', K='9c6c48', X1='3c2a22', X2='d8a24a', X3='5a4a3a', C='f0782a', I='c8823a', GX='ffc04a'), dict(Who='Finn'), head_scale=1.15, look_z=0.66, ortho=2.0)
person('DocMei', 'Doc', 4.1, dict(DOC, M='f0dcb4', B='f6d4ae', K='dcaa82', X1='24222c', X2='6a9a5a', X3='3e5668', C='ffc22e', I='5a3a26', GX='fff0a8'), dict(Who='Mei'), head_scale=1.15, look_z=0.66, ortho=2.0)
person('DocOtto', 'Doc', 4.2, dict(DOC, M='c8e4c0', B='f0c0a0', K='d49a7c', X1='f4f4f8', X2='f4eee0', X3='6a4a5a', C='8a4ab8', I='4a86c4', GX='9ae8ff'), dict(Who='Otto'), head_scale=1.15, look_z=0.72, ortho=2.2)
person('OldTrader', 'Trader', 4.5, dict(M='3fa39a', B='f4e2b8', A='e8743a', S='8a5c38', C='f0643a', K='f0b040', I='ffc22e', CL='fff0d0', GX='ffd060',
                                      X1='b8323f', X2='f2c04a', X3='a8703e', X4='4a342c', X5='e8c04a', X6='fbf0d6'), {}, head_scale=1.1, look_y=0.1, look_z=0.72, ortho=2.6)
