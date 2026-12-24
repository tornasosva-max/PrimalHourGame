-- RunUI (v171, survival place only): what you see during a run. Pictures first, very few words:
--   * the run card: night + hearts, the light (amber) bar, your bag, your food
--   * one hint chip under the clock (raid left / bag full / fuel low / too dark)
--   * the workbench, the prize card, the "back at sunrise" screen while you watch friends, the end screen
-- Everything comes from Run_ attributes and the "Run" remote (Services/SurvivalService).

local GuiService = game:GetService("GuiService")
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

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local AudioController = require(Controllers.AudioController)
local ClientData = require(Controllers.ClientData)
local Device = require(Controllers.Device)
local SfxController = require(Controllers.SfxController)
local State = require(Controllers.State)
local Cartoon = require(UI.Cartoon)
local NotifyUI = require(UI.NotifyUI)

local RunUI = {}

local player = Players.LocalPlayer
local RS = ReplicatedStorage
local gui: ScreenGui -- hides with the HUD
local top: ScreenGui -- big screens
local GLASS = Color3.fromRGB(20, 24, 80)
local AMBER = Color3.fromRGB(255, 160, 36)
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

-- The run card ------------------------------------------------------------------------------------------------

local card: any = {}

local function buildCard()
	local c = Cartoon.Soft(gui, GLASS, { Name = "RunCard", Size = UDim2.fromOffset(252, 168) })
	card.Root = c
	Cartoon.Icon(c, "Moon", 38, { Position = UDim2.fromOffset(10, 6) })
	card.Night = Cartoon.TitleText(c, "NIGHT 1", 25, { Position = UDim2.fromOffset(52, 11), Size = UDim2.fromOffset(130, 30) })
	card.Hearts = {}
	for i = 1, 2 do
		card.Hearts[i] = Cartoon.Icon(c, "Heart", 26, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10 - (i - 1) * 27, 0, 12), Visible = false })
	end
	-- the light
	card.FuelIcon = Cartoon.Icon(c, "Amber", 36, { AnchorPoint = MID, Position = UDim2.fromOffset(28, 66) })
	local bar, setFuel = Cartoon.Bar(c, AMBER, { Name = "Fuel", Position = UDim2.fromOffset(52, 54), Size = UDim2.fromOffset(188, 24) })
	card.FuelBar, card.SetFuel = bar, setFuel
	card.FuelText = Cartoon.Text(bar, "", 15, { TextXAlignment = CENTER, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	-- the bag
	card.BagIcon = Cartoon.Icon(c, "Backpack", 36, { AnchorPoint = MID, Position = UDim2.fromOffset(28, 104) })
	card.BagText = Cartoon.TitleText(c, "0/10", 20, { Position = UDim2.fromOffset(52, 92), Size = UDim2.fromOffset(72, 26) })
	Cartoon.Icon(c, "Amber", 24, { AnchorPoint = MID, Position = UDim2.fromOffset(142, 104) })
	card.BagAmber = Cartoon.TitleText(c, "0", 18, { Position = UDim2.fromOffset(156, 93), Size = UDim2.fromOffset(30, 24) })
	Cartoon.Icon(c, "Scrap", 24, { AnchorPoint = MID, Position = UDim2.fromOffset(198, 104) })
	card.BagScrap = Cartoon.TitleText(c, "0", 18, { Position = UDim2.fromOffset(212, 93), Size = UDim2.fromOffset(30, 24) })
	-- food
	card.FoodIcon = Cartoon.Icon(c, "MeatBait", 36, { AnchorPoint = MID, Position = UDim2.fromOffset(28, 142) })
	local food, setFood = Cartoon.Bar(c, Color3.fromRGB(255, 110, 70), { Name = "Food", Position = UDim2.fromOffset(52, 132), Size = UDim2.fromOffset(188, 20) })
	card.FoodBar, card.SetFood = food, setFood

	local scale = Instance.new("UIScale")
	scale.Parent = c
	local function place()
		local vp = workspace.CurrentCamera.ViewportSize
		local inset = GuiService:GetGuiInset().Y
		if Device.IsMobile() then
			-- phones: top right, where the money strip is in the open world
			scale.Scale = math.clamp(vp.Y / 610, 0.54, 1) * 0.86
			c.AnchorPoint = Vector2.new(1, 0)
			c.Position = UDim2.new(1, -8, 0, 6)
		else
			scale.Scale = Device.HudScale()
			c.AnchorPoint = Vector2.zero
			c.Position = UDim2.fromOffset(14, inset + 12)
		end
	end
	place()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(place)
end

local last: { [string]: number } = {}
local function changed(key: string, v: number): number?
	local was = last[key]
	last[key] = v
	return if was and was ~= v then v - was else nil
end

local function refreshCard()
	card.Night.Text = `NIGHT {RS:GetAttribute("Run_Night") or 1}`
	local lives = RS:GetAttribute("Run_Lives") or 0
	for i, h in card.Hearts do
		h.Visible = i <= lives
	end
	local fuel, max = RS:GetAttribute("Run_Fuel") or 0, RS:GetAttribute("Run_FuelMax") or 100
	local f = fuel / max
	card.SetFuel(f)
	card.FuelText.Text = if RS:GetAttribute("Run_Dark") then "NO LIGHT!" else ""
	card.FuelBar.Clip.Fill.ImageColor3 = if f < 0.25 then RED else AMBER
	local amber, scrap, bag = player:GetAttribute("Run_Amber") or 0, player:GetAttribute("Run_Scrap") or 0, player:GetAttribute("Run_Bag") or 10
	card.BagText.Text = `{amber + scrap}/{bag}`
	card.BagText.TextColor3 = if amber + scrap >= bag then RED else Color3.new(1, 1, 1)
	card.BagAmber.Text, card.BagScrap.Text = tostring(amber), tostring(scrap)
	if changed("bag", amber + scrap) then
		pop(card.BagIcon)
	end
	local food = player:GetAttribute("Food") or 100
	card.SetFood(food / 100)
	local d = changed("food", food)
	if d and d > 3 then
		pop(card.FoodIcon, 1.6)
	end
end

-- Hint chip ----------------------------------------------------------------------------------------------------

local hint: any = {}
local function buildHint()
	local c = Cartoon.Soft(gui, GLASS, { Name = "Hint", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(330, 50), Visible = false, ImageTransparency = 0.12 })
	hint.Root = c
	hint.Icon = Cartoon.Icon(c, "Amber", 50, { AnchorPoint = MID, Position = UDim2.new(0, 22, 0.5, 0), ZIndex = 3 })
	hint.Text = Cartoon.TitleText(c, "", 23, { TextXAlignment = CENTER, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -62, 1, 0), TextScaled = true })
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 23
	cap.Parent = hint.Text
	local s = Instance.new("UIScale")
	s.Parent = c
	local function place()
		local vp = workspace.CurrentCamera.ViewportSize
		if Device.IsMobile() then
			s.Scale = math.clamp(vp.Y / 610, 0.54, 1) * 0.85
			c.Position = UDim2.new(0.5, 0, 0, 58 * math.clamp(vp.Y / 340, 1, 1.5))
		else
			s.Scale = Device.HudScale()
			c.Position = UDim2.new(0.5, 0, 0, GuiService:GetGuiInset().Y + 108 * Device.HudScale())
		end
	end
	place()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
end

-- Something you built goes straight into your hands; when it stands, your gun comes back.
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
		task.spawn(require(UI.HUD).SetBarPage, "Guns")
		State.Set("RequestSlot", { Slot = b.Gun, At = os.clock() })
	end
end

local shownHint = ""
local function showHint(icon: string?, text: string, color: Color3)
	hint.Root.Visible = icon ~= nil
	if not icon then
		shownHint = ""
		return
	end
	hint.Text.Text = text
	if shownHint ~= icon .. string.sub(text, 1, 6) then
		shownHint = icon .. string.sub(text, 1, 6)
		require(Shared.Config.Icons).UIImage(hint.Icon, icon)
		hint.Text.TextColor3 = color
		pop(hint.Icon, 1.7)
	end
end

local function refreshHint()
	local raid = RS:GetAttribute("Run_Raid")
	local danger = player:GetAttribute("Run_Danger") or 0
	local amber, scrap, bag = player:GetAttribute("Run_Amber") or 0, player:GetAttribute("Run_Scrap") or 0, player:GetAttribute("Run_Bag") or 10
	local fuel, max = RS:GetAttribute("Run_Fuel") or 0, RS:GetAttribute("Run_FuelMax") or 100
	if RS:GetAttribute("Run_State") ~= "Play" or player:GetAttribute("Run_Dead") then
		showHint(nil, "", GOLD)
	elseif danger > 0.3 then
		showHint("Moon", "RUN TO THE LIGHT!", RED)
	elseif building and State.ActiveSlot > 5 then
		showHint("Crafting", if Device.IsMobile() then "PUT IT DOWN!" else "CLICK TO PUT IT DOWN!", GOLD)
	elseif raid then
		local def = Config.Raids[raid]
		local left = RS:GetAttribute("Run_RaidLeft") or 0
		showHint(def.Icon, if left > 0 then `{left} LEFT!` else "GET READY!", def.Color)
	elseif RS:GetAttribute("Run_Dark") then
		showHint("Amber", "BRING AMBER!", RED)
	elseif fuel / max < 0.25 then
		showHint("Amber", "THE LIGHT NEEDS AMBER!", AMBER)
	elseif (player:GetAttribute("Food") or 100) <= Config.Hunger.Low then
		showHint("MeatBait", "EAT SOMETHING!", Color3.fromRGB(255, 130, 90))
	elseif amber + scrap >= bag then
		showHint("Backpack", "BAG FULL! GO HOME!", GOLD)
	else
		showHint(nil, "", GOLD)
	end
end

-- Little "+3" numbers where you picked something up --------------------------------------------------------------

local function floatText(pos: Vector3, icon: string, text: string)
	local at = Instance.new("Attachment")
	at.WorldPosition = pos
	at.Parent = workspace.Terrain
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromOffset(120, 44)
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.Adornee = at
	b.Parent = gui
	local f = holder(b, { Size = UDim2.fromScale(1, 1) })
	Cartoon.Icon(f, icon, 42, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.05, 0.5) })
	Cartoon.TitleText(f, text, 30, { Position = UDim2.fromOffset(52, 4), Size = UDim2.new(1, -52, 1, -8) })
	pop(f, 0.4)
	TweenService:Create(b, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }):Play()
	task.delay(0.95, function()
		b:Destroy()
		at:Destroy()
	end)
end

-- Workbench ---------------------------------------------------------------------------------------------------------

local bench: any = nil

local function benchCost(entry: any): number?
	if entry.Id == "Light" then
		return Config.Generator[RS:GetAttribute("Run_Level") or 1].Cost
	elseif entry.Id == "Bag" then
		return if (player:GetAttribute("Run_Bag") or 10) >= Config.Bag.Max then nil else entry.Cost
	elseif entry.Id == "Gun" then
		local slot = State.Hotbar[State.ActiveSlot]
		local owned = slot and (ClientData.Get("Weapons") or {})[slot.Id]
		local tier = owned and owned.Tier or 1
		return if not owned or tier >= 5 then nil else entry.Cost * tier
	end
	return entry.Cost
end

local function closeBench()
	if bench then
		bench.Window.Frame:Destroy()
		bench = nil
		State.SetMouseFree("Bench", false)
	end
end

local function refreshBench()
	if not bench then
		return
	end
	local have = RS:GetAttribute("Run_Scrap") or 0
	bench.Have.Text = tostring(have)
	for _, t in bench.Tiles do
		local cost = benchCost(t.Entry)
		local ok = cost ~= nil and have >= cost
		t.Card.ImageColor3 = if ok then Cartoon.GREEN elseif cost then Color3.fromRGB(78, 88, 150) else Color3.fromRGB(56, 62, 100)
		t.Cost.Text = if cost then tostring(cost) else if t.Entry.Id == "Gun" then "HOLD A GUN" else "MAX"
		t.CostIcon.Visible = cost ~= nil
		t.Cost.Position = UDim2.fromOffset(if cost then 66 else 0, 118)
		t.Cost.Size = UDim2.new(1, if cost then -66 else 0, 0, 28)
		t.Cost.TextXAlignment = if cost then Enum.TextXAlignment.Left else CENTER
		t.Cost.TextSize = if cost then 24 else 16
		t.Picture.ImageTransparency = if cost then 0 else 0.4
	end
end

local function openBench()
	if bench then
		return
	end
	local w = Cartoon.Window({ Parent = top, Name = "Bench", Width = 660, Height = 430, Color = Color3.fromRGB(255, 140, 40), Title = "WORKBENCH", Icon = "Crafting", OnClose = closeBench })
	bench = { Window = w, Tiles = {} }
	State.SetMouseFree("Bench", true)
	Cartoon.Icon(w.Frame, "Scrap", 48, { AnchorPoint = MID, Position = UDim2.new(1, -170, 0, 34), ZIndex = 5 })
	bench.Have = Cartoon.TitleText(w.Frame, "0", 32, { Position = UDim2.new(1, -142, 0, 16), Size = UDim2.fromOffset(80, 36), ZIndex = 5 })
	local grid = holder(w.Body, { Position = UDim2.fromOffset(10, 12), Size = UDim2.new(1, -20, 1, -20), ZIndex = 3 })
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(142, 154)
	g.CellPadding = UDim2.fromOffset(10, 10)
	g.SortOrder = Enum.SortOrder.LayoutOrder

	g.HorizontalAlignment = Enum.HorizontalAlignment.Center
	g.Parent = grid
	for i, entry in Config.Bench do
		local b = Cartoon.Card(grid, Cartoon.GREEN, { Name = entry.Id, LayoutOrder = i, SliceScale = 0.34, ZIndex = 3 }, true) :: any
		local pic = Cartoon.Icon(b, entry.Icon or entry.Item, 82, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), ZIndex = 4 })
		local name = Cartoon.TitleText(b, entry.Name, 17, { TextXAlignment = CENTER, Position = UDim2.fromOffset(4, 90), Size = UDim2.new(1, -8, 0, 24), ZIndex = 4 })
		name.TextScaled = true
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 17
		cap.Parent = name
		if entry.Give and entry.Give > 1 then
			Cartoon.TitleText(b, `x{entry.Give}`, 20, { TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, -14, 0, 24), ZIndex = 5 })
		end
		local costIcon = Cartoon.Icon(b, "Scrap", 28, { Position = UDim2.fromOffset(34, 117), ZIndex = 4 })
		local cost = Cartoon.TitleText(b, "", 24, { ZIndex = 4 })
		Cartoon.Bouncy(b)
		b.Activated:Connect(function()
			local price = benchCost(entry)
			if price and (RS:GetAttribute("Run_Scrap") or 0) >= price then
				Net.Get("Run"):FireServer("Craft", entry.Id)
			else
				SfxController.Fx("Warning", nil, 0.6)
			end
		end)
		bench.Tiles[i] = { Entry = entry, Card = b, Cost = cost, CostIcon = costIcon, Picture = pic }
	end
	refreshBench()
	Cartoon.PopIn(w.Frame)
	SfxController.Fx("TabletOpen", nil, 0.6)
end

-- Prize card --------------------------------------------------------------------------------------------------------

local function prize(data: any)
	local h = holder(gui, { Name = "Prize", AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(460, 300) })
	Cartoon.FitToScreen(h, 460, if Device.IsMobile() then 560 else 430, 20)
	Cartoon.Burst(h, data.Color or GOLD, 460, { AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.45), ImageTransparency = 0.25 })
	local id = data.Gun
	local def = id and Weapons.List[id]
	Cartoon.TitleText(h, if def then "NEW GUN!" else "YOU WIN!", 44, { TextXAlignment = CENTER, Size = UDim2.new(1, 0, 0, 50), TextColor3 = GOLD, ZIndex = 4 })
	if def then
		local f = holder(h, { AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromOffset(230, 150), ZIndex = 3 })
		require(UI.HUD).ItemPicture(f, id)
		Cartoon.TitleText(h, string.upper(def.Name), 32, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 212), Size = UDim2.new(1, 0, 0, 40), ZIndex = 4 })
	end
	Cartoon.Icon(h, "Coin", 40, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -6, 0, 254), ZIndex = 4 })
	Cartoon.TitleText(h, `+{data.Coins}`, 28, { Position = UDim2.new(0.5, 0, 0, 257), Size = UDim2.fromOffset(160, 34), ZIndex = 4 })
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
	Cartoon.FitToScreen(box, 560, 330, 30)
	Cartoon.Soft(box, GLASS, { Size = UDim2.fromScale(1, 1), ImageTransparency = 0.15 })
	Cartoon.Icon(box, "Skull", 112, { AnchorPoint = MID, Position = UDim2.fromOffset(66, 70), ZIndex = 3 })
	Cartoon.TitleText(box, "KNOCKED OUT!", 40, { Position = UDim2.fromOffset(136, 14), Size = UDim2.new(1, -150, 0, 46), TextColor3 = RED, ZIndex = 3 })
	local line = Cartoon.TitleText(box, "BACK AT SUNRISE!", 27, { Position = UDim2.fromOffset(136, 62), Size = UDim2.new(1, -150, 0, 32), TextColor3 = GOLD, ZIndex = 3 })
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
	Cartoon.TitleText(b, if data.Won then "YOU SURVIVED!" else "GAME OVER!", 72, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 84), TextColor3 = if data.Won then GOLD else RED, ZIndex = 3 })
	Cartoon.Icon(b, if data.Won then "Trophy" else "Moon", 130, { AnchorPoint = MID, Position = UDim2.fromOffset(270, 170), ZIndex = 3 })
	local big = Cartoon.TitleText(b, "0", 110, { Position = UDim2.fromOffset(350, 104), Size = UDim2.fromOffset(190, 124), ZIndex = 3 })
	Cartoon.TitleText(b, if data.Nights == 1 then "NIGHT" else "NIGHTS", 36, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 232), Size = UDim2.new(1, 0, 0, 44), ZIndex = 3 })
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
	Cartoon.FitToScreen(h, 900, 420, 30)
	Cartoon.TitleText(h, text, 84, { TextXAlignment = CENTER, Size = UDim2.new(1, 0, 0, 100), TextColor3 = GOLD, ZIndex = 3 })
	if sub then
		Cartoon.TitleText(h, sub, 36, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 106), Size = UDim2.new(1, 0, 0, 44), ZIndex = 3 })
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

local ICON = { Amber = "Amber", Scrap = "Scrap", Meat = "MeatBait", Berries = "MeatBait", DNA = "DNA" }
local on: { [string]: (any) -> () } = {}

function on.Got(d)
	local text = if d.Kind == "Meat" or d.Kind == "Berries" then "YUM!" elseif d.Kind == "DNA" then "DNA!" else `+{d.N}`
	floatText(d.Pos, ICON[d.Kind], text)
	SfxController.Fx(if d.Kind == "Amber" then "AmberTap" elseif d.Kind == "Scrap" then "MetalClang" else "Pickup", nil, 0.6)
end
function on.Loot(d)
	local def = Consumables[d.Item]
	floatText(d.Pos, d.Item, "+1")
	NotifyUI.Toast(def and def.Name or d.Item, "Reward")
	SfxController.Fx("Reward", nil, 0.7)
end
function on.Full()
	pop(card.BagIcon, 1.6)
	SfxController.Fx("Warning", nil, 0.5)
end
function on.Bench()
	openBench()
end
function on.Built(d)
	SfxController.Fx("Craft")
	if bench then
		for _, t in bench.Tiles do
			if t.Entry.Id == d.Id then
				pop(t.Picture, 1.5)
			end
		end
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
	showOut(d)
end
function on.Dawn(d)
	floatText((player.Character and player.Character:GetPivot().Position or Vector3.zero) + Vector3.new(0, 4, 0), "Coin", `+{d.Coins}`)
	SfxController.Fx("Purchase")
end
function on.Over(d)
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
	if d.Endless then
		RunUI.Title("KEEP GOING!", "How far can you get?")
	elseif not State.Cinematic then
		RunUI.Title(`SURVIVE {d.Of} NIGHTS!`, "Bring amber to the light!")
	end
end
function on.LevelUp(d)
	sound("PowerUp")
	require(UI.PhaseUI).ShowBanner({ Icon = "Sun", Title = "MORE LIGHT!", Subtitle = "The dark moves back!", Color = GOLD })
end
function on.LightsOut()
	sound("PowerDown")
	sound("GenDown", 0.8)
	require(UI.PhaseUI).ShowBanner({ Icon = "Amber", Title = "LIGHTS OUT!", Subtitle = "Bring amber, quick!", Color = RED })
end
function on.LightsOn()
	sound("PowerUp")
end
function on.DropOff(d)
	SfxController.Fx("Purchase", Vector3.new(-5, 26, 0), 0.8)
	if d.Player == player then
		if d.Amber > 0 then
			floatText(Vector3.new(-5, 28, 0), "Amber", `+{d.Amber}`)
		end
		if d.Scrap > 0 then
			floatText(Vector3.new(0, 31, 0), "Scrap", `+{d.Scrap}`)
		end
	end
end
function on.RaidStart(d)
	sound("TrailerHit", 0.6)
	require(UI.PhaseUI).ShowBanner({ Icon = d.Icon, Title = d.Name .. "!", Subtitle = "Beat them all!", Color = d.Color })
end
function on.RaidWave(d)
	SfxController.Fx("BossRisen", nil, 0.35, 1.3)
end
function on.RaidWon(d)
	SfxController.Fx("LevelUpFanfare", nil, 0.7)
end
function on.RaidLost(d)
	NotifyUI.Toast("They won! Try again!", "Warning")
end
function on.DinoTurn(d)
	if d.Player ~= player then
		NotifyUI.Toast(`{d.Player.DisplayName} is a dino!`, "Info")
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
	gui = screenGui("PH_Run", 9)
	top = screenGui("PH_RunTop", 70)
	buildCard()
	buildHint()
	Net.Get("Run").OnClientEvent:Connect(function(kind, data)
		local fn = on[kind]
		if fn then
			fn(data or {})
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if bench and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonB) and os.clock() - bench.At > 0.4 then
			closeBench()
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		gui.Enabled = not State.Cinematic and not State.TabletOpen
		if bench then
			bench.At = bench.At or os.clock()
		end
		acc += dt
		if acc < 0.12 then
			return
		end
		acc = 0
		refreshCard()
		checkBuilt()
		refreshHint()
		refreshBench()
		-- walked away from the bench
		if bench then
			local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			bench.From = bench.From or (r and r.Position)
			if not r or (r.Position - bench.From).Magnitude > 12 or State.Downed then
				closeBench()
			end
		end
	end)
end

RunUI.OpenBench = openBench -- (tests)
RunUI.On = on

return RunUI
