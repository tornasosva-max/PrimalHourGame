-- RetentionUI (v99): the free supply crate pop-up (HUD "CRATE" tile). Every Quests.FreeCrate.Hours of
-- real time you can open one: it shakes, the lid pops off and the rewards fly out one by one.
-- Player attribute CrateReadyAt (unix time, set by RetentionService) says when the next one is ready.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local Quests = require(Shared.Config.Quests)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local UIKit = require(UI.UIKit)
local NotifyUI = require(UI.NotifyUI)
local Sfx = require(Controllers.SfxController)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local RetentionUI = {}

local WOOD = Color3.fromRGB(150, 100, 55)
local WOOD_DARK = Color3.fromRGB(95, 60, 30)
local GOLD = Color3.fromRGB(255, 205, 70)
local KIND_COLORS = {
	Credits = Color3.fromRGB(255, 215, 90),
	Amber = Color3.fromRGB(255, 160, 40),
	FossilShards = Color3.fromRGB(170, 220, 255),
	Egg = Color3.fromRGB(150, 235, 110),
}

local gui: ScreenGui
local panel: Frame
local crate: Frame
local lid: Frame
local status: TextLabel
local openBtn: TextButton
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

local function plank(parent: Instance, y: number, h: number, color: Color3)
	local p = Instance.new("Frame")
	p.BorderSizePixel = 0
	p.BackgroundColor3 = color
	p.Position = UDim2.new(0, 0, y, 0)
	p.Size = UDim2.new(1, 0, h, 0)
	p.Parent = parent
	return p
end

local function buildCrate(parent: Instance)
	crate = Instance.new("Frame")
	crate.AnchorPoint = Vector2.new(0.5, 1)
	crate.Position = UDim2.new(0.5, 0, 0, 200)
	crate.Size = UDim2.fromOffset(150, 110)
	crate.BackgroundColor3 = WOOD
	crate.Parent = parent
	UIKit.Corner(crate, 6)
	UIKit.Stroke(crate, WOOD_DARK, 3, 0)
	for _, y in { 0.32, 0.64 } do
		plank(crate, y, 0.04, WOOD_DARK)
	end
	-- diagonal brace
	local brace = Instance.new("Frame")
	brace.AnchorPoint = Vector2.new(0.5, 0.5)
	brace.Position = UDim2.fromScale(0.5, 0.5)
	brace.Size = UDim2.new(1.15, 0, 0, 10)
	brace.Rotation = -33
	brace.BackgroundColor3 = WOOD_DARK
	brace.BorderSizePixel = 0
	brace.Parent = crate
	-- a big painted "?" badge
	local badge = UIKit.Label({ Text = "?", FontFace = Theme.Display, TextSize = 40, TextColor3 = GOLD, TextStrokeTransparency = 0, TextStrokeColor3 = Color3.fromRGB(60, 30, 0), TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(70, 40, 18), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(52, 52), ZIndex = 3, Parent = crate })
	UIKit.Corner(badge, 26)
	UIKit.Stroke(badge, GOLD, 2.5, 0)

	lid = Instance.new("Frame")
	lid.AnchorPoint = Vector2.new(0.5, 1)
	lid.Position = UDim2.new(0.5, 0, 0, 92)
	lid.Size = UDim2.fromOffset(166, 26)
	lid.BackgroundColor3 = WOOD:Lerp(Color3.new(1, 1, 1), 0.08)
	lid.ZIndex = 4
	lid.Parent = parent
	UIKit.Corner(lid, 6)
	UIKit.Stroke(lid, WOOD_DARK, 3, 0)
end

local function resetCrate()
	crate.Rotation = 0
	crate.Visible = true
	lid.Position = UDim2.new(0.5, 0, 0, 92)
	lid.Rotation = 0
	lid.BackgroundTransparency = 0
end

local function refresh()
	if busy then
		return
	end
	local l = left()
	if l <= 0 then
		if #rewardList:GetChildren() > 1 then
			-- a new crate came in while the pop-up was open: clear the old rewards, close the lid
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
		status.TextColor3 = Theme.Text
		openBtn.Visible = false
	end
end

local function addReward(line, i: number)
	local color = KIND_COLORS[line.Kind] or Theme.Text
	local row = UIKit.Label({
		Text = (if line.Rare then "★ " else "+ ") .. line.Text,
		FontFace = Theme.Display,
		TextSize = if line.Rare then 18 else 16,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.3,
		TextWrapped = true,
		LayoutOrder = i,
		Size = UDim2.new(1, 0, 0, if line.Rare then 40 else 24),
		TextTransparency = 1,
		Parent = rewardList,
	})
	local scale = Instance.new("UIScale")
	scale.Scale = 1.8
	scale.Parent = row
	TweenService:Create(row, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	Sfx.Fx(if line.Rare then "RareDrop" else "Reward", nil, 1, 1 + i * 0.06)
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
	-- pop!
	TweenService:Create(lid, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 90, 0, -10), Rotation = 40, BackgroundTransparency = 1 }):Play()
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
	l.Padding = UDim.new(0, 2)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = rewardList
	resetCrate()
	refresh()
	gui.Enabled = true
	panel.Size = UDim2.fromOffset(420, 420)
	local scale = panel:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = 0.6
		TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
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

	panel = UIKit.Panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 420), Parent = gui })
	UIKit.Stroke(panel, GOLD, 3, 0)
	panel.ClipsDescendants = true -- the lid flies off without leaving the panel
	Instance.new("UIScale").Parent = panel
	UIKit.Label({ Text = "FREE SUPPLY CRATE", FontFace = Theme.Display, TextSize = 24, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 28), Parent = panel })
	UIKit.Label({ Text = `A free crate every {Quests.FreeCrate.Hours} hours, even while you're offline. Might hold a DINO EGG!`, FontFace = Theme.MonoRegular, TextSize = 12, TextColor3 = Theme.TextDim, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(20, 44), Size = UDim2.new(1, -40, 0, 32), Parent = panel })
	local close = Instance.new("TextButton")
	close.Text = "X"
	close.FontFace = Theme.Display
	close.TextSize = 18
	close.TextColor3 = Theme.Text
	close.BackgroundColor3 = Theme.PanelLight
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 10)
	close.Size = UDim2.fromOffset(30, 30)
	close.Parent = panel
	UIKit.Corner(close, 15)
	close.Activated:Connect(RetentionUI.Close)

	local stage = Instance.new("Frame")
	stage.BackgroundTransparency = 1
	stage.Position = UDim2.fromOffset(0, 70)
	stage.Size = UDim2.new(1, 0, 0, 210)
	stage.Parent = panel
	buildCrate(stage)

	status = UIKit.Label({ Text = "", FontFace = Theme.Display, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 282), Size = UDim2.new(1, 0, 0, 22), Parent = panel })
	rewardList = Instance.new("Frame")
	rewardList.BackgroundTransparency = 1
	rewardList.Position = UDim2.fromOffset(20, 306)
	rewardList.Size = UDim2.new(1, -40, 0, 110)
	rewardList.Parent = panel

	openBtn = Instance.new("TextButton")
	openBtn.Text = "OPEN IT!"
	openBtn.FontFace = Theme.Display
	openBtn.TextSize = 22
	openBtn.TextColor3 = Color3.fromRGB(40, 24, 8)
	openBtn.BackgroundColor3 = GOLD
	openBtn.AnchorPoint = Vector2.new(0.5, 0)
	openBtn.Position = UDim2.new(0.5, 0, 0, 320)
	openBtn.Size = UDim2.fromOffset(200, 50)
	openBtn.Parent = panel
	UIKit.Corner(openBtn, 10)
	UIKit.Stroke(openBtn, Color3.new(1, 1, 1), 2, 0)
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
				NotifyUI.Toast("Your FREE SUPPLY CRATE is ready! Tap the CRATE button.", "Reward")
			end
		end
	end)
end

return RetentionUI
