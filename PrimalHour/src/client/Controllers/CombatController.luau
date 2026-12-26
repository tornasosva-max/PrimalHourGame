-- CombatController: quick bar + weapon/gadget input on the client.
--  1-5 / mouse wheel / L1-R1: pick a slot      LMB / R2: fire, swing or use
--  R / X(gamepad): reload                      G / Y(gamepad): weapon alt action
--     Spear: hold G to charge, release to throw; G again to recall
--     Claws: G = lunge dash      Harpoon: hold G = reel in, double-tap G = cut the line
--  v143 Biome Arsenal: bows draw while fire is held and shoot on release; the Dart Storm spins up;
--  the Blunderbuss kicks you backwards (aim down for a blunder-jump).
--  Night-Vision Goggles and Grapple Hook run locally; everything else asks the server.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Weapons = require(Shared.Config.Weapons)
local Gadgets = require(Shared.Config.Gadgets)
local Items = require(Shared.Modules.Items)
local ItemModels = require(Shared.Modules.ItemModels)
local Net = require(Shared.Modules.Net)

local Controllers = script.Parent
local State = require(Controllers.State)
local Actions = require(Controllers.Actions)
local ClientData = require(Controllers.ClientData)
local CameraController = require(Controllers.CameraController)
local CameraShake = require(Controllers.CameraShake)
local MovementController = require(Controllers.MovementController)
local CombatFx = require(Controllers.CombatFx)
local MeleeAnim = require(Controllers.MeleeAnim)
local AimAssist = require(Controllers.AimAssist) -- v147: touch players get a gentle aim assist
local Device = require(Controllers.Device)

local player = Players.LocalPlayer

local CombatController = {}

-- v174 survival: picking up a log with the mouse comes before swinging (Controllers/RunHands sets it)
CombatController.BeforeFire = nil :: ((boolean) -> boolean)?

local ammo: { [string]: { Ammo: number, Magazine: number?, ReloadUntil: number } } = {}
local firing = false
local lastFire: { [string]: number } = {}
local altDownAt: number? = nil
local lastAltTap = 0
local nvg = { On = false, Battery = Gadgets.NightVision.Battery, Effect = nil :: ColorCorrectionEffect? }
local gadgetCooldown: { [string]: number } = {}
local spinAt: number? = nil -- v143 Dart Storm: when the barrels started spinning
local drawAt: number? = nil -- v143 Thorn Bow: when the string was pulled back
local drawId: string? = nil
local rushToken = 0
local lastReloadAsk = 0

-- Helpers -----------------------------------------------------------------------------------------

local function currentItem(): (string?, any)
	local slot = State.ActiveSlot
	local item = State.Hotbar[slot]
	if not item then
		return nil, nil
	end
	return item.Id, Items.Get(item.Id)
end

local function head(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("Head") :: BasePart?
end

local function muzzlePosition(): Vector3?
	local character = player.Character
	local held = character and character:FindFirstChild("HeldItem")
	local att = held and held.PrimaryPart and held.PrimaryPart:FindFirstChild("Muzzle")
	return att and att.WorldPosition
end

-- Where the reticle points in the world.
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
local function aimPoint(maxDistance: number): Vector3
	local cam = workspace.CurrentCamera
	local ignore = { cam }
	if player.Character then
		table.insert(ignore, player.Character)
	end
	if State.Vehicle then
		table.insert(ignore, State.Vehicle)
	end
	aimParams.FilterDescendantsInstances = ignore
	local origin = cam.CFrame.Position
	local dir = cam.CFrame.LookVector
	local hit = workspace:Raycast(origin, dir * (maxDistance + 30), aimParams)
	return if hit then hit.Position else origin + dir * (maxDistance + 30)
end

-- Seated as driver or on the jeep's mounted gun (passengers can use their own weapons).
local function drivingOrGunner(): boolean
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	return seat ~= nil and (seat:IsA("VehicleSeat") or seat.Name == "GunnerSeat")
end

local function canAct(): boolean
	return not State.Downed and not State.TabletOpen and not State.Cinematic and not State.IsMouseFree() and not drivingOrGunner() and not State.DinoMode
end

-- Hotbar --------------------------------------------------------------------------------------------

local function rebuildHotbar()
	local hotbar = ClientData.Get("Hotbar") or {}
	local utility = ClientData.Get("UtilityBar") or {}
	local consumables = ClientData.Get("Consumables") or {}
	local slots = {}
	for i = 1, Items.LastSlot do
		local id = if i <= 5 then hotbar[i] else utility[i - 5]
		local info = Items.Get(id)
		if info then
			slots[i] = {
				Id = id,
				Name = info.Def.Name,
				Short = info.Def.Short or string.sub(info.Def.Name, 1, 4),
				Count = if info.Kind == "Consumable" then (consumables[id] or 0) else nil,
			}
		end
	end
	State.Hotbar = slots
	State.Changed:Fire("Hotbar", slots)
end

local function refreshWeaponInfo()
	local id, info = currentItem()
	if not info then
		State.Set("WeaponInfo", nil)
		return
	end
	local weapons = ClientData.Get("Weapons") or {}
	local tier = if info.Kind == "Weapon" and weapons[id] then weapons[id].Tier or 1 else 1
	local a = ammo[id]
	local wi = {
		Name = info.Def.Name,
		Tier = if info.Kind == "Weapon" then tier else nil,
		Melee = info.Kind ~= "Weapon" or info.Def.Mode == "Melee",
		Ammo = a and a.Ammo,
		MaxAmmo = a and a.Magazine,
		Reserve = nil,
	}
	if info.Kind == "Consumable" then
		wi.Melee = false
		wi.Ammo = (ClientData.Get("Consumables") or {})[id] or 0
		wi.MaxAmmo = info.Def.MaxStack
	end
	State.WeaponInfo = wi
	State.Changed:Fire("WeaponInfo", wi)
end

local function holster()
	State.Set("ActiveSlot", 0)
	Net.Get("EquipSlot"):FireServer(0)
	firing = false
	refreshWeaponInfo()
end

-- Picks a quick-bar slot. Picking the slot you already hold puts the item away (empty hands).
local function selectSlot(slot: number, force: boolean?)
	if slot < 1 or slot > Items.LastSlot or State.DinoMode then
		return
	end
	if slot == State.ActiveSlot and not force then
		holster()
		return
	end
	State.Set("ActiveSlot", slot)
	Net.Get("EquipSlot"):FireServer(slot)
	firing = false
	refreshWeaponInfo()
end

-- Arm pose ---------------------------------------------------------------------------------------------

local swingUntil = 0
local holdBlend: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local recoilKick = 0 -- studs the gun jumps back on a shot (decays)

-- Reload animation (v102), for every Ranger on every client, from the server's ReloadAt/ReloadTime
-- character attributes. The gun rolls over to show its magazine well; the support hand strips the
-- old mag (it drops to the ground), fetches a fresh one from the belt, slaps it in and goes back to
-- the foregrip. Guns only: the grapple hook never reloads, so it never plays.
local function smoothstep(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
type ReloadFx = { Prev: number, Mag: BasePart?, BaseGrip: Vector3?, Grip: Attachment? }
local reloadFx: { [Model]: ReloadFx } = setmetatable({}, { __mode = "k" }) :: any

local function reloadProgress(character: Model): number?
	local at = character:GetAttribute("ReloadAt")
	local total = character:GetAttribute("ReloadTime")
	if type(at) ~= "number" or type(total) ~= "number" or total <= 0 then
		return nil
	end
	local r = (workspace:GetServerTimeNow() - at) / total
	return if r >= 0 and r < 1 then r else nil
end

local function magPart(style: string): Part
	local p = Instance.new("Part")
	p.Name = "PH_Mag"
	p.Size = if style == "Pistol" then Vector3.new(0.22, 0.55, 0.32) else Vector3.new(0.26, 0.75, 0.42)
	p.Color = Color3.fromRGB(40, 42, 40)
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	local band = Instance.new("Part")
	band.Name = "Band"
	band.Size = p.Size * Vector3.new(1.05, 0.15, 1.05)
	band.Color = Color3.fromRGB(255, 122, 26)
	band.CanCollide, band.CanQuery, band.CanTouch, band.Massless = false, false, false, true
	band.Anchored = true
	band.Parent = p
	return p
end

-- Where the mag sits / the left hand goes, in the held item's Handle space.
local WELL = { Rifle = Vector3.new(0, -0.55, -0.55), Pistol = Vector3.new(0, -0.75, 0.15) }

-- Returns the extra gun offset (applied after the hold pose) while reloading, and moves the
-- support-hand IK target along the reload path.
local function reloadPose(character: Model, style: string, handle: BasePart): CFrame
	local r = reloadProgress(character)
	local fx = reloadFx[character]
	local grip = handle:FindFirstChild("Foregrip") :: Attachment?
	if not r then
		if fx then
			if fx.Mag then
				fx.Mag:Destroy()
				fx.Mag = nil
			end
			if fx.Grip and fx.Grip.Parent and fx.BaseGrip then
				fx.Grip.Position = fx.BaseGrip
			end
			reloadFx[character] = nil
		end
		return CFrame.identity
	end
	if not fx or fx.Grip ~= grip then
		fx = { Prev = r, Mag = nil, Grip = grip, BaseGrip = grip and grip.Position }
		reloadFx[character] = fx
	end
	local well = WELL[style] or WELL.Rifle
	local torso = character:FindFirstChild("UpperTorso") :: BasePart?
	local pouch = if torso then handle.CFrame:PointToObjectSpace((torso.CFrame * CFrame.new(-0.55, -1.35, -0.45)).Position) else well + Vector3.new(0, -1, 0.6)
	local base = fx.BaseGrip or well
	-- support-hand path (handle space): grip -> well -> pull -> belt -> back to well -> slap -> grip
	local keys = {
		{ 0, base }, { 0.14, well }, { 0.24, well + Vector3.new(0, -0.45, 0) }, { 0.44, pouch }, { 0.52, pouch },
		{ 0.68, well + Vector3.new(0, -0.35, 0) }, { 0.74, well }, { 0.84, well }, { 1, base },
	}
	local hand = base
	for i = 2, #keys do
		if r <= keys[i][1] then
			local a, b = keys[i - 1], keys[i]
			hand = a[2]:Lerp(b[2], smoothstep((r - a[1]) / (b[1] - a[1])))
			break
		end
	end
	if grip then
		grip.Position = hand
	end
	-- old mag drops out
	if fx.Prev < 0.24 and r >= 0.24 then
		local old = magPart(style)
		old.CFrame = handle.CFrame * CFrame.new(well + Vector3.new(0, -0.5, 0))
		old.CanCollide = true
		old.Massless = false
		old.Parent = workspace
		local band = old:FindFirstChild("Band") :: BasePart?
		if band then
			band.Anchored = false
			band.CFrame = old.CFrame
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = old, band
			w.Parent = old
		end
		old.AssemblyLinearVelocity = handle.CFrame:VectorToWorldSpace(Vector3.new(0.4, -4, 0))
		game:GetService("Debris"):AddItem(old, 3)
	end
	-- fresh mag rides in the left hand from the belt to the well
	local leftHand = character:FindFirstChild("LeftHand") :: BasePart?
	if r >= 0.44 and r < 0.74 and leftHand then
		if not fx.Mag then
			fx.Mag = magPart(style)
			fx.Mag.Anchored = true
			fx.Mag.Parent = workspace.CurrentCamera
		end
		local cf = leftHand.CFrame * CFrame.new(0, -0.3, 0)
		fx.Mag.CFrame = cf
		local band = fx.Mag:FindFirstChild("Band") :: BasePart?
		if band then
			band.CFrame = cf * CFrame.new(0, -fx.Mag.Size.Y * 0.42, 0)
		end
	elseif fx.Mag then
		fx.Mag:Destroy()
		fx.Mag = nil
	end
	fx.Prev = r
	-- the gun: roll it over and tip the muzzle up while the hand works, a jolt when the mag seats
	local e = smoothstep(r / 0.14) * (1 - smoothstep((r - 0.84) / 0.16))
	local slap = if r > 0.72 and r < 0.8 then math.sin((r - 0.72) / 0.08 * math.pi) else 0
	return CFrame.new(-0.12 * e, -0.12 * e + slap * 0.06, 0.2 * e) * CFrame.Angles(math.rad(16 * e + slap * 4), math.rad(-10 * e), math.rad(-35 * e))
end
local function poseCharacters()
	for _, p in Players:GetPlayers() do
		local character = p.Character
		local upper = character and character:FindFirstChild("RightUpperArm")
		-- Motor6D and AnimationConstraint (upgraded avatar joints) both expose Transform,
		-- which the Animator writes each frame; we overwrite it after animation runs.
		local joint = upper and upper:FindFirstChild("RightShoulder") :: any
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			local equipped = character:GetAttribute("Equipped")
			-- (PlayerPoseController owns the arms while mining / digging / driving)
			local hum = character:FindFirstChildOfClass("Humanoid")
			local seatPart = hum and hum.SeatPart
			local busy = character:GetAttribute("Action") ~= nil or character:GetAttribute("Gliding") == true or (seatPart ~= nil and (seatPart:IsA("VehicleSeat") or seatPart.Name == "GunnerSeat"))
				or equipped == "Pickaxe" or equipped == "FishingRod" -- (v114: PlayerPoseController carries the tools in both hands)
				if equipped and equipped ~= "" and not character:GetAttribute("Downed") and not busy then
					local pitch = 0
					local swing = 0
					local aiming = false
					if p == player then
						local look = workspace.CurrentCamera.CFrame.LookVector
						pitch = math.asin(math.clamp(look.Y, -1, 1))
						aiming = State.Aiming
						if os.clock() < swingUntil then
							swing = (swingUntil - os.clock()) / 0.25
						end
					end
					local style = character:GetAttribute("HoldStyle") or "Gadget"
					if style == "Melee" then
						-- every melee weapon has its own keyed combo (MeleeAnim)
						MeleeAnim.PoseArms(character, equipped, p == player, pitch)
						continue
					end
					local hold = ItemModels.HoldOffsets[style]
					if hold then
						-- two-handed: IK puts the hands on the weapon; we only move the weapon
						-- (raise to the shoulder when aiming, follow the camera's pitch)
						local held = character:FindFirstChild("HeldItem")
						local weld = held and held.PrimaryPart and held.PrimaryPart:FindFirstChild("GunWeld") :: Weld?
						if weld and weld.Part0 and weld.Part0.Name == "UpperTorso" then
							local k = holdBlend[character] or 0
							local reloading = reloadProgress(character) ~= nil
							k += ((if aiming and not reloading then 1 else 0) - k) * 0.25
							holdBlend[character] = k
							local base = hold.Ready:Lerp(hold.Aim, k)
							local pv = hold.Pivot
							local pitchCf = CFrame.new(pv) * CFrame.Angles(pitch * (0.5 + k * 0.5), 0, 0) * CFrame.new(-pv)
							local kick = if p == player then recoilKick else 0
							-- bladed stance: turn the chest so the support shoulder comes forward, and
							-- counter-rotate the weapon so it still points where you look
							local blade = math.rad(hold.Blade or 0)
							local waistJ = character:FindFirstChild("UpperTorso") and character.UpperTorso:FindFirstChild("Waist") :: any
							if waistJ and (waistJ:IsA("Motor6D") or waistJ:IsA("AnimationConstraint")) then
								waistJ.Transform = waistJ.Transform * CFrame.Angles(0, blade, 0)
							end
							local thrust = if style == "Spear" then MeleeAnim.SpearOffset(character, p == player) else CFrame.identity
							local reloadCf = if style ~= "Spear" then reloadPose(character, style, held.PrimaryPart) else CFrame.identity
							weld.C0 = CFrame.Angles(0, -blade, 0) * pitchCf * base * reloadCf * thrust * CFrame.new(0, 0, kick) * CFrame.Angles(math.rad(kick * 25), 0, 0)
						end
						continue
					end					local rig = upper.Parent
					local elbowJ = rig:FindFirstChild("RightLowerArm") and rig.RightLowerArm:FindFirstChild("RightElbow") :: any
					local wristJ = rig:FindFirstChild("RightHand") and rig.RightHand:FindFirstChild("RightWrist") :: any
					local waistJ = rig:FindFirstChild("UpperTorso") and rig.UpperTorso:FindFirstChild("Waist") :: any
					local sh, el, wr, yaw, twist
					local ab, wz = 0, 0
					if style == "Rifle" then
						-- low ready at the hip, shouldered when aiming; the gun stays level because
						-- shoulder + elbow + wrist add up to 90 degrees
						if aiming then
							sh, el, wr, yaw, twist = 72, 18, 0, 32, -14
						else
							sh, el, wr, yaw, twist = 38, 52, 0, 26, -10
						end
					elseif style == "Pistol" then
						-- two-handed isosceles grip, arms out toward the target
						if aiming then
							sh, el, wr, yaw, twist = 86, 4, 0, 18, 0
						else
							sh, el, wr, yaw, twist = 60, 22, 8, 16, 0
						end
					elseif style == "Spear" then
						sh, el, wr, yaw, twist = 30 + swing * 50, 55, 5, 18, -12
					elseif style == "Melee" then
						-- blade held up and ready; the swing whips it down
						sh, el, wr, yaw, twist = 40 + swing * 70, 70 - swing * 50, -20, 10, 0
					else
						sh, el, wr, yaw, twist = 55, 35, 0, 8, 0
					end
					local tune = character:GetAttribute("DebugPose")
					if type(tune) == "string" then
						local v = string.split(tune, ",")
						sh, yaw, ab, el, wr, wz, twist = tonumber(v[1]) or sh, tonumber(v[2]) or yaw, tonumber(v[3]) or ab, tonumber(v[4]) or el, tonumber(v[5]) or wr, tonumber(v[6]) or wz, tonumber(v[7]) or twist
					end
					local p0 = math.deg(pitch)
					joint.Transform = CFrame.Angles(math.rad(sh + p0), math.rad(yaw), math.rad(ab))
					local function ok(j: any): boolean
						return j ~= nil and (j:IsA("Motor6D") or j:IsA("AnimationConstraint"))
					end
					if ok(elbowJ) then
						elbowJ.Transform = CFrame.Angles(math.rad(el), 0, 0)
					end
					if ok(wristJ) then
						wristJ.Transform = CFrame.Angles(math.rad(wr), 0, math.rad(wz))
					end
					if ok(waistJ) and twist ~= 0 then
						-- blade the body slightly toward the weapon side, like a real shooting stance
						waistJ.Transform = waistJ.Transform * CFrame.Angles(0, math.rad(twist), 0)
					end
				end
		end
	end
end

-- Firing -------------------------------------------------------------------------------------------------

local function fireWeapon(id: string, def, charge: number?)
	local stats = Weapons.StatsFor(id, ((ClientData.Get("Weapons") or {})[id] or {}).Tier)
	local now = os.clock()
	local interval = if def.Mode == "Melee" then stats.SwingTime else 1 / stats.FireRate
	if def.Trick == "SpinUp" then
		-- barrels spin up: slow at first, full speed after SpinTime (Tier V twice as fast)
		local spinTime = stats.SpinTime * (if stats.TierV then 0.5 else 1)
		local k = if spinAt then math.clamp((now - spinAt) / spinTime, 0, 1) else 0
		interval = 1 / (stats.StartRate + (stats.FireRate - stats.StartRate) * k)
	end
	if now - (lastFire[id] or 0) < interval then
		return
	end
	local a = ammo[id]
	if def.Mode ~= "Melee" then
		if not a or a.Ammo <= 0 or now < a.ReloadUntil then
			-- (v153: held fire asks every frame, so ask the server to reload at most twice a second)
			if a and a.Ammo <= 0 and now >= a.ReloadUntil and now - lastReloadAsk > 0.5 then
				lastReloadAsk = now
				Net.Get("Reload"):FireServer()
			end
			return
		end
		a.Ammo -= 1
	end
	lastFire[id] = now
	local h = head()
	if not h then
		return
	end
	local range = stats.Range or 100
	local target = aimPoint(range)
	local origin = h.Position
	-- (aim assist: phones / tablets only)
	if def.Mode == "Melee" then
		target = AimAssist.SwingTarget(target, origin, range)
	elseif def.Mode == "Projectile" then
		target = AimAssist.ShotTarget(target, range, origin, stats.Speed, stats.Gravity)
	else
		target = AimAssist.ShotTarget(target, range)
	end
	local dir = (target - origin).Unit
	local seed = math.random(1, 2 ^ 30)
	Net.Get("Fire"):FireServer(origin, dir, seed, charge or 0)
	if def.Trick == "Blunder" then
		-- the Blunderbuss kicks you backwards: aim at your feet for a blunder-jump
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local push = -dir * (stats.SelfKnockback or 50)
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X + push.X * 0.7, math.min(55, math.max(v.Y, 0) + math.max(push.Y, 0) * 0.9 + 6), v.Z + push.Z * 0.7)
		end
	end

	-- local feedback (sound plays instantly here; the server tells everyone else)
	require(script.Parent.SfxController).Gunshot(id, muzzlePosition() or origin, player.Character)
	if def.Mode == "Melee" then
		swingUntil = now + 0.25
		local combo = MeleeAnim.LocalSwing(id)
		require(script.Parent.SfxController).Fx("MeleeWhoosh", h, 1, 0.9 + combo * 0.08 + (if def.Anim == "Heavy" or id == "BoneClub" then -0.25 elseif def.Anim == "Punch" or id == "RaptorClaws" then 0.2 else 0))
	else
		CameraController.AddRecoil(stats.Recoil or 1)
		recoilKick = math.min(0.35, recoilKick + (stats.Recoil or 1) * 0.05)
		CameraShake.AddTrauma(math.min(0.25, (stats.Recoil or 1) * 0.03))
		local muzzle = muzzlePosition() or origin
		CombatFx.MuzzleFlash(muzzle, nil, dir, id, charge)
		if def.Trick == "Beam" then
			-- the aurora beam is drawn here at once; the server adds the jumps between dinos
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { player.Character, workspace.CurrentCamera }
			local hit = workspace:Raycast(origin, dir * stats.Range, params)
			CombatFx.Tracer(muzzle, if hit then hit.Position else origin + dir * stats.Range, id, hit, seed)
		elseif def.Mode == "Hitscan" then
			-- draw local tracers with the same seed the server uses
			local rng = Random.new(seed)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { player.Character, workspace.CurrentCamera }
			for _ = 1, stats.Pellets or 1 do
				local d = dir
				if (stats.Spread or 0) > 0 then
					local cf = CFrame.lookAt(Vector3.zero, dir)
					local a2 = rng:NextNumber(0, math.pi * 2)
					local r = math.rad(stats.Spread) * math.sqrt(rng:NextNumber())
					d = (cf * CFrame.Angles(math.sin(a2) * r, math.cos(a2) * r, 0)).LookVector
				end
				if def.Trick == "Pierce" then
					-- the lance flies straight through dinos
					local list = { player.Character, workspace.CurrentCamera }
					for _, m in game:GetService("CollectionService"):GetTagged("Damageable") do
						table.insert(list, m)
					end
					params.FilterDescendantsInstances = list
				end
				local hit = workspace:Raycast(origin, d * stats.Range, params)
				CombatFx.Tracer(muzzle, if hit then hit.Position else origin + d * stats.Range, id, hit, seed)
			end
		end
	end
	refreshWeaponInfo()
end

local function useGadgetLocal(id: string, def): boolean
	if id == "NightVision" then
		nvg.On = not nvg.On and nvg.Battery > 5
		require(script.Parent.SfxController).Fx("Goggles", nil, 1, if nvg.On then 1 else 0.7) -- (v163: a click-whirr on and off)
		return true
	elseif id == "GrappleHook" then
		if os.clock() < (gadgetCooldown[id] or 0) then
			return true
		end
		local h = head()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not h or not root then
			return true
		end
		local target = aimPoint(def.Range)
		if (target - h.Position).Magnitude > def.Range then
			return true
		end
		gadgetCooldown[id] = os.clock() + def.Cooldown
		require(Controllers.Parent.UI.Reticle).Progress("Grapple", def.Cooldown, "GRAPPLE RECHARGING")
		-- fire the claw (drawn here, relayed to everyone else), then pull once it bites
		local pullTime = math.clamp((target - root.Position).Magnitude / def.PullSpeed + 0.15, 0.3, 1.4)
		local travel = CombatFx.Grapple(player.Character, target, pullTime)
		Net.Get("GrappleFx"):FireServer(target, pullTime)
		task.delay(travel, function()
			if not root.Parent then
				return
			end
			local att = Instance.new("Attachment")
			att.Parent = root
			local lv = Instance.new("LinearVelocity")
			lv.Attachment0 = att
			lv.MaxForce = 1e6
			lv.RelativeTo = Enum.ActuatorRelativeTo.World
			lv.Parent = root
			local started = os.clock()
			local conn
			conn = RunService.Heartbeat:Connect(function()
				local to = target - root.Position
				if to.Magnitude < 6 or os.clock() - started > pullTime then
					conn:Disconnect()
					lv:Destroy()
					att:Destroy()
					root.AssemblyLinearVelocity = root.AssemblyLinearVelocity * 0.4 + Vector3.new(0, 25, 0)
					return
				end
				lv.VectorVelocity = to.Unit * def.PullSpeed
			end)
		end)
		return true
	end
	return false
end

local function useCurrent()
	if not canAct() then
		return
	end
	local id, info = currentItem()
	if not id or not info then
		return
	end
	if info.Kind == "Weapon" then
		if info.Def.Trick == "Bow" then
			-- start drawing the bow (fires on release, see PH_Fire)
			local a = ammo[id]
			if not drawAt and a and a.Ammo > 0 and os.clock() >= a.ReloadUntil then
				local stats = Weapons.StatsFor(id, ((ClientData.Get("Weapons") or {})[id] or {}).Tier)
				if os.clock() - (lastFire[id] or 0) >= 1 / stats.FireRate then
					drawAt, drawId = os.clock(), id
					require(Controllers.Parent.UI.Reticle).Progress("Draw", stats.ChargeTime, "DRAWING")
					local h = head()
					if h then
						require(script.Parent.SfxController).Fx("WindUp", h, 0.6, 1.6)
					end
				end
			elseif a and a.Ammo <= 0 and os.clock() >= a.ReloadUntil then
				Net.Get("Reload"):FireServer()
			end
			return
		end
		fireWeapon(id, info.Def)
	elseif info.Kind == "Gadget" then
		if info.Def.Passive then
			return
		end
		if info.Def.Tool then
			-- v114 Pickaxe / Fishing Rod: clicking uses it (MiningUI mines the vein you face,
			-- FishingUI casts)
			State.Changed:Fire("ToolUse", id)
			return
		end
		if not useGadgetLocal(id, info.Def) then
			Net.Get("UseItem"):FireServer(State.ActiveSlot, aimPoint(60))
		end
	else
		Net.Get("UseItem"):FireServer(State.ActiveSlot, aimPoint(if info.Def.Placed then 25 else 60))
	end
end

-- Alt action (G) -----------------------------------------------------------------------------------------

-- v118: harpoon stuck in a wall / cliff (server sets the character attribute "TetherAt"): while [G]
-- is held we pull ourselves there with a capped LinearVelocity - smooth, never a fling.
local reelHeld = false
local function pullToTether()
	reelHeld = true
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or character:GetAttribute("TetherAt") == nil or root:FindFirstChild("PH_ReelPull") then
		return
	end
	local held = Weapons.List[currentItem() or ""]
	local speed = math.min(if held and held.Stats.ReelSpeed then held.Stats.ReelSpeed else 45, 50)
	local att = Instance.new("Attachment")
	att.Name = "PH_ReelPull"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 4e4 * root.AssemblyMass
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = root
	local started = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local at = character:GetAttribute("TetherAt")
		local to = if typeof(at) == "Vector3" then at - root.Position else nil
		if not reelHeld or not to or not root.Parent or to.Magnitude < 4 or os.clock() - started > 4 then
			conn:Disconnect()
			lv:Destroy()
			att:Destroy()
			-- arrive gently: keep a little of the speed, plus a hop to land on the ledge
			root.AssemblyLinearVelocity = root.AssemblyLinearVelocity * 0.25 + Vector3.new(0, if to and to.Magnitude < 4 then 18 else 0, 0)
			if to and to.Magnitude < 4 then
				Net.Get("WeaponAlt"):FireServer("Release")
			end
			return
		end
		lv.VectorVelocity = to.Unit * math.min(speed, to.Magnitude * 6)
	end)
end

local function onAlt(_, inputState)
	if not canAct() then
		return Enum.ContextActionResult.Pass
	end
	local id = currentItem()
	local h = head()
	if not id or not h then
		return Enum.ContextActionResult.Pass
	end
	if inputState == Enum.UserInputState.Begin then
		altDownAt = os.clock()
		local reel = id == "HarpoonGun" or (Weapons.List[id] and Weapons.List[id].Alt == "REEL")
		if reel then
			if os.clock() - lastAltTap < 0.3 then
				Net.Get("WeaponAlt"):FireServer("Release")
			else
				Net.Get("WeaponAlt"):FireServer("ReelStart")
				pullToTether()
			end
			lastAltTap = os.clock()
		elseif id == "RaptorClaws" then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and os.clock() > (gadgetCooldown.Lunge or 0) then
				gadgetCooldown.Lunge = os.clock() + 3
				local look = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
				root.AssemblyLinearVelocity = look.Unit * Weapons.List.RaptorClaws.Stats.LungeDistance * 3 + Vector3.new(0, 12, 0)
				swingUntil = os.clock() + 0.25
				MeleeAnim.LocalSwing("RaptorClaws", 3)
				require(script.Parent.SfxController).Fx("MeleeWhoosh", h, 1.1, 1.25)
				task.delay(0.25, function()
					Net.Get("Fire"):FireServer(h.Position, look.Unit, 0, 0)
				end)
			end
		elseif id == "ObsidianSpear" and player.Character and player.Character:FindFirstChild("HeldItem") == nil then
			Net.Get("WeaponAlt"):FireServer("Recall")
			altDownAt = nil
		end
	elseif inputState == Enum.UserInputState.End then
		if id == "HarpoonGun" or (Weapons.List[id] and Weapons.List[id].Alt == "REEL") then
			reelHeld = false
			Net.Get("WeaponAlt"):FireServer("ReelStop")
		elseif id == "ObsidianSpear" and altDownAt and player.Character and player.Character:FindFirstChild("HeldItem") then
			local charge = math.clamp((os.clock() - altDownAt) / 0.8, 0, 1)
			local target = aimPoint(120)
			local origin = h.Position
			Net.Get("WeaponAlt"):FireServer("Throw", origin, (target - origin).Unit, charge)
			require(script.Parent.SfxController).Gunshot("ObsidianSpear", origin, player.Character)
			swingUntil = os.clock() + 0.25
		end
		altDownAt = nil
	end
	return Enum.ContextActionResult.Sink
end

-- Auto reload (v147) ------------------------------------------------------------------------------------
-- An empty gun reloads by itself (also one you switch to empty), on every device. On phones / tablets a
-- gun that isn't full also tops itself up after a short rest, so kids never have to think about RELOAD.
local lastReloadAsk = 0
local IDLE_TOPUP = 1.6 -- seconds after your last shot
local function autoReload()
	local now = os.clock()
	if now - lastReloadAsk < 0.8 or firing or drawAt or not canAct() then
		return
	end
	local id, info = currentItem()
	if not id or not info or info.Kind ~= "Weapon" or info.Def.Mode == "Melee" then
		return
	end
	local a = ammo[id]
	if not a or not a.Magazine or now < a.ReloadUntil or a.Ammo >= a.Magazine then
		return
	end
	local empty = a.Ammo <= 0
	local rested = Device.IsMobile() and now - (lastFire[id] or 0) > IDLE_TOPUP
	if empty or rested then
		lastReloadAsk = now
		Net.Get("Reload"):FireServer()
	end
end

-- Night vision ---------------------------------------------------------------------------------------------

local function updateNightVision(dt: number)
	local def = Gadgets.NightVision
	if nvg.On then
		nvg.Battery = math.max(0, nvg.Battery - dt)
		if nvg.Battery <= 0 then
			nvg.On = false
		end
	else
		nvg.Battery = math.min(def.Battery, nvg.Battery + dt * def.Recharge * 0.5)
	end
	if not nvg.Effect then
		nvg.Effect = Instance.new("ColorCorrectionEffect")
		nvg.Effect.Name = "PH_NightVision"
		nvg.Effect.Parent = workspace.CurrentCamera
	end
	nvg.Effect.Enabled = nvg.On
	nvg.Effect.TintColor = Color3.fromRGB(120, 255, 130)
	nvg.Effect.Brightness = 0.35
	nvg.Effect.Contrast = 0.3
	nvg.Effect.Saturation = -1
	State.NightVision = nvg.On -- LightingController adds exposure while this is on
end

-- Init --------------------------------------------------------------------------------------------------------

function CombatController.Init()
	-- quick-bar taps from the HUD (mobile)
	State.Changed:Connect(function(key, value)
		if key == "RequestSlot" and type(value) == "table" then
			selectSlot(value.Slot)
		end
	end)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)

	ClientData.Changed:Connect(function(key)
		if key == "Hotbar" or key == "UtilityBar" or key == "Consumables" or key == "Weapons" or key == "Gadgets" then
			rebuildHotbar()
			refreshWeaponInfo()
		end
	end)
	ClientData.Wait()
	rebuildHotbar()
	State.Set("ActiveSlot", 1)
	refreshWeaponInfo()

	-- v108: holding up a fish to show it off empties your hands (the server already holstered)
	local function watchFlex(character: Model)
		character:GetAttributeChangedSignal("FlexFish"):Connect(function()
			if character:GetAttribute("FlexFish") and State.ActiveSlot ~= 0 then
				State.Set("ActiveSlot", 0)
				firing = false
				refreshWeaponInfo()
			end
		end)
	end
	if player.Character then
		watchFlex(player.Character)
	end
	player.CharacterAdded:Connect(watchFlex)

	Net.Get("AmmoUpdate").OnClientEvent:Connect(function(weaponId, current, magazine, reloadSeconds)
		ammo[weaponId] = {
			Ammo = current or 0,
			Magazine = magazine,
			ReloadUntil = if reloadSeconds then os.clock() + reloadSeconds else 0,
		}
		local Reticle = require(Controllers.Parent.UI.Reticle)
		if reloadSeconds then
			Reticle.Progress("Reload", reloadSeconds, "RELOADING")
		else
			Reticle.CancelProgress("Reload")
		end
		if reloadSeconds then
			State.Set("Reloading", true)
			task.delay(reloadSeconds, function()
				State.Set("Reloading", false)
			end)
		end
		refreshWeaponInfo()
	end)
	Net.Get("HitConfirm").OnClientEvent:Connect(function(position, damage, weak, killed)
		local Reticle = require(Controllers.Parent.UI.Reticle)
		Reticle.Hit(weak, killed)
		if typeof(position) == "Vector3" and type(damage) == "number" and damage > 0 then
			Reticle.DamageNumber(position, damage, weak == true, killed == true)
		end
		-- v153: a kill (or a crit) gives a little camera thump so it feels like a big moment
		if killed then
			CameraController.FovPunch(5)
		elseif weak then
			CameraController.FovPunch(2)
		end
	end)
	Net.Get("ItemFx").OnClientEvent:Connect(function(kind, _, data)
		if kind == "SugarRush" then
			-- v143 Lollipop Hammer: a sugar rush makes you faster for a moment
			rushToken += 1
			local token = rushToken
			MovementController.SpeedMultiplier = math.max(MovementController.SpeedMultiplier or 1, data.Multiplier or 1.3)
			task.delay(data.Duration or 2.5, function()
				if rushToken == token and not MovementController.InfiniteStamina then
					MovementController.SpeedMultiplier = 1
				end
			end)
		elseif kind == "Adrenaline" then
			MovementController.InfiniteStamina = true
			MovementController.SpeedMultiplier = data.Multiplier or 1.2
			task.delay(data.Duration or 12, function()
				MovementController.InfiniteStamina = false
				MovementController.SpeedMultiplier = 1
			end)
		end
	end)

	-- slot keys
	local SURVIVAL = require(game:GetService("ReplicatedStorage").Shared.Modules.Place).IsSurvival
	local function nextInRow(step: number)
		local row = require(script.Parent.Parent.UI.RunHud).Slots()
		if #row > 0 then
			selectSlot(row[((table.find(row, State.ActiveSlot) or 1) - 1 + step) % #row + 1])
		end
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		-- number keys / bumpers / wheel pick from the bar the HUD is showing (guns or utility)
		if SURVIVAL then -- (v175: one row with everything you have, UI/RunHud)
			local k = input.KeyCode.Value - Enum.KeyCode.One.Value + 1
			if k >= 1 and k <= 9 then
				local slot = require(script.Parent.Parent.UI.RunHud).Slots()[k]
				if slot then
					selectSlot(slot)
				end
			elseif input.KeyCode == Enum.KeyCode.ButtonR1 then
				nextInRow(1)
			elseif input.KeyCode == Enum.KeyCode.ButtonL1 then
				nextInRow(-1)
			elseif not State.DinoMode then -- v176: zoom with the keys Roblox players know (wheel: below, phones: pinch)
				if input.KeyCode == Enum.KeyCode.I then
					CameraController.AddZoom(1 / 1.3)
				elseif input.KeyCode == Enum.KeyCode.O then
					CameraController.AddZoom(1.3)
				elseif input.KeyCode == Enum.KeyCode.ButtonR3 then
					CameraController.NextZoom()
				end
			end
			return
		end
		local offset = if State.BarPage == "Utility" then 5 else 0
		local cur = State.ActiveSlot - offset
		if cur < 1 or cur > 5 then
			cur = 0
		end
		local n = input.KeyCode.Value - Enum.KeyCode.One.Value + 1
		if n >= 1 and n <= 5 then
			selectSlot(n + offset)
		elseif input.KeyCode == Enum.KeyCode.ButtonR1 then
			selectSlot(cur % 5 + 1 + offset)
		elseif input.KeyCode == Enum.KeyCode.ButtonL1 then
			selectSlot((cur - 2) % 5 + 1 + offset)
		end
	end)
	UserInputService.InputChanged:Connect(function(input, processed)
		if processed or input.UserInputType ~= Enum.UserInputType.MouseWheel or State.TabletOpen or State.IsMouseFree() or State.DinoMode then
			return -- (v169: as a dino the wheel zooms, see DinoModeController)
		end
		if SURVIVAL then -- (v176: the wheel zooms, the number keys pick)
			CameraController.AddZoom(1.13 ^ -math.clamp(input.Position.Z, -3, 3))
			return
		end
		local offset = if State.BarPage == "Utility" then 5 else 0
		local cur = State.ActiveSlot - offset
		if cur < 1 or cur > 5 then
			cur = if input.Position.Z > 0 then 1 else 5
		end
		local step = if input.Position.Z > 0 then -1 else 1
		selectSlot((cur - 1 + step) % 5 + 1 + offset)
	end)

	Actions.Bind("PH_Fire", function(_, inputState)
		if CombatController.BeforeFire and CombatController.BeforeFire(inputState == Enum.UserInputState.Begin) then
			firing = false
			return Enum.ContextActionResult.Pass
		end
		if inputState == Enum.UserInputState.Begin then
			firing = true
			spinAt = os.clock()
			local id, info = currentItem()
			if info and info.Kind == "Weapon" and info.Def.Trick == "SpinUp" then
				local h = head()
				if h then
					require(script.Parent.SfxController).Fx("Whirr", h, 0.8, 1.2)
				end
			end
			useCurrent()
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			firing = false
			spinAt = nil
			if drawAt then
				-- let the arrow fly
				local id, info = currentItem()
				local started, which = drawAt, drawId
				drawAt, drawId = nil, nil
				require(Controllers.Parent.UI.Reticle).CancelProgress("Draw")
				if id and id == which and info and canAct() and inputState == Enum.UserInputState.End then
					local stats = Weapons.StatsFor(id, ((ClientData.Get("Weapons") or {})[id] or {}).Tier)
					fireWeapon(id, info.Def, math.clamp((os.clock() - started) / stats.ChargeTime, 0, 1))
				end
			end
		end
		return Enum.ContextActionResult.Pass
	end, true, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
	ContextActionService:SetTitle("PH_Fire", "Fire")
	ContextActionService:SetPosition("PH_Fire", UDim2.new(1, -95, 1, -150))

	Actions.Bind("PH_Reload", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and canAct() then
			Net.Get("Reload"):FireServer()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.R, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle("PH_Reload", "R")
	ContextActionService:SetPosition("PH_Reload", UDim2.new(1, -245, 1, -150))

	Actions.Bind("PH_Alt", onAlt, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle("PH_Alt", "Alt")
	ContextActionService:SetPosition("PH_Alt", UDim2.new(1, -245, 1, -230))

	-- Quick keys: G = throw your throwable, H = patch up (no quick-bar slot needed)
	local function quick(kind: string)
		return function(_, inputState)
			if inputState == Enum.UserInputState.Begin and kind == "Heal" and drivingOrGunner() then
				Net.Get("VehicleInput"):FireServer("Horn") -- H is the horn while driving
				return Enum.ContextActionResult.Sink
			end
			if inputState == Enum.UserInputState.Begin and canAct() and not State.TabletOpen then
				Net.Get("QuickUse"):FireServer(kind, aimPoint(60))
			end
			return Enum.ContextActionResult.Sink
		end
	end
	-- (keys / pad only: v147 phones use the big FIRE button, which turns into HEAL / THROW)
	Actions.Bind("PH_Throw", quick("Throw"), false, Enum.KeyCode.G, Enum.KeyCode.DPadLeft)
	Actions.Bind("PH_Heal", quick("Heal"), false, Enum.KeyCode.H)

	-- PreSimulation runs after the Animator has written this frame's joint transforms.
	RunService.PreSimulation:Connect(poseCharacters)
	RunService.RenderStepped:Connect(function(dt)
		updateNightVision(dt)
		recoilKick *= math.exp(-dt * 12)
		-- automatic weapons keep firing while held. v153: so does every other gun (at its own fire rate):
		-- kids hold the button down and thought click-to-fire weapons like the Lullaby Conch were broken.
		-- (not the bow: holding it is how you draw it)
		if firing then
			local id, info = currentItem()
			if info and info.Kind == "Weapon" and info.Def.Trick ~= "Bow" then
				useCurrent()
			end
		end
		-- v169 aim assist (touch): the view is drawn to the dino near your crosshair, strongly while you hold
		-- FIRE or AIM, a little while you walk or turn
		if AimAssist.Enabled() then
			local inYaw, inPitch = CameraController.TakeInput()
			local slow = 1
			local id, info = currentItem()
			if id and info and info.Kind == "Weapon" and info.Def.Mode ~= "Melee" and canAct() and not State.TabletOpen then
				local stats = Weapons.StatsFor(id, ((ClientData.Get("Weapons") or {})[id] or {}).Tier)
				local dYaw, dPitch
				dYaw, dPitch, slow = AimAssist.Step(dt, stats.Range or 100, firing or State.Aiming, inYaw, inPitch)
				if dYaw then
					CameraController.Nudge(dYaw, dPitch)
				end
			elseif not State.MobileFire then
				AimAssist.Reset()
			end
			CameraController.LookScale = slow
		end
		autoReload()
	end)

	-- Mining / digging / throwing / healing / placing: put the weapon away so it doesn't fight the
	-- animation, and take it back out when you're done.
	local HOLSTER_ACTIONS = { Mining = true, Digging = true, Throwing = true, Healing = true, Placing = true, Fishing = true }
	local stowedSlot = 0
	local function watchAction(character: Model)
		character:GetAttributeChangedSignal("Action"):Connect(function()
			local action = character:GetAttribute("Action")
			if HOLSTER_ACTIONS[action] then
				firing = false
				-- v114: mining / fishing NEED the pickaxe / rod in hand: never stow the tool itself
				local held = character:GetAttribute("Equipped")
				local toolAction = (action == "Mining" and held == "Pickaxe") or (action == "Fishing" and held == "FishingRod")
				if State.ActiveSlot > 0 and not toolAction then
					stowedSlot = State.ActiveSlot
					holster()
				end
			elseif action == nil and stowedSlot > 0 then
				local s = stowedSlot
				stowedSlot = 0
				-- (also when the client thinks a slot is out but the hands are actually empty)
				if State.ActiveSlot == 0 or (character:GetAttribute("Equipped") or "") == "" then
					selectSlot(s, true)
				end
			end
		end)
	end
	if player.Character then
		watchAction(player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		firing = false
		nvg.On = false
		stowedSlot = 0
		watchAction(character)
		task.wait(1)
		if State.ActiveSlot > 0 then
			selectSlot(State.ActiveSlot, true)
		end
	end)
end

return CombatController
