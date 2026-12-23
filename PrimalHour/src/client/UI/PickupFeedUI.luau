-- PickupFeedUI (v104): what you just picked up, on the right side of the screen. Every item gets its
-- own row ("+9 Amber" next to the Amber picture), stacked one under the other. Picking up more of
-- the same thing while its row is still up adds to that row (with a little bounce) instead of
-- making a new one. Rows slide in from the right and slide back out after a few seconds.
--
--   PickupFeedUI.Add(id, amount, subtitle?)   id = Credits / Amber / FossilShards / Fossil /
--                                             Shard / XP / any Config.Loot material id ...

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Icons = require(Shared.Config.Icons)
local Loot = require(Shared.Config.Loot)

local UIKit = require(script.Parent.UIKit)
local Cartoon = require(script.Parent.Cartoon)
local Theme = UIKit.Theme

local PickupFeedUI = {}

local ROW_W, ROW_H = 290, 58
local LIFETIME = 3.4
local MAX_ROWS = 6

-- name + colour for everything that isn't a crafting material
local ITEMS = {
	Credits = { Name = "Coins", Color = Color3.fromRGB(255, 196, 70) },
	Amber = { Name = "Amber", Color = Color3.fromRGB(255, 140, 30) },
	FossilShards = { Name = "Fossil Shards", Color = Color3.fromRGB(150, 185, 225) },
	Shard = { Name = "Fossil Shard", Plural = "Fossil Shards", Color = Color3.fromRGB(150, 185, 225) },
	Fossil = { Name = "Fossil", Plural = "Fossils", Color = Color3.fromRGB(205, 175, 125) },
	XP = { Name = "XP", Color = Color3.fromRGB(110, 200, 255) },
	DNA = { Name = "DNA", Color = Color3.fromRGB(240, 90, 150) },
	Egg = { Name = "Egg", Plural = "Eggs", Color = Color3.fromRGB(150, 200, 110) },
}
local RARITY_GLOW = {
	Rare = Color3.fromRGB(90, 170, 255),
	Epic = Color3.fromRGB(190, 110, 255),
	Legendary = Color3.fromRGB(255, 200, 60),
	Mythic = Color3.fromRGB(255, 70, 90),
	Rebirth = Color3.fromRGB(70, 235, 255),
}

local gui: ScreenGui
local list: Frame
local order = 0
local rows: { [string]: any } = {}

local function info(id: string)
	local def = ITEMS[id]
	if def then
		return def.Name, def.Plural or def.Name, def.Color, nil
	end
	local mat = Loot.Materials[id]
	if mat then
		return mat.Name, mat.Name, mat.Color, mat.Rarity
	end
	-- v107 fishing: fish, rods, fishing guns
	local Shared = game:GetService("ReplicatedStorage").Shared
	local Fishing = require(Shared.Config.Fishing)
	local fish = Fishing.Fish[id]
	if fish then
		local color = if fish.Zone == "Lava" then Color3.fromRGB(240, 110, 40) else Color3.fromRGB(70, 150, 220)
		return fish.Name, fish.Name, color, if fish.Rarity == "Junk" then nil else fish.Rarity
	end
	local rod = Fishing.Rods[id]
	if rod then
		return rod.Name, rod.Name, rod.Color, rod.Rarity
	end
	local w = require(Shared.Config.Weapons).List[id]
	if w then
		return w.Name, w.Name, Color3.fromRGB(80, 110, 160), w.Rarity
	end
	return id, id, Theme.Accent, nil
end

local function fx(name: string)
	pcall(function()
		require(script.Parent.Parent.Controllers.SfxController).Fx(name)
	end)
end

local function setText(row)
	local label = if row.Amount == 1 then row.Name else row.Plural
	-- (all capitals: the title font mixes big and small letters otherwise; 13500 -> 13,500)
	local n = string.reverse((string.gsub(string.reverse(tostring(row.Amount)), "(%d%d%d)", "%1,")))
	row.Title.Text = `+{(string.gsub(n, "^,", ""))} {string.upper(label)}`
end

local function remove(row, instant: boolean?)
	if row.Gone then
		return
	end
	row.Gone = true
	if rows[row.Id] == row then
		rows[row.Id] = nil
	end
	if instant then
		row.Frame:Destroy()
		return
	end
	TweenService:Create(row.Card, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Position = UDim2.fromOffset(ROW_W + 40, 0) }):Play()
	task.delay(0.32, function()
		row.Frame:Destroy()
	end)
end

local function bump(row)
	row.Scale.Scale = 1.14
	TweenService:Create(row.Scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	row.Icon.Rotation = -18
	TweenService:Create(row.Icon, TweenInfo.new(0.5, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
end

local function build(id: string, amount: number, subtitle: string?)
	local name, plural, color, rarity = info(id)
	order += 1

	-- holder keeps the list slot; the card inside slides in/out sideways
	local frame = Instance.new("Frame")
	frame.Name = id
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(ROW_W, ROW_H)
	frame.LayoutOrder = order
	frame.Parent = list

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.BackgroundTransparency = 1
	card.Size = UDim2.fromScale(1, 1)
	card.Position = UDim2.fromOffset(ROW_W + 40, 0)
	card.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Parent = card

	-- v141: a glossy cartoon card in the item's colour (pale colours go darker so white text reads)
	local h, s, v = color:ToHSV()
	local cardColor = Color3.fromHSV(h, s, math.min(v, if s < 0.3 then 0.55 else 0.82))
	Cartoon.Card(card, cardColor, {
		Name = "Slab",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(1, -24, 0, 46),
		SliceScale = 0.28,
		ZIndex = 1,
	})

	-- round medallion with the item's own picture, hanging over the left edge
	local medal = Instance.new("ImageLabel")
	medal.Name = "Medallion"
	medal.BackgroundTransparency = 1
	medal.Image = Icons.Pre.Medallion
	medal.ImageColor3 = Cartoon.Lighten(color, 0.45)
	medal.AnchorPoint = Vector2.new(0, 0.5)
	medal.Position = UDim2.new(0, 0, 0.5, 0)
	medal.Size = UDim2.fromOffset(ROW_H, ROW_H)
	medal.ZIndex = 2
	medal.Parent = card
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.86, 0.86)
	icon.ZIndex = 3
	Icons.ItemImage(icon, id)
	icon.Parent = medal

	if rarity and RARITY_GLOW[rarity] then
		local glow = Instance.new("UIStroke")
		glow.Color = RARITY_GLOW[rarity]
		glow.Thickness = 3
		glow.Transparency = 0.1
		local ring = Instance.new("Frame")
		ring.Name = "Glow"
		ring.BackgroundTransparency = 1
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(0.94, 0.94)
		ring.ZIndex = 4
		ring.Parent = medal
		UIKit.Corner(ring, 100)
		glow.Parent = ring
	end

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.FontFace = Cartoon.Title
	title.TextSize = 22
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeColor3 = Cartoon.INK
	title.TextStrokeTransparency = 0
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextScaled = true
	title.Position = UDim2.fromOffset(ROW_H + 6, if subtitle then 8 else 15)
	title.Size = UDim2.new(1, -ROW_H - 16, 0, 26)
	title.ZIndex = 3
	title.Parent = card
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 22
	cap.Parent = title

	if subtitle then
		local sub = Instance.new("TextLabel")
		sub.Name = "Subtitle"
		sub.BackgroundTransparency = 1
		sub.FontFace = Cartoon.Body
		sub.TextSize = 13
		sub.TextColor3 = Cartoon.Lighten(color, 0.7)
		sub.TextStrokeColor3 = Cartoon.INK
		sub.TextStrokeTransparency = 0.3
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.TextTruncate = Enum.TextTruncate.AtEnd
		sub.Text = subtitle
		sub.Position = UDim2.fromOffset(ROW_H + 6, 33)
		sub.Size = UDim2.new(1, -ROW_H - 16, 0, 15)
		sub.ZIndex = 3
		sub.Parent = card
	end

	local row = { Id = id, Frame = frame, Card = card, Scale = scale, Icon = medal, Title = title, Name = name, Plural = plural, Amount = amount, Born = os.clock() }
	setText(row)
	TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
	medal.Rotation = -30
	TweenService:Create(medal, TweenInfo.new(0.7, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	return row
end

function PickupFeedUI.Add(id: string, amount: number, subtitle: string?)
	if not gui or type(amount) ~= "number" or amount <= 0 then
		return
	end
	amount = math.floor(amount + 0.5)
	if MAX_ROWS <= 2 then
		subtitle = nil -- (phones: one line per row)
	end
	local row = rows[id]
	if row and not row.Gone then
		row.Amount += amount
		row.Born = os.clock()
		setText(row)
		bump(row)
	else
		row = build(id, amount, subtitle)
		rows[id] = row
		-- too many at once: the oldest goes first
		local live = {}
		for _, r in rows do
			table.insert(live, r)
		end
		if #live > MAX_ROWS then
			table.sort(live, function(a, b)
				return a.Born < b.Born
			end)
			remove(live[1], true)
		end
	end
	local _, _, _, rarity = info(id)
	fx(if rarity == "Epic" or rarity == "Legendary" then "RareMaterial" else "Pickup")
	local stamp = row.Born
	task.delay(LIFETIME, function()
		if row.Born == stamp then
			remove(row)
		end
	end)
end

function PickupFeedUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_PickupFeed"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 31
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	list = Instance.new("Frame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.AnchorPoint = Vector2.new(1, 0)
	list.Position = UDim2.new(1, -14, 0.56, 0)
	list.Size = UDim2.fromOffset(ROW_W, (ROW_H + 6) * MAX_ROWS)
	list.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.Parent = list
	local fit = Instance.new("UIScale")
	fit.Parent = list
	local mobile = require(script.Parent.Parent.Controllers.Device).IsMobile()
	local function rescale()
		local vpY = workspace.CurrentCamera.ViewportSize.Y
		if mobile then
			-- v111 phones: the right side at mid-height is the FIRE / AIM / SPRINT cluster, so the
			-- feed lives top-right under the money strip instead: smaller, and only 3 rows.
			-- v150: 2 rows, smaller again, and one line each (no "Crafting material" subtitle)
			MAX_ROWS = 2
			fit.Scale = math.clamp(vpY / 900, 0.42, 0.62)
			list.Position = UDim2.new(1, -8, 0, 32)
		else
			MAX_ROWS = 6
			fit.Scale = require(script.Parent.Parent.Controllers.Device).HudScale() -- (v163: was up to 110 %)
			list.Position = UDim2.new(1, -14, 0.56, 0)
		end
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()
	if not mobile then
		-- v167 PC: step to the left of the KEYS card while that's open
		task.spawn(function()
			while gui.Parent do
				local keys = Players.LocalPlayer.PlayerGui:FindFirstChild("PH_Controls")
				local card = keys and keys.Enabled and keys:FindFirstChild("Card")
				local x = 14
				if card and card.Visible and card.AbsoluteSize.X > 0 then
					x = math.max(14, gui.AbsoluteSize.X - card.AbsolutePosition.X + 10)
				end
				list.Position = UDim2.new(1, -x, 0.56, 0)
				task.wait(0.25)
			end
		end)
	end
	if mobile then
		-- follow the bottom of the money strip (it moves with the HUD scale)
		game:GetService("RunService").Heartbeat:Connect(function()
			local hud = Players.LocalPlayer.PlayerGui:FindFirstChild("PH_HUD")
			local wallet = hud and hud:FindFirstChild("Root") and hud.Root:FindFirstChild("Wallet")
			if wallet and wallet:IsA("GuiObject") and wallet.AbsoluteSize.Y > 0 then
				list.Position = UDim2.new(1, -8, 0, math.floor(wallet.AbsolutePosition.Y + wallet.AbsoluteSize.Y + 50)) -- (v162: the HIDE pill sits in between)
			end
		end)
	end
end

return PickupFeedUI
