-- NurseryApp (v99): raise your own dino (Config.Nursery, server NurseryService).
-- Top: the 5-step path (GET AN EGG > HATCH IT > HUNT TOGETHER > FEED DAILY > RAISE AN ALPHA) with the
-- step you're on lit up. Then your dinos (level, growth stage stepper, XP bar, what's next, bite,
-- Bring / Rest and Feed), your nests with live countdowns, and the egg shop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Nursery = require(Shared.Config.Nursery)
local Items = require(Shared.Modules.Items)
local DinoBuilder = require(Shared.Modules.DinoBuilder)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local Theme = UIKit.Theme
local CLAY = Color3.fromRGB(86, 67, 57)
local LEAF = Color3.fromRGB(160, 235, 120) -- the Nursery's heading colour

local player = Players.LocalPlayer

local NurseryApp = {}

local EGG: { [string]: any } = {}
for _, e in Nursery.Eggs do
	EGG[e.Species] = e
end

local GREEN = Color3.fromRGB(120, 200, 80)
local CARD = Color3.fromRGB(56, 39, 32)

local root: Frame
local scroll: ScrollingFrame
local pathBar: Frame
local slotsLabel: TextLabel
local timers: { () -> () } = {} -- refreshed every second while the app is open

local function now(): number
	return workspace:GetServerTimeNow()
end

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function duration(sec: number): string
	sec = math.max(0, math.floor(sec))
	if sec >= 3600 then
		return string.format("%dh %02dm", sec // 3600, (sec % 3600) // 60)
	elseif sec >= 60 then
		return string.format("%dm %02ds", sec // 60, sec % 60)
	end
	return `{sec}s`
end

local function hatchTime(minutes: number): string
	if minutes >= 60 then
		local h = minutes / 60
		return if h == math.floor(h) then `{h}h` else string.format("%.1fh", h)
	end
	return `{minutes}m`
end

local function stageOf(level: number)
	local stage, index = Nursery.Stages[1], 1
	for i, s in Nursery.Stages do
		if level >= s.Level then
			stage, index = s, i
		end
	end
	return stage, index
end

local function slots(): number
	return if player:GetAttribute("ExtraPetSlot") then Nursery.PetSlotsWithPass else Nursery.PetSlots
end

local function label(parent: Instance, text: string, size: number, color: Color3?, props: { [string]: any }?): TextLabel
	local l = UIKit.Label({ Text = text, TextSize = size, TextColor3 = color or Theme.Text, Size = UDim2.new(1, 0, 0, size + 4), Parent = parent })
	for k, v in props or {} do
		(l :: any)[k] = v
	end
	return l
end

-- v141: a glossy cartoon button (grey when it can't be pressed). Returns the button and its text.
local function button(parent: Instance, text: string, color: Color3, enabled: boolean, onClick: () -> ()): (ImageButton, TextLabel)
	local b, l = Cartoon.GlossButton({
		Parent = parent,
		Text = text,
		Color = if enabled then color else Color3.fromRGB(128, 114, 106),
		Size = UDim2.new(1, 0, 0, 34),
		TextSize = 14,
	})
	if enabled then
		b.Activated:Connect(onClick)
	end
	return b, l
end

-- v141: a chunky ink-outlined bar with a glossy fill
local function bar(parent: Instance, frac: number, color: Color3, height: number?): (Frame, Frame)
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Color3.fromRGB(40, 30, 27)
	back.Size = UDim2.new(1, 0, 0, height or 12)
	back.Parent = parent
	UIKit.Corner(back, 8)
	UIKit.Stroke(back, UIKit.INK, 2, 0)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
	fill.Parent = back
	UIKit.Corner(fill, 8)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 175, 165))
	g.Parent = fill
	return back, fill
end

local function vlist(parent: Instance, pad: number?)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, pad or 4)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

-- A painted egg: an oval with a few speckles.
local function eggIcon(parent: Instance, color: Color3, size: number): Frame
	local e = Instance.new("Frame")
	e.AnchorPoint = Vector2.new(0.5, 0.5)
	e.Position = UDim2.fromScale(0.5, 0.5)
	e.Size = UDim2.fromOffset(math.floor(size * 0.78), size)
	e.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.35)
	e.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = e
	UIKit.Stroke(e, UIKit.INK, 2.5, 0)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 160))
	g.Parent = e
	for i, p in { { 0.3, 0.3, 0.16 }, { 0.62, 0.45, 0.12 }, { 0.4, 0.68, 0.14 }, { 0.68, 0.74, 0.09 } } do
		local s = Instance.new("Frame")
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Position = UDim2.fromScale(p[1], p[2])
		s.Size = UDim2.fromScale(p[3], p[3] * 0.8)
		s.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.25)
		s.BorderSizePixel = 0
		s.Name = "Spot" .. i
		s.Parent = e
		local sc = Instance.new("UICorner")
		sc.CornerRadius = UDim.new(0.5, 0)
		sc.Parent = s
	end
	return e
end

local function invoke(action: string, arg: any)
	return ShopKit.Invoke("Nursery", action, arg)
end

-- The 5-step path ---------------------------------------------------------------------------------------

local STEPS = {
	{ "1", "GET AN EGG", "Buy one below or win one in a crate" },
	{ "2", "HATCH IT", "Wait for the timer, then press HATCH" },
	{ "3", "HUNT TOGETHER", "It follows you and bites dinos" },
	{ "4", "FEED DAILY", "Feed it once a day for big XP" },
	{ "5", "RAISE AN ALPHA", "Lv 15 = ALPHA: huge and fierce!" },
}

local function progressStep(n): number
	local hasEgg = false
	for _, nest in n.Nests or {} do
		if nest.Species then
			hasEgg = true
		end
	end
	local hasPet, alpha, fedToday = false, false, false
	for _, pet in n.Pets or {} do
		hasPet = true
		if pet.Level >= Nursery.Stages[#Nursery.Stages].Level then
			alpha = true
		end
		if now() < pet.LastFed + Nursery.XP.FeedHours * 3600 then
			fedToday = true
		end
	end
	if not hasEgg and not hasPet then
		return 1
	elseif not hasPet then
		return 2
	elseif #(n.Out or {}) == 0 then
		return 3
	elseif not fedToday then
		return 4
	elseif not alpha then
		return 5
	end
	return 6
end

local function renderPath(n)
	pathBar:ClearAllChildren()
	local current = progressStep(n)
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.Padding = UDim.new(0, 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = pathBar
	for i, step in STEPS do
		local done = i < current
		local active = i == current
		-- v141: glossy step chips (gold = the step you're on, green = done). The old endless pulse loop
		-- is gone: the gold chip gets a shine sweep that only runs while it's on screen.
		local chip = Cartoon.Card(pathBar, if active then Color3.fromRGB(255, 186, 50) elseif done then Color3.fromRGB(70, 150, 60) else Color3.fromRGB(78, 62, 54), {
			Name = "Step" .. i,
			LayoutOrder = i,
			Size = UDim2.new(1 / #STEPS, -5, 1, 0),
			SliceScale = 0.22,
		})
		if active then
			Cartoon.Shine(chip, 3, 10)
		end
		if done then
			Cartoon.Icon(chip, "Check", 24, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 17, 0.5, 0) })
		else
			Cartoon.TitleText(chip, step[1], 24, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 17, 0.5, 1), Size = UDim2.fromOffset(24, 28) })
		end
		local stepName = Cartoon.Text(chip, step[2], 12, { TextScaled = true, Position = UDim2.fromOffset(32, 5), Size = UDim2.new(1, -36, 0, 15) })
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 12
		cap.Parent = stepName
		Cartoon.BodyText(chip, step[3], 10, { TextColor3 = if active then Color3.fromRGB(70, 42, 12) else Color3.fromRGB(235, 220, 200), TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(32, 21), Size = UDim2.new(1, -36, 1, -23) })
	end
end

-- Sections ------------------------------------------------------------------------------------------------

local function section(title: string, order: number, hint: string?)
	local h = Instance.new("Frame")
	h.BackgroundTransparency = 1
	h.LayoutOrder = order
	h.Size = UDim2.new(1, -8, 0, 28)
	h.Parent = scroll
	Cartoon.TitleText(h, title, 20, { TextColor3 = LEAF, Size = UDim2.new(0.5, 0, 1, 0) })
	if hint then
		Cartoon.BodyText(h, hint, 12, { TextColor3 = Color3.fromRGB(225, 205, 185), TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.35, 0), Size = UDim2.new(0.65, 0, 1, 0) })
	end
end

local function petCard(id: string, pet, isOut: boolean, order: number)
	local egg = EGG[pet.Species]
	if not egg then
		return
	end
	local stage, stageIndex = stageOf(pet.Level)
	local nextStage = Nursery.Stages[stageIndex + 1]
	local rarityColor = Items.RarityColors[egg.Rarity] or Theme.TextDim

	-- v141: a glossy clay card (green-tinted while it follows you)
	local card = Cartoon.Card(scroll, if isOut then CLAY:Lerp(Cartoon.GREEN, 0.3) else CLAY, {
		Name = "Pet_" .. id,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 176),
		SliceScale = 0.32,
	})

	-- 3D preview at the size it is now (shown against the adult size, so it visibly grows)
	local art = Instance.new("Frame")
	art.Position = UDim2.fromOffset(10, 10)
	art.Size = UDim2.fromOffset(156, 156)
	art.BackgroundColor3 = rarityColor:Lerp(Color3.new(0, 0, 0), 0.45)
	art.ClipsDescendants = true
	art.Parent = card
	UIKit.Corner(art, 12)
	UIKit.Stroke(art, UIKit.INK, 2.5, 0)
	local artGrad = Instance.new("UIGradient")
	artGrad.Rotation = 90
	artGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 110, 105))
	artGrad.Parent = art
	local ok, model = pcall(DinoBuilder.Build, pet.Species, egg.Size * stage.Size)
	ShopKit.Preview(art, if ok then model else nil, 1 / stage.Size * 0.75)
	if isOut then
		local tag = Cartoon.Card(art, Cartoon.GREEN, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(114, 21), SliceScale = 0.14, ZIndex = 3 })
		Cartoon.Text(tag, "FOLLOWING YOU", 11, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	end

	-- info column
	local info = Instance.new("Frame")
	info.BackgroundTransparency = 1
	info.Position = UDim2.fromOffset(176, 8)
	info.Size = UDim2.new(1, -176 - 150, 1, -16)
	info.Parent = card
	vlist(info, 5)
	local title = label(info, `{string.upper(egg.Name)}   LV {pet.Level}`, 22, rarityColor:Lerp(Color3.new(1, 1, 1), 0.35), { FontFace = Theme.Title, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, LayoutOrder = 1 })
	title.Size = UDim2.new(1, 0, 0, 24)

	-- growth stepper: the four stages, the one it's in now lit up
	local stepper = Instance.new("Frame")
	stepper.BackgroundTransparency = 1
	stepper.LayoutOrder = 2
	stepper.Size = UDim2.new(1, 0, 0, 34)
	stepper.Parent = info
	local sl = Instance.new("UIListLayout")
	sl.FillDirection = Enum.FillDirection.Horizontal
	sl.Padding = UDim.new(0, 4)
	sl.Parent = stepper
	for i, s in Nursery.Stages do
		local reached = i <= stageIndex
		local pill = Cartoon.Card(stepper, if i == stageIndex then Color3.fromRGB(255, 186, 50) elseif reached then Color3.fromRGB(70, 150, 60) else Color3.fromRGB(78, 62, 54), {
			Size = UDim2.new(1 / #Nursery.Stages, -3, 1, 0),
			SliceScale = 0.16,
		})
		local current = i == stageIndex
		Cartoon.Text(pill, string.upper(s.Name), 11, { TextColor3 = if reached then Color3.new(1, 1, 1) else Color3.fromRGB(200, 185, 170), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 0, 14) })
		Cartoon.BodyText(pill, `Lv {s.Level}`, 10, { TextColor3 = if current then Color3.fromRGB(70, 42, 12) else Color3.fromRGB(225, 210, 190), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 17), Size = UDim2.new(1, 0, 0, 13) })
	end

	-- XP bar
	local maxed = pet.Level >= Nursery.MaxLevel
	local need = Nursery.XPForLevel(pet.Level)
	local xpRow = Instance.new("Frame")
	xpRow.BackgroundTransparency = 1
	xpRow.LayoutOrder = 3
	xpRow.Size = UDim2.new(1, 0, 0, 18)
	xpRow.Parent = info
	local back = bar(xpRow, if maxed then 1 else pet.XP / need, Color3.fromRGB(90, 190, 255), 18)
	Cartoon.Text(back, if maxed then "MAX LEVEL" else `XP {math.floor(pet.XP)} / {need}  to Lv {pet.Level + 1}`, 11, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 3 })

	-- what's next + stats
	local nextText = if nextStage
		then `NEXT: grows into a {string.upper(nextStage.Name)} at Lv {nextStage.Level} ({nextStage.Level - pet.Level} to go)`
		elseif maxed then "FULLY GROWN ALPHA. Legendary!"
		else `ALPHA! Keep going to Lv {Nursery.MaxLevel} for the strongest bite.`
	label(info, nextText, 12, Color3.fromRGB(255, 215, 120), { FontFace = Theme.Mono, TextWrapped = true, LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 30) })
	label(info, `Bite {string.format("%.0f", Nursery.BiteAtLevel(egg.Bite, pet.Level))} damage  ·  Can't be hurt  ·  {string.upper(stage.Name)} size`, 11, Theme.TextDim, { FontFace = Theme.MonoRegular, LayoutOrder = 5 })

	-- buttons
	local col = Instance.new("Frame")
	col.BackgroundTransparency = 1
	col.AnchorPoint = Vector2.new(1, 0)
	col.Position = UDim2.new(1, -10, 0, 14)
	col.Size = UDim2.new(0, 130, 1, -28)
	col.Parent = card
	vlist(col, 8)
	button(col, if isOut then "SEND TO REST" else "BRING ALONG", if isOut then Cartoon.BLUE else Cartoon.GREEN, true, function()
		invoke("Toggle", id)
	end)
	local fedAt = pet.LastFed + Nursery.XP.FeedHours * 3600
	local feedXP = Nursery.XP.Feed + Nursery.XP.FeedPerLevel * pet.Level
	local hungry = now() >= fedAt
	local feed, feedText = button(col, if hungry then `FEED  +{feedXP} XP` else "FULL", Color3.fromRGB(255, 170, 40), hungry and not maxed, function()
		invoke("Feed", id)
	end)
	if not hungry then
		table.insert(timers, function()
			local left = fedAt - now()
			feedText.Text = if left > 0 then `HUNGRY IN {duration(left)}` else "FEED (reopen)"
		end)
	end
	if hungry and not maxed then
		Cartoon.Shine(feed, 2.5, 10) -- v141: a shine sweep (only while on screen) instead of an endless pulse
	end
	label(col, "XP from: fights, kills, time out together, feeding.", 10, Theme.TextDim, { FontFace = Theme.MonoRegular, TextWrapped = true, Size = UDim2.new(1, 0, 0, 40) })
end

local function nestCard(parent: Instance, index: number, nest, order: number)
	local card = Cartoon.Card(parent, CLAY, { Name = "Nest" .. index, LayoutOrder = order, Size = UDim2.new(0.5, -6, 1, 0), SliceScale = 0.3 })
	local art = Instance.new("Frame")
	art.BackgroundColor3 = Color3.fromRGB(150, 112, 58) -- straw
	art.Position = UDim2.fromOffset(10, 10)
	art.Size = UDim2.fromOffset(84, 84)
	art.Parent = card
	UIKit.Corner(art, 42)
	UIKit.Stroke(art, UIKit.INK, 2.5, 0)
	local straw = Instance.new("UIGradient")
	straw.Rotation = 90
	straw.Color = ColorSequence.new(Color3.fromRGB(255, 235, 190), Color3.fromRGB(140, 110, 80))
	straw.Parent = art
	local info = Instance.new("Frame")
	info.BackgroundTransparency = 1
	info.Position = UDim2.fromOffset(102, 8)
	info.Size = UDim2.new(1, -110, 1, -16)
	info.Parent = card
	vlist(info, 4)
	local egg = nest.Species and EGG[nest.Species]
	if not egg then
		card.ImageColor3 = Color3.fromRGB(78, 64, 57)
		label(info, `NEST {index}: EMPTY`, 15, Color3.fromRGB(215, 200, 185), { FontFace = Theme.Display, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, LayoutOrder = 1 })
		label(info, "Buy an egg below and it goes straight in here.", 11, Theme.TextDim, { FontFace = Theme.MonoRegular, TextWrapped = true, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 2 })
		return
	end
	local icon = eggIcon(art, egg.Color, 62)
	local total = egg.HatchMinutes * 60
	local hatchAt = nest.HatchAt or 0
	local ready = now() >= hatchAt
	if ready then
		card.ImageColor3 = Color3.fromRGB(170, 120, 40)
		Cartoon.Shine(card, 3, 12)
	end
	label(info, `{string.upper(egg.Name)} EGG`, 15, egg.Color:Lerp(Color3.new(1, 1, 1), 0.35), { FontFace = Theme.Display, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, LayoutOrder = 1 })
	local status = label(info, "", 12, Theme.Text, { FontFace = Theme.Mono, LayoutOrder = 2 })
	local barRow = Instance.new("Frame")
	barRow.BackgroundTransparency = 1
	barRow.LayoutOrder = 3
	barRow.Size = UDim2.new(1, 0, 0, 12)
	barRow.Parent = info
	local _, fill = bar(barRow, 0, Theme.Accent, 12)
	local hatchBtn = button(info, "HATCH!", Cartoon.GOLD, true, function()
		invoke("Hatch", index)
	end)
	hatchBtn.LayoutOrder = 4
	local function tick()
		local left = hatchAt - now()
		local isReady = left <= 0
		fill.Size = UDim2.fromScale(math.clamp(1 - left / total, 0, 1), 1)
		status.Text = if isReady then "READY TO HATCH!" else `Hatches in {duration(left)}`
		status.TextColor3 = if isReady then Color3.fromRGB(255, 220, 120) else Theme.Text
		hatchBtn.Visible = isReady
		-- the egg wobbles more the closer it is
		local k = math.clamp(1 - left / total, 0, 1)
		if isReady or k > 0.5 then
			icon.Rotation = (if isReady then 12 else 5) * math.sin(os.clock() * 9)
		end
	end
	tick()
	table.insert(timers, tick)
	if not ready then
		label(info, "(keeps warming up offline)", 10, Theme.TextDim, { FontFace = Theme.MonoRegular, LayoutOrder = 5 })
	end
end

local function render()
	if not scroll then
		return
	end
	table.clear(timers)
	for _, c in scroll:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local n = ClientData.Get("Nursery") or { Nests = {}, Pets = {}, Out = {} }
	renderPath(n)
	local out = n.Out or {}
	slotsLabel.Text = if slots() < Nursery.PetSlotsWithPass
		then `Following you: {#out}/{slots()}   (Pet Companion Plus: 2 at once)`
		else `Following you: {#out}/{slots()}   (Pet Companion Plus active)`

	-- your dinos (following first, then by level)
	section("YOUR DINOS", 10, "They can't get hurt, and they grow every level")
	local ids = {}
	for id in n.Pets or {} do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		local ao, bo = table.find(out, a) ~= nil, table.find(out, b) ~= nil
		if ao ~= bo then
			return ao
		end
		return n.Pets[a].Level > n.Pets[b].Level
	end)
	for i, id in ids do
		petCard(id, n.Pets[id], table.find(out, id) ~= nil, 10 + i)
	end
	if #ids == 0 then
		local empty = Cartoon.Card(scroll, CLAY, { Name = "Empty", LayoutOrder = 11, Size = UDim2.new(1, -8, 0, 66), SliceScale = 0.3 })
		Cartoon.Icon(empty, "Egg", 46, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0) })
		Cartoon.Text(empty, "No dinos yet! Get an egg below, let it hatch, and it'll fight by your side.", 15, { TextWrapped = true, Position = UDim2.fromOffset(72, 0), Size = UDim2.new(1, -86, 1, 0) })
	end

	-- nests
	section("NESTS", 100, "Eggs hatch in real time, even when you're offline")
	local nests = Instance.new("Frame")
	nests.BackgroundTransparency = 1
	nests.LayoutOrder = 101
	nests.Size = UDim2.new(1, -8, 0, 112)
	nests.Parent = scroll
	local nl = Instance.new("UIListLayout")
	nl.FillDirection = Enum.FillDirection.Horizontal
	nl.Padding = UDim.new(0, 10)
	nl.SortOrder = Enum.SortOrder.LayoutOrder
	nl.Parent = nests
	for i = 1, Nursery.Nests do
		nestCard(nests, i, (n.Nests or {})[i] or {}, i)
	end

	-- egg shop
	section("EGG SHOP", 200, "Rarer eggs grow into bigger, tougher dinos")
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.LayoutOrder = 201
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.Size = UDim2.new(1, -8, 0, 0)
	grid.Parent = scroll
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(176, 230)
	gl.CellPadding = UDim2.fromOffset(10, 10)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	for i, egg in Nursery.Eggs do
		local ok, model = pcall(DinoBuilder.Build, egg.Species, egg.Size)
		local price = `{fmt(egg.Credits)} CR` .. (if egg.Shards > 0 then ` + {egg.Shards} FS` else "")
		ShopKit.Card(grid, {
			Id = egg.Species,
			Title = `{string.upper(egg.Name)} EGG`,
			Subtitle = `Hatches in {hatchTime(egg.HatchMinutes)} · Adult bite {egg.Bite}`,
			Rarity = egg.Rarity,
			Model = if ok then model else nil,
			LayoutOrder = i,
			ButtonText = price,
			OnClick = function()
				invoke("BuyEgg", egg.Species)
			end,
		})
	end

	-- how it works
	section("HOW YOUR DINO GROWS", 300)
	local lines = {
		`HATCHLING (Lv 1) -> JUVENILE (Lv {Nursery.Stages[2].Level}) -> ADULT (Lv {Nursery.Stages[3].Level}) -> ALPHA (Lv {Nursery.Stages[4].Level}).  Max level {Nursery.MaxLevel}.`,
		"Every level it bites harder. Every stage it gets BIGGER.",
		`XP: bites it lands, +{Nursery.XP.PerKill} for every dino you take down, +{Nursery.XP.PerHalfMinute} every 30s out with you.`,
		`FEED it once every {Nursery.XP.FeedHours} hours for a big boost (+{Nursery.XP.Feed} XP and more as it grows).`,
	}
	for i, t in lines do
		label(scroll, t, 12, if i == 1 then Color3.fromRGB(255, 215, 120) else Theme.Text, { FontFace = Theme.MonoRegular, TextWrapped = true, LayoutOrder = 300 + i, Size = UDim2.new(1, -8, 0, 32) })
	end
end

function NurseryApp.Build(container: Frame)
	root = container
	Cartoon.TitleText(container, "DINO NURSERY", 24, { TextColor3 = LEAF, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.4, 0, 0, 28) })
	slotsLabel = Cartoon.Text(container, "", 13, { TextColor3 = Color3.fromRGB(235, 220, 200), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 12), Size = UDim2.new(0.6, 0, 0, 18) })
	pathBar = Instance.new("Frame")
	pathBar.BackgroundTransparency = 1
	pathBar.Position = UDim2.fromOffset(12, 38)
	pathBar.Size = UDim2.new(1, -24, 0, 56)
	pathBar.Parent = container
	scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Position = UDim2.fromOffset(12, 102)
	scroll.Size = UDim2.new(1, -20, 1, -110)
	scroll.Parent = container
	vlist(scroll, 8)
	render()
	ClientData.Changed:Connect(function(key)
		if key == "Nursery" then
			render()
		end
	end)
	player:GetAttributeChangedSignal("ExtraPetSlot"):Connect(render)
	task.spawn(function()
		while root.Parent do
			if root.Visible then
				for _, fn in timers do
					pcall(fn)
				end
			end
			task.wait(if #timers > 0 then 0.1 else 1)
		end
	end)
end

return {
	Id = "Nursery",
	Title = "Nursery",
	Order = 8.5,
	Build = NurseryApp.Build,
}
