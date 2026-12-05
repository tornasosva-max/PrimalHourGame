-- CargoService: Amber and fossils you collect out in the valley are CARRIED, not banked.
-- Bring them to a trader (main base or any biome camp) to cash them in. Die on the way and
-- your cargo drops in a satchel where you fell; anyone can pick it up for a while.
--
-- Cargo per player (mirrored to attributes for the HUD):
--   Amber        raw Amber (cash in -> Amber wallet, or sell for Credits)
--   Fossils      number of excavated fossils (sold for Credits)
--   FossilValue  Credits those fossils are worth
--   Shards       Fossil Shards found with them (cash in -> Fossil Shards wallet)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local WorldConfig = require(Shared.Config.World)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local RewardService = require(Services.RewardService)

local CargoService = {}
CargoService.Sold = Signal.new() -- (player, cargo, mode)

local Cfg = WorldConfig.Cargo

type Cargo = { Amber: number, Fossils: number, FossilValue: number, Shards: number }
local cargo: { [Player]: Cargo } = {}

local function empty(): Cargo
	return { Amber = 0, Fossils = 0, FossilValue = 0, Shards = 0 }
end

local function mirror(player: Player)
	local c = cargo[player] or empty()
	player:SetAttribute("CargoAmber", c.Amber)
	player:SetAttribute("CargoFossils", c.Fossils)
	player:SetAttribute("CargoShards", c.Shards)
	player:SetAttribute("CargoValue", c.FossilValue + c.Amber * Cfg.AmberSellPrice)
	if CargoService.RefreshFill then
		CargoService.RefreshFill(player)
	end
end

function CargoService.Get(player: Player): Cargo
	return cargo[player] or empty()
end

function CargoService.IsEmpty(player: Player): boolean
	local c = cargo[player]
	return not c or (c.Amber <= 0 and c.Fossils <= 0 and c.Shards <= 0)
end

-- Backpack capacity --------------------------------------------------------------------------------

local Backpacks = require(Shared.Config.Backpacks)

function CargoService.Pack(player: Player)
	local data = require(Services.DataService).GetData(player)
	local id = data and data.Backpack or "FieldSatchel"
	return Backpacks.List[id] or Backpacks.List.FieldSatchel, id
end

function CargoService.SpaceFor(player: Player, kind: string): number
	local pack = CargoService.Pack(player)
	local c = cargo[player] or empty()
	if kind == "Amber" then
		return math.max(0, pack.Amber - c.Amber)
	elseif kind == "Fossils" then
		return math.max(0, pack.Fossils - c.Fossils)
	end
	return math.huge
end

local BackpackBuilder = require(Shared.Modules.BackpackBuilder)

-- the pack you wear on your back, with an amber canister that fills up
local function wear(player: Player)
	local character = player.Character
	local torso = character and character:FindFirstChild("UpperTorso") :: BasePart?
	if not torso then
		return
	end
	local old = character:FindFirstChild("PH_Backpack")
	local _, id = CargoService.Pack(player)
	if old and old:GetAttribute("PackId") == id then
		return
	end
	if old then
		old:Destroy()
	end
	local m = BackpackBuilder.Build(id)
	m:SetAttribute("PackId", id)
	local mount = CFrame.new(0, 0.05, torso.Size.Z / 2)
	m:PivotTo(torso.CFrame * mount)
	local w = Instance.new("Weld")
	w.Part0 = torso
	w.Part1 = m.PrimaryPart
	w.C0 = mount
	w.Parent = m.PrimaryPart
	CollectionService:AddTag(m, "ShotIgnore")
	m.Parent = character
end

local function refreshFill(player: Player)
	local pack = CargoService.Pack(player)
	local c = cargo[player] or empty()
	local m = player.Character and player.Character:FindFirstChild("PH_Backpack")
	if m then
		BackpackBuilder.SetFill(m :: Model, c.Amber / math.max(1, pack.Amber))
	end
end

local function mirrorPack(player: Player)
	local pack, id = CargoService.Pack(player)
	player:SetAttribute("PackId", id)
	player:SetAttribute("PackAmber", pack.Amber)
	player:SetAttribute("PackFossils", pack.Fossils)
	wear(player)
	refreshFill(player)
end
CargoService.MirrorPack = mirrorPack
CargoService.RefreshFill = refreshFill

-- add = { Amber?, Fossils?, FossilValue?, Shards? }. Amber and fossils are capped by your
-- backpack; whatever doesn't fit is left behind (returned as `lost`).
function CargoService.Add(player: Player, add: { [string]: number }, label: string?)
	local c = cargo[player] or empty()
	cargo[player] = c
	local lost = {}
	add = table.clone(add)
	-- fossils carry their value: scale it down if not all of them fit
	if (add.Fossils or 0) > 0 then
		local fit = math.min(add.Fossils, CargoService.SpaceFor(player, "Fossils"))
		if fit < add.Fossils then
			lost.Fossils = add.Fossils - fit
			add.FossilValue = math.floor((add.FossilValue or 0) * fit / add.Fossils)
			add.Fossils = fit
		end
	end
	if (add.Amber or 0) > 0 then
		local fit = math.min(math.floor(add.Amber), CargoService.SpaceFor(player, "Amber"))
		if fit < add.Amber then
			lost.Amber = math.floor(add.Amber) - fit
			add.Amber = fit
		end
	end
	for k, v in add do
		if c[k] ~= nil and type(v) == "number" and v > 0 then
			c[k] += math.floor(v)
		end
	end
	mirror(player)
	if next(lost) then
		local pack = CargoService.Pack(player)
		RewardService.Toast(player, `BACKPACK FULL ({pack.Name}). Head back and sell, or get a bigger pack at the Gear terminal.`, "Danger")
		player:SetAttribute("PackFullAt", workspace:GetServerTimeNow())
	end
	-- pickup chip (no currencies yet: it's in your bag)
	local parts = {}
	if (add.Amber or 0) > 0 then
		table.insert(parts, `+{math.floor(add.Amber)} Amber`)
	end
	if (add.Fossils or 0) > 0 then
		table.insert(parts, `+{add.Fossils} Fossil`)
	end
	if (add.Shards or 0) > 0 then
		table.insert(parts, `+{add.Shards} Shard`)
	end
	if #parts > 0 then
		RewardService.Toast(player, `{label or "CARGO"}: {table.concat(parts, ", ")}. Sell it at a camp or the outpost.`, "Reward")
	end
end

local function clear(player: Player)
	cargo[player] = nil
	mirror(player)
end

-- Selling -------------------------------------------------------------------------------------------

local function result(ok: boolean, message: string)
	return { Ok = ok, Message = message }
end

local function nearTrader(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, t in CollectionService:GetTagged("Trader") do
		local body = t:IsA("Model") and t.PrimaryPart
		if body and (body.Position - root.Position).Magnitude < 16 then
			return true
		end
	end
	return false
end

-- mode "CashIn": fossils -> Credits, Amber -> Amber wallet, shards -> Fossil Shards
-- mode "SellAll": everything -> Credits (shards still go to your wallet)
function CargoService.Sell(player: Player, mode: string)
	if player:GetAttribute("InSafeZone") ~= true or not nearTrader(player) then
		return result(false, "Find a trader at a camp or the outpost.")
	end
	if CargoService.IsEmpty(player) then
		return result(false, "Your cargo bag is empty. Go dig up some fossils and Amber.")
	end
	local c = CargoService.Get(player)
	local bonus = if player:GetAttribute("InCamp") then 1 + (Cfg.SellBonusAtCamp or 0) / 100 else 1
	local grant = { Credits = math.floor(c.FossilValue * bonus), FossilShards = c.Shards }
	if mode == "SellAll" then
		grant.Credits += math.floor(c.Amber * Cfg.AmberSellPrice * bonus)
	else
		grant.Amber = c.Amber
	end
	clear(player)
	local granted = RewardService.Grant(player, grant, "Cargo", { TimeOfDay = false, Text = "CARGO SOLD" })
	CargoService.Sold:Fire(player, c, mode)
	local parts = {}
	if granted.Credits then
		table.insert(parts, `{granted.Credits} CR`)
	end
	if granted.Amber then
		table.insert(parts, `{granted.Amber} Amber`)
	end
	if granted.FossilShards then
		table.insert(parts, `{granted.FossilShards} Fossil Shards`)
	end
	return result(true, `Sold: {table.concat(parts, " + ")}`)
end

-- Dropping on death ----------------------------------------------------------------------------------

local function dropSatchel(position: Vector3, c: Cargo, ownerName: string, ownerId: number)
	local m = Instance.new("Model")
	m.Name = "CargoSatchel"
	local bag = Instance.new("Part")
	bag.Name = "Bag"
	bag.Size = Vector3.new(2.4, 1.6, 1.8)
	bag.Color = Color3.fromRGB(120, 92, 52)
	bag.Material = Enum.Material.Fabric
	bag.Anchored = true
	bag.CanCollide = false
	bag.CFrame = CFrame.new(position + Vector3.new(0, 0.6, 0))
	bag.Parent = m
	local glow = Instance.new("Part")
	glow.Name = "Glow"
	glow.Shape = Enum.PartType.Ball
	glow.Size = Vector3.new(1, 1, 1)
	glow.Color = Color3.fromRGB(255, 160, 40)
	glow.Material = Enum.Material.Neon
	glow.Anchored = true
	glow.CanCollide = false
	glow.CFrame = bag.CFrame + Vector3.new(0, 1.4, 0)
	glow.Parent = m
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 160, 40)
	light.Range = 14
	light.Brightness = 2
	light.Parent = glow
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Recover Cargo"
	prompt.ObjectText = `{ownerName}'s satchel`
	prompt.HoldDuration = 1.2
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("OwnerId", ownerId) -- the owner's client hides this prompt (CargoUI)
	prompt.Parent = bag
	m.PrimaryPart = bag
	m.Parent = workspace
	local taken = false
	prompt.Triggered:Connect(function(player)
		if taken then
			return
		end
		-- dying costs you your cargo: you can't loot your own satchel back, other Rangers can
		if player.UserId == ownerId then
			RewardService.Toast(player, "You lost this cargo when you died. Another Ranger can still loot it.", "Warning")
			return
		end
		taken = true
		m:Destroy()
		CargoService.Add(player, { Amber = c.Amber, Fossils = c.Fossils, FossilValue = c.FossilValue, Shards = c.Shards }, "RECOVERED")
	end)
	task.delay(Cfg.SatchelSeconds, function()
		if m.Parent then
			m:Destroy()
		end
	end)
	local MapPinService = require(Services.MapPinService)
	MapPinService.Add("Satchel", position, { Label = `{ownerName}'s cargo`, Ttl = Cfg.SatchelSeconds, Color = Color3.fromRGB(255, 160, 40) })
end

function CargoService.Init()
	Net.OnServerInvoke("Trader", 2, 4, function(player, action)
		if action == "Sell" or action == "CashIn" then
			return CargoService.Sell(player, "CashIn")
		elseif action == "SellAll" then
			return CargoService.Sell(player, "SellAll")
		end
		return result(false, "Unknown action.")
	end)

	local DownedService = require(Services.DownedService)
	DownedService.Died:Connect(function(player)
		if not Cfg.LoseOnDeath or CargoService.IsEmpty(player) then
			return
		end
		local c = CargoService.Get(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		clear(player)
		if root then
			dropSatchel(root.Position, c, player.DisplayName, player.UserId)
		end
		RewardService.Toast(player, "You died and lost your cargo. It dropped where you fell for other Rangers to loot.", "Danger")
	end)
	local function onPlayer(p: Player)
		mirror(p)
		task.spawn(function()
			-- wait for the profile, then publish the pack size for the HUD
			local DataService = require(Services.DataService)
			for _ = 1, 40 do
				if DataService.GetData(p) then
					break
				end
				task.wait(0.25)
			end
			mirrorPack(p)
		end)
		p.CharacterAdded:Connect(function(character)
			character:WaitForChild("UpperTorso", 10)
			task.wait(0.5)
			mirrorPack(p)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		cargo[player] = nil
	end)
end

return CargoService
