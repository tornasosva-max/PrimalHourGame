-- CargoUI: the "cargo bag" readout (Amber + fossils you're carrying, not banked yet) and the
-- trader window you get at a camp or the outpost's Salvage Trader.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local WorldConfig = require(Shared.Config.World)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)

local player = Players.LocalPlayer

local CargoUI = {}

local gui: ScreenGui
local pill: Frame
local pillText: TextLabel
local window: Frame?

local function cargo()
	return {
		Amber = player:GetAttribute("CargoAmber") or 0,
		Fossils = player:GetAttribute("CargoFossils") or 0,
		Shards = player:GetAttribute("CargoShards") or 0,
		Value = player:GetAttribute("CargoValue") or 0,
	}
end

local barFill: Frame
local barText: TextLabel
local fossilText: TextLabel
local pillBase = 1
local pillShort = false -- phones: the short "FULL! GO SELL"
local function refreshPill()
	local c = cargo()
	local capA = player:GetAttribute("PackAmber") or 40
	local capF = player:GetAttribute("PackFossils") or 2
	local k = math.clamp(c.Amber / math.max(1, capA), 0, 1)
	local full = c.Amber >= capA or c.Fossils >= capF
	pill.Visible = true
	barFill.Size = UDim2.fromScale(k, 1)
	barFill.BackgroundColor3 = if full then Color3.fromRGB(230, 70, 60) elseif k > 0.75 then Color3.fromRGB(255, 190, 60) else Color3.fromRGB(255, 150, 30)
	barText.Text = `{c.Amber} / {capA}`
	local extra = `{c.Fossils} / {capF} fossils`
	if c.Value > 0 then
		extra ..= `  ·  ~{c.Value} CR`
	end
	fossilText.Text = if full then (if pillShort then "FULL! GO SELL" else "BAG FULL! SELL AT A TRADER") else extra
	fossilText.TextColor3 = if full then Color3.fromRGB(255, 150, 140) else Color3.new(1, 1, 1)
	-- little bump around the pill's own size (v112: it used to snap phones back to full size)
	local scale = pill:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = pillBase * 1.06
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = pillBase }):Play()
end
local function closeWindow()
	if window then
		window:Destroy()
		window = nil
		State.SetMouseFree("Trader", false)
	end
end

-- v141: the Salvage Trader is a big cartoon window: a row card per thing you carry (picture, count,
-- what it's worth) and big glossy buttons to cash in or sell.
local TRADER = Color3.fromRGB(175, 110, 55)
local ROW = Color3.fromRGB(107, 59, 38)
local GOLD_TEXT = Color3.fromRGB(255, 214, 110)

function CargoUI.OpenTrader()
	closeWindow()
	local Cartoon = require(UI.Cartoon)
	local c = cargo()
	local win = Cartoon.Window({
		Parent = gui,
		Name = "Trader",
		Width = 440,
		Height = 400,
		Color = TRADER,
		Title = "SALVAGE TRADER",
		Subtitle = "Turn what you found out there into Credits!",
		Icon = "Amber",
		OnClose = closeWindow,
	})
	local w = win.Frame
	window = w
	w.Active = true
	State.SetMouseFree("Trader", true)
	local body = win.Body

	local price = WorldConfig.Cargo.AmberSellPrice
	local fossilCr = math.max(0, c.Value - c.Amber * price)
	local function row(i: number, item: string, name: string, count: number, worth: string)
		local r = Cartoon.Card(body, ROW, {
			Name = item,
			Position = UDim2.fromOffset(12, 12 + (i - 1) * 50),
			Size = UDim2.new(1, -24, 0, 44),
			SliceScale = 0.24,
			ZIndex = 3,
		})
		Cartoon.Icon(r, item, 34, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), ZIndex = 4 })
		Cartoon.Text(r, name, 15, { Position = UDim2.fromOffset(50, 0), Size = UDim2.new(0.42, -50, 1, 0), ZIndex = 4 })
		Cartoon.Text(r, `x{count}`, 20, {
			TextXAlignment = Enum.TextXAlignment.Left,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0.42, 0, 0.5, 0),
			Size = UDim2.new(0.18, 0, 0, 26),
			TextColor3 = if count > 0 then Color3.new(1, 1, 1) else Color3.fromRGB(170, 150, 140),
			ZIndex = 4,
		})
		Cartoon.Text(r, worth, 13, {
			TextColor3 = GOLD_TEXT,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 0),
			Size = UDim2.new(0.4, -12, 1, 0),
			ZIndex = 4,
		})
	end
	row(1, "Fossil", "FOSSILS", c.Fossils, if c.Fossils > 0 then `{fossilCr} CR` else "-")
	row(2, "Amber", "AMBER", c.Amber, if c.Amber > 0 then `keep it, or {c.Amber * price} CR` else "-")
	row(3, "Shard", "SHARDS", c.Shards, if c.Shards > 0 then "go in your bank" else "-")

	local empty = c.Amber <= 0 and c.Fossils <= 0 and c.Shards <= 0
	if empty then
		Cartoon.BodyText(body, "Your bag is empty! Dig fossils, mine Amber and loot dinos out in the valley, then bring it all back here.", 16, {
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(20, 166),
			Size = UDim2.new(1, -40, 0, 80),
			ZIndex = 3,
		})
	else
		local cash = Cartoon.GlossButton({
			Parent = body,
			Name = "CashIn",
			Text = "CASH IN: FOSSILS TO CR, KEEP AMBER",
			Color = Cartoon.GOLD,
			Position = UDim2.fromOffset(12, 166),
			Size = UDim2.new(1, -24, 0, 44),
			TextSize = 16,
			ZIndex = 4,
		})
		cash.Activated:Connect(function()
			local res = ShopKit.Invoke("Trader", "CashIn")
			if res.Ok then
				closeWindow()
			end
		end)
		local sell = Cartoon.GlossButton({
			Parent = body,
			Name = "SellAll",
			Text = `SELL EVERYTHING: {c.Value} CR`,
			Color = Cartoon.GREEN,
			Position = UDim2.fromOffset(12, 216),
			Size = UDim2.new(1, -24, 0, 44),
			TextSize = 16,
			ZIndex = 4,
		})
		Cartoon.Shine(sell, 3.5, 14)
		sell.Activated:Connect(function()
			local res = ShopKit.Invoke("Trader", "SellAll")
			if res.Ok then
				closeWindow()
			end
		end)
	end
	local leave = Cartoon.GlossButton({
		Parent = body,
		Name = "Leave",
		Text = "LEAVE",
		Color = Color3.fromRGB(128, 114, 106),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(150, 32),
		TextSize = 15,
		ZIndex = 4,
	})
	leave.Activated:Connect(closeWindow)
	Cartoon.PopIn(w)
end

-- v154: your own dropped bag gets a big "YOUR BAG" marker you can see from far away (through walls),
-- with the distance and how long it stays, so you can run back and pick it up.
local function markOwnBag(m: Instance)
	if not m:IsA("Model") or m.Name ~= "CargoSatchel" then
		return
	end
	if m:GetAttribute("BagOwnerId") ~= player.UserId then
		return
	end
	local bag = m.PrimaryPart or m:FindFirstChild("Bag")
	if not bag then
		return
	end
	local Cartoon = require(UI.Cartoon)
	local board = Instance.new("BillboardGui")
	board.Name = "PH_YourBag"
	board.Adornee = bag
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.Size = UDim2.fromOffset(150, 74)
	board.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	board.MaxDistance = 2000
	board.ResetOnSpawn = false
	board.Parent = gui
	local icon = Cartoon.Icon(board, "Backpack", 38, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0) })
	local text = Cartoon.Text(board, "YOUR BAG", 16, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 18), TextColor3 = Color3.fromRGB(255, 200, 80) })
	local sub = Cartoon.Text(board, "", 13, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 16) })
	task.spawn(function()
		local t = 0
		while m.Parent and board.Parent do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local dist = if root then math.floor((root.Position - bag.Position).Magnitude) else 0
			local left = math.max(0, math.floor((m:GetAttribute("GoneAt") or 0) - workspace:GetServerTimeNow()))
			sub.Text = `{dist} m  ·  {left // 60}:{string.format("%02d", left % 60)}`
			-- a little bob so it catches the eye
			t += 1
			icon.Position = UDim2.new(0.5, 0, 0, if t % 2 == 0 then 0 else -3)
			text.TextColor3 = if left < 30 then Color3.fromRGB(255, 110, 90) else Color3.fromRGB(255, 200, 80)
			task.wait(0.5)
		end
		board:Destroy()
	end)
end

function CargoUI.Init()
	-- prompts tagged with your own OwnerId (the "Revive" prompt on your own downed body) are hidden
	-- for you. (v154: your dropped bag is NOT: you can pick it back up.)
	local me = game:GetService("Players").LocalPlayer.UserId
	local function hideOwn(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst:GetAttribute("OwnerId") == me then
			inst.Enabled = false
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then
			task.defer(hideOwn, d)
		end
	end)
	for _, d in workspace:GetDescendants() do
		hideOwn(d)
	end

	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Cargo"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.Parent = player:WaitForChild("PlayerGui")

	workspace.ChildAdded:Connect(function(c)
		if c.Name == "CargoSatchel" then
			task.defer(markOwnBag, c)
		end
	end)
	for _, c in workspace:GetChildren() do
		markOwnBag(c)
	end

	-- v104: a leather-brown slab with a backpack medallion, an amber row (amber picture + bar) and
	-- a fossil row (fossil picture + count).
	local Cartoon = require(UI.Cartoon)
	local Icons = require(Shared.Config.Icons)
	pill = Instance.new("Frame")
	pill.Name = "BackpackPill"
	pill.BackgroundTransparency = 1
	pill.AnchorPoint = Vector2.new(1, 0)
	pill.Position = UDim2.new(1, -16, 0, 96)
	pill.Size = UDim2.fromOffset(250, 70)
	pill.Visible = false
	pill.Parent = gui
	-- v141: a glossy leather card
	Cartoon.Card(pill, Color3.fromRGB(150, 95, 55), {
		Name = "Slab",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(1, -22, 1, -4),
		SliceScale = 0.3,
		ZIndex = 1,
	})
	local medal = Cartoon.ItemMedal(pill, 60, Color3.fromRGB(150, 95, 55), "Backpack")
	medal.AnchorPoint = Vector2.new(0, 0.5)
	medal.Position = UDim2.new(0, -6, 0.5, 0)
	local function miniIcon(id: string, y: number)
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromOffset(22, 22)
		img.Position = UDim2.fromOffset(60, y)
		img.ZIndex = 4
		Icons.ItemImage(img, id)
		img.Parent = pill
		return img
	end
	local pillScale = Instance.new("UIScale")
	pillScale.Parent = pill
	local Device = require(script.Parent.Parent.Controllers.Device)
	local mobilePill = Device.IsMobile()
	pillShort = mobilePill
	if not mobilePill then
		-- v163 PC: the same size as the rest of the HUD
		local function fit()
			pillBase = Device.HudScale()
			pillScale.Scale = pillBase
		end
		fit()
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	if mobilePill then
		-- phones: left side, right under the stats panel (clear of the action buttons on the right).
		-- v112: about half size (it took a third of a small phone's width); the rows get bigger
		-- numbers and no title below, so it stays readable when shrunk.
		pill.AnchorPoint = Vector2.new(0, 0)
		local function fit()
			local h = workspace.CurrentCamera.ViewportSize.Y
			pillBase = 0.42 * math.clamp(h / 340, 1, 1.6) -- (v149: was 0.56, still too big on phones)
			pillScale.Scale = pillBase
		end
		fit()
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
		game:GetService("RunService").Heartbeat:Connect(function()
			local hud = player.PlayerGui:FindFirstChild("PH_HUD")
			local vitals = hud and hud:FindFirstChild("Root") and hud.Root:FindFirstChild("Vitals")
			local dino = player.PlayerGui:FindFirstChild("PH_DinoHUD")
			local anchor = if dino and dino.Enabled then dino:FindFirstChildWhichIsA("Frame") else vitals
			if anchor and anchor:IsA("GuiObject") then
				-- both guis measure from below the top bar, so the bottom edge maps straight across
				local bottom = anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y
				pill.Position = UDim2.fromOffset(8, bottom + 4)
			end
		end)
	end
	local pillTitle = Cartoon.Text(pill, "BACKPACK", 12, { TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 225, 180), Position = UDim2.fromOffset(62, 4), Size = UDim2.new(1, -74, 0, 14), ZIndex = 4 })
	local amberIcon = miniIcon("Amber", 19)
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Cartoon.INK
	track.BackgroundTransparency = 0.15
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(86, 22)
	track.Size = UDim2.new(1, -98, 0, 16)
	track.ZIndex = 4
	track.Parent = pill
	UIKit.Corner(track, 8)
	UIKit.Stroke(track, Cartoon.INK, 2, 0)
	barFill = Instance.new("Frame")
	barFill.BorderSizePixel = 0
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.ZIndex = 5
	barFill.Parent = track
	UIKit.Corner(barFill, 8)
	local gloss = Instance.new("UIGradient")
	gloss.Rotation = 90
	gloss.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
	gloss.Parent = barFill
	barText = Cartoon.Text(track, "", 12, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 6 })
	local fossilIcon = miniIcon("Fossil", 43)
	fossilText = Cartoon.Text(pill, "", 12, { TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(88, 46), Size = UDim2.new(1, -100, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
	if mobilePill then
		pillTitle.Visible = false
		amberIcon.Size = UDim2.fromOffset(26, 26)
		amberIcon.Position = UDim2.fromOffset(58, 6)
		track.Position = UDim2.fromOffset(88, 8)
		track.Size = UDim2.new(1, -98, 0, 22)
		barText.TextSize = 18
		fossilIcon.Size = UDim2.fromOffset(26, 26)
		fossilIcon.Position = UDim2.fromOffset(58, 38)
		fossilText.TextSize = 18
		fossilText.Position = UDim2.fromOffset(88, 38)
		fossilText.Size = UDim2.new(1, -96, 0, 26)
	end
	for _, attr in { "CargoAmber", "CargoFossils", "CargoShards", "PackAmber", "PackFossils" } do
		player:GetAttributeChangedSignal(attr):Connect(refreshPill)
	end	refreshPill()
	-- v159: it's a Ranger thing: a dino doesn't see the backpack (unless there's still cargo in it)
	game:GetService("RunService").Heartbeat:Connect(function()
		local ch = player.Character
		local k = cargo()
		pill.Visible = not (ch and ch:GetAttribute("IsDino") == true) or k.Amber > 0 or k.Fossils > 0 or k.Shards > 0
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local node = prompt.Parent
		while node and node ~= workspace do
			if CollectionService:HasTag(node, "Trader") then
				CargoUI.OpenTrader()
				return
			end
			node = node.Parent
		end
	end)
	-- walk away and the window closes
	game:GetService("RunService").Heartbeat:Connect(function()
		if window and player:GetAttribute("InSafeZone") ~= true then
			closeWindow()
		end
	end)
end

return CargoUI
