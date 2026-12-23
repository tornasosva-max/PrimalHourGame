-- LevelUI (v138): the Explorer Level moments (Config.Levels, Server/Services/LevelService).
--  * ItemFx "ExplorerLevelUp" (to everyone): the player who levelled gets a big card: LEVEL UP!, the new
--    level and everything it opened: a NEW BIOME banner with confetti, the new gear (pictures + names,
--    "in the shops now") and new features. Plain levels say what the next unlock is. Everyone else sees
--    a golden pillar on that player and hears the chime.
--  * ItemFx "BiomeUnlocked" (to you): a biome opened outside the level rule (The Fracture).
--  * ItemFx "BiomeLocked" (to you): a soft bonk when the biome lock puts you back.
-- Cards queue up and never block the controls. UltimateUI waits for them before its CLASS RANK UP title
-- (LevelUI.After).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Levels = require(Shared.Config.Levels)
local Weapons = require(Shared.Config.Weapons)
local Gadgets = require(Shared.Config.Gadgets)
local Vehicles = require(Shared.Config.Vehicles)
local Classes = require(Shared.Config.Classes)
local Fishing = require(Shared.Config.Fishing)
local Mining = require(Shared.Config.Mining)
local Icons = require(Shared.Config.Icons)
local Net = require(Shared.Modules.Net)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local Cartoon = require(UI.Cartoon)
local Sfx = require(Controllers.SfxController)
local Vfx = require(Controllers.Vfx)

local player = Players.LocalPlayer

local LevelUI = {}

local GOLD = Color3.fromRGB(255, 205, 70)
local WHITE = Color3.new(1, 1, 1)
local INK = Cartoon.INK
local CENTER = Enum.TextXAlignment.Center

LevelUI.BiomeColors = Levels.BiomeColors

local CONFETTI = {
	Color3.fromRGB(255, 90, 90),
	Color3.fromRGB(255, 205, 70),
	Color3.fromRGB(90, 220, 120),
	Color3.fromRGB(80, 170, 255),
	Color3.fromRGB(230, 110, 255),
	Color3.fromRGB(255, 150, 50),
}

local gui: ScreenGui
local queue: { () -> number } = {} -- each shows a card and returns how long it stays up
local running = false
local busyUntil = 0

local function tween(o: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function text(parent: Instance, s: string, size: number, props: { [string]: any }?): TextLabel
	local l = Cartoon.Text(parent, s, size, props)
	l.TextXAlignment = (props and props.TextXAlignment) or CENTER
	return l
end

local function fovPunch(amount: number)
	pcall(function()
		require(Controllers.CameraController).FovPunch(amount)
	end)
end

local function shake(strength: number)
	pcall(function()
		require(Controllers.CameraShake).AddTrauma(strength)
	end)
end

local function viewportFit(): number
	local cam = workspace.CurrentCamera
	local v = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local fit = math.clamp(math.min(v.X / 760, v.Y / 600), 0.42, 1)
	-- v150 phones: a size smaller (the card filled the middle of the screen)
	if require(Controllers.Device).IsMobile() then
		fit = math.clamp(v.Y / 800, 0.4, 0.6)
	end
	return fit
end

-- Items ----------------------------------------------------------------------------------------------

local function itemKind(id: string): string
	if Classes.List[id] then
		return "CLASS"
	end
	local w = Weapons.List[id]
	if w then
		return if w.Category == "Melee" then "MELEE" else "WEAPON"
	end
	if Gadgets[id] then
		return "GADGET"
	end
	if Vehicles.List[id] then
		return "VEHICLE"
	end
	if Fishing.Rods[id] then
		return "FISHING ROD"
	end
	if Mining.Pickaxes[id] then
		return "PICKAXE"
	end
	return "GEAR"
end
LevelUI.ItemKind = itemKind

-- A picture for any gated id: its own icon where it has one, otherwise the shop's icon.
function LevelUI.ItemIcon(parent: Instance, id: string, size: number): ImageLabel | ViewportFrame
	-- v167: guns and swords show the real thing (one still 3D picture), not the same toy gun every time
	if Weapons.List[id] then
		local ShopKit = require(UI.ShopKit)
		local model = ShopKit.ItemModel(id)
		if model then
			local vp = ShopKit.Preview(parent, model, 0.6, true)
			vp.Size = UDim2.fromOffset(size * 1.5, size)
			return vp
		end
	end
	if Classes.List[id] then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromOffset(size, size)
		img.ScaleType = Enum.ScaleType.Fit
		Icons.ClassImage(img, id)
		img.Parent = parent
		return img
	end
	if Icons.HasItem(id) then
		return Cartoon.Icon(parent, id, size)
	end
	local w = Weapons.List[id]
	local name = if w then (if w.Category == "Melee" then "Melee" else "Guns")
		elseif Gadgets[id] then "Gadgets"
		elseif Vehicles.List[id] then "Garage"
		else "All"
	return Cartoon.Icon(parent, name, size)
end

-- Effects --------------------------------------------------------------------------------------------

local function flash(color: Color3, strength: number)
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1 - strength
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = 1
	f.Parent = gui
	local vignette = Instance.new("UIGradient")
	vignette.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.35, 0.75),
		NumberSequenceKeypoint.new(0.65, 0.75),
		NumberSequenceKeypoint.new(1, 0),
	})
	vignette.Parent = f
	tween(f, 0.8, { BackgroundTransparency = 1 })
	Debris:AddItem(f, 0.9)
end

local function confetti(n: number)
	for _ = 1, n do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = CONFETTI[math.random(#CONFETTI)]
		f.Size = UDim2.fromOffset(math.random(7, 11), math.random(12, 18))
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		local x = math.random()
		f.Position = UDim2.new(x, 0, 0, -math.random(10, 160))
		f.Rotation = math.random(0, 360)
		f.ZIndex = 12
		f.Parent = gui
		local t = 2.2 + math.random() * 1.6
		tween(f, t, {
			Position = UDim2.new(x + (math.random() - 0.5) * 0.3, 0, 1.06, 0),
			Rotation = f.Rotation + math.random(-600, 600),
		}, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		Debris:AddItem(f, t + 0.1)
	end
end

local function pillarOn(p: Player?, fallback: Vector3?, color: Color3)
	local character = p and p.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local at = if root then root.Position else fallback
	if not at or at.Magnitude < 1 then
		return
	end
	local gp = Vfx.Ground(at, 8)
	Vfx.LevelUp(gp or at - Vector3.new(0, 2.6, 0), { Color = color, Scale = 1 })
end

-- The card -------------------------------------------------------------------------------------------

type CardOpts = {
	Caption: string,
	Title: string,
	Color: Color3,
	Biome: string?,
	BiomeSub: string?,
	Items: { string }?,
	Features: { string }?,
	Footer: string?,
	Hold: number,
}

local function fadeOut(holder: Frame)
	tween(holder, 0.4, { Position = holder.Position - UDim2.fromScale(0, 0.06) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, d in holder:GetDescendants() do
		if d:IsA("TextLabel") then
			tween(d, 0.35, { TextTransparency = 1, TextStrokeTransparency = 1 })
		elseif d:IsA("ImageLabel") or d:IsA("ViewportFrame") then
			tween(d, 0.35, { ImageTransparency = 1 })
		elseif d:IsA("UIStroke") then
			tween(d, 0.35, { Transparency = 1 })
		elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
			tween(d, 0.35, { BackgroundTransparency = 1 })
		end
	end
	Debris:AddItem(holder, 0.45)
end

local function showCard(o: CardOpts): number
	local W = 700
	local holder = Instance.new("Frame")
	holder.Name = "LevelCard"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	-- (phones: lower, so it sits under the Journey card instead of over it)
	holder.Position = UDim2.fromScale(0.5, if require(Controllers.Device).IsMobile() then 0.56 else 0.42)
	holder.Size = UDim2.fromOffset(W, 200)
	holder.ZIndex = 2
	holder.Parent = gui
	local fit = viewportFit()
	local scale = Instance.new("UIScale")
	scale.Scale = fit * 2.1
	scale.Parent = holder

	-- dark plate behind everything so it reads on bright snow and lava
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.BackgroundColor3 = Color3.fromRGB(20, 14, 8)
	plate.BackgroundTransparency = 0.3
	plate.BorderSizePixel = 0
	plate.Position = UDim2.fromOffset(0, -10)
	plate.ZIndex = 1
	plate.Parent = holder
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.14, 0),
		NumberSequenceKeypoint.new(0.86, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = plate

	local y = 0
	-- v141: the big words are in the chunky title font
	local cap = text(holder, o.Caption, 32, {
		FontFace = Cartoon.Title,
		TextColor3 = GOLD,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, y),
		Size = UDim2.fromOffset(W - 20, 34),
		ZIndex = 4,
	})
	cap.Rotation = -2
	y += 34
	local big = text(holder, o.Title, 72, {
		FontFace = Cartoon.Title,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, y),
		Size = UDim2.fromOffset(W - 20, 80),
		ZIndex = 5,
	})
	big.Rotation = -2
	local stroke = Instance.new("UIStroke")
	stroke.Color = o.Color:Lerp(INK, 0.35)
	stroke.Thickness = 5
	stroke.Parent = big
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(WHITE, o.Color:Lerp(WHITE, 0.3))
	grad.Rotation = 90
	grad.Parent = big
	y += 90

	if o.Biome then
		local color = LevelUI.BiomeColors[o.Biome] or GOLD
		local band = Instance.new("Frame")
		band.Name = "Biome"
		band.BackgroundTransparency = 1
		band.AnchorPoint = Vector2.new(0.5, 0)
		band.Position = UDim2.new(0.5, 0, 0, y)
		band.Size = UDim2.fromOffset(560, 98)
		band.ZIndex = 3
		band.Parent = holder
		-- v141: a glossy card in the biome's colour with sun rays behind the name
		local slab = Cartoon.Card(band, color, { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.5, ZIndex = 3 })
		Cartoon.Burst(band, Cartoon.Lighten(color, 0.6), 300, { ImageTransparency = 0.6, ZIndex = 3 })
		text(band, "NEW PLACE OPEN!", 20, { Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 24), ZIndex = 4 })
		text(band, string.upper(Levels.BiomeName(o.Biome)), 46, { FontFace = Cartoon.Title, Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 52), ZIndex = 4 })
		Cartoon.Shine(slab, 2.2, 24)
		local bs = Instance.new("UIScale")
		bs.Scale = 0
		bs.Parent = band
		task.delay(0.3, function()
			tween(bs, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
		end)
		y += 106
		if o.BiomeSub then
			text(holder, o.BiomeSub, 17, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, y),
				Size = UDim2.fromOffset(W - 60, 22),
				ZIndex = 4,
			})
			y += 30
		end
	end

	local items = o.Items or {}
	if #items > 0 then
		text(holder, "NEW STUFF IN THE SHOPS!", 18, {
			TextColor3 = GOLD,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, y),
			Size = UDim2.fromOffset(W - 40, 24),
			ZIndex = 4,
		})
		y += 28
		local row = Instance.new("Frame")
		row.Name = "Items"
		row.BackgroundTransparency = 1
		row.AnchorPoint = Vector2.new(0.5, 0)
		row.Position = UDim2.new(0.5, 0, 0, y)
		row.Size = UDim2.fromOffset(W - 20, 114)
		row.ZIndex = 3
		row.Parent = holder
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = row
		local shown = math.min(#items, 4) -- (v153: 4 big pictures read better than 6 small ones)
		for i = 1, shown do
			local id = items[i]
			local tile = Instance.new("Frame")
			tile.Name = id
			tile.BackgroundTransparency = 1
			tile.Size = UDim2.fromOffset(102, 114)
			tile.LayoutOrder = i
			tile.ZIndex = 3
			tile.Parent = row
			Cartoon.Card(tile, Color3.fromRGB(43, 55, 148), { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.32, ZIndex = 3 })
			local icon = LevelUI.ItemIcon(tile, id, 54)
			icon.AnchorPoint = Vector2.new(0.5, 0)
			icon.Position = UDim2.new(0.5, 0, 0, 8)
			icon.ZIndex = 4
			local name = text(tile, Levels.ItemName(id), 14, {
				TextWrapped = true,
				Position = UDim2.fromOffset(5, 62),
				Size = UDim2.new(1, -10, 0, 32),
				ZIndex = 4,
			})
			name.TextScaled = true
			local c = Instance.new("UITextSizeConstraint")
			c.MaxTextSize = 14
			c.Parent = name
			text(tile, itemKind(id), 11, { TextColor3 = GOLD, Position = UDim2.fromOffset(4, 94), Size = UDim2.new(1, -8, 0, 14), ZIndex = 4 })
			local s = Instance.new("UIScale")
			s.Scale = 0
			s.Parent = tile
			task.delay(0.35 + i * 0.13, function()
				tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
				Sfx.Fx("Sparkle", nil, 0.5, 0.9 + i * 0.06)
			end)
		end
		y += 120
	end

	-- v153: the "ALSO NEW: a · b · c · d..." line only when there are no gear pictures, and short
	if o.Features and #o.Features > 0 and #items == 0 then
		local few = { o.Features[1], o.Features[2] }
		local line = text(holder, "NEW:  " .. table.concat(few, "  ·  "), 17, {
			TextWrapped = true,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, y),
			Size = UDim2.fromOffset(W - 60, 44),
			ZIndex = 4,
		})
		line.TextYAlignment = Enum.TextYAlignment.Top
		y += 48
	end
	if o.Footer then
		local foot = text(holder, o.Footer, 16, {
			TextColor3 = Color3.fromRGB(240, 228, 200),
			TextWrapped = true,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, y),
			Size = UDim2.fromOffset(W - 60, 40),
			ZIndex = 4,
		})
		foot.TextYAlignment = Enum.TextYAlignment.Top
		y += 44
	end
	holder.Size = UDim2.fromOffset(W, y)
	-- v167: starts under the dial / boss bar instead of over them
	local top = require(script.Parent.Lanes).Top(gui, W / 2 * fit) + 16
	local push = top - (holder.Position.Y.Scale * gui.AbsoluteSize.Y - y * fit / 2)
	if push > 0 then
		holder.Position += UDim2.fromOffset(0, math.floor(push))
	end
	plate.Size = UDim2.new(1, 0, 0, y + 20)

	tween(scale, 0.34, { Scale = fit }, Enum.EasingStyle.Back)
	task.spawn(function()
		local t0 = os.clock()
		while holder.Parent and os.clock() - t0 < o.Hold do
			stroke.Thickness = 4 + (math.sin((os.clock() - t0) * 9) + 1) * 1.4
			task.wait()
		end
	end)
	task.delay(o.Hold, fadeOut, holder)
	return o.Hold + 0.45
end

local function pump()
	if running then
		return
	end
	running = true
	task.spawn(function()
		while #queue > 0 do
			-- v153: not on top of the daily prize / tutorial card / tablet (waits up to 20 s, then shows anyway)
			require(script.Parent.Popups).WaitTurn("Level", 0.3, 20)
			local show = table.remove(queue, 1)
			local ok, hold = pcall(show)
			if not ok then
				warn("[LevelUI]", hold)
			end
			local t = if ok and type(hold) == "number" then hold else 0
			busyUntil = os.clock() + t
			task.wait(t)
		end
		running = false
	end)
end

local function enqueue(show: () -> number)
	table.insert(queue, show)
	pump()
end

-- Runs fn once no level card is on screen (UltimateUI's CLASS RANK UP waits for these).
function LevelUI.After(fn: () -> ())
	local wait = busyUntil - os.clock()
	if not running and wait <= 0 then
		fn()
	else
		task.delay(math.max(wait, 0.2) + 0.15, LevelUI.After, fn)
	end
end

function LevelUI.Busy(): boolean
	return running or os.clock() < busyUntil
end

-- What the next unlock is (for plain level cards and the Journey tracker).
function LevelUI.NextUnlock(level: number): (number?, string?)
	for l = level + 1, Levels.Max do
		local u = Levels.Unlocks[l]
		if u then
			if u.Biome then
				return l, `{string.upper(Levels.BiomeName(u.Biome))} opens!`
			end
			local names = {}
			for i, id in u.Items or {} do
				if i <= 2 then
					table.insert(names, Levels.ItemName(id))
				end
			end
			local more = #(u.Items or {}) - #names
			local s = table.concat(names, ", ")
			if more > 0 then
				s ..= ` +{more} more`
			end
			if s == "" then
				s = (u.Features or {})[1] or "something new"
			end
			return l, s
		end
	end
	return nil, nil
end

-- Events ---------------------------------------------------------------------------------------------

local function onMyLevelUp(data)
	local level = tonumber(data.Level) or 1
	local unlocks = if type(data.Unlocks) == "table" then data.Unlocks else {}
	local items, features, biomes = {}, {}, {}
	for _, u in unlocks do
		if type(u) == "table" then
			for _, id in u.Items or {} do
				table.insert(items, id)
			end
			for _, f in u.Features or {} do
				table.insert(features, f)
			end
			if u.Biome then
				table.insert(biomes, u.Biome)
			end
		end
	end
	local biome = biomes[#biomes]
	for i = 1, #biomes - 1 do
		table.insert(features, 1, `{Levels.BiomeName(biomes[i])} is open`)
	end
	local maxed = level >= Levels.Max
	local footer
	if maxed then
		footer = "You can REBIRTH now! Go to the TIME MACHINE upstairs in the HQ!"
	elseif #items == 0 and not biome then
		local at, what = LevelUI.NextUnlock(level)
		footer = if at then `LEVEL {at}: {what}` else nil
	end
	enqueue(function()
		Sfx.Fx("LevelUp")
		Sfx.Fx("LevelUpFanfare")
		if biome or maxed then
			task.delay(0.55, function()
				Sfx.Fx("RareDrop")
			end)
			confetti(if maxed then 70 else 46)
		end
		flash(if biome then LevelUI.BiomeColors[biome] or GOLD else GOLD, 0.35)
		fovPunch(if biome then 12 else 8)
		shake(0.2)
		pillarOn(player, nil, GOLD)
		return showCard({
			Caption = if maxed then "MAX LEVEL!" else "LEVEL UP!",
			Title = if maxed then `LEGEND  ·  LEVEL {level}` else `LEVEL {level}`,
			Color = GOLD,
			Biome = biome,
			BiomeSub = if biome then "Go explore!" else nil,
			Items = items,
			Features = features,
			Footer = footer,
			Hold = if maxed then 7 elseif biome then 6.2 elseif #items > 0 then 4.6 else 2.8,
		})
	end)
end

local function onBiomeUnlocked(data)
	local biome = tostring(data.Biome or "")
	enqueue(function()
		Sfx.Fx("LevelUpFanfare")
		task.delay(0.5, function()
			Sfx.Fx("RareDrop")
		end)
		confetti(40)
		flash(LevelUI.BiomeColors[biome] or GOLD, 0.35)
		fovPunch(10)
		return showCard({
			Caption = "A NEW PLACE OPENED!",
			Title = string.upper(Levels.BiomeName(biome)),
			Color = LevelUI.BiomeColors[biome] or GOLD,
			Footer = if type(data.Why) == "string" then data.Why else nil,
			Hold = 6,
		})
	end)
end

local lastBonk = 0
local function onBiomeLocked()
	if os.clock() - lastBonk < 1 then
		return
	end
	lastBonk = os.clock()
	Sfx.Fx("Bonk", nil, 0.8)
	flash(Color3.fromRGB(255, 70, 60), 0.25)
	shake(0.25)
end

function LevelUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_LevelFx"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 27 -- above the HUD and the Ultimate titles
	gui.Parent = player:WaitForChild("PlayerGui")

	Net.Get("ItemFx").OnClientEvent:Connect(function(kind, position, data)
		if kind ~= "ExplorerLevelUp" and kind ~= "BiomeUnlocked" and kind ~= "BiomeLocked" then
			return
		end
		if type(data) ~= "table" then
			return
		end
		if kind == "ExplorerLevelUp" then
			if data.Player == player then
				onMyLevelUp(data)
			else
				local who = if typeof(data.Player) == "Instance" then data.Player :: Player else nil
				pillarOn(who, if typeof(position) == "Vector3" then position else nil, GOLD)
				if typeof(position) == "Vector3" and position.Magnitude > 1 then
					Sfx.Fx("LevelUp", position)
				end
			end
		elseif kind == "BiomeUnlocked" then
			onBiomeUnlocked(data)
		else
			onBiomeLocked()
		end
	end)
end

return LevelUI
