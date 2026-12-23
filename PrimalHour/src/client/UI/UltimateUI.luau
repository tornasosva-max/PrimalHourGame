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
local Cartoon = require(UI.Cartoon)
local Sfx = require(Controllers.SfxController)
local State = require(Controllers.State)
local Vfx = require(Controllers.Vfx)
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
	AshCloud = Color3.fromRGB(98, 120, 217),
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

-- Ultimate cast: a swirl of light at the feet, a ring racing out over the ground, a flash and
-- stars rising around the caster.
local function burst(position: Vector3, color: Color3, radius: number)
	local gp, gn = Vfx.Ground(position, 8)
	local feet = gp or position - Vector3.new(0, 2.6, 0)
	Vfx.Shockwave(feet + Vector3.new(0, 0.3, 0), gn, radius, color, 0.6)
	Vfx.Emit("GroundSwirl", Vfx.Axis(feet + Vector3.new(0, 0.25, 0), gn or Vector3.yAxis), 1, { Color = color, Scale = radius / 9 })
	Vfx.Emit("RisingGlints", feet + Vector3.new(0, 0.5, 0), 18, { Color = color:Lerp(Color3.new(1, 1, 1), 0.3), Scale = 1.1, Spread = 40 })
	Vfx.Burst(feet + Vector3.new(0, 2.6, 0), { Color = color, Radius = 7, Ring = true })
end

-- Level up / pet milestone: a column of light with rings and rising stars on the player.
local function pillar(position: Vector3, color: Color3, scale: number)
	local gp = Vfx.Ground(position, 8)
	Vfx.LevelUp(gp or position - Vector3.new(0, 2.6, 0), { Color = color, Scale = scale })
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

-- v150 phones: the big titles were drawn full size (a 900 px slam on a 400 px tall screen) and the
-- streak pop sat on top of the Journey card. On phones every title is about half size and they share
-- ONE spot in the middle of the screen (below the Journey card, above the quick bar): a new one
-- replaces the old one instead of piling up.
local MOBILE = require(Controllers.Device).IsMobile()
local MID = 0.52 -- phones: the one shared spot (scale Y)
local function popFit(): number
	if not MOBILE then
		return 1
	end
	return math.clamp(workspace.CurrentCamera.ViewportSize.Y / 760, 0.42, 0.62)
end
local streakPop: Frame? = nil

-- v141 cartoon text: the title font (Luckiest Guy), a thick ink outline and a white -> colour shine.
local function bigWords(parent: Instance, text: string, size: number, color: Color3, props: { [string]: any }): (TextLabel, UIStroke)
	local l = Cartoon.TitleText(parent, text, size, props)
	l.TextStrokeTransparency = 1 -- (the UIStroke below draws a thicker outline)
	l.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = l
	local s = Instance.new("UIStroke")
	s.Color = UIKit.INK
	s.Thickness = math.max(3, size / 14)
	s.Parent = l
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), color:Lerp(Color3.new(1, 1, 1), 0.3))
	g.Rotation = 90
	g.Parent = l
	return l, s
end

-- fade a pop-up's words, pictures and outlines, then remove it
local function fadeAway(holder: Frame, t: number, rise: UDim2)
	TweenService:Create(holder, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = rise }):Play()
	for _, d in holder:GetDescendants() do
		if d:IsA("TextLabel") then
			TweenService:Create(d, TweenInfo.new(t), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		elseif d:IsA("ImageLabel") then
			TweenService:Create(d, TweenInfo.new(t), { ImageTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, TweenInfo.new(t), { Transparency = 1 }):Play()
		elseif d:IsA("Frame") then
			TweenService:Create(d, TweenInfo.new(t), { BackgroundTransparency = 1 }):Play()
		end
	end
	Debris:AddItem(holder, t + 0.05)
end

-- Big slam-in title (v141 cartoon): a ribbon with the caption, huge ink-outlined words over sun rays
-- in the moment's colour, and a line underneath. One slam tween, one outline throb, one fade.
local function slamTitle(caption: string, title: string, sub: string?, color: Color3, hold: number)
	if current then
		current:Destroy()
	end
	if MOBILE and streakPop then
		streakPop:Destroy()
		streakPop = nil
	end
	local fit = popFit()
	local y = if MOBILE then MID else 0.42
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, y)
	holder.Size = UDim2.fromOffset(900, 200)
	holder.ZIndex = 5
	holder.Parent = gui
	current = holder
	local scale = Instance.new("UIScale")
	scale.Scale = 2.4 * fit
	scale.Parent = holder

	Cartoon.Burst(holder, color, 520, { Position = UDim2.fromScale(0.5, 0.52), ImageTransparency = 0.5, ZIndex = 5 })
	local ribbon = Cartoon.Ribbon(holder, caption, color:Lerp(Color3.new(0, 0, 0), 0.12), {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.52, -36),
		Size = UDim2.fromOffset(360, 50),
		Rotation = -3,
		ZIndex = 7,
	})
	ribbon.Name = "Caption"
	local big, s = bigWords(holder, title, 66, color, {
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.56),
		Size = UDim2.fromOffset(860, 74),
		Rotation = -3,
		ZIndex = 8,
	})
	big.Name = "Words"
	if sub then
		local subLabel = Cartoon.Text(holder, sub, 19, {
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.56, 40),
			Size = UDim2.fromOffset(760, 24),
			Rotation = -3,
			ZIndex = 7,
		})
		subLabel.TextColor3 = Color3.fromRGB(255, 240, 200)
	end

	-- slam in, then one throb of the outline (no per-frame loop)
	TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
	TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 1, true, 0.3), { Thickness = s.Thickness + 2 }):Play()
	task.delay(hold, function()
		if not holder.Parent then
			return
		end
		fadeAway(holder, 0.35, UDim2.fromScale(0.5, y - 0.06))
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
	if mine and player:GetAttribute("DinoFree") then
		return -- (v168: no rank-up titles over the free T-Rex turn)
	end
	if mine then
		-- v138: class levels are CLASS RANKS now (the big LEVEL UP belongs to the Explorer Level, LevelUI);
		-- if an Explorer card is up, this waits for it
		local level = tonumber(data.Level) or 0
		local className = string.upper(tostring(data.Class or "Ranger"))
		local function show()
			playLayers({ fxLayer("LevelUp") }, nil)
			slamTitle("CLASS RANK UP!", `{className} RANK {level}`, "+1 SKILL POINT! SPEND IT ON THE SKILL TREE", Color3.fromRGB(120, 200, 255), 2.2)
			flash(Color3.fromRGB(120, 200, 255), 0.22)
			fovPunch(5)
		end
		local ok = pcall(function()
			require(UI.LevelUI).After(show)
		end)
		if not ok then
			show()
		end
	else
		playLayers({ fxLayer("LevelUp") }, position)
	end
	local character = typeof(data.Player) == "Instance" and (data.Player :: Player).Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	pillar(if root then root.Position else position, GOLD, 1)
end

-- Kill streaks (ItemFx "KillStreak", only sent to the killer) -----------------------------------------
local STREAKS = {
	{ "DOUBLE KILL!", Color3.fromRGB(255, 220, 80) },
	{ "TRIPLE KILL!", Color3.fromRGB(255, 160, 40) },
	{ "MEGA KILL!", Color3.fromRGB(255, 90, 60) },
	{ "ULTRA KILL!", Color3.fromRGB(230, 80, 255) },
	{ "UNSTOPPABLE!", Color3.fromRGB(90, 220, 255) },
}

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
	-- phones: a big title (rank up, ultimate) already in the middle wins; the sound still plays
	if MOBILE and current and current.Parent then
		return
	end
	local fit = popFit()
	local y = if MOBILE then MID else 0.27
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, y)
	holder.Size = UDim2.fromOffset(560, 96)
	holder.ZIndex = 9
	holder.Parent = gui
	streakPop = holder
	local scale = Instance.new("UIScale")
	scale.Scale = 2.2 * fit
	scale.Parent = holder

	local tilt = math.random(-4, 4)
	Cartoon.Burst(holder, color, 300, { Position = UDim2.fromScale(0.5, 0.42), ImageTransparency = 0.55, ZIndex = 9 })
	local word = bigWords(holder, text, 54, color, {
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(560, 60),
		Rotation = tilt,
		ZIndex = 10,
	})
	word.Name = "Words"
	-- the "3 DINOS IN A ROW" line on a little pill
	local pill = Cartoon.Card(holder, color:Lerp(Color3.new(0, 0, 0), 0.25), {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.42, 30),
		Size = UDim2.fromOffset(330, 30),
		SliceScale = 0.24,
		Rotation = tilt,
		ZIndex = 10,
	})
	Cartoon.Text(pill, if player:GetAttribute("DinoSpecies") then `{count} DINOS IN A ROW!` else `{count} DINOS IN A ROW!  ULT BOOST!`, 15, {
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.fromRGB(255, 235, 150),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 11,
	})

	TweenService:Create(scale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
	fovPunch(4 + math.min(count, 6))
	shake(0.15 + math.min(count, 6) * 0.04)
	if count >= 3 then
		flash(color, 0.18)
	end
	task.delay(1.5, function()
		if streakPop ~= holder then
			return
		end
		fadeAway(holder, 0.3, UDim2.fromScale(0.5, y - 0.05))
	end)
end

-- "ULTIMATE READY" the moment the meter fills: a gold pill with a lightning bolt and the key to press
local lastCharge = 1
local function onCharge()
	local charge = State.UltCharge or 0
	if charge >= 1 and lastCharge < 1 and player:GetAttribute("UltId") then
		playLayers({ fxLayer("UltReady") }, nil)
		local UserInputService = game:GetService("UserInputService")
		local keys = UserInputService.KeyboardEnabled
		local pop = Cartoon.Card(gui, Cartoon.GOLD, {
			Name = "UltReady",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.68),
			Size = UDim2.fromOffset(if keys then 330 else 290, 52),
			SliceScale = 0.3,
			ZIndex = 6,
		})
		Cartoon.Glow(pop, Color3.fromRGB(255, 240, 160), 420, { Size = UDim2.fromOffset(460, 150), ImageTransparency = 0.35, ZIndex = 5 })
		Cartoon.Icon(pop, "Lightning", 44, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, -1), ZIndex = 7 })
		local words = Cartoon.TitleText(pop, "ULTIMATE READY!", 24, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 52, 0.5, 0),
			Size = UDim2.new(1, if keys then -104 else -60, 0, 28),
			TextScaled = true,
			ZIndex = 7,
		})
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 24
		cap.Parent = words
		if keys then
			-- the F key cap
			local key = Instance.new("Frame")
			key.BackgroundColor3 = Color3.fromRGB(255, 246, 225)
			key.AnchorPoint = Vector2.new(1, 0.5)
			key.Position = UDim2.new(1, -10, 0.5, -1)
			key.Size = UDim2.fromOffset(36, 34)
			key.ZIndex = 7
			key.Parent = pop
			UIKit.Corner(key, 8)
			UIKit.Stroke(key, UIKit.INK, 2.5, 0)
			UIKit.Label({ Text = "F", FontFace = Cartoon.Title, TextSize = 22, TextColor3 = UIKit.INK, TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = key })
		end
		local sc = Instance.new("UIScale")
		sc.Scale = 0.3
		sc.Parent = pop
		TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = if MOBILE then 0.7 else 1 }):Play()
		task.delay(1.8, function()
			for _, d in pop:GetDescendants() do
				if d:IsA("TextLabel") then
					TweenService:Create(d, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
				elseif d:IsA("ImageLabel") then
					TweenService:Create(d, TweenInfo.new(0.4), { ImageTransparency = 1 }):Play()
				elseif d:IsA("UIStroke") then
					TweenService:Create(d, TweenInfo.new(0.4), { Transparency = 1 }):Play()
				elseif d:IsA("Frame") then
					TweenService:Create(d, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
				end
			end
			TweenService:Create(pop, TweenInfo.new(0.4), { ImageTransparency = 1, Position = UDim2.fromScale(0.5, 0.64) }):Play()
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
			if kind == "PetHatched" and require(script.Parent.Tablet).Showing("Nursery") then
				return -- v161: the Nursery shows its own egg-cracking pop-up
			elseif kind == "PetHatched" then
				slamTitle("IT HATCHED!", `BABY {name}`, if data.Out then "It's following you. Fight together to help it grow!" else "Bring it along from the Nursery.", green, 3.2)
				Sfx.Fx("RareDrop")
			else
				slamTitle(`{name} GREW UP!`, string.upper(tostring(data.Stage or "")), `Lv {data.Level}  ·  Next: {data.Next}`, GOLD, 3.4)
				Sfx.Fx("LevelUp")
			end
			flash(if kind == "PetHatched" then green else GOLD, 0.35)
			if position.Magnitude > 1 then
				pillar(position, if kind == "PetHatched" then green else GOLD, if kind == "PetHatched" then 0.7 else 1)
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
