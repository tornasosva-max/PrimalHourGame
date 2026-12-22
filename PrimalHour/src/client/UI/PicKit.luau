-- PicKit (v161): the "pictures first" look shared by every screen where you make, buy or raise
-- something (Crafting, Inventory, Nursery, Gene Lab, Armory, Pickaxe Stand, Fishing Hut...).
-- Owner: "it's really difficult to understand, especially for younger players". So every one of those
-- screens now works the same way:
--   LEFT   PicKit.List    big picture tiles in groups: green = make it now, brown = almost, dark = later
--   RIGHT  PicKit.Panel   the thing you tapped, BIG and spinning on a brick stand; what it does in 2-3
--                         words; what you need as PICTURES (green tick / red number); ONE big button
-- When something is missing the button says FIND <THING>: UI.FindIt puts the arrow on it in the world.
--
--   PicKit.Pic(parent, id, size, props)         the painted picture of any material / currency
--   PicKit.Cost(cost)                           -> { {Id, Need, Have} }, canAfford, the first missing id
--   PicKit.Slots(parent, list, opts)            a row of picture slots with have/need
--   PicKit.Yay({ Title, Model?, Pic?, Color })  a pop-up with rays and confetti
-- Text here is big on purpose: the tablet is drawn at about 60% size on a phone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Icons = require(Shared.Config.Icons)
local Loot = require(Shared.Config.Loot)
local Items = require(Shared.Modules.Items)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local Cartoon = require(UI.Cartoon)
local ShopKit = require(UI.ShopKit)
local UIKit = require(UI.UIKit)

local player = Players.LocalPlayer

local PicKit = {}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local CLAY = Color3.fromRGB(107, 59, 38)
PicKit.CLAY = CLAY
PicKit.GO = Color3.fromRGB(80, 205, 80) -- you can do it now
PicKit.ALMOST = Color3.fromRGB(240, 134, 36) -- close: go and find the rest
PicKit.LATER = Color3.fromRGB(104, 66, 158) -- far away
PicKit.MINE = Color3.fromRGB(60, 140, 225) -- you own it
PicKit.FIND = Color3.fromRGB(255, 140, 40)
PicKit.OFF = Color3.fromRGB(128, 114, 106)
PicKit.GOOD = Color3.fromRGB(140, 245, 150)
PicKit.BAD = Color3.fromRGB(255, 130, 115)

-- short names that fit on a button
local SHORT = {
	Credits = "COINS", Amber = "AMBER", FossilShards = "SHARDS", DNA = "DNA", RebirthTokens = "TOKENS",
	Hide = "HIDE", Bone = "BONES", Scales = "SCALES", AncientResin = "RESIN", ApexTooth = "BIG TEETH", Scrap = "SCRAP",
}
-- colours behind the things that aren't crafting materials
local COLOR = {
	Credits = Color3.fromRGB(255, 200, 50), Amber = Color3.fromRGB(255, 160, 40), FossilShards = Color3.fromRGB(120, 210, 255),
	DNA = Color3.fromRGB(230, 90, 215), RebirthTokens = Color3.fromRGB(70, 235, 255),
}
local PIC = { RebirthTokens = "Ammonite" }

function PicKit.Short(id: string): string
	local m = Loot.Materials[id]
	return SHORT[id] or string.upper(if m then m.Name else id)
end

function PicKit.ColorOf(id: string): Color3
	local m = Loot.Materials[id]
	return COLOR[id] or (if m then m.Color else Color3.fromRGB(190, 175, 160))
end

function PicKit.Rarity(r: string?): Color3
	return Items.RarityColors[r or "Common"] or Color3.fromRGB(190, 190, 185)
end

-- 1500 -> 1.5K (numbers have to fit under a picture)
function PicKit.Num(n: number): string
	if n >= 1000000 then
		return (string.gsub(string.format("%.1fM", n / 1000000), "%.0M", "M"))
	elseif n >= 1000 then
		return (string.gsub(string.format("%.1fK", math.floor(n / 100) / 10), "%.0K", "K"))
	end
	return tostring(math.floor(n))
end

-- Pictures ---------------------------------------------------------------------------------------------

function PicKit.Pic(parent: Instance, id: string, size: number, props: { [string]: any }?): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = "Pic"
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.Size = UDim2.fromOffset(size, size)
	local name = PIC[id] or id
	if Icons.HasItem(name) then
		Icons.ItemImage(img, name)
	else
		Icons.UIImage(img, name)
	end
	for k, v in props or {} do
		(img :: any)[k] = v
	end
	img.Parent = parent
	return img
end

-- a round medallion in the thing's own colour with its picture on it
function PicKit.Medal(parent: Instance, id: string, size: number, z: number, props: { [string]: any }?): ImageLabel
	local m = Instance.new("ImageLabel")
	m.Name = "Medal"
	m.BackgroundTransparency = 1
	m.Image = Icons.Pre.Medallion
	m.ImageColor3 = Cartoon.Lighten(PicKit.ColorOf(id), 0.4)
	m.Size = UDim2.fromOffset(size, size)
	m.ZIndex = z
	for k, v in props or {} do
		(m :: any)[k] = v
	end
	m.Parent = parent
	PicKit.Pic(m, id, 10, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromScale(0.82, 0.82), ZIndex = z + 1 })
	return m
end

-- What you have of it --------------------------------------------------------------------------------

function PicKit.Have(id: string): number
	if Loot.Materials[id] then
		return (ClientData.Get("Materials") or {})[id] or 0
	end
	local v = player:GetAttribute(id)
	return if type(v) == "number" then v else 0
end

local LAST = { Amber = 1, FossilShards = 2, Credits = 3 }

-- cost = { Hide = 3, Credits = 1500 }  ->  list in display order (money last), can you pay, first missing
function PicKit.Cost(cost: { [string]: number }): ({ any }, boolean, string?)
	local list = {}
	for id, need in cost do
		if need > 0 then
			local at = table.find(Loot.MaterialOrder, id)
			table.insert(list, { Id = id, Need = need, Have = PicKit.Have(id), Order = if LAST[id] then 1000 + LAST[id] else at or 900 })
		end
	end
	table.sort(list, function(a, b)
		return a.Order < b.Order
	end)
	local missing = nil
	for _, c in list do
		if c.Have < c.Need and not missing then
			missing = c.Id
		end
	end
	return list, missing == nil, missing
end

-- 0..1: how close you are
function PicKit.Progress(cost: { [string]: number }): number
	local sum, n = 0, 0
	for _, c in (PicKit.Cost(cost)) do
		sum += math.min(1, c.Have / c.Need)
		n += 1
	end
	return if n > 0 then sum / n else 1
end

-- Groups things to make: { Id, Cost } -> "Ready" | "Next" (the 3 closest ones) | "Later"
function PicKit.Sort(entries: { any }, nextCount: number?): { [string]: string }
	local out, rest = {}, {}
	for i, e in entries do
		local _, ok = PicKit.Cost(e.Cost)
		if ok and not e.Locked then
			out[e.Id] = "Ready"
		else
			out[e.Id] = "Later"
			if not e.Locked then
				-- (the list order breaks ties, so a new player is sent to the easy things first)
				table.insert(rest, { Id = e.Id, K = PicKit.Progress(e.Cost) - i * 0.0001 })
			end
		end
	end
	table.sort(rest, function(a, b)
		return a.K > b.K
	end)
	for i = 1, math.min(nextCount or 3, #rest) do
		out[rest[i].Id] = "Next"
	end
	return out
end

-- What things do, in 2-3 words with a picture ------------------------------------------------------
local KIT_FACTS: { [string]: { any } } = {
	Bandage = { { "Heart", "+25 HEALTH" } },
	MedSyringe = { { "Heart", "+70 HEALTH" } },
	Adrenaline = { { "Lightning", "RUN FASTER" } },
	MeatBait = { { "Paw", "CALLS MEAT-EATERS" } },
	FernBundle = { { "Leaf", "CALMS PLANT-EATERS" } },
	SmokeBomb = { { "Footprint", "HIDE IN SMOKE" } },
	Flashbang = { { "Sparkle", "STUNS DINOS" } },
	TarGrenade = { { "Hourglass", "SLOWS DINOS" } },
	TripwireSnare = { { "Paw", "TRAPS A DINO" } },
	FencePost = { { "Lightning", "ZAPS DINOS" } },
	AutoTurret = { { "Target", "SHOOTS FOR YOU" } },
}
function PicKit.KitFacts(id: string): { any }
	return KIT_FACTS[id] or {}
end

-- armour: hearts and (if it has any) less damage. Rebirth armour grows with your level (v139).
function PicKit.ArmorStats(def: any): (number, number)
	if def.Rebirth then
		return require(Shared.Config.Rebirth).Armor(def, player:GetAttribute("ExplorerLevel") or 1)
	end
	return def.HP, def.DR
end
function PicKit.ArmorFacts(def: any): { any }
	local hp, dr = PicKit.ArmorStats(def)
	local out = { { "Heart", `+{hp} HEALTH` } }
	if dr > 0 then
		table.insert(out, { "Armor", `-{math.floor(dr * 100 + 0.5)}% HURT` })
	end
	return out
end

-- A little round badge (tick, number, "!")
local function badge(parent: Instance, text: string?, icon: string?, color: Color3, size: number, z: number, props: { [string]: any }?): Frame
	local b = Instance.new("Frame")
	b.Name = "Badge"
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.BackgroundColor3 = color
	b.Size = UDim2.fromOffset(size, size)
	b.ZIndex = z
	for k, v in props or {} do
		(b :: any)[k] = v
	end
	b.Parent = parent
	UIKit.Corner(b, math.floor(size / 2))
	UIKit.Stroke(b, UIKit.INK, 2.5, 0)
	if icon then
		Cartoon.Icon(b, icon, math.floor(size * 0.8), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = z + 1 })
	elseif text then
		Cartoon.Text(b, text, math.floor(size * 0.62), { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = z + 1 })
	end
	return b
end
PicKit.Badge = badge

-- Picture slots: "you need" as pictures --------------------------------------------------------------
-- list = { { Id, Need, Have, Pic?, Text? } }. opts = { Width, Size, ZIndex, Align, OnMissing(id, need) }
function PicKit.Slots(parent: Instance, list: { any }, opts: { [string]: any }?): Frame
	local o = opts or {}
	local n = math.max(1, #list)
	local gap = 8
	local size = math.floor(math.min(o.Size or 62, ((o.Width or 280) - gap * (n - 1)) / n))
	local z = o.ZIndex or 3
	local row = Instance.new("Frame")
	row.Name = "Needs"
	row.BackgroundTransparency = 1
	row.Position = o.Position or UDim2.new()
	row.Size = UDim2.fromOffset(o.Width or 280, size + 22)
	row.ZIndex = z
	row.Parent = parent
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.HorizontalAlignment = o.Align or Enum.HorizontalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, gap)
	l.Parent = row
	for i, c in list do
		local ok = c.Have >= c.Need
		local b = Instance.new("TextButton")
		b.Name = c.Id
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundTransparency = 1
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(size, size + 22)
		b.ZIndex = z
		b.Parent = row
		local well = Instance.new("Frame")
		well.BackgroundColor3 = if ok then Color3.fromRGB(62, 130, 62) else Color3.fromRGB(77, 40, 28)
		well.Size = UDim2.fromOffset(size, size)
		well.ZIndex = z
		well.Parent = b
		UIKit.Corner(well, math.floor(size * 0.24))
		UIKit.Stroke(well, if ok then Color3.fromRGB(150, 245, 130) else Color3.fromRGB(255, 120, 90), 3, 0)
		local pic = PicKit.Pic(well, c.Pic or c.Id, 10, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.84, 0.84), ZIndex = z + 1 })
		if not ok then
			pic.ImageTransparency = 0.25
		end
		if ok then
			badge(b, nil, "Check", Cartoon.GREEN, math.max(18, math.floor(size * 0.36)), z + 3, { Position = UDim2.fromOffset(size - 4, 5) })
		end
		local money = c.Need >= 1000 or c.Id == "Credits"
		Cartoon.Text(b, c.Text or (if money then PicKit.Num(c.Need) else `{math.min(c.Have, c.Need)}/{c.Need}`), math.clamp(math.floor(size * 0.32), 13, 19), {
			TextColor3 = if ok then PicKit.GOOD else PicKit.BAD,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(-6, size + 3),
			Size = UDim2.fromOffset(size + 12, 19),
			ZIndex = z + 2,
		})
		if not ok and o.OnMissing then
			b.Activated:Connect(function()
				o.OnMissing(c.Id, c.Need)
			end)
		end
	end
	return row
end

-- 3D ---------------------------------------------------------------------------------------------------

-- a model turned into a dark shadow ("what could it be?")
function PicKit.Shadow(model: Model?): Model?
	if model then
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Color = Color3.fromRGB(30, 24, 36)
				p.Material = Enum.Material.SmoothPlastic
				p.MaterialVariant = ""
				p.Reflectance = 0
				if p:IsA("MeshPart") then
					p.TextureID = ""
				end
			elseif p:IsA("SpecialMesh") then
				p.TextureId = ""
			elseif p:IsA("Decal") or p:IsA("Texture") or p:IsA("SurfaceAppearance") or p:IsA("ParticleEmitter") then
				p:Destroy()
			end
		end
	end
	return model
end

local function gradient(parent: Instance, top: Color3, bottom: Color3)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(top, bottom)
	g.Parent = parent
	return g
end

-- The show-off stand: sun rays, a glow, twinkles and the thing spinning over a studded brick.
-- o = { Color, Model (fn or Model), Pic, Zoom, Dark, ZIndex, Position, Size }
function PicKit.Stage(parent: Instance, o: { [string]: any }): Frame
	local z = o.ZIndex or 2
	local color: Color3 = o.Color or Cartoon.GOLD
	local art = Instance.new("Frame")
	art.Name = "Stage"
	art.BackgroundColor3 = WHITE
	art.ClipsDescendants = true
	art.Position = o.Position or UDim2.new()
	art.Size = o.Size or UDim2.fromScale(1, 1)
	art.ZIndex = z
	art.Parent = parent
	UIKit.Corner(art, 14)
	UIKit.Stroke(art, UIKit.INK, 3, 0)
	gradient(art, color:Lerp(WHITE, 0.15), color:Lerp(BLACK, 0.62))
	local rays = Cartoon.Burst(art, WHITE, 300, { ImageTransparency = 0.68, ZIndex = z, Size = UDim2.fromScale(1.9, 1.9), SizeConstraint = Enum.SizeConstraint.RelativeXX, Position = UDim2.fromScale(0.5, 0.48) })
	TweenService:Create(rays, TweenInfo.new(36, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 }):Play()
	Cartoon.Glow(art, color:Lerp(WHITE, 0.6), 200, { ImageTransparency = 0.35, ZIndex = z, Size = UDim2.fromScale(0.95, 0.95), SizeConstraint = Enum.SizeConstraint.RelativeYY, Position = UDim2.fromScale(0.5, 0.46) })
	-- the brick stand
	local brick = Instance.new("Frame")
	brick.Name = "Stand"
	brick.AnchorPoint = Vector2.new(0.5, 1)
	brick.BackgroundColor3 = color:Lerp(BLACK, 0.25)
	brick.BorderSizePixel = 0
	brick.Position = UDim2.new(0.5, 0, 1, 6)
	brick.Size = UDim2.new(0.62, 0, 0, 24)
	brick.ZIndex = z + 1
	brick.Parent = art
	UIKit.Corner(brick, 6)
	UIKit.Stroke(brick, UIKit.INK, 2.5, 0)
	Cartoon.StudTop(brick, color:Lerp(BLACK, 0.2), { Width = 22, ZIndex = z + 1, Inset = 10 })
	-- twinkles
	for i, p in { { 0.14, 0.24, 24 }, { 0.87, 0.18, 30 }, { 0.82, 0.62, 20 }, { 0.17, 0.66, 18 } } do
		local s = Cartoon.Icon(art, "Sparkle", p[3], { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(p[1], p[2]), ZIndex = z + 1, ImageTransparency = 0.1 })
		TweenService:Create(s, TweenInfo.new(0.9 + i * 0.23, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { ImageTransparency = 0.85, Rotation = 25 }):Play()
	end
	if o.Egg or o.Nest then
		local egg = PicKit.Egg(art, o.Egg, 10, z + 2, o.Nest)
		egg.Position = UDim2.fromScale(0.5, 0.46)
		egg.Size = UDim2.fromScale(1.05, 1.05)
		egg.SizeConstraint = Enum.SizeConstraint.RelativeYY
	elseif o.Pic then
		local pic = PicKit.Pic(art, o.Pic, 10, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.72, 0.72), SizeConstraint = Enum.SizeConstraint.RelativeYY, ZIndex = z + 2 })
		TweenService:Create(pic, TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.fromScale(0.5, 0.4) }):Play()
	else
		local model = if type(o.Model) == "function" then o.Model() else o.Model
		if o.Dark then
			PicKit.Shadow(model)
		end
		local vp = ShopKit.Preview(art, model, o.Zoom or 0.72)
		vp.ZIndex = z + 2
		vp.Position = UDim2.fromScale(0, -0.03)
	end
	return art
end

-- Picture tiles -----------------------------------------------------------------------------------------
-- local list = PicKit.List(parent, { Position, Size, Cell })
-- list:Begin()  list:Section(id, title, color, icon)  list:Tile({...})  list:End()  list:Select(id)
-- A tile that didn't change is kept as it is (its 3D model isn't built again, the scroll spot stays).
-- Tile: { Id, Name, Model?, Pic?, Color (the art's colour), Look = "Ready"|"Next"|"Later"|"Mine"|"On",
--         Count?, Missing? (a picture of what's missing), Level? (locked until), Key?, Zoom?, OnTap,
--         Art? = function(frame) (draw your own picture), Price? = { pic, text, canPay } }

local LOOK = {
	Ready = PicKit.GO, Next = PicKit.ALMOST, Later = PicKit.LATER, Mine = PicKit.MINE, On = Color3.fromRGB(255, 185, 45), Plain = CLAY,
}

local function buildTile(o: any, cell: Vector2): ImageButton
	local dark = o.Look == "Later" or o.Level ~= nil
	local color: Color3 = LOOK[o.Look] or CLAY
	local tile = Cartoon.Card(nil, color, { Name = o.Id, SliceScale = 0.3, Size = UDim2.fromOffset(cell.X, cell.Y), Studs = "Top" }, true) :: any
	Cartoon.Bouncy(tile, 1.04, 0.94)
	local art = Instance.new("Frame")
	art.Name = "Art"
	art.BackgroundColor3 = WHITE
	art.ClipsDescendants = true
	art.Position = UDim2.fromOffset(8, 9)
	art.Size = UDim2.new(1, -16, 1, -47)
	art.Parent = tile
	UIKit.Corner(art, 11)
	UIKit.Stroke(art, UIKit.INK, 2.5, 0)
	local c: Color3 = if dark then Color3.fromRGB(134, 88, 196) else o.Color or Color3.fromRGB(190, 175, 160)
	gradient(art, c:Lerp(WHITE, 0.2), c:Lerp(BLACK, 0.5))
	Cartoon.Burst(art, WHITE, 200, { ImageTransparency = if dark then 0.9 else 0.72, Size = UDim2.fromScale(1.6, 1.6), SizeConstraint = Enum.SizeConstraint.RelativeXX })
	if o.Art then
		o.Art(art)
	elseif o.Pic then
		local pic = PicKit.Pic(art, o.Pic, 10, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.88, 0.88), ZIndex = 2 })
		if dark then
			pic.ImageColor3 = Color3.fromRGB(54, 24, 88)
		end
	elseif o.Model then
		local model = o.Model()
		if o.Shadow then
			PicKit.Shadow(model)
		end
		local vp = ShopKit.Preview(art, model, o.Zoom or 0.72, true) -- (tiles stand still: only the big one spins)
		vp.ZIndex = 2
		if dark then
			vp.ImageColor3 = Color3.fromRGB(150, 140, 165) -- (you can still see what it is, just not lit up yet)
		end
	end
	local name = Cartoon.Text(tile, o.Name, 16, {
		TextScaled = true, TextWrapped = true,
		TextColor3 = if dark then Color3.fromRGB(236, 216, 255) else WHITE,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 7, 1, -37), Size = UDim2.new(1, -14, 0, 31), ZIndex = 3,
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 16
	cap.Parent = name
	if o.Count then
		local pill = Instance.new("Frame")
		pill.BackgroundColor3 = UIKit.INK
		pill.AutomaticSize = Enum.AutomaticSize.X
		pill.Position = UDim2.fromOffset(13, 13)
		pill.Size = UDim2.fromOffset(0, 24)
		pill.ZIndex = 4
		pill.Parent = tile
		UIKit.Corner(pill, 12)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
		pad.Parent = pill
		Cartoon.Text(pill, o.Count, 16, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), ZIndex = 5 })
	end
	if o.Price and not o.Level then
		local pill = Instance.new("Frame")
		pill.AnchorPoint = Vector2.new(0.5, 1)
		pill.BackgroundColor3 = UIKit.INK
		pill.AutomaticSize = Enum.AutomaticSize.X
		pill.Position = UDim2.new(0.5, 0, 1, -4)
		pill.Size = UDim2.fromOffset(0, 26)
		pill.ZIndex = 4
		pill.Parent = art
		UIKit.Corner(pill, 13)
		local pad = Instance.new("UIPadding")
		pad.PaddingRight = UDim.new(0, 9)
		pad.Parent = pill
		PicKit.Pic(pill, o.Price[1], 24, { Position = UDim2.fromOffset(3, 1), ZIndex = 5 })
		Cartoon.Text(pill, o.Price[2], 17, { TextColor3 = if o.Price[3] then PicKit.GOOD else PicKit.BAD, AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(30, 0), Size = UDim2.fromOffset(0, 26), ZIndex = 5 })
	end
	if o.Level then
		Cartoon.Icon(art, "Lock", 40, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), ZIndex = 4 })
		Cartoon.TitleText(art, `LEVEL {o.Level}`, 17, { TextColor3 = Color3.fromRGB(255, 205, 70), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 0, 1, -24), Size = UDim2.new(1, 0, 0, 20), ZIndex = 5 })
	elseif o.Look == "Ready" then
		badge(tile, nil, "Check", Cartoon.GREEN, 32, 6, { Position = UDim2.new(1, -15, 0, 14) })
		Cartoon.Shine(art, 4, 11)
	elseif o.Look == "On" then
		badge(tile, nil, "Heart", Color3.fromRGB(255, 225, 120), 32, 6, { Position = UDim2.new(1, -15, 0, 14) })
	elseif o.Missing then
		-- the one picture that tells you what to go and get
		local m = PicKit.Medal(tile, o.Missing, 42, 5, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -21, 1, -50) })
		badge(m, "!", nil, Color3.fromRGB(235, 60, 50), 20, 8, { Position = UDim2.fromScale(0.92, 0.1) })
	end
	local ring = Instance.new("UIStroke")
	ring.Name = "Ring"
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Color = Color3.fromRGB(255, 235, 120)
	ring.Thickness = 4
	ring.Enabled = false
	ring.Parent = tile
	UIKit.Corner(tile, 12)
	return tile
end

function PicKit.List(parent: Instance, o: { [string]: any })
	local cell: Vector2 = o.Cell or Vector2.new(140, 140)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Tiles"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Position = o.Position
	scroll.Size = o.Size
	scroll.ZIndex = o.ZIndex or 1
	scroll.Parent = parent
	local sl = Instance.new("UIListLayout")
	sl.SortOrder = Enum.SortOrder.LayoutOrder
	sl.Padding = UDim.new(0, 6)
	sl.Parent = scroll
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 6), UDim.new(0, 12)
	pad.Parent = scroll

	local self = { Frame = scroll, Selected = nil :: string? }
	local tiles: { [string]: { Tile: any, Sig: string, Tap: (() -> ())? } } = {}
	local sections: { [string]: { Head: GuiObject?, Grid: Frame, Sig: string } } = {}
	local liveTiles, liveSections = {}, {}
	local current: Frame? = nil
	local order = 0

	function self:Begin()
		table.clear(liveTiles)
		table.clear(liveSections)
		order = 0
		current = nil
	end

	-- a group: a coloured label with a picture, then its tiles (an empty group isn't shown)
	function self:Section(id: string, title: string, color: Color3, icon: string?)
		order += 10
		local sig = title .. color:ToHex()
		local s = sections[id]
		if s and s.Sig ~= sig then
			if s.Head then
				s.Head:Destroy()
			end
			s.Head = nil
		end
		if not s then
			local grid = Instance.new("Frame")
			grid.Name = id
			grid.BackgroundTransparency = 1
			grid.AutomaticSize = Enum.AutomaticSize.Y
			grid.Size = UDim2.new(1, -6, 0, 0)
			grid.Parent = scroll
			local gl = Instance.new("UIGridLayout")
			gl.CellSize = UDim2.fromOffset(cell.X, cell.Y)
			gl.CellPadding = UDim2.fromOffset(10, 13)
			gl.SortOrder = Enum.SortOrder.LayoutOrder
			gl.Parent = grid
			local gp = Instance.new("UIPadding")
			gp.PaddingTop, gp.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
			gp.Parent = grid
			s = { Head = nil, Grid = grid, Sig = sig }
			sections[id] = s
		end
		local sec = s :: any
		sec.Sig = sig
		if not sec.Head and title ~= "" then
			local head = Instance.new("Frame")
			head.Name = id .. "Head"
			head.BackgroundTransparency = 1
			head.Size = UDim2.new(1, -6, 0, 32)
			head.Parent = scroll
			if icon then
				Cartoon.Icon(head, icon, 30, { Position = UDim2.fromOffset(0, 1), ZIndex = 2 })
			end
			Cartoon.TitleText(head, title, 24, { TextColor3 = color:Lerp(WHITE, 0.35), Position = UDim2.fromOffset(if icon then 37 else 2, 2), Size = UDim2.new(1, -40, 0, 30), ZIndex = 2 })
			sec.Head = head
		end
		if sec.Head then
			sec.Head.LayoutOrder = order
		end
		sec.Grid.LayoutOrder = order + 1
		liveSections[id] = 0
		self._sec = id
		current = sec.Grid
	end

	function self:Tile(t: any)
		if not current then
			self:Section("All", "", CLAY)
		end
		local sig = table.concat({ t.Name, t.Look or "", t.Count or "", t.Missing or "", tostring(t.Level or 0), t.Key or "", (t.Color or CLAY):ToHex(), if t.Price then t.Price[2] .. tostring(t.Price[3]) else "" }, "|")
		local rec = tiles[t.Id]
		if not rec or rec.Sig ~= sig then
			if rec then
				rec.Tile:Destroy()
			end
			local tile = buildTile(t, cell)
			rec = { Tile = tile, Sig = sig, Tap = nil }
			tiles[t.Id] = rec
			tile.Activated:Connect(function()
				local r = tiles[t.Id]
				if r and r.Tap then
					r.Tap()
				end
			end)
		end
		liveSections[self._sec] += 1
		rec.Tap = t.OnTap
		rec.Tile.LayoutOrder = liveSections[self._sec]
		rec.Tile.Parent = current
		liveTiles[t.Id] = true
	end

	function self:End()
		for id, rec in tiles do
			if not liveTiles[id] then
				rec.Tile:Destroy()
				tiles[id] = nil
			end
		end
		for id, s in sections do
			local shown = (liveSections[id] or 0) > 0
			s.Grid.Visible = shown
			if s.Head then
				s.Head.Visible = shown
			end
		end
		self:Select(self.Selected)
	end

	function self:Has(id: string?): boolean
		return id ~= nil and liveTiles[id] == true
	end

	function self:Select(id: string?)
		self.Selected = id
		for tid, rec in tiles do
			local ring = rec.Tile:FindFirstChild("Ring")
			if ring then
				ring.Enabled = tid == id
			end
		end
	end

	-- scroll so this tile shows
	function self:ScrollTo(id: string)
		local rec = tiles[id]
		if rec then
			scroll.CanvasPosition = Vector2.new(0, math.max(0, scroll.CanvasPosition.Y + rec.Tile.AbsolutePosition.Y - scroll.AbsolutePosition.Y - 40))
		end
	end

	function self:Top()
		scroll.CanvasPosition = Vector2.zero
	end

	return self
end

-- The big panel -------------------------------------------------------------------------------------------
-- local panel = PicKit.Panel(parent, { Position, Width, Height })
-- panel:Show({
--   Key (the stage is only rebuilt when this changes), Name, Color, Tag?, Model? / Pic?, Zoom?, Dark?,
--   Facts? = { { icon, "TEXT" } },                what it does, in 2-3 words
--   Bars? = { { icon, "POWER", 0..1, colour? } },
--   Steps? = { { icon, size, "LV 5", "done"|"now"|"later" } },   growing up, as pictures
--   Need? = list from PicKit.Cost / NeedTitle?, OnMissing?(id, need)
--   Note? = "one short line",
--   Button = { Text, Color, Icon?, OnTap?, Shine? }, Button2? = { Text, Color, Icon?, OnTap }
--   (panel.Label / Label2 / Stage / BarSet[i] afterwards: for live timers)
-- })
function PicKit.Panel(parent: Instance, o: { [string]: any })
	local W, H = o.Width :: number, o.Height :: number
	local z = o.ZIndex or 1
	local box = Cartoon.Card(parent, o.Color or CLAY, { Name = "Panel", Position = o.Position, Size = UDim2.fromOffset(W, H), SliceScale = 0.4, ZIndex = z, Studs = "Top" })
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.ZIndex = z
	body.Parent = box
	local stage: Frame? = nil
	local stageKey: string? = nil
	local self = { Frame = box }
	local IN = W - 24

	self.Label, self.Label2, self.Stage, self.BarSet = nil :: any, nil :: any, nil :: any, {} :: any

	-- (before Show: make room under the panel for something else)
	function self:SetHeight(h: number)
		H = h
		box.Size = UDim2.fromOffset(W, h)
	end

	function self:Show(s: any)
		body:ClearAllChildren()
		self.BarSet = {}
		local y = H - 12 -- built from the bottom up; the stage gets the room that's left
		local function button(b: any, h: number, size: number)
			y -= h
			local btn, l = Cartoon.GlossButton({
				Parent = body, Name = b.Name or "Go", Text = b.Text, Icon = if b.Pic then nil else b.Icon, Color = b.Color or PicKit.OFF,
				Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(IN, h), TextSize = size, Font = Cartoon.Title, ZIndex = z + 2,
			})
			if b.Pic then
				-- a painted material on the button (FIND RESIN)
				PicKit.Pic(btn, b.Pic, math.floor(h * 0.8), { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, -1), ZIndex = z + 4 })
				l.Position = UDim2.new(0, math.floor(h * 0.8) + 14, 0.5, -2)
				l.Size = UDim2.new(1, -math.floor(h * 0.8) - 26, 0, size + 4)
			end
			if b.Shine then
				Cartoon.Shine(btn, 2.2, 14)
			end
			if b.OnTap then
				local busy = false
				btn.Activated:Connect(function()
					if busy then
						return
					end
					busy = true
					local ok, err = pcall(b.OnTap)
					busy = false
					if not ok then
						warn("[PicKit]", err)
					end
				end)
			end
			y -= 8
			return l
		end
		self.Label = if s.Button then button(s.Button, 62, 27) else nil
		self.Label2 = if s.Button2 then button(s.Button2, 42, 19) else nil
		if s.Note then
			-- (long lines get a taller box and shrink a little)
			local nh = if #s.Note > 76 then 54 else 38
			y -= nh
			local note = Cartoon.BodyText(body, s.Note, 16, { TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, TextScaled = true, Position = UDim2.fromOffset(14, y), Size = UDim2.fromOffset(W - 28, nh), ZIndex = z + 2 })
			local nc = Instance.new("UITextSizeConstraint")
			nc.MaxTextSize = 16
			nc.Parent = note
			y -= 4
		end
		if s.Need and #s.Need > 0 then
			local size = math.floor(math.min(62, (IN - 8 * (#s.Need - 1)) / #s.Need))
			y -= size + 24
			PicKit.Slots(body, s.Need, { Width = IN, Size = 62, ZIndex = z + 2, Position = UDim2.fromOffset(12, y), OnMissing = s.OnMissing })
			y -= 24
			Cartoon.TitleText(body, s.NeedTitle or "YOU NEED", 18, { TextColor3 = Color3.fromRGB(255, 222, 130), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(IN, 20), ZIndex = z + 2 })
			y -= 4
		end
		if s.Bars then
			for i = #s.Bars, 1, -1 do
				local b = s.Bars[i]
				y -= 25
				Cartoon.Icon(body, b[1], 24, { Position = UDim2.fromOffset(12, y), ZIndex = z + 2 })
				Cartoon.Text(body, b[2], 15, { Position = UDim2.fromOffset(40, y), Size = UDim2.fromOffset(72, 24), ZIndex = z + 2 })
				local _, set = Cartoon.Bar(body, b[4] or s.Color or Cartoon.GREEN, { Position = UDim2.fromOffset(112, y + 3), Size = UDim2.fromOffset(W - 126, 19), ZIndex = z + 2 })
				set(math.clamp(b[3], 0.04, 1))
				self.BarSet[i] = set
			end
			y -= 6
		end
		if s.Steps then
			y -= 64
			local n = #s.Steps
			local w = IN / n
			-- the road behind the pictures
			local road = Instance.new("Frame")
			road.BackgroundColor3 = Color3.fromRGB(64, 34, 23)
			road.Position = UDim2.fromOffset(12 + math.floor(w / 2), y + 24)
			road.Size = UDim2.fromOffset(math.floor(w * (n - 1)), 7)
			road.ZIndex = z + 2
			road.Parent = body
			UIKit.Corner(road, 4)
			for i, st in s.Steps do
				local cx = math.floor(12 + w * (i - 0.5))
				local c = Instance.new("Frame")
				c.AnchorPoint = Vector2.new(0.5, 0.5)
				c.BackgroundColor3 = if st[4] == "now" then Color3.fromRGB(255, 190, 50) elseif st[4] == "done" then Color3.fromRGB(75, 165, 70) else Color3.fromRGB(62, 48, 52)
				c.Position = UDim2.fromOffset(cx, y + 24)
				c.Size = UDim2.fromOffset(st[2] + 8, st[2] + 8)
				c.ZIndex = z + 3
				c.Parent = body
				UIKit.Corner(c, 40)
				UIKit.Stroke(c, UIKit.INK, 2.5, 0)
				Cartoon.Icon(c, st[1], st[2], { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = z + 4, ImageColor3 = if st[4] == "later" then Color3.fromRGB(25, 18, 24) else WHITE })
				local tag = Cartoon.Text(body, st[3], 14, { TextScaled = true, TextColor3 = if st[4] == "now" then Color3.fromRGB(255, 222, 110) else Color3.fromRGB(230, 215, 200), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(cx - math.floor(w / 2) + 2, y + 47), Size = UDim2.fromOffset(math.floor(w) - 4, 16), ZIndex = z + 4 })
				local tc = Instance.new("UITextSizeConstraint")
				tc.MaxTextSize, tc.MinTextSize = 14, 5
				tc.Parent = tag
			end
			y -= 6
		end
		if s.Facts and #s.Facts > 0 then
			y -= 32
			local row = Instance.new("Frame")
			row.BackgroundTransparency = 1
			row.Position = UDim2.fromOffset(8, y)
			row.Size = UDim2.fromOffset(W - 16, 30)
			row.ZIndex = z + 2
			row.Parent = body
			local l = Instance.new("UIListLayout")
			l.FillDirection = Enum.FillDirection.Horizontal
			l.HorizontalAlignment = Enum.HorizontalAlignment.Center
			l.SortOrder = Enum.SortOrder.LayoutOrder
			l.Padding = UDim.new(0, 6)
			l.Parent = row
			for i, f in s.Facts do
				local chip = Instance.new("Frame")
				chip.BackgroundColor3 = f[3] or Color3.fromRGB(72, 38, 27)
				chip.AutomaticSize = Enum.AutomaticSize.X
				chip.LayoutOrder = i
				chip.Size = UDim2.fromOffset(30, 30)
				chip.ZIndex = z + 2
				chip.Parent = row
				UIKit.Corner(chip, 15)
				UIKit.Stroke(chip, UIKit.INK, 2.5, 0)
				local p = Instance.new("UIPadding")
				p.PaddingRight = UDim.new(0, 11)
				p.Parent = chip
				Cartoon.Icon(chip, f[1], 26, { Position = UDim2.fromOffset(4, 2), ZIndex = z + 3 })
				Cartoon.Text(chip, f[2], if #s.Facts >= 3 then 14 else 17, { AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(33, 0), Size = UDim2.fromOffset(0, 30), ZIndex = z + 3 })
			end
			y -= 4
		end
		y -= 32
		local name = Cartoon.TitleText(body, s.Name, 27, { TextColor3 = (s.Color or Cartoon.GOLD):Lerp(WHITE, 0.45), TextXAlignment = Enum.TextXAlignment.Center, TextScaled = true, Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(IN, 31), ZIndex = z + 2 })
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 27
		cap.Parent = name
		y -= 6
		local room = UDim2.fromOffset(IN, math.max(60, y - 12))
		if not stage or stageKey ~= s.Key then
			local first = stage == nil
			if stage then
				stage:Destroy()
			end
			stage = PicKit.Stage(box, { Color = s.Color, Model = s.Model, Pic = s.Pic, Egg = s.Egg, Nest = s.Nest, Zoom = s.Zoom, Dark = s.Dark, ZIndex = z + 1, Position = UDim2.fromOffset(12, 12), Size = room })
			stageKey = s.Key
			if not first then
				Cartoon.PopIn(stage :: any, 0.9)
			end
		end
		(stage :: Frame).Size = room
		self.Stage = stage
		if s.Tag then
			local tag = Cartoon.Sticker(body, s.Tag, s.TagColor or Cartoon.PINK, 78, { Position = UDim2.fromOffset(W - 74, -12), ZIndex = z + 6 })
			tag.Rotation = 10
		end
	end

	return self
end

-- The standard button when something is missing: FIND HIDE (a picture of it, then the arrow in the world)
function PicKit.FindButton(id: string, need: number?, back: string?)
	return {
		Text = `FIND {PicKit.Short(id)}`, Pic = id, Color = PicKit.FIND, Shine = true,
		OnTap = function()
			require(UI.FindIt).Start(id, need, back)
		end,
	}
end

-- The small button under FIND: the same "get the rest" offer the shops always had (StoreUI.ShowTopUp).
-- needs = the list from PicKit.Cost; nil when what's missing can't be bought.
function PicKit.TopUp(needs: { any }, retry: () -> ()): any
	local missing = {}
	for _, c in needs do
		if c.Have < c.Need then
			if c.Id ~= "Credits" and c.Id ~= "Amber" and c.Id ~= "FossilShards" then
				return nil
			end
			missing[c.Id] = c.Need - c.Have
		end
	end
	if next(missing) == nil or not ShopKit.OnMissing then
		return nil
	end
	return { Text = "GET THEM AT THE STORE", Icon = "Store", Color = PicKit.OFF, OnTap = function()
		(ShopKit.OnMissing :: any)(missing, retry)
	end }
end

-- YAY! ------------------------------------------------------------------------------------------------------
-- A pop-up over everything for 2 seconds: rays, the thing you got, its name, brick confetti.
-- o = { Title, Sub?, Model? (fn), Pic?, Color?, Egg? (colour: an egg shakes and cracks first), Sound? }
function PicKit.Yay(o: { [string]: any })
	task.spawn(function()
		local color: Color3 = o.Color or Cartoon.GOLD
		local gui = Instance.new("ScreenGui")
		gui.Name = "PH_Yay"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 80
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.Parent = player:WaitForChild("PlayerGui")
		local dim = Instance.new("TextButton") -- (tap anywhere to skip it)
		dim.Text = ""
		dim.AutoButtonColor = false
		dim.BackgroundColor3 = Color3.fromRGB(20, 12, 16)
		dim.BackgroundTransparency = 1
		dim.Size = UDim2.fromScale(1, 1)
		dim.Parent = gui
		TweenService:Create(dim, TweenInfo.new(0.2), { BackgroundTransparency = 0.45 }):Play()
		local open = true
		local function close()
			if open then
				open = false
				gui:Destroy()
			end
		end
		dim.Activated:Connect(close)
		local vp = workspace.CurrentCamera.ViewportSize
		local k = math.clamp(math.min(vp.X / 900, vp.Y / 560, require(Controllers.Device).MenuScale() * 1.15), 0.55, 1.3)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.Size = UDim2.fromOffset(560, 420)
		holder.Interactable = false
		holder.Parent = gui
		local sc = Instance.new("UIScale")
		sc.Scale = 0.3 * k
		sc.Parent = holder
		TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = k }):Play()
		local rays = Cartoon.Burst(holder, color, 760, { ImageTransparency = 0.25, Position = UDim2.fromOffset(280, 170) })
		TweenService:Create(rays, TweenInfo.new(8, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 }):Play()
		Cartoon.Glow(holder, color:Lerp(WHITE, 0.6), 420, { ImageTransparency = 0.2, Position = UDim2.fromOffset(280, 170) })
		local function sfx(name: string, pitch: number?)
			pcall(function()
				require(Controllers.SfxController).Fx(name, nil, 1, pitch or 1)
			end)
		end
		if o.Egg then
			-- the egg shakes faster and faster, then pops
			local egg = PicKit.Egg(holder, o.Egg, 260, 3)
			egg.Position = UDim2.fromOffset(280, 170)
			for i = 1, 14 do
				if not open then
					return
				end
				egg.Rotation = (if i % 2 == 0 then 1 else -1) * (4 + i)
				task.wait(math.max(0.04, 0.14 - i * 0.008))
			end
			egg:Destroy()
		end
		if not open then
			return
		end
		sfx(o.Sound or "Reward", 1.15)
		local art = Instance.new("Frame")
		art.BackgroundTransparency = 1
		art.AnchorPoint = Vector2.new(0.5, 0.5)
		art.Position = UDim2.fromOffset(280, 165)
		art.Size = UDim2.fromOffset(300, 260)
		art.ZIndex = 3
		art.Parent = holder
		local pop = Instance.new("UIScale")
		pop.Scale = 0.2
		pop.Parent = art
		if o.Pic then
			PicKit.Pic(art, o.Pic, 210, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 4 })
		elseif o.Model then
			ShopKit.Preview(art, o.Model(), 0.7).ZIndex = 4
		end
		TweenService:Create(pop, TweenInfo.new(0.5, Enum.EasingStyle.Elastic), { Scale = 1 }):Play()
		local t = Cartoon.TitleText(holder, o.Title, 54, { TextColor3 = Color3.fromRGB(255, 225, 90), TextXAlignment = Enum.TextXAlignment.Center, TextScaled = true, Position = UDim2.fromOffset(0, 296), Size = UDim2.fromOffset(560, 62), ZIndex = 6 })
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 54
		cap.Parent = t
		if o.Sub then
			Cartoon.Text(holder, o.Sub, 25, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 360), Size = UDim2.fromOffset(560, 32), ZIndex = 6 })
		end
		-- brick confetti
		local colors = { Cartoon.GREEN, Cartoon.GOLD, Cartoon.PINK, Cartoon.BLUE, Cartoon.PURPLE, color }
		for i = 1, 18 do
			local a = i / 18 * math.pi * 2 + math.random() * 0.3
			local r = 190 + math.random() * 130
			local b = Instance.new("Frame")
			b.AnchorPoint = Vector2.new(0.5, 0.5)
			b.BackgroundColor3 = colors[i % #colors + 1]
			b.Position = UDim2.fromOffset(280, 170)
			b.Size = UDim2.fromOffset(20, 13)
			b.ZIndex = 5
			b.Parent = holder
			UIKit.Corner(b, 3)
			UIKit.Stroke(b, UIKit.INK, 2, 0)
			TweenService:Create(b, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(280 + math.cos(a) * r, 170 + math.sin(a) * r * 0.75), Rotation = math.random(-260, 260) }):Play()
			task.delay(0.75, function()
				if b.Parent then
					TweenService:Create(b, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = b.Position + UDim2.fromOffset(0, 260), BackgroundTransparency = 1 }):Play()
				end
			end)
		end
		task.wait(o.Time or 1.9)
		if open then
			TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0.2 * k }):Play()
			TweenService:Create(dim, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
			task.wait(0.22)
			close()
		end
	end)
end

-- A blocky egg with spots in its dino's colour (Nursery tiles, nests, the hatching pop-up).
-- nest = it sits in a straw nest; color nil = just the empty nest. Returns a frame you can shake (Rotation).
local LAYERS = { 0.9, 1.35, 1.6, 1.7, 1.7, 1.55, 1.3, 1.0, 0.6 }
local SPOTS = { { 2, 20 }, { 3, 130 }, { 4, 250 }, { 5, 60 }, { 5, 185 }, { 6, 310 }, { 7, 100 }, { 7, 225 }, { 4, 345 } }
function PicKit.EggModel(color: Color3?, nest: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "Egg"
	local function block(cf: CFrame, size: Vector3, c: Color3)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = c
		p.Size = size
		p.CFrame = cf
		p.Parent = m
	end
	if color then
		local shell = color:Lerp(WHITE, 0.5)
		for i, w in LAYERS do
			local y = i * 0.27
			block(CFrame.new(0, y, 0), Vector3.new(w, 0.27, w * 0.6), shell)
			block(CFrame.new(0, y, 0), Vector3.new(w * 0.6, 0.27, w), shell)
			block(CFrame.new(0, y, 0), Vector3.new(w * 0.84, 0.27, w * 0.84), shell)
		end
		for _, s in SPOTS do
			local r = LAYERS[s[1]] * 0.46
			block(CFrame.new(0, s[1] * 0.27, 0) * CFrame.Angles(0, math.rad(s[2]), 0) * CFrame.new(0, 0, r), Vector3.new(0.42, 0.36, 0.14), color:Lerp(BLACK, 0.12))
		end
	end
	if nest then
		for ring = 0, 1 do
			for i = 1, 10 do
				local a = math.rad(i * 36 + ring * 18)
				local straw = if (i + ring) % 3 == 0 then Color3.fromRGB(150, 100, 45) elseif (i + ring) % 3 == 1 then Color3.fromRGB(205, 155, 75) else Color3.fromRGB(180, 128, 58)
				block(CFrame.Angles(0, a, 0) * CFrame.new(0, ring * 0.3 + 0.05, 1.05 + ring * 0.15) * CFrame.Angles(0, 0, math.rad(if i % 2 == 0 then 9 else -9)), Vector3.new(0.9, 0.34, 0.42), straw)
			end
		end
		block(CFrame.new(0, -0.05, 0), Vector3.new(1.9, 0.3, 1.9), Color3.fromRGB(125, 84, 40))
	end
	return m
end

function PicKit.Egg(parent: Instance, color: Color3?, size: number, z: number, nest: boolean?): Frame
	local e = Instance.new("Frame")
	e.Name = "EggArt"
	e.BackgroundTransparency = 1
	e.AnchorPoint = Vector2.new(0.5, 0.5)
	e.Position = UDim2.fromScale(0.5, 0.5)
	e.Size = UDim2.fromOffset(size, size)
	e.ZIndex = z
	e.Parent = parent
	local vp = ShopKit.Preview(e, PicKit.EggModel(color, nest), if nest then 0.85 else 0.78, true)
	vp.ZIndex = z
	return e
end

return PicKit
