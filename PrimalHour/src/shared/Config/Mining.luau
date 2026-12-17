-- Mining (v113): the Deep Mines under the south mountain of the Magma Fields.
--
-- A big maze carved into the mountain (Build.CaveBuilder). Ore veins grow along its walls: the
-- deeper you go, the rarer the ore. Mine them with the strike minigame (MiningUI): every ore drops
-- its own material (Loot.Materials) and has a small chance to drop a Crystal weapon. Rarer ore =
-- better odds, and a better pickaxe adds luck on top.
--
-- Pickaxes come from the Pickaxe Stand at the cave mouth (buy the first ones, craft the rest).
-- Each one has a Power: an ore needs at least its Power to be mined at all.

local Mining = {}

-- Caves (v114): one cave in the mountain wall of every biome (shared by the builder, the server and
-- the client). Each is its own maze. Rarer ore and nastier dinos the more dangerous the biome; the
-- Magma Depths are the biggest and richest of all.
--   Mouth    (x, z) top of the ramp, on the valley floor at the foot of the wall
--   In       direction into the mountain ("N" = -Z, "S" = +Z, "E" = +X, "W" = -X)
--   Start    studs from the mouth to the first row of the maze
--   Cols / Rows   maze size in cells (Cell studs each); Bands = ore by depth; Dinos = who lives there
--   Ambient  the cave's light colour (LightingController)
local WorldShape = require(script.Parent.Parent.Modules.WorldShape)

Mining.Cell = 40 -- maze cell size
Mining.Width = 24 -- corridor width (roomy: v114 was 16)
Mining.Height = 28 -- corridor height

local DIR = { N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1), E = Vector3.new(1, 0, 0), W = Vector3.new(-1, 0, 0) }

Mining.Caves = {
	{
		Id = "MossyHollow", Name = "MOSSY HOLLOW", Biome = "Fernwood", Mouth = Vector2.new(-260, 1000), In = "S", Start = 95,
		Cols = 12, Rows = 8, Seed = 4101, Tier = 1, Chambers = 3,
		Ambient = Color3.fromRGB(120, 150, 120), Crystal = Color3.fromRGB(110, 255, 170),
		Bands = {
			{ Upto = 0.4, Ores = { Ironstone = 75, Jade = 25 } },
			{ Upto = 0.75, Ores = { Ironstone = 45, Jade = 45, Sapphire = 10 } },
			{ Upto = 1.01, Ores = { Jade = 45, Sapphire = 40, Amethyst = 15 } },
		},
		Dinos = { { Id = "Gloomstalker", Weight = 70 }, { Id = "CrystalbackGeodon", Weight = 30, MinDepth = 0.5 } },
	},
	{
		Id = "DrownedGrotto", Name = "DROWNED GROTTO", Biome = "Riverbend", Mouth = Vector2.new(-1000, 120), In = "W", Start = 95,
		Cols = 12, Rows = 8, Seed = 4202, Tier = 2, Chambers = 3,
		Ambient = Color3.fromRGB(110, 140, 170), Crystal = Color3.fromRGB(110, 190, 255),
		Bands = {
			{ Upto = 0.35, Ores = { Ironstone = 60, Jade = 40 } },
			{ Upto = 0.7, Ores = { Jade = 45, Sapphire = 50, Amethyst = 5 } },
			{ Upto = 1.01, Ores = { Sapphire = 60, Amethyst = 35, Sunstone = 5 } },
		},
		Dinos = { { Id = "Grottosuchus", Weight = 45 }, { Id = "Gloomstalker", Weight = 55 } },
	},
	{
		Id = "BonepitCaverns", Name = "GUMDROP CAVERNS", Biome = "TarPits", Mouth = Vector2.new(1000, 330), In = "E", Start = 95,
		Cols = 12, Rows = 8, Seed = 4303, Tier = 3, Chambers = 3,
		Ambient = Color3.fromRGB(150, 130, 110), Crystal = Color3.fromRGB(255, 200, 120),
		Bands = {
			{ Upto = 0.3, Ores = { Ironstone = 50, Jade = 35, Sapphire = 15 } },
			{ Upto = 0.65, Ores = { Jade = 25, Sapphire = 50, Amethyst = 25 } },
			{ Upto = 1.01, Ores = { Sapphire = 30, Amethyst = 55, Sunstone = 15 } },
		},
		Dinos = { { Id = "Tarclaw", Weight = 60 }, { Id = "CrystalbackGeodon", Weight = 40, MinDepth = 0.35 } },
	},
	{
		Id = "RustVaults", Name = "TOY CHEST VAULTS", Biome = "Redstone", Mouth = Vector2.new(-1000, -460), In = "W", Start = 95,
		Cols = 12, Rows = 8, Seed = 4404, Tier = 3, Chambers = 3,
		Ambient = Color3.fromRGB(170, 120, 100), Crystal = Color3.fromRGB(255, 120, 90),
		Bands = {
			{ Upto = 0.3, Ores = { Ironstone = 45, Jade = 30, Sapphire = 25 } },
			{ Upto = 0.65, Ores = { Sapphire = 50, Amethyst = 40, Sunstone = 10 } },
			{ Upto = 1.01, Ores = { Sapphire = 20, Amethyst = 55, Sunstone = 25 } },
		},
		Dinos = { { Id = "Rubyhorn", Weight = 40 }, { Id = "Gloomstalker", Weight = 60 } },
	},
	{
		Id = "GlowrootCaverns", Name = "FROSTBITE CAVERNS", Biome = "Mirelight", Mouth = Vector2.new(1000, -330), In = "E", Start = 95,
		Cols = 12, Rows = 8, Seed = 4505, Tier = 4, Chambers = 3,
		Ambient = Color3.fromRGB(110, 160, 140), Crystal = Color3.fromRGB(150, 255, 200),
		Bands = {
			{ Upto = 0.3, Ores = { Jade = 40, Sapphire = 45, Amethyst = 15 } },
			{ Upto = 0.65, Ores = { Sapphire = 30, Amethyst = 50, Sunstone = 20 } },
			{ Upto = 1.01, Ores = { Amethyst = 45, Sunstone = 45, Voidcrystal = 10 } },
		},
		Dinos = { { Id = "Glowmaw", Weight = 45 }, { Id = "Gloomstalker", Weight = 55 } },
	},
	{
		-- the most dangerous biome: the biggest cave, the best ore, fire-breathing cave dinos
		Id = "MagmaDepths", Name = "THE MAGMA DEPTHS", Biome = "Cinder", Mouth = Vector2.new(48, -1012), In = "N", Start = 84,
		Cols = 20, Rows = 9, Seed = 7311, Tier = 5, Chambers = 5, Main = true,
		Ambient = Color3.fromRGB(170, 110, 100), Crystal = Color3.fromRGB(255, 120, 60),
		Bands = {
			{ Upto = 0.2, Ores = { Ironstone = 30, Jade = 30, Sapphire = 40 } },
			{ Upto = 0.45, Ores = { Sapphire = 35, Amethyst = 50, Sunstone = 15 } },
			{ Upto = 0.7, Ores = { Amethyst = 45, Sunstone = 45, Voidcrystal = 10 } },
			{ Upto = 0.88, Ores = { Amethyst = 25, Sunstone = 50, Voidcrystal = 25 } },
			{ Upto = 1.01, Ores = { Sunstone = 50, Voidcrystal = 50 } },
		},
		Dinos = { { Id = "Emberfang", Weight = 55 }, { Id = "Magmajaw", Weight = 25, MinDepth = 0.35 }, { Id = "CrystalbackGeodon", Weight = 20, MinDepth = 0.5 } },
	},
}

-- Derived frame of every cave: Right / In axes, Floor height, Base = centre of the maze's front edge.
for _, c in Mining.Caves do
	local inDir = DIR[c.In]
	c.InDir = inDir
	c.Right = inDir:Cross(Vector3.yAxis) -- maze columns run along this
	local ground = WorldShape.Height(c.Mouth.X, c.Mouth.Y)
	c.Entrance = Vector3.new(c.Mouth.X, ground, c.Mouth.Y)
	c.Floor = math.floor(ground - 12)
	c.Base = Vector3.new(c.Mouth.X, c.Floor, c.Mouth.Y) + inDir * c.Start
	c.HalfW = c.Cols * Mining.Cell / 2
	c.Depth = c.Rows * Mining.Cell
end
Mining.CaveById = {}
for _, c in Mining.Caves do
	Mining.CaveById[c.Id] = c
end

-- v115 per cave:
--   Find      Credits for discovering it (first time you walk in)
--   Guardian  the Elder that lives in the deepest chamber (GuardianService). Scale = size, Health =
--             its HP, Credits + Ore = what everyone who hurt it gets, Trophy = the name of its trophy.
local EXTRA = {
	MossyHollow = { Find = 250, Guardian = { Species = "Gloomstalker", Name = "Elder Gloomstalker", Scale = 2, Health = 1800, Credits = 1200, Ore = { JadeShard = 10, Sapphire = 3 }, Trophy = "Mossy Fang" } },
	DrownedGrotto = { Find = 400, Guardian = { Species = "Grottosuchus", Name = "Elder Grottosuchus", Scale = 1.5, Health = 2600, Credits = 1800, Ore = { Sapphire = 6, Amethyst = 1 }, Trophy = "Grotto Scale" } },
	BonepitCaverns = { Find = 600, Guardian = { Species = "Tarclaw", Name = "Elder Tarclaw", Scale = 2, Health = 3400, Credits = 2600, Ore = { Sapphire = 4, Amethyst = 4 }, Trophy = "Tar-Black Claw" } },
	RustVaults = { Find = 600, Guardian = { Species = "Rubyhorn", Name = "Elder Rubyhorn", Scale = 1.45, Health = 3600, Credits = 2800, Ore = { Amethyst = 5, Sunstone = 1 }, Trophy = "Ruby Horn" } },
	GlowrootCaverns = { Find = 800, Guardian = { Species = "Glowmaw", Name = "Elder Glowmaw", Scale = 1.7, Health = 4500, Credits = 3800, Ore = { Amethyst = 5, Sunstone = 3 }, Trophy = "Glowing Lure" } },
	MagmaDepths = { Find = 1200, Guardian = { Species = "Magmajaw", Name = "Elder Magmajaw", Scale = 1.35, Health = 7000, Credits = 6000, Ore = { Sunstone = 4, VoidCrystal = 1 }, Trophy = "Magma Heart" } },
}
for id, extra in EXTRA do
	local c = Mining.CaveById[id]
	c.Find = extra.Find
	c.Guardian = extra.Guardian
end
Mining.GuardianRespawn = 600 -- seconds before a beaten Elder comes back
Mining.GuardianPerPlayer = 0.6 -- v116: +60% Elder health for every extra Ranger in its cave
Mining.GuardianLeash = 45 -- v116: studs past its chamber before it storms back home (and heals)

-- v116 Crystal Bloom: every Every[1]..Every[2] seconds one cave blooms for Duration seconds:
-- +Bonus ore per vein, veins regrow in Regrow x the time, and every mined-out vein there grows back.
Mining.Bloom = { Every = { 900, 1500 }, Duration = 240, Bonus = 1, Regrow = 0.25 }

-- v116 a pet out with you in the caves carries this much extra ore, and sniffs out rare veins
Mining.PetPouch = 15
Mining.PetSniff = { Every = 25, Range = 140, MinRarity = 3 } -- Rare+ (Mining.Ores Rarity rank)

-- v116 Hall of Elders. v130: its own pavilion on the east side of the plaza, open side facing the
-- plaza (-X); Center = the middle of its floor at yard level
Mining.Hall = { Center = Vector3.new(92, 23, 925) }

-- v115 Ore Pouch: mined ore goes in your pouch until you take it back to a Pickaxe Stand (just walk
-- up to one). Level 1 is free; upgrade at the stand. AutoSell sells Ironstone + Jade when you deposit.
Mining.Pouches = {
	{ Name = "Leather Pouch", Cap = 30 },
	{ Name = "Miner's Satchel", Cap = 60, Cost = { Credits = 2500 } },
	{ Name = "Ore Backpack", Cap = 120, Cost = { Credits = 9000, IronOre = 20 } },
	{ Name = "Crystal Hauler", Cap = 250, Cost = { Credits = 25000, Sapphire = 10 } },
}
Mining.AutoSellIds = { IronOre = true, JadeShard = true }

-- v115 Headlamps (CaveController reads the character attribute "Headlamp" = level).
Mining.Headlamps = {
	{ Name = "Miner's Lamp", Range = 46, Angle = 70, Brightness = 2.6, Glow = 16 },
	{ Name = "Bright Lamp", Range = 62, Angle = 82, Brightness = 3.1, Glow = 20, Cost = { Credits = 2000 } },
	{ Name = "Floodlamp", Range = 80, Angle = 95, Brightness = 3.6, Glow = 25, Cost = { Credits = 7500, IronOre = 15 } },
	{ Name = "Sunbeam Lamp", Range = 105, Angle = 110, Brightness = 4.3, Glow = 32, Cost = { Credits = 20000, Sunstone = 2 } },
}

-- v115 Strike streak: PERFECT strikes in a row, across veins. Every StreakStep adds +1 ore to the
-- next vein you break (up to StreakMax extra). Any non-perfect strike (or StreakTimeout idle) resets it.
Mining.StreakStep = 5
Mining.StreakMax = 4
Mining.StreakTimeout = 40

-- The cave a position is in (maze, chambers or the lower half of the ramp), or nil.
function Mining.CaveAt(p: Vector3): any
	for _, c in Mining.Caves do
		local d = p - c.Base
		local u, v = d:Dot(c.Right), d:Dot(c.InDir)
		if math.abs(u) < c.HalfW + 40 and v > -c.Start * 0.45 and v < c.Depth + 44 and p.Y < c.Floor + Mining.Height + 30 and p.Y > c.Floor - 30 then
			return c
		end
	end
	return nil
end

function Mining.InCave(p: Vector3): boolean
	return Mining.CaveAt(p) ~= nil
end

-- (old single-cave name kept for anything that still asks)
Mining.Cave = Mining.CaveById.MagmaDepths

-- Ores -----------------------------------------------------------------------------------------------
-- Power = pickaxe power needed. Hits = strikes to break (a PERFECT strike counts double).
-- Zone = sweet-spot width of the strike meter (0..1 of the arc), Speed = needle sweeps per second.
-- Drop = the material it gives (min, max). Weapons = { [weaponId] = chance per ore mined }.
Mining.Ores = {
	Ironstone = {
		Name = "Ironstone", Rarity = "Common", Power = 1, Hits = 4, Zone = 0.2, Speed = 0.75,
		Drop = { "IronOre", 2, 3 }, Price = 12, XP = 6, Respawn = 60,
		Color = Color3.fromRGB(170, 120, 95), Glow = Color3.fromRGB(255, 170, 110), Rock = Color3.fromRGB(75, 70, 72),
		Weapons = { GeodeCarbine = 1 / 1500 },
	},
	Jade = {
		Name = "Jade Vein", Rarity = "Uncommon", Power = 1, Hits = 5, Zone = 0.17, Speed = 0.85,
		Drop = { "JadeShard", 1, 3 }, Price = 25, XP = 10, Respawn = 75,
		Color = Color3.fromRGB(70, 200, 120), Glow = Color3.fromRGB(120, 255, 170), Rock = Color3.fromRGB(60, 72, 66),
		Weapons = { GeodeCarbine = 1 / 600, PrismScatter = 1 / 4000 },
	},
	Sapphire = {
		Name = "Sapphire Cluster", Rarity = "Rare", Power = 2, Hits = 6, Zone = 0.15, Speed = 0.95,
		Drop = { "Sapphire", 1, 2 }, Price = 55, XP = 18, Respawn = 90,
		Color = Color3.fromRGB(50, 110, 255), Glow = Color3.fromRGB(110, 170, 255), Rock = Color3.fromRGB(55, 60, 80),
		Weapons = { GeodeCarbine = 1 / 220, PrismScatter = 1 / 1200, SunstoneSaber = 1 / 7000 },
	},
	Amethyst = {
		Name = "Amethyst Geode", Rarity = "Epic", Power = 3, Hits = 7, Zone = 0.13, Speed = 1.05,
		Drop = { "Amethyst", 1, 2 }, Price = 120, XP = 30, Respawn = 120,
		Color = Color3.fromRGB(165, 70, 240), Glow = Color3.fromRGB(205, 130, 255), Rock = Color3.fromRGB(62, 52, 76),
		Weapons = { GeodeCarbine = 1 / 110, PrismScatter = 1 / 450, SunstoneSaber = 1 / 2600, VoidheartRailgun = 1 / 20000 },
	},
	Sunstone = {
		Name = "Sunstone Heart", Rarity = "Legendary", Power = 4, Hits = 8, Zone = 0.11, Speed = 1.15,
		Drop = { "Sunstone", 1, 2 }, Price = 300, XP = 55, Respawn = 180,
		Color = Color3.fromRGB(255, 190, 40), Glow = Color3.fromRGB(255, 225, 120), Rock = Color3.fromRGB(80, 62, 50),
		Weapons = { PrismScatter = 1 / 180, SunstoneSaber = 1 / 900, VoidheartRailgun = 1 / 6000 },
	},
	Voidcrystal = {
		Name = "Voidcrystal", Rarity = "Mythic", Power = 5, Hits = 10, Zone = 0.09, Speed = 1.3,
		Drop = { "VoidCrystal", 1, 1 }, Price = 900, XP = 120, Respawn = 300,
		Color = Color3.fromRGB(255, 60, 170), Glow = Color3.fromRGB(255, 120, 220), Rock = Color3.fromRGB(40, 28, 52),
		Weapons = { SunstoneSaber = 1 / 300, VoidheartRailgun = 1 / 1500 },
	},
}
Mining.OreOrder = { "Ironstone", "Jade", "Sapphire", "Amethyst", "Sunstone", "Voidcrystal" }

-- v159 GEODES: now and then a vein you break drops a GEODE (rarer ore = more often). Take it to a
-- Pickaxe Stand and crack it open for a random prize (profile Mining.Geodes = how many you carry).
Mining.GeodeChance = { Ironstone = 0.05, Jade = 0.06, Sapphire = 0.08, Amethyst = 0.1, Sunstone = 0.12, Voidcrystal = 0.16 }
Mining.GeodeMax = 25 -- you can carry this many
Mining.GeodePrizes = {
	{ Kind = "Credits", Weight = 42, Min = 80, Max = 260 },
	{ Kind = "Amber", Weight = 24, Min = 4, Max = 12 },
	{ Kind = "Ore", Weight = 18 },
	{ Kind = "FossilShards", Weight = 10, Min = 3, Max = 8 },
	{ Kind = "Jackpot", Weight = 5, Min = 25, Max = 50 }, -- a big pile of Amber
	{ Kind = "Weapon", Weight = 1, Id = "GeodeCarbine", Shards = 30 }, -- (Shards if you already have it)
}
Mining.GeodeOre = { { "IronOre", 4, 8 }, { "JadeShard", 3, 6 }, { "Sapphire", 2, 4 }, { "Amethyst", 1, 3 }, { "Sunstone", 1, 2 } }

-- Which ores grow at a given maze depth (0 = the entrance, 1 = the deepest point): each cave's Bands.
Mining.DepthBands = Mining.CaveById.MagmaDepths.Bands

-- Strike results (MiningUI): damage dealt to the ore.
Mining.Strike = { Perfect = 2, Good = 1, Miss = 0 }
Mining.ComboBonus = 3 -- 3 PERFECTs in a row = +1 extra ore
Mining.MinStrikeGap = 0.3 -- seconds between strikes (server)
Mining.SessionTime = 45 -- the vein closes up if you leave it this long

-- Pickaxes ---------------------------------------------------------------------------------------------
-- Power = best ore it can mine. Luck multiplies the weapon chances. Zone widens the sweet spot,
-- Damage is added to every GOOD/PERFECT strike. Buy = Credits; Cost = crafting materials.
Mining.Pickaxes = {
	StonePick = {
		Name = "Stone Pick", Rarity = "Common", Power = 1, Luck = 1, Zone = 0, Damage = 0, Buy = 0,
		Desc = "A rock lashed to a stick. Mines Ironstone and Jade.",
		Head = Color3.fromRGB(120, 115, 110), Glow = nil,
	},
	IronPick = {
		Name = "Iron Pickaxe", Rarity = "Uncommon", Power = 2, Luck = 1.15, Zone = 0.02, Damage = 0, Buy = 3500,
		Desc = "A real miner's pick. Cracks Sapphire.",
		Head = Color3.fromRGB(165, 170, 178), Glow = nil,
	},
	SapphirePick = {
		Name = "Sapphire Pickaxe", Rarity = "Rare", Power = 3, Luck = 1.35, Zone = 0.03, Damage = 0,
		Cost = { IronOre = 25, Sapphire = 8, Credits = 9000 },
		Desc = "Blue crystal edge. Breaks into Amethyst geodes.",
		Head = Color3.fromRGB(60, 120, 255), Glow = Color3.fromRGB(120, 180, 255),
	},
	AmethystPick = {
		Name = "Amethyst Pickaxe", Rarity = "Epic", Power = 4, Luck = 1.6, Zone = 0.04, Damage = 1,
		Cost = { Sapphire = 12, Amethyst = 10, JadeShard = 15, Credits = 22000 },
		Desc = "Hums when it's near Sunstone. +1 damage per strike.",
		Head = Color3.fromRGB(170, 80, 245), Glow = Color3.fromRGB(210, 140, 255),
	},
	SunstonePick = {
		Name = "Sunstone Pickaxe", Rarity = "Legendary", Power = 5, Luck = 2, Zone = 0.05, Damage = 1,
		Cost = { Sunstone = 10, Amethyst = 14, IronOre = 40, Credits = 45000 },
		Desc = "Glows like a little sun. The only pick that can crack Voidcrystal.",
		Head = Color3.fromRGB(255, 195, 50), Glow = Color3.fromRGB(255, 230, 130),
	},
	VoidPick = {
		Name = "Voidbreaker", Rarity = "Mythic", Power = 5, Luck = 2.75, Zone = 0.07, Damage = 2,
		Cost = { VoidCrystal = 6, Sunstone = 12, Amethyst = 20, Credits = 90000 },
		Desc = "The best pick there is. Huge luck, +2 damage per strike.",
		Head = Color3.fromRGB(255, 70, 180), Glow = Color3.fromRGB(255, 140, 230),
	},

	-- Rebirth picks (v139): only from the Rebirth shop (Config.Rebirth). They work as the best normal pick
	-- of your Explorer Level (so they mine your level's best ore) plus their Boost. The numbers below are
	-- what they do from Level 20 on (Mining.PickFor gives the real ones). Not sold, not in PickaxeOrder.
	RiftPick = {
		Name = "Rift Pick", Rarity = "Rebirth", Rebirth = true, Power = 5, Luck = 3.16, Zone = 0.08, Damage = 2,
		Boost = { Luck = 1.15, Zone = 0.01, Damage = 0 },
		Desc = "Cuts through time. Always as good as the best pick of your level, with 15% more luck.",
		Head = Color3.fromRGB(70, 235, 255), Glow = Color3.fromRGB(170, 245, 255),
	},
	EternityPick = {
		Name = "Eternity Pick", Rarity = "Rebirth", Rebirth = true, Power = 5, Luck = 3.85, Zone = 0.09, Damage = 3,
		Boost = { Luck = 1.4, Zone = 0.02, Damage = 1 },
		Desc = "The best pick of your level with 40% more luck, a wider sweet spot and +1 damage per strike.",
		Head = Color3.fromRGB(255, 205, 80), Glow = Color3.fromRGB(255, 240, 160),
	},
}
Mining.PickaxeOrder = { "StonePick", "IronPick", "SapphirePick", "AmethystPick", "SunstonePick", "VoidPick" }

-- A pickaxe as it works for a player of this Explorer Level (rebirth picks grow with the level).
function Mining.PickFor(pickId: string?, level: number?): any
	local def = pickId and Mining.Pickaxes[pickId]
	if def and def.Rebirth then
		return require(script.Parent.Rebirth).Pick(pickId :: string, level or 1)
	end
	return def
end

-- Crystal weapons: tough to craft at the Pickaxe Stand's forge, or a lucky drop from ore.
Mining.WeaponRecipes = {
	GeodeCarbine = { IronOre = 40, JadeShard = 25, Sapphire = 6, Credits = 15000 },
	PrismScatter = { JadeShard = 40, Sapphire = 18, Amethyst = 10, Credits = 35000 },
	SunstoneSaber = { Sapphire = 25, Amethyst = 22, Sunstone = 14, Credits = 70000 },
	VoidheartRailgun = { Amethyst = 35, Sunstone = 25, VoidCrystal = 12, Credits = 150000 },
}
Mining.WeaponOrder = { "GeodeCarbine", "PrismScatter", "SunstoneSaber", "VoidheartRailgun" }
Mining.DuplicateShards = { Rare = 15, Epic = 30, Legendary = 60, Mythic = 120 } -- a weapon you already own

-- Kits the forge makes out of ore (Config.Consumables ids). Gives = how many (capped at MaxStack).
Mining.Kits = {
	{ Id = "FencePost", Gives = 2, Cost = { IronOre = 6 } },
	{ Id = "Flashbang", Gives = 2, Cost = { IronOre = 3, JadeShard = 2 } },
	{ Id = "MedSyringe", Gives = 2, Cost = { JadeShard = 3, IronOre = 1 } },
	{ Id = "Adrenaline", Gives = 1, Cost = { Sapphire = 1, JadeShard = 2 } },
	{ Id = "AutoTurret", Gives = 1, Cost = { IronOre = 14, Sapphire = 2 } },
}

-- The Pickaxe Stand at the cave mouth (CaveBuilder puts it there; tagged "PickaxeStand").
Mining.StandRange = 26
function Mining.NearStand(position: Vector3): boolean
	for _, m in game:GetService("CollectionService"):GetTagged("PickaxeStand") do
		if m:IsA("Model") and m.PrimaryPart and (m.PrimaryPart.Position - position).Magnitude <= Mining.StandRange then
			return true
		end
	end
	return false
end

-- Total weapon chance of an ore with a pickaxe, per weapon (for the UI).
function Mining.WeaponChances(oreId: string, pickId: string?, level: number?): { [string]: number }
	local ore = Mining.Ores[oreId]
	local pick = Mining.PickFor(pickId, level)
	local luck = pick and pick.Luck or 1
	local out = {}
	for wid, c in ore and ore.Weapons or {} do
		out[wid] = math.min(1, c * luck)
	end
	return out
end

return Mining
