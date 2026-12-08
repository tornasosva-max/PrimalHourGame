-- Kit: tiny part-building helpers shared by the edit-time builders.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldShape = require(ReplicatedStorage.Shared.Modules.WorldShape)

local Kit = {}

-- Create an anchored part. props may include Parent last.
function Kit.Part(props: { [string]: any }): BasePart
	local className = props.ClassName or "Part"
	local part = Instance.new(className)
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local parent = props.Parent
	for k, v in props do
		if k ~= "ClassName" and k ~= "Parent" then
			(part :: any)[k] = v
		end
	end
	part.Parent = parent
	return part
end

function Kit.Model(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function Kit.Folder(name: string, parent: Instance): Folder
	local f = parent:FindFirstChild(name)
	if f then
		f:Destroy()
	end
	f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Cylinder standing upright between two points.
function Kit.Beam(a: Vector3, b: Vector3, thickness: number, props: { [string]: any }): BasePart
	local length = (b - a).Magnitude
	local mid = (a + b) / 2
	props.Size = Vector3.new(length, thickness, thickness)
	props.CFrame = CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0)
	props.Shape = props.Shape or Enum.PartType.Cylinder
	return Kit.Part(props)
end

-- Block between two points (planks, ropes, wires).
function Kit.Plank(a: Vector3, b: Vector3, width: number, height: number, props: { [string]: any }): BasePart
	local length = (b - a).Magnitude
	props.Size = Vector3.new(width, height, length)
	props.CFrame = CFrame.lookAt((a + b) / 2, b)
	return Kit.Part(props)
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true

-- Ground surface at x,z: the blocky Landscape (v121) or terrain, falling back to the math height.
function Kit.GroundY(x: number, z: number): number
	local land = workspace:FindFirstChild("Landscape")
	groundParams.FilterDescendantsInstances = if land then { land } else { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(x, 700, z), Vector3.new(0, -900, 0), groundParams)
	return hit and hit.Position.Y or WorldShape.Height(x, z)
end

function Kit.Ground(x: number, z: number): Vector3
	return Vector3.new(x, Kit.GroundY(x, z), z)
end

-- Is (x,z) a good dry, gentle spot for a prop?
function Kit.Buildable(x: number, z: number, maxSlope: number?): boolean
	local cell = WorldShape.CellAt(x, z)
	if cell.Kind ~= "ground" and cell.Kind ~= "pad" and cell.Kind ~= "bank" then
		return false -- v121: never on water, lava, chocolate, ice or a valley wall
	end
	local s = 6
	local slope = math.max(
		math.abs(WorldShape.Height(x + s, z) - WorldShape.Height(x - s, z)),
		math.abs(WorldShape.Height(x, z + s) - WorldShape.Height(x, z - s))
	) / (2 * s)
	if slope > (maxSlope or 0.6) then
		return false
	end
	if WorldShape.MagmaLava(x, z) > 0.05 then
		return false -- nothing grows in (or right at the edge of) the lava
	end
	local edge = math.max(math.abs(x), math.abs(z)) / WorldShape.Half
	return edge < 0.86
end

-- Spacing ----------------------------------------------------------------------------------
-- Every placed prop reserves a round footprint; new props must not overlap one, so details
-- never grow into each other. Coarse grid so lookups stay cheap.
local CELL = 32
local MAX_R = 40
local spacing: { [number]: { { number } } } = {}

local function cellKey(cx: number, cz: number): number
	return cx * 4096 + cz
end

function Kit.ResetSpacing()
	spacing = {}
end

function Kit.IsFree(x: number, z: number, r: number): boolean
	local reach = r + MAX_R
	for cx = math.floor((x - reach) / CELL), math.floor((x + reach) / CELL) do
		for cz = math.floor((z - reach) / CELL), math.floor((z + reach) / CELL) do
			local list = spacing[cellKey(cx, cz)]
			if list then
				for _, e in list do
					local dx, dz = e[1] - x, e[2] - z
					local min = r + e[3]
					if dx * dx + dz * dz < min * min then
						return false
					end
				end
			end
		end
	end
	return true
end

function Kit.Reserve(x: number, z: number, r: number)
	local k = cellKey(math.floor(x / CELL), math.floor(z / CELL))
	local list = spacing[k]
	if not list then
		list = {}
		spacing[k] = list
	end
	table.insert(list, { x, z, math.min(r, MAX_R) })
end

-- RandomSpot that also keeps `footprint` studs clear of every other reserved prop, and
-- reserves the spot it returns.
function Kit.SpacedSpot(rng: Random, biome: string, center: Vector2, radius: number, footprint: number, check: ((number, number) -> boolean)?): Vector2?
	local spot = Kit.RandomSpot(rng, biome, center, radius, function(x, z)
		return Kit.IsFree(x, z, footprint) and (not check or check(x, z))
	end)
	if spot then
		Kit.Reserve(spot.X, spot.Y, footprint)
	end
	return spot
end

-- Random point inside a biome that passes a predicate. Returns nil after many tries.
function Kit.RandomSpot(rng: Random, biome: string, center: Vector2, radius: number, check: ((number, number) -> boolean)?): Vector2?
	for _ = 1, 60 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = radius * math.sqrt(rng:NextNumber())
		local x, z = center.X + math.cos(a) * r, center.Y + math.sin(a) * r
		if WorldShape.BiomeAt(x, z) == biome and Kit.Buildable(x, z) and (not check or check(x, z)) then
			return Vector2.new(x, z)
		end
	end
	return nil
end

function Kit.Sign(part: BasePart, face: Enum.NormalId, text: string, color: Color3?, bg: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0.3
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = bg or Color3.fromRGB(34, 38, 30)
	label.BackgroundTransparency = bg and 0 or 0.1
	label.TextColor3 = color or Color3.fromRGB(255, 122, 26)
	label.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
	label.TextScaled = true
	label.TextWrapped = true
	label.Text = text
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = 90
	constraint.Parent = label
	label.Parent = gui
	return gui
end

return Kit
