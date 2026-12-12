-- QuestsApp: daily contracts, the weekly expedition, login streak, squad bonus and the
-- global leaderboards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Config.Quests)
local NightBosses = require(Shared.Config.NightBosses)
local Net = require(Shared.Modules.Net)
local Calendar = require(Shared.Modules.Calendar)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local Theme = UIKit.Theme
local CLAY = Color3.fromRGB(86, 67, 57)
local GOLD_TEXT = Color3.fromRGB(255, 214, 110)

-- a section heading in the cartoon title letters
local function heading(parent: Instance, text: string, y: number, color: Color3?, width: number?)
	return UIKit.Label({
		Text = text,
		FontFace = Theme.Title,
		TextSize = 17,
		TextColor3 = color or GOLD_TEXT,
		TextStrokeColor3 = UIKit.INK,
		TextStrokeTransparency = 0,
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(width or 1, 0, 0, 19),
		Parent = parent,
	})
end

local QuestsApp = {}

local left: Frame
local right: Frame
local boards = {}
local tickers: { () -> () } = {} -- countdown labels on the left, refreshed every second
local resetTicker: (() -> ())? = nil -- the weekly reset countdown on the right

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

-- v141: chunky glossy bars, glossy buttons and clay cards (the Store's look)
local function bar(parent: Instance, y: number, frac: number, color: Color3)
	local _, set = Cartoon.Bar(parent, color, {
		Position = UDim2.new(0, 10, 0, y - 3),
		Size = UDim2.new(1, -136, 0, 13),
	})
	set(frac)
end

local function button(parent: Instance, text: string, enabled: boolean, onClick: (() -> ())?)
	local b = Cartoon.GlossButton({
		Parent = parent,
		Text = text,
		Color = if enabled then Cartoon.GREEN else Color3.fromRGB(128, 114, 106),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(112, 32),
		TextSize = 13,
	})
	if enabled and onClick then
		b.Activated:Connect(onClick)
	end
end

local function row(y: number, height: number): ImageLabel
	return Cartoon.Card(left, CLAY, {
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, -8, 0, height),
		SliceScale = 0.26,
	})
end

-- v99 Boss Calendar: today's featured night boss (+ the next two days) and its daily bounty.
local function renderCalendar(y: number): number
	heading(left, "BOSS CALENDAR", y, Color3.fromRGB(255, 120, 95), 0.5)
	local changes = UIKit.Label({ Text = "", TextSize = 10, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.4, 0, 0, y + 3), Size = UDim2.new(0.6, -4, 0, 14), Parent = left })
	table.insert(tickers, function()
		changes.Text = `new boss in {Calendar.Format(Calendar.DayEndsAt() - workspace:GetServerTimeNow())}`
	end)
	y += 22
	local day = Calendar.Day()
	local claimed = (ClientData.Get("BossBounty") or {}).Day == day
	local cards = Instance.new("Frame")
	cards.BackgroundTransparency = 1
	cards.Position = UDim2.fromOffset(0, y)
	cards.Size = UDim2.new(1, 0, 0, 96)
	cards.Parent = left
	local widths = { 0.46, 0.27, 0.27 }
	local x = 0
	for i, label in { "TONIGHT", "TOMORROW", "IN 2 DAYS" } do
		local def = NightBosses.List[Calendar.BossFor(day + i - 1)]
		-- v141: tonight's boss on a red glossy card, the next two on clay
		local f = Cartoon.Card(cards, if i == 1 then Color3.fromRGB(170, 48, 42) else CLAY, {
			Position = UDim2.new(x, if i == 1 then 0 else 4, 0, 0),
			Size = UDim2.new(widths[i], -4, 1, 0),
			SliceScale = 0.26,
		})
		x += widths[i]
		UIKit.Label({ Text = label, TextSize = 10, TextColor3 = if i == 1 then Color3.fromRGB(255, 150, 120) else Theme.TextDim, Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 12), Parent = f })
		UIKit.Label({ Text = if def then string.upper(def.DisplayName) else "?", FontFace = Theme.Display, TextSize = if i == 1 then 14 else 11, TextColor3 = Theme.Text, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(8, 18), Size = UDim2.new(1, -16, 0, if i == 1 then 18 else 28), Parent = f })
		if i == 1 then
			UIKit.Label({ Text = if def then def.Title else "", TextSize = 10, TextColor3 = Theme.TextDim, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(8, 37), Size = UDim2.new(1, -16, 0, 12), Parent = f })
			UIKit.Label({ Text = `BOUNTY: {rewardText(Quests.BossBounty)} + 2x LOOT`, TextSize = 10, TextColor3 = Color3.fromRGB(255, 210, 90), TextWrapped = true, Position = UDim2.fromOffset(8, 51), Size = UDim2.new(1, -16, 0, 24), Parent = f })
			UIKit.Label({ Text = if claimed then "✓ BOUNTY CLAIMED TODAY" else "Help take it down tonight!", TextSize = 10, TextColor3 = if claimed then Color3.fromRGB(120, 220, 100) else Theme.Text, Position = UDim2.fromOffset(8, 78), Size = UDim2.new(1, -16, 0, 12), Parent = f })
		else
			UIKit.Label({ Text = "Come back for its bounty!", TextSize = 9, TextColor3 = Theme.TextDim, TextWrapped = true, Position = UDim2.fromOffset(8, 60), Size = UDim2.new(1, -16, 0, 26), Parent = f })
		end
	end
	return y + 104
end

local function renderLeft()
	left:ClearAllChildren()
	table.clear(tickers)
	local y = renderCalendar(0)
	UIKit.Label({ Text = "DAILY CONTRACTS", FontFace = Theme.Title, TextSize = 17, TextColor3 = Color3.fromRGB(255, 214, 110), TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 18), Parent = left })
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
	heading(left, string.upper(Quests.Weekly.Name), y)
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
	-- v99 friends bonus + invite
	local squad = Players.LocalPlayer:GetAttribute("SquadBonus") or 0
	local per = math.floor(Quests.SquadBonusPerFriend * 100 + 0.5)
	local f3 = row(y, 46)
	UIKit.Label({ Text = `FRIENDS BONUS: +{math.floor(squad * 100 + 0.5)}% CREDITS`, TextSize = 12, TextColor3 = if squad > 0 then Color3.fromRGB(120, 220, 100) else Theme.Text, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -130, 0, 16), Parent = f3 })
	UIKit.Label({ Text = `+{per}% per friend in this server (max +{math.floor(Quests.SquadBonusCap * 100 + 0.5)}%). Revive a friend for a reward!`, TextSize = 10, TextColor3 = Theme.TextDim, TextWrapped = true, Position = UDim2.fromOffset(10, 22), Size = UDim2.new(1, -130, 0, 22), Parent = f3 })
	button(f3, "INVITE FRIENDS", true, function()
		pcall(function()
			game:GetService("SocialService"):PromptGameInvite(Players.LocalPlayer)
		end)
	end)
	y += 52
	left.CanvasSize = UDim2.fromOffset(0, y)
end

local function renderRight()
	right:ClearAllChildren()
	-- v99 weekly boards (reset every Monday, top 10 win prizes)
	local blue = Color3.fromRGB(140, 200, 255)
	heading(right, "THIS WEEK", 0, blue)
	local reset = UIKit.Label({ Text = "", TextSize = 10, TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 12), Parent = right })
	local function tickReset()
		reset.Text = `resets in {Calendar.Format(Calendar.WeekEndsAt() - workspace:GetServerTimeNow())}`
	end
	tickReset()
	resetTicker = tickReset
	local prizes = {}
	for _, p in Quests.WeeklyPrizes do
		table.insert(prizes, `{p.Text}: {rewardText(p.Reward)}`)
	end
	UIKit.Label({ Text = "PRIZES  " .. table.concat(prizes, "  ·  "), TextSize = 9, TextColor3 = Color3.fromRGB(255, 210, 90), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, -6, 0, 36), Parent = right })
	local y = 70
	for _, board in Quests.WeeklyBoards do
		UIKit.Label({ Text = board.Title, TextSize = 11, TextColor3 = blue, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 14), Parent = right })
		y += 16
		local rows = boards[board.Id] or {}
		if #rows == 0 then
			UIKit.Label({ Text = "  nobody yet - be first!", TextSize = 10, TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 12), Parent = right })
			y += 14
		end
		for r, entry in rows do
			if r > 5 then
				break
			end
			UIKit.Label({ Text = `  {r}. {entry.Name}  {entry.Value}{board.Suffix}`, TextSize = 10, TextColor3 = if r == 1 then Color3.fromRGB(255, 210, 90) else Theme.Text, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 12), Parent = right })
			y += 14
		end
		y += 8
	end
	y += 6
	UIKit.Label({ Text = "ALL-TIME", FontFace = Theme.Title, TextSize = 17, TextColor3 = Color3.fromRGB(255, 214, 110), TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 18), Parent = right })
	y += 22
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
	s.ScrollBarThickness = 6
	s.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	s.Parent = parent
	return s
end

function QuestsApp.Build(container: Frame)
	UIKit.Label({ Text = "CONTRACTS", FontFace = Theme.Title, TextSize = 24, TextColor3 = Color3.fromRGB(255, 214, 110), TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.4, 0, 0, 24), Parent = container })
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
	ClientData.Changed:Connect(function(key)
		if key == "BossBounty" then
			renderLeft()
			renderRight()
		end
	end)
	-- countdowns (and the calendar itself rolls over at midnight UTC)
	task.spawn(function()
		local lastDay = Calendar.Day()
		while container.Parent do
			task.wait(1)
			if Calendar.Day() ~= lastDay then
				lastDay = Calendar.Day()
				renderLeft()
				renderRight()
			end
			for _, fn in tickers do
				pcall(fn)
			end
			if resetTicker then
				pcall(resetTicker)
			end
		end
	end)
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
