-- DinoClient: everything dinos look like on the client.
--  * procedural animation: leg cycles from speed, tail sway, head bob, bite, wing flaps,
--    grazing head-down, sleeping slump, death roll
--  * nametags: danger badge, species, level, health bar (only for nearby dinos)
--  * Shadowback night stealth, ability visuals (spit, fire breath, stomp ring, capture beam)
--  * player effects: blinded by spit, stunned by a roar
--  * [P] photographs the dino under the reticle (Journal research)

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local DinosConfig = require(Shared.Config.Dinos)
local Clock = require(Shared.Modules.DayNightClock)
local Net = require(Shared.Modules.Net)

local Controllers = script.Parent
local State = require(Controllers.State)
local MovementController = require(Controllers.MovementController)
local SettingsController = require(Controllers.SettingsController)
local UIKit = require(Controllers.Parent.UI.UIKit)
local Vfx = require(Controllers.Vfx)
local BossAnims = require(Controllers.BossAnims) -- v145: each boss's own animation layer
local StalkerAnims = require(Controllers.StalkerAnims) -- v177: how the Stalker walks, runs and gets scared
local T = require(Shared.Config.VfxTextures)
local SURVIVAL = require(Shared.Modules.Place).IsSurvival

local player = Players.LocalPlayer

local DinoClient = {}
-- v168: what your OWN dino is doing right now, written on the key press (DinoModeController)
DinoClient.Own = { AttackAt = -10, AttackStyle = "Bite", RoarAt = -10, AbilityKind = "", AbilityAt = -10, AbilityDuration = 0.8 }

type Anim = {
	Model: Model,
	Root: BasePart,
	Motors: { [string]: Motor6D },
	Phase: number,
	LastPos: Vector3?,
	Speed: number,
	Tag: BillboardGui?,
	Bar: Frame?,
	Stealth: boolean,
	Warned: boolean?,
	TagName: string?,
	-- animation state
	Seed: number,
	LastLook: Vector3?,
	YawRate: number,
	VSpeed: number,
	LookYaw: number,
	LookPitch: number,
	LastHealth: number,
	HitAt: number,
	HitSide: number,
	HitBig: number?,
	StumbleAt: number,
	LimpSide: number,
	Aura: boolean?,
	LastAttackAt: number?,
	LastStep: number,
	Dust: ParticleEmitter?,
	DustAtt: Attachment?,
	Accum: number,
	-- v122 fantasy-biome themes: "Candy" (jelly bounce), "Toy" (wind-up waddle), "Ice" (heavy, shivers)
	Theme: string?,
	Breath: ParticleEmitter?,
	NextBreath: number?,
	ShiverAt: number?,
	JellyAt: number?,
	-- v175: feet on the ground (see `standOn`)
	Soles: { any }?, SolesAt: number?, FootAt: number?, FootGoal: number?, FootLift: number?, PitchGoal: number?, FootPitch: number?,
}

local anims: { [Model]: Anim } = {}
local tagGui: Instance

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Nametag -----------------------------------------------------------------------------------------

local function buildTag(a: Anim)
	local model = a.Model
	local def = DinosConfig.List[model:GetAttribute("Species")]
	if not def then
		return
	end
	-- night bosses override name / danger / size through attributes
	local boss = model:GetAttribute("Boss") ~= nil or model:GetAttribute("Guardian") ~= nil -- v115 cave Elders too
	local displayName = model:GetAttribute("DisplayName") or def.DisplayName
	local size = model:GetAttribute("Size") or def.Size
	local danger = DinosConfig.DangerClasses[if boss then "Apex" else def.Danger]
	a.TagName = displayName
	if SURVIVAL then
		-- v175: only a thin bar, and only while somebody is fighting it. No names in the way of the fire.
		local g = Instance.new("BillboardGui")
		g.Name = "PH_DinoTag"
		g.ResetOnSpawn = false
		g.Adornee = a.Root
		g.Size = if boss then UDim2.fromOffset(150, 8) else UDim2.fromOffset(62, 6)
		g.StudsOffsetWorldSpace = Vector3.new(0, size * 0.6 + 1.6, 0)
		g.AlwaysOnTop = true
		g.MaxDistance = if boss then 500 else 130
		local back = Instance.new("Frame")
		back.BackgroundColor3 = Color3.fromRGB(20, 21, 28)
		back.BackgroundTransparency = 0.35
		back.BorderSizePixel = 0
		back.Size = UDim2.fromScale(1, 1)
		back.Parent = g
		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = Color3.fromRGB(255, 82, 72)
		fill.BorderSizePixel = 0
		fill.Size = UDim2.fromScale(1, 1)
		fill.Parent = back
		for _, f in { back, fill } do
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = f
		end
		g.Parent = tagGui
		a.Tag, a.Bar = g, fill
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "PH_DinoTag"
	gui.ResetOnSpawn = false
	gui.Adornee = a.Root
	gui.Size = if boss then UDim2.fromOffset(260, 46) else UDim2.fromOffset(170, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, size * 0.6 + 2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = if boss then 600 else 120 + def.Size * 4
	gui.Parent = tagGui
	local badge = Instance.new("Frame")
	badge.Size = UDim2.fromOffset(10, 10)
	badge.Position = UDim2.fromOffset(0, 3)
	badge.BackgroundColor3 = danger.Color
	badge.Rotation = 45
	badge.BorderSizePixel = 0
	badge.Parent = gui
	UIKit.Label({
		Text = if model:GetAttribute("Guardian") then `★ {string.upper(displayName)} ★  CAVE ELDER` elseif boss then `☠ {string.upper(displayName)} ☠  NIGHT BOSS` else `{string.upper(displayName)}  Lv{model:GetAttribute("Level") or 1}`,
		TextSize = if boss then 14 else 12,
		TextColor3 = danger.Color,
		TextStrokeTransparency = 0.4,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -16, 0, 16),
		Parent = gui,
	})
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Color3.fromRGB(30, 30, 28)
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(16, 19)
	track.Size = UDim2.new(1, -16, 0, 5)
	track.Parent = gui
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = danger.Color
	bar.BorderSizePixel = 0
	bar.Size = UDim2.fromScale(1, 1)
	bar.Parent = track
	UIKit.Label({ Name = "Status", Text = "", TextSize = 10, TextColor3 = Color3.fromRGB(150, 210, 255), TextStrokeTransparency = 0.5, Position = UDim2.fromOffset(16, 25), Size = UDim2.new(1, -16, 0, 12), Parent = gui })
	-- v152: a SLEEP bar (fills as the Lullaby Conch works) and a big "ASLEEP! CAPTURE IT" line, so a
	-- kid can see the capture coming instead of reading a tiny percentage
	gui.Size += UDim2.fromOffset(0, 26)
	local sleepTrack = Instance.new("Frame")
	sleepTrack.Name = "SleepTrack"
	sleepTrack.BackgroundColor3 = Color3.fromRGB(26, 34, 60)
	sleepTrack.BorderSizePixel = 0
	sleepTrack.Position = UDim2.fromOffset(16, 39)
	sleepTrack.Size = UDim2.new(1, -16, 0, 7)
	sleepTrack.Visible = false
	sleepTrack.Parent = gui
	local sleepFill = Instance.new("Frame")
	sleepFill.Name = "Fill"
	sleepFill.BackgroundColor3 = Color3.fromRGB(130, 170, 255)
	sleepFill.BorderSizePixel = 0
	sleepFill.Size = UDim2.fromScale(0, 1)
	sleepFill.Parent = sleepTrack
	UIKit.Label({ Name = "Big", Text = "", TextSize = 15, TextColor3 = Color3.fromRGB(255, 232, 110), TextStrokeTransparency = 0,
		Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, Parent = gui })
	a.Tag = gui
	a.Bar = bar
end

local occParams = RaycastParams.new()
occParams.FilterType = Enum.RaycastFilterType.Exclude
occParams.IgnoreWater = true
occParams.RespectCanCollide = true

-- v156: only the closest few dinos show a nametag (3 on phones, 5 on a computer). A herd used to stack
-- a dozen tags into one unreadable pile. Bosses, sleepy dinos and anything you're fighting always show.
local tagAllowed: { [Model]: boolean } = {}
local tagRankAt = 0
local function rankTags()
	local clock = os.clock()
	if clock - tagRankAt < 0.3 then
		return
	end
	tagRankAt = clock
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local origin = cam.CFrame.Position
	local list = {}
	for model, a in anims do
		if a.Root and a.Root.Parent then
			table.insert(list, { model, (a.Root.Position - origin).Magnitude })
		end
	end
	table.sort(list, function(x, y)
		return x[2] < y[2]
	end)
	local limit = if require(Controllers.Device).IsMobile() then 3 else 5
	table.clear(tagAllowed)
	for i, e in list do
		if i > limit then
			break
		end
		tagAllowed[e[1]] = true
	end
end

local function mustShowTag(model: Model, t: number): boolean
	if model:GetAttribute("Boss") ~= nil or model:GetAttribute("Guardian") ~= nil then
		return true
	end
	if (model:GetAttribute("Sedation") or 0) > 0 or (model:GetAttribute("SleepingUntil") or 0) > t then
		return true
	end
	-- the one you just hit
	return model:GetAttribute("LastAttacker") == player.UserId and (model:GetAttribute("HurtAt") or 0) > t - 6
end

local function updateTag(a: Anim)
	-- rebuild if the gui was cleared, or the name changed (a night boss's attributes arrive after it spawns)
	local wantName = a.Model:GetAttribute("DisplayName")
	if a.Tag and wantName and wantName ~= a.TagName then
		a.Tag:Destroy()
		a.Tag = nil
	end
	if not a.Tag or not a.Tag.Parent then
		buildTag(a)
	end
	if not a.Tag or not a.Bar then
		return
	end
	local model = a.Model
	local hp, max = model:GetAttribute("Health") or 0, model:GetAttribute("MaxHealth") or 1
	a.Bar.Size = UDim2.fromScale(math.clamp(hp / max, 0, 1), 1)
	local t = now()
	if SURVIVAL then
		a.Tag.Enabled = hp > 0 and hp < max and not a.Stealth and (model:GetAttribute("Boss") ~= nil or os.clock() - a.HitAt < 6)
		return
	end
	local status = ""
	local big = ""
	local sleepUntil = model:GetAttribute("SleepingUntil") or 0
	local sedation = model:GetAttribute("Sedation") or 0
	if sleepUntil > t then
		status = "ZZZ... ASLEEP"
		big = if model:GetAttribute("Capturable") then `ASLEEP! CAPTURE IT  {math.ceil(sleepUntil - t)}s` else "ASLEEP"
	elseif sedation > 0 then
		status = `SLEEPY {math.floor(sedation)}%`
	elseif model:GetAttribute("Enraged") then
		status = "ENRAGED"
	end
	local statusLabel = a.Tag:FindFirstChild("Status") :: TextLabel?
	if statusLabel then
		statusLabel.Text = status
	end
	local bigLabel = a.Tag:FindFirstChild("Big") :: TextLabel?
	if bigLabel then
		bigLabel.Text = big
	end
	local sleepTrack = a.Tag:FindFirstChild("SleepTrack") :: Frame?
	if sleepTrack then
		sleepTrack.Visible = sedation > 0 and sleepUntil <= t
		local fill = sleepTrack:FindFirstChild("Fill") :: Frame?
		if fill then
			fill.Size = UDim2.fromScale(math.clamp(sedation / 100, 0, 1), 1)
		end
	end
	local showTags = SettingsController.Get("DinoTags") ~= false or model:GetAttribute("Boss") ~= nil
	-- v114: no x-ray nametags. A dino behind a wall / rock / cave rock keeps its tag hidden
	-- (pinged dinos still show, that's the point of pinging).
	local clock = os.clock()
	if clock - ((a :: any).OccAt or 0) > 0.15 then
		(a :: any).OccAt = clock
		local cam = workspace.CurrentCamera
		local origin = cam.CFrame.Position
		occParams.FilterDescendantsInstances = { cam, player.Character :: Instance, model.Parent :: Instance }
		local size = model:GetAttribute("Size") or 4
		local visible = false
		for _, lift in { 0.5, size * 0.5 } do
			local target = a.Root.Position + Vector3.new(0, lift, 0)
			local hit = workspace:Raycast(origin, target - origin, occParams)
			if not hit or hit.Instance:IsDescendantOf(model) then
				visible = true
				break
			end
		end
		(a :: any).Occluded = not visible
	end
	-- v152: a sleepy / sleeping dino always shows its tag (the SLEEP bar and "CAPTURE IT" must never hide
	-- behind a fern while you're trying to catch it)
	local occluded = (a :: any).Occluded and not CollectionService:HasTag(model, "PingedDino") and sedation <= 0 and sleepUntil <= t
	rankTags()
	local inTop = tagAllowed[model] or mustShowTag(model, t) or CollectionService:HasTag(model, "PingedDino")
	a.Tag.Enabled = showTags and inTop and not occluded and not model:GetAttribute("Dead") and not (a.Stealth and not CollectionService:HasTag(model, "PingedDino"))
end

-- Animation ---------------------------------------------------------------------------------------

local function register(model: Instance)
	if not model:IsA("Model") or anims[model] then
		return
	end
	local root = model:WaitForChild("Root", 5) :: BasePart?
	if not root then
		return
	end
	local motors = {}
	for _, m in model:GetDescendants() do
		if m:IsA("Motor6D") then
			motors[m.Name] = m
		end
	end
	local a: Anim = {
		Model = model, Root = root, Motors = motors, Phase = math.random() * 10, LastPos = nil, Speed = 0, Tag = nil, Bar = nil, Stealth = false,
		Seed = math.random() * 100, LastLook = nil, YawRate = 0, VSpeed = 0, LookYaw = 0, LookPitch = 0,
		LastHealth = model:GetAttribute("Health") or 0, HitAt = -10, HitSide = 1, LastStep = 0, Accum = 0,
		StumbleAt = -10, LimpSide = if math.random() < 0.5 then -1 else 1,
		-- v135: biome creatures borrow a theme's walk (AnimStyle) without being a themed dino
		Theme = model:GetAttribute("Theme") or model:GetAttribute("AnimStyle"),
	}
	-- Woolly (Ice) dinos puff frosty breath from the snout every few seconds
	local skull = model:FindFirstChild("Skull") :: BasePart?
	if a.Theme == "Ice" and skull then
		local size0 = model:GetAttribute("Size") or 4
		local att = Instance.new("Attachment")
		att.Name = "PH_Breath"
		att.Position = Vector3.new(0, 0, -skull.Size.Z * 0.5)
		att.Parent = skull
		local e = Instance.new("ParticleEmitter")
		e.Texture = T.Dust
		e.Color = ColorSequence.new(Color3.fromRGB(236, 244, 252))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new(size0 * 0.05, size0 * 0.18)
		e.Lifetime = NumberRange.new(0.8, 1.3)
		e.Speed = NumberRange.new(size0 * 0.12, size0 * 0.25)
		e.SpreadAngle = Vector2.new(18, 18)
		e.EmissionDirection = Enum.NormalId.Front
		e.Drag = 2.5
		e.Rate = 0
		e.LightInfluence = 0.6
		e.Parent = att
		a.Breath = e
		a.NextBreath = os.clock() + math.random() * 3
	end
	-- dust puffs under big feet
	local size = model:GetAttribute("Size") or 4
	if size >= 10 and model:GetAttribute("Form") ~= "Flyer" then
		local att = Instance.new("Attachment")
		att.Name = "PH_Dust"
		att.Parent = root
		local e = Instance.new("ParticleEmitter")
		e.Texture = T.Dust
		e.Color = ColorSequence.new(Color3.fromRGB(165, 145, 118))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new(size * 0.12, size * 0.4)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-40, 40)
		e.Lifetime = NumberRange.new(0.7, 1.2)
		e.Speed = NumberRange.new(size * 0.15, size * 0.35)
		e.SpreadAngle = Vector2.new(80, 80)
		e.EmissionDirection = Enum.NormalId.Top
		e.Drag = 3
		e.Rate = 0
		e.LightInfluence = 1
		e.Parent = att
		a.Dust, a.DustAtt = e, att
	end
	-- v145: bosses (night bosses, Apex dinos) get their own idle/walk/attack/reaction/power layer
	a.Boss = BossAnims.ProfileFor(model)
	model:GetAttributeChangedSignal("Boss"):Connect(function()
		a.Boss = BossAnims.ProfileFor(model)
	end)
	anims[model] = a
	buildTag(a)
end

local function unregister(model: Instance)
	local a = anims[model :: Model]
	if a then
		if a.Tag then
			a.Tag:Destroy()
		end
		anims[model :: Model] = nil
	end
end

local function setT(a: Anim, name: string, cf: CFrame)
	local m = a.Motors[name]
	if m then
		m.Transform = cf
	end
end

-- Rotation `rot` (expressed in the parent's space) applied at a joint whose C0 is rotated:
-- Transform lives in the C0 frame, so conjugate by C0's rotation.
local function inJointSpace(m: Motor6D?, rot: CFrame): CFrame
	if not m then
		return rot
	end
	local c = m.C0.Rotation
	return c:Inverse() * rot * c
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- piecewise-linear keyframes: times {..}, values {..}
local function keys(t: number, times: { number }, values: { number }): number
	if t <= times[1] then
		return values[1]
	end
	for i = 2, #times do
		if t <= times[i] then
			local k = smooth((t - times[i - 1]) / (times[i] - times[i - 1]))
			return values[i - 1] + (values[i] - values[i - 1]) * k
		end
	end
	return values[#values]
end

local function nearestPlayerHead(pos: Vector3, range: number): Vector3?
	local best, bestD = nil, range
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local head = c and (c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")) :: BasePart?
		if head and not (c :: Model):GetAttribute("IsDino") then
			local d = (head.Position - pos).Magnitude
			if d < bestD then
				best, bestD = head.Position, d
			end
		end
	end
	return best
end

local ATTACK_T = { 0, 0.16, 0.3, 0.4, 0.62 }
local IDLE_DUR = { Sniff = 2.4, Shake = 1.1, Yawn = 1.8, Stretch = 1.8 } -- v117 idle actions (seconds)

-- Impact effects ---------------------------------------------------------------------------------------

-- Three glowing claw / tooth streaks across the spot in front of the dino that just struck.
local function slashFx(model: Model, style: string, size: number)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local cf = root.CFrame * CFrame.new(0, size * 0.1, -size * 0.55 - 2)
	local color = if style == "Headbutt" then Color3.fromRGB(255, 230, 170) else Color3.fromRGB(255, 70, 60)
	local len = math.clamp(size * 0.7, 3, 16)
	local s = len / 4
	if style == "Headbutt" then
		-- a blunt slam: impact star, a burst of dust and a ring of air
		Vfx.Emit("Impact", cf.Position, 1, { Color = color, Scale = 1.1 * s })
		Vfx.Emit("Dust", cf.Position, 4, { Color = Color3.fromRGB(200, 185, 160), Scale = 0.6 * s, Spread = 90 })
	elseif style == "TailWhip" then
		-- a wide sweeping arc
		Vfx.Slash(root.CFrame * CFrame.new(0, size * 0.1, -size * 0.3), len * 0.75, color, math.random() < 0.5)
	else
		-- bites / swipes: glowing claw marks with a few sparks
		Vfx.ClawSwipe(cf.Position, color, 0.75 * s)
	end
	Vfx.Emit("AirRing", Vfx.Axis(cf.Position, root.CFrame.LookVector), 1, { Color = Color3.new(1, 1, 1), Scale = 0.55 * s })
end

-- Sparkle aura (Epic / Legendary player dinos) or fire aura (enraged bosses).
local RARITY_COLORS = { EPIC = Color3.fromRGB(190, 90, 255), LEGENDARY = Color3.fromRGB(255, 180, 40) }
local function addAura(model: Model, root: BasePart, size: number, kind: string, color: Color3)
	local att = Instance.new("Attachment")
	att.Name = "PH_Aura"
	att.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.LightInfluence = 0
	if kind == "Fire" then
		-- enraged: flames licking up off the whole body
		e.Texture = T.Flame
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.18), NumberSequenceKeypoint.new(0.4, size * 0.26), NumberSequenceKeypoint.new(1, size * 0.08) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(0.8, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.Rate = 40
		e.Speed = NumberRange.new(size * 0.15, size * 0.35)
		e.Acceleration = Vector3.new(0, size * 0.6, 0)
		e.Lifetime = NumberRange.new(0.5, 0.9)
		e.Rotation = NumberRange.new(-15, 15)
		e.Color = Vfx.Hot(color, 0.5)
		e.Brightness = 2
		e.SpreadAngle = Vector2.new(25, 25)
		e.EmissionDirection = Enum.NormalId.Top
	else
		-- Epic / Legendary: twinkling stars drifting around the dino
		e.Texture = T.Star
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, size * 0.13), NumberSequenceKeypoint.new(1, 0) })
		e.Rate = 18
		e.Speed = NumberRange.new(size * 0.05, size * 0.15)
		e.Lifetime = NumberRange.new(0.8, 1.4)
		e.Rotation = NumberRange.new(-25, 25)
		e.RotSpeed = NumberRange.new(-60, 60)
		e.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.4), color)
		e.Brightness = 3
		e.SpreadAngle = Vector2.new(180, 180)
	end
	e.LightEmission = if kind == "Fire" then 1 else 0.75
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	att.Position = Vector3.zero
	e.Parent = root -- on the part itself, so the Box shape fills the dino's body
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = size * 1.2
	light.Brightness = if kind == "Fire" then 1.2 else 0.8 -- v145 light budget (was 2 / 1)
	light.Shadows = false
	light.Parent = att
end

-- v175: feet on the ground. The server moves a dino in a straight line between two points, so on steps and slopes
-- its feet were in the earth (or in the air). Every dino looks for the floor under itself ten times a second and
-- its whole body is lifted (and a long four-legged one tilted) to match. Never while it jumps, digs or flies.
local GroundFilter = require(Shared.Modules.GroundFilter)
local footParams = RaycastParams.new()
footParams.FilterType = Enum.RaycastFilterType.Include
footParams.IgnoreWater = true
footParams.RespectCanCollide = true

local function floorAt(x: number, feet: number, z: number): number?
	local hit = workspace:Raycast(Vector3.new(x, feet + 7, z), Vector3.new(0, -12, 0), footParams)
	return if hit then hit.Position.Y - feet else nil
end

local function standOn(a: Anim, pos: Vector3, look: Vector3, hip: number, size: number, quad: boolean, dt: number): (number, number)
	local clock = os.clock()
	if clock - (a.FootAt or 0) > 0.1 then
		a.FootAt = clock
		local list = GroundFilter.List()
		if SURVIVAL and workspace:FindFirstChild("World") then
			table.insert(list, workspace.World) -- (the floors and steps of the raid places)
		end
		footParams.FilterDescendantsInstances = list
		local feet = pos.Y - hip
		local mid = floorAt(pos.X, feet, pos.Z)
		local pitch = 0
		if mid and quad and size >= 7 then
			local reach = size * 0.45
			local f = floorAt(pos.X + look.X * reach, feet, pos.Z + look.Z * reach)
			local b = floorAt(pos.X - look.X * reach, feet, pos.Z - look.Z * reach)
			if f and b and math.abs(f - b) < reach then
				pitch = math.clamp(math.atan2(f - b, reach * 2), -0.24, 0.24)
				mid = math.max(mid, (f + b) / 2)
			end
		end
		-- (much higher up = a jump: leave it)
		a.FootGoal = if mid and mid > -1.8 and mid < 5 then mid else 0
		a.PitchGoal = if a.FootGoal == 0 then 0 else pitch
	end
	local k = math.min(1, dt * 14)
	a.FootLift = (a.FootLift or 0) + ((a.FootGoal or 0) - (a.FootLift or 0)) * k
	a.FootPitch = (a.FootPitch or 0) + ((a.PitchGoal or 0) - (a.FootPitch or 0)) * math.min(1, dt * 7)
	return a.FootLift :: number, a.FootPitch :: number
end

-- The soles of its feet: for every leg the lowest corners of its boxes (toe, heel), in the space of the leg.
-- Read once from the model; false = this dino has none (yet).
local LEGS = { "LegL", "LegR", "LegFL", "LegFR", "LegBL", "LegBR" }
local function readSoles(a: Anim, size: number): { any }
	local pm = a.Motors.Pelvis
	local out = {}
	if not pm then
		return out
	end
	local children: { [BasePart]: { BasePart } } = {}
	for _, w in a.Model:GetDescendants() do
		if (w:IsA("WeldConstraint") or w:IsA("Weld")) and w.Part0 and w.Part1 then
			local list = children[w.Part0] or {}
			children[w.Part0] = list
			table.insert(list, w.Part1)
		end
	end
	for _, name in LEGS do
		local m = a.Motors[name]
		local leg = m and m.Part1
		if m and leg then
			local rest = pm.C0 * pm.C1:Inverse() * m.C0 * m.C1:Inverse()
			local low, points = math.huge, {}
			local stack = { leg }
			while #stack > 0 do
				local p = table.remove(stack) :: BasePart
				for _, c in children[p] or {} do
					table.insert(stack, c)
				end
				if p.Transparency < 1 then
					local rel = leg.CFrame:ToObjectSpace(p.CFrame)
					for i = 0, 7 do
						local h = p.Size / 2
						local v = rel * Vector3.new(if i % 2 == 0 then h.X else -h.X, if i // 2 % 2 == 0 then h.Y else -h.Y, if i // 4 == 0 then h.Z else -h.Z)
						local y = (rest * v).Y
						low = math.min(low, y)
						table.insert(points, { v, y, (rest * v).Z })
					end
				end
			end
			local toe, heel
			for _, q in points do
				if q[2] < low + size * 0.05 then
					toe = if not toe or q[3] < toe[3] then q else toe
					heel = if not heel or q[3] > heel[3] then q else heel
				end
			end
			if toe then
				table.insert(out, { Motor = m, Toe = toe[1], Heel = heel[1], Low = low })
			end
		end
	end
	return out
end

-- after posing: the lowest foot touches the floor, never deeper and never in the air
local function plant(a: Anim, pelvis: CFrame, hip: number, size: number, lift: number)
	local clock = os.clock()
	if not a.Soles or (#a.Soles == 0 and clock - (a.SolesAt or 0) > 2) then
		a.SolesAt = clock
		a.Soles = readSoles(a, size)
	end
	local pm = a.Motors.Pelvis
	if not pm or #(a.Soles :: any) == 0 then
		return
	end
	local body = pm.C0 * pelvis * pm.C1:Inverse()
	local low, rest = math.huge, math.huge
	for _, f in a.Soles :: any do
		local m: Motor6D = f.Motor
		local cf = body * m.C0 * m.Transform * m.C1:Inverse()
		low = math.min(low, (cf * f.Toe).Y, (cf * f.Heel).Y)
		rest = math.min(rest, f.Low)
	end
	local fix = math.clamp(rest + lift - low, -size * 0.12, size * 0.4)
	if math.abs(fix) > 0.01 then
		setT(a, "Pelvis", CFrame.new(0, fix, 0) * pelvis)
	end
end

local function animate(a: Anim, dt: number)
	local model = a.Model
	local root = a.Root
	local rootCF = root.CFrame
	local pos = rootCF.Position
	if a.LastPos then
		local d = pos - a.LastPos
		local v = Vector3.new(d.X, 0, d.Z).Magnitude / math.max(dt, 1e-3)
		a.Speed += (v - a.Speed) * math.min(1, dt * 8)
		a.VSpeed += (d.Y / math.max(dt, 1e-3) - a.VSpeed) * math.min(1, dt * 5)
	end
	a.LastPos = pos
	-- turning rate (rad/s, + = turning left)
	local look = rootCF.LookVector
	if a.LastLook then
		local cross = a.LastLook:Cross(look).Y
		local yawRate = math.asin(math.clamp(cross, -1, 1)) / math.max(dt, 1e-3)
		a.YawRate += (yawRate - a.YawRate) * math.min(1, dt * 6)
	end
	a.LastLook = look

	local size = model:GetAttribute("Size") or 4
	local hip = model:GetAttribute("HipHeight") or size * 0.6
	local form = model:GetAttribute("Form") or "Biped"
	local flyer = form == "Flyer"
	local t = now()
	local clock = os.clock()
	local dead = model:GetAttribute("Dead")
	local asleep = (model:GetAttribute("SleepingUntil") or 0) > t
	local stunned = (model:GetAttribute("StunnedUntil") or 0) > t or (model:GetAttribute("EncasedUntil") or 0) > t
	local sedation = math.clamp((model:GetAttribute("Sedation") or 0) / 100, 0, 1)

	-- flinch when hurt
	local hp = model:GetAttribute("Health") or 0
	if hp < a.LastHealth - 0.5 then
		a.HitAt = clock
		a.HitSide = if math.random() < 0.5 then -1 else 1
		-- a big chunk of health staggers it harder
		local maxHp = model:GetAttribute("MaxHealth") or 100
		a.HitBig = math.clamp((a.LastHealth - hp) / maxHp * 25, 0.8, 2.4)
		-- a really big chunk (a crit, a slug, a heavy swing) makes it stumble for a moment
		if (a.LastHealth - hp) / maxHp > 0.12 or (model:GetAttribute("LastHitWeak") and (a.LastHealth - hp) / maxHp > 0.06) then
			a.StumbleAt = clock
		end
		-- v153: and it flashes white for a blink, so every hit lands visibly
		require(script.Parent.InkOutlines).Flash(model, a.HitBig / 2)
	end
	a.LastHealth = hp
	local hitK = math.clamp(1 - (clock - a.HitAt) / 0.4, 0, 1)
	hitK = hitK * hitK * (a.HitBig or 1)

	-- stagger (server StaggerUntil, or a client stumble on a huge hit): wobbly, legs splayed, head down
	local stagK = math.max(
		if (model:GetAttribute("StaggerUntil") or 0) > t then 1 else 0,
		math.clamp(1 - (clock - a.StumbleAt) / 0.7, 0, 1)
	)
	-- limp: badly hurt dinos favour one leg, dip on every step and carry their head and tail low
	local hpFrac = hp / math.max(model:GetAttribute("MaxHealth") or 100, 1)
	local limp = if hp > 0 and hpFrac < 0.3 then math.clamp((0.3 - hpFrac) / 0.15, 0.45, 1) else 0
	if dead or asleep or stunned or flyer then
		stagK, limp = 0, 0
	end

	-- gait: run factor 0 (idle) .. 1 (full run)
	local run = math.clamp(a.Speed / math.max(size * 1.6, 8), 0, 1)
	local moving = a.Speed > 0.8
	local stride = math.clamp(a.Speed / math.max(size * 0.35, 1), 0, 3.5)
	local theme = a.Theme
	if not stunned then
		-- woolly (Ice) dinos plod: a slower, heavier stride
		a.Phase += dt * (1.6 + stride * 2.3) * (1 - sedation * 0.5) * (if theme == "Ice" then 0.8 else 1)
	end
	local s = math.sin(a.Phase)
	if theme == "Toy" then
		-- wind-up toys: the legs tick from pose to pose instead of swinging smoothly
		local q = math.pi / 4
		s = math.sin(math.floor(a.Phase / q + 0.5) * q)
	end
	local swing = math.clamp(a.Speed / (size * 1.1), 0, 1.0)
	-- feet push back slower than they swing forward: a punchier stride
	local function leg(sign: number, amp: number): CFrame
		local x = sign * s
		local shaped = if x > 0 then x else x * 0.85
		return CFrame.Angles(shaped * amp, 0, 0)
	end

	-- v168: your own dino poses from the key press (DinoClient.Own), not from the server's echo. Player dinos
	-- strike faster and lunge further than wild ones
	local playerDino = model:GetAttribute("PlayerDino") ~= nil
	local own = if playerDino and model.Parent == player.Character then DinoClient.Own else nil
	local attackSince = t - (if own then own.AttackAt else (model:GetAttribute("AttackAt") or -10))
	-- v117: a big dino's bite winds up 1.5x longer (server hits at 0.45 s instead of 0.3 s)
	local atkScale = if model:GetAttribute("AttackSlowAt") ~= nil and model:GetAttribute("AttackSlowAt") == model:GetAttribute("AttackAt") then 1.5 else 1
	if playerDino then
		atkScale = 0.68
	end
	attackSince /= atkScale
	local roarSince = t - (if own then own.RoarAt else (model:GetAttribute("RoarAt") or -10))
	local attacking = attackSince < ATTACK_T[#ATTACK_T]
	local roaring = roarSince < 1.6
	-- v145: a boss's signature power plays its own pose (BossAnims) instead of the shared rear-up roar
	local bossCast: string? = if a.Boss and not model:GetAttribute("Dead") then BossAnims.CastNow(model, t) else nil
	if bossCast and bossCast ~= "Roar" then
		roaring = false
	end

	-- v117 idle life: when a dino stands around with nobody close, it sniffs, shakes, yawns or stretches
	local idleKind, idleK, idleSince = nil, 0, 0
	if not (dead or asleep or stunned or flyer or attacking or roaring or moving or model:GetAttribute("Grazing") or model:GetAttribute("PlayerDino")) then
		if not a.NextIdle then
			a.NextIdle = clock + 3 + math.random() * 6
		end
		if a.IdleKind == nil and clock >= a.NextIdle and not nearestPlayerHead(pos, 22 + size) then
			local kinds = { "Sniff", "Shake", "Yawn", "Stretch" }
			a.IdleKind = kinds[math.random(1, #kinds)]
			a.IdleAt = clock
		end
	elseif a.IdleKind then
		a.IdleKind = nil -- something happened: snap out of it
		a.NextIdle = clock + 4 + math.random() * 6
	end
	if a.IdleKind then
		local dur = IDLE_DUR[a.IdleKind]
		idleSince = clock - a.IdleAt
		if idleSince >= dur then
			a.IdleKind = nil
			a.NextIdle = clock + 6 + math.random() * 10
		else
			idleKind = a.IdleKind
			-- ease in over 0.25 s, out over the last 0.3 s
			idleK = smooth(idleSince / 0.25) * (1 - smooth((idleSince - (dur - 0.3)) / 0.3))
		end
	end

	-- PELVIS: bob, lean, bank, breathe, lunge -------------------------------------------------
	-- (v175: the body is lowest when the legs are spread and highest over straight legs; it was the other way
	-- round, which pushed the feet into the ground on every step)
	local slack = hip * (1 - math.cos(math.min(math.abs(s) * swing * (0.75 + run * 0.35), 1.2)))
	local bob = -math.min(slack * 0.5, size * 0.09)
	local lean = -0.14 * run
	local bank = math.clamp(a.YawRate * 0.12 * (0.3 + run), -0.3, 0.3) -- lean into turns
	local breathe = math.sin(clock * (1.4 + a.Seed % 0.4)) * 0.015 * (1 - run)
	local push = 0
	local attackYaw = 0
	local style = if own then own.AttackStyle else (model:GetAttribute("AttackStyle") or "Bite")
	if attacking then
		if style == "Headbutt" then
			-- rear back, then ram forward head-first
			push = keys(attackSince, ATTACK_T, { 0, 0.12, -0.3, -0.22, 0 }) * size
			lean += keys(attackSince, ATTACK_T, { 0, 0.14, -0.32, -0.2, 0 })
		elseif style == "Swipe" then
			-- wind the shoulders back, then rake across with the claws
			push = keys(attackSince, ATTACK_T, { 0, 0.04, -0.12, -0.08, 0 }) * size
			attackYaw = keys(attackSince, ATTACK_T, { 0, 0.4, -0.5, -0.25, 0 }) * (if a.Seed % 2 < 1 then 1 else -1)
			lean += keys(attackSince, ATTACK_T, { 0, 0.05, -0.1, -0.06, 0 })
		elseif style == "TailWhip" then
			-- whip the whole body round so the tail slams through
			attackYaw = keys(attackSince, ATTACK_T, { 0, -0.5, 1.5, 1.1, 0 })
		else
			push = keys(attackSince, ATTACK_T, { 0, 0.08, -0.2, -0.14, 0 }) * size
			lean += keys(attackSince, ATTACK_T, { 0, 0.1, -0.16, -0.1, 0 })
		end
	end
	if playerDino and attacking then
		push *= 1.8
		lean *= 1.25
	end
	if roaring then
		local k = math.sin(math.clamp(roarSince / 1.6, 0, 1) * math.pi)
		lean += 0.16 * k
		push += 0.06 * size * k
	end
	-- v117: weight shifts from foot to foot on every step (bipeds sway more than four-legged dinos)
	local sway = math.sin(a.Phase) * swing * (if form == "Biped" then 0.06 else 0.03)
	local pelvis = CFrame.new(0, bob + breathe * size * 0.5, push + hitK * size * 0.06)
		* CFrame.Angles(lean + breathe + hitK * 0.1, attackYaw + hitK * 0.08 * a.HitSide, bank + sway + hitK * 0.12 * a.HitSide)
	if theme and not (dead or asleep) then
		if theme == "Candy" then
			-- gummy: a springy hop in every stride, an idle bounce, and a jelly wobble that rings after hits
			local hop = math.abs(math.sin(a.Phase)) * size * 0.05 * swing
			local idleBounce = math.sin(clock * 2.6 + a.Seed) * size * 0.012 * (1 - run)
			local jig = math.sin(clock * 11 + a.Seed) * (0.02 + 0.07 * math.min(hitK, 1.5)) * (0.5 + swing)
			pelvis = pelvis * CFrame.new(0, hop + idleBounce, 0) * CFrame.Angles(jig * 0.5, 0, jig)
		elseif theme == "Toy" then
			-- wind-up waddle: rocks from side to side on each ticked step, leaning stiffly forward
			local q = math.pi / 4
			local stepPhase = math.floor(a.Phase / q + 0.5) * q
			pelvis = pelvis * CFrame.Angles(-0.04 * swing, 0, math.sin(stepPhase) * 0.13 * (0.25 + swing))
		elseif theme == "Ice" then
			-- woolly and heavy: a slow lumbering roll, sits low, and shivers off the cold now and then
			if not moving and (not a.ShiverAt or clock - a.ShiverAt > 9) and math.random() < dt * 0.15 then
				a.ShiverAt = clock
			end
			local shiverK = if a.ShiverAt then math.clamp(1 - (clock - a.ShiverAt) / 0.9, 0, 1) else 0
			pelvis = pelvis
				* CFrame.new(0, -size * 0.015 * swing, 0)
				* CFrame.Angles(0, 0, math.sin(a.Phase) * 0.05 * swing + math.sin(clock * 38) * 0.035 * shiverK)
		elseif theme == "Pirate" then
			-- v124 Shipwreck Bay: sea legs - a slow roll like a ship's deck, and a big waddle in every step
			local roll = math.sin(clock * 1.3 + a.Seed) * 0.05 * (1 - run * 0.5) + math.sin(a.Phase) * 0.09 * swing
			local pitch = math.sin(clock * 0.9 + a.Seed * 2) * 0.03
			pelvis = pelvis * CFrame.Angles(pitch, 0, roll)
		end
	end
	if idleKind == "Shake" then
		-- a wet-dog shake from nose to tail
		local w = math.sin(idleSince * 24) * idleK
		pelvis = pelvis * CFrame.Angles(0, w * 0.06, w * 0.12)
	elseif idleKind == "Stretch" then
		-- front end down, rump up, a long lazy stretch
		pelvis = pelvis * CFrame.new(0, -size * 0.04 * idleK, 0) * CFrame.Angles(-0.16 * idleK, 0, 0)
	elseif idleKind == "Sniff" then
		pelvis = pelvis * CFrame.Angles(-0.06 * idleK, 0, 0)
	end
	if stagK > 0 then
		pelvis = pelvis
			* CFrame.new(0, -size * 0.05 * stagK, size * 0.03 * stagK)
			* CFrame.Angles(0.08 * stagK + math.sin(clock * 7) * 0.05 * stagK, math.sin(clock * 4.5 + a.Seed) * 0.14 * stagK, math.sin(clock * 6) * 0.16 * stagK)
	end
	if limp > 0 then
		-- the body drops onto the good leg whenever the bad one should carry the weight
		local favour = math.max(0, s * a.LimpSide) * (if moving then 1 else 0.25)
		pelvis = pelvis * CFrame.new(0, -favour * size * 0.06 * limp, 0) * CFrame.Angles(-0.05 * limp, 0, favour * 0.13 * limp * a.LimpSide)
	end

	if flyer then
		-- pitch with climb / dive, strong banking
		local pitch = math.clamp(a.VSpeed / 60, -0.45, 0.35)
		bank = math.clamp(a.YawRate * 0.45, -0.7, 0.7)
		pelvis = CFrame.new(0, math.sin(clock * 2 + a.Seed) * size * 0.04, 0) * CFrame.Angles(pitch, 0, bank)
	end
	if asleep then
		pelvis = CFrame.new(0, -hip * 0.45, 0) * CFrame.Angles(-0.05 + math.sin(clock * 0.9) * 0.02, 0, 0.1)
	end
	if dead then
		local k = math.clamp((t - (model:GetAttribute("DiedAt") or t)) / 0.9, 0, 1)
		local fall = 1 - (1 - k) ^ 3
		local bounce = math.sin(math.clamp((k - 0.7) / 0.3, 0, 1) * math.pi) * 0.06
		local side = if a.Seed % 2 < 1 then 1 else -1
		-- v117: after a while the body sinks into the ground and fades away (it despawns at 10 s)
		local since = t - (model:GetAttribute("DiedAt") or t)
		local fade = math.clamp((since - 8.2) / 1.6, 0, 1)
		pelvis = CFrame.new(0, -hip * 0.6 * fall + bounce * size - fade * size * 0.25, 0) * CFrame.Angles(0, 0, side * 1.45 * fall)
		-- a puff of dust where it lands
		if k >= 0.85 and not a.DeathDust then
			a.DeathDust = true
			local cam = workspace.CurrentCamera
			if cam and (cam.CFrame.Position - pos).Magnitude < 200 then
				-- the body hits the ground: a heavy dust ring and billowing dust
				local at = pos - Vector3.new(0, hip * 0.8, 0)
				Vfx.Stomp(at, { Radius = math.clamp(size * 1.3, 6, 40), Shake = if size >= 12 then 0.15 else 0 })
				Vfx.Dust(at + Vector3.new(0, 0.5, 0), Color3.fromRGB(170, 150, 125), math.clamp(size / 6, 0.8, 4), math.clamp(math.floor(size * 0.6), 4, 14))
			end
		end
		if fade > 0 and fade ~= a.Faded then
			a.Faded = fade
			for _, p in model:GetDescendants() do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = fade
				elseif p:IsA("Decal") then
					p.Transparency = math.max(p.Transparency, fade)
				end
			end
		end
	end
	-- Dino Mode abilities: a readable pose for each (spin sweep, rear-up stomp, head-down charge...)
	local abilityKind = model:GetAttribute("AbilityKind")
	local abilitySince = t - (model:GetAttribute("AbilityAt") or -10)
	local abilityDur = math.max(model:GetAttribute("AbilityDuration") or 0.8, 0.6)
	if own then
		abilityKind, abilitySince, abilityDur = own.AbilityKind, t - own.AbilityAt, math.max(own.AbilityDuration, 0.6)
	end
	if bossCast then
		abilityKind = "BossCast" -- (no shared pose; BossAnims.Layer poses it below)
	end
	-- wild dino / boss moves use the same poses (server sets SweepAt / StompAt)
	local sweepSince = t - (model:GetAttribute("SweepAt") or -10)
	local stompSince = t - (model:GetAttribute("StompAt") or -10)
	if sweepSince < 0.8 and sweepSince < abilitySince and not model:GetAttribute("PlayerDino") then
		abilityKind, abilitySince, abilityDur = "TailSweep", sweepSince, 0.8
	end
	if stompSince < 1.2 and stompSince < abilitySince then
		abilityKind, abilitySince, abilityDur = "BigStomp", stompSince, 1.2
	end
	local abilityActive = abilityKind ~= nil and not dead and abilitySince < abilityDur
	if abilityActive then
		if abilityKind == "TailSweep" then
			pelvis = pelvis * CFrame.Angles(0, smooth(abilitySince / 0.55) * math.pi * 2, 0)
		elseif abilityKind == "Spin" then
			-- a whirling fortress: keeps spinning for the whole power
			pelvis = pelvis * CFrame.new(0, -size * 0.04, 0) * CFrame.Angles(0, abilitySince * 9, math.sin(abilitySince * 9) * 0.05)
		elseif abilityKind == "Stomp" then
			local up = keys(abilitySince, { 0, 0.3, 0.42, 0.8 }, { 0, 0.55, -0.12, 0 })
			pelvis = pelvis * CFrame.new(0, math.max(up, 0) * size * 0.18, 0) * CFrame.Angles(up, 0, 0)
		elseif abilityKind == "BigStomp" then
			-- slow, huge rear-up, then the slam lands with the shockwave
			local up = keys(abilitySince, { 0, 0.55, 0.75, 0.85, 1.2 }, { 0, 0.6, 0.65, -0.16, 0 })
			pelvis = pelvis * CFrame.new(0, math.max(up, 0) * size * 0.2, -math.max(up, 0) * size * 0.05) * CFrame.Angles(up, 0, 0)
		elseif abilityKind == "Windup" then
			-- crouched, pawing the ground, about to charge
			pelvis = pelvis * CFrame.new(0, -size * 0.06, size * 0.05) * CFrame.Angles(-0.18, math.sin(abilitySince * 14) * 0.05, 0)
		elseif abilityKind == "Power" then
			-- rears up and roars to show it's about to do something big
			local k = math.sin(math.clamp(abilitySince / abilityDur, 0, 1) * math.pi)
			pelvis = pelvis * CFrame.new(0, k * size * 0.08, k * size * 0.04) * CFrame.Angles(0.35 * k, 0, 0)
		elseif abilityKind == "Dive" then
			pelvis = pelvis * CFrame.Angles(-0.5, 0, 0)
		elseif abilityKind == "Charge" then
			pelvis = pelvis * CFrame.Angles(-0.22, 0, math.sin(clock * 20) * 0.03)
		elseif abilityKind == "Pounce" then
			pelvis = pelvis * CFrame.Angles(keys(abilitySince, { 0, 0.12, 0.45, 0.9 }, { 0, -0.3, 0.3, 0 }), 0, 0)
		elseif abilityKind == "Sprint" then
			pelvis = pelvis * CFrame.Angles(-0.1, 0, 0)
		elseif abilityKind == "BiteShake" then
			pelvis = pelvis * CFrame.Angles(0, 0, math.sin(abilitySince * 30) * 0.12 * (1 - math.clamp(abilitySince, 0, 1)))
		elseif abilityKind == "Roll" then
			-- v135 Glyptodon: tumbles forward like a boulder (legs tucked below)
			pelvis = pelvis * CFrame.new(0, size * 0.06, 0) * CFrame.Angles(-abilitySince * 13, 0, 0)
		end
	end
	local feetOn: number? = nil
	if not flyer and not playerDino and (model:GetAttribute("VanishUntil") or 0) < t then
		if not (dead or asleep) and pelvis.Y < -slack then
			pelvis += Vector3.new(0, -slack - pelvis.Y, 0)
		end
		local lift, pitch = standOn(a, pos, look, hip, size, form ~= "Biped", dt)
		pelvis = CFrame.new(0, lift, 0) * CFrame.Angles(pitch, 0, 0) * pelvis
		feetOn = if dead or asleep or abilityActive then nil else lift
	end
	setT(a, "Pelvis", pelvis)

	-- LEGS -------------------------------------------------------------------------------------
	if flyer then
		-- tucked back while flying
		setT(a, "LegL", CFrame.Angles(-1.1, 0, 0))
		setT(a, "LegR", CFrame.Angles(-1.1, 0, 0))
	elseif dead then
		local k = math.clamp((t - (model:GetAttribute("DiedAt") or t)) / 0.9, 0, 1)
		for name in a.Motors do
			if string.sub(name, 1, 3) == "Leg" then
				setT(a, name, CFrame.Angles(math.rad(25) * k, 0, math.rad(15) * k))
			end
		end
	elseif asleep then
		setT(a, "LegL", CFrame.Angles(math.rad(70), 0, 0))
		setT(a, "LegR", CFrame.Angles(math.rad(70), 0, 0))
		setT(a, "LegFL", CFrame.Angles(math.rad(-60), 0, math.rad(-20)))
		setT(a, "LegFR", CFrame.Angles(math.rad(-60), 0, math.rad(20)))
		setT(a, "LegBL", CFrame.Angles(math.rad(60), 0, math.rad(-20)))
		setT(a, "LegBR", CFrame.Angles(math.rad(60), 0, math.rad(20)))
	else
		local amp = swing * (0.75 + run * 0.35)
		-- legs counter the body lean so feet stay under the body
		local counter = CFrame.Angles(-lean * 0.8, 0, 0)
		-- limping: the hurt leg barely swings and stays stiff; staggering: feet splay out for balance
		local bad = 1 - 0.6 * limp
		local splay = stagK * 0.2
		local function side(isLeft: boolean): number
			return if (a.LimpSide < 0) == isLeft then bad else 1
		end
		setT(a, "LegL", counter * leg(1, amp * side(true)) * CFrame.Angles(0, 0, -splay))
		setT(a, "LegR", counter * leg(-1, amp * side(false)) * CFrame.Angles(0, 0, splay))
		-- quadrupeds: diagonal pairs (trot); sauropods walk with a slower, heavier sway
		local qa = amp * (if form == "Sauropod" then 0.6 else 0.8)
		setT(a, "LegFL", counter * leg(1, qa) * CFrame.Angles(0, 0, -splay))
		setT(a, "LegBR", counter * leg(1, qa * side(false)) * CFrame.Angles(0, 0, splay))
		setT(a, "LegFR", counter * leg(-1, qa) * CFrame.Angles(0, 0, splay))
		setT(a, "LegBL", counter * leg(-1, qa * side(true)) * CFrame.Angles(0, 0, -splay))
		if feetOn then
			plant(a, pelvis, hip, size, feetOn)
		end
		-- footfall: dust under big feet (only when someone's close enough to see it)
		if a.Dust and moving then
			local step = if s >= 0 then 1 else -1
			if step ~= a.LastStep then
				a.LastStep = step
				local cam = workspace.CurrentCamera
				if cam and (cam.CFrame.Position - pos).Magnitude < 220 then
					local footName = if form == "Biped" then (if step > 0 then "LegLFoot" else "LegRFoot") else (if step > 0 then "LegFLFoot" else "LegFRFoot")
					local foot = model:FindFirstChild(footName) :: BasePart?
					if foot and a.DustAtt then
						a.DustAtt.WorldPosition = foot.Position - Vector3.new(0, foot.Size.Y * 0.5, 0)
						a.Dust:Emit(math.clamp(math.floor(size / 5), 2, 8))
					end
				end
			end
		end
	end

	-- ARMS: swing gently with the stride, rake forward on attacks, tuck in when asleep/dead -----
	if a.Motors.ArmL then
		local armSwing = s * 0.22 * swing + math.sin(clock * 1.3 + a.Seed) * 0.04 * (1 - run)
		local reach = 0
		local spread = 0
		if attacking then
			if style == "Swipe" then
				-- claws pulled way back, then a big raking slash
				reach = keys(attackSince, ATTACK_T, { 0, -1.0, 1.6, 1.1, 0 })
				spread = keys(attackSince, ATTACK_T, { 0, 0.5, -0.3, -0.2, 0 })
			else
				reach = keys(attackSince, ATTACK_T, { 0, -0.5, 0.9, 0.6, 0 })
			end
		end
		if abilityActive and (abilityKind == "Pounce" or abilityKind == "BiteShake") then
			reach += 0.9 * math.sin(math.clamp(abilitySince / abilityDur, 0, 1) * math.pi)
		end
		if roaring then
			reach += 0.35 * math.sin(math.clamp(roarSince / 1.6, 0, 1) * math.pi)
		end
		local flinch = 0.3 * hitK
		local l, r
		if dead or asleep then
			l, r = CFrame.Angles(0.7, 0, -0.2), CFrame.Angles(0.7, 0, 0.2)
		else
			l = CFrame.Angles(-armSwing + reach - flinch, 0, -spread)
			r = CFrame.Angles(armSwing + reach - flinch, 0, spread)
		end
		setT(a, "ArmL", l)
		setT(a, "ArmR", r)
	end

	-- TAIL: a wave travelling down the tail, curling against turns, counter-bobbing -------------
	local tailAmp = (0.1 + swing * 0.18) * (if flyer then 0.4 else 1)
	local tailFreq = if moving then 1 else 0.45
	local curl = math.clamp(-a.YawRate * 0.18, -0.35, 0.35)
	for i = 1, 3 do
		local yaw = math.sin(a.Phase * 0.5 * tailFreq + clock * (if moving then 0 else 1.1) - i * 0.7 + a.Seed) * tailAmp * (0.7 + i * 0.25) + curl * i * 0.5
		local pitch = math.cos(a.Phase * 2 - i * 0.6) * 0.05 * swing
		if dead or asleep then
			yaw, pitch = 0.12 * i * (if a.Seed % 2 < 1 then 1 else -1), -0.08
		end
		-- v117: a running dino holds its tail out stiff and a little raised for balance; a stretch lifts it
		if not (dead or asleep) then
			pitch += (run * 0.05 + (if idleKind == "Stretch" then 0.12 * idleK else 0)) * (4 - i) * 0.5
			if idleKind == "Shake" then
				yaw += math.sin(idleSince * 24 - i * 0.9) * 0.22 * idleK
			end
		end
		if attacking and style == "TailWhip" then
			yaw += keys(attackSince, ATTACK_T, { 0, 0.3, -0.6, -0.4, 0 }) * i * 0.45 -- the tail lags, then cracks like a whip
		elseif abilityActive and (abilityKind == "TailSweep" or abilityKind == "Spin") then
			yaw += -0.25 * i -- flung out by the spin
		end
		pitch -= (0.07 * limp + 0.05 * stagK) * i -- hurt: tail droops
		setT(a, "Tail" .. i, CFrame.Angles(pitch, yaw + hitK * 0.35 * a.HitSide + math.sin(clock * 5 + i) * 0.12 * stagK, 0))
	end

	-- HEAD / NECK ------------------------------------------------------------------------------
	local neckM = a.Motors.Neck
	-- look at the nearest Ranger (strong when idle/walking, weaker at a full run)
	local wantYaw, wantPitch = 0, 0
	if not (dead or asleep or model:GetAttribute("Grazing")) then
		local target = nearestPlayerHead(pos, 40 + size * 3)
		if target and neckM then
			local jointPos = rootCF * (neckM.C0.Position)
			local d = rootCF:VectorToObjectSpace(target - jointPos)
			local yaw = math.atan2(-d.X, -d.Z)
			local pitch = math.atan2(d.Y, Vector2.new(d.X, d.Z).Magnitude)
			if math.abs(yaw) < 1.7 then
				local w = 1 - run * 0.6
				wantYaw = math.clamp(yaw, -0.8, 0.8) * w
				wantPitch = math.clamp(pitch, -0.4, 0.45) * w
			end
		elseif not moving then
			-- idle: glance around now and then
			wantYaw = math.sin(clock * 0.35 + a.Seed) * 0.45 * math.clamp(math.sin(clock * 0.13 + a.Seed * 2) * 2, 0, 1)
		end
	end
	local follow = math.min(1, dt * 5)
	a.LookYaw += (wantYaw - a.LookYaw) * follow
	a.LookPitch += (wantPitch - a.LookPitch) * follow

	local neckLocal = CFrame.Angles(math.sin(a.Phase * 2) * 0.05 * swing - lean * 0.6, 0, 0) -- head stays level-ish
	local jaw = 0
	-- idle: a lazy jaw flex every few seconds
	local idleJaw = math.max(0, math.sin(clock * 0.6 + a.Seed * 3) - 0.92) * 4
	jaw = idleJaw * 0.35
	if model:GetAttribute("Grazing") then
		neckLocal = CFrame.Angles(math.rad(-38) + math.sin(clock * 1.7) * 0.06, math.sin(clock * 0.8 + a.Seed) * 0.15, 0)
		jaw = 0.1 + math.max(0, math.sin(clock * 9)) * 0.18 -- chewing
	end
	if attacking then
		-- wind-up (head back, jaw cracks open) -> lunge (head snaps down/forward, jaw wide) -> SNAP shut
		if style == "Headbutt" then
			neckLocal = CFrame.Angles(keys(attackSince, ATTACK_T, { 0, 0.3, -0.7, -0.5, 0 }), 0, 0)
			jaw = 0.1
		elseif style == "TailWhip" then
			neckLocal = CFrame.Angles(0.1, keys(attackSince, ATTACK_T, { 0, 0.3, -0.5, -0.3, 0 }), 0)
			jaw = 0.4
		elseif style == "Swipe" then
			neckLocal = CFrame.Angles(keys(attackSince, ATTACK_T, { 0, 0.3, -0.2, -0.1, 0 }), 0, 0)
			jaw = keys(attackSince, ATTACK_T, { 0, 0.6, 0.7, 0.3, 0 }) -- snarl
		else
			neckLocal = CFrame.Angles(keys(attackSince, ATTACK_T, { 0, 0.45, -0.55, -0.38, 0 }), 0, 0)
			jaw = keys(attackSince, ATTACK_T, { 0, 0.4, 0.95, 0, 0 })
		end
	end
	if roaring then
		local k = smooth(roarSince / 0.25) * (1 - smooth((roarSince - 1.3) / 0.3))
		neckLocal = CFrame.Angles(0.5 * k, math.sin(clock * 28) * 0.04 * k, 0)
		jaw = 0.95 * k
	end
	if stunned then
		neckLocal = CFrame.Angles(-0.25, math.sin(clock * 5) * 0.3, math.sin(clock * 3.3) * 0.15)
		jaw = 0.25
	end
	if sedation > 0.3 and not asleep then
		neckLocal = neckLocal * CFrame.Angles(-sedation * 0.35, math.sin(clock * 1.5) * sedation * 0.15, 0)
	end
	if asleep then
		neckLocal = CFrame.Angles(math.rad(-45), 0.3, 0)
		jaw = 0.05 + math.sin(clock * 0.9) * 0.03
	end
	if dead then
		local k = math.clamp((t - (model:GetAttribute("DiedAt") or t)) / 0.9, 0, 1)
		neckLocal = CFrame.Angles(math.rad(-30) * k, 0.4 * k, 0)
		jaw = 0.35 * k
	end
	if abilityActive then
		if abilityKind == "Charge" then
			neckLocal = CFrame.Angles(-0.45, 0, 0)
		elseif abilityKind == "Hum" or abilityKind == "Lure" then
			neckLocal = CFrame.Angles(0.55, 0, 0)
			jaw = 0.5
		elseif abilityKind == "Spit" or abilityKind == "FireBreath" then
			neckLocal = CFrame.Angles(0.15, 0, 0)
			jaw = 0.9
		elseif abilityKind == "BiteShake" then
			neckLocal = CFrame.Angles(-0.2, math.sin(abilitySince * 30) * 0.35, 0)
			jaw = 0.2
		elseif abilityKind == "Windup" then
			neckLocal = CFrame.Angles(-0.35, math.sin(abilitySince * 7) * 0.15, 0)
			jaw = 0.5
		elseif abilityKind == "Power" or abilityKind == "BigStomp" then
			neckLocal = CFrame.Angles(0.5, math.sin(clock * 26) * 0.04, 0)
			jaw = 0.95
		elseif abilityKind == "Spin" then
			neckLocal = CFrame.Angles(-0.2, 0, 0)
			jaw = 0.6
		end
	end
	-- v117 idle actions
	if idleKind == "Sniff" then
		-- nose to the ground, quick little sniffs, slowly sweeping side to side
		neckLocal = neckLocal * CFrame.Angles(-0.55 * idleK + math.sin(idleSince * 16) * 0.04 * idleK, math.sin(idleSince * 1.6) * 0.35 * idleK, 0)
		jaw = math.max(jaw, 0.06 * idleK)
	elseif idleKind == "Shake" then
		neckLocal = neckLocal * CFrame.Angles(0, math.sin(idleSince * 24 + 0.6) * 0.32 * idleK, 0)
	elseif idleKind == "Yawn" then
		-- head tips back and the jaw stretches wide open
		neckLocal = neckLocal * CFrame.Angles(0.4 * idleK, 0, math.sin(idleSince * 2) * 0.06 * idleK)
		jaw = math.max(jaw, idleK * smooth((idleSince - 0.2) / 0.6))
	elseif idleKind == "Stretch" then
		neckLocal = neckLocal * CFrame.Angles(0.22 * idleK, 0, 0)
		jaw = math.max(jaw, 0.25 * idleK)
	end
	-- flinch: head jerks up and away from the hit with a pained yelp of the jaw
	neckLocal = neckLocal * CFrame.Angles(0.25 * hitK, 0.35 * hitK * a.HitSide, 0.1 * hitK * a.HitSide)
	jaw = math.max(jaw, math.min(hitK, 1) * 0.55)
	-- stagger: dazed head shake; limp: head carried low
	if stagK > 0 then
		neckLocal = neckLocal * CFrame.Angles(-0.2 * stagK, math.sin(clock * 6) * 0.25 * stagK, math.sin(clock * 4) * 0.12 * stagK)
	end
	neckLocal = neckLocal * CFrame.Angles(-0.12 * limp, 0, 0)
	local lookRot = inJointSpace(neckM, CFrame.Angles(0, a.LookYaw, 0) * CFrame.Angles(a.LookPitch, 0, 0))
	setT(a, "Neck", lookRot * neckLocal)
	setT(a, "Jaw", CFrame.Angles(math.rad(50) * jaw, 0, 0))

	-- WINGS ------------------------------------------------------------------------------------
	if a.Motors.WingL then
		local climbing = a.VSpeed > 2 or a.Speed < 8
		local gliding = not climbing and a.VSpeed < -1
		local flap, freq
		if dead then
			flap, freq = -0.9, 0
		elseif gliding then
			-- wings out, small adjustments
			flap, freq = 0.12 + math.sin(clock * 1.5 + a.Seed) * 0.05, 0
		else
			freq = if climbing then 7 else 4.5
			flap = math.sin(clock * freq + a.Seed) * (if climbing then 0.75 else 0.5)
		end
		-- a flap is fast on the downstroke, slow coming back up
		if freq > 0 and flap < 0 then
			flap *= 1.2
		end
		local fold = if attacking then keys(attackSince, ATTACK_T, { 0, 0.4, -0.3, -0.2, 0 }) else 0
		setT(a, "WingL", CFrame.Angles(0, fold, -flap))
		setT(a, "WingR", CFrame.Angles(0, -fold, flap))
	end

	-- v145: the boss's own character on top of the shared pose
	if a.Boss and not dead then
		BossAnims.Layer(a, {
			Dt = dt, Clock = clock, Size = size, Run = run, Swing = swing, Phase = a.Phase, Moving = moving,
			Flyer = flyer, Attacking = attacking, AttackSince = attackSince,
			Cast = bossCast, CastSince = abilitySince, CastDur = abilityDur,
			Busy = asleep or stunned or stagK > 0 or idleKind ~= nil,
		})
	end

	if not dead and model:GetAttribute("Species") == "Stalker" then
		StalkerAnims.Layer(a, dt)
	end

	-- v122 themes: the Toy dinos' wind-up key turns (faster when they run); Woolly dinos breathe frost
	if a.Motors.WindKey then
		setT(a, "WindKey", CFrame.Angles(0, if dead then 0 else clock * (2 + run * 7), 0))
	end
	if a.Breath and not dead and clock >= (a.NextBreath or 0) then
		a.NextBreath = clock + 2.4 + math.random() * 2
		local cam = workspace.CurrentCamera
		if cam and (cam.CFrame.Position - pos).Magnitude < 160 then
			a.Breath:Emit(if roaring then 10 else 4)
		end
	end

	-- impact slashes where big / boss / player dinos land a hit
	local attackAt = model:GetAttribute("AttackAt")
	if attackAt and attackAt ~= a.LastAttackAt then
		local fresh = a.LastAttackAt ~= nil
		a.LastAttackAt = attackAt
		if playerDino then
			if fresh and not dead and not own then
				require(Controllers.DinoFx).Play(style, model)
			end
		elseif fresh and not dead and (model:GetAttribute("Boss") or size >= 10) and (workspace.CurrentCamera.CFrame.Position - pos).Magnitude < 220 then
			task.delay(0.24 * atkScale, slashFx, model, style, size)
		end
	end
	-- auras: rare player dinos sparkle, enraged bosses burn
	if not a.Aura and not dead then
		local rarity = model:GetAttribute("DinoRarity")
		if RARITY_COLORS[rarity] then
			a.Aura = true
			addAura(model, a.Root, size, "Sparkle", RARITY_COLORS[rarity])
		elseif model:GetAttribute("BossEnraged") then
			a.Aura = true
			addAura(model, a.Root, size, "Fire", Color3.fromRGB(255, 80, 30))
		end
	end

	-- Shadowback: nearly invisible at night unless pinged / close.
	-- Dino players: invisible to others while their stealth ability is up.
	local owner = model.Parent
	local playerStealth = (owner ~= nil and owner ~= player.Character and owner:GetAttribute("IsDino") and (owner:GetAttribute("DinoStealthUntil") or 0) > t)
		or (model:GetAttribute("VanishUntil") or 0) > t -- boss Vanish Strike
	if CollectionService:HasTag(model, "NightStealth") or playerStealth or a.Stealth then
		local phase = Clock.GetPhaseInfo(Clock.GetCycleTime()).Name
		local camDist = (workspace.CurrentCamera.CFrame.Position - pos).Magnitude
		local stealth = playerStealth or (CollectionService:HasTag(model, "NightStealth") and phase == "Night" and not CollectionService:HasTag(model, "PingedDino") and camDist > 25)
		if stealth ~= a.Stealth then
			a.Stealth = stealth
			for _, p in model:GetDescendants() do
				if p:IsA("BasePart") and p.Name ~= "Root" and p.Name ~= "Eye" then
					p.LocalTransparencyModifier = if stealth then 0.85 else 0
				end
			end
		end
	end
	-- v168: while YOU sneak you turn to glass, so you can see that it works
	if own then
		local fade = (player.Character:GetAttribute("DinoStealthUntil") or 0) > t
		if fade ~= (a :: any).OwnFade then
			(a :: any).OwnFade = fade
			for _, p in model:GetDescendants() do
				if p:IsA("BasePart") and p.Name ~= "Root" and p.Name ~= "Eye" then
					p.LocalTransparencyModifier = if fade then 0.62 else 0
				end
			end
		end
	end
	updateTag(a)
end

-- Ability visuals ----------------------------------------------------------------------------------------

local function screenOverlay(color: Color3, transparency: number, seconds: number)
	local gui = player.PlayerGui:FindFirstChild("PH_Notify")
	if not gui then
		return
	end
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = 0
	f.Parent = gui
	TweenService:Create(f, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
	Debris:AddItem(f, seconds + 0.1)
end

local function fxPart(props): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = workspace.CurrentCamera
	return p
end

local function onItemFx(kind: string, position: Vector3, data)
	data = data or {}
	-- v168: player dinos have their own comic-book effects (DinoFx). Your own already played on the key press.
	local pd = data.Model
	if kind == "DinoAbility" and typeof(pd) == "Instance" and pd:IsA("Model") and pd:GetAttribute("PlayerDino") then
		if pd.Parent ~= player.Character then
			require(Controllers.DinoFx).Play(data.Type or data.Kind, pd, { Radius = tonumber(data.Radius), Duration = pd:GetAttribute("AbilityDuration"), Aim = data.Aim })
		end
		return
	end
	if kind == "Spit" and typeof(data.To) == "Vector3" then
		local fire = data.Fire == true
		local color = if fire then Color3.fromRGB(255, 120, 30) elseif typeof(data.Color) == "Color3" then data.Color else Color3.fromRGB(150, 230, 60)
		-- lobbed glob: glowing head, trail (flames for fire spit), splatter where it lands
		local from, to = position, data.To :: Vector3
		Vfx.Muzzle(CFrame.lookAt(from, to), { Color = color, Scale = 0.8, NoSmoke = not fire, NoLight = not fire })
		Vfx.Projectile(from, to, {
			Color = color,
			Size = if fire then 1.6 else 1.2,
			Time = 0.42,
			Arc = math.min(8, (to - from).Magnitude * 0.15),
			Fire = fire,
			OnArrive = function(at)
				if fire then
					Vfx.Hit(at, { Kind = "Fire", Color = color, Scale = 1.4, Normal = Vector3.yAxis })
					Vfx.Emit("Fire", at, 6, { Scale = 1.1, Spread = 60 })
				else
					-- acid: a big splash, a hissing puff of fumes and bubbles, and a glowing puddle
					local pale = color:Lerp(Color3.new(1, 1, 1), 0.35)
					Vfx.Splash(at, 1.7, color)
					Vfx.Emit("Impact", at, 1, { Color = pale, Scale = 0.9 })
					Vfx.Emit("Smoke", at, 4, { Color = pale, Scale = 0.55, Spread = 40 })
					Vfx.Emit("Bubbles", at, 8, { Color = pale, Scale = 1.1, Spread = 70 })
					local gp, gn = Vfx.Ground(at + Vector3.new(0, 2, 0), 6)
					if gp then
						Vfx.Decal(gp, gn, { Texture = T.Splash, Size = 6.5, Color = color, Alpha = 0.05, Life = 4, FadeAt = 0.5, Grow = 0.2 })
						Vfx.Decal(gp, gn, { Texture = T.Glow, Size = 7, Color = color, Glow = true, Brightness = 1.4, Alpha = 0.45, Life = 2.5, FadeAt = 0.3 })
					end
				end
			end,
		})
	elseif kind == "Blind" then
		screenOverlay(if typeof(data.Color) == "Color3" then data.Color else Color3.fromRGB(150, 220, 70), 0.05, data.Duration or 3)
	elseif kind == "Stun" then
		screenOverlay(Color3.new(1, 1, 1), 0.6, 0.6)
		MovementController.SpeedMultiplier = 0.05
		task.delay(data.Duration or 1.5, function()
			MovementController.SpeedMultiplier = 1
		end)
	elseif kind == "Breath" and typeof(data.Model) == "Instance" then
		local model = data.Model :: Model
		local head = model:FindFirstChild("Skull", true) :: BasePart?
		if head then
			-- a roaring cone of fire out of the mouth: hot flame core, rolling fireballs that swell as
			-- they fly, embers and a flickering light
			local range = data.Range or 30
			local tint = if typeof(data.Color) == "Color3" then data.Color else nil
			local att = Instance.new("Attachment")
			att.Parent = head
			-- Top emission along the head's forward axis (-Z)
			att.CFrame = CFrame.new(0, 0, -head.Size.Z / 2) * CFrame.Angles(-math.pi / 2, 0, 0)
			local NR = NumberRange.new
			local loops = {
				Vfx.Loop(if tint then "Flame" else "Fireball", att, 70, {
					Color = if tint then Vfx.Hot(tint, 0.4) else nil,
					Spread = 13,
					Props = { Speed = NR(range * 1.05, range * 1.35), Drag = 1.2, Acceleration = Vector3.new(0, 5, 0), Lifetime = NR(0.55, 0.8), Size = Vfx.NS(0, 1.2, 0.35, range * 0.16, 1, range * 0.26), Transparency = Vfx.NS(0, 0.1, 0.75, 0.2, 1, 1) },
				}),
				Vfx.Loop(if tint then "Flame" else "Fire", att, 40, {
					Color = if tint then Vfx.Hot(tint, 0.6) else nil,
					Spread = 6,
					Props = { Speed = NR(range * 0.9, range * 1.2), Acceleration = Vector3.zero, Lifetime = NR(0.25, 0.4), Size = Vfx.NS(0, 0.8, 1, range * 0.12) },
				}),
				Vfx.Loop("Embers", att, 25, { Color = Vfx.Hot(tint or Color3.fromRGB(255, 140, 40)), Spread = 20, Props = { Speed = NR(range * 0.6, range * 1.1) } }),
			}
			local light = Instance.new("PointLight")
			light.Color = tint or Color3.fromRGB(255, 140, 50)
			light.Range = math.min(range, 40)
			light.Brightness = 1.6 -- v145: was 3 (+-1.5 flicker): a white-out on top of the flame sprites
			light.Shadows = false
			light.Parent = att
			local dur = data.Duration or 1.5
			Vfx.Animate(dur, function(k)
				light.Brightness = 1.5 + math.noise(k * dur * 9, 0.7) * 0.5
			end)
			task.delay(dur, function()
				for _, e in loops do
					Vfx.StopLoop(e)
				end
				light:Destroy()
				Debris:AddItem(att, 1.2)
			end)
		end
	elseif kind == "Stomp" then
		-- ground slam: dust ring racing out, rocks, cracks (glowing for a fire stomp)
		Vfx.Stomp(position + Vector3.new(0, 2, 0), { Radius = math.min(data.Radius or 40, 60), Fire = data.Fire == true })
	elseif kind == "DinoAbility" then
		local color = typeof(data.Color) == "Color3" and data.Color or Color3.new(1, 1, 1)
		local radius = tonumber(data.Radius)
		if radius and radius > 0 then
			-- the attack's reach, as a fast expanding ring of light on the ground
			local gp, gn = Vfx.Ground(position, 10)
			Vfx.Shockwave((gp or position - Vector3.new(0, 2, 0)) + Vector3.new(0, 0.3, 0), gn, radius, color, 0.45)
		end
		local model = data.Model
		local k = data.Kind
		local root = typeof(model) == "Instance" and model:IsA("Model") and model.PrimaryPart
		local size = if root then (model:GetAttribute("Size") or 6) else 6
		local camNear = (workspace.CurrentCamera.CFrame.Position - position).Magnitude < 250
		if camNear then
			local ground = position - Vector3.new(0, (if root then model:GetAttribute("HipHeight") else 2) or 2, 0)
			if k == "Stomp" or k == "TailSweep" then
				-- dust thrown up all the way round, and rocks for a stomp
				Vfx.Stomp(ground + Vector3.new(0, 1, 0), { Radius = math.max(radius or size, 6), Shake = if k == "Stomp" then nil else 0.1 })
				if k == "Stomp" then
					for i = 1, 8 do
						local ang = i / 8 * math.pi * 2 + math.random()
						local spike = fxPart({ Size = Vector3.new(size * 0.18, size * 0.5, size * 0.18), CFrame = CFrame.new(ground + Vector3.new(math.cos(ang) * size * 0.9, -size * 0.3, math.sin(ang) * size * 0.9)) * CFrame.Angles(math.random() * 0.5, ang, math.random() * 0.5), Color = Color3.fromRGB(110, 95, 75), Material = Enum.Material.Slate, Transparency = 0 })
						TweenService:Create(spike, TweenInfo.new(0.15, Enum.EasingStyle.Back), { CFrame = spike.CFrame + Vector3.new(0, size * 0.35, 0) }):Play()
						TweenService:Create(spike, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.6), { Transparency = 1, CFrame = spike.CFrame - Vector3.new(0, size * 0.2, 0) }):Play()
						Debris:AddItem(spike, 1.2)
					end
				end
			elseif k == "Roar" then
				-- a visible shockwave of sound: a shimmering bubble plus rings of air rolling out
				local wave = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * size, CFrame = CFrame.new(position), Color = color, Material = Enum.Material.ForceField, Transparency = 0.35 })
				TweenService:Create(wave, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * (radius or 30) * 2, Transparency = 1 }):Play()
				Debris:AddItem(wave, 0.8)
				local head = if root then (model:FindFirstChild("Skull", true) :: BasePart?) else nil
				local mouth = if head then head.Position else position
				for i = 0, 2 do
					task.delay(i * 0.12, function()
						Vfx.Emit("AirRing", mouth, 1, { Color = color:Lerp(Color3.new(1, 1, 1), 0.5), Scale = (radius or 30) / 7 * (1 - i * 0.2), Lifetime = NumberRange.new(0.5) })
					end)
				end
				Vfx.Emit("Wisps", mouth, 10, { Color = color:Lerp(Color3.new(1, 1, 1), 0.4), Scale = size / 5, Spread = 180, Speed = 3 })
				Vfx.Emit("Dust", ground + Vector3.new(0, 1, 0), 8, { Color = Color3.fromRGB(180, 165, 140), Scale = size / 6, Spread = 85 })
			elseif k == "Charge" or k == "Sprint" or k == "Pounce" then
				-- speed trail behind the body
				if root then
					local a0 = Instance.new("Attachment")
					a0.Position = Vector3.new(0, size * 0.2, 0)
					a0.Parent = root
					local a1 = Instance.new("Attachment")
					a1.Position = Vector3.new(0, -size * 0.2, 0)
					a1.Parent = root
					local tr = Instance.new("Trail")
					tr.Attachment0 = a0
					tr.Attachment1 = a1
					tr.Texture = T.Trail
					tr.TextureMode = Enum.TextureMode.Stretch
					tr.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.5), color)
					tr.LightEmission = 0.8
					tr.Brightness = 2
					tr.LightInfluence = 0
					tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
					tr.Lifetime = 0.35
					tr.Parent = root
					-- a burst of speed: dust kicked up and a ring of air at the start
					Vfx.Emit("AirRing", Vfx.Axis(root.Position, root.CFrame.LookVector), 1, { Color = color:Lerp(Color3.new(1, 1, 1), 0.5), Scale = size / 5 })
					Vfx.Dust(ground + Vector3.new(0, 0.5, 0), Color3.fromRGB(180, 165, 140), size / 6, 6)
					local dur = math.min(model:GetAttribute("AbilityDuration") or 1, 6)
					Debris:AddItem(tr, dur + 0.4)
					Debris:AddItem(a0, dur + 0.4)
					Debris:AddItem(a1, dur + 0.4)
				end
			elseif k == "Hum" then
				-- a soothing hum: green rings of light pulse out and healing sparkles rise
				local green = Color3.fromRGB(120, 255, 160)
				for i = 0, 2 do
					task.delay(i * 0.25, function()
						Vfx.Shockwave(ground + Vector3.new(0, 0.5 + i * size * 0.15, 0), Vector3.yAxis, radius or 20, green, 0.9)
					end)
				end
				Vfx.Heal(ground + Vector3.new(0, 1, 0), { Color = green, Scale = math.clamp(size / 6, 1, 3) })
			elseif k == "BiteShake" then
				if root then
					task.delay(0.15, slashFx, model, "Bite", size)
					task.delay(0.4, slashFx, model, "Swipe", size)
				end
			end
		end
		if root and k == "Shell" then
			-- a hard shell bubble
			Vfx.Burst(root.Position, { Color = Color3.fromRGB(180, 210, 255), Radius = size, Glints = true })
			local bubble = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * size * 1.3, CFrame = root.CFrame, Color = Color3.fromRGB(180, 210, 255), Material = Enum.Material.ForceField, Transparency = 0.1 })
			local weld = Instance.new("WeldConstraint")
			bubble.Anchored = false
			bubble.Massless = true
			weld.Part0 = root
			weld.Part1 = bubble
			weld.Parent = bubble
			bubble.Parent = model
			Debris:AddItem(bubble, math.min(model:GetAttribute("AbilityDuration") or 2, 12))
		end
		if typeof(model) == "Instance" and model:IsA("Model") and (data.Kind == "Shell" or data.Kind == "Sprint") then
			local h = Instance.new("Highlight")
			h.FillColor = if data.Kind == "Shell" then Color3.fromRGB(200, 220, 255) else color
			h.FillTransparency = if data.Kind == "Shell" then 0.55 else 0.8
			h.OutlineColor = color
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Adornee = model
			h.Parent = workspace.CurrentCamera
			Debris:AddItem(h, math.min(model:GetAttribute("AbilityDuration") or 2, 12))
		end
	elseif kind == "DinoLevelUp" then
		-- a column of golden light, rings and rising stars
		local gp = Vfx.Ground(position, 12)
		Vfx.LevelUp(gp or position - Vector3.new(0, 2, 0), { Color = Color3.fromRGB(255, 210, 80), Scale = 1.2, Shake = 0 })
	elseif kind == "Capture" then
		local size = (type(data) == "table" and data.Size) or 6
		-- v119: a pillar of blue light, a swirl that pulls the dino in and a pop of stars, while the dino
		-- fades into the light
		local blue = Color3.fromRGB(120, 210, 255)
		local gp = Vfx.Ground(position + Vector3.new(0, 2, 0), size + 6)
		Vfx.LevelUp(gp or position, { Color = blue, Scale = math.clamp(size / 7, 0.8, 3), Height = 40, Shake = 0 })
		Vfx.Capture(position, { Size = size, Color = blue })
		for m, a in anims do
			if (a.Root.Position - position).Magnitude < size + 4 and m:GetAttribute("SleepingUntil") then
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") then
						TweenService:Create(p, TweenInfo.new(0.5), { LocalTransparencyModifier = 1 }):Play()
					end
				end
			end
		end
	end
end

-- Capture (hold E next to a sleeping dino) --------------------------------------------------------------------

local capture = { Gui = nil :: ScreenGui?, Label = nil :: TextLabel?, Bar = nil :: Frame?, Held = 0, Target = nil :: Model?, TouchHeld = false }
local CAPTURE_TIME = 2.5

local function buildCaptureGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_Capture"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 26
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local panel = UIKit.Panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromOffset(320, 56), Parent = gui })
	UIKit.Stroke(panel, Color3.fromRGB(120, 200, 255), 1.5, 0.2)
	if require(Controllers.Device).IsMobile() then
		-- phones: the CAPTURE thumb button does the holding; this is just the progress bar
		panel.Position = UDim2.fromScale(0.5, 0.36)
		local sc = Instance.new("UIScale")
		sc.Scale = 0.8
		sc.Parent = panel
	end
	capture.Label = UIKit.Label({ Text = "", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 18), Parent = panel })
	local track = Instance.new("Frame")
	track.BackgroundColor3 = UIKit.Theme.PanelLight
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(16, 34)
	track.Size = UDim2.new(1, -32, 0, 8)
	track.Parent = panel
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Color3.fromRGB(120, 200, 255)
	bar.BorderSizePixel = 0
	bar.Size = UDim2.fromScale(0, 1)
	bar.Parent = track
	-- touch: tap-and-hold the panel
	local button = Instance.new("TextButton")
	button.BackgroundTransparency = 1
	button.Text = ""
	button.Size = UDim2.fromScale(1, 1)
	button.Parent = panel
	button.MouseButton1Down:Connect(function()
		capture.TouchHeld = true
	end)
	button.MouseButton1Up:Connect(function()
		capture.TouchHeld = false
	end)
	capture.Gui = gui
	capture.Bar = bar
end

local function updateCapture(dt: number)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local best, bestDist = nil, math.huge
	if root then
		local t = now()
		for model, a in anims do
			if model:GetAttribute("Capturable") and (model:GetAttribute("SleepingUntil") or 0) > t and not model:GetAttribute("Dead") then
				local size = model:GetAttribute("Size") or 4
				local d = (a.Root.Position - root.Position).Magnitude
				if d < 14 + size * 0.8 and d < bestDist then
					best, bestDist = model, d
				end
			end
		end
	end
	if best ~= capture.Target then
		capture.Target = best
		capture.Held = 0
	end
	State.CaptureAvailable = best ~= nil -- mobile shows a CAPTURE button
	local gui = capture.Gui :: ScreenGui
	gui.Enabled = best ~= nil and not State.TabletOpen
	if not best then
		return
	end
	local def = DinosConfig.List[best:GetAttribute("Species")]
	local holding = UserInputService:IsKeyDown(Enum.KeyCode.E) or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonY) or capture.TouchHeld or State.MobileCapture
	capture.Held = if holding then capture.Held + dt else math.max(0, capture.Held - dt * 2)
	local label = capture.Label :: TextLabel
	local bar = capture.Bar :: Frame
	local how = if require(Controllers.Device).IsMobile() then "HOLD CAPTURE" else "HOLD [E]"
	label.Text = `{how} TO CAPTURE {string.upper(def and def.DisplayName or "")}`
	bar.Size = UDim2.fromScale(math.clamp(capture.Held / CAPTURE_TIME, 0, 1), 1)
	if capture.Held >= CAPTURE_TIME then
		capture.Held = 0
		Net.Get("Capture"):FireServer(best)
	end
end

-- Cartoon outlines: dinos with the Outline attribute are outlined by Controllers.InkOutlines (v128), which
-- shares the Highlight budget with outlined items, turrets and vehicles.

-- v168: when you ARE a dino, a big body between you and your camera turns to glass (a crowd of Triceratops
-- around a small raptor filled the whole screen).
local function clearView(model: Model, a: any, camPos: Vector3, size: number)
	local c = State.DinoMode and player.Character
	local me = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local block = false
	if me and model.Parent ~= c and not a.Stealth then
		local line = me.Position - camPos
		-- (one much bigger than you also turns to glass when it stands right on top of you)
		local giant = size > ((c :: Model):GetAttribute("Size") or 6) * 1.3
		local function near(at: Vector3, most: number, wide: number): boolean
			local t = math.clamp((at - camPos):Dot(line) / math.max(line:Dot(line), 1), 0, most)
			return (camPos + line * t - at).Magnitude < size * (if a.Glass then wide + 0.13 else wide)
		end
		local mid = a.Root.Position
		-- (wider on the camera's side of you, and heads count too: they are big. What you bite stays solid)
		block = if giant
			then near(mid, 0.65, 0.8) or near(mid, 1, 0.52) or near(mid + a.Root.CFrame.LookVector * size * 0.75, 0.75, 0.55)
			else near(mid, 0.8, 0.52)
	end
	if block ~= (a.Glass == true) then
		a.Glass = block
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Name ~= "Root" then
				p.LocalTransparencyModifier = if block then 0.82 else 0
			end
		end
	end
end

-- Photo ------------------------------------------------------------------------------------------------------

local function takePhoto()
	local cam = workspace.CurrentCamera
	local best, bestScore = nil, math.huge
	for model, a in anims do
		if not model:GetAttribute("Dead") then
			local to = a.Root.Position - cam.CFrame.Position
			local dist = to.Magnitude
			if dist < 180 then
				local angle = math.acos(math.clamp(to.Unit:Dot(cam.CFrame.LookVector), -1, 1))
				if angle < math.rad(12) and angle * dist < bestScore then
					best, bestScore = model, angle * dist
				end
			end
		end
	end
	screenOverlay(Color3.new(1, 1, 1), 0.2, 0.35)
	if best then
		Net.Get("Photo"):FireServer(best)
	end
end

function DinoClient.Init()
	-- BillboardGuis only render as direct children of PlayerGui (not inside a Folder).
	tagGui = player:WaitForChild("PlayerGui")

	for _, m in CollectionService:GetTagged("Dino") do
		task.spawn(register, m)
	end
	CollectionService:GetInstanceAddedSignal("Dino"):Connect(function(m)
		task.spawn(register, m)
	end)
	CollectionService:GetInstanceRemovedSignal("Dino"):Connect(unregister)

	-- PreSimulation: after the Animator, so our Transforms stick
	local DinoLod = require(Controllers.DinoLod)
	RunService.PreSimulation:Connect(function(dt)
		local cam = workspace.CurrentCamera
		local camCf = if cam then cam.CFrame else CFrame.new()
		local camPos, look = camCf.Position, camCf.LookVector
		local lod = DinoLod.Tier()
		for model, a in anims do
			if model.Parent and a.Root.Parent then
				-- far-away dinos animate at ~10 fps to save time
				a.Accum += dt
				local rel = a.Root.Position - camPos
				local d = rel.Magnitude
				local size = (a :: any).Size0
				if not size then
					size = model:GetAttribute("Size") or 4;
					(a :: any).Size0 = size
				end
				local wait = if d > 350 then 0.1 else 0
				-- v130: behind the camera nobody sees the pose, so 10 fps is plenty
				if d > size * 2 + 25 and rel:Dot(look) < 0 then
					wait = 0.1
				elseif lod > 0 then
					-- phones / low graphics: 30 fps past the full-detail radius, 15 fps past twice that
					local r = DinoLod.Radius(size)
					if d > r * 2 then
						wait = math.max(wait, 1 / 15)
					elseif d > r then
						wait = math.max(wait, 1 / 30)
					end
				end
				if a.Accum < wait then
					continue
				end
				if d < 60 and (State.DinoMode or (a :: any).Glass) then
					clearView(model, a, camPos, size)
				end
				local step = a.Accum
				a.Accum = 0
				local ok, err = pcall(animate, a, step)
				if not ok and not a.Warned then
					a.Warned = true
					warn("[DinoClient]", model.Name, err)
				end
			else
				unregister(model)
			end
		end
	end)

	Net.Get("ItemFx").OnClientEvent:Connect(onItemFx)

	buildCaptureGui()
	RunService.RenderStepped:Connect(updateCapture)

	-- P / D-pad down / on-screen button (mobile) takes a photo
	require(Controllers.Actions).Bind("PH_Photo", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and not State.TabletOpen then
			takePhoto()
		end
		return Enum.ContextActionResult.Pass
	end, true, Enum.KeyCode.P, Enum.KeyCode.DPadDown)
	game:GetService("ContextActionService"):SetTitle("PH_Photo", "Photo")
	game:GetService("ContextActionService"):SetPosition("PH_Photo", UDim2.new(1, -95, 0, 125))
end

return DinoClient
