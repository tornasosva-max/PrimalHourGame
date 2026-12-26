-- MobileControls: the phone / tablet button pad.
--  * Replaces Roblox's grey CAS circles (and its jump button) with big, colour-coded, LABELLED
--    buttons in a right-thumb arc, so every button says what it does (FIRE, AIM, RELOAD...).
--  * Swaps layout with what you're doing: on foot, Dino Mode (abilities named per species),
--    flying, driving, gunner seat, downed. Hidden while a menu / minigame is open.
--  * FIRE and BITE double as a look-pad: drag your thumb on them to turn while shooting.
--  * MENU / MAP / PHOTO sit in the top-right strip.
-- Each button calls the same ContextActionService action the keyboard key uses, so desktop and
-- mobile always behave the same.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local Device = require(Controllers.Device)
local UIKit = require(UI.UIKit)
local Theme = UIKit.Theme
local Items = require(ReplicatedStorage.Shared.Modules.Items)

local player = Players.LocalPlayer

local MobileControls = {}

-- Button looks -----------------------------------------------------------------------------------------

local C = {
	Fire = Color3.fromRGB(255, 85, 60),
	Aim = Color3.fromRGB(110, 195, 255),
	Reload = Color3.fromRGB(255, 205, 70),
	Sprint = Color3.fromRGB(110, 230, 150),
	Heal = Color3.fromRGB(255, 110, 170),
	Throw = Color3.fromRGB(255, 150, 40),
	Alt = Color3.fromRGB(190, 150, 255),
	Ult = Color3.fromRGB(255, 215, 90),
	Jump = Color3.fromRGB(225, 228, 215),
	Bite = Color3.fromRGB(255, 70, 100),
	Ability = Color3.fromRGB(215, 90, 255),
	Evolve = Color3.fromRGB(255, 170, 60),
	Horn = Color3.fromRGB(255, 215, 90),
	Flip = Color3.fromRGB(255, 150, 40),
	Exit = Color3.fromRGB(255, 120, 90),
	GiveUp = Color3.fromRGB(255, 60, 60),
	Capture = Color3.fromRGB(110, 195, 255),
	Menu = Color3.fromRGB(255, 150, 40),
	Map = Color3.fromRGB(120, 220, 200),
	Photo = Color3.fromRGB(150, 220, 255),
	Store = Color3.fromRGB(255, 192, 40),
	Hide = Color3.fromRGB(150, 160, 185),
}
local INK = Color3.fromRGB(18, 16, 43) -- v141: every button gets the cartoon ink outline

-- id -> { Label, Color, Kind = "Round" | "Pill" }
local DEFS = {
	Fire = { Label = "FIRE", Color = C.Fire },
	Aim = { Label = "AIM", Color = C.Aim },
	Reload = { Label = "RELOAD", Color = C.Reload },
	Sprint = { Label = "SPRINT", Color = C.Sprint },
	-- (v147: no separate HEAL / THROW buttons any more: FIRE becomes HEAL / THROW / PLACE when you
	-- hold a medkit, grenade or trap in the quick bar)
	Alt = { Label = "ALT", Color = C.Alt },
	Ult = { Label = if require(game:GetService("ReplicatedStorage").Shared.Modules.Place).IsSurvival then "POWER" else "ULT", Color = C.Ult },
	Jump = { Label = "JUMP", Color = C.Jump },
	Down = { Label = "DOWN", Color = C.Sprint },
	Bite = { Label = "BITE", Color = C.Bite },
	A1 = { Label = "1", Color = C.Ability },
	A2 = { Label = "2", Color = C.Ability },
	A3 = { Label = "3", Color = C.Ability },
	Side = { Label = "SIDE", Color = C.Aim },
	Evolve = { Label = "EVOLVE", Color = C.Evolve },
	Horn = { Label = "HORN", Color = C.Horn },
	Flip = { Label = "FLIP", Color = C.Flip },
	GiveUp = { Label = "GIVE UP", Color = C.GiveUp },
	Capture = { Label = "CAPTURE", Color = C.Capture },
	Menu = { Label = "MENU", Color = C.Menu, Kind = "Pill" },
	Map = { Label = "MAP", Color = C.Map, Kind = "Pill" },
	Photo = { Label = "PHOTO", Color = C.Photo, Kind = "Pill" },
	-- v175 survival: what lies in front of you (Controllers/RunHands)
	Take = { Label = "STORE", Color = C.Sprint },
	Drag = { Label = "DRAG", Color = C.Aim },
	Eat = { Label = "EAT", Color = C.Throw },
	Drop = { Label = "DROP", Color = C.Throw },
	Lock = { Label = "LOCK", Color = C.Aim }, -- v177: your body turns with the camera (points the flashlight)
	Store = { Label = "STORE", Color = C.Store, Kind = "Pill" }, -- v141: the Robux store, first in the strip
	Hide = { Label = "HIDE", Color = C.Hide, Kind = "Pill" }, -- v162: UI/HideUI, under the money strip
	Zoom = { Label = "ZOOM", Color = C.Aim, Kind = "Pill" }, -- v169: dinos only, under HIDE (pinching works too)
}

-- Layouts (v147) ----------------------------------------------------------------------------------------
-- One tidy shape for every mode, in phone pixels from the JUMP button's centre (bottom-right corner):
--   * Corner: JUMP / EXIT in the corner.
--   * Main: the big FIRE / BITE / HORN button up and to the left of it.
--   * Ring: the small buttons on ONE circle around Main, evenly spaced. Only the buttons that are
--     showing take a slot, packed from the bottom-left round over the top, so the ring never has a
--     hole in it (ALT only shows on the harpoon, ULT only with a class ultimate...).
--   * Outer: rare extras (CAPTURE, EVOLVE) on a wider circle, clear of the ring.
-- { id, diameter }

local MAIN_POS = Vector2.new(-104, -22)
local MAIN_D = 86
local RING_R = MAIN_D / 2 + 27 + 9 -- (the largest ring button is 54: every gap is at least 9 px)
local RING_START = 200 -- degrees (maths angle, 0 = right, 90 = up): just below level on the left
local RING_STEP = 42
local OUTER_R = 150

local LAYOUTS = {
	Ranger = {
		Corner = { "Jump", 64 },
		Main = { "Fire", MAIN_D },
		Ring = { { "Reload", 50 }, { "Aim", 52 }, { "Alt", 50 }, { "Sprint", 52 }, { "Ult", 54 } },
		Outer = { { "Capture", 56, 125 } }, -- { id, diameter, angle }
	},
	Passenger = {
		Corner = { "Jump", 62 }, -- EXIT
		Main = { "Fire", MAIN_D },
		Ring = { { "Reload", 50 }, { "Aim", 52 } },
	},
	Dino = {
		Corner = { "Jump", 64 },
		Main = { "Bite", MAIN_D },
		Ring = { { "A1", 54 }, { "A2", 54 }, { "A3", 54 }, { "Sprint", 52 }, { "Side", 50 } }, -- (SPRINT becomes DOWN while flying)
		Outer = { { "Evolve", 50, 110 } },
	},
	Drive = {
		Corner = { "Jump", 62 }, -- EXIT
		Main = { "Horn", 70 },
		Ring = { { "Flip", 54 } },
	},
	Gunner = {
		Corner = { "Jump", 62 }, -- EXIT
		Main = { "Fire", MAIN_D },
	},
	Downed = {
		Main = { "GiveUp", 84 },
	},
}

local SURVIVAL = require(game:GetService("ReplicatedStorage").Shared.Modules.Place).IsSurvival
-- v175: a run has small, plain, see-through buttons, each on its own fixed spot: { id, diameter, x, y }
-- from JUMP's centre. TAKE / DRAG / EAT / DROP only show when there is something to take, drag, eat or drop.
if SURVIVAL then
	LAYOUTS.Ranger = {
		Corner = { "Jump", 58 },
		Spots = {
			{ "Fire", 74, -80, -12 }, { "Sprint", 44, 4, -62 }, { "Reload", 44, -62, -82 }, { "Aim", 44, -114, -76 },
			{ "Take", 50, -148, -30 }, { "Drag", 50, -204, -30 }, { "Eat", 50, -176, -84 }, { "Drop", 46, -148, 26 },
			{ "Ult", 46, -10, -114 }, { "Lock", 44, -62, -132 },
		},
	}
end
local PILLS = if SURVIVAL then {} else { "Store", "Menu", "Map", "Photo" } -- laid out from the right edge inwards

-- Actions ------------------------------------------------------------------------------------------------

local Actions = require(Controllers.Actions)
local function callAction(name: string, state: Enum.UserInputState, input: InputObject?)
	Actions.Call(name, state, input)
end

local function humanoid(): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function lazy(name: string)
	local mod
	return function()
		if not mod then
			mod = require(Controllers:FindFirstChild(name) or UI:FindFirstChild(name))
		end
		return mod
	end
end
local Vehicle = lazy("VehicleController")
local DinoMode = lazy("DinoModeController")
local Movement = lazy("MovementController")
local Camera = lazy("CameraController")
local Tablet = lazy("Tablet")
local HUDModule = lazy("HUD")
local HideUI = lazy("HideUI")
local Hands = lazy("RunHands")
local Building = lazy("RunBuild")

local jumpHeld = false
local jumpPulse = false
local biteHeld = false
local lastAutoBite = 0

-- id -> { down = fn(input), up = fn(input), drag = bool }
local ACTIONS = {
	Fire = {
		drag = true,
		down = function(input)
			if Vehicle().SeatRole() == "Gunner" then
				State.MobileFire = true
			else
				callAction("PH_Fire", Enum.UserInputState.Begin, input)
			end
		end,
		up = function(input)
			State.MobileFire = false
			callAction("PH_Fire", Enum.UserInputState.End, input)
		end,
	},
	Aim = {
		down = function(input)
			-- tap to toggle (holding a second finger down the whole time is no fun on a phone)
			callAction("PH_Aim", if State.Aiming then Enum.UserInputState.End else Enum.UserInputState.Begin, input)
		end,
	},
	Reload = {
		down = function(input)
			if SURVIVAL and Building().Active then
				Building().Turn()
			else
				callAction("PH_Reload", Enum.UserInputState.Begin, input)
			end
		end,
	},
	Alt = {
		down = function(input) callAction("PH_Alt", Enum.UserInputState.Begin, input) end,
		up = function(input) callAction("PH_Alt", Enum.UserInputState.End, input) end,
	},
	Sprint = { down = function(input) callAction("PH_Sprint", Enum.UserInputState.Begin, input) end },
	Down = {
		down = function() State.MobileDown = true end,
		up = function() State.MobileDown = false end,
	},
	Ult = { down = function(input) callAction("PH_Ultimate", Enum.UserInputState.Begin, input) end },
	Jump = {
		down = function()
			jumpHeld = true
			jumpPulse = true -- applied after Roblox's control script (see Init), which resets Jump every frame
			local h = humanoid()
			if h and h.SeatPart then
				h.Sit = false -- EXIT: hop out of the vehicle
			end
			if DinoMode().IsFlying() then
				State.MobileUp = true
			end
			Vehicle().JumpPressed() -- wingsuit: open / close in mid-air
		end,
		up = function()
			jumpHeld = false
			State.MobileUp = false
		end,
	},
	Bite = {
		drag = true,
		down = function(input)
			biteHeld = true
			lastAutoBite = os.clock()
			callAction("PH_DinoBite", Enum.UserInputState.Begin, input)
		end,
		up = function()
			biteHeld = false
		end,
	},
	A1 = { down = function(input) callAction("PH_DinoA1", Enum.UserInputState.Begin, input) end },
	A2 = { down = function(input) callAction("PH_DinoA2", Enum.UserInputState.Begin, input) end },
	A3 = { down = function(input) callAction("PH_DinoA3", Enum.UserInputState.Begin, input) end },
	Side = { down = function(input) callAction("PH_DinoSide", Enum.UserInputState.Begin, input) end },
	Evolve = { down = function(input) callAction("PH_DinoEvolve", Enum.UserInputState.Begin, input) end },
	Horn = { down = function() Vehicle().Horn() end },
	Flip = { down = function() Vehicle().Flip() end },
	GiveUp = {
		down = function() State.MobileGiveUp = true end,
		up = function() State.MobileGiveUp = false end,
	},
	Capture = {
		down = function() State.MobileCapture = true end,
		up = function() State.MobileCapture = false end,
	},
	Menu = { down = function(input) callAction("PH_Tablet", Enum.UserInputState.Begin, input) end },
	Map = { down = function() Tablet().Toggle("Map") end },
	Photo = { down = function(input) callAction("PH_Photo", Enum.UserInputState.Begin, input) end },
	Take = { down = function() Hands().Take() end },
	Drag = { down = function() Hands().Carry() end },
	Eat = {
		down = function()
			if Hands().GearAct() then
				Hands().Equip()
			elseif Hands().HasRaw() and Hands().AtFire() then
				Hands().Cook()
			else
				Hands().EatNow()
			end
		end,
	},
	Drop = {
		down = function()
			if Building().Active then
				Building().Stop()
			else
				Hands().Drop()
			end
		end,
	},
	Store = { down = function() HUDModule().OpenStore() end },
	Hide = { down = function() HideUI().Toggle() end },
	Zoom = { down = function() Camera().NextZoom() end },
	Lock = { down = function() Camera().ToggleLock() end },
}

-- Building -------------------------------------------------------------------------------------------------

local gui: ScreenGui
local buttons = {} :: { [string]: any }

local function makeButton(id: string)
	local def = DEFS[id]
	local pill = def.Kind == "Pill"
	local holder = Instance.new("TextButton")
	holder.Name = id
	holder.Text = ""
	holder.AutoButtonColor = false
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder

	local radius = if pill then UDim.new(0.3, 0) else UDim.new(0.5, 0)
	local function rounded(f: GuiObject)
		local c = Instance.new("UICorner")
		c.CornerRadius = radius
		c.Parent = f
	end
	-- v141 cartoon look: a solid dark-tinted body, the button's colour painted over it (glossy top),
	-- a white gloss highlight, a thick ink outline and ink-outlined white text
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundColor3 = def.Color:Lerp(Color3.new(0, 0, 0), 0.55)
	body.BackgroundTransparency = 0.12
	body.BorderSizePixel = 0
	body.Parent = holder
	rounded(body)
	-- colour wash so each button reads at a glance
	local wash = Instance.new("Frame")
	wash.Name = "Wash"
	wash.Size = UDim2.fromScale(1, 1)
	wash.BackgroundColor3 = def.Color
	wash.BackgroundTransparency = 0.4
	wash.BorderSizePixel = 0
	wash.ZIndex = 2
	if SURVIVAL then -- (v175: plain dark glass; the wash only lights up)
		body.BackgroundColor3 = Color3.fromRGB(20, 21, 28)
		body.BackgroundTransparency = 0.5
		wash.BackgroundColor3 = Color3.new(1, 1, 1)
		wash.BackgroundTransparency = 1
	end
	wash.Parent = holder
	rounded(wash)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Transparency = NumberSequence.new(0, 0.45)
	grad.Parent = wash
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.AnchorPoint = Vector2.new(0.5, 0)
	gloss.Position = UDim2.fromScale(0.5, 0.07)
	gloss.Size = UDim2.fromScale(if pill then 0.86 else 0.7, 0.36)
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.8
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 2
	gloss.Visible = not SURVIVAL
	gloss.Parent = holder
	rounded(gloss)
	-- cooldown: a dark sheet over the top part that shrinks downwards as the move recharges
	-- (a gradient with a hard edge, so it stays inside the round shape)
	local cd = Instance.new("Frame")
	cd.Name = "Cooldown"
	cd.BackgroundColor3 = Color3.new(0, 0, 0)
	cd.BackgroundTransparency = 0.3
	cd.BorderSizePixel = 0
	cd.Size = UDim2.fromScale(1, 1)
	cd.Visible = false
	cd.ZIndex = 3
	cd.Parent = holder
	rounded(cd)
	local cdGrad = Instance.new("UIGradient")
	cdGrad.Rotation = 90
	cdGrad.Parent = cd

	local ring = Instance.new("UIStroke")
	ring.Color = INK
	ring.Thickness = if pill then 2.5 else 3
	ring.Transparency = 0
	if SURVIVAL then
		ring.Color, ring.Thickness, ring.Transparency = Color3.new(1, 1, 1), 1.5, 0.55
	end
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Parent = holder
	rounded(holder)

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label:SetAttribute("NoFit", true)
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, if pill then 0.5 else 0.44)
	label.Size = UDim2.fromScale(0.86, if pill then 0.6 else 0.3)
	label.FontFace = Theme.Display
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeColor3 = INK
	label.TextStrokeTransparency = 0
	label.Text = def.Label
	label.ZIndex = 4
	label.Parent = holder
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = if SURVIVAL then 14 else 22
	limit.MinTextSize = 7
	limit.Parent = label

	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub:SetAttribute("NoFit", true)
	sub.BackgroundTransparency = 1
	sub.AnchorPoint = Vector2.new(0.5, 0)
	sub.Position = UDim2.fromScale(0.5, 0.62)
	sub.Size = UDim2.fromScale(0.8, 0.2)
	sub.FontFace = Theme.Mono
	sub.TextScaled = true
	sub.TextColor3 = def.Color:Lerp(Color3.new(1, 1, 1), 0.6)
	sub.TextStrokeColor3 = INK
	sub.TextStrokeTransparency = 0.2
	sub.Text = ""
	sub.ZIndex = 4
	sub.Visible = not pill
	sub.Parent = holder
	local subLimit = Instance.new("UITextSizeConstraint")
	subLimit.MaxTextSize = 13
	subLimit.MinTextSize = 6
	subLimit.Parent = sub

	local b = {
		Id = id, Holder = holder, Body = body, Wash = wash, Cd = cd, CdGrad = cdGrad, CdFrac = 0, Ring = ring, Label = label, Sub = sub,
		Scale = scale, Color = def.Color, Input = nil :: InputObject?, Lit = false, Dim = false,
	}
	buttons[id] = b

	return b
end

-- v168: the dino's attacks are pictures; the name is small under them
local function dinoPicture(b, kind: string?)
	if b.Kind == kind then
		return
	end
	b.Kind = kind
	local name = require(script.Parent.DinoHud).ICONS[kind or "Bite"] or "AbBite"
	if not b.Pic then
		b.Pic = require(script.Parent.Cartoon).Icon(b.Holder, name, 10, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.72, 0.72), ZIndex = 3, Interactable = false })
		b.Label.Position = UDim2.fromScale(0.5, 0.8)
		b.Label.Size = UDim2.fromScale(0.96, 0.24)
		b.Sub.Position = UDim2.fromScale(0.5, 0.2)
		b.Sub.Size = UDim2.fromScale(0.9, 0.42)
		b.Sub.TextColor3 = Color3.new(1, 1, 1)
		b.Sub.ZIndex = 5
		local cap = b.Sub:FindFirstChildOfClass("UITextSizeConstraint")
		if cap then
			cap.MaxTextSize = 26
		end
	else
		require(ReplicatedStorage.Shared.Config.Icons).UIImage(b.Pic, name)
	end
end

local function press(b, input: InputObject)
	if b.Input then
		return
	end
	b.Input = input
	TweenService:Create(b.Scale, TweenInfo.new(0.06), { Scale = 0.88 }):Play()
	b.Ring.Thickness = if SURVIVAL then 2.5 elseif DEFS[b.Id].Kind == "Pill" then 3 else 4.5
	local action = ACTIONS[b.Id]
	if action and action.down then
		action.down(input)
	end
end

local function release(b, input: InputObject?)
	local held = b.Input
	if not held then
		return
	end
	b.Input = nil
	TweenService:Create(b.Scale, TweenInfo.new(0.1), { Scale = 1 }):Play()
	b.Ring.Thickness = if SURVIVAL then 1.5 elseif DEFS[b.Id].Kind == "Pill" then 2.5 else 3
	local action = ACTIONS[b.Id]
	if action and action.up then
		action.up(input or held)
	end
end

-- Context -------------------------------------------------------------------------------------------------

-- menus / minigames own the screen while open (the downed overlay and dev panels don't)
local KEEP = { Downed = true, AltHeld = true, AdminPanel = true, DebugPanel = true }

local function context(): string
	if not Device.IsMobile() then
		return "Off"
	end
	if State.Cinematic or State.TabletOpen or State.MouseFreeExcept(KEEP) then
		return "Hidden"
	end
	local h = humanoid()
	if not h or h.Health <= 0 then
		return "Hidden"
	end
	if State.Downed then
		return "Downed"
	end
	local role = Vehicle().SeatRole()
	if role == "Driver" then
		return "Drive"
	elseif role == "Gunner" then
		return "Gunner"
	elseif role == "Passenger" then
		return "Passenger"
	end
	if State.DinoMode then
		return "Dino"
	end
	return "Ranger"
end

local ALT_NAMES = { SharkHarpoon = "REEL" }
local GADGET_VERBS = { Pickaxe = "MINE", FishingRod = "CAST", GrappleHook = "GRAPPLE", NightVision = "GOGGLES" }

local function activeItemId(): string?
	local item = State.Hotbar and State.Hotbar[State.ActiveSlot]
	return item and item.Id
end

-- v148: the quick bar's box (slots + BAG + UTILITY buttons), in this gui's pixels, so the ring of small
-- buttons can keep clear of it. Re-measured a few times a second.
local barRect: { Min: Vector2, Max: Vector2 }? = nil
local barMeasuredAt = -1
local function quickBarRect(): { Min: Vector2, Max: Vector2 }?
	local now = os.clock()
	if now - barMeasuredAt < 0.25 then
		return barRect
	end
	barMeasuredAt = now
	barRect = nil
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("PH_HUD")
	local root = hud and hud:FindFirstChild("Root")
	local bar = root and root:FindFirstChild("QuickBar")
	if not (bar and bar:IsA("GuiObject") and bar.Visible and hud.Enabled) then
		return nil
	end
	local lo, hi = bar.AbsolutePosition, bar.AbsolutePosition + bar.AbsoluteSize
	for _, d in bar:GetChildren() do
		if d:IsA("GuiObject") and d.Visible and d.AbsoluteSize.X > 0 then
			lo = lo:Min(d.AbsolutePosition)
			hi = hi:Max(d.AbsolutePosition + d.AbsoluteSize)
		end
	end
	local origin = gui.AbsolutePosition
	barRect = { Min = lo - origin, Max = hi - origin }
	return barRect
end

-- v147: AIM / RELOAD only for guns (a bandage, grenade or gadget in hand has no use for them)
local function holdingGun(): boolean
	local itemId = activeItemId()
	local item = if itemId then Items.Get(itemId) else nil
	return item == nil or (item.Kind ~= "Consumable" and item.Kind ~= "Gadget")
end

-- per-frame: what each visible button says (and whether it shows at all)
local function refresh(b, ctx: string): boolean
	local id = b.Id
	local label, sub, lit, dim, cdFrac = DEFS[id].Label, "", false, false, 0
	local building = if SURVIVAL and ctx == "Ranger" then Building().Active else nil
	if building and (id == "Take" or id == "Drag" or id == "Eat" or id == "Aim" or id == "Ult" or (id == "Reload" and building.Hammer)) then
		return false
	elseif building and (id == "Fire" or id == "Reload" or id == "Drop") then
		label = if id == "Reload" then "TURN" elseif id == "Drop" then "DONE" elseif building.Hammer then "REMOVE" else "BUILD"
	elseif id == "Fire" then
		local info = State.WeaponInfo
		local color = b.Color
		local itemId = activeItemId()
		local item = if itemId then Items.Get(itemId) else nil
		if ctx == "Gunner" then
			label, sub = "GUN", "HOLD"
		elseif not info then
			label, sub = "USE", ""
		elseif item and item.Kind == "Consumable" then
			-- v147: the big button turns into what the held item does (no separate HEAL / THROW buttons)
			local def = item.Def
			if def.Heal then
				label, color = "HEAL", C.Heal
			elseif def.Thrown then
				label, color = "THROW", C.Throw
			elseif def.Placed then
				label, color = "PLACE", C.Map
			else
				label, color = "USE", C.Sprint
			end
			sub = `x{info.Ammo or 0}`
			dim = (info.Ammo or 0) <= 0
		elseif item and item.Kind == "Gadget" then
			label = GADGET_VERBS[itemId :: string] or "USE"
			color = C.Aim
		elseif info.Melee then
			label = "SWING"
		elseif info.Ammo then
			label = "FIRE"
			sub = if State.Reloading then "RELOAD" elseif info.Reserve then `{info.Ammo}/{info.Reserve}` else tostring(info.Ammo)
			dim = info.Ammo <= 0
		else
			label = "USE"
		end
		if b.WashColor ~= color and not SURVIVAL then
			b.WashColor = color
			b.Wash.BackgroundColor3 = color
			b.Body.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.55)
			b.Sub.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.6)
		end
	elseif id == "Lock" then
		lit = Camera().ShiftLock
	elseif id == "Take" or id == "Drag" then
		local kind = Hands().Target()
		if not kind or (id == "Drag" and (kind == "Battery" or kind == "Serum")) then
			return false
		end
	elseif id == "Eat" then
		local act = Hands().GearAct()
		if act then
			label = act
		elseif Hands().HasRaw() and Hands().AtFire() then
			label = "COOK"
		elseif not Hands().CanEat() then
			return false
		end
	elseif id == "Drop" then
		local holding = Hands().Holding ~= nil
		local sack = player:GetAttribute("Run_Sack") or ""
		if not holding and sack == "" then
			return false
		end
		label = if holding then "LET GO" elseif string.sub(sack, -4) == "Seed" then "PLANT" else "DROP"
	elseif id == "Aim" then
		lit = State.Aiming
		sub = if State.Aiming then "ON" else ""
		if not State.WeaponInfo or State.WeaponInfo.Melee or not holdingGun() then
			return false
		end
	elseif id == "Reload" then
		local info = State.WeaponInfo
		if not info or info.Melee or not info.Ammo or not holdingGun() then
			return false
		end
		lit = info.MaxAmmo ~= nil and info.Ammo <= math.ceil(info.MaxAmmo * 0.25)
		sub = if State.Reloading then "..." elseif lit then "LOW" else ""
	elseif id == "Alt" then
		local name = ALT_NAMES[activeItemId() or ""]
		if not name then
			return false
		end
		label = name
	elseif id == "Sprint" then
		if ctx == "Dino" and DinoMode().IsFlying() then
			-- flying: this spot becomes DOWN (hold to dive)
			label, sub = "DOWN", "HOLD"
			lit = State.MobileDown
		else
			lit = State.Sprinting or Movement().IsSprintToggled()
			sub = if SURVIVAL then "" elseif lit then "ON" else "TAP"
		end
	elseif id == "Ult" then
		local charge = State.UltCharge or 0
		if not player:GetAttribute("UltId") then
			return false
		end
		cdFrac = 1 - math.clamp(charge, 0, 1)
		lit = charge >= 1
		sub = if lit then "READY!" else `{math.floor(charge * 100)}%`
		dim = not lit
		-- ready: the button glows gold and the ring pulses so it's impossible to miss
		if lit then
			local p = (math.sin(os.clock() * 6) + 1) / 2
			local gold = Color3.fromRGB(255, 200, 50)
			b.Ring.Color = gold:Lerp(Color3.new(1, 1, 1), p * 0.7)
			b.Ring.Thickness = 3 + p * 3
			b.Wash.BackgroundColor3 = gold
			b.Holder.Rotation = math.sin(os.clock() * 12) * 4 * p
		else
			b.Ring.Color = INK
			b.Ring.Thickness = 3
			b.Wash.BackgroundColor3 = b.Color
			b.Holder.Rotation = 0
		end
	elseif id == "Jump" then
		if ctx == "Drive" or ctx == "Gunner" or ctx == "Passenger" then
			label = "EXIT"
		elseif ctx == "Dino" and DinoMode().IsFlying() then
			label, sub = "UP", "HOLD"
			lit = jumpHeld
		else
			local hint = Vehicle().GlideHint()
			if hint == "Glide" then
				label, sub, lit = "GLIDE", "WINGSUIT", true
			elseif hint == "Drop" then
				label, sub = "DROP", "WINGSUIT"
			end
		end
	elseif id == "Bite" then
		local _, left, total = DinoMode().AbilityInfo(0)
		cdFrac = if left > 0 then left / total else 0
		lit = require(script.Parent.DinoHud).Hint() == 0
		dinoPicture(b, "Bite")
	elseif id == "A1" or id == "A2" or id == "A3" then
		local slot = tonumber(string.sub(id, 2))
		local name, left, total, kind = DinoMode().AbilityInfo(slot)
		if not name then
			return false
		end
		lit = require(script.Parent.DinoHud).Hint() == slot
		dinoPicture(b, kind)
		-- v168: a round button only has room for one big word ("Burning Charge" -> CHARGE)
		label = if #name > 10 then string.match(name, "(%S+)$") or name else name
		cdFrac = if left > 0 then left / total else 0
		sub = if left > 0 then `{math.ceil(left)}s` else ""
		dim = left > 0
	elseif (id == "Side" or id == "Evolve") and player:GetAttribute("DinoFree") then
		return false -- v168: the free turn keeps only the fun buttons
	elseif id == "Side" then
		local c = player.Character
		local good = not (c and c:GetAttribute("DinoSide") == "Bad")
		label = if good then "GO ROGUE" else "GO GUARD"
		sub = if good then "GUARDIAN" else "ROGUE"
		b.Wash.BackgroundColor3 = if good then Color3.fromRGB(110, 195, 255) else Color3.fromRGB(255, 70, 70)
	elseif id == "Evolve" then
		local pts = player:GetAttribute("DinoPoints") or 0
		lit = pts > 0
		sub = if pts > 0 then `+{pts} PTS` else "STATS"
	elseif id == "Capture" then
		if not State.CaptureAvailable then
			return false
		end
		sub = "HOLD"
		lit = State.MobileCapture
	elseif id == "GiveUp" then
		sub = "HOLD"
	elseif id == "Photo" then
		if ctx == "Dino" or ctx == "Drive" then
			return false
		end
	elseif id == "Hide" then
		label = if State.HideUI then "SHOW" else "HIDE"
	end
	b.Label.Text = label
	b.Sub.Text = sub
	cdFrac = math.clamp(math.floor(cdFrac * 40 + 0.5) / 40, 0, 1) -- 40 steps is smooth enough
	if cdFrac ~= b.CdFrac then
		b.CdFrac = cdFrac
		b.Cd.Visible = cdFrac > 0
		if cdFrac >= 1 then
			b.CdGrad.Transparency = NumberSequence.new(0)
		elseif cdFrac > 0 then
			b.CdGrad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(cdFrac, 0),
				NumberSequenceKeypoint.new(math.min(cdFrac + 0.01, 0.999), 1),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
	end
	if lit ~= b.Lit then
		b.Lit = lit
		b.Wash.BackgroundTransparency = if SURVIVAL then (if lit then 0.65 else 1) elseif lit then 0.02 else 0.4
	end
	if dim ~= b.Dim then
		b.Dim = dim
		b.Label.TextTransparency = if dim then 0.45 else 0
	end
	return true
end

-- Layout ------------------------------------------------------------------------------------------------------

local function hideRobloxButtons(mobile: boolean)
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return
	end
	-- Roblox's grey CAS circles: our pad replaces them on phones
	local cas = pg:FindFirstChild("ContextActionGui")
	if cas and cas:IsA("ScreenGui") then
		cas.Enabled = not mobile
	end
	local touch = pg:FindFirstChild("TouchGui")
	local frame = touch and touch:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	if jump and jump:IsA("GuiObject") and mobile then
		jump.Visible = false
	end
end

local shown: { [string]: boolean } = {}
local jumpCtx = "Off"
local storeWiggle = 0
local hidePillTop = nil :: number? -- v162: the HIDE pill's top edge (it stays put when it turns into SHOW)

local function step()
	local ctx = context()
	local mobile = ctx ~= "Off"
	hideRobloxButtons(mobile)
	gui.Enabled = mobile
	if not mobile then
		return
	end
	local size = gui.AbsoluteSize
	-- v112: a little smaller on short phones (FIRE stays ~70 px, the small ring buttons ~40 px:
	-- still easy thumb targets, but more of the screen is free)
	local s = math.clamp(size.Y / 400, 0.82, 1.4)
	local jx, jy = size.X - 62 * s, size.Y - 60 * s

	local want: { [string]: boolean } = {}
	local layout = LAYOUTS[ctx]
	local function put(id: string, d: number, at: Vector2)
		local b = buttons[id]
		if b and refresh(b, ctx) then
			want[id] = true
			b.Holder.Position = UDim2.fromOffset(math.floor(jx + at.X * s + 0.5), math.floor(jy + at.Y * s + 0.5))
			b.Holder.Size = UDim2.fromOffset(math.floor(d * s + 0.5), math.floor(d * s + 0.5))
		end
	end
	local function polar(r: number, deg: number): Vector2
		local a = math.rad(deg)
		return MAIN_POS + Vector2.new(math.cos(a) * r, -math.sin(a) * r)
	end
	if layout then
		if layout.Corner then
			put(layout.Corner[1], layout.Corner[2], Vector2.zero)
		end
		if layout.Main then
			put(layout.Main[1], layout.Main[2], MAIN_POS)
		end
		for _, e in layout.Spots or {} do
			put(e[1], e[2], Vector2.new(e[3], e[4]))
		end
		-- the ring: only showing buttons take a slot, so it stays evenly spaced. v148: a slot that would
		-- sit on the quick bar (its UTILITY / BAG buttons reach under the ring on wide phones) is skipped.
		local bar = quickBarRect()
		local function onBar(at: Vector2, d: number): boolean
			if not bar then
				return false
			end
			local cx, cy = jx + at.X * s, jy + at.Y * s
			local r = d * s / 2 + 6
			local nx = math.clamp(cx, bar.Min.X, bar.Max.X)
			local ny = math.clamp(cy, bar.Min.Y, bar.Max.Y)
			return (cx - nx) ^ 2 + (cy - ny) ^ 2 < r * r
		end
		local shown = {}
		local biggest = 0
		for _, entry in layout.Ring or {} do
			local b = buttons[entry[1]]
			if b and refresh(b, ctx) then
				table.insert(shown, entry)
				biggest = math.max(biggest, entry[2])
			end
		end
		if #shown > 0 then
			-- first angle (from the bottom-left, turning up) where the first button clears the bar
			local start = RING_START
			while start > RING_START - 60 and onBar(polar(RING_R, start), shown[1][2]) do
				start -= 2
			end
			-- spread the rest evenly up to the last spot the full ring would use, so nothing reaches
			-- round into JUMP; if that squeezes them, push the ring out a little so they never touch
			local last = RING_START - 4 * RING_STEP
			local step = if #shown > 1 then math.min(RING_STEP, (start - last) / (#shown - 1)) else RING_STEP
			local r = RING_R
			if step < RING_STEP then
				r = math.max(RING_R, (biggest + 8) / (2 * math.sin(math.rad(step) / 2)))
			end
			for k, entry in shown do
				put(entry[1], entry[2], polar(r, start - (k - 1) * step))
			end
		end
		for _, entry in layout.Outer or {} do
			put(entry[1], entry[2], polar(OUTER_R, entry[3]))
		end
	end
	-- top-right pills (not while downed: nothing to open). v141: STORE is first, wider and gold,
	-- and gives a little wiggle every few seconds so it's easy to spot.
	if ctx ~= "Hidden" and ctx ~= "Downed" then
		local x = size.X - 8
		local h = math.floor(30 * math.min(s, 1.25))
		local w = math.floor(58 * math.min(s, 1.25))
		for _, id in PILLS do
			local b = buttons[id]
			-- (v162: HIDE UI leaves only MENU up here)
			if not (State.HideUI and id ~= "Menu") and refresh(b, ctx) then
				want[id] = true
				local bw = if id == "Store" then math.floor(w * 1.3) else w
				local bh = if id == "Store" then math.floor(h * 1.15) else h
				b.Holder.Size = UDim2.fromOffset(bw, bh)
				b.Holder.Position = UDim2.fromOffset(x - bw / 2, 6 + bh / 2)
				x -= bw + 6
				if id == "Store" and os.clock() - storeWiggle > 7 then
					storeWiggle = os.clock()
					b.Holder.Rotation = -8
					TweenService:Create(b.Holder, TweenInfo.new(0.7, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
				end
			end
		end
		-- v162: HIDE sits on the right edge, under the money strip (PickupFeedUI leaves room for it)
		local b = buttons.Hide
		refresh(b, ctx)
		want.Hide = not player:GetAttribute("DinoFree") and not SURVIVAL -- (v175: nothing to hide in a run)
		if not State.HideUI or not hidePillTop then
			local hud = player.PlayerGui:FindFirstChild("PH_HUD")
			local wallet = hud and hud:FindFirstChild("Root") and hud.Root:FindFirstChild("Wallet")
			hidePillTop = if SURVIVAL then 12 else 84
			if wallet and not SURVIVAL and wallet:IsA("GuiObject") and wallet.AbsoluteSize.Y > 0 then
				hidePillTop = math.floor(wallet.AbsolutePosition.Y + wallet.AbsoluteSize.Y - gui.AbsolutePosition.Y + 8)
			end
		end
		b.Holder.Size = UDim2.fromOffset(w, h)
		b.Holder.Position = UDim2.fromOffset(size.X - 8 - w / 2, (hidePillTop :: number) + h / 2)
		if ctx == "Dino" then
			local z = buttons.Zoom
			refresh(z, ctx)
			want.Zoom = true
			z.Holder.Size = UDim2.fromOffset(w, h)
			-- (the free T-Rex turn has no HIDE button: ZOOM takes its place)
			z.Holder.Position = UDim2.fromOffset(size.X - 8 - w / 2, (hidePillTop :: number) + h / 2 + (if want.Hide then h + 8 else 0))
		end
	end
	for id, b in buttons do
		local on = want[id] == true
		if shown[id] ~= on then
			shown[id] = on
			b.Holder.Visible = on
			if not on then
				release(b)
			end
		end
	end

	-- hold BITE to keep chomping (the cooldown paces it)
	if biteHeld and ctx == "Dino" and os.clock() - lastAutoBite > 0.15 then
		lastAutoBite = os.clock()
		callAction("PH_DinoBite", Enum.UserInputState.Begin, nil)
	end
	jumpCtx = ctx
end

-- Runs right after Roblox's ControlModule (which writes Humanoid.Jump from its own buttons every
-- frame): a tap jumps once, holding JUMP keeps hopping like Roblox's own button.
local function applyJump()
	if not jumpPulse and not jumpHeld then
		return
	end
	local pulse = jumpPulse
	jumpPulse = false
	if jumpCtx == "Hidden" or jumpCtx == "Off" then
		return
	end
	-- in a seat a single press is EXIT; don't keep re-jumping into the next seat
	local seated = jumpCtx == "Drive" or jumpCtx == "Gunner" or jumpCtx == "Passenger"
	local h = humanoid()
	if h and (pulse or not seated) then
		h.Jump = true
	end
end

-- Init ---------------------------------------------------------------------------------------------------------

function MobileControls.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_MobileControls"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 35 -- above the HUD / boss bar, below the tablet and pop-up menus
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- a finger landing on a button presses it (several fingers / buttons at once is fine).
	-- v160: Roblox itself says which button the finger is on (each button is a TextButton). v158 did
	-- its own maths on the touch position plus the top-bar inset: right in Studio's device simulator,
	-- but on a real phone the touch position already counts from the top, so every tap was tested one
	-- top bar BELOW the finger (you had to tap above JUMP, taps pressed the button underneath).
	local claimed = setmetatable({}, { __mode = "k" }) -- one finger presses one button
	for id in DEFS do
		local b = makeButton(id)
		b.Holder.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if not gui.Enabled or (t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1) then
				return
			end
			if claimed[input] then
				return
			end
			claimed[input] = true
			press(b, input)
		end)
	end
	-- finger lifted (anywhere, even after sliding off the button) = release; drag on FIRE / BITE = look
	UserInputService.InputEnded:Connect(function(input)
		for _, b in buttons do
			local held = b.Input
			if held and (held == input or (held.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
				release(b, input)
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		for id, b in buttons do
			if b.Input == input and ACTIONS[id] and ACTIONS[id].drag then
				Camera().AddLook(Vector2.new(input.Delta.X, input.Delta.Y))
			end
		end
	end)

	-- landscape only: the layout is built for a sideways phone
	pcall(function()
		if Device.IsMobile() then
			player:WaitForChild("PlayerGui").ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
		end
	end)

	RunService.RenderStepped:Connect(step)
	RunService:BindToRenderStep("PH_MobileJump", Enum.RenderPriority.Input.Value + 5, applyJump)
end

function MobileControls.IsActive(): boolean
	return gui ~= nil and gui.Enabled
end

return MobileControls
