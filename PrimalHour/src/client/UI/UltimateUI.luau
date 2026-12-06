-- UltimateUI: the "you did something big" moments.
--  * Ultimate activated (ItemFx "UltUsed"): every nearby player hears that Ultimate's own sound
--    (Config.Audio.Ult[Effect]) layered on a shared spell-cast + wind rush. The caster also gets a
--    big slam-in title with the Ultimate's name, a coloured screen flash and an FOV kick.
--  * Ultimate meter full: a "ready" chime and a small "ULTIMATE READY! PRESS F" pop.
--  * Level up (ItemFx "RangerLevelUp"): fanfare + golden ring burst on the Ranger for everyone;
--    the levelling player gets a big "LEVEL UP!" pop-up with the new level.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Net = require(Shared.Modules.Net)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local UIKit = require(UI.UIKit)
local Sfx = require(Controllers.SfxController)
local State = require(Controllers.State)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local UltimateUI = {}

-- Each Ultimate's colour (title stroke, screen flash, burst)
local COLORS: { [string]: Color3 } = {
	WeakSight = Color3.fromRGB(255, 150, 40),
	SecondWind = Color3.fromRGB(255, 90, 110),
	TeamHaste = Color3.fromRGB(90, 220, 255),
	HealZone = Color3.fromRGB(90, 230, 140),
	MassRevive = Color3.fromRGB(150, 255, 170),
	Stampede = Color3.fromRGB(200, 140, 70),
	SedationBurst = Color3.fromRGB(140, 200, 255),
	SummonPack = Color3.fromRGB(230, 120, 60),
	Lockdown = Color3.fromRGB(110, 220, 255),
	TurretDrop = Color3.fromRGB(255, 210, 80),
	Barrier = Color3.fromRGB(110, 220, 255),
	Wallhack = Color3.fromRGB(255, 70, 70),
	Vanish = Color3.fromRGB(170, 150, 255),
	SnareField = Color3.fromRGB(190, 170, 110),
	Bombard = Color3.fromRGB(255, 100, 30),
	Inferno = Color3.fromRGB(255, 120, 30),
	AshCloud = Color3.fromRGB(150, 130, 120),
	TrophyShot = Color3.fromRGB(255, 220, 90),
	MarkPrey = Color3.fromRGB(255, 60, 60),
	Fortitude = Color3.fromRGB(170, 200, 230),
	Rewind = Color3.fromRGB(170, 120, 255),
	TimeStop = Color3.fromRGB(120, 170, 255),
	TimeHaste = Color3.fromRGB(120, 255, 230),
	AlphaRoar = Color3.fromRGB(255, 80, 50),
	FeralLink = Color3.fromRGB(230, 90, 200),
}
local GOLD = Color3.fromRGB(255, 205, 70)

local gui: ScreenGui

-- Sounds ---------------------------------------------------------------------------------------------

-- Play a list of layers ({ Id, Pitch, Volume, MaxSeconds, Delay }). at = nil -> 2D (only you).
local function playLayers(layers: { any }?, at: Vector3?)
	for _, l in layers or {} do
		task.delay(l.Delay or 0, function()
			if at then
				Sfx.PlayAt(l.Id, at, l.Volume or 0.8, l.Pitch or 1, 260, l.MaxSeconds)
			else
				local id = if string.find(l.Id, "rbxassetid://", 1, true) then l.Id else "rbxassetid://" .. l.Id
				local s = Instance.new("Sound")
				s.SoundId = id
				s.Volume = l.Volume or 0.8
				s.PlaybackSpeed = l.Pitch or 1
				s.Parent = game:GetService("SoundService")
				pcall(function()
					s.SoundGroup = require(Controllers.AudioController).GetSfxGroup()
				end)
				s:Play()
				if l.MaxSeconds then
					task.delay(l.MaxSeconds, function()
						if s.Parent then
							TweenService:Create(s, TweenInfo.new(0.15), { Volume = 0 }):Play()
						end
					end)
				end
				Debris:AddItem(s, math.max(6, (l.MaxSeconds or 0) + 1))
			end
		end)
	end
end

local function fxLayer(name: string): { any }
	local d = Audio.Fx[name]
	return if d then { Id = d.Id, Pitch = d.Pitch, Volume = d.Volume, MaxSeconds = d.MaxSeconds } else nil :: any
end

-- World effects ---------------------------------------------------------------------------------------

-- Expanding ring + rising sparkles at a position.
local function burst(position: Vector3, color: Color3, radius: number)
	local ring = Instance.new("Part")
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.15
	ring.Size = Vector3.new(0.3, 2, 2)
	ring.CFrame = CFrame.new(position - Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace.CurrentCamera
	TweenService:Create(ring, TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.3, radius * 2, radius * 2),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.8)

	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(4, 0.2, 4)
	holder.CFrame = CFrame.new(position - Vector3.new(0, 2.5, 0))
	holder.Parent = workspace.CurrentCamera
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.8, 1.4)
	pe.Speed = NumberRange.new(6, 14)
	pe.SpreadAngle = Vector2.new(35, 35)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Acceleration = Vector3.new(0, -4, 0)
	pe.Rate = 0
	pe.Parent = holder
	pe:Emit(40)
	Debris:AddItem(holder, 2)

	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 1.5
	light.Brightness = 4
	light.Parent = holder
	TweenService:Create(light, TweenInfo.new(0.8), { Brightness = 0 }):Play()
end

-- Screen pop-ups --------------------------------------------------------------------------------------

local function flash(color: Color3, strength: number)
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1 - strength
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = 1
	f.Parent = gui
	local vignette = Instance.new("UIGradient")
	vignette.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.35, 0.7),
		NumberSequenceKeypoint.new(0.65, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	vignette.Parent = f
	TweenService:Create(f, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
	Debris:AddItem(f, 0.8)
end

local current: Frame? = nil

-- Big slam-in title: small caption on top, huge words underneath, coloured outline.
local function slamTitle(caption: string, title: string, sub: string?, color: Color3, hold: number)
	if current then
		current:Destroy()
	end
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.42)
	holder.Size = UDim2.fromOffset(900, 190)
	holder.ZIndex = 5
	holder.Parent = gui
	current = holder
	local scale = Instance.new("UIScale")
	scale.Scale = 2.4
	scale.Parent = holder

	-- slanted colour plate behind the words
	local plate = Instance.new("Frame")
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.Position = UDim2.fromScale(0.5, 0.52)
	plate.Size = UDim2.new(0, 0, 0, 74)
	plate.BackgroundColor3 = Color3.fromRGB(20, 14, 8)
	plate.BackgroundTransparency = 0.25
	plate.BorderSizePixel = 0
	plate.Rotation = -3
	plate.ZIndex = 5
	plate.Parent = holder
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0),
		NumberSequenceKeypoint.new(0.85, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	local plateGrad = Instance.new("UIGradient")
	plateGrad.Transparency = fade
	plateGrad.Parent = plate
	-- coloured stripes along the top and bottom edge (fade out at the ends like the plate)
	local stripes = {}
	for _, y in { 0, 1 } do
		local st = Instance.new("Frame")
		st.AnchorPoint = Vector2.new(0, y)
		st.Position = UDim2.fromScale(0, y)
		st.Size = UDim2.new(1, 0, 0, 5)
		st.BackgroundColor3 = color
		st.BorderSizePixel = 0
		st.ZIndex = 6
		st.Parent = plate
		local sg = Instance.new("UIGradient")
		sg.Transparency = fade
		sg.Parent = st
		table.insert(stripes, st)
	end
	TweenService:Create(plate, TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.new(0, 760, 0, 74) }):Play()

	local cap = UIKit.Label({
		Text = caption,
		FontFace = Theme.Display,
		TextSize = 26,
		TextColor3 = GOLD,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0,
		TextStrokeColor3 = Color3.fromRGB(40, 20, 0),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.52, -40),
		Size = UDim2.fromOffset(700, 28),
		ZIndex = 7,
		Parent = holder,
	})
	cap.Rotation = -3

	local big = UIKit.Label({
		Text = title,
		FontFace = Theme.Display,
		TextSize = 60,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(860, 70),
		ZIndex = 8,
		Parent = holder,
	})
	big.Rotation = -3
	big.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 60
	c.Parent = big
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = 4
	s.Parent = big
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), color:Lerp(Color3.new(1, 1, 1), 0.45))
	g.Rotation = 90
	g.Parent = big

	if sub then
		local subLabel = UIKit.Label({
			Text = sub,
			FontFace = Theme.Display,
			TextSize = 18,
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextStrokeTransparency = 0.1,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.52, 42),
			Size = UDim2.fromOffset(760, 24),
			ZIndex = 7,
			Parent = holder,
		})
		subLabel.Rotation = -3
	end

	-- slam in
	TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	-- shimmer the outline while it holds
	task.spawn(function()
		local t0 = os.clock()
		while holder.Parent and os.clock() - t0 < hold do
			local p = (math.sin((os.clock() - t0) * 10) + 1) / 2
			s.Thickness = 3 + p * 2.5
			for _, st in stripes do
				st.Size = UDim2.new(1, 0, 0, 4 + p * 3)
			end
			task.wait()
		end
	end)
	task.delay(hold, function()
		if not holder.Parent then
			return
		end
		TweenService:Create(holder, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(0.5, 0.34) }):Play()
		for _, d in holder:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, TweenInfo.new(0.35), { Transparency = 1 }):Play()
			elseif d:IsA("Frame") then
				TweenService:Create(d, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
			end
		end
		Debris:AddItem(holder, 0.4)
	end)
end

local function fovPunch(amount: number)
	pcall(function()
		require(Controllers.CameraController).FovPunch(amount)
	end)
end

local function shake(strength: number)
	pcall(function()
		require(Controllers.CameraShake).AddTrauma(strength)
	end)
end

-- Events ----------------------------------------------------------------------------------------------

local function onUltUsed(position: Vector3, data)
	local effect = type(data.Effect) == "string" and data.Effect or ""
	local color = COLORS[effect] or GOLD
	local mine = data.Player == player
	local layers = { fxLayer("UltCast"), fxLayer("UltRush") }
	for _, l in Audio.Ult[effect] or {} do
		table.insert(layers, l)
	end
	if mine then
		playLayers(layers, nil)
		slamTitle("ULTIMATE!", string.upper(tostring(data.Name or "ULTIMATE")) .. "!", nil, color, 1.6)
		flash(color, 0.45)
		fovPunch(14)
		shake(0.5)
	else
		playLayers(layers, position)
	end
	burst(position, color, 16)
end

local function onLevelUp(position: Vector3, data)
	local mine = data.Player == player
	if mine then
		playLayers({ fxLayer("LevelUp"), fxLayer("LevelUpFanfare") }, nil)
		local level = tonumber(data.Level) or 0
		slamTitle("LEVEL UP!", `LEVEL {level}`, `{string.upper(tostring(data.Class or "Ranger"))}: +1 SKILL POINT! SPEND IT IN THE SKILLS APP`, GOLD, 2.6)
		flash(GOLD, 0.35)
		fovPunch(8)
	else
		playLayers({ fxLayer("LevelUp") }, position)
	end
	local character = typeof(data.Player) == "Instance" and (data.Player :: Player).Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	burst(if root then root.Position else position, GOLD, 12)
end

-- Kill streaks (ItemFx "KillStreak", only sent to the killer) -----------------------------------------
local STREAKS = {
	{ "DOUBLE KILL!", Color3.fromRGB(255, 220, 80) },
	{ "TRIPLE KILL!", Color3.fromRGB(255, 160, 40) },
	{ "MEGA KILL!", Color3.fromRGB(255, 90, 60) },
	{ "ULTRA KILL!", Color3.fromRGB(230, 80, 255) },
	{ "UNSTOPPABLE!", Color3.fromRGB(90, 220, 255) },
}
local streakPop: Frame? = nil

local function onKillStreak(data)
	local count = math.max(tonumber(data.Count) or 2, 2)
	local def = STREAKS[math.min(count - 1, #STREAKS)]
	local text, color = def[1], def[2]
	if count > #STREAKS + 1 then
		text = `UNSTOPPABLE! x{count}`
	end

	-- sound climbs a step with every kill in the chain; MEGA and up add a brass sting
	Sfx.Fx("Streak", nil, 1, 1 + math.min(count - 2, 5) * 0.08)
	if count >= 4 then
		Sfx.Fx("StreakBig")
	end

	if streakPop then
		streakPop:Destroy()
	end
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.27)
	holder.Size = UDim2.fromOffset(560, 90)
	holder.ZIndex = 9
	holder.Parent = gui
	streakPop = holder
	local scale = Instance.new("UIScale")
	scale.Scale = 2.2
	scale.Parent = holder

	local word = UIKit.Label({
		Text = text,
		FontFace = Theme.Display,
		TextSize = 50,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(560, 56),
		ZIndex = 10,
		Parent = holder,
	})
	word.Rotation = math.random(-4, 4)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color:Lerp(Color3.new(0, 0, 0), 0.35)
	stroke.Thickness = 4
	stroke.Parent = word
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	grad.Rotation = 90
	grad.Parent = word

	local sub = UIKit.Label({
		Text = `{count} DINOS IN A ROW  ·  ULTIMATE BOOST!`,
		FontFace = Theme.Display,
		TextSize = 17,
		TextColor3 = GOLD,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0,
		TextStrokeColor3 = Color3.fromRGB(40, 20, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.45, 30),
		Size = UDim2.fromOffset(560, 20),
		ZIndex = 10,
		Parent = holder,
	})
	sub.Rotation = word.Rotation

	TweenService:Create(scale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	fovPunch(4 + math.min(count, 6))
	shake(0.15 + math.min(count, 6) * 0.04)
	if count >= 3 then
		flash(color, 0.18)
	end
	task.delay(1.5, function()
		if streakPop ~= holder then
			return
		end
		TweenService:Create(holder, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(0.5, 0.22) }):Play()
		TweenService:Create(word, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		TweenService:Create(sub, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		Debris:AddItem(holder, 0.35)
	end)
end

-- "ULTIMATE READY" the moment the meter fills
local lastCharge = 1
local function onCharge()
	local charge = State.UltCharge or 0
	if charge >= 1 and lastCharge < 1 and player:GetAttribute("UltId") then
		playLayers({ fxLayer("UltReady") }, nil)
		local pop = UIKit.Label({
			Text = "ULTIMATE READY!  PRESS F",
			FontFace = Theme.Display,
			TextSize = 26,
			TextColor3 = GOLD,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextStrokeTransparency = 0,
			TextStrokeColor3 = Color3.fromRGB(50, 25, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.68),
			Size = UDim2.fromOffset(600, 34),
			ZIndex = 6,
			Parent = gui,
		})
		local sc = Instance.new("UIScale")
		sc.Scale = 0.3
		sc.Parent = pop
		TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		task.delay(1.8, function()
			TweenService:Create(pop, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.fromScale(0.5, 0.64) }):Play()
			Debris:AddItem(pop, 0.5)
		end)
	end
	lastCharge = charge
end

function UltimateUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_UltimateFx"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 26 -- above the HUD and the day dial
	gui.Parent = player:WaitForChild("PlayerGui")

	Net.Get("ItemFx").OnClientEvent:Connect(function(kind, position, data)
		if kind ~= "UltUsed" and kind ~= "RangerLevelUp" and kind ~= "KillStreak" and kind ~= "PetHatched" and kind ~= "PetGrew" then
			return
		end
		if typeof(position) ~= "Vector3" or type(data) ~= "table" then
			return
		end
		if kind == "PetHatched" or kind == "PetGrew" then
			-- v99 Dino Nursery moments (shown above the tablet: you usually hatch from the Nursery app)
			local green = Color3.fromRGB(130, 220, 90)
			gui.DisplayOrder = 50
			task.delay(4, function()
				gui.DisplayOrder = 26
			end)
			local name = string.upper(tostring(data.Name or "DINO"))
			if kind == "PetHatched" then
				slamTitle("IT HATCHED!", `BABY {name}`, if data.Out then "It's following you. Fight together to help it grow!" else "Bring it along from the Nursery.", green, 3.2)
				Sfx.Fx("RareDrop")
			else
				slamTitle(`{name} GREW UP!`, string.upper(tostring(data.Stage or "")), `Lv {data.Level}  ·  Next: {data.Next}`, GOLD, 3.4)
				Sfx.Fx("LevelUp")
			end
			flash(if kind == "PetHatched" then green else GOLD, 0.35)
			if position.Magnitude > 1 then
				burst(position, if kind == "PetHatched" then green else GOLD, if kind == "PetHatched" then 10 else 16)
			end
		elseif kind == "KillStreak" then
			onKillStreak(data)
		elseif kind == "UltUsed" then
			onUltUsed(position, data)
		else
			onLevelUp(position, data)
		end
	end)

	lastCharge = State.UltCharge or 0
	State.Changed:Connect(function(key)
		if key == "UltCharge" then
			onCharge()
		end
	end)
end

return UltimateUI
