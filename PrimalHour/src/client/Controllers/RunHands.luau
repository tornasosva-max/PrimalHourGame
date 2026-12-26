-- RunHands (v174, survival place only): what your hands do during a run.
--   * look at a log / amber / microwave: its label says what it is worth in little flames, bolts or forks (v175).
--     E takes it into the sack, holding the mouse button drags it along, cooked food: E eats, F stores
--     (phones: the STORE, DRAG, EAT and DROP buttons of UI/MobileControls)
--   * X drops one thing, Z switches the flashlight, F eats from the sack
--   * trees shake and fall, rocks crack, things fly into the fire and the grinder, meat sizzles
-- The server owns everything (Services/Survival/Loose + Gather); this only asks and shows.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local ItemModels = require(Shared.Modules.ItemModels)
local Net = require(Shared.Modules.Net)
local RunGear = require(Shared.Modules.RunGear)
local RunItems = require(Shared.Modules.RunItems)
local WorldShape = require(Shared.Modules.WorldShape)

local Controllers = script.Parent
local Actions = require(Controllers.Actions)
local CameraShake = require(Controllers.CameraShake)
local CombatController = require(Controllers.CombatController)
local SfxController = require(Controllers.SfxController)
local State = require(Controllers.State)
local UI = Controllers.Parent.UI

local RunHands = {}
RunHands.Holding = nil :: Model?

local player = Players.LocalPlayer
local RS = ReplicatedStorage
local C3 = Color3.fromRGB
local FLAT = Vector3.new(1, 0, 1)
local fx: Folder

local function send(...)
	Net.Get("Run"):FireServer(...)
end

local function touch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function myRoot(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function free(): boolean
	return RS:GetAttribute("Run_State") == "Play" and not State.Downed and not State.Cinematic and not State.TabletOpen and not State.IsMouseFree()
		and not State.DinoMode and not player:GetAttribute("Run_Dead")
end

-- Looking at things ------------------------------------------------------------------------------------------------

local items: { [Model]: boolean } = {}
local target: Model? = nil
local aimed = false -- right under the crosshair (needed for dragging with the mouse)
local takePrompt: ProximityPrompt
local glow: Highlight

-- The label over it: the name, what it is worth, and (computers) the keys
local label: any = nil
local function worth(def: any): string
	if def.Cook then
		return "🔥 Cook me!"
	end
	return string.rep("🔥", def.Fire or 0) .. (if def.Fire and def.Scrap then " " else "") .. string.rep("🔩", def.Scrap or 0) .. string.rep("🍴", def.Food or 0)
end
local HINT = { Seed = "Drop it: a tree grows", Battery = "For your light", Serum = "Drink it: be a dino!" }

-- v180: gear on the ground: is it better than mine? (the server decides, this is only the label)
local function better(def: any): (boolean, string)
	if def.Gear == "Kit" then
		return true, "For your bar"
	elseif def.Gear == "Gun" then
		local mine = (require(Controllers.ClientData).Get("Weapons") or {})[def.Id]
		if mine and (mine.Tier or 1) >= def.Tier then
			return false, "You have it! For a friend?"
		end
		return true, if mine then "Stronger than yours!" else "New gun!"
	end
	local have = 0
	if def.Gear == "Sack" then
		have = table.find(Config.Sacks, player:GetAttribute("Run_Bag") or 0) or 0
	elseif def.Gear == "Armor" then
		for i, a in Config.Armor do
			if player:GetAttribute("ArmorId") == a.Id then
				have = i
			end
		end
	else
		have = player:GetAttribute("Run_" .. def.Gear) or 0
	end
	if have >= def.Tier then
		return false, if have == def.Tier then "You have it! For a friend?" else "Yours is better! For a friend?"
	end
	return true, "Better than yours!"
end

local function showLabel(m: Model?)
	if not label then
		local Plain = require(UI.Plain)
		local b = Instance.new("BillboardGui")
		b.Name = "PH_ItemLabel"
		b.ResetOnSpawn = false
		b.AlwaysOnTop = true
		b.LightInfluence = 0
		b.StudsOffsetWorldSpace = Vector3.new(0, 1.6, 0)
		b.SizeOffset = Vector2.new(0, 0.5)
		b.Parent = player:WaitForChild("PlayerGui")
		local f = Plain.Box(b, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(240, 58) })
		Plain.Fit(f)
		label = {
			Gui = b, Fit = Plain.Scale,
			Name = Plain.Text(f, "", 15, { Size = UDim2.new(1, 0, 0, 18) }),
			Worth = Plain.Text(f, "", 15, { Position = UDim2.fromOffset(0, 19), Size = UDim2.new(1, 0, 0, 20) }),
			Keys = Plain.Text(f, "", 12, { Position = UDim2.fromOffset(0, 41), Size = UDim2.new(1, 0, 0, 14), TextColor3 = Plain.GREY }),
		}
	end
	local kind = m and m:GetAttribute("Item")
	local def = kind and Config.Items[kind]
	label.Gui.Enabled = def ~= nil
	if not m or not def then
		return
	end
	local k = label.Fit()
	label.Gui.Size = UDim2.fromOffset(240 * k, 58 * k)
	label.Gui.Adornee = m.PrimaryPart
	label.Name.Text = def.Name
	label.Name.TextColor3 = if def.Star then RunGear.Color(def) else Color3.new(1, 1, 1)
	if def.Gear then
		local good, text = better(def)
		label.Worth.Text = text
		label.Worth.TextColor3 = if good then C3(130, 240, 130) else C3(255, 214, 90)
		label.Keys.Text = if touch() or RunHands.Holding then "" else `[E] {if def.Act == "TAKE" then "Take" else "Equip"}   [F] Store   [Hold] Drag`
		return
	end
	label.Worth.TextColor3 = Color3.new(1, 1, 1)
	label.Worth.Text = HINT[kind] or (if def.Trade then "The trader wants it" else worth(def))
	label.Keys.Text = if touch() or RunHands.Holding then "" elseif def.Food then "[E] Eat   [F] Store" elseif kind == "Battery" or kind == "Serum" then "[E] Take" else "[E] Store   [Hold] Drag"
end

local function look()
	local root = myRoot()
	local best: Model?, score, bestRay = nil, math.huge, math.huge
	if root and free() and not RunHands.Holding then
		local cam = workspace.CurrentCamera.CFrame
		local dir = cam.LookVector
		for m in items do
			local r = m.PrimaryPart
			if r and not m:GetAttribute("Held") then
				local pos = r.Position
				local dist = (pos - root.Position).Magnitude
				if dist < 14 then
					local to = pos - cam.Position
					local along = to:Dot(dir)
					local ray = if along > 0 then (to - dir * along).Magnitude else 99
					if ray < 2.6 or dist < 8 then
						local s = ray + dist * 0.35
						if s < score then
							best, score, bestRay = m, s, ray
						end
					end
				end
			end
		end
	end
	aimed = best ~= nil and bestRay < 2.4
	if best ~= target then
		target = best
		glow.Adornee = best
		glow.Enabled = best ~= nil
		takePrompt.Enabled = false
		takePrompt.Parent = if best then best.PrimaryPart else fx
		takePrompt.Enabled = best ~= nil and not touch()
	end
	showLabel(RunHands.Holding or best)
end

-- (the phone buttons)
function RunHands.Target(): string?
	return if target and target.Parent and not RunHands.Holding then target:GetAttribute("Item") else nil
end

function RunHands.Take()
	if target and not RunHands.Holding then
		send("Take", target)
	end
end

local function foodInSack(): boolean
	for _, k in string.split(player:GetAttribute("Run_Sack") or "", ",") do
		if Config.Items[k] and Config.Items[k].Food then
			return true
		end
	end
	return false
end

local function targetFood(): Model?
	local m = RunHands.Holding or target
	local def = m and m.Parent and Config.Items[m:GetAttribute("Item") or ""]
	return if def and def.Food then m else nil
end

-- v180: gear in front of you: what the button says (EQUIP / TAKE), nil = no gear there
function RunHands.GearAct(): string?
	local m = RunHands.Holding or target
	local def = m and m.Parent and Config.Items[m:GetAttribute("Item") or ""]
	return if def and def.Gear and free() then def.Act else nil
end
function RunHands.Equip()
	local m = RunHands.Holding or target
	if m and RunHands.GearAct() then
		RunHands.Holding = nil
		send("Equip", m)
	end
end
function RunHands.DrinkSerum()
	if free() and (player:GetAttribute("Run_Serum") or 0) > 0 then
		send("Serum")
	end
end

-- (the EAT button: food in front of you, or some in the sack when you could use it)
function RunHands.CanEat(): boolean
	return free() and (targetFood() ~= nil or ((player:GetAttribute("Food") or 100) < 80 and foodInSack()))
end

-- raw meat with you? (v176: E at the campfire cooks all of it)
function RunHands.HasRaw(): boolean
	local h = RunHands.Holding
	if h and h.Parent and Config.Items[h:GetAttribute("Item") or ""].Cook then
		return true
	end
	for _, k in string.split(player:GetAttribute("Run_Sack") or "", ",") do
		if Config.Items[k] and Config.Items[k].Cook then
			return true
		end
	end
	return false
end
function RunHands.AtFire(): boolean
	local r = myRoot()
	return r ~= nil and (r.Position * FLAT).Magnitude < Config.CookStuds
end
function RunHands.Cook()
	if RunHands.Holding then
		RunHands.LetGo()
	else
		send("Cook")
	end
end

function RunHands.EatFromSack()
	send("Eat")
end

function RunHands.EatNow()
	local m = targetFood()
	if m then
		send("Eat", m)
	elseif foodInSack() then
		send("Eat")
	end
end

function RunHands.Carry()
	RunHands.Grab(target)
end

-- Dragging ------------------------------------------------------------------------------------------------------------

local holdDist = 7
local heldAt = 0

function RunHands.Grab(m: Model?): boolean
	local root = myRoot()
	if not m or not m.PrimaryPart or RunHands.Holding or not root or not free() then
		return false
	end
	RunHands.Holding = m
	heldAt = os.clock()
	holdDist = math.clamp((m.PrimaryPart.Position - root.Position).Magnitude, 5.5, 8.5)
	send("Grab", m)
	SfxController.Fx("Pickup", nil, 0.5, 0.8)
	return true
end

function RunHands.LetGo()
	if RunHands.Holding then
		RunHands.Holding = nil
		send("LetGo")
		SfxController.Fx("PlaceDown", nil, 0.4, 1.2)
	end
end

local function stepDrag()
	local m = RunHands.Holding
	if not m then
		return
	end
	local part = m.PrimaryPart
	local root = myRoot()
	if not m.Parent or not part or not root or not free() then
		RunHands.Holding = nil
		if m.Parent then
			send("LetGo")
		end
		return
	end
	if m:GetAttribute("Held") ~= player.UserId then
		if os.clock() - heldAt > 1 then
			RunHands.Holding = nil -- (the server said no)
		end
		return
	end
	-- right on the crosshair, a few studs past you (the camera looks over your shoulder)
	local cam = workspace.CurrentCamera.CFrame
	local from = root.Position + Vector3.new(0, 1.6, 0)
	local goal = cam.Position + cam.LookVector * ((from - cam.Position):Dot(cam.LookVector) + holdDist)
	-- in front of you, never behind or under the ground
	local ahead = (goal - from) * FLAT
	if ahead.Magnitude < 4 then
		goal += (cam.LookVector * FLAT).Unit * (4 - ahead.Magnitude)
	end
	goal = Vector3.new(goal.X, math.clamp(goal.Y, WorldShape.Height(goal.X, goal.Z) + 1.2, from.Y + 7), goal.Z)
	local v = (goal - part.Position) * 13
	part.AssemblyLinearVelocity = if v.Magnitude > 90 then v.Unit * 90 else v
	part.AssemblyAngularVelocity *= 0.85
end

-- Flashlight --------------------------------------------------------------------------------------------------------------

type Torch = { Root: BasePart, At: Attachment, Spot: SpotLight, Model: Model, Tier: number, Cone: BasePart, Long: number }

-- v176 the light you can see in the air: a soft cone, just as wide as what the flashlight reaches (it is also what
-- scares the Stalker away)
local CONE = 0.9
local function makeCone(def: any): (BasePart, number)
	local long = math.min(def.Range * 0.9, 46)
	local wide = math.tan(math.rad(def.Angle / 2)) * long * 2
	local models = RS:FindFirstChild("RunModels")
	local made = models and models:FindFirstChild("LightCone") :: BasePart? -- (Build/PlaceSetup)
	local p = if made then made:Clone() else Instance.new("Part")
	p.Name = "TorchCone"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = if made then CONE else 1
	p.Size = Vector3.new(wide, long, wide)
	p:AddTag("CameraIgnore")
	p.Parent = fx
	return p, long
end
local torches: { [Player]: Torch } = {}

local function dropTorch(p: Player)
	local t = torches[p]
	if t then
		torches[p] = nil
		t.At:Destroy()
		t.Cone:Destroy()
		t.Model:Destroy()
	end
end

local function stepTorches()
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local t = torches[p]
		local tier = p:GetAttribute("Run_Light") or 0
		local on = p:GetAttribute("Run_LightOn") == true and tier > 0 and root ~= nil and not p:GetAttribute("Run_Dead") and not (c :: Model):GetAttribute("IsDino")
		if t and (not on or t.Root ~= root or t.Tier ~= tier) then
			dropTorch(p)
			t = nil
		end
		if on and not t and root then
			local def = Config.Lights[tier]
			local at = Instance.new("Attachment")
			at.Name = "TorchBeam"
			at.Parent = root
			local s = Instance.new("SpotLight")
			s.Face, s.Angle, s.Range, s.Brightness = Enum.NormalId.Front, def.Angle, def.Range, def.Bright
			s.Color = C3(255, 240, 205)
			s.Shadows = false
			s.Parent = at
			-- the lamp itself sits on your left shoulder
			local m = ItemModels.Build(def.Id)
			local torso = (c :: Model):FindFirstChild("UpperTorso") or root
			m:ScaleTo(0.8)
			m:PivotTo((torso :: BasePart).CFrame * CFrame.new(-1, 1.05, -0.35))
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide, d.CanQuery, d.CanTouch, d.Massless, d.Anchored = false, false, false, true, false
				end
			end
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = torso :: BasePart, m.PrimaryPart
			w.Parent = m.PrimaryPart
			m.Parent = fx
			local cone, long = makeCone(def)
			torches[p] = { Root = root, At = at, Spot = s, Model = m, Tier = tier, Cone = cone, Long = long }
		end
	end
	for p in torches do
		if p.Parent ~= Players then
			dropTorch(p)
		end
	end
end

local function aimTorches()
	for p, t in torches do
		if t.Root.Parent then
			-- v177: out of your chest, straight ahead of your BODY (turn around, or use shift lock, to point it)
			local ahead = t.Root.CFrame.LookVector * FLAT
			local dir = ((if ahead.Magnitude > 0.01 then ahead.Unit else Vector3.zAxis) + Vector3.new(0, -0.1, 0)).Unit
			local from = t.Root.Position + Vector3.new(0, 2, 0)
			t.At.WorldCFrame = CFrame.lookAt(from + dir * 1.5, from + dir * 10)
			local lamp = if t.Model.PrimaryPart then t.Model.PrimaryPart.Position else from
			t.Cone.CFrame = CFrame.lookAlong(lamp + dir * (t.Long / 2), dir) * CFrame.Angles(math.pi / 2, 0, 0)
			if p == player then
				-- an almost empty battery flickers
				local left = p:GetAttribute("Run_Battery") or 100
				t.Spot.Enabled = left > 12 or (os.clock() * 7) % 1 > 0.25
				t.Cone.Transparency = if t.Spot.Enabled then CONE else 1
			end
		end
	end
end

function RunHands.ToggleLight()
	if free() then
		local on = not player:GetAttribute("Run_LightOn")
		send("Light", on)
		SfxController.Fx("Click", nil, 0.9, if on then 1.3 else 0.9)
	end
end

function RunHands.Drop(kind: string?)
	if RunHands.Holding then
		RunHands.LetGo()
	elseif free() then
		send("Drop", kind)
	end
end

-- Chips, shakes and falls ---------------------------------------------------------------------------------------------------

local CHIP = { Tree = { C3(196, 146, 90), C3(116, 74, 42), C3(96, 180, 70) }, Amber = { C3(255, 172, 44), C3(240, 128, 18), C3(255, 220, 140) }, Scrap = { C3(180, 188, 202), C3(168, 92, 52), C3(255, 200, 80) } }

local function chips(pos: Vector3, kind: string, n: number)
	for i = 1, n do
		local p = Instance.new("Part")
		p.Size = Vector3.one * (0.3 + math.random() * 0.45)
		p.Color = CHIP[kind][math.random(1, 3)]
		p.Material = if kind == "Amber" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		p.Parent = fx
		p.AssemblyLinearVelocity = Vector3.new(math.random(-14, 14), math.random(10, 26), math.random(-14, 14))
		p.AssemblyAngularVelocity = Vector3.new(math.random(-12, 12), math.random(-12, 12), 0)
		TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.one * 0.05 }):Play()
		task.delay(0.72, p.Destroy, p)
	end
end

-- one bar for whatever you are chopping
local bar: any = nil
local function showBar(pos: Vector3, left: number)
	local Cartoon = require(UI.Cartoon)
	if not bar then
		local at = Instance.new("Attachment")
		at.Parent = workspace.Terrain
		local b = Instance.new("BillboardGui")
		b.Name = "PH_ChopBar"
		b.ResetOnSpawn = false
		b.Size = UDim2.fromOffset(130, 24)
		b.AlwaysOnTop = true
		b.LightInfluence = 0
		b.Adornee = at
		b.Parent = player:WaitForChild("PlayerGui")
		local _, set = Cartoon.Bar(b, C3(110, 230, 90), { Size = UDim2.fromScale(1, 1) })
		bar = { At = at, Gui = b, Set = set, Until = 0 }
	end
	bar.At.WorldPosition = pos + Vector3.new(0, 3, 0)
	bar.Set(left)
	bar.Gui.Enabled = true
	local until_ = os.clock() + 1.6
	bar.Until = until_
	task.delay(1.65, function()
		if bar.Until == until_ then
			bar.Gui.Enabled = false
		end
	end)
end

local shaking: { [Instance]: boolean } = {}
local function shake(m: Instance, from: Vector3)
	if shaking[m] or not m.Parent then
		return
	end
	shaking[m] = true
	local pv = m :: PVInstance
	local base = pv:GetPivot()
	local away = ((base.Position - from) * FLAT)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
	local axis = base:VectorToObjectSpace(Vector3.yAxis:Cross(away))
	local t0 = os.clock()
	local c
	c = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		if t > 0.32 or not m.Parent or m:GetAttribute("Falling") then
			c:Disconnect()
			shaking[m] = nil
			if m.Parent and not m:GetAttribute("Falling") then
				pv:PivotTo(base)
			end
			return
		end
		pv:PivotTo(base * CFrame.fromAxisAngle(axis, math.sin(t * 34) * 0.05 * (1 - t / 0.32)))
	end)
end

local on: { [string]: (any) -> () } = {}

function on.Hit(d)
	local cam = workspace.CurrentCamera.CFrame.Position
	if (d.Pos - cam).Magnitude > 160 then
		return
	end
	chips(d.Pos, d.Kind, 5)
	if d.Model then
		shake(d.Model, (d.By == player.UserId and myRoot() or { Position = d.Pos + Vector3.xAxis }).Position)
	end
	if d.Kind == "Tree" then
		SfxController.Fx("Bonk", d.Pos, 0.9, 0.62 + math.random() * 0.12)
		SfxController.Fx("ShovelDig", d.Pos, 0.45, 1.5)
	elseif d.Kind == "Amber" then
		SfxController.Fx("PickaxeHit", d.Pos, 0.9, 0.95 + math.random() * 0.15)
	else
		SfxController.Fx("MetalClang", d.Pos, 0.7, 0.9 + math.random() * 0.25)
	end
	if d.By == player.UserId then
		CameraShake.AddTrauma(0.12)
		showBar(d.Pos, d.Left)
	end
end

function on.TreeDown(d)
	local m = d.Model
	SfxController.Fx("AmberCrack", d.Pos, 0.8, 0.55)
	SfxController.Fx("LeapWhoosh", d.Pos, 0.7, 0.6)
	task.delay(0.85, function()
		SfxController.Fx("BigThud", d.Pos + d.Dir * 8, 0.8, 1)
		if (d.Pos - workspace.CurrentCamera.CFrame.Position).Magnitude < 60 then
			CameraShake.AddTrauma(0.3)
		end
		chips(d.Pos + d.Dir * 9 + Vector3.new(0, 1.5, 0), "Tree", 14)
	end)
	if not m or not m.Parent then
		return
	end
	m:SetAttribute("Falling", true)
	local base = CFrame.new(d.Pos)
	local rel = base:ToObjectSpace(m:GetPivot())
	local axis = Vector3.yAxis:Cross(d.Dir)
	local t0 = os.clock()
	local c
	c = RunService.Heartbeat:Connect(function()
		local k = math.min(1, (os.clock() - t0) / 0.85)
		if not m.Parent or os.clock() - t0 > 1.3 then
			c:Disconnect()
			return
		end
		m:PivotTo(base * CFrame.fromAxisAngle(axis, k * k * k * math.rad(86)) * rel)
	end)
end

function on.Broke(d)
	chips(d.Pos, d.Kind, 16)
	SfxController.Fx(if d.Kind == "Amber" then "AmberShatter" else "Rubble", d.Pos, 0.9)
end

function on.Planted(d)
	chips(d.Pos, "Tree", 6)
	SfxController.Fx("DirtBurst", d.Pos, 0.7, 1.2)
	SfxController.Fx("SeedPop", d.Pos, 0.8)
end

function on.Scared(d) -- (its scream: Controllers/StalkerAnims)
	if (d.Pos - workspace.CurrentCamera.CFrame.Position).Magnitude < 70 then
		CameraShake.AddTrauma(0.25)
	end
end

-- v180: a new piece of gear on somebody
function on.Equipped(d)
	local def = Config.Items[d.Kind]
	chips(d.Pos, "Amber", 8)
	SfxController.Fx("Equip", nil, 0.8)
	SfxController.Fx("LevelUp", nil, 0.4, 1.3)
	if def then
		require(UI.RunUI).Float(d.Pos + Vector3.new(0, 2.4, 0), d.Kind, def.Name)
	end
end

function on.CrateIn(d)
	SfxController.Fx("PlaceDown", d.Pos, 0.7, 1.1)
	require(UI.RunUI).Float(d.Pos, d.Kind, "+1")
end

-- something flies into a machine
local grinding = 0
function on.Toss(d)
	local m = RunItems.Build(d.Kind)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide = true, false
		end
	end
	m.Parent = fx
	local t0 = os.clock()
	local dist = (d.To - d.From).Magnitude
	local long = math.clamp(dist / 34, 0.32, 0.7)
	local spin = math.random() * 6
	local c
	c = RunService.RenderStepped:Connect(function()
		local k = math.min(1, (os.clock() - t0) / long)
		m:PivotTo(CFrame.new(d.From:Lerp(d.To, k) + Vector3.new(0, math.sin(k * math.pi) * (3 + dist * 0.18), 0)) * CFrame.Angles(k * 5 + spin, k * 3, 0))
		if k >= 1 then
			c:Disconnect()
			m:Destroy()
			if d.Where == "Cook" then
				SfxController.Fx("Sizzle", d.To, 0.9)
				return
			elseif d.Where == "Fire" then
				chips(d.To, "Amber", 8)
				SfxController.Fx("FireBreath", d.To, 0.35, 1.5)
				SfxController.Fx("Sizzle", d.To, 0.6)
			else
				grinding = os.clock() + 0.9
				chips(d.To, if d.Kind == "Wood" or d.Kind == "BigWood" or d.Kind == "Chair" then "Tree" else "Scrap", 10)
				SfxController.Fx("RobotServo", d.To, 0.8, 0.7)
				SfxController.Fx("Purchase", d.To, 0.5, 1.2)
			end
			require(UI.RunUI).Float(d.To + Vector3.new(0, 3, 0), string.rep(if d.Where == "Fire" then "🔥" else "🔩", d.N), "+")
		end
	end)
end

-- raw meat at the fire: it flies in, sizzles, and the server lets the cooked piece hop out again
function on.Cook(d)
	on.Toss({ Kind = d.Kind, From = d.From, To = d.To, Where = "Cook" })
	task.delay(d.Seconds, function()
		SfxController.Fx("SeedPop", d.To, 0.8)
	end)
end

local rollers: { Model } = {}
local function stepGrinder(dt: number)
	if os.clock() > grinding then
		return
	end
	if #rollers == 0 or not rollers[1].Parent then
		table.clear(rollers)
		local world = workspace:FindFirstChild("World")
		local g = world and world:FindFirstChild("Grinder", true)
		for _, r in g and g:GetChildren() or {} do
			if r.Name == "Roller" then
				table.insert(rollers, r :: Model)
			end
		end
	end
	for i, r in rollers do
		r:PivotTo(r:GetPivot() * CFrame.Angles((if i == 1 then 1 else -1) * dt * 11, 0, 0))
	end
end

-- Start ---------------------------------------------------------------------------------------------------------------------------

function RunHands.Init()
	fx = Instance.new("Folder")
	fx.Name = "PH_RunHands"
	fx.Parent = workspace
	glow = Instance.new("Highlight")
	glow.FillColor, glow.FillTransparency = C3(255, 230, 120), 0.65
	glow.OutlineColor, glow.OutlineTransparency = C3(255, 255, 255), 0
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Enabled = false
	glow.Parent = fx

	local function prompt(name: string, action: string, key: Enum.KeyCode, pad: Enum.KeyCode): ProximityPrompt
		local p = Instance.new("ProximityPrompt")
		p.Name = name
		p.ActionText = action
		p.KeyboardKeyCode, p.GamepadKeyCode = key, pad
		p.HoldDuration = 0
		p.MaxActivationDistance = 18
		p.RequiresLineOfSight = false
		p.ClickablePrompt = false -- (a mouse click must drag the thing, not press its bubble)
		p.Enabled = false
		p.Parent = fx
		return p
	end
	takePrompt = prompt("Take", "TAKE", Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	takePrompt.Style = Enum.ProximityPromptStyle.Custom -- (the label over the thing says it, no bubble)
	takePrompt.Triggered:Connect(function()
		if RunHands.GearAct() then
			RunHands.Equip()
		elseif targetFood() then
			RunHands.EatNow()
		else
			RunHands.Take()
		end
	end)
	local Build = require(Controllers.RunBuild)
	-- the campfire's own bubble: COOK, only while you carry raw meat
	local spot = Instance.new("Part")
	spot.Name = "CookSpot"
	spot.Size, spot.Transparency = Vector3.one, 1
	spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.CastShadow = true, false, false, false, false
	spot.CFrame = CFrame.new(0, 26, 0)
	spot.Parent = fx
	local cook = prompt("Cook", "COOK MEAT", Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	cook.MaxActivationDistance = Config.CookStuds + 2
	cook.ClickablePrompt = true
	cook.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	cook.Parent = spot
	cook.Triggered:Connect(function()
		RunHands.Cook()
	end)
	RunService.Heartbeat:Connect(function()
		cook.Enabled = free() and not Build.Active and target == nil and RunHands.HasRaw() and RunHands.AtFire()
	end)
	Actions.Bind("PH_RunFood", function(_, state)
		if state == Enum.UserInputState.Begin and not State.Downed and free() then
			if targetFood() or (RunHands.GearAct() and not RunHands.Holding) then
				RunHands.Take()
			else
				RunHands.EatNow()
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.F, Enum.KeyCode.DPadRight)

	local function add(m: Instance)
		if m:IsA("Model") then
			items[m] = true
		end
	end
	for _, m in CollectionService:GetTagged("RunItem") do
		add(m)
	end
	CollectionService:GetInstanceAddedSignal("RunItem"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("RunItem"):Connect(function(m)
		items[m :: Model] = nil
		if RunHands.Holding == m then
			RunHands.Holding = nil
		end
	end)

	-- the mouse button on a thing drags it, everywhere else it swings
	local wasBuilding = false
	CombatController.BeforeFire = function(began: boolean): boolean
		if Build.Active and began then -- (v176: the button puts it down)
			wasBuilding = true
			Build.Place()
			return true
		elseif wasBuilding and not began then
			wasBuilding = false
			return true
		end
		if touch() then
			return false
		end
		if not began then
			local had = RunHands.Holding ~= nil
			RunHands.LetGo()
			return had
		end
		return aimed and RunHands.Grab(target)
	end
	Actions.Bind("PH_RunDrop", function(_, state)
		if state == Enum.UserInputState.Begin and not State.Downed then
			RunHands.Drop()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.X, Enum.KeyCode.DPadDown)
	Actions.Bind("PH_RunSerum", function(_, state)
		if state == Enum.UserInputState.Begin then
			RunHands.DrinkSerum()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.J)
	Actions.Bind("PH_RunLight", function(_, state)
		if state == Enum.UserInputState.Begin then
			RunHands.ToggleLight()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Z, Enum.KeyCode.DPadUp)

	Net.Get("Run").OnClientEvent:Connect(function(kind, data)
		local fn = on[kind]
		if fn then
			fn(data or {})
		end
	end)
	local slow = 0
	RunService.RenderStepped:Connect(function(dt)
		stepDrag()
		aimTorches()
		stepGrinder(dt)
		slow += dt
		if slow > 0.08 then
			slow = 0
			look()
			stepTorches()
		end
	end)
end

return RunHands
