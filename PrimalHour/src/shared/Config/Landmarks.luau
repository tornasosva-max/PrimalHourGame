-- 24 landmarks. Pos = X/Z in studs (Y comes from the terrain). Kind picks the builder
-- archetype in ServerStorage.Build.WorldBuilder. Radius = discovery distance.

local Landmarks = {
	{ Id = "BrokenClocktower", Name = "Broken Clocktower", Biome = "Fernwood", Pos = Vector2.new(-130, 540), Kind = "Clocktower", Reward = 150, Flavor = "Its hands spin backward when nobody watches." },
	{ Id = "Bonefield", Name = "Bonefield", Biome = "Fernwood", Pos = Vector2.new(160, 380), Kind = "Bonefield", Reward = 150, Flavor = "Something big ate well here. Repeatedly." },
	{ Id = "CanopyRelay", Name = "Canopy Relay Mast", Biome = "Fernwood", Pos = Vector2.new(-60, 240), Kind = "Mast", Reward = 150, Flavor = "Chronos' first radio mast, now a nest for something with claws." },
	{ Id = "FernCathedral", Name = "Fern Cathedral", Biome = "Fernwood", Pos = Vector2.new(210, 620), Kind = "FernCathedral", Reward = 200, Flavor = "Ferns tall enough to hide a herd." },
	{ Id = "SunkenRover", Name = "Sunken Chronos Rover", Biome = "Riverbend", Pos = Vector2.new(-574, 150), Kind = "Rover", Reward = 250, Flavor = "Logbook says: 'Do not stop for the crocodiles.'" },
	{ Id = "SandbarGraveyard", Name = "Sandbar Graveyard", Biome = "Riverbend", Pos = Vector2.new(-470, 450), Kind = "Bonefield", Reward = 250, Flavor = "Every flood washes up a new skeleton." },
	{ Id = "DeltaWeir", Name = "The Old Weir", Biome = "Riverbend", Pos = Vector2.new(-566, 650), Kind = "Weir", Reward = 250, Flavor = "Too old to be ours. Too square to be natural." },
	{ Id = "HollowTitanSkeleton", Name = "Hollow Titan Skeleton", Biome = "TarPits", Pos = Vector2.new(650, 300), Kind = "TitanSkeleton", Reward = 400, Flavor = "Ribs like cathedral arches. Still warm." },
	{ Id = "MethaneChimney", Name = "Methane Chimney", Biome = "TarPits", Pos = Vector2.new(790, 460), Kind = "Chimney", Reward = 350, Flavor = "Don't bring the flare gun." },
	{ Id = "DrownedDig", Name = "Drowned Dig Site", Biome = "TarPits", Pos = Vector2.new(520, 510), Kind = "DigSite", Reward = 350, Flavor = "Chronos tools, half-swallowed by tar." },
	{ Id = "NestingCliffs", Name = "The Nesting Cliffs", Biome = "Redstone", Pos = Vector2.new(-820, -560), Kind = "NestCliff", Reward = 400, Flavor = "Look up. Then run." },
	{ Id = "RopeBridgeRun", Name = "Rope Bridge Run", Biome = "Redstone", Pos = Vector2.new(-540, -350), Kind = "Bridges", Reward = 350, Flavor = "Three bridges, two intact." },
	{ Id = "EchoSlot", Name = "Echo Slot Canyon", Biome = "Redstone", Pos = Vector2.new(-700, -240), Kind = "Arch", Reward = 350, Flavor = "Your footsteps answer a second later. Usually." },
	{ Id = "RedMesaBeacon", Name = "Red Mesa Beacon", Biome = "Redstone", Pos = Vector2.new(-450, -610), Kind = "Beacon", Reward = 400, Flavor = "A survey beacon still blinking for a team that never returned." },
	{ Id = "LanternGrove", Name = "Lantern Grove", Biome = "Mirelight", Pos = Vector2.new(490, -340), Kind = "Grove", Reward = 450, Flavor = "The fungi glow brighter when you're afraid." },
	{ Id = "DrownedChapel", Name = "Drowned Outpost", Biome = "Mirelight", Pos = Vector2.new(700, -500), Kind = "Ruin", Reward = 450, Flavor = "Chronos built here first. The swamp took it back." },
	{ Id = "WraithHollow", Name = "Wraith Hollow", Biome = "Mirelight", Pos = Vector2.new(590, -660), Kind = "Hollow", Reward = 500, Flavor = "If someone calls your name, don't answer." },
	{ Id = "EmberFalls", Name = "Ember Falls", Biome = "Cinder", Pos = Vector2.new(-150, -760), Kind = "LavaFall", Reward = 600, Flavor = "A waterfall of lava, glowing all night." },
	{ Id = "ObsidianGarden", Name = "Obsidian Garden", Biome = "Cinder", Pos = Vector2.new(190, -700), Kind = "Obsidian", Reward = 600, Flavor = "Glass flowers, sharp as scalpels." },
	{ Id = "CalderaRim", Name = "Lava Lake Lookout", Biome = "Cinder", Pos = Vector2.new(0, -770), Kind = "Beacon", Reward = 800, Flavor = "The lava lake bubbles below. Something big swims in the heat." },
	{ Id = "AshShelter", Name = "Ash Shelter 7", Biome = "Cinder", Pos = Vector2.new(-230, -610), Kind = "Shelter", Reward = 600, Flavor = "Six shelters before it. None answered." },
	{ Id = "TimeGate", Name = "The Time Gate", Biome = "Outpost", Pos = Vector2.new(78, 930), Kind = "None", Reward = 100, Flavor = "Broken. Sparking. Our only way home." },
	{ Id = "WrongStar", Name = "The Wrong Star", Biome = "Fracture", Pos = Vector2.new(990, -990), Kind = "WrongStar", Reward = 1000, Flavor = "A crashed light from a sky that hasn't happened yet." },
	{ Id = "MirrorBones", Name = "Mirror Bones", Biome = "Fracture", Pos = Vector2.new(1050, -960), Kind = "Bonefield", Reward = 1000, Flavor = "A skeleton of something that will not exist for 60 million years." },
}

for _, l in Landmarks do
	l.Radius = l.Radius or 55
end

return Landmarks
