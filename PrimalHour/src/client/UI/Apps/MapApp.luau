-- MapApp: field-survey map. Topographic contour bands colored by biome, static
-- "NO SIGNAL" noise over unexplored cells, icons for the outpost, landmarks,
-- supply drops (pins), teammates and you.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local BiomesConfig = require(Shared.Config.Biomes)
local Landmarks = require(Shared.Config.Landmarks)
local FieldLogs = require(Shared.Config.FieldLogs)
local WorldConfig = require(Shared.Config.World)
local WorldShape = require(Shared.Modules.WorldShape)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local Theme = UIKit.Theme

local MapApp = {}

local RES = WorldConfig.Map.TerrainResolution
local GRID = WorldConfig.Map.Grid
local HALF = WorldShape.Half
local MAP_SIZE = 500

local fogCells: { Frame } = {}
local revealed = ""
local iconLayer: Frame
local playerArrow: Frame
local legend: Frame
local statsLabel: TextLabel
local pinIcons: { [Instance]: Frame } = {}
local teammateIcons: { [Player]: Frame } = {}
local landmarkIcons: { [string]: { Frame: Frame, Def: any } } = {}
local caveIcons: { [string]: any } = {}
local lockIcons: { [string]: Frame } = {} -- v138: [biome] = lock badge on biomes you haven't opened
local heartbeat: RBXScriptConnection?

local Levels = require(Shared.Config.Levels)

-- v138: is this biome open for me (Explorer Level / kept from before / The Fracture)?
local function biomeOpen(biome: string): boolean
	if biome == "Outpost" or biome == "Fernwood" then
		return true
	end
	for b in string.gmatch(Players.LocalPlayer:GetAttribute("OpenBiomes") or "", "[^,]+") do
		if b == biome then
			return true
		end
	end
	return Players.LocalPlayer:GetAttribute("OpenBiomes") == nil -- (not loaded yet: no locks)
end

local function lockText(biome: string): string
	return if biome == "Fracture" then "MAGMA BOSS" else `LV {Levels.Biomes[biome] or "?"}`
end

local function worldToMap(x: number, z: number): UDim2
	return UDim2.fromScale((x + HALF) / (2 * HALF), (z + HALF) / (2 * HALF))
end

local function isRevealed(x: number, z: number): boolean
	if #revealed ~= GRID * GRID then
		return false
	end
	local cx = math.clamp(math.floor((x + HALF) / (2 * HALF) * GRID), 0, GRID - 1)
	local cz = math.clamp(math.floor((z + HALF) / (2 * HALF) * GRID), 0, GRID - 1)
	return string.byte(revealed, cz * GRID + cx + 1) == 49
end

local function buildTerrain(canvas: Frame)
	-- Heights first, so contour lines can compare neighbours.
	local heights = table.create(RES * RES)
	local step = 2 * HALF / RES
	for j = 0, RES - 1 do
		for i = 0, RES - 1 do
			local x = -HALF + (i + 0.5) * step
			local z = -HALF + (j + 0.5) * step
			heights[j * RES + i + 1] = WorldShape.Height(x, z)
		end
		if j % 16 == 0 then
			task.wait()
		end
	end
	local BAND = 14
	for j = 0, RES - 1 do
		for i = 0, RES - 1 do
			local x = -HALF + (i + 0.5) * step
			local z = -HALF + (j + 0.5) * step
			local h = heights[j * RES + i + 1]
			local band = math.floor(h / BAND)
			local biome = WorldShape.BiomeAt(x, z)
			local base = BiomesConfig.List[biome].MapColor
			local water = WorldShape.WaterLevel(x, z, h)
			local color
			if water then
				color = Color3.fromRGB(46, 96, 120)
			else
				local edge = math.max(math.abs(x), math.abs(z)) / HALF
				if edge > 0.88 and h > 60 then
					base = Color3.fromRGB(70, 68, 64)
				end
				color = base:Lerp(Color3.new(1, 1, 1), (band % 2) * 0.08):Lerp(Color3.new(0, 0, 0), math.clamp(0.25 - h / 600, 0, 0.25))
				-- contour line where the band changes to the right or below
				local right = heights[j * RES + math.min(i + 1, RES - 1) + 1]
				local below = heights[math.min(j + 1, RES - 1) * RES + i + 1]
				if math.floor(right / BAND) ~= band or math.floor(below / BAND) ~= band then
					color = color:Lerp(Color3.fromRGB(20, 22, 18), 0.45)
				end
			end
			local cell = Instance.new("Frame")
			cell.BorderSizePixel = 0
			cell.BackgroundColor3 = color
			cell.Position = UDim2.fromScale(i / RES, j / RES)
			cell.Size = UDim2.new(1 / RES, 1, 1 / RES, 1)
			cell.Parent = canvas
		end
		if j % 8 == 0 then
			task.wait()
		end
	end
end

local function buildFog(canvas: Frame)
	local fog = Instance.new("Frame")
	fog.Name = "Fog"
	fog.BackgroundTransparency = 1
	fog.Size = UDim2.fromScale(1, 1)
	fog.ZIndex = 5
	fog.Parent = canvas
	for j = 0, GRID - 1 do
		for i = 0, GRID - 1 do
			local cell = Instance.new("Frame")
			cell.BorderSizePixel = 0
			cell.BackgroundColor3 = Color3.fromRGB(40, 42, 38)
			cell.Position = UDim2.fromScale(i / GRID, j / GRID)
			cell.Size = UDim2.new(1 / GRID, 1, 1 / GRID, 1)
			cell.ZIndex = 5
			cell.Parent = fog
			fogCells[j * GRID + i + 1] = cell
		end
	end
	-- Tiled NO SIGNAL labels (hidden when their area is explored)
	for j = 0, 3 do
		for i = 0, 3 do
			local label = UIKit.Label({
				Name = "NoSignal",
				Text = "NO SIGNAL",
				TextColor3 = Color3.fromRGB(170, 176, 160),
				TextTransparency = 0.45,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromScale(i / 4, j / 4 + 0.11),
				Size = UDim2.fromScale(1 / 4, 0.03),
				ZIndex = 6,
				Parent = fog,
			})
			label:SetAttribute("CellX", i * 8 + 4)
			label:SetAttribute("CellZ", j * 8 + 4)
		end
	end
	return fog
end

local function applyFog(fog: Frame)
	for i, cell in fogCells do
		local open = #revealed == GRID * GRID and string.byte(revealed, i) == 49
		cell.Visible = not open
	end
	for _, label in fog:GetChildren() do
		if label.Name == "NoSignal" then
			local i = label:GetAttribute("CellZ") * GRID + label:GetAttribute("CellX") + 1
			label.Visible = not (#revealed == GRID * GRID and string.byte(revealed, i) == 49)
		end
	end
end

local function icon(parent: Instance, shape: string, color: Color3, size: number, z: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z or 10
	f.Parent = parent
	if shape == "Circle" then
		UIKit.Corner(f, size)
	elseif shape == "Diamond" then
		f.Rotation = 45
		UIKit.Corner(f, 2)
	end
	UIKit.Stroke(f, Color3.fromRGB(15, 15, 15), 1.5, 0.1)
	return f
end

local function buildIcons(canvas: Frame)
	iconLayer = Instance.new("Frame")
	iconLayer.BackgroundTransparency = 1
	iconLayer.Size = UDim2.fromScale(1, 1)
	iconLayer.ZIndex = 10
	iconLayer.Parent = canvas

	local outpost = icon(iconLayer, "Square", Theme.Accent, 14, 11)
	outpost.Position = worldToMap(0, 900)
	UIKit.Label({ Text = "OUTPOST", TextSize = 11, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(80, 12), ZIndex = 11, Parent = outpost })

	-- v107 fishing huts
	for _, spot in require(Shared.Config.Fishing).Spots do
		local color = if spot.Id == "Lava" then Color3.fromRGB(255, 120, 40) else Color3.fromRGB(70, 170, 240)
		local f = icon(iconLayer, "Circle", color, 13, 11)
		f.Position = worldToMap(spot.Pos.X, spot.Pos.Y)
		local pic = Instance.new("ImageLabel")
		pic.BackgroundTransparency = 1
		pic.AnchorPoint = Vector2.new(0.5, 0.5)
		pic.Position = UDim2.fromScale(0.5, 0.5)
		pic.Size = UDim2.fromOffset(22, 22)
		pic.ZIndex = 12
		require(Shared.Config.Icons).ItemImage(pic, if spot.Id == "Lava" then "LavaFishing" else "Fishing")
		pic.Parent = f
		UIKit.Label({ Text = spot.Name, TextSize = 10, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 4), Size = UDim2.fromOffset(90, 12), ZIndex = 11, Parent = f })
	end

	-- v115 caves: a dark mouth icon at every cave entrance, lit up in the cave's colour once found
	for _, cave in require(Shared.Config.Mining).Caves do
		local f = icon(iconLayer, "Circle", Color3.fromRGB(60, 56, 58), 14, 11)
		f.Position = worldToMap(cave.Entrance.X, cave.Entrance.Z)
		local mark = UIKit.Label({ Name = "Mark", Text = "?", TextSize = 11, TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 12, Parent = f })
		local label = UIKit.Label({ Name = "Label", Text = "CAVE ?", TextSize = 10, TextColor3 = Color3.fromRGB(170, 165, 160), TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 3), Size = UDim2.fromOffset(120, 12), ZIndex = 12, Parent = f })
		caveIcons[cave.Id] = { Frame = f, Cave = cave, Mark = mark, Label = label }
	end

	for _, def in Landmarks do
		local f = icon(iconLayer, "Diamond", Color3.fromRGB(120, 120, 110), 10, 11)
		f.Position = worldToMap(def.Pos.X, def.Pos.Y)
		UIKit.Label({ Name = "Label", Text = "", TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 3), Size = UDim2.fromOffset(120, 12), Rotation = -45, ZIndex = 12, Parent = f })
		landmarkIcons[def.Id] = { Frame = f, Def = def }
	end

	-- v138 a lock badge in the middle of every biome you haven't opened yet
	for biome in Levels.Biomes do
		local b = BiomesConfig.List[biome]
		if b and biome ~= "Outpost" and biome ~= "Fernwood" then
			local color = Levels.BiomeColors[biome] or Theme.Accent
			local badge = Instance.new("Frame")
			badge.Name = "Lock_" .. biome
			badge.AnchorPoint = Vector2.new(0.5, 0.5)
			badge.Position = worldToMap(b.Center.X, b.Center.Y)
			badge.Size = UDim2.fromOffset(34, 34)
			badge.BackgroundColor3 = Color3.fromRGB(24, 20, 16)
			badge.BackgroundTransparency = 0.15
			badge.ZIndex = 16
			badge.Parent = iconLayer
			UIKit.Corner(badge, 17)
			UIKit.Stroke(badge, color, 2, 0)
			local lock = Instance.new("ImageLabel")
			lock.BackgroundTransparency = 1
			lock.AnchorPoint = Vector2.new(0.5, 0.5)
			lock.Position = UDim2.fromScale(0.5, 0.5)
			lock.Size = UDim2.fromOffset(24, 24)
			lock.ZIndex = 17
			require(Shared.Config.Icons).UIImage(lock, "Lock")
			lock.Parent = badge
			local tag = UIKit.Label({ Text = lockText(biome), FontFace = Theme.Display, TextSize = 12, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(90, 14), ZIndex = 17, Parent = badge })
			tag.TextStrokeTransparency = 0.2
			lockIcons[biome] = badge
		end
	end

	-- You: arrow made of a rotated square + nose
	playerArrow = Instance.new("Frame")
	playerArrow.AnchorPoint = Vector2.new(0.5, 0.5)
	playerArrow.Size = UDim2.fromOffset(16, 16)
	playerArrow.BackgroundTransparency = 1
	playerArrow.ZIndex = 20
	playerArrow.Parent = iconLayer
	local dot = icon(playerArrow, "Circle", Color3.new(1, 1, 1), 12, 20)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	local nose = icon(playerArrow, "Diamond", Theme.Accent, 7, 21)
	nose.Position = UDim2.new(0.5, 0, 0, -3)
end

local function updateLandmarkIcons()
	local found = ClientData.Get("Landmarks") or {}
	for id, entry in landmarkIcons do
		local discovered = found[id] ~= nil
		local x, z = entry.Def.Pos.X, entry.Def.Pos.Y
		entry.Frame.Visible = discovered or isRevealed(x, z)
		entry.Frame.BackgroundColor3 = if discovered then Theme.Accent else Color3.fromRGB(120, 120, 110)
		entry.Frame.Label.Text = if discovered then entry.Def.Name else "?"
	end
end

local function updateCaveIcons()
	local found = (ClientData.Get("Mining") or {}).Found or {}
	for id, entry in caveIcons do
		local known = found[id] ~= nil
		entry.Frame.Visible = known or isRevealed(entry.Cave.Entrance.X, entry.Cave.Entrance.Z)
		entry.Frame.BackgroundColor3 = if known then entry.Cave.Crystal else Color3.fromRGB(60, 56, 58)
		entry.Mark.Text = if known then "▼" else "?"
		entry.Label.Text = if known then entry.Cave.Name else "CAVE ?"
		entry.Label.TextColor3 = if known then entry.Cave.Crystal:Lerp(Color3.new(1, 1, 1), 0.4) else Color3.fromRGB(170, 165, 160)
	end
end

local function updateLockIcons()
	for biome, badge in lockIcons do
		local b = BiomesConfig.List[biome]
		-- (The Fracture stays a secret until you've seen it or opened it)
		badge.Visible = not biomeOpen(biome) and not (b.Secret and not isRevealed(b.Center.X, b.Center.Y))
	end
end

local function updateLegend()
	updateLockIcons()
	for _, child in legend:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local order = { "Outpost", "Fernwood", "Riverbend", "TarPits", "Redstone", "Mirelight", "Cinder", "Fracture" }
	for i, name in order do
		local b = BiomesConfig.List[name]
		local known = isRevealed(b.Center.X, b.Center.Y)
		if b.Secret and not known then
			continue
		end
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 22)
		row.LayoutOrder = i
		row.Parent = legend
		local swatch = Instance.new("Frame")
		swatch.BackgroundColor3 = if known then b.MapColor else Color3.fromRGB(60, 62, 58)
		swatch.Size = UDim2.fromOffset(14, 14)
		swatch.Position = UDim2.fromOffset(0, 4)
		swatch.Parent = row
		UIKit.Corner(swatch, 3)
		-- v138: locked biomes say what opens them
		local open = biomeOpen(name)
		local text = if known then b.DisplayName else "UNKNOWN REGION"
		if not open then
			text ..= `  ·  LOCKED ({lockText(name)})`
		end
		UIKit.Label({ Text = text, TextSize = 13, TextColor3 = if not open then Color3.fromRGB(255, 190, 90) elseif known then Theme.Text else Theme.TextDim, Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -22, 1, 0), Parent = row })
	end
	local lm, logs = 0, 0
	for _ in ClientData.Get("Landmarks") or {} do
		lm += 1
	end
	for _ in ClientData.Get("FieldLogs") or {} do
		logs += 1
	end
	statsLabel.Text = `LANDMARKS  {lm}/{#Landmarks}\nFIELD LOGS {logs}/{FieldLogs.Total}`
end

local function pinVisible(pin: Instance): boolean
	local publicUntil = pin:GetAttribute("PublicUntil")
	if publicUntil and workspace:GetServerTimeNow() > publicUntil then
		return Players.LocalPlayer:GetAttribute("VIP") == true
	end
	return true
end

local function updateDynamic()
	local player = Players.LocalPlayer
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		playerArrow.Position = worldToMap(root.Position.X, root.Position.Z)
		local look = workspace.CurrentCamera.CFrame.LookVector
		playerArrow.Rotation = math.deg(math.atan2(look.X, -look.Z))
	end
	-- teammates
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local r = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local f = teammateIcons[other]
			if r then
				if not f then
					f = icon(iconLayer, "Circle", Color3.fromRGB(60, 210, 200), 9, 15)
					teammateIcons[other] = f
				end
				f.Position = worldToMap(r.Position.X, r.Position.Z)
			elseif f then
				f:Destroy()
				teammateIcons[other] = nil
			end
		end
	end
	for p, f in teammateIcons do
		if p.Parent == nil then
			f:Destroy()
			teammateIcons[p] = nil
		end
	end
	-- v116: a blooming cave pulses on the map
	local bloom = ReplicatedStorage:GetAttribute("BloomCave")
	local blooming = bloom and workspace:GetServerTimeNow() < (ReplicatedStorage:GetAttribute("BloomUntil") or 0)
	for id, entry in caveIcons do
		local on = blooming and id == bloom
		if on then
			entry.Frame.Visible = true
			entry.Frame.Size = UDim2.fromOffset(14 + 6 * math.abs(math.sin(os.clock() * 4)), 14 + 6 * math.abs(math.sin(os.clock() * 4)))
			entry.Label.Text = "CRYSTAL BLOOM: " .. entry.Cave.Name
			entry.Frame:SetAttribute("Bloom", true)
		elseif entry.Frame:GetAttribute("Bloom") then
			entry.Frame:SetAttribute("Bloom", nil)
			entry.Frame.Size = UDim2.fromOffset(14, 14)
			updateCaveIcons()
		end
	end
	-- pins
	local pins = ReplicatedStorage:FindFirstChild("MapPins")
	local seen = {}
	if pins then
		for _, pin in pins:GetChildren() do
			seen[pin] = true
			local f = pinIcons[pin]
			if not f then
				local color = pin:GetAttribute("Color")
				f = icon(iconLayer, "Square", if typeof(color) == "Color3" then color else Color3.fromRGB(255, 80, 40), if pin:GetAttribute("Kind") == "Camp" then 10 else 12, 14)
				pinIcons[pin] = f
			end
			local pos = pin:GetAttribute("Position")
			if typeof(pos) == "Vector3" then
				f.Position = worldToMap(pos.X, pos.Z)
			end
			f.Visible = pinVisible(pin)
			if pin:GetAttribute("Kind") == "Camp" then
				f.BackgroundTransparency = 0.05 -- camps are steady; events pulse
			else
				f.BackgroundTransparency = 0.2 + 0.3 * math.abs(math.sin(os.clock() * 4))
			end
		end
	end
	for pin, f in pinIcons do
		if not seen[pin] then
			f:Destroy()
			pinIcons[pin] = nil
		end
	end
end

function MapApp.Build(container: Frame)
	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.BackgroundColor3 = Color3.fromRGB(30, 32, 28)
	canvas.BorderSizePixel = 0
	canvas.Position = UDim2.fromOffset(14, 14)
	canvas.Size = UDim2.fromOffset(MAP_SIZE, MAP_SIZE)
	canvas.ClipsDescendants = true
	canvas.Parent = container
	UIKit.Stroke(canvas, Theme.Accent, 1.5, 0.4)

	local loading = UIKit.Label({ Text = "RENDERING SURVEY...", TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 30, Parent = canvas })

	legend = Instance.new("Frame")
	legend.BackgroundTransparency = 1
	legend.Position = UDim2.fromOffset(MAP_SIZE + 30, 20)
	legend.Size = UDim2.new(1, -(MAP_SIZE + 44), 0, 220)
	legend.Parent = container
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = legend
	statsLabel = UIKit.Label({ Text = "", TextSize = 14, TextColor3 = Theme.Accent, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(MAP_SIZE + 30, 260), Size = UDim2.new(1, -(MAP_SIZE + 44), 0, 40), Parent = container })
	UIKit.Label({ Text = "◆ landmark   ■ supply drop   ▼ cave\n● teammate   ▲ you", TextSize = 12, TextColor3 = Theme.TextDim, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(MAP_SIZE + 30, 310), Size = UDim2.new(1, -(MAP_SIZE + 44), 0, 40), Parent = container })

	revealed = ClientData.Get("MapRevealed") or ""
	local fog
	task.spawn(function()
		buildTerrain(canvas)
		fog = buildFog(canvas)
		buildIcons(canvas)
		loading:Destroy()
		applyFog(fog)
		updateLandmarkIcons()
		updateCaveIcons()
		updateLegend()
	end)

	ClientData.Changed:Connect(function(key, value)
		if key == "MapRevealed" and type(value) == "string" then
			revealed = value
			if fog then
				applyFog(fog)
				updateLandmarkIcons()
				updateCaveIcons()
				updateLegend()
			end
		elseif key == "Mining" and fog then
			updateCaveIcons()
		elseif (key == "Landmarks" or key == "FieldLogs") and fog then
			updateLandmarkIcons()
			updateLegend()
		end
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("OpenBiomes"):Connect(function()
		if fog then
			updateLegend()
		end
	end)
end

function MapApp.OnOpen()
	if heartbeat then
		heartbeat:Disconnect()
	end
	local t = 0
	heartbeat = RunService.Heartbeat:Connect(function(dt)
		t += dt
		if iconLayer then
			updateDynamic()
		end
		-- animated static on the fog
		if t > 0.12 and #fogCells > 0 then -- empty once the whole map is revealed
			t = 0
			for _ = 1, 140 do
				local cell = fogCells[math.random(1, #fogCells)]
				if cell then
					local v = math.random(28, 70)
					cell.BackgroundColor3 = Color3.fromRGB(v, v + 2, v - 2)
				end
			end
		end
	end)
end

function MapApp.OnClose()
	if heartbeat then
		heartbeat:Disconnect()
		heartbeat = nil
	end
end

return {
	Id = "Map",
	Title = "Map",
	Order = 1,
	Build = MapApp.Build,
	OnOpen = MapApp.OnOpen,
	OnClose = MapApp.OnClose,
}
