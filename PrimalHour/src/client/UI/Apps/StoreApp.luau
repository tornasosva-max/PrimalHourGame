-- StoreApp (v141): the Robux store, rebuilt in the cartoon style and made the most eye-catching
-- screen in the game.
--   * Tab row (PASSES / CREDITS / AMBER / SERVER / FREE): tap = scroll to that part; the tab of the
--     part you're looking at gets a white marker
--   * Hero: Chronos VIP on a gold card with sun rays, a spinning 3D crown, perks and a big Robux button
--   * Game passes: glossy colour cards with a 3D picture, a ribbon, perks and a Robux button
--   * Credit / Amber / Fossil packs: pictures that grow with the pack, bonus stickers, BEST VALUE
--   * Server-wide boosts, redeem codes and the Like + Join reward
-- The returned app has Focus(section): the wallet "+" buttons and the Codes stand use it.
-- Prices show the Robux symbol (utf8 0xE002, drawn by every Roblox font).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Products = require(Shared.Config.Products)
local Icons = require(Shared.Config.Icons)
local ItemModels = require(Shared.Modules.ItemModels)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)

local player = Players.LocalPlayer

local StoreApp = {}

local ROBUX = utf8.char(0xE002)
local INK = Cartoon.INK
local GOLD = Color3.fromRGB(255, 192, 40)
local AMBER = Color3.fromRGB(245, 135, 30)
local FOSSIL = Color3.fromRGB(95, 165, 225)
local BUY = Color3.fromRGB(70, 205, 80)
local OWNED = Color3.fromRGB(150, 150, 150)
local W = 760 -- content width inside the scroll list (design units)
local X0 = 4

type PassInfo = { Perks: { string }, Ribbon: string?, Color: Color3, Model: () -> Model }

local function comma(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function price(robux: number): string
	return `{ROBUX} {robux}`
end

-- 3D pictures ----------------------------------------------------------------------------------------

local function newModel(): Model
	local m = Instance.new("Model")
	local root = Instance.new("Part")
	root.Transparency = 1
	root.Size = Vector3.one * 0.2
	root.Anchored = true
	root.Parent = m
	m.PrimaryPart = root
	return m
end

local function part(m: Model, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = m
	return p
end

local function crown(): Model
	local m = newModel()
	local gold = Color3.fromRGB(255, 196, 60)
	part(m, Vector3.new(1.2, 4, 4), CFrame.Angles(0, 0, math.rad(90)), gold, Enum.Material.Foil, Enum.PartType.Cylinder)
	part(m, Vector3.new(1.25, 3.4, 3.4), CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 20, 30), Enum.Material.Fabric, Enum.PartType.Cylinder)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		local cf = CFrame.new(math.cos(a) * 1.75, 1.2, math.sin(a) * 1.75) * CFrame.Angles(0, -a + math.pi / 2, 0)
		part(m, Vector3.new(0.35, 1.6, 0.9), cf, gold, Enum.Material.Foil)
		part(m, Vector3.one * 0.45, cf * CFrame.new(0, 1, 0), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, Enum.PartType.Ball)
		part(m, Vector3.one * 0.4, CFrame.new(math.cos(a + 0.6) * 2.02, 0, math.sin(a + 0.6) * 2.02), if i % 2 == 0 then Color3.fromRGB(60, 160, 255) else Color3.fromRGB(230, 40, 60), Enum.Material.Glass, Enum.PartType.Ball)
	end
	return m
end

local function combine(models: { { any } }): Model
	local m = newModel()
	for _, e in models do
		local sub, cf = e[1], e[2]
		sub:PivotTo(cf)
		for _, d in sub:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		sub.Parent = m
	end
	return m
end

local function item(id: string): Model
	local ok, m = pcall(ItemModels.Build, id)
	return if ok and m then m else newModel()
end

local function raptor(): Model
	local ok, m = pcall(function()
		return require(Shared.Modules.DinoBuilder).Build("Velociraptor")
	end)
	return if ok and m then m else newModel()
end

local function magnet(): Model
	local m = newModel()
	local red = Color3.fromRGB(210, 40, 40)
	part(m, Vector3.new(3, 0.8, 0.8), CFrame.new(0, 2.4, 0), red)
	part(m, Vector3.new(0.8, 2.6, 0.8), CFrame.new(-1.1, 1.1, 0), red)
	part(m, Vector3.new(0.8, 2.6, 0.8), CFrame.new(1.1, 1.1, 0), red)
	part(m, Vector3.new(0.82, 0.6, 0.82), CFrame.new(-1.1, -0.4, 0), Color3.fromRGB(220, 220, 230), Enum.Material.Metal)
	part(m, Vector3.new(0.82, 0.6, 0.82), CFrame.new(1.1, -0.4, 0), Color3.fromRGB(220, 220, 230), Enum.Material.Metal)
	for i = 1, 4 do
		part(m, Vector3.new(0.45, 0.8, 0.45), CFrame.new(-1.5 + i * 0.6, -1.6 - (i % 2) * 0.4, 0.2) * CFrame.Angles(0.3, i, 0.4), AMBER, Enum.Material.Neon)
	end
	return m
end

local function blueprint(): Model
	local m = newModel()
	part(m, Vector3.new(5, 0.1, 3.4), CFrame.Angles(math.rad(-20), 0, 0), Color3.fromRGB(40, 90, 180))
	for i = -3, 3 do
		part(m, Vector3.new(4.6, 0.12, 0.04), CFrame.Angles(math.rad(-20), 0, 0) * CFrame.new(0, 0.01, i * 0.45), Color3.fromRGB(200, 225, 255), Enum.Material.Neon)
	end
	return combine({ { m, CFrame.new() }, { item("GlacierLance"), CFrame.new(0, 0.7, 0) * CFrame.Angles(0, math.rad(90), 0) } })
end

local PASSES: { [string]: PassInfo } = {
	ChronosVIP = {
		Perks = { "+25% Credits from everything", "Supply drops stay on your map", "Gold VIP tag + VIP lounge" },
		Ribbon = "MOST POPULAR", Color = GOLD, Model = crown,
	},
	DoubleHunt = {
		Perks = { "2x Credits from every kill", "Stacks with VIP" },
		Ribbon = "BEST FOR GRINDING", Color = Color3.fromRGB(240, 80, 60),
		Model = function()
			return combine({ { item("MoltenCoreRifle"), CFrame.Angles(0, 0, math.rad(25)) }, { item("AuroraBeam"), CFrame.new(0, 0, 0.6) * CFrame.Angles(0, 0, math.rad(-25)) } })
		end,
	},
	AmberMagnet = {
		Perks = { "+50% Amber from everything", "Upgrade weapons twice as fast" },
		Color = Color3.fromRGB(240, 140, 35), Model = magnet,
	},
	BlueprintArchive = {
		Perks = { "Buy any weapon right away", "No blueprint hunting needed" },
		Ribbon = "BEST DEAL", Color = Color3.fromRGB(70, 150, 240), Model = blueprint,
	},
	PetCompanionPlus = {
		Perks = { "A second pet slot", "Two dinos fight beside you" },
		Color = Color3.fromRGB(40, 180, 160),
		Model = function()
			return combine({ { raptor(), CFrame.new(-1.6, 0, 0) }, { raptor(), CFrame.new(1.6, 0, 1) * CFrame.Angles(0, 0.4, 0) } })
		end,
	},
	ExtraLoadouts = {
		Perks = { "3 more saved loadouts", "Swap kits in one click" },
		Color = Color3.fromRGB(160, 100, 235),
		Model = function()
			return combine({
				{ item("LeafbladeMachete"), CFrame.new(-1, 0, 0) * CFrame.Angles(0, 0, math.rad(30)) },
				{ item("BambooPopper"), CFrame.new(0, 0.3, 0.5) },
				{ item("LollipopHammer"), CFrame.new(1, 0, -0.5) * CFrame.Angles(0, 0, math.rad(-30)) },
			})
		end,
	},
}
local PASS_ORDER = { "DoubleHunt", "AmberMagnet", "BlueprintArchive", "PetCompanionPlus", "ExtraLoadouts" }

-- pack pictures (flat cartoon icons: crisp, and free to draw): { icon, size, dx, dy } layers
local PACK_ART = {
	Credits1 = { { "Coin", 74, 0, 4 } },
	Credits2 = { { "CoinStack", 84, 0, 2 } },
	Credits3 = { { "CoinStack", 80, -16, 6 }, { "CoinStack", 70, 22, 10 } },
	Credits4 = { { "Chest", 92, 0, 2 } },
	Credits5 = { { "CoinStack", 62, -34, 12 }, { "CoinStack", 62, 34, 12 }, { "Chest", 92, 0, -2 } },
	Amber1 = { { "Amber", 76, 0, 4 } },
	Amber2 = { { "Amber", 62, -24, 10 }, { "Amber", 62, 24, 10 }, { "Amber", 74, 0, -4 } },
	Fossil1 = { { "!Shard", 76, 0, 4 } },
	Fossil2 = { { "!Shard", 60, -26, 10 }, { "!Shard", 60, 26, 10 }, { "!Fossil", 72, 0, -4 } },
}

local PACK_ROWS = {
	{ Id = "Credits", Title = "CREDITS", Color = GOLD, Keys = { "Credits1", "Credits2", "Credits3", "Credits4", "Credits5" }, Note = "Bigger packs = more bonus Credits" },
	{ Id = "Amber", Title = "AMBER & FOSSILS", Color = AMBER, Keys = { "Amber1", "Amber2", "Fossil1", "Fossil2" }, Note = "Upgrade weapons and unlock rare gear" },
}

local SERVER_ITEMS = {
	ServerBoost = { Title = "SERVER BOOST", Text = "x1.5 Credits for EVERYONE in the server for 30 minutes!", Color = Color3.fromRGB(240, 170, 30), Icon = "Lightning" },
	SummonBloodMoon = { Title = "SUMMON BLOOD MOON", Text = "Start a Blood Moon right now: scarier night, bigger rewards!", Color = Color3.fromRGB(215, 45, 55), Icon = "RedMoon" },
}

-- Building blocks --------------------------------------------------------------------------------------

local scroll: ScrollingFrame
local passButtons: { [string]: { Button: ImageButton, Label: TextLabel, Check: ImageLabel } } = {}
local sectionY: { [string]: number } = {}
local tabMarks: { [string]: GuiObject } = {}
local TAB_ORDER = { "Passes", "Credits", "Amber", "Server", "Free" }
local pendingFocus: string? = nil

local function card(x: number, y: number, w: number, h: number, color: Color3, onClick: (() -> ())?): ImageButton
	local c = Cartoon.Card(scroll, color, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), SliceScale = 0.5 }, true) :: any
	Cartoon.Bouncy(c, if w > 400 then 1.008 else 1.02, 0.985)
	if onClick then
		c.Activated:Connect(onClick)
	end
	return c
end

-- a dark picture window inside a card, with sun rays behind whatever goes in it
local function well(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, rays: boolean?): Frame
	local f = Instance.new("Frame")
	f.Name = "Art"
	f.BackgroundColor3 = color:Lerp(Color3.fromRGB(30, 20, 14), 0.62)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.ClipsDescendants = true
	f.Parent = parent
	UIKit.Corner(f, 14)
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = 2.5
	s.Parent = f
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 150))
	g.Parent = f
	if rays ~= false then
		-- sized to the short side so the rays never poke past the rounded corners
		Cartoon.Burst(f, Cartoon.Lighten(color, 0.35), math.min(w, h) * 1.25, { ImageTransparency = 0.55, ZIndex = 1 })
	end
	return f
end

local function preview(parent: Instance, model: Model, zoom: number?)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 2
	holder.Parent = parent
	ShopKit.Preview(holder, model, zoom or 0.7)
end

local function iconArt(parent: Instance, layers: { any })
	for i, l in layers do
		local name = l[1]
		local img: ImageLabel
		if string.sub(name, 1, 1) == "!" then
			img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Size = UDim2.fromOffset(l[2], l[2])
			Icons.ItemImage(img, string.sub(name, 2))
			img.Parent = parent
		else
			img = Cartoon.Icon(parent, name, l[2])
		end
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Position = UDim2.new(0.5, l[3], 0.5, l[4])
		img.ZIndex = 2 + i
	end
end

local function priceButton(parent: Instance, text: string, x: number, y: number, w: number, h: number, color: Color3?): (ImageButton, TextLabel)
	local b, l = Cartoon.GlossButton({
		Parent = parent,
		Name = "Price",
		Text = text,
		Color = color or BUY,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		TextSize = math.floor(h * 0.5),
		ZIndex = 4,
	})
	return b, l
end

local function perks(parent: Instance, list: { string }, x: number, y: number, w: number, size: number)
	for i, text in list do
		local row = y + (i - 1) * (size + 10)
		Cartoon.Icon(parent, "Check", size + 6, { Position = UDim2.fromOffset(x, row - 3), ZIndex = 4 })
		Cartoon.BodyText(parent, text, size, {
			Position = UDim2.fromOffset(x + size + 12, row),
			Size = UDim2.fromOffset(w - size - 12, size + 4),
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeColor3 = INK,
			TextStrokeTransparency = 0.3,
			TextWrapped = false,
			TextScaled = true,
			ZIndex = 4,
		})
	end
end

local function header(y: number, id: string, title: string, color: Color3, note: string?): number
	sectionY[id] = y
	Cartoon.Ribbon(scroll, title, color, { Position = UDim2.fromOffset(X0, y), Size = UDim2.fromOffset(300, 46), ZIndex = 3 })
	if note then
		Cartoon.BodyText(scroll, note, 15, {
			Position = UDim2.fromOffset(X0 + 312, y + 12),
			Size = UDim2.fromOffset(W - 312, 20),
			TextColor3 = Cartoon.Lighten(color, 0.55),
			TextStrokeColor3 = INK,
			TextStrokeTransparency = 0.5,
		})
	end
	return y + 62
end

local function setOwned(entry, owned: boolean, robux: number)
	entry.Button.ImageColor3 = if owned then OWNED else BUY
	entry.Label.Text = if owned then "OWNED" else price(robux)
	entry.Check.Visible = owned
	-- owned: the text moves over to make room for the tick on the left
	local x = if owned then entry.Check.Size.X.Offset + 12 else 4
	entry.Label.Position = UDim2.new(0, x, 0.5, -2)
	entry.Label.Size = UDim2.new(1, -x - 4, 0, entry.Label.Size.Y.Offset)
end

local function refreshPasses()
	for key, entry in passButtons do
		setOwned(entry, player:GetAttribute("Pass_" .. key) == true, Products.GamePasses[key].Robux)
	end
end

local function passButton(key: string, parent: Instance, x: number, y: number, w: number, h: number)
	local b, l = priceButton(parent, "", x, y, w, h)
	local check = Cartoon.Icon(b, "Check", math.floor(h * 0.62), { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, -1), ZIndex = 6, Visible = false })
	passButtons[key] = { Button = b, Label = l, Check = check }
	b.Activated:Connect(function()
		if player:GetAttribute("Pass_" .. key) ~= true then
			ShopKit.Invoke("Store", "Prompt", "Pass", key)
		end
	end)
	player:GetAttributeChangedSignal("Pass_" .. key):Connect(refreshPasses)
end

local function buyPass(key: string)
	return function()
		if player:GetAttribute("Pass_" .. key) ~= true then
			ShopKit.Invoke("Store", "Prompt", "Pass", key)
		end
	end
end

local function buyProduct(key: string)
	return function()
		ShopKit.Invoke("Store", "Prompt", "Product", key)
	end
end

-- CanvasPosition is in screen pixels, so it shrinks with the tablet's UIScale on small screens:
-- design units -> screen pixels
local function canvasScale(): number
	local design = scroll.CanvasSize.Y.Offset
	local real = scroll.AbsoluteCanvasSize.Y
	return if design > 0 and real > 0 then real / design else 1
end

-- which tab gets the marker for the current scroll position
local function markTab()
	if not scroll then
		return
	end
	local at = scroll.CanvasPosition.Y / canvasScale() + 90
	local current = TAB_ORDER[1]
	for _, id in TAB_ORDER do
		if sectionY[id] and sectionY[id] <= at then
			current = id
		end
	end
	for id, mark in tabMarks do
		mark.Visible = id == current
	end
end

function StoreApp.Focus(section: string)
	if not scroll then
		pendingFocus = section
		return
	end
	local y = sectionY[section]
	if not y then
		return
	end
	task.spawn(function()
		-- right after the first Build the canvas has no on-screen size yet: give it a frame or two
		for _ = 1, 10 do
			if scroll.AbsoluteCanvasSize.Y > 0 then
				break
			end
			task.wait()
		end
		local target = math.max(0, (y - 8) * canvasScale())
		TweenService:Create(scroll, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { CanvasPosition = Vector2.new(0, target) }):Play()
	end)
end

-- Build ----------------------------------------------------------------------------------------------------

function StoreApp.Build(container: Frame)
	-- tab row
	local tabs = {
		{ "Passes", "PASSES", "Crown", Color3.fromRGB(150, 90, 230) },
		{ "Credits", "CREDITS", "CoinStack", Color3.fromRGB(235, 165, 25) },
		{ "Amber", "AMBER", "Amber", AMBER },
		{ "Server", "BOOSTS", "Lightning", Color3.fromRGB(225, 60, 60) },
		{ "Free", "FREE", "Gift", Color3.fromRGB(55, 150, 240) },
	}
	local tw, gap = 146, 8
	local tx = math.floor((796 - (#tabs * tw + (#tabs - 1) * gap)) / 2)
	for i, t in tabs do
		local b = Cartoon.GlossButton({
			Parent = container,
			Name = "Tab" .. t[1],
			Text = t[2],
			Icon = t[3],
			Color = t[4],
			Position = UDim2.fromOffset(tx + (i - 1) * (tw + gap), 6),
			Size = UDim2.fromOffset(tw, 44),
			TextSize = 17,
			ZIndex = 3,
		})
		b.Activated:Connect(function()
			StoreApp.Focus(t[1])
		end)
		local mark = Instance.new("Frame")
		mark.Name = "Mark"
		mark.BackgroundColor3 = Color3.new(1, 1, 1)
		mark.AnchorPoint = Vector2.new(0.5, 0)
		mark.Position = UDim2.new(0.5, 0, 1, 3)
		mark.Size = UDim2.fromOffset(56, 5)
		mark.Visible = i == 1
		mark.Parent = b
		UIKit.Corner(mark, 3)
		tabMarks[t[1]] = mark
	end

	scroll = Instance.new("ScrollingFrame")
	scroll.Name = "List"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = Color3.fromRGB(255, 200, 80)
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroll.Position = UDim2.fromOffset(12, 62)
	scroll.Size = UDim2.new(1, -20, 1, -66)
	scroll.Parent = container

	local y = 10

	-- HERO: Chronos VIP ----------------------------------------------------------------------------------
	do
		local key = "ChronosVIP"
		local info = PASSES[key]
		sectionY.Passes = 0
		local c = card(X0, y + 14, W, 214, GOLD, buyPass(key))
		local art = well(c, 14, 14, 250, 186, Color3.fromRGB(255, 170, 30))
		preview(art, info.Model(), 0.85)
		Cartoon.Icon(art, "Sparkle", 40, { Position = UDim2.fromOffset(8, 8), ZIndex = 5 })
		Cartoon.TitleText(c, "CHRONOS VIP", 44, { Position = UDim2.fromOffset(282, 16), Size = UDim2.fromOffset(330, 48), ZIndex = 4 })
		perks(c, info.Perks, 284, 72, 340, 17)
		passButton(key, c, W - 236, 150, 220, 50)
		Cartoon.Sticker(c, "MOST POPULAR", Cartoon.PINK, 104, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -54, 0, 44), Rotation = 12 })
		Cartoon.Shine(c, 3.5, 28)
		y += 14 + 214 + 22
	end

	-- GAME PASSES ------------------------------------------------------------------------------------------
	y = header(y, "PassesList", "GAME PASSES", Color3.fromRGB(150, 90, 230), "Buy once, keep forever!")
	local cols, gap2 = 3, 12
	local cw = math.floor((W - gap2 * (cols - 1)) / cols)
	local ch = 318
	y += 12 -- room for the ribbons that sit on top of the cards
	for i, key in PASS_ORDER do
		local info = PASSES[key]
		local def = Products.GamePasses[key]
		local col, row = (i - 1) % cols, (i - 1) // cols
		local inRow = math.min(cols, #PASS_ORDER - row * cols)
		local rowOffset = math.floor((cols - inRow) * (cw + gap2) / 2)
		local cx, cy = X0 + rowOffset + col * (cw + gap2), y + row * (ch + 30)
		local c = card(cx, cy, cw, ch, info.Color, buyPass(key))
		local art = well(c, 12, 14, cw - 24, 138, info.Color)
		preview(art, info.Model())
		local name = Cartoon.Text(c, string.upper(def.Name), 20, {
			TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = true,
			Position = UDim2.fromOffset(10, 158),
			Size = UDim2.new(1, -20, 0, 46),
			TextScaled = true,
			ZIndex = 4,
		})
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 21
		cap.Parent = name
		perks(c, info.Perks, 14, 208, cw - 28, 14)
		passButton(key, c, 12, ch - 62, cw - 24, 50)
		if info.Ribbon then
			Cartoon.Ribbon(c, info.Ribbon, Cartoon.Lighten(info.Color, 0.1):Lerp(Cartoon.PINK, 0.35), {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, 0),
				Size = UDim2.fromOffset(math.floor(cw * 0.92), 36),
				ZIndex = 7,
			})
		end
		Cartoon.Shine(c, 5 + i * 0.4, 24)
	end
	refreshPasses()
	y += math.ceil(#PASS_ORDER / cols) * (ch + 30) + 6

	-- PACKS -------------------------------------------------------------------------------------------------
	for _, rowDef in PACK_ROWS do
		y = header(y, rowDef.Id, rowDef.Title, rowDef.Color, rowDef.Note)
		local n = #rowDef.Keys
		local pgap = 10
		local pw = math.floor((W - pgap * (n - 1)) / n)
		local ph = 250
		for i, key in rowDef.Keys do
			local def = Products.DevProducts[key]
			local kind, amount = next(def.Grant)
			local color = if kind == "Credits" then Color3.fromRGB(235, 170, 30) elseif kind == "Amber" then AMBER else FOSSIL
			local best = def.BestValue == true
			local c = card(X0 + (i - 1) * (pw + pgap), y + 14, pw, ph, if best then Color3.fromRGB(255, 205, 50) else color, buyProduct(key))
			local art = well(c, 10, 12, pw - 20, 112, color)
			iconArt(art, PACK_ART[key] or { { "Coin", 70, 0, 0 } })
			Cartoon.Text(c, comma(amount), 28, {
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 128),
				Size = UDim2.new(1, -8, 0, 30),
				TextScaled = true,
				ZIndex = 4,
			})
			Cartoon.BodyText(c, if kind == "Credits" then "CREDITS" elseif kind == "Amber" then "AMBER" else "FOSSIL SHARDS", 14, {
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 158),
				Size = UDim2.new(1, -8, 0, 18),
				TextColor3 = Color3.new(1, 1, 1),
				TextStrokeColor3 = INK,
				TextStrokeTransparency = 0.35,
				ZIndex = 4,
			})
			priceButton(c, price(def.Robux), 10, ph - 60, pw - 20, 48).Activated:Connect(buyProduct(key))
			if def.Badge then
				Cartoon.Sticker(c, `{def.Badge} MORE`, Color3.fromRGB(90, 210, 90), 66, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -28, 0, if best then 54 else 30), Rotation = 12 })
			end
			if best then
				Cartoon.Ribbon(c, "BEST VALUE!", Cartoon.PINK, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(pw + 14, 34), ZIndex = 9 })
				Cartoon.Shine(c, 2.8, 24)
			end
		end
		y += ph + 34
	end

	-- SERVER-WIDE -------------------------------------------------------------------------------------------
	y = header(y, "Server", "BOOSTS FOR ALL", Color3.fromRGB(225, 60, 60), "Everyone in the server gets it - they'll love you!")
	local sw = math.floor((W - 12) / 2)
	for i, key in { "ServerBoost", "SummonBloodMoon" } do
		local s = SERVER_ITEMS[key]
		local def = Products.DevProducts[key]
		local c = card(X0 + (i - 1) * (sw + 12), y + 6, sw, 168, s.Color, buyProduct(key))
		local art = well(c, 12, 12, 132, 144, s.Color)
		iconArt(art, { { s.Icon, 100, 0, 0 } })
		Cartoon.Text(c, s.Title, 21, { Position = UDim2.fromOffset(156, 14), Size = UDim2.new(1, -168, 0, 26), TextScaled = true, ZIndex = 4 })
		Cartoon.BodyText(c, s.Text, 15, {
			Position = UDim2.fromOffset(156, 44),
			Size = UDim2.new(1, -168, 0, 56),
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeColor3 = INK,
			TextStrokeTransparency = 0.35,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 4,
		})
		priceButton(c, price(def.Robux), 156, 108, sw - 170, 48).Activated:Connect(buyProduct(key))
	end
	y += 168 + 30

	-- FREE STUFF: codes + group reward ----------------------------------------------------------------------
	y = header(y, "Free", "FREE STUFF", Color3.fromRGB(55, 150, 240), "Codes and a gift for joining the group")
	local paper = Cartoon.Card(scroll, Color3.fromRGB(255, 246, 226), { Position = UDim2.fromOffset(X0, y + 4), Size = UDim2.fromOffset(330, 58), SliceScale = 0.35 })
	Cartoon.Icon(paper, "Ticket", 40, { Position = UDim2.fromOffset(10, 8), ZIndex = 3 })
	local box = Instance.new("TextBox")
	box.Name = "Code"
	box.BackgroundTransparency = 1
	box.PlaceholderText = "TYPE A CODE"
	box.Text = ""
	box.ClearTextOnFocus = false
	box.FontFace = Cartoon.Body
	box.TextSize = 22
	box.TextColor3 = Color3.fromRGB(60, 40, 30)
	box.PlaceholderColor3 = Color3.fromRGB(170, 150, 130)
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.Position = UDim2.fromOffset(58, 6)
	box.Size = UDim2.new(1, -68, 1, -14)
	box.ZIndex = 3
	box.Parent = paper
	local redeem = Cartoon.GlossButton({
		Parent = scroll,
		Name = "Redeem",
		Text = "REDEEM",
		Color = Color3.fromRGB(250, 140, 30),
		Position = UDim2.fromOffset(X0 + 340, y + 4),
		Size = UDim2.fromOffset(150, 58),
		TextSize = 22,
	})
	redeem.Activated:Connect(function()
		local res = ShopKit.Invoke("Store", "Redeem", box.Text)
		if res.Ok then
			box.Text = ""
		end
	end)
	local group, groupLabel = Cartoon.GlossButton({
		Parent = scroll,
		Name = "Group",
		Text = "",
		Icon = "ThumbsUp",
		Color = Color3.fromRGB(55, 150, 240),
		Position = UDim2.fromOffset(X0 + 500, y + 4),
		Size = UDim2.fromOffset(W - 500, 58),
		TextSize = 17,
	})
	local function refreshGroup()
		local claimed = ClientData.Get("GroupRewardClaimed") == true
		groupLabel.Text = if claimed then "GROUP GIFT CLAIMED" else `LIKE + JOIN: {comma(Products.GroupReward.Credits)} CR`
		group.ImageColor3 = if claimed then OWNED else Color3.fromRGB(55, 150, 240)
	end
	refreshGroup()
	ClientData.Changed:Connect(function(k)
		if k == "GroupRewardClaimed" then
			refreshGroup()
		end
	end)
	group.Activated:Connect(function()
		ShopKit.Invoke("Store", "ClaimGroup")
	end)
	y += 58 + 28

	scroll.CanvasSize = UDim2.fromOffset(0, y)
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(markTab)
	if pendingFocus then
		local f = pendingFocus
		pendingFocus = nil
		task.defer(StoreApp.Focus, f)
	end
end

local function onOpen()
	-- every visit starts at the top (the VIP card), unless a "+" button asked for a section
	if scroll and not pendingFocus then
		scroll.CanvasPosition = Vector2.zero
		markTab()
	end
end

return {
	Id = "Store",
	Title = "Store",
	Order = 9,
	Build = StoreApp.Build,
	OnOpen = onOpen,
	Focus = StoreApp.Focus,
}
