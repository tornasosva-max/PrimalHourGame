-- FreeDinoUI (v168): everybody gets to BE A T-REX once, for free. Owner: "it's just in the base and you have to
-- find it yourself ... make a dino free that you can play once, so players feel how cool it is".
--   * new players: one big card right after the loading screen, before the tutorial (TutorialUI calls BeforeTutorial)
--   * returning players without a dino: the same card once per visit, when nothing else is on screen
--   * until you use it: a wobbling T-REX! FREE! button on the left of the screen
--   * after it: your score, and in three pictures how to get your own dino
-- Server: DinoModeService "FreeTurn" (sets the DinoFree / DinoFreeUntil attributes, sends "DinoFreeOver").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local DinoBuilder = require(Shared.Modules.DinoBuilder)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local Cartoon = require(UI.Cartoon)
local ShopKit = require(UI.ShopKit)
local State = require(Controllers.State)
local ClientData = require(Controllers.ClientData)
local Device = require(Controllers.Device)
local Sfx = require(Controllers.SfxController)

local player = Players.LocalPlayer
local FreeDinoUI = {}

local rgb = Color3.fromRGB
local GOLD = rgb(255, 226, 90)
local CENTER = Enum.TextXAlignment.Center
local gui: ScreenGui
local overAt = 0 -- when the end card was closed
local asked = false

local function tween(o: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function loop(o: Instance, t: number, props: { [string]: any }, linear: boolean?)
	TweenService:Create(o, TweenInfo.new(t, if linear then Enum.EasingStyle.Linear else Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, not linear), props):Play()
end

-- Can this player still have the free turn? (not once you own a dino)
function FreeDinoUI.Available(): boolean
	local species = ClientData.Get("DinoSpecies")
	return ClientData.Get("Currencies") ~= nil and not ClientData.Get("DinoFreeUsed") and next(species or {}) == nil and not State.DinoMode and not player:GetAttribute("DinoFree")
end

-- The card both screens share: dimmed world, turning rays, a big title.
local function window(w: number, height: number, color: Color3, title: string): (Frame, () -> ())
	local dim = Instance.new("Frame")
	dim.Name = "Card"
	dim.BackgroundColor3 = rgb(12, 12, 40)
	dim.BackgroundTransparency = 1
	dim.Size = UDim2.fromScale(1, 1)
	dim.Active = true
	dim.Parent = gui
	tween(dim, 0.25, { BackgroundTransparency = 0.45 })
	local rays = Cartoon.Burst(dim, rgb(255, 190, 60), 1200, { ImageTransparency = 0.55 })
	loop(rays, 36, { Rotation = 360 }, true)
	local panel = Instance.new("Frame")
	panel.BackgroundTransparency = 1
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(w, height)
	panel.Parent = dim
	Cartoon.FitToScreen(panel, w, height, 20)
	Cartoon.Card(panel, color, { Name = "Slab", Size = UDim2.fromScale(1, 1), SliceScale = 0.6, ZIndex = 1 })
	local t = Cartoon.TitleText(panel, title, 58, { TextXAlignment = CENTER, TextColor3 = GOLD, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.new(1, -50, 0, 66), TextScaled = true, Rotation = -2, ZIndex = 6 })
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 58
	cap.Parent = t
	loop(t, 1.5, { Rotation = 2 })
	Cartoon.PopIn(panel, 0.3)
	State.SetMouseFree("FreeDino", true)
	Sfx.Fx("LevelUp", nil, 0.6, 1.1)
	return panel, function()
		State.SetMouseFree("FreeDino", false)
		dim:Destroy()
	end
end

local function trex(parent: Instance, zoom: number)
	local ok, m = pcall(DinoBuilder.Build, "TyrannusRex", 12)
	if ok then
		ShopKit.Preview(parent, m, zoom).ZIndex = 4
	end
end

-- v169 (owner: "really boring and very anticlimactic"): you see yourself first. The camera sweeps up at you from
-- the ground while you ROAR and the trailer music slams in (AudioController starts it with the white flash), then
-- it swings behind you.
local function entrance()
	local Camera = require(Controllers.CameraController)
	local Shake = require(Controllers.CameraShake)
	Camera.LookToward(Vector3.new(0, 0, -1), 0) -- (out of the gate, at the herd)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local form = c and c:FindFirstChild("DinoForm") :: Model?
	if root and form then
		local hip = form:GetAttribute("HipHeight") or 20
		local face = CFrame.lookAt(root.Position, root.Position + Vector3.new(0, 0, -1))
		root.CFrame = face
		Camera.PlayShot(function(t)
			local at = root.Position
			local side = 46 - 66 * t
			local from = at + face:VectorToWorldSpace(Vector3.new(side, 7 - hip + t * 9, -98 + t * 14))
			return CFrame.lookAt(from, at + face:VectorToWorldSpace(Vector3.new(0, 5, -14))), 60 - 8 * t
		end, 3.8)
	end
	task.wait(0.45)
	local own = require(Controllers.DinoClient).Own
	local now = workspace:GetServerTimeNow()
	own.RoarAt, own.AbilityKind, own.AbilityAt, own.AbilityDuration = now, "Roar", now, 1.8
	Sfx.Fx("Roar", nil, 1.2, 0.8)
	Shake.AddTrauma(0.9)
	if form then
		require(Controllers.DinoFx).Play("Roar", form, { Own = true, Radius = 40 })
	end
	task.wait(0.5)
	Shake.AddTrauma(0.6)
	task.wait(0.9)
	require(UI.DinoHud).Splash("YOU ARE A T-REX!", "BITE THEM ALL!") -- (after the big ROAR word is gone)
	task.wait(1.2)
	Camera.FovPunch(18) -- (and go!)
end

-- the giant rival of the last minute
local function rivalComes(pos: Vector3, name: string)
	local Camera = require(Controllers.CameraController)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		Camera.LookToward((pos - root.Position) * Vector3.new(1, 0, 1), 4)
	end
	Sfx.Fx("Roar", nil, 1.3, 0.62)
	require(Controllers.CameraShake).AddTrauma(0.9)
	require(UI.DinoHud).Splash(name .. "!", "BEAT IT!")
	require(Controllers.DinoFx).Lines(1.2, rgb(255, 60, 50), 1)
end

-- Become it: a white flash, and there you stand
local function start(): boolean
	local flash = Instance.new("Frame")
	flash.BackgroundColor3 = rgb(255, 246, 214)
	flash.BackgroundTransparency = 1
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 50
	flash.Parent = gui
	tween(flash, 0.25, { BackgroundTransparency = 0 })
	Sfx.Fx("DinoBuff", nil, 1, 0.8)
	task.wait(0.3)
	local res = ShopKit.Invoke("DinoMode", "FreeTurn")
	local ok = type(res) == "table" and res.Ok == true
	if ok then
		-- a clean screen: only you, your powers and the timer (back as it was when the turn is over)
		task.spawn(function()
			local HideUI = require(UI.HideUI)
			local was = State.HideUI == true
			while not player:GetAttribute("DinoFree") do
				task.wait(0.1)
			end
			HideUI.Set(true)
			while player:GetAttribute("DinoFreeUntil") do
				task.wait(0.2)
			end
			HideUI.Set(was)
		end)
		task.wait(0.35)
		task.spawn(entrance)
	end
	tween(flash, 0.5, { BackgroundTransparency = 1 })
	task.delay(0.6, flash.Destroy, flash)
	return ok
end

-- WANT TO BE A T-REX? Waits for the answer; true = you're the T-Rex now.
function FreeDinoUI.Offer(): boolean
	if gui:FindFirstChild("Card") or not FreeDinoUI.Available() then
		return false
	end
	asked = true
	require(Controllers.DinoFx).Preload()
	local Music = require(Controllers.AudioController)
	Music.PrepareMusic("FreeDino")
	Music.PrepareMusic("FreeRival")
	local panel, close = window(640, 500, rgb(226, 74, 40), "BE A T-REX!")
	local pic = Instance.new("Frame")
	pic.BackgroundTransparency = 1
	pic.AnchorPoint = Vector2.new(0.5, 0)
	pic.Position = UDim2.new(0.5, 0, 0, 84)
	pic.Size = UDim2.fromOffset(470, 280)
	pic.ZIndex = 4
	pic.Parent = panel
	local rays = Cartoon.Burst(panel, rgb(255, 206, 80), 420, { Position = UDim2.new(0.5, 0, 0, 222), ImageTransparency = 0.15, ZIndex = 2 })
	loop(rays, 14, { Rotation = -360 }, true)
	trex(pic, 0.7)
	local sticker = Cartoon.Sticker(panel, "FREE!", rgb(255, 58, 78), 132, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -34, 0, 40), ZIndex = 8 })
	loop(sticker, 0.6, { Rotation = 8, Size = UDim2.fromOffset(146, 146) })
	local answer: boolean? = nil
	local yes = Cartoon.GlossButton({ Parent = panel, Name = "Yes", Text = "YES! ROAR!", Color = Cartoon.GREEN, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -54), Size = UDim2.fromOffset(340, 78), TextSize = 42, ZIndex = 6 })
	Cartoon.Shine(yes, 2)
	local no = Instance.new("TextButton")
	no.Name = "No"
	no.BackgroundTransparency = 1
	no.FontFace = Cartoon.Body
	no.Text = "not now"
	no.TextSize = 20
	no.TextColor3 = rgb(255, 232, 214)
	no.AnchorPoint = Vector2.new(0.5, 1)
	no.Position = UDim2.new(0.5, 0, 1, -16)
	no.Size = UDim2.fromOffset(160, 32)
	no.ZIndex = 6
	no.Parent = panel
	yes.Activated:Connect(function()
		answer = true
	end)
	no.Activated:Connect(function()
		answer = false
	end)
	while answer == nil do
		task.wait(0.05)
	end
	Sfx.Fx("UIClick", nil, 0.6)
	close()
	return answer == true and start()
end

-- THAT WAS AWESOME! + how to get your own
local function ending(d)
	task.wait(1.2)
	local panel, close = window(700, 470, rgb(44, 96, 220), "THAT WAS AWESOME!")
	local score = Cartoon.Ribbon(panel, if (d.Kills or 0) > 0 then `YOU BEAT {d.Kills} DINO{if d.Kills == 1 then "" else "S"}!` else "WANT MORE?", rgb(255, 122, 30), { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.fromOffset(430, 54), ZIndex = 6 })
	score.Rotation = -1
	local steps = { { "Target", "BEAT DINOS", rgb(226, 74, 60) }, { "DNA", "GET DNA", rgb(60, 176, 110) }, { "DinoHead", "BE A DINO!", rgb(150, 84, 240) } }
	for i, s in steps do
		local tile = Cartoon.Card(panel, s[3], { Name = "Step" .. i, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, (i - 2) * 214, 0, 160), Size = UDim2.fromOffset(182, 180), SliceScale = 0.42, ZIndex = 3 })
		local icon = Cartoon.Icon(tile, s[1], 110, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), ZIndex = 5 })
		loop(icon, 0.9 + i * 0.15, { Rotation = if i % 2 == 0 then 8 else -8 })
		Cartoon.TitleText(tile, s[2], 25, { TextXAlignment = CENTER, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -8, 0, 30), ZIndex = 5 })
		if i < 3 then
			Cartoon.TitleText(panel, ">", 46, { TextXAlignment = CENTER, TextColor3 = GOLD, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (i - 1.5) * 214, 0, 248), Size = UDim2.fromOffset(40, 50), ZIndex = 7 })
		end
	end
	local done = false
	local ok = Cartoon.GlossButton({ Parent = panel, Name = "Ok", Text = "I WANT ONE!", Color = Cartoon.GREEN, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.fromOffset(320, 76), TextSize = 38, ZIndex = 6 })
	Cartoon.Shine(ok, 2)
	ok.Activated:Connect(function()
		done = true
	end)
	while not done do
		task.wait(0.05)
	end
	close()
	overAt = os.clock()
end

-- New players: be the T-Rex first, then learn the ropes. Returns when the turn (if taken) is over.
function FreeDinoUI.BeforeTutorial()
	local t = 0
	while ClientData.Get("Currencies") == nil and t < 10 do
		t += task.wait(0.2)
	end
	local began = os.clock()
	if FreeDinoUI.Offer() then
		while overAt < began do
			task.wait(0.2)
		end
		task.wait(0.3)
	end
end

local function button()
	local b = Cartoon.Card(gui, rgb(226, 74, 40), { Name = "Launch", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(132, 74), SliceScale = 0.36, ZIndex = 1, Visible = false }, true) :: any
	local s = Instance.new("UIScale")
	s.Parent = b
	Cartoon.Icon(b, "DinoHead", 62, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 38, 0.5, -4), ZIndex = 3 })
	Cartoon.TitleText(b, "BE A", 17, { TextXAlignment = CENTER, Position = UDim2.new(0, 66, 0, 12), Size = UDim2.new(1, -72, 0, 20), ZIndex = 3 })
	Cartoon.TitleText(b, "T-REX", 21, { TextXAlignment = CENTER, TextColor3 = GOLD, Position = UDim2.new(0, 64, 0, 32), Size = UDim2.new(1, -68, 0, 24), ZIndex = 3 })
	local st = Cartoon.Sticker(b, "FREE!", rgb(56, 190, 74), 50, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, 6, 0, -8), ZIndex = 5 })
	loop(st, 0.6, { Rotation = 12 })
	Cartoon.Shine(b, 3)
	b.Activated:Connect(function()
		FreeDinoUI.Offer()
	end)
	while true do
		task.wait(0.4)
		local hud = player.PlayerGui:FindFirstChild("PH_HUD")
		local root = hud and hud:FindFirstChild("Root")
		local phone = Device.IsMobile()
		b.Visible = FreeDinoUI.Available() and root ~= nil and root.Visible and not State.HideUI and State.Vehicle == nil and not gui:FindFirstChild("Card") and player:GetAttribute("PH_Loaded") == true and not State.Downed
		s.Scale = if phone then 0.62 else Device.HudScale()
		b.Position = UDim2.fromOffset(88 * s.Scale, 150)
		local vitals = root and root:FindFirstChild("Vitals")
		if phone and vitals and vitals:IsA("GuiObject") then
			-- phones: in the clear space right beside the health card
			local at = vitals.AbsolutePosition + Vector2.new(vitals.AbsoluteSize.X + 12 + 66 * s.Scale, vitals.AbsoluteSize.Y * 0.68) - gui.AbsolutePosition
			b.Position = UDim2.fromOffset(math.floor(at.X), math.floor(at.Y))
		end
	end
end

function FreeDinoUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_FreeDino"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 58
	gui.Parent = player:WaitForChild("PlayerGui")

	Net.Get("ItemFx").OnClientEvent:Connect(function(kind, pos, data)
		if kind == "DinoRival" and typeof(pos) == "Vector3" and type(data) == "table" then
			rivalComes(pos, data.Name or "A RIVAL")
		elseif kind == "DinoRivalBeaten" then
			local Camera = require(Controllers.CameraController)
			Camera.FovPunch(20)
			require(Controllers.CameraShake).AddTrauma(0.8)
			Sfx.Fx("LevelUpFanfare", nil, 1)
			require(UI.DinoHud).Splash("KING OF THE DINOS!", "YOU WON!")
		elseif kind == "DinoFreeOver" and type(data) == "table" then
			local ok, err = pcall(ending, data)
			if not ok then
				warn("[FreeDinoUI]", err)
				State.SetMouseFree("FreeDino", false)
				overAt = os.clock()
			end
		end
	end)
	task.spawn(button)

	-- returning players (a new one gets the card from the tutorial)
	while not player:GetAttribute("PH_Loaded") or player:GetAttribute("TutorialStep") == nil or ClientData.Get("Currencies") == nil do
		task.wait(0.5)
	end
	if player:GetAttribute("TutorialStep") == 1 then
		return
	end
	require(UI.Popups).WaitTurn("FreeDino", 4)
	if not asked then
		FreeDinoUI.Offer()
	end
end

return FreeDinoUI
