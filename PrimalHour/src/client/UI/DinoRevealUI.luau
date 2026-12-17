-- DinoRevealUI (v158): makes "you can PLAY AS A DINO" the big, exciting thing it should be.
--  * ItemFx "DnaGained"   a small card under the top bar: the dino (as you met it), +DNA and its bar.
--                         The first DNA of a kind says "collect N to PLAY AS IT!"; a full bar opens a
--                         big NEW DINO READY! card (first one: "sequencing is FREE").
--  * ItemFx "DinoUnlocked"   SERUM READY: the dino spins in, "tap INJECT to become it".
--  * ItemFx "DinoTransformed" YOU ARE A ...! with your side and your 3 special moves.
-- Server side: HuntService.AddDNA, DinoModeService unlock / inject.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Dinos = require(Shared.Config.Dinos).List
local DinoMode = require(Shared.Config.DinoMode)
local DinoForms = require(Shared.Config.DinoForms)
local DinoBuilder = require(Shared.Modules.DinoBuilder)
local Net = require(Shared.Modules.Net)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local Cartoon = require(UI.Cartoon)
local ShopKit = require(UI.ShopKit)
local Sfx = require(Controllers.SfxController)

local player = Players.LocalPlayer

local DinoRevealUI = {}

local GOLD = Color3.fromRGB(255, 205, 70)
local DNA = Color3.fromRGB(120, 230, 160)
local PURPLE = Color3.fromRGB(200, 90, 255)
local WHITE = Color3.new(1, 1, 1)
local CENTER = Enum.TextXAlignment.Center

local gui: ScreenGui
local toast: Frame? = nil
local seenFirst: { [string]: boolean } = {}

local function mobile(): boolean
	return require(Controllers.Device).IsMobile()
end

local function tween(o: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function text(parent: Instance, s: string, size: number, props: { [string]: any }?): TextLabel
	local l = Cartoon.Text(parent, s, size, props)
	l.TextXAlignment = (props and props.TextXAlignment) or CENTER
	return l
end

local function fit(): number
	local cam = workspace.CurrentCamera
	local v = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	if mobile() then
		return math.clamp(v.Y / 720, 0.42, 0.62)
	end
	return math.clamp(math.min(v.X / 900, v.Y / 700), 0.5, 1)
end

local function dinoModel(species: string, theme: string?): Model?
	local def = Dinos[species]
	if not def then
		return nil
	end
	local ok, m = pcall(DinoBuilder.Build, species, math.min(def.Size or 6, 12), theme)
	return if ok then m else nil
end

local function rarity(species: string)
	local def = Dinos[species]
	return DinoMode.Rarity[def and def.Danger or "Docile"] or DinoMode.Rarity.Docile
end

local function fadeOut(holder: GuiObject, t: number?)
	for _, d in holder:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			tween(d, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
		elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
			tween(d, 0.3, { ImageTransparency = 1 })
		elseif d:IsA("ViewportFrame") then
			tween(d, 0.3, { ImageTransparency = 1 })
		elseif d:IsA("UIStroke") then
			tween(d, 0.3, { Transparency = 1 })
		end
	end
	Debris:AddItem(holder, t or 0.35)
end

-- Small DNA card ------------------------------------------------------------------------------------------------

local function dnaToast(d)
	if toast and toast.Parent then
		toast:Destroy()
	end
	local W, H = 340, 104
	local holder = Instance.new("Frame")
	holder.Name = "DnaToast"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, if mobile() then 64 else 96)
	holder.Size = UDim2.fromOffset(W, H)
	holder.Parent = gui
	toast = holder
	local s = Instance.new("UIScale")
	s.Scale = 0
	s.Parent = holder
	local r = rarity(d.Species)
	Cartoon.Card(holder, Color3.fromRGB(46, 74, 60), { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.36, Studs = false })
	local pic = Instance.new("Frame")
	pic.BackgroundTransparency = 1
	pic.Position = UDim2.fromOffset(6, 6)
	pic.Size = UDim2.fromOffset(H - 12, H - 12)
	pic.ZIndex = 3
	pic.Parent = holder
	ShopKit.Preview(pic, dinoModel(d.Species, d.Theme), 0.9).ZIndex = 3
	local x = H
	local first = (d.Have or 0) <= (d.Amount or 1) and not seenFirst[d.Species]
	seenFirst[d.Species] = true
	text(holder, `+{d.Amount} DNA`, 15, { TextColor3 = DNA, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 6), Size = UDim2.fromOffset(W - x - 8, 18), ZIndex = 4 })
	local name = text(holder, string.upper(d.Name or d.Species), 22, { FontFace = Cartoon.Title, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 24), Size = UDim2.fromOffset(W - x - 8, 26), ZIndex = 4 })
	name.TextScaled = true
	local _, set = Cartoon.Bar(holder, DNA, { Position = UDim2.fromOffset(x, 54), Size = UDim2.fromOffset(W - x - 12, 18), ZIndex = 4 })
	set(math.clamp(((d.Have or 0) - (d.Amount or 0)) / math.max(1, d.Need or 1), 0, 1))
	task.delay(0.35, function()
		set(math.clamp((d.Have or 0) / math.max(1, d.Need or 1), 0, 1))
	end)
	text(holder, `{d.Have}/{d.Need}`, 13, { Position = UDim2.fromOffset(x, 55), Size = UDim2.fromOffset(W - x - 12, 16), ZIndex = 6 })
	local tip = if first then `Collect {d.Need} to PLAY AS IT!` else `{math.max(0, d.Need - d.Have)} more to PLAY AS IT`
	text(holder, tip, 14, { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 76), Size = UDim2.fromOffset(W - x - 8, 20), ZIndex = 4 })
	tween(s, 0.3, { Scale = fit() * (if mobile() then 1.5 else 1) }, Enum.EasingStyle.Back)
	Sfx.Fx("Sparkle", nil, 0.5, if first then 1.2 else 1)
	task.delay(if first then 5 else 3.2, function()
		if holder.Parent then
			fadeOut(holder)
		end
	end)
	-- (a stroke in the rarity colour)
	local st = Instance.new("UIStroke")
	st.Color = r.Color
	st.Thickness = 3
	st.Parent = name
end

-- Big card ------------------------------------------------------------------------------------------------------

type BigOpts = { Caption: string, Title: string, Color: Color3, Species: string, Theme: string?, Lines: { string }, Button: string, Hold: number }

local function bigCard(o: BigOpts)
	local old = gui:FindFirstChild("BigCard")
	if old then
		old:Destroy()
	end
	if toast and toast.Parent then
		fadeOut(toast) -- (the small DNA card would show through behind it)
	end
	local W = 620
	local holder = Instance.new("Frame")
	holder.Name = "BigCard"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(W, 520)
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = holder

	local slab = Cartoon.Card(holder, o.Color:Lerp(Color3.fromRGB(30, 24, 20), 0.55), { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.5 })
	slab.ZIndex = 1
	local burst = Cartoon.Burst(holder, Cartoon.Lighten(o.Color, 0.5), 420, { ImageTransparency = 0.55, Position = UDim2.new(0.5, 0, 0, 190), ZIndex = 2 })
	task.spawn(function()
		while burst.Parent do
			burst.Rotation += 0.4
			task.wait()
		end
	end)
	local cap = text(holder, o.Caption, 26, { FontFace = Cartoon.Title, TextColor3 = GOLD, Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 30), ZIndex = 5 })
	cap.Rotation = -2
	local big = text(holder, o.Title, 52, { FontFace = Cartoon.Title, Position = UDim2.fromOffset(20, 48), Size = UDim2.new(1, -40, 0, 60), ZIndex = 5 })
	big.TextScaled = true
	big.Rotation = -2
	local stroke = Instance.new("UIStroke")
	stroke.Color = o.Color:Lerp(Cartoon.INK, 0.35)
	stroke.Thickness = 5
	stroke.Parent = big
	local pic = Instance.new("Frame")
	pic.BackgroundTransparency = 1
	pic.AnchorPoint = Vector2.new(0.5, 0)
	pic.Position = UDim2.new(0.5, 0, 0, 108)
	pic.Size = UDim2.fromOffset(250, 180)
	pic.ZIndex = 4
	pic.Parent = holder
	ShopKit.Preview(pic, dinoModel(o.Species, o.Theme), 0.8).ZIndex = 4
	local y = 296
	for i, line in o.Lines do
		local l = text(holder, line, if i == 1 then 22 else 18, {
			TextWrapped = true,
			TextColor3 = if i == 1 then WHITE else Color3.fromRGB(240, 228, 200),
			Position = UDim2.fromOffset(30, y),
			Size = UDim2.new(1, -60, 0, if i == 1 then 30 else 46),
			ZIndex = 5,
		})
		l.TextYAlignment = Enum.TextYAlignment.Top
		y += if i == 1 then 34 else 48
	end
	local function close()
		if holder.Parent then
			fadeOut(holder)
		end
	end
	local btn = Cartoon.Button({
		Parent = holder,
		Text = o.Button,
		Color = o.Color,
		Size = UDim2.fromOffset(220, 56),
		Bright = true,
	})
	btn.Activated:Connect(close)
	local bl = btn:FindFirstChildWhichIsA("TextLabel", true)
	if bl then
		bl.TextXAlignment = CENTER
	end
	btn.AnchorPoint = Vector2.new(0.5, 0)
	btn.Position = UDim2.new(0.5, 0, 0, y + 6)
	btn.ZIndex = 6
	holder.Size = UDim2.fromOffset(W, y + 78)
	burst.Position = UDim2.new(0.5, 0, 0, 200)

	local f = fit() * (if mobile() then 1.2 else 1)
	tween(scale, 0.4, { Scale = f }, Enum.EasingStyle.Back)
	Sfx.Fx("LevelUp", nil, 0.7, 1.1)
	pcall(function()
		require(Controllers.CameraController).FovPunch(6)
	end)
	task.delay(o.Hold, close)
end

-- Events --------------------------------------------------------------------------------------------------------

local function key(pc: string, phone: string): string
	return if mobile() then phone else pc
end

local function onDna(d)
	dnaToast(d)
	if d.Complete then
		task.spawn(function()
			task.wait(2.2)
			require(UI.Popups).WaitTurn("DinoReveal", 0.4, 12)
			local r = rarity(d.Species)
			bigCard({
				Caption = "DNA COMPLETE!",
				Title = "NEW DINO READY!",
				Color = r.Color,
				Species = d.Species,
				Theme = d.Theme,
				Lines = {
					`You can now PLAY AS A {string.upper(d.Name or d.Species)}!`,
					if d.Free
						then "Go to the GENE LAB in the base and tap SEQUENCE. Your first dino is FREE!"
						else "Go to the GENE LAB in the base and tap SEQUENCE to make its serum.",
				},
				Button = "AWESOME!",
				Hold = 9,
			})
		end)
	end
end

local function onUnlocked(d)
	local form = DinoForms.Get(d.Species, d.Theme)
	local r = rarity(d.Species)
	bigCard({
		Caption = "SERUM READY!",
		Title = string.upper(if form then form.Name else (Dinos[d.Species] and Dinos[d.Species].DisplayName or d.Species)),
		Color = r.Color,
		Species = d.Species,
		Theme = d.Theme,
		Lines = {
			"Tap INJECT on its card to BECOME this dino!",
			"Every look of it you met in the valley works: pick the one you like.",
		},
		Button = "LET'S GO!",
		Hold = 7,
	})
end

local function onTransformed(d)
	local good = d.Side ~= "Bad"
	local abilities = DinoMode.Abilities[d.Species] or {}
	local moves = {}
	for i, a in abilities do
		table.insert(moves, key(`[{i}] {a.Name}`, a.Name))
	end
	bigCard({
		Caption = if d.First then "YOUR FIRST DINO!" else "PRIMAL SERUM!",
		Title = `YOU ARE A {string.upper(d.Name or d.Species)}!`,
		Color = if good then Color3.fromRGB(70, 170, 255) else Color3.fromRGB(230, 50, 60),
		Species = d.Species,
		Theme = d.Theme,
		Lines = {
			if good then "GUARDIAN: fight wild dinos and protect the Rangers!" else "ROGUE: hunt the Rangers!",
			`{key("[Click] Bite", "BITE")}  ·  {table.concat(moves, "  ·  ")}`,
			key("[G] switch side  ·  [P] evolve  ·  [H] turn human", "SIDE switches side  ·  HUMAN turns you back"),
		},
		Button = "RAWR!",
		Hold = 8,
	})
	Sfx.Fx("Roar", nil, 0.8)
end

function DinoRevealUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_DinoReveal"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 60 -- (over the tablet: the SERUM READY card opens inside the Gene Lab)
	gui.Parent = player:WaitForChild("PlayerGui")

	Net.Get("ItemFx").OnClientEvent:Connect(function(kind, _, data)
		if type(data) ~= "table" or type(data.Species) ~= "string" or not Dinos[data.Species] then
			return
		end
		local ok, err = pcall(function()
			if kind == "DnaGained" then
				onDna(data)
			elseif kind == "DinoUnlocked" then
				onUnlocked(data)
			elseif kind == "DinoTransformed" then
				onTransformed(data)
			end
		end)
		if not ok then
			warn("[DinoRevealUI]", err)
		end
	end)
end

return DinoRevealUI
