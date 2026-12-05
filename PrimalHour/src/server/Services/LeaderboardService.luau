-- LeaderboardService: global top-10 boards (OrderedDataStores) shown on the mess hall
-- wall and in the tablet. Falls back to the players in this server when DataStores are
-- unavailable (e.g. Studio without API access).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Config.Quests)
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)

local LeaderboardService = {}

local stores: { [string]: OrderedDataStore } = {}
local nameCache: { [number]: string } = {}
local latest: { [string]: { { Name: string, Value: number } } } = {}

local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		nameCache[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	nameCache[userId] = if ok then name else ("Ranger " .. userId)
	return nameCache[userId]
end

local function localBoard(stat: string)
	local rows = {}
	for _, p in Players:GetPlayers() do
		local data = DataService.GetData(p)
		if data then
			table.insert(rows, { Name = p.DisplayName, Value = math.floor(data.Stats[stat] or 0) })
		end
	end
	table.sort(rows, function(a, b)
		return a.Value > b.Value
	end)
	return rows
end

local function refresh()
	for _, board in Quests.Leaderboards do
		local store = stores[board.Id]
		local rows
		if store then
			for _, p in Players:GetPlayers() do
				local data = DataService.GetData(p)
				if data then
					pcall(function()
						store:SetAsync(tostring(p.UserId), math.floor(data.Stats[board.Stat] or 0))
					end)
				end
			end
			local ok, page = pcall(function()
				return store:GetSortedAsync(false, 10):GetCurrentPage()
			end)
			if not ok and string.find(tostring(page), "StudioAccessToApisNotAllowed") then
				stores[board.Id] = nil -- Studio without API access: use the local board from now on
			end
			if ok then
				rows = {}
				for _, entry in page do
					table.insert(rows, { Name = nameOf(tonumber(entry.key) or 0), Value = entry.value })
				end
			end
		end
		latest[board.Id] = rows or localBoard(board.Stat)
	end
	Net.Get("Leaderboards"):FireAllClients(latest)
	LeaderboardService.RenderWall()
end

-- Mess hall wall: four columns drawn on a SurfaceGui.
function LeaderboardService.RenderWall()
	local world = workspace:FindFirstChild("World")
	local outpost = world and world:FindFirstChild("Outpost")
	local wall: BasePart? = nil
	for _, d in (outpost and outpost:GetDescendants() or {}) do
		if d:IsA("BasePart") and d:GetAttribute("Leaderboard") then
			wall = d
			break
		end
	end
	if not wall then
		return
	end
	local gui = wall:FindFirstChild("Boards") :: SurfaceGui?
	if not gui then
		gui = Instance.new("SurfaceGui")
		gui.Name = "Boards"
		local faceName = wall:GetAttribute("BoardFace")
		gui.Face = if type(faceName) == "string" and (Enum.NormalId :: any)[faceName] then (Enum.NormalId :: any)[faceName] else Enum.NormalId.Left
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.Parent = wall
	end
	gui:ClearAllChildren()
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(28, 32, 26)
	bg.Parent = gui
	for i, board in Quests.Leaderboards do
		local col = Instance.new("Frame")
		col.BackgroundTransparency = 1
		col.Position = UDim2.fromScale((i - 1) / #Quests.Leaderboards, 0)
		col.Size = UDim2.fromScale(1 / #Quests.Leaderboards, 1)
		col.Parent = bg
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.new(1, 0, 0.12, 0)
		title.Text = board.Title
		title.TextColor3 = Color3.fromRGB(255, 122, 26)
		title.TextScaled = true
		title.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
		title.Parent = col
		for r, row in latest[board.Id] or {} do
			if r > 10 then
				break
			end
			local line = Instance.new("TextLabel")
			line.BackgroundTransparency = 1
			line.Position = UDim2.new(0.04, 0, 0.12 + (r - 1) * 0.085, 0)
			line.Size = UDim2.new(0.92, 0, 0.08, 0)
			line.Text = `{r}. {row.Name}  {row.Value}{board.Suffix}`
			line.TextXAlignment = Enum.TextXAlignment.Left
			line.TextColor3 = if r == 1 then Color3.fromRGB(255, 210, 90) else Color3.fromRGB(230, 232, 220)
			line.TextScaled = true
			line.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Regular)
			line.Parent = col
		end
	end
end

function LeaderboardService.Refresh()
	refresh()
end

function LeaderboardService.Get()
	return latest
end

function LeaderboardService.Init()
	for _, board in Quests.Leaderboards do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore("PH_LB_" .. board.Id)
		end)
		if ok then
			stores[board.Id] = store
		end
	end
	task.spawn(function()
		task.wait(10)
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn("[Leaderboards]", err)
			end
			task.wait(Quests.LeaderboardRefresh)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		task.wait(5)
		Net.Get("Leaderboards"):FireClient(player, latest)
	end)
end

return LeaderboardService
