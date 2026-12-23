-- Cartoon (v94): the chunky, colourful button style used for tabs and menus, built so that
-- younger players can read every button at a glance: a big painted icon (Config.Icons UI sheet),
-- the name next to it in bold white with a dark outline, a unique colour per button, a glossy
-- top-to-bottom gradient, faint diagonal stripes and a thick dark ink border. Selected buttons
-- are bright; the others are dimmer so you always know where you are.
--
--   Cartoon.Colors[id]                  the colour of each app / tab
--   Cartoon.Icon(parent, name, size)    ImageLabel with a cartoon icon
--   Cartoon.Button(opts) -> button, setSelected(bool)
--   Cartoon.Decorate(frame, spots)      fossils / leaves / ferns tucked around a panel's edges

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local UIKit = require(script.Parent.UIKit)
local Theme = UIKit.Theme

local Cartoon = {}

Cartoon.INK = Color3.fromRGB(18, 16, 43)

Cartoon.Colors = {
	-- tablet apps
	Map = Color3.fromRGB(30, 146, 255),
	Journal = Color3.fromRGB(214, 150, 52),
	Armory = Color3.fromRGB(242, 56, 52),
	Gear = Color3.fromRGB(52, 186, 70),
	Garage = Color3.fromRGB(255, 132, 20),
	Skills = Color3.fromRGB(255, 184, 16),
	GeneLab = Color3.fromRGB(162, 78, 246),
	Quests = Color3.fromRGB(8, 188, 164),
	Nursery = Color3.fromRGB(112, 206, 48),
	Crate = Color3.fromRGB(255, 88, 130),
	Store = Color3.fromRGB(255, 62, 148),
	Settings = Color3.fromRGB(92, 122, 176),
	Inventory = Color3.fromRGB(214, 112, 44),
	Crafting = Color3.fromRGB(92, 92, 246),
	Rebirth = Color3.fromRGB(12, 188, 236), -- v139 time-cyan
	-- sub tabs
	All = Color3.fromRGB(92, 122, 176),
	Guns = Color3.fromRGB(58, 172, 74),
	Melee = Color3.fromRGB(236, 92, 38),
	Boss = Color3.fromRGB(214, 34, 66),
	Weapons = Color3.fromRGB(242, 56, 52),
	Gadgets = Color3.fromRGB(30, 146, 255),
	Consumables = Color3.fromRGB(225, 70, 90),
	Backpacks = Color3.fromRGB(232, 124, 36),
	Kits = Color3.fromRGB(225, 70, 90),
	Armor = Color3.fromRGB(52, 118, 240),
	-- v107 fishing hut tabs
	FishSell = Color3.fromRGB(235, 175, 40),
	FishRods = Color3.fromRGB(40, 150, 200),
	FishLog = Color3.fromRGB(60, 170, 110),
	-- v113 pickaxe stand tabs
	MinePicks = Color3.fromRGB(150, 110, 70),
	MineForge = Color3.fromRGB(165, 80, 230),
	MineKits = Color3.fromRGB(225, 70, 90),
	MineSell = Color3.fromRGB(235, 175, 40),
	-- v142 classes app tabs
	ClassPick = Color3.fromRGB(230, 165, 30),
	SkillTree = Color3.fromRGB(55, 140, 230),
}

local function lighten(c: Color3, k: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), k)
end
local function darken(c: Color3, k: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), k)
end
Cartoon.Lighten, Cartoon.Darken = lighten, darken

function Cartoon.Icon(parent: Instance, name: string, size: number, props: { [string]: any }?): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = "Icon"
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromOffset(size, size)
	img.ScaleType = Enum.ScaleType.Fit
	if not Icons.HasUI(name) and Icons.HasItem(name) then
		Icons.ItemImage(img, name) -- item / fish pictures work as icons too (v108)
	else
		Icons.UIImage(img, name)
	end
	for k, v in props or {} do
		(img :: any)[k] = v
	end
	img.Parent = parent
	return img
end


-- Is it really on screen? (every parent visible, its ScreenGui on)
local function onScreen(gui: GuiObject): boolean
	local node: Instance? = gui
	while node do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		elseif node:IsA("LayerCollector") then
			return node.Enabled
		end
		node = node.Parent
	end
	return false
end

-- Living icons: every second or so ONE icon on screen does a little hop, like it noticed you. One
-- shared loop and one short tween at a time, so it costs nothing on phones.
local living: { GuiObject } = {}
local livingLoop = false
local function alive(icon: GuiObject)
	table.insert(living, icon)
	if livingLoop then
		return
	end
	livingLoop = true
	task.spawn(function()
		while true do
			task.wait(0.9 + math.random() * 0.8)
			local shown = {}
			for i = #living, 1, -1 do
				local g = living[i]
				if not g:IsDescendantOf(game) then
					table.remove(living, i)
				elseif onScreen(g) then
					table.insert(shown, g)
				end
			end
			if #shown > 0 then
				local g = shown[math.random(#shown)]
				local home = g:GetAttribute("Home") or g.Position
				g:SetAttribute("Home", home)
				local side = if math.random() < 0.5 then -1 else 1
				TweenService:Create(g, TweenInfo.new(0.13, Enum.EasingStyle.Quad), { Position = home - UDim2.fromScale(0, 0.16), Rotation = 11 * side }):Play()
				task.wait(0.13)
				TweenService:Create(g, TweenInfo.new(0.65, Enum.EasingStyle.Elastic), { Position = home, Rotation = 0 }):Play()
			end
		end
	end)
end
Cartoon.Alive = alive


export type ButtonOptions = {
	Parent: Instance,
	Name: string?,
	Icon: string?,
	Text: string,
	Color: Color3?,
	Size: UDim2?,
	LayoutOrder: number?,
	TextSize: number?,
	IconSize: number?,
	Vertical: boolean?, -- icon on top, name underneath (square tiles)
	Key: string?, -- small key badge in the corner (e.g. "M")
	Corner: number?,
	Bright: boolean?, -- always full colour (launch tiles that are never "selected")
}

-- v155: a thick, round ink outline (UIStroke) instead of Roblox's thin 1 px text stroke, so every
-- cartoon label reads like a toy sticker. It follows the label's TextTransparency (fades) and its
-- TextStrokeColor3. A label that asked for no stroke (TextStrokeTransparency 1) gets none.
local function inkOutline(l: TextLabel, size: number)
	local base = l.TextStrokeTransparency
	if base >= 1 or l:FindFirstChild("Ink") then
		return
	end
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Ink"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = l.TextStrokeColor3
	stroke.Thickness = math.clamp(size * 0.1, 1.4, 4) * (1 - base * 0.5)
	stroke.Transparency = base
	stroke.Parent = l
	l.TextStrokeTransparency = 1
	l:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		stroke.Transparency = math.max(base, l.TextTransparency)
	end)
	l:GetPropertyChangedSignal("TextStrokeColor3"):Connect(function()
		stroke.Color = l.TextStrokeColor3
	end)
end
Cartoon.InkOutline = inkOutline

-- Big readable label: white, chunky font, dark outline.
local function label(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = UIKit.Label({
		Name = "Label",
		Text = text,
		FontFace = Theme.Display,
		TextSize = size,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = Cartoon.INK,
		TextStrokeTransparency = 0,
		TextScaled = false,
		Parent = parent,
	})
	for k, v in props or {} do
		(l :: any)[k] = v
	end
	l.Active = false
	inkOutline(l, size)
	return l
end

-- Puts the kit's button / card art on an image: right slices, and never more corner than there is height.
local function cardArt(img: ImageLabel, button: boolean, sliceScale: number, h: number)
	img.Image = if button then Icons.Pre.Btn else Icons.Pre.Card
	img.ScaleType = Enum.ScaleType.Slice
	img.SliceCenter = if button then Rect.new(60, 60, 196, 164) else Rect.new(60, 60, 196, 184)
	local need = if button then 154 else 134
	img.SliceScale = if h > 0 then math.min(sliceScale, h / need) else sliceScale
end

-- v167: a candy button with a fat 3D lip. The picture is big and pops out of it (no disc behind it),
-- the name is in the chunky title font. Picked = full colour with a white ring; the others sink back
-- into the navy, so you always see where you are.
function Cartoon.Button(o: ButtonOptions): (TextButton, (boolean) -> ())
	local color = o.Color or Cartoon.Colors[o.Name or ""] or Theme.Accent
	local size = o.Size or UDim2.fromOffset(150, 46)
	local h = if size.Y.Offset > 0 then size.Y.Offset else 46
	local b = Instance.new("TextButton")
	b.Name = o.Name or o.Text
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.LayoutOrder = o.LayoutOrder or 0
	b.Size = size
	b.ClipsDescendants = false
	b.Parent = o.Parent

	local slab = Instance.new("ImageLabel")
	slab.Name = "Slab"
	slab.BackgroundTransparency = 1
	cardArt(slab, true, math.clamp(h / 170, 0.2, 0.42), h)
	slab.Size = UDim2.fromScale(1, 1)
	slab.Parent = b

	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0, math.floor(52 * slab.SliceScale))
	ringCorner.Parent = b
	local ring = Instance.new("UIStroke")
	ring.Name = "Ring"
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Color = Color3.new(1, 1, 1)
	ring.Thickness = 3
	ring.Enabled = false
	ring.Parent = b

	-- (still called Medallion: screens look it up to put their own picture in)
	local function medallion(px: number, anchor: Vector2, pos: UDim2)
		local m = Instance.new("Frame")
		m.Name = "Medallion"
		m.BackgroundTransparency = 1
		m.AnchorPoint = anchor
		m.Position = pos
		m.Size = UDim2.fromOffset(px, px)
		m.ZIndex = 2
		m.Parent = b
		if o.Icon then
			alive(Cartoon.Icon(m, o.Icon, px, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 }))
		end
	end

	local textSize = o.TextSize or (if o.Vertical then 12 else 14)
	if o.Vertical then
		local px = math.floor((o.IconSize or math.floor(h * 0.6)) * 1.2)
		medallion(px, Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -math.floor(textSize * 0.95) - math.floor(26 * slab.SliceScale * 0.6)))
		local l = label(b, o.Text, textSize, { FontFace = Theme.Title, TextXAlignment = Enum.TextXAlignment.Center, TextScaled = true, TextWrapped = false, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 1, 1, -math.floor(26 * slab.SliceScale * 0.55)), Size = UDim2.new(1, -2, 0, textSize + 3), ZIndex = 4 })
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = textSize
		cap.MinTextSize = 5
		cap.Parent = l
	else
		local x = 10
		if o.Icon then
			local px = math.floor((o.IconSize or (h + 6)) * 1.02)
			medallion(px, Vector2.new(0, 0.5), UDim2.new(0, -5, 0.5, -3))
			x = px - 1
		end
		local l = label(b, o.Text, textSize, { FontFace = Theme.Title, TextXAlignment = if o.Icon then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center, TextWrapped = false, TextScaled = true, Position = UDim2.new(0, x, 0.5, -math.floor(13 * slab.SliceScale)), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.new(1, -x - 8, 0, textSize + 2), ZIndex = 3 })
		-- long names shrink a little instead of wrapping onto two lines
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = textSize
		cap.MinTextSize = 5
		cap.Parent = l
	end
	if o.Key then
		local key = label(b, o.Key, 11, {
			Name = "Key",
			TextXAlignment = Enum.TextXAlignment.Center,
			BackgroundTransparency = 0,
			BackgroundColor3 = Cartoon.INK,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 4, 0, -4),
			Size = UDim2.fromOffset(18, 18),
			ZIndex = 4,
		})
		UIKit.Corner(key, 5)
		UIKit.Stroke(key, Color3.new(1, 1, 1), 1.5, 0.1)
	end

	local scale = Instance.new("UIScale")
	scale.Parent = b
	local selected = false
	local hovered = false
	local function paint()
		local on = selected or o.Bright or hovered
		slab.ImageColor3 = if on then color else color:Lerp(Color3.fromRGB(66, 78, 204), 0.88)
		ring.Enabled = selected
	end
	local function tweenTo(s: number, t: number?)
		TweenService:Create(scale, TweenInfo.new(t or 0.12, Enum.EasingStyle.Back), { Scale = s }):Play()
	end
	local function setSelected(v: boolean)
		selected = v
		paint()
		tweenTo(if v then 1.05 else 1, 0.18)
	end
	b.MouseEnter:Connect(function()
		hovered = true
		paint()
		tweenTo(if selected then 1.07 else 1.05)
		-- a little wiggle so it feels alive
		b.Rotation = -4
		TweenService:Create(b, TweenInfo.new(0.45, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
	end)
	b.MouseLeave:Connect(function()
		hovered = false
		paint()
		tweenTo(if selected then 1.05 else 1)
	end)
	b.MouseButton1Down:Connect(function()
		tweenTo(0.93, 0.06)
	end)
	b.MouseButton1Up:Connect(function()
		tweenTo(if selected then 1.05 else 1, 0.14)
	end)
	paint()
	return b, setSelected
end
-- (v167: the ferns, leaves and bones round every panel are gone. Kept so callers still work.)
Cartoon.EDGE_DECOR = {}
function Cartoon.Decorate(frame: GuiObject, _spots: { any }?, _zIndex: number?): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Decor"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(0, 0)
	holder.Visible = false
	holder.Parent = frame
	return holder
end

-- v104 HUD pieces ---------------------------------------------------------------------------------

-- The window frame (9-slice) filling `parent`, tinted `color`, with comic dots over its header.
function Cartoon.Slab(parent: Instance, color: Color3, sliceScale: number?): ImageLabel
	local slab = Instance.new("ImageLabel")
	slab.Name = "Slab"
	slab.BackgroundTransparency = 1
	slab.Image = Icons.Pre.Window
	slab.ScaleType = Enum.ScaleType.Slice
	slab.SliceCenter = Rect.new(76, 76, 180, 170)
	slab.SliceScale = (sliceScale or 0.45) * 0.9
	slab.Size = UDim2.fromScale(1, 1)
	slab.ImageColor3 = color
	slab.Parent = parent
	Cartoon.Dots(slab, { Position = UDim2.fromOffset(14, 14), Size = UDim2.new(1, -28, 0, 64) })
	return slab
end

-- A plain rounded see-through box (HUD panels that sit over the world).
function Cartoon.Soft(parent: Instance?, color: Color3, props: { [string]: any }?): ImageLabel
	local s = Instance.new("ImageLabel")
	s.Name = "Soft"
	s.BackgroundTransparency = 1
	s.Image = Icons.Pre.Soft
	s.ImageColor3 = color
	s.ImageTransparency = 0.28
	s.ScaleType = Enum.ScaleType.Slice
	s.SliceCenter = Rect.new(50, 50, 206, 206)
	s.SliceScale = 0.4
	for k, v in props or {} do
		(s :: any)[k] = v
	end
	s.Parent = parent
	return s
end

-- Comic dots fading downwards (window headers, big cards).
function Cartoon.Dots(surface: GuiObject, props: { [string]: any }?): ImageLabel
	local d = Instance.new("ImageLabel")
	d.Name = "Dots"
	d.BackgroundTransparency = 1
	d.Image = Icons.Pre.Dots
	d.ImageTransparency = 0.82
	d.ScaleType = Enum.ScaleType.Tile
	d.TileSize = UDim2.new(0, 256, 1, 0)
	d.ZIndex = surface.ZIndex
	d.Active = false
	d.Interactable = false
	for k, v in props or {} do
		(d :: any)[k] = v
	end
	d.Parent = surface
	return d
end

-- A faint tile of footprints and eggs over a dark surface.
function Cartoon.Pattern(surface: GuiObject, transparency: number?, props: { [string]: any }?): ImageLabel
	local d = Instance.new("ImageLabel")
	d.Name = "Pattern"
	d.BackgroundTransparency = 1
	d.Image = Icons.Pre.Pattern
	d.ImageColor3 = Color3.fromRGB(150, 170, 255)
	d.ImageTransparency = transparency or 0.92
	d.ScaleType = Enum.ScaleType.Tile
	d.TileSize = UDim2.fromOffset(150, 150)
	d.Size = UDim2.fromScale(1, 1)
	d.ZIndex = surface.ZIndex
	d.Active = false
	d.Interactable = false
	for k, v in props or {} do
		(d :: any)[k] = v
	end
	d.Parent = surface
	return d
end

-- One item picture (Icons.ItemImage) in a clear holder. Returns holder, icon.
function Cartoon.ItemMedal(parent: Instance, size: number, _color: Color3, itemId: string): (ImageLabel, ImageLabel)
	local medal = Instance.new("ImageLabel")
	medal.Name = "Medallion"
	medal.BackgroundTransparency = 1
	medal.Size = UDim2.fromOffset(size, size)
	medal.ZIndex = 2
	medal.Parent = parent
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(1, 1)
	icon.ZIndex = 3
	Icons.ItemImage(icon, itemId)
	icon.Parent = medal
	return medal, icon
end

-- Bold white text with the dark ink outline (Display font).
function Cartoon.Text(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	return label(parent, text, size, props)
end

-- A row of tab buttons (like the Gear / Armory tabs). tabs: { { Id, Text, Icon } }.
-- Returns select(id) so the caller can switch tabs from code.
function Cartoon.TabRow(parent: Instance, tabs: { any }, onSelect: (string) -> (), opts: { [string]: any }?): (Frame, (string) -> ())
	local o = opts or {}
	local row = Instance.new("Frame")
	row.Name = "Tabs"
	row.BackgroundTransparency = 1
	row.Position = o.Position or UDim2.fromOffset(14, 38)
	row.Size = o.Size or UDim2.new(1, -28, 0, 44)
	row.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 10)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	local setters = {}
	local function select(id: string)
		for tid, set in setters do
			set(tid == id)
		end
		onSelect(id)
	end
	for i, t in tabs do
		local b, set = Cartoon.Button({
			Parent = row,
			Name = t[1],
			Text = t[2],
			Icon = t[3],
			Color = Cartoon.Colors[t[1]],
			LayoutOrder = i,
			Size = UDim2.fromOffset(o.Width or 150, o.Height or 36),
			TextSize = if (o.Height or 36) >= 40 then 19 else 15,
			IconSize = (o.Height or 36) - 1, -- (stays inside: the row sits right under the window's edge)
		})
		setters[t[1]] = set
		b.Activated:Connect(function()
			select(t[1])
		end)
	end
	return row, select
end

-- v141 cartoon kit -------------------------------------------------------------------------------
-- Glossy plastic cards, windows, stickers, ribbons, bars and a shine sweep, so every screen can share
-- one look. All art is white/grey and tinted with ImageColor3 (Icons.Pre.Card / Pill / Ribbon /
-- Sticker / Burst / Glow). Nothing here runs every frame: the shine is one short tween every few
-- seconds, and only while it is on screen.

Cartoon.Title = Theme.Title or Theme.Display
Cartoon.Body = Theme.Body or Theme.Mono

local CREAM = Color3.fromRGB(226, 234, 255)
Cartoon.CREAM = CREAM -- (v167: a cool near-white, for small text on navy)
Cartoon.WELL = Color3.fromRGB(23, 28, 86) -- the dark inside of windows and cards
Cartoon.GREEN = Color3.fromRGB(56, 214, 74)
Cartoon.GOLD = Color3.fromRGB(255, 200, 36)
Cartoon.PINK = Color3.fromRGB(255, 78, 160)
Cartoon.RED = Color3.fromRGB(255, 58, 78)
Cartoon.BLUE = Color3.fromRGB(38, 134, 255)
Cartoon.PURPLE = Color3.fromRGB(156, 84, 255)

local function apply(inst: Instance, props: { [string]: any }?)
	for k, v in props or {} do
		(inst :: any)[k] = v
	end
end

-- A glossy plastic card (9-slice) as an ImageLabel, or an ImageButton when `button` is true.
-- Children render on top of it. sliceScale ~0.3 (small chips) .. 0.6 (big panels).
function Cartoon.Card(parent: Instance?, color: Color3, props: { [string]: any }?, button: boolean?): ImageLabel
	local c = Instance.new(if button then "ImageButton" else "ImageLabel") :: any
	c.Name = "Card"
	c.BackgroundTransparency = 1
	c.ImageColor3 = color
	if button then
		c.AutoButtonColor = false
	end
	local slice = 0.4
	for k, v in props or {} do
		if k == "SliceScale" then
			slice = v
		elseif k ~= "Studs" then -- (v167: no studs on the UI any more)
			c[k] = v
		end
	end
	cardArt(c, button == true, slice, if c.Size.Y.Scale == 0 then c.Size.Y.Offset else 0)
	c.Parent = parent
	return c
end

-- Big bold white text in the title font (Luckiest Guy) with the dark ink outline.
function Cartoon.TitleText(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = "Title"
	l.BackgroundTransparency = 1
	l.FontFace = Cartoon.Title
	l.Text = text
	l.TextSize = size
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeColor3 = Cartoon.INK
	l.TextStrokeTransparency = 0
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Size = UDim2.new(1, 0, 0, size + 6)
	l.Active = false
	apply(l, props)
	inkOutline(l, size * 1.4)
	-- a sunny shine down the letters (top white, bottom a touch of gold)
	if size >= 20 then
		local g = Instance.new("UIGradient")
		g.Name = "TitleShine"
		g.Rotation = 90
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.55, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 226, 120)),
		})
		g.Parent = l
	end
	l.Parent = parent
	return l
end

-- Friendly body text (Fredoka One), cream, wrapped.
function Cartoon.BodyText(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = "Body"
	l.BackgroundTransparency = 1
	l.FontFace = Cartoon.Body
	l.Text = text
	l.TextSize = size
	l.TextColor3 = CREAM
	l.TextWrapped = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Size = UDim2.new(1, 0, 0, size + 4)
	l.Active = false
	apply(l, props)
	l.Parent = parent
	return l
end

-- Hover grow + press squish for any button (one short tween per event, nothing per frame).
function Cartoon.Bouncy(b: GuiButton, hover: number?, press: number?)
	local scale = b:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = b
	local up = hover or 1.06
	local function to(s: number, t: number)
		TweenService:Create(scale, TweenInfo.new(t, Enum.EasingStyle.Back), { Scale = s }):Play()
	end
	local over = false
	b.MouseEnter:Connect(function()
		over = true
		to(up, 0.12)
	end)
	b.MouseLeave:Connect(function()
		over = false
		to(1, 0.12)
	end)
	b.MouseButton1Down:Connect(function()
		to(press or 0.92, 0.06)
	end)
	b.MouseButton1Up:Connect(function()
		to(if over then up else 1, 0.12)
	end)
	return scale
end

export type GlossOptions = {
	Parent: Instance,
	Text: string,
	Color: Color3?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Icon: string?,
	IconSize: number?,
	TextSize: number?,
	Name: string?,
	LayoutOrder: number?,
	ZIndex: number?,
	Font: Font?,
}

-- A glossy plastic button (BUY / CLAIM / GO): bright card, big ink-outlined text, optional icon.
-- Returns the button and its text label.
function Cartoon.GlossButton(o: GlossOptions): (ImageButton, TextLabel)
	local size = o.Size or UDim2.fromOffset(160, 48)
	local h = if size.Y.Offset > 0 then size.Y.Offset else 48
	local b = Cartoon.Card(nil, o.Color or Cartoon.GREEN, {
		Name = o.Name or "Button",
		Size = size,
		Position = o.Position or UDim2.new(),
		AnchorPoint = o.AnchorPoint or Vector2.zero,
		LayoutOrder = o.LayoutOrder or 0,
		SliceScale = math.clamp(h / 155, 0.18, 0.5),
		ZIndex = o.ZIndex or 1,
	}, true) :: any
	local x = 0
	if o.Icon then
		local px = o.IconSize or math.floor(h * 0.78)
		Cartoon.Icon(b, o.Icon, px, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, math.floor(h * 0.18), 0.5, -1), ZIndex = (o.ZIndex or 1) + 1 })
		x = px + math.floor(h * 0.18)
	end
	local ts = o.TextSize or math.floor(h * 0.42)
	local l = label(b, o.Text, ts, {
		FontFace = o.Font or Theme.Title,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, x + 8, 0.5, -math.floor(h * 0.05)),
		Size = UDim2.new(1, -x - 18, 0, ts + 4),
		TextScaled = true,
		ZIndex = (o.ZIndex or 1) + 1,
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = ts
	cap.MinTextSize = 8
	cap.Parent = l
	Cartoon.Bouncy(b)

	b.Parent = o.Parent
	return b, l
end

-- A starburst sticker with text (BEST VALUE, +15%, NEW). Tilted a little.
function Cartoon.Sticker(parent: Instance, text: string, color: Color3, size: number, props: { [string]: any }?): ImageLabel
	local s = Instance.new("ImageLabel")
	s.Name = "Sticker"
	s.BackgroundTransparency = 1
	s.Image = Icons.Pre.Sticker
	s.ImageColor3 = color
	s.Size = UDim2.fromOffset(size, size)
	s.Rotation = -12
	s.ZIndex = 8
	apply(s, props)
	local l = label(s, text, math.floor(size * 0.22), {
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.78, 0.7),
		TextScaled = true,
		ZIndex = s.ZIndex + 1,
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = math.floor(size * 0.24)
	cap.Parent = l
	s.Parent = parent
	return s
end

-- A banner ribbon with folded tails and its text (section titles, "MOST POPULAR").
function Cartoon.Ribbon(parent: Instance, text: string, color: Color3, props: { [string]: any }?): ImageLabel
	local r = Instance.new("ImageLabel")
	r.Name = "Ribbon"
	r.BackgroundTransparency = 1
	r.Image = Icons.Pre.Ribbon
	r.ImageColor3 = color
	r.ScaleType = Enum.ScaleType.Slice
	r.SliceCenter = Rect.new(120, 20, 392, 108)
	r.Size = UDim2.fromOffset(260, 44)
	r.ZIndex = 6
	apply(r, props)
	local h = if r.Size.Y.Offset > 0 then r.Size.Y.Offset else 44
	r.SliceScale = h / 128
	local ts = math.floor(h * 0.42)
	label(r, text, ts, {
		FontFace = Cartoon.Title,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, h * 0.62, 0, 0),
		Size = UDim2.new(1, -h * 1.24, 0.82, 0),
		TextScaled = true,
		ZIndex = r.ZIndex + 1,
	})
	r.Parent = parent
	return r
end

-- A chunky progress bar (dark track + coloured glossy fill). Returns the bar and set(fraction).
function Cartoon.Bar(parent: Instance, color: Color3, props: { [string]: any }?): (ImageLabel, (number) -> ())
	local track = Instance.new("ImageLabel")
	track.Name = "Bar"
	track.BackgroundTransparency = 1
	track.Image = Icons.Pre.Pill
	track.ImageColor3 = Color3.fromRGB(38, 46, 126)
	track.ScaleType = Enum.ScaleType.Slice
	track.SliceCenter = Rect.new(32, 31, 96, 33)
	track.Size = UDim2.fromOffset(200, 22)
	apply(track, props)
	local h = if track.Size.Y.Offset > 0 then track.Size.Y.Offset else 22
	track.SliceScale = h / 64
	local clip = Instance.new("Frame")
	clip.Name = "Clip"
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.Size = UDim2.fromScale(0, 1)
	clip.ZIndex = track.ZIndex
	clip.Parent = track
	local fill = track:Clone()
	fill.Name = "Fill"
	fill.ImageColor3 = color
	for _, c in fill:GetChildren() do
		c:Destroy()
	end
	fill.Position = UDim2.new()
	fill.AnchorPoint = Vector2.zero
	fill.Size = UDim2.fromScale(1, 1)
	fill.ZIndex = track.ZIndex
	fill.Parent = clip
	local function set(f: number)
		f = math.clamp(f, 0, 1)
		clip.Visible = f > 0.001
		clip.Size = UDim2.fromScale(f, 1)
		fill.Size = UDim2.fromScale(if f > 0.001 then 1 / f else 1, 1)
	end
	set(0)
	track.Parent = parent
	return track, set
end

-- A short white shine sweeping across `gui` every few seconds, only while it is on screen.
function Cartoon.Shine(gui: GuiObject, period: number?, corner: number?)
	local sweep = Instance.new("Frame")
	sweep.Name = "Shine"
	sweep.BackgroundColor3 = Color3.new(1, 1, 1)
	sweep.BorderSizePixel = 0
	sweep.Size = UDim2.fromScale(1, 1)
	sweep.ZIndex = gui.ZIndex + 4
	sweep.Active = false
	sweep.Interactable = false
	sweep.Parent = gui
	if corner then
		UIKit.Corner(sweep, corner)
	end
	local g = Instance.new("UIGradient")
	g.Rotation = 18
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Offset = Vector2.new(-1, 0)
	g.Parent = sweep
	task.spawn(function()
		task.wait(math.random() * 2)
		while sweep.Parent do
			local shown = gui.AbsoluteSize.X > 0
			local node: Instance? = gui
			while shown and node do
				if node:IsA("GuiObject") and not node.Visible then
					shown = false
				elseif node:IsA("LayerCollector") then
					shown = node.Enabled
					break
				end
				node = node.Parent
			end
			if shown then
				g.Offset = Vector2.new(-1, 0)
				TweenService:Create(g, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Offset = Vector2.new(1, 0) }):Play()
			end
			task.wait((period or 4) + math.random() * 1.5)
		end
	end)
	return sweep
end

-- Sunburst rays behind something special (static: no spinning, so it costs nothing).
function Cartoon.Burst(parent: Instance, color: Color3, size: number, props: { [string]: any }?): ImageLabel
	local b = Instance.new("ImageLabel")
	b.Name = "Burst"
	b.BackgroundTransparency = 1
	b.Image = Icons.Pre.Burst
	b.ImageColor3 = color
	b.ImageTransparency = 0.35
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(0.5, 0.5)
	b.Size = UDim2.fromOffset(size, size)
	b.Active = false
	apply(b, props)
	b.Parent = parent
	return b
end

-- A soft round glow (behind icons and rewards).
function Cartoon.Glow(parent: Instance, color: Color3, size: number, props: { [string]: any }?): ImageLabel
	local b = Instance.new("ImageLabel")
	b.Name = "Glow"
	b.BackgroundTransparency = 1
	b.Image = Icons.Pre.Glow
	b.ImageColor3 = color
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(0.5, 0.5)
	b.Size = UDim2.fromOffset(size, size)
	b.Active = false
	apply(b, props)
	b.Parent = parent
	return b
end

-- (v155 toy-brick studs: gone from the UI in v167. StudTop draws nothing, StudFace is a faint pattern.)
function Cartoon.StudTop(brick: GuiObject, _color: Color3, _o: any?): Frame
	local row = Instance.new("Frame")
	row.Name = "StudTop"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(0, 0)
	row.Visible = false
	row.Parent = brick
	return row
end
function Cartoon.StudFace(surface: GuiObject, _color: Color3, o: any?): ImageLabel
	local opt = o or {}
	return Cartoon.Pattern(surface, 0.94, { Position = opt.Position or UDim2.fromOffset(6, 6), Size = opt.Size or UDim2.new(1, -12, 1, -12), ZIndex = opt.ZIndex or surface.ZIndex })
end

-- Pops a window open: a quick grow from 85% with a little overshoot. Uses the window's own UIScale
-- (one UIScale per object), ending at its "Fit" size.
function Cartoon.PopIn(gui: GuiObject, from: number?)
	local sc = gui:FindFirstChildOfClass("UIScale")
	if not sc then
		local s = Instance.new("UIScale")
		s.Name = "PopScale"
		s.Parent = gui
		sc = s
	end
	local scale = sc :: UIScale
	local target = scale:GetAttribute("Fit") or 1
	scale.Scale = target * (from or 0.85)
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
end

-- Keeps a fixed-size window inside small screens (a UIScale named "Fit"; attribute Fit = its size).
function Cartoon.FitToScreen(gui: GuiObject, w: number, h: number, margin: number?)
	local scale = Instance.new("UIScale")
	scale.Name = "Fit"
	scale.Parent = gui
	local function fit()
		local cam = workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local m = margin or 24
		-- (v163: on computers never bigger than Device.MenuScale, so windows are a moderate size)
		local s = math.min(require(script.Parent.Parent.Controllers.Device).MenuScale(), (vp.X - m) / w, (vp.Y - m - 36) / h)
		scale:SetAttribute("Fit", s)
		scale.Scale = s
	end
	fit()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	return scale
end

export type WindowOptions = {
	Parent: Instance,
	Name: string?,
	Width: number,
	Height: number,
	Color: Color3,
	Title: string,
	Subtitle: string?,
	Icon: string?, -- UI / item icon name for the big medallion
	OnClose: (() -> ())?,
	Decor: boolean?,
	HeaderHeight: number?,
}

-- A red X that hangs on a window's top-right corner.
function Cartoon.CloseButton(panel: Instance, onClose: () -> (), z: number?, size: number?): ImageButton
	local s = size or 54
	local xb = Cartoon.Card(panel, Cartoon.RED, {
		Name = "Close",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -20, 0, 20),
		Size = UDim2.fromOffset(s, s),
		SliceScale = 0.34,
		ZIndex = z or 9,
	}, true) :: any
	Cartoon.Icon(xb, "Close", math.floor(s * 0.6), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -3), ZIndex = (z or 9) + 1 })
	Cartoon.Bouncy(xb, 1.12)
	xb.Activated:Connect(onClose)
	return xb
end

-- A big pop-up window: a frame in its own colour with comic dots, a big picture popping out of the
-- corner, a chunky title, a red X on the corner and a deep navy inside. { Frame, Body, Close, Title, Sub }.
function Cartoon.Window(o: WindowOptions)
	local panel = Instance.new("Frame")
	panel.Name = o.Name or "Window"
	panel.BackgroundTransparency = 1
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(o.Width, o.Height)
	panel.Parent = o.Parent
	Cartoon.FitToScreen(panel, o.Width + 40, o.Height + 40)
	Cartoon.Slab(panel, o.Color, 0.6)
	local head = o.HeaderHeight or (if o.Subtitle then 78 else 62)
	local well = Instance.new("Frame")
	well.Name = "Body"
	well.BackgroundColor3 = Cartoon.WELL
	well.BorderSizePixel = 0
	well.Position = UDim2.fromOffset(16, head)
	well.Size = UDim2.new(1, -32, 1, -head - 20)
	well.ZIndex = 2
	well.Parent = panel
	UIKit.Corner(well, 20)
	local ws = Instance.new("UIStroke")
	ws.Color = Cartoon.INK
	ws.Thickness = 3
	ws.Parent = well
	Cartoon.Pattern(well, 0.94, { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12) })
	local x = 26
	if o.Icon then
		alive(Cartoon.Icon(panel, o.Icon, 100, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(32, 26), ZIndex = 7 }))
		x = 90
	end
	local title = Cartoon.TitleText(panel, o.Title, 34, {
		Position = UDim2.fromOffset(x, if o.Subtitle then 9 else 14),
		Size = UDim2.new(1, -x - 60, 0, 36),
		TextScaled = true,
		ZIndex = 3,
	})
	local tcap = Instance.new("UITextSizeConstraint")
	tcap.MaxTextSize = 34
	tcap.Parent = title
	local sub: TextLabel? = nil
	if o.Subtitle then
		sub = Cartoon.BodyText(panel, o.Subtitle, 15, {
			Position = UDim2.fromOffset(x + 2, 46),
			Size = UDim2.new(1, -x - 64, 0, 20),
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeColor3 = Cartoon.INK,
			TextStrokeTransparency = 0.5,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
		})
	end
	local close: GuiButton? = nil
	if o.OnClose then
		close = Cartoon.CloseButton(panel, o.OnClose, 9)
	end
	return { Frame = panel, Body = well, Close = close, Title = title, Sub = sub }
end

return Cartoon
