-- SkyCourse: where the wingsuit updrafts and sky rings are (Config.Vehicles.SkyCourse), worked out the
-- same way on the server (ring rewards) and every client (visuals, lift, ring hits). Ground heights come
-- from a downward raycast against the terrain and the world, so they follow the generated map.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

local SkyCourse = {}

local Course = Vehicles.SkyCourse

export type Updraft = { Id: string, Base: Vector3, Radius: number, Top: number, Offset: number }
export type Ring = { Id: string, CFrame: CFrame, Radius: number }

local cachedUpdrafts: { Updraft }? = nil
local cachedRings: { Ring }? = nil

function SkyCourse.GroundY(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local list: { Instance } = { workspace.Terrain }
	for _, name in { "World", "Landscape" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	params.FilterDescendantsInstances = list
	params.IgnoreWater = false
	local hit = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -2000, 0), params)
	return if hit then hit.Position.Y else 30
end

local function dirOf(deg: number): Vector3
	local r = math.rad(deg)
	return Vector3.new(math.sin(r), 0, -math.cos(r))
end

function SkyCourse.Updrafts(): { Updraft }
	if cachedUpdrafts then
		return cachedUpdrafts
	end
	local out = {}
	for i, u in Course.Updrafts do
		local y = SkyCourse.GroundY(u.Pos.X, u.Pos.Y)
		table.insert(out, { Id = u.Id, Base = Vector3.new(u.Pos.X, y, u.Pos.Y), Radius = u.Radius, Top = y + Course.Height, Offset = i * Course.GeyserStagger })
	end
	cachedUpdrafts = out
	return out
end

-- Where a geyser is in its cycle at server time `now`: "Charge" | "Erupt" | "Rest", and how far
-- through that phase (0..1). Server and clients agree because it's pure maths on server time.
function SkyCourse.GeyserPhase(offset: number, now: number): (string, number)
	local g = Course.Geyser
	local t = (now + offset) % (g.Charge + g.Erupt + g.Rest)
	if t < g.Charge then
		return "Charge", t / g.Charge
	elseif t < g.Charge + g.Erupt then
		return "Erupt", (t - g.Charge) / g.Erupt
	end
	return "Rest", (t - g.Charge - g.Erupt) / g.Rest
end

-- Rings fly off each updraft in a gentle downhill line so a glide from the top threads them all.
function SkyCourse.Rings(): { Ring }
	if cachedRings then
		return cachedRings
	end
	local out = {}
	local ups = SkyCourse.Updrafts()
	for i, u in Course.Updrafts do
		local base = ups[i].Base
		local dir = dirOf(u.Dir or 0)
		local top = ups[i].Top
		for n = 1, Course.RingsPerChain do
			-- start just outside the (widened) top of the updraft and follow a normal glide slope
			-- (~0.36 down per stud forward), so leaving the top toward the rings threads them all
			local dist = 60 + Course.RingSpacing * n
			local flat = base + dir * dist
			local wanted = top - 10 - dist * 0.33
			local ground = SkyCourse.GroundY(flat.X, flat.Z)
			local y = math.max(wanted, ground + 28)
			local pos = Vector3.new(flat.X, y, flat.Z)
			table.insert(out, {
				Id = `{u.Id}{n}`,
				CFrame = CFrame.lookAt(pos, pos + dir),
				Radius = Course.RingRadius,
			})
		end
	end
	cachedRings = out
	return out
end

-- Forget cached heights (after the world is rebuilt).
function SkyCourse.Reset()
	cachedUpdrafts, cachedRings = nil, nil
end

return SkyCourse
