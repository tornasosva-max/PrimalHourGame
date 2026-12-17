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
local VfxEmitters = require(Shared.Modules.VfxEmitters)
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
	-- pickup feed (v104): one row per item, each with its own picture. Not money yet: it's in
	-- your bag until you sell it.
	local items = {}
	if (add.Amber or 0) > 0 then
		table.insert(items, { "Amber", math.floor(add.Amber) })
	end
	if (add.Fossils or 0) > 0 then
		table.insert(items, { "Fossil", add.Fossils })
	end
	if (add.Shards or 0) > 0 then
		table.insert(items, { "Shard", add.Shards })
	end
	if #items > 0 then
		local Net = require(game:GetService("ReplicatedStorage").Shared.Modules.Net)
		Net.Get("Notify"):FireClient(player, { Kind = "Pickup", Items = items, Sub = "In your backpack", Text = label })
	end
end

local function clear(player: Player)
	cargo[player] = nil
	mirror(player)
end
CargoService.Clear = clear -- v139: a rebirth empties the cargo too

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

-- Where the satchel lands: straight down from where you fell, onto the ground (it used to hang in
-- the air at body height). Ignores characters, dinos and loose effects.
local function groundUnder(position: Vector3): (Vector3, Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local list: { Instance } = { workspace.Terrain }
	for _, name in { "World", "Map", "Outpost", "Landscape" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	params.FilterDescendantsInstances = list
	local hit = workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -60, 0), params)
	if hit then
		return hit.Position, hit.Normal
	end
	return position - Vector3.new(0, 3, 0), Vector3.yAxis
end

local OWNER_ONLY = 120 -- v154: seconds only the owner can pick their dropped bag back up

local function dropSatchel(position: Vector3, c: Cargo, ownerName: string, ownerId: number)
	local m = Instance.new("Model")
	m.Name = "CargoSatchel"
	local ground, normal = groundUnder(position)
	-- lie on the slope, turned a random way
	local up = if normal.Y > 0.6 then normal else Vector3.yAxis
	local fwd = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5)
	fwd = if fwd.Magnitude > 0.05 then fwd.Unit else Vector3.new(0, 0, -1)
	local right = fwd:Cross(up).Unit
	fwd = up:Cross(right).Unit
	local at = CFrame.fromMatrix(ground, right, up, -fwd)
	local function piece(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = at * cf
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.Parent = m
		return p
	end
	local CANVAS = Color3.fromRGB(128, 98, 58)
	local LEATHER = Color3.fromRGB(78, 54, 34)
	local BRASS = Color3.fromRGB(205, 165, 80)
	-- the bag, slumped on its side a little
	local bag = piece("Bag", Vector3.new(2.4, 1.35, 1.7), CFrame.new(0, 0.62, 0) * CFrame.Angles(0, 0, math.rad(6)), CANVAS, Enum.Material.Fabric)
	piece("Bottom", Vector3.new(2.5, 0.3, 1.8), CFrame.new(0, 0.12, 0), LEATHER, Enum.Material.Leather)
	piece("Flap", Vector3.new(2.5, 0.22, 1.2), CFrame.new(0, 1.32, -0.3) * CFrame.Angles(math.rad(-14), 0, math.rad(6)), LEATHER, Enum.Material.Leather)
	for _, x in { -0.65, 0.65 } do
		piece("Strap", Vector3.new(0.22, 1.25, 0.06), CFrame.new(x, 0.75, -0.87) * CFrame.Angles(0, 0, math.rad(6)), LEATHER, Enum.Material.Leather)
		piece("Buckle", Vector3.new(0.3, 0.22, 0.08), CFrame.new(x, 0.55, -0.9), BRASS, Enum.Material.Metal)
	end
	piece("Pocket", Vector3.new(0.35, 0.8, 1.1), CFrame.new(1.33, 0.55, 0), CANVAS, Enum.Material.Fabric)
	-- a bedroll tied on top and a chunk of amber spilling out
	piece("Bedroll", Vector3.new(2.3, 0.6, 0.6), CFrame.new(0, 1.55, 0.35), Color3.fromRGB(70, 92, 60), Enum.Material.Fabric, Enum.PartType.Cylinder) -- (a cylinder lies along X: across the top)
	local amber = piece("Amber", Vector3.new(0.55, 0.75, 0.5), CFrame.new(-0.9, 0.25, -1.05) * CFrame.Angles(0.4, 0.6, 0.3), Color3.fromRGB(255, 160, 40), Enum.Material.Glass)
	amber.Transparency = 0.15
	local glow = piece("Glow", Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 1.2, 0), Color3.fromRGB(255, 160, 40), Enum.Material.Neon)
	glow.Transparency = 1 -- the light and sparkles come off the bag itself, nothing hangs in the air
	require(Shared.Modules.ItemGlow).Light(glow, Color3.fromRGB(255, 160, 40), "Beacon") -- (v145 shared item glow)
	-- amber sparkles drifting up off the bag so other Rangers can spot it
	local amberGold = Color3.fromRGB(255, 190, 80)
	local rise = VfxEmitters.Sparkle(glow, 0.9, amberGold, { Rate = 1.6 })
	rise.Speed = NumberRange.new(1.5, 3)
	rise.SpreadAngle = Vector2.new(35, 35)
	VfxEmitters.Embers(glow, 0.6, amberGold, { Rate = 0.6 })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Recover Cargo"
	prompt.ObjectText = `{ownerName}'s satchel`
	prompt.HoldDuration = 1.2
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	-- v154: it's still YOUR bag: you can run back and pick it up (the owner's client marks it "YOUR BAG").
	-- For the first OWNER_ONLY seconds only you can; after that any Ranger can save it.
	m:SetAttribute("BagOwnerId", ownerId)
	m:SetAttribute("OwnerOnlyUntil", workspace:GetServerTimeNow() + OWNER_ONLY)
	m:SetAttribute("GoneAt", workspace:GetServerTimeNow() + Cfg.SatchelSeconds)
	prompt.Parent = bag
	m.PrimaryPart = bag
	m.Parent = workspace
	local taken = false
	prompt.Triggered:Connect(function(player)
		if taken then
			return
		end
		local mine = player.UserId == ownerId
		if not mine and workspace:GetServerTimeNow() < (m:GetAttribute("OwnerOnlyUntil") or 0) then
			RewardService.Toast(player, `This is {ownerName}'s bag. Give them a moment to get it back!`, "Warning")
			return
		end
		taken = true
		m:Destroy()
		CargoService.Add(player, { Amber = c.Amber, Fossils = c.Fossils, FossilValue = c.FossilValue, Shards = c.Shards }, if mine then "GOT YOUR BAG BACK" else "RECOVERED")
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
		RewardService.Toast(player, "Your bag dropped where you fell. Go back and grab it!", "Warning")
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
