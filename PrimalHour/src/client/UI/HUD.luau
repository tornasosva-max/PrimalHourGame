-- HUD (v167 comic-arcade look): bright pictures popping out of soft navy glass, almost no words.
--  bottom-left  vitals: gold level star + XP bar, class name, big heart + health bar, lightning + stamina,
--               armour shields (only while you wear some)
--  bottom-right weapon card: name, stars, big ammo, F bubble + ultimate bar
--  bottom-center 5 item tiles (their rarity glows from below), BAG on the left, flip button on the right
--  top-center  compass strip (under the day dial): N/E/S/W, landmarks, drops, teammates, pinged dinos
--  above the tiles: Credits / Amber / Fossils pills with rolling counters and a green +
--  left edge   STORE + a 2-wide grid of launch tiles, squad health cards beside it
--  right-middle kill/capture feed
--  screen border threat pulse when something Predator+ is stalking you (player attribute "Threat")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.Game)
local Landmarks = require(Shared.Config.Landmarks)
local Classes = require(Shared.Config.Classes)
local Levels = require(Shared.Config.Levels)
local Net = require(Shared.Modules.Net)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local Device = require(Controllers.Device)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local HUD = {}

local gui: ScreenGui
local root: Frame

-- Helpers ------------------------------------------------------------------------------------

local GLASS = Color3.fromRGB(20, 24, 80) -- the see-through navy behind HUD numbers
local SURVIVAL = require(Shared.Modules.Place).IsSurvival -- v171: no shops or money during a run

-- a text size cap for scaled labels
local function capText(l: TextLabel, max: number)
	l.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = max
	c.MinTextSize = 5
	c.Parent = l
end

-- Vitals -------------------------------------------------------------------------------------

local vitals = {} :: any

local function buildVitals()
	local Cartoon = require(UI.Cartoon)
	local Icons = require(Shared.Config.Icons)
	local frame = Instance.new("Frame")
	frame.Name = "Vitals"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0, 1)
	frame.Position = UDim2.new(0, 18, 1, -18)
	frame.Size = UDim2.fromOffset(290, 134)
	frame.Parent = root

	-- the level: a gold star with the number in it, and the XP bar beside it
	local chip = Instance.new("Frame")
	chip.Name = "Explorer"
	chip.BackgroundTransparency = 1
	chip.Size = UDim2.fromOffset(290, 60)
	chip.Parent = frame
	local _, setXP = Cartoon.Bar(chip, Color3.fromRGB(255, 200, 40), { Name = "XP", Position = UDim2.fromOffset(40, 32), Size = UDim2.fromOffset(176, 18) })
	local star = Instance.new("ImageLabel")
	star.Name = "Star"
	star.BackgroundTransparency = 1
	star.Image = Icons.Pre.Sticker
	star.ImageColor3 = Color3.fromRGB(255, 178, 20)
	star.AnchorPoint = Vector2.new(0.5, 0.5)
	star.Position = UDim2.fromOffset(28, 28)
	star.Size = UDim2.fromOffset(74, 74)
	star.ZIndex = 3
	star.Parent = chip
	vitals.explorerLevel = Cartoon.TitleText(star, "1", 28, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.49), Size = UDim2.fromScale(0.56, 0.5), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 })
	capText(vitals.explorerLevel, 28)
	vitals.explorerCaption = Cartoon.Text(chip, "", 12, { FontFace = Theme.Title, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(66, 33), Size = UDim2.fromOffset(146, 14), ZIndex = 4 })
	vitals.explorerFill = setXP
	vitals.explorerChip = chip

	-- who you are: class name + its rank
	local badge = Instance.new("Frame")
	badge.Name = "Class"
	badge.BackgroundTransparency = 1
	badge.Position = UDim2.fromOffset(68, 4)
	badge.Size = UDim2.fromOffset(222, 24)
	badge.Parent = frame
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, 8)
	row.Parent = badge
	vitals.className = Cartoon.Text(badge, "RANGER", 17, { FontFace = Theme.Title, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), TextWrapped = false, LayoutOrder = 1, ZIndex = 3 })
	vitals.className:SetAttribute("NoFit", true)
	vitals.xp = Cartoon.Text(badge, "RANK 1", 13, { TextColor3 = Color3.fromRGB(255, 220, 90), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), TextWrapped = false, LayoutOrder = 2, ZIndex = 3 })
	vitals.xp:SetAttribute("NoFit", true)

	-- health: the big beating heart hangs over the front of a fat bar
	local hpBar, setHp = Cartoon.Bar(frame, Color3.fromRGB(80, 220, 80), { Name = "Health", Position = UDim2.fromOffset(26, 64), Size = UDim2.fromOffset(262, 36) })
	local hpFill = (hpBar :: any).Clip.Fill
	vitals.health = function(frac: number, color: Color3)
		setHp(frac)
		hpFill.ImageColor3 = color
	end
	local heart = Cartoon.Icon(frame, "Heart", 66, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(28, 81), ZIndex = 6 })
	local heartScale = Instance.new("UIScale")
	heartScale.Parent = heart
	vitals.heartScale = heartScale
	vitals.hp = Cartoon.Text(frame, "100", 23, {
		FontFace = Theme.Title,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(166, 80),
		Size = UDim2.fromOffset(120, 26),
		ZIndex = 6,
	})

	-- stamina: a lightning bolt and a blue bar
	local _, setStamina = Cartoon.Bar(frame, Color3.fromRGB(50, 190, 255), { Name = "Stamina", Position = UDim2.fromOffset(28, 109), Size = UDim2.fromOffset(150, 20) })
	Cartoon.Icon(frame, "Lightning", 38, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(28, 119), ZIndex = 5 })
	vitals.stamina = setStamina

	-- armour: one shield per 20 armour, nothing at all when you wear none
	vitals.pips = {}
	for i = 1, 5 do
		vitals.pips[i] = Cartoon.Icon(frame, "DamageReduction", 28, { Name = "Shield", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(196 + (i - 1) * 21, 119), ZIndex = 4 + i, Visible = false })
	end
	vitals.frame = frame
end

-- "+120 XP" floating up beside the Explorer chip (gains close together add up in one pop)
local xpPop = { label = nil :: TextLabel?, amount = 0, until_ = 0 }
local function popXP(amount: number)
	if amount <= 0 or not vitals.explorerChip then
		return
	end
	local now = os.clock()
	local l = xpPop.label
	if l and l.Parent and now < xpPop.until_ then
		xpPop.amount += amount
	else
		if l then
			l:Destroy()
		end
		xpPop.amount = amount
		l = UIKit.Label({
			Text = "",
			FontFace = Theme.Display,
			TextSize = 18,
			TextColor3 = Color3.fromRGB(255, 220, 110),
			TextStrokeTransparency = 0.2,
			Position = UDim2.fromOffset(222, 30),
			Size = UDim2.fromOffset(120, 22),
			ZIndex = 6,
			Parent = vitals.explorerChip,
		})
		xpPop.label = l
	end
	local label = l :: TextLabel
	label.Text = `+{xpPop.amount} XP`
	label.Position = UDim2.fromOffset(222, 40)
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = UIKit.INK
	xpPop.until_ = now + 1.6
	TweenService:Create(label, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Position = UDim2.fromOffset(222, 30) }):Play()
	task.delay(1.6, function()
		if xpPop.label == label and os.clock() >= xpPop.until_ - 0.05 then
			TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.fromOffset(222, 16) }):Play()
			task.delay(0.45, function()
				if xpPop.label == label then
					label:Destroy()
					xpPop.label = nil
				end
			end)
		end
	end)
end

local lastExplorerTotal: number? = nil
local explorerDirty = false
local function updateExplorer()
	explorerDirty = false
	local level = player:GetAttribute("ExplorerLevel")
	if type(level) ~= "number" then
		return
	end
	local xp = player:GetAttribute("ExplorerXP") or 0
	local need = player:GetAttribute("ExplorerNeed") or 0
	vitals.explorerLevel.Text = tostring(level)
	vitals.explorerFill(if need > 0 then math.clamp(xp / need, 0, 1) else 1)
	vitals.explorerCaption.Text = if need > 0 then "" else "MAX"
	local total = Levels.TotalTo(level) + xp
	if lastExplorerTotal and total > lastExplorerTotal and level < Levels.Max then
		popXP(total - lastExplorerTotal)
	end
	lastExplorerTotal = total
end
-- the level and XP attributes change together: update once, after both
local function explorerChanged()
	if not explorerDirty then
		explorerDirty = true
		task.defer(updateExplorer)
	end
end

local beatTime = 0
local function updateVitals(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local frac = if humanoid and humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 0
	local downed = State.Downed
	local color = if downed then Theme.Danger elseif frac < 0.35 then Theme.Danger elseif frac < 0.65 then Color3.fromRGB(255, 196, 60) else Color3.fromRGB(90, 215, 90)
	vitals.health(frac, color)
	vitals.stamina(State.Stamina or 1, Color3.fromRGB(110, 200, 255))
	vitals.hp.Text = if downed then "DOWN" else tostring(math.ceil(frac * 100))
	local bpm = if downed then 160 else math.floor(70 + (1 - frac) * 90)
	beatTime += dt * bpm / 60
	local beat = math.max(0, math.sin(beatTime * math.pi * 2)) ^ 8
	vitals.heartScale.Scale = 1 + beat * 0.16

	local armor = (character and character:GetAttribute("Armor")) or 0
	for i, p in vitals.pips do
		p.Visible = armor >= i * 20 - 10
	end
end

local function updateClass()
	local classes = ClientData.Get("Classes")
	if not classes then
		return
	end
	local id = classes.Active
	local entry = classes.Owned and classes.Owned[id]
	local def = Classes.List[id]
	if not entry or not def then
		return
	end
	vitals.className.Text = string.upper(def.Name)

	vitals.xp.Text = `RANK {entry.Level}` -- v138: class levels are Class Ranks (the account has the Explorer Level)

end

-- Weapon card -------------------------------------------------------------------------------------

local weapon = {} :: any

local function buildWeaponCard()
	local Cartoon = require(UI.Cartoon)
	local Icons = require(Shared.Config.Icons)
	local card = Cartoon.Soft(root, GLASS, { Name = "WeaponCard", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18), Size = UDim2.fromOffset(250, 126), SliceScale = 0.5 })
	weapon.name = Cartoon.Text(card, "UNARMED", 19, { FontFace = Theme.Title, Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 22), ZIndex = 2 })
	capText(weapon.name, 19)
	-- the big number
	local row = Instance.new("Frame")
	row.Name = "AmmoRow"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(16, 30)
	row.Size = UDim2.new(1, -32, 0, 52)
	row.ZIndex = 2
	row.Parent = card
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.VerticalAlignment = Enum.VerticalAlignment.Center
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Padding = UDim.new(0, 8)
	rl.Parent = row
	weapon.ammo = Cartoon.Text(row, "--", 46, { FontFace = Theme.Title, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 50), TextWrapped = false, LayoutOrder = 1, ZIndex = 2 })
	weapon.ammo:SetAttribute("NoFit", true)
	weapon.reserve = Cartoon.Text(row, "", 20, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), TextColor3 = Theme.TextDim, TextWrapped = false, LayoutOrder = 2, ZIndex = 2 })
	weapon.reserve:SetAttribute("NoFit", true)
	weapon.stars = Cartoon.Text(card, "", 17, { TextColor3 = Color3.fromRGB(255, 205, 40), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 48), Size = UDim2.fromOffset(100, 20), ZIndex = 2 })

	-- the F bubble at the front of the ultimate bar
	local ult = Instance.new("ImageLabel")
	ult.Name = "Ult"
	ult.BackgroundTransparency = 1
	ult.Image = Icons.Pre.Medallion
	ult.ImageColor3 = Cartoon.PURPLE
	ult.AnchorPoint = Vector2.new(0.5, 0.5)
	ult.Position = UDim2.fromOffset(32, 101)
	ult.Size = UDim2.fromOffset(52, 52)
	ult.ZIndex = 8
	ult.Parent = card
	weapon.ultBubble = ult
	weapon.ultKey = Cartoon.Text(ult, "F", 26, { FontFace = Theme.Title, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 1, -3), ZIndex = 9 })
	weapon.ultKeyScale = Instance.new("UIScale")
	weapon.ultKeyScale.Parent = ult

	-- ULTIMATE bar: fills as you hurt and kill dinos; pulses when it's ready
	local meter = Instance.new("Frame")
	meter.Name = "UltMeter"
	meter.BackgroundColor3 = Color3.fromRGB(38, 46, 126)
	meter.BorderSizePixel = 0
	meter.Position = UDim2.fromOffset(34, 87)
	meter.Size = UDim2.new(1, -48, 0, 28)
	meter.ClipsDescendants = true
	meter.ZIndex = 2
	meter.Parent = card
	UIKit.Corner(meter, 14)
	weapon.meterStroke = UIKit.Stroke(meter, Cartoon.INK, 3, 0)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.ZIndex = 3
	fill.Parent = meter
	UIKit.Corner(fill, 14)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 70, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 80, 190)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 190, 60)),
	})
	grad.Parent = fill
	-- glossy top half
	local gloss = Instance.new("Frame")
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.7
	gloss.BorderSizePixel = 0
	gloss.Position = UDim2.fromOffset(6, 3)
	gloss.Size = UDim2.new(1, -12, 0.36, 0)
	gloss.ZIndex = 3
	gloss.Parent = fill
	UIKit.Corner(gloss, 6)

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 5
	flash.Parent = meter
	UIKit.Corner(flash, 14)
	local text = Cartoon.Text(meter, "0%", 16, {
		FontFace = Theme.Title,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(28, 4),
		Size = UDim2.new(1, -38, 1, -8),
		ZIndex = 6,
	})
	capText(text, 16)
	weapon.meter, weapon.meterFill, weapon.meterGrad, weapon.meterFlash, weapon.meterText = meter, fill, grad, flash, text
	weapon.lastCharge = 0
	weapon.card = card
end

-- name of the equipped Ultimate ("EAGLE EYE"), or nil
local function ultName(): string?
	local ultId = player:GetAttribute("UltId")
	local classId = player:GetAttribute("ActiveClass") or (ClientData.Get("Classes") or {}).Active
	local info = ultId and classId and Classes.NodeIndex[classId .. "." .. ultId]
	return info and string.upper(info.Node.Name) or nil
end

local function updateUltMeter()
	local charge = math.clamp(State.UltCharge or 0, 0, 1)
	local ready = charge >= 1
	local name = ultName()
	local fill = weapon.meterFill
	if math.abs(charge - weapon.lastCharge) > 0.001 then
		TweenService:Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(charge, 1) }):Play()
		-- a chunk of charge (a hit / kill) flashes the bar
		if charge > weapon.lastCharge + 0.004 then
			weapon.meterFlash.BackgroundTransparency = 0.45
			TweenService:Create(weapon.meterFlash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		end
		weapon.lastCharge = charge
	end
	weapon.meterText.Text = if not name then "NOT YET" elseif ready then `{name}!` else `{math.floor(charge * 100)}%`
	-- ready: the bar shimmers, the border glows and the F key bounces
	local t = os.clock()
	if ready and name then
		weapon.meterGrad.Offset = Vector2.new(math.sin(t * 3) * 0.25, 0)
		local pulse = (math.sin(t * 6) + 1) / 2
		weapon.meterStroke.Color = Color3.fromRGB(255, 200, 60):Lerp(Color3.fromRGB(255, 255, 220), pulse)
		weapon.meterStroke.Thickness = 2.5 + pulse * 1.5
		weapon.ultKeyScale.Scale = 1 + pulse * 0.2
	else
		weapon.meterGrad.Offset = Vector2.zero
		weapon.meterStroke.Color = UIKit.INK
		weapon.meterStroke.Thickness = 3
		weapon.ultKeyScale.Scale = 1
	end
end

local function updateWeaponCard()
	local info = State.WeaponInfo
	if not info then
		weapon.name.Text = "UNARMED"
		weapon.ammo.Text = "--"
		weapon.reserve.Text = ""
		weapon.stars.Text = ""
	else
		weapon.name.Text = string.upper(info.Name)
		if info.Melee or not info.Ammo then
			weapon.ammo.Text = "∞"
			weapon.reserve.Text = ""
		else
			weapon.ammo.Text = tostring(info.Ammo)
			weapon.ammo.TextColor3 = if info.MaxAmmo and info.Ammo <= math.ceil(info.MaxAmmo * 0.25) then Theme.Danger else Theme.Text
			weapon.reserve.Text = if info.Reserve then "/" .. tostring(info.Reserve) else ""
		end
		local tier = info.Tier or 1
		weapon.stars.Text = string.rep("★", tier)
	end
	local charge = State.UltCharge or 0
	weapon.ultBubble.ImageColor3 = if charge >= 1 then Color3.fromRGB(255, 180, 30) else Color3.fromRGB(150, 90, 245)
end

-- Quick bar ---------------------------------------------------------------------------------------

local quick = {} :: any

-- Loadout bar: five tactical slots with a 3D render of each item, rarity stripe, key badge and
-- stack count. The active slot lifts, glows orange and its name shows above the bar.
local SLOT_W, SLOT_H, SLOT_GAP = 92, 92, 8
local Items = require(Shared.Modules.Items)
local ItemModels = require(Shared.Modules.ItemModels)

local function itemViewport(parent: Instance, id: string): GuiObject?
	-- v167: heals, bombs and gadgets show their toy picture (guns: the real thing you hold)
	local Icons = require(Shared.Config.Icons)
	if Icons.HasItem(id) and not require(Shared.Config.Weapons).List[id] then
		local pic = require(UI.Cartoon).ItemMedal(parent, 70, Color3.new(1, 1, 1), id)
		pic.Name = "Render"
		pic.AnchorPoint = Vector2.new(0.5, 0.5)
		pic.Position = UDim2.new(0.5, 0, 0.5, -4)
		return pic
	end
	local ok, model = pcall(ItemModels.Build, id)
	if not ok or not model then
		return nil
	end
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Render"
	vp.BackgroundTransparency = 1
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.new(0.5, 0, 0.5, -2)
	vp.Size = UDim2.new(1, -4, 1, -14)
	vp.Ambient = Color3.fromRGB(215, 212, 200)
	vp.LightColor = Color3.fromRGB(255, 248, 235)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.4)
	vp.ZIndex = 3
	vp.Parent = parent
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	model:PivotTo(CFrame.new())
	model.Parent = vp
	local cf, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	-- side profile, muzzle pointing right, a touch from above
	local dist = math.max(size.X, size.Y, size.Z) * 1.75 + 0.3
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(-dist, dist * 0.22, -dist * 0.08), cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	require(script.Parent.ViewportInk).Add(vp, model) -- v128 cartoon outline
	return vp
end
HUD.ItemPicture = itemViewport -- (v171: the prize card of a survival run)

local updateQuickBarRef: () -> () = function() end

local function buildQuickBar()
	local bar = Instance.new("Frame")
	bar.Name = "QuickBar"
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -14)
	bar.Size = UDim2.fromOffset(5 * SLOT_W + 4 * SLOT_GAP, SLOT_H + 40)
	bar.Parent = root
	local group = Instance.new("CanvasGroup")
	group.BackgroundTransparency = 1
	group.Size = UDim2.fromScale(1, 1)
	group.GroupTransparency = 0.05
	group.Parent = bar

	-- name of the item in your hands, above the bar
	quick.title = UIKit.Label({ Text = "", FontFace = Theme.Display, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 22), TextStrokeTransparency = 0.6, Parent = group })
	quick.title:SetAttribute("NoFit", true)
	quick.title.Visible = false -- the money strip sits right on top of the slots; the tile shows the name

	local CartoonKit = require(UI.Cartoon)
	quick.slots = {}
	for i = 1, 5 do
		local x = (i - 1) * (SLOT_W + SLOT_GAP)
		local holder = Instance.new("Frame")
		holder.Name = "Slot" .. i
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.fromOffset(x, 36)
		holder.Size = UDim2.fromOffset(SLOT_W, SLOT_H)
		holder.Parent = group

		-- v141: a warm clay tile with a thick ink outline (gold when it's the one in your hands)
		local slot = Instance.new("Frame")
		slot.Name = "Tile"
		slot.BackgroundColor3 = GLASS
		slot.BackgroundTransparency = 0.25
		slot.BorderSizePixel = 0
		slot.Size = UDim2.fromScale(1, 1)
		slot.ClipsDescendants = true
		slot.Parent = holder
		UIKit.Corner(slot, 20)
		local stroke = UIKit.Stroke(slot, UIKit.INK, 3, 0)

		-- the item's rarity glows up from the bottom (gold while it's in your hands)
		local glow = Instance.new("Frame")
		glow.Name = "Glow"
		glow.BackgroundColor3 = Color3.fromRGB(255, 190, 50)
		glow.BorderSizePixel = 0
		glow.Size = UDim2.fromScale(1, 1)
		glow.BackgroundTransparency = 1
		glow.ZIndex = 1
		glow.Parent = slot
		UIKit.Corner(glow, 20)
		local gg = Instance.new("UIGradient")
		gg.Rotation = -90
		gg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.75, 1), NumberSequenceKeypoint.new(1, 1) })
		gg.Parent = glow

		local key = CartoonKit.Text(slot, tostring(i), 16, { Name = "Key", FontFace = Theme.Title, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 5), Size = UDim2.fromOffset(20, 20), ZIndex = 5 })
		key:SetAttribute("NoFit", true)
		local count = CartoonKit.Text(slot, "", 17, { Name = "Count", FontFace = Theme.Title, TextColor3 = Color3.fromRGB(255, 214, 60), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -9, 0, 5), Size = UDim2.fromOffset(50, 20), ZIndex = 5 })
		local name = CartoonKit.Text(slot, "", 14, { Name = "ItemName", TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -10, 0, 16), TextWrapped = false, ZIndex = 5 })
		capText(name, 14)
		local empty = CartoonKit.Text(slot, "+", 40, { Name = "Empty", FontFace = Theme.Title, TextColor3 = Color3.fromRGB(110, 132, 235), TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 1, -4), ZIndex = 3 })

		local scale = Instance.new("UIScale")
		scale.Parent = holder
		-- tap / click a slot to equip it (mobile has no number keys)
		local tap = Instance.new("TextButton")
		tap.Name = "Tap"
		tap.Text = ""
		tap.BackgroundTransparency = 1
		tap.Size = UDim2.fromScale(1, 1)
		tap.ZIndex = 6
		tap.Parent = holder
		tap.Activated:Connect(function()
			local offset = if State.BarPage == "Utility" then 5 else 0
			-- v110: an empty slot opens the BAG so you can pick something to put there
			if ((State.Hotbar or {})[i + offset] or "") == "" then
				pcall(function()
					require(UI.BackpackUI).Open(if offset > 0 then "Utility" else "Guns")
				end)
				return
			end
			State.Set("RequestSlot", { Slot = i + offset, At = os.clock() })
			HUD.PokeQuickBar()
		end)
		quick.slots[i] = { Holder = holder, Frame = slot, Stroke = stroke, Glow = glow, Key = key, Count = count, Name = name, Empty = empty, Scale = scale, Id = nil, Render = nil }
	end
	quick.group = group
	quick.lastActivity = 0

	-- v108: page tab above the slots, the flip arrow on the right (GUNS <-> UTILITY) and the
	-- backpack button on the left (BackpackUI)
	local Cartoon = require(UI.Cartoon)
	local Icons = require(Shared.Config.Icons)
	local PAGE = {
		Guns = { Text = "GUNS", Icon = "Guns", Color = Color3.fromRGB(48, 200, 84) },
		Utility = { Text = "TOOLS", Icon = "Gadgets", Color = Color3.fromRGB(38, 140, 255) },
	}
	quick.Page = PAGE

	local function sideButton(name: string, x: number, anchorX: number): (TextButton, ImageLabel, ImageLabel, TextLabel)
		local b = Instance.new("TextButton")
		b.Name = name
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundTransparency = 1
		b.AnchorPoint = Vector2.new(anchorX, 0)
		b.Position = UDim2.fromOffset(x, 46)
		b.Size = UDim2.fromOffset(76, SLOT_H - 10)
		b.Parent = bar
		local slab = Cartoon.Card(b, Cartoon.GOLD, { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.42, ZIndex = 1 })
		slab.Image = Icons.Pre.Btn
		slab.SliceCenter = Rect.new(60, 60, 196, 164)
		-- a big picture popping out of the top
		local icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.BackgroundTransparency = 1
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.new(0.5, 0, 0, 24)
		icon.Size = UDim2.fromOffset(68, 68)
		icon.ZIndex = 3
		icon.Parent = b
		Cartoon.Alive(icon)
		local label = Cartoon.Text(b, "", 16, { FontFace = Theme.Title, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -11), Size = UDim2.new(1, -8, 0, 17), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 })
		capText(label, 16)
		label:SetAttribute("NoFit", true)
		local scale = Instance.new("UIScale")
		scale.Parent = b
		b.MouseEnter:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1.08 }):Play()
		end)
		b.MouseLeave:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1 }):Play()
		end)
		b.MouseButton1Down:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.06), { Scale = 0.92 }):Play()
		end)
		b.MouseButton1Up:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1.05 }):Play()
		end)
		return b, slab, icon, label
	end

	local barW = 5 * SLOT_W + 4 * SLOT_GAP
	local flip, flipSlab, flipIcon, flipLabel = sideButton("FlipBar", barW + SLOT_GAP + 4, 0)
	local bag, bagSlab, bagIcon, bagLabel = sideButton("Backpack", -SLOT_GAP - 4, 1)
	Icons.UIImage(bagIcon, "Backpacks")
	bagLabel.Text = "BAG"
	bagSlab.ImageColor3 = Color3.fromRGB(255, 150, 30)
	quick.flip = { Button = flip, Slab = flipSlab, Icon = flipIcon, Label = flipLabel }
	-- [E] key badge: E flips the bar too, so you never have to free the mouse (v109)
	local keyBadge = Instance.new("ImageLabel")
	keyBadge.Name = "KeyE"
	keyBadge.BackgroundTransparency = 1
	keyBadge.Image = Icons.Pre.Medallion
	keyBadge.ImageColor3 = Color3.fromRGB(70, 90, 210)
	keyBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	keyBadge.Position = UDim2.new(1, -4, 0, 4)
	keyBadge.Size = UDim2.fromOffset(28, 28)
	keyBadge.ZIndex = 5
	keyBadge.Parent = flip
	local keyText = Cartoon.Text(keyBadge, "E", 14, { FontFace = Theme.Title, Size = UDim2.new(1, 0, 1, -2), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
	keyText:SetAttribute("NoFit", true)
	if SURVIVAL then
		keyText.Text = "B" -- (E takes things there, all the time)
	end
	quick.flip.KeyBadge = keyBadge

	-- which bar you're looking at: a little tab on top of the first slot
	local tab = Instance.new("Frame")
	tab.Name = "PageTab"
	tab.BackgroundTransparency = 1
	tab.Position = UDim2.fromOffset(0, 10)
	tab.Size = UDim2.fromOffset(118, 26)
	tab.Parent = bar
	local tabSlab = Cartoon.Card(tab, PAGE.Guns.Color, { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.22, ZIndex = 1 })
	local tabIcon = Instance.new("ImageLabel")
	tabIcon.BackgroundTransparency = 1
	tabIcon.Position = UDim2.fromOffset(4, 1)
	tabIcon.Size = UDim2.fromOffset(24, 24)
	tabIcon.ZIndex = 3
	tabIcon.Parent = tab
	local tabText = Cartoon.Text(tab, "GUNS", 13, { Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -34, 1, 0), ZIndex = 3 })
	tabText:SetAttribute("NoFit", true)
	quick.tab = { Frame = tab, Slab = tabSlab, Icon = tabIcon, Text = tabText }
	-- the money strip sits right above the bar, so the tab only shows for a moment after a flip
	tab.Visible = false

	local flipping = false
	function HUD.SetBarPage(page: string, instant: boolean?)
		if page ~= "Guns" and page ~= "Utility" then
			return
		end
		if flipping then
			return
		end
		local function apply()
			State.Set("BarPage", page)
			local other = if page == "Guns" then PAGE.Utility else PAGE.Guns
			Icons.UIImage(flipIcon, other.Icon)
			flipLabel.Text = other.Text
			flipSlab.ImageColor3 = other.Color
			flipIcon.Rotation = 0
			local me = PAGE[page]
			Icons.UIImage(tabIcon, me.Icon)
			tabText.Text = me.Text
			tabSlab.ImageColor3 = me.Color
			updateQuickBarRef()
		end
		if instant then
			apply()
			return
		end
		flipping = true
		HUD.PokeQuickBar()
		-- the slots drop and fade, the bar swaps, then they pop back up
		local down = TweenService:Create(group, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(0, 40), GroupTransparency = 1 })
		down:Play()
		TweenService:Create(flipIcon, TweenInfo.new(0.12), { Rotation = 25 }):Play()
		down.Completed:Wait()
		apply()
		group.Position = UDim2.fromOffset(0, 40)
		local up = TweenService:Create(group, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 })
		up:Play()
		tab.Visible = true
		local token = os.clock()
		tab:SetAttribute("Token", token)
		task.delay(1.6, function()
			if tab:GetAttribute("Token") == token then
				tab.Visible = false
			end
		end)
		pcall(function()
			require(Controllers.SfxController).Fx("UiClick", nil, 0.8, if page == "Utility" then 1.15 else 0.95)
		end)
		up.Completed:Wait()
		flipping = false
	end
	flip.Activated:Connect(function()
		task.spawn(HUD.SetBarPage, if State.BarPage == "Utility" then "Guns" else "Utility")
	end)
	bag.Activated:Connect(function()
		pcall(function()
			require(UI.BackpackUI).Toggle()
		end)
	end)
	quick.bag = bag
end

local function updateQuickBar()
	local activeName = ""
	local offset = if State.BarPage == "Utility" then 5 else 0
	for i, slot in quick.slots do
		local item = State.Hotbar[i + offset]
		local active = State.ActiveSlot == i + offset and item ~= nil
		local id = item and item.Id
		if slot.Id ~= id then
			slot.Id = id
			if slot.Render then
				slot.Render:Destroy()
				slot.Render = nil
			end
			if id then
				slot.Render = itemViewport(slot.Frame, id)
			end
		end
		local info = id and Items.Get(id)
		local rarityColor = info and Items.RarityColors[info.Def.Rarity or "Common"] or Color3.fromRGB(70, 72, 64)
		slot.Empty.Visible = item == nil
		-- (only the item in your hands shows its name: five names in a row is a lot of reading)
		slot.Name.Text = if active then string.upper(item.Name) else ""
		slot.Count.Text = if item and item.Count then `x{item.Count}` else ""
		slot.Count.TextColor3 = if item and item.Count == 0 then Theme.Danger else Color3.fromRGB(255, 214, 60)
		slot.Stroke.Color = if active then Color3.fromRGB(255, 214, 50) else UIKit.INK
		slot.Stroke.Thickness = if active then 4.5 else 3
		slot.Glow.BackgroundColor3 = if active then Color3.fromRGB(255, 176, 20) else rarityColor
		slot.Glow.BackgroundTransparency = if item then 0 else 1
		slot.Key.TextColor3 = if active then Color3.fromRGB(255, 220, 70) else Color3.new(1, 1, 1)
		slot.Frame.BackgroundTransparency = if item then 0.2 else 0.45
		TweenService:Create(slot.Holder, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset((i - 1) * (SLOT_W + SLOT_GAP), if active then 26 else 36) }):Play()
		slot.Scale.Scale = if active then 1.06 else 1
		if active then
			activeName = string.upper(item.Name)
		end
	end
	quick.title.Text = activeName
end
updateQuickBarRef = updateQuickBar

function HUD.PokeQuickBar()
	quick.lastActivity = os.clock()
	TweenService:Create(quick.group, TweenInfo.new(0.15), { GroupTransparency = 0 }):Play()
end

-- Compass -----------------------------------------------------------------------------------------

local compass = {} :: any
local COMPASS_W = 460 -- 320 on phones (see applyMobileLayout)
local COMPASS_FOV = 180

local function buildCompass()
	-- a soft navy strip that fades away at both ends, with a gold pointer in the middle
	local strip = Instance.new("Frame")
	strip.Name = "Compass"
	strip.AnchorPoint = Vector2.new(0.5, 0)
	strip.Position = UDim2.new(0.5, 0, 0, 114)
	strip.Size = UDim2.fromOffset(COMPASS_W, 30)
	strip.BackgroundColor3 = GLASS
	strip.BackgroundTransparency = 0.25
	strip.BorderSizePixel = 0
	strip.ClipsDescendants = true
	strip.Parent = root
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1) })
	fade.Parent = strip
	local center = Instance.new("Frame")
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Position = UDim2.fromScale(0.5, 0)
	center.Size = UDim2.fromOffset(14, 14)
	center.Rotation = 45
	center.BackgroundColor3 = Color3.fromRGB(255, 205, 60)
	center.BorderSizePixel = 0
	center.ZIndex = 5
	center.Parent = strip
	UIKit.Corner(center, 3)
	UIKit.Stroke(center, UIKit.INK, 2, 0)
	compass.strip = strip
	compass.ticks = {}
	for deg = 0, 345, 15 do
		local isCardinal = deg % 90 == 0
		local label = if isCardinal then ({ [0] = "N", [90] = "E", [180] = "S", [270] = "W" })[deg] else (if deg % 45 == 0 then "•" else "·")
		local t = UIKit.Label({
			Text = label,
			FontFace = if isCardinal then Theme.Title else Theme.Body,
			TextSize = if isCardinal then 20 else 16,
			TextColor3 = if deg == 0 then Color3.fromRGB(255, 205, 60) elseif isCardinal then Color3.new(1, 1, 1) else Theme.TextDim,
			TextStrokeColor3 = UIKit.INK,
			TextStrokeTransparency = if isCardinal then 0 else 0.6,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(30, 20),
			Parent = strip,
		})
		compass.ticks[deg] = t
	end
	compass.markers = {} -- key -> Frame
end

local function bearingTo(from: Vector3, to: Vector3): number
	local d = to - from
	return math.deg(math.atan2(d.X, -d.Z)) % 360
end

local function compassX(bearing: number, heading: number): number?
	local diff = (bearing - heading + 540) % 360 - 180
	if math.abs(diff) > COMPASS_FOV / 2 then
		return nil
	end
	return COMPASS_W / 2 + diff / (COMPASS_FOV / 2) * (COMPASS_W / 2)
end

local function marker(key: string, color: Color3, shape: string): Frame
	local m = compass.markers[key]
	if not m then
		m = Instance.new("Frame")
		m.AnchorPoint = Vector2.new(0.5, 0.5)
		m.Size = UDim2.fromOffset(8, 8)
		m.BorderSizePixel = 0
		m.ZIndex = 4
		m.Parent = compass.strip
		if shape == "Diamond" then
			m.Rotation = 45
		elseif shape == "Circle" then
			UIKit.Corner(m, 4)
		end
		compass.markers[key] = m
	end
	m.BackgroundColor3 = color
	return m
end

local function updateCompass()
	local cam = workspace.CurrentCamera.CFrame
	local look = cam.LookVector
	local heading = math.deg(math.atan2(look.X, -look.Z)) % 360
	for deg, t in compass.ticks do
		local x = compassX(deg, heading)
		t.Visible = x ~= nil
		if x then
			t.Position = UDim2.fromOffset(x, 17)
			local edge = math.clamp((math.abs(x / COMPASS_W - 0.5) - 0.3) / 0.18, 0, 1)
			t.TextTransparency = edge
			t.TextStrokeTransparency = math.max(edge, 0.2)
		end
	end
	local origin = cam.Position
	local used = {}
	local function place(key: string, pos: Vector3, color: Color3, shape: string)
		local x = compassX(bearingTo(origin, pos), heading)
		local m = marker(key, color, shape)
		m.Visible = x ~= nil
		if x then
			m.Position = UDim2.fromOffset(x, 6)
		end
		used[key] = true
	end
	-- discovered landmarks
	local found = ClientData.Get("Landmarks") or {}
	for _, def in Landmarks do
		if found[def.Id] then
			local pos = Vector3.new(def.Pos.X, origin.Y, def.Pos.Y)
			if (pos - origin).Magnitude < 700 then
				place("L_" .. def.Id, pos, Theme.Accent, "Diamond")
			end
		end
	end
	-- outpost
	place("Outpost", if SURVIVAL then Vector3.zero else Vector3.new(0, 0, 930), Color3.fromRGB(255, 230, 150), "Square")
	-- pins
	local pins = ReplicatedStorage:FindFirstChild("MapPins")
	if pins then
		for _, pin in pins:GetChildren() do
			local publicUntil = pin:GetAttribute("PublicUntil")
			local visible = not publicUntil or workspace:GetServerTimeNow() < publicUntil or player:GetAttribute("VIP") == true
			local pos = pin:GetAttribute("Position")
			if visible and typeof(pos) == "Vector3" then
				place("P_" .. pin.Name, pos, pin:GetAttribute("Color") or Color3.fromRGB(255, 80, 40), "Square")
			end
		end
	end
	-- teammates
	for _, other in Players:GetPlayers() do
		local r = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			place("T_" .. other.UserId, r.Position, if other.Character:GetAttribute("Downed") then Theme.Danger else Color3.fromRGB(60, 210, 200), "Circle")
		end
	end
	-- pinged dinos (scanner / flare tags, Phase 4-5)
	for i, dino in CollectionService:GetTagged("PingedDino") do
		if dino:IsA("Model") and dino.PrimaryPart then
			place("D_" .. i, dino.PrimaryPart.Position, Color3.fromRGB(255, 60, 60), "Diamond")
		end
	end
	for key, m in compass.markers do
		if not used[key] then
			m:Destroy()
			compass.markers[key] = nil
		end
	end
end

-- Currencies ----------------------------------------------------------------------------------------

local wallet = {} :: any

local function formatNumber(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function buildWallet()
	-- one strip of currency chips centered just above the loadout bar: always in view, never
	-- under the player list (top right) or chat (top left)
	local frame = Instance.new("Frame")
	frame.Name = "Wallet"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -124)
	frame.Size = UDim2.fromOffset(640, 50)
	frame.Parent = root
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.Parent = frame
	wallet.frame = frame
	wallet.rows = {}
	-- v167: a big picture, the number and a green + (opens the Store at its packs). No names: the
	-- picture says it.
	local Cartoon = require(UI.Cartoon)
	local STORE_PART = { Credits = "Credits", Amber = "Amber", FossilShards = "Amber" }
	for i, kind in { "Credits", "Amber", "FossilShards" } do
		local def = GameConfig.Currencies[kind]
		local chip = Instance.new("Frame")
		chip.Name = kind
		chip.BackgroundTransparency = 1
		chip.Size = UDim2.fromOffset(if i == 1 then 184 else 146, 46)
		chip.LayoutOrder = i
		chip.Parent = frame
		Cartoon.Soft(chip, GLASS, { Name = "Slab", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(1, -18, 0, 38), SliceScale = 0.36, ImageTransparency = 0.22, ZIndex = 1 })
		local medal, picture = Cartoon.ItemMedal(chip, 54, def.Color, kind)
		medal.AnchorPoint = Vector2.new(0, 0.5)
		medal.Position = UDim2.new(0, -4, 0.5, -1)
		Cartoon.Alive(picture)
		local value = Cartoon.Text(chip, "0", 23, { FontFace = Theme.Title, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 50, 0.5, 0), Size = UDim2.new(1, -88, 0, 26), ZIndex = 3 })
		capText(value, 23)
		local plus = Cartoon.GlossButton({
			Parent = chip,
			Name = "Buy",
			Text = "+",
			Color = Cartoon.GREEN,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 3, 0.5, 0),
			Size = UDim2.fromOffset(36, 36),
			TextSize = 27,
			ZIndex = 4,
		})
		plus.Activated:Connect(function()
			HUD.OpenStore(STORE_PART[kind])
		end)
		local ticker = Cartoon.Text(chip, "", 18, { TextColor3 = Cartoon.Lighten(def.Color, 0.3), TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.fromOffset(140, 20), TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 3 })
		wallet.rows[kind] = { Value = value, Shown = player:GetAttribute(kind) or 0, Ticker = ticker }
		value.Text = formatNumber(wallet.rows[kind].Shown)
	end
end

local function updateWallet(dt: number)
	for kind, row in wallet.rows do
		local actual = player:GetAttribute(kind) or 0
		if row.Shown ~= actual then
			local diff = actual - row.Shown
			local step = math.max(1, math.abs(diff) * math.min(1, dt * 6))
			row.Shown = if math.abs(diff) <= step then actual else row.Shown + math.sign(diff) * step
			row.Value.Text = formatNumber(row.Shown)
		end
	end
end

local function onCurrencyChanged(kind: string)
	local row = wallet.rows[kind]
	if not row then
		return
	end
	local new = player:GetAttribute(kind) or 0
	local old = row.LastActual or row.Shown
	row.LastActual = new
	local gained = new - old
	if gained > 0 then
		row.Ticker.Text = `+{formatNumber(gained)}`
		row.Ticker.TextTransparency = 0
		row.Ticker.TextStrokeTransparency = 0
		row.Ticker.Position = UDim2.new(0.5, 0, 0, -4)
		TweenService:Create(row.Ticker, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.new(0.5, 0, 0, -30) }):Play()
	end
end

-- Quick-launch column (left edge): big icon tiles that open tablet apps ------------------------------

local LAUNCH = {
	-- v141: the Robux store is the first and biggest tile (gold, sun rays, VIP sticker, a shine)
	{ App = "Store", Label = "STORE", Big = true },
	{ App = "Map", Label = "MAP", Key = "M" },
	{ App = "Skills", Label = "CLASS" },
	-- (v140: GEAR is a shop now, so it only opens at the Gear stands)
	{ App = "Inventory", Label = "ITEMS", Key = "I" },
	{ App = "Quests", Label = "QUESTS", Dot = "StreakClaimable" },
	{ App = "Nursery", Label = "PETS", Dot = "NurseryDot" },
	-- (v154: FREE REWARDS: the playtime gifts + the 4-hour crate in one window)
	{ App = "Crate", Label = "GIFTS", Crate = true, UiIcon = "Gift" },
}

-- Opens the Robux store, optionally scrolled to a part of it ("Credits", "Amber", "Free"...).
function HUD.OpenStore(section: string?)
	local Tablet = require(script.Parent.Tablet)
	Tablet.Open("Store")
	if section then
		local ok, app = pcall(require, script.Parent.Apps.StoreApp)
		if ok and app and app.Focus then
			app.Focus(section)
		end
	end
end

-- The big gold STORE tile: sun rays behind it, the shop bag, a VIP sticker, a shine sweep every few
-- seconds and a little wiggle now and then (short tweens only, and only while it's on screen).
local function storeTile(parent: Instance, order: number): GuiButton
	local Cartoon = require(script.Parent.Cartoon)
	local holder = Instance.new("TextButton")
	holder.Name = "Store"
	holder.Text = ""
	holder.AutoButtonColor = false
	holder.BackgroundTransparency = 1
	holder.LayoutOrder = order
	holder.Size = UDim2.fromOffset(144, 74)
	holder.Parent = parent
	Cartoon.Burst(holder, Color3.fromRGB(255, 226, 90), 210, { ImageTransparency = 0.25, ZIndex = 1 })
	local body = Cartoon.Card(holder, Cartoon.PINK, { Size = UDim2.fromScale(1, 1), SliceScale = 0.44, ZIndex = 2 })
	body.Image = require(Shared.Config.Icons).Pre.Btn
	body.SliceCenter = Rect.new(60, 60, 196, 164)
	Cartoon.Alive(Cartoon.Icon(holder, "Store", 82, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 34, 0.5, -10), ZIndex = 4 }))
	Cartoon.Text(holder, "STORE", 23, {
		FontFace = Theme.Title,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, -4),
		Size = UDim2.fromOffset(74, 26),
		TextScaled = true,
		TextWrapped = false,
		ZIndex = 5,
	})
	Cartoon.Sticker(holder, "VIP", Cartoon.GOLD, 44, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 4), Rotation = 14, ZIndex = 7 })
	Cartoon.Shine(body, 3.2, 22)
	Cartoon.Bouncy(holder, 1.1)
	task.spawn(function()
		while holder.Parent do
			task.wait(6 + math.random() * 2)
			if holder.Parent and parent:IsA("GuiObject") and parent.Visible and root.Visible then
				holder.Rotation = -7
				TweenService:Create(holder, TweenInfo.new(0.7, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
			end
		end
	end)
	return holder
end

local launchFrame: Frame
local launchScale: UIScale


-- v153: only ONE red dot on the column at a time (the most useful one), so a dot means "tap me next"
-- instead of being wallpaper. The free crate first, then the daily prize, then pets.
local DOT_ORDER = { Crate = 1, Quests = 2, Nursery = 3 }
local dotFrames: { [string]: Frame } = {}
local dotWanted: { [string]: boolean } = {}
local function showDots()
	local best, bestRank = nil, math.huge
	for app, want in dotWanted do
		local rank = DOT_ORDER[app] or 9
		if want and rank < bestRank then
			best, bestRank = app, rank
		end
	end
	for app, dot in dotFrames do
		dot.Visible = app == best
	end
end
local function wantDot(app: string, want: boolean)
	if dotWanted[app] ~= want then
		dotWanted[app] = want
		showDots()
	end
end

local function buildLaunch()
	local Icons = require(ReplicatedStorage.Shared.Config.Icons)
	local frame = Instance.new("Frame")
	launchFrame = frame
	frame.Name = "Launch"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.new(0, 12, 0.45, 0)
	frame.Size = UDim2.fromOffset(148, 80 + 3 * 78)
	frame.Parent = root
	launchScale = Instance.new("UIScale")
	launchScale.Parent = frame
	-- v167: STORE on top, then two neat columns of candy tiles
	local Cartoon = require(script.Parent.Cartoon)
	for i, entry in LAUNCH do
		if entry.Big then
			local store = storeTile(frame, i)
			store.AnchorPoint = Vector2.new(0.5, 0.5)
			store.Position = UDim2.fromOffset(74, 37)
			store.Activated:Connect(function()
				HUD.OpenStore()
			end)
			continue
		end
		local tile = Cartoon.Button({
			Parent = frame,
			Name = entry.App,
			Text = entry.Label,
			Icon = entry.UiIcon or (if Icons.HasUI(entry.App) then entry.App else nil),
			Color = Cartoon.Colors[entry.App],
			LayoutOrder = i,
			Size = UDim2.fromOffset(68, 68),
			Vertical = true,
			IconSize = 46,
			TextSize = 14,
			Key = entry.Key,
			Bright = true,
		})
		tile.AnchorPoint = Vector2.new(0.5, 0.5)
		tile.Position = UDim2.fromOffset(36 + (i % 2) * 76, 80 + ((i - 2) // 2) * 78 + 41)
		if entry.Dot then
			local dot = Instance.new("Frame")
			dot.BackgroundColor3 = Theme.Accent
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.new(1, -4, 0, 4)
			dot.Size = UDim2.fromOffset(16, 16)
			dot.ZIndex = 4
			dot.BackgroundColor3 = Color3.fromRGB(255, 70, 60)
			dot.Parent = tile
			UIKit.Corner(dot, 8)
			UIKit.Stroke(dot, Color3.new(1, 1, 1), 2, 0)
			dot.Visible = false
			dotFrames[entry.App] = dot
			local function refresh()
				wantDot(entry.App, player:GetAttribute(entry.Dot) == true)
			end
			refresh()
			player:GetAttributeChangedSignal(entry.Dot):Connect(refresh)
		end
		if entry.Crate then
			-- v99 free supply crate: the label counts down, a red dot + bounce when it's ready
			local text: TextLabel? = nil
			for _, d in tile:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == entry.Label then
					text = d
				end
			end
			local dot = Instance.new("Frame")
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.new(1, -4, 0, 4)
			dot.Size = UDim2.fromOffset(16, 16)
			dot.ZIndex = 4
			dot.BackgroundColor3 = Color3.fromRGB(255, 70, 60)
			dot.Parent = tile
			UIKit.Corner(dot, 8)
			UIKit.Stroke(dot, Color3.new(1, 1, 1), 2, 0)
			dot.Visible = false
			dotFrames.Crate = dot
			task.spawn(function()
				local t = 0
				while tile.Parent do
					-- (v154: the next free thing: a playtime gift or the crate)
					local left = require(script.Parent.RetentionUI).NextLeft()
					local ready = left <= 0
					wantDot("Crate", ready)
					if text then
						if ready then
							text.Text = "FREE!"
						elseif left == math.huge then
							text.Text = entry.Label
						else
							local s = math.floor(left)
							text.Text = if s >= 3600 then string.format("%dh%02d", s // 3600, (s % 3600) // 60) else string.format("%d:%02d", s // 60, s % 60)
						end
					end
					t += 1
					if ready and t % 3 == 0 then
						tile.Rotation = -6
						TweenService:Create(tile, TweenInfo.new(0.5, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
					end
					task.wait(1)
				end
			end)
		end
		tile.Activated:Connect(function()
			if entry.Crate then
				require(script.Parent.RetentionUI).OpenCrate()
				return
			end
			if entry.App == "Quests" and player:GetAttribute("StreakClaimable") then
				require(script.Parent.DailyRewardsUI).Open()
				return
			end
			require(script.Parent.Tablet).Open(entry.App)
		end)
	end
end

-- Squad cards ----------------------------------------------------------------------------------------
local squad = {} :: any

local function buildSquad()
	local frame = Instance.new("Frame")
	frame.Name = "Squad"
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.new(0, 172, 0.32, 0)
	frame.Size = UDim2.fromOffset(170, 300)
	frame.Parent = root
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = frame
	squad.frame = frame
	squad.cards = {}
end

local function updateSquad()
	local seen = {}
	for _, other in Players:GetPlayers() do
		if other == player then
			continue
		end
		seen[other] = true
		local card = squad.cards[other]
		if not card then
			-- v141: a little clay card per friend: name + a chunky health bar
			local panel = UIKit.Panel({ Size = UDim2.fromOffset(170, 40), BackgroundTransparency = 0.12, Parent = squad.frame })
			local name = UIKit.Label({ Text = other.DisplayName, FontFace = Theme.Display, TextSize = 13, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 15), TextTruncate = Enum.TextTruncate.AtEnd, Parent = panel })
			local track = Instance.new("Frame")
			track.BackgroundColor3 = Color3.fromRGB(22, 25, 72)
			track.BorderSizePixel = 0
			track.Position = UDim2.fromOffset(10, 23)
			track.Size = UDim2.new(1, -20, 0, 9)
			track.Parent = panel
			UIKit.Corner(track, 5)
			UIKit.Stroke(track, UIKit.INK, 1.5, 0)
			local fill = Instance.new("Frame")
			fill.BorderSizePixel = 0
			fill.Size = UDim2.fromScale(1, 1)
			fill.Parent = track
			UIKit.Corner(fill, 5)
			card = { Panel = panel, Name = name, Fill = fill }
			squad.cards[other] = card
		end
		local humanoid = other.Character and other.Character:FindFirstChildOfClass("Humanoid")
		local frac = if humanoid and humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 0
		local downed = other.Character and other.Character:GetAttribute("Downed")
		card.Fill.Size = UDim2.fromScale(frac, 1)
		card.Fill.BackgroundColor3 = if downed then Theme.Danger else Color3.fromRGB(90, 215, 90)
		card.Name.Text = other.DisplayName .. (if downed then "  [DOWNED]" else "")
		card.Name.TextColor3 = if downed then Theme.Danger else Theme.Text
	end
	for p, card in squad.cards do
		if not seen[p] then
			card.Panel:Destroy()
			squad.cards[p] = nil
		end
	end
end

-- Kill feed ----------------------------------------------------------------------------------------------

local feedFrame: Frame

local function buildFeed()
	feedFrame = Instance.new("Frame")
	feedFrame.Name = "Feed"
	feedFrame.BackgroundTransparency = 1
	feedFrame.AnchorPoint = Vector2.new(1, 0.5)
	feedFrame.Position = UDim2.new(1, -16, 0.42, 0)
	feedFrame.Size = UDim2.fromOffset(320, 200)
	feedFrame.Parent = root
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Parent = feedFrame
end

function HUD.FeedEntry(text: string, color: Color3?)
	-- v150 phones: no kill feed. It sat in the middle of the screen and only repeated what the
	-- "+75 Coins" pickup toast already says.
	if HUD.Mobile then
		return
	end
	-- v141: chunky clay pills with ink-outlined text
	local entry = UIKit.Panel({ Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0.15, Parent = feedFrame })
	UIKit.Corner(entry, 14)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = entry
	UIKit.Label({ Text = text, FontFace = Theme.Display, TextSize = 14, TextColor3 = color or Theme.Text, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), Parent = entry })
	local entries = {}
	for _, c in feedFrame:GetChildren() do
		if c:IsA("Frame") then
			table.insert(entries, c)
		end
	end
	if #entries > 6 then
		entries[1]:Destroy()
	end
	task.delay(7, function()
		if entry.Parent then
			entry:Destroy()
		end
	end)
end

-- Threat border --------------------------------------------------------------------------------------------

local threatEdges: { Frame } = {}
local threatLevel = 0

local function buildThreat()
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = gui
	local specs = {
		{ UDim2.new(1, 0, 0, 60), UDim2.fromScale(0, 0), 90 },
		{ UDim2.new(1, 0, 0, 60), UDim2.new(0, 0, 1, -60), -90 },
		{ UDim2.new(0, 60, 1, 0), UDim2.fromScale(0, 0), 0 },
		{ UDim2.new(0, 60, 1, 0), UDim2.new(1, -60, 0, 0), 180 },
	}
	for _, s in specs do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.fromRGB(255, 70, 30)
		f.BackgroundTransparency = 1
		f.Size = s[1]
		f.Position = s[2]
		f.Parent = holder
		local g = Instance.new("UIGradient")
		g.Rotation = s[3]
		g.Transparency = NumberSequence.new(0, 1)
		g.Parent = f
		table.insert(threatEdges, f)
	end
end

local function updateThreat(dt: number)
	-- (v175: not in survival, where the fire's own sign tells it and the screen stays calm)
	local target = if require(Shared.Modules.Place).IsSurvival then 0 else player:GetAttribute("Threat") or 0
	threatLevel += (target - threatLevel) * math.min(1, dt * 3)
	local pulse = (math.sin(os.clock() * 5) + 1) / 2
	for _, e in threatEdges do
		e.BackgroundTransparency = 1 - threatLevel * (0.25 + 0.35 * pulse)
	end
end

-- Init --------------------------------------------------------------------------------------------------------

function HUD.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_HUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")

	root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui

	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)

	buildThreat()
	buildVitals()
	buildWeaponCard()
	buildQuickBar()
	HUD.SetBarPage("Guns", true)
	buildCompass()
	buildWallet()
	buildSquad()
	buildLaunch()
	buildFeed()

	-- v175: a survival run has its own quiet screen (UI/RunHud). The panels here keep working, out of sight
	if SURVIVAL then
		local away = Instance.new("Frame")
		away.Name = "Away"
		away.BackgroundTransparency = 1
		away.Size = UDim2.fromScale(1, 1)
		away.Visible = false
		away.Parent = root
		for _, name in { "Vitals", "WeaponCard", "QuickBar", "Compass", "Wallet", "Squad", "Launch", "Feed" } do
			local panel = root:FindFirstChild(name)
			if panel then
				panel.Parent = away
			end
		end
	end

	-- Small screens: shrink the whole HUD a bit.
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local quickScale = Instance.new("UIScale")
	quickScale.Parent = quick.group.Parent
	local quickBarFrame = quick.group.Parent :: Frame
	local walletScale = Instance.new("UIScale")
	walletScale.Parent = wallet.frame
	local walletLayout = wallet.frame:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	local feedLayout = feedFrame:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		local mobile = Device.IsMobile()
		HUD.Mobile = mobile
		-- shrink on small screens, grow a little on big monitors so nothing reads tiny
		-- (v163 PC: Device.HudScale, a size smaller than before; it used to grow up to 110 %)
		scale.Scale = if mobile then math.clamp(vp.Y / 610, 0.54, 1) else Device.HudScale()
		-- UIScale also scales the root itself, so size it 1/scale to keep it exactly screen-sized
		-- (otherwise bottom/right-anchored panels drift inwards or off-screen)
		root.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
		local s = scale.Scale
		if mobile then
			-- Phones / tablets: the bottom-left belongs to the move stick and the bottom-right to
			-- the action buttons (UI/MobileControls), so the info panels move to the top edge.
			local top = game:GetService("GuiService"):GetGuiInset().Y + 4
			vitals.frame.AnchorPoint = Vector2.new(0, 0)
			vitals.frame.Position = UDim2.fromOffset(8 / s, top / s)
			-- compass (center) and wallet (right) share one row: narrower compass + smaller wallet
			-- so there's always a gap between them, even on short phones
			COMPASS_W = 300
			compass.strip.Size = UDim2.fromOffset(COMPASS_W, 30)
			compass.strip.Position = UDim2.new(0.5, 0, 0, top / s)
			-- v150: no compass on phones (the top middle was dial + compass + Journey card stacked;
			-- the Journey arrow round the crosshair and the MAP already show the way)
			compass.strip.Visible = false
			wallet.frame.AnchorPoint = Vector2.new(1, 0)
			wallet.frame.Position = UDim2.new(1, -8 / s, 0, (top - 2) / s)
			walletLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
			walletScale.Scale = if vp.X / s < 1300 then 0.6 else 0.75
			quickScale.Scale = 0.56 -- (v112: 0.67; v149: a bit smaller, it took a tenth of the screen height)
			squad.frame.AnchorPoint = Vector2.new(0, 0)
			squad.frame.Position = UDim2.fromOffset(8 / s, (top + 150) / s) -- under the backpack
			-- kill feed: bottom-center, just above the loadout bar (between the stick and the buttons)
			feedFrame.AnchorPoint = Vector2.new(0.5, 1)
			feedFrame.Position = UDim2.new(0.5, 0, 1, -66 / s)
			feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			feedLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
		else
			vitals.frame.AnchorPoint = Vector2.new(0, 1)
			vitals.frame.Position = UDim2.new(0, 18, 1, -18)
			COMPASS_W = 460
			compass.strip.Visible = true
			compass.strip.Size = UDim2.fromOffset(COMPASS_W, 30)
			-- (v165: always under the day dial, which hangs below Roblox's own top bar)
			local inset = game:GetService("GuiService"):GetGuiInset().Y
			compass.strip.Position = UDim2.new(0.5, 0, 0, math.max(114, (inset + 4) / s + 66))
			wallet.frame.AnchorPoint = Vector2.new(0.5, 1)
			wallet.frame.Position = UDim2.new(0.5, 0, 1, -124)
			walletLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			walletScale.Scale = 1
			quickScale.Scale = 1
			squad.frame.AnchorPoint = Vector2.new(0, 0)
			squad.frame.Position = UDim2.new(0, 172, 0.32, 0)
			feedFrame.AnchorPoint = Vector2.new(1, 0.5)
			feedFrame.Position = UDim2.new(1, -16, 0.42, 0)
			feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
			feedLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
			-- v141: the launch column (big STORE tile on top) always fits between Roblox's top bar
			-- and the vitals: centred at 45% height when there's room, else pushed down and, on
			-- short windows, shrunk a little
			local colH = launchFrame.Size.Y.Offset * s
			-- (v164: starts under the Journey / tutorial card at the top-left, which reaches about
			-- 70 + 140 px x scale, plus room for the STORE tile's sun rays and VIP badge above it;
			-- it used to start at 64 and the STORE glow sat on the card)
			local topLimit = 70 + 140 * s + 34 * s
			local bottomLimit = vp.Y - (150 + 18 + 10) * s
			local k = math.clamp((bottomLimit - topLimit) / colH, 0.6, 1)
			local top = math.clamp(vp.Y * 0.45 - colH * k / 2, topLimit, math.max(topLimit, bottomLimit - colH * k))
			launchFrame.AnchorPoint = Vector2.zero
			launchFrame.Position = UDim2.fromOffset(12, top / s)
			launchScale.Scale = k

		end
		launchFrame.Visible = not mobile and not SURVIVAL -- the MENU / MAP buttons replace the side column
		wallet.frame.Visible = not SURVIVAL
		if SURVIVAL then
			quick.bag.Visible = false -- (v174: the sack bar of UI/RunUI is your bag there)
		end
		for _, slot in quick.slots do
			slot.Key.Visible = not mobile -- no number keys on a touch screen
		end
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	game:GetService("GuiService"):GetPropertyChangedSignal("TopbarInset"):Connect(rescale)

	for _, kind in { "Credits", "Amber", "FossilShards" } do
		player:GetAttributeChangedSignal(kind):Connect(function()
			onCurrencyChanged(kind)
		end)
	end
	ClientData.Changed:Connect(function(key)
		if key == "Classes" then
			updateClass()
		end
	end)
	updateClass()
	for _, attr in { "ExplorerLevel", "ExplorerXP", "ExplorerNeed" } do
		player:GetAttributeChangedSignal(attr):Connect(explorerChanged)
	end
	updateExplorer()

	State.Changed:Connect(function(key)
		if key == "Hotbar" or key == "ActiveSlot" or key == "BarPage" then
			HUD.PokeQuickBar()
			updateQuickBar()
		elseif key == "WeaponInfo" or key == "UltCharge" then
			updateWeaponCard()
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel and not State.DinoMode then
			HUD.PokeQuickBar()
		end
	end)
	-- E flips the quick bar (v109). E is also the interact key, so it only flips when nothing
	-- interactable is in front of you: no E prompt showing (doors, shops, revive, mining, digging,
	-- vehicles) and no sleeping dino to capture.
	local ePrompts: { [ProximityPrompt]: boolean } = {}
	local ProximityPromptService = game:GetService("ProximityPromptService")
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.KeyboardKeyCode == Enum.KeyCode.E then
			ePrompts[prompt] = true
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		ePrompts[prompt] = nil
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		local n = input.KeyCode.Value - Enum.KeyCode.One.Value + 1
		if n >= 1 and n <= 5 then
			HUD.PokeQuickBar()
		end
		if input.KeyCode == Enum.KeyCode.E and not processed and not SURVIVAL then
			for prompt in ePrompts do
				if not prompt.Parent or not prompt.Enabled then
					ePrompts[prompt] = nil
				end
			end
			if next(ePrompts) or State.CaptureAvailable or State.DinoMode or State.Vehicle ~= nil or State.InteractNear
				or State.TabletOpen or State.Cinematic or not root.Visible then
				return
			end
			task.spawn(HUD.SetBarPage, if State.BarPage == "Utility" then "Guns" else "Utility")
		end
	end)

	Net.Get("Feed").OnClientEvent:Connect(function(data)
		if type(data) == "table" and type(data.Text) == "string" then
			HUD.FeedEntry(data.Text, typeof(data.Color) == "Color3" and data.Color or nil)
		end
	end)

	updateQuickBar()
	updateWeaponCard()

	local slow = 0
	RunService.RenderStepped:Connect(function(dt)
		root.Visible = not State.Cinematic and not State.TabletOpen
		-- Dino Mode has its own hunger/ability panel
		-- (phones: ammo shows on the FIRE button and the ult charge on the ULT button instead)
		weapon.card.Visible = not State.DinoMode and not HUD.Mobile
		-- phones: the dino panel takes the top-left corner in Dino Mode
		-- v168: UI/DinoHud shows your dino's health (and its bar stands where the money strip is on PC)
		vitals.frame.Visible = not State.DinoMode
		-- drivers can't use items, so the loadout bar makes room for the vehicle panel
		local driving = State.Vehicle ~= nil and (function()
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			return hum ~= nil and hum.SeatPart ~= nil and hum.SeatPart:IsA("VehicleSeat")
		end)()
		quick.group.Parent.Visible = not State.DinoMode and not driving
		if not HUD.Mobile then
			wallet.frame.Position = if State.DinoMode then UDim2.new(0.5, 0, 1, 400) elseif driving then UDim2.new(0.5, 0, 1, -106) else UDim2.new(0.5, 0, 1, -124)
			quickBarFrame.Position = UDim2.new(0.5, 0, 1, -14)
		else
			-- v111 phones: the right-hand action buttons (RELOAD / AIM / FIRE) reach in toward the
			-- middle on short screens and used to cover the UTILITY arrow. Slide the bar left until
			-- the arrow clears them (but never into the move stick on the left).
			local mc = player.PlayerGui:FindFirstChild("PH_MobileControls")
			local limit = math.huge
			if mc then
				for _, name in { "Reload", "Aim", "Fire" } do
					local b = mc:FindFirstChild(name)
					if b and b:IsA("GuiObject") and b.Visible and b.AbsoluteSize.X > 0 then
						limit = math.min(limit, b.AbsolutePosition.X)
					end
				end
			end
			local flip = quickBarFrame:FindFirstChild("FlipBar") :: GuiObject?
			local bag = quickBarFrame:FindFirstChild("Backpack") :: GuiObject?
			local vpX = workspace.CurrentCamera.ViewportSize.X
			local centre = vpX / 2
			if flip and bag and limit < math.huge then
				local barMid = quickBarFrame.AbsolutePosition.X + quickBarFrame.AbsoluteSize.X / 2
				local rightReach = flip.AbsolutePosition.X + flip.AbsoluteSize.X - barMid
				local leftReach = barMid - bag.AbsolutePosition.X
				centre = math.min(centre, limit - 8 - rightReach)
				centre = math.max(centre, vpX * 0.16 + leftReach) -- the move stick lives left of ~16%
			end
			local s = root:FindFirstChildOfClass("UIScale")
			local k = if s then s.Scale else 1
			quickBarFrame.Position = UDim2.new(0, centre / k, 1, -14)
		end
		updateVitals(dt)
		if weapon.card.Visible then
			updateUltMeter()
		end
		updateWallet(dt)
		updateThreat(dt)
		-- quick bar fades out 2.5 s after the last interaction
		if quick.lastActivity > 0 and os.clock() - quick.lastActivity > 2.5 then
			quick.lastActivity = 0
			TweenService:Create(quick.group, TweenInfo.new(0.6), { GroupTransparency = 0.05 }):Play()
		end
		slow += dt
		if slow > 0.05 then
			slow = 0
			updateCompass()
			updateSquad()
			updateWeaponCard()
		end
	end)
end

return HUD
