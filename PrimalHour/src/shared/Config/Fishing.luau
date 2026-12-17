-- Fishing (v107): what you can catch, the rods, and how a catch is rolled.
--
-- Stand at a river / swamp (Water) or at the lava in the Magma Fields (Lava) with a rod and press B
-- (or tap FISH). Wait for the bite, hook it, then win the reel minigame.
--   * Fish go in your fish bag (profile Fishing.Fish) and sell for Credits at a Fishing Hut.
--   * Fishing materials (Config.Loot.Materials, Fishing = true) craft rods (here) and armour
--     (Loot.Armor, at the Crafting Station).
--   * VERY rarely: a night boss' signature material, or a fishing-only gun (Rare / Legendary / Mythic).
-- Better rods raise your Luck (rarer fish, more materials, better treasure and gun odds) and bite faster.
-- Lava fishing needs a Heatproof rod (Obsidian Rod or better).

local Fishing = {}

-- Fish --------------------------------------------------------------------------------------------
-- Price = Credits each at a Fishing Hut. Difficulty 1..6 = how wild it is on the line.
Fishing.Fish = {
	-- water (rivers + Mirelight swamp)
	PebbleMinnow = { Name = "Pebble Minnow", Zone = "Water", Rarity = "Common", Price = 8, Difficulty = 1, Desc = "A tiny silver fish. Every angler's first catch." },
	MudSkipper = { Name = "Mud Skipper", Zone = "Water", Rarity = "Common", Price = 12, Difficulty = 1.5, Desc = "Hops out of the water to say hi." },
	SpottedGar = { Name = "Spotted Gar", Zone = "Water", Rarity = "Uncommon", Price = 30, Difficulty = 2.5, Desc = "Long, spotty and full of needle teeth." },
	Armorfish = { Name = "Bony Armorfish", Zone = "Water", Rarity = "Uncommon", Price = 40, Difficulty = 2.5, Desc = "Wears a helmet made of its own bones." },
	Coelacanth = { Name = "Coelacanth", Zone = "Water", Rarity = "Rare", Price = 110, Difficulty = 3.5, Desc = "A living fossil with lumpy little leg-fins." },
	GlowgillEel = { Name = "Glowgill Eel", Zone = "Water", Rarity = "Rare", Price = 140, Difficulty = 4, Desc = "Glows in the dark. Wiggles even harder." },
	Dunkleosteus = { Name = "Dunkleosteus", Zone = "Water", Rarity = "Epic", Price = 380, Difficulty = 5, Desc = "An armoured monster fish with a jaw like scissors." },
	TitanSturgeon = { Name = "Titan Sturgeon", Zone = "Water", Rarity = "Legendary", Price = 1100, Difficulty = 6, Desc = "A golden giant older than the dinosaurs." },
	SoggyBoot = { Name = "Soggy Boot", Zone = "Water", Rarity = "Junk", Price = 2, Difficulty = 0.5, Desc = "Someone lost this. It smells." },
	-- lava (Magma Fields)
	EmberMinnow = { Name = "Ember Minnow", Zone = "Lava", Rarity = "Common", Price = 22, Difficulty = 1.5, Desc = "A little fish that swims in fire." },
	CinderEel = { Name = "Cinder Eel", Zone = "Lava", Rarity = "Uncommon", Price = 60, Difficulty = 3, Desc = "Hot, slippery and grumpy." },
	MagmaPuffer = { Name = "Magma Puffer", Zone = "Lava", Rarity = "Rare", Price = 180, Difficulty = 4, Desc = "Puffs up into a spiky ball of lava." },
	ObsidianPike = { Name = "Obsidian Pike", Zone = "Lava", Rarity = "Epic", Price = 520, Difficulty = 5, Desc = "Black glass scales and a burning tail." },
	PhoenixKoi = { Name = "Phoenix Koi", Zone = "Lava", Rarity = "Legendary", Price = 1600, Difficulty = 6, Desc = "Said to be reborn every time the volcano erupts." },
	MeltedHelmet = { Name = "Melted Helmet", Zone = "Lava", Rarity = "Junk", Price = 3, Difficulty = 0.5, Desc = "A ranger's helmet. Very, very well done." },
}

Fishing.FishOrder = {
	"PebbleMinnow", "MudSkipper", "SpottedGar", "Armorfish", "Coelacanth", "GlowgillEel", "Dunkleosteus", "TitanSturgeon", "SoggyBoot",
	"EmberMinnow", "CinderEel", "MagmaPuffer", "ObsidianPike", "PhoenixKoi", "MeltedHelmet",
}

-- v159 SIZES, GOLDEN FISH and the FISH BOOK ---------------------------------------------------------
-- Every fish comes up a different size: Size 0.6 (tiny) .. 1.9 (a TROPHY). Kg = the species' normal
-- weight x Size^3 (twice as long = eight times as heavy). A TROPHY pays a bonus on the spot.
-- About 1 in 40 fish (more with a lucky rod) is GOLDEN: it shines gold and pays Amber right away.
-- The Fish Book (profile Fishing.Book[id] = { Kg, Gold }) pays for every new species and remembers
-- your biggest one of each; every few species there's a big bonus.
Fishing.Kg = {
	PebbleMinnow = 0.3, MudSkipper = 0.9, SpottedGar = 5, Armorfish = 7, Coelacanth = 45, GlowgillEel = 12,
	Dunkleosteus = 320, TitanSturgeon = 700, SoggyBoot = 1.2,
	EmberMinnow = 0.4, CinderEel = 9, MagmaPuffer = 4, ObsidianPike = 140, PhoenixKoi = 95, MeltedHelmet = 2.5,
}
-- how big the 3D fish is compared to the others (FishModels), so a minnow looks tiny and a sturgeon huge
Fishing.ModelScale = {
	PebbleMinnow = 0.75, MudSkipper = 0.95, SpottedGar = 1.05, Armorfish = 1, Coelacanth = 1, GlowgillEel = 0.95,
	Dunkleosteus = 1.05, TitanSturgeon = 1.15, EmberMinnow = 0.8, CinderEel = 0.95, MagmaPuffer = 0.9,
	ObsidianPike = 1, PhoenixKoi = 1,
}
Fishing.Trophy = 1.4 -- Size this big or more = TROPHY
Fishing.TrophyPay = 1.5 -- TROPHY bonus = Price x Size x this (Credits)
Fishing.GoldenChance = 0.025 -- x sqrt(rod luck)
Fishing.GoldenAmber = { Common = 6, Uncommon = 10, Rare = 18, Epic = 35, Legendary = 80 }
Fishing.GoldenPay = 3 -- and Price x this in Credits
Fishing.BookReward = {
	Junk = { Credits = 25 }, Common = { Credits = 60 }, Uncommon = { Credits = 150, Amber = 4 },
	Rare = { Credits = 400, Amber = 12 }, Epic = { Credits = 1200, Amber = 35 }, Legendary = { Credits = 4000, Amber = 100 },
}
Fishing.BookMilestones = {
	{ At = 5, Credits = 1000, Amber = 25 },
	{ At = 10, Credits = 3000, Amber = 60 },
	{ At = 15, Credits = 10000, Amber = 150 },
}

-- A random size: mostly 0.65..1.3, now and then a TROPHY (1.4..1.9)
function Fishing.RollSize(rng: Random, luck: number?): number
	if rng:NextNumber() < 0.06 * math.sqrt(luck or 1) then
		return 1.4 + rng:NextNumber() ^ 1.5 * 0.5
	end
	return 0.65 + rng:NextNumber() ^ 1.4 * 0.65
end

function Fishing.KgOf(id: string, size: number): number
	local kg = (Fishing.Kg[id] or 1) * size ^ 3
	return if kg >= 10 then math.floor(kg + 0.5) else math.floor(kg * 10 + 0.5) / 10
end

function Fishing.SizeWord(size: number): string
	return if size >= Fishing.Trophy then "TROPHY" elseif size >= 1.15 then "BIG" elseif size < 0.8 then "TINY" else ""
end

function Fishing.KgText(kg: number): string
	return if kg >= 10 then `{math.floor(kg + 0.5)} kg` else string.format("%.1f kg", kg)
end

-- What can come up on the line. Weights are % per catch with a Luck 1 rod.
-- Luck multiplies the rare rows (Treasure, BossMaterial, guns) and boosts rare fish.
Fishing.Catch = {
	Fish = 72,
	Material = 18,
	Junk = 5,
	Treasure = 4,
	BossMaterial = 0.4, -- REALLY rare: a night boss' signature material
	GunRare = 0.6, -- Reef Repeater
	GunLegendary = 0.15, -- Riptide Rifle
	GunMythic = 0.03, -- Leviathan Railgun (about 1 in 3,300 with a Reed Rod, ~1 in 1,000 with the Leviathan Rod)
}

-- Fish rarity weights (within the Fish row). Luck^Boost multiplies each.
Fishing.FishRarity = {
	Common = { Weight = 55, Boost = 0 },
	Uncommon = { Weight = 28, Boost = 0.6 },
	Rare = { Weight = 12, Boost = 1.1 },
	Epic = { Weight = 4, Boost = 1.6 },
	Legendary = { Weight = 1, Boost = 2.1 },
}

-- Fishing materials per zone: { id, weight, min, max }
Fishing.Materials = {
	Water = { { "FishBone", 50, 1, 3 }, { "ShimmerScale", 32, 1, 2 }, { "RiverPearl", 14, 1, 1 }, { "LeviathanScale", 1.2, 1, 1 } },
	Lava = { { "FishBone", 30, 1, 3 }, { "MoltenScale", 45, 1, 2 }, { "MagmaPearl", 9, 1, 1 }, { "LeviathanScale", 1.5, 1, 1 } },
}

-- Night-boss materials you can (very rarely) fish up
Fishing.BossMaterials = {
	Water = { "LureCrystal", "KingFang", "ColossusPlate", "ShadowPelt", "IronShell", "WraithVeil" },
	Lava = { "EmberScale", "MagmaHorn" },
}

-- Sunken treasure (a chest): Credits always, sometimes Amber / Shards
Fishing.Treasure = { Credits = { 60, 220 }, AmberChance = 0.5, Amber = { 4, 14 }, ShardChance = 0.2, Shards = { 2, 6 } }
Fishing.LavaTreasureBonus = 1.5 -- lava chests are worth more

-- Fishing-only guns (Config.Weapons, FishDrop)
Fishing.Guns = { GunRare = "ReefRepeater", GunLegendary = "RiptideRifle", GunMythic = "LeviathanRailgun" }
Fishing.GunShards = { GunRare = 15, GunLegendary = 40, GunMythic = 100 } -- a duplicate turns into Fossil Shards

-- Minigame difficulty for things that aren't fish (v110: much gentler - the RARE part is getting the
-- bite, not winning the reel; younger players should land a mythic once it's on the line)
Fishing.Difficulty = { Material = 1.5, Treasure = 2, BossMaterial = 3, GunRare = 2.5, GunLegendary = 3.2, GunMythic = 3.8 }

-- Rods ------------------------------------------------------------------------------------------------
-- Luck: rare-catch multiplier. Bite: wait-time multiplier (lower = faster bites). Reel: catch-bar size.
-- Buy = Credits at a Fishing Hut (only the Reed Rod). Cost = materials (+ Credits) to craft at a hut.
Fishing.Rods = {
	ReedRod = { Name = "Reed Rod", Rarity = "Common", Luck = 1, Bite = 1, Reel = 1, Buy = 250,
		Desc = "A bendy reed with a string on it. It works!", Color = Color3.fromRGB(170, 190, 90) },
	BoneRod = { Name = "Bone Rod", Rarity = "Uncommon", Luck = 1.35, Bite = 0.85, Reel = 1.1,
		Cost = { FishBone = 12, Bone = 6, Hide = 4, Credits = 1500 },
		Desc = "A dino rib with a fish-bone reel. Bites come quicker.", Color = Color3.fromRGB(240, 232, 210) },
	ObsidianRod = { Name = "Obsidian Rod", Rarity = "Rare", Luck = 1.7, Bite = 0.8, Reel = 1.15, Heatproof = true,
		Cost = { ShimmerScale = 12, RiverPearl = 2, Scrap = 8, Credits = 5000 },
		Desc = "Volcanic glass. HEATPROOF: lets you fish in lava!", Color = Color3.fromRGB(60, 50, 75) },
	AmberRod = { Name = "Amber Rod", Rarity = "Epic", Luck = 2.3, Bite = 0.7, Reel = 1.25, Heatproof = true,
		Cost = { RiverPearl = 5, MoltenScale = 10, AncientResin = 6, Credits = 15000 },
		Desc = "Glowing amber all the way down. Rare fish love it.", Color = Color3.fromRGB(240, 150, 30) },
	LeviathanRod = { Name = "Leviathan Rod", Rarity = "Legendary", Luck = 3.2, Bite = 0.55, Reel = 1.35, Heatproof = true,
		Cost = { LeviathanScale = 3, MagmaPearl = 3, RiverPearl = 8, Credits = 40000 },
		Desc = "Made from the scales of the deep. The best rod in the valley.", Color = Color3.fromRGB(50, 170, 200) },

	-- Rebirth rods (v139): only from the Rebirth shop (Config.Rebirth). They fish as the best normal rod of
	-- your Explorer Level plus their Boost, and are always heatproof. The numbers below are what they do
	-- from Level 24 on (Fishing.RodFor gives the real ones). Not sold, not in RodOrder.
	RiftRod = { Name = "Rift Rod", Rarity = "Rebirth", Rebirth = true, Luck = 3.68, Bite = 0.51, Reel = 1.4, Heatproof = true,
		Boost = { Luck = 1.15, Bite = 0.92, Reel = 0.05 },
		Desc = "Hooks fish from another time. The best rod of your level, with 15% more luck. Heatproof.", Color = Color3.fromRGB(70, 235, 255) },
	EternityRod = { Name = "Eternity Rod", Rarity = "Rebirth", Rebirth = true, Luck = 4.48, Bite = 0.47, Reel = 1.47, Heatproof = true,
		Boost = { Luck = 1.4, Bite = 0.85, Reel = 0.12 },
		Desc = "The best rod of your level with 40% more luck, quicker bites and a bigger catch bar. Heatproof.", Color = Color3.fromRGB(255, 205, 80) },
}
Fishing.RodOrder = { "ReedRod", "BoneRod", "ObsidianRod", "AmberRod", "LeviathanRod" }

-- A rod as it works for a player of this Explorer Level (rebirth rods grow with the level).
function Fishing.RodFor(rodId: string?, level: number?): any
	local def = rodId and Fishing.Rods[rodId]
	if def and def.Rebirth then
		return require(script.Parent.Rebirth).Rod(rodId :: string, level or 1)
	end
	return def
end

-- Timing --------------------------------------------------------------------------------------------
Fishing.CastRange = { Min = 6, Max = 26 } -- how far in front of you the bobber lands
Fishing.MaxCastDistance = 40 -- server check: bobber to player
Fishing.BiteTime = { 3, 9 } -- seconds to a bite (x rod Bite)
Fishing.HookWindow = 1.6 -- seconds to hook it once it bites
Fishing.MaxReelTime = 45
Fishing.HutRange = 26 -- stand this close to a Fishing Hut to sell / buy / craft

Fishing.RarityRank = { Junk = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 }

-- Rolling -------------------------------------------------------------------------------------------

local function pickWeighted(rows: { any }, weightOf: (any) -> number, rng: Random): any
	local total = 0
	for _, r in rows do
		total += weightOf(r)
	end
	local pick = rng:NextNumber() * total
	for _, r in rows do
		pick -= weightOf(r)
		if pick <= 0 then
			return r
		end
	end
	return rows[#rows]
end

-- Category weights for a zone + rod luck: { { key, weight } }
function Fishing.CategoryWeights(luck: number): { { any } }
	local c = Fishing.Catch
	return {
		{ "Fish", c.Fish },
		{ "Material", c.Material * math.sqrt(luck) },
		{ "Junk", c.Junk / luck },
		{ "Treasure", c.Treasure * luck },
		{ "BossMaterial", c.BossMaterial * luck },
		{ "GunRare", c.GunRare * luck },
		{ "GunLegendary", c.GunLegendary * luck },
		{ "GunMythic", c.GunMythic * luck },
	}
end

-- Rolls one catch. Returns { Kind, Id, Amount, Rarity, Difficulty }.
--   Kind: "Fish" | "Material" | "Treasure" | "Gun"
function Fishing.Roll(zone: string, luck: number, rng: Random?)
	rng = rng or Random.new()
	local cat = pickWeighted(Fishing.CategoryWeights(luck), function(r)
		return r[2]
	end, rng)[1]

	if cat == "Fish" or cat == "Junk" then
		local list = {}
		for id, f in Fishing.Fish do
			if f.Zone == zone and ((cat == "Junk") == (f.Rarity == "Junk")) then
				table.insert(list, id)
			end
		end
		table.sort(list)
		local id = pickWeighted(list, function(fid)
			local f = Fishing.Fish[fid]
			local r = Fishing.FishRarity[f.Rarity]
			return if r then r.Weight * luck ^ r.Boost else 1
		end, rng)
		local f = Fishing.Fish[id]
		return { Kind = "Fish", Id = id, Amount = 1, Rarity = f.Rarity, Difficulty = f.Difficulty }
	elseif cat == "Material" then
		local row = pickWeighted(Fishing.Materials[zone] or Fishing.Materials.Water, function(r)
			-- luck favours the rare materials (later rows)
			return r[2] * (if r[2] < 20 then luck else 1)
		end, rng)
		return { Kind = "Material", Id = row[1], Amount = rng:NextInteger(row[3], row[4]), Rarity = "Material", Difficulty = Fishing.Difficulty.Material }
	elseif cat == "Treasure" then
		return { Kind = "Treasure", Id = "SunkenChest", Amount = 1, Rarity = "Rare", Difficulty = Fishing.Difficulty.Treasure }
	elseif cat == "BossMaterial" then
		local list = Fishing.BossMaterials[zone] or Fishing.BossMaterials.Water
		return { Kind = "Material", Id = list[rng:NextInteger(1, #list)], Amount = 1, Rarity = "Epic", Difficulty = Fishing.Difficulty.BossMaterial, Boss = true }
	else
		local rarity = if cat == "GunRare" then "Rare" elseif cat == "GunLegendary" then "Legendary" else "Mythic"
		return { Kind = "Gun", Id = Fishing.Guns[cat], Amount = 1, Rarity = rarity, Difficulty = Fishing.Difficulty[cat], Tier = cat }
	end
end

-- Chance (0..1) of each category for a rod, for the shop's odds panel.
function Fishing.Odds(luck: number): { [string]: number }
	local rows = Fishing.CategoryWeights(luck)
	local total = 0
	for _, r in rows do
		total += r[2]
	end
	local out = {}
	for _, r in rows do
		out[r[1]] = r[2] / total
	end
	return out
end

-- Water / lava zone and its surface height at (x, z), or nil on dry land. (Server and client agree.)
-- v110: asks the REAL terrain (a ray straight down) instead of trusting the world maths alone -
-- camps, roads and terrain edits fill some "maths water" in, and you could fish on dry grass.
local terrainOnly: RaycastParams? = nil
function Fishing.ZoneAt(x: number, z: number): (string?, number?)
	local WorldShape = require(script.Parent.Parent.Modules.WorldShape)
	if not terrainOnly then
		terrainOnly = RaycastParams.new()
		terrainOnly.FilterType = Enum.RaycastFilterType.Include
		terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
		terrainOnly.IgnoreWater = false
	end
	-- v121: lava is Neon blocks laid exactly where the maths says (WorldShape.IsLava)
	if WorldShape.IsLava(x, z) then
		return "Lava", WorldShape.Height(x, z) -- (v133: volcano lava sits higher than the lake)
	end
	local h = WorldShape.Height(x, z)
	local hit = workspace:Raycast(Vector3.new(x, h + 60, z), Vector3.new(0, -120, 0), terrainOnly :: RaycastParams)
	if not hit then
		return nil, nil
	end
	if hit.Material == Enum.Material.Water then
		return "Water", hit.Position.Y
	end
	return nil, nil
end

-- Where the two Fishing Huts stand (built by build/FishingBuilder; shown on the map).
--   Pos     floor point of the hut (x, z; y is the ground)
--   Facing  direction from the hut toward the water / lava
--   Dock    how far the dock reaches toward the water / lava
Fishing.Spots = {
	-- (v110) moved north of the Riverbend camp's east gate so the path from the gate stays open
	{ Id = "River", Name = "FISHING HUT", Pos = Vector2.new(-570, 356), Facing = Vector2.new(1, 0), Dock = 40 },
	-- on the bank of the lava river that runs east from the lava lake toward the Cinder camp
	{ Id = "Lava", Name = "LAVA DOCK", Pos = Vector2.new(100, -864), Facing = Vector2.new(0, 1), Dock = 28 },
}

-- The closest Fishing Hut counter to a position, or nil when none is within HutRange.
function Fishing.NearHut(position: Vector3): Instance?
	for _, m in game:GetService("CollectionService"):GetTagged("FishingHut") do
		local p = if m:IsA("BasePart") then m.Position elseif m:IsA("Model") then m:GetPivot().Position else nil
		if p and (p - position).Magnitude <= Fishing.HutRange then
			return m
		end
	end
	return nil
end

return Fishing
