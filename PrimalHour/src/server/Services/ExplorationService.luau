-- ExplorationService: biome tracking, landmark discovery, map fog-of-war reveal
-- and Field Log pickups.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Landmarks = require(Shared.Config.Landmarks)
local FieldLogs = require(Shared.Config.FieldLogs)
local WorldConfig = require(Shared.Config.World)
local Mining = require(Shared.Config.Mining)
local WorldShape = require(Shared.Modules.WorldShape)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)

local ExplorationService = {}
ExplorationService.LandmarkDiscovered = Signal.new() -- (player, landmarkId)
ExplorationService.FieldLogFound = Signal.new() -- (player, logId)
ExplorationService.BiomeChanged = Signal.new() -- (player, biome)
ExplorationService.CaveDiscovered = Signal.new() -- (player, caveId)

local GRID = WorldConfig.Map.Grid
local CELLS = GRID * GRID
local HALF = WorldShape.Half

-- Map fog of war ---------------------------------------------------------------------------

function ExplorationService.CellIndex(x: number, z: number): number
	local cx = math.clamp(math.floor((x + HALF) / (2 * HALF) * GRID), 0, GRID - 1)
	local cz = math.clamp(math.floor((z + HALF) / (2 * HALF) * GRID), 0, GRID - 1)
	return cz * GRID + cx + 1
end

local function ensureMapString(data): string
	local s = data.MapRevealed
	if type(s) ~= "string" or #s ~= CELLS then
		s = string.rep("0", CELLS)
		data.MapRevealed = s
	end
	return s
end

local function revealAround(player: Player, data, pos: Vector3): boolean
	local s = ensureMapString(data)
	local bytes = { string.byte(s, 1, -1) }
	local changed = false
	local r = WorldConfig.Map.RevealRadius
	local cx = math.clamp(math.floor((pos.X + HALF) / (2 * HALF) * GRID), 0, GRID - 1)
	local cz = math.clamp(math.floor((pos.Z + HALF) / (2 * HALF) * GRID), 0, GRID - 1)
	for dz = -r, r do
		for dx = -r, r do
			if dx * dx + dz * dz <= r * r + 1 then
				local x, z = cx + dx, cz + dz
				if x >= 0 and x < GRID and z >= 0 and z < GRID then
					local i = z * GRID + x + 1
					if bytes[i] ~= 49 then -- "1"
						bytes[i] = 49
						changed = true
					end
				end
			end
		end
	end
	if changed then
		-- string.char has an argument limit, so rebuild in slices
		local parts = {}
		for i = 1, #bytes, 256 do
			table.insert(parts, string.char(table.unpack(bytes, i, math.min(i + 255, #bytes))))
		end
		data.MapRevealed = table.concat(parts)
	end
	return changed
end

-- Landmarks ----------------------------------------------------------------------------------

local function discover(player: Player, data, def)
	data.Landmarks[def.Id] = os.time()
	DataService.Replicate(player, "Landmarks")
	local granted = RewardService.Grant(player, { Credits = def.Reward }, "Landmark", { TimeOfDay = false, Silent = true })
	Net.Get("LandmarkDiscovered"):FireClient(player, def.Id, granted)
	ExplorationService.LandmarkDiscovered:Fire(player, def.Id)
end

local function tickPlayer(player: Player)
	local data = DataService.GetData(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not data or not root then
		return
	end
	local pos = root.Position

	local biome = WorldShape.BiomeAt(pos.X, pos.Z)
	if player:GetAttribute("Biome") ~= biome then
		player:SetAttribute("Biome", biome)
		ExplorationService.BiomeChanged:Fire(player, biome)
	end

	if revealAround(player, data, pos) then
		DataService.Replicate(player, "MapRevealed")
	end

	-- v138: nothing to discover in a biome you haven't opened (BiomeLockService puts you back out)
	local allowed = true
	pcall(function()
		allowed = require(Services.BiomeLockService).Allowed(player, pos)
	end)
	if not allowed then
		return
	end

	for _, def in Landmarks do
		if not data.Landmarks[def.Id] then
			local flat = Vector2.new(pos.X, pos.Z)
			if (flat - def.Pos).Magnitude <= def.Radius then
				discover(player, data, def)
			end
		end
	end

	-- v115: caves light up on the map (and pay out) the first time you walk in
	local cave = Mining.CaveAt(pos)
	if cave then
		data.Mining = data.Mining or {}
		data.Mining.Found = data.Mining.Found or {}
		if not data.Mining.Found[cave.Id] then
			data.Mining.Found[cave.Id] = os.time()
			DataService.Replicate(player, "Mining")
			local granted = RewardService.Grant(player, { Credits = cave.Find or 250 }, "Cave", { TimeOfDay = false, Silent = true })
			Net.Get("MiningEvent"):FireClient(player, "Discovered", { Cave = cave.Id, Credits = granted and granted.Credits })
			ExplorationService.CaveDiscovered:Fire(player, cave.Id)
		end
	end
end

-- Field Logs -----------------------------------------------------------------------------------

local function onLogPrompt(model: Model, player: Player)
	local id = model:GetAttribute("LogId")
	local def = FieldLogs.ById[id]
	local data = DataService.GetData(player)
	if not def or not data then
		return
	end
	local isNew = data.FieldLogs[id] == nil
	if isNew then
		data.FieldLogs[id] = os.time()
		DataService.Replicate(player, "FieldLogs")
		RewardService.Grant(player, { Credits = FieldLogs.RewardCredits }, "Field Log", { TimeOfDay = false, Text = "FIELD LOG" })
		if def.Blueprint then
			data.Blueprints[def.Blueprint] = true
			DataService.Replicate(player, "Blueprints")
		end
		ExplorationService.FieldLogFound:Fire(player, id)
	end
	Net.Get("FieldLogOpened"):FireClient(player, id, isNew)
end

local function hookLog(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		prompt.Triggered:Connect(function(player)
			onLogPrompt(model, player)
		end)
	end
end

function ExplorationService.Init()
	for _, model in CollectionService:GetTagged("FieldLog") do
		hookLog(model)
	end
	CollectionService:GetInstanceAddedSignal("FieldLog"):Connect(hookLog)

	DataService.ProfileLoaded:Connect(function(_, data)
		ensureMapString(data)
	end)

	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in Players:GetPlayers() do
				task.spawn(tickPlayer, player)
			end
		end
	end)
end

return ExplorationService
