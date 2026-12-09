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

# ---------------------------------------------------------------- quad day roster
add('Triceratops', 'Quad', 14, dict(M='a39470', B='ddd1ae', A='d0583c', C='d0583c', K='5a4a3a', I='e8a838'),
    dict(Frill=True, Horns=3, Stripes=True))
add('Ankylosaurus', 'Quad', 12, dict(M='a08c64', B='d8caa4', A='6a5a48', C='7a6448', H='efe3c4', K='6a5a48', I='e8a838'),
    dict(Plates=True, Club=True, LowBody=True), hf=1.0, head_scale=1.0)
