-- RunBuild (v176, survival place only): putting things down in your camp after you picked them at the workbench.
--   * a see-through picture of it stands where you look: green = fine, red = not here (the reason is under it)
--   * click / PLACE puts it down, R / TURN turns it, X / DONE stops. Walls snap to the wall next to them
--   * you keep building until you stop or the scrap is gone
--   * the hammer: look at something you built, click, and you get the scrap back
-- The server checks everything again and takes the scrap (Services/Survival/Builds).

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local RunBuilds = require(Shared.Modules.RunBuilds)
local WorldShape = require(Shared.Modules.WorldShape)

local Controllers = script.Parent
local SfxController = require(Controllers.SfxController)
local State = require(Controllers.State)
local UI = Controllers.Parent.UI

local RunBuild = {}
RunBuild.Active = nil :: any -- the bench entry you are placing

local player = Players.LocalPlayer
local RS = ReplicatedStorage
local FLAT = Vector3.new(1, 0, 1)
local GOOD, BAD = Color3.fromRGB(110, 255, 120), Color3.fromRGB(255, 80, 70)
local ghost: Model? = nil
local glow: Highlight
local yaw = 0
local place: CFrame? = nil
local fine = false
local target: Model? = nil
local lastAt = 0
local hint: any = nil

local function root(): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function gears(): number
	return RS:GetAttribute("Run_Gears") or 0
end

function RunBuild.Count(id: string): number
	local n = 0
	for _, m in CollectionService:GetTagged("RunBuild") do
		if m:GetAttribute("Id") == id then
			n += 1
		end
	end
	return n
end

local function others(): { any }
	local out = {}
	for _, m in CollectionService:GetTagged("RunBuild") do
		if m:IsA("Model") and m:IsDescendantOf(workspace) then
			table.insert(out, { Id = m:GetAttribute("Id"), CFrame = m:GetPivot(), Model = m })
		end
	end
	return out
end

local function touch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function showHint()
	local Plain = require(UI.Plain)
	if not hint then
		local gui = Plain.Gui("PH_RunBuild", 12)
		local f = Plain.Glass(gui, 10, { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(330, 50), BackgroundTransparency = 0.35 })
		Plain.Fit(f)
		hint = {
			Gui = gui, Root = f,
			Name = Plain.Text(f, "", 16, { Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, 20) }),
			Line = Plain.Text(f, "", 13, { Position = UDim2.fromOffset(0, 27), Size = UDim2.new(1, 0, 0, 17) }),
		}
	end
	hint.Gui.Enabled = RunBuild.Active ~= nil
	hint.Root.Position = UDim2.new(0.5, 0, 1, -62 * Plain.Scale())
end

local function setHint(name: string, line: string, bad: boolean)
	local Plain = require(UI.Plain)
	hint.Name.Text, hint.Line.Text = name, line
	hint.Line.TextColor3 = if bad then Plain.RED else Plain.GREY
end

function RunBuild.Stop()
	if not RunBuild.Active then
		return
	end
	RunBuild.Active = nil
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	target, place, fine = nil, nil, false
	glow.Enabled, glow.Adornee = false, nil
	RunService:UnbindFromRenderStep("PH_RunBuild")
	ContextActionService:UnbindAction("PH_BuildTurn")
	ContextActionService:UnbindAction("PH_BuildDone")
	showHint()
end

function RunBuild.Turn()
	if RunBuild.Active and not RunBuild.Active.Hammer then
		yaw += math.pi / 4
		SfxController.Fx("Click", nil, 0.7, 1.2)
	end
end

function RunBuild.Place()
	local entry = RunBuild.Active
	if not entry or os.clock() - lastAt < 0.18 then
		return
	end
	lastAt = os.clock()
	if entry.Hammer then
		if target then
			Net.Get("Run"):FireServer("Unbuild", target)
		else
			SfxController.Fx("Warning", nil, 0.4)
		end
	elseif fine and place then
		local _, y = place:ToOrientation()
		Net.Get("Run"):FireServer("Place", entry.Id, place.X, place.Z, y)
	else
		SfxController.Fx("Warning", nil, 0.5)
	end
end

-- where you look, on the ground, never far away
local function aim(r: BasePart): Vector3
	local cam = workspace.CurrentCamera.CFrame
	local ground = r.Position.Y - 3
	local dir = cam.LookVector
	local flat = (dir * FLAT).Unit
	local far = 13
	if dir.Y < -0.04 then
		local hit = cam.Position + dir * ((ground - cam.Position.Y) / dir.Y)
		far = math.clamp((hit - r.Position):Dot(flat), 6, 13)
	end
	-- under the crosshair (the camera looks over your shoulder)
	local behind = ((r.Position - cam.Position) * FLAT):Dot(flat)
	local at = cam.Position + flat * (behind + far)
	return Vector3.new(at.X, r.Position.Y, at.Z)
end

local function step()
	local entry = RunBuild.Active
	local r = root()
	if not entry then
		return
	end
	if not r or State.Downed or State.Cinematic or State.TabletOpen or State.IsMouseFree() or RS:GetAttribute("Run_State") ~= "Play" then
		RunBuild.Stop()
		return
	end
	local keys = if touch() then "" elseif entry.Hammer then "[Click] Take down   [X] Done" else "[Click] Build   [R] Turn   [X] Done"
	if entry.Hammer then
		local at = aim(r)
		local best, bd = nil, 7
		for _, o in others() do
			local d = ((o.CFrame.Position - at) * FLAT).Magnitude - Config.Builds[o.Id].Size.X * 0.3
			if d < bd then
				best, bd = o.Model, d
			end
		end
		target = best
		glow.Adornee, glow.Enabled = best, best ~= nil
		glow.FillColor, glow.OutlineColor = BAD, BAD
		setHint("🔨 HAMMER", if best then (if touch() then "You get the scrap back" else keys) else "Look at something you built", false)
		return
	end
	if gears() < entry.Cost or (entry.Max and RunBuild.Count(entry.Id) >= entry.Max) then
		if os.clock() - lastAt > 0.6 then -- (the last one was just paid)
			RunBuild.Stop()
		end
		return
	end
	local at = aim(r)
	local list = others()
	local cf = CFrame.new(at.X, WorldShape.Height(at.X, at.Z), at.Z) * CFrame.Angles(0, yaw, 0)
	cf = RunBuilds.Snap(entry.Id, cf, list)
	cf = CFrame.new(cf.X, WorldShape.Height(cf.X, cf.Z), cf.Z) * cf.Rotation
	local light = Config.Generator[RS:GetAttribute("Run_Level") or 1].Light
	local ok, why = RunBuilds.Check(entry.Id, cf, light, list)
	place, fine = cf, ok
	if ghost then
		ghost:PivotTo(cf)
	end
	glow.Adornee, glow.Enabled = ghost, true
	glow.FillColor, glow.OutlineColor = if ok then GOOD else BAD, if ok then GOOD else BAD
	setHint(`{entry.Name}   🔩 {entry.Cost} / {gears()}`, if ok then (if touch() then entry.Info else keys) else why or "", not ok)
end

function RunBuild.Start(entry: any)
	RunBuild.Stop()
	RunBuild.Active = entry
	if not entry.Hammer then
		local m = RunBuilds.Build(entry.Id)
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanCollide, p.CanQuery, p.CastShadow = false, false, false
				p.Transparency = if p.Transparency >= 1 then 1 else 0.45
				p:AddTag("CameraIgnore")
			end
		end
		m.Name = "BuildGhost"
		m.Parent = workspace:FindFirstChild("PH_RunFx") or workspace
		ghost = m
	end
	local look = workspace.CurrentCamera.CFrame.LookVector
	yaw = math.floor(math.atan2(-look.X, -look.Z) / (math.pi / 4) + 0.5) * math.pi / 4
	lastAt = os.clock()
	ContextActionService:BindActionAtPriority("PH_BuildTurn", function(_, state)
		if state == Enum.UserInputState.Begin then
			RunBuild.Turn()
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.R, Enum.KeyCode.ButtonY)
	ContextActionService:BindActionAtPriority("PH_BuildDone", function(_, state)
		if state == Enum.UserInputState.Begin then
			RunBuild.Stop()
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.X, Enum.KeyCode.ButtonB)
	showHint()
	RunService:BindToRenderStep("PH_RunBuild", Enum.RenderPriority.Camera.Value + 8, step)
end

function RunBuild.Init()
	glow = Instance.new("Highlight")
	glow.Name = "PH_BuildGlow"
	glow.FillTransparency, glow.OutlineTransparency = 0.7, 0
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Enabled = false
	glow.Parent = workspace:FindFirstChild("PH_RunFx") or workspace
end

return RunBuild