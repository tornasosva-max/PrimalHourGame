-- FishingShopUI (v107): the Fishing Hut counter. Opened by the "FishingShop" prompt at the hut
-- by the Shipwreck Bay camp or the lava dock in the Magma Fields.
--   SELL FISH  every fish in your bucket, its price, SELL / SELL ALL
--   RODS       buy the Reed Rod, craft better rods from fishing materials, equip any rod you own,
--              with each rod's luck and its chance of a rare / legendary / mythic gun
--   FISH BOOK  every fish in the valley; the ones you haven't caught yet are dark shadows. v159: your
--              biggest of each (kg), a gold star for a GOLDEN one, and the next species bonus
--   ORDERS     v159 daily orders (OrdersKit)
-- v161: picture cards (ShopRow) with plain words; FIND shows you where to get what's missing.
-- Server side: FishingService (Fishing remote, Buy / Craft / Equip / Sell need you at the hut).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Fishing = require(Shared.Config.Fishing)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local State = require(Controllers.State)
local Cartoon = require(UI.Cartoon)
local ShopKit = require(UI.ShopKit)
local UIKit = require(UI.UIKit)
local OrdersKit = require(UI.OrdersKit)
local PicKit = require(UI.PicKit)
local ShopRow = require(UI.ShopRow)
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
local GREY = Color3.fromRGB(110, 110, 105)

local gui: ScreenGui
local panel: Frame
local body: ScrollingFrame
local creditsText: TextLabel
local selectTab: (string) -> ()
local tab = "FishSell"
local openAt: Instance? = nil
local close: () -> ()

local function fishingData()
	return ClientData.Get("Fishing") or {}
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

	ShopRow.Card(body, {
		Order = 0, Id = "SellAll", Color = Color3.fromRGB(185, 130, 35), Glow = Color3.fromRGB(255, 200, 70), Pic = "Fishing",
		Name = if count > 0 then `YOU HAVE {count} FISH!` else "NO FISH YET",
		Line = if count > 0 then nil else "Go to the water and press the fishing button!",
		Pay = if count > 0 then { Credits = total } else nil,
		Button = if count > 0 then { Text = "SELL ALL!", Icon = "CoinStack", Color = PicKit.GO, Shine = true, OnTap = function()
			if call("Sell", "All").Ok then
				PicKit.Yay({ Title = "SOLD!", Sub = `+{PicKit.Num(total)} coins`, Pic = "Credits", Color = Cartoon.GOLD })
			end
		end } else nil,
	})

	local order = 1
	for _, id in Fishing.FishOrder do
		local n = bag[id] or 0
		if n <= 0 then
			continue
		end
		local def = Fishing.Fish[id]
		local color = RARITY_COLOR[def.Rarity] or WOOD
		ShopRow.Card(body, {
			Order = order, Id = id, Color = WOOD:Lerp(color, 0.25), Glow = color, Pic = id, Count = "x" .. n,
			Name = string.upper(def.Name), Facts = { { "Credits", `{PicKit.Num(def.Price)} EACH` } },
			Button = { Text = `SELL +{PicKit.Num(def.Price * n)}`, Icon = "Coin", Color = Color3.fromRGB(230, 170, 40), OnTap = function()
				call("Sell", id)
			end },
		})
		order += 1
	end
end

-- RODS ------------------------------------------------------------------------------------------------

local function drawRods()
	local f = fishingData()
	local owned = f.Rods or {}
	ShopRow.Tip(body, 0, "Sparkle", "A better rod catches better fish!", SEA)
	for i, id in Fishing.RodOrder do
		local rod = Fishing.Rods[id]
		local color = RARITY_COLOR[rod.Rarity] or WOOD
		local facts = {}
		if rod.Luck > 1 then
			table.insert(facts, { "Sparkle", `+{math.floor((rod.Luck - 1) * 100 + 0.5)}% LUCK` })
		end
		if rod.Bite < 1 then
			table.insert(facts, { "Lightning", "FASTER" })
		end
		if rod.Heatproof then
			table.insert(facts, { "Fire", "LAVA OK!", Color3.fromRGB(255, 160, 110) })
		end
		if #facts == 0 then
			table.insert(facts, { "Check", "GREAT FIRST ROD" })
		end
		-- the chance of any fishing-only gun with this rod
		local odds = Fishing.Odds(rod.Luck)
		local gun = (odds.GunRare or 0) + (odds.GunLegendary or 0) + (odds.GunMythic or 0)
		local mine = owned[id]
		local button
		if f.Rod == id then
			button = { Text = "USING IT!", Icon = "Check", Color = PicKit.GO }
		elseif mine then
			button = { Text = "USE IT", Icon = "Fishing", Pic = id, Color = PicKit.MINE, OnTap = function()
				call("Equip", id)
			end }
		else
			button = { Text = if rod.Buy then "BUY IT!" else "MAKE IT!", Icon = if rod.Buy then "Coin" else "Crafting", Color = PicKit.GO, Shine = true, OnTap = function()
				if call(if rod.Buy then "Buy" else "Craft", id).Ok then
					PicKit.Yay({ Title = string.upper(rod.Name) .. "!", Sub = "Go try it out!", Pic = id, Color = color })
				end
			end }
		end
		ShopRow.Card(body, {
			Order = i, Id = id, Color = WOOD:Lerp(color, 0.25), Glow = color, Pic = id, Height = 142, Name = string.upper(rod.Name),
			Line = `{rod.Desc}` .. (if gun > 0 then ` Super lucky: 1 in {PicKit.Num(math.max(1, math.floor(1 / gun + 0.5)))} catches is a GUN!` else ""),
			Facts = facts,
			Cost = if mine then nil elseif rod.Buy then { Credits = rod.Buy } else rod.Cost,
			Level = if mine then nil else ShopKit.LockedUntil(id), -- v138 Explorer Level gates
			Button = button, Close = close,
		})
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
	-- v159: every new kind pays; the next big bonus
	local nextMs
	for _, ms in Fishing.BookMilestones do
		if kinds < ms.At then
			nextMs = ms
			break
		end
	end
	ShopRow.Card(body, {
		Order = 0, Color = Color3.fromRGB(45, 125, 85), Glow = Color3.fromRGB(110, 220, 150), Pic = "Journal", Height = 108,
		Name = `YOU FOUND {kinds} OF {all} FISH!`,
		Line = if nextMs then `Catch {nextMs.At - kinds} more new kind{if nextMs.At - kinds == 1 then "" else "s"} to get this:` else "You got them all! Now catch GOLDEN ones and giant ones!",
		Bar = { kinds, if nextMs then nextMs.At else all, PicKit.GO },
		Pay = if nextMs then { Credits = nextMs.Credits, Amber = nextMs.Amber } else nil,
	})
	local book = f.Book or {}

	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.LayoutOrder = 1
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.Size = UDim2.new(1, -16, 0, 0)
	grid.Parent = body
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(130, 148)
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
		local medal, icon = Cartoon.ItemMedal(tile, 80, if known then color else GREY, id)
		medal.AnchorPoint = Vector2.new(0.5, 0)
		medal.Position = UDim2.new(0.5, 0, 0, 8)
		if not known then
			icon.ImageColor3 = Color3.new(0, 0, 0)
			icon.ImageTransparency = 0.25
			txt(medal, "?", 38, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 5, TextColor3 = Color3.fromRGB(230, 222, 235) })
		end
		txt(tile, if known then def.Name else "???", 15, { TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 92), Size = UDim2.new(1, -12, 0, 20), ZIndex = 3, TextColor3 = if known then Cartoon.Lighten(color, 0.4) else Color3.fromRGB(200, 200, 200) })
		local page = book[id]
		local best = if type(page) == "table" and (page.Kg or 0) > 0 then `biggest: {Fishing.KgText(page.Kg)}` else `caught {n}`
		local reward = Fishing.BookReward[def.Rarity]
		small(tile, if known then best else `in {string.lower(def.Zone)}` .. (if reward then `, +{PicKit.Num(reward.Credits)} coins` else ""), 13,
			{ TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(4, 114), Size = UDim2.new(1, -8, 0, 22), ZIndex = 3 })
		if type(page) == "table" and page.Gold then
			Cartoon.Icon(tile, "Crown", 26, { Position = UDim2.fromOffset(6, 6), ZIndex = 5 }) -- (caught a GOLDEN one)
		end
	end
end

-- Panel -----------------------------------------------------------------------------------------------

local function drawOrders()
	OrdersKit.Draw(body, "Fish", "Fishing", close)
end

local DRAW = { FishSell = drawSell, FishRods = drawRods, FishLog = drawLog, FishOrders = drawOrders }

local function redraw()
	if not panel or not panel.Visible then
		return
	end
	local y = body.CanvasPosition.Y
	clear()
	DRAW[tab]()
	creditsText.Text = PicKit.Num(player:GetAttribute("Credits") or 0)
	task.defer(function()
		body.CanvasPosition = Vector2.new(0, y)
	end)
end

function close()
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
		local s = math.min(require(Controllers.Device).MenuScale(), (vp.X - 20) / 780, (vp.Y - 40) / 540)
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
	Cartoon.BodyText(panel, "Sell your fish and get better rods!", 14, { Position = UDim2.fromOffset(82, 42), Size = UDim2.new(1, -300, 0, 18), ZIndex = 3, TextWrapped = false, TextColor3 = Color3.fromRGB(215, 240, 250), TextStrokeColor3 = Cartoon.INK, TextStrokeTransparency = 0.5 })

	local coin = Instance.new("Frame")
	coin.BackgroundTransparency = 1
	coin.AnchorPoint = Vector2.new(1, 0)
	coin.Position = UDim2.new(1, -66, 0, 14)
	coin.Size = UDim2.fromOffset(150, 38)
	coin.ZIndex = 3
	coin.Parent = panel
	Cartoon.Card(coin, Color3.fromRGB(215, 160, 35), { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.26, ZIndex = 3 })
	Cartoon.Icon(coin, "Coin", 32, { Position = UDim2.fromOffset(4, 3), ZIndex = 4 })
	creditsText = txt(coin, "0", 20, { Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -46, 1, 0), ZIndex = 4 })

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
		{ "FishRods", "RODS", "Fishing" },
		{ "FishOrders", "ORDERS", "Gift" },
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
