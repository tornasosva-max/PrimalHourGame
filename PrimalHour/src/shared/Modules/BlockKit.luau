-- BlockKit (v128): shared pieces for the blocky cartoon look of items, deployables, backpacks, armour and
-- vehicles.
--  * Ink(model): tags a model so the client draws the black cartoon outline round it (InkOutlines, a
--    Highlight with no fill; only the nearest few get one because Roblox draws at most 31 Highlights).
--  * Round / Drum / Knob: "pixel round" shapes made of 2-3 crossed boxes, used instead of cylinders and
--    balls so everything stays blocky. `box` is the caller's own part maker: box(size, cf, color, mat).
--  * Rarity colours for the little glowing gem every weapon carries.

local CollectionService = game:GetService("CollectionService")

local BlockKit = {}

BlockKit.INK_TAG = "Ink"

BlockKit.Rarity = {
	Common = Color3.fromRGB(226, 230, 238),
	Uncommon = Color3.fromRGB(96, 232, 112),
	Rare = Color3.fromRGB(70, 162, 255),
	Epic = Color3.fromRGB(186, 96, 255),
	Legendary = Color3.fromRGB(255, 176, 40),
	Mythic = Color3.fromRGB(255, 58, 92),
	Rebirth = Color3.fromRGB(70, 235, 255), -- v139: rebirth shop gear (time-cyan, above Mythic)
}

function BlockKit.Ink(inst: Instance)
	CollectionService:AddTag(inst, BlockKit.INK_TAG)
end

-- scale a colour's brightness (k > 1 lighter, k < 1 darker), keeping its hue
function BlockKit.Shade(c: Color3, k: number): Color3
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, math.clamp(s * (if k > 1 then 1 / math.sqrt(k) else 1), 0, 1), math.clamp(v * k, 0, 1))
end

type BoxFn = (Vector3, CFrame, Color3, Enum.Material?) -> BasePart

-- a round bar along the local Z axis: two crossed boxes (a "+" cross-section, a 2-step pixel circle)
function BlockKit.Round(box: BoxFn, len: number, d: number, cf: CFrame, c: Color3, mat: Enum.Material?): BasePart
	local p = box(Vector3.new(d, d * 0.62, len), cf, c, mat)
	box(Vector3.new(d * 0.62, d, len), cf, c, mat)
	return p
end

-- a big round thing along the local Z axis (drums, wheels, dishes): a 3-step pixel circle
function BlockKit.Drum(box: BoxFn, len: number, d: number, cf: CFrame, c: Color3, mat: Enum.Material?): BasePart
	local p = box(Vector3.new(d * 0.84, d * 0.84, len), cf, c, mat)
	box(Vector3.new(d, d * 0.54, len), cf, c, mat)
	box(Vector3.new(d * 0.54, d, len), cf, c, mat)
	return p
end

-- a blocky ball: three crossed boxes
function BlockKit.Knob(box: BoxFn, d: number, cf: CFrame, c: Color3, mat: Enum.Material?): BasePart
	local p = box(Vector3.new(d * 0.64, d * 0.64, d), cf, c, mat)
	box(Vector3.new(d, d * 0.64, d * 0.64), cf, c, mat)
	box(Vector3.new(d * 0.64, d, d * 0.64), cf, c, mat)
	return p
end

return BlockKit
