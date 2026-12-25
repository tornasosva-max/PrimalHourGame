-- UltimateController: [F] / gamepad R3 fires the equipped Ultimate at the reticle,
-- keeps the HUD charge ring in sync, and draws the client-side parts of Ultimates
-- (weak-point highlights, see-through-walls, haste, heal zone, sleep mist, inferno, vanish).

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)

local Controllers = script.Parent
local State = require(Controllers.State)
local Actions = require(Controllers.Actions)
local MovementController = require(Controllers.MovementController)
local Vfx = require(Controllers.Vfx)
local T = require(Shared.Config.VfxTextures)

local player = Players.LocalPlayer

local UltimateController = {}
local SURVIVAL = require(Shared.Modules.Place).IsSurvival

local function aimPoint(): Vector3
	local cam = workspace.CurrentCamera
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, cam }
	local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 150, params)
	return if hit then hit.Position else cam.CFrame.Position + cam.CFrame.LookVector * 150
end

local function highlightDinos(duration: number, radius: number, weakOnly: boolean)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local made = {}
	for _, dino in CollectionService:GetTagged("Damageable") do
		if dino:IsA("Model") and dino.PrimaryPart and (dino.PrimaryPart.Position - root.Position).Magnitude < radius then
			if weakOnly then
				local done = {}
				for _, p in dino:GetDescendants() do
					if p:IsA("BasePart") and (Weapons.WeakPoints[p:GetAttribute("Zone") or "Body"] or 1) > 1 then
						-- v126: box-rig dinos group their many boxes per zone (Skin_<Zone> models): one Highlight
						-- per zone group, not one per box (Roblox draws at most 31 Highlights at once)
						local group = p.Parent
						local target: Instance = if group and group ~= dino and group:IsA("Model") and group:GetAttribute("Zone") then group else p
						if done[target] then
							continue
						end
						done[target] = true
						local h = Instance.new("Highlight")
						h.Adornee = target
						h.FillColor = Color3.fromRGB(255, 140, 30)
						h.OutlineColor = Color3.fromRGB(255, 220, 120)
						h.FillTransparency = 0.3
						h.DepthMode = Enum.HighlightDepthMode.Occluded
						h.Parent = workspace.CurrentCamera
						table.insert(made, h)
					end
				end
			else
				local h = Instance.new("Highlight")
				h.Adornee = dino
				h.FillColor = Color3.fromRGB(255, 60, 60)
				h.FillTransparency = 0.6
				h.OutlineColor = Color3.fromRGB(255, 120, 120)
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.Parent = workspace.CurrentCamera
				table.insert(made, h)
			end
		end
	end
	task.delay(duration, function()
		for _, h in made do
			h:Destroy()
		end
	end)
end

local function sphere(position: Vector3, radius: number, color: Color3, duration: number, material: Enum.Material?)
	local s = Instance.new("Part")
	s.Anchored = true
	s.CanCollide = false
	s.CanQuery = false
	s.Shape = Enum.PartType.Ball
	s.Size = Vector3.one * radius * 2
	s.Position = position
	s.Color = color
	s.Material = material or Enum.Material.ForceField
	s.Transparency = 0.5
	s.Parent = workspace.CurrentCamera
	task.delay(duration, function()
		TweenService:Create(s, TweenInfo.new(0.4), { Transparency = 1 }):Play()
		Debris:AddItem(s, 0.45)
	end)
end

local function onFx(kind: string, position: Vector3, data)
	data = data or {}
	if kind == "WeakSight" then
		highlightDinos(data.Duration or 10, 220, true)
	elseif kind == "Wallhack" then
		highlightDinos(data.Duration or 8, data.Radius or 300, false)
	elseif kind == "Haste" then
		MovementController.SpeedMultiplier = data.Speed or 1.3
		MovementController.InfiniteStamina = true
		task.delay(data.Duration or 10, function()
			MovementController.SpeedMultiplier = 1
			MovementController.InfiniteStamina = false
		end)
	elseif kind == "HealZone" then
		-- a dome of soft green light, a glowing ring on the ground and healing pluses rising inside
		local r = data.Radius or 16
		local dur = data.Duration or 2
		local green = Color3.fromRGB(90, 230, 140)
		sphere(position, r, green, dur)
		local gp, gn = Vfx.Ground(position + Vector3.new(0, 2, 0), 10)
		local feet = gp or position - Vector3.new(0, 2.5, 0)
		Vfx.Decal(feet, gn, { Texture = T.Ring, Size = r * 2.1, Color = green, Glow = true, Brightness = 2, Life = dur + 0.4, FadeAt = 0.8, Grow = 0.25, Spin = 20 })
		Vfx.Shockwave(feet + Vector3.new(0, 0.3, 0), gn, r, green, 0.6)
		local a = Vfx.AttachAt(feet + Vector3.new(0, 0.5, 0))
		local plus = Vfx.Loop("Plus", a, math.clamp(r * 0.8, 6, 18), { Color = green:Lerp(Color3.new(1, 1, 1), 0.3), Spread = 60, Props = { Speed = NumberRange.new(4, 9) } })
		local glints = Vfx.Loop("RisingGlints", a, 8, { Color = green:Lerp(Color3.new(1, 1, 1), 0.4), Spread = 70, Scale = 0.8 })
		task.delay(dur, function()
			Vfx.StopLoop(plus)
			Vfx.StopLoop(glints)
			Vfx.Reap(a, 2)
		end)
		Vfx.Heal(feet + Vector3.new(0, 2, 0), { Color = green, Scale = 1.4 })
	elseif kind == "SleepMist" then
		-- a rolling bank of pale blue sleeping mist with drifting sparkles
		local r = data.Radius or 25
		local blue = Color3.fromRGB(170, 215, 255)
		sphere(position, r, Color3.fromRGB(140, 200, 255), 1.2)
		Vfx.Smoke(position, r * 0.8, 2.5, blue)
		Vfx.Emit("Glints", position + Vector3.new(0, 2, 0), 16, { Color = blue, Scale = 1.4, Spread = 180, Speed = r / 8 })
		Vfx.Shockwave(position, Vector3.yAxis, r, blue, 0.8)
	elseif kind == "Inferno" then
		-- a ring of fire that follows the caster for the whole duration
		local r = data.Radius or 18
		local dur = data.Duration or 8
		local who = data.Player
		local character = if typeof(who) == "Instance" and who:IsA("Player") then who.Character else nil
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		Vfx.Explosion(position, { Radius = r * 0.5, Scorch = false, Debris = false, Shake = 0.3 })
		if root then
			-- a dense wall of fire: tall tongues + wide low licks overlapping all the way round, embers
			-- and dark smoke curling off the top
			local spots = {}
			local n = math.clamp(math.floor(r * 1.2), 14, 26)
			local NR, NS = NumberRange.new, Vfx.NS
			for i = 1, n do
				local ang = i / n * math.pi * 2
				local att = Instance.new("Attachment")
				att.Parent = root
				att.CFrame = CFrame.new(math.cos(ang) * r * 0.55, -2.4, math.sin(ang) * r * 0.55)
				Vfx.Loop("FlameLoop", att, 10, { Spread = 16, Props = { Size = Vfx.FlameSize(2.3), Squash = Vfx.FlameSquash } })
				Vfx.Loop("FlameLoop", att, 6, { Spread = 65, Props = { Lifetime = NR(0.35, 0.6), Speed = NR(0.5, 1.6), Acceleration = Vector3.new(0, 2.5, 0), Size = NS(0, 3.4, 1, 1.1) } })
				if i % 2 == 0 then
					Vfx.Loop("Embers", att, 4, { Color = Vfx.Hot(Color3.fromRGB(255, 140, 40)), Size = 0.9 })
				end
				if i % 4 == 0 then
					Vfx.Loop("SmokeLoop", att, 1.2, { Size = 1.1, Props = { Acceleration = Vector3.new(0, 4, 0) } })
				end
				table.insert(spots, att)
			end
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 130, 40)
			light.Range = math.min(r * 1.8, 40)
			light.Brightness = 1.3 -- v145 light budget (was 2, flickering up to 2.8)
			light.Shadows = false
			light.Parent = root
			Vfx.Animate(dur, function(k)
				light.Brightness = (1.2 + math.noise(k * dur * 5, 0.1) * 0.4) * (1 - math.max(0, k - 0.9) / 0.1)
			end)
			task.delay(dur, function()
				for _, att in spots do
					for _, e in att:GetChildren() do
						Vfx.StopLoop(e)
					end
					Debris:AddItem(att, 1.2)
				end
				light:Destroy()
			end)
		end
	elseif kind == "Rewind" then
		-- a purple time vortex where you were
		local purple = Color3.fromRGB(170, 120, 255)
		Vfx.Emit("Swirl", position, 1, { Color = purple, Scale = 1.2 })
		Vfx.Emit("ImplodeRing", position, 1, { Color = purple:Lerp(Color3.new(1, 1, 1), 0.3), Scale = 0.8 })
		Vfx.Burst(position, { Color = purple, Radius = 6 })
	elseif kind == "Vanish" then
		local character = player.Character
		if character then
			for _, p in character:GetDescendants() do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = 0.6
				end
			end
			task.delay(data.Duration or 10, function()
				for _, p in character:GetDescendants() do
					if p:IsA("BasePart") then
						p.LocalTransparencyModifier = 0
					end
				end
			end)
		end
	end
end

function UltimateController.Init()
	local function sync()
		State.Set("UltCharge", player:GetAttribute("UltCharge") or 0)
	end
	player:GetAttributeChangedSignal("UltCharge"):Connect(sync)
	sync()

	Actions.Bind("PH_Ultimate", function(_, inputState)
		if inputState ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		if State.Vehicle then
			return Enum.ContextActionResult.Pass -- F flips vehicles while driving
		end
		if not player:GetAttribute("UltId") then
			if SURVIVAL then
				return Enum.ContextActionResult.Pass
			end
			require(Controllers.Parent.UI.NotifyUI).Toast("No Ultimate yet! Get one in SKILLS.", "Info")
			return Enum.ContextActionResult.Sink
		end
		if (player:GetAttribute("UltCharge") or 0) < 1 then
			return Enum.ContextActionResult.Sink
		end
		Net.Get("UseUltimate"):FireServer(aimPoint())
		return Enum.ContextActionResult.Sink
	end, true, if SURVIVAL then Enum.KeyCode.C else Enum.KeyCode.F, Enum.KeyCode.ButtonR3) -- (F eats in a run)
	ContextActionService:SetTitle("PH_Ultimate", "ULT")
	ContextActionService:SetPosition("PH_Ultimate", UDim2.new(1, -170, 1, -310))

	Net.Get("ItemFx").OnClientEvent:Connect(onFx)
end

return UltimateController
