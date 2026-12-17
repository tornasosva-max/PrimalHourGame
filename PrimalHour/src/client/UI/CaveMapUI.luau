-- CaveMapUI (v115, round echo map v118): the cave minimap, the "CAVE DISCOVERED" banner and the guardian trophy card.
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
local BLACK = Color3.new(0, 0, 0)

-- v118 look: a round "echo map" that scrolls with you (you stay in the middle). Tunnels are dark
-- stone with a soft glow along their walls in the cave's own crystal colour; the Elder's lair and
-- the exit get pins that stick to the rim when they're off the map.
local RING = 184 -- map diameter (px)
local CELL_PX = 26 -- one maze cell on the map
local TUNNEL = math.floor(Mining.Width / Mining.Cell * CELL_PX + 0.5)

local gui: ScreenGui
local holder: Frame
local title: TextLabel
local view: CanvasGroup
local canvas: Frame
local arrow: Frame
local lairPin: TextLabel
local exitPin: Frame
local depthFill: Frame
local depthText: TextLabel

type Built = {
	Cave: any, Cell: number, Cols: number, Rows: number, Tiles: { [number]: { GuiObject } }, Ores: { [Model]: Frame },
	Saved: string?, Lair: Vector2?, Exit: Vector2, Src: string?,
}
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

local function round(f: GuiObject, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = if r then UDim.new(0, r) else UDim.new(0.5, 0)
	c.Parent = f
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
local function toVec(b: Built, fi: number, fj: number): Vector2
	return Vector2.new(fi * b.Cell, (b.Rows - fj) * b.Cell)
end

local function build(cave): Built?
	local mines = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Mines")
	local folder = mines and mines:FindFirstChild(cave.Id)
	local rows = parseMap(folder)
	if not rows then
		return nil
	end
	canvas:ClearAllChildren()
	for _, f in mates do
		f:Destroy()
	end
	table.clear(mates)
	local cols, nrows = cave.Cols, #rows
	local cell = CELL_PX
	canvas.Size = UDim2.fromOffset(cols * cell, nrows * cell)
	local b: Built = { Cave = cave, Cell = cell, Cols = cols, Rows = nrows, Tiles = {}, Ores = {}, Exit = Vector2.zero, Src = (folder :: Instance):GetAttribute("Map") }
	explored[cave.Id] = nil -- (v159: a new maze every server; the server sends what you've seen of this one)
	-- each piece is drawn twice: a wider glowing "wall" behind, the dark stone floor on top
	local glow = cave.Crystal
	local floorCol = Color3.fromRGB(54, 50, 56):Lerp(cave.Crystal, 0.1)
	local chamberCol = Color3.fromRGB(66, 60, 64):Lerp(cave.Crystal, 0.16)
	local lairCol = Color3.fromRGB(92, 48, 44)
	local EDGE = 3
	local function piece(parts, anchor: Vector2, x: number, y: number, w: number, h: number, color: Color3, r: number?)
		local edge = frame({ AnchorPoint = anchor, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w + EDGE * 2, h + EDGE * 2),
			BackgroundColor3 = glow, BackgroundTransparency = 0.45, ZIndex = 2, Visible = false, Parent = canvas })
		local fill = frame({ AnchorPoint = anchor, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = color, ZIndex = 3, Visible = false, Parent = canvas })
		-- (anchor-aware nudge so the glow sits evenly around the fill)
		edge.Position = UDim2.fromOffset(x + (anchor.X - 0.5) * EDGE * 2, y + (anchor.Y - 0.5) * EDGE * 2)
		if r then
			round(edge, r + EDGE)
			round(fill, r)
		end
		table.insert(parts, edge)
		table.insert(parts, fill)
	end
	local deepest: Vector2? = nil
	for j, r in rows do
		for i = 1, cols do
			local bits = r[i] or 0
			local parts = {}
			local cx, cy = (i - 0.5) * cell, (nrows - j + 0.5) * cell
			local chamber = bit32.band(bits, 4) ~= 0
			local deep = bit32.band(bits, 8) ~= 0
			if chamber then
				piece(parts, Vector2.new(0.5, 0.5), cx, cy, cell + 2, cell + 2, if deep then lairCol else chamberCol, 6)
			else
				piece(parts, Vector2.new(0.5, 0.5), cx, cy, TUNNEL, TUNNEL, floorCol, math.floor(TUNNEL / 2))
			end
			if bit32.band(bits, 1) ~= 0 and i < cols then -- tunnel to the right
				piece(parts, Vector2.new(0, 0.5), cx, cy, cell, TUNNEL, floorCol, nil)
			end
			if bit32.band(bits, 2) ~= 0 and j < nrows then -- tunnel deeper (up on the map)
				piece(parts, Vector2.new(0.5, 1), cx, cy, TUNNEL, cell, floorCol, nil)
			end
			b.Tiles[(j - 1) * cols + i] = parts
			if deep and not deepest then
				deepest = Vector2.new(cx, cy)
			end
		end
	end
	b.Lair = deepest
	local ei = (folder :: Instance):GetAttribute("EntranceI") or math.ceil(cols / 2)
	b.Exit = Vector2.new((ei - 0.5) * cell, nrows * cell + cell * 0.35)
	lairPin.TextColor3 = Color3.fromRGB(255, 120, 90)
	title.Text = string.upper(cave.Name)
	depthFill.BackgroundColor3 = cave.Crystal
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
		-- (v159: the server wipes the saved map when the maze is new, so forget and hide what it forgot)
		table.clear(mem)
		for _, parts in b.Tiles do
			for _, part in parts do
				part.Visible = false
			end
		end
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
			local col = ore and ore.Glow or Color3.new(1, 1, 1)
			d = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = toPx(b, fi, fj), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = col, ZIndex = 5, Parent = canvas })
			round(d)
			UIKit.Stroke(d, col:Lerp(BLACK, 0.6), 1.5, 0)
			b.Ores[m] = d
		end
		d.BackgroundTransparency = if m:GetAttribute("Depleted") then 0.7 else 0
	end
end

-- a pin for something that may be off the map: inside the ring it sits on the spot, outside it
-- slides around the rim pointing the way
local function placePin(pin: GuiObject, at: Vector2?, center: Vector2)
	if not at then
		pin.Visible = false
		return
	end
	pin.Visible = true
	local rel = at - center
	local lim = RING / 2 - 13
	local onEdge = rel.Magnitude > lim
	if onEdge then
		rel = rel.Unit * lim
	end
	pin.Position = UDim2.fromOffset(RING / 2 + rel.X, RING / 2 + rel.Y)
	pin:SetAttribute("Edge", onEdge)
end

local lastFi, lastFj = 0, 0
local function follow()
	local b = built
	if not b or not holder.Visible then
		return
	end
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		lastFi, lastFj = cellOf(b.Cave, root.Position)
	end
	local me = toVec(b, math.clamp(lastFi, 0, b.Cols), math.clamp(lastFj, -0.4, b.Rows))
	canvas.Position = UDim2.fromOffset(math.floor(RING / 2 - me.X + 0.5), math.floor(RING / 2 - me.Y + 0.5))
	local look = workspace.CurrentCamera.CFrame.LookVector
	arrow.Rotation = math.deg(math.atan2(look:Dot(b.Cave.Right), look:Dot(b.Cave.InDir)))
	placePin(lairPin, b.Lair, me)
	placePin(exitPin, b.Exit, me)
	local pulse = 0.5 + 0.5 * math.sin(os.clock() * 4)
	lairPin.TextTransparency = if lairPin:GetAttribute("Edge") then 0.15 * pulse else 0
end

local function update()
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cave = root and Mining.CaveAt(root.Position)
	if not cave or not root then
		holder.Visible = false
		return
	end
	local mines = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Mines")
	local src = mines and mines:FindFirstChild(cave.Id) and mines[cave.Id]:GetAttribute("Map")
	if not built or built.Cave ~= cave or built.Src ~= src then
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
	-- how deep you are, on the way to the lair
	local frac = math.clamp(fj / math.max(1, b.Rows - 0.5), 0, 1)
	depthFill.Size = UDim2.fromScale(frac, 1)
	depthText.Text = if frac > 0.92 then "ELDER'S LAIR" else string.format("DEPTH  %d%%", math.floor(frac * 100 + 0.5))
	-- v116: teammates in the same cave
	for _, other in Players:GetPlayers() do
		local r = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local here = r and Mining.CaveAt(r.Position) == cave
		local f = mates[other]
		if here and r then
			if not f or f.Parent ~= canvas then
				f = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.fromRGB(80, 230, 140), ZIndex = 8, Parent = canvas })
				round(f)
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
		title.Text = string.upper(cave.Name)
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
	-- v141: a glossy card in the cave's colour under a gold ribbon, the name in the title font
	-- the cave's own hue, dark enough for white letters (yellows go muddy when darkened, so a gold
	-- card leans warmer, stays brighter and gets a red ribbon instead of the gold one)
	local h, sat, val = color:ToHSV()
	local yellow = h > 0.09 and h < 0.19
	local maxV = 0.72
	if yellow then
		h -= 0.03
		maxV = 0.86
	end
	local tone = Color3.fromHSV(h, math.min(1, sat * 1.25), math.min(val, maxV))
	local slab = Cartoon.Card(card, tone, { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.5, ZIndex = 30 })
	Cartoon.Ribbon(card, top, if yellow then Cartoon.RED else Color3.fromRGB(235, 160, 30), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(300, 36), ZIndex = 33 })
	Cartoon.TitleText(card, big, 34, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(10, 24), Size = UDim2.new(1, -20, 0, 40), ZIndex = 32 })
	local s = Cartoon.BodyText(card, sub, 15, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset(16, 68), Size = UDim2.new(1, -32, 0, 42), ZIndex = 32 })
	s.TextStrokeColor3 = Cartoon.INK
	s.TextStrokeTransparency = 0.35
	Cartoon.Shine(slab, 2.4, 26)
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
	holder = frame({ Name = "CaveMap", AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(78, 168), Size = UDim2.fromOffset(RING + 16, RING + 62), BackgroundTransparency = 1, Visible = false, Parent = gui })
	local sc = Instance.new("UIScale")
	sc.Scale = if mobile then math.clamp(workspace.CurrentCamera.ViewportSize.Y / 760, 0.55, 0.85) else 1
	sc.Parent = holder
	-- name plate
	local plate = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(RING - 10, 24), BackgroundColor3 = Color3.fromRGB(28, 22, 24), BackgroundTransparency = 0.1, ZIndex = 4, Parent = holder })
	round(plate, 8)
	UIKit.Stroke(plate, INK, 2, 0)
	title = Cartoon.Text(plate, "", 14, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GOLD, Size = UDim2.fromScale(1, 1), ZIndex = 5 })
	-- the round map (a CanvasGroup clips to its rounded corner)
	local ringPos = UDim2.new(0.5, 0, 0, 30)
	local back = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = ringPos, Size = UDim2.fromOffset(RING, RING), BackgroundColor3 = Color3.fromRGB(10, 9, 12), BackgroundTransparency = 0.08, Parent = holder })
	round(back)
	view = Instance.new("CanvasGroup")
	view.AnchorPoint = Vector2.new(0.5, 0)
	view.Position = ringPos
	view.Size = UDim2.fromOffset(RING, RING)
	view.BackgroundTransparency = 1
	view.ZIndex = 2
	view.Parent = holder
	round(view)
	canvas = frame({ BackgroundTransparency = 1, Parent = view })
	-- faint range rings, like an echo-sounder
	for _, k in { 0.33, 0.66 } do
		local ringLine = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(RING * k, RING * k), BackgroundTransparency = 1, ZIndex = 6, Parent = view })
		round(ringLine)
		UIKit.Stroke(ringLine, Color3.fromRGB(255, 255, 255), 1, 0.9)
	end
	-- you: always in the middle, the arrow shows where you're looking
	local you = frame({ Name = "You", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Color3.fromRGB(90, 200, 255), ZIndex = 9, Parent = view })
	round(you)
	UIKit.Stroke(you, Color3.new(1, 1, 1), 2, 0)
	arrow = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 30), BackgroundTransparency = 1, ZIndex = 9, Parent = you })
	local tip = Cartoon.Text(arrow, "▲", 12, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, -0.22), Size = UDim2.fromOffset(14, 12), TextColor3 = Color3.new(1, 1, 1), ZIndex = 10 })
	tip.TextStrokeTransparency = 0
	-- pins: the Elder's lair and the way out
	lairPin = Cartoon.Text(view, "★", 22, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), TextColor3 = Color3.fromRGB(255, 120, 90), ZIndex = 11 })
	lairPin.TextStrokeTransparency = 0
	exitPin = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(34, 15), BackgroundColor3 = Color3.fromRGB(70, 190, 90), ZIndex = 11, Parent = view })
	round(exitPin, 5)
	UIKit.Stroke(exitPin, INK, 1.5, 0)
	Cartoon.Text(exitPin, "EXIT", 10, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 12 })
	-- the rim, drawn over the map
	local rim = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = ringPos, Size = UDim2.fromOffset(RING, RING), BackgroundTransparency = 1, ZIndex = 20, Parent = holder })
	round(rim)
	UIKit.Stroke(rim, INK, 3, 0)
	local inner = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -6, 1, -6), BackgroundTransparency = 1, ZIndex = 20, Parent = rim })
	round(inner)
	UIKit.Stroke(inner, Color3.fromRGB(150, 130, 100), 1.5, 0.3)
	local deeper = Cartoon.Text(rim, "▲ DEEPER", 10, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(70, 14), TextColor3 = Color3.fromRGB(230, 220, 200), ZIndex = 21 })
	deeper.BackgroundTransparency = 0
	deeper.BackgroundColor3 = Color3.fromRGB(28, 22, 24)
	round(deeper, 6)
	-- depth gauge under the map
	local gauge = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, RING + 36), Size = UDim2.fromOffset(RING - 30, 16), BackgroundColor3 = Color3.fromRGB(28, 22, 24), BackgroundTransparency = 0.1, ClipsDescendants = true, ZIndex = 4, Parent = holder })
	round(gauge, 6)
	UIKit.Stroke(gauge, INK, 2, 0)
	depthFill = frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, BackgroundTransparency = 0.35, ZIndex = 5, Parent = gauge })
	round(depthFill, 6)
	depthText = Cartoon.Text(gauge, "", 10, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 6 })
	depthText.TextStrokeTransparency = 0.2

	for _, m in CollectionService:GetTagged("OreNode") do
		indexOre(m)
	end
	CollectionService:GetInstanceAddedSignal("OreNode"):Connect(function(m)
		task.defer(indexOre, m)
	end)
	-- v156 cave RNG: veins get swapped for freshly rolled ones, so drop the old ones
	CollectionService:GetInstanceRemovedSignal("OreNode"):Connect(function(m)
		for _, list in oresByCave do
			local i = table.find(list, m)
			if i then
				table.remove(list, i)
			end
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.15 then
			acc = 0
			update()
		end
	end)
	-- the map scrolls smoothly every frame (cheap: one Position write + two pins)
	RunService.RenderStepped:Connect(follow)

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
