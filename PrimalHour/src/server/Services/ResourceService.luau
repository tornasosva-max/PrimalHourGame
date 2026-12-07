-- ResourceService: Amber deposits (Pickaxe), Fossil digs (brush minigame) and nests
-- (steal eggs; the parent dino comes back enraged in Phase 5).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local WorldConfig = require(Shared.Config.World)
local Biomes = require(Shared.Config.Biomes).List
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)

local ResourceService = {}
ResourceService.EggStolen = Signal.new() -- (player, nestModel, species)
ResourceService.AmberMined = Signal.new() -- (player, amount)
ResourceService.FossilDug = Signal.new() -- (player, shards)

local AmberCfg, FossilCfg, NestCfg = WorldConfig.Amber, WorldConfig.Fossil, WorldConfig.Nests

local function tierOf(model: Instance): number
	local biome = model:GetAttribute("Biome")
	return (biome and Biomes[biome] and Biomes[biome].Tier) or 1
end

local function withinReach(player: Player, part: BasePart, distance: number): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - part.Position).Magnitude <= distance
end

-- Character "Action" attribute drives the mining / digging animation on every client
-- (PlayerPoseController). `seconds` = clear automatically after that long.
local actionTokens: { [Player]: number } = {}
local function setAction(player: Player, action: string?, seconds: number?)
	local character = player.Character
	if not character then
		return
	end
	local token = (actionTokens[player] or 0) + 1
	actionTokens[player] = token
	character:SetAttribute("Action", action)
	if action and seconds then
		task.delay(seconds, function()
			if actionTokens[player] == token and player.Character == character then
				character:SetAttribute("Action", nil)
			end
		end)
	end
end

-- Hide / show a node's visible parts (except its primary part) and toggle its prompt.
local function setDepleted(model: Model, depleted: boolean, tag: string?)
	model:SetAttribute("Depleted", depleted)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (tag == nil or CollectionService:HasTag(d, tag)) then
			d.Transparency = if depleted then 1 else (d:GetAttribute("BaseTransparency") or d.Transparency)
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = not depleted
		elseif d:IsA("PointLight") or d:IsA("ParticleEmitter") then
			d.Enabled = not depleted
		end
	end
end

-- Amber ---------------------------------------------------------------------------------------------

local mineSessions: { [Player]: { Token: string, Model: Model, Needed: number, Hits: number, LastHit: number, Started: number } } = {}

local function onAmber(model: Model, player: Player)
	if model:GetAttribute("Depleted") or not withinReach(player, model.PrimaryPart, 16) then
		return
	end
	local data = DataService.GetData(player)
	if not data then
		return
	end
	if AmberCfg.RequiresGadget and not (player.Character and player.Character:GetAttribute("Equipped") == AmberCfg.RequiresGadget) then
		RewardService.Toast(player, "Take out your PICKAXE first! It's on your utility bar.", "Warning")
		return
	end
	if require(Services.CargoService).SpaceFor(player, "Amber") <= 0 then
		RewardService.Toast(player, "Your backpack is full of Amber. Sell it at a trader first.", "Danger")
		return
	end
	if model:GetAttribute("BeingMined") then
		RewardService.Toast(player, "Someone is already mining this deposit.", "Info")
		return
	end
	-- Click minigame: targets pop up on the player's screen; every click is one pickaxe swing.
	-- The deposit cracks a little each hit and shatters after a random 4-7 hits.
	local token = HttpService:GenerateGUID(false)
	local needed = math.random(AmberCfg.HitsMin or 4, AmberCfg.HitsMax or 7)
	model:SetAttribute("BeingMined", true)
	model:SetAttribute("MineProgress", 0)
	mineSessions[player] = { Token = token, Model = model, Needed = needed, Hits = 0, LastHit = 0, Started = os.clock() }
	local character = player.Character
	if character then
		character:SetAttribute("MineClick", true)
	end
	setAction(player, "Mining", 40)
	Net.Get("AmberMineStart"):FireClient(player, token, needed, model.PrimaryPart.Position)
	task.delay(35, function()
		local s = mineSessions[player]
		if s and s.Token == token then
			mineSessions[player] = nil
			model:SetAttribute("BeingMined", nil)
			model:SetAttribute("MineProgress", nil)
			if player.Character then
				player.Character:SetAttribute("MineClick", nil)
			end
			setAction(player, nil)
			Net.Get("AmberMineEnd"):FireClient(player, token, false)
		end
	end)
end

local function finishAmber(player: Player, s)
	local model = s.Model
	mineSessions[player] = nil
	model:SetAttribute("BeingMined", nil)
	model:SetAttribute("MineProgress", nil)
	local character = player.Character
	if character then
		character:SetAttribute("MineClick", nil)
	end
	task.delay(0.5, function()
		if mineSessions[player] == nil then
			setAction(player, nil)
		end
	end)
	local tier = tierOf(model)
	local amount = math.floor(math.random(AmberCfg.YieldMin, AmberCfg.YieldMax) * (1 + tier * 0.5))
	Net.Get("ItemFx"):FireAllClients("AmberShatter", model.PrimaryPart.Position, { Amount = amount })
	setDepleted(model, true, "AmberCrystal")
	require(Services.CargoService).Add(player, { Amber = amount }, "AMBER MINED")
	ResourceService.AmberMined:Fire(player, amount)
	Net.Get("AmberMineEnd"):FireClient(player, s.Token, true, amount)
	task.delay(AmberCfg.Respawn, function()
		setDepleted(model, false, "AmberCrystal")
	end)
end

local function onMineHit(player: Player, token: any)
	local s = mineSessions[player]
	if not s or s.Token ~= token then
		return
	end
	-- one swing at a time (anti auto-clicker), and you have to stay at the deposit
	if os.clock() - s.LastHit < 0.22 then
		return
	end
	if not withinReach(player, s.Model.PrimaryPart, 18) then
		return
	end
	s.LastHit = os.clock()
	s.Hits += 1
	local character = player.Character
	if character then
		character:SetAttribute("MineSwingAt", workspace:GetServerTimeNow())
	end
	s.Model:SetAttribute("MineProgress", s.Hits / s.Needed)
	Net.Get("ItemFx"):FireAllClients("AmberHit", s.Model.PrimaryPart.Position, { Progress = s.Hits / s.Needed, Hit = s.Hits })
	if s.Hits >= s.Needed then
		task.delay(0.12, finishAmber, player, s)
	end
end

-- Fossils -------------------------------------------------------------------------------------------

local digSessions: { [Player]: { Token: string, Model: Model, Started: number } } = {}

local function onFossil(model: Model, player: Player)
	if model:GetAttribute("Depleted") or model:GetAttribute("BeingDug") or not withinReach(player, model.PrimaryPart, 14) then
		return
	end
	local data = DataService.GetData(player)
	if not data then
		return
	end
	if require(Services.CargoService).SpaceFor(player, "Fossils") <= 0 then
		RewardService.Toast(player, "No room for another fossil in your backpack. Sell first.", "Danger")
		return
	end
	model:SetAttribute("BeingDug", true)
	setAction(player, "Digging", 30)
	local token = HttpService:GenerateGUID(false)
	digSessions[player] = { Token = token, Model = model, Started = os.clock() }
	local zone = FossilCfg.ZoneSize + (if data.Gadgets.FossilBrush then FossilCfg.BrushZoneBonus else 0)
	Net.Get("FossilDigStart"):FireClient(player, token, zone, FossilCfg.Hits)
	-- Abandoned digs free the node after a while.
	task.delay(30, function()
		local s = digSessions[player]
		if s and s.Token == token then
			digSessions[player] = nil
			model:SetAttribute("BeingDug", nil)
		end
	end)
end

local function onDigResult(player: Player, token: any, hits: any)
	local session = digSessions[player]
	if not session or session.Token ~= token or type(hits) ~= "number" then
		return
	end
	digSessions[player] = nil
	setAction(player, "Digging", 0.8) -- finish the last scoop, then stop
	local model = session.Model
	model:SetAttribute("BeingDug", nil)
	local elapsed = os.clock() - session.Started
	hits = math.clamp(math.floor(hits), 0, FossilCfg.Hits)
	if elapsed < FossilCfg.MinDuration or hits < FossilCfg.Hits then
		RewardService.Toast(player, "The fossil crumbled. Steady hands next time.", "Warning")
		return
	end
	local data = DataService.GetData(player)
	local shards = if math.random() < FossilCfg.ShardChance then 1 else 0
	if shards > 0 and data and data.Gadgets.FossilBrush and math.random() < 0.35 then
		shards = 2
	end
	setDepleted(model, true, "FossilBone") -- the bones are gone; the empty pit and stakes stay
	require(Services.CargoService).Add(player, { Fossils = 1, FossilValue = FossilCfg.Credits * math.max(1, tierOf(model)), Shards = shards }, "FOSSIL EXCAVATED")
	ResourceService.FossilDug:Fire(player, shards)
	task.delay(FossilCfg.Respawn, function()
		setDepleted(model, false, "FossilBone")
	end)
end

-- Nests ---------------------------------------------------------------------------------------------

local function onNest(model: Model, player: Player)
	if not withinReach(player, model.PrimaryPart, 14) then
		return
	end
	local egg
	for _, d in model:GetChildren() do
		if CollectionService:HasTag(d, "NestEgg") and d.Transparency < 1 then
			egg = d
			break
		end
	end
	if not egg then
		RewardService.Toast(player, "This nest is empty.", "Info")
		return
	end
	egg.Transparency = 1
	egg.CanCollide = false
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	local function refreshPrompt()
		local left = 0
		for _, d in model:GetChildren() do
			if CollectionService:HasTag(d, "NestEgg") and d.Transparency < 1 then
				left += 1
			end
		end
		model:SetAttribute("EggsLeft", left)
		if prompt then
			prompt.Enabled = left > 0
			prompt.ObjectText = if left > 0 then `Nest ({left} left)` else "Empty Nest"
		end
	end
	refreshPrompt()
	local tier = tierOf(model)
	RewardService.Grant(player, { Credits = NestCfg.PayoutPerTier * math.max(1, tier) }, "Egg", { Text = "EGG STOLEN" })
	RewardService.Toast(player, "The parent heard that. Run.", "Danger")
	local species = model:GetAttribute("Species")
	ResourceService.EggStolen:Fire(player, model, species)
	task.delay(NestCfg.EggRespawn, function()
		egg.Transparency = 0
		egg.CanCollide = true
		refreshPrompt()
	end)
end

-- Wiring ---------------------------------------------------------------------------------------------

local function hookNode(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("BaseTransparency", d.Transparency)
		end
	end
	local kind = model:GetAttribute("NodeType")
	if kind == "Amber" then
		-- swing the pickaxe while the Mine prompt is held
		prompt.PromptButtonHoldBegan:Connect(function(player)
			local data = DataService.GetData(player)
			if data and (not AmberCfg.RequiresGadget or (player.Character and player.Character:GetAttribute("Equipped") == AmberCfg.RequiresGadget)) and not model:GetAttribute("Depleted") then
				setAction(player, "Mining", 20)
			end
		end)
		prompt.PromptButtonHoldEnded:Connect(function(player)
			local c = player.Character
			if c and c:GetAttribute("Action") == "Mining" then
				setAction(player, "Mining", 0.6) -- let the current swing land
			end
		end)
	end
	prompt.Triggered:Connect(function(player)
		if kind == "Amber" then
			onAmber(model, player)
		elseif kind == "Fossil" then
			onFossil(model, player)
		elseif CollectionService:HasTag(model, "Nest") then
			onNest(model, player)
		end
	end)
end

function ResourceService.Init()
	for _, tag in { "ResourceNode", "Nest" } do
		for _, model in CollectionService:GetTagged(tag) do
			hookNode(model)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(hookNode)
	end
	Net.OnServerEvent("FossilDigResult", 2, 3, onDigResult)
	Net.OnServerEvent("AmberMineHit", 8, 8, onMineHit)
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		local s = mineSessions[p]
		if s then
			mineSessions[p] = nil
			s.Model:SetAttribute("BeingMined", nil)
			s.Model:SetAttribute("MineProgress", nil)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		local s = digSessions[player]
		if s then
			s.Model:SetAttribute("BeingDug", nil)
		end
		digSessions[player] = nil
	end)
end

return ResourceService
