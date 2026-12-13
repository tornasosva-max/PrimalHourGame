-- DamageService: everything that can be hurt is a Model tagged "Damageable" with
-- attributes Health / MaxHealth (dinos, debug targets, Dino-Mode players later).
-- Parts may carry attribute Zone = Head | Belly | Crest | Tail | Body for weak points.
--
-- Status effects are attributes the dino AI reads (Phase 5):
--   StunnedUntil, RootedUntil, SlowUntil + SlowFactor, SleepingUntil (+ Sedation 0..100),
--   EncasedUntil, StaggerUntil, ScaredUntil   (all server time, os.clock-free: workspace:GetServerTimeNow())
-- Damage over time (Burn, Bleed) and patches tick here.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Weapons = require(Shared.Config.Weapons)
local Signal = require(Shared.Modules.Signal)
local Net = require(Shared.Modules.Net)

local DamageService = {}
DamageService.Damaged = Signal.new() -- (target, amount, info)
DamageService.Killed = Signal.new() -- (target, killerPlayer?, info)
DamageService.Slept = Signal.new() -- (target, player)  -- fully sedated

export type HitInfo = {
	Player: Player?,
	Weapon: string?,
	Zone: string?,
	Kind: string?, -- "Bullet" | "Melee" | "Burn" | "Bleed" | "Explosion" | ...
	WeakMultiplier: number?, -- override Weapons.WeakPoints multiplier (Big Game Express)
	Pet: Model?, -- the allied dino that landed the hit (Kind = "Pet"), for nursery pet XP
}

-- Per-target damage share for Apex payouts: shares[target][player] = damage
local shares: { [Model]: { [Player]: number } } = {}
local dots: { [Model]: { { Kind: string, Dps: number, Until: number, Player: Player? } } } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Find the Damageable model a part belongs to.
function DamageService.TargetFromPart(part: Instance?): (Model?, string)
	local node = part
	local zone = "Body"
	if part and part:GetAttribute("Zone") then
		zone = part:GetAttribute("Zone")
	end
	while node and node ~= workspace do
		if node:IsA("Model") and CollectionService:HasTag(node, "Damageable") then
			return node, zone
		end
		node = node.Parent
	end
	return nil, zone
end

function DamageService.IsAlive(target: Model): boolean
	return target.Parent ~= nil and (target:GetAttribute("Health") or 0) > 0
end

-- Apply damage. Returns (dealt, killed, weak).
function DamageService.Apply(target: Model, amount: number, info: HitInfo): (number, boolean, boolean)
	if not DamageService.IsAlive(target) or amount <= 0 then
		return 0, false, false
	end
	-- v118: briefly untouchable (an Elder's entrance cutscene is playing for them)
	if (target:GetAttribute("SafeUntil") or 0) > workspace:GetServerTimeNow() then
		return 0, false, false
	end
	-- Guardian (Good side) dino players are friends of the Rangers: player weapons don't hurt them
	if info.Player and (target:GetAttribute("IsDino") or target:GetAttribute("Minion")) and target:GetAttribute("DinoSide") == "Good" then
		return 0, false, false
	end
	-- Dino players take less damage with Durability points (and while their Shell is up)
	local resist = target:GetAttribute("DinoResist")
	if resist then
		amount *= 1 - math.clamp(resist, 0, 0.8)
	end
	local zone = info.Zone or "Body"
	local mult = Weapons.WeakPoints[zone] or 1
	if info.WeakMultiplier and mult > 1 then
		mult = info.WeakMultiplier
	end
	local weak = mult > 1
	-- Resonance (Sonic Tier V) and encased targets take bonus damage
	if (target:GetAttribute("ResonantUntil") or 0) > now() then
		mult *= 1.2
	end
	-- v132: a creature that crashed out of a missed charge is dizzy - hit it while it's seeing stars
	if (target:GetAttribute("DizzyUntil") or 0) > now() then
		mult *= 1.25
	end
	-- v143: frozen solid (Ice Age weapons) - the ice cracks open for +30%
	if (target:GetAttribute("FrozenUntil") or 0) > now() then
		mult *= 1.3
	end
	local dealt = amount * mult
	local health = target:GetAttribute("Health") or 0
	local newHealth = math.max(0, health - dealt)
	target:SetAttribute("Health", newHealth)
	if info.Player then
		shares[target] = shares[target] or {}
		shares[target][info.Player] = (shares[target][info.Player] or 0) + math.min(dealt, health)
		target:SetAttribute("LastAttacker", info.Player.UserId)
		target:SetAttribute("AlertedAt", now())
		target:SetAttribute("HurtAt", now())
	end
	if weak then
		target:SetAttribute("LastHitWeak", true)
	else
		target:SetAttribute("LastHitWeak", false)
	end
	-- Waking up: any real damage halves remaining sleep
	if (target:GetAttribute("SleepingUntil") or 0) > now() and info.Kind ~= "Sedate" then
		target:SetAttribute("SleepingUntil", now() + ((target:GetAttribute("SleepingUntil") - now()) * 0.5))
	end
	DamageService.Damaged:Fire(target, dealt, info)
	local killed = newHealth <= 0
	if killed then
		DamageService.Killed:Fire(target, info.Player, info)
	end
	return dealt, killed, weak
end

-- Damage share table for a target (cleared when the target is destroyed).
function DamageService.GetShares(target: Model): { [Player]: number }
	return shares[target] or {}
end

-- Status effects ---------------------------------------------------------------------------

local function extend(target: Model, attr: string, seconds: number)
	local untilTime = math.max(target:GetAttribute(attr) or 0, now() + seconds)
	target:SetAttribute(attr, untilTime)
end

function DamageService.Stun(target: Model, seconds: number)
	extend(target, "StunnedUntil", seconds)
end

function DamageService.Root(target: Model, seconds: number)
	extend(target, "RootedUntil", seconds)
end

function DamageService.Stagger(target: Model, seconds: number)
	extend(target, "StaggerUntil", seconds)
end

function DamageService.Scare(target: Model, seconds: number)
	extend(target, "ScaredUntil", seconds)
end

function DamageService.Slow(target: Model, factor: number, seconds: number)
	target:SetAttribute("SlowFactor", math.min(target:GetAttribute("SlowFactor") or 1, factor))
	extend(target, "SlowUntil", seconds)
	task.delay(seconds + 0.05, function()
		if (target:GetAttribute("SlowUntil") or 0) <= now() then
			target:SetAttribute("SlowFactor", 1)
		end
	end)
end

function DamageService.AddDot(target: Model, kind: string, dps: number, seconds: number, player: Player?)
	dots[target] = dots[target] or {}
	table.insert(dots[target], { Kind = kind, Dps = dps, Until = now() + seconds, Player = player })
	target:SetAttribute(kind .. "ing", true) -- "Burning" / "Bleeding" for visuals
end

-- Sedation: returns true if the target fell asleep from this dart.
function DamageService.Sedate(target: Model, amount: number, player: Player?, deepSleep: boolean?): boolean
	if (target:GetAttribute("SleepingUntil") or 0) > now() then
		return false
	end
	local resist = target:GetAttribute("SedationResist") or 1 -- big dinos resist more
	local sedation = math.min(100, (target:GetAttribute("Sedation") or 0) + amount / resist)
	target:SetAttribute("Sedation", sedation)
	target:SetAttribute("SedationAt", now())
	if sedation >= 100 then
		local duration = 25 * (if deepSleep then 1.5 else 1)
		target:SetAttribute("SleepingUntil", now() + duration)
		target:SetAttribute("Sedation", 0)
		DamageService.Slept:Fire(target, player)
		return true
	end
	return false
end

-- Encase in amber, then shatter for burst damage.
function DamageService.Encase(target: Model, seconds: number, shatterDamage: number, info: HitInfo)
	extend(target, "EncasedUntil", seconds)
	local cf, size = target:GetBoundingBox()
	local shell = Instance.new("Part")
	shell.Name = "AmberShell"
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.Size = size * 1.15
	shell.CFrame = cf
	shell.Color = Color3.fromRGB(255, 150, 30)
	shell.Material = Enum.Material.Glass
	shell.Transparency = 0.35
	shell.Parent = workspace
	task.delay(seconds, function()
		shell.Material = Enum.Material.Neon
		task.wait(0.1)
		-- amber bursts into glittering shards (CombatFx "Encased")
		Net.Get("ItemFx"):FireAllClients("Encased", shell.Position, { Size = math.max(size.X, size.Y, size.Z) })
		shell:Destroy()
		if target.Parent then
			DamageService.Apply(target, shatterDamage, { Player = info.Player, Weapon = info.Weapon, Kind = "Shatter" })
		end
	end)
end

-- Knockback: push the target's root away from a point.
function DamageService.Knockback(target: Model, from: Vector3, force: number)
	local root = target.PrimaryPart
	if root and not root.Anchored then
		local dir = (root.Position - from) * Vector3.new(1, 0, 1)
		if dir.Magnitude > 0.01 then
			root.AssemblyLinearVelocity += dir.Unit * force + Vector3.new(0, force * 0.3, 0)
		end
	end
	target:SetAttribute("KnockbackAt", now())
end

-- v143 Chill (Ice Age weapons): frost builds up on a dino (attribute Chill 0..100) and slows it more and
-- more. At 100 it FREEZES solid (rooted + stunned, +30% damage taken) and the frost resets. Frost melts
-- away 18/s once nothing has chilled it for 1.5 s. Bosses fill up at half speed and thaw twice as fast.
local chilled: { [Model]: boolean } = {}
DamageService.Frozen = Signal.new() -- (target, player)

function DamageService.Freeze(target: Model, seconds: number, player: Player?)
	if not DamageService.IsAlive(target) then
		return
	end
	local boss = target:GetAttribute("Boss") ~= nil
	local secs = if boss then seconds * 0.5 else seconds
	extend(target, "FrozenUntil", secs)
	extend(target, "RootedUntil", secs)
	extend(target, "StunnedUntil", secs)
	target:SetAttribute("Chill", 0)
	local _, size = target:GetBoundingBox()
	Net.Get("ItemFx"):FireAllClients("Frozen", target:GetPivot().Position, { Model = target, Time = secs, Size = math.max(size.X, size.Y, size.Z) })
	DamageService.Frozen:Fire(target, player)
end

function DamageService.Chill(target: Model, amount: number, player: Player?)
	if not DamageService.IsAlive(target) or amount <= 0 then
		return
	end
	if (target:GetAttribute("FrozenUntil") or 0) > now() then
		return
	end
	local boss = target:GetAttribute("Boss") ~= nil
	local c = (target:GetAttribute("Chill") or 0) + amount * (if boss then 0.5 else 1)
	target:SetAttribute("ChillAt", now())
	chilled[target] = true
	if c >= 100 then
		DamageService.Freeze(target, 2, player)
		return
	end
	target:SetAttribute("Chill", c)
	DamageService.Slow(target, 1 - c / 260, 1.6)
end

-- Area helper: all living targets within radius of a point.
function DamageService.TargetsInRadius(position: Vector3, radius: number): { Model }
	local out = {}
	for _, target in CollectionService:GetTagged("Damageable") do
		if target:IsA("Model") and DamageService.IsAlive(target) then
			local pivot = target:GetPivot().Position
			if (pivot - position).Magnitude <= radius + (target:GetAttribute("Size") or 4) * 0.5 then
				table.insert(out, target)
			end
		end
	end
	return out
end

-- Ground patches (magma, tar) -----------------------------------------------------------------

function DamageService.Patch(position: Vector3, radius: number, seconds: number, opts: { Dps: number?, Slow: number?, Player: Player?, Color: Color3? })
	-- The look (licking flames + glowing scorch, or a glossy tar puddle) is drawn by every client
	-- (CombatFx "Patch"); the server only ticks the damage.
	Net.Get("ItemFx"):FireAllClients("Patch", position, {
		Radius = radius,
		Duration = seconds,
		Tar = opts.Slow ~= nil and opts.Dps == nil,
		Color = opts.Color,
	})
	local endTime = now() + seconds
	task.spawn(function()
		while now() < endTime do
			for _, target in DamageService.TargetsInRadius(position, radius) do
				if opts.Dps then
					DamageService.Apply(target, opts.Dps * 0.5, { Player = opts.Player, Kind = "Burn" })
				end
				if opts.Slow then
					DamageService.Slow(target, opts.Slow, 0.6)
				end
			end
			task.wait(0.5)
		end
	end)
end

function DamageService.Init()
	-- DoT ticking
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.5 then
			return
		end
		local step = acc
		acc = 0
		local t = now()
		for target, list in dots do
			if not target.Parent or not DamageService.IsAlive(target) then
				dots[target] = nil
				continue
			end
			local active = {}
			for i = #list, 1, -1 do
				local d = list[i]
				if d.Until <= t then
					table.remove(list, i)
				else
					active[d.Kind] = true
					DamageService.Apply(target, d.Dps * step, { Player = d.Player, Kind = d.Kind })
				end
			end
			target:SetAttribute("Burning", active.Burn == true)
			target:SetAttribute("Bleeding", active.Bleed == true)
			if active.Poison or target:GetAttribute("Poisoning") then
				target:SetAttribute("Poisoning", active.Poison == true)
			end
			if #list == 0 then
				dots[target] = nil
			end
		end
		-- v143 frost melts
		for target in chilled do
			local c = target:GetAttribute("Chill") or 0
			if not target.Parent or c <= 0 then
				chilled[target] = nil
				if target.Parent then
					target:SetAttribute("Chill", nil)
				end
			elseif t - (target:GetAttribute("ChillAt") or 0) > 1.5 then
				local melt = 18 * step * (if target:GetAttribute("Boss") then 2 else 1)
				target:SetAttribute("Chill", math.max(0, c - melt))
			end
		end
	end)

	CollectionService:GetInstanceRemovedSignal("Damageable"):Connect(function(target)
		task.delay(5, function()
			if not target.Parent then
				shares[target] = nil
				dots[target] = nil
			end
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, s in shares do
			s[player] = nil
		end
	end)
end

return DamageService
