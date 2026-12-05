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
	params.FilterDescendantsInstances = { workspace.Terrain, workspace:FindFirstChild("World") }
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
	local lure = placePart("DinoLure", groundAt(aim), Vector3.new(1, 1, 1), Color3.fromRGB(255, 200, 80), Enum.Material.Neon)
	lure.Transparency = 0.5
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

local function heal(player: Player, def): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health >= humanoid.MaxHealth or character:GetAttribute("Downed") then
		return false
	end
	busy[player] = true
	task.wait(def.UseTime)
	busy[player] = nil
	if character.Parent and not character:GetAttribute("Downed") then
		local heal = def.Heal * (1 + (player:GetAttribute("PerkConsumableHeal") or 0))
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + heal)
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
		local p = placePart(kind, groundAt(aim), Vector3.new(1.4, 0.8, 1.4), if kind == "MeatBait" then Color3.fromRGB(160, 40, 40) else Color3.fromRGB(70, 140, 60), Enum.Material.Grass)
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
	local smoke = Instance.new("Smoke")
	smoke.Size = def.Radius
	smoke.Opacity = 0.9
	smoke.RiseVelocity = 2
	smoke.Color = Color3.fromRGB(200, 200, 200)
	smoke.Parent = p
	Net.Get("ItemFx"):FireAllClients("Smoke", p.Position, {})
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
	Net.Get("ItemFx"):FireAllClients("TarSplat", at, {})
	return true
end

consumableHandlers.TripwireSnare = function(player, def, aim)
	local pos = groundAt(aim)
	local p = placePart("Snare", pos, Vector3.new(4, 0.3, 4), Color3.fromRGB(140, 120, 90), Enum.Material.Fabric)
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

consumableHandlers.FencePost = function(player, def, aim)
	local pos = groundAt(aim)
	local post = placePart("FencePostDeploy", pos, Vector3.new(1, 6, 1), Color3.fromRGB(110, 220, 255), Enum.Material.Neon)
	post.CanCollide = true
	task.spawn(function()
		local expires = os.clock() + def.Duration
		while post.Parent and os.clock() < expires do
			for _, t in DamageService.TargetsInRadius(pos, 5) do
				DamageService.Apply(t, def.Dps * 0.5 * (1 + (player:GetAttribute("PerkTurretPower") or 0)), { Player = player, Kind = "Shock" })
				DamageService.Scare(t, 2)
			end
			task.wait(0.5)
		end
		post:Destroy()
	end)
	return true
end

consumableHandlers.AutoTurret = function(player, def, aim)
	local pos = groundAt(aim)
	local base = placePart("AutoTurret", pos, Vector3.new(2, 2, 2), Color3.fromRGB(70, 78, 56), Enum.Material.Metal)
	base.CanCollide = true
	local head = placePart("TurretHead", pos + Vector3.new(0, 2, 0), Vector3.new(1.2, 1.2, 2.4), Color3.fromRGB(255, 122, 26), Enum.Material.Metal)
	CollectionService:AddTag(base, "ShotIgnore")
	CollectionService:AddTag(head, "ShotIgnore")
	task.spawn(function()
		local expires = os.clock() + def.Duration
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { base, head }
		while base.Parent and os.clock() < expires do
			local muzzle = head.Position
			local best, bestDist = nil, def.Range
			for _, t in DamageService.TargetsInRadius(muzzle, def.Range) do
				local d = (t:GetPivot().Position - muzzle).Magnitude
				if d < bestDist then
					best, bestDist = t, d
				end
			end
			if best then
				local aimAt = best:GetPivot().Position
				head.CFrame = CFrame.lookAt(muzzle, aimAt)
				local hit = workspace:Raycast(muzzle, (aimAt - muzzle).Unit * def.Range, params)
				if hit then
					local target, zone = DamageService.TargetFromPart(hit.Instance)
					if target then
						local power = 1 + (player:GetAttribute("PerkTurretPower") or 0)
						DamageService.Apply(target, def.Damage * power * (def.Overclock or 1), { Player = player, Kind = "Turret", Zone = zone })
					end
					Net.Get("ShotFx"):FireAllClients(nil, "AutoTurret", muzzle, { hit.Position })
				end
			end
			task.wait(1 / def.FireRate)
		end
		base:Destroy()
		head:Destroy()
	end)
	return true
end

-- Request ---------------------------------------------------------------------------------------------

local function onUse(player: Player, slot: any, aim: any)
	if busy[player] or type(slot) ~= "number" or typeof(aim) ~= "Vector3" then
		return
	end
	local data = DataService.GetData(player)
	local character = player.Character
	local root = rootOf(player)
	if not data or not root or not character or character:GetAttribute("Downed") then
		return
	end
	local itemId = data.Hotbar[slot]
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
			ok = handler(player, info.Def, aim)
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
	if not data or not root or not character or character:GetAttribute("Downed") then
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
	local ok = handler(player, def, aim)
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
	Players.PlayerRemoving:Connect(function(player)
		cooldowns[player] = nil
		busy[player] = nil
	end)
end

return ItemService
