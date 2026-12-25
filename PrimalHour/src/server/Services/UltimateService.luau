-- UltimateService: what each class Ultimate (F) does. ClassService validates charge and
-- fires UltimateUsed(player, nodeId, aim, node); the effect is picked by node.Effect.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local ClassService = require(Services.ClassService)
local DamageService = require(Services.DamageService)
local DinoService = require(Services.DinoService)
local DownedService = require(Services.DownedService)
local EffectsService = require(Services.EffectsService)
local ItemService = require(Services.ItemService)
local PetService = require(Services.PetService)
local RewardService = require(Services.RewardService)
local WeaponService = require(Services.WeaponService)

local UltimateService = {}

local history: { [Player]: { { T: number, Pos: CFrame, Health: number } } } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function squad(player: Player, radius: number): { Player }
	local origin = rootOf(player)
	local out = {}
	for _, p in Players:GetPlayers() do
		local r = rootOf(p)
		if r and origin and (r.Position - origin.Position).Magnitude <= radius then
			table.insert(out, p)
		end
	end
	return out
end

local function fx(kind: string, position: Vector3, data)
	Net.Get("ItemFx"):FireAllClients(kind, position, data or {})
end

local function groundAt(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain, workspace:FindFirstChild("World"), workspace:FindFirstChild("Landscape") }
	local hit = workspace:Raycast(pos + Vector3.new(0, 20, 0), Vector3.new(0, -80, 0), params)
	return if hit then hit.Position else pos
end

local effects: { [string]: (Player, any, Vector3) -> () } = {}

effects.WeakSight = function(player, p)
	player:SetAttribute("WeakBuff", p.Bonus)
	player:SetAttribute("WeakBuffUntil", now() + p.Duration)
	Net.Get("ItemFx"):FireClient(player, "WeakSight", Vector3.zero, { Duration = p.Duration })
end

effects.SecondWind = function(player, p)
	local c = player.Character
	if c then
		c:SetAttribute("SecondWindUntil", now() + p.Duration)
	end
end

effects.TeamHaste = function(player, p)
	for _, mate in squad(player, p.Radius) do
		Net.Get("ItemFx"):FireClient(mate, "Haste", Vector3.zero, { Duration = p.Duration, Speed = p.Speed })
		if p.Heal then
			local h = mate.Character and mate.Character:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 then
				h.Health = math.min(h.MaxHealth, h.Health + p.Heal)
			end
		end
	end
end

effects.HealZone = function(player, p, aim)
	local pos = groundAt(aim)
	fx("HealZone", pos, { Radius = p.Radius, Duration = p.Duration })
	task.spawn(function()
		local endT = os.clock() + p.Duration
		while os.clock() < endT do
			for _, mate in Players:GetPlayers() do
				local r = rootOf(mate)
				local h = mate.Character and mate.Character:FindFirstChildOfClass("Humanoid")
				if r and h and h.Health > 0 and (r.Position - pos).Magnitude < p.Radius then
					h.Health = math.min(h.MaxHealth, h.Health + p.Heal)
				end
			end
			task.wait(1)
		end
	end)
end

effects.MassRevive = function(player, p)
	for _, mate in squad(player, p.Radius) do
		if DownedService.IsDowned(mate) then
			DownedService.Revive(mate, player)
			local h = mate.Character and mate.Character:FindFirstChildOfClass("Humanoid")
			if h then
				h.Health = h.MaxHealth * 0.6
			end
		end
	end
	local r = rootOf(player)
	if r then
		fx("HealZone", r.Position, { Radius = p.Radius, Duration = 1 })
	end
end

effects.Stampede = function(player, p)
	local root = rootOf(player)
	if not root then
		return
	end
	local dir = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	dir = if dir.Magnitude > 0 then dir.Unit else Vector3.new(0, 0, -1)
	local herd = PetService.SpawnTemporary(player, p.Species or "Parasaurolophus", p.Count, 8, 0, "Stampede")
	local start = root.Position - dir * 15
	for i, m in herd do
		local offset = Vector3.new(-dir.Z, 0, dir.X) * (i - (p.Count + 1) / 2) * 7
		m:PivotTo(CFrame.lookAt(start + offset, start + offset + dir) + Vector3.new(0, m:GetAttribute("HipHeight") or 4, 0))
		local d = DinoService.Get(m)
		if d then
			d.Scripted = true -- the stampede drives itself; normal AI is skipped
			task.spawn(function()
				local hit = {}
				local endT = os.clock() + 6
				while m.Parent and os.clock() < endT do
					local goal = d.Root.Position + dir * 20
					d.Align.Position = Vector3.new(goal.X, d.Root.Position.Y, goal.Z)
					d.Align.MaxVelocity = 34
					d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
					for _, t in DamageService.TargetsInRadius(d.Root.Position, 8) do
						if not hit[t] then
							hit[t] = true
							DamageService.Apply(t, p.Damage, { Player = player, Kind = "Stampede" })
							DamageService.Knockback(t, d.Root.Position, 50)
							DamageService.Stagger(t, 1.5)
						end
					end
					task.wait(0.2)
				end
				if m.Parent then
					DinoService.Despawn(m)
				end
			end)
		end
	end
	EffectsService.ShakeAt(root.Position, 0.5, 80)
end

effects.SedationBurst = function(player, p, aim)
	local pos = groundAt(aim)
	for _, t in DamageService.TargetsInRadius(pos, p.Radius) do
		if p.Sleep then -- (v179 survival: they simply fall asleep; a boss only gets slow, the Stalker doesn't care)
			if t:GetAttribute("Boss") then
				DamageService.Slow(t, 0.5, p.Sleep)
			elseif t:GetAttribute("Species") ~= "Stalker" then
				t:SetAttribute("SleepingUntil", now() + p.Sleep)
			end
		else
			DamageService.Sedate(t, p.Amount, player)
		end
	end
	fx("SleepMist", pos, { Radius = p.Radius })
end

effects.SummonPack = function(player, p)
	PetService.SpawnTemporary(player, p.Species, p.Count, p.Duration, p.Damage or 14 + (player:GetAttribute("ClassLevel") or 1), "Pack")
end

effects.Lockdown = function(player, p, aim)
	local center = groundAt(aim)
	local posts = {}
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local pos = center + Vector3.new(math.cos(a) * p.Radius, 0, math.sin(a) * p.Radius)
		local post = Instance.new("Part")
		post.Anchored = true
		post.Size = Vector3.new(1, 7, 1)
		post.CFrame = CFrame.new(groundAt(pos) + Vector3.new(0, 3.5, 0))
		post.Material = Enum.Material.Neon
		post.Color = Color3.fromRGB(110, 220, 255)
		post.Parent = workspace
		table.insert(posts, post)
	end
	for _, t in DamageService.TargetsInRadius(center, p.Radius) do
		DamageService.Root(t, p.Duration)
		DamageService.Apply(t, p.Damage, { Player = player, Kind = "Shock" })
	end
	task.delay(p.Duration, function()
		for _, post in posts do
			post:Destroy()
		end
	end)
end

effects.TurretDrop = function(player, p, aim)
	for i = 1, p.Count do
		local offset = Vector3.new((i - 1.5) * 6, 0, 0)
		ItemService.PlaceFree(player, "AutoTurret", groundAt(aim + offset), { Duration = p.Duration, FireRate = p.FireRate or 8, Overclock = p.Overclock or 1.5 })
	end
end

effects.Barrier = function(player, p)
	local root = rootOf(player)
	if not root then
		return
	end
	local cf = root.CFrame * CFrame.new(0, 0, -12)
	local wall = Instance.new("Part")
	wall.Anchored = true
	wall.CanCollide = false
	wall.Size = Vector3.new(p.Width, 10, 1)
	wall.CFrame = CFrame.new(groundAt(cf.Position) + Vector3.new(0, 5, 0)) * root.CFrame.Rotation
	wall.Material = Enum.Material.ForceField
	wall.Color = Color3.fromRGB(110, 220, 255)
	wall.Transparency = 0.3
	wall.Parent = workspace
	task.spawn(function()
		local endT = os.clock() + p.Duration
		while os.clock() < endT do
			for _, t in DamageService.TargetsInRadius(wall.Position, p.Width / 2 + 4) do
				local localPos = wall.CFrame:PointToObjectSpace(t:GetPivot().Position)
				if math.abs(localPos.Z) < 6 and math.abs(localPos.X) < p.Width / 2 then
					DamageService.Knockback(t, wall.Position, 30)
					DamageService.Scare(t, 2)
					DamageService.Root(t, 0.6)
				end
			end
			task.wait(0.3)
		end
		wall:Destroy()
	end)
end

effects.Wallhack = function(player, p)
	Net.Get("ItemFx"):FireClient(player, "Wallhack", Vector3.zero, { Duration = p.Duration, Radius = p.Radius })
end

effects.Vanish = function(player, p)
	local c = player.Character
	if c then
		c:SetAttribute("VanishUntil", now() + p.Duration)
	end
	for _, d in DinoService.All() do
		if d.Target == player then
			d.Target = nil
		end
	end
	WeaponService.EmpowerNextShot(player, 2, p.Duration)
	Net.Get("ItemFx"):FireClient(player, "Vanish", Vector3.zero, { Duration = p.Duration })
end

effects.SnareField = function(player, p, aim)
	for i = 1, p.Count do
		local a = i / p.Count * math.pi * 2
		ItemService.PlaceFree(player, "TripwireSnare", groundAt(aim + Vector3.new(math.cos(a) * p.Radius, 0, math.sin(a) * p.Radius)))
	end
end

effects.Bombard = function(player, p, aim)
	task.spawn(function()
		for _ = 1, p.Count do
			local pos = groundAt(aim + Vector3.new(math.random(-12, 12), 0, math.random(-12, 12)))
			fx("Burst", pos, { Radius = p.Radius })
			EffectsService.ShakeAt(pos, 0.35, 60)
			for _, t in DamageService.TargetsInRadius(pos, p.Radius) do
				DamageService.Apply(t, p.Damage, { Player = player, Kind = "Explosion" })
				DamageService.AddDot(t, "Burn", 10, 3, player)
			end
			DamageService.Patch(pos, 5, 4, { Dps = 15, Player = player })
			task.wait(0.35)
		end
	end)
end

effects.Inferno = function(player, p)
	local root = rootOf(player)
	if not root then
		return
	end
	fx("Inferno", root.Position, { Radius = p.Radius, Duration = p.Duration, Player = player })
	task.spawn(function()
		local endT = os.clock() + p.Duration
		while os.clock() < endT do
			local r = rootOf(player)
			if r then
				for _, t in DamageService.TargetsInRadius(r.Position, p.Radius) do
					DamageService.Apply(t, p.Dps * 0.5, { Player = player, Kind = "Burn" })
					DamageService.Scare(t, 1)
				end
			end
			task.wait(0.5)
		end
	end)
end

effects.AshCloud = function(player, p, aim)
	local pos = groundAt(aim)
	local cloud = Instance.new("Part")
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.Transparency = 1
	cloud.Size = Vector3.one
	cloud.Position = pos
	cloud:SetAttribute("Radius", p.Radius)
	CollectionService:AddTag(cloud, "SmokeCloud")
	cloud.Parent = workspace
	-- the look (smouldering ash smoke + drifting embers) is drawn by every client
	fx("AshCloud", pos, { Radius = p.Radius, Duration = p.Duration })
	task.spawn(function()
		local endT = os.clock() + p.Duration
		while os.clock() < endT do
			for _, t in DamageService.TargetsInRadius(pos, p.Radius) do
				DamageService.Apply(t, p.Dps * 0.5, { Player = player, Kind = "Burn" })
			end
			task.wait(0.5)
		end
		cloud:Destroy()
	end)
end

effects.TrophyShot = function(player, p)
	WeaponService.EmpowerNextShot(player, p.Multiplier, p.Duration)
	player:SetAttribute("WeakBuff", 1)
	player:SetAttribute("WeakBuffUntil", now() + p.Duration)
	RewardService.Toast(player, "TROPHY SHOT LOADED", "Reward")
end

effects.MarkPrey = function(player, p, aim)
	local best, bestSize = nil, 0
	for _, t in DamageService.TargetsInRadius(aim, 60) do
		local s = t:GetAttribute("Size") or 0
		if s > bestSize then
			best, bestSize = t, s
		end
	end
	if best then
		best:SetAttribute("MarkedUntil", now() + p.Duration)
		best:SetAttribute("MarkBonus", p.Bonus)
		CollectionService:AddTag(best, "PingedDino")
		task.delay(p.Duration, function()
			CollectionService:RemoveTag(best, "PingedDino")
		end)
		RewardService.Toast(player, `MARKED: {best:GetAttribute("DisplayName") or best.Name}`, "Reward")
	end
end

effects.Fortitude = function(player, p)
	local c = player.Character
	if c then
		c:SetAttribute("FortitudeUntil", now() + p.Duration)
		c:SetAttribute("FortitudeAmount", p.Reduction)
	end
end

effects.Rewind = function(player, p)
	local t = now() - p.Seconds
	for _, mate in squad(player, p.Radius) do
		local h = history[mate]
		local character = mate.Character
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if h and hum and #h > 0 then
			local snap = h[1]
			for _, s in h do
				if s.T <= t then
					snap = s
				end
			end
			if DownedService.IsDowned(mate) then
				DownedService.Revive(mate, player)
			end
			mate:SetAttribute("MoveGraceUntil", workspace:GetServerTimeNow() + 3)
			character:PivotTo(snap.Pos)
			hum.Health = math.max(hum.Health, snap.Health)
			fx("Rewind", snap.Pos.Position, {})
		end
	end
end

effects.TimeStop = function(player, p)
	local root = rootOf(player)
	if not root then
		return
	end
	for _, t in DamageService.TargetsInRadius(root.Position, p.Radius) do
		DamageService.Slow(t, p.Factor, p.Duration)
	end
	fx("SlowBubble", root.Position, { Radius = p.Radius, Time = p.Duration })
end

effects.TimeHaste = function(player, p)
	Net.Get("ItemFx"):FireClient(player, "Haste", Vector3.zero, { Duration = p.Duration, Speed = p.Speed })
	player:SetAttribute("DamageBuff", p.Damage)
	player:SetAttribute("DamageBuffUntil", now() + p.Duration)
end

effects.AlphaRoar = function(player, p)
	if PetService.AlphaRoar(player, p.Duration, p.Scale, p.Damage) then
		local r = rootOf(player)
		if r then
			EffectsService.ShakeAt(r.Position, 0.7, 90)
		end
	end
end

effects.FeralLink = function(player, p)
	local c = player.Character
	if c then
		c:SetAttribute("FeralLinkUntil", now() + p.Duration)
	end
	player:SetAttribute("DamageBuff", p.Damage)
	player:SetAttribute("DamageBuffUntil", now() + p.Duration)
end

function UltimateService.Init()
	ClassService.UltimateUsed:Connect(function(player, _, aim, node)
		local fn = effects[node.Effect]
		if fn then
			-- everyone nearby hears it; the caster also gets the big banner (UltimateController)
			local r = rootOf(player)
			if r then
				Net.Get("ItemFx"):FireAllClients("UltUsed", r.Position, { Player = player, Effect = node.Effect, Name = node.Name })
			end
			local ok, err = pcall(fn, player, node.Params, aim)
			if not ok then
				warn("[UltimateService]", node.Effect, err)
			end
			Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} used {node.Name}`, Color = Color3.fromRGB(255, 180, 60) })
		end
	end)
	-- position/health history for Rewind
	task.spawn(function()
		while true do
			task.wait(0.5)
			local t = now()
			for _, p in Players:GetPlayers() do
				local r = rootOf(p)
				local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if r and h then
					history[p] = history[p] or {}
					table.insert(history[p], { T = t, Pos = r.CFrame, Health = h.Health })
					while #history[p] > 14 do
						table.remove(history[p], 1)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		history[p] = nil
	end)
end

return UltimateService
