-- RunHud (v175, survival place only): everything that is always on the screen during a run. It is not much:
--   top       "Day 3", and one short line when something matters
--   left      a thin food bar, and the battery while your flashlight is on
--   bottom    small tiles: what you hold, the flashlight, the sack with 2/5. Health only while you are hurt
-- The normal HUD (UI/HUD) hides its own panels in the survival place.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Clock = require(Shared.Modules.DayNightClock)
local Classes = require(Shared.Config.Classes)
local Icons = require(Shared.Config.Icons)
local Items = require(Shared.Modules.Items)
local RunItems = require(Shared.Modules.RunItems)
local RunShape = require(Shared.Modules.RunShape)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local Device = require(Controllers.Device)
local State = require(Controllers.State)
local Plain = require(UI.Plain)

local RunHud = {}

local player = Players.LocalPlayer
local RS = ReplicatedStorage
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local gui: ScreenGui

function RunHud.Sack(): { string }
	local s = player:GetAttribute("Run_Sack") or ""
	return if s == "" then {} else string.split(s, ",")
end

-- Top: the day and one line --------------------------------------------------------------------------------------

local day: any = {}
local function buildDay()
	local f = Plain.Box(gui, { Name = "Day", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 5), Size = UDim2.fromOffset(300, 62) })
	Plain.Fit(f)
	day.Root = f
	day.Text = Plain.Text(f, "Day 1", 20, { Size = UDim2.new(1, 0, 0, 24) })
	day.Boss = Plain.Text(f, "", 13, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 16), Visible = false })
	day.Line = Plain.Text(f, "", 14, { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 18) })
end

-- "THORNJAW REX": the boss that comes next
local function bossName(): string
	local b = require(Shared.Config.NightBosses).List[RS:GetAttribute("Run_BossId") or ""]
	return string.upper(if b then b.DisplayName else "The boss")
end
RunHud.BossName = bossName

-- the first steps, until the fire has grown once
local learned: { [string]: boolean } = {}
RunHud.Learned = learned

local function line(): (string, Color3)
	local W, Y, R = Plain.WHITE, Plain.YELLOW, Plain.RED
	local phase = RS:GetAttribute("DN_Phase")
	local fuel, max = RS:GetAttribute("Run_Fuel") or 0, RS:GetAttribute("Run_FuelMax") or 100
	local raid = RS:GetAttribute("Run_Raid")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local open = RS:GetAttribute("Run_Open") or 92
	if (player:GetAttribute("Run_Danger") or 0) > 0.3 then
		return "Run to the fire!", R
	elseif player:GetAttribute("Run_Carry") then
		return `Carry {player:GetAttribute("Run_Carry")} to the fire!`, Y
	elseif raid then
		-- (v180: every raid has its own job, Survival/RaidGoals)
		if RS:GetAttribute("Run_RaidState") == "Open" then
			return "The vault is open! Get the chest!", Y
		end
		local n, of = RS:GetAttribute("Run_RaidN") or 0, RS:GetAttribute("Run_RaidOf") or 1
		return `{RS:GetAttribute("Run_RaidIcon") or ""} {RS:GetAttribute("Run_RaidText") or ""}  {if of == 100 then `{n}%` else `{n}/{of}`}`, Y
	elseif (RS:GetAttribute("Run_Chewers") or 0) > 0 then
		return "Dinos are at the fire!", R
	elseif RS:GetAttribute("Run_Dark") then
		return "The fire is out! Bring wood!", R
	elseif fuel / max < 0.2 then
		return "The fire is almost out!", R
	elseif root and open < RunShape.Radius and (root.Position * Vector3.new(1, 0, 1)).Magnitude > open - 9 then
		return "Make the fire bigger to go further!", Y
	elseif (player:GetAttribute("Food") or 100) <= Config.Hunger.Low then
		return if require(Controllers.RunHands).HasRaw() then "Cook the meat at the fire!" else "You are hungry!", Y
	elseif require(Controllers.RunHands).HasRaw() and phase ~= "Night" then
		return "Cook the meat at the fire!", Y
	elseif phase == "Night" then
		local e = Config.Events[RS:GetAttribute("Run_Event") or ""] -- (v178: what is special about tonight)
		if e then
			return e.Text, e.Color
		end
		return "", W
	elseif RS:GetAttribute("Run_BossIn") == 0 then
		return `{bossName()} COMES TONIGHT!`, R
	elseif RS:GetAttribute("Run_Tonight") == "Big" then
		return "Big attack tonight!", R
	elseif Config.Events[RS:GetAttribute("Run_Tonight") or ""] then
		local e = Config.Events[RS:GetAttribute("Run_Tonight")]
		return `Tonight: {string.lower(e.Name)}`, e.Color
	elseif not learned.Power and (player:GetAttribute("UltCharge") or 0) >= 1 then
		return if Device.IsMobile() then "Your POWER is ready!" else "Your power is ready! Press C", Y
	elseif (RS:GetAttribute("Run_Level") or 1) == 1 then
		if #RunHud.Sack() > 0 or require(Controllers.RunHands).Holding then
			learned.Got = true
		end
		if learned.Fed then
			return "Fill the fire to open the map!", Y
		end
		return if learned.Got then "Put wood in the fire!" else "Chop trees!", Y
	elseif (player:GetAttribute("Run_Light") or 0) < 1 then
		return "Find a flashlight in the light tower!", Y
	elseif RS:GetAttribute("Run_Tomorrow") == "Big" then
		return "Big attack tomorrow", Y
	end
	return "", W
end

-- v180 the boss warning, always there: in how many nights the next one comes. Yellow, then red on the last two days
local function refreshBoss()
	local left = RS:GetAttribute("Run_BossIn")
	day.Boss.Visible = left ~= nil
	if not left then
		return
	end
	local text = "\u{1F480} " .. (if left == 0 then "BOSS TONIGHT!" elseif left == 1 then "Boss tomorrow night" else `Boss in {left} nights`)
	if day.Boss.Text ~= text then
		day.Boss.Text = text
		day.Boss.TextColor3 = if left <= 1 then Plain.RED elseif left == 2 then Plain.YELLOW else Plain.GREY
		Plain.Pop(day.Boss, 1.25)
	end
end

local function refreshDay()
	refreshBoss()
	local night = RS:GetAttribute("DN_Phase") == "Night"
	local time = ""
	if string.find(RS:GetAttribute("Run_Has") or "", "Clock") then -- (the sun clock)
		local info = Clock.GetPhaseInfo(Clock.GetCycleTime())
		time = `   {if night then "🌙" else "☀️"} {Clock.FormatTime(info.Remaining)}`
	end
	day.Text.Text = `{if night then "Night" else "Day"} {RS:GetAttribute("Run_Night") or 1}{time}`
	local text, color = line()
	if day.Line.Text ~= text then
		day.Line.Text = text
		day.Line.TextColor3 = color
		if text ~= "" then
			Plain.Pop(day.Line, 1.2)
		end
	end
end

-- Left: food and battery -----------------------------------------------------------------------------------------------

local bars: any = {}
local function buildBars()
	local f = Plain.Box(gui, { Name = "Bars", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.42, 0), Size = UDim2.fromOffset(120, 40) })
	Plain.Fit(f)
	local function row(y: number, emoji: string, color: Color3): (Frame, (number, Color3?) -> ())
		local r = Plain.Box(f, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(120, 16) })
		Plain.Text(r, emoji, 14, { Size = UDim2.fromOffset(18, 16) })
		local _, set = Plain.Bar(r, color, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 23, 0.5, 0), Size = UDim2.fromOffset(78, 8) })
		return r, set
	end
	bars.Food, bars.SetFood = row(0, "🍖", Plain.ORANGE)
	bars.Battery, bars.SetBattery = row(20, "🔦", Plain.YELLOW)
end

local function refreshBars()
	local food = (player:GetAttribute("Food") or 100) / 100
	bars.SetFood(food, if food < 0.3 then Plain.RED else Plain.ORANGE)
	if bars.Was and food - bars.Was > 0.03 then
		Plain.Pop(bars.Food, 1.3)
	end
	bars.Was = food
	local charge = (player:GetAttribute("Run_Battery") or 100) / 100
	bars.Battery.Visible = player:GetAttribute("Run_LightOn") == true or charge < 0.02
	bars.SetBattery(charge, if charge < 0.2 then Plain.RED else Plain.YELLOW)
end

-- Bottom: the tiles -------------------------------------------------------------------------------------------------------

local TILE = 42
local tiles: any = { List = {}, Sig = "" }

-- the slots with something in them, in order: this is also what the number keys pick (CombatController)
function RunHud.Slots(): { number }
	local out = {}
	for i = 1, Items.LastSlot do
		local item = State.Hotbar[i]
		if item and not (item.Count and item.Count <= 0) then
			table.insert(out, i)
		end
	end
	return out
end

local function picture(parent: GuiObject, id: string)
	local pic = require(UI.HUD).ItemPicture(parent, id)
	if pic then
		pic.AnchorPoint = Vector2.new(0.5, 0.5)
		pic.Position = UDim2.fromScale(0.5, 0.5)
		pic.Size = UDim2.new(1, -4, 1, -4)
	end
end

local function tile(order: number, key: string?, tap: () -> ()): any
	local b = Plain.Button(tiles.Row, 8, Plain.DARK, { LayoutOrder = order, Size = UDim2.fromOffset(TILE, TILE), BackgroundTransparency = 0.5, AutoButtonColor = false })
	local edge = Plain.Line(b, Plain.WHITE, 2)
	edge.Transparency = 1
	local art = Plain.Box(b, { Size = UDim2.fromScale(1, 1) })
	if key and not Device.IsMobile() then
		Plain.Text(b, key, 10, { Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(if #key > 1 then 26 else 12, 11), TextXAlignment = LEFT, TextColor3 = Plain.GREY, ZIndex = 5 })
	end
	local count = Plain.Text(b, "", 11, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -1), Size = UDim2.fromOffset(38, 12), TextXAlignment = RIGHT, ZIndex = 5 })
	b.Activated:Connect(tap)
	return { Button = b, Edge = edge, Art = art, Count = count }
end

local tray: any = { Until = 0, Key = "" }

local function buildTiles()
	local f = Plain.Box(gui, { Name = "Hotbar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(TILE * 6, TILE), AutomaticSize = Enum.AutomaticSize.X })
	Plain.Fit(f)
	tiles.Root = f
	tiles.Row = f
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, 5)
	row.Parent = f
	-- v179 the power of your class: its picture, filled up from below while it charges (phones have a POWER button)
	tiles.Power = tile(45, "C", function()
		require(Controllers.Actions).Call("PH_Ultimate", Enum.UserInputState.Begin)
	end)
	tiles.Power.Button.Visible = false
	tiles.Light = tile(50, "Z", function()
		require(Controllers.RunHands).ToggleLight()
	end)
	-- v180 the serum of the Dino Lab: only there when you have one. Tap it: you are a dino
	tiles.Serum = tile(47, "J", function()
		require(Controllers.RunHands).DrinkSerum()
	end)
	RunItems.Picture(tiles.Serum.Art, "Serum", TILE - 4, { Position = UDim2.fromOffset(2, 2) })
	tiles.Serum.Button.Visible = false
	-- v177 shift lock (phones have a LOCK button of their own)
	tiles.Lock = tile(55, "Ctrl", function()
		require(Controllers.CameraController).ToggleLock()
	end)
	Plain.Text(tiles.Lock.Art, "🔒", 17, { Position = UDim2.fromOffset(0, 4), Size = UDim2.fromScale(1, 1) })
	tiles.Lock.Button.Visible = not Device.IsMobile()
	tiles.Sack = tile(60, "X", function()
		tray.Until = if os.clock() < tray.Until then 0 else os.clock() + 6
	end)
	-- over the tiles: health while you are hurt, what is in the sack, the name of what you took in your hand
	local up = Plain.Box(gui, { Name = "Above", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(300, 80) })
	Plain.Fit(up)
	tiles.Up = up
	local column = Instance.new("UIListLayout")
	column.HorizontalAlignment = Enum.HorizontalAlignment.Center
	column.VerticalAlignment = Enum.VerticalAlignment.Bottom
	column.SortOrder = Enum.SortOrder.LayoutOrder
	column.Padding = UDim.new(0, 5)
	column.Parent = up
	tiles.Name = Plain.Text(up, "", 14, { LayoutOrder = 1, Size = UDim2.fromOffset(200, 16), Visible = false })
	tray.Root = Plain.Box(up, { LayoutOrder = 2, Size = UDim2.fromOffset(300, 32), Visible = false })
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = tray.Root
	local hp, setHp = Plain.Bar(up, Plain.GREEN, { LayoutOrder = 3, Size = UDim2.fromOffset(150, 8), Visible = false })
	tiles.Health, tiles.SetHealth = hp, setHp
end

local function refreshTray()
	local list = RunHud.Sack()
	local key = table.concat(list, ",")
	if key ~= tray.Key then
		tray.Key = key
		tray.Until = math.max(tray.Until, os.clock() + 2.5) -- (something went in or out: show it for a moment)
		for _, c in tray.Root:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local by: { [string]: any } = {}
		local order = {}
		for _, kind in list do
			if by[kind] then
				by[kind].N += 1
			else
				by[kind] = { Kind = kind, N = 1 }
				table.insert(order, by[kind])
			end
		end
		for i, e in order do
			local b = Plain.Button(tray.Root, 7, Plain.DARK, { LayoutOrder = i, Size = UDim2.fromOffset(32, 32), BackgroundTransparency = 0.5 })
			RunItems.Picture(b, e.Kind, 32, { ZIndex = 2 })
			if e.N > 1 then
				Plain.Text(b, tostring(e.N), 11, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, 0), Size = UDim2.fromOffset(20, 12), TextXAlignment = RIGHT, ZIndex = 4 })
			end
			b.Activated:Connect(function()
				tray.Until = os.clock() + 6
				local hands = require(Controllers.RunHands)
				if Config.Items[e.Kind].Food then
					hands.EatFromSack()
				else
					hands.Drop(e.Kind)
				end
			end)
		end
	end
	tray.Root.Visible = #list > 0 and os.clock() < tray.Until
	local size = player:GetAttribute("Run_Bag") or 5
	tiles.Sack.Count.Text = `{#list}/{size}`
	tiles.Sack.Count.TextColor3 = if #list >= size then Plain.RED else Plain.WHITE
	if tiles.Sack.Size ~= size then
		tiles.Sack.Size = size
		tiles.Sack.Art:ClearAllChildren()
		require(UI.Cartoon).Icon(tiles.Sack.Art, "Backpack", 34, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45) })
	end
end

local function refreshPower()
	local t = tiles.Power
	local id, classId = player:GetAttribute("UltId"), player:GetAttribute("ActiveClass")
	t.Button.Visible = id ~= nil and classId ~= nil and not Device.IsMobile()
	if not id or not classId then
		return
	end
	if t.Id ~= classId then
		t.Id = classId
		t.Art:ClearAllChildren()
		local pic = Instance.new("ImageLabel")
		pic.BackgroundTransparency = 1
		pic.Position, pic.Size = UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6)
		pic.Parent = t.Art
		Icons.ClassImage(pic, classId)
		t.Cover = Plain.Box(t.Art, { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, ZIndex = 3 })
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 8)
		round.Parent = t.Cover
	end
	local charge = math.clamp(player:GetAttribute("UltCharge") or 0, 0, 1)
	t.Cover.Size = UDim2.fromScale(1, 1 - charge)
	local full = charge >= 1
	t.Button.BackgroundColor3 = if full then Color3.fromRGB(170, 130, 30) else Plain.DARK
	t.Edge.Color = Plain.YELLOW
	t.Edge.Transparency = if full then 0.5 + math.sin(os.clock() * 5) * 0.5 else 1
	if full and not t.Full then
		Plain.Pop(t.Button, 1.25)
	elseif t.Full and not full then -- (used: say its name once, like the name of a tool)
		learned.Power = true
		local info = Classes.NodeIndex[classId .. "." .. id]
		tiles.Name.Text = info and info.Node.Name or ""
		tiles.Name.Visible = true
		tiles.NamedAt = os.clock()
	end
	t.Full = full
end

local named = 0
local function refreshTiles()
	named = math.max(named, tiles.NamedAt or 0)
	local slots = RunHud.Slots()
	local sig = ""
	for _, i in slots do
		sig ..= i .. State.Hotbar[i].Id .. ","
	end
	if sig ~= tiles.Sig then
		tiles.Sig = sig
		for _, t in tiles.List do
			t.Button:Destroy()
		end
		table.clear(tiles.List)
		for n, i in slots do
			local t = tile(n, if n <= 10 then tostring(n % 10) else nil, function()
				State.Set("RequestSlot", { Slot = i, At = os.clock() })
			end)
			t.Slot = i
			picture(t.Art, State.Hotbar[i].Id)
			tiles.List[n] = t
		end
	end
	for _, t in tiles.List do
		local item = State.Hotbar[t.Slot]
		local active = State.ActiveSlot == t.Slot
		t.Edge.Transparency = if active then 0 else 1
		t.Button.BackgroundTransparency = if active then 0.25 else 0.5
		local text = if item and item.Count then tostring(item.Count) else ""
		local info = State.WeaponInfo
		if active and info and info.Ammo and not info.Melee and item and not item.Count then
			text = tostring(info.Ammo)
		end
		t.Count.Text = text
		if active and tiles.Active ~= item.Id then
			tiles.Active = item.Id
			local def = Items.Get(item.Id)
			tiles.Name.Text = def and def.Def.Name or ""
			tiles.Name.Visible = true
			named = os.clock()
		end
	end
	if tiles.Name.Visible and os.clock() - named > 1.6 then
		tiles.Name.Visible = false
	end
	-- the flashlight
	local tier = player:GetAttribute("Run_Light") or 0
	tiles.Light.Button.Visible = tier > 0
	if tiles.Light.Tier ~= tier then
		tiles.Light.Tier = tier
		tiles.Light.Art:ClearAllChildren()
		if tier > 0 then
			picture(tiles.Light.Art, Config.Lights[tier].Id)
		end
	end
	local serum = player:GetAttribute("Run_Serum") or 0
	if tiles.Serum.Button.Visible ~= (serum > 0) then
		tiles.Serum.Button.Visible = serum > 0
		Plain.Pop(tiles.Serum.Button, 1.4)
	end
	tiles.Serum.Count.Text = if serum > 1 then `x{serum}` else ""
	tiles.Lock.Button.BackgroundColor3 = if require(Controllers.CameraController).ShiftLock then Color3.fromRGB(170, 130, 30) else Plain.DARK
	local on = player:GetAttribute("Run_LightOn") == true
	tiles.Light.Button.BackgroundColor3 = if on then Color3.fromRGB(170, 130, 30) else Plain.DARK
	local spare = player:GetAttribute("Run_Spare") or 0
	tiles.Light.Count.Text = if spare > 0 then `+{spare}` else ""
	-- health
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local hp = if hum and hum.MaxHealth > 0 then hum.Health / hum.MaxHealth else 1
	tiles.Health.Visible = hp < 0.985
	tiles.SetHealth(hp, if hp < 0.35 then Plain.RED elseif hp < 0.65 then Plain.YELLOW else Plain.GREEN)
	tiles.Up.Position = UDim2.new(0.5, 0, 1, -8 - (TILE + 7) * Plain.Scale())
end

function RunHud.Init()
	gui = Plain.Gui("PH_RunHud", 9)
	if Device.IsMobile() then
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end
	buildDay()
	buildBars()
	buildTiles()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		gui.Enabled = not State.Cinematic and not State.TabletOpen and RS:GetAttribute("Run_State") == "Play"
		acc += dt
		if acc < 0.1 or not gui.Enabled then
			return
		end
		acc = 0
		local up = not player:GetAttribute("Run_Dead") and not State.DinoMode
		tiles.Root.Visible, tiles.Up.Visible = up and not State.Downed, up and not State.Downed
		bars.Food.Parent.Visible = up
		refreshDay()
		refreshBars()
		refreshPower()
		refreshTiles()
		refreshTray()
	end)
end

return RunHud