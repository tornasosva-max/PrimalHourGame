-- QuestsApp (rebuilt v161 "pictures first"): things to do, and who's the best.
--  JOBS          the daily gift, today's 3 jobs (a picture, a bar, the reward as pictures, and SHOW ME:
--                the arrow in the world points at it), tonight's boss, the weekly adventure, friends bonus
--  TOP PLAYERS   this week's boards (top 10 win prizes) and the all-time ones
-- Config.Quests, server: QuestService. The boards come in over the "Leaderboards" remote.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Config.Quests)
local Dinos = require(Shared.Config.Dinos)
local NightBosses = require(Shared.Config.NightBosses)
local Net = require(Shared.Modules.Net)
local Calendar = require(Shared.Modules.Calendar)
local DinoBuilder = require(Shared.Modules.DinoBuilder)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local PicKit = require(UI.PicKit)
local UIKit = require(UI.UIKit)

local player = Players.LocalPlayer

local QuestsApp = {}

local WHITE = Color3.new(1, 1, 1)
local CLAY = PicKit.CLAY
local GREEN = Color3.fromRGB(70, 130, 70)
local GOLD = Color3.fromRGB(255, 214, 110)
local DIM = Color3.fromRGB(225, 208, 190)
local W = 762 -- the scrolling column

local body: ScrollingFrame
local tab = "Jobs"
local boards: { [string]: any } = {}
local tickers: { () -> () } = {} -- countdown labels, refreshed every second

-- what each kind of job looks like
local ICON = {
	Kill = "Target", Capture = "Paw", Photo = "Journal", SupplyDrop = "Chest", Landmark = "Map", FieldLog = "Journal",
	Amber = "Amber", Fossil = "Fossil", EarnCredits = "Coin", ApexDamage = "Crown", SurviveNight = "Moon",
	Mine = "Pickaxe", Perfect = "Pickaxe", Guardian = "Skull", Cave = "Map",
}
local COLOR = {
	Kill = Color3.fromRGB(225, 75, 60), Capture = Color3.fromRGB(95, 190, 90), Photo = Color3.fromRGB(80, 160, 240),
	SupplyDrop = Color3.fromRGB(235, 150, 50), Landmark = Color3.fromRGB(80, 160, 240), Amber = Color3.fromRGB(255, 160, 40),
	Fossil = Color3.fromRGB(180, 165, 140), EarnCredits = Color3.fromRGB(255, 200, 50), ApexDamage = Color3.fromRGB(220, 80, 60),
	SurviveNight = Color3.fromRGB(95, 85, 180), Mine = Color3.fromRGB(120, 130, 150), Perfect = Color3.fromRGB(120, 130, 150),
	Guardian = Color3.fromRGB(170, 70, 190), Cave = Color3.fromRGB(120, 110, 150),
}

local function heading(text: string, icon: string, color: Color3, y: number): TextLabel
	Cartoon.Icon(body, icon, 32, { Position = UDim2.fromOffset(4, y), ZIndex = 2 })
	Cartoon.TitleText(body, text, 24, { TextColor3 = color, Position = UDim2.fromOffset(43, y + 1), Size = UDim2.fromOffset(420, 30), ZIndex = 2 })
	return Cartoon.Text(body, "", 15, { TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(W - 300, y + 6), Size = UDim2.fromOffset(292, 20), ZIndex = 2 })
end

local function card(y: number, height: number, color: Color3?): ImageLabel
	return Cartoon.Card(body, color or CLAY, { Position = UDim2.fromOffset(2, y), Size = UDim2.fromOffset(W, height), SliceScale = 0.35, Studs = "Top" })
end

-- A reward as little pictures: [coin] 900  [amber] 20
local function rewards(parent: Instance, r: any, x: number, y: number, size: number)
	local row = Instance.new("Frame")
	row.Name = "Rewards"
	row.BackgroundColor3 = Color3.fromRGB(44, 33, 30)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Position = UDim2.fromOffset(x, y)
	row.Size = UDim2.fromOffset(0, size + 6)
	row.ZIndex = 3
	row.Parent = parent
	UIKit.Corner(row, math.floor(size / 2) + 3)
	UIKit.Stroke(row, UIKit.INK, 2.5, 0)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 7), UDim.new(0, 11)
	pad.Parent = row
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 4)
	l.Parent = row
	local i = 0
	for _, id in { "Credits", "Amber", "FossilShards" } do
		if r[id] then
			i += 1
			PicKit.Pic(row, id, size, { LayoutOrder = i * 2, ZIndex = 4 })
			Cartoon.Text(row, `{PicKit.Num(r[id])}  `, math.floor(size * 0.68), { TextColor3 = GOLD, LayoutOrder = i * 2 + 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, size), ZIndex = 4 })
		end
	end
end

local function button(parent: Instance, text: string, color: Color3, icon: string?, onTap: (() -> ())?, shine: boolean?)
	local b = Cartoon.GlossButton({
		Parent = parent, Name = "Go", Text = text, Color = color, Icon = icon, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(176, 54), TextSize = 20, Font = Cartoon.Title, ZIndex = 4,
	})
	if shine then
		Cartoon.Shine(b, 2.4, 14)
	end
	if onTap then
		b.Activated:Connect(onTap)
	end
end

local function bar(parent: Instance, x: number, y: number, width: number, have: number, want: number, color: Color3)
	local _, set = Cartoon.Bar(parent, color, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, 22), ZIndex = 3 })
	set(math.clamp(have / want, 0.03, 1))
	Cartoon.Text(parent, `{PicKit.Num(math.min(have, want))} / {PicKit.Num(want)}`, 16, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, 21), ZIndex = 6 })
end

-- the picture on the left: the dino itself, or a big icon
local function picture(parent: Instance, size: number, color: Color3, icon: string?, species: string?)
	local art = Instance.new("Frame")
	art.BackgroundColor3 = WHITE
	art.ClipsDescendants = true
	art.Position = UDim2.fromOffset(12, 13)
	art.Size = UDim2.fromOffset(size, size)
	art.ZIndex = 2
	art.Parent = parent
	UIKit.Corner(art, 14)
	UIKit.Stroke(art, UIKit.INK, 3, 0)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(color:Lerp(WHITE, 0.2), color:Lerp(Color3.new(0, 0, 0), 0.5))
	g.Parent = art
	Cartoon.Burst(art, WHITE, 120, { ImageTransparency = 0.72, Size = UDim2.fromScale(1.7, 1.7) })
	if species then
		local ok, m = pcall(DinoBuilder.Build, species, math.min(Dinos.List[species] and Dinos.List[species].Size or 10, 12))
		if ok and m then
			ShopKit.Preview(art, m, 0.62, true).ZIndex = 3
			return
		end
	end
	Cartoon.Icon(art, icon or "Target", 10, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.8), ZIndex = 3 })
end

-- SHOW ME: the arrow in the world (UI.FindIt) for the jobs that have a place
local function showMe(def: any): (() -> ())?
	local F = require(UI.FindIt)
	if def.Species then
		local dname = Dinos.List[def.Species] and Dinos.List[def.Species].DisplayName
		return function()
			F.Dino(def.Species, dname, if def.Type == "Photo" then "Take its photo!" elseif def.Type == "Capture" then "Put it to sleep, then catch it!" else "Beat it!")
		end
	end
	local go = ({ Amber = "Amber", Fossil = "FossilShards", EarnCredits = "Credits", Mine = "IronOre", Perfect = "IronOre", Cave = "IronOre", Guardian = "IronOre", Kill = "Credits", Capture = "Credits", Photo = "Credits" } :: any)[def.Type]
	if def.Ore == "Sapphire" or def.Ore == "Amethyst" then
		go = def.Ore
	end
	if not go or (def.Type == "Kill" and def.Night) then
		return nil
	end
	return function()
		F.Place(go, def.Text)
	end
end

local function renderJobs(): number
	local y = 4

	-- the daily gift
	local streak = ClientData.Get("DailyStreak") or { Count = 0 }
	local gift = player:GetAttribute("StreakClaimable") == true
	local f = card(y, 80, if gift then Color3.fromRGB(190, 110, 30) else CLAY)
	picture(f, 54, Color3.fromRGB(255, 190, 60), "Gift")
	Cartoon.TitleText(f, if gift then "YOUR DAILY GIFT IS READY!" else "DAILY GIFT", 24, { Position = UDim2.fromOffset(82, 12), Size = UDim2.fromOffset(470, 28), ZIndex = 3 })
	Cartoon.Text(f, if streak.Count > 0 then `{streak.Count} day{if streak.Count == 1 then "" else "s"} in a row! Come back every day for better gifts.` else "Come back every day for better gifts!", 15, { TextColor3 = DIM, Position = UDim2.fromOffset(82, 44), Size = UDim2.fromOffset(480, 20), ZIndex = 3 })
	button(f, if gift then "OPEN IT!" else "SEE GIFTS", if gift then PicKit.GO else PicKit.MINE, "Gift", function()
		require(UI.DailyRewardsUI).Open()
	end, gift)
	y += 94

	-- today's jobs
	local timer = heading("TODAY'S JOBS", "Quests", GOLD, y)
	table.insert(tickers, function()
		timer.Text = `new jobs in {Calendar.Format(Calendar.DayEndsAt() - workspace:GetServerTimeNow())}`
	end)
	y += 40
	local contracts = ClientData.Get("Contracts") or { List = {} }
	for i, c in contracts.List or {} do
		local def = Quests.DailyPool[c.Pool]
		if def then
			local ready = c.Done and not c.Claimed
			local r = card(y, 96, if c.Claimed then Color3.fromRGB(62, 82, 60) elseif ready then GREEN else CLAY)
			picture(r, 70, COLOR[def.Type] or GOLD, ICON[def.Type], def.Species)
			Cartoon.Text(r, def.Text, 19, { TextScaled = true, Position = UDim2.fromOffset(98, 13), Size = UDim2.fromOffset(462, 24), ZIndex = 3 }).TextXAlignment = Enum.TextXAlignment.Left
			bar(r, 98, 50, 236, c.Progress, def.Need, if c.Done then Cartoon.GREEN else Color3.fromRGB(255, 170, 50))
			rewards(r, def.Reward, 350, 45, 26)
			if c.Claimed then
				button(r, "DONE!", PicKit.MINE, "Check")
			elseif c.Done then
				button(r, "GET IT!", PicKit.GO, "Gift", function()
					if ShopKit.Invoke("Quest", "Claim", i).Ok then
						PicKit.Yay({ Title = "JOB DONE!", Sub = `+{PicKit.Num(def.Reward.Credits or 0)} coins` .. (if def.Reward.Amber then `  +{def.Reward.Amber} amber` else ""), Pic = "Credits", Color = Cartoon.GOLD })
					end
				end, true)
			else
				local go = showMe(def)
				if go then
					button(r, "SHOW ME", PicKit.FIND, "Target", go)
				end
			end
			y += 106
		end
	end
	y += 8

	-- tonight's boss (v99 Boss Calendar) and the next two
	local bossTimer = heading("TONIGHT'S BOSS", "Boss", Color3.fromRGB(255, 130, 105), y)
	table.insert(tickers, function()
		bossTimer.Text = `next boss in {Calendar.Format(Calendar.DayEndsAt() - workspace:GetServerTimeNow())}`
	end)
	y += 40
	local day = Calendar.Day()
	local beaten = (ClientData.Get("BossBounty") or {}).Day == day
	local boss = NightBosses.List[Calendar.BossFor(day)]
	local b = card(y, 128, Color3.fromRGB(160, 48, 42))
	if boss then
		picture(b, 102, Color3.fromRGB(230, 90, 60), "Boss", boss.Species)
		Cartoon.TitleText(b, string.upper(boss.DisplayName), 25, { TextColor3 = Color3.fromRGB(255, 225, 120), Position = UDim2.fromOffset(130, 12), Size = UDim2.fromOffset(330, 30), ZIndex = 3 })
		Cartoon.Text(b, if beaten then "You beat it today! Great job!" else "Beat it at NIGHT with friends. First win today pays:", 15, { Position = UDim2.fromOffset(130, 46), Size = UDim2.fromOffset(400, 20), ZIndex = 3 })
		rewards(b, Quests.BossBounty, 130, 76, 28)
	end
	for i = 1, 2 do
		local next = NightBosses.List[Calendar.BossFor(day + i)]
		if next then
			local x = W - 226 + (i - 1) * 108
			local small = Cartoon.Card(b, Color3.fromRGB(100, 36, 34), { Position = UDim2.fromOffset(x, 12), Size = UDim2.fromOffset(102, 104), SliceScale = 0.25, ZIndex = 2 })
			Cartoon.Text(small, if i == 1 then "TOMORROW" else "IN 2 DAYS", 13, { TextColor3 = Color3.fromRGB(255, 190, 160), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 16), ZIndex = 4 })
			local holder = Instance.new("Frame")
			holder.BackgroundTransparency = 1
			holder.Position = UDim2.fromOffset(8, 20)
			holder.Size = UDim2.fromOffset(86, 52)
			holder.ZIndex = 3
			holder.Parent = small
			local ok, m = pcall(DinoBuilder.Build, next.Species, 12)
			if ok and m then
				ShopKit.Preview(holder, m, 0.6, true).ZIndex = 3
			end
			local l = Cartoon.Text(small, next.DisplayName, 13, { TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(5, 72), Size = UDim2.new(1, -10, 0, 28), ZIndex = 4 })
			local cap = Instance.new("UITextSizeConstraint")
			cap.MaxTextSize = 13
			cap.Parent = l
		end
	end
	y += 144

	-- the weekly adventure: five pictures on a road, the one you're at lit up
	local w = ClientData.Get("Weekly") or { Step = 1, Progress = 0 }
	heading("BIG WEEKLY ADVENTURE", "Trophy", Color3.fromRGB(190, 150, 255), y)
	y += 40
	local steps = Quests.Weekly.Steps
	local allDone = w.Step > #steps
	local f2 = card(y, 168, Color3.fromRGB(84, 62, 120))
	local span = 100
	local road = Instance.new("Frame")
	road.BackgroundColor3 = Color3.fromRGB(48, 34, 70)
	road.Position = UDim2.fromOffset(54, 46)
	road.Size = UDim2.fromOffset(span * (#steps - 1), 10)
	road.ZIndex = 2
	road.Parent = f2
	UIKit.Corner(road, 5)
	for s, step in steps do
		local done, now = w.Step > s, w.Step == s
		local size = if now then 66 else 52
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BackgroundColor3 = if done then Color3.fromRGB(75, 165, 70) elseif now then Color3.fromRGB(255, 190, 50) else Color3.fromRGB(66, 50, 92)
		dot.Position = UDim2.fromOffset(54 + (s - 1) * span, 51)
		dot.Size = UDim2.fromOffset(size, size)
		dot.ZIndex = 3
		dot.Parent = f2
		UIKit.Corner(dot, 40)
		UIKit.Stroke(dot, UIKit.INK, 3, 0)
		Cartoon.Icon(dot, if done then "Check" else ICON[step.Type] or "Target", math.floor(size * 0.72), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 4, ImageColor3 = if done or now then WHITE else Color3.fromRGB(150, 140, 165) })
	end
	if allDone then
		Cartoon.TitleText(f2, "ADVENTURE DONE! WHAT A HERO!", 22, { TextColor3 = GOLD, Position = UDim2.fromOffset(18, 108), Size = UDim2.fromOffset(530, 30), ZIndex = 3 })
	else
		local step = steps[w.Step]
		Cartoon.Text(f2, `{w.Step}. {step.Text}`, 19, { Position = UDim2.fromOffset(18, 98), Size = UDim2.fromOffset(530, 24), ZIndex = 3 }).TextXAlignment = Enum.TextXAlignment.Left
		bar(f2, 18, 130, 420, w.Progress, step.Need, Color3.fromRGB(255, 190, 50))
	end
	rewards(f2, Quests.Weekly.Reward, W - 214, 24, 28)
	local go = Instance.new("Frame")
	go.BackgroundTransparency = 1
	go.Position = UDim2.fromOffset(0, 80)
	go.Size = UDim2.new(1, 0, 0, 76)
	go.ZIndex = 3
	go.Parent = f2
	if w.Claimed then
		button(go, "DONE!", PicKit.MINE, "Check")
	elseif allDone then
		button(go, "GET IT!", PicKit.GO, "Trophy", function()
			if ShopKit.Invoke("Quest", "Claim", "Weekly").Ok then
				PicKit.Yay({ Title = "ADVENTURE DONE!", Sub = "You finished the whole week!", Pic = "Trophy", Color = Color3.fromRGB(180, 120, 255) })
			end
		end, true)
	else
		button(go, `STEP {w.Step} OF {#steps}`, PicKit.OFF, "Trophy")
	end
	y += 184

	-- v99 friends bonus + invite
	heading("PLAY WITH FRIENDS", "Heart", Color3.fromRGB(150, 225, 255), y)
	y += 40
	local squad = math.floor((player:GetAttribute("SquadBonus") or 0) * 100 + 0.5)
	local f3 = card(y, 84, if squad > 0 then GREEN else CLAY)
	picture(f3, 58, Color3.fromRGB(90, 190, 255), "ThumbsUp")
	Cartoon.TitleText(f3, if squad > 0 then `+{squad}% MORE COINS RIGHT NOW!` else "MORE FRIENDS = MORE COINS!", 23, { Position = UDim2.fromOffset(86, 13), Size = UDim2.fromOffset(470, 28), ZIndex = 3 })
	Cartoon.Text(f3, `+{math.floor(Quests.SquadBonusPerFriend * 100 + 0.5)}% coins for each friend here (up to +{math.floor(Quests.SquadBonusCap * 100 + 0.5)}%)`, 15, { TextColor3 = DIM, Position = UDim2.fromOffset(86, 46), Size = UDim2.fromOffset(470, 20), ZIndex = 3 })
	button(f3, "INVITE", PicKit.MINE, "Heart", function()
		pcall(function()
			game:GetService("SocialService"):PromptGameInvite(player)
		end)
	end)
	return y + 98
end

-- Top players --------------------------------------------------------------------------------------------

local MEDAL = { Color3.fromRGB(255, 205, 60), Color3.fromRGB(205, 215, 230), Color3.fromRGB(225, 145, 80) }

local function boardCard(board: any, x: number, y: number, color: Color3)
	local f = Cartoon.Card(body, color:Lerp(CLAY, 0.72), { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(376, 186), SliceScale = 0.35, Studs = "Top" })
	Cartoon.TitleText(f, board.Title, 21, { TextColor3 = color, Position = UDim2.fromOffset(16, 9), Size = UDim2.new(1, -30, 0, 26), ZIndex = 3 })
	local rows = boards[board.Id] or {}
	if #rows == 0 then
		Cartoon.Text(f, "Nobody yet. Be the first!", 17, { TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 84), Size = UDim2.new(1, 0, 0, 24), ZIndex = 3 })
	end
	for r, entry in rows do
		if r > 5 then
			break
		end
		local ry = 39 + (r - 1) * 28
		PicKit.Badge(f, tostring(r), nil, MEDAL[r] or Color3.fromRGB(110, 92, 82), 24, 3, { Position = UDim2.fromOffset(28, ry + 12) })
		Cartoon.Text(f, tostring(entry.Name), 17, { TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(48, ry), Size = UDim2.fromOffset(200, 24), ZIndex = 3 }).TextXAlignment = Enum.TextXAlignment.Left
		local n = tonumber(entry.Value)
		Cartoon.Text(f, (if n then PicKit.Num(n) else tostring(entry.Value)) .. (if board.Suffix == " CR" then "" else board.Suffix), 17, { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(236, ry), Size = UDim2.fromOffset(124, 24), ZIndex = 3 })
	end
end

local function renderTop(): number
	local y = 4
	local blue = Color3.fromRGB(140, 205, 255)
	local timer = heading("THIS WEEK", "Trophy", blue, y)
	table.insert(tickers, function()
		timer.Text = `starts again in {Calendar.Format(Calendar.WeekEndsAt() - workspace:GetServerTimeNow())}`
	end)
	y += 40
	local prizes = card(y, 74, Color3.fromRGB(170, 115, 35))
	Cartoon.TitleText(prizes, "PRIZES", 22, { Position = UDim2.fromOffset(18, 22), Size = UDim2.fromOffset(90, 30), ZIndex = 3 })
	for i, p in Quests.WeeklyPrizes do
		local x = 116 + (i - 1) * 214
		Cartoon.Text(prizes, p.Text, 16, { TextColor3 = Color3.fromRGB(255, 240, 180), Position = UDim2.fromOffset(x + 4, 10), Size = UDim2.fromOffset(180, 18), ZIndex = 3 })
		rewards(prizes, p.Reward, x, 32, 24)
	end
	y += 88
	for i, board in Quests.WeeklyBoards do
		boardCard(board, if i % 2 == 1 then 2 else 388, y, blue)
		if i % 2 == 0 or i == #Quests.WeeklyBoards then
			y += 200
		end
	end
	heading("BEST EVER", "Crown", GOLD, y)
	y += 40
	for i, board in Quests.Leaderboards do
		boardCard(board, if i % 2 == 1 then 2 else 388, y, GOLD)
		if i % 2 == 0 or i == #Quests.Leaderboards then
			y += 200
		end
	end
	return y
end

local function render()
	if not body then
		return
	end
	local at = body.CanvasPosition
	body:ClearAllChildren()
	table.clear(tickers)
	local h = if tab == "Jobs" then renderJobs() else renderTop()
	body.CanvasSize = UDim2.fromOffset(0, h)
	body.CanvasPosition = at
	for _, fn in tickers do
		pcall(fn)
	end
end

local function refresh()
	if require(UI.Tablet).Showing("Quests") then
		render()
	end
end

function QuestsApp.Build(container: Frame)
	local _, selectTab = Cartoon.TabRow(container, {
		{ "Jobs", "JOBS", "Quests" },
		{ "Top", "TOP PLAYERS", "Trophy" },
	}, function(id)
		tab = id
		if body then
			body.CanvasPosition = Vector2.zero
			render()
		end
	end, { Position = UDim2.fromOffset(14, 4), Width = 224, Height = 44 })
	body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 8
	body.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	body.Position = UDim2.fromOffset(10, 56)
	body.Size = UDim2.new(1, -18, 1, -62)
	body.Parent = container
	selectTab(tab)

	ClientData.Changed:Connect(function(key)
		if key == "Contracts" or key == "Weekly" or key == "DailyStreak" or key == "BossBounty" then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("SquadBonus"):Connect(refresh)
	player:GetAttributeChangedSignal("StreakClaimable"):Connect(refresh)
	-- countdowns (and the calendar itself rolls over at midnight UTC)
	task.spawn(function()
		local lastDay = Calendar.Day()
		while container.Parent do
			task.wait(1)
			if require(UI.Tablet).Showing("Quests") then
				if Calendar.Day() ~= lastDay then
					lastDay = Calendar.Day()
					render()
				end
				for _, fn in tickers do
					pcall(fn)
				end
			end
		end
	end)
	Net.Get("Leaderboards").OnClientEvent:Connect(function(data)
		boards = data or {}
		if tab == "Top" then
			refresh()
		end
	end)
end

return {
	Id = "Quests",
	Title = "Quests",
	Order = 8,
	Build = QuestsApp.Build,
	OnOpen = render,
}
