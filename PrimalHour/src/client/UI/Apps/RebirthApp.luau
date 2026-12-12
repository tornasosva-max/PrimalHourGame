-- RebirthApp (v139): the REBIRTH tablet app (Config.Rebirth, server: RebirthService).
--  * Left: your rebirths, tokens, bonus and title, and the big REBIRTH button (Explorer Level 40).
--    It opens the confirm screen: exactly what you KEEP, LOSE and GET, then hold 3 seconds.
--  * Right: the Rebirth shop. 13 items you can only get by rebirthing, bought with Rebirth Tokens.
--    They grow stronger as you level up (Config.Rebirth.PowerAt / Pick / Rod / Armor).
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
local Theme = UIKit.Theme
local SOFT = Color3.fromRGB(205, 218, 238) -- small text on the blue time-machine cards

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
local grid: ScrollingFrame
local confirm: Frame? = nil
local holdConn: RBXScriptConnection? = nil
local pulse: Tween? = nil
local shopSig = ""

-- one short line per item (the card has room for two lines)
local BLURB = {
	RiftPick = "extra ore luck",
	RiftRod = "extra fish luck",
	ChronoVest = "light time-armour",
	ParadoxPistol = "2.5x weak-point hits",
	EchoBlade = "every slash hits twice",
	ChronoPlate = "tough gold time-armour",
	TimewarpScatter = "blasts dinos back",
	EternityPick = "the luckiest pick",
	EternityRod = "fast bites, fast reels",
	EpochRifle = "fast automatic rifle",
	DawnbreakerHammer = "huge smashes that stun",
	InfinityArmour = "the best armour there is",
	FractureCannon = "blasts every dino nearby",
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

-- name, kind label, 3D model
local function info(item): (string, string, Model?)
	local id = item.Id
	if item.Kind == "Weapon" then
		local def = Weapons.List[id]
		local kind = if def.Category == "Melee" then "Melee" else "Gun"
		return def.Name, kind, ShopKit.ItemModel(id)
	elseif item.Kind == "Pickaxe" then
		return Mining.Pickaxes[id].Name, "Pickaxe", ShopKit.ItemModel(id)
	elseif item.Kind == "Rod" then
		return Fishing.Rods[id].Name, "Rod", ShopKit.ItemModel(id)
	end
	local ok, model = pcall(ArmorModels.Build, id)
	return Loot.Armor[id].Name, "Armour", if ok then model else nil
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
		sub.Text = `Back to Level 1 with +{pct(Rebirth.Bonus(n))} XP and Credits for good. Spend your Rebirth Tokens in the REBIRTH app!`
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

local function column(parent: Frame, x: number, header: string, color: Color3, lines: { string })
	-- v141: each column is a glossy card tinted with its colour
	Cartoon.Card(parent, color:Lerp(Color3.fromRGB(30, 36, 64), 0.72), {
		Name = "ColumnCard",
		Position = UDim2.new(x / 3, 6, 0, 70),
		Size = UDim2.new(1 / 3, -12, 1, -148),
		SliceScale = 0.3,
		ZIndex = 21,
	})
	local col = Instance.new("ScrollingFrame")
	col.BackgroundTransparency = 1
	col.BorderSizePixel = 0
	col.ScrollBarThickness = 4
	col.ScrollBarImageColor3 = color
	col.AutomaticCanvasSize = Enum.AutomaticSize.Y
	col.CanvasSize = UDim2.new()
	col.Position = UDim2.new(x / 3, 12, 0, 76)
	col.Size = UDim2.new(1 / 3, -24, 1, -160)
	col.ZIndex = 22
	col.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = col
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = col
	Cartoon.TitleText(col, header, 20, { TextColor3 = color, LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 24), ZIndex = 23 })
	for i, line in lines do
		UIKit.Label({
			Text = "• " .. line,
			FontFace = Theme.MonoRegular,
			TextSize = 12,
			TextColor3 = Cartoon.CREAM,
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = i,
			Size = UDim2.new(1, -4, 0, 14),
			ZIndex = 23,
			Parent = col,
		})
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
	Cartoon.BodyText(f, "You go back to Explorer Level 1. This is exactly what happens:", 14, { TextColor3 = SOFT, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 18), ZIndex = 21 })
	local gain = {
		string.format(Rebirth.Gain[1], Rebirth.TokensFor(n)),
		string.format(Rebirth.Gain[2], math.floor(Rebirth.Bonus(n) * 100 + 0.5)),
		Rebirth.Gain[3],
	}
	column(f, 0, "YOU KEEP", GREEN, Rebirth.Keep)
	column(f, 1, "YOU LOSE", RED, Rebirth.Lose)
	column(f, 2, "YOU GET", GOLD, gain)

	local cancel = Cartoon.GlossButton({
		Parent = f,
		Name = "Cancel",
		Text = "CANCEL",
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

-- Left: status -------------------------------------------------------------------------------------------

local function stopPulse()
	if pulse then
		pulse:Cancel()
		pulse = nil
	end
end

local function renderStatus()
	if not status then
		return
	end
	stopPulse()
	status:ClearAllChildren()
	local lv, n, t = level(), count(), tokens()
	local title = Rebirth.Title(n)
	local y = 12
	local function text(s: string, size: number, color: Color3?, font: Font?, h: number?)
		local height = h or (size + 4)
		UIKit.Label({ Text = s, TextSize = size, FontFace = font or Theme.Mono, TextColor3 = color or Color3.new(1, 1, 1), TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = if size >= 15 then 0 else 1, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, height), Parent = status })
		y += height + 6
	end
	y += 4
	text(if n > 0 then `★ REBIRTH {n}` else "NO REBIRTHS YET", 26, if title then title.Color else SOFT, Theme.Title, 32)
	if title then
		text(`{title.Name} RANK  ·  a star over your name`, 12, title.Color)
	end
	text(`REBIRTH TOKENS: {t}`, 20, GOLD, Theme.Title, 24)
	if n > 0 then
		text(`+{pct(Rebirth.Bonus(n))} XP AND CREDITS FOR GOOD`, 12, GREEN)
	else
		text(`YOUR 1ST REBIRTH: +{pct(Rebirth.Bonus(1))} XP AND CREDITS FOR GOOD`, 12, GREEN, nil, 32)
	end
	text(`Rebirth gear power: {pct(Rebirth.PowerAt(lv))} at your level (full at Level {Rebirth.FullPowerLevel}).`, 12, SOFT, Theme.MonoRegular, 30)

	-- Explorer Level bar up to the rebirth level
	text(`EXPLORER LEVEL {lv} / {Rebirth.MinLevel}`, 14, Color3.new(1, 1, 1), Theme.Display)
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Color3.fromRGB(22, 26, 44)
	bar.BorderSizePixel = 0
	bar.Position = UDim2.fromOffset(18, y - 2)
	bar.Size = UDim2.new(1, -36, 0, 15)
	bar.Parent = status
	corner(bar, 8)
	UIKit.Stroke(bar, UIKit.INK, 2, 0)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = if lv >= Rebirth.MinLevel then CYAN else GOLD
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(math.clamp(lv / Rebirth.MinLevel, 0.03, 1), 1)
	fill.Parent = bar
	corner(fill, 8)
	local fillGrad = Instance.new("UIGradient")
	fillGrad.Rotation = 90
	fillGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 180, 170))
	fillGrad.Parent = fill
	y += 22

	text("Rebirth sends you back to Level 1 with Rebirth Tokens and a bonus that never goes away. Tokens buy the gear on the right.", 12, SOFT, Theme.MonoRegular, 60)

	-- v141: a big glossy button with a shine sweep (only while it's on screen)
	local ready = lv >= Rebirth.MinLevel
	local button = Cartoon.GlossButton({
		Parent = status,
		Name = "RebirthButton",
		Text = if ready then "REBIRTH!" else `REACH LEVEL {Rebirth.MinLevel}`,
		Color = if ready then CYAN else Color3.fromRGB(110, 118, 140),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -14),
		Size = UDim2.new(1, -28, 0, 64),
		TextSize = if ready then 32 else 19,
		Font = Theme.Title,
	})
	if ready then
		Cartoon.Shine(button, 2.5, 14)
		button.Activated:Connect(openConfirm)
	end
end

-- Right: the shop ----------------------------------------------------------------------------------------

-- what the cards show (rebuilt only when this changes: tokens, owned, equipped)
local function signature(): string
	local parts = { tostring(tokens()) }
	for _, item in Rebirth.Items do
		local mine = owns(item.Id)
		table.insert(parts, (if mine then "1" else "0") .. (if mine and isEquipped(item) then "1" else "0"))
	end
	return table.concat(parts, "")
end

local function renderShop(force: boolean?)
	if not grid then
		return
	end
	local sig = signature()
	if sig == shopSig and not force then
		return
	end
	shopSig = sig
	for _, c in grid:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local have = tokens()
	for i, item in Rebirth.Items do
		local name, kind, model = info(item)
		local mine = owns(item.Id)
		local text, enabled, onClick
		if mine and isEquipped(item) then
			text = if item.Kind == "Weapon" then "ON YOUR GUN BAR" else "EQUIPPED"
			enabled = false
		elseif mine then
			text, enabled = "EQUIP", true
			onClick = function()
				if ShopKit.Invoke("Rebirth", "Equip", item.Id).Ok then
					sfx("Equip")
				end
			end
		else
			text = `BUY  {item.Tokens} TOKEN{if item.Tokens == 1 then "" else "S"}`
			enabled = have >= item.Tokens
			onClick = function()
				if ShopKit.Invoke("Rebirth", "Buy", item.Id).Ok then
					sfx("Purchase")
					sfx("Reward")
				end
			end
		end
		ShopKit.Card(grid, {
			Id = item.Id,
			Title = string.upper(name),
			Subtitle = `{kind} · {BLURB[item.Id] or ""}`,
			Rarity = "Rebirth",
			Model = model,
			ButtonText = text,
			ButtonEnabled = enabled,
			Owned = mine,
			LayoutOrder = i,
			OnClick = onClick,
		})
	end
end

-- App ------------------------------------------------------------------------------------------------------

function RebirthApp.Build(container: Frame)
	root = container
	-- v141: your rebirth status on a glossy deep-blue "time machine" card
	status = Cartoon.Card(container, Color3.fromRGB(50, 84, 136), {
		Name = "Status",
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.new(0.36, -18, 1, -24),
		SliceScale = 0.4,
	}) :: any
	Cartoon.TitleText(container, "REBIRTH SHOP", 24, { TextColor3 = CYAN:Lerp(Color3.new(1, 1, 1), 0.25), Position = UDim2.new(0.36, 8, 0, 6), Size = UDim2.new(0.64, -20, 0, 28) })
	Cartoon.BodyText(container, "Only from rebirthing. It all grows stronger as you level up.", 12, { TextColor3 = Color3.fromRGB(230, 210, 190), TextWrapped = false, Position = UDim2.new(0.36, 8, 0, 33), Size = UDim2.new(0.64, -20, 0, 15) })
	grid = ShopKit.Grid(container, Vector2.new(138, 128))
	grid.Position = UDim2.new(0.36, 0, 0, 52)
	grid.Size = UDim2.new(0.64, -8, 1, -58)
	renderStatus()
	renderShop(true)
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
		stopPulse()
	end,
	Visible = function(): boolean
		return level() >= Rebirth.ShowLevel or count() >= 1
	end,
}
