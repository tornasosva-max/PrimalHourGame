-- RebirthApp (v139): the REBIRTH tablet app (Config.Rebirth, server: RebirthService).
--  * Top: your rebirths, tokens, how far to Explorer Level 40, and the big REBIRTH button. It opens the
--    confirm screen: what you KEEP, LOSE and GET as pictures, then hold 3 seconds.
--  * Below: the Rebirth shop. 13 items you can only get by rebirthing, bought with Rebirth Tokens.
--    They grow stronger as you level up (Config.Rebirth.PowerAt / Pick / Rod / Armor).
-- v161: rebuilt with pictures first (PicKit tiles + panel).
-- v140: opens only at the TIME MACHINE stand upstairs in the Command HQ (Build/Stands themes.Rebirth),
-- not from the tablet.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Rebirth = require(Shared.Config.Rebirth)
local Weapons = require(Shared.Config.Weapons)
local Mining = require(Shared.Config.Mining)
local Fishing = require(Shared.Config.Fishing)
local Loot = require(Shared.Config.Loot)
local ArmorModels = require(Shared.Modules.ArmorModels)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local PicKit = require(UI.PicKit)
local ShopRow = require(UI.ShopRow)
local Theme = UIKit.Theme

local player = Players.LocalPlayer
local CYAN = Rebirth.Color
local GOLD = Rebirth.Gold
local DARK = Rebirth.Dark
local INK = Color3.fromRGB(20, 22, 34)
local GREEN = Color3.fromRGB(120, 230, 140)
local RED = Color3.fromRGB(255, 120, 110)

local RebirthApp = {}

local root: Frame? = nil
local status: Frame
local list: any
local panel: any
local selected: string? = nil
local confirm: Frame? = nil
local holdConn: RBXScriptConnection? = nil

-- what each item does, in a few words
local BLURB = {
	RiftPick = "LUCKIER MINING",
	RiftRod = "LUCKIER FISHING",
	ChronoVest = "LIGHT ARMOUR",
	ParadoxPistol = "HITS WEAK SPOTS",
	EchoBlade = "EVERY SLASH HITS TWICE",
	ChronoPlate = "TOUGH GOLD ARMOUR",
	TimewarpScatter = "BLASTS DINOS BACK",
	EternityPick = "THE LUCKIEST PICKAXE",
	EternityRod = "FASTEST ROD",
	EpochRifle = "SUPER FAST RIFLE",
	DawnbreakerHammer = "HUGE SMASHES",
	InfinityArmour = "BEST ARMOUR EVER",
	FractureCannon = "BLASTS THEM ALL",
}

local function sfx(name: string, pitch: number?)
	pcall(function()
		require(Controllers.SfxController).Fx(name, nil, 1, pitch)
	end)
end

local function level(): number
	return player:GetAttribute("ExplorerLevel") or 1
end

local function count(): number
	return player:GetAttribute("RebirthCount") or 0
end

local function tokens(): number
	return player:GetAttribute("RebirthTokens") or 0
end

local function owns(id: string): boolean
	local r = ClientData.Get("Rebirth")
	return type(r) == "table" and type(r.Items) == "table" and r.Items[id] == true
end

local function pct(x: number): string
	return `{math.floor(x * 100 + 0.5)}%`
end

local function isEquipped(item): boolean
	local id = item.Id
	if item.Kind == "Weapon" then
		return table.find(ClientData.Get("Hotbar") or {}, id) ~= nil
	elseif item.Kind == "Pickaxe" then
		return (ClientData.Get("Mining") or {}).Pickaxe == id
	elseif item.Kind == "Rod" then
		return (ClientData.Get("Fishing") or {}).Rod == id
	end
	return (ClientData.Get("Armor") or {}).Equipped == id
end

local function nameOf(item): string
	local id = item.Id
	local def = if item.Kind == "Weapon" then Weapons.List[id] elseif item.Kind == "Pickaxe" then Mining.Pickaxes[id] elseif item.Kind == "Rod" then Fishing.Rods[id] else Loot.Armor[id]
	return string.upper(def.Name)
end

-- (a function: PicKit builds the 3D model only when it needs a new one)
local function modelOf(item): () -> Model?
	return function()
		if item.Kind ~= "Armor" then
			return ShopKit.ItemModel(item.Id)
		end
		local ok, model = pcall(ArmorModels.Build, item.Id)
		return if ok then model else nil
	end
end

local function showing(): boolean
	return root ~= nil and root.Visible and require(UI.Tablet).IsOpen()
end

local function corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = if r then UDim.new(0, r) else UDim.new(0.5, 0)
	c.Parent = parent
	return c
end

-- The rewind (plays after a rebirth, over the whole screen) ----------------------------------------------
-- A handful of frames and tweens, 4 seconds, then gone (cheap on phones). It covers the wake-up at the
-- Outpost (the server respawns you 1.6 s after the rebirth).
local function playRewind(n: number)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_Rewind"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 60
	gui.Parent = player:WaitForChild("PlayerGui")

	local veil = Instance.new("Frame")
	veil.BackgroundColor3 = DARK
	veil.BackgroundTransparency = 1
	veil.BorderSizePixel = 0
	veil.Size = UDim2.fromScale(1, 1)
	veil.Parent = gui
	TweenService:Create(veil, TweenInfo.new(0.45), { BackgroundTransparency = 0.1 }):Play()

	local vp = workspace.CurrentCamera.ViewportSize
	local size = math.floor(math.clamp(math.min(vp.X, vp.Y) * 0.42, 150, 340))
	local clock = Instance.new("Frame")
	clock.AnchorPoint = Vector2.new(0.5, 0.5)
	clock.Position = UDim2.fromScale(0.5, 0.44)
	clock.Size = UDim2.fromOffset(size, size)
	clock.BackgroundColor3 = Color3.fromRGB(236, 248, 255)
	clock.Parent = gui
	corner(clock)
	local rim = Instance.new("UIStroke")
	rim.Color = GOLD
	rim.Thickness = math.max(4, math.floor(size * 0.05))
	rim.Parent = clock
	local pop = Instance.new("UIScale")
	pop.Scale = 0.2
	pop.Parent = clock
	TweenService:Create(pop, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	for i = 1, 12 do
		local a = math.rad(i * 30)
		local r = size * 0.4
		local tick = Instance.new("Frame")
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Position = UDim2.new(0.5, math.sin(a) * r, 0.5, -math.cos(a) * r)
		tick.Size = UDim2.fromOffset(math.max(3, math.floor(size * 0.03)), math.floor(size * (if i % 3 == 0 then 0.1 else 0.05)))
		tick.Rotation = i * 30
		tick.BackgroundColor3 = INK
		tick.BorderSizePixel = 0
		tick.Parent = clock
	end
	local function hand(len: number, width: number, color: Color3): Frame
		local pivot = Instance.new("Frame")
		pivot.AnchorPoint = Vector2.new(0.5, 0.5)
		pivot.Position = UDim2.fromScale(0.5, 0.5)
		pivot.Size = UDim2.fromOffset(len * 2, len * 2)
		pivot.BackgroundTransparency = 1
		pivot.Parent = clock
		local h = Instance.new("Frame")
		h.AnchorPoint = Vector2.new(0.5, 1)
		h.Position = UDim2.fromScale(0.5, 0.5)
		h.Size = UDim2.fromOffset(math.max(3, math.floor(width)), math.floor(len))
		h.BackgroundColor3 = color
		h.BorderSizePixel = 0
		h.Parent = pivot
		corner(h, 3)
		return pivot
	end
	local hourHand = hand(size * 0.24, size * 0.05, INK)
	local minuteHand = hand(size * 0.37, size * 0.032, Color3.fromRGB(20, 170, 210))
	local pin = Instance.new("Frame")
	pin.AnchorPoint = Vector2.new(0.5, 0.5)
	pin.Position = UDim2.fromScale(0.5, 0.5)
	pin.Size = UDim2.fromOffset(math.floor(size * 0.09), math.floor(size * 0.09))
	pin.BackgroundColor3 = GOLD
	pin.Parent = clock
	corner(pin)
	-- the hands spin backwards: time runs back to your first day
	TweenService:Create(minuteHand, TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Rotation = -1440 }):Play()
	TweenService:Create(hourHand, TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Rotation = -120 }):Play()
	for i = 1, 3 do
		task.delay(0.2 * i, function()
			if not gui.Parent then
				return
			end
			local ring = Instance.new("Frame")
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = clock.Position
			ring.Size = UDim2.fromOffset(size, size)
			ring.BackgroundTransparency = 1
			ring.Parent = gui
			corner(ring)
			local st = Instance.new("UIStroke")
			st.Color = CYAN
			st.Thickness = 4
			st.Parent = ring
			TweenService:Create(ring, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(size * 3, size * 3) }):Play()
			TweenService:Create(st, TweenInfo.new(1.4), { Transparency = 1 }):Play()
			task.delay(1.5, function()
				ring:Destroy()
			end)
		end)
	end
	local title = UIKit.Label({
		Text = "REWINDING TIME...",
		FontFace = Theme.Display,
		TextSize = 34,
		TextColor3 = CYAN,
		TextStrokeColor3 = INK,
		TextStrokeTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.44, math.floor(size / 2) + 26),
		Size = UDim2.new(0.9, 0, 0, 40),
		Parent = gui,
	})
	local sub = UIKit.Label({
		Text = "",
		TextSize = 16,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = INK,
		TextStrokeTransparency = 0.2,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.44, math.floor(size / 2) + 70),
		Size = UDim2.new(0.8, 0, 0, 44),
		Parent = gui,
	})
	sfx("LevelUp", 0.55)

	task.delay(1.7, function()
		if not gui.Parent then
			return
		end
		local flash = Instance.new("Frame")
		flash.BackgroundColor3 = Color3.fromRGB(235, 252, 255)
		flash.BackgroundTransparency = 1
		flash.BorderSizePixel = 0
		flash.Size = UDim2.fromScale(1, 1)
		flash.ZIndex = 5
		flash.Parent = gui
		local t = TweenService:Create(flash, TweenInfo.new(0.2), { BackgroundTransparency = 0 })
		t:Play()
		t.Completed:Wait()
		title.Text = `REBIRTH {n}!`
		title.TextColor3 = GOLD
		sub.Text = `You get +{pct(Rebirth.Bonus(n))} XP and coins forever! Go to the TIME MACHINE!`
		sfx("LevelUpFanfare")
		TweenService:Create(flash, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
	end)
	task.delay(4.2, function()
		if not gui.Parent then
			return
		end
		local fade = TweenInfo.new(0.6)
		TweenService:Create(veil, fade, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(pop, fade, { Scale = 0 }):Play()
		TweenService:Create(title, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(sub, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.delay(0.7, function()
			gui:Destroy()
		end)
	end)
end
RebirthApp.PlayRewind = playRewind

-- The confirm screen -------------------------------------------------------------------------------------

local function closeConfirm()
	if holdConn then
		holdConn:Disconnect()
		holdConn = nil
	end
	if confirm then
		confirm:Destroy()
		confirm = nil
	end
end

-- lines = { { icon, text } }: a picture and a few words each
local function column(parent: Frame, x: number, header: string, color: Color3, icon: string, lines: { any })
	Cartoon.Card(parent, color:Lerp(Color3.fromRGB(30, 36, 64), 0.66), {
		Name = "ColumnCard",
		Position = UDim2.new(x / 3, 6, 0, 80),
		Size = UDim2.new(1 / 3, -12, 1, -162),
		SliceScale = 0.3,
		ZIndex = 21,
		Studs = "Top",
	})
	Cartoon.Icon(parent, icon, 36, { Position = UDim2.new(x / 3, 18, 0, 90), ZIndex = 23 })
	Cartoon.TitleText(parent, header, 26, { TextColor3 = color, Position = UDim2.new(x / 3, 60, 0, 92), Size = UDim2.new(1 / 3, -74, 0, 32), ZIndex = 23 })
	for i, line in lines do
		local y = 134 + (i - 1) * 46
		PicKit.Pic(parent, line[1], 38, { Position = UDim2.new(x / 3, 18, 0, y), ZIndex = 23 })
		local l = Cartoon.Text(parent, line[2], 16, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center, Position = UDim2.new(x / 3, 64, 0, y - 2), Size = UDim2.new(1 / 3, -80, 0, 42), ZIndex = 23 })
		l.TextXAlignment = Enum.TextXAlignment.Left
	end
end

local function openConfirm()
	if not root then
		return
	end
	closeConfirm()
	local n = count() + 1
	local f = Instance.new("Frame")
	f.Name = "Confirm"
	f.BackgroundColor3 = DARK
	f.BackgroundTransparency = 0.03
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = 20
	f.Active = true
	f.Parent = root
	confirm = f
	Cartoon.TitleText(f, `REBIRTH {n}?`, 32, { TextColor3 = CYAN, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 36), ZIndex = 21 })
	Cartoon.Text(f, "Start again at LEVEL 1, but stronger!", 17, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 47), Size = UDim2.new(1, 0, 0, 22), ZIndex = 21 })
	-- (the full rules are in Config.Rebirth.Keep / Lose / Gain)
	column(f, 0, "YOU KEEP", GREEN, "Check", {
		{ "Store", "Robux stuff, even coins you didn't spend" },
		{ "RebirthTokens", "Tokens and rebirth gear" },
		{ "DinoHead", "Dinos and pets (at level 1)" },
		{ "Skills", "Classes (at rank 1)" },
		{ "Sparkle", "Looks, lucky guns and blueprints" },
		{ "Journal", "Journal, fish book, daily gifts" },
	})
	column(f, 1, "YOU LOSE", RED, "Close", {
		{ "XP", "Your level: back to 1" },
		{ "Credits", "Coins, amber and shards you earned" },
		{ "Weapons", "Shop guns and armour" },
		{ "Pickaxe", "Pickaxes and fishing rods" },
		{ "Backpacks", "Cars, bags, gadgets and materials" },
		{ "Map", "Your map: explore it again!" },
	})
	column(f, 2, "YOU GET", GOLD, "Gift", {
		{ "RebirthTokens", `+{Rebirth.TokensFor(n)} REBIRTH TOKENS for the shop` },
		{ "Credits", `+{pct(Rebirth.Bonus(n))} coins, FOREVER` },
		{ "XP", `+{pct(Rebirth.Bonus(n))} XP, FOREVER` },
		{ "Crown", "A star next to your name" },
	})

	local cancel = Cartoon.GlossButton({
		Parent = f,
		Name = "Cancel",
		Text = "NO, GO BACK",
		Color = Color3.fromRGB(120, 128, 150),
		Position = UDim2.new(0, 16, 1, -72),
		Size = UDim2.new(0, 170, 0, 58),
		TextSize = 20,
		ZIndex = 21,
	})
	cancel.Activated:Connect(closeConfirm)

	-- (a plain button so the hold can be tracked; dressed as a chunky glossy pill)
	local hold = Instance.new("TextButton")
	hold.Text = ""
	hold.AutoButtonColor = false
	hold.BackgroundColor3 = Color3.fromRGB(30, 100, 140)
	hold.ClipsDescendants = true
	hold.Position = UDim2.new(0, 200, 1, -72)
	hold.Size = UDim2.new(1, -216, 0, 58)
	hold.ZIndex = 21
	hold.Parent = f
	corner(hold, 18)
	local holdStroke = Instance.new("UIStroke")
	holdStroke.Color = UIKit.INK
	holdStroke.Thickness = 3
	holdStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	holdStroke.Parent = hold
	local holdGrad = Instance.new("UIGradient")
	holdGrad.Rotation = 90
	holdGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 185, 200))
	holdGrad.Parent = hold
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = CYAN
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.ZIndex = 22
	fill.Parent = hold
	corner(fill, 18)
	local fillGrad = Instance.new("UIGradient")
	fillGrad.Rotation = 90
	fillGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(180, 200, 215))
	fillGrad.Parent = fill
	local label = UIKit.Label({ Text = "HOLD TO REBIRTH", FontFace = Theme.Title, TextSize = 26, TextColor3 = Color3.new(1, 1, 1), TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 23, Parent = hold })

	local holding, done, progress = false, false, 0
	local holdInput: InputObject? = nil
	local function isPress(input: InputObject): boolean
		local t = input.UserInputType
		return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonA
	end
	hold.InputBegan:Connect(function(input)
		if isPress(input) then
			holding = true
			holdInput = input
		end
	end)
	hold.InputEnded:Connect(function(input)
		if isPress(input) then
			holding = false
		end
	end)
	local function finish()
		local res = ShopKit.Invoke("Rebirth", "Rebirth")
		if res.Ok then
			closeConfirm()
			require(UI.Tablet).Close()
			playRewind(n)
		else
			done, progress, holding = false, 0, false
		end
	end
	local shown = ""
	holdConn = RunService.Heartbeat:Connect(function(dt)
		if done then
			return
		end
		-- let go anywhere (even off the button) = not holding any more
		local st = holdInput and holdInput.UserInputState
		if holding and (st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel) then
			holding = false
		end
		progress = if holding then math.min(Rebirth.HoldSeconds, progress + dt) else math.max(0, progress - dt * 2)
		fill.Size = UDim2.fromScale(progress / Rebirth.HoldSeconds, 1)
		local text = if holding then `KEEP HOLDING... {math.max(1, math.ceil(Rebirth.HoldSeconds - progress))}` else "HOLD TO REBIRTH"
		if text ~= shown then
			shown = text
			label.Text = text
		end
		if progress >= Rebirth.HoldSeconds then
			done = true
			label.Text = "REWINDING..."
			task.spawn(finish)
		end
	end)
end

-- Top: you and the big button ------------------------------------------------------------------------------

local function renderStatus()
	if not status then
		return
	end
	status:ClearAllChildren()
	local lv, n, t = level(), count(), tokens()
	local title = Rebirth.Title(n)
	local ready = lv >= Rebirth.MinLevel
	ShopRow.Card(status, {
		Id = "Status", Height = 118, Color = Color3.fromRGB(44, 78, 132), Glow = if title then title.Color else CYAN, Pic = "RebirthTokens", Count = if n > 0 then "x" .. n else nil,
		Name = if n > 0 and title then `REBIRTH {n}: {title.Name} STAR!` else "START OVER, BUT STRONGER!",
		Line = if ready then `Ready! Get +{pct(Rebirth.Bonus(n + 1))} coins and XP forever.` else `Level {Rebirth.MinLevel}: +{pct(Rebirth.Bonus(n + 1))} coins and XP forever!`,
		Bar = { lv, Rebirth.MinLevel, if ready then PicKit.GO else GOLD },
		Facts = if n > 0 then { { "RebirthTokens", `{t} TOKEN{if t == 1 then "" else "S"}` }, { "Credits", `+{pct(Rebirth.Bonus(n))}`, GREEN } } else { { "RebirthTokens", `{t} TOKEN{if t == 1 then "" else "S"}` } },
		Button = if ready then { Text = "REBIRTH!", Icon = "Rocket", Color = PicKit.GO, Shine = true, OnTap = openConfirm } else { Text = `LEVEL {Rebirth.MinLevel}`, Icon = "Lock", Color = PicKit.OFF },
	})
end

-- The shop ------------------------------------------------------------------------------------------------

local renderShop: () -> ()

local function show(item)
	selected = item.Id -- (stay on it after buying: never slide on to the next thing to buy)
	local name = nameOf(item)
	local mine = owns(item.Id)
	local need, ok
	local button
	if mine and isEquipped(item) then
		button = { Text = if item.Kind == "Weapon" then "ON YOUR BAR!" else "USING IT!", Icon = "Check", Color = PicKit.GO }
	elseif mine then
		button = { Text = "USE IT", Icon = "Check", Color = PicKit.MINE, OnTap = function()
			if ShopKit.Invoke("Rebirth", "Equip", item.Id).Ok then
				sfx("Equip")
			end
		end }
	else
		need, ok = PicKit.Cost({ RebirthTokens = item.Tokens })
		button = if ok then { Text = "GET IT!", Pic = "RebirthTokens", Color = PicKit.GO, Shine = true, OnTap = function()
			if ShopKit.Invoke("Rebirth", "Buy", item.Id).Ok then
				sfx("Purchase")
				PicKit.Yay({ Title = name .. "!", Sub = "Only rebirth heroes have this!", Model = modelOf(item), Pic = PicKit.PicOf(item.Id), Color = CYAN })
			end
		end } else { Text = "REBIRTH FOR TOKENS", Icon = "Lock", Color = PicKit.OFF }
	end
	panel:Show({
		Key = item.Id, Name = name, Color = CYAN, Tag = if mine then "YOURS" else nil, TagColor = Cartoon.GREEN,
		Model = modelOf(item), Pic = PicKit.PicOf(item.Id),
		Facts = { { "Sparkle", BLURB[item.Id] or "REBIRTH GEAR" } },
		Need = need, NeedTitle = "IT COSTS",
		Note = if level() < Rebirth.FullPowerLevel then `Grows with you! Full power at level {Rebirth.FullPowerLevel}.` else nil,
		Button = button,
	})
end

function renderShop()
	if not list then
		return
	end
	local have = tokens()
	local groups: { [string]: { any } } = { Yours = {}, Ready = {}, Save = {} }
	for _, item in Rebirth.Items do
		table.insert(groups[if owns(item.Id) then "Yours" elseif have >= item.Tokens then "Ready" else "Save"], item)
	end
	local first = groups.Ready[1] or groups.Yours[1] or groups.Save[1]
	local picked = first
	list:Begin()
	for _, g in { { "Ready", "GET IT NOW!", PicKit.GO, "Check" }, { "Yours", "YOURS", PicKit.MINE, "Backpacks" }, { "Save", "REBIRTH PRIZES", CYAN, "Gift" } } do
		list:Section(g[1], g[2], g[3], g[4])
		for _, item in groups[g[1]] do
			if item.Id == selected then
				picked = item
			end
			list:Tile({
				Id = item.Id, Name = nameOf(item), Color = CYAN, Zoom = 0.66, Model = modelOf(item), Pic = PicKit.PicOf(item.Id),
				Look = if g[1] == "Ready" then "Ready" elseif g[1] == "Yours" then (if isEquipped(item) then "On" else "Mine") else "Plain",
				Price = if g[1] == "Yours" then nil else { "RebirthTokens", tostring(item.Tokens), have >= item.Tokens },
				OnTap = function()
					selected = item.Id
					list:Select(item.Id)
					show(item)
				end,
			})
		end
	end
	list:End()
	if picked then
		list:Select(picked.Id)
		show(picked)
	end
end

-- App ------------------------------------------------------------------------------------------------------

function RebirthApp.Build(container: Frame)
	root = container
	status = Instance.new("Frame")
	status.Name = "Status"
	status.BackgroundTransparency = 1
	status.Position = UDim2.fromOffset(12, 10)
	status.Size = UDim2.new(1, -8, 0, 118)
	status.Parent = container
	list = PicKit.List(container, { Position = UDim2.fromOffset(8, 136), Size = UDim2.new(1, -316, 1, -142), Cell = Vector2.new(144, 142) })
	panel = PicKit.Panel(container, { Position = UDim2.new(1, -298, 0, 142), Width = 288, Height = 366 })
	renderStatus()
	renderShop()
	ClientData.Changed:Connect(function(key)
		if key == "Rebirth" or key == "Hotbar" or key == "Mining" or key == "Fishing" or key == "Armor" or key == "Weapons" then
			if showing() then
				renderShop()
			end
		end
	end)
end

local function onAttribute()
	pcall(function()
		require(UI.Tablet).RefreshApps()
	end)
	if root and showing() then
		renderStatus()
		renderShop()
	end
end
player:GetAttributeChangedSignal("ExplorerLevel"):Connect(onAttribute)
player:GetAttributeChangedSignal("RebirthCount"):Connect(onAttribute)
player:GetAttributeChangedSignal("RebirthTokens"):Connect(onAttribute)

return {
	Id = "Rebirth",
	Title = "Rebirth",
	Order = 8.8,
	Build = RebirthApp.Build,
	OnOpen = function()
		renderStatus()
		renderShop()
	end,
	OnClose = function()
		closeConfirm()
	end,
	Visible = function(): boolean
		return level() >= Rebirth.ShowLevel or count() >= 1
	end,
}
