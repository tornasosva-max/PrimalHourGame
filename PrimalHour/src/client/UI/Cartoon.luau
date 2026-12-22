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

Cartoon.INK = Color3.fromRGB(34, 22, 16)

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

-- v165 hand-made touches ---------------------------------------------------------------------------
-- The little white brush strokes in a card's top-left corner. Its own picture, so it stays white on any
-- colour. `px` = its size.
local function brushShine(parent: GuiObject, px: number, z: number)
	local s = Instance.new("ImageLabel")
	s.Name = "BrushShine"
	s.BackgroundTransparency = 1
	s.Image = Icons.Pre.Shine
	s.ImageTransparency = 0.12
	s.Position = UDim2.fromOffset(math.floor(px * 0.36), math.floor(px * 0.3)) -- (inside the ink line)
	s.Size = UDim2.fromOffset(math.floor(px * 1.15), math.floor(px * 1.15))
	s.ZIndex = z
	s.Active = false
	s.Interactable = false
	s.Parent = parent
	if parent:IsA("ImageLabel") or parent:IsA("ImageButton") then
		local img = parent :: ImageLabel
		img:GetPropertyChangedSignal("ImageTransparency"):Connect(function()
			s.ImageTransparency = math.max(0.12, img.ImageTransparency)
		end)
	end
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

-- "Stuck on by hand": a small tilt that is always the same for the same name. Never inside something that
-- scrolls or clips (Roblox doesn't clip rotated things).
local function handTilt(gui: GuiObject, name: string): number
	local node = gui.Parent
	while node and not node:IsA("LayerCollector") do
		if node:IsA("GuiObject") and node.ClipsDescendants then
			return 0
		end
		node = node.Parent
	end
	local h = 0
	for i = 1, #name do
		h = (h * 31 + string.byte(name, i)) % 997
	end
	return if h % 2 == 0 then 1 + (h % 10) / 10 else -1 - (h % 10) / 10
end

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
	stroke.Thickness = math.clamp(size * 0.085, 1.25, 3.2) * (1 - base * 0.5)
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

-- v95: every button is a chunky carved-stone slab painted in its own colour, with the picture on a
-- round stone medallion and the name in bold white. Selected = bright, a little bigger, claw marks.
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

	-- v141: a glossy plastic card (the Store's look) instead of the v95 carved stone
	local slab = Instance.new("ImageLabel")
	slab.Name = "Slab"
	slab.BackgroundTransparency = 1
	slab.Image = Icons.Pre.Card
	slab.ScaleType = Enum.ScaleType.Slice
	slab.SliceCenter = Rect.new(48, 48, 208, 208)
	slab.SliceScale = math.clamp(h / 150, 0.18, 0.45)
	slab.Size = UDim2.fromScale(1, 1)
	slab.Parent = b
	if h >= 30 and (o.Vertical or not o.Icon) then
		brushShine(slab, math.clamp(math.floor(h * 0.3), 11, 24), 1) -- (with an icon at the left it would be under it)
	end
	local tilt = if o.Vertical then handTilt(b, b.Name) else 0
	b.Rotation = tilt

	-- the selected button wears a white ring (v141, was claw marks)
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0, math.floor(48 * slab.SliceScale * 0.7))
	ringCorner.Parent = b
	local ring = Instance.new("UIStroke")
	ring.Name = "Ring"
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Color = Color3.new(1, 1, 1)
	ring.Thickness = 3
	ring.Enabled = false
	ring.Parent = b

	local medal: ImageLabel? = nil
	local function medallion(px: number, anchor: Vector2, pos: UDim2)
		local m = Instance.new("ImageLabel")
		m.Name = "Medallion"
		m.BackgroundTransparency = 1
		m.Image = Icons.Pre.Medallion
		m.AnchorPoint = anchor
		m.Position = pos
		m.Size = UDim2.fromOffset(px, px)
		m.ZIndex = 2
		m.Parent = b
		if o.Icon then
			alive(Cartoon.Icon(m, o.Icon, math.floor(px * 0.86), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 3 }))
		end
		medal = m
	end

	local textSize = o.TextSize or (if o.Vertical then 12 else 14)
	if o.Vertical then
		local px = o.IconSize or math.floor(h * 0.6)
		medallion(px, Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 2))
		label(b, o.Text, textSize, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 2, 1, -2), Size = UDim2.new(1, -4, 0, textSize + 2), ZIndex = 3 })
	else
		local x = 10
		if o.Icon then
			local px = o.IconSize or (h + 6)
			medallion(px, Vector2.new(0, 0.5), UDim2.new(0, -6, 0.5, 0))
			x = px - 2
		end
		local l = label(b, o.Text, textSize, { TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, TextScaled = true, Position = UDim2.new(0, x, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.new(1, -x - 8, 0, textSize + 2), ZIndex = 3 })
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
		-- (v165: the others used to be mixed with grey, which made whole menus look faded. Now they are
		-- just a deeper shade of their own colour)
		local c = if on then color else darken(color, 0.24)
		slab.ImageColor3 = c
		if medal then
			medal.ImageColor3 = lighten(color, if on then 0.6 else 0.42)
		end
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
		b.Rotation = tilt - 4
		TweenService:Create(b, TweenInfo.new(0.45, Enum.EasingStyle.Elastic), { Rotation = tilt }):Play()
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
-- Fossils, leaves and ferns tucked around a panel's edges (they hang over the edge a little and
-- never catch clicks). spots: { { Icon, AnchorX, AnchorY, OffsetX, OffsetY, Size, Rotation } }
Cartoon.EDGE_DECOR = {
	{ "Fern", 0, 1, -18, 12, 64, -20 },
	{ "Leaf", 0, 1, 18, 18, 44, 30 },
	{ "Bone", 1, 1, 10, 14, 50, -15 },
	{ "Fern", 1, 1, -26, 16, 56, 18 },
	{ "Ammonite", 1, 0, 14, -14, 40, 0 },
	{ "Leaf", 0, 0, -14, -12, 38, -40 },
}

function Cartoon.Decorate(frame: GuiObject, spots: { any }?, zIndex: number?): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Decor"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = zIndex or 5
	holder.Active = false
	holder.Interactable = false -- (v114) a full-size overlay must never eat clicks meant for the buttons under it
	holder.Parent = frame
	for _, s in spots or Cartoon.EDGE_DECOR do
		local img = Cartoon.Icon(holder, s[1], s[6], {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(s[2], s[4], s[3], s[5]),
			Rotation = s[7] or 0,
			ZIndex = zIndex or 5,
			Active = false,
		})
		img.Interactable = false
	end
	return holder
end

-- v104 HUD pieces ---------------------------------------------------------------------------------

-- A painted stone slab (9-slice) filling `parent`, tinted `color`, with a top-light gradient.
function Cartoon.Slab(parent: Instance, color: Color3, sliceScale: number?): ImageLabel
	local slab = Instance.new("ImageLabel")
	slab.Name = "Slab"
	slab.BackgroundTransparency = 1
	slab.Image = Icons.Pre.BtnStone
	slab.ScaleType = Enum.ScaleType.Slice
	slab.SliceCenter = Rect.new(40, 30, 216, 66)
	slab.SliceScale = sliceScale or 0.45
	slab.Size = UDim2.fromScale(1, 1)
	slab.ImageColor3 = color
	slab.Parent = parent
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(222, 212, 220))
	grad.Parent = slab
	return slab
end

-- A round stone medallion holding one item picture (Icons.ItemImage). Returns medallion, icon.
function Cartoon.ItemMedal(parent: Instance, size: number, color: Color3, itemId: string): (ImageLabel, ImageLabel)
	local medal = Instance.new("ImageLabel")
	medal.Name = "Medallion"
	medal.BackgroundTransparency = 1
	medal.Image = Icons.Pre.Medallion
	medal.ImageColor3 = lighten(color, 0.45)
	medal.Size = UDim2.fromOffset(size, size)
	medal.ZIndex = 2
	medal.Parent = parent
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.86, 0.86)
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
			TextSize = 13,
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

local CREAM = Color3.fromRGB(255, 244, 222)
Cartoon.CREAM = CREAM
Cartoon.WELL = Color3.fromRGB(58, 28, 30) -- the dark inside of windows and cards
Cartoon.GREEN = Color3.fromRGB(60, 208, 70)
Cartoon.GOLD = Color3.fromRGB(255, 196, 40)
Cartoon.PINK = Color3.fromRGB(240, 70, 150)
Cartoon.RED = Color3.fromRGB(225, 60, 60)
Cartoon.BLUE = Color3.fromRGB(55, 150, 240)
Cartoon.PURPLE = Color3.fromRGB(150, 90, 230)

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
	c.Image = Icons.Pre.Card
	c.ImageColor3 = color
	c.ScaleType = Enum.ScaleType.Slice
	c.SliceCenter = Rect.new(48, 48, 208, 208)
	c.SliceScale = 0.4
	if button then
		c.AutoButtonColor = false
	end
	-- v155: Studs = "Top" (studs on the top edge), "Face" (studs over the card), "Both", or false.
	-- Big cards (tiles, shop items, reward days) get studs on top by themselves.
	local studs = props and props.Studs
	if studs ~= nil then
		local p = table.clone(props :: any)
		p.Studs = nil
		props = p
	end
	apply(c, props)
	if studs == nil and c.Size.Y.Offset >= 90 and c.Size.X.Offset >= 70 and c.Size.Y.Scale == 0 then
		studs = "Top"
	end
	if studs == "Top" or studs == "Both" then
		local h = if c.Size.Y.Offset > 0 then c.Size.Y.Offset else 80
		local sw = math.clamp(math.floor(h * 0.12), 14, 22)
		Cartoon.StudTop(c, color, { Width = sw, Inset = math.floor(sw * 0.7) })
	end
	if studs == "Face" or studs == "Both" then
		Cartoon.StudFace(c, lighten(color, 0.15), { Transparency = 0.7, Inset = 12, Stud = 22 })
	end
	local ch = c.Size.Y.Offset
	if button and ch >= 26 and c.ImageTransparency < 0.5 then
		brushShine(c, math.clamp(math.floor(ch * 0.3), 10, 26), c.ZIndex)
	end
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
	-- v165: big titles sit a touch crooked, like hand lettering (not where they'd be clipped)
	if size >= 26 and l.Rotation == 0 then
		task.defer(function() -- (after the caller has put it on the screen)
			if l.Parent and handTilt(l, "title") ~= 0 then
				l.Rotation = -1.5
			end
		end)
	end
	-- v155: a warm shine down the letters (top white, bottom a touch of gold)
	if size >= 20 then
		local g = Instance.new("UIGradient")
		g.Name = "TitleShine"
		g.Rotation = 90
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 220, 150)),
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
		SliceScale = math.clamp(h / 130, 0.22, 0.5),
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
		FontFace = o.Font or Theme.Display,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, x + 4, 0.5, -2),
		Size = UDim2.new(1, -x - 8, 0, ts + 4),
		TextScaled = true,
		ZIndex = (o.ZIndex or 1) + 1,
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = ts
	cap.MinTextSize = 8
	cap.Parent = l
	Cartoon.Bouncy(b)
	-- v155: big buttons are toy bricks with studs on top
	if h >= 34 then
		Cartoon.StudTop(b, o.Color or Cartoon.GREEN, { Width = math.clamp(math.floor(h * 0.34), 12, 22) })
	end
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
	track.ImageColor3 = Color3.fromRGB(82, 46, 31)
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

-- v155 toy-brick studs ----------------------------------------------------------------------------
-- Our own studs (Icons.Pre.StudSide / StudTop), tinted to the brick's colour. Both only re-lay out
-- when the brick's real (unscaled) size changes, never per frame, and never catch clicks.

-- The size of `gui` without the UIScales above it (pop-in / fit-to-screen / hover wobbles).
local function unscaledSize(gui: GuiObject): Vector2
	local k = 1
	local node: Instance? = gui
	while node and not node:IsA("LayerCollector") do
		for _, c in node:GetChildren() do
			if c:IsA("UIScale") then
				k *= c.Scale
			end
		end
		node = node.Parent
	end
	return gui.AbsoluteSize / (if k > 0.01 then k else 1)
end

-- The layer for a stud piece: the gui's own ZIndex on Global-layered screens (most of ours: equal
-- ZIndex draws children after their parent), 0 on Sibling-layered ones (under the other children).
local function layerZ(piece: GuiObject, surface: GuiObject, explicit: number?): number
	if explicit then
		return explicit
	end
	local sg = piece:FindFirstAncestorWhichIsA("ScreenGui")
	if sg and sg.ZIndexBehavior == Enum.ZIndexBehavior.Sibling then
		return 0
	end
	return surface.ZIndex
end

local function noClicks(g: GuiObject)
	g.Active = false
	g.Interactable = false
end

export type StudOptions = {
	Width: number?, -- one stud's width in px
	Spacing: number?, -- centre to centre
	Inset: number?, -- clear space at both ends
	Overlap: number?, -- px pushed down into the brick's top edge
	ZIndex: number?,
	Color: Color3?,
	Count: number?, -- a fixed number of studs
}

-- A row of studs sticking up from the top edge of `brick` (a window, card or button), like a toy brick.
function Cartoon.StudTop(brick: GuiObject, color: Color3, o: StudOptions?): Frame
	local opt = o or {}
	local w = opt.Width or 22
	local h = math.floor(w * 0.5 + 0.5)
	local spacing = opt.Spacing or w * 1.9
	local inset = opt.Inset or math.floor(w * 0.9)
	local row = Instance.new("Frame")
	row.Name = "StudTop"
	row.BackgroundTransparency = 1
	row.Position = UDim2.new(0, inset, 0, -h + (opt.Overlap or math.ceil(h * 0.25) + 2))
	row.Size = UDim2.new(1, -2 * inset, 0, h)
	row.ZIndex = opt.ZIndex or brick.ZIndex
	noClicks(row)
	row.Parent = brick
	local tint = opt.Color or lighten(color, 0.1)
	local count = -1
	-- v156: the studs stay on the FLAT part of the top edge. Before, the end studs' centres sat at
	-- the inset, so half of each hung out over the rounded corner and looked like it was floating.
	-- Now the row starts after the corner radius and every stud sits fully inside the row.
	local function cornerRadius(): number
		local r = 0
		if brick:IsA("ImageLabel") or brick:IsA("ImageButton") then
			local img = brick :: ImageLabel
			if img.ScaleType == Enum.ScaleType.Slice then
				r = img.SliceCenter.Min.X * img.SliceScale
			end
		end
		local uc = brick:FindFirstChildOfClass("UICorner")
		if uc then
			r = math.max(r, uc.CornerRadius.Offset + uc.CornerRadius.Scale * unscaledSize(brick).Y)
		end
		return r
	end
	local function layout()
		local z = layerZ(row, brick, opt.ZIndex)
		if row.ZIndex ~= z then
			row.ZIndex = z
			for _, s in row:GetChildren() do
				(s :: GuiObject).ZIndex = z
			end
		end
		local edge = math.max(inset, math.ceil(cornerRadius() * 0.85) + 2)
		row.Position = UDim2.new(0, edge, 0, -h + (opt.Overlap or math.ceil(h * 0.25) + 2))
		row.Size = UDim2.new(1, -2 * edge, 0, h)
		local free = unscaledSize(brick).X - 2 * edge
		local n = opt.Count or math.max(1, math.floor((free - w) / spacing + 1.0001))
		if free < w then
			n = 0 -- too small for even one stud on the flat part: none, rather than one on a corner
		end
		if n == count then
			return
		end
		count = n
		row:ClearAllChildren()
		for i = 1, n do
			local s = Instance.new("ImageLabel")
			s.Name = "Stud"
			s.BackgroundTransparency = 1
			s.Image = Icons.Pre.StudSide
			s.ImageColor3 = tint
			-- anchor = position: the first stud's left edge and the last stud's right edge sit exactly
			-- at the ends of the row, never past them
			local f = if n == 1 then 0.5 else (i - 1) / (n - 1)
			s.AnchorPoint = Vector2.new(f, 0)
			s.Position = UDim2.fromScale(f, 0)
			s.Size = UDim2.fromOffset(w, h)
			s.ZIndex = row.ZIndex
			noClicks(s)
			s.Parent = row
		end
	end
	layout()
	brick:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	-- a card that changes colour or fades (ready / locked states) takes its studs along
	if not opt.Color and (brick:IsA("ImageLabel") or brick:IsA("ImageButton")) then
		local img = brick :: ImageLabel
		local function repaint()
			tint = lighten(img.ImageColor3, 0.1)
			for _, s in row:GetChildren() do
				(s :: ImageLabel).ImageColor3 = tint;
				(s :: ImageLabel).ImageTransparency = img.ImageTransparency
			end
		end
		img:GetPropertyChangedSignal("ImageColor3"):Connect(repaint)
		img:GetPropertyChangedSignal("ImageTransparency"):Connect(repaint)
	end
	return row
end

export type FaceOptions = {
	Stud: number?, -- one stud cell in px
	Inset: number?,
	Position: UDim2?,
	Size: UDim2?,
	Transparency: number?,
	ZIndex: number?,
	Follow: number?, -- follow the surface's ImageColor3, lightened by this much
}

-- Studs seen from above, tiled over a surface (a whole number of studs, so none are cut in half).
function Cartoon.StudFace(surface: GuiObject, color: Color3, o: FaceOptions?): ImageLabel
	local opt = o or {}
	local cell = opt.Stud or 26
	local inset = opt.Inset or 10
	local img = Instance.new("ImageLabel")
	img.Name = "StudFace"
	img.BackgroundTransparency = 1
	img.Image = Icons.Pre.StudTop
	img.ImageColor3 = color
	img.ImageTransparency = opt.Transparency or 0.55
	img.ScaleType = Enum.ScaleType.Tile
	img.Position = opt.Position or UDim2.fromOffset(inset, inset)
	img.Size = opt.Size or UDim2.new(1, -2 * inset, 1, -2 * inset)
	img.ZIndex = opt.ZIndex or surface.ZIndex
	noClicks(img)
	img.Parent = surface
	local nx, ny = -1, -1
	local function layout()
		img.ZIndex = layerZ(img, surface, opt.ZIndex)
		local s = unscaledSize(img)
		local x, y = math.max(1, math.floor(s.X / cell + 0.5)), math.max(1, math.floor(s.Y / cell + 0.5))
		if x ~= nx or y ~= ny then
			nx, ny = x, y
			img.TileSize = UDim2.fromScale(1 / x, 1 / y)
		end
	end
	layout()
	img:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	-- Follow: the studs take the surface's colour (lightened) whenever it changes (the tablet's slab
	-- is painted in the open app's colour)
	if opt.Follow and (surface:IsA("ImageLabel") or surface:IsA("ImageButton")) then
		local s = surface :: ImageLabel
		local function repaint()
			img.ImageColor3 = lighten(s.ImageColor3, opt.Follow :: number)
		end
		repaint()
		s:GetPropertyChangedSignal("ImageColor3"):Connect(repaint)
	end
	return img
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

-- A big pop-up window in the stone-slab style of the shops: tinted slab, big medallion, title,
-- subtitle, red X, and a dark inner well for the content. Returns { Frame, Body, Close, Title, Sub }.
function Cartoon.Window(o: WindowOptions)
	local panel = Instance.new("Frame")
	panel.Name = o.Name or "Window"
	panel.BackgroundTransparency = 1
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(o.Width, o.Height)
	panel.Parent = o.Parent
	Cartoon.FitToScreen(panel, o.Width + 40, o.Height + 40)
	local slab = Cartoon.Slab(panel, o.Color, 0.6)
	local head = o.HeaderHeight or (if o.Subtitle then 78 else 62)
	-- v155: a toy-brick window: studs along the top edge, studs over the header, a studded baseplate inside
	Cartoon.StudTop(panel, o.Color, { Width = 26, ZIndex = 2, Inset = 70 })
	Cartoon.StudFace(slab, lighten(o.Color, 0.2), { Position = UDim2.fromOffset(14, 12), Size = UDim2.new(1, -28, 0, head - 20), Transparency = 0.5, Stud = 24 })
	local well = Instance.new("Frame")
	well.Name = "Body"
	well.BackgroundColor3 = Cartoon.WELL
	well.BackgroundTransparency = 0.04
	well.Position = UDim2.fromOffset(16, head)
	well.Size = UDim2.new(1, -32, 1, -head - 16)
	well.ZIndex = 2
	well.Parent = panel
	UIKit.HandCorner(well, 15)
	local ws = Instance.new("UIStroke")
	ws.Color = Cartoon.INK
	ws.Thickness = 2.5
	ws.Parent = well
	Cartoon.StudFace(well, Color3.fromRGB(168, 105, 76), { Transparency = 0.88, Inset = 6, Stud = 30 })
	local x = 22
	if o.Icon then
		local medal = Instance.new("ImageLabel")
		medal.Name = "Medallion"
		medal.BackgroundTransparency = 1
		medal.Image = Icons.Pre.Medallion
		medal.ImageColor3 = lighten(o.Color, 0.45)
		medal.Position = UDim2.fromOffset(-16, -20)
		medal.Size = UDim2.fromOffset(84, 84)
		medal.ZIndex = 6
		medal.Parent = panel
		alive(Cartoon.Icon(medal, o.Icon, 68, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 7 }))
		x = 76
	end
	local title = Cartoon.TitleText(panel, o.Title, 32, {
		Position = UDim2.fromOffset(x, if o.Subtitle then 8 else 14),
		Size = UDim2.new(1, -x - 70, 0, 36),
		TextScaled = true,
		ZIndex = 3,
	})
	local tcap = Instance.new("UITextSizeConstraint")
	tcap.MaxTextSize = 32
	tcap.Parent = title
	local sub: TextLabel? = nil
	if o.Subtitle then
		sub = Cartoon.BodyText(panel, o.Subtitle, 14, {
			Position = UDim2.fromOffset(x + 2, 44),
			Size = UDim2.new(1, -x - 74, 0, 20),
			TextColor3 = lighten(o.Color, 0.75),
			TextStrokeColor3 = Cartoon.INK,
			TextStrokeTransparency = 0.6,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
		})
	end
	local close: GuiButton? = nil
	if o.OnClose then
		local xb = Cartoon.Card(panel, Cartoon.RED, {
			Name = "Close",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 12),
			Size = UDim2.fromOffset(46, 42),
			SliceScale = 0.3,
			ZIndex = 5,
		}, true) :: any
		Cartoon.Icon(xb, "Close", 30, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 6 })
		Cartoon.Bouncy(xb, 1.1)
		xb.Activated:Connect(o.OnClose)
		close = xb
	end
	if o.Decor ~= false then
		Cartoon.Decorate(panel, {
			{ "Leaf", 0, 1, -10, 10, 46, 20 },
			{ "Fern", 1, 1, -20, 14, 56, 15 },
			{ "Bone", 1, 0, 18, 60, 40, -30 },
		}, 8)
	end
	return { Frame = panel, Body = well, Close = close, Title = title, Sub = sub }
end

return Cartoon
