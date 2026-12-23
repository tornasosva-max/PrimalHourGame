-- GameSfxController: sounds for game events (ids in Config.Audio.Fx).
--  * dinos: bite (AttackAt), hurt yelp (Health drops), death cry + body fall (Dead), wing flaps,
--    spit / fire breath / stomp (ItemFx)
--  * vehicles: looping engines that rise in pitch with speed, horn, crash (Health drops), wingsuit wind
--  * base: main gate grinding + alarm (MainGateOpen), supply drop landing
--  * throwables: explosion, flashbang, smoke hiss, tar splat, snare snap
--  * you: cargo pickup, selling (ka-ching), purchases, level up, rewards, tablet, downed / revived
--  * night boss risen / killed stings
-- Every sound goes through the Sound effects channel (Settings app slider).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Vehicles = require(Shared.Config.Vehicles)
local Net = require(Shared.Modules.Net)

local Controllers = script.Parent
local SfxController = require(Controllers.SfxController)
local AudioController = require(Controllers.AudioController)
local State = require(Controllers.State)

local GameSfxController = {}

local player = Players.LocalPlayer
local Fx = SfxController.Fx

local function camPos(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

local function near(pos: Vector3, range: number): boolean
	return (pos - camPos()).Magnitude <= range
end

-- Looping sound helper (engines, wind) ------------------------------------------------------------

local function makeLoop(name: string, parent: Instance): Sound?
	local def = Audio.Fx[name]
	if not def or def.Id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "PH_" .. name
	s.SoundId = "rbxassetid://" .. def.Id
	s.Looped = true
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = 220
	s.SoundGroup = AudioController.GetSfxGroup()
	s.Parent = parent
	s:Play()
	return s
end

-- Dinos -------------------------------------------------------------------------------------------

local hurtCooldown: { [Model]: number } = {}
local flapNext: { [Model]: number } = {}

local function dinoSize(model: Model): number
	return model:GetAttribute("Size") or 6
end

local function headOf(model: Model): BasePart?
	return (model:FindFirstChild("Skull") or model.PrimaryPart) :: BasePart?
end

local function watchDino(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local m = model :: Model
	local lastHealth = m:GetAttribute("Health") or 0

	-- bite: lands at the lunge of the attack animation
	m:GetAttributeChangedSignal("AttackAt"):Connect(function()
		local head = headOf(m)
		if head and near(head.Position, 160) and not (m.Parent == Players.LocalPlayer.Character and m:GetAttribute("PlayerDino")) then -- (v168: your own attacks: DinoFx)
			local size = dinoSize(m)
			local style = m:GetAttribute("AttackStyle") or "Bite"
			local vol = math.clamp(0.6 + size / 25, 0.6, 1.4)
			local pitch = math.clamp(1.35 - size * 0.025, 0.6, 1.3)
			-- v132: the creature snarls in its own voice as it lunges (now and then)...
			if math.random() < 0.35 then
				local id, vp = SfxController.RoarFor(size, m)
				SfxController.PlayAt(id, head, 0.4, vp * 1.1, 90 + size * 4, 0.5)
			end
			-- ...and each attack style sounds different: bite crunch, claw rake, horn bonk, tail whack
			task.delay(0.3, function()
				if head.Parent then
					local sound = if style == "Swipe" then "ClawSlash" elseif style == "Headbutt" then "Bonk" elseif style == "TailWhip" then "TailWhack" else "DinoBite"
					Fx(sound, head, vol, if sound == "Bonk" then pitch * 0.9 + 0.2 else pitch, 90 + size * 4)
				end
			end)
		end
	end)

	-- hurt: a short, higher yelp (throttled)
	m:GetAttributeChangedSignal("Health"):Connect(function()
		local hp = m:GetAttribute("Health") or 0
		local dropped = hp < lastHealth - 0.5
		lastHealth = hp
		if not dropped or hp <= 0 or m:GetAttribute("Dead") then
			return
		end
		local t = os.clock()
		if t < (hurtCooldown[m] or 0) then
			return
		end
		local head = headOf(m)
		if not head or not near(head.Position, 140) then
			return
		end
		hurtCooldown[m] = t + 0.9
		local id, pitch = SfxController.RoarFor(dinoSize(m), m)
		SfxController.PlayAt(id, head, 0.5, pitch * 1.25, 120, 0.45)
	end)

	-- death: a long, falling cry, then the body hits the ground
	m:GetAttributeChangedSignal("Dead"):Connect(function()
		if not m:GetAttribute("Dead") then
			return
		end
		local head = headOf(m)
		local root = m.PrimaryPart
		if not root or not near(root.Position, 220) then
			return
		end
		local size = dinoSize(m)
		local id, pitch = SfxController.RoarFor(size, m)
		if head then
			SfxController.PlayAt(id, head, 0.85, pitch * 0.8, 160 + size * 6, 1.6)
		end
		task.delay(if m:GetAttribute("Flyer") then 1.1 else 0.7, function()
			if root.Parent then
				if size >= 8 then
					Fx("DinoBodyFall", root, math.clamp(size / 20, 0.5, 1.4), math.clamp(1.2 - size * 0.01, 0.7, 1.1), 150 + size * 5)
				else
					Fx("Downed", root, 0.8, 1.1, 80)
				end
			end
		end)
	end)

	m.Destroying:Connect(function()
		hurtCooldown[m] = nil
		flapNext[m] = nil
	end)
end

local function flapStep(t: number)
	for _, m in CollectionService:GetTagged("Dino") do
		if m:GetAttribute("Form") == "Flyer" and not m:GetAttribute("Dead") then
			local root = (m :: Model).PrimaryPart
			if root and near(root.Position, 150) and t >= (flapNext[m] or 0) then
				local size = dinoSize(m)
				local climbing = root.AssemblyLinearVelocity.Y > -3
				flapNext[m] = t + (if climbing then 1.5 else 2.5) + math.random() * 0.8
				if climbing then
					Fx("WingFlap", root, math.clamp(0.4 + size / 20, 0.4, 1.3), math.clamp(1.3 - size * 0.015, 0.7, 1.2), 140)
				end
			end
		end
	end
end

-- Vehicles ---------------------------------------------------------------------------------------

type Engine = { Sound: Sound, LastHealth: number, SkidAt: number, WasDriven: boolean }
local engines: { [Model]: Engine } = {}

local function engineName(model: Model): string
	local id = model:GetAttribute("VehicleId")
	if id == "MudRunner" then
		return "BikeEngine"
	elseif id == "SwampAirboat" then
		return "AirboatEngine"
	end
	return "CarEngine"
end

local function vehicleStep(dt: number)
	local folder = workspace:FindFirstChild("Vehicles")
	if not folder then
		return
	end
	for _, model in folder:GetChildren() do
		if not model:IsA("Model") or not model.PrimaryPart then
			continue
		end
		local chassis = model.PrimaryPart
		local seat = model:FindFirstChild("DriverSeat", true) :: VehicleSeat?
		local driven = seat ~= nil and seat.Occupant ~= nil and not model:GetAttribute("Wrecked")
		local e = engines[model]
		if not e then
			local s = makeLoop(engineName(model), chassis)
			if not s then
				continue
			end
			e = { Sound = s, LastHealth = model:GetAttribute("Health") or 0, SkidAt = 0, WasDriven = driven }
			engines[model] = e
			model.Destroying:Connect(function()
				engines[model] = nil
			end)
			-- doors (jeep / truck) whenever someone climbs in or out
			if model:GetAttribute("VehicleId") == "RangerJeep" or model:GetAttribute("VehicleId") == "HaulerTruck" then
				for _, st in model:GetDescendants() do
					if st:IsA("Seat") or st:IsA("VehicleSeat") then
						st:GetPropertyChangedSignal("Occupant"):Connect(function()
							if near(st.Position, 120) then
								Fx("DoorClose", st, 1, 0.95 + math.random() * 0.1, 80)
							end
						end)
					end
				end
			end
		end
		-- engine start when a driver gets in
		if driven and not e.WasDriven and near(chassis.Position, 160) then
			Fx("EngineStart", chassis, 1, if model:GetAttribute("VehicleId") == "MudRunner" then 1.4 elseif model:GetAttribute("VehicleId") == "HaulerTruck" then 0.75 else 1, 160)
		end
		e.WasDriven = driven
		-- tire skid when sliding sideways through a turn (wheeled vehicles only)
		local lateral = math.abs(chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.RightVector))
		if driven and lateral > 16 and os.clock() - e.SkidAt > 1.2 and model:GetAttribute("VehicleId") ~= "SwampAirboat" and near(chassis.Position, 140) then
			e.SkidAt = os.clock()
			Fx("Skid", chassis, math.clamp(lateral / 30, 0.4, 1.1), 1, 120)
		end
		-- crash: vehicle health dropped; repair clanks when it goes back up
		local hp = model:GetAttribute("Health") or 0
		if hp < e.LastHealth - 5 and near(chassis.Position, 200) then
			Fx("VehicleCrash", chassis, math.clamp((e.LastHealth - hp) / 80, 0.4, 1.2), 1, 180)
		elseif hp > e.LastHealth + 5 and near(chassis.Position, 120) then
			Fx("PickaxeHit", chassis, 0.7, 0.8 + math.random() * 0.2, 90)
		end
		e.LastHealth = hp
		-- landing after air time: splash for the airboat on water, a suspension thump otherwise
		local vy = chassis.AssemblyLinearVelocity.Y
		if (e.FallSpeed or 0) < -22 and vy > -6 and near(chassis.Position, 160) then
			if model:GetAttribute("VehicleId") == "SwampAirboat" then
				Fx("Splash", chassis, math.clamp(-e.FallSpeed / 45, 0.5, 1.2), 1, 140)
			else
				Fx("Stomp", chassis, math.clamp(-e.FallSpeed / 60, 0.3, 0.8), 1.5, 120)
			end
		end
		e.FallSpeed = vy
		-- airboat skimming water: occasional splash when moving fast across it
		if driven and model:GetAttribute("VehicleId") == "SwampAirboat" and os.clock() - (e.SplashAt or 0) > 2.5 then
			local hspeed = Vector3.new(chassis.AssemblyLinearVelocity.X, 0, chassis.AssemblyLinearVelocity.Z).Magnitude
			if hspeed > 30 and near(chassis.Position, 120) then
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Include
				params.FilterDescendantsInstances = { workspace.Terrain }
				params.IgnoreWater = false
				local hit = workspace:Raycast(chassis.Position, Vector3.new(0, -8, 0), params)
				if hit and hit.Material == Enum.Material.Water then
					e.SplashAt = os.clock()
					Fx("Splash", chassis, 0.35, 1.2, 100)
				end
			end
		end
		-- engine: idles when someone's in it, revs with speed
		local def = Vehicles.List[model:GetAttribute("VehicleId") or ""]
		local maxSpeed = (def and def.MaxSpeed) or 80
		local v = chassis.AssemblyLinearVelocity
		local k = math.clamp(Vector3.new(v.X, 0, v.Z).Magnitude / maxSpeed, 0, 1)
		local baseVol = Audio.Fx[engineName(model)].Volume or 0.5
		local targetVol = if driven then baseVol * (0.6 + k * 0.6) else 0
		local targetPitch = 0.85 + k * 0.9
		local s = e.Sound
		s.Volume += (targetVol - s.Volume) * math.min(1, dt * 4)
		s.PlaybackSpeed += (targetPitch - s.PlaybackSpeed) * math.min(1, dt * 5)
	end
end

-- Wingsuit wind (local player)
local wind: Sound? = nil
local function windStep(dt: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local gliding = character ~= nil and character:GetAttribute("Gliding") == true
	if gliding and root and not wind then
		wind = makeLoop("GlideWind", root)
	end
	if wind then
		local speed = if root then (root :: BasePart).AssemblyLinearVelocity.Magnitude else 0
		local target = if gliding then (Audio.Fx.GlideWind.Volume or 0.6) * math.clamp(speed / 60, 0.3, 1.2) else 0
		wind.Volume += (target - wind.Volume) * math.min(1, dt * 3)
		wind.PlaybackSpeed = 0.8 + math.clamp(speed / 120, 0, 0.6)
		if not gliding and wind.Volume < 0.02 then
			wind:Destroy()
			wind = nil
		end
	end
end

-- Base gate ----------------------------------------------------------------------------------------

local function gatePosition(): Vector3?
	local leaves = CollectionService:GetTagged("GateLeaf")
	if #leaves == 0 then
		return nil
	end
	local sum = Vector3.zero
	for _, l in leaves do
		sum += if l:IsA("Model") then l:GetPivot().Position else (l :: BasePart).Position
	end
	return sum / #leaves
end

local function onGate()
	local pos = gatePosition()
	if not pos or not near(pos, 400) then
		return
	end
	Fx("GateMove", pos, 1, 0.85, 300)
	if ReplicatedStorage:GetAttribute("MainGateOpen") then
		Fx("GateAlarm", pos + Vector3.new(0, 12, 0), 1, 1, 300)
	end
end

-- ItemFx (server-wide effects) ---------------------------------------------------------------------

-- v163: every effect makes a sound. These had none of their own (gadgets, a few weapon tricks, dino
-- mode and pop-up cards). { Fx name, volume, pitch, range }. Played a moment after the effect, and
-- only if nothing else made a sound for it, so an effect that already has one is never doubled.
-- Effects sent at (0, 0, 0) are only for you and play flat (2D).
local FALLBACK: { [string]: { any } } = {
	Frozen = { "Freeze", 1, 1, 140 },
	Encased = { "AmberShatter", 0.7, 1.25, 140 },
	SpearStuck = { "ArrowHit", 0.9, 0.8, 100 },
	Echo = { "MeleeWhoosh", 0.7, 1.4, 100 },
	SlowBubble = { "BeamHum", 0.5, 0.8, 100 },
	SugarRush = { "Fizz", 1, 1, 60 },
	Haste = { "DashWhoosh", 0.8, 1.1, 60 },
	RevealRangers = { "TrackLock", 0.9, 0.8, 100 },
	Capture = { "Reward", 0.8, 0.9, 120 },
	BiomeUnlocked = { "Reward", 1, 1, 100 },
	DnaGained = { "Sparkle", 0.7, 1.2, 100 },
	DinoUnlocked = { "RareDrop", 0.9, 1, 100 },
	DinoTransformed = { "UltCast", 0.9, 0.9, 100 },
	PetGrew = { "LevelUp", 0.8, 1.1, 100 },
	Stun = { "Bonk", 0.6, 1.1, 80 },
	Blind = { "Hiss", 0.6, 1.3, 80 },
	Patch = { "Sizzle", 0.6, 1, 90 },
	VentHiss = { "Hiss", 0.7, 0.9, 120 },
	Eruption = { "Explosion", 0.9, 0.7, 260 },
	Grapple = { "GrappleFire", 0.8, 1, 120 },
}

local function fallbackSound(kind: string, position: any)
	local f = FALLBACK[kind]
	if not f then
		return
	end
	local t0 = os.clock()
	task.delay(0.15, function()
		if SfxController.LastPlay >= t0 - 0.05 then
			return -- something already played for it
		end
		local flat = typeof(position) ~= "Vector3" or position.Magnitude < 1
		if not flat and not near(position, f[4]) then
			return
		end
		Fx(f[1], if flat then nil else position, f[2], f[3], f[4])
	end)
end

local function onItemFx(kind: string, position: any, data: any)
	fallbackSound(kind, position)
	if typeof(position) ~= "Vector3" then
		return
	end
	data = if type(data) == "table" then data else {}
	if kind == "Spit" then
		Fx("Spit", position, 1, 1, 90)
	elseif kind == "Breath" then
		Fx("FireBreath", position, 1, 0.9, 160)
	elseif kind == "Stomp" then
		Fx("Stomp", position, 1.2, 0.7, 300)
	elseif kind == "Burst" then
		Fx("Explosion", position, 1, 1, 300)
	elseif kind == "TimeBlast" then
		Fx("Explosion", position, 1, 1.3, 300) -- v139 Fracture Cannon (a higher-pitched boom)
	elseif kind == "Flash" then
		Fx("Flashbang", position, 1, 1, 220)
	elseif kind == "Smoke" then
		Fx("SmokeHiss", position, 1, 1, 90)
	elseif kind == "TarSplat" then
		Fx("TarSplat", position, 1, 1, 90)
	elseif kind == "SnareTrip" then
		Fx("SnareSnap", position, 1, 1, 90)
	elseif kind == "DropLanded" then
		Fx("SupplyDropLand", position, 1, 0.9, 400)
	elseif kind == "Used" then
		local item = data.Item
		local def = type(item) == "string" and require(Shared.Config.Consumables)[item]
		if def and def.Thrown then
			Fx("Throw", position, 1, 1, 80)
		elseif item == "Adrenaline" then
			Fx("Adrenaline", position, 1, 1, 60)
		elseif def and def.Placed then
			if item == "AutoTurret" then
				Fx("TurretDeploy", position, 1, 1, 90)
			elseif item == "FencePost" then
				Fx("ElectricZap", position, 1, 1, 90)
			elseif item == "MeatBait" or item == "FernBundle" then
				Fx("BaitDrop", position, 1, 1, 50)
			else
				Fx("SnareSet", position, 1, 1, 60)
			end
		end
	elseif kind == "ScanPulse" then
		Fx("ScanPulse", position, 1, 1, 160) -- v163: the Motion Scanner
	elseif kind == "Call" then
		Fx("DinoCall", position, 1, 1, 300) -- v163: the Dino Call
	elseif kind == "Zap" then
		Fx("ElectricZap", position, 1, 0.9 + math.random() * 0.2, 90)
	elseif kind == "Healed" then
		Fx("Heal", position, 1, 1, 60)
	elseif kind == "Crafted" then
		Fx("Craft", nil, 1, 1)
	elseif kind == "DinoAbility" then
		local k = data.Kind
		local model = data.Model
		if typeof(model) == "Instance" and model.Parent == Players.LocalPlayer.Character then
			return -- (v168: your own dino's sounds played on the key press, DinoFx)
		end
		local size = if typeof(model) == "Instance" then (model:GetAttribute("Size") or 6) else 6
		local pitch = math.clamp(1.3 - size / 40, 0.6, 1.3)
		if k == "Stomp" then
			Fx("Stomp", position, 1.2, 0.7, 300)
		end
		if k == "Shell" or k == "Sprint" or k == "Stealth" or k == "Flight" then
			Fx("DinoBuff", position, 1, if k == "Stealth" then 0.7 else 1, 120)
		elseif k == "Hum" then
			Fx("DinoHeal", position, 1, 1, 140)
		elseif k == "TailSweep" or k == "Charge" or k == "Pounce" or k == "Dive" or k == "BiteShake" then
			Fx("DinoAbility", position, 1, pitch, 140)
			if k == "BiteShake" then
				Fx("DinoBite", position, 1, pitch, 120)
			end
		elseif k == "Spit" then
			Fx("Spit", position, 0.6, 1.1, 90)
		end
	elseif kind == "DinoLevelUp" then
		Fx("LevelUp", position, 1, 1.1, 200)
	elseif kind == "Horn" then
		Fx("Horn", position, 1, if typeof(data.Vehicle) == "Instance" and data.Vehicle:GetAttribute("VehicleId") == "MudRunner" then 1.3 else 1, 200)
	end
end

-- You: money, cargo, level, rewards, tablet, downed ------------------------------------------------

local function watchLocalPlayer()
	local last: { [string]: number } = {}
	for _, key in { "Credits", "Amber", "FossilShards", "CargoValue", "CargoAmber", "CargoFossils", "ClassLevel" } do
		last[key] = player:GetAttribute(key) or 0
	end
	local lastSellAt = 0
	local function changed(key: string)
		local new = player:GetAttribute(key) or 0
		local old = last[key] or 0
		last[key] = new
		if key == "CargoAmber" or key == "CargoFossils" then
			if new > old then
				Fx("Pickup", nil, 1, if key == "CargoFossils" then 0.85 else 1.05)
			end
		elseif key == "CargoValue" then
			if new < old then
				-- cargo cleared; if Credits went up at the same time, it was sold
				task.delay(0.25, function()
					if os.clock() - lastSellAt < 1 then
						Fx("Sell")
					end
				end)
			end
		elseif key == "Credits" then
			if new > old then
				lastSellAt = os.clock()
			elseif new < old then
				Fx("Purchase")
			end
		elseif key == "Amber" or key == "FossilShards" then
			if new < old then
				Fx("Purchase")
			end
		end
		-- (ClassLevel: the level-up fanfare + burst is played by UltimateController on "RangerLevelUp")
	end
	for key in last do
		player:GetAttributeChangedSignal(key):Connect(function()
			changed(key)
		end)
	end

	State.Changed:Connect(function(key, value)
		if key == "TabletOpen" and value == true then
			Fx("TabletOpen")
		elseif key == "TabletOpen" and value == false then
			Fx("TabletClose")
		elseif key == "ActiveSlot" then
			Fx("Equip")
		end
	end)

	-- backpack full warning
	player:GetAttributeChangedSignal("PackFullAt"):Connect(function()
		Fx("Warning")
	end)

	Net.Get("Notify").OnClientEvent:Connect(function(data)
		-- named rewards (contracts, discoveries, trophies); plain kill payouts have no text
		if type(data) == "table" and data.Kind == "Reward" and type(data.Text) == "string" and data.Text ~= "" then
			Fx("Reward")
		end
	end)

	Net.Get("Announce").OnClientEvent:Connect(function(data)
		local text = type(data) == "table" and data.Text or ""
		if type(text) ~= "string" then
			return
		end
		if string.find(text, "HAS RISEN", 1, true) or string.find(text, "HAS AWOKEN", 1, true) then
			Fx("BossRisen")
		elseif string.find(text, "IS DEAD", 1, true) then
			Fx("BossKilled")
		end
	end)
end

local function watchCharacter(character: Model)
	-- v163: the Scent Mask spray
	character:GetAttributeChangedSignal("ScentMaskUntil"):Connect(function()
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and near(root.Position, 60) then
			Fx("Spray", root, 1, 1, 60)
		end
	end)
	local wasDowned = character:GetAttribute("Downed") == true
	character:GetAttributeChangedSignal("Downed"):Connect(function()
		local downed = character:GetAttribute("Downed") == true
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if downed ~= wasDowned and root then
			Fx(if downed then "Downed" else "Revived", root, 1, 1, 90)
		end
		wasDowned = downed
	end)
end

function GameSfxController.Init()
	for _, m in CollectionService:GetTagged("Dino") do
		watchDino(m)
	end
	CollectionService:GetInstanceAddedSignal("Dino"):Connect(watchDino)

	Net.Get("ItemFx").OnClientEvent:Connect(onItemFx)
	ReplicatedStorage:GetAttributeChangedSignal("MainGateOpen"):Connect(onGate)

	watchLocalPlayer()
	local function onPlayer(p: Player)
		if p.Character then
			watchCharacter(p.Character)
		end
		p.CharacterAdded:Connect(watchCharacter)
	end
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerAdded:Connect(onPlayer)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		windStep(dt)
		acc += dt
		if acc >= 0.1 then
			local step = acc
			acc = 0
			vehicleStep(step)
			flapStep(os.clock())
		end
	end)
end

return GameSfxController
