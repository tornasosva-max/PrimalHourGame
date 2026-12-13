-- Levels (v138): the Explorer Level, one number for the whole account (1 to 40).
--
-- Everything gives Explorer XP: kills and captures (the same XP they give your class), mining, fishing,
-- exploring, supply drops, nights, bosses, contracts and the Journey. Every few levels a new biome opens
-- with new gear (PROGRESSION_PLAN.md). Class levels stay, but the UI calls them CLASS RANK.
--
-- Server: LevelService (XP, levels, unlocks), BiomeLockService (locked biomes), JourneyService (what to
-- do next), RebirthService (Level 40). Client: HUD (LV chip), LevelUI (level-up and unlock cards),
-- BiomeLockController (gateway barriers), MapApp (locks), ShopKit (locked shop cards).

local Weapons = require(script.Parent.Weapons)
local Gadgets = require(script.Parent.Gadgets)
local Vehicles = require(script.Parent.Vehicles)
local Classes = require(script.Parent.Classes)
local Fishing = require(script.Parent.Fishing)
local Mining = require(script.Parent.Mining)
local Biomes = require(script.Parent.Biomes)

local Levels = {}

Levels.Max = 40

-- XP to go from level L to L+1 (index L). A table, not a formula, so each unlock can be tuned on its own.
-- Roughly: Shipwreck Bay after ~10 minutes, Candy Land ~30 min, Toy Box ~1 h, Ice Age ~2 h, Magma
-- ~3.5 h, Level 30 ~10 h, Level 40 ~18 h on a first run (rebirth bonuses make later runs much faster).
Levels.XPToNext = {
	1000, 1500, 1500, 1700, 1800, -- 1-5   (Shipwreck Bay at 3, Candy Land at 6)
	2600, 2900, 3100, 3400, -- 6-9   (Toy Box at 10)
	4200, 4500, 4800, 5100, 5400, -- 10-14 (Ice Age at 15)
	9600, 10300, 10800, 11400, 11900, -- 15-19 (Magma Fields at 20)
	18000, 19200, 20400, 21600, 22800, 24000, 25200, 26400, 27600, 28500, -- 20-29
	30000, 31300, 32600, 34000, 35400, 36800, 38200, 39600, 41000, 42000, -- 30-39
}

function Levels.XPFor(level: number): number
	return Levels.XPToNext[level] or 0
end

-- Total XP from level 1 up to (the start of) `level`.
function Levels.TotalTo(level: number): number
	local t = 0
	for l = 1, math.min(level, Levels.Max) - 1 do
		t += Levels.XPToNext[l]
	end
	return t
end

-- Biomes ----------------------------------------------------------------------------------------------
-- The level a biome opens at. The Fracture has no level: it opens the first time you help beat a Magma
-- night boss (FractureBosses). Biomes you had already been to before v138 stay open whatever your level.
Levels.Biomes = {
	Outpost = 1,
	Fernwood = 1,
	Riverbend = 3, -- Shipwreck Bay
	TarPits = 6, -- Candy Land
	Redstone = 10, -- Toy Box
	Mirelight = 15, -- Ice Age
	Cinder = 20, -- Magma Fields
}
Levels.BiomeOrder = { "Fernwood", "Riverbend", "TarPits", "Redstone", "Mirelight", "Cinder" }
Levels.FractureBosses = { VolcanoRex = true, ObsidianTrike = true }
-- one colour per biome (level cards, map locks, gateway barriers)
Levels.BiomeColors = {
	Outpost = Color3.fromRGB(200, 170, 110),
	Fernwood = Color3.fromRGB(95, 200, 85),
	Riverbend = Color3.fromRGB(55, 165, 235),
	TarPits = Color3.fromRGB(255, 120, 200),
	Redstone = Color3.fromRGB(255, 150, 50),
	Mirelight = Color3.fromRGB(140, 215, 255),
	Cinder = Color3.fromRGB(255, 95, 40),
	Fracture = Color3.fromRGB(185, 110, 255),
}

function Levels.BiomeName(biome: string): string
	local b = Biomes.List[biome]
	return if b then b.DisplayName else biome
end

-- What each level gives. Items = shop ids (weapons, gadgets, vehicles, classes, rods, pickaxes, forge
-- recipes): the level only opens the shop slot, prices stay the same. Features = extra lines for the card.
Levels.Unlocks = {
	-- v143: every biome brings its own weapons (Config.Weapons Biome); they open over the biome's levels
	[2] = { Items = { "ThornBow", "BeehiveLauncher", "FossilBrush" }, Features = { "Daily Contracts" } },
	[3] = { Biome = "Riverbend", Items = { "ReedRod", "Blunderbuss", "LullabyConch", "SwampAirboat" }, Features = { "Shipwreck weapons!", "Fishing!", "Capture sleeping dinos", "Drowned Grotto cave" } },
	[4] = { Items = { "AnchorSmasher", "SkippingCannon", "IronPick", "MudRunner", "MotionScanner" } },
	[5] = { Items = { "SharkHarpoon", "BoneRod", "FieldMedic", "ScentMask" }, Features = { "Dino Nursery" } },
	[6] = { Biome = "TarPits", Items = { "GumballBouncer", "LollipopHammer", "SapphirePick", "Wrangler" }, Features = { "Candy weapons!", "Gumdrop Caverns", "Play as Predator dinos" } },
	[7] = { Items = { "JellyBeanBlaster" } },
	[8] = { Items = { "CandyBomb", "RangerJeep", "Wingsuit", "DinoCall" } },
	[10] = { Biome = "Redstone", Items = { "DartStorm", "AmethystPick", "GeodeCarbine", "PaleoEngineer", "NightVision" }, Features = { "Toy weapons!", "Toy Chest Vaults", "Play as Mutant dinos" } },
	[11] = { Items = { "SpringPunch" } },
	[12] = { Items = { "BottleRocket", "ObsidianRod", "Tracker", "GrappleHook" } },
	[13] = { Items = { "WindUpWalker" } },
	[15] = { Biome = "Mirelight", Items = { "GlacierLance", "SunstonePick", "PrismScatter", "HaulerTruck" }, Features = { "Ice weapons!", "Frostbite Caverns (Voidcrystal!)", "Play as Apex dinos" } },
	[16] = { Items = { "BlizzardCannon" } },
	[17] = { Items = { "FrostbiteGreatsword" } },
	[18] = { Items = { "AuroraBeam", "AmberRod" } },
	[20] = { Biome = "Cinder", Items = { "MoltenCoreRifle", "VoidPick", "SunstoneSaber", "PyroVulcanist" }, Features = { "Magma weapons!", "The Magma Depths", "Lava fishing", "Play as Magma dinos" } },
	[21] = { Items = { "VolcanoGreataxe" } },
	[22] = { Items = { "DragonsBreath" } },
	[24] = { Items = { "ApexHunter", "MeteorMortar", "LeviathanRod" } },
	[28] = { Items = { "Chronoshifter", "VoidheartRailgun" } },
	[32] = { Items = { "Beastmaster" } },
	[36] = { Features = { "Veteran Explorer title" } },
	[40] = { Features = { "MAX LEVEL: gold Legend title", "REBIRTH unlocked: trade your run for Rebirth Tokens" } },
}

-- Flat id -> level gate, built from Unlocks (every shop id in the game is unique).
Levels.Gates = {} :: { [string]: number }
for level, u in Levels.Unlocks do
	for _, id in u.Items or {} do
		Levels.Gates[id] = level
	end
end

-- Features gated by level (not shop items)
Levels.Features = {
	Contracts = 2,
	Nursery = 5,
}

-- The level an id unlocks at (1 = always open).
function Levels.GateFor(id: string?): number
	return if id then Levels.Gates[id] or 1 else 1
end

-- Display name of any gated id (for cards and messages).
function Levels.ItemName(id: string): string
	if Weapons.List[id] then
		return Weapons.List[id].Name
	elseif Gadgets[id] then
		return Gadgets[id].Name
	elseif Vehicles.List[id] then
		return Vehicles.List[id].Name or id
	elseif Classes.List[id] then
		return Classes.List[id].Name
	elseif Fishing.Rods[id] then
		return Fishing.Rods[id].Name
	elseif Mining.Pickaxes[id] then
		return Mining.Pickaxes[id].Name
	end
	return id
end

function Levels.LockText(level: number): string
	return `Unlocks at Level {level}`
end

-- Dino Mode: strong dinos wait for your level (by Config.Dinos Danger). Species that only live in the
-- Magma Fields wait for Level 20 whatever their danger.
Levels.DinoDanger = { Docile = 1, Territorial = 1, Predator = 6, Mutant = 10, Apex = 15 }
Levels.MagmaOnlyLevel = 20

-- The Explorer Level a species becomes playable at in Dino Mode.
function Levels.DinoLevel(species: string): number
	local Dinos = require(script.Parent.Dinos)
	local def = Dinos.List[species]
	if not def then
		return 1
	end
	local level = Levels.DinoDanger[def.Danger] or 1
	-- where it lives: its biomes, or (cave dinos) the caves it lives in
	local homes = {}
	for _, b in (type(def.Biomes) == "table" and def.Biomes) or {} do
		table.insert(homes, b)
	end
	if #homes == 0 then
		for _, c in Mining.Caves do
			for _, e in c.Dinos or {} do
				if e.Id == species then
					table.insert(homes, c.Biome)
				end
			end
		end
	end
	if #homes > 0 then
		local magmaOnly = true
		for _, b in homes do
			if b ~= "Cinder" then
				magmaOnly = false
			end
		end
		if magmaOnly then
			level = math.max(level, Levels.MagmaOnlyLevel)
		end
	end
	return level
end

-- XP sources ---------------------------------------------------------------------------------------------
-- Kills and captures give the same XP they give your class (Payout x Config.Dinos.XPPerCredit).
Levels.XP = {
	OreMult = 4, -- Config.Mining ore XP x this (Ironstone 24 ... Voidcrystal 480)
	Fish = { Junk = 2, Common = 15, Uncommon = 30, Rare = 70, Epic = 160, Legendary = 400, Mythic = 600 },
	Material = 20, -- a fishing material on the line
	Treasure = 60,
	BossMaterial = 300,
	FishGun = 300,
	Fossil = 40,
	Amber = 40,
	Egg = 60,
	Landmark = 100,
	FieldLog = 60,
	Cave = 150,
	Guardian = 800, -- a cave Elder beaten
	SupplyDrop = 80,
	NightSurvived = 300,
	Boss = { 1500, 1800, 2200, 2600, 3000 }, -- helping beat a night boss, by biome tier
	Contract = 400,
	Weekly = 1000,
	Revive = 50,
}

-- What to say while you wait for a level (Journey tracker, level cards)
Levels.Tips = {
	"Hunt at night: XP x1.75!",
	"A Blood Moon doubles all XP.",
	"Mining and fishing give XP too.",
	"Find landmarks, caves and Field Logs for big XP.",
	"Daily Contracts pay 400 XP each.",
	"Help beat a night boss for thousands of XP.",
}

return Levels
