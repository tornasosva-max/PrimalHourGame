-- 24 landmarks. Pos = X/Z in studs (Y comes from the terrain). Kind picks the builder
-- archetype in ServerStorage.Build.WorldBuilder. Radius = discovery distance.

local Landmarks = {
	{ Id = "BrokenClocktower", Name = "Broken Clocktower", Biome = "Fernwood", Pos = Vector2.new(-130, 540), Kind = "Clocktower", Reward = 150, Flavor = "Its hands spin backward when nobody watches." },
	{ Id = "Bonefield", Name = "Bonefield", Biome = "Fernwood", Pos = Vector2.new(160, 380), Kind = "Bonefield", Reward = 150, Flavor = "Something big ate well here. Repeatedly." },
	{ Id = "CanopyRelay", Name = "Canopy Relay Mast", Biome = "Fernwood", Pos = Vector2.new(-60, 240), Kind = "Mast", Reward = 150, Flavor = "Chronos' first radio mast, now a nest for something with claws." },
	{ Id = "FernCathedral", Name = "Fern Cathedral", Biome = "Fernwood", Pos = Vector2.new(210, 620), Kind = "FernCathedral", Reward = 200, Flavor = "Ferns tall enough to hide a herd." },
	-- v124: Shipwreck Bay (Ids kept for saved discoveries)
	{ Id = "SunkenRover", Name = "The Wrecked Galleon", Biome = "Riverbend", Pos = Vector2.new(-574, 150), Kind = "Galleon", Reward = 250, Flavor = "Forty cannons, zero pirates. Something with fins lives in the hold." },
	{ Id = "SandbarGraveyard", Name = "Skull Rock", Biome = "Riverbend", Pos = Vector2.new(-470, 450), Kind = "SkullRock", Reward = 250, Flavor = "Gold in its teeth. Don't wake the ape with the hat." },
	{ Id = "DeltaWeir", Name = "The Old Lighthouse", Biome = "Riverbend", Pos = Vector2.new(-566, 650), Kind = "Lighthouse", Reward = 250, Flavor = "It lights itself every night. Nobody knows who for." },
	-- v122: the fantasy biomes' landmarks (Ids kept for saved discoveries; Kind = Blender hero piece)
	{ Id = "HollowTitanSkeleton", Name = "Rock Candy Titan", Biome = "TarPits", Pos = Vector2.new(650, 300), Kind = "CandyTitan", Reward = 400, Flavor = "Ribs of rock candy, tall as a church. It still hums." },
	{ Id = "MethaneChimney", Name = "Soda Geyser", Biome = "TarPits", Pos = Vector2.new(790, 460), Kind = "SodaGeyser", Reward = 350, Flavor = "Fizzy. Explosive. Don't bring the flare gun." },
	{ Id = "DrownedDig", Name = "Cookie Dig Site", Biome = "TarPits", Pos = Vector2.new(520, 510), Kind = "CookieDig", Reward = 350, Flavor = "Chronos tools, half-sunk in melted chocolate." },
	{ Id = "NestingCliffs", Name = "Toy Castle", Biome = "Redstone", Pos = Vector2.new(-820, -560), Kind = "ToyCastle", Reward = 400, Flavor = "Building-block towers. Pteranodons nest on the turrets. Look up. Then run." },
	{ Id = "RopeBridgeRun", Name = "Train Track Run", Biome = "Redstone", Pos = Vector2.new(-540, -350), Kind = "ToyTrain", Reward = 350, Flavor = "A toy railway between the towers. The train still runs. Sometimes." },
	{ Id = "EchoSlot", Name = "Domino Arch", Biome = "Redstone", Pos = Vector2.new(-700, -240), Kind = "DominoArch", Reward = 350, Flavor = "Giant dominoes, all standing. Don't push the first one." },
	{ Id = "RedMesaBeacon", Name = "Rocket Beacon", Biome = "Redstone", Pos = Vector2.new(-450, -610), Kind = "ToyRocket", Reward = 400, Flavor = "A wind-up rocket still blinking for a team that never returned." },
	{ Id = "LanternGrove", Name = "Crystal Grove", Biome = "Mirelight", Pos = Vector2.new(490, -340), Kind = "CrystalGrove", Reward = 450, Flavor = "The ice crystals glow brighter when you're afraid." },
	{ Id = "DrownedChapel", Name = "Frozen Outpost", Biome = "Mirelight", Pos = Vector2.new(700, -500), Kind = "FrozenOutpost", Reward = 450, Flavor = "Chronos built here first. The ice took it back." },
	{ Id = "WraithHollow", Name = "Mammoth Graveyard", Biome = "Mirelight", Pos = Vector2.new(590, -660), Kind = "MammothBones", Reward = 500, Flavor = "Giant tusks frozen in the snow. If someone calls your name, don't answer." },
	{ Id = "EmberFalls", Name = "Ember Falls", Biome = "Cinder", Pos = Vector2.new(-150, -760), Kind = "LavaFall", Reward = 600, Flavor = "A waterfall of lava, glowing all night." },
	{ Id = "ObsidianGarden", Name = "Obsidian Garden", Biome = "Cinder", Pos = Vector2.new(190, -700), Kind = "Obsidian", Reward = 600, Flavor = "Glass flowers, sharp as scalpels." },
	{ Id = "CalderaRim", Name = "Lava Lake Lookout", Biome = "Cinder", Pos = Vector2.new(0, -770), Kind = "Beacon", Reward = 800, Flavor = "The lava lake bubbles below. Something big swims in the heat." },
	{ Id = "AshShelter", Name = "Ash Shelter 7", Biome = "Cinder", Pos = Vector2.new(-230, -800), Kind = "Shelter", Reward = 600, Flavor = "Six shelters before it. None answered." },
	{ Id = "TimeGate", Name = "The Time Gate", Biome = "Outpost", Pos = Vector2.new(78, 930), Kind = "None", Reward = 100, Flavor = "Broken. Sparking. Our only way home." },
	{ Id = "WrongStar", Name = "The Wrong Star", Biome = "Fracture", Pos = Vector2.new(990, -990), Kind = "WrongStar", Reward = 1000, Flavor = "A crashed light from a sky that hasn't happened yet." },
	{ Id = "MirrorBones", Name = "Mirror Bones", Biome = "Fracture", Pos = Vector2.new(1050, -960), Kind = "Bonefield", Reward = 1000, Flavor = "A skeleton of something that will not exist for 60 million years." },
}

for _, l in Landmarks do
	l.Radius = l.Radius or 55
end

return Landmarks
