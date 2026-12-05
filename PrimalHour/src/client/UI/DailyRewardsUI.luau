-- DailyRewardsUI: the "Daily Supply" window. Seven supply crates in a row (day 7 is the wide
-- Chronos Cache). Opens by itself on join when today's crate is unclaimed (after the loading
-- screen), and from the Quests app. Server: QuestService "ClaimStreak".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Config.Quests)
local Icons = require(Shared.Config.Icons)

local UI = script.Parent
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local DailyRewardsUI = {}

local GOLD = Color3.fromRGB(255, 196, 80)
local GOOD = Color3.fromRGB(120, 200, 90)
local CARD = Color3.fromRGB(28, 31, 25)

local gui: ScreenGui
local window: Frame
local row: Frame
local footer: TextLabel
local claimButton: TextButton
local busy = false

local function state()
	return {
		Day = player:GetAttribute("StreakDay") or 1,
		Count = player:GetAttribute("StreakCount") or 1,
		Claimable = player:GetAttribute("StreakClaimable") == true,
	}
end

local function text(props)
	local l = UIKit.Label(props)
	l.TextWrapped = true
	l.TextTruncate = Enum.TextTruncate.AtEnd
	return l
end

local function render()
	if not row then
		return
	end
	row:ClearAllChildren()
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = row

	local s = state()
	-- crates before today's are claimed; today's is claimable (or just claimed)
	for day, reward in Quests.Streak do
		local claimed = day < s.Day or (day == s.Day and not s.Claimable)
		local today = day == s.Day and s.Claimable
		local big = reward.Big == true
		local card = Instance.new("Frame")
		card.Name = "Day" .. day
		card.LayoutOrder = day
		card.Size = UDim2.new(if big then 0.215 else 0.115, 0, 1, 0)
		card.BackgroundColor3 = if today then Color3.fromRGB(46, 40, 26) else CARD
		card.BorderSizePixel = 0
		card.Parent = row
		UIKit.Corner(card, 6)
		local stroke = UIKit.Stroke(card, if today then Theme.Accent elseif big then GOLD else Theme.PanelLight, if today then 2 else 1, if today or big then 0 else 0.2)
		if today then
			TweenService:Create(stroke, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.6 }):Play()
		end
		-- header strip
		local head = Instance.new("Frame")
		head.BackgroundColor3 = if today then Theme.Accent elseif big then Color3.fromRGB(90, 70, 30) else Theme.PanelLight
		head.BorderSizePixel = 0
		head.Size = UDim2.new(1, 0, 0, 22)
		head.Parent = card
		UIKit.Corner(head, 6)
		text({ Text = `DAY {day}`, FontFace = Theme.Display, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = if today then Theme.Panel else Theme.Text, Size = UDim2.fromScale(1, 1), Parent = head })
		-- icon
		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 30)
		icon.Size = UDim2.fromOffset(if big then 64 else 48, if big then 64 else 48)
		icon.ImageColor3 = if claimed then Color3.fromRGB(120, 120, 110) else Color3.new(1, 1, 1)
		icon.Parent = card
		Icons.SkillImage(icon, reward.Icon)
		-- title + contents
		text({ Text = string.upper(reward.Title), FontFace = Theme.Display, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = if big then GOLD else Theme.Text, Position = UDim2.new(0, 4, 0, if big then 98 else 84), Size = UDim2.new(1, -8, 0, 14), Parent = card })
		text({ Text = reward.Text, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Theme.TextDim, Position = UDim2.new(0, 4, 0, if big then 114 else 100), Size = UDim2.new(1, -8, 0, 28), Parent = card })
		-- status
		text({
			Text = if claimed then "✓ CLAIMED" elseif today then "READY" else "LOCKED",
			FontFace = Theme.Mono,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = if claimed then GOOD elseif today then Theme.Accent else Theme.TextDim,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -6),
			Size = UDim2.new(1, 0, 0, 14),
			Parent = card,
		})
		if claimed then
			local shade = Instance.new("Frame")
			shade.BackgroundColor3 = Color3.new(0, 0, 0)
			shade.BackgroundTransparency = 0.55
			shade.BorderSizePixel = 0
			shade.Size = UDim2.fromScale(1, 1)
			shade.ZIndex = 0
			shade.Parent = card
			UIKit.Corner(shade, 6)
		end
	end

	if s.Claimable then
		claimButton.Text = `CLAIM DAY {s.Day}`
		claimButton.BackgroundColor3 = Theme.Accent
		claimButton.TextColor3 = Theme.Panel
		claimButton.AutoButtonColor = true
		footer.Text = "Log in every day to keep the streak. Miss a day and it restarts at day 1."
	else
		claimButton.Text = "CLAIMED TODAY"
		claimButton.BackgroundColor3 = Color3.fromRGB(60, 62, 56)
		claimButton.TextColor3 = Theme.TextDim
		claimButton.AutoButtonColor = false
		footer.Text = `Streak: {s.Count} day{if s.Count == 1 then "" else "s"}. Next supply crate tomorrow.`
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_DailySupply"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 40
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local dim = Instance.new("TextButton")
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.Size = UDim2.fromScale(1, 1)
	dim.Parent = gui

	window = UIKit.Panel({
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.9, 0, 0, 300),
		Parent = gui,
	})
	window.BackgroundTransparency = 0.04
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(940, 300)
	limit.Parent = window
	UIKit.Stroke(window, Theme.Accent, 1.5, 0.35)
	Instance.new("UIScale").Parent = window

	text({ Text = "DAILY SUPPLY", FontFace = Theme.Display, TextSize = 22, TextColor3 = Theme.Accent, Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -80, 0, 26), Parent = window })
	text({ Text = "CHRONOS LOGISTICS · FIELD RESUPPLY DROP", TextSize = 11, TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(18, 38), Size = UDim2.new(1, -80, 0, 14), Parent = window })

	local close = Instance.new("TextButton")
	close.Text = "X"
	close.FontFace = Theme.Display
	close.TextSize = 16
	close.TextColor3 = Theme.Text
	close.BackgroundColor3 = Theme.PanelLight
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -12, 0, 12)
	close.Size = UDim2.fromOffset(30, 30)
	close.Parent = window
	UIKit.Corner(close, 6)
	close.Activated:Connect(DailyRewardsUI.Close)
	dim.Activated:Connect(DailyRewardsUI.Close)

	row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(12, 62)
	row.Size = UDim2.new(1, -24, 0, 170)
	row.Parent = window

	footer = text({ Text = "", TextSize = 11, TextColor3 = Theme.TextDim, Position = UDim2.new(0, 18, 1, -44), Size = UDim2.new(1, -220, 0, 30), Parent = window })

	claimButton = Instance.new("TextButton")
	claimButton.FontFace = Theme.Display
	claimButton.TextSize = 14
	claimButton.AnchorPoint = Vector2.new(1, 1)
	claimButton.Position = UDim2.new(1, -18, 1, -14)
	claimButton.Size = UDim2.fromOffset(180, 36)
	claimButton.Parent = window
	UIKit.Corner(claimButton, 6)
	claimButton.Activated:Connect(function()
		if busy or not state().Claimable then
			return
		end
		busy = true
		local res = ShopKit.Invoke("Quest", "ClaimStreak")
		busy = false
		render()
		if res.Ok then
			task.delay(1.2, DailyRewardsUI.Close)
		end
	end)
end

function DailyRewardsUI.Open()
	if not gui then
		build()
	end
	render()
	gui.Enabled = true
	local scale = window:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = 0.9
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

function DailyRewardsUI.Close()
	if gui then
		gui.Enabled = false
	end
end

function DailyRewardsUI.Init()
	build()
	for _, attr in { "StreakDay", "StreakCount", "StreakClaimable" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			if gui.Enabled then
				render()
			end
		end)
	end
	-- pop up once per session when there's a crate waiting, after the loading screen
	task.spawn(function()
		while not player:GetAttribute("PH_Loaded") do
			task.wait(0.5)
		end
		-- new Rangers do the tutorial first; the crate pops up once it's finished
		task.wait(2)
		local waited = false
		while (player:GetAttribute("TutorialStep") or 99) < 8 do -- 8 = tutorial done
			waited = true
			task.wait(1)
		end
		if waited then
			task.wait(12) -- let the "you're ready" card finish first
		end
		task.wait(1.5)
		local t = 0
		while player:GetAttribute("StreakClaimable") == nil and t < 20 do
			t += task.wait(0.5)
		end
		if state().Claimable then
			DailyRewardsUI.Open()
		end
	end)
end

return DailyRewardsUI
