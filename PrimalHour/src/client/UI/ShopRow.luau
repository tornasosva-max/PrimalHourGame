-- ShopRow (v161): the big picture cards of the world stands (Pickaxe Stand, Fishing Hut, daily orders).
-- One card = the thing in a sunburst window, its name, one line in plain words, little fact pills, the
-- price as picture slots (PicKit.Slots: green tick = you have it) and one big button.
--
--   ShopRow.Card(body, {
--     Order, Color, Pic = "IronPick" (or Model = a 3D one), Glow? (window colour), Dark?, Name, Line?, Facts? = { { icon, text, color? } },
--     Pics? = { Label, { { id, on } } }, Bar? = { have, need, color }, Pay? = { Credits = 5, Amber = 6 },
--     Cost? = { IronOre = 3, Credits = 100 }, Level? (locked until), Count?, Tag?,
--     Button? = { Text, Icon?, Pic?, Color, OnTap?, Shine? }, Find? = false, Close? = fn (before walking off to find something)
--   })
-- When you can't pay, the button turns into FIND <the thing> by itself (UI.FindIt shows the way).

local UI = script.Parent
local Cartoon = require(UI.Cartoon)
local PicKit = require(UI.PicKit)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)

local ShopRow = {}

local WHITE = Color3.new(1, 1, 1)
local WELL = Color3.fromRGB(44, 33, 38)
local LINE = Color3.fromRGB(235, 224, 210)
local RIGHT = 236 -- the price + button column

local busy = false

local function row(parent: Instance, gap: number, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.ZIndex = 3
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, gap)
	l.Parent = f
	return f
end

-- the thing in its sunburst window
function ShopRow.Window(parent: Instance, pic: any, color: Color3, size: number, dark: boolean?, props: { [string]: any }?): Frame
	local art = Instance.new("Frame")
	art.Name = "Window"
	art.BackgroundColor3 = WHITE
	art.ClipsDescendants = true
	art.Size = UDim2.fromOffset(size, size)
	art.ZIndex = 3
	for k, v in props or {} do
		(art :: any)[k] = v
	end
	art.Parent = parent
	UIKit.Corner(art, math.floor(size * 0.18))
	UIKit.Stroke(art, UIKit.INK, 3, 0)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(color:Lerp(WHITE, 0.25), color:Lerp(Color3.new(0, 0, 0), 0.45))
	g.Parent = art
	Cartoon.Burst(art, WHITE, math.floor(size * 1.7), { ImageTransparency = 0.7, Size = UDim2.fromScale(1.7, 1.7) })
	if typeof(pic) == "Instance" then
		ShopKit.Preview(art, pic, 0.66, true).ZIndex = 4
		return art
	end
	local img = PicKit.Pic(art, pic, size, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.86), ZIndex = 4 })
	if dark then
		img.ImageColor3 = Color3.new(0, 0, 0)
		img.ImageTransparency = 0.25
	end
	return art
end

-- a pill with a picture and a word: [clover] MORE LUCK
local function pill(parent: Instance, icon: string, text: string, color: Color3?, order: number)
	local p = row(parent, 4, { BackgroundTransparency = 0, BackgroundColor3 = WELL, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 26), LayoutOrder = order })
	UIKit.Corner(p, 13)
	UIKit.Stroke(p, UIKit.INK, 2, 0)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 5), UDim.new(0, 10)
	pad.Parent = p
	PicKit.Pic(p, icon, 21, { LayoutOrder = 1, ZIndex = 4 })
	Cartoon.Text(p, text, 15, { TextColor3 = color or Color3.fromRGB(255, 226, 140), LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), ZIndex = 4 })
end

-- money as pictures: [coin] 900  [amber] 20
local function pay(parent: Instance, r: { [string]: number })
	for i, id in { "Credits", "Amber", "FossilShards" } do
		if r[id] then
			pill(parent, id, PicKit.Num(r[id]), nil, i)
		end
	end
end

-- Chunky button on the right. onTap is guarded, so a slow server can't be tapped twice.
function ShopRow.Button(parent: Instance, o: { [string]: any }, size: UDim2, position: UDim2): GuiButton
	local b, label = Cartoon.GlossButton({
		Parent = parent, Name = "Go", Text = o.Text, Color = o.Color, Icon = if o.Pic then nil else o.Icon,
		AnchorPoint = Vector2.new(1, 0.5), Position = position, Size = size, TextSize = 20, Font = Cartoon.Title, ZIndex = 4,
	})
	if o.Pic then
		PicKit.Pic(b, o.Pic, 34, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, -1), ZIndex = 8 })
		label.Position = UDim2.new(0, 46, 0.5, -2)
		label.Size = UDim2.new(1, -56, 0, 24)
	end
	if o.Shine then
		Cartoon.Shine(b, 2.4, 14)
	end
	if o.OnTap then
		b.Activated:Connect(function()
			if busy then
				return
			end
			busy = true
			local ok, err = pcall(o.OnTap)
			busy = false
			if not ok then
				warn("[Shop]", err)
			end
		end)
	end
	return b
end

function ShopRow.Card(body: Instance, o: { [string]: any }): Frame
	local cost, canPay, missing
	if o.Cost then
		cost, canPay, missing = PicKit.Cost(o.Cost)
	end
	local under = (o.Facts ~= nil and #o.Facts > 0) or o.Pay ~= nil or o.Bar ~= nil
	local height = o.Height or (if o.Cost or (under and o.Pics) then 142 elseif under or o.Pics then 108 else 86)
	local r = Instance.new("Frame")
	r.Name = o.Id or "Row"
	r.BackgroundTransparency = 1
	r.LayoutOrder = o.Order or 0
	r.Size = UDim2.new(1, -16, 0, height)
	r.Parent = body
	Cartoon.Card(r, o.Color or PicKit.CLAY, { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.32, Studs = "Top" })

	local size = height - 26
	local x = 14
	if o.Pic or o.Model then
		local w = ShopRow.Window(r, o.Model or o.Pic, o.Glow or o.Color or PicKit.CLAY, size, o.Dark, { Position = UDim2.fromOffset(13, 13) })
		x = size + 27
		if o.Level then
			local veil = Instance.new("Frame")
			veil.BackgroundColor3 = Color3.fromRGB(20, 14, 24)
			veil.BackgroundTransparency = 0.4
			veil.Size = UDim2.fromScale(1, 1)
			veil.ZIndex = 6
			veil.Parent = w
			UIKit.Corner(veil, math.floor(size * 0.18))
			Cartoon.Icon(veil, "Lock", math.floor(size * 0.45), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 7 })
		end
		if o.Count then
			local c = Cartoon.Text(w, o.Count, 20, { TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, -7, 0, 24), ZIndex = 6 })
			c.TextXAlignment = Enum.TextXAlignment.Right
		end
	end
	local right = if o.Button or o.Cost then RIGHT else 14
	local width = UDim.new(1, -x - right - 8)

	-- name, line, pills
	local y = if under or o.Pics then 11 elseif o.Line then 15 else math.floor(height / 2) - 14
	local name = Cartoon.TitleText(r, o.Name, 24, { TextScaled = true, TextColor3 = if o.Glow then Cartoon.Lighten(o.Glow, 0.45) else WHITE, Position = UDim2.fromOffset(x, y), Size = UDim2.new(width.Scale, width.Offset, 0, 28), ZIndex = 3 })
	name.TextXAlignment = Enum.TextXAlignment.Left
	y += 32
	if o.Line then
		local l = Cartoon.Text(r, o.Line, 15, { TextScaled = true, TextWrapped = true, TextColor3 = LINE, Position = UDim2.fromOffset(x, y), Size = UDim2.new(width.Scale, width.Offset, 0, if (height >= 142 and not (under and o.Pics)) or not under then 36 else 20), ZIndex = 3 })
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Center
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 16
		cap.Parent = l
		y += if height >= 142 and not (under and o.Pics) then 42 else 24
	end
	if o.Pics then
		-- e.g. "BREAKS" + the ores it can break lit up, the rest dark
		local p = row(r, 4, { Position = UDim2.fromOffset(x, y), Size = UDim2.new(width.Scale, width.Offset, 0, 38) })
		Cartoon.Text(p, o.Pics[1], 16, { TextColor3 = Color3.fromRGB(190, 228, 255), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), LayoutOrder = 0, ZIndex = 4 })
		for i, e in o.Pics[2] do
			local img = PicKit.Pic(p, e[1], 36, { LayoutOrder = i, ZIndex = 4 })
			if not e[2] then
				img.ImageColor3 = Color3.fromRGB(20, 14, 24)
				img.ImageTransparency = 0.45
			end
		end
		y += 42
	end
	if o.Bar then
		local _, set = Cartoon.Bar(r, o.Bar[3], { Position = UDim2.fromOffset(x, y + 2), Size = UDim2.fromOffset(150, 22), ZIndex = 3 })
		set(math.clamp(o.Bar[1] / math.max(1, o.Bar[2]), 0.03, 1))
		Cartoon.Text(r, `{math.min(o.Bar[1], o.Bar[2])} / {o.Bar[2]}`, 16, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(x, y + 2), Size = UDim2.fromOffset(150, 21), ZIndex = 6 }).TextXAlignment = Enum.TextXAlignment.Center
	end
	if under then
		local px = if o.Bar then x + 162 else x
		local p = row(r, 7, { Position = UDim2.fromOffset(px, y), Size = UDim2.new(1, -px - right, 0, 28) })
		for i, f in o.Facts or {} do
			pill(p, f[1], f[2], f[3], i)
		end
		if o.Pay then
			pay(p, o.Pay)
		end
	end

	-- the price, then the button
	local button = o.Button
	if cost and not o.Level then
		PicKit.Slots(r, cost, {
			Width = RIGHT - 22, Size = 50, ZIndex = 4, Position = UDim2.new(1, -RIGHT + 8, 0, 11),
			OnMissing = function(id: string, n: number)
				if o.Close then
					o.Close()
				end
				require(UI.FindIt).Start(id, n)
			end,
		})
		if not canPay and o.Find ~= false then
			local find = PicKit.FindButton(missing :: string, o.Cost[missing])
			local go = find.OnTap
			find.OnTap = function()
				if o.Close then
					o.Close()
				end
				go()
			end
			find.Shine = false
			button = find
		end
	end
	if o.Level then
		button = { Text = `LEVEL {o.Level}`, Icon = "Lock", Color = PicKit.OFF }
	end
	if button then
		local low = cost ~= nil and not o.Level
		ShopRow.Button(r, button, UDim2.fromOffset(RIGHT - 24, if low then 46 else 54), if low then UDim2.new(1, -12, 1, -31) else UDim2.new(1, -12, 0.5, 2))
	end
	return r
end

-- A banner with one line of help
function ShopRow.Tip(body: Instance, order: number, icon: string, text: string, color: Color3)
	local r = Instance.new("Frame")
	r.BackgroundTransparency = 1
	r.LayoutOrder = order
	r.Size = UDim2.new(1, -16, 0, 50)
	r.Parent = body
	Cartoon.Card(r, color, { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.28 })
	Cartoon.Icon(r, icon, 36, { Position = UDim2.fromOffset(12, 7), ZIndex = 3 })
	local l = Cartoon.Text(r, text, 18, { TextScaled = true, Position = UDim2.fromOffset(58, 12), Size = UDim2.new(1, -74, 0, 25), ZIndex = 3 })
	l.TextXAlignment = Enum.TextXAlignment.Left
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 18
	cap.Parent = l
end

return ShopRow
