-- Icon sprite sheets (drawn by tools/paint_icons.py). Use Icons.ClassImage / Icons.SkillImage to
-- point an ImageLabel at the right cell.

local Icons = {
	ClassSheet = "rbxassetid://99700756510035", -- 3x3 grid, 256px cells
	SkillSheet = "rbxassetid://80133957934675", -- 8x4 grid, 128px cells
	HexFill = "rbxassetid://109423391652186",
	HexRing = "rbxassetid://115475081287262",
	-- v94 cartoon UI icons (tools/paint_ui_icons.py): 8x4 grid of 128px full-colour icons
	UISheet = "rbxassetid://124717913769805",
	Stripes = "rbxassetid://134644436923585", -- tileable diagonal white stripes
	-- v95 prehistoric kit (tools/paint_ui_prehistoric.py)
	Pre = {
		BtnStone = "rbxassetid://137598836009128", -- 256x96 grey stone slab, 9-slice (40,30,216,66), tinted
		Frame = "rbxassetid://98014377693369", -- 512x512 stone tablet body, 9-slice (80,80,432,432)
		FossilTile = "rbxassetid://122867722729582", -- 256 tileable dark clay with fossil imprints
		BoneCorner = "rbxassetid://116505708581762", -- 192 top-left bone bracket
		Vine = "rbxassetid://136433437130555", -- 512x128 hanging vine
		Plank = "rbxassetid://138935925817832", -- 512x80 wood plank, 9-slice (48,16,464,64)
		Medallion = "rbxassetid://85254402341686", -- 128 round stone disc (icon backdrop), tinted
		Claws = "rbxassetid://78974889968118", -- 128 three claw slashes
		FernBig = "rbxassetid://85974171901255", -- 256 fern cluster with a bone
		-- v141 cartoon panel kit (tools/paint_ui_v141.py): white/grey art, tint with ImageColor3
		Card = "rbxassetid://90460714819980", -- 256 glossy plastic card, 9-slice (48,48,208,208)
		Pill = "rbxassetid://136853442937787", -- 128x64 stadium bar, 9-slice (32,31,96,33)
		Ribbon = "rbxassetid://116163063495037", -- 512x128 banner with tails, 9-slice (120,20,392,108)
		Sticker = "rbxassetid://135926348300221", -- 256 starburst badge
		Burst = "rbxassetid://103488649156290", -- 512 sunburst rays, fading out
		Glow = "rbxassetid://121879433493269", -- 256 soft round glow
		-- v165: BtnStone, Medallion, Card, Pill, Ribbon and Sticker were repainted by tools/paint_ui_handmade.py
		-- (hand-cut corners, brush ink, dry-brush paint); same sizes and slices as before
		Shine = "rbxassetid://129015235877599", -- 64 two white brush strokes for a card's top-left corner
		-- v155 toy-brick studs (tools/paint_ui_studs.py), white/grey, tinted
		StudSide = "rbxassetid://137954433092567", -- 128x64 stud seen from the front (top edges of bricks)
		StudTop = "rbxassetid://115375571826982", -- 128 stud seen from above (surface tile)
	},
	-- v141 second cartoon icon sheet (tools/paint_ui_v141.py), 8x4 grid of 128px icons
	UISheet2 = "rbxassetid://71237841529008",
}

local UI_ORDER = { "Map", "Journal", "Armory", "Gear", "Garage", "Skills", "GeneLab", "Quests",
	"Store", "Settings", "Inventory", "Crafting", "Weapons", "Gadgets", "Consumables", "Backpacks",
	"Melee", "Guns", "Boss", "All", "Bone", "Leaf", "Ammonite", "Footprint",
	"Fern", "Coin", "Amber", "Heart", "Scrap", "Armor", "Egg", "Lock" }
local uiIndex = {}
for i, id in UI_ORDER do
	uiIndex[id] = i - 1
end
-- names that borrow another icon (v99)
local UI_ALIAS = { Nursery = "Egg", Crate = "Coin", Rebirth = "Ammonite" } -- v139: the spiral of time
for alias, id in UI_ALIAS do
	uiIndex[alias] = uiIndex[id]
end

-- v141 sheet 2: store, rewards and status icons
local UI2_ORDER = { "Crown", "Gem", "Gift", "CoinStack", "Chest", "Lightning", "RedMoon", "Ticket",
	"Sparkle", "TwoX", "Magnet", "Blueprint", "Paw", "Loadouts", "ThumbsUp", "Check",
	"Close", "Clock", "Calendar", "Fire", "Skull", "Revive", "Bell", "Keyboard",
	"Info", "Warning", "Hourglass", "Speaker", "DinoHead", "Target", "Rocket", "Trophy" }
local ui2Index = {}
for i, id in UI2_ORDER do
	ui2Index[id] = i - 1
end

-- Points an ImageLabel at one cartoon UI icon (by name, e.g. "Armory", "Bone", "Crown").
function Icons.UIImage(label: ImageLabel, name: string)
	local i2 = if uiIndex[name] == nil then ui2Index[name] else nil
	if i2 then
		label.Image = Icons.UISheet2
		label.ImageRectSize = Vector2.new(128, 128)
		label.ImageRectOffset = Vector2.new((i2 % 8) * 128, math.floor(i2 / 8) * 128)
		return
	end
	local i = uiIndex[name] or uiIndex.All
	label.Image = Icons.UISheet
	label.ImageRectSize = Vector2.new(128, 128)
	label.ImageRectOffset = Vector2.new((i % 8) * 128, math.floor(i / 8) * 128)
end

function Icons.HasUI(name: string): boolean
	return uiIndex[name] ~= nil or ui2Index[name] ~= nil
end

-- Item pictures (v104, tools/paint_item_icons.py): one unique cartoon icon for everything you can
-- pick up (currencies, cargo, crafting materials, boss trophies) + the day/night phase icons.
Icons.ItemSheet = "rbxassetid://112849884402555" -- 8x4 grid, 128px cells
local ITEM_ORDER = { "Credits", "Amber", "Fossil", "Shard", "Hide", "Bone", "Scales", "AncientResin",
	"ApexTooth", "Scrap", "KingFang", "ColossusPlate", "EmberScale", "ShadowPelt", "LureCrystal", "IronShell",
	"MagmaHorn", "WraithVeil", "PrimalCore", "XP", "Egg", "DNA", "Sun", "Moon",
	"Dusk", "BloodMoon", "Dawn", "Backpack", "Heart", "Ammo", "Trophy", "Unknown" }
local itemIndex = {}
for i, id in ITEM_ORDER do
	itemIndex[id] = i - 1
end
-- other names for the same thing (currency keys, cargo keys, phases)
local ITEM_ALIAS = { FossilShards = "Shard", Shards = "Shard", Fossils = "Fossil", Day = "Sun", Night = "Moon",
	-- v131 night-boss materials without their own picture yet (the chip is tinted by the material colour)
	WindupKey = "Scrap", SpringCoil = "Scrap", MammothTusk = "ApexTooth", FrostFeather = "WraithVeil" }
for alias, id in ITEM_ALIAS do
	itemIndex[alias] = itemIndex[id]
end

-- Fishing pictures (v107, tools/paint_fish_icons.py): every fish, fishing material, rod, fishing gun.
Icons.FishSheet = "rbxassetid://99123570747680" -- 8x4 grid, 128px cells
local FISH_ORDER = { "PebbleMinnow", "MudSkipper", "SpottedGar", "Armorfish", "Coelacanth", "GlowgillEel", "Dunkleosteus", "TitanSturgeon",
	"SoggyBoot", "EmberMinnow", "CinderEel", "MagmaPuffer", "ObsidianPike", "PhoenixKoi", "MeltedHelmet", "SunkenChest",
	"FishBone", "ShimmerScale", "RiverPearl", "LeviathanScale", "MoltenScale", "MagmaPearl", "ReedRod", "BoneRod",
	"ObsidianRod", "AmberRod", "LeviathanRod", "ReefRepeater", "RiptideRifle", "LeviathanRailgun", "Fishing", "LavaFishing" }
local fishIndex = {}
for i, id in FISH_ORDER do
	fishIndex[id] = i - 1
end
fishIndex.FishingRod = fishIndex.ReedRod -- v114 the Fishing Rod tool (utility bar)

-- Mining pictures (v113, tools/paint_mine_icons.py): ore materials, pickaxes, crystal weapons, ore kits, armour.
Icons.MineSheet = "rbxassetid://95007103378846" -- 8x4 grid, 128px cells
local MINE_ORDER = { "IronOre", "JadeShard", "Sapphire", "Amethyst", "Sunstone", "VoidCrystal", "Mining", "Pickaxe",
	"StonePick", "IronPick", "SapphirePick", "AmethystPick", "SunstonePick", "VoidPick", "FencePost", "Flashbang",
	"GeodeCarbine", "PrismScatter", "SunstoneSaber", "VoidheartRailgun", "MedSyringe", "Adrenaline", "AutoTurret", "OreCart",
	"IroncladVest", "JadeguardPlate", "GeodeCuirass", "SunforgedMail", "VoidcrystalAegis" }
local mineIndex = {}
for i, id in MINE_ORDER do
	mineIndex[id] = i - 1
end
-- v139 rebirth picks and rods borrow the closest painted picture (the 3D previews show the real look)
mineIndex.RiftPick = mineIndex.AmethystPick
mineIndex.EternityPick = mineIndex.SunstonePick
fishIndex.RiftRod = fishIndex.ObsidianRod
fishIndex.EternityRod = fishIndex.LeviathanRod

function Icons.ItemImage(label: ImageLabel, id: string)
	local mi = mineIndex[id]
	if mi then
		label.Image = Icons.MineSheet
		label.ImageRectSize = Vector2.new(128, 128)
		label.ImageRectOffset = Vector2.new((mi % 8) * 128, math.floor(mi / 8) * 128)
		return
	end
	local f = fishIndex[id]
	if f then
		label.Image = Icons.FishSheet
		label.ImageRectSize = Vector2.new(128, 128)
		label.ImageRectOffset = Vector2.new((f % 8) * 128, math.floor(f / 8) * 128)
		return
	end
	local i = itemIndex[id] or itemIndex.Unknown
	label.Image = Icons.ItemSheet
	label.ImageRectSize = Vector2.new(128, 128)
	label.ImageRectOffset = Vector2.new((i % 8) * 128, math.floor(i / 8) * 128)
end

function Icons.HasItem(id: string): boolean
	return itemIndex[id] ~= nil or fishIndex[id] ~= nil or mineIndex[id] ~= nil
end

local CLASS_ORDER = { "Ranger", "FieldMedic", "Wrangler", "PaleoEngineer", "Tracker", "PyroVulcanist", "ApexHunter", "Chronoshifter", "Beastmaster" }
local SKILL_ORDER = { "WeaponDamage", "RangedDamage", "MeleeDamage", "WeakPointDamage", "ScopedDamage", "FireDamage", "ApexDamage", "UnawareDamage",
	"PetDamage", "SedationPower", "KillCredits", "CaptureCredits", "XPGain", "AmberYield", "MaxHealth", "HealthRegen",
	"DamageReduction", "SprintSpeed", "MaxStamina", "StaminaRegen", "ReviveSpeed", "BleedOutTime", "GadgetCooldown", "ScanRadius",
	"Stealth", "ConsumableHeal", "TurretPower", "UltCharge", "Ultimate" }

local classIndex, skillIndex = {}, {}
for i, id in CLASS_ORDER do
	classIndex[id] = i - 1
end
for i, id in SKILL_ORDER do
	skillIndex[id] = i - 1
end

function Icons.ClassImage(label: ImageLabel, classId: string)
	local i = classIndex[classId] or 0
	label.Image = Icons.ClassSheet
	label.ImageRectSize = Vector2.new(256, 256)
	label.ImageRectOffset = Vector2.new((i % 3) * 256, math.floor(i / 3) * 256)
end

function Icons.SkillImage(label: ImageLabel, stat: string?)
	local i = skillIndex[stat or "Ultimate"] or skillIndex.Ultimate
	label.Image = Icons.SkillSheet
	label.ImageRectSize = Vector2.new(128, 128)
	label.ImageRectOffset = Vector2.new((i % 8) * 128, math.floor(i / 8) * 128)
end

return Icons
