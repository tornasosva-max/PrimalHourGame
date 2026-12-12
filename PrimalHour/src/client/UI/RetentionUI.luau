-- RetentionUI (v99): the free supply crate pop-up (HUD "CRATE" tile). Every Quests.FreeCrate.Hours of
-- real time you can open one: it shakes, bursts open and the rewards fly out one by one.
-- Player attribute CrateReadyAt (unix time, set by RetentionService) says when the next one is ready.
-- v141: cartoon look: a gold stone window, a big treasure chest on sun rays, a glossy OPEN IT! button
-- and each reward on its own little card with its picture.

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

local W, H = 440, 440

local gui: ScreenGui
local panel: Frame
local crate: ImageLabel
local rays: ImageLabel
local status: TextLabel
local openBtn: ImageButton
local rewardList: Frame
local busy = false

local function readyAt(): number?
	local at = player:GetAttribute("CrateReadyAt")
	return if type(at) == "number" then at else nil
end

local function left(): number
	local at = readyAt()
	return if at then at - workspace:GetServerTimeNow() else math.huge
end

local function duration(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%dh %02dm %02ds", sec // 3600, (sec % 3600) // 60, sec % 60)
end

local CRATE_Y = 92

local function buildCrate(parent: Instance)
	rays = Cartoon.Burst(parent, GOLD, 210, { Position = UDim2.new(0.5, 0, 0, CRATE_Y), ImageTransparency = 0.55, ZIndex = 3 })
	crate = Cartoon.Icon(parent, "Chest", 140, {
		Name = "Chest",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, CRATE_Y),
		ZIndex = 4,
	})
end

local function resetCrate()
	crate.Rotation = 0
	crate.Visible = true
	crate.Size = UDim2.fromOffset(140, 140)
	crate.Position = UDim2.new(0.5, 0, 0, CRATE_Y)
	crate.ImageTransparency = 0
	rays.ImageTransparency = 0.55
	rays.Rotation = 0
	rays.Size = UDim2.fromOffset(210, 210)
end

local function refresh()
	if busy then
		return
	end
	local l = left()
	if l <= 0 then
		if #rewardList:GetChildren() > 1 then
			-- a new crate came in while the pop-up was open: clear the old rewards, close the chest
			for _, c in rewardList:GetChildren() do
				if c:IsA("GuiObject") then
					c:Destroy()
				end
			end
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
	local row = Cartoon.Card(rewardList, if rare then Color3.fromRGB(95, 170, 60) else Color3.fromRGB(86, 67, 57), {
		Name = "Reward",
		LayoutOrder = i,
		Size = UDim2.new(1, 0, 0, if rare then 38 else 30),
		SliceScale = 0.22,
		ZIndex = 4,
	})
	Cartoon.Icon(row, KIND_ICONS[line.Kind] or "Gift", if rare then 34 else 28, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), ZIndex = 5 })
	local text = Cartoon.Text(row, (if rare then "WOW! " else "+ ") .. line.Text, if rare then 17 else 15, {
		TextColor3 = if rare then Color3.fromRGB(255, 250, 200) else color,
		Position = UDim2.fromOffset(if rare then 46 else 40, 0),
		Size = UDim2.new(1, if rare then -54 else -48, 1, 0),
		TextScaled = true,
		ZIndex = 5,
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = if rare then 17 else 15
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

local function open()
	if busy or left() > 0 then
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
		refresh()
		return
	end
	-- pop! the chest jumps, the rays flare and the rewards fly out
	TweenService:Create(crate, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(104, 104), Position = UDim2.new(0.5, 0, 0, CRATE_Y - 22) }):Play()
	TweenService:Create(rays, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageTransparency = 0.15, Size = UDim2.fromOffset(240, 240), Rotation = 25 }):Play()
	status.Text = "FREE SUPPLY CRATE!"
	status.TextColor3 = GOLD
	for i, line in res.Rewards or {} do
		task.wait(0.35)
		addReward(line, i)
	end
	task.wait(0.6)
	busy = false
	refresh()
end

function RetentionUI.OpenCrate()
	rewardList:ClearAllChildren()
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 4)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = rewardList
	resetCrate()
	refresh()
	gui.Enabled = true
	Cartoon.PopIn(panel, 0.6)
end

function RetentionUI.Close()
	if not busy then
		gui.Enabled = false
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
		Title = "FREE CRATE!",
		Subtitle = `A free crate every {Quests.FreeCrate.Hours} hours, even while you're away!`,
		Icon = "Gift",
		OnClose = RetentionUI.Close,
	})
	panel = win.Frame
	panel.Active = true
	local body = win.Body

	local stage = Instance.new("Frame")
	stage.BackgroundTransparency = 1
	stage.Size = UDim2.new(1, 0, 0, 180)
	stage.ZIndex = 3
	stage.Parent = body
	buildCrate(stage)
	Cartoon.Sticker(stage, "MAYBE AN EGG!", Cartoon.PINK, 84, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -54, 0, 52),
		Rotation = 10,
		ZIndex = 8,
	})

	status = Cartoon.Text(body, "", 18, {
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 178),
		Size = UDim2.new(1, 0, 0, 24),
		ZIndex = 4,
	})
	rewardList = Instance.new("Frame")
	rewardList.BackgroundTransparency = 1
	rewardList.Position = UDim2.fromOffset(20, 206)
	rewardList.Size = UDim2.new(1, -40, 0, 140)
	rewardList.ZIndex = 4
	rewardList.Parent = body

	local b = Cartoon.GlossButton({
		Parent = body,
		Name = "Open",
		Text = "OPEN IT!",
		Icon = "Gift",
		Color = Cartoon.GREEN,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 268),
		Size = UDim2.fromOffset(240, 62),
		TextSize = 28,
		ZIndex = 5,
	})
	openBtn = b
	Cartoon.Shine(openBtn, 2.4, 16)
	openBtn.Activated:Connect(function()
		task.spawn(open)
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			if gui.Enabled then
				refresh()
			end
		end
	end)

	-- a heads-up the first time each session the crate is ready
	task.spawn(function()
		local told = false
		while not told do
			task.wait(5)
			if left() <= 0 then
				told = true
				NotifyUI.Toast("Your FREE CRATE is ready! Tap the CRATE button.", "Reward")
			end
		end
	end)
end

return RetentionUI
