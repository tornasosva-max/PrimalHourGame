-- CaveMapUI (v115): the cave minimap, the "CAVE DISCOVERED" banner and the guardian trophy card.
--
-- Inside a cave a small map shows the maze as you explore it: tunnels fill in around you, ore you
-- have seen shows as coloured dots, the EXIT is marked at the bottom and the deepest chamber (where
-- the cave's Elder guardian lives) gets a star. Deeper is UP on the map, so walking in = walking up.
-- The maze comes from the cave folder's "Map" attribute (CaveBuilder): one hex digit per cell,
-- bits 1 = open to the next column, 2 = open to the next row, 4 = chamber, 8 = deepest chamber.
-- Explored cells are remembered for this session.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Mining = require(Shared.Config.Mining)
local Net = require(Shared.Modules.Net)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local Device = require(Controllers.Device)
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local Cartoon = require(UI.Cartoon)

local player = Players.LocalPlayer

local CaveMapUI = {}

local INK = Cartoon.INK
local GOLD = Color3.fromRGB(255, 220, 110)
local FLOOR = Color3.fromRGB(150, 135, 120)

local gui: ScreenGui
local holder: Frame
local title: TextLabel
local canvas: Frame
local dot: Frame
local arrow: Frame

type Built = { Cave: any, Cell: number, Cols: number, Rows: number, Tiles: { [number]: { GuiObject } }, Ores: { [Model]: Frame }, Saved: string? }
local built: Built? = nil
local explored: { [string]: { [number]: boolean } } = {}
local seenOre: { [string]: { [Model]: boolean } } = {}
local mates: { [Player]: Frame } = {}

-- v116: ore veins of each cave, kept up to date (no full tag scan every tick)
local oresByCave: { [string]: { Model } } = {}
local function indexOre(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local id = m:GetAttribute("Cave")
	if type(id) ~= "string" then
		return
	end
	local list = oresByCave[id]
	if not list then
		list = {}
		oresByCave[id] = list
	end
	if not table.find(list, m) then
		table.insert(list, m)
	end
end

local function frame(props): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	return f
end

local function parseMap(folder: Instance?): { { number } }?
	local s = folder and folder:GetAttribute("Map")
	if type(s) ~= "string" then
		return nil
	end
	local rows = {}
	for line in string.gmatch(s, "[^/]+") do
		local r = {}
		for i = 1, #line do
			r[i] = tonumber(string.sub(line, i, i), 16) or 0
		end
		table.insert(rows, r)
	end
	return rows
end

-- cave-local float cell coordinates of a world position (i across, j deeper)
local function cellOf(cave, p: Vector3): (number, number)
	local d = p - cave.Base
	return (d:Dot(cave.Right) + cave.HalfW) / Mining.Cell, d:Dot(cave.InDir) / Mining.Cell
end

-- map pixels (deeper = up)
local function toPx(b: Built, fi: number, fj: number): UDim2
	return UDim2.fromOffset(fi * b.Cell, (b.Rows - fj) * b.Cell)
end

local function build(cave): Built?
	local mines = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Mines")
	local folder = mines and mines:FindFirstChild(cave.Id)
	local rows = parseMap(folder)
	if not rows then
		return nil
	end
	for _, c in canvas:GetChildren() do
		if c ~= dot then
			c:Destroy()
		end
	end
	local cols, nrows = cave.Cols, #rows
	local cell = math.floor(math.min(210 / cols, 130 / nrows))
	canvas.Size = UDim2.fromOffset(cols * cell, nrows * cell)
	holder.Size = UDim2.fromOffset(cols * cell + 20, nrows * cell + 52)
	local b: Built = { Cave = cave, Cell = cell, Cols = cols, Rows = nrows, Tiles = {}, Ores = {} }
	local tile = math.max(3, math.floor(cell * 0.6))
	local deepest = nil
	for j, r in rows do
		for i = 1, cols do
			local bits = r[i] or 0
			local parts = {}
			local cx, cy = (i - 0.5) * cell, (nrows - j + 0.5) * cell
			local chamber = bit32.band(bits, 4) ~= 0
			local deep = bit32.band(bits, 8) ~= 0
			local color = if deep then Color3.fromRGB(200, 120, 90) elseif chamber then Color3.fromRGB(170, 150, 125) else FLOOR
			local size = if chamber then cell + 1 else tile
			table.insert(parts, frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(size, size), BackgroundColor3 = color, ZIndex = 3, Visible = false, Parent = canvas }))
			if bit32.band(bits, 1) ~= 0 and i < cols then -- tunnel to the right
				table.insert(parts, frame({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(cell, tile), BackgroundColor3 = FLOOR, ZIndex = 3, Visible = false, Parent = canvas }))
			end
			if bit32.band(bits, 2) ~= 0 and j < nrows then -- tunnel deeper (up on the map)
				table.insert(parts, frame({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(tile, cell), BackgroundColor3 = FLOOR, ZIndex = 3, Visible = false, Parent = canvas }))
			end
			b.Tiles[(j - 1) * cols + i] = parts
			if deep and not deepest then
				deepest = { cx, cy }
			end
		end
	end
	-- the Elder's lair (always shown, so you know where the goal is)
	if deepest then
		local star = Cartoon.Text(canvas, "★", math.max(14, cell), { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(deepest[1], deepest[2]), Size = UDim2.fromOffset(cell * 2, cell * 2), TextColor3 = Color3.fromRGB(255, 110, 80), ZIndex = 6 })
		star.Name = "Lair"
	end
	-- the exit, under the entrance column
	local ei = (folder :: Instance):GetAttribute("EntranceI") or math.ceil(cols / 2)
	local exit = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset((ei - 0.5) * cell, nrows * cell - 2), Size = UDim2.fromOffset(math.max(30, cell * 2.4), 14), BackgroundColor3 = Color3.fromRGB(70, 190, 90), ZIndex = 6, Parent = canvas })
	UIKit.Corner(exit, 4)
	UIKit.Stroke(exit, INK, 1.5, 0)
	Cartoon.Text(exit, "EXIT", 11, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 7 })
	title.Text = cave.Name
	return b
end

local function reveal(b: Built, fi: number, fj: number)
	local mem = explored[b.Cave.Id]
	if not mem then
		mem = {}
		explored[b.Cave.Id] = mem
	end
	-- v116: cells saved on the server (data.Mining.Explored) from earlier visits
	local saved = ((ClientData.Get("Mining") or {}).Explored or {})[b.Cave.Id]
	if type(saved) == "string" and saved ~= b.Saved then
		b.Saved = saved
		for idx = 1, #saved do
			if string.byte(saved, idx) == 49 then
				mem[idx] = true
			end
		end
	end
	local ci, cj = math.floor(fi) + 1, math.floor(fj) + 1
	for dj = -1, 1 do
		for di = -1, 1 do
			local i, j = ci + di, cj + dj
			if i >= 1 and i <= b.Cols and j >= 1 and j <= b.Rows then
				local idx = (j - 1) * b.Cols + i
				if not mem[idx] then
					mem[idx] = true
				end
			end
		end
	end
	for idx in mem do
		for _, part in b.Tiles[idx] or {} do
			part.Visible = true
		end
	end
end

local function updateOres(b: Built, pos: Vector3)
	local seen = seenOre[b.Cave.Id]
	if not seen then
		seen = {}
		seenOre[b.Cave.Id] = seen
	end
	for _, m in oresByCave[b.Cave.Id] or {} do
		if m.PrimaryPart and not seen[m] and ((m.PrimaryPart.Position - pos).Magnitude < 50 or m:GetAttribute("Sniffed")) then
			seen[m] = true
		end
	end
	for m in seen do
		local d = b.Ores[m]
		if not m.Parent or not m.PrimaryPart then
			seen[m] = nil
			if d then
				d:Destroy()
				b.Ores[m] = nil
			end
			continue
		end
		if not d then
			local ore = Mining.Ores[m:GetAttribute("OreId") or ""]
			local fi, fj = cellOf(b.Cave, m.PrimaryPart.Position)
			d = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = toPx(b, fi, fj), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = ore and ore.Glow or Color3.new(1, 1, 1), ZIndex = 5, Parent = canvas })
			UIKit.Corner(d, 3)
			UIKit.Stroke(d, INK, 1, 0.2)
			b.Ores[m] = d
		end
		d.BackgroundTransparency = if m:GetAttribute("Depleted") then 0.75 else 0
	end
end

local function update()
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cave = root and Mining.CaveAt(root.Position)
	if not cave or not root then
		holder.Visible = false
		return
	end
	if not built or built.Cave ~= cave then
		built = build(cave)
	end
	local b = built
	if not b then
		holder.Visible = false
		return
	end
	holder.Visible = true
	local fi, fj = cellOf(cave, root.Position)
	reveal(b, fi, fj)
	updateOres(b, root.Position)
	dot.Position = toPx(b, math.clamp(fi, 0, b.Cols), math.clamp(fj, -0.4, b.Rows))
	local look = workspace.CurrentCamera.CFrame.LookVector
	local dx, dy = look:Dot(cave.Right), look:Dot(cave.InDir)
	arrow.Rotation = math.deg(math.atan2(dx, dy))
	-- v116: teammates in the same cave
	for _, other in Players:GetPlayers() do
		local r = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local here = r and Mining.CaveAt(r.Position) == cave
		local f = mates[other]
		if here and r then
			if not f or f.Parent ~= canvas then
				f = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = Color3.fromRGB(80, 230, 140), ZIndex = 8, Parent = canvas })
				UIKit.Corner(f, 5)
				UIKit.Stroke(f, INK, 1.5, 0)
				mates[other] = f
			end
			local oi, oj = cellOf(cave, r.Position)
			f.Position = toPx(b, math.clamp(oi, 0, b.Cols), math.clamp(oj, -0.4, b.Rows))
		elseif f then
			f:Destroy()
			mates[other] = nil
		end
	end
	for p, f in mates do
		if not p.Parent then
			f:Destroy()
			mates[p] = nil
		end
	end
	-- v116: Crystal Bloom in this cave
	local blooming = ReplicatedStorage:GetAttribute("BloomCave") == cave.Id and workspace:GetServerTimeNow() < (ReplicatedStorage:GetAttribute("BloomUntil") or 0)
	if blooming then
		local left = math.max(0, math.floor((ReplicatedStorage:GetAttribute("BloomUntil") - workspace:GetServerTimeNow())))
		title.Text = string.format("BLOOM! %d:%02d", left // 60, left % 60)
		title.TextColor3 = cave.Crystal:Lerp(Color3.new(1, 1, 1), 0.2 + 0.3 * math.abs(math.sin(os.clock() * 3)))
	else
		title.Text = cave.Name
		title.TextColor3 = GOLD
	end
end

-- Banners -------------------------------------------------------------------------------------------------

local showBanner: (string, string, string, Color3, number) -> ()
-- v117: banners queue up (entering a lair can unlock the lift and finish discovery at once) and wait
-- for the Elder entrance cutscene to finish, so they never stack on top of each other
local bannerQueue = {}
local bannerBusy = false
local function banner(top: string, big: string, sub: string, color: Color3, seconds: number)
	table.insert(bannerQueue, { top, big, sub, color, seconds })
	if bannerBusy then
		return
	end
	bannerBusy = true
	task.spawn(function()
		while #bannerQueue > 0 do
			local State = require(Controllers.State)
			local waited = 0
			while State.Cinematic and waited < 8 do
				waited += task.wait(0.2)
			end
			local b = table.remove(bannerQueue, 1)
			showBanner(b[1], b[2], b[3], b[4], b[5])
			task.wait(b[5] + 0.4)
		end
		bannerBusy = false
	end)
end

function showBanner(top: string, big: string, sub: string, color: Color3, seconds: number)
	local card = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.fromOffset(520, 120), BackgroundTransparency = 1, ZIndex = 30, Parent = gui })
	local sc = Instance.new("UIScale")
	sc.Scale = 0.2
	sc.Parent = card
	local fit = math.clamp(workspace.CurrentCamera.ViewportSize.X / 620, 0.55, 1)
	TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = fit }):Play()
	Cartoon.Slab(card, color:Lerp(Color3.fromRGB(40, 32, 30), 0.55), 0.5).ZIndex = 30
	Cartoon.Text(card, top, 15, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GOLD, Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 18), ZIndex = 32 })
	Cartoon.Text(card, big, 32, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.45), Position = UDim2.fromOffset(10, 30), Size = UDim2.new(1, -20, 0, 38), ZIndex = 32 })
	local s = Cartoon.Text(card, sub, 14, { TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, TextColor3 = Color3.fromRGB(235, 228, 210), Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 0, 40), ZIndex = 32 })
	s.TextStrokeTransparency = 0.3
	require(Controllers.SfxController).Fx("LevelUp", nil, 0.55, 0.9, 120)
	task.delay(seconds, function()
		TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		Debris:AddItem(card, 0.35)
	end)
end

function CaveMapUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_CaveMap"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.Parent = player:WaitForChild("PlayerGui")

	-- top left, just right of the menu buttons column and under the quest / tutorial card
	local mobile = Device.IsMobile()
	holder = frame({ Name = "CaveMap", AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(78, 168), Size = UDim2.fromOffset(230, 170), BackgroundColor3 = Color3.fromRGB(32, 26, 30), BackgroundTransparency = 0.2, Visible = false, Parent = gui })
	UIKit.Corner(holder, 12)
	UIKit.Stroke(holder, INK, 2.5, 0)
	local sc = Instance.new("UIScale")
	sc.Scale = if mobile then math.clamp(workspace.CurrentCamera.ViewportSize.Y / 700, 0.6, 0.9) else 1
	sc.Parent = holder
	title = Cartoon.Text(holder, "", 14, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GOLD, Position = UDim2.fromOffset(6, 4), Size = UDim2.new(1, -12, 0, 18) })
	canvas = frame({ Position = UDim2.fromOffset(10, 24), Size = UDim2.fromOffset(200, 120), BackgroundColor3 = Color3.fromRGB(18, 14, 18), BackgroundTransparency = 0.1, ClipsDescendants = false, Parent = holder })
	UIKit.Corner(canvas, 6)
	dot = frame({ Name = "You", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Color3.fromRGB(90, 200, 255), ZIndex = 9, Parent = canvas })
	UIKit.Corner(dot, 6)
	UIKit.Stroke(dot, Color3.new(1, 1, 1), 2, 0)
	arrow = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, ZIndex = 9, Parent = dot })
	local tip = Cartoon.Text(arrow, "▲", 12, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, -0.2), Size = UDim2.fromOffset(14, 12), TextColor3 = Color3.new(1, 1, 1), ZIndex = 10 })
	tip.TextStrokeTransparency = 0

	for _, m in CollectionService:GetTagged("OreNode") do
		indexOre(m)
	end
	CollectionService:GetInstanceAddedSignal("OreNode"):Connect(function(m)
		task.defer(indexOre, m)
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.15 then
			acc = 0
			update()
		end
	end)

	Net.Get("MiningEvent").OnClientEvent:Connect(function(kind, data)
		data = if type(data) == "table" then data else {}
		local cave = Mining.CaveById[data.Cave or ""]
		if not cave then
			return
		end
		if kind == "Discovered" then
			local g = cave.Guardian
			banner("CAVE DISCOVERED!" .. (if data.Credits then `   +{data.Credits} CR` else ""), cave.Name,
				if g then `The {g.Name} guards the deepest chamber (★ on your map). Beat it to win the {g.Trophy}!` else "Explore it for rare ore!",
				cave.Crystal, 5.5)
		elseif kind == "LiftUnlocked" then
			banner("DEEP LIFT UNLOCKED!", cave.Name,
				"A lift waits right here. Next time, ride it down from the Pickaxe Stand (GEAR tab) and skip the long walk!",
				cave.Crystal, 6)
		elseif kind == "Trophy" then
			banner(`TROPHY WON!   +{data.Credits or 0} CR`, string.upper(data.Trophy or "TROPHY"),
				`You beat the {data.Name}! Rare ore went to your materials. You have {data.Count or 1} of these. It comes back in a while.`,
				GOLD, 6)
		end
	end)
end

return CaveMapUI
