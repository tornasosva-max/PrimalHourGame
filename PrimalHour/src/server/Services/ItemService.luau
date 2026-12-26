-- ItemService: gadgets and consumables used from the quick bar.
-- Movement gadgets (Grapple Hook) and Night Vision run on the client (they only affect
-- the player's own character/camera); everything that touches the world runs here.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Consumables = require(Shared.Config.Consumables)
local Items = require(Shared.Modules.Items)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DamageService = require(Services.DamageService)
local RewardService = require(Services.RewardService)
local WeaponService = require(Services.WeaponService)

local ItemService = {}
ItemService.Scanned = Signal.new() -- (player, { Model }) -- Dino Journal (Phase 5)
ItemService.Used = Signal.new() -- (player, itemId)

local cooldowns: { [Player]: { [string]: number } } = {}
local busy: { [Player]: boolean } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function onCooldown(player: Player, id: string, seconds: number?): boolean
	cooldowns[player] = cooldowns[player] or {}
	local t = cooldowns[player][id] or 0
	if os.clock() < t then
		return true
	end
	if seconds then
		cooldowns[player][id] = os.clock() + seconds
	end
	return false
end

local function groundAt(position: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain, workspace:FindFirstChild("World"), workspace:FindFirstChild("Landscape") }
	local hit = workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -60, 0), params)
	return if hit then hit.Position else position
end

local function placePart(name: string, position: Vector3, size: Vector3, color: Color3, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CFrame = CFrame.new(position + Vector3.new(0, size.Y / 2, 0))
	p.Parent = workspace
	return p
end

-- v181: the same, but with a real model on it (tools/props). The part itself is only where it is
local function placeProp(player: Player, name: string, position: Vector3, model: string): BasePart
	local p = placePart(name, position, Vector3.new(1, 1, 1), Color3.new(1, 1, 1))
	p.Transparency, p.CastShadow, p.CanQuery = 1, false, false
	local PropModel = require(Shared.Modules.PropModel)
	local m = PropModel.Build(model)
	local root = rootOf(player)
	local look = if root then (position - root.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	m:PivotTo(if look.Magnitude > 0.1 then CFrame.lookAt(position, position + look) else CFrame.new(position))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery = false, false
		end
	end
	m.Parent = p
	return p
end

-- Gadgets ----------------------------------------------------------------------------------------

local gadgetHandlers: { [string]: (Player, any, Vector3) -> boolean } = {}

gadgetHandlers.MotionScanner = function(player, def)
	local root = rootOf(player)
	if not root then
		return false
	end
	local radius = def.Radius * (1 + (player:GetAttribute("PerkScanRadius") or 0))
	local found = DamageService.TargetsInRadius(root.Position, radius)
	for _, target in found do
		CollectionService:AddTag(target, "PingedDino")
		task.delay(def.PingTime, function()
			CollectionService:RemoveTag(target, "PingedDino")
		end)
	end
	Net.Get("ItemFx"):FireAllClients("ScanPulse", root.Position, { Radius = radius })
	ItemService.Scanned:Fire(player, found)
	RewardService.Toast(player, `SCAN: {#found} contact(s) within {math.floor(radius)} studs`, "Info")
	return true
end

gadgetHandlers.DinoCall = function(player, def, aim)
	local lure = placeProp(player, "DinoLure", groundAt(aim), "DinoLure")
	lure:SetAttribute("Radius", def.Radius)
	lure:SetAttribute("Until", now() + def.Duration)
	lure:SetAttribute("Owner", player.UserId)
	CollectionService:AddTag(lure, "Lure")
	Net.Get("ItemFx"):FireAllClients("Call", lure.Position, {})
	task.delay(def.Duration, function()
		lure:Destroy()
	end)
	return true
end

gadgetHandlers.ScentMask = function(player, def)
	local character = player.Character
	if not character then
		return false
	end
	character:SetAttribute("ScentMaskUntil", now() + def.Duration)
	RewardService.Toast(player, `Scent masked for {def.Duration} s`, "Info")
	return true
end

-- Consumables ---------------------------------------------------------------------------------------

local consumableHandlers: { [string]: (Player, any, Vector3) -> boolean } = {}

-- Character "Action" drives the client animations (PlayerPoseController) and puts the weapon
-- away while it runs (CombatController). ActionAt = server time it started.
local function setAction(character: Model?, action: string?, itemId: string?)
	if not character then
		return
	end
	character:SetAttribute("Action", action)
	character:SetAttribute("ActionItem", itemId)
	character:SetAttribute("ActionAt", if action then now() else nil)
end

local function clearAction(character: Model?, action: string)
	if character and character:GetAttribute("Action") == action then
		setAction(character, nil)
	end
end

local function stillOk(character: Model?): boolean
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	return character ~= nil and character.Parent ~= nil and hum ~= nil and hum.Health > 0 and not character:GetAttribute("Downed")
end

-- Heals play a full animation (bandage wrap / syringe jab); the HP lands when it finishes.
local function heal(player: Player, def, _aim, itemId: string?): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health >= humanoid.MaxHealth or character:GetAttribute("Downed") then
		return false
	end
	busy[player] = true
	setAction(character, "Healing", itemId)
	task.wait(def.UseTime)
	busy[player] = nil
	clearAction(character, "Healing")
	if stillOk(character) and player.Character == character then
		local amount = def.Heal * (1 + (player:GetAttribute("PerkConsumableHeal") or 0))
		local before = humanoid.Health
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + amount)
		local root = rootOf(player)
		if root then
			Net.Get("ItemFx"):FireAllClients("Healed", root.Position, { Amount = math.floor(humanoid.Health - before + 0.5), Character = character })
		end
		return true
	end
	return false
end
consumableHandlers.Bandage = heal
consumableHandlers.MedSyringe = heal

consumableHandlers.Adrenaline = function(player, def)
	Net.Get("ItemFx"):FireClient(player, "Adrenaline", Vector3.zero, { Duration = def.Duration, Multiplier = def.SprintMultiplier })
	return true
end

local function bait(kind: string)
	return function(player, def, aim)
		local p = placeProp(player, kind, groundAt(aim), kind)
		p:SetAttribute("Radius", def.Radius)
		p:SetAttribute("Until", now() + def.Duration)
		p:SetAttribute("Attracts", def.Attracts)
		p:SetAttribute("Calms", def.Calms)
		CollectionService:AddTag(p, "Bait")
		task.delay(def.Duration, function()
			p:Destroy()
		end)
		return true
	end
end
consumableHandlers.MeatBait = bait("MeatBait")
consumableHandlers.FernBundle = bait("FernBundle")

consumableHandlers.SmokeBomb = function(_, def, aim)
	local p = placePart("SmokeCloud", groundAt(aim), Vector3.new(1, 1, 1), Color3.new(0.5, 0.5, 0.5))
	p.Transparency = 1
	p:SetAttribute("Radius", def.Radius)
	CollectionService:AddTag(p, "SmokeCloud")
	-- the billowing cloud itself is drawn by every client (CombatFx "Smoke")
	Net.Get("ItemFx"):FireAllClients("Smoke", p.Position, { Radius = def.Radius, Duration = def.Duration })
	task.delay(def.Duration, function()
		p:Destroy()
	end)
	return true
end

consumableHandlers.Flashbang = function(player, def, aim)
	local pos = groundAt(aim)
	for _, target in DamageService.TargetsInRadius(pos, def.Radius) do
		DamageService.Stun(target, def.StunTime)
		DamageService.Scare(target, 4)
	end
	Net.Get("ItemFx"):FireAllClients("Flash", pos, { Radius = def.Radius })
	return true
end

consumableHandlers.TarGrenade = function(player, def, aim)
	local at = groundAt(aim)
	DamageService.Patch(at, def.Radius, def.Duration, { Slow = def.Slow, Player = player, Color = Color3.fromRGB(20, 16, 16) })
	Net.Get("ItemFx"):FireAllClients("TarSplat", at, { Radius = def.Radius, Duration = def.Duration })
	return true
end

consumableHandlers.TripwireSnare = function(player, def, aim)
	local pos = groundAt(aim)
	local p = placeProp(player, "Snare", pos, "Snare")
	CollectionService:AddTag(p, "RunBuilt")
	task.spawn(function()
		local expires = os.clock() + 300
		while p.Parent and os.clock() < expires do
			local victims = DamageService.TargetsInRadius(pos, 3)
			if #victims > 0 then
				for _, t in victims do
					DamageService.Root(t, def.RootTime)
				end
				Net.Get("ItemFx"):FireAllClients("SnareTrip", pos, {})
				break
			end
			task.wait(0.25)
		end
		p:Destroy()
	end)
	return true
end

-- Deployed models (DeployModels) rise out of the ground, then work until they expire and sink.
local function deployModel(model: Model, sinkDepth: number)
	local root = model.PrimaryPart :: BasePart
	local final = root.CFrame
	-- parent first: WeldConstraints only hold once the parts are in the workspace, so moving the
	-- anchored roots before that would leave the welded parts behind
	CollectionService:AddTag(model, "RunBuilt") -- (a new survival run clears these)
	model.Parent = workspace
	local anchored = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Anchored then
			table.insert(anchored, { Part = p, Final = p.CFrame })
			p.CFrame = p.CFrame - Vector3.new(0, sinkDepth, 0)
		end
	end
	local TweenService = game:GetService("TweenService")
	for _, a in anchored do
		TweenService:Create(a.Part, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = a.Final }):Play()
	end
	return final
end

local function retireModel(model: Model, sinkDepth: number)
	local TweenService = game:GetService("TweenService")
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Anchored then
			TweenService:Create(p, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = p.CFrame - Vector3.new(0, sinkDepth, 0) }):Play()
		end
	end
	task.delay(0.65, function()
		model:Destroy()
	end)
end

local function facing(player: Player, pos: Vector3): CFrame
	local root = rootOf(player)
	local look = if root then Vector3.new(pos.X - root.Position.X, 0, pos.Z - root.Position.Z) else Vector3.zero
	if look.Magnitude < 0.1 then
		return CFrame.new(pos)
	end
	return CFrame.lookAt(pos, pos + look)
end

consumableHandlers.FencePost = function(player, def, aim)
	local pos = groundAt(aim)
	local DeployModels = require(Shared.Modules.DeployModels)
	local rod = DeployModels.ShockRod(facing(player, pos))
	CollectionService:AddTag(rod.PrimaryPart, "ShotIgnore")
	deployModel(rod, 7)
	local orb = rod:FindFirstChild("Orb") :: BasePart
	-- constant electric hum from the orb
	local hum = Instance.new("Sound")
	hum.Name = "Hum"
	hum.SoundId = "rbxassetid://" .. require(Shared.Config.Audio).Fx.ElectricHum.Id
	hum.Volume = require(Shared.Config.Audio).Fx.ElectricHum.Volume or 0.3
	hum.Looped = true
	hum.RollOffMode = Enum.RollOffMode.InverseTapered
	hum.RollOffMinDistance = 6
	hum.RollOffMaxDistance = 45
	hum.Parent = orb
	hum:Play()
	task.spawn(function()
		task.wait(0.6)
		local expires = os.clock() + def.Duration
		while rod.Parent and os.clock() < expires do
			local hits = {}
			for _, t in DamageService.TargetsInRadius(pos, 5) do
				DamageService.Apply(t, def.Dps * 0.5 * (1 + (player:GetAttribute("PerkTurretPower") or 0)), { Player = player, Kind = "Shock" })
				DamageService.Scare(t, 2)
				table.insert(hits, t:GetPivot().Position)
			end
			if #hits > 0 and orb then
				Net.Get("ItemFx"):FireAllClients("Zap", orb.Position, { To = hits })
			end
			task.wait(0.5)
		end
		if rod.Parent then
			hum:Stop()
			retireModel(rod, 7)
		end
	end)
	return true
end

consumableHandlers.AutoTurret = function(player, def, aim)
	local pos = groundAt(aim)
	local DeployModels = require(Shared.Modules.DeployModels)
	local turret = DeployModels.Turret(facing(player, pos))
	local head = turret:FindFirstChild("Head") :: Model
	local hroot = head.PrimaryPart :: BasePart
	for _, p in turret:GetDescendants() do
		if p:IsA("BasePart") then
			CollectionService:AddTag(p, "ShotIgnore")
		end
	end
	deployModel(turret, 4)
	local TweenService = game:GetService("TweenService")
	task.spawn(function()
		task.wait(0.6)
		local headBase = hroot.CFrame -- where the head turns around
		local expires = os.clock() + def.Duration
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { turret }
		local left = true
		local idleAngle = 0
		while turret.Parent and os.clock() < expires do
			local pivot = headBase.Position + Vector3.new(0, 0.55, 0)
			local best, bestDist = nil, def.Range
			for _, t in DamageService.TargetsInRadius(pivot, def.Range) do
				local d = (t:GetPivot().Position - pivot).Magnitude
				if d < bestDist then
					best, bestDist = t, d
				end
			end
			if best then
				local aimAt = best:GetPivot().Position
				local look = CFrame.lookAt(headBase.Position, headBase.Position + (aimAt - pivot))
				TweenService:Create(hroot, TweenInfo.new(0.1), { CFrame = look }):Play()
				task.wait(0.1)
				local att = hroot:FindFirstChild(if left then "MuzzleL" else "MuzzleR") :: Attachment?
				left = not left
				local muzzle = if att then att.WorldPosition else pivot
				local hit = workspace:Raycast(muzzle, (aimAt - muzzle).Unit * def.Range, params)
				if hit then
					local target, zone = DamageService.TargetFromPart(hit.Instance)
					if target then
						local power = 1 + (player:GetAttribute("PerkTurretPower") or 0)
						DamageService.Apply(target, def.Damage * power * (def.Overclock or 1), { Player = player, Kind = "Turret", Zone = zone })
					end
					Net.Get("ShotFx"):FireAllClients(nil, "AutoTurret", muzzle, { hit.Position })
				end
				task.wait(math.max(0.05, 1 / def.FireRate - 0.1))
			else
				-- idle sweep
				idleAngle += 0.6
				TweenService:Create(hroot, TweenInfo.new(0.5, Enum.EasingStyle.Sine), { CFrame = headBase * CFrame.Angles(0, math.sin(idleAngle) * 0.9, 0) }):Play()
				task.wait(0.5)
			end
		end
		if turret.Parent then
			retireModel(turret, 4)
		end
	end)
	return true
end

-- Animated use ------------------------------------------------------------------------------------------
-- Thrown: wind-up (weapon goes away) -> release -> the grenade arcs to the target (every client
-- draws it from the "Thrown" ItemFx) -> lands, rolls, then goes off after its fuse.
-- Placed: crouch and set it down. Heals animate inside heal() above.

local THROW_RELEASE = 0.38 -- matches PlayerPoseController's throw keyframes
local THROW_FUSE = { Flashbang = 0.6, SmokeBomb = 0.3, TarGrenade = 0.05 }
local PLACE_TIME = 0.55

local function runConsumable(player: Player, itemId: string, def, aim: Vector3, handler): boolean
	local character = player.Character
	if def.Thrown then
		busy[player] = true
		setAction(character, "Throwing", itemId)
		task.wait(THROW_RELEASE)
		local root = rootOf(player)
		if not stillOk(character) or not root or player.Character ~= character then
			busy[player] = nil
			clearAction(character, "Throwing")
			return false
		end
		-- from the throwing hand (up and to the right of the head) to the ground at the aim point
		local from = (root.CFrame * CFrame.new(0.9, 2.1, -0.7)).Position
		local to = groundAt(aim)
		local flight = math.clamp((to - from).Magnitude / 40, 0.35, 1.3)
		local fuse = THROW_FUSE[itemId] or 0.3
		Net.Get("ItemFx"):FireAllClients("Thrown", from, { Item = itemId, To = to, Time = flight, Fuse = fuse, Thrower = player })
		task.delay(0.4, function()
			busy[player] = nil
			clearAction(character, "Throwing")
		end)
		task.delay(flight + fuse, function()
			handler(player, def, to, itemId)
		end)
		return true
	elseif def.Placed then
		busy[player] = true
		setAction(character, "Placing", itemId)
		task.wait(PLACE_TIME)
		busy[player] = nil
		if not stillOk(character) or player.Character ~= character then
			clearAction(character, "Placing")
			return false
		end
		local ok = handler(player, def, aim, itemId)
		task.delay(0.3, function()
			clearAction(character, "Placing")
		end)
		return ok
	end
	return handler(player, def, aim, itemId)
end

-- Request ---------------------------------------------------------------------------------------------

local function onUse(player: Player, slot: any, aim: any)
	if busy[player] or type(slot) ~= "number" or typeof(aim) ~= "Vector3" then
		return
	end
	local data = DataService.GetData(player)
	local character = player.Character
	local root = rootOf(player)
	if not data or not root or not character or character:GetAttribute("Downed") or character:GetAttribute("Action") then
		return
	end
	local itemId = Items.SlotItem(data, slot)
	local info = Items.Get(itemId)
	if not info or not Items.Owns(data, itemId) or WeaponService.GetEquipped(player) ~= itemId then
		return
	end
	-- clamp the aim point to a sane throw/place distance
	local offset = aim - root.Position
	local maxDist = if info.Def.Placed then 25 else 60
	if offset.Magnitude > maxDist then
		aim = root.Position + offset.Unit * maxDist
	end

	local ok = false
	if info.Kind == "Gadget" then
		local handler = gadgetHandlers[itemId]
		local cooldown = (info.Def.Cooldown or 1) * (1 - math.clamp(player:GetAttribute("PerkGadgetCooldown") or 0, 0, 0.6))
		if handler and not onCooldown(player, itemId, cooldown) then
			ok = handler(player, info.Def, aim)
		end
	elseif info.Kind == "Consumable" then
		local handler = consumableHandlers[itemId]
		if handler and not onCooldown(player, "consumable", 0.6) then
			-- take the item first so it can't be duplicated by spamming
			data.Consumables[itemId] -= 1
			ok = runConsumable(player, itemId, info.Def, aim, handler)
			if not ok then
				data.Consumables[itemId] += 1
			end
			if data.Consumables[itemId] <= 0 then
				data.Consumables[itemId] = nil
			end
			DataService.Replicate(player, "Consumables")
		end
	end
	if ok then
		Net.Get("ItemFx"):FireAllClients("Used", root.Position, { Item = itemId })
		ItemService.Used:Fire(player, itemId)
	end
end

-- Quick keys: G throws your throwable, H uses your best heal, no quick-bar slot needed.
local THROW_ORDER = { "Flashbang", "SmokeBomb", "TarGrenade" }
local HEAL_ORDER = { "MedSyringe", "Bandage" }

local function onQuickUse(player: Player, kind: any, aim: any, preferred: any)
	if busy[player] or (kind ~= "Throw" and kind ~= "Heal") then
		return
	end
	local data = DataService.GetData(player)
	local character = player.Character
	local root = rootOf(player)
	if not data or not root or not character or character:GetAttribute("Downed") or character:GetAttribute("Action") then
		return
	end
	local order = if kind == "Throw" then THROW_ORDER else HEAL_ORDER
	local itemId: string? = nil
	if type(preferred) == "string" and table.find(order, preferred) and (data.Consumables[preferred] or 0) > 0 then
		itemId = preferred
	else
		for _, id in order do
			if (data.Consumables[id] or 0) > 0 then
				itemId = id
				break
			end
		end
	end
	if not itemId then
		RewardService.Toast(player, if kind == "Throw" then "No throwables. Buy some in Gear > Consumables." else "No bandages or syringes.", "Warning")
		return
	end
	local def = Consumables[itemId]
	local handler = consumableHandlers[itemId]
	if not handler or onCooldown(player, "consumable", 0.6) then
		return
	end
	if typeof(aim) ~= "Vector3" then
		aim = root.Position + root.CFrame.LookVector * 20
	end
	local offset = aim - root.Position
	if offset.Magnitude > 60 then
		aim = root.Position + offset.Unit * 60
	end
	data.Consumables[itemId] -= 1
	local ok = runConsumable(player, itemId, def, aim, handler)
	if not ok then
		data.Consumables[itemId] += 1
	end
	if data.Consumables[itemId] <= 0 then
		data.Consumables[itemId] = nil
	end
	DataService.Replicate(player, "Consumables")
	if ok then
		Net.Get("ItemFx"):FireAllClients("Used", root.Position, { Item = itemId })
		ItemService.Used:Fire(player, itemId)
	end
end

-- Used by Ultimates (Turret Drop, Snare Field): place an item without consuming one.
function ItemService.PlaceFree(player: Player, itemId: string, position: Vector3, overrides: { [string]: any }?)
	local handler = consumableHandlers[itemId]
	local def = Consumables[itemId]
	if handler and def then
		local d = table.clone(def)
		for k, v in overrides or {} do
			d[k] = v
		end
		task.spawn(handler, player, d, position)
	end
end

function ItemService.GiveConsumable(player: Player, id: string, amount: number): boolean
	local data = DataService.GetData(player)
	local def = Consumables[id]
	if not data or not def then
		return false
	end
	local current = data.Consumables[id] or 0
	if current + amount > def.MaxStack then
		return false
	end
	data.Consumables[id] = current + amount
	DataService.Replicate(player, "Consumables")
	return true
end

function ItemService.Init()
	Net.OnServerEvent("UseItem", 5, 5, onUse)
	Net.OnServerEvent("QuickUse", 4, 4, onQuickUse)
	-- Grapple hook visuals: the shooter draws their own; everyone else gets a relayed copy.
	Net.OnServerEvent("GrappleFx", 2, 3, function(player, target, pull)
		local root = rootOf(player)
		if not root or typeof(target) ~= "Vector3" or (target - root.Position).Magnitude > 120 then
			return
		end
		pull = if type(pull) == "number" then math.clamp(pull, 0.2, 1.5) else 1
		for _, other in Players:GetPlayers() do
			if other ~= player then
				Net.Get("ItemFx"):FireClient(other, "Grapple", root.Position, { Player = player, To = target, Pull = pull })
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		cooldowns[player] = nil
		busy[player] = nil
	end)
end

return ItemService
