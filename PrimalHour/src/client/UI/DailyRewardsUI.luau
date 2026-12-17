-- DailyRewardsUI: the "Daily Rewards" window. Seven prize cards in a row (day 7 is the big
-- Chronos Cache). Opens by itself on join when today's prize is unclaimed (after the loading
-- screen), and from the Quests app. Server: QuestService "ClaimStreak".
-- v141: rebuilt in the cartoon style: a gold stone window, glossy day cards with big pictures,
-- today's card raised with a TODAY! sticker, a green tick on the days you already have, a padlock on
-- the days still to come, and a big green CLAIM button. Nothing animates every frame (the shine is
-- one short tween every few seconds, only while the window is open).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Config.Quests)

local UI = script.Parent
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local State = require(UI.Parent.Controllers.State)

local player = Players.LocalPlayer

local DailyRewardsUI = {}

-- the picture on each day's card (UI icons or item pictures; Cartoon.Icon takes both)
local PICTURES = { "CoinStack", "MedSyringe", "Amber", "Flashbang", "CoinStack", "Shard", "Chest" }

local W, H = 920, 396
local PAD = 14
local ROW_W = W - 32 - PAD * 2 -- the window's inner well, minus padding
local CLAY = Color3.fromRGB(122, 94, 78)
local DONE_GREEN = Color3.fromRGB(78, 165, 84)
local GREY = Color3.fromRGB(140, 128, 120)

local gui: ScreenGui
local window: Frame
local row: Frame
local footer: TextLabel
local streakText: TextLabel
local claimButton: ImageButton
local claimLabel: TextLabel
local busy = false

local function state()
	return {
		Day = player:GetAttribute("StreakDay") or 1,
		Count = player:GetAttribute("StreakCount") or 1,
		Claimable = player:GetAttribute("StreakClaimable") == true,
	}
end

local function capped(label: TextLabel, max: number): TextLabel
	label.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = max
	cap.MinTextSize = 8
	cap.Parent = label
	return label
end

local function dayCard(day: number, reward: any, x: number, w: number, s)
	local claimed = day < s.Day or (day == s.Day and not s.Claimable)
	local today = day == s.Day and s.Claimable
	local big = reward.Big == true
	local base = if today then Cartoon.GOLD elseif claimed then DONE_GREEN elseif big then Cartoon.PURPLE else CLAY
	local h = if today then 204 else 186
	local card = Cartoon.Card(row, base, {
		Name = "Day" .. day,
		Position = UDim2.fromOffset(x, if today then 0 else 12),
		Size = UDim2.fromOffset(w, h),
		SliceScale = 0.34,
		ZIndex = 4,
	})
	-- DAY N on top
	capped(Cartoon.TitleText(card, if today then "TODAY" else `DAY {day}`, 18, {
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(6, 8),
		Size = UDim2.new(1, -12, 0, 22),
		ZIndex = 6,
	}), 18)
	-- the picture, on a glow (today) or sun rays (the big prize)
	local px = if big then 92 else 62
	local picY = if big then 82 else 70
	if today then
		Cartoon.Glow(card, Color3.fromRGB(255, 250, 200), px * 1.9, { Position = UDim2.new(0.5, 0, 0, picY), ZIndex = 5 })
	elseif big and not claimed then
		Cartoon.Burst(card, Color3.fromRGB(255, 215, 120), px * 1.9, { Position = UDim2.new(0.5, 0, 0, picY), ImageTransparency = 0.45, ZIndex = 5 })
	end
	local pic = Cartoon.Icon(card, PICTURES[day] or "Gift", px, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, picY),
		ZIndex = 6,
	})
	if claimed then
		pic.ImageTransparency = 0.35
	end
	-- what's inside
	capped(Cartoon.Text(card, string.upper(reward.Title), 14, {
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(6, if big then 128 else 106),
		Size = UDim2.new(1, -12, 0, 18),
		ZIndex = 6,
	}), 14)
	Cartoon.BodyText(card, reward.Text, 12, {
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = Cartoon.INK,
		TextStrokeTransparency = 0.5,
		Position = UDim2.fromOffset(8, if big then 148 else 126),
		Size = UDim2.new(1, -16, 0, if big then 22 else 34),
		ZIndex = 6,
	})
	-- status along the bottom
	if claimed then
		Cartoon.Icon(card, "Check", 40, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -16, 0, 34),
			Rotation = -8,
			ZIndex = 7,
		})
		capped(Cartoon.Text(card, "GOT IT!", 13, {
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Color3.fromRGB(220, 255, 200),
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 6, 1, -8),
			Size = UDim2.new(1, -12, 0, 16),
			ZIndex = 6,
		}), 13)
	elseif today then
		Cartoon.Sticker(card, "NEW!", Cartoon.PINK, 54, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -6, 0, 4),
			Rotation = 12,
			ZIndex = 8,
		})
		Cartoon.Shine(card, 3, 14)
		capped(Cartoon.Text(card, "CLAIM ME!", 14, {
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 6, 1, -8),
			Size = UDim2.new(1, -12, 0, 18),
			ZIndex = 6,
		}), 14)
	else
		local lock = Instance.new("Frame")
		lock.BackgroundTransparency = 1
		lock.AnchorPoint = Vector2.new(0.5, 1)
		lock.Position = UDim2.new(0.5, 0, 1, -6)
		lock.Size = UDim2.new(1, -12, 0, 22)
		lock.ZIndex = 6
		lock.Parent = card
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.Padding = UDim.new(0, 3)
		list.Parent = lock
		Cartoon.Icon(lock, "Lock", 18, { ZIndex = 6 })
		Cartoon.Text(lock, if big then "BIG PRIZE" else "SOON", 12, {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 18),
			TextColor3 = Color3.fromRGB(240, 228, 215),
			ZIndex = 6,
		})
	end
	if big and not claimed and not today then
		Cartoon.Sticker(card, "WOW!", Cartoon.PINK, 58, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -8, 0, 6),
			Rotation = 12,
			ZIndex = 8,
		})
	end
end

local function render()
	if not row then
		return
	end
	row:ClearAllChildren()
	local s = state()
	local n = #Quests.Streak
	local units = 0
	for _, r in Quests.Streak do
		units += if r.Big then 2 else 1
	end
	local gap = 10
	local unit = (ROW_W - gap * (n - 1)) / units
	local x = 0
	for day, reward in Quests.Streak do
		local w = math.floor(unit * (if reward.Big then 2 else 1))
		dayCard(day, reward, x, w, s)
		x += w + gap
	end

	streakText.Text = `{s.Count} DAY STREAK`
	if s.Claimable then
		claimLabel.Text = `CLAIM DAY {s.Day}!`
		claimButton.ImageColor3 = Cartoon.GREEN
		claimButton.AutoButtonColor = false
		footer.Text = "Come back every day! Miss a day and you start again at day 1."
	else
		claimLabel.Text = "SEE YOU TOMORROW!"
		claimButton.ImageColor3 = GREY
		footer.Text = "You got today's prize. A new one is waiting tomorrow!"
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
	dim.Activated:Connect(DailyRewardsUI.Close)

	local win = Cartoon.Window({
		Parent = gui,
		Name = "Window",
		Width = W,
		Height = H,
		Color = Color3.fromRGB(250, 170, 40),
		Title = "DAILY REWARDS",
		Subtitle = "Log in every day for bigger and bigger prizes!",
		Icon = "Gift",
		OnClose = DailyRewardsUI.Close,
	})
	window = win.Frame
	window.Active = true -- (clicks on the window itself don't fall through to the dim and close it)
	local slab = window:FindFirstChild("Slab")
	if slab and slab:IsA("GuiObject") then
		slab.Active = true
	end
	local body = win.Body

	row = Instance.new("Frame")
	row.Name = "Days"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(PAD, 8)
	row.Size = UDim2.fromOffset(ROW_W, 206)
	row.ZIndex = 3
	row.Parent = body

	-- the streak chip (fire + "3 DAY STREAK")
	local chip = Cartoon.Card(body, Color3.fromRGB(235, 95, 45), {
		Name = "Streak",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, PAD, 1, -14),
		Size = UDim2.fromOffset(196, 50),
		SliceScale = 0.3,
		ZIndex = 4,
	})
	Cartoon.Icon(chip, "Fire", 40, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, -1), ZIndex = 5 })
	streakText = capped(Cartoon.TitleText(chip, "1 DAY STREAK", 18, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 50, 0.5, -1),
		Size = UDim2.new(1, -58, 0, 24),
		ZIndex = 5,
	}), 18)

	footer = Cartoon.BodyText(body, "", 14, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, PAD + 208, 1, -14),
		Size = UDim2.new(1, -(PAD + 208) - 268, 0, 50),
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	})

	local b, l = Cartoon.GlossButton({
		Parent = body,
		Name = "Claim",
		Text = "CLAIM!",
		Icon = "Gift",
		Color = Cartoon.GREEN,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -PAD, 1, -10),
		Size = UDim2.fromOffset(250, 58),
		TextSize = 24,
		ZIndex = 5,
	})
	claimButton, claimLabel = b, l
	Cartoon.Shine(claimButton, 2.8, 16)
	claimButton.Activated:Connect(function()
		if busy or not state().Claimable then
			return
		end
		busy = true
		local res = ShopKit.Invoke("Quest", "ClaimStreak")
		busy = false
		render()
		if res.Ok then
			claimLabel.Text = "CLAIMED!"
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
	State.SetMouseFree("DailyRewards", true) -- (v154: so PC players can click CLAIM)
	Cartoon.PopIn(window)
end

function DailyRewardsUI.Close()
	if gui then
		gui.Enabled = false
	end
	State.SetMouseFree("DailyRewards", false)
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
	-- pop up once per session when there's a prize waiting, after the loading screen
	task.spawn(function()
		while not player:GetAttribute("PH_Loaded") do
			task.wait(0.5)
		end
		-- new Rangers do the tutorial first; the prize pops up once it's finished
		task.wait(2)
		while (player:GetAttribute("TutorialStep") or 99) < 8 do -- 8 = tutorial done
			task.wait(1)
		end
		-- v153: and only once nothing else is on screen (the "you're ready" card, a level-up, the tablet)
		require(script.Parent.Popups).WaitTurn("Daily", 2.5)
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
