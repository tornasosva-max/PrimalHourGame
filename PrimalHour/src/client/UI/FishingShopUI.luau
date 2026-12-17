-- FishingShopUI (v107): the Fishing Hut counter. Opened by the "FishingShop" prompt at the hut
-- by the Shipwreck Bay camp or the lava dock in the Magma Fields.
--   SELL FISH  every fish in your bucket, its price, SELL / SELL ALL
--   RODS       buy the Reed Rod, craft better rods from fishing materials, equip any rod you own,
--              with each rod's luck and its chance of a rare / legendary / mythic gun
--   FISH BOOK  every fish in the valley; the ones you haven't caught yet are dark shadows. v159: your
--              biggest of each (kg), a gold star for a GOLDEN one, and the next species bonus
--   ORDERS     v159 daily orders (OrdersKit)
-- Server side: FishingService (Fishing remote, Buy / Craft / Equip / Sell need you at the hut).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Fishing = require(Shared.Config.Fishing)
local Loot = require(Shared.Config.Loot)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local State = require(Controllers.State)
local Cartoon = require(UI.Cartoon)
local ShopKit = require(UI.ShopKit)
local UIKit = require(UI.UIKit)
local OrdersKit = require(UI.OrdersKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local FishingShopUI = {}

local RARITY_COLOR = {
	Junk = Color3.fromRGB(150, 140, 130),
	Common = Color3.fromRGB(190, 200, 210),
	Uncommon = Color3.fromRGB(100, 205, 100),
	Rare = Color3.fromRGB(70, 150, 245),
	Epic = Color3.fromRGB(180, 100, 245),
	Legendary = Color3.fromRGB(250, 190, 40),
	Mythic = Color3.fromRGB(245, 70, 90),
	Rebirth = Color3.fromRGB(70, 235, 255),
}
local WOOD = Color3.fromRGB(120, 78, 44)
local SEA = Color3.fromRGB(30, 110, 160)
local GREEN = Color3.fromRGB(70, 175, 75)
local GREY = Color3.fromRGB(110, 110, 105)

local gui: ScreenGui
local panel: Frame
local body: ScrollingFrame
local creditsText: TextLabel
local selectTab: (string) -> ()
local tab = "FishSell"
local openAt: Instance? = nil
local busy = false

local function fishingData()
	return ClientData.Get("Fishing") or {}
end

local function pct(x: number): string
	local p = x * 100
	if p >= 1 then
		return string.format("%.1f%%", p)
	elseif p >= 0.1 then
		return string.format("%.2f%%", p)
	end
	return string.format("%.3f%%", p)
end

local function txt(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = Cartoon.Text(parent, text, size, props)
	l.TextXAlignment = (props and props.TextXAlignment) or Enum.TextXAlignment.Left
	return l
end

local function small(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = UIKit.Label({ Text = text, TextSize = size, TextColor3 = Color3.fromRGB(235, 228, 210), TextWrapped = true, Parent = parent })
	for k, v in props or {} do
		(l :: any)[k] = v
	end
	return l
end

local function clear()
	for _, c in body:GetChildren() do
		if not c:IsA("UIListLayout") and not c:IsA("UIGridLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
	for _, c in body:GetChildren() do
		if c:IsA("UIGridLayout") then
			c:Destroy()
		end
	end
	local layout = body:FindFirstChildOfClass("UIListLayout")
	if not layout then
		layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.Parent = body
	end
end

-- One wooden row: medal on the left, text in the middle, a button on the right.
local function row(order: number, height: number, color: Color3): Frame
	local r = Instance.new("Frame")
	r.BackgroundTransparency = 1
	r.LayoutOrder = order
	r.Size = UDim2.new(1, -16, 0, height)
	r.Parent = body
	-- v141: glossy cards
	Cartoon.Card(r, color, { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.3 })
	return r
end

local function actionButton(parent: Instance, text: string, color: Color3, enabled: boolean, onClick: (() -> ())?)
	-- (EQUIPPED / OWNED / MAX are good news, so they stay green even though there's nothing to press)
	local status = text == "EQUIPPED" or text == "OWNED" or text == "MAX"
	local b = Cartoon.GlossButton({
		Parent = parent,
		Name = "Action",
		Text = text,
		Color = if enabled or status then color else GREY,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(150, 42),
		TextSize = 15,
		ZIndex = 4,
	})
	if enabled and onClick then
		b.Activated:Connect(function()
			if busy then
				return
			end
			busy = true
			onClick()
			busy = false
		end)
	end
	return b
end

local function call(action: string, id: string?)
	return ShopKit.Invoke("Fishing", action, id)
end

-- SELL FISH -------------------------------------------------------------------------------------------

local function drawSell()
	local f = fishingData()
	local bag = f.Fish or {}
	local total, count = 0, 0
	for _, id in Fishing.FishOrder do
		local n = bag[id] or 0
		if n > 0 then
			total += Fishing.Fish[id].Price * n
			count += n
		end
	end

	local top = row(0, 64, Color3.fromRGB(200, 150, 40))
	Cartoon.ItemMedal(top, 52, Color3.fromRGB(235, 185, 50), "Fishing").Position = UDim2.fromOffset(8, 6)
	txt(top, if count > 0 then `{count} FISH IN YOUR BUCKET` else "YOUR BUCKET IS EMPTY", 18, { Position = UDim2.fromOffset(70, 8), Size = UDim2.new(1, -240, 0, 24), ZIndex = 3 })
	small(top, if count > 0 then `Worth {total} Credits in total.` else "Go catch some fish! Face the water and press B.", 13, { Position = UDim2.fromOffset(70, 34), Size = UDim2.new(1, -240, 0, 20), ZIndex = 3 })
	actionButton(top, if count > 0 then `SELL ALL  +{total}` else "SELL ALL", GREEN, count > 0, function()
		call("Sell", "All")
	end)

	local order = 1
	for _, id in Fishing.FishOrder do
		local n = bag[id] or 0
		if n <= 0 then
			continue
		end
		local def = Fishing.Fish[id]
		local color = RARITY_COLOR[def.Rarity] or WOOD
		local r = row(order, 60, WOOD:Lerp(color, 0.25))
		order += 1
		local medal = Cartoon.ItemMedal(r, 50, color, id)
		medal.Position = UDim2.fromOffset(8, 5)
		txt(r, `{def.Name}  x{n}`, 17, { Position = UDim2.fromOffset(68, 6), Size = UDim2.new(1, -240, 0, 22), ZIndex = 3, TextColor3 = Cartoon.Lighten(color, 0.4) })
		small(r, `{def.Rarity} · {def.Zone} · {def.Price} CR each`, 12, { Position = UDim2.fromOffset(68, 32), Size = UDim2.new(1, -240, 0, 18), ZIndex = 3 })
		actionButton(r, `SELL  +{def.Price * n}`, Color3.fromRGB(230, 170, 40), true, function()
			call("Sell", id)
		end)
	end
end

-- RODS ------------------------------------------------------------------------------------------------

local function drawRods()
	local f = fishingData()
	local owned = f.Rods or {}
	local mats = ClientData.Get("Materials") or {}
	local credits = player:GetAttribute("Credits") or 0

	local info = row(0, 46, SEA)
	small(info, "Better rods catch rarer fish, more materials and (very rarely) fishing-only guns. Lava needs a HEATPROOF rod.", 13,
		{ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center })

	for i, id in Fishing.RodOrder do
		local rod = Fishing.Rods[id]
		local color = RARITY_COLOR[rod.Rarity] or WOOD
		local r = row(i, 128, WOOD:Lerp(color, 0.22))
		local medal = Cartoon.ItemMedal(r, 70, color, id)
		medal.Position = UDim2.fromOffset(8, 8)
		txt(r, rod.Name, 19, { Position = UDim2.fromOffset(88, 6), Size = UDim2.new(1, -260, 0, 24), ZIndex = 3, TextColor3 = Cartoon.Lighten(color, 0.4) })
		small(r, rod.Desc, 12, { Position = UDim2.fromOffset(88, 30), Size = UDim2.new(1, -260, 0, 16), ZIndex = 3, TextColor3 = Color3.fromRGB(215, 205, 185) })

		local perks = { `{rod.Rarity}`, string.format("Luck x%.2g", rod.Luck) }
		if rod.Bite < 1 then
			table.insert(perks, `Bites {math.floor((1 - rod.Bite) * 100 + 0.5)}% faster`)
		end
		if rod.Reel > 1 then
			table.insert(perks, `Reel +{math.floor((rod.Reel - 1) * 100 + 0.5)}%`)
		end
		if rod.Heatproof then
			table.insert(perks, "HEATPROOF (lava!)")
		end
		small(r, table.concat(perks, "  ·  "), 12, { Position = UDim2.fromOffset(88, 48), Size = UDim2.new(1, -260, 0, 16), ZIndex = 3, TextColor3 = Color3.fromRGB(255, 225, 140) })

		local odds = Fishing.Odds(rod.Luck)
		small(r, `Guns: Rare {pct(odds.GunRare or 0)} · Legendary {pct(odds.GunLegendary or 0)} · Mythic {pct(odds.GunMythic or 0)}   Boss loot {pct(odds.BossMaterial or 0)}`, 11,
			{ Position = UDim2.fromOffset(88, 66), Size = UDim2.new(1, -260, 0, 16), ZIndex = 3, TextColor3 = Color3.fromRGB(190, 225, 255) })

		-- cost line (have / need), only for rods you don't own yet
		local can = true
		if not owned[id] then
			local parts = {}
			if rod.Buy then
				can = credits >= rod.Buy
				table.insert(parts, `{rod.Buy} Credits`)
			else
				for _, mid in Loot.MaterialOrder do
					local need = rod.Cost[mid]
					if need then
						local have = mats[mid] or 0
						local m = Loot.Materials[mid]
						if have < need then
							can = false
						end
						table.insert(parts, `{m and m.Name or mid} {math.min(have, need)}/{need}`)
					end
				end
				for mid, need in rod.Cost do
					if mid ~= "Credits" and not table.find(Loot.MaterialOrder, mid) then
						local have = mats[mid] or 0
						if have < need then
							can = false
						end
						table.insert(parts, `{mid} {math.min(have, need)}/{need}`)
					end
				end
				if rod.Cost.Credits then
					if credits < rod.Cost.Credits then
						can = false
					end
					table.insert(parts, `{rod.Cost.Credits} CR`)
				end
			end
			small(r, (if rod.Buy then "Price: " else "Craft: ") .. table.concat(parts, "  "), 12,
				{ Position = UDim2.fromOffset(88, 84), Size = UDim2.new(1, -260, 0, 36), ZIndex = 3, TextColor3 = if can then Color3.fromRGB(170, 240, 160) else Color3.fromRGB(255, 170, 150) })
		end

		local lockedAt = if owned[id] then nil else ShopKit.LockedUntil(id) -- v138 Explorer Level gates
		if lockedAt then
			ShopKit.LockVeil(medal, lockedAt, 4)
		end
		if f.Rod == id then
			actionButton(r, "EQUIPPED", GREEN, false)
		elseif owned[id] then
			actionButton(r, "EQUIP", SEA, true, function()
				call("Equip", id)
			end)
		elseif lockedAt then
			actionButton(r, `LEVEL {lockedAt}`, GREY, false)
		elseif rod.Buy then
			actionButton(r, `BUY  {rod.Buy} CR`, Color3.fromRGB(230, 170, 40), can, function()
				call("Buy", id)
			end)
		else
			actionButton(r, "CRAFT", Color3.fromRGB(150, 90, 220), can, function()
				call("Craft", id)
			end)
		end
	end
end

-- FISH LOG --------------------------------------------------------------------------------------------

local function drawLog()
	local f = fishingData()
	local caught = f.Caught or {}
	local kinds, all = 0, 0
	for _, id in Fishing.FishOrder do
		all += 1
		if (caught[id] or 0) > 0 then
			kinds += 1
		end
	end
	local top = row(0, 62, Color3.fromRGB(50, 140, 95))
	txt(top, `FISH BOOK  {kinds} / {all}`, 18, { Position = UDim2.fromOffset(14, 4), Size = UDim2.new(0.5, 0, 0, 26), ZIndex = 3 })
	small(top, `{f.Total or 0} catches in total`, 13, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 4), Size = UDim2.new(0.5, -14, 0, 26), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Right })
	-- v159: every new kind pays; the next big bonus
	local nextMs
	for _, ms in Fishing.BookMilestones do
		if kinds < ms.At then
			nextMs = ms
			break
		end
	end
	small(top, if nextMs then `Every new kind pays a reward! Catch {nextMs.At - kinds} more kinds for +{nextMs.Credits} CR and +{nextMs.Amber} Amber.`
		else "You caught every kind! Now go for GOLDEN ones and TROPHY sizes.", 13,
		{ Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 24), ZIndex = 3, TextColor3 = Color3.fromRGB(255, 235, 160) })
	local book = f.Book or {}

	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.LayoutOrder = 1
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.Size = UDim2.new(1, -16, 0, 0)
	grid.Parent = body
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(122, 140)
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	for i, id in Fishing.FishOrder do
		local def = Fishing.Fish[id]
		local n = caught[id] or 0
		local known = n > 0
		local color = RARITY_COLOR[def.Rarity] or WOOD
		local tile = Instance.new("Frame")
		tile.BackgroundTransparency = 1
		tile.LayoutOrder = i
		tile.Parent = grid
		Cartoon.Card(tile, if known then WOOD:Lerp(color, 0.3) else Color3.fromRGB(70, 66, 62), { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.32 })
		local medal, icon = Cartoon.ItemMedal(tile, 72, if known then color else GREY, id)
		medal.AnchorPoint = Vector2.new(0.5, 0)
		medal.Position = UDim2.new(0.5, 0, 0, 8)
		if not known then
			icon.ImageColor3 = Color3.new(0, 0, 0)
			icon.ImageTransparency = 0.25
		end
		txt(tile, if known then def.Name else "???", 13, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(4, 84), Size = UDim2.new(1, -8, 0, 18), ZIndex = 3, TextColor3 = if known then Cartoon.Lighten(color, 0.4) else Color3.fromRGB(200, 200, 200) })
		local page = book[id]
		local best = if type(page) == "table" and (page.Kg or 0) > 0 then `best {Fishing.KgText(page.Kg)}` else `caught {n}`
		local reward = Fishing.BookReward[def.Rarity]
		small(tile, if known then `{def.Rarity} · {best}` else `{def.Rarity} · {def.Zone}` .. (if reward then ` · +{reward.Credits} CR` else ""), 11,
			{ TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(4, 104), Size = UDim2.new(1, -8, 0, 28), ZIndex = 3 })
		if type(page) == "table" and page.Gold then
			Cartoon.Icon(tile, "Crown", 26, { Position = UDim2.fromOffset(6, 6), ZIndex = 5 }) -- (caught a GOLDEN one)
		end
	end
end

-- Panel -----------------------------------------------------------------------------------------------

local function drawOrders()
	OrdersKit.Draw("Fish", "Fishing", { Row = row, Button = actionButton })
end

local DRAW = { FishSell = drawSell, FishRods = drawRods, FishLog = drawLog, FishOrders = drawOrders }

local function redraw()
	if not panel or not panel.Visible then
		return
	end
	local y = body.CanvasPosition.Y
	clear()
	DRAW[tab]()
	creditsText.Text = `{player:GetAttribute("Credits") or 0} CR`
	task.defer(function()
		body.CanvasPosition = Vector2.new(0, y)
	end)
end

local function close()
	if panel and panel.Visible then
		panel.Visible = false
		openAt = nil
		State.SetMouseFree("FishingShop", false)
	end
end

function FishingShopUI.Open(hut: Instance?)
	openAt = hut
	panel.Visible = true
	State.SetMouseFree("FishingShop", true)
	local scale = panel:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = 0.85
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = scale:GetAttribute("Fit") or 1 }):Play()
	selectTab(tab)
end

function FishingShopUI.Close()
	close()
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_FishingShop"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- children always draw over their parents
	gui.Parent = player:WaitForChild("PlayerGui")

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.BackgroundTransparency = 1
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.52)
	panel.Size = UDim2.fromOffset(780, 540)
	panel.Visible = false
	panel.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function fit()
		local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local s = math.min(1, (vp.X - 20) / 780, (vp.Y - 40) / 540)
		scale:SetAttribute("Fit", s)
		scale.Scale = s
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	Cartoon.Slab(panel, SEA, 0.6)
	local inner = Instance.new("Frame")
	inner.BackgroundColor3 = Color3.fromRGB(28, 40, 48)
	inner.BackgroundTransparency = 0.15
	inner.Position = UDim2.fromOffset(16, 112)
	inner.Size = UDim2.new(1, -32, 1, -128)
	inner.ZIndex = 2
	inner.Parent = panel
	UIKit.Corner(inner, 12)
	UIKit.Stroke(inner, Cartoon.INK, 2.5, 0)

	-- header: big fishing medal, title, credits, close
	local medal = Cartoon.ItemMedal(panel, 84, Color3.fromRGB(80, 180, 230), "Fishing")
	medal.Position = UDim2.fromOffset(-14, -22)
	medal.ZIndex = 6
	medal:FindFirstChild("Icon").ZIndex = 7
	Cartoon.TitleText(panel, "FISHING HUT", 32, { Position = UDim2.fromOffset(80, 8), Size = UDim2.new(1, -300, 0, 38), ZIndex = 3 })
	Cartoon.BodyText(panel, "Sell your catch, do daily orders, fill your Fish Book.", 14, { Position = UDim2.fromOffset(82, 42), Size = UDim2.new(1, -300, 0, 18), ZIndex = 3, TextWrapped = false, TextColor3 = Color3.fromRGB(215, 240, 250), TextStrokeColor3 = Cartoon.INK, TextStrokeTransparency = 0.5 })

	local coin = Instance.new("Frame")
	coin.BackgroundTransparency = 1
	coin.AnchorPoint = Vector2.new(1, 0)
	coin.Position = UDim2.new(1, -66, 0, 14)
	coin.Size = UDim2.fromOffset(150, 38)
	coin.ZIndex = 3
	coin.Parent = panel
	Cartoon.Card(coin, Color3.fromRGB(215, 160, 35), { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.26, ZIndex = 3 })
	Cartoon.Icon(coin, "Coin", 32, { Position = UDim2.fromOffset(4, 3), ZIndex = 4 })
	creditsText = txt(coin, "0 CR", 16, { Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -46, 1, 0), ZIndex = 4 })

	local x = Cartoon.Card(panel, Cartoon.RED, {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(46, 42),
		SliceScale = 0.3,
		ZIndex = 5,
	}, true) :: any
	Cartoon.Icon(x, "Close", 30, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 6 })
	Cartoon.Bouncy(x, 1.1)
	x.Activated:Connect(close)

	local _, sel = Cartoon.TabRow(panel, {
		{ "FishSell", "SELL FISH", "Coin" },
		{ "FishRods", "RODS", "Crafting" },
		{ "FishOrders", "ORDERS", "Amber" },
		{ "FishLog", "FISH BOOK", "Journal" },
	}, function(id)
		tab = id
		redraw()
	end, { Position = UDim2.fromOffset(84, 64), Size = UDim2.new(1, -100, 0, 44), Width = 158, Height = 38 })
	selectTab = sel

	body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(8, 8)
	body.Size = UDim2.new(1, -16, 1, -16)
	body.ScrollBarThickness = 7
	body.ScrollBarImageColor3 = Color3.fromRGB(120, 200, 240)
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ZIndex = 3
	body.Parent = inner
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.Parent = body

	Cartoon.Decorate(panel, {
		{ "Leaf", 0, 1, -10, 10, 46, 20 },
		{ "Fern", 1, 1, -20, 14, 56, 15 },
		{ "Ammonite", 1, 1, 12, -40, 38, 0 },
	}, 8)
	_ = Theme
end

function FishingShopUI.Init()
	build()

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "FishingShop" then
			if panel.Visible then
				close()
			else
				FishingShopUI.Open(prompt.Parent)
			end
		end
	end)

	ClientData.Changed:Connect(function(key)
		if key == "Fishing" or key == "Materials" then
			redraw()
		end
	end)
	player:GetAttributeChangedSignal("Credits"):Connect(redraw)

	-- walk away (or die) and the counter closes
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.3 or not panel.Visible then
			return
		end
		acc = 0
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or not Fishing.NearHut(root.Position) then
			close()
		end
	end)
end

return FishingShopUI
