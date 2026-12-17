-- MiningUI (v113): the strike minigame for ore veins in the Deep Mines.
--
-- Press the "Mine" prompt on a vein: your Ranger plants their feet and cocks the pick. A needle
-- swings across a carved stone arc; strike (click / tap / Space / the STRIKE button) while it's in
-- the glowing zone. Dead centre = PERFECT (double damage, sparks fly), in the zone = GOOD, outside
-- = MISS (the pick glances off). The zone jumps somewhere new after every strike. 3 PERFECTs in a
-- row is a combo (+1 ore); a vein broken with only PERFECTs is FLAWLESS (+1 more).
-- Rarer ore: a smaller zone and a faster needle. Better pickaxes widen the zone and hit harder.
--
-- Also plays the 3D vein effects for everyone (ItemFx "OreHit" / "OreShatter").

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Mining = require(Shared.Config.Mining)
local Loot = require(Shared.Config.Loot)
local Net = require(Shared.Modules.Net)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local Device = require(Controllers.Device)
local Vfx = require(Controllers.Vfx)
local UIKit = require(UI.UIKit)
local Cartoon = require(UI.Cartoon)
local NotifyUI = require(UI.NotifyUI)

local player = Players.LocalPlayer

local MiningUI = {}

local INK = Cartoon.INK
local STONE = Color3.fromRGB(70, 64, 66)
local GOLD = Color3.fromRGB(255, 225, 120)
local RARITY = {
	Common = Color3.fromRGB(200, 200, 200), Uncommon = Color3.fromRGB(110, 220, 120), Rare = Color3.fromRGB(80, 160, 255),
	Epic = Color3.fromRGB(190, 100, 255), Legendary = Color3.fromRGB(255, 190, 50), Mythic = Color3.fromRGB(255, 70, 170),
	Rebirth = Color3.fromRGB(70, 235, 255),
}

local ARC = 70 -- the meter spans -ARC..+ARC degrees
local RADIUS = 128
local SEGMENTS = 34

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

local function round(f: GuiObject, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = if r then UDim.new(0, r) else UDim.new(0.5, 0)
	c.Parent = f
end

local function pop(parent: Instance, text: string, color: Color3, pos: UDim2, size: number, rise: number?)
	local l = Cartoon.Text(parent, text, size, { TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(420, size + 8), ZIndex = 30 })
	local scale = Instance.new("UIScale")
	scale.Scale = 1.6
	scale.Parent = l
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(0.35, function()
		TweenService:Create(l, TweenInfo.new(0.5), { Position = pos - UDim2.fromOffset(0, rise or 30), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	Debris:AddItem(l, 0.9)
end

-- 3D vein effects ----------------------------------------------------------------------------------------

local function nodeAt(pos: Vector3): Model?
	local best, bd = nil, 6
	for _, m in CollectionService:GetTagged("OreNode") do
		if m:IsA("Model") and m.PrimaryPart then
			local d = (m.PrimaryPart.Position - pos).Magnitude
			if d < bd then
				best, bd = m, d
			end
		end
	end
	return best
end

local function chips(pos: Vector3, color: Color3, count: number, speed: number, big: boolean?)
	local cam = workspace.CurrentCamera
	if (cam.CFrame.Position - pos).Magnitude > 200 then
		return
	end
	for i = 1, count do
		local p = Instance.new("Part")
		local s = if big then 0.35 + math.random() * 0.6 else 0.15 + math.random() * 0.3
		p.Size = Vector3.new(s, s * 1.8, s)
		local rock = i % 3 == 0
		p.Color = if rock then Color3.fromRGB(85, 80, 84) else color
		p.Material = if rock then Enum.Material.Slate else Enum.Material.Glass
		p.Transparency = if rock then 0 else 0.2
		p.Reflectance = if rock then 0 else 0.25
		p.CastShadow = false
		p.CanCollide = big == true
		p.CanQuery = false
		p.CanTouch = false
		p.CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		p.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * speed, speed * (0.4 + math.random() * 0.7), (math.random() - 0.5) * speed)
		p.AssemblyAngularVelocity = Vector3.new(math.random() * 20, math.random() * 20, 0)
		p.Parent = cam
		-- shrink away instead of popping out of existence
		local life = if big then 1.8 else 0.9
		task.delay(life - 0.35, function()
			if p.Parent then
				TweenService:Create(p, TweenInfo.new(0.33, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = p.Size * 0.05 }):Play()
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
	local ore = Mining.Ores[data.Ore or ""]
	if not ore then
		return
	end
	if kind == "OreHit" then
		local progress = tonumber(data.Progress) or 0
		if data.Quality ~= "Miss" then
			sfx("AmberCrack", 0.85 + progress * 0.5, pos, 0.8)
			-- pick strike: impact star, sparks, rock chips and crystal glints (bigger on a Perfect)
			local perfect = data.Quality == "Perfect"
			local at = pos + Vector3.new(0, 1.5, 0)
			Vfx.Chip(at, nil, ore.Glow or ore.Color, Color3.fromRGB(85, 80, 84), if perfect then 1.5 else 1.05)
			Vfx.Emit("Shards", at, if perfect then 6 else 3, { Color = ore.Color, Scale = 0.55, Spread = 70 })
			if perfect then
				Vfx.Emit("Glints", at, 5, { Color = (ore.Glow or ore.Color):Lerp(Color3.new(1, 1, 1), 0.4), Scale = 0.9 })
			end
		end
		local node = nodeAt(pos)
		if node then
			for _, p in node:GetDescendants() do
				if p:IsA("BasePart") and CollectionService:HasTag(p, "OreCrystal") and p.Transparency < 1 then
					local base = p.CFrame
					task.spawn(function()
						for _ = 1, 4 do
							p.CFrame = base * CFrame.new((math.random() - 0.5) * 0.22, 0, (math.random() - 0.5) * 0.22)
							task.wait(0.03)
						end
						p.CFrame = base
					end)
				elseif p:IsA("PointLight") then
					local base = p:GetAttribute("BaseBrightness") or p.Brightness
					p:SetAttribute("BaseBrightness", base)
					p.Brightness = base * (2.5 + progress * 3)
					TweenService:Create(p, TweenInfo.new(0.45), { Brightness = base * (1 + progress) }):Play()
				end
			end
		end
	elseif kind == "OreShatter" then
		sfx("AmberShatter", 1.1, pos, 1.1)
		chips(pos, ore.Color, 10, 30, true) -- a few real rocks bounce off the floor
		-- v119: the vein bursts into glittering crystal shards with a flash and a light ring
		Vfx.Shatter(pos + Vector3.new(0, 1.5, 0), { Color = ore.Glow, Scale = 1.3, Rock = Color3.fromRGB(85, 80, 84), Crystal = true })
		Vfx.Shockwave(pos + Vector3.new(0, 0.6, 0), Vector3.yAxis, 8, ore.Glow, 0.5)
		Vfx.Light(pos + Vector3.new(0, 1.5, 0), ore.Glow, 5, 30, 0.5)
		-- then the ore pops out and gets pulled into the miner's pouch
		local miner: BasePart? = nil
		local bestD = 26
		for _, pl in Players:GetPlayers() do
			local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r and (r.Position - pos).Magnitude < bestD then
				miner, bestD = r, (r.Position - pos).Magnitude
			end
		end
		if miner and (workspace.CurrentCamera.CFrame.Position - pos).Magnitude < 150 then
			for i = 1, 6 do
				local gem = Instance.new("Part")
				gem.Size = Vector3.new(0.45, 0.7, 0.45)
				gem.Anchored = true
				gem.CanCollide = false
				gem.CanQuery = false
				gem.CanTouch = false
				gem.Material = Enum.Material.Neon
				gem.Color = ore.Glow
				gem.Parent = workspace.CurrentCamera
				-- a glowing streak behind each gem as it flies to the miner
				Vfx.Trail(gem, { Color = Vfx.Hot(ore.Glow, 0.4), Width = 0.45, Life = 0.25 })
				local a = i / 6 * math.pi * 2
				local start = pos + Vector3.new(0, 1.5, 0)
				local peak = start + Vector3.new(math.cos(a) * 2.6, 3 + math.random() * 1.5, math.sin(a) * 2.6)
				local t0 = os.clock()
				local spin = math.random() * 6
				task.spawn(function()
					while gem.Parent do
						local t = os.clock() - t0
						if t < 0.4 then -- pop up and out
							local k = t / 0.4
							gem.CFrame = CFrame.new(start:Lerp(peak, 1 - (1 - k) ^ 2)) * CFrame.Angles(spin + t * 9, t * 7, 0)
						else -- hang a beat, then get sucked toward the miner
							local k = math.clamp((t - 0.4 - i * 0.04) / 0.35, 0, 1)
							local target = if miner.Parent then miner.Position else peak
							gem.CFrame = CFrame.new(peak:Lerp(target, k * k)) * CFrame.Angles(spin + t * 9, t * 7, 0)
							gem.Size = Vector3.new(0.45, 0.7, 0.45) * (1 - k * 0.7)
							if k >= 1 then
								if i == 6 then
									Vfx.Sparkle(target, ore.Glow, 0.8, 6) -- the pouch twinkles as the last one lands
								end
								gem:Destroy()
								break
							end
						end
						RunService.Heartbeat:Wait()
					end
				end)
				Debris:AddItem(gem, 2)
			end
		end
		local node = nodeAt(pos)
		if node then
			for _, p in node:GetDescendants() do
				if p:IsA("PointLight") and p:GetAttribute("BaseBrightness") then
					p.Brightness = p:GetAttribute("BaseBrightness")
				end
			end
		end
	end
end

-- The meter ------------------------------------------------------------------------------------------------

local function angleOf(p: number): number
	return -ARC + p * ARC * 2
end

local function arcPos(deg: number, r: number): UDim2
	local a = math.rad(deg)
	return UDim2.new(0.5, math.sin(a) * r, 1, -math.cos(a) * r)
end

local function paintZone(s)
	local zc, zw = s.ZoneCenter, s.Zone
	for i, seg in s.Segments do
		local p = (i - 0.5) / SEGMENTS
		local d = math.abs(p - zc)
		if d <= zw * 0.22 then
			seg.BackgroundColor3 = GOLD
			seg.Size = UDim2.fromOffset(15, 30)
		elseif d <= zw / 2 then
			seg.BackgroundColor3 = s.OreColor
			seg.Size = UDim2.fromOffset(14, 26)
		else
			seg.BackgroundColor3 = Color3.fromRGB(48, 42, 46)
			seg.Size = UDim2.fromOffset(12, 20)
		end
	end
end

local function newZone(s)
	local half = s.Zone / 2 + 0.04
	local c
	for _ = 1, 6 do
		c = half + math.random() * (1 - half * 2)
		if not s.ZoneCenter or math.abs(c - s.ZoneCenter) > 0.2 then
			break
		end
	end
	s.ZoneCenter = c
	paintZone(s)
end

local function closeUI(s, delay: number?)
	if s.Closed then
		return
	end
	s.Closed = true
	if s.Conn then
		s.Conn:Disconnect()
	end
	if s.InputConn then
		s.InputConn:Disconnect()
	end
	ContextActionService:UnbindAction("PH_MineStrike")
	State.SetMouseFree("Mining", false)
	task.delay(math.max(0, (delay or 0) - 0.1), function()
		require(UI.Focus).Exit("Mining") -- the HUD fades back in
	end)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.AutoRotate = true
	end
	local panel = s.Panel
	task.delay(delay or 0, function()
		TweenService:Create(panel, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Position = panel.Position + UDim2.fromOffset(700, 0) }):Play()
		Debris:AddItem(panel, 0.3)
	end)
	if session == s then
		session = nil
	end
end

local function strike(s)
	if s.Closed or s.Busy or os.clock() - s.LastStrike < 0.34 then
		return
	end
	s.LastStrike = os.clock()
	local p = s.Needle
	local d = math.abs(p - s.ZoneCenter)
	local quality = if d <= s.Zone * 0.22 then "Perfect" elseif d <= s.Zone / 2 then "Good" else "Miss"
	-- instant feedback: swing now (the server confirms for everyone else)
	local c = player.Character
	if c then
		c:SetAttribute("MineQuality", quality)
		c:SetAttribute("MineSwingAt", workspace:GetServerTimeNow())
	end
	s.Freeze = os.clock() + 0.22
	local at = UDim2.new(0.5, 0, 1, -RADIUS - 62)
	if quality == "Perfect" then
		s.Combo += 1
		pop(s.Meter, "PERFECT!", GOLD, at, 34)
		if s.Combo >= 2 then
			pop(s.Meter, `COMBO x{s.Combo}!`, s.OreColor:Lerp(Color3.new(1, 1, 1), 0.3), at + UDim2.fromOffset(0, 34), 20, 20)
		end
		sfx("AmberTap", 1.2 + math.min(s.Combo, 6) * 0.06)
	elseif quality == "Good" then
		s.Combo = 0
		pop(s.Meter, "GOOD", s.OreColor:Lerp(Color3.new(1, 1, 1), 0.4), at, 28)
		sfx("AmberTap", 1)
	else
		s.Combo = 0
		pop(s.Meter, "MISS", Color3.fromRGB(255, 90, 80), at, 26)
		sfx("Warning", 1.5, nil, 0.4)
	end
	-- flash the screen edge and kick the meter
	s.Flash.BackgroundColor3 = if quality == "Perfect" then GOLD elseif quality == "Good" then s.OreColor else Color3.fromRGB(255, 60, 50)
	s.Flash.BackgroundTransparency = if quality == "Miss" then 0.8 else 0.72
	TweenService:Create(s.Flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	s.Kick.Scale = if quality == "Perfect" then 1.08 else 1.04
	TweenService:Create(s.Kick, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.spawn(function()
		local ok, res = pcall(function()
			return Net.Get("Mining"):InvokeServer("Strike", { Token = s.Token, Quality = quality })
		end)
		if ok and type(res) == "table" and res.Ok and not s.Closed then
			s.Hp = res.Hp
			s.SetHp(res.Hp, res.Max)
			if res.Streak and s.SetStreak then
				s.SetStreak(res.Streak)
			end
		end
	end)
	newZone(s)
end

local function buildPanel(res)
	local ore = Mining.Ores[res.Ore]
	local pick = Mining.Pickaxes[res.Pick]
	local oreColor = ore.Color
	local rarityColor = RARITY[ore.Rarity] or Color3.new(1, 1, 1)
	local mobile = Device.IsMobile()
	local W, H = 460, 300

	-- right side of the screen, so your Ranger swinging the pick stays in full view
	local home = if mobile then UDim2.new(1, -16, 0.42, 0) else UDim2.new(1, -28, 1, -130)
	local panel = frame({ Name = "MinePanel", AnchorPoint = if mobile then Vector2.new(1, 0.5) else Vector2.new(1, 1), Position = home + UDim2.fromOffset(700, 0), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, Parent = gui })
	local scale = Instance.new("UIScale")
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = if mobile then math.clamp(vp.Y / 560, 0.58, 0.95) else math.clamp(vp.Y / 900, 0.8, 1.15)
	scale.Parent = panel
	local kick = Instance.new("UIScale")
	local holder = frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = panel })
	kick.Parent = holder
	local bg = Cartoon.Slab(holder, Color3.fromRGB(58, 50, 56), 0.6)
	bg.ZIndex = 1
	local edge = frame({ Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8), BackgroundTransparency = 1, ZIndex = 2, Parent = holder })
	round(edge, 14)
	UIKit.Stroke(edge, oreColor, 2.5, 0.35)

	-- title row
	local medal = Cartoon.ItemMedal(holder, 62, oreColor, ore.Drop[1])
	medal.Position = UDim2.fromOffset(14, 10)
	medal.ZIndex = 4
	Cartoon.Text(holder, string.upper(ore.Name), 24, { TextColor3 = rarityColor:Lerp(Color3.new(1, 1, 1), 0.25), Position = UDim2.fromOffset(84, 12), Size = UDim2.new(1, -150, 0, 28), ZIndex = 4 })
	local tag = Cartoon.Text(holder, string.upper(ore.Rarity) .. " ORE  ·  " .. string.upper(pick.Name), 13, { TextColor3 = Color3.fromRGB(220, 210, 200), Position = UDim2.fromOffset(84, 40), Size = UDim2.new(1, -150, 0, 16), ZIndex = 4 })
	tag.TextStrokeTransparency = 0.4
	-- v115: ore pouch fill (bottom left) and the PERFECT streak badge (above the panel)
	local pouchFull = (res.Pouch or 0) >= (res.PouchCap or 1) - 1
	local pouchLbl = Cartoon.Text(holder, `POUCH {res.Pouch or 0}/{res.PouchCap or "?"}`, 13, { TextColor3 = if pouchFull then Color3.fromRGB(255, 120, 100) else Color3.fromRGB(230, 220, 200), Position = UDim2.new(0, 18, 1, -30), Size = UDim2.fromOffset(110, 16), ZIndex = 6 })
	pouchLbl.TextStrokeTransparency = 0.3
	local streakBox = frame({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.fromOffset(250, 34), BackgroundColor3 = Color3.fromRGB(40, 30, 20), BackgroundTransparency = 0.1, ZIndex = 6, Visible = false, Parent = holder })
	round(streakBox, 17)
	UIKit.Stroke(streakBox, GOLD, 2.5, 0)
	local streakLbl = Cartoon.Text(streakBox, "", 18, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GOLD, Size = UDim2.fromScale(1, 1), ZIndex = 7 })
	local streakScale = Instance.new("UIScale")
	streakScale.Parent = streakBox
	local function setStreak(n: number)
		local bonus = math.min(math.floor(n / Mining.StreakStep), Mining.StreakMax)
		streakBox.Visible = n >= 2
		local toNext = Mining.StreakStep - n % Mining.StreakStep
		streakLbl.Text = if bonus >= Mining.StreakMax then `STREAK x{n}  ·  +{bonus} ORE (MAX)`
			elseif bonus > 0 then `STREAK x{n}  ·  +{bonus} ORE`
			else `STREAK x{n}  ·  {toNext} more = +1 ORE`
		streakScale.Scale = 1.18
		TweenService:Create(streakScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	setStreak(res.Streak or 0)

	-- vein health: one chunky segment per hit point
	local hpRow = frame({ Position = UDim2.fromOffset(84, 60), Size = UDim2.new(1, -110, 0, 14), BackgroundTransparency = 1, ZIndex = 4, Parent = holder })
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 3)
	list.Parent = hpRow
	local pips = {}
	local pipW = math.floor((W - 110 - (res.Max - 1) * 3) / res.Max)
	for i = 1, res.Max do
		local pip = frame({ Size = UDim2.fromOffset(pipW, 14), BackgroundColor3 = oreColor, ZIndex = 4, Parent = hpRow })
		round(pip, 4)
		UIKit.Stroke(pip, INK, 1.5, 0.1)
		pips[i] = pip
	end

	-- close
	local x = Cartoon.Button({ Parent = holder, Text = "X", Color = Color3.fromRGB(200, 60, 50), Size = UDim2.fromOffset(42, 38), TextSize = 18, Bright = true })
	x.AnchorPoint = Vector2.new(1, 0)
	x.Position = UDim2.new(1, -10, 0, 10)
	x.ZIndex = 6

	-- the meter: a stone arc, the glowing zone and the swinging needle
	local meter = frame({ Name = "Meter", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -62), Size = UDim2.fromOffset(RADIUS * 2 + 40, RADIUS + 30), BackgroundTransparency = 1, ZIndex = 4, Parent = holder })
	local segments = {}
	for i = 1, SEGMENTS do
		local deg = angleOf((i - 0.5) / SEGMENTS)
		local seg = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = arcPos(deg, RADIUS) + UDim2.fromOffset(0, -6), Size = UDim2.fromOffset(12, 20), Rotation = deg, BackgroundColor3 = Color3.fromRGB(48, 42, 46), ZIndex = 5, Parent = meter })
		round(seg, 4)
		UIKit.Stroke(seg, INK, 1.5, 0.15)
		segments[i] = seg
	end
	-- the needle swings round a hub at the bottom centre (inside a square holder so it pivots there)
	local pivot = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(RADIUS * 2 + 30, RADIUS * 2 + 30), BackgroundTransparency = 1, ZIndex = 6, Parent = meter })
	local needle = frame({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, RADIUS + 16), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 7, Parent = pivot })
	round(needle, 3)
	UIKit.Stroke(needle, INK, 2, 0)
	local tipGlow = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = GOLD, ZIndex = 8, Parent = needle })
	round(tipGlow)
	UIKit.Stroke(tipGlow, INK, 2, 0)
	local hub = Instance.new("ImageLabel")
	hub.BackgroundTransparency = 1
	hub.Image = require(Shared.Config.Icons).Pre.Medallion
	hub.ImageColor3 = oreColor:Lerp(Color3.new(1, 1, 1), 0.35)
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.new(0.5, 0, 1, -6)
	hub.Size = UDim2.fromOffset(58, 58)
	hub.ZIndex = 9
	hub.Parent = meter
	local pickIcon = Instance.new("ImageLabel")
	pickIcon.BackgroundTransparency = 1
	pickIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	pickIcon.Position = UDim2.fromScale(0.5, 0.5)
	pickIcon.Size = UDim2.fromScale(0.8, 0.8)
	pickIcon.ZIndex = 10
	require(Shared.Config.Icons).ItemImage(pickIcon, res.Pick)
	pickIcon.Parent = hub

	-- strike button + hint
	local strikeBtn = Cartoon.Button({ Parent = holder, Text = "STRIKE!", Icon = nil, Color = Color3.fromRGB(230, 120, 40), Size = UDim2.fromOffset(if mobile then 210 else 170, if mobile then 54 else 44), TextSize = if mobile then 24 else 20, Bright = true })
	strikeBtn.AnchorPoint = Vector2.new(0.5, 1)
	strikeBtn.Position = UDim2.new(0.5, 0, 1, -12)
	strikeBtn.ZIndex = 6
	local hint = Cartoon.Text(holder, if mobile then "TAP when the needle is in the glow!" else "CLICK or SPACE when the needle is in the glow!", 12, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(230, 220, 200), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 80), Size = UDim2.new(1, -20, 0, 14), ZIndex = 6 })
	hint.TextStrokeTransparency = 0.3
	hint.Visible = false

	-- crystal weapon odds
	local odds = {}
	for _, w in res.Weapons or {} do
		local n = math.max(1, math.floor(1 / math.max(w.Chance, 1e-6) + 0.5))
		table.insert(odds, `{w.Name} 1 in {n}{if w.Owned then " (owned)" else ""}`)
	end
	if #odds > 0 then
		local oddsBox = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 6), Size = UDim2.new(1, -24, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(30, 24, 32), BackgroundTransparency = 0.15, ZIndex = 3, Parent = holder })
		round(oddsBox, 10)
		UIKit.Stroke(oddsBox, RARITY.Epic, 1.5, 0.4)
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 5)
		pad.PaddingBottom = UDim.new(0, 5)
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 10)
		pad.Parent = oddsBox
		local t = Cartoon.Text(oddsBox, "CRYSTAL WEAPON CHANCE:  " .. table.concat(odds, "  ·  "), 12, { TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(225, 190, 255), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 4 })
		t.TextStrokeTransparency = 0.3
	end

	-- full-screen edge flash
	local flash = frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = gui })
	local fg = Instance.new("UIGradient")
	fg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 0) })
	fg.Parent = flash

	TweenService:Create(panel, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = home }):Play()

	local s = {
		Token = res.Token, Ore = res.Ore, Pick = res.Pick, Hp = res.Hp, Max = res.Max,
		Zone = res.Zone, Speed = res.Speed, OreColor = oreColor, Pos = res.Pos,
		Panel = panel, Meter = meter, Segments = segments, NeedlePivot = pivot, Flash = flash, Kick = kick,
		Needle = 0, Phase = math.random() * 2, Freeze = 0, LastStrike = 0, Combo = 0, Closed = false, Busy = false,
		Hint = hint, Started = os.clock(), SetStreak = setStreak,
	}
	s.SetHp = function(hp: number, _max: number)
		for i, pip in pips do
			local on = i <= hp
			if pip:GetAttribute("On") ~= on then
				pip:SetAttribute("On", on)
				if not on then
					pip.BackgroundColor3 = Color3.fromRGB(40, 34, 38)
					local sz = Instance.new("UIScale")
					sz.Scale = 1.5
					sz.Parent = pip
					TweenService:Create(sz, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				end
			end
		end
	end
	for _, pip in pips do
		pip:SetAttribute("On", true)
	end
	s.SetHp(res.Hp, res.Max)
	newZone(s)
	strikeBtn.Activated:Connect(function()
		strike(s)
	end)
	x.Activated:Connect(function()
		task.spawn(function()
			pcall(function()
				Net.Get("Mining"):InvokeServer("Stop")
			end)
		end)
		closeUI(s)
	end)
	task.delay(1.2, function()
		if not s.Closed and os.clock() - s.LastStrike > 1 then
			hint.Visible = true
		end
	end)
	return s
end

local oreIndex: { [string]: { Model } }? = nil
local function oresIn(caveId: string): { Model }
	if not oreIndex then
		local idx = {}
		oreIndex = idx
		local function add(m: Instance)
			local id = m:GetAttribute("Cave")
			if m:IsA("Model") and type(id) == "string" then
				idx[id] = idx[id] or {}
				if not table.find(idx[id], m) then
					table.insert(idx[id], m)
				end
			end
		end
		for _, m in CollectionService:GetTagged("OreNode") do
			add(m)
		end
		CollectionService:GetInstanceAddedSignal("OreNode"):Connect(function(m)
			task.defer(add, m)
		end)
		-- v156 cave RNG: veins get swapped for freshly rolled ones, so drop the old ones
		CollectionService:GetInstanceRemovedSignal("OreNode"):Connect(function(m)
			for _, list in idx do
				local i = table.find(list, m)
				if i then
					table.remove(list, i)
				end
			end
		end)
	end
	return (oreIndex :: any)[caveId] or {}
end

-- The vein a click would mine: the closest one within 11 studs, favouring the one you face.
local function pickTarget(): Model?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	-- v116 perf: only the veins of the cave you're in (index built once, kept up to date)
	local cave = Mining.CaveAt(root.Position)
	if not cave then
		return nil
	end
	local best, bestScore = nil, math.huge
	local look = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	for _, m in oresIn(cave.Id) do
		if m.PrimaryPart and not m:GetAttribute("Depleted") then
			local to = m.PrimaryPart.Position - root.Position
			local d = to.Magnitude
			if d < 11 then
				local facing = if look.Magnitude > 0.1 and d > 0.1 then look.Unit:Dot((to * Vector3.new(1, 0, 1)).Unit) else 1
				local score = d - facing * 4
				if score < bestScore then
					best, bestScore = m, score
				end
			end
		end
	end
	return best
end

local function start(model: Model)
	if session and not session.Closed then
		return
	end
	local ok, res = pcall(function()
		return Net.Get("Mining"):InvokeServer("Start", model)
	end)
	if not ok or type(res) ~= "table" then
		NotifyUI.Toast("Connection hiccup. Try again.", "Warning")
		return
	end
	if not res.Ok then
		if res.Message and res.Message ~= "" then
			NotifyUI.Toast(res.Message, "Warning")
		end
		if res.NeedPower then
			sfx("Warning", 1, nil, 0.5)
		end
		if res.NeedTool then
			-- show the utility bar so the pickaxe slot is right there
			sfx("Warning", 1, nil, 0.4)
			pcall(function()
				local HUD = require(UI.HUD)
				if HUD.SetBarPage and State.BarPage ~= "Utility" then
					task.spawn(HUD.SetBarPage, "Utility")
				end
			end)
		end
		return
	end
	local s = buildPanel(res)
	session = s
	-- v114: every other screen fades away; only the minigame stays
	require(UI.Focus).Enter("Mining", { PH_Mining = true })
	State.SetMouseFree("Mining", true)
	-- face the vein and stay facing it
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and root and typeof(res.Pos) == "Vector3" then
		hum.AutoRotate = false
		local target = Vector3.new(res.Pos.X, root.Position.Y, res.Pos.Z)
		if (target - root.Position).Magnitude > 0.5 then
			root.CFrame = CFrame.lookAt(root.Position, target)
			-- a 3/4 view from behind the shoulder, so you can watch the swing and the vein
			local look = (target - root.Position).Unit
			local right = look:Cross(Vector3.yAxis)
			pcall(function()
				require(Controllers.CameraController).LookToward(look + right * 0.55, -14)
			end)
		end
	end
	-- the needle
	s.Conn = RunService.RenderStepped:Connect(function(dt)
		if s.Closed then
			return
		end
		if os.clock() >= s.Freeze then
			s.Phase += dt * s.Speed
			local t = s.Phase % 2
			s.Needle = if t < 1 then t else 2 - t
		end
		s.NeedlePivot.Rotation = angleOf(s.Needle)
		if s.Hint.Visible and os.clock() - s.LastStrike < 0.5 then
			s.Hint.Visible = false
		end
	end)
	-- strike keys (Space / A / R2 are sunk so you don't jump) and clicks / taps on the world
	ContextActionService:BindActionAtPriority("PH_MineStrike", function(_, state)
		if state == Enum.UserInputState.Begin then
			strike(s)
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2)
	s.InputConn = UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			strike(s)
		end
	end)
end

local function done(data)
	local s = session
	local ore = Mining.Ores[data.Ore or ""]
	if not ore then
		return
	end
	local mat = Loot.Materials[data.Material or ""]
	local color = ore.Color
	-- big result card
	local card = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(380, 120), BackgroundTransparency = 1, ZIndex = 40, Parent = gui })
	local sc = Instance.new("UIScale")
	sc.Scale = 0.3
	sc.Parent = card
	local mob = Device.IsMobile()
	local base = if mob then 0.75 else 1
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = base }):Play()
	-- v141: a glossy card in the ore's colour, sun rays behind the medal and a shine
	local slab = Cartoon.Card(card, color:Lerp(Color3.fromRGB(40, 34, 40), 0.45), { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.45, ZIndex = 40 })
	Cartoon.Burst(card, color:Lerp(Color3.new(1, 1, 1), 0.5), 160, { Position = UDim2.fromOffset(32, 60), ImageTransparency = 0.45, ZIndex = 41 })
	Cartoon.Shine(slab, 2.4, 24)
	local medal = Cartoon.ItemMedal(card, 92, color, data.Material or "")
	medal.Position = UDim2.fromOffset(-14, 14)
	medal.ZIndex = 42
	Cartoon.Text(card, `+{data.Amount} {string.upper(mat and mat.Name or data.Material)}`, 30, { TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.35), Position = UDim2.fromOffset(92, 18), Size = UDim2.new(1, -100, 0, 34), ZIndex = 42 })
	local sub = if data.Flawless then "FLAWLESS VEIN!" elseif (data.Combo or 0) >= Mining.ComboBonus then `{data.Combo}x PERFECT COMBO!` else "Vein cracked open!"
	Cartoon.Text(card, sub, 16, { TextColor3 = GOLD, Position = UDim2.fromOffset(92, 56), Size = UDim2.new(1, -100, 0, 20), ZIndex = 42 })
	if data.Bonus and #data.Bonus > 0 then
		Cartoon.Text(card, table.concat(data.Bonus, "   "), 13, { TextColor3 = Color3.fromRGB(150, 255, 170), Position = UDim2.fromOffset(92, 80), Size = UDim2.new(1, -100, 0, 16), ZIndex = 42 })
	end
	if data.PouchCap then
		local full = data.Pouch >= data.PouchCap
		Cartoon.Text(card, if full then `POUCH FULL ({data.Pouch}/{data.PouchCap}): go back to a Pickaxe Stand!` else `In your pouch: {data.Pouch}/{data.PouchCap}`, 12, { TextColor3 = if full then Color3.fromRGB(255, 130, 110) else Color3.fromRGB(220, 210, 200), Position = UDim2.fromOffset(92, 98), Size = UDim2.new(1, -100, 0, 14), ZIndex = 42 })
	end
	sfx("LevelUp", 1.2, nil, 0.45)
	task.delay(2.2, function()
		TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		Debris:AddItem(card, 0.3)
	end)
	if s then
		closeUI(s, 0.35)
	end
end

function MiningUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Mining"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 24
	gui.Parent = player:WaitForChild("PlayerGui")
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "MinePrompt" then
			local model = prompt:FindFirstAncestorWhichIsA("Model")
			if model and CollectionService:HasTag(model, "OreNode") then
				start(model)
			end
		end
	end)
	Net.Get("MiningEvent").OnClientEvent:Connect(function(kind, data)
		data = if type(data) == "table" then data else {}
		if kind == "Done" then
			done(data)
		elseif kind == "Deposited" then
			NotifyUI.Toast(if (data.Sold or 0) > 0 then `Pouch emptied! Auto-sold {data.Sold} ore for {data.Credits} Credits.` else "Pouch emptied into your materials!", "Info")
		elseif kind == "Ended" then
			local s = session
			if s and s.Token == data.Token then
				closeUI(s)
				if data.Reason then
					NotifyUI.Toast(data.Reason, "Info")
				end
			end
		end
	end)
	Net.Get("ItemFx").OnClientEvent:Connect(onItemFx)
	-- v114: holding the Pickaxe, click / tap to mine the vein in front of you
	State.Changed:Connect(function(key, id)
		if key ~= "ToolUse" or id ~= "Pickaxe" or (session and not session.Closed) then
			return
		end
		local best = pickTarget()
		if best then
			start(best)
		end
	end)
	-- v115: while the pickaxe is out, the vein a click would mine glows (outline + "MINE" tag)
	local hl = Instance.new("Highlight")
	hl.Name = "PH_MineTarget"
	hl.FillTransparency = 0.82
	hl.OutlineTransparency = 0.1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Enabled = false
	hl.Parent = workspace.CurrentCamera
	local tag = Instance.new("BillboardGui")
	tag.Name = "PH_MineTag"
	tag.Size = UDim2.fromOffset(230, 46)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0)
	tag.AlwaysOnTop = true
	tag.Enabled = false
	tag.Parent = player:WaitForChild("PlayerGui")
	-- v159: the ore's picture next to its name
	local tagMedal: ImageLabel? = nil
	local tagText = Cartoon.Text(tag, "", 16, { TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(50, 0), Size = UDim2.new(1, -50, 1, 0) })

	-- v159 ORE BUBBLES: every vein near you shows a little picture of its ore, so you can tell them apart
	-- from across the tunnel (hidden while it's broken)
	local shownFor: Model? = nil
	local bubbles: { [Model]: BillboardGui } = {}
	local function bubbleFor(m: Model): BillboardGui?
		local ore = Mining.Ores[m:GetAttribute("OreId") or ""]
		if not ore or not m.PrimaryPart then
			return nil
		end
		local b = bubbles[m]
		if b and b:GetAttribute("Ore") ~= m:GetAttribute("OreId") then
			b:Destroy()
			b = nil
		end
		if not b then
			b = Instance.new("BillboardGui")
			b.Name = "PH_OreBubble"
			b.Size = UDim2.fromOffset(40, 40)
			b.StudsOffsetWorldSpace = Vector3.new(0, 7.5, 0)
			b.MaxDistance = 70
			b.LightInfluence = 0
			b:SetAttribute("Ore", m:GetAttribute("OreId"))
			local medal = Cartoon.ItemMedal(b, 40, ore.Glow, ore.Drop[1])
			medal.Position = UDim2.fromOffset(0, 0)
			b.Adornee = m.PrimaryPart
			b.Parent = player:WaitForChild("PlayerGui")
			bubbles[m] = b
		end
		return b
	end
	local bubbleAcc = 0
	RunService.Heartbeat:Connect(function(dt)
		bubbleAcc += dt
		if bubbleAcc < 0.5 then
			return
		end
		bubbleAcc = 0
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local near: { [Model]: boolean } = {}
		if root then
			for _, m in CollectionService:GetTagged("OreNode") do
				if m:IsA("Model") and m.PrimaryPart and m.Parent and not m:GetAttribute("Depleted") then
					if (m.PrimaryPart.Position - root.Position).Magnitude < 60 then
						local b = bubbleFor(m)
						if b then
							near[m] = true
							b.Enabled = m ~= shownFor -- (the big MINE tag takes over on the one you aim at)
						end
					end
				end
			end
		end
		for m, b in bubbles do
			if not near[m] then
				b:Destroy()
				bubbles[m] = nil
			end
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local c = player.Character
		local holding = c and c:GetAttribute("Equipped") == "Pickaxe" and not (session and not session.Closed)
		local target = if holding then pickTarget() else nil
		if target ~= shownFor then
			shownFor = target
			if target then
				local ore = Mining.Ores[target:GetAttribute("OreId") or ""]
				local glow = ore and ore.Glow or Color3.new(1, 1, 1)
				hl.Adornee = target
				hl.OutlineColor = glow
				hl.FillColor = glow
				tag.Adornee = target.PrimaryPart
				tagText.Text = (if Device.IsMobile() then "TAP: MINE " else "CLICK: MINE ") .. string.upper(ore and ore.Name or "ORE")
				if tagMedal then
					tagMedal:Destroy()
					tagMedal = nil
				end
				if ore then
					local medal = Cartoon.ItemMedal(tag, 44, glow, ore.Drop[1])
					medal.Position = UDim2.fromOffset(0, 1)
					tagMedal = medal
				end
				tagText.TextColor3 = glow:Lerp(Color3.new(1, 1, 1), 0.45)
			end
			hl.Enabled = target ~= nil
			tag.Enabled = target ~= nil
		end
	end)
	player.CharacterAdded:Connect(function()
		if session then
			closeUI(session)
		end
	end)
end

return MiningUI
