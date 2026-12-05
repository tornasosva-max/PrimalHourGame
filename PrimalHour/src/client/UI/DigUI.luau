-- DigUI: the fossil excavation minigame. A bone lies buried under layers of dirt; a brush
-- sweeps along a timing meter. Hit the orange zone to brush a layer away (the white core is a
-- PERFECT hit). Three slips and the fossil crumbles. Every hit has its own sound + dust burst,
-- and the finished fossil is lifted out with a shine.
--
-- Protocol is unchanged: FossilDigStart(token, zoneSize, hitsNeeded) -> FossilDigResult(token, hits).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local UIKit = require(UI.UIKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local DigUI = {}

local DIRT = { Color3.fromRGB(122, 88, 58), Color3.fromRGB(104, 74, 48), Color3.fromRGB(140, 104, 70), Color3.fromRGB(92, 66, 44) }
local BONE = Color3.fromRGB(232, 220, 192)
local BONE_DARK = Color3.fromRGB(196, 180, 148)

local function sfx(name: string, pitch: number?, at3d: boolean?)
	local Sfx = require(Controllers.SfxController)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	Sfx.Fx(name, if at3d then root else nil, 1, pitch or 1)
end

local function frame(props): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	return f
end

local function round(f: GuiObject, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = if r then UDim.new(0, r) else UDim.new(0.5, 0)
	c.Parent = f
end

-- A chunky dinosaur femur drawn from frames, centred in `parent`.
local function drawBone(parent: Frame): { Frame }
	local parts = {}
	local shaft = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.16), BackgroundColor3 = BONE, Rotation = -8, ZIndex = 2, Parent = parent })
	round(shaft, 10)
	table.insert(parts, shaft)
	for _, spec in { { 0.2, 0.36 }, { 0.2, 0.6 }, { 0.8, 0.4 }, { 0.8, 0.64 } } do
		local knob = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(spec[1], spec[2]), Size = UDim2.fromScale(0.12, 0.3), BackgroundColor3 = BONE, ZIndex = 2, Parent = parent })
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = 1
		ar.Parent = knob
		round(knob)
		table.insert(parts, knob)
	end
	-- shading line + hairline cracks
	local shade = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromScale(0.58, 0.04), BackgroundColor3 = BONE_DARK, Rotation = -8, ZIndex = 3, Parent = parent })
	round(shade, 4)
	table.insert(parts, shade)
	return parts
end

local function burst(parent: GuiObject, at: UDim2, color: Color3, n: number)
	for _ = 1, n do
		local s = math.random(4, 9)
		local p = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(s, s), BackgroundColor3 = color, ZIndex = 8, Parent = parent })
		round(p, 2)
		local a = math.random() * math.pi * 2
		local d = math.random(30, 90)
		local to = at + UDim2.fromOffset(math.cos(a) * d, math.sin(a) * d - 20)
		TweenService:Create(p, TweenInfo.new(0.5 + math.random() * 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = to, BackgroundTransparency = 1, Rotation = math.random(-180, 180) }):Play()
		task.delay(0.9, function()
			p:Destroy()
		end)
	end
end

local function popText(parent: GuiObject, text: string, color: Color3)
	local l = UIKit.Label({ Text = text, FontFace = Theme.Display, TextSize = 30, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(300, 36), ZIndex = 9, TextStrokeTransparency = 0.2, Parent = parent })
	l.TextSize = 40
	TweenService:Create(l, TweenInfo.new(0.18, Enum.EasingStyle.Back), { TextSize = 30 }):Play()
	TweenService:Create(l, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.35), { Position = UDim2.fromScale(0.5, 0.3), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.1, function()
		l:Destroy()
	end)
end

local function shake(f: GuiObject, amount: number)
	local base = f.Position
	task.spawn(function()
		for i = 1, 6 do
			local k = (1 - i / 6) * amount
			f.Position = base + UDim2.fromOffset(math.random(-1, 1) * k, math.random(-1, 1) * k)
			task.wait(0.03)
		end
		f.Position = base
	end)
end

function DigUI.Run(gui: ScreenGui, token: string, zoneSize: number, hitsNeeded: number)
	State.SetMouseFree("FossilDig", true)
	local panel = UIKit.Panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromOffset(540, 330), Parent = gui })
	UIKit.Stroke(panel, Theme.Accent, 2, 0.1)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 700, vp.Y / 620), 0.55, 1.1)
	panel.Position = UDim2.fromScale(0.5, 0.75)
	TweenService:Create(panel, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.66) }):Play()

	UIKit.Label({ Text = "EXCAVATION", FontFace = Theme.Display, TextSize = 22, Position = UDim2.fromOffset(18, 10), Size = UDim2.new(0.6, 0, 0, 24), Parent = panel })
	local status = UIKit.Label({ Text = "Brush when the marker crosses the orange zone. White core = PERFECT.", TextSize = 12, FontFace = Theme.MonoRegular, TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(18, 36), Size = UDim2.new(1, -36, 0, 16), Parent = panel })
	local slipsLabel = UIKit.Label({ Text = "", FontFace = Theme.Mono, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 14), Size = UDim2.fromOffset(160, 18), Parent = panel })

	-- the dig site: strata, the buried bone, and dirt clods on top
	local site = frame({ Position = UDim2.fromOffset(18, 58), Size = UDim2.new(1, -36, 0, 170), BackgroundColor3 = Color3.fromRGB(84, 60, 40), ClipsDescendants = true, Parent = panel })
	round(site, 8)
	for i = 0, 4 do
		local band = frame({ Position = UDim2.fromScale(0, i * 0.2), Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = DIRT[i % #DIRT + 1], BackgroundTransparency = 0.25, Parent = site })
		band.ZIndex = 1
	end
	local bed = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.86), BackgroundTransparency = 1, Parent = site })
	local boneParts = drawBone(bed)
	-- dirt clods covering the bone (cleared a batch per good hit)
	local clods = {}
	local cols, rows = 10, 4
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			local clod = frame({
				Position = UDim2.new(c / cols, math.random(-4, 4), r / rows, math.random(-4, 4)),
				Size = UDim2.new(1 / cols, 10, 1 / rows, 10),
				BackgroundColor3 = DIRT[math.random(1, #DIRT)],
				Rotation = math.random(-12, 12),
				ZIndex = 4,
				Parent = site,
			})
			round(clod, 6)
			table.insert(clods, clod)
		end
	end
	-- shuffle so each hit uncovers a scattered patch
	for i = #clods, 2, -1 do
		local j = math.random(1, i)
		clods[i], clods[j] = clods[j], clods[i]
	end
	local cracks = {}

	-- timing meter
	local track = frame({ Position = UDim2.fromOffset(18, 242), Size = UDim2.new(1, -36, 0, 26), BackgroundColor3 = Theme.PanelLight, Parent = panel })
	round(track, 7)
	local zone = frame({ Size = UDim2.fromScale(zoneSize, 1), BackgroundColor3 = Theme.Accent, Parent = track })
	round(zone, 6)
	local perfect = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.3, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.15, Parent = zone })
	round(perfect, 4)
	local cursor = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, 6, 1, 14), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 5, Parent = track })
	round(cursor, 3)
	UIKit.Stroke(cursor, Color3.new(0, 0, 0), 1.5, 0.3)
	-- a little brush riding the marker
	local brushIcon = frame({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -2), Size = UDim2.fromOffset(6, 16), BackgroundColor3 = Color3.fromRGB(150, 100, 60), ZIndex = 6, Parent = cursor })
	round(brushIcon, 2)
	local bristles = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.fromOffset(12, 7), BackgroundColor3 = Color3.fromRGB(240, 210, 150), ZIndex = 6, Parent = brushIcon })
	round(bristles, 2)
	local pips = {}
	for i = 1, hitsNeeded do
		local pip = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (i - (hitsNeeded + 1) / 2) * 30, 0, 296), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = Theme.PanelLight, Rotation = 45, Parent = panel })
		round(pip, 4)
		UIKit.Stroke(pip, Theme.Accent, 1.5, 0.2)
		pips[i] = pip
	end

	local hits, misses, perfects = 0, 0, 0
	local zoneStart = 0
	local function newZone()
		zoneStart = math.random() * (1 - zoneSize)
		zone.Position = UDim2.fromScale(zoneStart, 0)
		zone.Size = UDim2.fromScale(zoneSize, 1)
		zone.BackgroundTransparency = 0.6
		TweenService:Create(zone, TweenInfo.new(0.2), { BackgroundTransparency = 0 }):Play()
	end
	newZone()
	slipsLabel.Text = "SLIPS ○ ○ ○"
	local pos, speed, dir = 0, 0.85, 1
	local finished = false

	local function uncover(batch: number)
		for _ = 1, batch do
			local clod = table.remove(clods)
			if not clod then
				break
			end
			local at = clod.Position + UDim2.new(0.05, 0, 0.12, 0)
			burst(site, at, clod.BackgroundColor3, 3)
			TweenService:Create(clod, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = clod.Position + UDim2.fromOffset(math.random(-30, 30), -40), BackgroundTransparency = 1, Rotation = clod.Rotation + math.random(-90, 90) }):Play()
			task.delay(0.4, function()
				clod:Destroy()
			end)
		end
	end

	local function strike()
		if finished then
			return
		end
		local center = zoneStart + zoneSize / 2
		local inZone = pos >= zoneStart and pos <= zoneStart + zoneSize
		local isPerfect = inZone and math.abs(pos - center) <= zoneSize * 0.15
		if inZone then
			hits += 1
			local pip = pips[hits]
			if pip then
				pip.BackgroundColor3 = if isPerfect then Color3.new(1, 1, 1) else Theme.Accent
				pip.Size = UDim2.fromOffset(28, 28)
				TweenService:Create(pip, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(20, 20) }):Play()
			end
			local batch = math.ceil(#clods / math.max(1, hitsNeeded - hits + 1))
			uncover(batch)
			if isPerfect then
				perfects += 1
				popText(site, "PERFECT!", Color3.fromRGB(255, 245, 200))
				sfx("DigPerfect", 1 + hits * 0.06)
				burst(track, UDim2.fromScale(pos, 0.5), Color3.new(1, 1, 1), 10)
			else
				popText(site, "CLEAN!", Theme.Accent)
				sfx("DigSuccess", 0.9 + hits * 0.1)
				burst(track, UDim2.fromScale(pos, 0.5), Theme.Accent, 6)
			end
			sfx("ShovelDig", 1.1, true)
			speed *= 1.18
			status.Text = if hits < hitsNeeded then `{hitsNeeded - hits} layer{if hitsNeeded - hits == 1 then "" else "s"} left` else "Fossil exposed!"
			status.TextColor3 = Theme.Text
			newZone()
		else
			misses += 1
			sfx("DigMiss", 0.85 + math.random() * 0.2)
			popText(site, "TOO ROUGH", Theme.Danger)
			shake(panel, 8)
			-- a crack spreads across the bone
			local crack = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.3 + math.random() * 0.4, 0.45 + math.random() * 0.1), Size = UDim2.fromScale(0.14, 0.012), BackgroundColor3 = Color3.fromRGB(60, 44, 30), Rotation = math.random(-60, 60), ZIndex = 3, Parent = bed })
			table.insert(cracks, crack)
			status.Text = `Too rough! {3 - misses} slip{if 3 - misses == 1 then "" else "s"} left`
			status.TextColor3 = Theme.Danger
			slipsLabel.Text = "SLIPS " .. string.rep("● ", misses) .. string.rep("○ ", 3 - misses)
			slipsLabel.TextColor3 = Theme.Danger
		end
		if hits >= hitsNeeded or misses >= 3 then
			finished = true
		end
	end

	local inputConn = UserInputService.InputBegan:Connect(function(input, processed)
		if processed and input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			strike()
		end
	end)
	local started = os.clock()
	while not finished and os.clock() - started < 25 do
		local dt = RunService.RenderStepped:Wait()
		pos += dir * speed * dt
		if pos >= 1 then
			pos, dir = 1, -1
		elseif pos <= 0 then
			pos, dir = 0, 1
		end
		cursor.Position = UDim2.fromScale(pos, 0.5)
		brushIcon.Rotation = math.sin(os.clock() * 18) * 15
	end
	inputConn:Disconnect()
	local success = hits >= hitsNeeded
	if success then
		-- clear what's left and lift the fossil out with a shine
		uncover(#clods)
		for _, p in boneParts do
			TweenService:Create(p, TweenInfo.new(0.4), { BackgroundColor3 = Color3.fromRGB(255, 244, 214) }):Play()
		end
		local glow = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.2, 0.3), BackgroundColor3 = Color3.fromRGB(255, 230, 150), BackgroundTransparency = 0.3, ZIndex = 1, Parent = bed })
		round(glow)
		TweenService:Create(glow, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1.2, 1.6), BackgroundTransparency = 1 }):Play()
		TweenService:Create(bed, TweenInfo.new(0.6, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.42) }):Play()
		local banner = if perfects >= hitsNeeded then "FLAWLESS EXCAVATION" else "FOSSIL EXCAVATED"
		status.Text = banner
		status.TextColor3 = Color3.fromRGB(255, 220, 120)
		popText(site, banner, Color3.fromRGB(255, 220, 120))
		sfx("DigComplete", 1)
		burst(site, UDim2.fromScale(0.5, 0.5), Color3.fromRGB(255, 230, 150), 18)
	else
		status.Text = "The fossil crumbled."
		status.TextColor3 = Theme.Danger
		sfx("DigFail", 0.8)
		for _, p in boneParts do
			TweenService:Create(p, TweenInfo.new(0.6), { BackgroundColor3 = Color3.fromRGB(120, 100, 80), Rotation = p.Rotation + math.random(-25, 25), Position = p.Position + UDim2.fromOffset(0, 30), BackgroundTransparency = 0.6 }):Play()
		end
		burst(site, UDim2.fromScale(0.5, 0.5), Color3.fromRGB(150, 130, 100), 16)
	end
	-- the server enforces a minimum dig time; wait it out so a fast perfect dig still counts
	local elapsed = os.clock() - started
	if elapsed < 3.2 and success then
		task.wait(3.2 - elapsed)
	end
	Net.Get("FossilDigResult"):FireServer(token, hits)
	task.wait(if success then 1.2 else 0.9)
	TweenService:Create(panel, TweenInfo.new(0.2), { Position = UDim2.fromScale(0.5, 0.8) }):Play()
	task.wait(0.2)
	panel:Destroy()
	State.SetMouseFree("FossilDig", false)
end

return DigUI
