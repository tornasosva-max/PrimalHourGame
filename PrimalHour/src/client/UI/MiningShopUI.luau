-- MiningShopUI (v113): the Pickaxe Stand at the mouth of the Deep Mines (the "PickaxeStand" prompt).
--   PICKAXES   buy the Iron Pickaxe, forge better ones from ore, equip any pick you own. Shows which
--              ores each pick can break and its crystal-weapon luck
--   FORGE      craft the crystal weapons (hard!), or hope for a lucky drop from a vein
--   KITS       turn ore into fence posts, flashbangs, syringes, adrenaline and turrets
--   SELL ORE   sell mining materials for Credits. v159: CRACK the geodes you found in the veins
--   ORDERS     v159 daily orders (OrdersKit)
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
local GREEN = Color3.fromRGB(70, 175, 75)
local GREY = Color3.fromRGB(110, 110, 105)
local GOLD = Color3.fromRGB(230, 170, 40)
local PURPLE = Color3.fromRGB(150, 90, 220)

local gui: ScreenGui
local panel: Frame
local body: ScrollingFrame
local creditsText: TextLabel
local selectTab: (string) -> ()
local tab = "MinePicks"
local busy = false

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

local function small(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = UIKit.Label({ Text = text, TextSize = size, TextColor3 = Color3.fromRGB(235, 228, 210), TextWrapped = true, Parent = parent })
	for k, v in props or {} do
		(l :: any)[k] = v
	end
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
		Size = UDim2.fromOffset(160, 42),
		TextSize = 15,
		ZIndex = 4,
	})
	if enabled and onClick then
		b.Activated:Connect(function()
			if busy then
				return
			end
			busy = true
			-- never leave every button dead if a call errors
			local ok, err = pcall(onClick)
			busy = false
			if not ok then
				warn("[MiningShop]", err)
			end
		end)
	end
	return b
end

local function call(action: string, id: any)
	return ShopKit.Invoke("Mining", action, id)
end

-- "Iron Ore 12/25  Sapphire 3/8  9000 CR" + whether you can afford it
local function costLine(cost: { [string]: number }): (string, boolean)
	local mats = ClientData.Get("Materials") or {}
	local credits = player:GetAttribute("Credits") or 0
	local parts, can = {}, true
	for _, mid in Loot.MaterialOrder do
		local need = cost[mid]
		if need then
			local have = mats[mid] or 0
			if have < need then
				can = false
			end
			local m = Loot.Materials[mid]
			table.insert(parts, `{m and m.Name or mid} {math.min(have, need)}/{need}`)
		end
	end
	if cost.Credits then
		if credits < cost.Credits then
			can = false
		end
		table.insert(parts, `{cost.Credits} CR`)
	end
	return table.concat(parts, "   "), can
end

local function oddsText(x: number): string
	if x <= 0 then
		return "-"
	end
	return `1 in {math.max(1, math.floor(1 / x + 0.5))}`
end

-- PICKAXES ---------------------------------------------------------------------------------------------

local function drawPicks()
	local m = miningData()
	local owned = m.Pickaxes or {}
	local current = if m.Pickaxe and m.Pickaxe ~= "" then m.Pickaxe else "StonePick"
	local credits = player:GetAttribute("Credits") or 0

	local info = row(0, 46, CAVE)
	small(info, "Stronger picks break rarer ores, widen the strike zone and boost your crystal-weapon luck. You can't crack a vein your pick is too weak for!", 13,
		{ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center })

	for i, id in Mining.PickaxeOrder do
		local pick = Mining.Pickaxes[id]
		local color = RARITY_COLOR[pick.Rarity] or ROCK
		local have = owned[id] or id == "StonePick"
		local r = row(i, 128, ROCK:Lerp(color, 0.22))
		local medal = Cartoon.ItemMedal(r, 70, color, id)
		medal.Position = UDim2.fromOffset(8, 8)
		txt(r, pick.Name, 19, { Position = UDim2.fromOffset(88, 6), Size = UDim2.new(1, -270, 0, 24), ZIndex = 3, TextColor3 = Cartoon.Lighten(color, 0.4) })
		small(r, pick.Desc, 12, { Position = UDim2.fromOffset(88, 30), Size = UDim2.new(1, -270, 0, 16), ZIndex = 3, TextColor3 = Color3.fromRGB(215, 205, 185) })

		local breaks = {}
		for _, oid in Mining.OreOrder do
			if Mining.Ores[oid].Power <= pick.Power then
				table.insert(breaks, Mining.Ores[oid].Name)
			end
		end
		local perks = { pick.Rarity, string.format("Luck x%.2g", pick.Luck) }
		if pick.Zone > 0 then
			table.insert(perks, `Zone +{math.floor(pick.Zone * 100 + 0.5)}%`)
		end
		if pick.Damage > 0 then
			table.insert(perks, `+{pick.Damage} dmg`)
		end
		small(r, table.concat(perks, "  ·  "), 12, { Position = UDim2.fromOffset(88, 48), Size = UDim2.new(1, -270, 0, 16), ZIndex = 3, TextColor3 = Color3.fromRGB(255, 225, 140) })
		small(r, "Breaks: " .. table.concat(breaks, ", "), 11, { Position = UDim2.fromOffset(88, 66), Size = UDim2.new(1, -270, 0, 16), ZIndex = 3, TextColor3 = Color3.fromRGB(190, 225, 255) })

		if not have then
			local line, can
			if pick.Buy then
				line, can = `Price: {pick.Buy} Credits`, credits >= pick.Buy
			else
				local l, c = costLine(pick.Cost)
				line, can = "Craft: " .. l, c
			end
			small(r, line, 12, { Position = UDim2.fromOffset(88, 84), Size = UDim2.new(1, -270, 0, 36), ZIndex = 3, TextColor3 = if can then Color3.fromRGB(170, 240, 160) else Color3.fromRGB(255, 170, 150) })
			local lockedAt = ShopKit.LockedUntil(id) -- v138 Explorer Level gates
			if lockedAt then
				ShopKit.LockVeil(medal, lockedAt, 4)
				actionButton(r, `LEVEL {lockedAt}`, GREY, false)
			elseif pick.Buy then
				actionButton(r, `BUY  {pick.Buy} CR`, GOLD, can, function()
					call("Buy", id)
				end)
			else
				actionButton(r, "CRAFT", PURPLE, can, function()
					call("Craft", id)
				end)
			end
		elseif current == id then
			actionButton(r, "EQUIPPED", GREEN, false)
		else
			actionButton(r, "EQUIP", Color3.fromRGB(40, 150, 200), true, function()
				call("Equip", id)
			end)
		end
	end
end

-- FORGE -------------------------------------------------------------------------------------------------

local function drawForge()
	local owned = ClientData.Get("Weapons") or {}
	local info = row(0, 58, Color3.fromRGB(110, 60, 150))
	small(info, "Crystal weapons are SUPER rare drops from ore veins (the rarer the ore, the better the odds). Or forge one here if you've mined enough. It's not cheap!", 13,
		{ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center })

	local m = miningData()
	local pickId = if m.Pickaxe and m.Pickaxe ~= "" then m.Pickaxe else "StonePick"
	for i, wid in Mining.WeaponOrder do
		local w = Weapons.List[wid]
		if not w then
			continue
		end
		local color = RARITY_COLOR[w.Rarity] or PURPLE
		local r = row(i, 132, ROCK:Lerp(color, 0.25))
		local medal = Cartoon.ItemMedal(r, 74, color, wid)
		medal.Position = UDim2.fromOffset(8, 8)
		txt(r, w.Name, 19, { Position = UDim2.fromOffset(92, 6), Size = UDim2.new(1, -280, 0, 24), ZIndex = 3, TextColor3 = Cartoon.Lighten(color, 0.4) })
		small(r, `{string.upper(w.Rarity)} {string.upper(w.Category or "")}  ·  {w.Damage or (w.Stats and w.Stats.Damage) or "?"} damage`, 12, { Position = UDim2.fromOffset(92, 30), Size = UDim2.new(1, -280, 0, 16), ZIndex = 3, TextColor3 = Color3.fromRGB(255, 225, 140) })
		-- best drop chance with your current pick
		local best, bestOre = 0, nil
		for _, oid in Mining.OreOrder do
			local c = Mining.WeaponChances(oid, pickId, Players.LocalPlayer:GetAttribute("ExplorerLevel") or 1)[wid] or 0
			if c > best then
				best, bestOre = c, oid
			end
		end
		small(r, if bestOre then `Best drop: {Mining.Ores[bestOre].Name}, {oddsText(best)} with your {Mining.Pickaxes[pickId].Name}` else "Can't drop from ore.", 11,
			{ Position = UDim2.fromOffset(92, 48), Size = UDim2.new(1, -280, 0, 16), ZIndex = 3, TextColor3 = Color3.fromRGB(190, 225, 255) })
		local line, can = costLine(Mining.WeaponRecipes[wid])
		if owned[wid] then
			small(r, "You own this one! Find it in your Armory.", 12, { Position = UDim2.fromOffset(92, 70), Size = UDim2.new(1, -280, 0, 40), ZIndex = 3, TextColor3 = Color3.fromRGB(170, 240, 160) })
			actionButton(r, "OWNED", GREEN, false)
		else
			small(r, "Forge: " .. line, 12, { Position = UDim2.fromOffset(92, 70), Size = UDim2.new(1, -280, 0, 52), ZIndex = 3, TextColor3 = if can then Color3.fromRGB(170, 240, 160) else Color3.fromRGB(255, 170, 150) })
			local lockedAt = ShopKit.LockedUntil(wid) -- v138 Explorer Level gates
			if lockedAt then
				ShopKit.LockVeil(medal, lockedAt, 4)
				actionButton(r, `LEVEL {lockedAt}`, GREY, false)
			else
				actionButton(r, "FORGE", PURPLE, can, function()
					call("Forge", wid)
				end)
			end
		end
	end
end

-- KITS ---------------------------------------------------------------------------------------------------

local function drawKits()
	local cons = ClientData.Get("Consumables") or {}
	local info = row(0, 46, Color3.fromRGB(150, 60, 70))
	small(info, "Hammer your ore into handy gear. No dino hunting needed!", 13,
		{ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center })
	for i, kit in Mining.Kits do
		local item = Consumables[kit.Id]
		if not item then
			continue
		end
		local color = RARITY_COLOR[item.Rarity or "Common"] or ROCK
		local r = row(i, 84, ROCK:Lerp(color, 0.2))
		local medal = Cartoon.ItemMedal(r, 64, color, kit.Id)
		medal.Position = UDim2.fromOffset(8, 10)
		local have = cons[kit.Id] or 0
		txt(r, `{item.Name}  x{kit.Gives}`, 18, { Position = UDim2.fromOffset(84, 8), Size = UDim2.new(1, -270, 0, 24), ZIndex = 3, TextColor3 = Cartoon.Lighten(color, 0.4) })
		small(r, `You have {have}/{item.MaxStack or 99}`, 12, { Position = UDim2.fromOffset(84, 32), Size = UDim2.new(1, -270, 0, 16), ZIndex = 3 })
		local line, can = costLine(kit.Cost)
		local full = have >= (item.MaxStack or 99)
		small(r, if full then "Pouch full!" else "Make: " .. line, 12, { Position = UDim2.fromOffset(84, 50), Size = UDim2.new(1, -270, 0, 28), ZIndex = 3, TextColor3 = if can and not full then Color3.fromRGB(170, 240, 160) else Color3.fromRGB(255, 170, 150) })
		actionButton(r, "MAKE", Color3.fromRGB(225, 90, 70), can and not full, function()
			call("Kit", i)
		end)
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
		text, item = `+{prize.Amount} CREDITS`, "Coin"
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
	sub.Text = if left > 0 then `{left} geode{if left == 1 then "" else "s"} left` else "No geodes left. Break more veins!"
	task.delay(2.2, function()
		card:Destroy()
	end)
end

local function drawSell()
	local mats = ClientData.Get("Materials") or {}
	-- v159: geodes first (the fun part)
	local geodes = miningData().Geodes or 0
	local g = row(-1, 70, Color3.fromRGB(120, 70, 170))
	local gm = Cartoon.ItemMedal(g, 56, Color3.fromRGB(165, 70, 240), "Amethyst")
	gm.Position = UDim2.fromOffset(8, 7)
	txt(g, `GEODES  x{geodes}`, 18, { Position = UDim2.fromOffset(74, 8), Size = UDim2.new(1, -260, 0, 24), ZIndex = 3 })
	small(g, if geodes > 0 then "Crack one open: Credits, Amber, ore... or a crystal gun!" else "Broken veins sometimes drop a geode. Rarer ore = more geodes.", 12,
		{ Position = UDim2.fromOffset(74, 34), Size = UDim2.new(1, -260, 0, 30), ZIndex = 3 })
	actionButton(g, "CRACK!", PURPLE, geodes > 0, function()
		local res = call("Crack")
		if res and res.Ok and res.Prize then
			crackReveal(res.Prize, res.Left or 0)
		end
	end)
	local info = row(0, 46, Color3.fromRGB(200, 150, 40))
	small(info, "Sell ore you don't need. Keep enough for pickaxes, armour (Gear > Crafting) and the forge!", 13,
		{ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center })
	local order, any = 1, false
	for _, oid in Mining.OreOrder do
		local ore = Mining.Ores[oid]
		local mid = ore.Drop[1]
		local n = mats[mid] or 0
		local mat = Loot.Materials[mid]
		local color = ore.Color
		local r = row(order, 64, ROCK:Lerp(color, 0.25))
		order += 1
		local medal = Cartoon.ItemMedal(r, 52, color, mid)
		medal.Position = UDim2.fromOffset(8, 6)
		txt(r, `{mat and mat.Name or mid}  x{n}`, 17, { Position = UDim2.fromOffset(70, 8), Size = UDim2.new(1, -250, 0, 22), ZIndex = 3, TextColor3 = Cartoon.Lighten(color, 0.4) })
		small(r, `{ore.Rarity} · from {ore.Name} · {PRICE[mid]} CR each`, 12, { Position = UDim2.fromOffset(70, 34), Size = UDim2.new(1, -250, 0, 18), ZIndex = 3 })
		if n > 0 then
			any = true
		end
		actionButton(r, if n > 0 then `SELL  +{PRICE[mid] * n}` else "SELL", GOLD, n > 0, function()
			call("Sell", mid)
		end)
	end
	if not any then
		small(body, "No ore yet. Head into a cave! The Magma Depths have the rarest ore.", 14, { LayoutOrder = 99, Size = UDim2.new(1, -16, 0, 30), TextXAlignment = Enum.TextXAlignment.Center })
	end
end

-- GEAR (v115): ore pouch, headlamp, auto-sell and your cave trophies -------------------------------------

local function upgradeRow(order: number, title: string, color: Color3, iconId: string, levels, lvl: number, describe: (any) -> string, action: string)
	local cur = levels[lvl] or levels[1]
	local nxt = levels[lvl + 1]
	local r = row(order, 112, ROCK:Lerp(color, 0.25))
	local medal = Cartoon.ItemMedal(r, 64, color, iconId)
	medal.Position = UDim2.fromOffset(8, 10)
	txt(r, `{title}: {cur.Name}`, 18, { Position = UDim2.fromOffset(84, 6), Size = UDim2.new(1, -270, 0, 24), ZIndex = 3, TextColor3 = Cartoon.Lighten(color, 0.45) })
	small(r, `Now: {describe(cur)}   (level {lvl}/{#levels})`, 12, { Position = UDim2.fromOffset(84, 32), Size = UDim2.new(1, -270, 0, 16), ZIndex = 3 })
	if nxt then
		local line, can = costLine(nxt.Cost)
		small(r, `Next: {nxt.Name}, {describe(nxt)}`, 12, { Position = UDim2.fromOffset(84, 52), Size = UDim2.new(1, -270, 0, 16), ZIndex = 3, TextColor3 = Color3.fromRGB(190, 225, 255) })
		small(r, "Cost: " .. line, 12, { Position = UDim2.fromOffset(84, 72), Size = UDim2.new(1, -270, 0, 32), ZIndex = 3, TextColor3 = if can then Color3.fromRGB(170, 240, 160) else Color3.fromRGB(255, 170, 150) })
		actionButton(r, "UPGRADE", PURPLE, can, function()
			call(action)
		end)
	else
		small(r, "Fully upgraded!", 13, { Position = UDim2.fromOffset(84, 56), Size = UDim2.new(1, -270, 0, 18), ZIndex = 3, TextColor3 = Color3.fromRGB(170, 240, 160) })
		actionButton(r, "MAX", GREEN, false)
	end
end

local function drawGear()
	local m = miningData()
	local info = row(0, 46, Color3.fromRGB(60, 120, 150))
	small(info, "Mined ore goes in your POUCH. Walk up to any Pickaxe Stand to empty it. A bigger pouch = longer trips!", 13,
		{ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center })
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
			local lr = row(1, 74, ROCK:Lerp(here.Crystal, 0.3))
			txt(lr, `DEEP LIFT: {here.Name}`, 18, { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -200, 0, 24), ZIndex = 3, TextColor3 = here.Crystal:Lerp(Color3.new(1, 1, 1), 0.4) })
			small(lr, if open then "Ride straight down next to the Elder's chamber. The lift down there brings you back up." else "Locked: reach the Elder's chamber (★ on your cave map) once to unlock it.", 12, { Position = UDim2.fromOffset(16, 36), Size = UDim2.new(1, -200, 0, 30), ZIndex = 3 })
			actionButton(lr, if open then "RIDE DOWN" else "LOCKED", Color3.fromRGB(60, 150, 210), open, function()
				-- (the panel closes by itself once you're away from the stand)
				call("Lift")
			end)
		end
	end
	upgradeRow(2, "ORE POUCH", Color3.fromRGB(190, 140, 80), "IronOre", Mining.Pouches, m.PouchLvl or 1, function(p)
		return `holds {p.Cap} ore`
	end, "UpgradePouch")
	upgradeRow(3, "HEADLAMP", Color3.fromRGB(255, 210, 110), "Sunstone", Mining.Headlamps, m.Lamp or 1, function(l)
		return `shines {l.Range} studs, {l.Angle}° wide`
	end, "UpgradeLamp")

	-- auto-sell toggle
	local on = m.AutoSell == true
	local r = row(4, 74, ROCK:Lerp(GOLD, 0.25))
	txt(r, `AUTO-SELL: {if on then "ON" else "OFF"}`, 18, { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -200, 0, 24), ZIndex = 3, TextColor3 = if on then Color3.fromRGB(170, 240, 160) else Color3.fromRGB(235, 228, 210) })
	small(r, "Sell Ironstone + Jade for Credits automatically when you empty your pouch.", 12, { Position = UDim2.fromOffset(16, 36), Size = UDim2.new(1, -200, 0, 30), ZIndex = 3 })
	actionButton(r, if on then "TURN OFF" else "TURN ON", if on then Color3.fromRGB(200, 70, 60) else GREEN, true, function()
		call("AutoSell", not on)
	end)

	-- trophies from the cave guardians
	local trophies = m.Trophies or {}
	local found = m.Found or {}
	local tr = row(5, 40 + #Mining.Caves * 20, Color3.fromRGB(120, 70, 50))
	txt(tr, "CAVE TROPHIES", 17, { Position = UDim2.fromOffset(16, 6), Size = UDim2.new(1, -32, 0, 22), ZIndex = 3 })
	for i, cave in Mining.Caves do
		local g = cave.Guardian
		local n = trophies[cave.Id] or 0
		local text = if n > 0 then `★ {g.Trophy} x{n}  (beat the {g.Name})`
			elseif found[cave.Id] then `☆ {g.Trophy}: beat the {g.Name} deep in {cave.Name}`
			else "☆ ???  (find this cave first)"
		small(tr, text, 12, { Position = UDim2.fromOffset(16, 12 + i * 20), Size = UDim2.new(1, -32, 0, 18), ZIndex = 3, TextColor3 = if n > 0 then Color3.fromRGB(255, 220, 120) else Color3.fromRGB(200, 190, 175) })
	end
end

-- Panel --------------------------------------------------------------------------------------------------

local function drawOrders()
	OrdersKit.Draw("Ore", "Mining", { Row = row, Button = actionButton })
end

local DRAW = { MinePicks = drawPicks, MineForge = drawForge, MineKits = drawKits, MineSell = drawSell, MineGear = drawGear, MineOrders = drawOrders }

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
		local s = math.min(1, (vp.X - 20) / 800, (vp.Y - 40) / 560)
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
	Cartoon.BodyText(panel, "Better picks, crystal weapons, geodes and daily orders.", 14, { Position = UDim2.fromOffset(82, 42), Size = UDim2.new(1, -300, 0, 18), ZIndex = 3, TextWrapped = false, TextColor3 = Color3.fromRGB(235, 222, 252), TextStrokeColor3 = Cartoon.INK, TextStrokeTransparency = 0.5 })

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
		{ "MinePicks", "PICKAXES", "Crafting" },
		{ "MineForge", "FORGE", "Weapons" },
		{ "MineKits", "KITS", "Consumables" },
		{ "MineSell", "SELL ORE", "Coin" },
		{ "MineOrders", "ORDERS", "Amber" },
		{ "MineGear", "GEAR", "Backpacks" },
	}, function(id)
		tab = id
		redraw()
	end, { Position = UDim2.fromOffset(84, 64), Size = UDim2.new(1, -100, 0, 44), Width = 112, Height = 38 })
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
