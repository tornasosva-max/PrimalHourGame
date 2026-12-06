-- Custom textures (MaterialVariants). Each entry replaces that Roblox material everywhere
-- (parts AND terrain). Swap a texture by changing its IDs; source PNGs live in assets/textures.
--   Color      : the color image (required)
--   Normal     : bump map (generated from the color image)
--   StudsPerTile : how many studs one copy of the image covers (bigger = larger pattern)
--   Tint       : how much the part's own color is lightened so the texture shows through
--                (0 = keep the part's color, 1 = pure texture colors)

return {
	Concrete = {
		Color = "107277100171196",
		Normal = "133665825670933",
		StudsPerTile = 14,
		Tint = 0.55,
	},
	DiamondPlate = {
		Color = "79749487458269",
		Normal = "99733234009749",
		StudsPerTile = 7,
		Tint = 0.55,
	},
	CorrodedMetal = {
		Color = "83387516523474",
		Normal = "136206134917700",
		StudsPerTile = 8,
		Tint = 0.8,
	},
	WoodPlanks = {
		Color = "83789541022042",
		Normal = "88291854754669",
		StudsPerTile = 8,
		Tint = 0.6,
	},
	Wood = {
		Color = "138800823775982",
		Normal = "94374643082672",
		StudsPerTile = 8,
		Tint = 0.6,
	},
	Fabric = {
		Color = "127543145283536",
		Normal = "83400547842327",
		StudsPerTile = 6,
		Tint = 0.35,
	},
	Rubber = {
		Color = "78316220218064",
		Normal = "77873779685993",
		StudsPerTile = 4,
		Tint = 0.5,
	},
	-- Redstone desert: cliffs (Sandstone) and flats (Sand) share the cracked-earth texture
	Sandstone = {
		Color = "94304312576498",
		Normal = "133661440197659",
		StudsPerTile = 22,
		Pattern = "Organic",
		Tint = 0.5,
	},
	Sand = {
		Color = "94304312576498",
		Normal = "133661440197659",
		StudsPerTile = 28,
		Pattern = "Organic",
		Tint = 0.3,
	},

	-- Hand-painted, graphic-novel textures drawn in code (tools/paint_textures.py). ------------
	-- Base = which Roblox material it skins (defaults to the key).
	-- Override = false: NOT the material's default look; applied only to parts named in Parts.
	Metal = { -- building walls, turrets, crates, posts: painted corrugated panels
		Color = "113808299009557",
		Normal = "109312311377390",
		StudsPerTile = 12,
		Tint = 0.25,
	},
	Road = { -- the outpost road (tar-pit terrain keeps its own Asphalt look)
		Base = "Asphalt",
		Override = false,
		Parts = { "Road", "OuterRoad" },
		Color = "110384687523638",
		Normal = "97611257557169",
		StudsPerTile = 18,
		Tint = 0.9,
	},
	Roof = { -- building roofs: corrugated sheets with rust (barrels keep the rusty plate)
		Base = "CorrodedMetal",
		Override = false,
		Parts = { "Roof" },
		Color = "72906489347062",
		Normal = "110628071110984",
		StudsPerTile = 10,
		Tint = 0.55,
	},
	Brick = {
		Color = "105656823149050",
		Normal = "105301073872330",
		StudsPerTile = 10,
		Tint = 0.75,
	},
	Grass = {
		Color = "82698604677867",
		Normal = "98494720499511",
		StudsPerTile = 28,
		Pattern = "Organic",
		Tint = 0.85,
	},
	LeafyGrass = {
		Color = "117490260887186",
		Normal = "93484656121253",
		StudsPerTile = 24,
		Pattern = "Organic",
		Tint = 0.85,
	},
	Ground = {
		Color = "94694118887809",
		Normal = "125735439382316",
		StudsPerTile = 26,
		Pattern = "Organic",
		Tint = 0.8,
	},
	Rock = {
		Color = "134105145333613",
		Normal = "96034922165108",
		StudsPerTile = 64,
		Pattern = "Organic",
		Tint = 0.7,
	},
	Slate = {
		Color = "90589297363881",
		Normal = "79126153878172",
		StudsPerTile = 48,
		Pattern = "Organic",
		Tint = 0.7,
	},
	Mud = {
		Color = "133497558000446",
		Normal = "76079407289321",
		StudsPerTile = 26,
		Pattern = "Organic",
		Tint = 0.8,
	},
	Basalt = {
		Color = "72739546600122",
		Normal = "98466992557587",
		StudsPerTile = 22,
		Pattern = "Organic",
		Tint = 0.35, -- v103: keep it dark and warm (Magma Fields ground)
	},
	CrackedLava = {
		Color = "120502261725039",
		Normal = "91685127613010",
		StudsPerTile = 26,
		Pattern = "Organic",
		Tint = 0.95,
	},
	Salt = { -- The Fracture's crystal ground (keeps some of its purple tint)
		Color = "75189537282018",
		Normal = "78344011847213",
		StudsPerTile = 24,
		Pattern = "Organic",
		Tint = 0.6,
	},
	Limestone = { -- every bone: skeletons, fossil nodes, rib cages, bone weapons
		Color = "85543254833826",
		Normal = "93479581695460",
		StudsPerTile = 6,
		Pattern = "Organic",
		Tint = 0.55,
	},
	Granite = { -- amber host rock (outcrops, clefts), weir blocks
		Color = "112759155544387",
		Normal = "117257948923429",
		StudsPerTile = 10,
		Pattern = "Organic",
		Tint = 0.6,
	},
	-- Set directly by VehicleBuilder / ItemModels (MaterialVariant = "PH_CarPaint" / "PH_GunMetal");
	-- near-white art so the part's own paint color shows through.
	CarPaint = {
		Base = "SmoothPlastic",
		Override = false,
		Color = "131918543168625",
		Normal = "122692752477739",
		StudsPerTile = 6,
		Tint = 0,
	},
	GunMetal = {
		Base = "SmoothPlastic",
		Override = false,
		Color = "84613455072246",
		Normal = "116472465219936",
		StudsPerTile = 2,
		Tint = 0,
	},
	-- Cartoon dinosaur skins (DinoBuilder sets MaterialVariant "PH_DinoScales" / "PH_DinoHide");
	-- near-white art so each species' own colors show through.
	DinoScales = {
		Base = "SmoothPlastic",
		Override = false,
		Color = "90055849376372",
		Normal = "85194258357302",
		StudsPerTile = 7,
		Tint = 0,
	},
	DinoHide = {
		Base = "SmoothPlastic",
		Override = false,
		Color = "119910055134388",
		Normal = "89669402188300",
		StudsPerTile = 6,
		Tint = 0,
	},
	Pavement = {
		Color = "75189537282018",
		Normal = "78344011847213",
		StudsPerTile = 20,
		Pattern = "Organic",
		Tint = 0.45,
	},
}
