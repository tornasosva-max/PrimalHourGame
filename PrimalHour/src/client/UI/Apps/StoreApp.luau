-- StoreApp: game passes, Credit / Amber / Fossil packs, server-wide products, redeem
-- codes and the Like + Join reward.
--
-- Layout (in the tablet's design units; the tablet scales to the screen):
--   * Featured banner: Chronos VIP, with a spinning crown and its perks
--   * Game passes: big cards, each with a 3D picture, ribbon, perk list and a shine sweep
--   * Packs: coin stacks / amber clusters / fossil shards that grow with the pack size
--   * Server-wide boosts, redeem codes, group reward

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Products = require(Shared.Config.Products)
local ItemModels = require(Shared.Modules.ItemModels)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local StoreApp = {}

local GOLD = Color3.fromRGB(255, 196, 60)
local AMBER = Color3.fromRGB(255, 150, 40)
local WIDTH = 776 -- scroll content width in design units

type PassInfo = { Perks: { string }, Ribbon: string?, Color: Color3, Model: () -> Model }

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
	part(m, Vector3.new(1.2, 4, 4), CFrame.Angles(0, 0, math.rad(90)), GOLD, Enum.Material.Foil, Enum.PartType.Cylinder)
	part(m, Vector3.new(1.25, 3.4, 3.4), CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 20, 30), Enum.Material.Fabric, Enum.PartType.Cylinder)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		local cf = CFrame.new(math.cos(a) * 1.75, 1.2, math.sin(a) * 1.75) * CFrame.Angles(0, -a + math.pi / 2, 0)
		part(m, Vector3.new(0.35, 1.6, 0.9), cf, GOLD, Enum.Material.Foil)
		part(m, Vector3.one * 0.45, cf * CFrame.new(0, 1, 0), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, Enum.PartType.Ball)
		part(m, Vector3.one * 0.4, CFrame.new(math.cos(a + 0.6) * 2.02, 0, math.sin(a + 0.6) * 2.02), if i % 2 == 0 then Color3.fromRGB(60, 160, 255) else Color3.fromRGB(230, 40, 60), Enum.Material.Glass, Enum.PartType.Ball)
	end
	return m
end

local function coins(stacks: number, height: number): Model
	local m = newModel()
	for s = 1, stacks do
		local a = (s - 1) / math.max(1, stacks) * math.pi * 2
		local r = if stacks == 1 then 0 else 1.3
		local h = height - (s - 1) % 3
		for i = 1, math.max(2, h) do
			part(m, Vector3.new(0.25, 1.8, 1.8), CFrame.new(math.cos(a) * r, i * 0.27, math.sin(a) * r) * CFrame.Angles(0, i * 0.3, math.rad(90)), GOLD, Enum.Material.Foil, Enum.PartType.Cylinder)
		end
	end
	return m
end

local function amberCluster(n: number): Model
	local m = newModel()
	part(m, Vector3.new(3, 0.8, 3), CFrame.new(0, -0.3, 0), Color3.fromRGB(90, 70, 50), Enum.Material.Slate)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local r = if i == 1 then 0 else 0.9
		local h = 1.4 + (i % 3) * 0.6
		part(m, Vector3.new(0.6, h, 0.6), CFrame.new(math.cos(a) * r, h / 2, math.sin(a) * r) * CFrame.Angles(math.cos(a) * 0.35, 0, math.sin(a) * 0.35), AMBER, Enum.Material.Neon)
	end
	return m
end

local function shards(n: number): Model
	local m = newModel()
	for i = 1, n do
		local a = i / n * math.pi * 2
		local cf = CFrame.new(math.cos(a) * 0.9, 0.6 + (i % 2) * 0.4, math.sin(a) * 0.9) * CFrame.Angles(math.random() * 2, a, math.random())
		part(m, Vector3.new(0.5, 1.4, 0.35), cf, Color3.fromRGB(226, 218, 196), Enum.Material.Limestone)
		part(m, Vector3.new(0.52, 0.2, 0.37), cf * CFrame.new(0, 0.4, 0), Color3.fromRGB(110, 200, 255), Enum.Material.Neon)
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
	local gun = item("BigGameExpress")
	return combine({ { m, CFrame.new() }, { gun, CFrame.new(0, 0.7, 0) * CFrame.Angles(0, math.rad(90), 0) } })
end

local function moon(): Model
	local m = newModel()
	part(m, Vector3.one * 4, CFrame.new(), Color3.fromRGB(200, 30, 30), Enum.Material.Neon, Enum.PartType.Ball)
	part(m, Vector3.one * 0.9, CFrame.new(1, 0.8, -1.6), Color3.fromRGB(120, 10, 10), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	part(m, Vector3.one * 0.6, CFrame.new(-0.8, -0.6, -1.75), Color3.fromRGB(120, 10, 10), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	return m
end

local PASSES: { [string]: PassInfo } = {
	ChronosVIP = {
		Perks = { "+25% Credits from everything", "Supply drops stay on your map", "Gold VIP tag + VIP lounge" },
		Ribbon = "MOST POPULAR", Color = GOLD, Model = crown,
	},
	DoubleHunt = {
		Perks = { "2× Credits from every kill", "Stacks with VIP" },
		Ribbon = "BEST FOR GRINDING", Color = Color3.fromRGB(255, 90, 60),
		Model = function()
			return combine({ { item("VolcanicRepeater"), CFrame.Angles(0, 0, math.rad(25)) }, { item("TranqRifle"), CFrame.new(0, 0, 0.6) * CFrame.Angles(0, 0, math.rad(-25)) } })
		end,
	},
	AmberMagnet = {
		Perks = { "+50% Amber from every source", "Upgrade weapons twice as fast" },
		Color = AMBER, Model = magnet,
	},
	BlueprintArchive = {
		Perks = { "Buy any weapon right away", "No blueprint hunting needed" },
		Ribbon = "BEST DEAL", Color = Color3.fromRGB(90, 170, 255), Model = blueprint,
	},
	PetCompanionPlus = {
		Perks = { "A second pet slot", "Two dinos fight beside you" },
		Color = Color3.fromRGB(120, 220, 120),
		Model = function()
			return combine({ { raptor(), CFrame.new(-1.6, 0, 0) }, { raptor(), CFrame.new(1.6, 0, 1) * CFrame.Angles(0, 0.4, 0) } })
		end,
	},
	ExtraLoadouts = {
		Perks = { "3 more saved loadouts", "Swap kits in one click" },
		Color = Color3.fromRGB(200, 140, 255),
		Model = function()
			return combine({
				{ item("Machete"), CFrame.new(-1, 0, 0) * CFrame.Angles(0, 0, math.rad(30)) },
				{ item("FlareRevolver"), CFrame.new(0, 0.3, 0.5) },
				{ item("ObsidianSpear"), CFrame.new(1, 0, -0.5) * CFrame.Angles(0, 0, math.rad(-30)) },
			})
		end,
	},
}
local PASS_ORDER = { "DoubleHunt", "AmberMagnet", "BlueprintArchive", "PetCompanionPlus", "ExtraLoadouts" }

local PRODUCT_ROWS = {
	{ Title = "CREDITS", Color = GOLD, Keys = { "Credits1", "Credits2", "Credits3", "Credits4", "Credits5" } },
	{ Title = "AMBER & FOSSIL SHARDS", Color = AMBER, Keys = { "Amber1", "Amber2", "Fossil1", "Fossil2" } },
}
local SERVER_ITEMS = {
	ServerBoost = { Title = "SERVER BOOST", Text = "×1.5 Credits for EVERYONE in the server for 30 minutes", Color = GOLD, Model = function()
		return coins(5, 5)
	end },
	SummonBloodMoon = { Title = "SUMMON BLOOD MOON", Text = "Trigger a Blood Moon right now: deadlier night, bigger rewards", Color = Color3.fromRGB(230, 40, 40), Model = moon },
}

-- Building blocks --------------------------------------------------------------------------------------

local scroll: ScrollingFrame
local passButtons: { [string]: TextButton } = {}

local function shine(parent: GuiObject)
	local sweep = Instance.new("Frame")
	sweep.BackgroundColor3 = Color3.new(1, 1, 1)
	sweep.BorderSizePixel = 0
	sweep.Size = UDim2.fromScale(1, 1)
	sweep.ZIndex = 6
	sweep.Active = false
	sweep.Parent = parent
	local g = Instance.new("UIGradient")
	g.Rotation = 20
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.45, 1),
		NumberSequenceKeypoint.new(0.5, 0.82),
		NumberSequenceKeypoint.new(0.55, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Offset = Vector2.new(-1, 0)
	g.Parent = sweep
	task.spawn(function()
		while sweep.Parent do
			g.Offset = Vector2.new(-1, 0)
			local t = TweenService:Create(g, TweenInfo.new(1.4, Enum.EasingStyle.Quad), { Offset = Vector2.new(1, 0) })
			t:Play()
			task.wait(1.4 + 2.5 + math.random() * 2)
		end
	end)
end

local function cardFrame(parent: Instance, x: number, y: number, w: number, h: number, color: Color3): (TextButton, UIStroke)
	local c = Instance.new("TextButton")
	c.Text = ""
	c.AutoButtonColor = false
	c.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient sets the colours
	c.Position = UDim2.fromOffset(x, y)
	c.Size = UDim2.fromOffset(w, h)
	c.ClipsDescendants = true
	c.Parent = parent
	UIKit.Corner(c, 12)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(Color3.new(0, 0, 0), 0.55)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(34, 36, 30)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 26, 22)),
	})
	g.Rotation = 90
	g.Parent = c
	local stroke = UIKit.Stroke(c, color, 2.5, 0.25)
	ShopKit.HoverLift(c, stroke, 0.25)
	return c, stroke
end

local function art(parent: Instance, pos: UDim2, size: UDim2, model: Model, zoom: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Position = pos
	f.Size = size
	f.Parent = parent
	ShopKit.Preview(f, model, zoom or 0.68)
	return f
end

local function ribbon(parent: Instance, text: string, color: Color3)
	local r = UIKit.Label({ Text = text, FontFace = Theme.Display, TextSize = 11, TextColor3 = Color3.fromRGB(24, 20, 12), TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -38, 0, 22), Size = UDim2.fromOffset(170, 20), Rotation = 35, ZIndex = 7, Parent = parent })
	r:SetAttribute("NoFit", true)
end

local function priceButton(parent: Instance, text: string, pos: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Name = "Price"
	b.Text = text
	b.FontFace = Theme.Display
	b.TextSize = 18
	b.TextColor3 = Color3.fromRGB(24, 20, 12)
	b.BackgroundColor3 = Color3.fromRGB(80, 220, 110)
	b.Position = pos
	b.Size = size
	b.ZIndex = 5
	b.Parent = parent
	UIKit.Corner(b, 8)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 200, 170))
	g.Rotation = 90
	g.Parent = b
	UIKit.Stroke(b, Color3.fromRGB(20, 60, 30), 1.5, 0.3)
	return b
end

local function perksList(parent: Instance, perks: { string }, x: number, y: number, w: number, size: number?)
	for i, perk in perks do
		UIKit.Label({ Text = "✓", FontFace = Theme.Display, TextSize = size or 14, TextColor3 = Color3.fromRGB(120, 230, 140), Position = UDim2.fromOffset(x, y + (i - 1) * ((size or 14) + 8)), Size = UDim2.fromOffset(18, (size or 14) + 4), ZIndex = 4, Parent = parent })
		UIKit.Label({ Text = perk, FontFace = Theme.MonoRegular, TextSize = size or 14, TextColor3 = Theme.Text, TextWrapped = true, Position = UDim2.fromOffset(x + 20, y + (i - 1) * ((size or 14) + 8)), Size = UDim2.fromOffset(w - 20, (size or 14) + 4), ZIndex = 4, Parent = parent })
	end
end

local function refreshPasses()
	for key, b in passButtons do
		local owned = player:GetAttribute("Pass_" .. key) == true
		b.Text = if owned then "✓ OWNED" else `R$ {Products.GamePasses[key].Robux}`
		b.AutoButtonColor = not owned
		b.BackgroundColor3 = if owned then Color3.fromRGB(70, 74, 66) else Color3.fromRGB(80, 220, 110)
		b.TextColor3 = if owned then Color3.fromRGB(150, 255, 170) else Color3.fromRGB(24, 20, 12)
	end
end

local function sectionHeader(y: number, text: string, color: Color3): number
	UIKit.Label({ Text = text, FontFace = Theme.Display, TextSize = 20, TextColor3 = color, Position = UDim2.fromOffset(2, y), Size = UDim2.new(1, 0, 0, 24), Parent = scroll })
	local rule = Instance.new("Frame")
	rule.BorderSizePixel = 0
	rule.BackgroundColor3 = color
	rule.BackgroundTransparency = 0.5
	rule.Position = UDim2.fromOffset(2, y + 28)
	rule.Size = UDim2.new(1, -6, 0, 2)
	rule.Parent = scroll
	return y + 40
end

local function grantAmount(def): (string, string)
	local k, v = next(def.Grant)
	local names = { Credits = "CREDITS", Amber = "AMBER", FossilShards = "FOSSIL SHARDS" }
	local s = tostring(v)
	if v >= 1000 then
		s = string.format("%d,%03d", v // 1000, v % 1000)
	end
	return s, names[k] or k
end

-- Build ----------------------------------------------------------------------------------------------------

function StoreApp.Build(container: Frame)
	UIKit.Label({ Text = "SUPPLY STORE", FontFace = Theme.Display, TextSize = 24, TextColor3 = Theme.Accent, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.5, 0, 0, 30), Parent = container })
	UIKit.Label({ Text = "Support the expedition and gear up faster", FontFace = Theme.MonoRegular, TextSize = 13, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 14), Size = UDim2.new(0.5, 0, 0, 18), Parent = container })
	scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Theme.Accent
	scroll.Position = UDim2.fromOffset(14, 44)
	scroll.Size = UDim2.new(1, -20, 1, -50)
	scroll.Parent = container

	local y = 0

	-- Featured: Chronos VIP ---------------------------------------------------------------------------------
	do
		local key = "ChronosVIP"
		local info = PASSES[key]
		local def = Products.GamePasses[key]
		local c = cardFrame(scroll, 0, y, WIDTH - 10, 190, GOLD)
		art(c, UDim2.fromOffset(10, 10), UDim2.fromOffset(230, 170), info.Model(), 0.9)
		UIKit.Label({ Text = "FEATURED PASS", FontFace = Theme.Mono, TextSize = 12, TextColor3 = GOLD, Position = UDim2.fromOffset(256, 16), Size = UDim2.fromOffset(300, 16), ZIndex = 4, Parent = c })
		UIKit.Label({ Text = string.upper(def.Name), FontFace = Theme.Display, TextSize = 32, TextColor3 = Color3.fromRGB(255, 236, 170), Position = UDim2.fromOffset(254, 34), Size = UDim2.fromOffset(420, 40), ZIndex = 4, Parent = c })
		perksList(c, info.Perks, 258, 84, 300, 15)
		local b = priceButton(c, "", UDim2.new(1, -196, 1, -64), UDim2.fromOffset(180, 48))
		b.TextSize = 22
		passButtons[key] = b
		b.Activated:Connect(function()
			ShopKit.Invoke("Store", "Prompt", "Pass", key)
		end)
		c.Activated:Connect(function()
			ShopKit.Invoke("Store", "Prompt", "Pass", key)
		end)
		ribbon(c, info.Ribbon :: string, GOLD)
		shine(c)
		player:GetAttributeChangedSignal("Pass_" .. key):Connect(refreshPasses)
		y += 190 + 18
	end

	-- Game passes --------------------------------------------------------------------------------------------
	y = sectionHeader(y, "GAME PASSES", Color3.fromRGB(255, 210, 90))
	local cols = 3
	local gap = 14
	local w = math.floor((WIDTH - 10 - gap * (cols - 1)) / cols)
	local h = 300
	for i, key in PASS_ORDER do
		local info = PASSES[key]
		local def = Products.GamePasses[key]
		local col, row = (i - 1) % cols, (i - 1) // cols
		-- centre a short last row
		local inRow = math.min(cols, #PASS_ORDER - row * cols)
		local rowOffset = math.floor((cols - inRow) * (w + gap) / 2)
		local c = cardFrame(scroll, rowOffset + col * (w + gap), y + row * (h + gap), w, h, info.Color)
		art(c, UDim2.fromOffset(8, 8), UDim2.new(1, -16, 0, 130), info.Model())
		UIKit.Label({ Text = string.upper(def.Name), FontFace = Theme.Display, TextSize = 19, TextColor3 = info.Color:Lerp(Color3.new(1, 1, 1), 0.3), TextWrapped = true, Position = UDim2.fromOffset(14, 142), Size = UDim2.new(1, -28, 0, 44), ZIndex = 4, Parent = c })
		perksList(c, info.Perks, 14, 190, w - 28, 13)
		local b = priceButton(c, "", UDim2.new(0, 12, 1, -52), UDim2.new(1, -24, 0, 40))
		passButtons[key] = b
		b.Activated:Connect(function()
			ShopKit.Invoke("Store", "Prompt", "Pass", key)
		end)
		c.Activated:Connect(function()
			ShopKit.Invoke("Store", "Prompt", "Pass", key)
		end)
		if info.Ribbon then
			ribbon(c, info.Ribbon, info.Color)
		end
		shine(c)
		player:GetAttributeChangedSignal("Pass_" .. key):Connect(refreshPasses)
	end
	refreshPasses()
	y += math.ceil(#PASS_ORDER / cols) * (h + gap) + 8

	-- Packs ------------------------------------------------------------------------------------------------------
	for _, rowDef in PRODUCT_ROWS do
		y = sectionHeader(y, rowDef.Title, rowDef.Color)
		local n = #rowDef.Keys
		local pcols = math.max(4, n)
		local pw = math.floor((WIDTH - 10 - gap * (pcols - 1)) / pcols)
		local ph = 224
		for i, key in rowDef.Keys do
			local def = Products.DevProducts[key]
			local amount, unit = grantAmount(def)
			local k = next(def.Grant)
			local color = if k == "Credits" then GOLD elseif k == "Amber" then AMBER else Color3.fromRGB(120, 200, 255)
			local c = cardFrame(scroll, (i - 1) * (pw + gap), y, pw, ph, color)
			local model = if k == "Credits" then coins(math.min(5, i), 2 + i * 2) elseif k == "Amber" then amberCluster(if i == 1 then 4 else 8) else shards(if key == "Fossil1" then 4 else 9)
			art(c, UDim2.fromOffset(6, 6), UDim2.new(1, -12, 0, 104), model)
			UIKit.Label({ Text = amount, FontFace = Theme.Display, TextSize = 26, TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.2), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(4, 112), Size = UDim2.new(1, -8, 0, 30), ZIndex = 4, Parent = c })
			UIKit.Label({ Text = unit, FontFace = Theme.Mono, TextSize = 12, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(4, 142), Size = UDim2.new(1, -8, 0, 16), ZIndex = 4, Parent = c })
			if def.Badge then
				local badge = UIKit.Label({ Text = if def.BestValue then `BEST VALUE {def.Badge}` else `{def.Badge} BONUS`, FontFace = Theme.Mono, TextSize = 11, TextColor3 = Color3.fromRGB(20, 30, 16), TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = if def.BestValue then GOLD else Color3.fromRGB(120, 220, 110), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(if def.BestValue then 136 else 96, 18), ZIndex = 6, Parent = c })
				UIKit.Corner(badge, 9)
			end
			local b = priceButton(c, `R$ {def.Robux}`, UDim2.new(0, 10, 1, -50), UDim2.new(1, -20, 0, 38))
			local function buy()
				ShopKit.Invoke("Store", "Prompt", "Product", key)
			end
			b.Activated:Connect(buy)
			c.Activated:Connect(buy)
			if def.BestValue then
				shine(c)
			end
		end
		y += ph + 18
	end

	-- Server-wide -----------------------------------------------------------------------------------------------
	y = sectionHeader(y, "FOR THE WHOLE SERVER", Color3.fromRGB(255, 120, 90))
	local sw = math.floor((WIDTH - 10 - gap) / 2)
	local i = 0
	for _, key in { "ServerBoost", "SummonBloodMoon" } do
		local s = SERVER_ITEMS[key]
		local def = Products.DevProducts[key]
		local c = cardFrame(scroll, i * (sw + gap), y, sw, 150, s.Color)
		art(c, UDim2.fromOffset(6, 6), UDim2.fromOffset(130, 138), s.Model())
		UIKit.Label({ Text = s.Title, FontFace = Theme.Display, TextSize = 19, TextColor3 = s.Color:Lerp(Color3.new(1, 1, 1), 0.3), Position = UDim2.fromOffset(144, 14), Size = UDim2.new(1, -156, 0, 24), ZIndex = 4, Parent = c })
		UIKit.Label({ Text = s.Text, FontFace = Theme.MonoRegular, TextSize = 13, TextColor3 = Theme.Text, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(144, 44), Size = UDim2.new(1, -156, 0, 52), ZIndex = 4, Parent = c })
		local b = priceButton(c, `R$ {def.Robux}`, UDim2.new(0, 144, 1, -50), UDim2.new(1, -156, 0, 38))
		local function buy()
			ShopKit.Invoke("Store", "Prompt", "Product", key)
		end
		b.Activated:Connect(buy)
		c.Activated:Connect(buy)
		i += 1
	end
	y += 150 + 18

	-- Codes + group reward ------------------------------------------------------------------------------------
	y = sectionHeader(y, "REDEEM A CODE", Theme.Accent)
	local box = Instance.new("TextBox")
	box.PlaceholderText = "ENTER CODE"
	box.Text = ""
	box.ClearTextOnFocus = false
	box.FontFace = Theme.Mono
	box.TextSize = 18
	box.TextColor3 = Theme.Text
	box.PlaceholderColor3 = Theme.TextDim
	box.BackgroundColor3 = Color3.fromRGB(30, 33, 28)
	box.Position = UDim2.fromOffset(0, y)
	box.Size = UDim2.fromOffset(300, 44)
	box.Parent = scroll
	UIKit.Corner(box, 8)
	UIKit.Stroke(box, Theme.Accent, 1.5, 0.4)
	local redeem = Instance.new("TextButton")
	redeem.Text = "REDEEM"
	redeem.FontFace = Theme.Display
	redeem.TextSize = 17
	redeem.BackgroundColor3 = Theme.Accent
	redeem.TextColor3 = Theme.Panel
	redeem.Position = UDim2.fromOffset(310, y)
	redeem.Size = UDim2.fromOffset(130, 44)
	redeem.Parent = scroll
	UIKit.Corner(redeem, 8)
	redeem.Activated:Connect(function()
		local res = ShopKit.Invoke("Store", "Redeem", box.Text)
		if res.Ok then
			box.Text = ""
		end
	end)
	local group = Instance.new("TextButton")
	group.FontFace = Theme.Display
	group.TextSize = 15
	group.BackgroundColor3 = Color3.fromRGB(60, 120, 200)
	group.TextColor3 = Theme.Text
	group.Position = UDim2.fromOffset(452, y)
	group.Size = UDim2.fromOffset(WIDTH - 462, 44)
	group.Parent = scroll
	UIKit.Corner(group, 8)
	local function refreshGroup()
		local claimed = ClientData.Get("GroupRewardClaimed") == true
		group.Text = if claimed then "GROUP REWARD CLAIMED ✓" else `LIKE + JOIN GROUP: {Products.GroupReward.Credits} CR`
		group.AutoButtonColor = not claimed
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
	y += 60
	scroll.CanvasSize = UDim2.fromOffset(0, y)
end

return {
	Id = "Store",
	Title = "Store",
	Order = 9,
	Build = StoreApp.Build,
}
