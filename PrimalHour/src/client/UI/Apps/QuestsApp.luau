-- QuestsApp: daily contracts, the weekly expedition, login streak, squad bonus and the
-- global leaderboards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Config.Quests)
local Net = require(Shared.Modules.Net)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Theme = UIKit.Theme

local QuestsApp = {}

local left: Frame
local right: Frame
local boards = {}

local function rewardText(r): string
	local parts = {}
	if r.Credits then
		table.insert(parts, `{r.Credits} CR`)
	end
	if r.Amber then
		table.insert(parts, `{r.Amber} AMB`)
	end
	if r.FossilShards then
		table.insert(parts, `{r.FossilShards} FS`)
	end
	return table.concat(parts, " + ")
end

local function bar(parent: Instance, y: number, frac: number, color: Color3)
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Color3.fromRGB(40, 42, 38)
	back.Position = UDim2.new(0, 10, 0, y)
	back.Size = UDim2.new(1, -130, 0, 8)
	back.Parent = parent
	UIKit.Corner(back, 4)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = color
	fill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
	fill.Parent = back
	UIKit.Corner(fill, 4)
end

local function button(parent: Instance, text: string, enabled: boolean, onClick)
	local b = Instance.new("TextButton")
	b.FontFace = Theme.Mono
	b.TextSize = 11
	b.Text = text
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -10, 0.5, 0)
	b.Size = UDim2.fromOffset(100, 26)
	b.BackgroundColor3 = if enabled then Theme.Accent else Color3.fromRGB(60, 62, 56)
	b.TextColor3 = if enabled then Theme.Panel else Theme.TextDim
	b.AutoButtonColor = enabled
	b.Parent = parent
	UIKit.Corner(b, 5)
	if enabled then
		b.Activated:Connect(onClick)
	end
end

local function row(y: number, height: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Theme.PanelLight
	f.Position = UDim2.fromOffset(0, y)
	f.Size = UDim2.new(1, 0, 0, height)
	f.Parent = left
	UIKit.Corner(f, 6)
	return f
end

local function renderLeft()
	left:ClearAllChildren()
	local y = 0
	UIKit.Label({ Text = "DAILY CONTRACTS", FontFace = Theme.Display, TextSize = 14, TextColor3 = Theme.Accent, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 18), Parent = left })
	y += 22
	local contracts = ClientData.Get("Contracts") or { List = {} }
	for i, c in contracts.List or {} do
		local def = Quests.DailyPool[c.Pool]
		if def then
			local f = row(y, 50)
			UIKit.Label({ Text = def.Text, TextSize = 12, TextColor3 = Theme.Text, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -130, 0, 16), Parent = f })
			UIKit.Label({ Text = `{c.Progress}/{def.Need}   ·   {rewardText(def.Reward)}`, TextSize = 10, TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(10, 22), Size = UDim2.new(1, -130, 0, 12), Parent = f })
			bar(f, 38, c.Progress / def.Need, if c.Done then Color3.fromRGB(120, 200, 90) else Theme.Accent)
			if c.Claimed then
				button(f, "PAID", false)
			else
				button(f, if c.Done then "CLAIM" else "IN PROGRESS", c.Done, function()
					ShopKit.Invoke("Quest", "Claim", i)
				end)
			end
			y += 56
		end
	end
	y += 8
	local w = ClientData.Get("Weekly") or { Step = 1, Progress = 0 }
	UIKit.Label({ Text = string.upper(Quests.Weekly.Name), FontFace = Theme.Display, TextSize = 14, TextColor3 = Color3.fromRGB(255, 210, 90), Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 18), Parent = left })
	y += 22
	for s, step in Quests.Weekly.Steps do
		local f = row(y, 30)
		local done = w.Step > s
		local current = w.Step == s
		local prog = if done then step.Need elseif current then w.Progress else 0
		UIKit.Label({ Text = `{if done then "✓" else s}. {step.Text}`, TextSize = 11, TextColor3 = if done then Color3.fromRGB(120, 200, 90) elseif current then Theme.Text else Theme.TextDim, Position = UDim2.fromOffset(10, 3), Size = UDim2.new(1, -130, 0, 14), Parent = f })
		bar(f, 20, prog / step.Need, Color3.fromRGB(255, 210, 90))
		UIKit.Label({ Text = `{prog}/{step.Need}`, TextSize = 10, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(100, 14), Parent = f })
		y += 34
	end
	local f = row(y, 36)
	local allDone = w.Step > #Quests.Weekly.Steps
	UIKit.Label({ Text = `Reward: {rewardText(Quests.Weekly.Reward)}`, TextSize = 12, TextColor3 = Theme.Text, Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -130, 0, 16), Parent = f })
	if w.Claimed then
		button(f, "CLAIMED", false)
	else
		button(f, if allDone then "CLAIM" else "LOCKED", allDone, function()
			ShopKit.Invoke("Quest", "Claim", "Weekly")
		end)
	end
	y += 42
	local s = ClientData.Get("DailyStreak") or { Count = 0 }
	local claimable = Players.LocalPlayer:GetAttribute("StreakClaimable") == true
	local f2 = row(y, 36)
	UIKit.Label({ Text = `DAILY SUPPLY · STREAK {s.Count} DAY{if s.Count == 1 then "" else "S"}`, TextSize = 12, TextColor3 = Theme.Text, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -130, 0, 16), Parent = f2 })
	button(f2, if claimable then "CLAIM" else "VIEW", true, function()
		require(UI.DailyRewardsUI).Open()
	end)
	y += 42
	local squad = Players.LocalPlayer:GetAttribute("SquadBonus") or 0
	UIKit.Label({ Text = `SQUAD BONUS: +{math.floor(squad * 100 + 0.5)}% CREDITS (friends in server)`, TextSize = 11, TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 14), Parent = left })
	y += 20
	left.CanvasSize = UDim2.fromOffset(0, y)
end

local function renderRight()
	right:ClearAllChildren()
	UIKit.Label({ Text = "LEADERBOARDS", FontFace = Theme.Display, TextSize = 14, TextColor3 = Theme.Accent, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 18), Parent = right })
	local y = 22
	for _, board in Quests.Leaderboards do
		UIKit.Label({ Text = board.Title, TextSize = 11, TextColor3 = Color3.fromRGB(255, 210, 90), Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 14), Parent = right })
		y += 16
		local rows = boards[board.Id] or {}
		if #rows == 0 then
			UIKit.Label({ Text = "  no entries yet", TextSize = 10, TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 12), Parent = right })
			y += 14
		end
		for r, entry in rows do
			if r > 5 then
				break
			end
			UIKit.Label({ Text = `  {r}. {entry.Name}  {entry.Value}{board.Suffix}`, TextSize = 10, TextColor3 = Theme.Text, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 12), Parent = right })
			y += 14
		end
		y += 8
	end
	right.CanvasSize = UDim2.fromOffset(0, y)
end

local function scroller(parent: Instance): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 4
	s.Parent = parent
	return s
end

function QuestsApp.Build(container: Frame)
	UIKit.Label({ Text = "CONTRACTS", FontFace = Theme.Display, TextSize = 20, TextColor3 = Theme.Accent, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(0.4, 0, 0, 24), Parent = container })
	left = scroller(container)
	left.Position = UDim2.fromOffset(14, 40)
	left.Size = UDim2.new(0.62, -20, 1, -50)
	right = scroller(container)
	right.Position = UDim2.new(0.62, 6, 0, 40)
	right.Size = UDim2.new(0.38, -20, 1, -50)
	renderLeft()
	renderRight()
	ClientData.Changed:Connect(function(key)
		if key == "Contracts" or key == "Weekly" or key == "DailyStreak" then
			renderLeft()
		end
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("SquadBonus"):Connect(renderLeft)
	Players.LocalPlayer:GetAttributeChangedSignal("StreakClaimable"):Connect(renderLeft)
	Net.Get("Leaderboards").OnClientEvent:Connect(function(data)
		boards = data or {}
		renderRight()
	end)
end

return {
	Id = "Quests",
	Title = "Quests",
	Order = 8,
	Build = QuestsApp.Build,
}
