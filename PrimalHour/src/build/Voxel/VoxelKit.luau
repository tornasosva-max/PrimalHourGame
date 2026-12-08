-- VoxelKit: shared helpers for the blocky "Detailed Classic Voxel" restyle (see PrimalHour/RESTYLE_PLAN.md).
-- Everything is Plastic blocks with classic studs on the top face (studs only render on Plastic).
-- Small decorative pieces are "deco": no collision / touch / query / shadow (cheap on phones).

local VoxelKit = {}
VoxelKit.__index = VoxelKit

export type BlockOpts = {
	deco: boolean?, -- small decoration: no collide/touch/query/shadow
	studs: boolean?, -- false = smooth top (water, glowing bits)
	mat: Enum.Material?,
	transp: number?,
	refl: number?, -- Reflectance (glossy chocolate / ice)
	shape: string?, -- "Wedge" | "CornerWedge"
	name: string?,
	parent: Instance?,
	noCollide: boolean?,
}

function VoxelKit.new(parent: Instance, seed: number?)
	local self = setmetatable({}, VoxelKit)
	self.Parent = parent
	self.Rng = Random.new(seed or 1)
	self.Seed = seed or 1
	self.Count = 0
	return self
end

function VoxelKit:Block(size: Vector3, cf: CFrame, color: Color3, opts: BlockOpts?): BasePart
	local o = opts or {}
	local p: BasePart
	if o.shape == "Wedge" then
		p = Instance.new("WedgePart")
	elseif o.shape == "CornerWedge" then
		p = Instance.new("CornerWedgePart")
	else
		p = Instance.new("Part")
	end
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = o.mat or Enum.Material.Plastic
	local top = if o.studs == false then Enum.SurfaceType.Smooth else Enum.SurfaceType.Studs
	p.TopSurface = top
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.transp then
		p.Transparency = o.transp
	end
	if o.refl then
		p.Reflectance = o.refl
	end
	if o.deco then
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
	elseif o.noCollide then
		p.CanCollide = false
	end
	p.Name = o.name or "Block"
	p.Parent = o.parent or self.Parent
	self.Count += 1
	return p
end

-- Axis-aligned block given its min corner (x0,y0,z0) and max corner (x1,y1,z1).
function VoxelKit:Box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, color: Color3, opts: BlockOpts?): BasePart
	return self:Block(Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, opts)
end

-- Colour helpers ---------------------------------------------------------------------------------

function VoxelKit.Shade(c: Color3, f: number): Color3
	return Color3.new(math.clamp(c.R * f, 0, 1), math.clamp(c.G * f, 0, 1), math.clamp(c.B * f, 0, 1))
end

function VoxelKit.Mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

function VoxelKit.RGB(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Clustered palette index (patches, not salt-and-pepper noise): two octaves of Perlin noise.
function VoxelKit.ClusterIndex(n: number, x: number, z: number, scale: number, seed: number): number
	local v = math.noise(x / scale, z / scale, seed) + 0.45 * math.noise(x / (scale * 0.35), z / (scale * 0.35), seed + 17.3)
	-- v is roughly in [-0.8, 0.8]; spread it over n buckets
	local t = math.clamp((v + 0.6) / 1.2, 0, 0.9999)
	return math.floor(t * n) + 1
end

-- Deterministic 0..1 hash for a grid cell (for rare specks / choices that must not change between rebuilds).
function VoxelKit.Hash(i: number, j: number, seed: number): number
	local h = math.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453
	return h - math.floor(h)
end

-- Distance from point (x,z) to a polyline { {x,z}, ... }.
function VoxelKit.DistToPolyline(x: number, z: number, pts: { { number } }): number
	local best = math.huge
	for k = 1, #pts - 1 do
		local ax, az, bx, bz = pts[k][1], pts[k][2], pts[k + 1][1], pts[k + 1][2]
		local dx, dz = bx - ax, bz - az
		local len2 = dx * dx + dz * dz
		local t = if len2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / len2, 0, 1) else 0
		local px, pz = ax + dx * t - x, az + dz * t - z
		best = math.min(best, math.sqrt(px * px + pz * pz))
	end
	return best
end

-- Greedy rectangle merge over a 2D grid. key(i, j) returns a string/number (nil = empty).
-- Returns { {i0, j0, w, d, key} } covering every non-nil cell exactly once.
function VoxelKit.Greedy(ni: number, nj: number, key: (number, number) -> any): { { any } }
	local done = {}
	local out = {}
	for j = 1, nj do
		for i = 1, ni do
			local idx = (j - 1) * ni + i
			if not done[idx] then
				local k = key(i, j)
				if k ~= nil then
					-- grow along i
					local w = 1
					while i + w <= ni and not done[(j - 1) * ni + i + w] and key(i + w, j) == k do
						w += 1
					end
					-- grow along j while the whole row matches
					local d = 1
					while j + d <= nj do
						local ok = true
						for ii = i, i + w - 1 do
							if done[(j + d - 1) * ni + ii] or key(ii, j + d) ~= k then
								ok = false
								break
							end
						end
						if not ok then
							break
						end
						d += 1
					end
					for jj = j, j + d - 1 do
						for ii = i, i + w - 1 do
							done[(jj - 1) * ni + ii] = true
						end
					end
					table.insert(out, { i, j, w, d, k })
				end
			end
		end
	end
	return out
end

return VoxelKit
