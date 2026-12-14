-- LightBudget (v145): one rule set for every placed light in the world, so lamps, torches, campfires,
-- crystals and glowing props can never stack into a white-out again.
--
--   * Lights closer than MERGE studs to a stronger one are folded into it (its range grows to cover
--     them, its brightness rises a little, capped). Ores had 2-3 lights each, camps a lamp + a halo
--     + a fire on one spot: those spots were 3-5x as bright as anything else.
--   * Every light is capped (Brightness / Range); big "landmark" lights too.
--   * Campfires, torches and coal beds become one warm light each, tagged FlickerLight (the client
--     gives them a soft flicker, WorldFXController).
--   * Glow particles (flame, embers, halos, sparkles) are capped too: they were drawn at Brightness
--     2-3.5 on top of the Neon part and the light.
--
-- Idempotent: running it again changes nothing. Called at the end of WorldBuilder.BuildAsync, and
-- once on the saved place:  require(game.ServerStorage.Build.LightBudget).Apply()
-- Lights the client animates (Brightness 0 at edit time, or on a tagged part) are left alone.

local CollectionService = game:GetService("CollectionService")

local LightBudget = {}

local MAX_BRIGHT = 1.4
local MAX_RANGE = 36
local MERGE = 9 -- studs
local FIRE_COLOR = Color3.fromRGB(255, 150, 74)
local FIRE_BRIGHT = 1.15
local FIRE_RANGE = 20

-- parts whose lights are driven by client scripts (never merged or clamped here)
local DYNAMIC_TAGS = { "Bioluminescent", "BlinkingBeacon", "TimeGateCore", "LighthouseBeam" }
local FIRE_NAMES = { Flame = true, TorchFlame = true, Coals = true, Torch = true, Fire = true, Brazier = true, Campfire = true }

-- caps for the glow emitters built by Shared.Modules.VfxEmitters (by emitter name)
local EMITTER_CAP = {
	VfxFlame = 1.3,
	VfxFlameBase = 1.2,
	VfxFireGlow = 1,
	VfxEmbers = 2,
	VfxGlow = 1.2,
	VfxSparkle = 2.2,
	VfxSparks = 2.2,
	VfxMotes = 1.8,
}
local GLOW_CAP = 2.4 -- any other emitter that glows (LightEmission >= 0.5)

local function worldPos(l: Light): Vector3?
	local p = l.Parent
	if p and p:IsA("BasePart") then
		return p.Position
	elseif p and p:IsA("Attachment") then
		return p.WorldPosition
	end
	return nil
end

local function isDynamic(l: Light): boolean
	if l.Brightness <= 0 or l.Name == "Flash" then
		return true
	end
	local p = l.Parent
	if p then
		for _, tag in DYNAMIC_TAGS do
			if CollectionService:HasTag(p, tag) then
				return true
			end
		end
	end
	return false
end

local function isFire(l: Light): boolean
	local p = l.Parent
	return p ~= nil and FIRE_NAMES[p.Name] == true
end

export type Report = { Lights: number, Merged: number, Clamped: number, Fires: number, Emitters: number }

function LightBudget.Apply(roots: { Instance }?): Report
	roots = roots or { workspace:FindFirstChild("World"), workspace:FindFirstChild("Landscape") }
	local report: Report = { Lights = 0, Merged = 0, Clamped = 0, Fires = 0, Emitters = 0 }
	local list: { { L: Light, P: Vector3 } } = {}
	local n = 0
	for _, root in roots :: { Instance } do
		if root then
			for _, d in root:GetDescendants() do
				n += 1
				if n % 4000 == 0 then
					task.wait()
				end
				if d:IsA("Light") then
					report.Lights += 1
					if not isDynamic(d) then
						local pos = worldPos(d)
						if pos then
							if isFire(d) then
								-- one warm, natural light per fire (the flames are the particles)
								d.Color = FIRE_COLOR
								if d.Brightness > FIRE_BRIGHT + 1e-3 or d.Range > FIRE_RANGE + 1e-3 then
									report.Fires += 1
								end
								d.Brightness = math.min(d.Brightness, FIRE_BRIGHT)
								d.Range = math.min(d.Range, FIRE_RANGE)
								CollectionService:AddTag(d, "FlickerLight")
							end
							if d.Brightness > MAX_BRIGHT + 1e-3 or d.Range > MAX_RANGE + 1e-3 then
								report.Clamped += 1
							end
							d.Brightness = math.min(d.Brightness, MAX_BRIGHT)
							d.Range = math.min(d.Range, MAX_RANGE)
							d.Shadows = false
							if d:IsA("PointLight") then
								table.insert(list, { L = d, P = pos })
							end
						end
					end
				elseif d:IsA("ParticleEmitter") then
					local cap = EMITTER_CAP[d.Name] or (if d.LightEmission >= 0.5 then GLOW_CAP else nil)
					if cap and d.Brightness > cap + 1e-3 then
						d.Brightness = cap
						report.Emitters += 1
					end
				end
			end
		end
	end

	-- merge: strongest first; anything within MERGE studs of a kept light is folded into it
	table.sort(list, function(a, b)
		return a.L.Brightness * a.L.Range > b.L.Brightness * b.L.Range
	end)
	local grid: { [Vector3]: { { L: Light, P: Vector3 } } } = {}
	local function cell(p: Vector3): Vector3
		return Vector3.new(math.floor(p.X / MERGE), math.floor(p.Y / MERGE), math.floor(p.Z / MERGE))
	end
	for i, e in list do
		if i % 500 == 0 then
			task.wait()
		end
		local c = cell(e.P)
		local host = nil
		for dx = -1, 1 do
			for dy = -1, 1 do
				for dz = -1, 1 do
					local bucket = grid[c + Vector3.new(dx, dy, dz)]
					if bucket then
						for _, k in bucket do
							if (k.P - e.P).Magnitude < MERGE then
								host = k
								break
							end
						end
					end
					if host then
						break
					end
				end
				if host then
					break
				end
			end
			if host then
				break
			end
		end
		if host then
			local d = (host.P - e.P).Magnitude
			host.L.Range = math.min(MAX_RANGE, math.max(host.L.Range, e.L.Range + d))
			host.L.Brightness = math.min(MAX_BRIGHT, host.L.Brightness + 0.2 * e.L.Brightness)
			e.L:Destroy()
			report.Merged += 1
		else
			local b = grid[c]
			if not b then
				b = {}
				grid[c] = b
			end
			table.insert(b, e)
		end
	end
	return report
end

return LightBudget
