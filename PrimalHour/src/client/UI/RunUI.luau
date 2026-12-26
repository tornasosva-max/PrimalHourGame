-- RunUI (v171, survival place only): what opens or flies by during a run. Pictures first, very few words:
--   * the workbench, the trader, the prize card
--   * the "back at sunrise" screen while you watch friends, the end screen, the big words at the start
--   * "+3" pictures and all messages of the "Run" remote (Services/SurvivalService)
-- What is always on the screen lives in UI/RunHud (v175).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Config = require(Shared.Config.Survival)
local Consumables = require(Shared.Config.Consumables)
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)
local RunBuilds = require(Shared.Modules.RunBuilds)
local RunItems = require(Shared.Modules.RunItems)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local AudioController = require(Controllers.AudioController)
local ClientData = require(Controllers.ClientData)
local Device = require(Controllers.Device)
local SfxController = require(Controllers.SfxController)
local State = require(Controllers.State)
local Cartoon = require(UI.Cartoon)
local NotifyUI = require(UI.NotifyUI)
local Plain = require(UI.Plain)
local RunHud = require(UI.RunHud)

local RunUI = {}

local player = Players.LocalPlayer
local RS = ReplicatedStorage
local gui: ScreenGui -- hides with the HUD
local top: ScreenGui -- big screens
local GLASS = Color3.fromRGB(20, 24, 80)
local RED = Color3.fromRGB(255, 70, 70)
local GOLD = Color3.fromRGB(255, 214, 60)
local CENTER = Enum.TextXAlignment.Center
local MID = Vector2.new(0.5, 0.5)

local function sound(name: string, volume: number?)
	local def = Audio.Intro[name]
	if def then
		AudioController.PlayOneShot(def.Id, (def.Volume or 0.7) * (volume or 1))
	end
end
RunUI.Sound = sound

local function screenGui(name: string, order: number): ScreenGui
	local g = Instance.new("ScreenGui")
	g.Name = name
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = order
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = player:WaitForChild("PlayerGui")
	return g
end

local function holder(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

local function pop(g: GuiObject, k: number?)
	local s = g:FindFirstChild("Pop") :: UIScale?
	if not s then
		local new = Instance.new("UIScale")
		new.Name = "Pop"
		new.Parent = g
		s = new
	end
	local sc = s :: UIScale
	sc.Scale = k or 1.35
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- Something you built goes straight into your hands; when it stands, your axe comes back.
local building: { Item: string, Gun: number, At: number }? = nil

local function holdBuilt(item: string)
	local gun = if State.ActiveSlot >= 1 and State.ActiveSlot <= 5 then State.ActiveSlot else building and building.Gun or 1
	building = { Item = item, Gun = gun, At = os.clock() }
	task.spawn(function()
		local t0 = os.clock()
		while ((ClientData.Get("Consumables") or {})[item] or 0) <= 0 and os.clock() - t0 < 1.5 do
			task.wait(0.05)
		end
		task.wait(0.1)
		require(UI.Loadout).Equip(item, { Hold = true, Quiet = true })
	end)
end

local function checkBuilt()
	local b = building
	if not b or os.clock() - b.At < 2 then
		return
	end
	-- (while you put it down your hands are empty for a moment)
	if player.Character and player.Character:GetAttribute("Action") then
		b.At = os.clock() - 1.2
		return
	end
	if ((ClientData.Get("Consumables") or {})[b.Item] or 0) > 0 then
		if State.ActiveSlot <= 5 then
			building = nil -- (took something else: fine)
		end
		return
	end
	building = nil
	if State.ActiveSlot > 5 then
		State.Set("RequestSlot", { Slot = b.Gun, At = os.clock() })
	end
end

-- Little "+3" pictures where something happened ------------------------------------------------------------------

-- `what` = an emoji, or a thing from Config.Survival.Items (its picture)
local function floatText(pos: Vector3, what: string, text: string)
	local at = Instance.new("Attachment")
	at.WorldPosition = pos
	at.Parent = workspace.Terrain
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromOffset(160, 30)
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.Adornee = at
	b.Parent = gui
	local f = Plain.Box(b, { Size = UDim2.fromScale(1, 1) })
	if Config.Items[what] then
		RunItems.Picture(f, what, 28, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		Plain.Text(f, text, 20, { Position = UDim2.fromScale(0.52, 0), Size = UDim2.fromScale(0.48, 1), TextXAlignment = Enum.TextXAlignment.Left })
	else
		Plain.Text(f, `{text}{what}`, 20, { Size = UDim2.fromScale(1, 1) })
	end
	Plain.Pop(f, 0.4)
	TweenService:Create(b, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, 3, 0) }):Play()
	task.delay(0.95, function()
		b:Destroy()
		at:Destroy()
	end)
end
RunUI.Float = floatText

-- Workbench (v176): three tabs of small tiles, what you picked on the right, and the bench's own level on top ------------

local bench: any = nil
local tab = "Camp"
local picks = { Camp = 1, Base = 1, Trap = 1, You = 1 }
local openBench: () -> ()

local function building(): any
	return require(Controllers.RunBuild)
end

-- the price now, or nil when there is nothing more to get
local function benchCost(entry: any): number?
	if entry.Max and building().Count(entry.Id) >= entry.Max then
		return nil
	elseif entry.Costs then
		local tier = if entry.Id == "Sack" then table.find(Config.Sacks, player:GetAttribute("Run_Bag") or 5) or 1 else player:GetAttribute("Run_" .. entry.Id) or 1
		return entry.Costs[tier]
	elseif entry.Id == "Gun" then
		local slot = State.Hotbar[State.ActiveSlot]
		local owned = slot and Weapons.List[slot.Id] and not Weapons.List[slot.Id].Tool and (ClientData.Get("Weapons") or {})[slot.Id]
		local tier = owned and owned.Tier or 1
		return if not owned or tier >= 5 then nil else entry.Cost * tier
	end
	return entry.Cost
end

local function noBoss(entry: any): boolean -- (v181: beds only after the first boss)
	return entry.AfterBoss and not RS:GetAttribute("Run_BossPast")
end

local function locked(entry: any): boolean
	if noBoss(entry) then
		return true
	end
	return (RS:GetAttribute("Run_Bench") or 1) < (entry.Bench or 1)
end

-- the picture of a bench entry (light, armour: the one you would get)
local function artOf(parent: GuiObject, id: string, entry: any, size: number)
	if entry.Hammer then
		Plain.Text(parent, "🔨", math.floor(size * 0.6), { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	elseif entry.Build then
		RunBuilds.Picture(parent, id, size, { AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 })
	elseif entry.Icon then
		Cartoon.Icon(parent, entry.Icon, size * 0.86, { AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 })
	else
		local what = entry.Item
		if Config.Tools[id] then
			what = Config.Tools[id][math.min(3, entry.Tier or (player:GetAttribute("Run_" .. id) or 1) + 1)]
		elseif id == "Light" then
			what = Config.Lights[entry.Tier or 1].Id
		end
		local pic = require(UI.HUD).ItemPicture(parent, what)
		if pic then
			pic.AnchorPoint, pic.Position, pic.Size, pic.ZIndex = MID, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.94, 0.94), 3
		end
	end
end

local function closeBench()
	if bench then
		bench.Window.Frame:Destroy()
		bench = nil
		State.SetMouseFree("Bench", false)
	end
end

local function chosen(): any
	return bench.Tiles[math.min(picks[tab], #bench.Tiles)].Entry
end

local GREY_BUTTON = Color3.fromRGB(70, 72, 84)
local function refreshBench()
	if not bench then
		return
	end
	local have = RS:GetAttribute("Run_Gears") or 0
	bench.Have.Text = `🔩 {have}`
	-- the bench's own level
	local level = RS:GetAttribute("Run_Bench") or 1
	local up = Config.BenchLevels[level]
	bench.UpText.Text = if up then `UPGRADE  🔩 {up}` else "BEST BENCH"
	bench.Up.BackgroundColor3 = if up and have >= up then Plain.ORANGE else GREY_BUTTON
	for i, t in bench.Tiles do
		local cost, no = benchCost(t.Entry), locked(t.Entry)
		t.Cost.Text = if noBoss(t.Entry) then "BOSS" elseif no then `LEVEL {t.Entry.Bench}` elseif t.Entry.Hammer then "" elseif cost then `🔩 {cost}` else "✔"
		t.Cost.TextColor3 = if no or not cost then Plain.GREY elseif have >= cost then Color3.fromRGB(150, 255, 140) else Plain.WHITE
		t.Shade.Visible = no
		t.Edge.Transparency = if i == picks[tab] then 0 else 1
	end
	local entry = chosen()
	local key = `{entry.Id}/{player:GetAttribute("Run_" .. entry.Id) or 0}`
	if bench.Shown ~= key then
		bench.Shown = key
		bench.Art:ClearAllChildren()
		artOf(bench.Art, entry.Id, entry, 92)
		bench.Name.Text = if entry.Give and entry.Give > 1 then `{entry.Name} x{entry.Give}` else entry.Name
		bench.Info.Text = entry.Info
	end
	local cost = benchCost(entry)
	local ok = cost ~= nil and have >= cost and not locked(entry)
	bench.Make.BackgroundColor3 = if ok then Plain.GREEN else GREY_BUTTON
	bench.MakeText.Text = if noBoss(entry) then "BEAT THE FIRST BOSS" elseif locked(entry) then `NEEDS LEVEL {entry.Bench}`
		elseif entry.Hammer then "USE"
		elseif cost then `{if entry.Build then "BUILD" else "MAKE"}  🔩 {cost}`
		elseif entry.Id == "Gun" then "HOLD A GUN"
		else "YOU HAVE IT"
end

local function fillTab()
	for _, c in bench.Grid:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	bench.Tiles, bench.Shown = {}, nil
	for id, b in bench.Tabs do
		b.BackgroundColor3 = if id == tab then Plain.ORANGE else Color3.fromRGB(52, 55, 70)
	end
	for _, entry in Config.Bench do
		if entry.Tab ~= tab then
			continue
		end
		local i = #bench.Tiles + 1
		local b = Plain.Button(bench.Grid, 9, Color3.fromRGB(52, 55, 70), { Name = entry.Id, LayoutOrder = i, BackgroundTransparency = 0.25 })
		local edge = Plain.Line(b, Plain.YELLOW, 2)
		local art = Plain.Box(b, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(60, 60) })
		artOf(art, entry.Id, entry, 60)
		local shade = Plain.Glass(b, 9, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.45, ZIndex = 4 })
		local cost = Plain.Text(b, "", 12, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 16), ZIndex = 5 })
		b.Activated:Connect(function()
			picks[tab] = i
			SfxController.Fx("Click", nil, 0.6)
			refreshBench()
		end)
		bench.Tiles[i] = { Entry = entry, Cost = cost, Shade = shade, Edge = edge }
	end
	refreshBench()
end

function openBench()
	if bench then
		return
	end
	building().Stop()
	local w = Plain.Window(top, "WORKBENCH", 544, 292, closeBench)
	bench = { Window = w, Tiles = {}, Tabs = {} }
	State.SetMouseFree("Bench", true)
	bench.Have = Plain.Text(w.Frame, "🔩 0", 18, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -52, 0, 10), Size = UDim2.fromOffset(120, 24), TextXAlignment = Enum.TextXAlignment.Right })
	for i, t in Config.BenchTabs do
		local b = Plain.Button(w.Body, 8, Color3.fromRGB(52, 55, 70), { Name = "Tab" .. t.Id, Position = UDim2.fromOffset((i - 1) * 61, 0), Size = UDim2.fromOffset(57, 28) })
		Plain.Text(b, t.Name, 13, { Size = UDim2.fromScale(1, 1) })
		b.Activated:Connect(function()
			if bench and tab ~= t.Id then
				tab = t.Id
				SfxController.Fx("Click", nil, 0.6)
				fillTab()
			end
		end)
		bench.Tabs[t.Id] = b
	end
	bench.Up = Plain.Button(w.Body, 8, Plain.ORANGE, { Name = "Upgrade", Position = UDim2.fromOffset(248, 0), Size = UDim2.fromOffset(116, 28) })
	bench.UpText = Plain.Text(bench.Up, "", 13, { Size = UDim2.fromScale(1, 1) })
	bench.Up.Activated:Connect(function()
		local price = Config.BenchLevels[RS:GetAttribute("Run_Bench") or 1]
		if price and (RS:GetAttribute("Run_Gears") or 0) >= price then
			Net.Get("Run"):FireServer("Craft", "BenchUp")
		elseif price then
			SfxController.Fx("Warning", nil, 0.6)
		end
	end)
	bench.Grid = Plain.Box(w.Body, { Position = UDim2.fromOffset(0, 38), Size = UDim2.fromOffset(364, 184) })
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(68, 86)
	g.CellPadding = UDim2.fromOffset(6, 8)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = bench.Grid
	local side = Plain.Box(w.Body, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(144, 236) })
	bench.Art = Plain.Box(side, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(92, 92) })
	bench.Name = Plain.Text(side, "", 17, { Position = UDim2.fromOffset(0, 94), Size = UDim2.new(1, 0, 0, 22) })
	bench.Info = Plain.Text(side, "", 13, { Position = UDim2.fromOffset(0, 118), Size = UDim2.new(1, 0, 0, 52), TextColor3 = Plain.GREY, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	bench.Make = Plain.Button(side, 10, Plain.GREEN, { Name = "Make", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 42) })
	bench.MakeText = Plain.Text(bench.Make, "", 15, { Size = UDim2.fromScale(1, 1) })
	bench.Make.Activated:Connect(function()
		local entry = chosen()
		local price = benchCost(entry)
		if price and not locked(entry) and (RS:GetAttribute("Run_Gears") or 0) >= price then
			if entry.Build or entry.Hammer then
				closeBench()
				SfxController.Fx("Click", nil, 0.8, 1.2)
				building().Start(entry)
			else
				Net.Get("Run"):FireServer("Craft", entry.Id)
			end
		else
			SfxController.Fx("Warning", nil, 0.6)
		end
	end)
	fillTab()
	SfxController.Fx("TabletOpen", nil, 0.5)
end
-- The trader (v178): three wishes. Left what he wants, right what he gives for it -----------------------------------------

local trade: any = nil
local function closeTrade()
	if trade then
		trade.Window.Frame:Destroy()
		trade = nil
		State.SetMouseFree("Trade", false)
	end
end

local OFFER = { Armor = "ARMOR", Sack = "BIGGER SACK", Light = "BETTER LIGHT", Axe = "BETTER AXE", Pick = "BETTER PICKAXE" }
local HARD = { Color3.fromRGB(120, 210, 130), Color3.fromRGB(90, 180, 255), Color3.fromRGB(200, 120, 255) }

local function giveArt(parent: GuiObject, give: any, size: number): string
	if give.Loose then
		RunItems.Picture(parent, give.Loose, size, { AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 })
		return `{give.N or 1} {string.upper(Config.Items[give.Loose].Name)}`
	elseif give.Gun then
		artOf(parent, "Gun", { Item = Config.Guns[give.Gun][1] }, size)
		return if give.Gun > 1 then "A STRONG GUN" else "A GUN"
	elseif give.Item then
		artOf(parent, give.Item, { Item = give.Item }, size)
		return `{give.N or 1} {string.upper(Consumables[give.Item].Name)}`
	end
	if give.Id == "Armor" then
		RunItems.Picture(parent, `Armor:{give.Tier or 1}`, size, { AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 })
		return OFFER.Armor
	end
	artOf(parent, give.Id, { Tier = give.Tier, Icon = if give.Id == "Sack" then "Backpack" elseif give.Id == "Armor" then "Shield" else nil }, size)
	return OFFER[give.Id] or give.Id
end

local function openTrade(data: any)
	closeTrade()
	closeBench()
	local w = Plain.Window(top, "TRADER", 420, 268, closeTrade)
	trade = { Window = w, At = os.clock() }
	State.SetMouseFree("Trade", true)
	for i, o in data.Wishes do
		local ok = not o.Done and o.Have >= o.N
		local row = Plain.Glass(w.Body, 10, { Position = UDim2.fromOffset(0, (i - 1) * 70), Size = UDim2.new(1, 0, 0, 64), BackgroundTransparency = 0.25, BackgroundColor3 = Color3.fromRGB(52, 55, 70) })
		Plain.Box(row, { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(0, 4, 1, -16), BackgroundTransparency = 0, BackgroundColor3 = HARD[i] })
		RunItems.Picture(row, o.Id, 54, { Position = UDim2.fromOffset(12, 5), ZIndex = 3 })
		Plain.Text(row, Config.Items[o.Id].Name, 13, { Position = UDim2.fromOffset(70, 10), Size = UDim2.fromOffset(96, 20), TextXAlignment = Enum.TextXAlignment.Left })
		Plain.Text(row, `{math.min(o.Have, o.N)}/{o.N}`, 17, { Position = UDim2.fromOffset(70, 31), Size = UDim2.fromOffset(96, 22), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = if ok or o.Done then Plain.GREEN else Plain.GREY })
		Plain.Text(row, "\u{27A1}", 20, { Position = UDim2.fromOffset(160, 0), Size = UDim2.new(0, 26, 1, 0) })
		local art = Plain.Box(row, { Position = UDim2.fromOffset(188, 6), Size = UDim2.fromOffset(52, 52) })
		local name = giveArt(art, o.Give, 52)
		Plain.Text(row, name, 12, { Position = UDim2.fromOffset(242, 0), Size = UDim2.new(0, 66, 1, 0), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left })
		local b = Plain.Button(row, 9, if ok then Plain.GREEN else GREY_BUTTON, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(76, 40) })
		Plain.Text(b, if o.Done then "DONE" else "TRADE", 15, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
		b.Activated:Connect(function()
			if ok then
				Net.Get("Run"):FireServer("Trade", i)
			else
				SfxController.Fx("Warning", nil, 0.6)
			end
		end)
	end
	SfxController.Fx("TabletOpen", nil, 0.5)
end
-- Prize card --------------------------------------------------------------------------------------------------------

local news: Frame? = nil -- (the two lines at the top, see Banner)
local function prize(data: any)
	if news then -- (never two big texts over each other)
		news:Destroy()
		news = nil
	end
	local h = holder(gui, { Name = "Prize", AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.33), Size = UDim2.fromOffset(460, 300) })
	Cartoon.FitToScreen(h, 460, 760, 20)
	Cartoon.Burst(h, data.Color or GOLD, 460, { AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.45), ImageTransparency = 0.25 })
	Cartoon.TitleText(h, data.Title or "YOU WIN!", 36, { TextXAlignment = CENTER, Size = UDim2.new(1, 0, 0, 50), TextColor3 = GOLD, ZIndex = 4 })
	if data.Item then
		local f = holder(h, { AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromOffset(230, 150), ZIndex = 3 })
		local pic = require(UI.HUD).ItemPicture(f, data.Item)
		if pic and pic:IsA("ImageLabel") then -- (the small round pictures: make them big here)
			pic.Size = UDim2.fromOffset(140, 140)
		end
	end
	if data.Name then
		Cartoon.TitleText(h, string.upper(data.Name), 32, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, if data.Item then 212 else 120), Size = UDim2.new(1, 0, 0, 40), ZIndex = 4 })
	end
	if data.Coins then
		Cartoon.Icon(h, "Coin", 40, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -6, 0, 254), ZIndex = 4 })
		Cartoon.TitleText(h, `+{data.Coins}`, 28, { Position = UDim2.new(0.5, 0, 0, 257), Size = UDim2.fromOffset(160, 34), ZIndex = 4 })
	end
	Cartoon.PopIn(h, 0.3)
	SfxController.Fx("RareDrop")
	task.delay(4.2, function()
		local s = h:FindFirstChildOfClass("UIScale")
		if s then
			TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0.01 }):Play()
		end
		task.wait(0.27)
		h:Destroy()
	end)
end

-- Out: you watch your friends -------------------------------------------------------------------------------------------

local out: any = nil

local function closeOut()
	if out then
		out.Gui:Destroy()
		RunService:UnbindFromRenderStep("PH_RunWatch")
		out = nil
		State.Set("Cinematic", false)
	end
end

local function watchCamera()
	-- a slow circle round a friend who is still up (or the camp)
	local cam = workspace.CurrentCamera
	local at: Vector3? = nil
	for _, p in Players:GetPlayers() do
		local c = p ~= player and not p:GetAttribute("Run_Dead") and p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			at = r.Position
			break
		end
	end
	local target = at or Vector3.new(0, 26, 0)
	out.At = if out.At and (out.At - target).Magnitude < 60 then out.At:Lerp(target, 0.12) else target
	local a = os.clock() * 0.16
	local r, h = if at then 20 else 46, if at then 11 else 24
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(out.At + Vector3.new(math.cos(a) * r, h, math.sin(a) * r), out.At)
	cam.FieldOfView = 62
end

local function showOut(data: any)
	closeOut()
	local f = holder(top, { Name = "Out", Size = UDim2.fromScale(1, 1) })
	out = { Gui = f, At = nil }
	local box = holder(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -26), Size = UDim2.fromOffset(560, 150) })
	Cartoon.FitToScreen(box, 560, 560, 20)
	Cartoon.Soft(box, GLASS, { Size = UDim2.fromScale(1, 1), ImageTransparency = 0.15 })
	Cartoon.Icon(box, "Skull", 112, { AnchorPoint = MID, Position = UDim2.fromOffset(66, 70), ZIndex = 3 })
	Cartoon.TitleText(box, "KNOCKED OUT", 34, { Position = UDim2.fromOffset(136, 14), Size = UDim2.new(1, -150, 0, 46), TextColor3 = RED, ZIndex = 3 })
	local line = Cartoon.TitleText(box, "BACK AT SUNRISE", 23, { Position = UDim2.fromOffset(136, 62), Size = UDim2.new(1, -150, 0, 32), TextColor3 = GOLD, ZIndex = 3 })
	local _, set = Cartoon.Bar(box, GOLD, { Position = UDim2.fromOffset(136, 104), Size = UDim2.fromOffset(400, 24), ZIndex = 3 })
	Cartoon.PopIn(box, 0.5)
	sound("PowerDown", 0.8)
	local mine = out
	local t0 = os.clock()
	task.delay(1.4, function()
		if out == mine then
			State.Set("Cinematic", true)
			RunService:BindToRenderStep("PH_RunWatch", Enum.RenderPriority.Camera.Value + 6, watchCamera)
		end
	end)
	task.spawn(function()
		local Clock = require(Shared.Modules.DayNightClock)
		while out == mine do
			if data.Life then
				local t = os.clock() - t0
				line.Text = `BACK IN {math.max(0, math.ceil(data.Wait - t))}`
				set(t / data.Wait)
			else
				local info = Clock.GetPhaseInfo(Clock.GetCycleTime())
				set(if info.Name == "Night" then info.Progress else 0)
			end
			task.wait(0.2)
		end
	end)
end

-- The end -------------------------------------------------------------------------------------------------------------

local over: any = nil
local function closeOver()
	if over then
		over.Gui:Destroy()
		over = nil
		State.SetMouseFree("RunOver", false)
	end
end

local function showOver(data: any)
	closeOver()
	closeBench()
	closeOut()
	local f = holder(top, { Name = "Over", Size = UDim2.fromScale(1, 1), BackgroundColor3 = if data.Won then Color3.fromRGB(40, 90, 190) else Color3.fromRGB(24, 16, 56) })
	over = { Gui = f }
	State.SetMouseFree("RunOver", true)
	TweenService:Create(f, TweenInfo.new(0.8), { BackgroundTransparency = 0.18 }):Play()
	local b = holder(f, { AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(760, 540) })
	Cartoon.FitToScreen(b, 760, 560, 20)
	Cartoon.Burst(b, if data.Won then GOLD else Color3.fromRGB(150, 90, 255), 760, { AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.36), ImageTransparency = 0.45 })
	Cartoon.TitleText(b, if data.Won then "YOU SURVIVED" else "GAME OVER", 60, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 84), TextColor3 = if data.Won then GOLD else RED, ZIndex = 3 })
	Cartoon.Icon(b, if data.Won then "Trophy" else "Moon", 130, { AnchorPoint = MID, Position = UDim2.fromOffset(270, 170), ZIndex = 3 })
	local big = Cartoon.TitleText(b, "0", 110, { Position = UDim2.fromOffset(350, 104), Size = UDim2.fromOffset(190, 124), ZIndex = 3 })
	Cartoon.TitleText(b, if data.Nights == 1 then "DAY" else "DAYS", 36, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 232), Size = UDim2.new(1, 0, 0, 44), ZIndex = 3 })
	if data.Nights > 0 and data.Nights >= data.Best then
		Cartoon.Sticker(b, "BEST!", Color3.fromRGB(255, 80, 150), 120, { AnchorPoint = MID, Position = UDim2.fromOffset(590, 150), Rotation = 12, ZIndex = 5 })
	end
	-- three little cards: dinos beaten, raids, coins
	for i, s in { { "Skull", data.Kills }, { "Chest", data.Raids }, { "Coin", data.Coins } } do
		local c = Cartoon.Card(b, ({ Cartoon.RED, Cartoon.PURPLE, Color3.fromRGB(240, 160, 30) })[i], { Position = UDim2.fromOffset(122 + (i - 1) * 176, 294), Size = UDim2.fromOffset(164, 92), SliceScale = 0.36, ZIndex = 3 })
		Cartoon.Icon(c, s[1], 66, { AnchorPoint = MID, Position = UDim2.new(0, 42, 0.5, -3), ZIndex = 4 })
		Cartoon.TitleText(c, (if i == 3 then "+" else "") .. s[2], 30, { TextXAlignment = CENTER, Position = UDim2.fromOffset(74, 24), Size = UDim2.new(1, -82, 0, 38), TextScaled = true, ZIndex = 4 })
	end
	local againB, againT = Cartoon.GlossButton({ Parent = b, Name = "Again", Text = if data.Won then "KEEP GOING!" else "PLAY AGAIN!", Icon = "ThumbsUp", Color = Cartoon.GREEN, Size = UDim2.fromOffset(330, 84), Position = UDim2.fromOffset(122, 416), TextSize = 32, ZIndex = 3 })
	over.Text = againT
	local lobby = Cartoon.GlossButton({ Parent = b, Name = "Lobby", Text = "LEAVE", Color = Cartoon.BLUE, Size = UDim2.fromOffset(172, 84), Position = UDim2.fromOffset(466, 416), TextSize = 28, ZIndex = 3 })
	againB.Activated:Connect(function()
		sound("Click")
		Net.Get("Run"):FireServer(if data.Won then "KeepGoing" else "Again")
	end)
	lobby.Activated:Connect(function()
		sound("Click")
		Net.Get("Run"):FireServer("Lobby")
	end)
	Cartoon.PopIn(b, 0.5)
	sound(if data.Won then "MayhemHit" else "TrailerHit", 0.8)
	task.spawn(function()
		for n = 0, data.Nights do
			big.Text = tostring(n)
			if n > 0 then
				sound("Tick", 0.6)
			end
			task.wait(math.min(0.14, 1.4 / math.max(1, data.Nights)))
		end
		pop(big, 1.3)
	end)
end

-- Big words in the middle (the start of a run) ---------------------------------------------------------------------------

function RunUI.Title(text: string, sub: string?, hold: number?)
	local h = holder(top, { Name = "Title", AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(900, 190) })
	Cartoon.FitToScreen(h, 900, 760, 30)
	Plain.Title(h, text, 58, { Size = UDim2.new(1, 0, 0, 74), ZIndex = 3 })
	if sub then
		Plain.Text(h, sub, 25, { Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 0, 34), TextColor3 = Plain.GREY, ZIndex = 3 })
	end
	Cartoon.PopIn(h, 0.2)
	sound("TrailerHit", 0.8)
	task.delay(hold or 3.4, function()
		for _, d in h:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, TweenInfo.new(0.5), { Transparency = 1 }):Play()
			end
		end
		task.wait(0.55)
		h:Destroy()
	end)
end

-- Messages from the server --------------------------------------------------------------------------------------------------

-- v177: news is two quiet lines at the top, no card and no sun rays; a new one takes the old one's place
local Banner = function(title: string, sub: string, color: Color3)
	if news then
		news:Destroy()
	end
	local h = holder(gui, { Name = "News", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.17, 0), Size = UDim2.fromOffset(520, 64) })
	Plain.Fit(h)
	news = h
	local a = Plain.Title(h, title, 27, { Size = UDim2.new(1, 0, 0, 34), TextColor3 = color })
	local line = Plain.Box(h, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 36), Size = UDim2.fromOffset(0, 2), BackgroundTransparency = 0.25, BackgroundColor3 = color })
	local b = Plain.Text(h, sub, 15, { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 20) })
	TweenService:Create(line, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(230, 2) }):Play()
	for _, t in { a, b } do
		t.TextTransparency = 1
		TweenService:Create(t, TweenInfo.new(0.35), { TextTransparency = 0 }):Play()
	end
	task.delay(3.6, function()
		if news ~= h then
			return
		end
		news = nil
		for _, t in { a, b } do
			TweenService:Create(t, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
			TweenService:Create(t:FindFirstChildOfClass("UIStroke") :: UIStroke, TweenInfo.new(0.5), { Transparency = 1 }):Play()
		end
		TweenService:Create(line, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		task.wait(0.55)
		h:Destroy()
	end)
end
local on: { [string]: (any) -> () } = {}

function on.Got(d)
	if d.Kind == "DNA" then
		floatText(d.Pos, "🧬", "+")
	elseif Config.Items[d.Kind] then
		floatText(d.Pos, d.Kind, `+{d.N}`)
	else
		floatText(d.Pos, "🍖", "+")
	end
	SfxController.Fx(if d.Kind == "Amber" then "AmberTap" elseif Config.Items[d.Kind] and Config.Items[d.Kind].Scrap and d.Kind ~= "Wood" then "MetalClang" else "Pickup", nil, 0.6)
end
function on.Ate(d)
	floatText(d.Pos + Vector3.new(0, 2, 0), string.rep("🍴", d.N), "+")
	SfxController.Fx("DinoBite", nil, 0.5, 1.5)
end
function on.Loot(d)
	NotifyUI.Toast(d.Name or d.Item, "Reward")
	SfxController.Fx("Reward", nil, 0.7)
end
local function no(text: string)
	NotifyUI.Toast(text, "Warning") -- (makes the short error sound too)
end
function on.Full()
	no("Your sack is full!")
end
function on.FireFull()
	no("The fire can't get bigger!")
end
function on.WrongTool(d)
	no(if d.Need == "Axe" then "Use your axe!" else "Use your pickaxe!")
end
function on.NoPlant()
	no("You can't plant here!")
end
function on.NoBattery()
	no("Battery empty! Find a new one!")
end
function on.NoLight()
	no("Find a flashlight in the light tower!")
end
function on.NewBattery()
	NotifyUI.Toast("New battery!", "Info")
	SfxController.Fx("Equip")
end
function on.Toss(d) -- (Controllers/RunHands shows it flying)
	if d.By == player.UserId then
		RunHud.Learned[if d.Where == "Fire" then "Fed" else "Ground"] = true
	end
end
function on.Bench()
	openBench()
end
function on.Crate(d)
	closeBench()
	require(script.Parent.RunCrate).Open(top, d.Model)
end
function on.Trader(d)
	openTrade(d)
end
function on.Traded()
	closeTrade()
	SfxController.Fx("Purchase")
end
function on.TraderHere()
	NotifyUI.Toast("The trader is at your camp!", "Info")
	SfxController.Fx("Reward", nil, 0.5)
end
function on.TraderGone()
	closeTrade()
end
function on.BuiltUp(d)
	if d.Beds then
		Banner("NEW BED!", `Every night counts {d.Beds + 1} days!`, GOLD)
	end
end
function on.BenchUp(d)
	sound("PowerUp")
	Banner("BETTER WORKBENCH!", `Level {d.Level}: new things to build!`, GOLD)
	if bench then
		Plain.Pop(bench.Up, 1.25)
	end
end
function on.SkipSet()
	sound("PowerUp")
	Banner("TIME GATE!", "The next night is skipped!", Color3.fromRGB(190, 130, 255))
end
function on.Skipped()
	Banner("WHOOSH!", "The night is gone!", Color3.fromRGB(190, 130, 255))
end
function on.Built(d)
	SfxController.Fx("Craft")
	if bench then
		Plain.Pop(bench.Art, 1.3)
	end
	for _, e in Config.Bench do
		if e.Id == d.Id and e.Item and Consumables[e.Item].Placed then
			closeBench()
			holdBuilt(e.Item)
		end
	end
end
function on.Prize(d)
	prize(d)
end
function on.Died(d)
	closeBench()
	closeTrade()
	showOut(d)
end
function on.Dusk(d)
	if d.Kind == "Big" then
		if RS:GetAttribute("Run_BossIn") == 0 then -- (v180: say who it is, before the dark)
			Banner(`{RunHud.BossName()} IS COMING!`, "Heal up! Everybody to the fire!", RED)
		else
			Banner("THE DINOS ARE COMING!", "Stay together! Save the fire!", RED)
		end
		-- drums in the dark
		task.spawn(function()
			for _ = 1, 4 do
				for _, gap in { 0.32, 0.32, 0.7 } do
					SfxController.Fx("BigThud", nil, 0.8, 0.7)
					task.wait(gap)
				end
			end
		end)
	else
		local e = Config.Events[d.Kind] -- (v178: most nights have something special)
		if e then
			Banner(e.Name, e.Text, e.Color)
			SfxController.Fx("BossWarn", nil, 0.5)
		else
			Banner("NIGHT IS COMING!", "Go back to the fire!", Color3.fromRGB(150, 170, 255))
		end
	end
end
function on.Dawn(d)
	local tonight = RS:GetAttribute("Run_Tonight")
	Banner(`DAY {d.Day}`, if tonight == "Big" then "Big attack tonight!" elseif d.Gain > 1 then `You slept well: +{d.Gain} days!` else `+{d.Coins} coins`, if tonight == "Big" then RED else GOLD)
	SfxController.Fx("Purchase")
	-- v180: nobody should be surprised by a boss: two days, one day and the morning before
	local left = RS:GetAttribute("Run_BossIn")
	if left and left <= 2 then
		task.delay(4.5, function()
			local name = RunHud.BossName()
			Banner(if left == 0 then "BOSS TONIGHT!" else `BOSS IN {left} {if left == 1 then "NIGHT" else "NIGHTS"}!`, `{name}. Build traps and get ready!`, RED)
			sound("TrailerHit", 0.5)
		end)
	end
end
function on.Over(d)
	closeTrade()
	if d.Won then -- (v180: first the ending)
		closeBench()
		closeOut()
		task.wait(1.2)
		local ok, err = pcall(require(Controllers.RunFinale).Play)
		if not ok then
			warn("[PRIMAL HOUR] finale:", err)
		end
		-- (a friend may have gone on already)
		if RS:GetAttribute("Run_State") == "Over" then
			showOver(d)
		end
		return
	end
	task.delay(1.6, showOver, d)
end
function on.Votes(d)
	if over then
		over.Text.Text = `READY {d.N}/{d.Of}`
	end
end
function on.Loading()
	if over then
		over.Text.Text = "LOADING..."
		TweenService:Create(over.Gui, TweenInfo.new(0.8), { BackgroundTransparency = 0 }):Play()
	end
end
function on.Go(d)
	closeOver()
	closeOut()
	table.clear(RunHud.Learned)
	if d.Endless then
		RunUI.Title("KEEP GOING!", "How far can you get?")
	elseif not State.Cinematic then
		RunUI.Title(`SURVIVE {d.Of} DAYS!`, "Keep the fire burning!")
	end
end
function on.LevelUp(d)
	sound("PowerUp")
	Banner(if d.Bigger then "THE MAP IS BIGGER!" else "BIG FIRE!", `Fire level {d.Level}`, GOLD)
end
function on.LightsOut()
	sound("PowerDown")
	sound("GenDown", 0.8)
	Banner("THE FIRE IS OUT!", "Bring wood, quick!", RED)
end
function on.LightsOn()
	sound("PowerUp")
end
local RAID_JOB = {
	Nest = "Find the hidden keys!", Plane = "Bring fuel to the plane!", Temple = "Light all the fires!",
	Tower = "Send the signal!", Crystals = "Smash the giant amber!", Lab = "Turn on all the power!",
}
function on.RaidStart(d)
	sound("TrailerHit", 0.6)
	Banner(d.Name, if d.First and d.Level > 1 then `Level {d.Level}: they are stronger!` else RAID_JOB[d.Id] or "Beat them all!", d.Color)
end
function on.RaidPhase(d)
	sound("TrailerHit", 0.5)
	Banner(d.Text, d.Sub, d.Color)
end
function on.RaidSearch(d)
	if d.Found then
		SfxController.Fx("LevelUpFanfare", nil, 0.5)
		Banner("YOU FOUND THE KEY!", "The gate is open!", GOLD)
	elseif d.By == player.UserId then
		NotifyUI.Toast("No key in here!", "Info")
	end
end
function on.RaidOpen()
	SfxController.Fx("LevelUpFanfare", nil, 0.6)
	Banner("THE VAULT IS OPEN!", "Go and get the chest!", GOLD)
end
function on.RaidWave(d)
	if d.Group > 1 then
		SfxController.Fx("BossRisen", nil, 0.35, 1.3)
	end
end
function on.Gate(d)
	if d.Vault then
		SfxController.Fx("LevelUpFanfare", nil, 0.5)
	end
end
function on.RaidBack(d)
	NotifyUI.Toast(`{d.Name} is full again!`, "Info")
end
function on.RaidWon()
	SfxController.Fx("LevelUpFanfare", nil, 0.7)
end
function on.RaidLost()
	NotifyUI.Toast("You left the raid! Go back in!", "Warning")
end
function on.HaveIt(d)
	NotifyUI.Toast(if d.What == "Light" then "You have a flashlight already!" else "Your pickaxe is just as good!", "Info")
end
-- the lost scientists (v177)
function on.LostFind(d)
	sound("Click")
	NotifyUI.Toast(`Go and find {d.Name}! {string.rep("\u{1F480}", (d.Hard or 0) + 1)}`, "Info") -- (skulls = how hard)
end
function on.LostFar(d)
	NotifyUI.Toast(`Make the fire bigger to reach {d.Name}!`, "Warning")
end
function on.LostSafe(d)
	NotifyUI.Toast(if d.Name then `{d.Name} is safe!` else "Everybody is on the way home!", "Info")
end
function on.LostKey(d)
	NotifyUI.Toast(if d.Left and d.Left > 0 then `You got a key! {d.Left} left!` else "You got the key! Open the cage!", "Info")
end
function on.LostRune(d)
	if d.Good then
		SfxController.Fx("PowerUp", d.Pos, 0.8, 0.8 + d.N * 0.12)
	else
		SfxController.Fx("PowerDown", d.Pos, 1)
		NotifyUI.Toast("Wrong stone! Start again!", "Warning")
	end
end
function on.LostHunt()
	Banner("RUN!", "They want the scientist back!", RED)
end
function on.LostClear()
	NotifyUI.Toast("Open the cage!", "Info")
end
function on.LostOpen(d)
	SfxController.Fx("GateMove", d.Pos, 0.8, 1.3)
end
function on.LostCarry(d)
	sound("PowerUp", 0.6)
	NotifyUI.Toast(`Carry {d.Name} to the fire!`, "Info")
end
function on.LostHome(d)
	SfxController.Fx("LevelUpFanfare", nil, 0.7)
	Banner(`{string.upper(d.Name)} IS SAFE`, `{d.Perk or "Days go by faster!"}  {d.N}/{d.Of}`, GOLD)
	if d.N < d.Of then
		task.delay(4, NotifyUI.Toast, "The next one is guarded better!", "Warning")
	end
end
-- v178: chests and the special nights (the pictures are in Controllers/RunNight)
function on.HaveBetter(d)
	NotifyUI.Toast(d.Text or "You have a better one!", "Info")
end
function on.Curse()
	Banner("CURSED CHEST!", "Beat them all to open it!", Color3.fromRGB(190, 120, 255))
end
function on.CurseBroken()
	Banner("CURSE BROKEN!", "It is yours!", GOLD)
end
function on.Stolen(d)
	if d.N > 0 then
		NotifyUI.Toast(`A thief took {d.N} bolts! Catch it!`, "Warning")
	end
end
function on.GotBack(d)
	floatText(d.Pos, "Scrap", `+{d.N}`)
	NotifyUI.Toast(`You got {d.N} bolts back!`, "Info")
end
function on.ThiefGone(d)
	if d.N > 0 then
		NotifyUI.Toast("The thief got away!", "Warning")
	end
end
function on.Star()
	NotifyUI.Toast("A star is falling! Look for the light!", "Info")
end
function on.TotemDown(d)
	if d.Left > 0 then
		NotifyUI.Toast(`{d.Left} dark totem{if d.Left == 1 then "" else "s"} left!`, "Info")
	else
		Banner("THE FIRE IS SAFE!", "All dark totems are gone!", GOLD)
	end
end
function on.Dare()
	Banner("IT COMES INTO THE LIGHT!", "Quick, feed the fire!", RED)
end
function on.HitBack()
	NotifyUI.Toast("Hit back!", "Info")
end
local LUCK = { Bad = { "BAD LUCK!", Color3.fromRGB(190, 190, 200) }, Okay = { "NOT BAD!", Color3.fromRGB(110, 220, 130) }, Good = { "GOOD LUCK!", Color3.fromRGB(90, 180, 255) }, Amazing = { "AMAZING LUCK!", GOLD } }
function on.DinoTurn(d)
	local def = require(Shared.Config.Dinos).List[d.Species]
	local name = def and def.DisplayName or "dino"
	if d.Player ~= player then
		NotifyUI.Toast(`{d.Player.DisplayName} is a {name}!`, "Info")
	else
		local l = LUCK[d.Luck] or LUCK.Okay
		Banner(l[1], `You are a {name} for {d.Seconds} seconds!`, l[2])
		sound("PowerUp", 0.7)
	end
end
function on.HelperDown(d) -- (v181: the scientists can be knocked out)
	NotifyUI.Toast(`{d.Name} is down! Bring a bandage!`, "Warning")
	SfxController.Fx("Splat", d.Pos, 0.9, 0.7)
end
function on.HelperUp(d)
	SfxController.Fx("LevelUpFanfare", d.Pos, 0.5, 1.2)
end
function on.Returned(d) -- (v181: a friend who had dropped out)
	if d.Player and d.Player ~= player then
		NotifyUI.Toast(`{d.Player.DisplayName} is back!`, "Info")
		sound("PowerUp", 0.4)
	end
end
function on.Fell(d)
	if d.Player ~= player then
		NotifyUI.Toast(`{d.Player.DisplayName} is out!`, "Warning")
	end
end
function on.Back(d)
	if d.Player == player then
		closeOut()
		sound("PowerUp", 0.6)
	end
end

function RunUI.Init()
	RunHud.Init()
	gui = screenGui("PH_Run", 9)
	top = screenGui("PH_RunTop", 70)
	Net.Get("Run").OnClientEvent:Connect(function(kind, data)
		local fn = on[kind]
		if fn then
			fn(data or {})
		end
	end)
	local openedAt = 0
	UserInputService.InputBegan:Connect(function(input)
		if (bench or trade) and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonB) and os.clock() - openedAt > 0.4 then
			closeBench()
			closeTrade()
		end
	end)
	local from: Vector3? = nil
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		gui.Enabled = not State.Cinematic and not State.TabletOpen
		acc += dt
		if acc < 0.12 then
			return
		end
		acc = 0
		checkBuilt()
		refreshBench()
		-- walked away from the bench or the trader
		if bench or trade then
			local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not from and r then
				from, openedAt = r.Position, os.clock()
			end
			if not r or (r.Position - from :: Vector3).Magnitude > 12 or State.Downed then
				closeBench()
				closeTrade()
			end
		else
			from, openedAt = nil, math.huge
		end
	end)
end

RunUI.OpenBench = openBench -- (tests)
RunUI.On = on

return RunUI