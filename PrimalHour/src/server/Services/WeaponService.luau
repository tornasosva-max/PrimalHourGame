-- WeaponService: server-authoritative weapons.
-- The client sends intent (fire at this direction, swing, reload, alt action);
-- the server checks ownership, equip state, fire rate, ammo and origin distance,
-- does its own raycasts, applies damage/effects and confirms hits back.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Weapons = require(Shared.Config.Weapons)
local Items = require(Shared.Modules.Items)
local ItemModels = require(Shared.Modules.ItemModels)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)
local VfxEmitters = require(Shared.Modules.VfxEmitters)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DamageService = require(Services.DamageService)
local RewardService = require(Services.RewardService)
local WeaponPowers = require(Services.WeaponPowers) -- v143 biome weapon tricks

local WeaponService = {}
WeaponService.Fired = Signal.new() -- (player, weaponId, origin) -- dino hearing in Phase 5
WeaponService.Equipped = Signal.new() -- (player, itemId?)

type Session = {
	Slot: number,
	ItemId: string?,
	Ammo: { [string]: number },
	ReloadUntil: number,
	LastFire: { [string]: number },
	ShotCount: number,
	SpearOut: boolean,
	Tether: { Rope: Beam, A0: Attachment, Anchor: Instance, Target: Model?, Until: number, Reeling: boolean, Warned: boolean, WeaponId: string? }?,
	DamageMultiplier: number, -- perks (Phase 7)
	NextShotMultiplier: number?,
	Combo: number?,
	ComboWeapon: string?,
	ComboAt: number?,
}

local sessions: { [Player]: Session } = {}
local SMALL_DINO = 6 -- Size <= this counts as a small dino

local function getSession(player: Player): Session
	local s = sessions[player]
	if not s then
		s = { Slot = 1, ItemId = nil, Ammo = {}, ReloadUntil = 0, LastFire = {}, ShotCount = 0, SpearOut = false, Tether = nil, DamageMultiplier = 1 }
		sessions[player] = s
	end
	return s
end

local function tierOf(player: Player, weaponId: string): number
	local data = DataService.GetData(player)
	local entry = data and data.Weapons[weaponId]
	return (entry and entry.Tier) or 1
end

local function statsOf(player: Player, weaponId: string)
	return Weapons.StatsFor(weaponId, tierOf(player, weaponId))
end

-- Extra multiplier hooks (class perks): fn(player, weaponId, target?, zone?) -> number
WeaponService.DamageModifiers = {} :: { (Player, string, Model?, string?) -> number }

local function damageMult(player: Player, weaponId: string, target: Model?, zone: string?): number
	local s = getSession(player)
	local m = s.DamageMultiplier
	for _, fn in WeaponService.DamageModifiers do
		m *= fn(player, weaponId, target, zone)
	end
	-- Mythic boss-drop weapons: bonus damage against bosses (+25% more at Tier V)
	local def = Weapons.List[weaponId]
	if def and def.BossBonus and target and target:GetAttribute("Boss") then
		m *= 1 + def.BossBonus + (if tierOf(player, weaponId) >= 5 then 0.25 else 0)
	end
	-- v139 rebirth weapons grow with your Explorer Level (25% at Level 1, full power from Level 20)
	if def and def.Rebirth then
		m *= require(Shared.Config.Rebirth).PowerAt(player:GetAttribute("ExplorerLevel") or 1)
	end
	-- Trophy Shot / Vanish: one empowered shot
	if s.NextShotMultiplier and target then
		m *= s.NextShotMultiplier
		s.NextShotMultiplier = nil
	end
	return m
end

-- One empowered shot (Ultimates). Expires after `seconds`.
function WeaponService.EmpowerNextShot(player: Player, multiplier: number, seconds: number)
	local s = getSession(player)
	s.NextShotMultiplier = multiplier
	task.delay(seconds, function()
		if s.NextShotMultiplier == multiplier then
			s.NextShotMultiplier = nil
		end
	end)
end

local function headOf(player: Player): BasePart?
	local character = player.Character
	return character and (character:FindFirstChild("Head") :: BasePart?)
end

local function canAct(player: Player): boolean
	local character = player.Character
	if not character or character:GetAttribute("Downed") or character:GetAttribute("Dead") then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function rayParams(player: Player): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, p in Players:GetPlayers() do
		if p.Character and not p.Character:GetAttribute("IsDino") then
			table.insert(ignore, p.Character)
		end
	end
	for _, inst in CollectionService:GetTagged("ShotIgnore") do
		table.insert(ignore, inst)
	end
	-- the shooter's own vehicle (passengers fire from their seats)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat and seat.Parent and seat.Parent:GetAttribute("VehicleId") then
		table.insert(ignore, seat.Parent)
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	return params
end

-- Flyers move fast and the shooter sees them a little in the past (network delay), so
-- an exact server raycast misses shots that looked like hits. If a shot segment passes
-- close to a live flyer (where it is now, or where it was ~0.2 s ago), count it as a hit.
local function flyerAssist(from: Vector3, to: Vector3): (Model?, Vector3?)
	local seg = to - from
	local len = seg.Magnitude
	if len < 0.1 then
		return nil, nil
	end
	local dir = seg / len
	local best, bestPos, bestAlong = nil, nil, math.huge
	for _, model in CollectionService:GetTagged("Damageable") do
		if model:GetAttribute("Flyer") and (model:GetAttribute("Health") or 0) > 0 and not model:GetAttribute("Dead") then
			local root = (model :: Model).PrimaryPart
			if root then
				local size = model:GetAttribute("Size") or 6
				local radius = size * 0.55 + 3.5
				local vel = root.AssemblyLinearVelocity
				for _, p in { root.Position, root.Position - vel * 0.2 } do
					local along = math.clamp((p - from):Dot(dir), 0, len)
					local closest = from + dir * along
					if (p - closest).Magnitude <= radius and along < bestAlong then
						best, bestPos, bestAlong = model, closest, along
					end
				end
			end
		end
	end
	return best, bestPos
end

-- Equip ------------------------------------------------------------------------------------

local function sendAmmo(player: Player, weaponId: string, reloadSeconds: number?)
	local stats = statsOf(player, weaponId)
	local s = getSession(player)
	Net.Get("AmmoUpdate"):FireClient(player, weaponId, s.Ammo[weaponId], stats and stats.Magazine, reloadSeconds)
end

-- v114: the Pickaxe / Fishing Rod tools show the pick / rod the player picked.
local attachModel: (Player, string?) -> ()
local function toolModelId(player: Player, itemId: string): string
	local data = DataService.GetData(player)
	if itemId == "Pickaxe" then
		local Mining = require(ReplicatedStorage.Shared.Config.Mining)
		local m = data and data.Mining
		local id = m and m.Pickaxe
		if type(id) == "string" and Mining.Pickaxes[id] and (id == "StonePick" or (m.Pickaxes and m.Pickaxes[id])) then
			return id
		end
		return "StonePick"
	elseif itemId == "FishingRod" then
		local Fishing = require(ReplicatedStorage.Shared.Config.Fishing)
		local f = data and data.Fishing
		local id = f and f.Rod
		if type(id) == "string" and Fishing.Rods[id] and f.Rods and f.Rods[id] then
			return id
		end
		for rid in f and f.Rods or {} do
			if Fishing.Rods[rid] then
				return rid
			end
		end
		return "ReedRod"
	end
	return itemId
end
WeaponService.ToolModelId = toolModelId

function attachModel(player: Player, itemId: string?): ()
	local character = player.Character
	if not character then
		return
	end
	for _, n in { "HeldItem", "HeldItemL" } do
		local old = character:FindFirstChild(n)
		if old then
			old:Destroy()
		end
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		for _, n in { "PH_SupportHand", "PH_GripHand" } do
			local oldIk = hum:FindFirstChild(n)
			if oldIk then
				oldIk:Destroy()
			end
		end
	end
	character:SetAttribute("Equipped", itemId or "")
	character:SetAttribute("HoldStyle", nil)
	character:SetAttribute("ToolModel", nil)
	character:SetAttribute("ReloadAt", nil) -- switching weapons cancels the reload animation
	if not itemId then
		return
	end
	if itemId == "ObsidianSpear" and getSession(player).SpearOut then
		return
	end
	local hand = character:FindFirstChild("RightHand") :: BasePart?
	local torso = character:FindFirstChild("UpperTorso") :: BasePart?
	if not hand then
		return
	end
	local modelId = toolModelId(player, itemId)
	local model = ItemModels.Build(modelId)
	model.Name = "HeldItem"
	model:SetAttribute("ItemId", itemId)
	model:SetAttribute("ModelId", modelId)
	if modelId ~= itemId then
		character:SetAttribute("ToolModel", modelId) -- (PlayerPoseController carries this one)
	else
		character:SetAttribute("ToolModel", nil)
	end
	local handle = model.PrimaryPart :: BasePart
	local style = model:GetAttribute("Hold") or "Gadget"
	local hold = ItemModels.HoldOffsets[style]
	local weld = Instance.new("Weld")
	weld.Name = "GunWeld"
	if hold and torso and hum then
		-- Two-handed: the weapon is anchored to the chest (each client raises it / follows aim
		-- pitch locally) and both hands reach for it with IK, like a real shooting stance.
		model:PivotTo(torso.CFrame * hold.Ready)
		weld.Part0 = torso
		weld.C0 = hold.Ready
	else
		-- One-handed gadgets (and the claw gauntlets): the item's -Z points where the hand points
		-- (hand -Y). Bladed / hafted melee weapons are gripped in the fist instead, so the blade
		-- sticks out of the thumb side (hand -Z), perpendicular to the forearm, leaning slightly
		-- forward: upright when the arm is raised, and it arcs properly through every swing.
		local grip = if style == "Melee" and itemId ~= "RaptorClaws"
			then CFrame.new(0, -0.3, -0.05) * CFrame.Angles(math.rad(-12), 0, 0)
			else CFrame.new(0, -0.35, 0) * CFrame.Angles(math.rad(-90), 0, 0)
		model:PivotTo(hand.CFrame * grip)
		weld.Part0 = hand
		weld.C0 = grip
	end
	weld.Part1 = handle
	weld.Parent = handle
	CollectionService:AddTag(model, "ShotIgnore")
	model.Parent = character
	character:SetAttribute("HoldStyle", style)
	-- dual-wielded: a mirrored second gauntlet on the left hand
	if itemId == "RaptorClaws" then
		local leftHand = character:FindFirstChild("LeftHand") :: BasePart?
		if leftHand then
			local left = ItemModels.Build(itemId)
			left.Name = "HeldItemL"
			left:SetAttribute("ItemId", itemId)
			local lh = left.PrimaryPart :: BasePart
			local grip = CFrame.new(0, -0.35, 0) * CFrame.Angles(math.rad(-90), 0, 0)
			left:PivotTo(leftHand.CFrame * grip)
			local lw = Instance.new("Weld")
			lw.Name = "GunWeld"
			lw.Part0 = leftHand
			lw.C0 = grip
			lw.Part1 = lh
			lw.Parent = lh
			CollectionService:AddTag(left, "ShotIgnore")
			left.Parent = character
		end
	end
	if hold and torso and hum then
		local gripAtt = Instance.new("Attachment")
		gripAtt.Name = "GripR"
		gripAtt.Parent = handle
		local function ik(name: string, root: Instance?, effector: Instance?, target: Attachment?)
			if root and effector and target then
				local c = Instance.new("IKControl")
				c.Name = name
				c.Type = Enum.IKControlType.Position
				c.ChainRoot = root
				c.EndEffector = effector
				c.Target = target
				c.Weight = 1
				c.Priority = 1
				c.Parent = hum
			end
		end
		ik("PH_GripHand", character:FindFirstChild("RightUpperArm"), hand, gripAtt)
		ik("PH_SupportHand", character:FindFirstChild("LeftUpperArm"), character:FindFirstChild("LeftHand"), handle:FindFirstChild("Foregrip") :: Attachment?)
	end
end

function WeaponService.EquipSlot(player: Player, slot: number)
	local data = DataService.GetData(player)
	if not data or type(slot) ~= "number" or slot < 0 or slot > Items.LastSlot or slot % 1 ~= 0 then
		return
	end
	local s = getSession(player)
	local character = player.Character
	if character and character:GetAttribute("FlexFish") then
		character:SetAttribute("FlexFish", nil) -- picking up a weapon puts the fish away
	end
	if slot == 0 then
		-- holster: empty hands
		s.Slot = 0
		s.ItemId = nil
		s.ReloadUntil = 0
		attachModel(player, nil)
		WeaponService.Equipped:Fire(player, nil)
		return
	end
	local itemId: string? = Items.SlotItem(data, slot)
	local info = Items.Get(itemId)
	if not info or not Items.Owns(data, itemId :: string) then
		itemId = nil
	end
	s.Slot = slot
	s.ItemId = itemId
	s.ReloadUntil = 0
	attachModel(player, itemId)
	if info and info.Kind == "Weapon" then
		local stats = statsOf(player, itemId)
		if s.Ammo[itemId] == nil and stats.Magazine then
			s.Ammo[itemId] = stats.Magazine
		end
		sendAmmo(player, itemId)
	end
	WeaponService.Equipped:Fire(player, itemId)
end

function WeaponService.GetEquipped(player: Player): string?
	return getSession(player).ItemId
end

-- Hit handling -------------------------------------------------------------------------------

local function confirm(player: Player, position: Vector3, dealt: number, weak: boolean, killed: boolean)
	Net.Get("HitConfirm"):FireClient(player, position, math.floor(dealt + 0.5), weak, killed)
end

local function flareLight(position: Vector3, seconds: number)
	local p = Instance.new("Part")
	p.Name = "FlareLight"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.35, 0.35, 0.35)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 120, 90)
	p.CFrame = CFrame.new(position + Vector3.new(0, 0.3, 0))
	-- (v145) a flare lights up the ground round it, but no longer flashbangs (was 40 range / 4 brightness)
	local l = require(Shared.Modules.ItemGlow).Light(p, Color3.fromRGB(255, 110, 70), "Beacon")
	l.Range = 32
	l.Brightness = 2
	-- A sputtering red signal flare: tinted flame, hot glow, spitting sparks and a red smoke trail.
	local red = Color3.fromRGB(255, 70, 45)
	local fx = VfxEmitters.Fire(p, 1.1, red, { Tint = true, NoSmoke = true })
	table.insert(fx, VfxEmitters.Glow(p, 3.2, red))
	table.insert(fx, VfxEmitters.Sparks(p, 0.7, Color3.fromRGB(255, 120, 80), { Rate = 2 }))
	table.insert(fx, VfxEmitters.Smoke(p, 1.2, Color3.fromRGB(190, 80, 70), 0.35, { Lift = 2.5 }))
	p.Parent = workspace
	task.delay(seconds, function()
		VfxEmitters.Fade(fx)
		l.Enabled = false
		p.Transparency = 1
		task.delay(4.5, function()
			p:Destroy()
		end)
	end)
end

local function slowBubble(player: Player, position: Vector3, stats)
	for _, target in DamageService.TargetsInRadius(position, stats.BubbleRadius) do
		DamageService.Slow(target, stats.SlowFactor, stats.BubbleTime)
	end
	Net.Get("ItemFx"):FireAllClients("SlowBubble", position, { Radius = stats.BubbleRadius, Time = stats.BubbleTime })
end

-- Applies a weapon's on-hit effects to one target.
local function onHitTarget(player: Player, weaponId: string, stats, target: Model, zone: string, position: Vector3, origin: Vector3)
	local def = Weapons.List[weaponId]
	local info = { Player = player, Weapon = weaponId, Zone = zone, Kind = def.Mode, WeakMultiplier = stats.WeakPointMultiplier }
	local damage = stats.Damage * damageMult(player, weaponId, target, zone) * WeaponPowers.PreHit(player, weaponId, def, stats, target)
	local dealt, killed, weak = DamageService.Apply(target, damage, info)
	local size = target:GetAttribute("Size") or 5
	for _, effect in def.Effects or {} do
		if effect == "Burn" then
			DamageService.AddDot(target, "Burn", stats.BurnDps, stats.BurnTime, player)
			if stats.TierV then
				CollectionService:AddTag(target, "PingedDino")
				task.delay(20, function()
					CollectionService:RemoveTag(target, "PingedDino")
				end)
			end
		elseif effect == "Bleed" then
			DamageService.AddDot(target, "Bleed", stats.BleedDps, stats.BleedTime, player)
		elseif effect == "Sedate" then
			DamageService.Sedate(target, stats.Sedation * (1 + (player:GetAttribute("PerkSedationPower") or 0)), player, stats.TierV)
		elseif effect == "Stagger" and size <= SMALL_DINO then
			DamageService.Stagger(target, if stats.TierV then 2 else stats.Stagger)
		elseif effect == "Knockback" then
			DamageService.Knockback(target, origin, stats.Knockback)
			if stats.TierV then
				DamageService.Stagger(target, 0.8)
			end
		elseif effect == "Root" then
			if size <= SMALL_DINO then
				DamageService.Root(target, stats.RootTime)
			else
				DamageService.Slow(target, stats.BigSlow, 3)
			end
		elseif effect == "Encase" then
			DamageService.Encase(target, stats.EncaseTime, stats.ShatterDamage * damageMult(player, weaponId, target), info)
		elseif effect == "Stun" then
			DamageService.Stun(target, stats.StunTime or 0.8)
		elseif effect == "Echo" and not killed then
			-- v139 Echo Blade: the slash hits again a moment later for a share of the damage
			local echo = damage * (stats.Echo or 0.4)
			task.delay(0.35, function()
				if not DamageService.IsAlive(target) then
					return
				end
				local d2, k2 = DamageService.Apply(target, echo, { Player = player, Weapon = weaponId, Zone = zone, Kind = "Echo" })
				if d2 > 0 then
					Net.Get("ItemFx"):FireAllClients("Echo", target:GetPivot().Position, {})
					confirm(player, position, d2, false, k2)
					local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					if stats.LifeSteal and hum and hum.Health > 0 then
						hum.Health = math.min(hum.MaxHealth, hum.Health + d2 * stats.LifeSteal)
					end
				end
			end)
		end
	end
	-- Mythic life steal: heal a share of the damage dealt
	if stats.LifeSteal and dealt and dealt > 0 then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			hum.Health = math.min(hum.MaxHealth, hum.Health + dealt * stats.LifeSteal)
		end
	end
	if weak and weaponId == "ParadoxPistol" and stats.TierV then
		local s = getSession(player)
		s.Ammo[weaponId] = math.min(stats.Magazine, (s.Ammo[weaponId] or 0) + 1)
	end
	confirm(player, position, dealt, weak, killed)
	if def.Trick and (dealt or 0) > 0 then
		WeaponPowers.OnHit(player, weaponId, def, stats, target, zone, position, origin, dealt, killed)
	end
	return dealt, killed
end

-- Effects that also happen when hitting terrain/world.
local function onHitAnything(player: Player, weaponId: string, stats, position: Vector3)
	local def = Weapons.List[weaponId]
	for _, effect in def.Effects or {} do
		if effect == "Light" then
			flareLight(position, stats.LightTime)
		elseif effect == "Patch" then
			local s = getSession(player)
			if s.ShotCount % 3 == 0 then
				DamageService.Patch(position, 4, stats.PatchTime, { Dps = stats.PatchDps, Player = player })
			end
			if stats.TierV and s.ShotCount % 10 == 0 then
				for _, target in DamageService.TargetsInRadius(position, 6) do
					DamageService.Apply(target, stats.Damage * 3, { Player = player, Weapon = weaponId, Kind = "Explosion" })
				end
				Net.Get("ItemFx"):FireAllClients("Burst", position, { Radius = 6 })
			end
		elseif effect == "SlowField" then
			slowBubble(player, position, stats)
		elseif effect == "Blast" then
			-- v139 Fracture Cannon: the shot bursts where it lands and hits every dino nearby
			for _, target in DamageService.TargetsInRadius(position, stats.BlastRadius or 10) do
				local dealt, killed = DamageService.Apply(target, (stats.BlastDamage or 0) * damageMult(player, weaponId, target), { Player = player, Weapon = weaponId, Kind = "Explosion" })
				if dealt > 0 then
					confirm(player, target:GetPivot().Position, dealt, false, killed)
				end
			end
			Net.Get("ItemFx"):FireAllClients("TimeBlast", position, { Radius = stats.BlastRadius or 10 })
		end
	end
end

-- Hitscan ---------------------------------------------------------------------------------------

local function spreadDirection(dir: Vector3, degrees: number, rng: Random): Vector3
	if degrees <= 0 then
		return dir
	end
	local cf = CFrame.lookAt(Vector3.zero, dir)
	local a = rng:NextNumber(0, math.pi * 2)
	local r = math.rad(degrees) * math.sqrt(rng:NextNumber())
	return (cf * CFrame.Angles(math.sin(a) * r, math.cos(a) * r, 0)).LookVector
end

local function fireHitscan(player: Player, weaponId: string, stats, origin: Vector3, dir: Vector3, seed: number)
	local rng = Random.new(seed)
	local params = rayParams(player)
	local pellets = stats.Pellets or 1
	local ends = {}
	local knocked = {}
	for _ = 1, pellets do
		local d = spreadDirection(dir, stats.Spread or 0, rng)
		local result = workspace:Raycast(origin, d * stats.Range, params)
		local hitPos = if result then result.Position else origin + d * stats.Range
		local assisted: Model? = nil
		if not (result and DamageService.TargetFromPart(result.Instance)) then
			local flyer, at = flyerAssist(origin, hitPos)
			if flyer and at then
				assisted, hitPos = flyer, at
			end
		end
		table.insert(ends, hitPos)
		if assisted then
			onHitTarget(player, weaponId, stats, assisted, "Body", hitPos, origin)
		elseif result then
			local target, zone = DamageService.TargetFromPart(result.Instance)
			if target then
				-- shotgun knockback only once per target per shot
				if stats.Knockback and knocked[target] then
					local def = Weapons.List[weaponId]
					local dealt, killed, weak = DamageService.Apply(target, stats.Damage * damageMult(player, weaponId, target), { Player = player, Weapon = weaponId, Zone = zone, Kind = def.Mode })
					confirm(player, hitPos, dealt, weak, killed)
				else
					knocked[target] = true
					onHitTarget(player, weaponId, stats, target, zone, hitPos, origin)
				end
			end
			onHitAnything(player, weaponId, stats, hitPos)
		end
	end
	WeaponPowers.AfterShot(player, weaponId, Weapons.List[weaponId], stats, ends)
	-- Tell everyone else to draw the tracer(s).
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Net.Get("ShotFx"):FireClient(other, player, weaponId, origin, ends)
		end
	end
end

-- Melee / cone ------------------------------------------------------------------------------------

local SURVIVAL = require(game:GetService("ReplicatedStorage").Shared.Modules.Place).IsSurvival
local function overlapTargets(cf: CFrame, size: Vector3, player: Player): { [Model]: { Part: BasePart, Zone: string } }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	local found = {}
	for _, part in workspace:GetPartBoundsInBox(cf, size, params) do
		local target, zone = DamageService.TargetFromPart(part)
		if target and DamageService.IsAlive(target) then
			local existing = found[target]
			-- prefer weak-point zones when the box touches several parts
			if not existing or (Weapons.WeakPoints[zone] or 1) > (Weapons.WeakPoints[existing.Zone] or 1) then
				found[target] = { Part = part, Zone = zone }
			end
		end
		if CollectionService:HasTag(part, "Vine") then
			found[part :: any] = { Part = part, Zone = "Vine" }
		end
	end
	return found
end

local function swing(player: Player, weaponId: string, stats)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local range = stats.Range
	local def = Weapons.List[weaponId]
	-- combo bookkeeping (replicated so everyone sees the right swing animation)
	local s = getSession(player)
	local nowT = os.clock()
	local heavy = def.Anim == "Heavy" or weaponId == "BoneClub"
	local combos = if heavy then 2 else 3
	s.Combo = if s.ComboWeapon == weaponId and nowT - (s.ComboAt or 0) < 1.1 then (s.Combo or 0) % combos + 1 else 1
	s.ComboWeapon, s.ComboAt = weaponId, nowT
	local character = player.Character :: Model
	character:SetAttribute("SwingCombo", s.Combo)
	character:SetAttribute("SwingAt", workspace:GetServerTimeNow())
	-- each weapon reaches differently: club wide, spear long and narrow, claws close and quick;
	-- combo finishers hit harder
	local width = if def.MeleeWidth then def.MeleeWidth elseif weaponId == "BoneClub" then 10 elseif weaponId == "ObsidianSpear" then 4 elseif weaponId == "RaptorClaws" then 7 else 8
	if s.Combo == combos then
		stats = table.clone(stats)
		stats.Damage *= if heavy then 1.25 else 1.3
	end
	-- v143 biome melee tricks (leaf waves, anchor spins, ice spikes, lava fissures ...)
	if def.Trick and WeaponPowers.Swing(player, weaponId, def, stats, s.Combo, combos, root) then
		return
	end
	local cf = root.CFrame * CFrame.new(0, 0.5, -range / 2)
	local tall = 7
	if SURVIVAL then -- v176: heads sit higher and further forward than the old box reached
		range += 2.5
		tall = 13
		cf = root.CFrame * CFrame.new(0, 3, -range / 2 + 0.5)
	end
	for target, hit in overlapTargets(cf, Vector3.new(width, tall, range), player) do
		if hit.Zone == "Vine" then
			if table.find(def.Effects or {}, "CutVines") then
				local vine = target :: any
				vine.Transparency = 1
				vine.CanCollide = false
				task.delay(60, function()
					vine.Transparency = 0
					vine.CanCollide = true
				end)
			end
		else
			-- v177: the wide box nearly always touches the head, so every axe hit counted as a head shot (x1.5).
			-- In the survival run an axe does the damage it says
			local zone = if SURVIVAL and def.Tool then "Body" else hit.Zone
			onHitTarget(player, weaponId, stats, target, zone, hit.Part.Position, root.Position)
		end
	end
end

local function cone(player: Player, weaponId: string, stats, origin: Vector3, dir: Vector3)
	local half = math.rad(stats.ConeAngle / 2)
	for _, target in DamageService.TargetsInRadius(origin, stats.Range) do
		local to = target:GetPivot().Position - origin
		if to.Magnitude > 0.1 and math.acos(math.clamp(to.Unit:Dot(dir), -1, 1)) <= half then
			local mult = if target:GetAttribute("Flyer") then stats.FlyerMultiplier else 1
			local dealt, killed, weak = DamageService.Apply(target, stats.Damage * mult * damageMult(player, weaponId, target), { Player = player, Weapon = weaponId, Kind = "Cone" })
			DamageService.Stun(target, stats.StunTime)
			DamageService.Scare(target, 6)
			if stats.TierV then
				target:SetAttribute("ResonantUntil", workspace:GetServerTimeNow() + 6)
			end
			confirm(player, target:GetPivot().Position, dealt, weak, killed)
		end
	end
	Net.Get("ItemFx"):FireAllClients("SonicCone", origin, { Direction = dir, Range = stats.Range, Angle = stats.ConeAngle })
end

-- Projectiles ------------------------------------------------------------------------------------------

-- v118: the harpoon line is a Beam, not a RopeConstraint. A physics rope between a player (whose
-- character the client simulates) and a heavy server-driven dino flung players across the map.
-- Now: small dinos are dragged in by the server (see the Heartbeat at the bottom), big ones just hold
-- the line, and pulling yourself to a wall runs on the client (character attribute "TetherAt").
local function breakTether(player: Player)
	local s = getSession(player)
	if player.Character then
		player.Character:SetAttribute("TetherAt", nil)
	end
	if s.Tether then
		s.Tether.Rope:Destroy()
		if s.Tether.A0 and s.Tether.A0.Parent then
			s.Tether.A0:Destroy()
		end
		if s.Tether.Anchor:IsA("BasePart") and s.Tether.Anchor.Name == "TetherAnchor" then
			s.Tether.Anchor:Destroy()
		elseif s.Tether.Anchor:IsA("Attachment") then
			s.Tether.Anchor:Destroy()
		end
		if s.Tether.Target then
			s.Tether.Target:SetAttribute("ReeledBy", nil)
		end
		s.Tether = nil
	end
end

local function makeTether(player: Player, position: Vector3, hitPart: BasePart?, target: Model?, stats)
	breakTether(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "TetherAttachment"
	a0.Parent = root
	local anchorInst: Instance
	local a1 = Instance.new("Attachment")
	if hitPart and target then
		a1.Parent = hitPart -- (parent first: WorldPosition on a loose attachment is taken as a local offset)
		a1.WorldPosition = position
		anchorInst = a1
	else
		local anchorPart = Instance.new("Part")
		anchorPart.Name = "TetherAnchor"
		anchorPart.Anchored = true
		anchorPart.CanCollide = false
		anchorPart.CanQuery = false
		anchorPart.CanTouch = false
		anchorPart.Transparency = 1
		anchorPart.Size = Vector3.new(0.5, 0.5, 0.5)
		anchorPart.CFrame = CFrame.new(position)
		anchorPart.Parent = workspace
		a1.Parent = anchorPart
		anchorInst = anchorPart
	end
	local rope = Instance.new("Beam")
	rope.Name = "HarpoonLine"
	rope.Attachment0 = a0
	rope.Attachment1 = a1
	rope.Color = ColorSequence.new(Color3.fromRGB(255, 140, 40))
	rope.Width0 = 0.15
	rope.Width1 = 0.15
	rope.Segments = 1
	rope.FaceCamera = true
	rope.LightInfluence = 0.6
	rope.Parent = root
	local s = getSession(player)
	s.Tether = { Rope = rope, A0 = a0, Anchor = anchorInst, Target = target, Until = os.clock() + 8, Reeling = false, Warned = false, WeaponId = s.ItemId }
	if not target then
		-- a wall / cliff: the client pulls itself there while [G] is held
		player.Character:SetAttribute("TetherAt", position)
	end
	if target then
		target:SetAttribute("ReeledBy", player.UserId)
		if stats.TierV then
			DamageService.Root(target, 4)
		end
	end
end

local function launch(player: Player, weaponId: string, stats, origin: Vector3, dir: Vector3, charge: number)
	local speed = stats.Speed or stats.ThrowSpeed or 150
	local gravity = stats.Gravity or 30
	local velocity = dir * speed
	local pos = origin
	local params = rayParams(player)
	local traveled = 0
	local maxRange = stats.Range * 1.5
	Net.Get("ProjectileFx"):FireAllClients(weaponId, origin, velocity, gravity, maxRange / speed, player)
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		local nextVel = velocity - Vector3.new(0, gravity * dt, 0)
		local step = (velocity + nextVel) * 0.5 * dt
		local result = workspace:Raycast(pos, step, params)
		local flyer, flyerPos = nil, nil
		if not (result and DamageService.TargetFromPart(result.Instance)) then
			flyer, flyerPos = flyerAssist(pos, if result then result.Position else pos + step)
		end
		velocity = nextVel
		traveled += step.Magnitude
		if result or flyer or traveled > maxRange then
			conn:Disconnect()
			local hitPos = if flyerPos then flyerPos elseif result then result.Position else pos + step
			local target, zone = nil, "Body"
			if flyer then
				target = flyer
			elseif result then
				target, zone = DamageService.TargetFromPart(result.Instance)
			end
			if weaponId == "ObsidianSpear" then
				if target then
					local throwStats = table.clone(stats)
					throwStats.Damage = stats.ThrowDamage
					onHitTarget(player, weaponId, throwStats, target, zone, hitPos, origin)
					if charge >= 0.6 and (target:GetAttribute("Size") or 5) <= SMALL_DINO then
						DamageService.Root(target, stats.PinTime)
					end
				end
				Net.Get("ItemFx"):FireAllClients("SpearStuck", hitPos, { Direction = velocity.Unit })
			elseif weaponId == "HarpoonGun" or Weapons.List[weaponId].Trick == "Tether" then
				if target then
					onHitTarget(player, weaponId, stats, target, zone, hitPos, origin)
				end
				if result then
					makeTether(player, hitPos, result.Instance :: BasePart, target, stats)
				end
			else
				if target then
					onHitTarget(player, weaponId, stats, target, zone, hitPos, origin)
				end
				if weaponId == "BolaLauncher" and stats.TierV then
					for _, other in DamageService.TargetsInRadius(hitPos, 6) do
						if other ~= target then
							DamageService.Root(other, stats.RootTime * 0.5)
						end
					end
				end
			end
			if result then
				onHitAnything(player, weaponId, stats, hitPos)
			elseif flyer and table.find(Weapons.List[weaponId].Effects or {}, "Blast") then
				onHitAnything(player, weaponId, stats, hitPos) -- v139: the Fracture Cannon bursts on flyers too
			end
			return
		end
		pos += step
	end)
end

-- Requests ----------------------------------------------------------------------------------------------

local function validOrigin(player: Player, origin: any, dir: any): boolean
	if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then
		return false
	end
	if dir.Magnitude < 0.9 or dir.Magnitude > 1.1 or origin ~= origin then
		return false
	end
	local head = headOf(player)
	return head ~= nil and (head.Position - origin).Magnitude < 14
end

local function onFire(player: Player, origin: any, dir: any, seed: any, charge: any)
	if not canAct(player) or not validOrigin(player, origin, dir) then
		return
	end
	local s = getSession(player)
	local weaponId = s.ItemId
	local info = Items.Get(weaponId)
	if not info or info.Kind ~= "Weapon" then
		return
	end
	local stats = statsOf(player, weaponId :: string)
	local def = info.Def
	local now = os.clock()
	local sinceLast = now - (s.LastFire[weaponId] or 0)
	local interval = if def.Mode == "Melee" then stats.SwingTime else 1 / stats.FireRate
	if now - (s.LastFire[weaponId] or 0) < interval * 0.85 then
		return
	end
	if def.Mode ~= "Melee" then
		if now < s.ReloadUntil then
			return
		end
		local ammo = s.Ammo[weaponId] or stats.Magazine
		if ammo <= 0 then
			return
		end
		s.Ammo[weaponId] = ammo - 1
	end
	s.LastFire[weaponId] = now
	s.ShotCount += 1
	dir = (dir :: Vector3).Unit
	seed = if type(seed) == "number" then seed else 0
	charge = if type(charge) == "number" then math.clamp(charge, 0, 1) else 0
	charge = WeaponPowers.ClampCharge(def, stats, charge, sinceLast)

	if def.Trick and def.Mode ~= "Melee" and WeaponPowers.Fire(player, weaponId :: string, def, stats, origin, dir, seed, charge) then
		-- the trick fired the whole shot
	elseif def.Mode == "Melee" then
		if weaponId == "ObsidianSpear" and s.SpearOut then
			return
		end
		swing(player, weaponId :: string, stats)
	elseif def.Mode == "Hitscan" then
		fireHitscan(player, weaponId :: string, stats, origin, dir, seed)
	elseif def.Mode == "Projectile" then
		launch(player, weaponId :: string, stats, origin, dir, charge)
	elseif def.Mode == "Cone" then
		cone(player, weaponId :: string, stats, origin, dir)
	end
	if def.Mode == "Melee" or def.Mode == "Cone" then
		-- no tracer, but other players should still hear the swing / blast
		for _, other in Players:GetPlayers() do
			if other ~= player then
				Net.Get("ShotFx"):FireClient(other, player, weaponId, origin, {})
			end
		end
	end
	WeaponService.Fired:Fire(player, weaponId, origin)
	if def.Mode ~= "Melee" then
		if s.Ammo[weaponId] <= 0 then
			WeaponService.Reload(player)
		end
	end
end

function WeaponService.Reload(player: Player)
	local s = getSession(player)
	local weaponId = s.ItemId
	local info = Items.Get(weaponId)
	if not info or info.Kind ~= "Weapon" or info.Def.Mode == "Melee" then
		return
	end
	local stats = statsOf(player, weaponId :: string)
	if (s.Ammo[weaponId] or 0) >= stats.Magazine or os.clock() < s.ReloadUntil then
		return
	end
	local token = os.clock() + stats.Reload
	s.ReloadUntil = token
	sendAmmo(player, weaponId :: string, stats.Reload)
	-- every client plays the reload animation from these (CombatController)
	local character = player.Character
	if character then
		character:SetAttribute("ReloadTime", stats.Reload)
		character:SetAttribute("ReloadAt", workspace:GetServerTimeNow())
	end
	task.delay(stats.Reload, function()
		if s.ItemId == weaponId and s.ReloadUntil == token then
			s.Ammo[weaponId] = stats.Magazine
			sendAmmo(player, weaponId :: string)
		end
	end)
end

local function onAlt(player: Player, action: any, origin: any, dir: any, charge: any)
	if not canAct(player) then
		return
	end
	local s = getSession(player)
	local weaponId = s.ItemId
	if action == "Throw" and weaponId == "ObsidianSpear" and not s.SpearOut then
		if not validOrigin(player, origin, dir) then
			return
		end
		s.SpearOut = true
		attachModel(player, weaponId)
		launch(player, weaponId, statsOf(player, weaponId), origin, (dir :: Vector3).Unit, if type(charge) == "number" then math.clamp(charge, 0, 1) else 0)
	elseif action == "Recall" and weaponId == "ObsidianSpear" and s.SpearOut then
		task.delay(0.6, function()
			s.SpearOut = false
			if s.ItemId == "ObsidianSpear" then
				attachModel(player, "ObsidianSpear")
			end
		end)
	elseif action == "ReelStart" and s.Tether then
		s.Tether.Reeling = true
	elseif action == "ReelStop" and s.Tether then
		s.Tether.Reeling = false
	elseif action == "Release" then
		breakTether(player)
	end
end

-- Amber upgrades ---------------------------------------------------------------------------------------------

function WeaponService.Upgrade(player: Player, weaponId: any): (boolean, string)
	local data = DataService.GetData(player)
	if not data or type(weaponId) ~= "string" or not data.Weapons[weaponId] then
		return false, "You don't own that weapon."
	end
	local current = data.Weapons[weaponId].Tier or 1
	local nextTier = current + 1
	if nextTier > 5 then
		return false, "Already at tier V."
	end
	local costs = { Amber = Weapons.Upgrades.AmberCost[nextTier], Credits = Weapons.Upgrades.CreditCost[nextTier] }
	if not DataService.SpendCosts(player, costs, "Upgrade:" .. weaponId) then
		return false, "Not enough Amber or Coins."
	end
	data.Weapons[weaponId].Tier = nextTier
	DataService.Replicate(player, "Weapons")
	local s = getSession(player)
	if s.ItemId == weaponId then
		sendAmmo(player, weaponId)
	end
	RewardService.Toast(player, `{Weapons.List[weaponId].Name} upgraded to tier {Weapons.Upgrades.Tiers[nextTier]}`, "Reward")
	return true, "ok"
end

function WeaponService.SetHotbar(player: Player, slots: any)
	local data = DataService.GetData(player)
	if not data or type(slots) ~= "table" then
		return
	end
	local clean = {}
	for i = 1, 5 do
		local id = slots[i]
		clean[i] = if type(id) == "string" and Items.Owns(data, id) then id else ""
	end
	data.Hotbar = clean
	Items.FillUtility(data) -- gadgets / consumables go to the utility bar
	DataService.Replicate(player, "Hotbar")
	DataService.Replicate(player, "UtilityBar")
	WeaponService.EquipSlot(player, getSession(player).Slot)
end

-- v108: the utility bar (heals, throwables, turrets, gadgets). Only utility items you own.
function WeaponService.SetUtilityBar(player: Player, slots: any)
	local data = DataService.GetData(player)
	if not data or type(slots) ~= "table" then
		return
	end
	local clean = {}
	for i = 1, Items.UtilitySize do
		local id = slots[i]
		clean[i] = if type(id) == "string" and Items.IsUtility(id) and Items.Owns(data, id) and not table.find(clean, id) then id else ""
	end
	data.UtilityBar = clean
	DataService.Replicate(player, "UtilityBar")
	WeaponService.EquipSlot(player, getSession(player).Slot)
end

-- Keeps both bars tidy after the player gains or uses up items (Items.FillUtility).
-- v110: a gun you just got (bought, crafted, fished up, boss drop) goes straight into an empty gun-bar
-- slot, so it's ready to use - no loadout editor needed. Full bar: a toast says how to swap it in.
local refreshQueued: { [Player]: boolean } = {}
local knownWeapons: { [Player]: { [string]: boolean } } = {}
game:GetService("Players").PlayerRemoving:Connect(function(player)
	knownWeapons[player] = nil
end)
-- v139: after a rebirth, guns bought again count as new (they go back on the gun bar by themselves)
function WeaponService.ForgetKnown(player: Player)
	knownWeapons[player] = nil
	local s = sessions[player]
	if s then
		table.clear(s.Ammo)
	end
end
function WeaponService.RefreshBars(player: Player)
	if refreshQueued[player] then
		return
	end
	refreshQueued[player] = true
	task.defer(function()
		refreshQueued[player] = nil
		local data = DataService.GetData(player)
		if not data then
			return
		end
		local before = Items.SlotItem(data, getSession(player).Slot)
		local addedGun = false
		local known = knownWeapons[player]
		if not known then
			known = {}
			for id in data.Weapons or {} do
				known[id] = true
			end
			knownWeapons[player] = known
		else
			for id in data.Weapons or {} do
				if not known[id] then
					known[id] = true
					data.Hotbar = data.Hotbar or {}
					if not table.find(data.Hotbar, id) then
						local slot = nil
						for i = 1, Items.BarSize do
							if (data.Hotbar[i] or "") == "" then
								slot = i
								break
							end
						end
						local name = Weapons.List[id] and Weapons.List[id].Name or id
						if slot then
							data.Hotbar[slot] = id
							addedGun = true
							if not require(Shared.Modules.Place).IsSurvival then -- (v171: a run shows the big prize card)
								RewardService.Toast(player, `{name} is on your gun bar! Press {slot} to use it.`, "Reward")
							end
						else
							RewardService.Toast(player, `Your gun bar is full! Put the {name} on it in your BAG.`, "Info")
						end
					end
				end
			end
		end
		local changedH, changedU = Items.FillUtility(data)
		changedH = changedH or addedGun
		if changedH then
			DataService.Replicate(player, "Hotbar")
		end
		if changedU then
			DataService.Replicate(player, "UtilityBar")
		end
		if (changedH or changedU) and Items.SlotItem(data, getSession(player).Slot) ~= before then
			WeaponService.EquipSlot(player, getSession(player).Slot)
		end
	end)
end

-- Init -----------------------------------------------------------------------------------------------------------

function WeaponService.Init()
	WeaponPowers.Bind({
		onHitTarget = onHitTarget,
		confirm = confirm,
		damageMult = damageMult,
		statsOf = statsOf,
		rayParams = rayParams,
		flyerAssist = flyerAssist,
	})
	Net.OnServerEvent("EquipSlot", 10, 10, WeaponService.EquipSlot)
	Net.OnServerEvent("Fire", 14, 14, onFire)
	Net.OnServerEvent("Reload", 3, 3, WeaponService.Reload)
	Net.OnServerEvent("WeaponAlt", 6, 6, onAlt)
	Net.OnServerEvent("SetHotbar", 2, 4, WeaponService.SetHotbar)
	DataService.ProfileLoaded:Connect(function(player)
		WeaponService.RefreshBars(player)
	end)
	DataService.Replicated:Connect(function(player, path)
		local top = string.match(path, "^[^%.]+")
		if top == "Consumables" or top == "Gadgets" or top == "Weapons" or top == "Fishing" then
			WeaponService.RefreshBars(player)
		end
		-- v114: a new pick / rod picked at the stand or hut: rebuild the held tool to match
		if top == "Mining" or top == "Fishing" then
			local held = getSession(player).ItemId
			local c = player.Character
			local cur = c and c:FindFirstChild("HeldItem")
			if (held == "Pickaxe" or held == "FishingRod") and cur and cur:GetAttribute("ModelId") ~= toolModelId(player, held) then
				attachModel(player, held)
			end
		end
	end)
	Net.OnServerEvent("UpgradeWeapon", 2, 3, function(player, weaponId)
		local ok, message = WeaponService.Upgrade(player, weaponId)
		if not ok then
			RewardService.Toast(player, message, "Warning")
		end
	end)

	local function onCharacter(player: Player)
		local s = getSession(player)
		s.SpearOut = false
		breakTether(player)
		task.wait(0.5)
		WeaponService.EquipSlot(player, s.Slot)
	end
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			onCharacter(player)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function()
			onCharacter(player)
		end)
	end
	DataService.ProfileLoaded:Connect(function(player)
		if player.Character then
			task.spawn(onCharacter, player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		breakTether(player)
		sessions[player] = nil
	end)

	-- Tether reeling / expiry
	RunService.Heartbeat:Connect(function(dt)
		for player, s in sessions do
			local t = s.Tether
			if t then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local target = t.Target
				local a1 = t.Rope.Attachment1
				local targetGone = target ~= nil
					and (not target.Parent or (target:GetAttribute("Health") or 1) <= 0 or target:GetAttribute("Captured") == true)
				if os.clock() > t.Until or not t.Rope.Parent or not root or not a1 or not a1.Parent or targetGone then
					breakTether(player)
				elseif (a1.WorldPosition - root.Position).Magnitude > 140 then
					breakTether(player) -- ran too far: the line snaps
				elseif t.Reeling then
					t.Until = math.max(t.Until, os.clock() + 1)
					if target then
						local troot = target.PrimaryPart or target:FindFirstChild("HumanoidRootPart") :: BasePart?
						local small = (target:GetAttribute("Size") or 5) <= SMALL_DINO
						local isPlayer = Players:GetPlayerFromCharacter(target) ~= nil
						if small and not isPlayer and not target:GetAttribute("Guardian") and troot then
							-- drag it in along the ground; it can't fight back while it's on the line
							local to = root.Position - troot.Position
							local flat = Vector3.new(to.X, 0, to.Z)
							local dist = flat.Magnitude
							if dist > 5 then
								local stats = statsOf(player, t.WeaponId or "SharkHarpoon")
								local stepLen = math.min(stats.ReelSpeed * 0.6 * dt, dist - 5)
								DamageService.Root(target, 0.3)
								target:PivotTo(target:GetPivot() + flat.Unit * stepLen)
								troot.AssemblyLinearVelocity = Vector3.zero
							else
								breakTether(player) -- reeled all the way in
							end
						elseif not t.Warned then
							t.Warned = true
							RewardService.Toast(player, "Too big to reel in!", "Warning")
						end
					end
				end
			end
		end
	end)
end

return WeaponService