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
	Map = Color3.fromRGB(50, 150, 235),
	Journal = Color3.fromRGB(175, 140, 80),
	Armory = Color3.fromRGB(215, 60, 55),
	Gear = Color3.fromRGB(70, 165, 75),
	Garage = Color3.fromRGB(240, 135, 35),
	Skills = Color3.fromRGB(230, 175, 30),
	GeneLab = Color3.fromRGB(150, 85, 215),
	Quests = Color3.fromRGB(30, 165, 150),
	Store = Color3.fromRGB(225, 70, 140),
	Settings = Color3.fromRGB(105, 115, 130),
	Inventory = Color3.fromRGB(165, 100, 55),
	Crafting = Color3.fromRGB(85, 90, 215),
	-- sub tabs
	All = Color3.fromRGB(105, 115, 130),
	Guns = Color3.fromRGB(70, 130, 75),
	Melee = Color3.fromRGB(200, 90, 50),
	Boss = Color3.fromRGB(180, 40, 60),
	Weapons = Color3.fromRGB(215, 60, 55),
	Gadgets = Color3.fromRGB(50, 150, 235),
	Consumables = Color3.fromRGB(225, 70, 90),
	Backpacks = Color3.fromRGB(200, 120, 50),
	Kits = Color3.fromRGB(225, 70, 90),
	Armor = Color3.fromRGB(70, 120, 200),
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
	Icons.UIImage(img, name)
	for k, v in props or {} do
		(img :: any)[k] = v
	end
	img.Parent = parent
	return img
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
	return l
end

function Cartoon.Button(o: ButtonOptions): (TextButton, (boolean) -> ())
	local color = o.Color or Cartoon.Colors[o.Name or ""] or Theme.Accent
	local b = Instance.new("TextButton")
	b.Name = o.Name or o.Text
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundColor3 = color
	b.LayoutOrder = o.LayoutOrder or 0
	b.Size = o.Size or UDim2.fromOffset(150, 46)
	b.ClipsDescendants = false
	b.Parent = o.Parent
	UIKit.Corner(b, o.Corner or 10)
	local stroke = UIKit.Stroke(b, Cartoon.INK, 3, 0)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Parent = b
	-- faint stripes, clipped to the rounded button
	local stripeClip = Instance.new("Frame")
	stripeClip.Name = "Stripes"
	stripeClip.BackgroundTransparency = 1
	stripeClip.Size = UDim2.fromScale(1, 1)
	stripeClip.ClipsDescendants = true
	stripeClip.Parent = b
	UIKit.Corner(stripeClip, o.Corner or 10)
	local stripes = Instance.new("ImageLabel")
	stripes.BackgroundTransparency = 1
	stripes.Image = Icons.Stripes
	stripes.ScaleType = Enum.ScaleType.Tile
	stripes.TileSize = UDim2.fromOffset(46, 46)
	stripes.ImageTransparency = 0.9
	stripes.Size = UDim2.fromScale(1, 1)
	stripes.Parent = stripeClip
	-- top shine
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.82
	shine.BorderSizePixel = 0
	shine.Position = UDim2.new(0, 5, 0, 3)
	shine.Size = UDim2.new(1, -10, 0.36, 0)
	shine.Parent = b
	UIKit.Corner(shine, 6)

	local iconSize = o.IconSize or (if o.Vertical then 40 else 32)
	local textSize = o.TextSize or (if o.Vertical then 13 else 15)
	if o.Vertical then
		if o.Icon then
			Cartoon.Icon(b, o.Icon, iconSize, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4) })
		end
		label(b, o.Text, textSize, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 2, 1, -3), Size = UDim2.new(1, -4, 0, textSize + 2) })
	else
		local x = 8
		if o.Icon then
			Cartoon.Icon(b, o.Icon, iconSize, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0) })
			x = 6 + iconSize + 6
		end
		label(b, o.Text, textSize, { TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x - 6, 1, 0) })
	end
	if o.Key then
		local key = label(b, o.Key, 11, {
			Name = "Key",
			TextXAlignment = Enum.TextXAlignment.Center,
			BackgroundTransparency = 0,
			BackgroundColor3 = Cartoon.INK,
			AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.fromOffset(-5, -5),
			Size = UDim2.fromOffset(18, 18),
			ZIndex = 3,
		})
		UIKit.Corner(key, 5)
		UIKit.Stroke(key, Color3.new(1, 1, 1), 1.5, 0.1)
	end

	local scale = Instance.new("UIScale")
	scale.Parent = b
	local selected = false
	local function paint()
		local c = if selected or o.Bright then color else darken(color, 0.25):Lerp(Color3.fromRGB(70, 70, 70), 0.25)
		b.BackgroundColor3 = Color3.new(1, 1, 1)
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, lighten(c, 0.28)),
			ColorSequenceKeypoint.new(0.55, c),
			ColorSequenceKeypoint.new(1, darken(c, 0.25)),
		})
		stroke.Thickness = if selected then 3.5 else 2.5
		shine.BackgroundTransparency = if selected then 0.78 else 0.88
	end
	local function setSelected(v: boolean)
		selected = v
		paint()
		TweenService:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Scale = if v then 1.04 else 1 }):Play()
	end
	b.MouseEnter:Connect(function()
		if not selected then
			TweenService:Create(scale, TweenInfo.new(0.1), { Scale = 1.04 }):Play()
		end
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = if selected then 1.04 else 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.06), { Scale = 0.95 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = if selected then 1.04 else 1 }):Play()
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
			Size = UDim2.fromOffset(o.Width or 150, o.Height or 40),
			IconSize = 30,
			TextSize = 14,
		})
		setters[t[1]] = set
		b.Activated:Connect(function()
			select(t[1])
		end)
	end
	return row, select
end

return Cartoon
