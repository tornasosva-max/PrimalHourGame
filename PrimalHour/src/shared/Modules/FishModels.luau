-- FishModels (v108): a 3D model for every fish in Config.Fishing, so you can hold one up to show
-- it off (BackpackUI "SHOW OFF" -> character attribute FlexFish -> PlayerPoseController).
-- Same contract as ItemModels.Build: a Model with an invisible PrimaryPart "Handle" at the origin,
-- unanchored, everything welded to it. The fish hangs from the hand by its tail and points along
-- -Z (out of the fist), so a raised arm holds it up head-first. Bigger rarity = bigger fish.
-- v129 blocky cartoon restyle (like the items): boxes and wedges only, flat bright colours, a pointed
-- wedge snout, big square eyes, a shark-fin dorsal and a forked tail. Every fish has one thing of its
-- own (gar spots, armour plates, eel wiggle, puffer spikes, glowing stripes...). About 15-20 parts.
-- ItemModels.Build tags it for the black cartoon outline.
-- v159: every species has its own size (Fishing.ModelScale: a minnow is tiny, a sturgeon huge), and a
-- catch can be built at its rolled Size and GOLDEN: Build(id, { Size = 1.3, Golden = true }).

local Fishing = require(script.Parent.Parent.Config.Fishing)

local FishModels = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local INK = rgb(28, 28, 36)
local WHITE = rgb(244, 246, 250)
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon

-- Body, Fin, optional Stripe / Spots / Plate colours, Glow (a Neon stripe), Neon (the whole fish glows),
-- Kind (the special shape)
local LOOK: { [string]: { [string]: any } } = {
	PebbleMinnow = { Body = rgb(196, 208, 222), Fin = rgb(132, 150, 174), Stripe = rgb(110, 196, 240) },
	MudSkipper = { Body = rgb(168, 130, 86), Fin = rgb(124, 94, 62), Spots = rgb(100, 74, 50), Kind = "Skipper" },
	SpottedGar = { Body = rgb(132, 172, 96), Fin = rgb(88, 122, 64), Spots = rgb(62, 82, 46), Kind = "Gar" },
	Armorfish = { Body = rgb(158, 160, 152), Fin = rgb(108, 110, 104), Plate = rgb(232, 224, 200), Kind = "Armor" },
	Coelacanth = { Body = rgb(70, 112, 188), Fin = rgb(48, 80, 144), Spots = rgb(238, 240, 250), Kind = "Coel" },
	GlowgillEel = { Body = rgb(54, 108, 138), Fin = rgb(80, 240, 220), Glow = rgb(80, 240, 220), Kind = "Eel" },
	Dunkleosteus = { Body = rgb(124, 112, 146), Fin = rgb(86, 78, 104), Plate = rgb(218, 208, 186), Kind = "Dunk" },
	TitanSturgeon = { Body = rgb(246, 192, 56), Fin = rgb(208, 138, 34), Stripe = rgb(255, 238, 150), Kind = "Sturgeon" },
	EmberMinnow = { Body = rgb(255, 126, 44), Fin = rgb(255, 206, 64), Neon = true },
	CinderEel = { Body = rgb(116, 72, 60), Fin = rgb(255, 112, 32), Glow = rgb(255, 112, 32), Kind = "Eel" },
	MagmaPuffer = { Body = rgb(234, 78, 44), Fin = rgb(255, 186, 52), Neon = true, Kind = "Puffer" },
	ObsidianPike = { Body = rgb(100, 80, 138), Fin = rgb(255, 98, 40), Glow = rgb(255, 98, 40), Kind = "Pike" },
	PhoenixKoi = { Body = rgb(255, 98, 52), Fin = rgb(255, 218, 72), Stripe = rgb(255, 242, 184), Neon = true, Kind = "Koi" },
}

local SIZE = { Junk = 1.4, Common = 1.6, Uncommon = 2.1, Rare = 2.7, Epic = 3.4, Legendary = 4.4 }

function FishModels.Has(id: string?): boolean
	return type(id) == "string" and Fishing.Fish[id] ~= nil
end

local function rx(d: number): CFrame
	return CFrame.Angles(math.rad(d), 0, 0)
end

local GOLD = Color3.fromRGB(255, 196, 46)

local buildFish: (string) -> Model

function FishModels.Build(id: string, opts: { Size: number?, Golden: boolean? }?): Model
	local model = buildFish(id)
	local scale = (Fishing.ModelScale[id] or 1) * (if opts and opts.Size then math.clamp(opts.Size, 0.5, 2) else 1)
	if opts and opts.Golden then
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local c = p.Color
				local dark = c.R + c.G + c.B < 0.4 -- (eyes and mouths stay dark)
				if not dark then
					p.Color = c:Lerp(GOLD, 0.75)
					p.Reflectance = 0.25
				end
			end
		end
	end
	if math.abs(scale - 1) > 0.01 then
		model:ScaleTo(scale)
	end
	return model
end

buildFish = function(id: string): Model
	local def = Fishing.Fish[id]
	local model = Instance.new("Model")
	model.Name = id
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.CFrame = CFrame.new()
	handle.Parent = model
	model.PrimaryPart = handle
	model:SetAttribute("Hold", "Gadget")

	-- later parts grow a hair so details laid on a face win it instead of flickering
	local n = 0
	local function make(class: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
		n += 1
		local p = Instance.new(class) :: BasePart
		p.Size = size + Vector3.one * (0.001 + n * 0.00015)
		p.CFrame = cf
		p.Color = color
		p.Material = if mat == NEON or mat == Enum.Material.Glass then mat else SMOOTH
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		return p
	end
	local function box(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
		return make("Part", size, cf, color, mat)
	end
	-- WedgePart: full height at its back (+Z), sloping down to a sharp edge at its front-bottom (-Z)
	local function wdg(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
		return make("WedgePart", size, cf, color, mat)
	end
	-- a single-wedge thorn standing out of `at` along its local +Y
	local function thorn(at: CFrame, t: number, h: number, len: number, color: Color3, mat: Enum.Material?)
		wdg(Vector3.new(t, h, len), at * CFrame.new(0, h / 2, 0), color, mat)
	end

	if not def then
		return model
	end

	-- junk -------------------------------------------------------------------------------------------
	if id == "SoggyBoot" then
		local brown, dark = rgb(150, 98, 58), rgb(104, 66, 40)
		box(Vector3.new(0.82, 0.82, 0.18), CFrame.new(0, 0, -0.26), dark) -- cuff
		box(Vector3.new(0.72, 0.72, 1.2), CFrame.new(0, 0, -0.9), brown) -- leg
		box(Vector3.new(0.72, 1.0, 0.62), CFrame.new(0, -0.38, -1.3), brown) -- foot
		box(Vector3.new(0.74, 0.34, 0.64), CFrame.new(0, -0.76, -1.3), rgb(196, 150, 104)) -- toe cap
		box(Vector3.new(0.78, 1.06, 0.14), CFrame.new(0, -0.38, -1.66), INK) -- sole
		for i = 0, 2 do
			box(Vector3.new(0.34, 0.06, 0.08), CFrame.new(0, -0.37, -0.55 - i * 0.26), WHITE) -- laces
		end
		box(Vector3.new(0.16, 0.2, 0.16), CFrame.new(0.1, -0.2, -1.86), rgb(120, 200, 255), NEON) -- drips
		box(Vector3.new(0.1, 0.12, 0.1), CFrame.new(-0.15, -0.55, -2.04), rgb(120, 200, 255), NEON)
		box(Vector3.new(0.3, 0.14, 0.26), CFrame.new(0.05, 0.3, -1.0), rgb(98, 160, 72)) -- pond weed
		return model
	elseif id == "MeltedHelmet" then
		local olive = rgb(128, 140, 84)
		local lava = rgb(255, 120, 40)
		box(Vector3.new(1.3, 0.62, 1.3), CFrame.new(0, 0.05, -1.1), olive) -- dome (pixel round)
		box(Vector3.new(1.0, 0.86, 1.0), CFrame.new(0, 0.12, -1.1), olive)
		box(Vector3.new(1.56, 0.12, 1.56), CFrame.new(0, -0.3, -1.1), rgb(100, 110, 64)) -- brim
		box(Vector3.new(1.34, 0.14, 1.34), CFrame.new(0, -0.08, -1.1), INK) -- strap band
		box(Vector3.new(0.34, 0.3, 0.12), CFrame.new(0, 0.12, -1.78), rgb(255, 236, 160), NEON) -- headlamp
		for i, d in { 0.5, 0.32, 0.62 } do
			local x = -0.5 + (i - 1) * 0.5
			box(Vector3.new(0.2, d, 0.2), CFrame.new(x, -0.36 - d / 2, -0.4 - (i % 2) * 0.2), lava, NEON) -- melted drips
		end
		box(Vector3.new(0.5, 0.1, 0.4), CFrame.new(0.2, 0.58, -1.0), lava, NEON) -- still glowing on top
		return model
	end

	-- fish -------------------------------------------------------------------------------------------
	local look = LOOK[id] or { Body = rgb(186, 196, 208), Fin = rgb(132, 142, 156) }
	local kind = look.Kind or "Fish"
	local mat = if look.Neon then NEON else SMOOTH
	local body: Color3 = look.Body
	local fin: Color3 = look.Fin
	local belly = body:Lerp(WHITE, 0.45)
	local finMat = if look.Glow and (kind == "Pike") then NEON else mat
	local L = SIZE[def.Rarity] or 1.8

	-- proportions (len = body length, h = height, w = thickness, snout = nose wedge length)
	local len, h, w, snout = L, L * 0.42, L * 0.24, L * 0.18
	if kind == "Gar" or kind == "Pike" then
		len, h, w, snout = L * 1.1, L * 0.26, L * 0.2, L * 0.34
	elseif kind == "Sturgeon" then
		len, h, w, snout = L * 1.05, L * 0.32, L * 0.26, L * 0.28
	elseif kind == "Skipper" then
		h, snout = L * 0.34, L * 0.14
	elseif kind == "Dunk" then
		h, w, snout = L * 0.46, L * 0.28, L * 0.16
	elseif kind == "Eel" then
		len, h, w, snout = L * 1.3, L * 0.18, L * 0.16, L * 0.14
	end
	local back = -L * 0.16 -- the body's back end (the tail sits between it and the hand)
	local cz = back - len / 2
	local front = back - len
	local eyeZ = front + len * (if kind == "Eel" then 0.08 else 0.16)

	-- body ----------------------------------------------------------------------------------------------
	local core
	if kind == "Puffer" then
		local d = L * 0.58
		cz = back - d / 2
		front = back - d
		eyeZ = front + d * 0.2
		h, w = d, d
		core = box(Vector3.new(d * 0.66, d * 0.66, d), CFrame.new(0, 0, cz), body, mat) -- blocky ball
		box(Vector3.new(d, d * 0.66, d * 0.66), CFrame.new(0, 0, cz), body, mat)
		box(Vector3.new(d * 0.66, d, d * 0.66), CFrame.new(0, 0, cz), body, mat)
		box(Vector3.new(d * 0.7, d * 0.22, d * 0.7), CFrame.new(0, -d * 0.42, cz), belly, mat)
		-- spikes all round: six in a ring, one out of each side
		for i = 0, 5 do
			local a = i * 60 -- up, down and the four diagonals (none straight into the face or the tail)
			thorn(CFrame.new(0, 0, cz) * rx(a) * CFrame.new(0, d * 0.46, 0), d * 0.15, d * 0.4, d * 0.28, fin, NEON)
		end
		for _, s in { -1, 1 } do
			thorn(CFrame.new(0, 0, cz) * CFrame.Angles(0, 0, math.rad(-90 * s)) * CFrame.new(0, d * 0.46, 0), d * 0.15, d * 0.4, d * 0.28, fin, NEON)
		end
		box(Vector3.new(d * 0.3, d * 0.1, d * 0.1), CFrame.new(0, -d * 0.08, front - d * 0.03), INK) -- little "o" mouth
	elseif kind == "Eel" then
		-- four segments wiggling side to side, a glowing ridge along the back
		local seg = len / 4
		for i = 0, 3 do
			local z = back - seg * (i + 0.5)
			local x = math.sin(i * 1.7) * w * 0.55
			local yaw = CFrame.Angles(0, math.rad(math.cos(i * 1.7) * 14), 0)
			local c = CFrame.new(x, 0, z) * yaw
			if i == 3 then
				core = box(Vector3.new(w, h, seg * 1.06), c, body, mat)
			else
				box(Vector3.new(w, h, seg * 1.06), c, body, mat)
			end
			box(Vector3.new(w * 1.04, h * 0.3, seg * 0.9), c * CFrame.new(0, -h * 0.36, 0), belly, mat)
			box(Vector3.new(w * 0.34, h * 0.26, seg * 0.86), c * CFrame.new(0, h * 0.6, 0), look.Glow or fin, NEON)
		end
		front = back - len
	else
		core = box(Vector3.new(w, h * 0.7, len), CFrame.new(0, 0, cz), body, mat) -- pixel-round profile
		box(Vector3.new(w * 0.84, h, len * 0.64), CFrame.new(0, 0, cz + len * 0.04), body, mat)
		box(Vector3.new(w * 1.04, h * 0.26, len * 0.72), CFrame.new(0, -h * 0.26, cz - len * 0.04), belly, mat)
		if look.Stripe or look.Glow then
			box(Vector3.new(w * 1.06, h * 0.1, len * 0.8), CFrame.new(0, h * 0.04, cz + len * 0.06), look.Glow or look.Stripe, if look.Glow then NEON else mat)
		end
		-- dorsal fin: a shark-fin wedge (tall at the back)
		local dh = if kind == "Koi" then h * 0.56 else h * 0.42
		wdg(Vector3.new(w * 0.26, dh, len * 0.42), CFrame.new(0, h / 2 + dh / 2, cz + len * 0.06), fin, finMat)
		-- side fins: one plate through the body, sticking out both sides
		local pw = if kind == "Coel" then w * 2.1 else w * 1.8
		box(Vector3.new(pw, L * 0.04, L * 0.13), CFrame.new(0, -h * 0.22, front + len * 0.34) * rx(-15), fin, finMat)
	end

	-- the head: two wedges meeting in a pointy snout, a mouth line and big cartoon eyes
	local hx = if kind == "Eel" then math.sin(3 * 1.7) * w * 0.55 else 0 -- the eel's head wiggles off-centre
	if kind ~= "Puffer" then
		local sh = if kind == "Eel" then h * 0.5 else h * 0.35
		local headCol = if kind == "Armor" or kind == "Dunk" then look.Plate else body
		wdg(Vector3.new(w * 0.84, sh, snout), CFrame.new(hx, sh / 2, front - snout / 2 + 0.01), headCol, mat)
		wdg(Vector3.new(w * 0.84, sh, snout), CFrame.new(hx, -sh / 2, front - snout / 2 + 0.01) * CFrame.Angles(0, 0, math.pi), belly, mat)
		box(Vector3.new(w * 0.88, math.max(h * 0.05, 0.04), snout * 0.7), CFrame.new(hx, -h * 0.02, front - snout * 0.42), INK) -- mouth
	end
	local eyeY = if kind == "Skipper" then h * 0.5 elseif kind == "Puffer" then h * 0.14 else h * 0.12
	local er = if kind == "Skipper" then h * 0.42 elseif kind == "Eel" then h * 0.5 else h * 0.3
	-- wide enough to poke out of the armour plates / the puffer's ball
	local ew = if kind == "Armor" or kind == "Dunk" then w * 1.12 else w
	box(Vector3.new(ew * 1.06, er, er), CFrame.new(hx, eyeY, eyeZ), WHITE) -- one block through the head: an eye each side
	box(Vector3.new(ew * 1.12, er * 0.56, er * 0.56), CFrame.new(hx, eyeY, eyeZ - er * 0.16), INK) -- pupils
	box(Vector3.new(ew * 1.16, er * 0.2, er * 0.2), CFrame.new(hx, eyeY + er * 0.12, eyeZ - er * 0.26), WHITE) -- shine

	-- tail: a root and two lobes forking back past the hand
	local tailCol = fin
	local tailMat = if look.Glow and kind ~= "Eel" then NEON else finMat
	local lobe = if kind == "Koi" then L * 0.5 elseif kind == "Puffer" then L * 0.22 else L * 0.34
	local th = if kind == "Puffer" then w * 0.12 else w * 0.3
	box(Vector3.new(w * 0.56, math.min(h, L * 0.42) * 0.42, L * 0.14), CFrame.new(0, 0, back + L * 0.05), if kind == "Eel" then body else fin, if kind == "Eel" then mat else tailMat)
	for _, s in { -1, 1 } do
		local a = math.rad(if kind == "Koi" then 50 else 40)
		local dir = Vector3.new(0, s * math.cos(a), math.sin(a))
		local base = Vector3.new(0, 0, back + L * 0.07)
		box(Vector3.new(th, lobe, L * 0.13), CFrame.new(base + dir * lobe * 0.45) * rx(s * math.deg(a)), tailCol, tailMat)
	end

	-- what makes each one special ---------------------------------------------------------------------
	if kind == "Gar" or kind == "Skipper" or kind == "Coel" then
		local spots = if kind == "Coel" then { { 0.34, 0.24 }, { 0.5, 0.0 }, { 0.66, 0.26 }, { 0.82, 0.04 } }
			else { { 0.25, 0.1 }, { 0.45, -0.08 }, { 0.62, 0.16 }, { 0.8, 0.0 } }
		for _, s in spots do
			local sz = h * (if kind == "Coel" then 0.12 else 0.16)
			box(Vector3.new(w * 1.06, sz, sz), CFrame.new(0, h * s[2], front + len * s[1]), look.Spots)
		end
		if kind == "Gar" then
			box(Vector3.new(w * 0.7, h * 0.08, snout * 0.6), CFrame.new(0, -h * 0.07, front - snout * 0.4), WHITE) -- needle teeth
		elseif kind == "Coel" then
			box(Vector3.new(w * 1.7, L * 0.07, L * 0.1), CFrame.new(0, -h * 0.4, back - len * 0.22), fin) -- lumpy leg-fins
		end
	elseif kind == "Armor" then
		box(Vector3.new(w * 1.12, h * 0.88, len * 0.36), CFrame.new(0, h * 0.02, front + len * 0.18), look.Plate) -- bone helmet
		box(Vector3.new(w * 1.16, h * 0.1, len * 0.06), CFrame.new(0, h * 0.18, front + len * 0.36), rgb(186, 176, 150)) -- plate edge
		box(Vector3.new(w * 1.18, h * 0.1, h * 0.1), CFrame.new(0, -h * 0.22, front + len * 0.26), INK) -- rivet
	elseif kind == "Dunk" then
		box(Vector3.new(w * 1.14, h * 0.94, len * 0.4), CFrame.new(0, h * 0.02, front + len * 0.2), look.Plate) -- armoured head
		box(Vector3.new(w * 1.16, h * 0.12, len * 0.06), CFrame.new(0, -h * 0.1, front + len * 0.4), rgb(176, 166, 144))
		box(Vector3.new(w * 0.9, h * 0.22, snout * 1.2), CFrame.new(0, -h * 0.3, front - snout * 0.3), INK) -- open jaw
		for _, x in { -0.25, 0.25 } do
			thorn(CFrame.new(x * w, -h * 0.4, front - snout * 0.55), w * 0.2, h * 0.2, snout * 0.4, look.Plate) -- scissor fangs
		end
	elseif kind == "Sturgeon" then
		for i = 0, 3 do
			box(Vector3.new(w * 0.36, h * 0.16, len * 0.08), CFrame.new(0, h * 0.54, front + len * (0.18 + i * 0.13)), look.Stripe) -- scutes
		end
		box(Vector3.new(w * 0.6, h * 0.3, h * 0.06), CFrame.new(0, -h * 0.3, front - snout * 0.2), fin) -- whiskers
	elseif kind == "Koi" then
		box(Vector3.new(w * 0.7, h * 0.3, h * 0.06), CFrame.new(0, -h * 0.28, front - snout * 0.2), fin, NEON) -- whiskers
		wdg(Vector3.new(w * 0.24, h * 0.34, len * 0.22), CFrame.new(0, h * 0.62, front + len * 0.16), fin, NEON) -- flame crest
	elseif kind == "Pike" then
		for i = 0, 2 do
			box(Vector3.new(w * 1.05, h * 0.14, h * 0.14), CFrame.new(0, -h * 0.12, front + len * (0.3 + i * 0.18)), rgb(140, 120, 176)) -- glassy scales
		end
	end

	if look.Neon and core then
		require(script.Parent.ItemGlow).Light(core, body, "Gear") -- (v145 shared item glow)
	end
	return model
end

return FishModels
