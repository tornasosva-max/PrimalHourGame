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

local Calendar = require(Shared.Modules.Calendar)

local stores: { [string]: OrderedDataStore } = {}
local weeklyStores: { [string]: OrderedDataStore } = {}
local weeklyStoreWeek = 0
local weeklyDisabled = false
local wallMode = "AllTime" -- the mess hall wall alternates between all-time and this week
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

-- This week's value of a weekly stat (0 if the player's stats are from an older week).
local function weeklyValue(data, stat: string): number
	local w = data.WeeklyStats
	if not w or w.Week ~= Calendar.Week() then
		return 0
	end
	return math.floor(w[stat] or 0)
end

local function localBoard(stat: string, weekly: boolean?, positive: boolean?)
	local rows = {}
	for _, p in Players:GetPlayers() do
		local data = DataService.GetData(p)
		if data then
			local v = if weekly then weeklyValue(data, stat) else math.floor(data.Stats[stat] or 0)
			if not (weekly or positive) or v > 0 then
				table.insert(rows, { Name = p.DisplayName, Value = v })
			end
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
				local v = data and math.floor(data.Stats[board.Stat] or 0) or 0
				if data and (v > 0 or not board.Positive) then
					pcall(function()
						store:SetAsync(tostring(p.UserId), v)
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
		latest[board.Id] = rows or localBoard(board.Stat, false, board.Positive)
	end

	-- weekly boards (a fresh OrderedDataStore per week, so last week's top 10 stays readable for prizes)
	local week = Calendar.Week()
	if week ~= weeklyStoreWeek and not weeklyDisabled then
		weeklyStoreWeek = week
		table.clear(weeklyStores)
		for _, board in Quests.WeeklyBoards do
			local ok, store = pcall(function()
				return DataStoreService:GetOrderedDataStore(`PH_LBW_{board.Id}_{week}`)
			end)
			if ok then
				weeklyStores[board.Id] = store
			end
		end
	end
	for _, board in Quests.WeeklyBoards do
		local store = weeklyStores[board.Id]
		local rows
		if store then
			for _, p in Players:GetPlayers() do
				local data = DataService.GetData(p)
				local v = data and weeklyValue(data, board.Stat) or 0
				if v > 0 then
					pcall(function()
						store:SetAsync(tostring(p.UserId), v)
					end)
				end
			end
			local ok, page = pcall(function()
				return store:GetSortedAsync(false, 10):GetCurrentPage()
			end)
			if not ok and string.find(tostring(page), "StudioAccessToApisNotAllowed") then
				weeklyDisabled = true
				table.clear(weeklyStores)
			end
			if ok then
				rows = {}
				for _, entry in page do
					table.insert(rows, { Name = nameOf(tonumber(entry.key) or 0), Value = entry.value })
				end
			end
		end
		latest[board.Id] = rows or localBoard(board.Stat, true)
	end
	ReplicatedStorage:SetAttribute("WeekEndsAt", Calendar.WeekEndsAt())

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
	local weekly = wallMode == "Weekly"
	local boards = if weekly then Quests.WeeklyBoards else Quests.Leaderboards
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = if weekly then Color3.fromRGB(26, 28, 40) else Color3.fromRGB(28, 32, 26)
	bg.Parent = gui
	local header = Instance.new("TextLabel")
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0.07, 0)
	header.Text = if weekly
		then `THIS WEEK  -  resets in {Calendar.Format(Calendar.WeekEndsAt() - os.time())}  -  top 10 win prizes`
		else "ALL-TIME LEGENDS"
	header.TextColor3 = if weekly then Color3.fromRGB(140, 200, 255) else Color3.fromRGB(255, 210, 90)
	header.TextScaled = true
	header.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
	header.Parent = bg
	for i, board in boards do
		local col = Instance.new("Frame")
		col.BackgroundTransparency = 1
		col.Position = UDim2.fromScale((i - 1) / #boards, 0.07)
		col.Size = UDim2.fromScale(1 / #boards, 0.93)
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
	task.spawn(function()
		while true do
			task.wait(15)
			wallMode = if wallMode == "AllTime" then "Weekly" else "AllTime"
			pcall(LeaderboardService.RenderWall)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		task.wait(5)
		Net.Get("Leaderboards"):FireClient(player, latest)
	end)
end

return LeaderboardService
