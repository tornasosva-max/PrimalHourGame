-- RetentionUI (v99): the FREE REWARDS pop-up (HUD "GIFTS" tile).
-- v154: one window for both free rewards:
--  * PLAYTIME GIFTS on top: a row of 8 gift boxes (Quests.PlayGifts) that open as you play today.
--    The box you're working towards fills up with a countdown; a ready box glows green on sun rays,
--    wiggles and says CLAIM!; tap it and it bursts open, the prize floats up and a check stamps on.
--    Player attributes (RetentionService): GiftStart (server time; played today = now - GiftStart)
--    and GiftClaimed (gifts opened today).
--  * FREE CRATE below: every Quests.FreeCrate.Hours of real time (attribute CrateReadyAt): the chest
--    shakes, bursts open and its rewards pop out one by one.
-- RetentionUI.NextLeft() tells the HUD tile how long until the next free thing (<= 0: one is ready).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local Quests = require(Shared.Config.Quests)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local NotifyUI = require(UI.NotifyUI)
local Cartoon = require(UI.Cartoon)
local Sfx = require(Controllers.SfxController)
local State = require(Controllers.State)

local player = Players.LocalPlayer

local RetentionUI = {}

local GOLD = Color3.fromRGB(255, 205, 70)
local CREAM = Color3.fromRGB(255, 240, 215)
local KIND_COLORS = {
	Credits = Color3.fromRGB(255, 215, 90),
	Amber = Color3.fromRGB(255, 170, 60),
	FossilShards = Color3.fromRGB(170, 220, 255),
	Egg = Color3.fromRGB(150, 235, 110),
}
local KIND_ICONS = { Credits = "CoinStack", Amber = "Amber", FossilShards = "Shard", Egg = "Egg" }
local KIND_NAMES = { Credits = "CREDITS", Amber = "AMBER", FossilShards = "SHARDS" }

-- gift box looks
local LOOK = {
	Done = Color3.fromRGB(87, 65, 55),
	Ready = Color3.fromRGB(70, 190, 80),
	Next = Color3.fromRGB(235, 150, 40),
	Later = Color3.fromRGB(136, 76, 49),
}

local GIFTS = Quests.PlayGifts
local W, H = 780, 520
local TILE_W, TILE_H = 84, 162

local gui: ScreenGui
local panel: Frame
local body: Frame
local playedText: TextLabel

-- crate
local CHEST = 112
local CHEST_X, CHEST_Y = 86, 84
local crate: ImageLabel
local rays: ImageLabel
local status: TextLabel
local openBtn: ImageButton
local rewardList: Frame
local busy = false

-- gifts
type Tile = {
	Card: ImageButton,
	Scale: UIScale,
	Rays: ImageLabel,
	Box: ImageLabel,
	Check: ImageLabel,
	Bar: ImageLabel,
	SetBar: (number) -> (),
	BarText: TextLabel,
	State: string,
}
local tiles: { Tile } = {}
local giftBusy = false

---------------------------------------------------------------------------------------------------
-- time

local function crateLeft(): number
	local at = player:GetAttribute("CrateReadyAt")
	return if type(at) == "number" then at - workspace:GetServerTimeNow() else math.huge
end

-- (seconds played today, gifts opened today) or nil before the profile loads
local function giftClock(): (number?, number?)
	local start, claimed = player:GetAttribute("GiftStart"), player:GetAttribute("GiftClaimed")
	if type(start) ~= "number" or type(claimed) ~= "number" then
		return nil, nil
	end
	return math.max(0, workspace:GetServerTimeNow() - start), claimed
end

local function giftLeft(): number
	local played, claimed = giftClock()
	if not played or not claimed then
		return math.huge
	end
	local g = GIFTS[claimed + 1]
	return if g then g.Minutes * 60 - played else math.huge
end

-- How long until the next free thing (a gift or the crate); <= 0 means one is ready right now.
function RetentionUI.NextLeft(): number
	return math.min(crateLeft(), giftLeft())
end

local function duration(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%dh %02dm %02ds", sec // 3600, (sec % 3600) // 60, sec % 60)
end

local function clock(sec: number): string
	sec = math.max(0, math.ceil(sec))
	if sec >= 3600 then
		return string.format("%d:%02d:%02d", sec // 3600, (sec % 3600) // 60, sec % 60)
	end
	return string.format("%d:%02d", sec // 60, sec % 60)
end

local function minutesLabel(m: number): string
	return if m == 60 then "1 HOUR" else `{m} MIN`
end

---------------------------------------------------------------------------------------------------
-- playtime gifts

-- the gift's prizes, biggest first
local function prizes(gift): { { Kind: string, Amount: number } }
	local list = {}
	for _, kind in { "Credits", "Amber", "FossilShards" } do
		if gift[kind] then
			table.insert(list, { Kind = kind, Amount = gift[kind] })
		end
	end
	return list
end

local function buildTile(parent: Instance, i: number, gift): Tile
	local card = Cartoon.Card(parent, LOOK.Later, {
		Name = `Gift{i}`,
		LayoutOrder = i,
		Size = UDim2.fromOffset(TILE_W, TILE_H),
		SliceScale = 0.28,
		ZIndex = 4,
	}, true) :: any
	local scale = Instance.new("UIScale")
	scale.Parent = card
	Cartoon.Text(card, minutesLabel(gift.Minutes), 14, {
		Name = "When",
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(4, 5),
		Size = UDim2.new(1, -8, 0, 18),
		TextScaled = true,
		ZIndex = 6,
	})
	local burst = Cartoon.Burst(card, Color3.fromRGB(255, 250, 170), 120, {
		Name = "Rays",
		Position = UDim2.new(0.5, 0, 0, 58),
		ImageTransparency = 0.25,
		ZIndex = 5,
	})
	burst.Visible = false
	local box = Cartoon.Icon(card, "Gift", 60, {
		Name = "Box",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 58),
		ZIndex = 6,
	})
	-- the prizes: the main one big, a second one small under it
	local list = prizes(gift)
	for k, p in list do
		local y = if k == 1 then 92 else 114
		local h = if k == 1 then 22 else 16
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(4, y)
		row.Size = UDim2.new(1, -8, 0, h)
		row.ZIndex = 6
		row.Parent = card
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.Padding = UDim.new(0, 2)
		layout.Parent = row
		Cartoon.Icon(row, KIND_ICONS[p.Kind], h + 2, { LayoutOrder = 1, ZIndex = 7 })
		local amount = Cartoon.Text(row, (if k == 1 then "" else "+") .. tostring(p.Amount), h - 2, {
			LayoutOrder = 2,
			TextColor3 = KIND_COLORS[p.Kind],
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, h),
			ZIndex = 7,
		})
		amount:SetAttribute("NoFit", true)
	end
	local bar, setBar = Cartoon.Bar(card, GOLD, {
		Name = "Timer",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -7),
		Size = UDim2.new(1, -10, 0, 24),
		ZIndex = 6,
	})
	local barText = Cartoon.Text(bar, "", 14, {
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		TextScaled = true,
		ZIndex = 8,
	})
	local check = Cartoon.Icon(card, "Check", 50, {
		Name = "Check",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 10, 0, 66),
		Rotation = -10,
		ZIndex = 9,
	})
	check.Visible = false
	if i == #GIFTS then
		Cartoon.Sticker(card, "BIG!", Cartoon.PINK, 40, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -4, 0, 40),
			Rotation = 14,
			ZIndex = 10,
		})
	end
	local tile: Tile = {
		Card = card,
		Scale = scale,
		Rays = burst,
		Box = box,
		Check = check,
		Bar = bar,
		SetBar = setBar,
		BarText = barText,
		State = "",
	}
	card.Activated:Connect(function()
		task.spawn(RetentionUI.ClaimGift, i)
	end)
	return tile
end

local function setState(tile: Tile, state: string)
	if tile.State == state then
		return
	end
	tile.State = state
	tile.Card.ImageColor3 = LOOK[state]
	tile.Rays.Visible = state == "Ready"
	tile.Check.Visible = state == "Done"
	tile.Box.ImageTransparency = if state == "Done" then 0.55 else 0
	tile.Box.Rotation = 0
	tile.Bar.Visible = state ~= "Done"
	tile.Scale.Scale = if state == "Next" or state == "Ready" then 1.06 else 1
	if state == "Ready" then
		tile.SetBar(1)
		tile.BarText.Text = "CLAIM!"
	end
end

local function refreshGifts()
	local played, claimed = giftClock()
	if not played or not claimed then
		playedText.Text = ""
		return
	end
	playedText.Text = `Played today: {math.floor(played / 60)} min`
	local nextShown = false
	for i, tile in tiles do
		local need = GIFTS[i].Minutes * 60
		if i <= claimed then
			setState(tile, "Done")
		elseif played >= need - 6 then
			setState(tile, "Ready")
		else
			setState(tile, if nextShown then "Later" else "Next")
			nextShown = true
			tile.SetBar(played / need)
			tile.BarText.Text = clock(need - played)
		end
	end
end

-- a prize line floating up from a gift box
local function floatUp(from: GuiObject, text: string, color: Color3, delay: number)
	task.delay(delay, function()
		if not gui.Enabled then
			return
		end
		local at = from.AbsolutePosition + from.AbsoluteSize / 2 - body.AbsolutePosition
		local fit = panel:FindFirstChild("Fit") :: UIScale?
		local s = if fit then fit.Scale else 1
		local l = Cartoon.TitleText(body, text, 22, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(at.X / s, at.Y / s),
			Size = UDim2.fromOffset(220, 30),
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 20,
		})
		l:SetAttribute("NoFit", true)
		TweenService:Create(l, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(at.X / s, at.Y / s - 90),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
		task.delay(1.4, function()
			l:Destroy()
		end)
	end)
end

function RetentionUI.ClaimGift(i: number?)
	local played, claimed = giftClock()
	if giftBusy or not played or not claimed then
		return
	end
	local index = claimed + 1
	local gift = GIFTS[index]
	if not gift then
		NotifyUI.Toast("That's every gift for today! Come back tomorrow.", "Info")
		return
	end
	if i and i <= claimed then
		NotifyUI.Toast("You already opened this one!", "Info")
		return
	end
	-- (a box that isn't ready yet only says so; a ready one opens the gifts in order)
	local tapped = GIFTS[i or index] or gift
	if played < gift.Minutes * 60 - 6 or played < tapped.Minutes * 60 - 6 then
		NotifyUI.Toast("Keep playing! This gift opens when its timer runs out.", "Info")
		local t = tiles[i or index]
		if t then
			t.Card.Rotation = 4
			TweenService:Create(t.Card, TweenInfo.new(0.4, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
		end
		return
	end
	giftBusy = true
	local tile = tiles[index]
	-- shake harder and harder
	for k = 1, 7 do
		tile.Box.Rotation = (if k % 2 == 0 then -1 else 1) * (4 + k * 2)
		task.wait(0.05)
	end
	tile.Box.Rotation = 0
	local ok, res = pcall(function()
		return Net.Get("Retention"):InvokeServer("ClaimGift")
	end)
	if not ok or type(res) ~= "table" or not res.Ok then
		giftBusy = false
		NotifyUI.Toast(if ok and type(res) == "table" and res.Message then res.Message else "Connection hiccup. Try again.", "Warning")
		return
	end
	-- pop! the box jumps, the rays flare, the prizes float up and the check stamps on
	Sfx.Fx("RareDrop", nil, 1, 1.05)
	tile.Box.Size = UDim2.fromOffset(86, 86)
	TweenService:Create(tile.Box, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(60, 60) }):Play()
	tile.Rays.Size = UDim2.fromOffset(170, 170)
	tile.Rays.ImageTransparency = 0
	TweenService:Create(tile.Rays, TweenInfo.new(0.5), { Size = UDim2.fromOffset(120, 120), ImageTransparency = 0.25 }):Play()
	for k, p in prizes(gift) do
		floatUp(tile.Card, `+{p.Amount} {KIND_NAMES[p.Kind]}`, KIND_COLORS[p.Kind], (k - 1) * 0.3)
	end
	task.wait(0.4)
	player:SetAttribute("GiftClaimed", index) -- (the server sets it too; this just stamps it now)
	refreshGifts()
	tile.Check.Size = UDim2.fromOffset(90, 90)
	TweenService:Create(tile.Check, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(50, 50) }):Play()
	Sfx.Fx("Reward", nil, 1, 1.2)
	giftBusy = false
end

---------------------------------------------------------------------------------------------------
-- free crate

local function resetCrate()
	crate.Rotation = 0
	crate.Visible = true
	crate.Size = UDim2.fromOffset(CHEST, CHEST)
	crate.Position = UDim2.fromOffset(CHEST_X, CHEST_Y)
	crate.ImageTransparency = 0
	rays.ImageTransparency = 0.55
	rays.Rotation = 0
	rays.Size = UDim2.fromOffset(170, 170)
end

local function clearRewards()
	for _, c in rewardList:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function refreshCrate()
	if busy then
		return
	end
	local l = crateLeft()
	if l <= 0 then
		if #rewardList:GetChildren() > 1 then
			-- a new crate came in while the pop-up was open: clear the old rewards, close the chest
			clearRewards()
			resetCrate()
		end
		status.Text = "Your free crate is ready!"
		status.TextColor3 = GOLD
		openBtn.Visible = true
	else
		status.Text = if l == math.huge then "Loading..." else `Next free crate in {duration(l)}`
		status.TextColor3 = CREAM
		openBtn.Visible = false
	end
end

local function addReward(line, i: number)
	local color = KIND_COLORS[line.Kind] or CREAM
	local rare = line.Rare == true
	local row = Cartoon.Card(rewardList, if rare then Color3.fromRGB(95, 170, 60) else Color3.fromRGB(107, 59, 38), {
		Name = "Reward",
		LayoutOrder = i,
		SliceScale = 0.22,
		ZIndex = 5,
	})
	Cartoon.Icon(row, KIND_ICONS[line.Kind] or "Gift", 26, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), ZIndex = 6 })
	local text = Cartoon.Text(row, (if rare then "WOW! " else "+ ") .. line.Text, 15, {
		TextColor3 = if rare then Color3.fromRGB(255, 250, 200) else color,
		Position = UDim2.fromOffset(34, 0),
		Size = UDim2.new(1, -40, 1, 0),
		TextScaled = true,
		ZIndex = 6,
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 15
	cap.Parent = text
	local scale = Instance.new("UIScale")
	scale.Scale = 1.8
	scale.Parent = row
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	if rare then
		Cartoon.Shine(row, 2, 12)
	end
	Sfx.Fx(if rare then "RareDrop" else "Reward", nil, 1, 1 + i * 0.06)
end

local function openCrate()
	if busy or crateLeft() > 0 then
		return
	end
	busy = true
	openBtn.Visible = false
	status.Text = "Opening..."
	-- shake harder and harder
	for k = 1, 8 do
		crate.Rotation = (if k % 2 == 0 then -1 else 1) * (2 + k)
		task.wait(0.06 + 0.01 * (8 - k))
	end
	crate.Rotation = 0
	local ok, res = pcall(function()
		return Net.Get("Retention"):InvokeServer("ClaimCrate")
	end)
	if not ok or type(res) ~= "table" or not res.Ok then
		busy = false
		NotifyUI.Toast(if ok and type(res) == "table" and res.Message then res.Message else "Connection hiccup. Try again.", "Warning")
		refreshCrate()
		return
	end
	-- pop! the chest jumps, the rays flare and the rewards fly out
	TweenService:Create(crate, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(88, 88), Position = UDim2.fromOffset(CHEST_X, CHEST_Y - 14) }):Play()
	TweenService:Create(rays, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageTransparency = 0.15, Size = UDim2.fromOffset(200, 200), Rotation = 25 }):Play()
	status.Text = "FREE SUPPLY CRATE!"
	status.TextColor3 = GOLD
	for i, line in res.Rewards or {} do
		task.wait(0.35)
		addReward(line, i)
	end
	task.wait(0.6)
	busy = false
	refreshCrate()
end

---------------------------------------------------------------------------------------------------

local function refresh()
	refreshGifts()
	refreshCrate()
end

function RetentionUI.OpenCrate()
	clearRewards()
	resetCrate()
	refresh()
	gui.Enabled = true
	State.SetMouseFree("Rewards", true) -- (so PC players can click the boxes)
	Cartoon.PopIn(panel, 0.6)
end
RetentionUI.Open = RetentionUI.OpenCrate

function RetentionUI.Close()
	if not busy and not giftBusy then
		gui.Enabled = false
		State.SetMouseFree("Rewards", false)
	end
end

function RetentionUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Crate"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 45
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local dim = Instance.new("TextButton")
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.Size = UDim2.fromScale(1, 1)
	dim.Parent = gui
	dim.Activated:Connect(RetentionUI.Close)

	local win = Cartoon.Window({
		Parent = gui,
		Name = "Crate",
		Width = W,
		Height = H,
		Color = Color3.fromRGB(240, 165, 35),
		Title = "FREE REWARDS!",
		Subtitle = "Keep playing to open every gift! New gifts every day.",
		Icon = "Gift",
		OnClose = RetentionUI.Close,
	})
	panel = win.Frame
	panel.Active = true
	local slab = panel:FindFirstChild("Slab")
	if slab and slab:IsA("GuiObject") then
		slab.Active = true -- (a click on the frame doesn't fall through to the dim and close it)
	end
	body = win.Body

	-- PLAYTIME GIFTS ------------------------------------------------------------------------------
	Cartoon.Ribbon(body, "PLAYTIME GIFTS", Cartoon.PINK, {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.fromOffset(250, 40),
		ZIndex = 6,
	})
	-- (a clock + "Played today: 12 min", hugging the right edge)
	local played = Instance.new("Frame")
	played.Name = "Played"
	played.BackgroundTransparency = 1
	played.AnchorPoint = Vector2.new(1, 0)
	played.Position = UDim2.new(1, -16, 0, 10)
	played.Size = UDim2.fromOffset(320, 30)
	played.ZIndex = 5
	played.Parent = body
	local pl = Instance.new("UIListLayout")
	pl.FillDirection = Enum.FillDirection.Horizontal
	pl.HorizontalAlignment = Enum.HorizontalAlignment.Right
	pl.VerticalAlignment = Enum.VerticalAlignment.Center
	pl.SortOrder = Enum.SortOrder.LayoutOrder
	pl.Padding = UDim.new(0, 6)
	pl.Parent = played
	Cartoon.Icon(played, "Clock", 28, { LayoutOrder = 1, ZIndex = 5 })
	playedText = Cartoon.Text(played, "", 18, {
		LayoutOrder = 2,
		TextColor3 = GOLD,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 24),
		ZIndex = 5,
	})
	local row = Instance.new("Frame")
	row.Name = "Gifts"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(8, 52)
	row.Size = UDim2.new(1, -16, 0, TILE_H + 12)
	row.ZIndex = 4
	row.Parent = body
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = row
	for i, gift in GIFTS do
		tiles[i] = buildTile(row, i, gift)
	end

	-- FREE CRATE -----------------------------------------------------------------------------------
	local crateCard = Cartoon.Card(body, Color3.fromRGB(79, 44, 29), {
		Name = "CrateCard",
		Position = UDim2.fromOffset(10, 236),
		Size = UDim2.new(1, -20, 0, 172),
		SliceScale = 0.3,
		ZIndex = 3,
	})
	rays = Cartoon.Burst(crateCard, GOLD, 170, { Position = UDim2.fromOffset(CHEST_X, CHEST_Y), ImageTransparency = 0.55, ZIndex = 4 })
	crate = Cartoon.Icon(crateCard, "Chest", CHEST, {
		Name = "Chest",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(CHEST_X, CHEST_Y),
		ZIndex = 5,
	})
	Cartoon.Sticker(crateCard, "MAYBE AN EGG!", Cartoon.PINK, 64, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(CHEST_X + 58, 30),
		Rotation = 10,
		ZIndex = 8,
	})
	Cartoon.TitleText(crateCard, "FREE CRATE", 24, {
		Position = UDim2.fromOffset(176, 12),
		Size = UDim2.new(1, -190, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
	})
	Cartoon.Text(crateCard, `A free crate every {Quests.FreeCrate.Hours} hours, even while you're away!`, 14, {
		TextColor3 = Color3.fromRGB(230, 205, 175),
		Position = UDim2.fromOffset(176, 40),
		Size = UDim2.new(1, -190, 0, 18),
		ZIndex = 5,
	})
	status = Cartoon.Text(crateCard, "", 18, {
		Position = UDim2.fromOffset(176, 64),
		Size = UDim2.new(1, -420, 0, 24),
		ZIndex = 5,
	})
	rewardList = Instance.new("Frame")
	rewardList.Name = "Rewards"
	rewardList.BackgroundTransparency = 1
	rewardList.Position = UDim2.fromOffset(176, 96)
	rewardList.Size = UDim2.new(1, -190, 0, 66)
	rewardList.ZIndex = 5
	rewardList.Parent = crateCard
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(170, 30)
	grid.CellPadding = UDim2.fromOffset(6, 5)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = rewardList

	local b = Cartoon.GlossButton({
		Parent = crateCard,
		Name = "Open",
		Text = "OPEN IT!",
		Icon = "Gift",
		Color = Cartoon.GREEN,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -18, 0.5, 6),
		Size = UDim2.fromOffset(220, 62),
		TextSize = 28,
		ZIndex = 6,
	})
	openBtn = b
	Cartoon.Shine(openBtn, 2.4, 16)
	openBtn.Activated:Connect(function()
		task.spawn(openCrate)
	end)

	-- the window's little animations (only while it's open): timers, spinning rays, wiggling boxes
	task.spawn(function()
		local t = 0
		while true do
			task.wait(0.1)
			if gui.Enabled then
				t += 1
				if t % 5 == 0 then
					refresh()
				end
				for _, tile in tiles do
					if tile.State == "Ready" then
						tile.Rays.Rotation = (tile.Rays.Rotation + 4) % 360
					end
				end
				if t % 14 == 0 and not giftBusy then
					for _, tile in tiles do
						if tile.State == "Ready" then
							tile.Box.Rotation = -14
							TweenService:Create(tile.Box, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
						end
					end
				end
				if crateLeft() <= 0 and not busy then
					rays.Rotation = (rays.Rotation + 2) % 360
				end
			end
		end
	end)

	-- phones: the side column (and its GIFTS tile) is hidden there, so a GIFTS button sits left of the
	-- day dial: a countdown to the next free thing, green "FREE!" + a wiggle when one is ready
	task.spawn(function()
		local Device = require(Controllers.Device)
		local playerGui = player:WaitForChild("PlayerGui")
		local dial
		repeat
			task.wait(1)
			dial = playerGui:FindFirstChild("PhaseDial", true)
		until dial
		local chip = Cartoon.Card(dial, LOOK.Later, {
			Name = "GiftsButton",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(0, -14, 0.5, 0),
			Size = UDim2.fromOffset(104, 44),
			SliceScale = 0.3,
			ZIndex = 3,
		}, true) :: any
		local icon = Cartoon.Icon(chip, "Gift", 38, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, -2), ZIndex = 4 })
		local label = Cartoon.Text(chip, "GIFTS", 15, {
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(40, 0),
			Size = UDim2.new(1, -46, 1, 0),
			ZIndex = 4,
		})
		chip.Activated:Connect(RetentionUI.OpenCrate)
		local t = 0
		while chip.Parent do
			chip.Visible = Device.IsMobile()
			if chip.Visible then
				local l = RetentionUI.NextLeft()
				local ready = l <= 0
				chip.ImageColor3 = if ready then LOOK.Ready else LOOK.Later
				label.Text = if ready then "FREE!" elseif l == math.huge then "GIFTS" else clock(l)
				t += 1
				if ready and t % 3 == 0 then
					icon.Rotation = -14
					TweenService:Create(icon, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
				end
			end
			task.wait(1)
		end
	end)

	-- heads-ups: once per gift when it's ready, and the first time each session the crate is ready
	task.spawn(function()
		local Device = require(Controllers.Device)
		local toldGift, toldCrate = 0, false
		while true do
			task.wait(3)
			local where = if Device.IsMobile() then "at the top" else "on the left"
			local played, claimed = giftClock()
			local g = claimed and GIFTS[claimed + 1]
			if played and g and played >= g.Minutes * 60 - 6 and toldGift ~= claimed + 1 then
				toldGift = claimed + 1
				if not gui.Enabled then
					NotifyUI.Toast(`A GIFT is ready! Tap GIFTS {where}. ({claimed + 1}/{#GIFTS})`, "Reward")
				end
			end
			if not toldCrate and crateLeft() <= 0 then
				toldCrate = true
				if not gui.Enabled then
					NotifyUI.Toast(`Your FREE CRATE is ready! Tap GIFTS {where}.`, "Reward")
				end
			end
		end
	end)
end

return RetentionUI
