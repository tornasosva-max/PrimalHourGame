-- RunFx (v176, survival place only): what you see and hear of the fights and of the things you built.
--   * spit that flies through the air, the red circle of a slam, the red stripe of a charge: everything that hurts
--     is shown first, so you can step aside (Services/Survival/Fighters)
--   * walls that shake, spikes, a puff when something is built or taken down
--   * the roof of a raid building disappears while you are in it; the bits of a drill turn
-- Few parts, all local: made for phones.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)

local Controllers = script.Parent
local CameraShake = require(Controllers.CameraShake)
local SfxController = require(Controllers.SfxController)

local RunFx = {}

local player = Players.LocalPlayer
local FLAT = Vector3.new(1, 0, 1)
local C3 = Color3.fromRGB
local RED = C3(255, 50, 40)
local fx: Folder

local function part(size: Vector3, cf: CFrame, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Size, p.CFrame, p.Color, p.Transparency = size, cf, color, transparency
	p.Parent = fx
	return p
end

local function near(pos: Vector3, studs: number): boolean
	return (pos - workspace.CurrentCamera.CFrame.Position).Magnitude < studs
end

local function bits(pos: Vector3, color: Color3, n: number, power: number?)
	for _ = 1, n do
		local p = part(Vector3.one * (0.3 + math.random() * 0.5), CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), color, 0)
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = false
		local k = power or 1
		p.AssemblyLinearVelocity = Vector3.new(math.random(-13, 13), math.random(8, 24), math.random(-13, 13)) * k
		TweenService:Create(p, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.one * 0.05 }):Play()
		Debris:AddItem(p, 0.65)
	end
end

local on: { [string]: (any) -> () } = {}
local shots: { any } = {}

function on.Shot(d)
	if not near(d.From, 200) then
		return
	end
	local ball = part(Vector3.new(1.3, 1.3, 1.3), CFrame.new(d.From), d.Color, 0)
	ball.Shape = Enum.PartType.Ball
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.5, 0), Vector3.new(0, -0.5, 0)
	a0.Parent, a1.Parent = ball, ball
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(d.Color)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Lifetime, trail.LightEmission, trail.FaceCamera = 0.28, 0.6, true
	trail.Parent = ball
	table.insert(shots, { Part = ball, From = d.From, Dir = d.Dir, Speed = d.Speed, At = os.clock(), Range = d.Range })
	SfxController.Fx("Spit", d.From, 0.9, 0.9 + math.random() * 0.2)
end

function on.ShotHit(d)
	-- the closest one that flies there is the one that hit
	local best, bd = nil, 9
	for i, s in shots do
		local gap = (s.Part.Position - d.Pos).Magnitude
		if gap < bd then
			best, bd = i, gap
		end
	end
	if best then
		shots[best].Part:Destroy()
		table.remove(shots, best)
	end
	if near(d.Pos, 150) then
		bits(d.Pos, d.Color, 7)
		SfxController.Fx("Splat", d.Pos, 0.7)
	end
end

-- v181: Dr. Rosa throws a heal: a little bottle that flies in a curve and bursts into green sparks
local GREEN = C3(120, 255, 140)
function on.HealToss(d)
	if not near(d.From, 220) then
		return
	end
	local bottle = part(Vector3.new(1, 1.2, 1), CFrame.new(d.From), GREEN, 0)
	local cork = part(Vector3.new(0.5, 0.5, 0.5), CFrame.new(d.From), C3(150, 104, 60), 0)
	cork.Material = Enum.Material.SmoothPlastic
	local t0, dist = os.clock(), (d.To - d.From).Magnitude
	SfxController.Fx("Whoosh", d.From, 0.6, 1.3)
	local c
	c = RunService.RenderStepped:Connect(function()
		local k = math.min(1, (os.clock() - t0) / d.Time)
		local cf = CFrame.new(d.From:Lerp(d.To, k) + Vector3.new(0, math.sin(k * math.pi) * (2 + dist * 0.16), 0)) * CFrame.Angles(k * 11, k * 4, 0)
		bottle.CFrame, cork.CFrame = cf, cf * CFrame.new(0, 0.8, 0)
		if k >= 1 then
			c:Disconnect()
			bottle:Destroy()
			cork:Destroy()
		end
	end)
end
function on.HealHit(d)
	if near(d.Pos, 200) then
		bits(d.Pos, GREEN, 9, 0.8)
		SfxController.Fx("Splat", d.Pos, 0.5, 1.5)
	end
	if table.find(d.Ids, player.UserId) then
		SfxController.Fx("SeedPop", nil, 0.8, 1.3)
		require(Controllers.Parent.UI.RunUI).Float(d.Pos + Vector3.new(0, 3, 0), "\u{1F49A}", `+{d.N}`)
	end
end

local function stepShots()
	local t = os.clock()
	for i = #shots, 1, -1 do
		local s = shots[i]
		local flown = (t - s.At) * s.Speed
		if flown > s.Range + 4 then
			s.Part:Destroy()
			table.remove(shots, i)
		else
			s.Part.CFrame = CFrame.lookAlong(s.From + s.Dir * flown, s.Dir)
		end
	end
end

-- a flat red circle that fills up: when it is full it hits
function on.Slam(d)
	if not near(d.Pos, 170) then
		return
	end
	local lay = CFrame.new(d.Pos + Vector3.new(0, 0.24, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	local edge = part(Vector3.new(0.12, d.Radius * 2, d.Radius * 2), lay, RED, 0.72)
	local fill = part(Vector3.new(0.2, 1, 1), lay * CFrame.new(0.08, 0, 0), RED, 0.45)
	edge.Shape, fill.Shape = Enum.PartType.Cylinder, Enum.PartType.Cylinder
	TweenService:Create(fill, TweenInfo.new(d.Time, Enum.EasingStyle.Linear), { Size = Vector3.new(0.2, d.Radius * 2, d.Radius * 2) }):Play()
	SfxController.Fx("LeapWhoosh", d.Pos, 0.6, 0.6)
	task.delay(d.Time, function()
		SfxController.Fx("BigThud", d.Pos, 1, 0.8)
		if near(d.Pos, 60) then
			CameraShake.AddTrauma(0.3)
		end
		for _, p in { edge, fill } do
			TweenService:Create(p, TweenInfo.new(0.2), { Transparency = 1 }):Play()
			Debris:AddItem(p, 0.25)
		end
	end)
end

-- a red stripe on the ground: it will storm along it
function on.Dash(d)
	if not near(d.From, 170) then
		return
	end
	local to = d.To - d.From
	local long = to.Magnitude
	local base = CFrame.lookAt(d.From, d.To) + Vector3.new(0, 0.24, 0)
	local edge = part(Vector3.new(d.Width, 0.12, long), base * CFrame.new(0, 0, -long / 2), RED, 0.72)
	local fill = part(Vector3.new(d.Width, 0.2, 0.1), base * CFrame.new(0, 0.06, 0), RED, 0.45)
	TweenService:Create(fill, TweenInfo.new(d.Time, Enum.EasingStyle.Linear), { Size = Vector3.new(d.Width, 0.2, long), CFrame = base * CFrame.new(0, 0.06, -long / 2) }):Play()
	task.delay(d.Time, function()
		SfxController.Fx("DashWhoosh", d.From, 0.9, 0.8)
		for _, p in { edge, fill } do
			TweenService:Create(p, TweenInfo.new(0.35), { Transparency = 1 }):Play()
			Debris:AddItem(p, 0.4)
		end
	end)
end

-- What you built ------------------------------------------------------------------------------------------------------

local shaking: { [Instance]: boolean } = {}
function on.BuildHit(d)
	if not near(d.Pos, 170) then
		return
	end
	bits(d.Pos, C3(196, 146, 90), 4)
	SfxController.Fx("Bonk", d.Pos, 0.9, 0.7 + math.random() * 0.15)
	local m = d.Model
	if m and m.Parent and not shaking[m] then
		shaking[m] = true
		local base = m:GetPivot()
		local t0 = os.clock()
		local c
		c = RunService.Heartbeat:Connect(function()
			local t = os.clock() - t0
			if not m.Parent or t > 0.25 then
				c:Disconnect()
				shaking[m] = nil
				if m.Parent then
					m:PivotTo(base)
				end
				return
			end
			m:PivotTo(base * CFrame.Angles(math.sin(t * 50) * 0.05 * (1 - t / 0.25), 0, 0))
		end)
	end
end

function on.SpikeHit(d)
	bits(d.Pos, C3(255, 90, 70), 4, 0.8)
	SfxController.Fx("MeleeWhoosh", d.Pos, 0.5, 1.5)
end

function on.BuiltUp(d)
	bits(d.Pos + Vector3.new(0, 0.6, 0), C3(214, 196, 160), 8, 0.8)
	SfxController.Fx("BigThud", d.Pos, 0.6, 1.5)
	SfxController.Fx("PlaceDown", d.Pos, 1)
	-- it drops in and squashes
	for _, m in CollectionService:GetTagged("RunBuild") do
		if m:IsA("Model") and m:GetAttribute("Id") == d.Id and (m:GetPivot().Position - d.Pos).Magnitude < 0.5 then
			local base = m:GetPivot()
			local t0 = os.clock()
			local c
			c = RunService.RenderStepped:Connect(function()
				local k = math.min(1, (os.clock() - t0) / 0.16)
				if m.Parent then
					m:PivotTo(base + Vector3.new(0, (1 - k * k) * 1.4, 0))
				end
				if k >= 1 or not m.Parent then
					c:Disconnect()
				end
			end)
			break
		end
	end
end

function on.Unbuilt(d)
	bits(d.Pos + Vector3.new(0, 1.5, 0), C3(196, 146, 90), 10)
	SfxController.Fx("Rubble", d.Pos, 0.6, 1.3)
end

function on.Gate(d)
	SfxController.Fx("GateMove", d.Pos, 1)
	if near(d.Pos, 80) then
		CameraShake.AddTrauma(0.25)
	end
end

-- the jobs in the raids (v180, Survival/RaidGoals)
function on.RaidSearch(d)
	bits(d.Pos + Vector3.new(0, 3, 0), C3(150, 104, 66), 6)
	SfxController.Fx("Click", d.Pos, 1, 0.7)
end
function on.RaidTake(d)
	SfxController.Fx("Pickup", d.Pos, 0.9, 0.8)
end
function on.RaidFill(d)
	SfxController.Fx("PowerUp", d.Pos, 0.8, 0.9 + d.N * 0.12)
	bits(d.Pos, C3(255, 214, 90), 12)
end
function on.RaidFire(d)
	SfxController.Fx("PowerUp", d.Pos, 0.6, 1.4)
	bits(d.Pos + Vector3.new(0, 4, 0), C3(255, 150, 50), 14)
end
function on.RaidFireOut(d)
	SfxController.Fx("PowerDown", d.Pos, 0.6, 1.3)
	bits(d.Pos + Vector3.new(0, 4, 0), C3(90, 86, 92), 10)
end
function on.RaidSwitch(d)
	SfxController.Fx("PowerUp", d.Pos, 0.9, 0.9 + d.N * 0.1)
	bits(d.Pos + Vector3.new(0, 5, 0), C3(120, 240, 140), 12)
end
function on.RaidSmash(d)
	SfxController.Fx("Rubble", d.Pos, 1, 1.4)
	bits(d.Pos, C3(255, 170, 44), 26)
	if near(d.Pos, 70) then
		CameraShake.AddTrauma(0.35)
	end
end
local function boom(d)
	SfxController.Fx("Boom", d.Pos, 1)
	SfxController.Fx("Rubble", d.Pos, 1, 0.9)
	bits(d.Pos, C3(150, 220, 170), 26)
	if near(d.Pos, 110) then
		CameraShake.AddTrauma(0.6)
	end
end
on.RaidTank, on.RaidBlast = boom, boom

function on.SkipSet(d)
	bits(d.Pos + Vector3.new(0, 3.5, 0), C3(180, 110, 255), 16)
end

-- Inside a raid building? (v177: real floors and ceilings, nothing has to be hidden any more) ------------------------------

local under: { [Instance]: boolean } = {}
local function stepRoofs()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, m in CollectionService:GetTagged("RunLandmark") do
		local cf = m:GetAttribute("Origin")
		local inside = false
		if cf and root then
			local o = cf:PointToObjectSpace(root.Position)
			inside = math.abs(o.X) < 37 and math.abs(o.Z) < 40 and o.Y < (if m.Name == "Landmark_Tower" then 11 else 48) and m.Name ~= "Landmark_Temple"
		end
		if inside ~= (under[m] == true) then
			under[m] = inside or nil
		end
	end
	for m in under do
		if not m.Parent then
			under[m] = nil
		end
	end
end

function RunFx.Inside(): boolean
	return next(under) ~= nil
end

function RunFx.Init()
	fx = Instance.new("Folder")
	fx.Name = "PH_RunFights"
	fx.Parent = workspace
	Net.Get("Run").OnClientEvent:Connect(function(kind, data)
		local fn = on[kind]
		if fn then
			fn(data or {})
		end
	end)
	local slow = 0
	RunService.RenderStepped:Connect(function(dt)
		stepShots()
		slow += dt
		if slow > 0.15 then
			slow = 0
			stepRoofs()
		end
	end)
end

return RunFx