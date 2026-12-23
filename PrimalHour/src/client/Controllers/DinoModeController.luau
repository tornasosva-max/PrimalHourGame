-- DinoModeController: the client side of playing as a dino.
--  LMB bite, 1/2/3 abilities (mobile buttons too), dino camera, leap/charge/dive/sprint/
--  flight movement, the hunger + ability HUD, and the victim side (knockback, stun).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local DinoMode = require(Shared.Config.DinoMode)
local Dinos = require(Shared.Config.Dinos).List
local Net = require(Shared.Modules.Net)

local Controllers = script.Parent
local State = require(Controllers.State)
local Actions = require(Controllers.Actions)
local CameraController = require(Controllers.CameraController)
local MovementController = require(Controllers.MovementController)
local UIKit = require(Controllers.Parent.UI.UIKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local DinoModeController = {}

local cooldowns: { [number]: number } = {}
local flying = false
local flyMover: LinearVelocity? = nil
local flyAlign: AlignOrientation? = nil
local flyVelocity = Vector3.zero -- eased, so flight feels like gliding instead of snapping
local hud = {} :: any

-- WASD / thumbstick as (x = right, z = back) relative to the camera. Read from the Humanoid's
-- MoveDirection (the movement scripts keep feeding it while we fly), so keyboard, gamepad and the
-- touch stick all work the same.
local function moveVector(): Vector3
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not hum then
		return Vector3.zero
	end
	local md = hum.MoveDirection
	local cam = workspace.CurrentCamera.CFrame
	local flatLook = Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z)
	local flatRight = Vector3.new(cam.RightVector.X, 0, cam.RightVector.Z)
	if flatLook.Magnitude < 0.01 or md.Magnitude < 0.05 then
		return Vector3.zero
	end
	return Vector3.new(md:Dot(flatRight.Unit), 0, -md:Dot(flatLook.Unit))
end

local function character()
	return player.Character
end

local function rootPart(): BasePart?
	local c = character()
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function species(): string?
	local c = character()
	return c and c:GetAttribute("IsDino") and c:GetAttribute("Species") or nil
end

local function aimPoint(): Vector3
	local cam = workspace.CurrentCamera
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character(), cam }
	local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 150, params)
	return if hit then hit.Position else cam.CFrame.Position + cam.CFrame.LookVector * 150
end

local function use(slot: number)
	local sp = species()
	if not sp or State.TabletOpen then
		return
	end
	-- a click on a menu (evolve panel, Alt cursor) isn't a bite; ability keys always work
	if slot == 0 and State.IsMouseFree() then
		return
	end
	local cd
	if slot == 0 then
		cd = math.max(0.7, Dinos[sp].AttackCooldown * 0.7)
	else
		local a = (DinoMode.Abilities[sp] or {})[slot]
		if not a then
			return
		end
		cd = a.Cooldown
	end
	if os.clock() < (cooldowns[slot] or 0) then
		return
	end
	cooldowns[slot] = os.clock() + cd
	Net.Get("DinoAbility"):FireServer(slot, aimPoint())
end

-- Movement abilities ----------------------------------------------------------------------------------------

local function impulse(velocity: Vector3)
	local r = rootPart()
	if r then
		r.AssemblyLinearVelocity = velocity
	end
end

local function stopFlight()
	flying = false
	if flyAlign then
		flyAlign:Destroy()
		flyAlign = nil
	end
	if flyMover then
		local a = flyMover.Attachment0
		flyMover:Destroy()
		if a then
			a:Destroy()
		end
		flyMover = nil
	end
	local c = character()
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = false
		hum.AutoRotate = true
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end

-- Flying: the Humanoid stops walking (PlatformStand) and we drive the body ourselves.
--   W/A/S/D (or the stick) fly level; look clearly up + W = climb, look down + W = dive
--   Space = straight up, Ctrl = straight down, Shift = fly faster. Let go = hover.
--   Flyers also take off by pressing Space again while in the air (double jump).
--   Hold Ctrl (DOWN) near the ground to land, or press the Flight ability again to drop.
local function startFlight()
	local r = rootPart()
	local c = character()
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not r or not hum then
		return
	end
	stopFlight()
	flying = true
	hum.PlatformStand = true
	hum.AutoRotate = false
	local att = Instance.new("Attachment")
	att.Name = "PH_FlyAttachment"
	att.Parent = r
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = math.huge
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VectorVelocity = Vector3.new(0, 35, 0)
	lv.Parent = r
	flyMover = lv
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.MaxTorque = math.huge
	align.Responsiveness = 18
	align.CFrame = r.CFrame
	align.Parent = r
	flyAlign = align
	flyVelocity = Vector3.new(0, 35, 0) -- a hop into the air on take-off
end

local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Exclude

local function stepFlight(dt: number)
	local r = rootPart()
	local c = character()
	if not r or not c or not flyMover then
		return
	end
	local cam = workspace.CurrentCamera.CFrame
	local mv = moveVector()
	-- level flight by default; you only climb / dive when you clearly look up or down
	local flatLook = Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z).Unit
	local flatRight = Vector3.new(cam.RightVector.X, 0, cam.RightVector.Z).Unit
	local dir = flatRight * mv.X - flatLook * mv.Z
	if dir.Magnitude > 1 then
		dir = dir.Unit
	end
	local lookY = cam.LookVector.Y
	local pitchClimb = if math.abs(lookY) > 0.3 then (lookY - math.sign(lookY) * 0.3) / 0.7 else 0
	local fast = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or State.Sprinting
	local speed = math.clamp(((c:GetAttribute("DinoRun") or 40) * 1.25), 45, 90) * (if fast then 1.6 else 1)
	local vertical = 0
	local goingDown = false
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.ButtonA) or State.MobileUp then
		vertical = 30
	elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.ButtonL1) or State.MobileDown then
		vertical = -34
		goingDown = true
	end
	-- moving forward while looking up / down climbs / dives
	local forward = -mv.Z
	vertical += forward * pitchClimb * speed * 0.8
	local want = dir * speed + Vector3.new(0, vertical, 0)
	-- a gentle bob while hovering so it looks alive
	if want.Magnitude < 1 then
		want = Vector3.new(0, math.sin(os.clock() * 2) * 1.5, 0)
	end
	flyVelocity = flyVelocity:Lerp(want, 1 - math.exp(-4 * dt))
	-- don't fly into the sky forever
	if r.Position.Y > 700 and flyVelocity.Y > 0 then
		flyVelocity = Vector3.new(flyVelocity.X, 0, flyVelocity.Z)
	end
	flyMover.VectorVelocity = flyVelocity
	-- face where you're flying (or where the camera looks when hovering), banking into turns
	local flat = Vector3.new(flyVelocity.X, 0, flyVelocity.Z)
	local face = if flat.Magnitude > 4 then flat.Unit else Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z).Unit
	local pitchTilt = math.clamp(-flyVelocity.Y / 120, -0.35, 0.35)
	local bank = math.clamp(-mv.X * 0.35, -0.35, 0.35)
	if flyAlign then
		flyAlign.CFrame = CFrame.lookAt(Vector3.zero, face) * CFrame.Angles(pitchTilt, 0, bank)
	end
	-- near the ground: holding DOWN lands you; otherwise you skim over it instead of crashing
	if flyVelocity.Y < 0 then
		landParams.FilterDescendantsInstances = { c }
		local hum = c:FindFirstChildOfClass("Humanoid")
		local reach = (if hum then hum.HipHeight else 3) + r.Size.Y / 2 + 3
		if workspace:Raycast(r.Position, Vector3.new(0, -reach, 0), landParams) then
			if goingDown then
				stopFlight()
				return
			end
			flyVelocity = Vector3.new(flyVelocity.X, 0, flyVelocity.Z)
			flyMover.VectorVelocity = flyVelocity
		end
	end
end

local function onMove(data)
	local r = rootPart()
	if not r then
		return
	end
	if data.Kind == "Leap" and typeof(data.To) == "Vector3" then
		local to = (data.To - r.Position)
		local flat = Vector3.new(to.X, 0, to.Z)
		local dir = if flat.Magnitude > 0.1 then flat.Unit else r.CFrame.LookVector
		-- airborne first, or the Humanoid's ground friction eats the leap
		local hum = character() and (character() :: Model):FindFirstChildOfClass("Humanoid")
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
		local v = dir * (data.Speed or 60) + Vector3.new(0, 38, 0)
		impulse(v)
		-- keep the horizontal push for a moment while the Humanoid settles into the jump
		local endT = os.clock() + 0.35
		local conn
		conn = RunService.Heartbeat:Connect(function()
			local rp = rootPart()
			if not rp or os.clock() > endT then
				conn:Disconnect()
				return
			end
			local cur = rp.AssemblyLinearVelocity
			rp.AssemblyLinearVelocity = Vector3.new(v.X, cur.Y, v.Z)
		end)
	elseif data.Kind == "Charge" then
		local endT = os.clock() + (data.Duration or 1.5)
		local conn
		conn = RunService.Heartbeat:Connect(function()
			local rp = rootPart()
			if not rp or os.clock() > endT then
				conn:Disconnect()
				return
			end
			local look = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
			local v = rp.AssemblyLinearVelocity
			rp.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0) + look.Unit * (data.Speed or 50)
		end)
	elseif data.Kind == "Sprint" then
		MovementController.SpeedMultiplier = data.Multiplier or 1.5
		task.delay(data.Duration or 5, function()
			MovementController.SpeedMultiplier = 1
		end)
	elseif data.Kind == "ToggleFlight" then
		if flying then
			stopFlight()
		else
			startFlight()
		end
	elseif data.Kind == "Dive" and typeof(data.To) == "Vector3" then
		local was = flying
		stopFlight()
		local hum = character() and (character() :: Model):FindFirstChildOfClass("Humanoid")
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		impulse((data.To - r.Position).Unit * 120)
		if was then
			task.delay(1.2, startFlight)
		end
	end
end

-- HUD ---------------------------------------------------------------------------------------------------------

local MAGENTA = Color3.fromRGB(220, 50, 200)

local function bar(parent: Instance, y: number, label: string, color: Color3): (Frame, TextLabel)
	local name = UIKit.Label({ Text = label, TextSize = 10, TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(12, y - 2), Size = UDim2.fromOffset(62, 12), Parent = parent })
	local track = Instance.new("Frame")
	hud.bars = hud.bars or {}
	table.insert(hud.bars, { Name = name, Track = track, Y = y })
	track.BackgroundColor3 = Theme.PanelLight
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(76, y)
	track.Size = UDim2.new(1, -88, 0, 9)
	track.Parent = parent
	UIKit.Corner(track, 3)
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = color
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = track
	UIKit.Corner(fill, 3)
	local txt = UIKit.Label({ Text = "", TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 3, TextStrokeTransparency = 0.4, Parent = track })
	return fill, txt
end

local function buildHud()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_DinoHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local panel = UIKit.Panel({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18), Size = UDim2.fromOffset(330, 262), Parent = gui })
	hud.stroke = UIKit.Stroke(panel, MAGENTA, 2, 0.2)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local Device = require(Controllers.Device)
	-- v159 phones: a small, readable card at the top-left: name + level, the four bars and TURN HUMAN.
	-- (The abilities, side and EVOLVE already have their own round buttons on the right, so the card
	-- doesn't list them again; the old full panel shrunk to half size and the text was unreadable.)
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		local mobile = Device.IsMobile()
		hud.compact = mobile
		if mobile then
			panel.AnchorPoint = Vector2.new(0, 0)
			panel.Position = UDim2.fromOffset(8, 4)
			panel.Size = UDim2.fromOffset(230, 132)
			scale.Scale = math.clamp(vp.Y / 430, 0.7, 1)
		else
			panel.AnchorPoint = Vector2.new(1, 1)
			panel.Position = UDim2.new(1, -18, 1, -18)
			panel.Size = UDim2.fromOffset(330, 262)
			scale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 800), 0.65, 1.1)
		end
		if hud.human then
			hud.chip.Visible = not mobile
			hud.footer.Visible = not mobile
			for i = 0, 3 do
				hud.rows[i].Frame.Visible = not mobile
			end
			for k, b in hud.bars or {} do
				local y = if mobile then 32 + (k - 1) * 16 else b.Y
				b.Name.Position = UDim2.fromOffset(12, y - 2)
				b.Track.Position = UDim2.fromOffset(76, y)
			end
			-- TURN HUMAN: inside the card on phones (under it, the backpack pill / ADMIN tab covered it)
			local h = hud.human :: TextButton
			if mobile then
				h.AnchorPoint = Vector2.new(0, 1)
				h.Position = UDim2.new(0, 12, 1, -8)
				h.Size = UDim2.new(1, -24, 0, 26)
			else
				h.AnchorPoint = Vector2.new(1, 1)
				h.Position = UDim2.new(1, 0, 0, -6)
				h.Size = UDim2.fromOffset(150, 28)
			end
		end
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	hud.rescale = rescale
	hud.title = UIKit.Label({ Text = "", FontFace = Theme.Display, TextSize = 16, TextColor3 = MAGENTA, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -90, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = panel })
	hud.level = UIKit.Label({ Text = "", FontFace = Theme.Mono, TextSize = 13, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(80, 18), Parent = panel })
	-- side chip
	local chip = Instance.new("TextButton")
	chip.Text = ""
	chip.AutoButtonColor = true
	chip.Position = UDim2.fromOffset(12, 32)
	chip.Size = UDim2.new(1, -24, 0, 24)
	chip.Parent = panel
	UIKit.Corner(chip, 6)
	hud.chip = chip
	hud.chipText = UIKit.Label({ Text = "", FontFace = Theme.Mono, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = chip })
	chip.Activated:Connect(function()
		DinoModeController.ToggleSide()
	end)
	hud.hp, hud.hpText = bar(panel, 66, "HEALTH", Color3.fromRGB(110, 220, 140))
	hud.stam, hud.stamText = bar(panel, 82, "STAMINA", Color3.fromRGB(90, 200, 255))
	hud.hunger, hud.hungerText = bar(panel, 98, "HUNGER", Theme.Accent)
	hud.xp, hud.xpText = bar(panel, 114, "XP", MAGENTA)
	hud.rows = {}
	for i = 0, 3 do
		local row = Instance.new("Frame")
		row.BackgroundColor3 = Theme.PanelLight
		row.BackgroundTransparency = 0.2
		row.Position = UDim2.fromOffset(12, 132 + i * 24)
		row.Size = UDim2.new(1, -24, 0, 20)
		row.ClipsDescendants = true
		row.Parent = panel
		UIKit.Corner(row, 4)
		local cd = Instance.new("Frame")
		cd.BorderSizePixel = 0
		cd.BackgroundColor3 = Color3.new(0, 0, 0)
		cd.BackgroundTransparency = 0.45
		cd.Size = UDim2.fromScale(0, 1)
		cd.ZIndex = 2
		cd.Parent = row
		local label = UIKit.Label({ Text = "", TextSize = 12, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), ZIndex = 3, Parent = row })
		hud.rows[i] = { Frame = row, Cd = cd, Label = label }
	end
	-- TURN HUMAN button sitting on top of the panel
	local human = Instance.new("TextButton")
	human.Name = "TurnHuman"
	human.Text = "TURN HUMAN  [H]"
	human.FontFace = Theme.Display
	human.TextSize = 13
	human.TextColor3 = Color3.fromRGB(30, 24, 16)
	human.BackgroundColor3 = Color3.fromRGB(235, 225, 200)
	human.AnchorPoint = Vector2.new(1, 1)
	human.Position = UDim2.new(1, 0, 0, -6)
	human.Size = UDim2.fromOffset(150, 28)
	human.Parent = panel
	UIKit.Corner(human, 7)
	UIKit.Stroke(human, Color3.new(0, 0, 0), 1.5, 0.3)
	human.Activated:Connect(function()
		DinoModeController.TurnHuman()
	end)
	hud.human = human
	hud.footer = UIKit.Label({ Text = "", FontFace = Theme.Mono, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(12, 232), Size = UDim2.new(1, -24, 0, 18), Parent = panel })

	-- hit feedback under the crosshair
	hud.pop = UIKit.Label({ Text = "", FontFace = Theme.Display, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromOffset(420, 30), TextStrokeTransparency = 0.3, TextTransparency = 1, TextStrokeColor3 = Color3.new(0, 0, 0), Parent = gui })
	hud.gui = gui
	rescale() -- (again, now that every part exists)
end

local function abilityCooldown(sp: string, slot: number): number
	if slot == 0 then
		return math.max(0.7, Dinos[sp].AttackCooldown * 0.7)
	end
	local a = (DinoMode.Abilities[sp] or {})[slot]
	return a and a.Cooldown or 1
end

local function updateHud()
	local sp = species()
	hud.gui.Enabled = sp ~= nil and not State.TabletOpen
	if not sp then
		return
	end
	local c = character() :: Model
	local side = c:GetAttribute("DinoSide") or "Good"
	local sideCfg = DinoMode.Sides[side] or DinoMode.Sides.Good
	hud.stroke.Color = sideCfg.Color
	hud.title.Text = string.upper(Dinos[sp].DisplayName)
	hud.title.TextColor3 = sideCfg.Color
	hud.level.Text = `LV {player:GetAttribute("DinoLevel") or 1}`
	hud.chip.BackgroundColor3 = sideCfg.Color:Lerp(Color3.new(0, 0, 0), 0.55)
	local mobile = require(Controllers.Device).IsMobile()
	hud.human.Text = if mobile then "TURN HUMAN" else "TURN HUMAN  [H]"
	if mobile ~= hud.compact then
		hud.rescale()
	end
	local sideKey = if mobile then "SIDE button:" else "[G]"
	hud.chipText.Text = if side == "Good" then `GUARDIAN · protects Rangers   {sideKey} go Rogue` else `ROGUE · hunts Rangers   {sideKey} go Guardian`
	hud.chipText.TextColor3 = sideCfg.Color:Lerp(Color3.new(1, 1, 1), 0.5)
	local hp, max = c:GetAttribute("Health") or 0, c:GetAttribute("MaxHealth") or 1
	hud.hp.Size = UDim2.fromScale(math.clamp(hp / max, 0, 1), 1)
	hud.hpText.Text = `{math.ceil(hp)} / {math.floor(max)}`
	hud.stam.Size = UDim2.fromScale(math.clamp(State.Stamina or 1, 0, 1), 1)
	hud.stamText.Text = if State.Sprinting then "SPRINTING" else ""
	local hunger = player:GetAttribute("Hunger") or 100
	hud.hunger.Size = UDim2.fromScale(hunger / 100, 1)
	hud.hunger.BackgroundColor3 = if hunger < 25 then Theme.Danger elseif hunger > 70 then Color3.fromRGB(110, 220, 140) else Theme.Accent
	hud.hungerText.Text = if hunger > 70 then "FED +20% DMG" elseif hunger < 25 then "STARVING" else ""
	local need = player:GetAttribute("DinoXPNeed") or 0
	local xp = player:GetAttribute("DinoXP") or 0
	hud.xp.Size = UDim2.fromScale(if need > 0 then math.clamp(xp / need, 0, 1) else 1, 1)
	hud.xpText.Text = if need > 0 then `{math.floor(xp)} / {need}` else "MAX LEVEL"
	local names = { [0] = "BITE" }
	for i, a in DinoMode.Abilities[sp] or {} do
		names[i] = string.upper(a.Name)
	end
	for i = 0, 3 do
		local row = hud.rows[i]
		local left = (cooldowns[i] or 0) - os.clock()
		local key = if i == 0 then "LMB" else tostring(i)
		local prefix = if mobile then "" else `[{key}]  `
		row.Label.Text = `{prefix}{names[i] or "-"}` .. (if left > 0 then `   {math.ceil(left)}s` else "")
		row.Label.TextColor3 = if left > 0 then Theme.TextDim else Theme.Text
		row.Cd.Size = UDim2.fromScale(if left > 0 then math.clamp(left / abilityCooldown(sp, i), 0, 1) else 0, 1)
	end
	local pts = player:GetAttribute("DinoPoints") or 0
	if mobile and pts > 0 then
		hud.level.Text ..= `  +{pts}!` -- (stat points to spend: tap EVOLVE)
	end
	local evo = if mobile then "TAP EVOLVE" else "[P] EVOLVE"
	hud.footer.Text = if pts > 0 then `{evo} · {pts} STAT POINT{if pts == 1 then "" else "S"}!` else (if mobile then "TAP EVOLVE TO SPEND POINTS" else "[P] EVOLVE · SHIFT SPRINT")
	hud.footer.TextColor3 = if pts > 0 then Theme.Accent else Theme.TextDim
end

local popToken = 0
local function popup(text: string, color: Color3)
	popToken += 1
	local token = popToken
	local pop = hud.pop :: TextLabel
	pop.Text = text
	pop.TextColor3 = color
	pop.TextTransparency = 0
	pop.TextStrokeTransparency = 0.3
	pop.Position = UDim2.fromScale(0.5, 0.58)
	pop.TextSize = 26
	game:GetService("TweenService"):Create(pop, TweenInfo.new(0.15), { TextSize = 22 }):Play()
	task.delay(1.1, function()
		if token == popToken then
			game:GetService("TweenService"):Create(pop, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.fromScale(0.5, 0.55) }):Play()
		end
	end)
end

local function onHits(data)
	if type(data) ~= "table" then
		return
	end
	local name = string.upper(tostring(data.Name or "ATTACK"))
	local Sfx = require(Controllers.SfxController)
	if (data.Healed or 0) > 0 then
		popup(`{name}  +{data.Healed} HEALED`, Color3.fromRGB(110, 230, 150))
		Sfx.Fx("DinoHeal", nil, 0.5, 1.3)
	elseif (data.Hits or 0) > 0 then
		local dmg = if (data.Damage or 0) > 0 then `  {data.Damage} DMG` else ""
		popup(`{name}  HIT ×{data.Hits}{dmg}`, Color3.fromRGB(255, 200, 80))
		Sfx.Play2D(require(Shared.Config.Audio).Sfx.HitMarker, 0.6, 0.9 + math.min(data.Hits, 5) * 0.05)
		local CameraShake = Controllers:FindFirstChild("CameraShake")
		if CameraShake then
			pcall(function()
				require(CameraShake).Shake(0.25, 0.15)
			end)
		end
	elseif data.Type == "Bite" or data.Type == "TailSweep" or data.Type == "Stomp" or data.Type == "BiteShake" or data.Type == "Pounce" or data.Type == "Charge" or data.Type == "Spit" or data.Type == "FireBreath" or data.Type == "DiveBomb" then
		popup(`{name}  MISS`, Theme.TextDim)
		Sfx.Fx("MeleeWhoosh", nil, 0.35, 0.7)
	else
		popup(name, Color3.fromRGB(200, 220, 255))
	end
end

-- Side / evolve ------------------------------------------------------------------------------------------------

local sideBusy = false
function DinoModeController.ToggleSide()
	local c = character()
	if not c or not c:GetAttribute("IsDino") or sideBusy then
		return
	end
	sideBusy = true
	local want = if c:GetAttribute("DinoSide") == "Bad" then "Good" else "Bad"
	local ShopKit = require(Controllers.Parent.UI.ShopKit)
	local res = ShopKit.Invoke("DinoMode", "SetSide", want)
	if type(res) == "table" and res.Ok then
		require(Controllers.SfxController).Fx("DinoBuff", nil, 0.9, if want == "Good" then 1.25 else 0.75)
	end
	sideBusy = false
end

-- Turn back into a Ranger (key H, or the TURN HUMAN button on the dino panel).
local reverting = false
function DinoModeController.TurnHuman()
	if reverting or not species() then
		return
	end
	reverting = true
	stopFlight()
	require(Controllers.Parent.UI.ShopKit).Invoke("DinoMode", "Revert")
	task.delay(1, function()
		reverting = false
	end)
end

local function toggleEvolve()
	local sp = species()
	if sp then
		require(Controllers.Parent.UI.DinoEvolveUI).Toggle(sp)
	end
end

-- Mobile button pad reads these ---------------------------------------------------------------------------------

-- (name, seconds left, full cooldown) for slot 0 = bite, 1..3 = abilities; nil if the slot is empty
function DinoModeController.AbilityInfo(slot: number): (string?, number, number)
	local sp = species()
	if not sp then
		return nil, 0, 1
	end
	local name
	if slot == 0 then
		name = "BITE"
	else
		local a = (DinoMode.Abilities[sp] or {})[slot]
		if not a then
			return nil, 0, 1
		end
		name = string.upper(a.Name)
	end
	return name, math.max(0, (cooldowns[slot] or 0) - os.clock()), abilityCooldown(sp, slot)
end

function DinoModeController.IsFlying(): boolean
	return flying
end

-- Init ---------------------------------------------------------------------------------------------------------

-- High-priority bindings: while you're a dino these win over the Ranger keys (G throw, P photo,
-- gamepad Y alt-fire...) so an ability press is never swallowed.
local PRIORITY = Enum.ContextActionPriority.High.Value + 100

local function bindDino(name: string, fn: () -> (), ...)
	Actions.BindAtPriority(name, function(_, state)
		if not State.DinoMode then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			fn()
		end
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, ...)
end

function DinoModeController.Init()
	buildHud()

	Actions.BindAtPriority("PH_DinoBite", function(_, state)
		if not State.DinoMode then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			use(0)
		end
		return Enum.ContextActionResult.Pass
	end, false, PRIORITY, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
	bindDino("PH_DinoA1", function() use(1) end, Enum.KeyCode.One, Enum.KeyCode.KeypadOne, Enum.KeyCode.ButtonX)
	bindDino("PH_DinoA2", function() use(2) end, Enum.KeyCode.Two, Enum.KeyCode.KeypadTwo, Enum.KeyCode.ButtonY)
	bindDino("PH_DinoA3", function() use(3) end, Enum.KeyCode.Three, Enum.KeyCode.KeypadThree, Enum.KeyCode.ButtonB)
	bindDino("PH_DinoSide", DinoModeController.ToggleSide, Enum.KeyCode.G, Enum.KeyCode.DPadLeft)
	bindDino("PH_DinoEvolve", toggleEvolve, Enum.KeyCode.P, Enum.KeyCode.DPadDown)
	bindDino("PH_DinoHuman", DinoModeController.TurnHuman, Enum.KeyCode.H)

	-- flyers: Space while already in the air takes off (no need to find the Flight ability)
	UserInputService.JumpRequest:Connect(function()
		local sp = species()
		if not sp or flying or not (Dinos[sp] and Dinos[sp].Flyer) then
			return
		end
		local hum = character() and (character() :: Model):FindFirstChildOfClass("Humanoid")
		if hum and hum:GetState() == Enum.HumanoidStateType.Freefall then
			for slot, a in DinoMode.Abilities[sp] or {} do
				if a.Type == "Flight" then
					use(slot)
					break
				end
			end
		end
	end)

	Net.Get("ItemFx").OnClientEvent:Connect(function(kind, _, data)
		if kind == "DinoMove" then
			onMove(data or {})
		elseif kind == "DinoHits" then
			onHits(data)
		elseif kind == "Knock" and data and typeof(data.Velocity) == "Vector3" then
			require(script.Parent.Knock).Special(data.Velocity) -- (v166: capped, and never moves a car)
		elseif kind == "RevealRangers" then
			local made = {}
			for _, p in Players:GetPlayers() do
				if p ~= player and p.Character and not p.Character:GetAttribute("IsDino") then
					local h = Instance.new("Highlight")
					h.Adornee = p.Character
					h.FillColor = Color3.fromRGB(80, 255, 220)
					h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					h.Parent = workspace.CurrentCamera
					table.insert(made, h)
				end
			end
			task.delay(data and data.Duration or 8, function()
				for _, h in made do
					h:Destroy()
				end
			end)
		end
	end)

	RunService.RenderStepped:Connect(function(dt)
		local sp = species()
		local isDino = sp ~= nil
		if isDino ~= State.DinoMode then
			State.Set("DinoMode", isDino)
			if not isDino then
				stopFlight()
				CameraController.SetProfile("Ranger")
				require(Controllers.Parent.UI.DinoEvolveUI).Close()
			end
		end
		if isDino then
			local size = (character() :: Model):GetAttribute("Size") or 4
			local profile = if size >= 12 then "DinoLarge" else "DinoSmall"
			if State.CameraProfile ~= profile then
				CameraController.SetProfile(profile)
			end
			-- bigger dinos pull the camera further out (and further still while flying)
			CameraController.DinoScale = (if size >= 12 then math.clamp(0.55 + size / 22, 1, 2) else math.clamp(size / 4, 1, 1.5))
				* (if flying then 1.25 else 1)
		else
			CameraController.DinoScale = 1
			-- (phones/tablets: the labelled dino buttons live in UI/MobileControls)
		end
		if flying then
			if not isDino or not flyMover or not flyMover.Parent then
				stopFlight()
			else
				stepFlight(dt)
			end
		end
		updateHud()
	end)
	player.CharacterAdded:Connect(function()
		stopFlight()
		table.clear(cooldowns)
	end)
end

return DinoModeController
