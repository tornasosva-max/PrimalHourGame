-- BiomeFxController (v123): fires every biome's effect spots (built by Build.Voxel.BiomeFx: spore pods,
-- leaping fish, sprinkle cupcakes, confetti cannons, frost vents, lava spouts) on the shared server
-- clock, so everyone sees the same burst at the same moment, with no network traffic. Only spots near
-- the camera play. Each "Fx" anchor (tag "BiomeFx") holds emitters whose "Burst" attribute says how
-- many particles to fire, a "Flash" light, and the sound to play. FishLeap also throws a little blocky
-- fish out of the water in an arc (built here, on the client only).

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Controllers = script.Parent
local Sfx = require(Controllers.SfxController)

local BiomeFxController = {}

local RANGE = 320
local SOUND_RANGE = 140

type Spot = {
	Anchor: BasePart,
	Kind: string,
	Period: number,
	Offset: number,
	Emitters: { { any } },
	Flash: PointLight?,
	Last: number?,
	Fish: Model?,
}

local spots: { [BasePart]: Spot } = {}

local function bind(a: Instance)
	if not a:IsA("BasePart") or spots[a] then
		return
	end
	local list = {}
	for _, e in a:GetChildren() do
		if e:IsA("ParticleEmitter") then
			local n = e:GetAttribute("Burst")
			if typeof(n) == "number" and n > 0 then
				table.insert(list, { e, n })
			end
		end
	end
	spots[a] = {
		Anchor = a,
		Kind = a:GetAttribute("Kind") or "",
		Period = math.max(2, a:GetAttribute("Period") or 8),
		Offset = a:GetAttribute("Offset") or 0,
		Emitters = list,
		Flash = a:FindFirstChild("Flash") :: PointLight?,
	}
end

local function unbind(a: Instance)
	local s = spots[a :: BasePart]
	if s then
		if s.Fish then
			s.Fish:Destroy()
		end
		spots[a :: BasePart] = nil
	end
end

local function emitAll(s: Spot)
	for _, pair in s.Emitters do
		pair[1]:Emit(pair[2])
	end
end

local function flash(s: Spot)
	local light = s.Flash
	if not light then
		return
	end
	local power = s.Anchor:GetAttribute("FlashPower") or 3
	light.Brightness = power
	TweenService:Create(light, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
end

-- a little blocky fish (client only): body, tail, fin, eye (v124: tropical colours for Shipwreck Bay)
local FISH = {
	{ Color3.fromRGB(255, 140, 40), Color3.fromRGB(255, 255, 255) }, -- clownfish
	{ Color3.fromRGB(50, 110, 230), Color3.fromRGB(255, 220, 60) }, -- blue tang
	{ Color3.fromRGB(255, 220, 50), Color3.fromRGB(40, 40, 50) }, -- yellow and black
	{ Color3.fromRGB(240, 90, 160), Color3.fromRGB(120, 230, 230) }, -- parrotfish
}
local function makeFish(seed: number): Model
	local rng = Random.new(seed)
	local col = FISH[rng:NextInteger(1, #FISH)]
	local m = Instance.new("Model")
	m.Name = "LeapingFish"
	local function part(size: Vector3, offset: CFrame, color: Color3): Part
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Studs
		p:SetAttribute("Offset", offset)
		p.Parent = m
		return p
	end
	local body = part(Vector3.new(0.9, 1.5, 3.2), CFrame.new(), col[1])
	part(Vector3.new(0.92, 0.6, 2.4), CFrame.new(0, -0.5, -0.2), col[2])
	part(Vector3.new(0.3, 1.6, 1), CFrame.new(0, 0, 2), col[1])
	part(Vector3.new(0.25, 0.7, 1), CFrame.new(0, 1, 0.2), col[1])
	part(Vector3.new(1, 0.3, 0.3), CFrame.new(0, 0.3, -1.1), Color3.fromRGB(30, 30, 36))
	m.PrimaryPart = body
	return m
end

local function placeFish(m: Model, cf: CFrame)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.CFrame = cf * (p:GetAttribute("Offset") :: CFrame)
		end
	end
end

local function leap(s: Spot, cycle: number)
	local a = s.Anchor
	local rng = Random.new(cycle * 31 + math.floor(a.Position.X))
	if not s.Fish then
		s.Fish = makeFish(math.floor(a.Position.X * 7 + a.Position.Z))
	end
	local fish = s.Fish :: Model
	local yaw = rng:NextNumber(0, math.pi * 2)
	local dist = rng:NextNumber(7, 11)
	local height = rng:NextNumber(5, 8)
	local start = a.Position - Vector3.new(0, 0.8, 0)
	local d = Vector3.new(math.cos(yaw), 0, math.sin(yaw)) * dist
	local home = a.CFrame
	emitAll(s)
	fish.Parent = workspace
	local t0 = os.clock()
	local DUR = 1.15
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local u = (os.clock() - t0) / DUR
		if u >= 1 or not fish.Parent then
			conn:Disconnect()
			fish.Parent = nil
			if a.Parent then
				-- splash where it lands, then put the anchor back
				a.CFrame = CFrame.new(start + d + Vector3.new(0, 0.8, 0))
				emitAll(s)
				a.CFrame = home
			end
			return
		end
		local pos = start + d * u + Vector3.new(0, 4 * height * u * (1 - u), 0)
		local vel = d + Vector3.new(0, 4 * height * (1 - 2 * u), 0)
		placeFish(fish, CFrame.lookAt(pos, pos + vel) * CFrame.Angles(0, 0, math.sin(u * 20) * 0.3))
	end)
end

local function fire(s: Spot, cycle: number, dist: number)
	if s.Kind == "FishLeap" then
		leap(s, cycle)
	else
		emitAll(s)
	end
	flash(s)
	if dist < SOUND_RANGE then
		local sound = s.Anchor:GetAttribute("Sound")
		if typeof(sound) == "string" then
			Sfx.Fx(sound, s.Anchor, (s.Anchor:GetAttribute("Volume") or 0.5) * (1 - dist / SOUND_RANGE * 0.6), s.Anchor:GetAttribute("Pitch") or 1, SOUND_RANGE)
		end
	end
end

local function step()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	for a, s in spots do
		if not a.Parent then
			unbind(a)
			continue
		end
		local dist = (a.Position - eye).Magnitude
		if dist > RANGE then
			s.Last = nil
			continue
		end
		local cycle = math.floor((now + s.Offset) / s.Period)
		if s.Last == nil then
			s.Last = cycle -- just came into range: wait for the next burst
		elseif cycle ~= s.Last then
			s.Last = cycle
			fire(s, cycle, dist)
		end
	end
end

function BiomeFxController.Init()
	for _, a in CollectionService:GetTagged("BiomeFx") do
		bind(a)
	end
	CollectionService:GetInstanceAddedSignal("BiomeFx"):Connect(bind)
	CollectionService:GetInstanceRemovedSignal("BiomeFx"):Connect(unbind)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			step()
		end
	end)
end

return BiomeFxController
