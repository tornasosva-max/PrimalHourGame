-- WeaponModels (v143 Biome Arsenal): the blocky models of the 25 biome weapons, each built from its
-- biome's own stuff - bamboo and beehives, pirate brass and shark teeth, candy and gumballs, toy plastic
-- and tin robots, glacier ice and aurora crystals, obsidian and lava.
-- Same rules as ItemModels (forward is -Z, the Handle sits at the grip, Muzzle / Foregrip / Gem points).
-- ItemModels calls this once with its part helpers (K) and the DEFS table to fill.

return function(K)
	local DEFS = K.DEFS
	local box, wdg, glow, rod, drum, knob = K.box, K.wdg, K.glow, K.rod, K.drum, K.knob
	local spike, point, shard, bore = K.spike, K.point, K.shard, K.bore
	local stock, grip, pgrip, mag, scope = K.stock, K.grip, K.pgrip, K.mag, K.scope
	local at, rx, ry, rz = K.at, K.rx, K.ry, K.rz
	local GLASS, NEON = K.GLASS, K.NEON
	local INK, DARKG, LIGHTG, WHITE = K.INK, K.DARKG, K.LIGHTG, K.WHITE
	local WOOD, WOODD, WOODL, GOLD, BONE, LEATHER, ORANGE, YELLOW = K.WOOD, K.WOODD, K.WOODL, K.GOLD, K.BONE, K.LEATHER, K.ORANGE, K.YELLOW
	local RGB = Color3.fromRGB

	-- a bar from a to b (thickness t)
	local function seg(a: Vector3, b: Vector3, t: number, c: Color3, mat: Enum.Material?)
		return box(t, t, (b - a).Magnitude, CFrame.lookAt((a + b) / 2, b), c, mat)
	end
	-- see-through glass box
	local function clear(sx, sy, sz, cf, c, alpha)
		local p = box(sx, sy, sz, cf, c, GLASS)
		p.Transparency = alpha or 0.5
		return p
	end
	-- a pointy cone aiming -Z (two crossed flat points)
	local function cone(cf: CFrame, w: number, len: number, c: Color3, mat: Enum.Material?)
		point(cf, w, w / 2, len, c, mat)
		point(cf * rz(90), w, w / 2, len, c, mat)
	end

	-- biome colours
	local BAMBOO, BAMBOOD, BAMBOOL = RGB(164, 206, 92), RGB(110, 150, 58), RGB(206, 236, 140)
	local LEAFG, LEAFL = RGB(78, 168, 62), RGB(150, 226, 110)
	local HONEY, HONEYD, HIVE = RGB(255, 196, 46), RGB(196, 128, 30), RGB(222, 168, 74)
	local JUNGLE = RGB(120, 255, 90)
	local BRASS, BRASSD = RGB(226, 186, 96), RGB(170, 128, 56)
	local IRON, IRONL, IRONDARK = RGB(84, 94, 110), RGB(136, 148, 164), RGB(52, 54, 64)
	local ROPE = RGB(206, 168, 112)
	local SEA = RGB(90, 200, 235)
	local SHELL, SHELLP, CORAL = RGB(250, 228, 204), RGB(248, 176, 170), RGB(255, 118, 104)
	local SHARK, SHARKD = RGB(112, 138, 164), RGB(72, 92, 116)
	local CANDYRED, PINK, PINKL, MINT, MINTD = RGB(240, 64, 90), RGB(255, 120, 196), RGB(255, 186, 222), RGB(130, 232, 190), RGB(70, 180, 140)
	local CHOCO, CHOCOL = RGB(124, 74, 48), RGB(170, 108, 70)
	local CANDY = { RGB(255, 80, 110), RGB(255, 170, 60), RGB(255, 235, 90), RGB(110, 230, 120), RGB(90, 170, 255), RGB(190, 120, 255) }
	local TOYRED, TOYBLUE, TOYBLUEL, TOYYEL, FOAM = RGB(236, 58, 58), RGB(56, 128, 255), RGB(130, 180, 255), RGB(255, 210, 50), RGB(255, 140, 40)
	local TIN, TINL = RGB(150, 164, 190), RGB(196, 208, 226)
	local ICE, ICEDEEP, FROSTW, ICEGLOW = RGB(170, 226, 255), RGB(84, 150, 214), RGB(228, 246, 255), RGB(120, 230, 255)
	local NAVY, NAVYL = RGB(42, 52, 96), RGB(74, 90, 150)
	local AURORA = { RGB(80, 255, 170), RGB(90, 220, 255), RGB(200, 120, 255) }
	local OBS, OBSL, LAVA, BASALT = RGB(44, 36, 42), RGB(78, 66, 74), RGB(255, 120, 30), RGB(86, 74, 72)
	local DRAG, DRAGD = RGB(196, 48, 36), RGB(128, 28, 24)

	local PISTOL_FG = Vector3.new(-0.18, -0.15, 0.05)

	-- JUNGLE ======================================================================================
	DEFS.BambooPopper = {
		Hold = "Pistol",
		Muzzle = Vector3.new(0, 0.32, -1.5),
		Foregrip = PISTOL_FG,
		Gem = Vector3.new(0.22, 0.32, -0.15),
		Build = function()
			pgrip(BAMBOOD, BAMBOO)
			rod(1.75, 0.44, at(0, 0.32, -0.55), BAMBOO) -- the bamboo barrel
			for _, z in { 0.18, -0.4, -0.98 } do
				rod(0.09, 0.5, at(0, 0.32, z), BAMBOOD) -- nodes
			end
			box(0.46, 0.06, 1.5, at(0, 0.53, -0.55), BAMBOOL) -- light top
			box(0.52, 0.52, 0.14, at(0, 0.32, -1.38), BAMBOOD) -- cut end
			bore(0.22, 0.32, -1.46, JUNGLE)
			knob(0.52, at(0, 0.74, -0.25), WOODD) -- seed pod hopper
			knob(0.3, at(0, 0.98, -0.25), WOOD)
			for _, s in { -1, 1 } do
				wdg(0.06, 0.24, 0.6, at(0.2 * s, 0.86, 0.02) * rz(-35 * s), LEAFG) -- leaves sprouting
				wdg(0.06, 0.2, 0.5, at(0.25 * s, 0.24, -1.12) * rz(70 * s) * ry(180), LEAFL)
			end
			box(0.48, 0.08, 0.08, at(0, 0.32, -0.7) * rx(35), LEAFG) -- vine wrap
			box(0.48, 0.08, 0.08, at(0, 0.32, -0.82) * rx(-35), LEAFG)
		end,
	}

	DEFS.LeafbladeMachete = {
		Hold = "Melee",
		Muzzle = Vector3.new(0, 0.1, -3.0),
		Gem = Vector3.new(0.17, 0.04, -0.42),
		Build = function()
			box(0.3, 0.36, 0.95, at(0, 0, 0.1), WOODD) -- handle
			for _, z in { -0.2, 0.08, 0.36 } do
				box(0.32, 0.38, 0.08, at(0, 0, z), LEAFG) -- vine wraps
			end
			knob(0.4, at(0, 0, 0.66), WOOD)
			box(0.34, 0.66, 0.16, at(0, 0.06, -0.42), BAMBOOD) -- guard
			-- the blade is one giant leaf: wide in the middle, a bright vein, ribs, a curled tip
			box(0.1, 0.62, 0.7, at(0, 0.1, -0.85), LEAFG)
			box(0.1, 0.86, 0.9, at(0, 0.12, -1.65), LEAFG)
			box(0.1, 0.66, 0.55, at(0, 0.1, -2.35), LEAFG)
			wdg(0.1, 0.66, 0.6, at(0, 0.1, -2.92), LEAFG)
			box(0.12, 0.08, 2.4, at(0, 0.12, -1.6), LEAFL) -- vein
			for i = 0, 3 do
				box(0.12, 0.05, 0.42, at(0, 0.27, -1.0 - i * 0.45) * rx(-35), LEAFL) -- ribs
				box(0.12, 0.05, 0.42, at(0, -0.03, -1.0 - i * 0.45) * rx(35), LEAFL)
			end
			for i = 0, 4 do
				spike(at(0, -0.3, -0.85 - i * 0.42) * rz(180), 0.1, 0.22, 0.14, BAMBOOD) -- saw teeth
			end
		end,
	}

	DEFS.ThornBow = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.38, -2.5),
		Foregrip = Vector3.new(0, 0.05, -0.85),
		Gem = Vector3.new(0.19, 0.2, 0.05),
		Build = function()
			local vine = RGB(96, 124, 52)
			stock(WOOD, INK, WOODL)
			grip(WOODD)
			box(0.34, 0.3, 2.0, at(0, 0.2, -0.85), WOODD) -- tiller
			box(0.36, 0.06, 1.8, at(0, 0.37, -0.85), WOODL)
			-- the bow: two thorny vine limbs swept back, tips curling forward
			for _, s in { -1, 1 } do
				local root = Vector3.new(0.18 * s, 0.25, -1.7)
				local mid = Vector3.new(0.85 * s, 0.25, -1.45)
				local tip = Vector3.new(1.3 * s, 0.25, -1.05)
				seg(root, mid, 0.2, vine)
				seg(mid, tip, 0.16, vine)
				seg(tip, tip + Vector3.new(0.05 * s, 0, -0.25), 0.14, LEAFG)
				spike(CFrame.new(root:Lerp(mid, 0.5) + Vector3.new(0, 0.08, 0)), 0.08, 0.14, 0.18, BAMBOOD)
				spike(CFrame.new(mid:Lerp(tip, 0.5) + Vector3.new(0, 0.07, 0)), 0.08, 0.12, 0.16, BAMBOOD)
				spike(CFrame.new(root:Lerp(mid, 0.5) - Vector3.new(0, 0.08, 0)) * rz(180), 0.08, 0.14, 0.18, BAMBOOD)
				seg(tip, Vector3.new(0, 0.3, -0.62), 0.035, WHITE) -- string
				wdg(0.05, 0.18, 0.3, CFrame.new(mid + Vector3.new(0, 0.18, 0)) * ry(90 * s), LEAFL) -- leaf
			end
			box(0.24, 0.24, 0.3, at(0, 0.25, -1.72), WOODD) -- riser
			rod(2.0, 0.08, at(0, 0.38, -1.5), WOODL) -- the arrow, loaded
			cone(at(0, 0.38, -2.5), 0.16, 0.34, JUNGLE, NEON)
			for _, s in { -1, 1 } do
				box(0.02, 0.16, 0.3, at(0.06 * s, 0.42, -0.65), LEAFG) -- fletching
			end
			knob(0.26, at(0.21, 0.25, -0.3), PINK) -- a little jungle flower
			knob(0.12, at(0.3, 0.25, -0.3), YELLOW)
		end,
	}

	DEFS.BeehiveLauncher = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.34, -2.65),
		Foregrip = Vector3.new(0, -0.15, -1.05),
		Gem = Vector3.new(0.36, 0.34, -0.3),
		Build = function()
			stock(WOOD, INK, WOODL)
			grip(WOODD)
			drum(1.8, 0.7, at(0, 0.34, -0.9), HONEY) -- honey tube
			for _, z in { -0.25, -0.9, -1.55 } do
				drum(0.1, 0.76, at(0, 0.34, z), HONEYD)
			end
			-- the beehive loaded at the front
			drum(0.32, 0.92, at(0, 0.34, -1.95), HIVE)
			drum(0.26, 0.8, at(0, 0.34, -2.22), HONEYD)
			drum(0.22, 0.6, at(0, 0.34, -2.45), HIVE)
			bore(0.2, 0.34, -2.57)
			box(0.12, 0.32, 0.12, at(0.22, 0.0, -1.95), HONEY, GLASS) -- honey drips
			box(0.1, 0.22, 0.1, at(-0.18, 0.04, -2.2), HONEY, GLASS)
			-- a bee riding on top
			box(0.2, 0.18, 0.3, at(0, 0.8, -0.7), YELLOW)
			box(0.21, 0.19, 0.07, at(0, 0.8, -0.66), INK)
			box(0.21, 0.19, 0.07, at(0, 0.8, -0.78), INK)
			for _, s in { -1, 1 } do
				local w = box(0.3, 0.03, 0.16, at(0.18 * s, 0.92, -0.68) * rz(20 * s), WHITE, GLASS)
				w.Transparency = 0.35
			end
			box(0.26, 0.5, 0.42, at(0, -0.2, -1.05), WOODD) -- foregrip
		end,
	}

	-- SHIPWRECK BAY ===============================================================================
	DEFS.Blunderbuss = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.36, -2.78),
		Foregrip = Vector3.new(0, 0.02, -1.1),
		Gem = Vector3.new(0.19, 0.18, 0.08),
		Build = function()
			stock(WOOD, BRASS, WOODL)
			grip(WOODD, BRASS)
			box(0.34, 0.36, 1.3, at(0, 0.18, -0.35), WOODD) -- lock body
			box(0.3, 0.26, 1.6, at(0, 0.1, -1.3), WOOD) -- fore-stock
			rod(1.9, 0.3, at(0, 0.38, -1.35), BRASS) -- barrel
			for _, z in { -0.6, -1.2, -1.8 } do
				rod(0.08, 0.36, at(0, 0.38, z), BRASSD)
			end
			drum(0.3, 0.54, at(0, 0.38, -2.4), BRASS) -- the bell mouth
			drum(0.22, 0.76, at(0, 0.38, -2.64), GOLD)
			bore(0.5, 0.38, -2.76)
			box(0.08, 0.26, 0.14, at(0.2, 0.44, -0.05) * rx(-30), INK) -- flintlock hammer
			box(0.1, 0.1, 0.22, at(0.2, 0.3, -0.22), LIGHTG) -- pan
			-- a cheeky pirate skull on the stock
			knob(0.32, at(0.2, 0.12, 0.75), BONE)
			box(0.04, 0.08, 0.08, at(0.36, 0.16, 0.69), INK)
			box(0.04, 0.08, 0.08, at(0.36, 0.16, 0.81), INK)
			box(0.04, 0.04, 0.16, at(0.36, 0.02, 0.75), INK)
			box(0.06, 0.06, 0.6, at(-0.2, 0.06, -0.6), RGB(200, 40, 40)) -- red sash
		end,
	}

	DEFS.LullabyConch = {
		Hold = "Pistol",
		Muzzle = Vector3.new(0, 0.32, -1.3),
		Foregrip = PISTOL_FG,
		Gem = Vector3.new(0.4, 0.3, -0.35),
		Build = function()
			pgrip(CORAL, SHELLP)
			-- a big spiral seashell blowing out of the front
			knob(0.82, at(0, 0.36, -0.35), SHELL)
			knob(0.62, at(0, 0.58, 0.02), SHELLP)
			knob(0.42, at(0, 0.76, 0.3), SHELL)
			spike(at(0, 0.92, 0.42) * rx(-35), 0.18, 0.24, 0.3, SHELLP)
			for i, s in { -1, 1 } do
				spike(at(0.38 * s, 0.42, -0.35) * rz(-90 * s), 0.12, 0.2, 0.22, SHELLP)
				spike(at(0.3 * s, 0.62, 0.02) * rz(-90 * s), 0.1, 0.16, 0.18, SHELL)
				local _ = i
			end
			spike(at(0, 0.76, -0.35), 0.12, 0.2, 0.22, SHELLP)
			drum(0.4, 0.76, at(0, 0.32, -0.88), SHELL) -- mouth flare
			drum(0.16, 0.96, at(0, 0.32, -1.14), SHELLP)
			bore(0.48, 0.32, -1.23, SEA)
			for i = 0, 2 do
				box(0.82, 0.05, 0.08, at(0, 0.36, -0.15 - i * 0.18) * rz(25), SHELLP) -- spiral lines
			end
			knob(0.18, at(0.24, 0.06, -0.55), WHITE) -- pearl
		end,
	}

	DEFS.AnchorSmasher = {
		Hold = "Melee",
		Muzzle = Vector3.new(0, 0, -3.1),
		Gem = Vector3.new(0.2, 0, -0.45),
		Build = function()
			rod(1.0, 0.34, at(0, 0, 0.12), ROPE) -- rope-wrapped grip
			for _, z in { -0.2, 0.1, 0.4 } do
				rod(0.07, 0.38, at(0, 0, z), WOODD)
			end
			box(0.5, 0.12, 0.5, at(0, 0, 0.7), IRON) -- ring at the top
			box(0.12, 0.5, 0.5, at(0, 0, 0.7), IRON)
			box(0.36, 0.36, 2.4, at(0, 0, -1.55), IRON) -- shank
			box(0.38, 0.08, 2.3, at(0, 0.16, -1.55), IRONL)
			box(1.4, 0.22, 0.22, at(0, 0, -0.65), WOODD) -- stock bar
			knob(0.28, at(0.72, 0, -0.65), IRON)
			knob(0.28, at(-0.72, 0, -0.65), IRON)
			-- the crown and its two hooked arms
			box(1.9, 0.38, 0.38, at(0, 0, -2.85), IRON)
			box(1.9, 0.08, 0.3, at(0, 0.18, -2.85), IRONL)
			for _, s in { -1, 1 } do
				box(0.36, 0.38, 0.6, at(0.95 * s, 0, -2.5), IRON)
				point(at(0.95 * s, 0, -2.22) * ry(180), 0.4, 0.3, 0.5, IRONL) -- flukes
			end
			point(at(0, 0, -3.04), 0.38, 0.2, 0.3, IRON)
			for i = 0, 2 do
				box(0.44, 0.12, 0.22, at(0, 0, -1.0 - i * 0.24) * rz(if i % 2 == 0 then 0 else 90), LIGHTG) -- chain
			end
			knob(0.18, at(0.18, 0.18, -2.0), SHELL) -- barnacles
			knob(0.14, at(-0.2, 0.12, -2.3), SHELL)
			box(0.06, 0.5, 0.1, at(0.2, -0.2, -1.7) * rx(15), LEAFG) -- seaweed
		end,
	}

	DEFS.SkippingCannon = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.36, -2.4),
		Foregrip = Vector3.new(0, -0.15, -1.15),
		Gem = Vector3.new(0.3, 0.2, 0.1),
		Build = function()
			stock(WOODD, INK, WOOD)
			grip(WOODD)
			drum(2.0, 0.72, at(0, 0.36, -1.0), IRONDARK) -- the cannon
			for _, z in { 0, -0.8, -1.6 } do
				drum(0.14, 0.82, at(0, 0.36, z), IRON)
			end
			drum(0.26, 0.92, at(0, 0.36, -2.15), IRON) -- muzzle swell
			bore(0.44, 0.36, -2.3)
			for _, s in { -1, 1 } do
				drum(0.14, 0.8, at(0.46 * s, 0.0, -0.55) * ry(90), WOOD) -- carriage wheels
				box(0.16, 0.16, 0.16, at(0.54 * s, 0.0, -0.55), INK)
			end
			box(0.06, 0.26, 0.06, at(0, 0.82, -0.15), LEATHER) -- fuse
			glow(0.1, 0.1, 0.1, at(0, 0.97, -0.15), ORANGE)
			box(0.04, 0.6, 0.04, at(-0.2, 0.95, 0.3), WOODD) -- little pirate flag
			box(0.02, 0.28, 0.42, at(-0.2, 1.1, 0.08), INK)
			box(0.03, 0.08, 0.08, at(-0.2, 1.12, 0.06), WHITE)
			box(0.26, 0.4, 0.4, at(0, -0.18, -1.15), WOODD)
		end,
	}

	DEFS.SharkHarpoon = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.3, -3.4),
		Foregrip = Vector3.new(0, -0.08, -0.9),
		Gem = Vector3.new(0.36, 0.3, -0.4),
		Build = function()
			stock(SHARKD, INK, SHARK)
			grip(DARKG)
			drum(2.0, 0.7, at(0, 0.3, -1.0), SHARK) -- shark body
			box(0.62, 0.2, 1.8, at(0, 0.04, -1.0), WHITE) -- white belly
			spike(at(0, 0.62, -0.85), 0.14, 0.8, 0.7, SHARK) -- dorsal fin
			for _, s in { -1, 1 } do
				wdg(0.4, 0.08, 0.5, at(0.42 * s, 0.1, -1.3) * rz(-25 * s), SHARKD) -- side fins
				box(0.06, 0.16, 0.16, at(0.36 * s, 0.46, -1.75), INK) -- eyes
				box(0.07, 0.06, 0.06, at(0.37 * s, 0.5, -1.78), WHITE)
				for i = 0, 2 do
					box(0.05, 0.22, 0.04, at(0.36 * s, 0.32, -1.45 + i * 0.1), SHARKD) -- gills
				end
			end
			box(0.78, 0.78, 0.2, at(0, 0.3, -2.06), SHARKD) -- jaws
			for _, x in { -0.24, 0, 0.24 } do
				spike(at(x, 0.0, -2.18), 0.08, 0.14, 0.2, WHITE) -- teeth
				spike(at(x, 0.6, -2.18) * rz(180), 0.08, 0.14, 0.2, WHITE)
			end
			rod(1.3, 0.12, at(0, 0.3, -2.8), LIGHTG) -- harpoon
			point(at(0, 0.3, -3.4), 0.1, 0.26, 0.5, LIGHTG)
			point(at(0, 0.3, -3.12) * ry(180), 0.08, 0.16, 0.24, LIGHTG)
			drum(0.24, 0.5, at(0.4, 0.1, -0.3) * ry(90), DARKG) -- rope reel
			drum(0.28, 0.38, at(0.4, 0.1, -0.3) * ry(90), ORANGE)
			box(0.26, 0.48, 0.4, at(0, -0.2, -0.9), DARKG)
		end,
	}

	-- CANDY LAND ==================================================================================
	DEFS.GumballBouncer = {
		Hold = "Pistol",
		Muzzle = Vector3.new(0, 0.22, -1.38),
		Foregrip = PISTOL_FG,
		Gem = Vector3.new(0.22, 0.22, -0.1),
		Build = function()
			pgrip(CANDYRED, WHITE)
			box(0.42, 0.4, 0.9, at(0, 0.2, -0.35), CANDYRED) -- machine base
			box(0.44, 0.06, 0.92, at(0, 0.02, -0.35), GOLD)
			drum(0.6, 0.36, at(0, 0.22, -1.05), LIGHTG) -- chrome spout
			bore(0.2, 0.22, -1.36)
			-- the glass globe full of gumballs
			clear(0.86, 0.66, 0.86, at(0, 0.8, -0.35), WHITE, 0.6)
			clear(0.66, 0.86, 0.66, at(0, 0.8, -0.35), WHITE, 0.6)
			local spots = { { -0.18, 0.62, -0.2 }, { 0.16, 0.64, -0.5 }, { 0, 0.82, -0.3 }, { -0.15, 0.9, -0.52 }, { 0.18, 0.92, -0.18 }, { 0.02, 1.04, -0.4 } }
			for i, p in spots do
				box(0.22, 0.22, 0.22, at(p[1], p[2], p[3]), CANDY[i])
			end
			box(0.5, 0.12, 0.5, at(0, 1.28, -0.35), CANDYRED) -- cap
			knob(0.22, at(0, 1.4, -0.35), GOLD)
			box(0.04, 0.06, 0.2, at(0.22, 0.12, -0.3), INK) -- coin slot
			box(0.08, 0.08, 0.3, at(0.28, 0.22, -0.6), LIGHTG) -- crank
			box(0.12, 0.12, 0.12, at(0.36, 0.22, -0.75), WHITE)
		end,
	}

	DEFS.LollipopHammer = {
		Hold = "Melee",
		Muzzle = Vector3.new(0, 0, -3.3),
		Gem = Vector3.new(0.17, 0, -0.3),
		Build = function()
			rod(2.4, 0.26, at(0, 0, -0.75), WHITE) -- candy stick
			for i = 0, 7 do
				rod(0.12, 0.29, at(0, 0, 0.35 - i * 0.3), PINK) -- stripes
			end
			knob(0.34, at(0, 0, 0.5), PINK)
			-- ribbon bow where the candy starts
			box(0.34, 0.34, 0.16, at(0, 0, -1.95), MINT)
			for _, s in { -1, 1 } do
				wdg(0.14, 0.36, 0.44, at(0.32 * s, 0, -1.95) * ry(90 * s), MINT)
			end
			-- the giant swirly lollipop (rings, side-on)
			drum(0.42, 1.9, at(0, 0, -2.95) * ry(90), PINK)
			drum(0.44, 1.5, at(0, 0, -2.95) * ry(90), WHITE)
			drum(0.46, 1.1, at(0, 0, -2.95) * ry(90), CANDY[5])
			drum(0.48, 0.7, at(0, 0, -2.95) * ry(90), CANDY[3])
			drum(0.5, 0.3, at(0, 0, -2.95) * ry(90), CANDY[4])
			local wrap = box(0.6, 2.0, 2.0, at(0, 0, -2.95), WHITE, GLASS) -- cellophane shine
			wrap.Transparency = 0.85
		end,
	}

	DEFS.JellyBeanBlaster = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.3, -2.75),
		Foregrip = Vector3.new(0, 0.02, -1.0),
		Gem = Vector3.new(0.25, 0.2, 0.08),
		Build = function()
			stock(PINK, INK, PINKL)
			grip(MINTD)
			box(0.46, 0.5, 1.4, at(0, 0.22, -0.4), MINT) -- body
			box(0.48, 0.08, 1.3, at(0, 0.48, -0.4), PINKL)
			rod(1.6, 0.28, at(0, 0.3, -1.85), WHITE) -- candy-cane barrel
			for i = 0, 4 do
				rod(0.14, 0.31, at(0, 0.3, -1.2 - i * 0.3), CANDYRED)
			end
			box(0.42, 0.42, 0.16, at(0, 0.3, -2.67), PINK)
			bore(0.2, 0.3, -2.76)
			-- the bean hopper
			clear(0.6, 0.6, 0.7, at(0, 0.86, -0.45), WHITE, 0.55)
			local beans = { { -0.15, 0.68, -0.3 }, { 0.12, 0.7, -0.6 }, { 0, 0.82, -0.42 }, { -0.12, 0.95, -0.6 }, { 0.14, 0.94, -0.28 }, { 0.02, 1.05, -0.5 } }
			for i, p in beans do
				box(0.14, 0.14, 0.22, at(p[1], p[2], p[3]) * ry(i * 37), CANDY[i])
			end
			box(0.66, 0.12, 0.76, at(0, 1.2, -0.45), PINK)
			box(0.28, 0.46, 0.42, at(0, -0.12, -1.05), MINTD) -- foregrip
		end,
	}

	DEFS.CandyBomb = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.38, -2.35),
		Foregrip = Vector3.new(0, -0.05, -1.35),
		Gem = Vector3.new(0.24, 0.2, 0.1),
		Build = function()
			stock(CHOCO, INK, CHOCOL)
			grip(CHOCO)
			box(0.44, 0.46, 1.2, at(0, 0.2, -0.35), CHOCO)
			box(0.46, 0.06, 1.0, at(0, 0.44, -0.35), CHOCOL)
			drum(1.5, 0.64, at(0, 0.38, -1.4), PINK) -- fat barrel
			for _, z in { -0.9, -1.4, -1.9 } do
				drum(0.1, 0.7, at(0, 0.38, z), WHITE)
			end
			drum(0.2, 0.78, at(0, 0.38, -2.2), WHITE)
			bore(0.42, 0.38, -2.31)
			for i = 1, 6 do
				box(0.06, 0.06, 0.16, at(math.cos(i) * 0.31, 0.38 + math.sin(i) * 0.31, -1.1 - i * 0.12) * rx(i * 30), CANDY[i]) -- sprinkles
			end
			-- a wrapped sweet as the drum magazine
			drum(0.62, 0.62, at(0, -0.22, -0.75) * ry(90), PINK)
			drum(0.64, 0.3, at(0, -0.22, -0.75) * ry(90), WHITE)
			for _, s in { -1, 1 } do
				box(0.14, 0.34, 0.34, at(0.4 * s, -0.22, -0.75), WHITE)
				box(0.1, 0.62, 0.5, at(0.52 * s, -0.22, -0.75), PINKL)
			end
			box(0.26, 0.4, 0.36, at(0, -0.12, -1.35), CHOCO)
		end,
	}

	-- TOY BOX =====================================================================================
	DEFS.DartStorm = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.3, -2.6),
		Foregrip = Vector3.new(0, -0.05, -1.25),
		Gem = Vector3.new(0.27, 0.12, 0.1),
		Build = function()
			stock(TOYBLUE, FOAM, TOYBLUEL)
			grip(TOYYEL)
			box(0.5, 0.6, 1.6, at(0, 0.25, -0.4), TOYBLUE)
			box(0.52, 0.1, 1.4, at(0, 0.58, -0.4), FOAM)
			-- spinning barrels with foam darts in them
			for i = 0, 5 do
				local a = i / 6 * math.pi * 2
				rod(1.35, 0.15, at(math.cos(a) * 0.22, 0.3 + math.sin(a) * 0.22, -1.85), FOAM)
				box(0.12, 0.12, 0.06, at(math.cos(a) * 0.22, 0.3 + math.sin(a) * 0.22, -2.53), TOYBLUE)
			end
			drum(0.12, 0.66, at(0, 0.3, -1.2), TOYYEL)
			drum(0.12, 0.66, at(0, 0.3, -2.45), TOYYEL)
			rod(1.4, 0.12, at(0, 0.3, -1.85), DARKG)
			drum(0.42, 0.92, at(0, -0.32, -0.6) * ry(90), TOYYEL) -- drum of darts
			drum(0.44, 0.5, at(0, -0.32, -0.6) * ry(90), FOAM)
			box(0.12, 0.1, 0.8, at(0, 0.88, -0.4), FOAM) -- carry handle
			box(0.12, 0.3, 0.1, at(0, 0.72, -0.05), FOAM)
			box(0.12, 0.3, 0.1, at(0, 0.72, -0.75), FOAM)
			for _, s in { -1, 1 } do
				box(0.04, 0.2, 0.2, at(0.26 * s, 0.32, -0.1) * rx(45), TOYYEL) -- star stickers
			end
			box(0.28, 0.45, 0.4, at(0, -0.12, -1.25), TOYYEL)
		end,
	}

	DEFS.SpringPunch = {
		Hold = "Melee",
		Muzzle = Vector3.new(0, 0.05, -2.6),
		Gem = Vector3.new(0.27, 0.05, -0.55),
		Build = function()
			box(0.3, 0.36, 0.9, at(0, 0, 0.12), TOYYEL) -- handle
			box(0.34, 0.42, 0.16, at(0, 0, 0.6), TOYBLUE)
			box(0.08, 0.16, 0.06, at(0, -0.24, -0.1), ORANGE) -- trigger
			box(0.5, 0.52, 0.6, at(0, 0.05, -0.6), TOYBLUE) -- spring box
			box(0.52, 0.1, 0.62, at(0, 0.32, -0.6), TOYYEL)
			for i = 0, 5 do
				box(0.5, 0.08, 0.08, at(0, 0.05, -0.98 - i * 0.12) * rz(if i % 2 == 0 then 35 else -35), LIGHTG) -- the spring
			end
			-- a big red boxing glove
			drum(0.32, 0.8, at(0, 0.05, -1.75), WHITE)
			knob(1.15, at(0, 0.08, -2.2), TOYRED)
			knob(0.46, at(0.42, 0.3, -1.98), TOYRED) -- thumb
			box(0.1, 0.36, 0.3, at(0, 0.5, -1.78), WHITE) -- lace
			box(0.12, 0.12, 0.5, at(0, 0.5, -2.2), RGB(255, 130, 130)) -- shine
		end,
	}

	DEFS.BottleRocket = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.55, -2.4),
		Foregrip = Vector3.new(0, -0.12, -1.0),
		Gem = Vector3.new(0.45, 0.2, -0.3),
		Build = function()
			local card = RGB(210, 176, 130)
			stock(card, INK, RGB(232, 206, 166))
			grip(DARKG)
			drum(2.0, 0.44, at(0, 0.55, -1.0), TOYRED) -- three firework tubes
			drum(2.0, 0.44, at(-0.23, 0.17, -1.0), TOYBLUE)
			drum(2.0, 0.44, at(0.23, 0.17, -1.0), TOYYEL)
			cone(at(0, 0.55, -2.0), 0.34, 0.4, TOYYEL)
			cone(at(-0.23, 0.17, -2.0), 0.34, 0.4, TOYRED)
			cone(at(0.23, 0.17, -2.0), 0.34, 0.4, TOYBLUE)
			for _, z in { -0.45, -1.45 } do
				box(0.92, 0.86, 0.12, at(0, 0.35, z), GOLD) -- ribbon bands
			end
			for _, p in { { 0, 0.55 }, { -0.23, 0.17 }, { 0.23, 0.17 } } do
				box(0.05, 0.05, 0.3, at(p[1], p[2], 0.15), LEATHER) -- fuses
			end
			box(0.04, 0.22, 0.22, at(0.45, 0.2, -1.0) * rx(45), WHITE) -- star stickers
			box(0.04, 0.22, 0.22, at(-0.45, 0.2, -1.0) * rx(45), WHITE)
			box(0.26, 0.4, 0.4, at(0, -0.22, -1.0), DARKG)
		end,
	}

	DEFS.WindUpWalker = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.75, -2.0),
		Foregrip = Vector3.new(0, -0.08, -1.2),
		Gem = Vector3.new(0.3, 0.15, -0.1),
		Build = function()
			stock(TIN, INK, TINL)
			grip(DARKG)
			box(0.5, 0.36, 2.0, at(0, 0.15, -0.9), TIN) -- launch tray
			for _, s in { -1, 1 } do
				box(0.06, 0.22, 2.0, at(0.27 * s, 0.3, -0.9), TOYYEL)
			end
			-- the tin robot, ready to go
			box(0.56, 0.6, 0.46, at(0, 0.66, -1.5), TINL)
			box(0.58, 0.1, 0.48, at(0, 0.72, -1.5), TOYRED)
			box(0.42, 0.38, 0.38, at(0, 1.14, -1.5), TINL)
			for _, s in { -1, 1 } do
				glow(0.1, 0.1, 0.04, at(0.1 * s, 1.16, -1.7), TOYRED)
				box(0.14, 0.44, 0.14, at(0.36 * s, 0.66, -1.5), TIN) -- arms
				box(0.16, 0.3, 0.2, at(0.14 * s, 0.24, -1.5), DARKG) -- legs
			end
			box(0.04, 0.3, 0.04, at(0, 1.48, -1.5), LIGHTG)
			knob(0.14, at(0, 1.64, -1.5), TOYRED)
			box(0.04, 0.3, 0.2, at(0, 0.7, -1.2), TOYYEL) -- its little key
			-- a big gold wind-up key on the launcher
			box(0.06, 0.5, 0.14, at(0.32, 0.2, -0.3), GOLD)
			box(0.06, 0.24, 0.5, at(0.36, 0.5, -0.3), GOLD)
			box(0.26, 0.44, 0.4, at(0, -0.15, -1.2), DARKG)
		end,
	}

	-- ICE AGE =====================================================================================
	DEFS.GlacierLance = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.3, -3.65),
		Foregrip = Vector3.new(0, 0.02, -1.0),
		Gem = Vector3.new(0.22, 0.2, 0.08),
		Build = function()
			stock(FROSTW, ICEDEEP, ICE)
			grip(ICEDEEP)
			box(0.42, 0.44, 1.4, at(0, 0.22, -0.35), FROSTW)
			glow(0.44, 0.06, 1.0, at(0, 0.22, -0.35), ICEGLOW) -- frost core line
			box(0.3, 0.3, 2.4, at(0, 0.3, -2.2), ICE, GLASS) -- ice barrel
			for _, s in { -1, 1 } do
				box(0.1, 0.42, 2.0, at(0.2 * s, 0.3, -2.0), ICEDEEP, GLASS)
			end
			cone(at(0, 0.3, -3.4), 0.34, 0.5, ICE, GLASS)
			shard(at(0, 0.42, -0.7) * rz(12), 0.2, 0.7, ICE)
			shard(at(0.12, 0.42, -1.0) * rz(-24), 0.16, 0.5, FROSTW)
			shard(at(-0.12, 0.42, -0.45) * rz(30), 0.14, 0.4, ICE)
			scope(0.78, -0.2, 0.9, FROSTW, ICEGLOW)
			box(0.28, 0.46, 0.4, at(0, -0.12, -1.0), ICEDEEP)
		end,
	}

	DEFS.BlizzardCannon = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.36, -2.5),
		Foregrip = Vector3.new(0, -0.22, -1.0),
		Gem = Vector3.new(0.45, 0.36, -0.2),
		Build = function()
			stock(ICEDEEP, INK, ICE)
			grip(DARKG)
			drum(1.9, 0.86, at(0, 0.36, -1.1), FROSTW) -- snow cannon
			for _, z in { -0.4, -1.1, -1.8 } do
				drum(0.12, 0.92, at(0, 0.36, z), ICEDEEP)
			end
			drum(0.2, 1.0, at(0, 0.36, -2.1), ICEDEEP)
			knob(0.72, at(0, 0.36, -2.22), WHITE) -- snowball, loaded
			for i, x in { -0.22, 0, 0.22 } do
				spike(at(x, -0.06, -1.2 - i * 0.25) * rz(180), 0.1, 0.18, 0.3 + i * 0.06, ICE, GLASS) -- icicles
			end
			drum(0.1, 0.62, at(0.46, 0.36, -0.6) * ry(90), LIGHTG) -- fan
			box(0.04, 0.56, 0.1, at(0.52, 0.36, -0.6) * rx(45), DARKG)
			box(0.04, 0.56, 0.1, at(0.52, 0.36, -0.6) * rx(-45), DARKG)
			knob(0.3, at(0, 0.82, -0.6), WHITE) -- snow piled on top
			knob(0.22, at(0.12, 0.84, -1.0), WHITE)
			box(0.26, 0.42, 0.4, at(0, -0.3, -1.0), ICEDEEP)
		end,
	}

	DEFS.FrostbiteGreatsword = {
		Hold = "Melee",
		Muzzle = Vector3.new(0, 0, -3.6),
		Gem = Vector3.new(0.2, 0, -0.45),
		Build = function()
			rod(1.1, 0.3, at(0, 0, 0.2), ICEDEEP)
			for _, z in { -0.1, 0.2, 0.5 } do
				rod(0.07, 0.34, at(0, 0, z), FROSTW)
			end
			knob(0.4, at(0, 0, 0.82), ICE, GLASS)
			box(1.2, 0.3, 0.3, at(0, 0, -0.45), FROSTW) -- guard
			for _, s in { -1, 1 } do
				shard(at(0.6 * s, 0, -0.45) * rz(-70 * s), 0.2, 0.55, ICE)
			end
			box(0.14, 0.72, 2.6, at(0, 0, -1.95), ICE, GLASS) -- ice blade
			glow(0.16, 0.1, 2.2, at(0, 0, -1.8), ICEGLOW) -- glowing core
			box(0.15, 0.1, 2.6, at(0, 0.37, -1.95), FROSTW)
			box(0.15, 0.1, 2.6, at(0, -0.37, -1.95), FROSTW)
			point(at(0, 0, -3.25), 0.14, 0.36, 0.6, ICE, GLASS)
			for i = 0, 2 do
				spike(at(0, 0.4, -1.3 - i * 0.6), 0.12, 0.3, 0.26, FROSTW) -- frost spikes
			end
		end,
	}

	DEFS.AuroraBeam = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.3, -3.05),
		Foregrip = Vector3.new(0, 0.02, -1.0),
		Gem = Vector3.new(0.23, 0.2, 0.08),
		Build = function()
			stock(NAVY, INK, NAVYL)
			grip(NAVY)
			box(0.44, 0.46, 1.4, at(0, 0.22, -0.35), NAVY)
			box(0.46, 0.06, 1.2, at(0, 0.46, -0.35), NAVYL)
			rod(1.4, 0.26, at(0, 0.3, -1.6), NAVYL)
			for i, c in AURORA do
				rod(0.08, 0.42, at(0, 0.3, -1.1 - i * 0.3), c, NEON) -- light rings
			end
			glow(0.2, 0.2, 0.2, at(0, 0.3, -2.3), AURORA[1])
			shard(at(0, 0.3, -2.35) * rx(-90), 0.36, 0.8, AURORA[2]) -- the prism crystal
			for _, s in { -1, 1 } do
				wdg(0.06, 0.4, 0.6, at(0.25 * s, 0.5, -0.3) * rz(20 * s), NAVYL) -- fins
				glow(0.03, 0.08, 0.9, at(0.23 * s, 0.22, -0.4), AURORA[if s > 0 then 1 else 3])
			end
			box(0.28, 0.46, 0.4, at(0, -0.12, -1.0), NAVY)
		end,
	}

	-- MAGMA FIELDS ================================================================================
	DEFS.MoltenCoreRifle = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.3, -2.85),
		Foregrip = Vector3.new(0, 0.02, -0.95),
		Gem = Vector3.new(0.23, 0.3, 0.1),
		Build = function()
			stock(OBS, INK, OBSL)
			grip(OBS)
			box(0.44, 0.46, 1.4, at(0, 0.22, -0.35), OBS)
			glow(0.45, 0.05, 0.6, at(0, 0.22, -0.2) * rx(20), LAVA) -- lava cracks
			glow(0.45, 0.05, 0.4, at(0, 0.32, -0.7) * rx(-30), LAVA)
			box(0.36, 0.36, 0.5, at(0.18, 0.24, -0.45), LAVA, GLASS) -- glowing core chamber
			rod(1.8, 0.26, at(0, 0.3, -1.85), OBSL)
			for i = 0, 4 do
				box(0.5, 0.5, 0.06, at(0, 0.3, -1.15 - i * 0.22), OBS) -- heat fins
			end
			box(0.34, 0.34, 0.2, at(0, 0.3, -2.75), OBS)
			bore(0.16, 0.3, -2.86, LAVA)
			mag(OBS)
			glow(0.3, 0.06, 0.3, at(0, -0.45, -0.82) * rx(10), LAVA)
		end,
	}

	DEFS.VolcanoGreataxe = {
		Hold = "Melee",
		Muzzle = Vector3.new(0, 0.9, -2.5),
		Gem = Vector3.new(0.2, 0, -0.2),
		Build = function()
			rod(2.6, 0.32, at(0, 0, -0.6), OBSL) -- haft
			for _, z in { 0.1, 0.35, 0.6 } do
				rod(0.08, 0.36, at(0, 0, z), LEATHER)
			end
			knob(0.38, at(0, 0, 0.78), OBS)
			-- the volcanic rock axe head with a lava edge
			box(0.26, 1.3, 1.0, at(0, 0.72, -2.4), OBS)
			box(0.24, 0.9, 1.25, at(0, 0.55, -2.4), BASALT)
			glow(0.28, 0.16, 1.2, at(0, 1.42, -2.4), LAVA) -- molten edge
			glow(0.27, 0.06, 0.8, at(0, 0.85, -2.4) * rx(30), LAVA)
			glow(0.27, 0.06, 0.5, at(0, 0.55, -2.25) * rx(-40), LAVA)
			spike(at(0, -0.15, -2.4) * rz(180), 0.24, 0.6, 0.5, OBS) -- back spike
			cone(at(0, 0, -3.0), 0.34, 0.4, OBS)
			box(0.34, 0.34, 0.3, at(0, 0, -1.8), BASALT) -- collar
		end,
	}

	DEFS.DragonsBreath = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.3, -2.8),
		Foregrip = Vector3.new(0, 0.02, -1.35),
		Gem = Vector3.new(0.24, 0.22, 0.08),
		Build = function()
			stock(DRAG, INK, RGB(230, 90, 70))
			grip(DRAGD)
			box(0.46, 0.48, 1.4, at(0, 0.22, -0.4), DRAG)
			for i = 0, 3 do
				box(0.48, 0.08, 0.18, at(0, 0.47, 0.1 - i * 0.3), DRAGD) -- scales
			end
			rod(0.7, 0.38, at(0, 0.3, -1.4), DRAG) -- neck
			-- the dragon head
			box(0.6, 0.52, 0.7, at(0, 0.38, -2.0), DRAG)
			box(0.46, 0.24, 0.5, at(0, 0.5, -2.52), DRAG) -- snout
			box(0.44, 0.14, 0.6, at(0, 0.12, -2.45) * rx(12), DRAGD) -- open jaw
			for _, x in { -0.14, 0.14 } do
				spike(at(x, 0.38, -2.66) * rz(180), 0.06, 0.1, 0.12, WHITE) -- teeth
				spike(at(x, 0.2, -2.66), 0.06, 0.1, 0.12, WHITE)
			end
			for _, s in { -1, 1 } do
				glow(0.04, 0.1, 0.16, at(0.31 * s, 0.52, -1.92), YELLOW) -- eyes
				spike(at(0.2 * s, 0.62, -1.8) * rx(60), 0.1, 0.18, 0.5, BONE) -- horns
				box(0.04, 0.06, 0.06, at(0.24 * s, 0.6, -2.72), INK) -- nostrils
			end
			glow(0.3, 0.12, 0.08, at(0, 0.3, -2.72), LAVA) -- fire in its mouth
			drum(1.0, 0.42, at(0.4, 0.15, -0.5), ORANGE) -- fuel tank
			box(0.2, 0.2, 0.1, at(0.4, 0.15, 0.05), INK)
			box(0.28, 0.44, 0.4, at(0, -0.1, -1.35), DRAGD)
		end,
	}

	DEFS.MeteorMortar = {
		Hold = "Rifle",
		Muzzle = Vector3.new(0, 0.5, -2.05),
		Foregrip = Vector3.new(0, -0.12, -1.1),
		Gem = Vector3.new(0.55, 0.45, -0.6),
		Build = function()
			stock(OBS, INK, OBSL)
			grip(OBS)
			drum(1.4, 1.0, at(0, 0.48, -1.0), BASALT) -- stone mortar tube
			drum(0.1, 1.06, at(0, 0.48, -0.7), LAVA, NEON) -- glowing rune bands
			drum(0.1, 1.06, at(0, 0.48, -1.35), LAVA, NEON)
			drum(0.25, 1.2, at(0, 0.48, -1.8), OBS)
			drum(0.2, 0.9, at(0, 0.48, -0.25), OBS)
			knob(0.8, at(0, 0.5, -1.82), RGB(70, 40, 34)) -- the meteor, loaded
			glow(0.2, 0.2, 0.06, at(0.12, 0.62, -2.2), LAVA)
			glow(0.14, 0.14, 0.06, at(-0.16, 0.4, -2.2), LAVA)
			for _, s in { -1, 1 } do
				box(0.08, 0.9, 0.08, at(0.3 * s, -0.2, -1.5) * rz(20 * s), LIGHTG) -- bipod
				box(0.16, 0.06, 0.16, at(0.45 * s, -0.63, -1.5), INK)
			end
			box(0.28, 0.4, 0.4, at(0, -0.2, -1.1), OBS)
		end,
	}
end
