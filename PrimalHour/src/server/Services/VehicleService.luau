-- VehicleService: buying, painting, deploying, health/repair, flipping, rams, the
-- jeep's mounted gun and the Hauler capture bonus. The driver's client owns the
-- vehicle's physics (smooth driving); the server checks everything else.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local VehicleBuilder = require(Shared.Modules.VehicleBuilder)
local WorldShape = require(Shared.Modules.WorldShape)
local Net = require(Shared.Modules.Net)
local VfxEmitters = require(Shared.Modules.VfxEmitters)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DamageService = require(Services.DamageService)
local RewardService = require(Services.RewardService)
local EffectsService = require(Services.EffectsService)

local VehicleService = {}

local active: { [Player]: Model } = {}
local lastDeploy: { [Player]: number } = {}
local lastGunFire: { [Player]: number } = {}
local folder: Folder

-- Open yard in front of the main gate; vehicles face north, out of the outpost.
local DEPLOY_POINT = Vector3.new(0, 23, 850) -- on the road, lined up with the north gate

local function result(ok: boolean, message: string, missing: { [string]: number }?)
	return { Ok = ok, Message = message, Missing = missing }
end

function VehicleService.GetActive(player: Player): Model?
	return active[player]
end

function VehicleService.Recall(player: Player)
	local v = active[player]
	active[player] = nil
	if v then
		v:Destroy()
	end
end

local function driverOf(model: Model): Player?
	local seat = model:FindFirstChild("DriverSeat") :: VehicleSeat?
	local hum = seat and seat.Occupant
	return hum and Players:GetPlayerFromCharacter(hum.Parent) or nil
end

local function setOwner(model: Model, player: Player?)
	local chassis = model.PrimaryPart
	if chassis and chassis:CanSetNetworkOwnership() then
		chassis:SetNetworkOwner(player)
	end
end

-- v166: near water, the airboat drops right next to you (same biome, so never behind a locked gate)
local function waterNear(from: Vector3): Vector3?
	local BoatLoot = require(Services.BoatLootService)
	BoatLoot.Survey()
	local OpenWater = BoatLoot.OpenWater
	local biome = WorldShape.BiomeAt(from.X, from.Z)
	for r = 12, 168, 12 do
		local n = 6 + r // 12
		for i = 1, n do
			local a = i / n * math.pi * 2
			local x, z = from.X + math.cos(a) * r, from.Z + math.sin(a) * r
			if WorldShape.BiomeAt(x, z) == biome and OpenWater(x, z, 8) then
				return Vector3.new(x, WorldShape.SeaLevel, z)
			end
		end
	end
	return nil
end

function VehicleService.Deploy(player: Player, id: string): any
	local data = DataService.GetData(player)
	local def = Vehicles.List[id]
	if not data or not def or not data.Vehicles[id] then
		return result(false, "You don't own that vehicle.")
	end
	if def.Terrain == "Air" then
		return result(false, "Jump off a cliff, then jump again to fly!")
	end
	if os.clock() - (lastDeploy[player] or 0) < Vehicles.DeployCooldown then
		return result(false, "Almost ready! Try again in a moment.")
	end
	lastDeploy[player] = os.clock()
	VehicleService.Recall(player)
	local style = data.Vehicles[id]
	local model = VehicleBuilder.Build(id, style.Paint, style.Stripe)
	if not model then
		return result(false, "Unavailable.")
	end
	model:SetAttribute("Owner", player.UserId)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local spawnAt = DEPLOY_POINT
	if def.Terrain == "Water" and root and player:GetAttribute("InMainBase") ~= true then
		spawnAt = waterNear(root.Position) or DEPLOY_POINT
	end
	model:PivotTo(CFrame.new(spawnAt + Vector3.new(0, (model:GetAttribute("GroundOffset") or def.Size.Y) + 0.3, 0)))
	if def.Terrain == "Water" then
		-- light enough to float when nobody is in it (it used to sink to the river bed)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.CustomPhysicalProperties = PhysicalProperties.new(if d.CanCollide then 0.25 else 0.01, 0.4, 0.1)
			end
		end
	end
	-- its owner always has it loaded, so the "YOUR BOAT" marker (UI/RideUI) works from anywhere
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	model:AddPersistentPlayer(player)
	model.Parent = folder
	active[player] = model

	local seat = model:FindFirstChild("DriverSeat") :: VehicleSeat
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local driver = driverOf(model)
		setOwner(model, driver)
	end)
	task.defer(setOwner, model, player)
	local close = root ~= nil and (root.Position - spawnAt).Magnitude < 40
	return result(true, if close then "Your ride is here! Hop in!" else "Follow the arrow to your ride!")
end

function VehicleService.Buy(player: Player, id: string): any
	local data = DataService.GetData(player)
	local def = Vehicles.List[id]
	if not data or not def then
		return result(false, "Unknown vehicle.")
	end
	if data.Vehicles[id] then
		return result(false, "Already owned.")
	end
	-- v138: vehicles open with your Explorer Level (Config.Levels)
	local open, why = require(Services.LevelService).Check(player, id)
	if not open then
		return result(false, why or "Locked.")
	end
	if player:GetAttribute("InMainBase") ~= true then
		return result(false, "Visit the Garage terminal at the outpost.")
	end
	if data.Currencies.Credits < def.Cost then
		return result(false, "Not enough Credits.", { Credits = def.Cost - data.Currencies.Credits })
	end
	DataService.SpendCurrency(player, "Credits", def.Cost, "Vehicle:" .. id)
	data.Vehicles[id] = { Paint = "Olive", Stripe = "Chronos" }
	DataService.Replicate(player, "Vehicles")
	return result(true, `{def.Name} is in your garage.`)
end

function VehicleService.Paint(player: Player, id: string, paint: any, stripe: any): any
	local data = DataService.GetData(player)
	local entry = data and data.Vehicles[id]
	if not entry or type(paint) ~= "string" or not Vehicles.Paints[paint] then
		return result(false, "Invalid paint.")
	end
	if type(stripe) ~= "string" or not table.find(Vehicles.Stripes, stripe) then
		stripe = entry.Stripe
	end
	if entry.Paint == paint and entry.Stripe == stripe then
		return result(true, "No change.")
	end
	if not DataService.SpendCurrency(player, "Credits", Vehicles.PaintCost, "Paint") then
		return result(false, "Not enough Credits.", { Credits = Vehicles.PaintCost - data.Currencies.Credits })
	end
	entry.Paint = paint
	entry.Stripe = stripe
	DataService.Replicate(player, "Vehicles")
	local v = active[player]
	if v and v:GetAttribute("VehicleId") == id then
		VehicleBuilder.ApplyStyle(v, paint, stripe)
	end
	return result(true, "Fresh paint applied.")
end

-- Damage / repair ------------------------------------------------------------------------------

function VehicleService.Damage(model: Model, amount: number, flipFrom: Vector3?, flipForce: number?)
	local hp = math.max(0, (model:GetAttribute("Health") or 0) - amount)
	model:SetAttribute("Health", hp)
	if flipFrom and flipForce and model.PrimaryPart then
		local def = Vehicles.List[model:GetAttribute("VehicleId") or ""]
		-- armored trucks shrug off hits; light vehicles get shoved, not launched
		if def and def.Armored then
			flipForce = 0
		elseif def and def.Size.Z >= 12 then
			flipForce *= 0.5
		end
		local chassis = model.PrimaryPart
		local seat = model:FindFirstChild("DriverSeat") :: VehicleSeat?
		local hum = seat and seat.Occupant
		local driver = hum and Players:GetPlayerFromCharacter(hum.Parent)
		if flipForce > 0 then
			if driver then
				-- the driver's client owns the physics, so the shove has to happen there
				Net.Get("VehicleShove"):FireClient(driver, flipFrom, flipForce)
			else
				local dir = (chassis.Position - flipFrom) * Vector3.new(1, 0, 1)
				if dir.Magnitude > 0.1 then
					chassis:ApplyImpulse(dir.Unit * math.min(flipForce, 12) * chassis.AssemblyMass) -- (v166: a nudge, it used to fly off)
				end
			end
		end
	end
	if hp <= 0 and not model:GetAttribute("Wrecked") then
		model:SetAttribute("Wrecked", true)
		if model.PrimaryPart then
			Net.Get("ItemFx"):FireAllClients("Burst", model.PrimaryPart.Position, { Radius = 10 })
			EffectsService.ShakeAt(model.PrimaryPart.Position, 0.5, 90)
			-- burning wreck: flames licking out of the engine, sparks and a thick black plume
			local chassis = model.PrimaryPart
			local top = Vector3.new(0, chassis.Size.Y * 0.5 + 0.4, 0)
			VfxEmitters.Fire(chassis, 2.4, nil, { Offset = top, Name = "WreckFx", NoSmoke = true })
			VfxEmitters.Sparks(chassis, 0.8, nil, { Offset = top, Name = "WreckFx", Rate = 0.6 })
			VfxEmitters.Smoke(chassis, 3, Color3.fromRGB(34, 32, 32), 0.7, { Offset = top + Vector3.new(0, 1.5, 0), Name = "WreckSmoke", Lift = 4 })
		end
		-- kick everyone out
		for _, s in model:GetDescendants() do
			if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then
				s.Occupant.Sit = false
				s.Occupant.Jump = true
			end
		end
	end
end

-- Wrench: hold the Repair prompt on a damaged vehicle.
local function addRepairPrompt(model: Model)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RepairPrompt"
	prompt.ActionText = "Repair"
	prompt.ObjectText = "Vehicle"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = model.PrimaryPart
	local function occupied(): boolean
		for _, s in model:GetDescendants() do
			if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then
				return true
			end
		end
		return false
	end
	prompt.Triggered:Connect(function(player)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if (hum and hum.SeatPart) or occupied() then
			RewardService.Toast(player, "Everyone get out first!", "Warning")
			return
		end
		local max = model:GetAttribute("MaxHealth") or 1
		local hp = model:GetAttribute("Health") or 0
		model:SetAttribute("Health", math.min(max, hp + Vehicles.RepairPerSecond * 3))
		if model:GetAttribute("Health") > max * 0.2 and model:GetAttribute("Wrecked") then
			model:SetAttribute("Wrecked", nil)
			for _, name in { "WreckFx", "WreckSmoke" } do
				local fx = model.PrimaryPart:FindFirstChild(name)
				if fx then
					VfxEmitters.Fade(fx:GetChildren() :: any)
					task.delay(5, function()
						fx:Destroy()
					end)
				end
			end
		end
		RewardService.Toast(player, `Repaired: {math.floor(model:GetAttribute("Health"))}/{max}`, "Info")
	end)
	local function refresh()
		prompt.Enabled = (model:GetAttribute("Health") or 0) < (model:GetAttribute("MaxHealth") or 0) and not occupied()
	end
	model:GetAttributeChangedSignal("Health"):Connect(refresh)
	for _, s in model:GetDescendants() do
		if s:IsA("Seat") or s:IsA("VehicleSeat") then
			s:GetPropertyChangedSignal("Occupant"):Connect(refresh)
		end
	end
end

-- Enter: press E near a vehicle to take the driver seat (owner first) or the next free seat.
local function addEnterPrompt(model: Model)
	local chassis = model.PrimaryPart
	if not chassis then
		return
	end
	local def = Vehicles.List[model:GetAttribute("VehicleId") or ""]
	local seats = {}
	for _, s in model:GetChildren() do
		if s:IsA("Seat") or s:IsA("VehicleSeat") then
			table.insert(seats, s)
		end
	end
	table.sort(seats, function(a, b)
		local ra = if a.Name == "DriverSeat" then 0 elseif a.Name == "GunnerSeat" then 2 else 1
		local rb = if b.Name == "DriverSeat" then 0 elseif b.Name == "GunnerSeat" then 2 else 1
		if ra ~= rb then
			return ra < rb
		end
		return a.Name < b.Name
	end)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "EnterPrompt"
	prompt.ActionText = "Get in"
	prompt.ObjectText = def and def.Name or "Vehicle"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = math.max(10, (def and def.Size.Z or 10) * 0.6)
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.UIOffset = Vector2.new(0, 40)
	prompt.Parent = chassis
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 or hum.SeatPart then
			return
		end
		if model:GetAttribute("Wrecked") then
			RewardService.Toast(player, "It's wrecked. Repair it first.", "Warning")
			return
		end
		local isOwner = model:GetAttribute("Owner") == player.UserId
		for _, s in seats do
			if not s.Occupant and not s.Disabled then
				-- only the owner can take the wheel; friends ride along
				if s.Name == "DriverSeat" and not isOwner and #seats > 1 then
					continue
				end
				s:Sit(hum)
				return
			end
		end
		RewardService.Toast(player, "No free seats.", "Info")
	end)
	local function refresh()
		local free = false
		for _, s in seats do
			if not s.Occupant then
				free = true
			end
		end
		prompt.Enabled = free and not model:GetAttribute("Wrecked")
	end
	for _, s in seats do
		s:GetPropertyChangedSignal("Occupant"):Connect(refresh)
	end
	model:GetAttributeChangedSignal("Wrecked"):Connect(refresh)
	refresh()
end

-- Rams: the Hauler (and any vehicle above 40 studs/s) damages dinos it plows into.
local function ramTick()
	for _, model in folder:GetChildren() do
		local chassis = model.PrimaryPart
		local def = Vehicles.List[model:GetAttribute("VehicleId") or ""]
		if chassis and def and not model:GetAttribute("Wrecked") then
			local speed = chassis.AssemblyLinearVelocity.Magnitude
			if speed > 25 then
				local driver = driverOf(model)
				for _, target in DamageService.TargetsInRadius(chassis.Position, def.Size.Z * 0.6) do
					local last = target:GetAttribute("LastRammed") or 0
					if workspace:GetServerTimeNow() - last > 1 then
						target:SetAttribute("LastRammed", workspace:GetServerTimeNow())
						local dmg = (def.RamDamage or 20) * math.clamp(speed / 40, 0.5, 2)
						DamageService.Apply(target, dmg, { Player = driver, Kind = "Ram", Weapon = model.Name })
						DamageService.Knockback(target, chassis.Position, 40)
						DamageService.Stagger(target, 1)
						if not def.Armored then
							VehicleService.Damage(model, dmg * 0.3)
						end
					end
				end
			end
		end
	end
end

-- Jeep mounted gun --------------------------------------------------------------------------------

local function onVehicleFire(player: Player, origin: any, direction: any)
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or direction.Magnitude < 0.9 then
		return
	end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat or seat.Name ~= "GunnerSeat" then
		return
	end
	local model = seat.Parent :: Model
	local def = Vehicles.List[model:GetAttribute("VehicleId") or ""]
	if not def or not def.Gun or model:GetAttribute("Wrecked") then
		return
	end
	local now = os.clock()
	if now - (lastGunFire[player] or 0) < 0.85 / def.Gun.FireRate then
		return
	end
	lastGunFire[player] = now
	local gun = model:FindFirstChild("Gun") :: BasePart?
	if not gun or (gun.Position - origin).Magnitude > 12 then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, character }
	local hit = workspace:Raycast(origin, direction.Unit * def.Gun.Range, params)
	local to = if hit then hit.Position else origin + direction.Unit * def.Gun.Range
	if hit then
		local target, zone = DamageService.TargetFromPart(hit.Instance)
		if target then
			local dealt, killed, weak = DamageService.Apply(target, def.Gun.Damage, { Player = player, Weapon = "JeepGun", Zone = zone, Kind = "Bullet" })
			Net.Get("HitConfirm"):FireClient(player, to, math.floor(dealt), weak, killed)
		end
	end
	Net.Get("ShotFx"):FireAllClients(nil, "JeepGun", origin, { to })
end

-- Hauler capture bonus (hooked into HuntService payouts)
function VehicleService.HaulerBonus(player: Player, kind: string): number
	if kind ~= "Capture" then
		return 1
	end
	local v = active[player]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if v and root and v:GetAttribute("VehicleId") == "HaulerTruck" and v.PrimaryPart then
		local def = Vehicles.List.HaulerTruck
		if (v.PrimaryPart.Position - root.Position).Magnitude < def.CaptureBonusRadius then
			return 1 + def.CaptureBonus
		end
	end
	return 1
end

function VehicleService.Init()
	-- vehicles drive through small props (lanterns, crates, rocks) instead of bouncing off them
	local PhysicsService = game:GetService("PhysicsService")
	for _, g in { "Vehicles", "Props" } do
		pcall(function()
			if not PhysicsService:IsCollisionGroupRegistered(g) then
				PhysicsService:RegisterCollisionGroup(g)
			end
		end)
	end
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable("Vehicles", "Props", false)
	end)
	folder = Instance.new("Folder")
	folder.Name = "Vehicles"
	folder.Parent = workspace

	folder.ChildAdded:Connect(function(model)
		if model:IsA("Model") then
			task.defer(addRepairPrompt, model)
			task.defer(addEnterPrompt, model)
		end
	end)

	Net.OnServerInvoke("Vehicle", 4, 10, function(player, action, id, a, b)
		if type(id) ~= "string" and action ~= "Recall" then
			return result(false, "Invalid.")
		end
		if action == "Buy" then
			return VehicleService.Buy(player, id)
		elseif action == "Deploy" then
			return VehicleService.Deploy(player, id)
		elseif action == "Paint" then
			return VehicleService.Paint(player, id, a, b)
		elseif action == "Recall" then
			VehicleService.Recall(player)
			return result(true, "Vehicle returned to the garage.")
		end
		return result(false, "Unknown action.")
	end)
	Net.OnServerEvent("VehicleFire", 10, 10, onVehicleFire)
	Net.OnServerEvent("VehicleInput", 4, 3, function(player, action)
		if action == "GlideOn" or action == "GlideOff" or action == "GlideLand" then
			-- wingsuit: everyone sees the glide pose + trail (character attribute "Gliding"),
			-- and a forward roll when you touch down (LandRollAt)
			local data = DataService.GetData(player)
			local character = player.Character
			if character then
				character:SetAttribute("Gliding", action == "GlideOn" and data ~= nil and data.Vehicles.Wingsuit ~= nil or nil)
				if action == "GlideLand" then
					character:SetAttribute("LandRollAt", workspace:GetServerTimeNow())
				end
			end
		elseif action == "Flip" then
			local v = active[player]
			if v and v.PrimaryPart and v.PrimaryPart.CFrame.UpVector.Y < 0.5 then
				local pos = v.PrimaryPart.Position
				v:PivotTo(CFrame.new(pos + Vector3.new(0, 5, 0)) * CFrame.Angles(0, select(2, v.PrimaryPart.CFrame:ToOrientation()), 0))
			end
		elseif action == "Horn" then
			local v = active[player]
			if v and v.PrimaryPart then
				EffectsService.ShakeAt(v.PrimaryPart.Position, 0.05, 30)
				Net.Get("ItemFx"):FireAllClients("Horn", v.PrimaryPart.Position, { Vehicle = v })
				-- the horn scares small dinos
				for _, t in DamageService.TargetsInRadius(v.PrimaryPart.Position, 40) do
					if (t:GetAttribute("Size") or 10) <= 6 then
						DamageService.Scare(t, 3)
					end
				end
			end
		end
	end)

	local HuntService = require(Services.HuntService)
	table.insert(HuntService.PayoutModifiers, function(player, _, kind)
		return VehicleService.HaulerBonus(player, kind)
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.2 then
			acc = 0
			ramTick()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		VehicleService.Recall(player)
		lastDeploy[player] = nil
		lastGunFire[player] = nil
	end)
end

return VehicleService
