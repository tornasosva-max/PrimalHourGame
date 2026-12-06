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

-- Cave layout (shared by the builder, the server and the client) -----------------------------------
Mining.Cave = {
	Min = Vector2.new(-448, -1416), -- maze area (x, z)
	Max = Vector2.new(448, -1096),
	Cell = 32,
	Floor = 12, -- maze floor height
	Height = 20, -- corridor height
	Width = 16, -- corridor width
	Entrance = Vector3.new(48, 33, -1012), -- top of the ramp, on the Magma Fields
	Seed = 7311,
}

-- True when a position is inside the mines (maze, chambers or the lower half of the ramp).
function Mining.InCave(p: Vector3): boolean
	local c = Mining.Cave
	return p.X > c.Min.X - 40 and p.X < c.Max.X + 40 and p.Z < c.Max.Y + 18 and p.Z > c.Min.Y - 40 and p.Y < c.Floor + 46
end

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

-- Which ores grow at a given maze depth (0 = the entrance, 1 = the deepest point). Weights.
Mining.DepthBands = {
	{ Upto = 0.18, Ores = { Ironstone = 75, Jade = 25 } },
	{ Upto = 0.38, Ores = { Ironstone = 35, Jade = 45, Sapphire = 20 } },
	{ Upto = 0.58, Ores = { Jade = 30, Sapphire = 50, Amethyst = 20 } },
	{ Upto = 0.78, Ores = { Sapphire = 35, Amethyst = 50, Sunstone = 15 } },
	{ Upto = 0.92, Ores = { Amethyst = 50, Sunstone = 40, Voidcrystal = 10 } },
	{ Upto = 1.01, Ores = { Sunstone = 55, Voidcrystal = 45 } },
}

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
}
Mining.PickaxeOrder = { "StonePick", "IronPick", "SapphirePick", "AmethystPick", "SunstonePick", "VoidPick" }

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
function Mining.WeaponChances(oreId: string, pickId: string?): { [string]: number }
	local ore = Mining.Ores[oreId]
	local pick = pickId and Mining.Pickaxes[pickId]
	local luck = pick and pick.Luck or 1
	local out = {}
	for wid, c in ore and ore.Weapons or {} do
		out[wid] = math.min(1, c * luck)
	end
	return out
end

return Mining
