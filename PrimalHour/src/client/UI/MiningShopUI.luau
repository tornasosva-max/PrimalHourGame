-- MiningShopUI (v113): the Pickaxe Stand at the mouth of the Deep Mines (the "PickaxeStand" prompt).
--   PICKAXES   buy the Iron Pickaxe, forge better ones from ore, equip any pick you own. Shows which
--              ores each pick can break and its crystal-weapon luck
--   FORGE      craft the crystal weapons (hard!), or hope for a lucky drop from a vein
--   KITS       turn ore into fence posts, flashbangs, syringes, adrenaline and turrets
--   SELL ORE   sell mining materials for Credits. v159: CRACK the geodes you found in the veins
--   ORDERS     v159 daily orders (OrdersKit)
-- v161: picture cards (ShopRow) with plain words; FIND shows you where to get what's missing.
-- Server side: MiningService (Mining remote: Buy / Craft / Equip / Forge / Kit / Sell need the stand).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Mining = require(Shared.Config.Mining)
local Loot = require(Shared.Config.Loot)
local Weapons = require(Shared.Config.Weapons)
local Consumables = require(Shared.Config.Consumables)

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

local player = Players.LocalPlayer

local MiningShopUI = {}

local RARITY_COLOR = {
	Common = Color3.fromRGB(190, 190, 185),
	Uncommon = Color3.fromRGB(100, 205, 100),
	Rare = Color3.fromRGB(70, 150, 245),
	Epic = Color3.fromRGB(180, 100, 245),
	Legendary = Color3.fromRGB(250, 190, 40),
	Mythic = Color3.fromRGB(255, 70, 170),
	Rebirth = Color3.fromRGB(70, 235, 255),
}
local ROCK = Color3.fromRGB(88, 78, 80)
local CAVE = Color3.fromRGB(96, 70, 120)

local gui: ScreenGui
local panel: Frame
local body: ScrollingFrame
local creditsText: TextLabel
local selectTab: (string) -> ()
local tab = "MinePicks"
local close: () -> ()

local PRICE = {}
for _, ore in Mining.Ores do
	PRICE[ore.Drop[1]] = ore.Price
end

local function miningData()
	return ClientData.Get("Mining") or {}
end

local function txt(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = Cartoon.Text(parent, text, size, props)
	l.TextXAlignment = (props and props.TextXAlignment) or Enum.TextXAlignment.Left
	return l
end

local function clear()
	for _, c in body:GetChildren() do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
	if not body:FindFirstChildOfClass("UIListLayout") then
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.Parent = body
	end
end

local function call(action: string, id: any)
	return ShopKit.Invoke("Mining", action, id)
end

-- PICKAXES ---------------------------------------------------------------------------------------------

local function drawPicks()
	local m = miningData()
	local owned = m.Pickaxes or {}
	local current = if m.Pickaxe and m.Pickaxe ~= "" then m.Pickaxe else "StonePick"
	ShopRow.Tip(body, 0, "Sparkle", "A better pickaxe breaks better ore!", CAVE)
	for i, id in Mining.PickaxeOrder do
		local pick = Mining.Pickaxes[id]
		local color = RARITY_COLOR[pick.Rarity] or ROCK
		local mine = owned[id] or id == "StonePick"
		local breaks = {}
		for _, oid in Mining.OreOrder do
			table.insert(breaks, { Mining.Ores[oid].Drop[1], Mining.Ores[oid].Power <= pick.Power })
		end
		local facts = {}
		if pick.Luck > 1 then
			table.insert(facts, { "Sparkle", `+{math.floor((pick.Luck - 1) * 100 + 0.5)}% LUCK` })
		end
		if pick.Zone > 0 then
			table.insert(facts, { "Target", "EASIER" })
		end
		if pick.Damage > 0 then
			table.insert(facts, { "Lightning", `+{pick.Damage} HIT` })
		end
		local button
		if current == id then
			button = { Text = "USING IT!", Icon = "Check", Color = PicKit.GO }
		elseif mine then
			button = { Text = "USE IT", Pic = id, Color = PicKit.MINE, OnTap = function()
				call("Equip", id)
			end }
		else
			button = { Text = if pick.Buy then "BUY IT!" else "MAKE IT!", Icon = if pick.Buy then "Coin" else "Crafting", Color = PicKit.GO, Shine = true, OnTap = function()
				if call(if pick.Buy then "Buy" else "Craft", id).Ok then
					PicKit.Yay({ Title = string.upper(pick.Name) .. "!", Sub = "Go try it out!", Pic = id, Color = color })
				end
			end }
		end
		ShopRow.Card(body, {
			Order = i, Id = id, Color = ROCK:Lerp(color, 0.25), Glow = color, Pic = id, Height = 142, Name = string.upper(pick.Name),
			Pics = { "BREAKS", breaks }, Facts = facts,
			Cost = if mine then nil elseif pick.Buy then { Credits = pick.Buy } else pick.Cost,
			Level = if mine then nil else ShopKit.LockedUntil(id), -- v138 Explorer Level gates
			Button = button, Close = close,
		})
	end
end

-- FORGE -------------------------------------------------------------------------------------------------

local function drawForge()
	local owned = ClientData.Get("Weapons") or {}
	ShopRow.Tip(body, 0, "Sparkle", "Crystal guns! Find one when you mine, or make it here.", Color3.fromRGB(110, 60, 150))
	local m = miningData()
	local pickId = if m.Pickaxe and m.Pickaxe ~= "" then m.Pickaxe else "StonePick"
	for i, wid in Mining.WeaponOrder do
		local w = Weapons.List[wid]
		if not w then
			continue
		end
		local color = RARITY_COLOR[w.Rarity] or PicKit.MINE
		-- best drop chance with your current pick
		local best, bestOre = 0, nil
		for _, oid in Mining.OreOrder do
			local c = Mining.WeaponChances(oid, pickId, player:GetAttribute("ExplorerLevel") or 1)[wid] or 0
			if c > best then
				best, bestOre = c, oid
			end
		end
		local mine = owned[wid] ~= nil
		ShopRow.Card(body, {
			Order = i, Id = wid, Color = ROCK:Lerp(color, 0.28), Glow = color, Pic = wid, Height = 142, Name = string.upper(w.Name),
			Line = if mine then "It's yours! Find it in your ARMORY."
				elseif bestOre then `Super lucky: 1 in {PicKit.Num(math.max(1, math.floor(1 / best + 0.5)))} {Mining.Ores[bestOre].Name}s drops it!`
				else "Make it here with the ore you mine!",
			Facts = { { "Target", `{w.Damage or (w.Stats and w.Stats.Damage) or "?"} DAMAGE` } },
			Cost = if mine then nil else Mining.WeaponRecipes[wid],
			Level = if mine then nil else ShopKit.LockedUntil(wid), -- v138 Explorer Level gates
			Button = if mine then { Text = "YOURS!", Icon = "Check", Color = PicKit.MINE } else { Text = "MAKE IT!", Icon = "Crafting", Color = PicKit.GO, Shine = true, OnTap = function()
				if call("Forge", wid).Ok then
					PicKit.Yay({ Title = string.upper(w.Name) .. "!", Sub = "Put it on your bar in your BAG!", Pic = wid, Color = color })
				end
			end },
			Close = close,
		})
	end
end

-- KITS ---------------------------------------------------------------------------------------------------

local function drawKits()
	local cons = ClientData.Get("Consumables") or {}
	ShopRow.Tip(body, 0, "Crafting", "Turn your ore into handy things!", Color3.fromRGB(150, 60, 70))
	for i, kit in Mining.Kits do
		local item = Consumables[kit.Id]
		if not item then
			continue
		end
		local color = RARITY_COLOR[item.Rarity or "Common"] or ROCK
		local have = cons[kit.Id] or 0
		local full = have >= (item.MaxStack or 99)
		local facts = PicKit.KitFacts(kit.Id)
		table.insert(facts, 1, { "Backpacks", `YOU HAVE {have}` })
		ShopRow.Card(body, {
			Order = i, Id = kit.Id, Color = ROCK:Lerp(color, 0.25), Glow = color, Pic = kit.Id, Count = "x" .. kit.Gives, Height = 142,
			Name = string.upper(item.Name), Line = if full then "Your bag is full of these!" else nil, Facts = facts,
			Cost = if full then nil else kit.Cost,
			Button = if full then { Text = "BAG FULL!", Icon = "Check", Color = PicKit.MINE } else { Text = `MAKE {kit.Gives}!`, Icon = "Crafting", Color = PicKit.GO, Shine = true, OnTap = function()
				if call("Kit", i).Ok then
					PicKit.Yay({ Title = `+{kit.Gives} {string.upper(item.Name)}`, Pic = kit.Id, Color = color, Time = 1.3 })
				end
			end },
			Close = close,
		})
	end
end

-- SELL ---------------------------------------------------------------------------------------------------

-- v159 GEODES: crack one and watch it pop open
local function crackReveal(prize, left: number)
	local card = Instance.new("Frame")
	card.BackgroundTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(360, 250)
	card.ZIndex = 20
	card.Parent = panel
	Cartoon.Card(card, Color3.fromRGB(120, 70, 170), { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.4, ZIndex = 20 })
	local medal, icon = Cartoon.ItemMedal(card, 120, Color3.fromRGB(165, 70, 240), "Amethyst")
	medal.AnchorPoint = Vector2.new(0.5, 0)
	medal.Position = UDim2.new(0.5, 0, 0, 16)
	medal.ZIndex = 21
	icon.ZIndex = 22
	local title = Cartoon.Text(card, "CRACKING...", 24, { FontFace = Cartoon.Title, Position = UDim2.fromOffset(10, 146), Size = UDim2.new(1, -20, 0, 32), ZIndex = 22, TextXAlignment = Enum.TextXAlignment.Center })
	local sub = Cartoon.Text(card, "", 16, { Position = UDim2.fromOffset(10, 182), Size = UDim2.new(1, -20, 0, 50), ZIndex = 22, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center })
	-- shake, then pop
	for k = 1, 8 do
		medal.Rotation = if k % 2 == 0 then 8 else -8
		task.wait(0.06)
	end
	medal.Rotation = 0
	local text, item, color = "", nil, Color3.fromRGB(255, 220, 90)
	if prize.Currency == "Credits" then
		text, item = `+{prize.Amount} COINS`, "Coin"
	elseif prize.Currency == "Amber" then
		text, item = (if prize.Kind == "Jackpot" then "JACKPOT! " else "") .. `+{prize.Amount} AMBER`, "Amber"
		color = Color3.fromRGB(255, 170, 40)
	elseif prize.Currency == "FossilShards" then
		text, item = `+{prize.Amount} FOSSIL SHARDS`, "Shard"
	elseif prize.Item and Weapons.List[prize.Item] then
		text, item = if prize.New then `{string.upper(Weapons.List[prize.Item].Name)}!` else "A CRYSTAL GUN! (you had it: Shards)", prize.Item
		color = Color3.fromRGB(255, 120, 220)
	elseif prize.Item then
		local m = Loot.Materials[prize.Item]
		text, item = `+{prize.Amount} {string.upper(m and m.Name or prize.Item)}`, prize.Item
	end
	icon:Destroy()
	local pic = Cartoon.Icon(medal, item or "Sparkle", 84, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 22 })
	pic.Size = UDim2.fromOffset(20, 20)
	TweenService:Create(pic, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(84, 84) }):Play()
	title.Text = text
	title.TextColor3 = color
	sub.Text = if left > 0 then `{left} mystery rock{if left == 1 then "" else "s"} left` else "No more mystery rocks. Go mine some!"
	task.delay(2.2, function()
		card:Destroy()
	end)
end

local function drawSell()
	local mats = ClientData.Get("Materials") or {}
	-- v159: geodes first (the fun part)
	local geodes = miningData().Geodes or 0
	ShopRow.Card(body, {
		Order = -1, Id = "Geodes", Color = Color3.fromRGB(110, 62, 160), Glow = Color3.fromRGB(190, 110, 255), Pic = "Amethyst", Count = if geodes > 0 then "x" .. geodes else nil, Height = 108,
		Name = if geodes > 0 then "MYSTERY ROCKS!" else "NO MYSTERY ROCKS YET",
		Line = if geodes > 0 then "What's inside? Coins, amber, ore... or a crystal gun!" else "Sometimes one falls out when you mine. Rare ore drops more!",
		Button = if geodes > 0 then { Text = "CRACK IT!", Icon = "Gift", Color = PicKit.GO, Shine = true, OnTap = function()
			local res = call("Crack")
			if res and res.Ok and res.Prize then
				crackReveal(res.Prize, res.Left or 0)
			end
		end } else nil,
	})
	local any = false
	for i, oid in Mining.OreOrder do
		local ore = Mining.Ores[oid]
		local mid = ore.Drop[1]
		local n = mats[mid] or 0
		if n > 0 then
			any = true
			local mat = Loot.Materials[mid]
			ShopRow.Card(body, {
				Order = i, Id = mid, Color = ROCK:Lerp(ore.Color, 0.28), Glow = ore.Color, Pic = mid, Count = "x" .. n,
				Name = string.upper(mat and mat.Name or mid), Facts = { { "Credits", `{PicKit.Num(PRICE[mid])} EACH` } },
				Button = { Text = `SELL +{PicKit.Num(PRICE[mid] * n)}`, Icon = "Coin", Color = Color3.fromRGB(230, 170, 40), OnTap = function()
					call("Sell", mid)
				end },
			})
		end
	end
	ShopRow.Tip(body, 99, "Info", if any then "Keep some ore to make pickaxes and armour!" else "No ore to sell. Go in the cave and mine some!", Color3.fromRGB(150, 110, 40))
end

-- GEAR (v115): ore pouch, headlamp, auto-sell and your cave trophies -------------------------------------

local function upgradeCard(order: number, title: string, color: Color3, pic: string, icon: string, levels, lvl: number, line: string, describe: (any) -> string, action: string)
	local cur = levels[lvl] or levels[1]
	local nxt = levels[lvl + 1]
	ShopRow.Card(body, {
		Order = order, Id = action, Color = ROCK:Lerp(color, 0.28), Glow = color, Pic = pic, Height = 142,
		Name = title, Line = line,
		Facts = if nxt then { { icon, describe(cur) }, { "Lightning", "NEXT: " .. describe(nxt), PicKit.GOOD } } else { { icon, describe(cur) } },
		Cost = if nxt then nxt.Cost else nil,
		Button = if nxt then { Text = "UPGRADE!", Icon = "Lightning", Color = PicKit.GO, Shine = true, OnTap = function()
			if call(action).Ok then
				PicKit.Yay({ Title = "UPGRADED!", Sub = describe(nxt), Pic = pic, Color = color, Time = 1.5 })
			end
		end } else { Text = "ALL DONE!", Icon = "Crown", Color = PicKit.MINE },
		Close = close,
	})
end

local function drawGear()
	local m = miningData()
	-- v116 Deep Lift of the cave whose stand this is
	do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local here, bestD = nil, math.huge
		for _, cave in Mining.Caves do
			local f = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Mines") and workspace.World.Mines:FindFirstChild(cave.Id)
			local s = f and f:FindFirstChild("PickaxeStand")
			if root and s and s:IsA("Model") and s.PrimaryPart then
				local d = (s.PrimaryPart.Position - root.Position).Magnitude
				if d < bestD then
					here, bestD = cave, d
				end
			end
		end
		if here then
			local open = (m.Lift or {})[here.Id] == true
			ShopRow.Card(body, {
				Order = 1, Id = "Lift", Color = ROCK:Lerp(here.Crystal, 0.3), Glow = here.Crystal, Pic = "Skull", Dark = not open, Height = 108,
				Name = "LIFT TO THE CAVE BOSS", Line = if open then "Ride straight down to the boss!" else "Find the cave boss once to open it! Look for the star on your cave map.",
				Button = if open then { Text = "RIDE DOWN!", Icon = "Rocket", Color = PicKit.GO, Shine = true, OnTap = function()
					-- (the panel closes by itself once you're away from the stand)
					call("Lift")
				end } else { Text = "LOCKED", Icon = "Lock", Color = PicKit.OFF },
			})
		end
	end
	upgradeCard(2, "ORE BAG", Color3.fromRGB(190, 140, 80), "Backpack", "Backpacks", Mining.Pouches, m.PouchLvl or 1, "Carry more ore before you go back.", function(p)
		return `HOLDS {p.Cap}`
	end, "UpgradePouch")
	upgradeCard(3, "HEAD LAMP", Color3.fromRGB(255, 210, 110), "Sunstone", "Sparkle", Mining.Headlamps, m.Lamp or 1, "See further in the dark caves.", function(l)
		return `LIGHT {l.Range}`
	end, "UpgradeLamp")

	-- auto-sell toggle
	local on = m.AutoSell == true
	ShopRow.Card(body, {
		Order = 4, Id = "AutoSell", Color = ROCK:Lerp(Color3.fromRGB(230, 170, 40), 0.28), Glow = Color3.fromRGB(255, 200, 70), Pic = "CoinStack", Height = 108,
		Name = `AUTO-SELL IS {if on then "ON" else "OFF"}`, Line = "Sells your iron and jade by itself when you empty your bag.",
		Button = { Text = if on then "TURN OFF" else "TURN ON", Icon = if on then "Close" else "Check", Color = if on then Cartoon.RED else PicKit.GO, OnTap = function()
			call("AutoSell", not on)
		end },
	})

	-- trophies from the cave guardians
	local trophies = m.Trophies or {}
	local found = m.Found or {}
	for i, cave in Mining.Caves do
		local g = cave.Guardian
		local n = trophies[cave.Id] or 0
		ShopRow.Card(body, {
			Order = 5 + i, Id = "Trophy" .. cave.Id, Color = if n > 0 then Color3.fromRGB(160, 110, 35) else ROCK, Glow = if n > 0 then Color3.fromRGB(255, 205, 70) else nil,
			Pic = "Trophy", Dark = n <= 0, Count = if n > 0 then "x" .. n else nil,
			Name = if n > 0 or found[cave.Id] then string.upper(g.Trophy) else "SECRET TROPHY",
			Line = if n > 0 then `You beat the {g.Name}!` elseif found[cave.Id] then `Beat the {g.Name} in {cave.Name}.` else "Find this cave first!",
		})
	end
end

-- Panel --------------------------------------------------------------------------------------------------

local function drawOrders()
	OrdersKit.Draw(body, "Ore", "Mining", close)
end

local DRAW = { MinePicks = drawPicks, MineForge = drawForge, MineKits = drawKits, MineSell = drawSell, MineGear = drawGear, MineOrders = drawOrders }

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
		State.SetMouseFree("MiningShop", false)
	end
end

function MiningShopUI.Open()
	panel.Visible = true
	State.SetMouseFree("MiningShop", true)
	local scale = panel:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = 0.85
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = scale:GetAttribute("Fit") or 1 }):Play()
	selectTab(tab)
end

function MiningShopUI.Close()
	close()
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_MiningShop"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.BackgroundTransparency = 1
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.52)
	panel.Size = UDim2.fromOffset(800, 560)
	panel.Visible = false
	panel.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function fit()
		local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local s = math.min(require(Controllers.Device).MenuScale(), (vp.X - 20) / 800, (vp.Y - 40) / 560)
		scale:SetAttribute("Fit", s)
		scale.Scale = s
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	Cartoon.Slab(panel, CAVE, 0.6)
	local inner = Instance.new("Frame")
	inner.BackgroundColor3 = Color3.fromRGB(30, 24, 36)
	inner.BackgroundTransparency = 0.15
	inner.Position = UDim2.fromOffset(16, 112)
	inner.Size = UDim2.new(1, -32, 1, -128)
	inner.ZIndex = 2
	inner.Parent = panel
	UIKit.Corner(inner, 12)
	UIKit.Stroke(inner, Cartoon.INK, 2.5, 0)

	local medal = Cartoon.ItemMedal(panel, 84, Color3.fromRGB(200, 150, 255), "IronPick")
	medal.Position = UDim2.fromOffset(-14, -22)
	medal.ZIndex = 6
	medal:FindFirstChild("Icon").ZIndex = 7
	Cartoon.TitleText(panel, "PICKAXE STAND", 32, { Position = UDim2.fromOffset(80, 8), Size = UDim2.new(1, -300, 0, 38), ZIndex = 3 })
	Cartoon.BodyText(panel, "Get better pickaxes and sell your ore!", 14, { Position = UDim2.fromOffset(82, 42), Size = UDim2.new(1, -300, 0, 18), ZIndex = 3, TextWrapped = false, TextColor3 = Color3.fromRGB(235, 222, 252), TextStrokeColor3 = Cartoon.INK, TextStrokeTransparency = 0.5 })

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
		{ "MinePicks", "PICKAXES", "Pickaxe" },
		{ "MineForge", "GUNS", "Weapons" },
		{ "MineKits", "KITS", "Consumables" },
		{ "MineSell", "SELL", "Coin" },
		{ "MineOrders", "ORDERS", "Gift" },
		{ "MineGear", "UPGRADES", "Lightning" },
	}, function(id)
		tab = id
		redraw()
	end, { Position = UDim2.fromOffset(84, 64), Size = UDim2.new(1, -100, 0, 44), Width = 106, Height = 38 })
	selectTab = sel

	body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(8, 8)
	body.Size = UDim2.new(1, -16, 1, -16)
	body.ScrollBarThickness = 7
	body.ScrollBarImageColor3 = Color3.fromRGB(200, 150, 255)
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ZIndex = 3
	body.Parent = inner
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.Parent = body

	Cartoon.Decorate(panel, {
		{ "Bone", 0, 1, -10, 10, 50, 20 },
		{ "Ammonite", 1, 1, -20, 14, 44, 15 },
	}, 8)
end

function MiningShopUI.Init()
	build()
	local standPromptShown = 0
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.Name == "PickaxeStand" then
			standPromptShown += 1
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		if prompt.Name == "PickaxeStand" then
			standPromptShown = math.max(0, standPromptShown - 1)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "PickaxeStand" then
			if panel.Visible then
				close()
			else
				MiningShopUI.Open()
			end
		end
	end)
	-- v115: right at a stand, E always opens it. Roblox hides a prompt whose part is off camera (you're
	-- leaning on the counter, camera behind you), and then E used to flip the quick bar instead.
	local function atCounter(): boolean
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return false
		end
		for _, m in game:GetService("CollectionService"):GetTagged("PickaxeStand") do
			if m:IsA("Model") and m.PrimaryPart and (m.PrimaryPart.Position - root.Position).Magnitude < 12 then
				return true
			end
		end
		return false
	end
	game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= Enum.KeyCode.E or standPromptShown > 0 or panel.Visible then
			return
		end
		if atCounter() then
			MiningShopUI.Open()
		end
	end)
	local nearAcc = 0
	RunService.Heartbeat:Connect(function(dt)
		nearAcc += dt
		if nearAcc >= 0.2 then
			nearAcc = 0
			State.InteractNear = atCounter() or nil
		end
	end)
	ClientData.Changed:Connect(function(key)
		if key == "Mining" or key == "Materials" or key == "Weapons" or key == "Consumables" then
			redraw()
		end
	end)
	player:GetAttributeChangedSignal("Credits"):Connect(redraw)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.3 or not panel.Visible then
			return
		end
		acc = 0
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or not Mining.NearStand(root.Position) then
			close()
		end
	end)
end

return MiningShopUI
