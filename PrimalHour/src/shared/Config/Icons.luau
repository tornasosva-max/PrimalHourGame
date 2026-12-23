-- Every picture in the game (v167: tools/blender/icon_studio.py renders each one as a glossy 3D toy,
-- tools/pack_icons.py puts them on sheets of 6 x 6 cells of 170 px). Use Icons.UIImage / ItemImage /
-- ClassImage / SkillImage to point an ImageLabel at the right cell.

local Icons = {
	Sheets = {
		"rbxassetid://124683101964420",
		"rbxassetid://117747506520643",
		"rbxassetid://117704545567627",
		"rbxassetid://92048183162569",
		"rbxassetid://108972923930627",
		"rbxassetid://79590293188228",
		"rbxassetid://85864022515869",
	},
	-- v168 comic-book attack sprites (tools/paint_dino_fx.py; used by Controllers/DinoFx). White art with ink.
	DinoFx = {
		Jaw = "rbxassetid://84025446931997", -- 1024x512 upper jaw (turn it over for the lower one)
		Claws = "rbxassetid://71143317331623",
		ClawsIn = "rbxassetid://113254731963033",
		Pow = "rbxassetid://105457839904863",
		PowIn = "rbxassetid://102541481901098",
		Shout = "rbxassetid://104918306279056", -- jagged ring
		Swoosh = "rbxassetid://82324503707940", -- 1024 tail crescent, seen from above
		SwooshIn = "rbxassetid://110508852412217",
		SpeedLines = "rbxassetid://135511626380833", -- 1024x576 round the screen edge
		Puff = "rbxassetid://107350729267778",
	},
	HexFill = "rbxassetid://109423391652186",
	HexRing = "rbxassetid://115475081287262",
	Stripes = "rbxassetid://134644436923585", -- tileable diagonal white stripes
	Pre = {
		Medallion = "rbxassetid://138152581592604", -- 256 round button (icon backdrop), tinted
		Claws = "rbxassetid://78974889968118", -- 128 three claw slashes
		-- v167 comic-arcade kit (tools/paint_ui_kit.py): white/grey art, tint with ImageColor3
		Card = "rbxassetid://82841911687861", -- 256 card, 9-slice (60,60,196,184)
		Btn = "rbxassetid://134882952207263", -- 256 button with a fat 3D lip, 9-slice (60,60,196,164)
		Window = "rbxassetid://127326334882229", -- 256 window frame, 9-slice (76,76,180,170)
		Soft = "rbxassetid://73149382968100", -- 256 plain rounded box, 9-slice (50,50,206,206)
		Pill = "rbxassetid://76186996018458", -- 128x64 stadium bar, 9-slice (32,31,96,33)
		Ribbon = "rbxassetid://97509078448154", -- 512x128 slanted banner, 9-slice (120,20,392,108)
		Sticker = "rbxassetid://111346473592436", -- 256 star badge
		Burst = "rbxassetid://83812457432140", -- 512 sun rays, fading out
		Glow = "rbxassetid://112884307594948", -- 256 soft round glow
		Dots = "rbxassetid://110110894190509", -- 512x128 comic dots, shrinking downwards
		StripesWide = "rbxassetid://77527465808127", -- 128 wide diagonal stripes (tile)
		Pattern = "rbxassetid://91660979298781", -- 256 footprints and eggs (tile)
		Shine = "rbxassetid://129015235877599",
	},
}

local CELL, COLS = 170, 6
-- what is on each sheet, in order (tools/pack_icons.py prints this)
local ORDER = {
	"Map Journal Armory Gear Garage Skills GeneLab Quests Store Settings Crafting Weapons Gadgets Consumables Backpacks Melee Guns Boss All Bone Leaf Ammonite Footprint Fern Coin Amber Heart Scrap Armor Egg Lock Crown Gem Gift CoinStack Chest",
	"Lightning Ticket Sparkle TwoX Magnet Blueprint Paw Loadouts ThumbsUp Check Close Clock Calendar Fire Skull Revive Bell Keyboard Info Warning Hourglass Speaker DinoHead Target Rocket Trophy Fossil Shard Hide Scales AncientResin ApexTooth KingFang ColossusPlate EmberScale ShadowPelt",
	"LureCrystal IronShell MagmaHorn WraithVeil PrimalCore XP DNA Sun Moon Dusk BloodMoon Dawn Backpack Ammo Unknown PebbleMinnow MudSkipper SpottedGar Armorfish Coelacanth GlowgillEel Dunkleosteus TitanSturgeon SoggyBoot EmberMinnow CinderEel MagmaPuffer ObsidianPike PhoenixKoi MeltedHelmet SunkenChest FishBone ShimmerScale RiverPearl LeviathanScale MoltenScale",
	"MagmaPearl ReedRod BoneRod ObsidianRod AmberRod LeviathanRod ReefRepeater RiptideRifle LeviathanRailgun Fishing LavaFishing IronOre JadeShard Sapphire Amethyst Sunstone VoidCrystal Mining Pickaxe StonePick IronPick SapphirePick AmethystPick SunstonePick VoidPick FencePost Flashbang GeodeCarbine PrismScatter SunstoneSaber VoidheartRailgun MedSyringe Adrenaline AutoTurret OreCart IroncladVest",
	"JadeguardPlate GeodeCuirass SunforgedMail VoidcrystalAegis Nursery RiftPick EternityPick WeaponDamage ScopedDamage ApexDamage UnawareDamage SedationPower CaptureCredits HealthRegen DamageReduction SprintSpeed StaminaRegen ScanRadius Stealth ConsumableHeal UltCharge Ultimate Ranger Wrangler PaleoEngineer Tracker PyroVulcanist ApexHunter Beastmaster RiftRod EternityRod WindupKey SpringCoil MammothTusk FrostFeather HideVest",
	"BonePlate ScaleMail ApexHarness TidescaleVest MagmafinPlate LeviathanScalemail ShadowWeave ColossusBulwark AbyssCarapace WraithShroud KingsMantle IronAegis ClockworkPlate BouncePadding WoollyCoat FrostfeatherMail WarlordPlate CinderMail PrimalWarplate ChronoVest ChronoPlate InfinityArmour Bandage MeatBait FernBundle SmokeBomb TarGrenade TripwireSnare FossilBrush NightVision MotionScanner ScentMask DinoCall GrappleHook FieldSatchel RangerPack",
	"ExpeditionPack HaulerFrame ChronosVault Nest EggCompsognathus EggGallimimus EggVelociraptor EggPachycephalosaurus EggTriceratops EggUtahraptor EggTyrannusRex NestCompsognathus NestGallimimus NestVelociraptor NestPachycephalosaurus NestTriceratops NestUtahraptor NestTyrannusRex AbBite AbShake AbRoar AbTail AbStomp AbCharge AbPounce AbSpit AbFly AbDive AbSnatch AbPack",
}
-- other names for the same picture
local SAME = {
	Credits = "Coin", FieldMedic = "Consumables", RedMoon = "BloodMoon", Inventory = "Chest", Crate = "Gift", Rebirth = "Hourglass",
	MaxHealth = "Heart", GadgetCooldown = "Clock", FireDamage = "Fire", ReviveSpeed = "Revive", Chronoshifter = "Hourglass",
	BleedOutTime = "Hourglass", WeakPointDamage = "Target", PetDamage = "Paw", KillCredits = "CoinStack", XPGain = "XP",
	AmberYield = "Amber", MaxStamina = "Lightning", MeleeDamage = "Melee", RangedDamage = "Ammo", TurretPower = "AutoTurret",
	FossilShards = "Shard", Shards = "Shard", Fossils = "Fossil", Day = "Sun", Night = "Moon", FishingRod = "ReedRod",
}
local where: { [string]: { number } } = {} -- name -> { sheet, x, y }
for sheet, names in ORDER do
	local i = 0
	for name in string.gmatch(names, "%S+") do
		where[name] = { sheet, (i % COLS) * CELL, math.floor(i / COLS) * CELL }
		i += 1
	end
end
for alias, name in SAME do
	where[alias] = where[name]
end

local function set(list: string): { [string]: boolean }
	local out = {}
	for name in string.gmatch(list, "%S+") do
		out[name] = true
	end
	return out
end
-- menu pictures (Icons.UIImage) and pictures of things you can own (Icons.ItemImage). Screens ask
-- HasUI / HasItem to decide between a picture and a 3D model, so the two lists stay apart.
local UI = set(ORDER[1] .. " Inventory Nursery Crate Rebirth Lightning RedMoon Ticket Sparkle TwoX Magnet Blueprint Paw Loadouts ThumbsUp Check Close Clock Calendar Fire Skull Revive Bell Keyboard Info Warning Hourglass Speaker DinoHead Target Rocket Trophy")
local ITEM = set("Credits Amber Fossil Shard Bone Scrap Egg Heart Trophy FossilShards Shards Fossils Day Night FishingRod "
	.. "Hide Scales AncientResin ApexTooth KingFang ColossusPlate EmberScale ShadowPelt "
	.. ORDER[3] .. " " .. ORDER[4]
	.. " JadeguardPlate GeodeCuirass SunforgedMail VoidcrystalAegis RiftPick EternityPick RiftRod EternityRod WindupKey SpringCoil MammothTusk FrostFeather HideVest " .. ORDER[6] .. " " .. ORDER[7])

local function point(label: ImageLabel, name: string, fallback: string)
	local w = where[name] or where[fallback]
	label.Image = Icons.Sheets[w[1]]
	label.ImageRectSize = Vector2.new(CELL, CELL)
	label.ImageRectOffset = Vector2.new(w[2], w[3])
end

-- Points an ImageLabel at one menu picture (by name, e.g. "Armory", "Bone", "Crown").
function Icons.UIImage(label: ImageLabel, name: string)
	point(label, name, "All")
end
function Icons.HasUI(name: string): boolean
	return UI[name] == true
end

-- ... at the picture of a thing: money, cargo, materials, fish, rods, ores, picks, armour, day phases
function Icons.ItemImage(label: ImageLabel, id: string)
	point(label, id, "Unknown")
end
function Icons.HasItem(id: string): boolean
	return ITEM[id] == true
end

function Icons.ClassImage(label: ImageLabel, classId: string)
	point(label, classId, "Ranger")
end

function Icons.SkillImage(label: ImageLabel, stat: string?)
	point(label, stat or "Ultimate", "Ultimate")
end

return Icons
