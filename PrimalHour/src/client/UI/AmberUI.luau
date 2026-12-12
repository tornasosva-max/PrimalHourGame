-- AmberUI: the amber mining minigame. Amber targets pop up around the screen; click / tap each
-- one before its ring closes. Every hit is one pickaxe swing (your character swings, the deposit
-- cracks, chips fly). The deposit shatters after a random 4-7 hits (server decides).
--
-- AmberMineStart(token, needed, pos) -> AmberMineHit(token) per click -> AmberMineEnd(token, ok, amount)
-- Also plays the 3D crack / shatter effects for everyone (ItemFx "AmberHit" / "AmberShatter").

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local Vfx = require(Controllers.Vfx)
local UIKit = require(UI.UIKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local AmberUI = {}

local AMBER = Color3.fromRGB(255, 160, 40)
local AMBER_DEEP = Color3.fromRGB(200, 100, 20)
local RING_TIME = 1.35

local gui: ScreenGui
local session: any = nil

local function sfx(name: string, pitch: number?, at: (Vector3 | BasePart)?, vol: number?)
	require(Controllers.SfxController).Fx(name, at, vol or 1, pitch or 1, 120)
end

local function frame(props): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	return f
end

local function circle(f: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
end

local function uiBurst(at: UDim2, n: number)
	for _ = 1, n do
		local s = math.random(5, 11)
		local p = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(s, s), BackgroundColor3 = if math.random() < 0.5 then AMBER else Color3.fromRGB(255, 220, 120), Rotation = math.random(0, 90), ZIndex = 20, Parent = gui })
		local a = math.random() * math.pi * 2
		local d = math.random(40, 120)
		TweenService:Create(p, TweenInfo.new(0.45 + math.random() * 0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = at + UDim2.fromOffset(math.cos(a) * d, math.sin(a) * d), BackgroundTransparency = 1, Rotation = math.random(-200, 200) }):Play()
		Debris:AddItem(p, 0.8)
	end
end

local function pop(text: string, color: Color3, at: UDim2, size: number?)
	-- v141: big cartoon letters with the ink outline
	local l = UIKit.Label({ Text = text, FontFace = Theme.Title or Theme.Display, TextSize = size or 26, TextColor3 = color, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(360, 44), ZIndex = 22, Parent = gui })
	TweenService:Create(l, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = at - UDim2.fromOffset(0, 50), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(l, 0.85)
end

-- fade a target (its pictures, frames and outlines) in `t` seconds
local function fadeTarget(target: GuiObject, t: number, size: number)
	TweenService:Create(target, TweenInfo.new(t), { Size = UDim2.fromOffset(size, size) }):Play()
	for _, d in target:GetDescendants() do
		if d:IsA("ImageLabel") then
			TweenService:Create(d, TweenInfo.new(t), { ImageTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, TweenInfo.new(t), { Transparency = 1 }):Play()
		elseif d:IsA("GuiObject") then
			TweenService:Create(d, TweenInfo.new(t), { BackgroundTransparency = 1 }):Play()
		end
	end
end

-- 3D: shake the crystals of the deposit at `pos` and throw chips
local function depositParts(pos: Vector3): { BasePart }
	local out = {}
	for _, p in workspace:GetPartBoundsInRadius(pos, 7) do
		if CollectionService:HasTag(p, "AmberCrystal") and p.Transparency < 1 then
			table.insert(out, p)
		end
	end
	return out
end

local function chips(pos: Vector3, count: number, speed: number, big: boolean?)
	local cam = workspace.CurrentCamera
	if (cam.CFrame.Position - pos).Magnitude > 200 then
		return
	end
	for _ = 1, count do
		local p = Instance.new("Part")
		p.Size = Vector3.one * (if big then 0.3 + math.random() * 0.5 else 0.15 + math.random() * 0.25)
		p.Color = if math.random() < 0.6 then AMBER else AMBER_DEEP
		p.Material = Enum.Material.Glass
		p.Transparency = 0.15
		p.Reflectance = 0.15
		p.CanCollide = big == true
		p.CanQuery = false
		p.CanTouch = false
		p.CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		p.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * speed, speed * (0.5 + math.random() * 0.7), (math.random() - 0.5) * speed)
		p.CastShadow = false
		p.Parent = cam
		local life = if big then 1.6 else 0.8
		task.delay(life - 0.3, function()
			if p.Parent then
				TweenService:Create(p, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = p.Size * 0.05 }):Play()
			end
		end)
		Debris:AddItem(p, life)
	end
end

local function onItemFx(kind: string, pos: any, data: any)
	if typeof(pos) ~= "Vector3" then
		return
	end
	data = if type(data) == "table" then data else {}
	if kind == "AmberHit" then
		local progress = tonumber(data.Progress) or 0
		sfx("AmberCrack", 0.9 + progress * 0.5, pos, 0.9)
		chips(pos, 3, 16)
		Vfx.Chip(pos + Vector3.new(0, 1.5, 0), nil, AMBER, Color3.fromRGB(120, 84, 50), 1 + progress * 0.5)
		if progress > 0.5 then
			Vfx.Sparkle(pos + Vector3.new(0, 1.5, 0), AMBER, 0.8, 3)
		end
		for _, p in depositParts(pos) do
			local base = p.CFrame
			task.spawn(function()
				for i = 1, 4 do
					p.CFrame = base * CFrame.new((math.random() - 0.5) * 0.25, 0, (math.random() - 0.5) * 0.25)
					task.wait(0.03)
				end
				p.CFrame = base
			end)
			-- glow brighter as it cracks apart
			local light = p:FindFirstChildOfClass("PointLight")
			if light then
				light.Brightness = 1 + progress * 4
				TweenService:Create(light, TweenInfo.new(0.4), { Brightness = 1 + progress * 1.5 }):Play()
			end
		end
	elseif kind == "AmberShatter" then
		sfx("AmberShatter", 1, pos, 1.1)
		chips(pos, 12, 30, true)
		local at = pos + Vector3.new(0, 1.5, 0)
		Vfx.Shatter(at, { Color = AMBER, Scale = 1.3, Rock = Color3.fromRGB(120, 84, 50), Crystal = true })
		Vfx.Shockwave(Vfx.Ground(pos) or pos, nil, 9, AMBER)
		Vfx.Sparkle(at, Color3.fromRGB(255, 215, 120), 1.2, 10)
	end
end

-- The minigame ------------------------------------------------------------------------------------------

local function endSession(ok: boolean, amount: number?)
	local s = session
	if not s then
		return
	end
	session = nil
	s.Done = true
	if s.Target then
		s.Target:Destroy()
	end
	if ok then
		pop(`+{amount or 0} AMBER`, AMBER, UDim2.fromScale(0.5, 0.42), 40)
		uiBurst(UDim2.fromScale(0.5, 0.45), 24)
	else
		pop("THE VEIN WENT COLD", Theme.Danger, UDim2.fromScale(0.5, 0.42), 28)
	end
	TweenService:Create(s.Header, TweenInfo.new(0.3), { Position = UDim2.new(0.5, 0, 0, -120) }):Play()
	task.delay(0.35, function()
		s.Header:Destroy()
	end)
	State.SetMouseFree("AmberMine", false)
	local character = player.Character
	if character then
		character:SetAttribute("MineSwingAt", nil)
	end
end

local spawnTarget

local function hit(s)
	if s.Done or not s.Target then
		return
	end
	local t = s.Target
	s.Target = nil
	s.Clicks += 1
	Net.Get("AmberMineHit"):FireServer(s.Token)
	-- instant local swing (the server's MineSwingAt confirms it for everyone else)
	local character = player.Character
	if character then
		character:SetAttribute("MineSwingAt", workspace:GetServerTimeNow())
	end
	sfx("AmberTap", 0.95 + math.min(s.Clicks, 8) * 0.04)
	local at = t.Position
	uiBurst(at, 10)
	local fast = (os.clock() - s.ShownAt) < RING_TIME * 0.45
	pop(if fast then "CRACK!" else "HIT!", if fast then Color3.fromRGB(255, 235, 160) else AMBER, at, if fast then 30 else 24)
	fadeTarget(t, 0.12, 120)
	Debris:AddItem(t, 0.15)
	task.delay(0.28, function()
		if not s.Done then
			spawnTarget(s)
		end
	end)
end

function spawnTarget(s)
	if s.Done then
		return
	end
	-- somewhere new on screen, away from the last one and out of the HUD corners
	local x, y
	for _ = 1, 8 do
		x, y = 0.18 + math.random() * 0.64, 0.22 + math.random() * 0.48
		if not s.Last or (Vector2.new(x, y) - s.Last).Magnitude > 0.22 then
			break
		end
	end
	s.Last = Vector2.new(x, y)
	-- v141: a shiny amber gem on a soft glow, with a gold ring closing in on it
	local Cartoon = require(UI.Cartoon)
	local t = Instance.new("TextButton")
	t.Text = ""
	t.AutoButtonColor = false
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(x, y)
	t.Size = UDim2.fromOffset(10, 10)
	t.ZIndex = 15
	t.Parent = gui
	local glow = Cartoon.Glow(t, Color3.fromRGB(255, 200, 90), 0, { Size = UDim2.fromScale(1.9, 1.9), ImageTransparency = 0.25, ZIndex = 14 })
	glow.Interactable = false
	local gem = Cartoon.Icon(t, "Amber", 0, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 16 })
	gem.Interactable = false
	-- the closing ring: click before it reaches the gem
	local ring = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(2.6, 2.6), BackgroundTransparency = 1, ZIndex = 14, Parent = t })
	circle(ring)
	local stroke = UIKit.Stroke(ring, Color3.fromRGB(255, 215, 80), 5, 0)
	ring.Interactable = false
	TweenService:Create(t, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(84, 84) }):Play()
	TweenService:Create(ring, TweenInfo.new(RING_TIME, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1.05, 1.05) }):Play()
	s.Target = t
	s.ShownAt = os.clock()
	t.Activated:Connect(function()
		if s.Target == t then
			hit(s)
		end
	end)
	task.delay(RING_TIME, function()
		if s.Target == t and not s.Done then
			-- too slow: the gem fizzles and another pops up
			s.Target = nil
			s.Misses += 1
			stroke.Color = Theme.Danger
			fadeTarget(t, 0.2, 20)
			Debris:AddItem(t, 0.25)
			sfx("Warning", 1.4, nil, 0.5)
			task.delay(0.3, function()
				if not s.Done then
					spawnTarget(s)
				end
			end)
		end
	end)
end

local function start(token: string, needed: number, pos: Vector3)
	if session then
		endSession(false)
	end
	State.SetMouseFree("AmberMine", true)
	-- v141: an amber cartoon card with the instructions and the deposit's crack bar
	local Cartoon = require(UI.Cartoon)
	local header = Cartoon.Card(gui, Color3.fromRGB(230, 140, 30), {
		Name = "AmberHeader",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -120),
		Size = UDim2.fromOffset(400, 96),
		SliceScale = 0.36,
		ZIndex = 2,
	})
	Cartoon.Icon(header, "Amber", 56, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 18, 0, 14), Rotation = -12, ZIndex = 4 })
	Cartoon.TitleText(header, "TAP THE AMBER!", 24, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 28), ZIndex = 3 })
	Cartoon.BodyText(header, if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Tap each gem before the gold ring closes!" else "Click each gem before the gold ring closes! (or press Space)", 13, {
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = UIKit.INK,
		TextStrokeTransparency = 0.45,
		Position = UDim2.fromOffset(16, 36),
		Size = UDim2.new(1, -32, 0, 18),
		ZIndex = 3,
	})
	local bar, setFill = Cartoon.Bar(header, Color3.fromRGB(255, 220, 90), {
		Position = UDim2.fromOffset(20, 60),
		Size = UDim2.new(1, -40, 0, 22),
		ZIndex = 3,
	})
	setFill(1)
	Cartoon.Text(bar, "DEPOSIT", 12, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 5 })
	TweenService:Create(header, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 150) }):Play()
	local s = { Token = token, Needed = needed, Pos = pos, Header = header, Clicks = 0, Misses = 0, Done = false, Target = nil, ShownAt = 0, Last = nil }
	session = s
	-- the deposit's integrity bar follows the server's crack progress
	local depositModel
	for _, p in depositParts(pos) do
		depositModel = p:FindFirstAncestorWhichIsA("Model")
		break
	end
	if depositModel then
		local conn
		conn = depositModel:GetAttributeChangedSignal("MineProgress"):Connect(function()
			if s.Done then
				conn:Disconnect()
				return
			end
			local k = depositModel:GetAttribute("MineProgress") or 0
			setFill(1 - k)
		end)
	end
	-- keyboard / gamepad: Space or A hits the current target too
	local keyConn
	keyConn = UserInputService.InputBegan:Connect(function(input)
		if s.Done then
			keyConn:Disconnect()
			return
		end
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			hit(s)
		end
	end)
	task.delay(0.35, spawnTarget, s)
end

function AmberUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_AmberMine"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 24
	gui.Parent = player:WaitForChild("PlayerGui")
	Net.Get("AmberMineStart").OnClientEvent:Connect(function(token, needed, pos)
		if type(token) == "string" and typeof(pos) == "Vector3" then
			start(token, tonumber(needed) or 5, pos)
		end
	end)
	Net.Get("AmberMineEnd").OnClientEvent:Connect(function(token, ok, amount)
		if session and session.Token == token then
			endSession(ok == true, amount)
		end
	end)
	Net.Get("ItemFx").OnClientEvent:Connect(onItemFx)
	player.CharacterAdded:Connect(function()
		if session then
			endSession(false)
		end
	end)
end

return AmberUI
