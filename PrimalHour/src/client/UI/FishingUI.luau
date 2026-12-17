-- FishingUI (v107): everything you see while fishing.
--   * a FISH button (or B) when you face water / lava and have a rod
--   * the bite alert: HOOK IT! (click / tap / Space / B, quick!)
--   * the reel minigame: hold to lift the green catch bar and keep the fish inside it until the
--     progress meter fills. Let it slip too long and it gets away.
--   * the catch card: a big picture of what you caught.
-- Server side: FishingService (Fishing remote). Rod / bobber / line animation: PlayerPoseController.

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Fishing = require(Shared.Config.Fishing)
local FishModels = require(Shared.Modules.FishModels)
local Icons = require(Shared.Config.Icons)
local Loot = require(Shared.Config.Loot)
local Net = require(Shared.Modules.Net)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local State = require(Controllers.State)
local Cartoon = require(UI.Cartoon)
local UIKit = require(UI.UIKit)

local player = Players.LocalPlayer

local FishingUI = {}

local RARITY_COLOR = {
	Junk = Color3.fromRGB(140, 130, 120),
	Common = Color3.fromRGB(175, 185, 195),
	Uncommon = Color3.fromRGB(90, 190, 90),
	Rare = Color3.fromRGB(60, 140, 240),
	Epic = Color3.fromRGB(170, 90, 240),
	Legendary = Color3.fromRGB(245, 180, 30),
	Mythic = Color3.fromRGB(240, 60, 80),
	Rebirth = Color3.fromRGB(70, 235, 255),
	Material = Color3.fromRGB(90, 180, 220),
}
-- v141: pale colours go darker on the glossy cards so the white letters still read
local function cardTone(color: Color3): Color3
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, s, math.min(v, if s < 0.3 then 0.55 else 0.82))
end

local WATER = Color3.fromRGB(45, 120, 195)
local LAVA = Color3.fromRGB(200, 70, 25)
local HIGH = Enum.ContextActionPriority.High.Value + 50

local gui: ScreenGui
local pill: TextButton
local pillText: TextLabel
local pillIcon: ImageLabel
local message: TextLabel
local layout: () -> () = function() end
local baseScale = 1

-- v112: the bite alert and catch card pop to this size (smaller on phones)
local function popScale(): number
	if require(script.Parent.Parent.Controllers.Device).IsMobile() then
		return math.clamp(workspace.CurrentCamera.ViewportSize.Y / 520, 0.62, 1)
	end
	return 1
end
local castTarget: Vector3? = nil
local castZone: string? = nil
local busy = false -- a request is in flight
local state = "Idle" -- Idle | Fishing | Bite | Reel
local reel: any = nil
local biteUi: Frame? = nil

local function sfx(name: string, pitch: number?, vol: number?)
	pcall(function()
		require(Controllers.SfxController).Fx(name, nil, vol or 1, pitch or 1)
	end)
end

local function invoke(action: string, arg: any?)
	local ok, res = pcall(function()
		return Net.Get("Fishing"):InvokeServer(action, arg)
	end)
	if not ok or type(res) ~= "table" then
		return { Ok = false, Message = "Try again." }
	end
	return res
end

local function fishing()
	return ClientData.Get("Fishing") or {}
end

local function rodDef()
	local f = fishing()
	return f.Rod and Fishing.Rods[f.Rod], f.Rod
end

local function holdingRod(): boolean
	local c = player.Character
	return c ~= nil and c:GetAttribute("Equipped") == "FishingRod"
end

local function say(text: string, color: Color3?, seconds: number?)
	message.Text = text
	message.TextColor3 = color or Color3.new(1, 1, 1)
	message.TextTransparency = 0
	message.TextStrokeTransparency = 0
	local token = os.clock()
	message:SetAttribute("Token", token)
	task.delay(seconds or 3, function()
		if message:GetAttribute("Token") == token then
			TweenService:Create(message, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function uiBurst(parent: GuiObject, at: UDim2, colors: { Color3 }, n: number, spread: number?)
	for _ = 1, n do
		local s = math.random(6, 13)
		local p = Instance.new("Frame")
		p.BorderSizePixel = 0
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Position = at
		p.Size = UDim2.fromOffset(s, s)
		p.BackgroundColor3 = colors[math.random(1, #colors)]
		p.Rotation = math.random(0, 90)
		p.ZIndex = 30
		p.Parent = parent
		local a = math.random() * math.pi * 2
		local d = math.random(50, spread or 160)
		TweenService:Create(p, TweenInfo.new(0.6 + math.random() * 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = at + UDim2.fromOffset(math.cos(a) * d, math.sin(a) * d + 40),
			BackgroundTransparency = 1,
			Rotation = math.random(-300, 300),
		}):Play()
		Debris:AddItem(p, 1.1)
	end
end

-- Where would a cast land? Looks ahead of the camera (flat) for water / lava.
-- Returns target, zone, near (false, or the zone of the water / lava close by).
local function findCast(root: BasePart): (Vector3?, string?, any)
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.LookVector
	local dir = Vector3.new(look.X, 0, look.Z)
	if dir.Magnitude < 0.1 then
		dir = root.CFrame.LookVector
	end
	dir = dir.Unit
	local origin = root.Position
	for d = Fishing.CastRange.Min, Fishing.CastRange.Max, 1.5 do
		local p = origin + dir * d
		local zone = Fishing.ZoneAt(p.X, p.Z)
		if zone then
			-- land a little further in, if it's still water there
			local further = p + dir * 4
			if Fishing.ZoneAt(further.X, further.Z) == zone and d + 4 <= Fishing.CastRange.Max then
				p = further
			end
			return p, zone, true
		end
	end
	-- not facing it, but is water close by? (hint: turn around)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local p = origin + Vector3.new(math.cos(a), 0, math.sin(a)) * 12
		local z = Fishing.ZoneAt(p.X, p.Z)
		if z then
			return nil, nil, z
		end
	end
	return nil, nil, false
end

-- Bite alert ---------------------------------------------------------------------------------------

local startReel

local function clearBite()
	ContextActionService:UnbindAction("PH_FishHook")
	if biteUi then
		biteUi:Destroy()
		biteUi = nil
	end
end

local function hook()
	if state ~= "Bite" or busy then
		return
	end
	busy = true
	clearBite()
	local res = invoke("Hook")
	busy = false
	if res.Ok then
		sfx("GrappleLatch", 1.1)
		startReel(res)
	else
		state = "Fishing"
		say(res.Message or "Too slow!", Color3.fromRGB(255, 170, 150))
	end
end

local function showBite(info)
	state = "Bite"
	clearBite()
	sfx("DigPerfect", 1.3, 1)
	local rarity = type(info) == "table" and info.Rarity or "Common"
	local color = RARITY_COLOR[rarity] or RARITY_COLOR.Common
	local holder = Instance.new("Frame")
	holder.Name = "Bite"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.36)
	holder.Size = UDim2.fromOffset(320, 150)
	holder.Parent = gui
	biteUi = holder
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = holder
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = popScale() }):Play()

	local bang = Cartoon.Text(holder, "!", 96, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -20), Size = UDim2.fromOffset(80, 90), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(255, 230, 80), ZIndex = 5 })
	local btn = Instance.new("TextButton")
	btn.Text = ""
	btn.BackgroundTransparency = 1
	btn.AnchorPoint = Vector2.new(0.5, 1)
	btn.Position = UDim2.fromScale(0.5, 1)
	btn.Size = UDim2.fromOffset(300, 64)
	btn.Parent = holder
	-- v141: a glossy card button in the bite's rarity colour, the words in the title font
	Cartoon.Card(btn, cardTone(color), { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.36 })
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	Cartoon.Text(btn, if touch then "HOOK IT!  TAP!" else "HOOK IT!  CLICK / SPACE", 24, { FontFace = Cartoon.Title, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
	btn.Activated:Connect(hook)
	-- timer strip
	local bar = Instance.new("Frame")
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = Color3.fromRGB(255, 230, 80)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 1, 6)
	bar.Size = UDim2.fromOffset(260, 8)
	bar.Parent = holder
	UIKit.Corner(bar, 4)
	UIKit.Stroke(bar, Cartoon.INK, 2, 0)
	local window = type(info) == "table" and tonumber(info.Window) or Fishing.HookWindow
	TweenService:Create(bar, TweenInfo.new(window, Enum.EasingStyle.Linear), { Size = UDim2.fromOffset(0, 8) }):Play()
	-- wiggle
	task.spawn(function()
		local t0 = os.clock()
		while biteUi == holder do
			local t = os.clock() - t0
			holder.Rotation = math.sin(t * 30) * 4
			bang.Rotation = math.sin(t * 22) * 12
			task.wait()
		end
	end)
	ContextActionService:BindActionAtPriority("PH_FishHook", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			task.spawn(hook)
		end
		return Enum.ContextActionResult.Sink
	end, false, HIGH, Enum.UserInputType.MouseButton1, Enum.KeyCode.Space, Enum.KeyCode.B, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2)
	if rarity == "Legendary" or rarity == "Mythic" or rarity == "Epic" then
		say(`Something {string.upper(rarity)} is biting!`, color, 2)
	end
end

-- Catch card ---------------------------------------------------------------------------------------

local function catchCard(c)
	local color = RARITY_COLOR[c.Rarity] or RARITY_COLOR.Common
	local card = Instance.new("Frame")
	card.BackgroundTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.33)
	card.Size = UDim2.fromOffset(440, 170)
	card.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = card
	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = popScale() }):Play()
	-- v141: a glossy card in the catch's rarity colour, sun rays behind the picture and a shine
	local slab = Cartoon.Card(card, cardTone(color), { Name = "Slab", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(1, -60, 0, 146), SliceScale = 0.5 })
	Cartoon.Burst(card, color:Lerp(Color3.new(1, 1, 1), 0.5), 210, { Position = UDim2.new(0, 60, 0.5, 0), ImageTransparency = 0.45 })
	Cartoon.Shine(slab, 2.4, 26)
	local medal, icon = Cartoon.ItemMedal(card, 140, if c.Golden then Color3.fromRGB(255, 200, 50) else color, c.Id)
	medal.AnchorPoint = Vector2.new(0, 0.5)
	medal.Position = UDim2.new(0, -10, 0.5, 0)
	TweenService:Create(icon, TweenInfo.new(0.6, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	icon.Rotation = -40
	-- v159: a fish shows up as itself: the real 3D fish turning in the medal, at the size it came up
	if c.Kind == "Fish" and FishModels.Has(c.Id) then
		icon.Visible = false
		local vp = Instance.new("ViewportFrame")
		vp.BackgroundTransparency = 1
		vp.AnchorPoint = Vector2.new(0.5, 0.5)
		vp.Position = UDim2.fromScale(0.5, 0.5)
		vp.Size = UDim2.fromScale(1.15, 1.15)
		vp.ZIndex = (icon.ZIndex or 3) + 1
		vp.Ambient = Color3.fromRGB(170, 170, 170)
		vp.LightColor = Color3.fromRGB(255, 255, 255)
		vp.LightDirection = Vector3.new(-1, -1.4, -0.6)
		vp.Parent = medal
		local model = FishModels.Build(c.Id, { Size = c.Size, Golden = c.Golden })
		model.Parent = vp
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		cam.Parent = vp
		vp.CurrentCamera = cam
		local cf, ext = model:GetBoundingBox()
		-- (a fixed-ish frame, so a tiny minnow looks small and a trophy sturgeon fills the medal)
		local reach = math.max(ext.Magnitude, 3.2) * 1.05
		local centre = cf.Position
		local spin = 0
		local conn
		conn = RunService.RenderStepped:Connect(function(dt)
			if not vp.Parent then
				conn:Disconnect()
				return
			end
			spin += dt * 1.1
			local dir = Vector3.new(math.cos(spin), 0.35, math.sin(spin)).Unit
			cam.CFrame = CFrame.lookAt(centre + dir * reach * 1.9, centre)
		end)
	end
	Cartoon.Text(card, "YOU CAUGHT", 16, { Position = UDim2.fromOffset(140, 20), Size = UDim2.new(1, -150, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 240, 200), ZIndex = 3 })
	local amount = if (c.Amount or 1) > 1 then ` x{c.Amount}` else ""
	Cartoon.Text(card, string.upper(c.Name or c.Id) .. amount, 30, { FontFace = Cartoon.Title, Position = UDim2.fromOffset(140, 38), Size = UDim2.new(1, -150, 0, 36), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	local sub
	if c.Kind == "Fish" then
		local def = Fishing.Fish[c.Id]
		-- v159: its weight and size, GOLDEN / TROPHY / NEW / RECORD
		local bits = {}
		if c.Kg then
			local word = Fishing.SizeWord(c.Size or 1)
			table.insert(bits, (if word ~= "" then word .. " " else "") .. Fishing.KgText(c.Kg))
		end
		table.insert(bits, if def.Rarity == "Junk" then `junk, sells for {def.Price} CR` else `{string.upper(def.Rarity)} · sells for {def.Price} CR`)
		sub = table.concat(bits, "  ·  ")
		local tags = {}
		if c.Golden then
			table.insert(tags, "GOLDEN FISH! +AMBER")
		end
		if c.NewSpecies then
			table.insert(tags, `NEW IN YOUR FISH BOOK! +{c.NewSpecies.Credits or 0} CR`)
		elseif c.Record then
			table.insert(tags, "NEW RECORD! Your biggest one yet")
		end
		if c.Trophy then
			table.insert(tags, `TROPHY BONUS +{c.Trophy} CR`)
		end
		if #tags > 0 then
			local tag = Cartoon.Text(card, table.concat(tags, "   "), 15, { FontFace = Cartoon.Title, Position = UDim2.fromOffset(140, 124), Size = UDim2.new(1, -156, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 220, 90), ZIndex = 3 })
			tag.TextScaled = true
		end
	elseif c.Kind == "Material" then
		local m = Loot.Materials[c.Id]
		sub = if m and m.Boss then "WOW! A night-boss material!" else "Crafting material for rods + armour"
	elseif c.Kind == "Gun" then
		sub = `{string.upper(c.Rarity)} GUN! It's in your Armory!`
	else
		sub = "Sunken treasure! Credits inside!"
	end
	Cartoon.Text(card, sub, 15, { Position = UDim2.fromOffset(140, 78), Size = UDim2.new(1, -150, 0, 34), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 3 })
	uiBurst(gui, UDim2.fromScale(0.5, 0.33), { color, Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 230, 90) }, if c.Rarity == "Mythic" or c.Rarity == "Legendary" then 60 else 24, 260)
	if c.Rarity == "Mythic" or c.Rarity == "Legendary" or c.Rarity == "Epic" or c.Kind == "Gun" then
		sfx("RareDrop", 1, 1)
	else
		sfx("Reward", 1.15, 0.9)
	end
	task.delay(2.8, function()
		TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		task.wait(0.32)
		card:Destroy()
	end)
end

-- Reel minigame ------------------------------------------------------------------------------------

local function endReel()
	ContextActionService:UnbindAction("PH_FishReel")
	State.SetMouseFree("Fishing", false)
	task.delay(0.15, function()
		require(UI.Focus).Exit("Fishing")
	end)
	if reel then
		reel.Conn:Disconnect()
		if reel.TouchA then
			reel.TouchA:Disconnect()
			reel.TouchB:Disconnect()
		end
		local panel = reel.Panel
		reel = nil
		TweenService:Create(panel, TweenInfo.new(0.25), { Position = panel.Position + UDim2.fromOffset(0, 40) }):Play()
		task.delay(0.25, function()
			panel:Destroy()
		end)
	end
end

local function finishReel(won: boolean)
	if not reel or reel.Done then
		return
	end
	reel.Done = true
	if won then
		sfx("DigComplete", 1.1)
		local res = invoke("Land")
		endReel()
		state = "Idle"
		if res.Ok and res.Catch then
			catchCard(res.Catch)
		else
			say(res.Message or "It got away!", Color3.fromRGB(255, 170, 150))
		end
	else
		sfx("DigFail", 1)
		invoke("Lose")
		endReel()
		state = "Idle"
		say("It got away! Press B to cast again.", Color3.fromRGB(255, 170, 150), 3)
	end
end

startReel = function(info)
	state = "Reel"
	State.SetMouseFree("Fishing", true)
	-- v114: the reel takes the whole screen; everything else fades away until it's over
	require(UI.Focus).Enter("Fishing", { PH_Fishing = true })
	local zone = info.Zone or "Water"
	-- v110: squashed so even the wildest fish stays winnable for younger players
	local raw = math.clamp(tonumber(info.Difficulty) or 1, 0.5, 7)
	local diff = if raw > 3 then 3 + (raw - 3) * 0.5 else raw
	local rodReel = tonumber(info.Reel) or 1
	local rarity = info.Rarity or "Common"
	local rcol = RARITY_COLOR[rarity] or RARITY_COLOR.Common
	local theme = if zone == "Lava" then LAVA else WATER

	local panel = Instance.new("Frame")
	panel.Name = "Reel"
	panel.BackgroundTransparency = 1
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	-- phones: just right of the crosshair, clear of the FIRE / JUMP buttons (any finger reels there)
	local mobilePanel = require(Controllers.Device).IsMobile()
	local panelX = if mobilePanel then 40 else 250
	panel.Position = UDim2.new(0.5, panelX, 0.5, 30)
	panel.Size = UDim2.fromOffset(190, 470)
	panel.Parent = gui
	local uiScale = Instance.new("UIScale")
	local vpY = workspace.CurrentCamera.ViewportSize.Y - game:GetService("GuiService"):GetGuiInset().Y
	uiScale.Scale = if mobilePanel then math.clamp(vpY * 0.86 / 470, 0.45, 1) else math.clamp(vpY / 900, 0.62, 1.1)
	uiScale.Parent = panel
	TweenService:Create(panel, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, panelX, 0.5, 0) }):Play()

	local slab = Cartoon.Slab(panel, theme, 0.5)
	slab.Size = UDim2.new(1, 0, 0, 400)
	Cartoon.Text(panel, if rarity == "Material" then "SOMETHING SHINY!" else `{string.upper(rarity)} BITE!`, 18, { Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = rcol:Lerp(Color3.new(1, 1, 1), 0.35), ZIndex = 4 })

	-- the water column
	local TRACK_H = 330
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BorderSizePixel = 0
	track.BackgroundColor3 = theme:Lerp(Color3.new(0, 0, 0), 0.45)
	track.Position = UDim2.fromOffset(28, 44)
	track.Size = UDim2.fromOffset(84, TRACK_H)
	track.ClipsDescendants = true
	track.ZIndex = 3
	track.Parent = panel
	UIKit.Corner(track, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Cartoon.INK
	stroke.Thickness = 3
	stroke.Parent = track
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(theme:Lerp(Color3.new(1, 1, 1), 0.2), theme:Lerp(Color3.new(0, 0, 0), 0.55))
	g.Parent = track

	local zoneH = math.clamp((0.34 - diff * 0.022) * rodReel, 0.2, 0.46)
	local bar = Instance.new("Frame")
	bar.Name = "CatchBar"
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = Color3.fromRGB(120, 230, 110)
	bar.BackgroundTransparency = 0.25
	bar.Size = UDim2.new(1, -8, zoneH, 0)
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.ZIndex = 4
	bar.Parent = track
	UIKit.Corner(bar, 10)
	local barStroke = Instance.new("UIStroke")
	barStroke.Color = Color3.new(1, 1, 1)
	barStroke.Thickness = 2.5
	barStroke.Parent = bar

	local fishImg = Instance.new("ImageLabel")
	fishImg.Name = "Fish"
	fishImg.BackgroundTransparency = 1
	fishImg.AnchorPoint = Vector2.new(0.5, 0.5)
	fishImg.Size = UDim2.fromOffset(56, 56)
	fishImg.ZIndex = 6
	Icons.ItemImage(fishImg, if zone == "Lava" then "EmberMinnow" else "PebbleMinnow")
	fishImg.ImageColor3 = rcol:Lerp(Color3.new(0, 0, 0), 0.55) -- a mystery silhouette in its rarity colour
	fishImg.Parent = track
	local glow = Instance.new("Frame")
	glow.BorderSizePixel = 0
	glow.BackgroundColor3 = rcol
	glow.BackgroundTransparency = 0.45
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(0.75, 0.75)
	glow.ZIndex = 5
	glow.Parent = fishImg
	UIKit.Corner(glow, 30)

	-- progress meter
	local meter = Instance.new("Frame")
	meter.BorderSizePixel = 0
	meter.BackgroundColor3 = Cartoon.INK
	meter.Position = UDim2.fromOffset(124, 44)
	meter.Size = UDim2.fromOffset(28, TRACK_H)
	meter.ZIndex = 3
	meter.Parent = panel
	UIKit.Corner(meter, 10)
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(1, 0.3)
	fill.ZIndex = 4
	fill.Parent = meter
	UIKit.Corner(fill, 10)
	local reelIcon = Instance.new("ImageLabel")
	reelIcon.BackgroundTransparency = 1
	reelIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	reelIcon.Position = UDim2.new(0, 138, 0, TRACK_H + 66)
	reelIcon.Size = UDim2.fromOffset(46, 46)
	reelIcon.ZIndex = 5
	Icons.ItemImage(reelIcon, if zone == "Lava" then "LavaFishing" else "Fishing")
	reelIcon.Parent = panel

	-- HOLD button (mouse / touch); keys work too
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local hold = Instance.new("TextButton")
	hold.Name = "Hold"
	hold.Text = ""
	hold.BackgroundTransparency = 1
	hold.AnchorPoint = Vector2.new(0.5, 0)
	hold.Position = UDim2.new(0.5, 0, 0, 410)
	hold.Size = UDim2.fromOffset(200, 56)
	hold.Parent = panel
	-- v141: a glossy green card button
	local holdSlab = Cartoon.Card(hold, Color3.fromRGB(90, 180, 80), { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.34 })
	Cartoon.Text(hold, if touch then "HOLD TO REEL" else "HOLD CLICK / SPACE", 18, { FontFace = Cartoon.Title, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })

	local r = {
		Panel = panel,
		Done = false,
		Holding = false,
		HoldBtn = false,
		Touches = 0,
		-- the catch bar starts right on the fish, so nobody loses in the first second
		ZonePos = math.max(0, 0.4 - zoneH / 2),
		ZoneVel = 0,
		Fish = 0.4,
		FishVel = 0,
		FishTarget = 0.4,
		NextMove = os.clock() + 0.8,
		Progress = 0.35,
		Started = os.clock(),
		LastBubble = 0,
	}
	reel = r

	hold.MouseButton1Down:Connect(function()
		r.HoldBtn = true
	end)
	hold.MouseButton1Up:Connect(function()
		r.HoldBtn = false
	end)
	hold.MouseLeave:Connect(function()
		r.HoldBtn = false
	end)
	-- any finger held anywhere also reels (phones)
	r.TouchA = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			r.Touches += 1
		end
	end)
	r.TouchB = UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			r.Touches = math.max(0, r.Touches - 1)
		end
	end)
	ContextActionService:BindActionAtPriority("PH_FishReel", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			r.Holding = true
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			r.Holding = false
		end
		return Enum.ContextActionResult.Sink
	end, false, HIGH, Enum.UserInputType.MouseButton1, Enum.KeyCode.Space, Enum.KeyCode.B, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2, Enum.KeyCode.Up, Enum.KeyCode.W)

	local fishSpeed = 0.28 + diff * 0.08
	r.Conn = RunService.RenderStepped:Connect(function(dt)
		if r.Done then
			return
		end
		dt = math.min(dt, 0.05)
		local now = os.clock()
		-- your catch bar: hold to rise, let go to sink
		local holding = r.Holding or r.HoldBtn or r.Touches > 0
		r.ZoneVel = math.clamp(r.ZoneVel + (if holding then 3.0 else -2.6) * dt, -1.4, 1.4)
		r.ZonePos += r.ZoneVel * dt
		if r.ZonePos < 0 then
			r.ZonePos = 0
			r.ZoneVel = math.abs(r.ZoneVel) * 0.25
		elseif r.ZonePos > 1 - zoneH then
			r.ZonePos = 1 - zoneH
			r.ZoneVel = -math.abs(r.ZoneVel) * 0.25
		end
		-- the fish darts around
		-- the closer you are to landing it, the more tired the fish gets (slower, calmer)
		local tired = 1 - math.clamp(r.Progress, 0, 1) * 0.45
		if now >= r.NextMove then
			local dart = math.random() < diff * 0.04 * tired
			r.FishTarget = math.clamp(if dart then (if r.Fish > 0.5 then 0.12 else 0.88) else r.Fish + (math.random() - 0.5) * 0.7, 0.06, 0.94)
			r.NextMove = now + (math.random() * 1.1 + 0.6) / ((1 + diff * 0.1) * tired)
			if dart then
				r.FishVel *= 1.5
			end
		end
		local want = (r.FishTarget - r.Fish) * (2 + diff * 0.45)
		r.FishVel += (want - r.FishVel) * math.min(1, dt * 4)
		r.FishVel = math.clamp(r.FishVel, -fishSpeed * 2 * tired, fishSpeed * 2 * tired)
		r.Fish = math.clamp(r.Fish + r.FishVel * dt, 0.03, 0.97)
		local inside = r.Fish >= r.ZonePos and r.Fish <= r.ZonePos + zoneH
		-- kid-friendly: a short grace period, and slipping drains slower than catching fills
		local grace = now - r.Started < 1.5
		r.Progress += (if inside then 0.3 elseif grace then 0 else -(0.07 + diff * 0.012)) * dt
		-- draw
		bar.Position = UDim2.new(0.5, 0, 1 - r.ZonePos, 0)
		bar.BackgroundColor3 = if inside then Color3.fromRGB(150, 255, 130) else Color3.fromRGB(110, 200, 100)
		barStroke.Color = if inside then Color3.fromRGB(255, 255, 160) else Color3.new(1, 1, 1)
		fishImg.Position = UDim2.new(0.5, math.sin(now * 14) * 3, 1 - r.Fish, 0)
		fishImg.Rotation = math.clamp(-r.FishVel * 40, -35, 35)
		local k = math.clamp(r.Progress, 0, 1)
		fill.Size = UDim2.fromScale(1, k)
		fill.BackgroundColor3 = Color3.fromRGB(240, 70, 60):Lerp(Color3.fromRGB(255, 210, 60), math.min(1, k * 2)):Lerp(Color3.fromRGB(110, 230, 90), math.max(0, k * 2 - 1))
		holdSlab.ImageColor3 = if holding then Color3.fromRGB(130, 230, 110) else Color3.fromRGB(90, 180, 80)
		reelIcon.Rotation += (if holding then 540 else 90) * dt
		if inside and now - r.LastBubble > 0.15 then
			r.LastBubble = now
			uiBurst(track, UDim2.new(0.5, 0, 1 - r.Fish, 0), { Color3.fromRGB(220, 245, 255), Color3.fromRGB(150, 220, 255) }, 2, 60)
		end
		if r.Progress >= 1 then
			task.spawn(finishReel, true)
		elseif r.Progress <= 0 or now - r.Started > Fishing.MaxReelTime - 3 then
			task.spawn(finishReel, false)
		end
	end)
end

-- Cast / stop --------------------------------------------------------------------------------------

local function cast()
	if busy then
		return
	end
	if state == "Bite" then
		hook()
		return
	end
	if state == "Fishing" then
		busy = true
		invoke("Stop")
		busy = false
		state = "Idle"
		return
	end
	if state ~= "Idle" then
		return
	end
	local rod = rodDef()
	if not rod then
		say("You need a fishing rod! Get one at the Fishing Hut by the Shipwreck Bay camp.", Color3.fromRGB(255, 210, 120), 4)
		return
	end
	if not castTarget then
		say("Face the water (or lava) to cast!", Color3.fromRGB(255, 210, 120))
		return
	end
	if castZone == "Lava" and not rod.Heatproof then
		say(`Your {rod.Name} would burn up! Lava needs a HEATPROOF rod (Obsidian Rod or better).`, Color3.fromRGB(255, 150, 90), 4)
		return
	end
	-- v114: the rod has to be in your hands (utility bar). Tapping the pill takes it out.
	if not holdingRod() then
		busy = true
		local slot = require(UI.Loadout).Equip("FishingRod", { Hold = true, Quiet = true })
		busy = false
		if slot then
			sfx("UiClick", 1.1, 0.6)
			say("Rod out! Now cast it (tap FISH, press B or click).", Color3.fromRGB(180, 230, 255), 3)
		end
		return
	end
	busy = true
	local res = invoke("Cast", castTarget)
	busy = false
	if res.Ok then
		state = "Fishing"
	else
		say(res.Message or "Can't fish here.", Color3.fromRGB(255, 190, 150), 3.5)
	end
end

-- Cancel (v110): a big red button whenever you're fishing, waiting or reeling.
local cancelBtn: TextButton

local function cancelFishing()
	if busy then
		return
	end
	if state == "Reel" then
		if reel and not reel.Done then
			reel.Done = true
			invoke("Lose")
			endReel()
		end
		state = "Idle"
		say("You let it go.", Color3.fromRGB(255, 220, 160), 2)
	elseif state == "Fishing" or state == "Bite" then
		busy = true
		clearBite()
		invoke("Stop")
		busy = false
		state = "Idle"
		say("Fishing cancelled.", Color3.fromRGB(255, 220, 160), 2)
	end
end

-- Pill (FISH button / status) ----------------------------------------------------------------------

local function refreshPill()
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local show, text, icon, color = false, "", "Fishing", WATER
	if state == "Fishing" or state == "Bite" then
		show = true
		text = if state == "Bite" then "HOOK IT!" else "WAITING FOR A BITE..."
		icon = if c and c:GetAttribute("FishZone") == "Lava" then "LavaFishing" else "Fishing"
		color = if icon == "LavaFishing" then LAVA else WATER
		castTarget = nil
	elseif state == "Idle" and c and root and hum and hum.Health > 0 and not c:GetAttribute("IsDino") and not c:GetAttribute("Downed")
		and not hum.SeatPart and c:GetAttribute("Action") == nil and not State.TabletOpen then
		local target, zone, near = findCast(root)
		castTarget, castZone = target, zone
		local rod = rodDef()
		if target then
			show = true
			icon = if zone == "Lava" then "LavaFishing" else "Fishing"
			color = if zone == "Lava" then LAVA else WATER
			if not rod then
				text, color = "NEED A ROD (FISHING HUT)", Color3.fromRGB(120, 110, 100)
			elseif zone == "Lava" and not rod.Heatproof then
				text, color = "NEED A HEATPROOF ROD", Color3.fromRGB(120, 110, 100)
			elseif not holdingRod() then
				text = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "TAP: TAKE OUT ROD" else "TAKE OUT ROD  [B]"
			else
				text = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "TAP TO FISH" else "FISH  [B]"
			end
		elseif near and rod then
			local lava = near == "Lava"
			show, text = true, if lava then "FACE THE LAVA TO FISH" else "FACE THE WATER TO FISH"
			icon = if lava then "LavaFishing" else "Fishing"
			color = if lava then Color3.fromRGB(140, 80, 60) else Color3.fromRGB(80, 110, 140)
		end
	end
	if state == "Reel" then
		show = false
	end
	pill.Visible = show
	if show then
		pillText.Text = text
		Icons.ItemImage(pillIcon, icon)
		local slab = pill:FindFirstChild("Slab") :: ImageLabel?
		if slab then
			slab.ImageColor3 = color
		end
	end
end

function FishingUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Fishing"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 33
	gui.IgnoreGuiInset = false
	gui.Parent = player:WaitForChild("PlayerGui")

	pill = Instance.new("TextButton")
	pill.Name = "FishButton"
	pill.Text = ""
	pill.AutoButtonColor = false
	pill.BackgroundTransparency = 1
	pill.AnchorPoint = Vector2.new(0.5, 1)
	pill.Position = UDim2.new(0.5, 0, 1, -170)
	pill.Size = UDim2.fromOffset(300, 54)
	pill.Visible = false
	pill.Parent = gui
	-- v141: a glossy card like the HUD's buttons (its colour follows water / lava / need a rod)
	Cartoon.Card(pill, WATER, { Name = "Slab", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(1, -24, 0, 46), SliceScale = 0.3 })
	local medal, icon = Cartoon.ItemMedal(pill, 58, WATER, "Fishing")
	medal.AnchorPoint = Vector2.new(0, 0.5)
	medal.Position = UDim2.new(0, -6, 0.5, 0)
	pillIcon = icon
	pillText = Cartoon.Text(pill, "FISH [B]", 17, { Position = UDim2.fromOffset(58, 0), Size = UDim2.new(1, -66, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
	pill.Activated:Connect(function()
		task.spawn(cast)
	end)
	local pillScale = Instance.new("UIScale")
	pillScale.Parent = pill

	cancelBtn = Cartoon.Button({ Parent = gui, Text = "X  STOP FISHING", Color = Color3.fromRGB(215, 65, 55), Size = UDim2.fromOffset(200, 42), TextSize = 15, Bright = true })
	cancelBtn.Name = "CancelFishing"
	-- right next to the FISH / WAITING pill (which sits above the quick bar)
	cancelBtn.AnchorPoint = Vector2.new(0, 1)
	cancelBtn.Position = UDim2.new(0.5, 160, 1, -176)
	cancelBtn.Visible = false
	cancelBtn.ZIndex = 20
	cancelBtn.Activated:Connect(function()
		task.spawn(cancelFishing)
	end)

	message = Cartoon.Text(gui, "", 18, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -230), Size = UDim2.fromOffset(640, 40), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, TextStrokeTransparency = 1 })

	-- v111: the pill, STOP button and message stack straight up from the top of the HUD's bottom
	-- row (the money strip on PC, the loadout bar on phones), measured live, so they never sit on
	-- the currency or the hotbar on any screen size. Phones shrink them to match the HUD.
	local Device = require(Controllers.Device)
	local cancelScale = Instance.new("UIScale")
	cancelScale.Parent = cancelBtn
	local messageScale = Instance.new("UIScale")
	messageScale.Parent = message
	cancelBtn.AnchorPoint = Vector2.new(0.5, 1)
	layout = function()
		local vp = workspace.CurrentCamera.ViewportSize
		local mobile = Device.IsMobile()
		baseScale = if mobile then math.clamp(vp.Y / 610, 0.54, 1) * 0.9 else math.clamp(math.min(vp.X / 1280, vp.Y / 800), 0.75, 1.1)
		cancelScale.Scale = baseScale
		messageScale.Scale = baseScale
		-- AbsolutePosition is measured below the top bar for every gui, and this gui also starts
		-- below it, so absolute numbers map straight onto offsets here
		local centreX = vp.X / 2
		local top = vp.Y - game:GetService("GuiService"):GetGuiInset().Y - 170 * baseScale
		local hud = player.PlayerGui:FindFirstChild("PH_HUD")
		local hudRoot = hud and hud:FindFirstChild("Root") :: GuiObject?
		if hudRoot and hudRoot.Visible then
			local bar = hudRoot:FindFirstChild("QuickBar") :: GuiObject?
			local bag = bar and bar:FindFirstChild("Backpack") :: GuiObject?
			if bar and bag and bar.Visible then
				top = bag.AbsolutePosition.Y
				centreX = bar.AbsolutePosition.X + bar.AbsoluteSize.X / 2
			end
			local wallet = hudRoot:FindFirstChild("Wallet") :: GuiObject?
			if wallet and wallet.Visible and not mobile then
				top = math.min(top, wallet.AbsolutePosition.Y)
			end
		end
		local pillBottom = top - 8 * baseScale
		pill.Position = UDim2.fromOffset(centreX, pillBottom)
		local pillTop = pillBottom - 54 * baseScale
		cancelBtn.Position = UDim2.fromOffset(centreX, pillTop - 6 * baseScale)
		local above = if cancelBtn.Visible then pillTop - 54 * baseScale else pillTop - 6 * baseScale
		message.Position = UDim2.fromOffset(centreX, above)
	end
	layout()

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= Enum.KeyCode.B then
			return
		end
		if state == "Reel" or state == "Bite" then
			return -- handled by the bound actions
		end
		task.spawn(cast)
	end)
	-- v114: holding the rod, click / tap casts (and reels back in while you wait)
	State.Changed:Connect(function(key, id)
		if key == "ToolUse" and id == "FishingRod" and state ~= "Reel" and state ~= "Bite" then
			task.spawn(cast)
		end
	end)

	Net.Get("FishingEvent").OnClientEvent:Connect(function(kind, data)
		if kind == "Bite" and state == "Fishing" then
			showBite(data)
		elseif kind == "Preview" and type(data) == "table" then
			catchCard(data) -- (debug FishCatch, v159)
		elseif kind == "Escaped" then
			if state == "Bite" then
				clearBite()
				state = "Fishing"
				say("Too slow! It got away. Wait for another bite...", Color3.fromRGB(255, 190, 150), 2.5)
			end
		elseif kind == "Stopped" then
			clearBite()
			endReel()
			state = "Idle"
			if type(data) == "string" and data ~= "" then
				say(data, Color3.fromRGB(255, 220, 160))
			end
		end
	end)

	-- the server ends fishing (walked away, died, ...): follow it
	local function watch(character: Model)
		character:GetAttributeChangedSignal("Action"):Connect(function()
			if character:GetAttribute("Action") ~= "Fishing" and (state == "Fishing" or state == "Bite") then
				clearBite()
				state = "Idle"
			end
		end)
	end
	if player.Character then
		watch(player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		clearBite()
		endReel()
		state = "Idle"
		watch(character)
	end)

	local acc = 0
	local mouseFreed = false
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.2 then
			acc = 0
			refreshPill()
		end
		layout()
		if pill.Visible then
			pillScale.Scale = baseScale * (1 + (if state == "Idle" and castTarget then math.sin(os.clock() * 4) * 0.03 else 0))
		end
		-- the STOP button shows while fishing; the mouse is freed while you wait so you can click it
		local active = state == "Fishing" or state == "Bite" or state == "Reel"
		cancelBtn.Visible = active
		local waiting = state == "Fishing" or state == "Bite"
		if waiting ~= mouseFreed then
			mouseFreed = waiting
			State.SetMouseFree("FishingWait", waiting)
		end
	end)
end

return FishingUI
