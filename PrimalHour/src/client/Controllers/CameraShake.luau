-- CameraShake: trauma-based shake (shake amount = trauma^2, trauma decays over time).
-- Sources: big-dino footsteps (anything tagged "BigFootsteps"), server events
-- (roars, explosions via the CameraShake remote) and taking damage.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CameraConfig = require(Shared.Config.Camera)
local Net = require(Shared.Modules.Net)

local Cfg = CameraConfig.Shake

local CameraShake = {}
CameraShake.Scale = 0.6 -- player setting (Settings app): 0 = off, 1 = full, 1.5 = extra

local trauma = 0
local time = 0
local seed = math.random() * 1000

-- Per tagged model: last position + footstep timer.
local walkers: { [Instance]: { lastPos: Vector3?, timer: number } } = {}

function CameraShake.AddTrauma(amount: number)
	trauma = math.clamp(trauma + amount, 0, 1)
end

-- Shake scaled by distance from the camera.
function CameraShake.ShakeAt(position: Vector3, intensity: number, radius: number)
	local camera = workspace.CurrentCamera
	local distance = (camera.CFrame.Position - position).Magnitude
	local falloff = 1 - math.clamp(distance / math.max(radius, 1), 0, 1)
	if falloff > 0 then
		CameraShake.AddTrauma(intensity * falloff * falloff)
	end
end

local function updateFootsteps(dt: number, cameraPos: Vector3)
	for model, info in walkers do
		if not model.Parent then
			walkers[model] = nil
			continue
		end
		local pos = (model :: Model):GetPivot().Position
		local last = info.lastPos
		info.lastPos = pos
		if not last or dt <= 0 then
			continue
		end
		local speed = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(last.X, 0, last.Z)).Magnitude / dt
		if speed < 1.5 then
			info.timer = 0
			continue
		end
		info.timer += dt
		local interval = model:GetAttribute("StepInterval") or 0.8
		if info.timer >= interval then
			info.timer -= interval
			local size = model:GetAttribute("ShakeSize") or 10
			local distance = (cameraPos - pos).Magnitude
			local falloff = 1 - math.clamp(distance / Cfg.FootstepMaxRange, 0, 1)
			local amount = size * Cfg.FootstepSizeScale * falloff * falloff
			CameraShake.AddTrauma(math.min(amount, Cfg.FootstepMaxTrauma))
		end
	end
end

-- Called by CameraController every frame. Returns a positional offset (camera space)
-- and a rotation CFrame to multiply onto the camera.
function CameraShake.Step(dt: number, cameraPos: Vector3): (Vector3, CFrame)
	updateFootsteps(dt, cameraPos)
	time += dt
	trauma = math.max(0, trauma - Cfg.TraumaDecay * dt)
	local shake = trauma * trauma * CameraShake.Scale
	if shake <= 1e-4 then
		return Vector3.zero, CFrame.identity
	end
	local t = time * Cfg.Frequency
	local nx = math.noise(seed, t, 0)
	local ny = math.noise(seed + 10, t, 0)
	local rx = math.noise(seed + 20, t, 0)
	local ry = math.noise(seed + 30, t, 0)
	local rz = math.noise(seed + 40, t, 0)
	local offset = Vector3.new(nx, ny, 0) * Cfg.MaxOffset * shake * 2
	local angle = math.rad(Cfg.MaxAngle) * shake * 2
	return offset, CFrame.Angles(rx * angle, ry * angle, rz * angle)
end

function CameraShake.GetTrauma(): number
	return trauma
end

local function trackWalker(model: Instance)
	if model:IsA("Model") then
		walkers[model] = { lastPos = nil, timer = 0 }
	end
end

local function hookCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		if health < last then
			CameraShake.AddTrauma((last - health) * Cfg.DamageTraumaPerHP)
		end
		last = health
	end)
end

function CameraShake.Init()
	for _, model in CollectionService:GetTagged("BigFootsteps") do
		trackWalker(model)
	end
	CollectionService:GetInstanceAddedSignal("BigFootsteps"):Connect(trackWalker)
	CollectionService:GetInstanceRemovedSignal("BigFootsteps"):Connect(function(model)
		walkers[model] = nil
	end)

	Net.Get("CameraShake").OnClientEvent:Connect(function(position, intensity, radius)
		if typeof(position) == "Vector3" and type(intensity) == "number" and type(radius) == "number" then
			CameraShake.ShakeAt(position, intensity, radius)
		end
	end)

	local player = Players.LocalPlayer
	if player.Character then
		task.spawn(hookCharacter, player.Character)
	end
	player.CharacterAdded:Connect(hookCharacter)
end

return CameraShake
