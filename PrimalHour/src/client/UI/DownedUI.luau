-- DownedUI: the downed overlay (bleed-out timer, give-up, Revive Here) and the death screen with the
-- killer's Journal sketch and a respawn countdown.
-- v141: cartoon look: a red card with a skull medallion and a chunky bleed-out bar, a big glossy
-- REVIVE HERE button (Robux), and a friendly "KNOCKED OUT!" screen instead of the old glitch one
-- (no more per-frame noise: the countdown ticks 4 times a second).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local GameConfig = require(Shared.Config.Game)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local Cartoon = require(UI.Cartoon)

local player = Players.LocalPlayer

local DownedUI = {}

local gui: ScreenGui
local downedFrame: Frame
local downedTimer: TextLabel
local setBleed: (number) -> ()

local RED = Color3.fromRGB(215, 50, 55)
local ROBUX = utf8.char(0xE002)

-- Optional: Phase 5 provides a sketch builder for the Dino Journal.
local function sketchFor(species: string?, parent: Instance)
	local ok, DinoSketch = pcall(function()
		return require(UI:FindFirstChild("DinoSketch"))
	end)
	if ok and DinoSketch and species then
		-- the server sends the display name; find the species id
		local id = species
		for key, def in require(Shared.Config.Dinos).List do
			if def.DisplayName == species then
				id = key
			end
		end
		local vp = DinoSketch.Draw(parent, id)
		if vp and parent:IsA("GuiObject") then
			vp.ZIndex = parent.ZIndex + 1 -- (this ScreenGui sorts ZIndex globally)
		end
	end
end

local function buildDowned()
	downedFrame = Instance.new("Frame")
	downedFrame.Name = "Downed"
	downedFrame.BackgroundColor3 = Color3.fromRGB(110, 0, 10)
	downedFrame.BackgroundTransparency = 0.72
	downedFrame.Size = UDim2.fromScale(1, 1)
	downedFrame.Visible = false
	downedFrame.Parent = gui

	local panel = Cartoon.Card(downedFrame, RED, {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.6, 0),
		Size = UDim2.fromOffset(440, 128),
		SliceScale = 0.45,
	})
	local medal = Instance.new("ImageLabel")
	medal.Name = "Medallion"
	medal.BackgroundTransparency = 1
	medal.Image = require(Shared.Config.Icons).Pre.Medallion
	medal.ImageColor3 = Color3.fromRGB(255, 170, 160)
	medal.Position = UDim2.fromOffset(-22, -24)
	medal.Size = UDim2.fromOffset(82, 82)
	medal.ZIndex = 3
	medal.Parent = panel
	Cartoon.Icon(medal, "Skull", 60, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 4 })
	Cartoon.TitleText(panel, "DOWNED!", 40, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(40, 6), Size = UDim2.new(1, -80, 0, 42), ZIndex = 2 })
	downedTimer = Cartoon.Text(panel, "HANG ON! 0:30", 16, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(20, 48), Size = UDim2.new(1, -40, 0, 18), ZIndex = 2 })
	local _, set = Cartoon.Bar(panel, Color3.fromRGB(255, 220, 90), { Position = UDim2.fromOffset(24, 70), Size = UDim2.new(1, -48, 0, 20), ZIndex = 2 })
	setBleed = set
	local mobile = require(Controllers.Device).IsMobile()
	Cartoon.BodyText(panel, if mobile then "Crawl to a friend! Hold GIVE UP to respawn." else "Crawl to a friend! Hold [X] to give up.", 14, {
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(10, 96),
		Size = UDim2.new(1, -20, 0, 18),
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = Cartoon.INK,
		TextStrokeTransparency = 0.4,
		ZIndex = 2,
	})
	local s = Instance.new("UIScale")
	s.Parent = panel
	local function fit()
		local vpY = workspace.CurrentCamera.ViewportSize.Y
		if mobile then
			-- phones: higher up and smaller so it never sits under the thumb buttons
			panel.Position = UDim2.new(0.5, 0, 0.16, 0)
			s.Scale = math.clamp(vpY / 560, 0.62, 1)
		else
			-- short windows: a little smaller so the REVIVE button stays on screen
			panel.Position = UDim2.new(0.5, 0, 0.56, 0)
			s.Scale = math.clamp(vpY / 720, 0.6, 1)
		end
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	-- Revive Here (dev product): a medevac drone picks you up on the spot
	local cost = require(Shared.Config.Products).DevProducts.ReviveHere.Robux
	local revive = Cartoon.GlossButton({
		Parent = panel,
		Name = "ReviveHere",
		Text = `REVIVE NOW  {ROBUX} {cost}`,
		Icon = "Revive",
		Color = Color3.fromRGB(70, 205, 80),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 12),
		Size = UDim2.fromOffset(300, 56),
		TextSize = 22,
		ZIndex = 3,
	})
	revive.Visible = not require(Shared.Modules.Place).IsSurvival -- (v171: in a run your friends pick you up)
	Cartoon.Shine(revive, 2.2, 16)
	revive.Activated:Connect(function()
		require(UI.ShopKit).Invoke("Store", "Prompt", "Product", "ReviveHere")
	end)
end

-- v154: one short tip about what got you, so dying teaches something
local DANGER_TIPS = {
	Docile = "Hit it a few times, then step back!",
	Territorial = "Back away and it calms down!",
	Predator = "These come in packs. Stay with friends!",
	Mutant = "Get a stronger weapon at the ARMORY!",
	Apex = "Bring friends and shoot its HEAD!",
}
local function tipFor(species: string?): string
	if not species then
		return "Use a Bandage to heal!"
	end
	local Dinos = require(Shared.Config.Dinos)
	local def
	for _, d in Dinos.List do
		if d.DisplayName == species then
			def = d
		end
	end
	if not def then
		return "Upgrade your gun at the ARMORY in the base!"
	end
	if math.random() < 0.5 then
		local look = def.Look or {}
		local horns = look.Frill or look.Crest or look.Dome or look.Horns or look.Sail
		return if horns then "Aim for the HEAD or HORNS for CRITICAL hits!" else "Aim for the HEAD for CRITICAL hits (x2 damage)!"
	end
	return DANGER_TIPS[def.Danger] or "Upgrade your gun at the ARMORY in the base!"
end

local function showDeath(species: string?, respawnSeconds: number)
	local screen = Instance.new("Frame")
	screen.Name = "KnockedOut"
	screen.BackgroundColor3 = Color3.fromRGB(18, 19, 55)
	screen.BackgroundTransparency = 1
	screen.Size = UDim2.fromScale(1, 1)
	screen.ZIndex = 50
	screen.Parent = gui
	TweenService:Create(screen, TweenInfo.new(0.5), { BackgroundTransparency = 0.12 }):Play()

	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(640, 520)
	holder.ZIndex = 51
	holder.Parent = screen
	Cartoon.FitToScreen(holder, 660, 540)
	Cartoon.PopIn(holder, 0.6)

	Cartoon.Burst(holder, Color3.fromRGB(255, 90, 80), 420, { Position = UDim2.fromOffset(320, 64), ImageTransparency = 0.7, ZIndex = 51 })
	local skull = Cartoon.Icon(holder, "Skull", 96, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(320, 50), ZIndex = 53 })
	skull.Rotation = -14
	TweenService:Create(skull, TweenInfo.new(0.8, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
	Cartoon.TitleText(holder, "KNOCKED OUT!", 66, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 102), Size = UDim2.new(1, 0, 0, 70), TextColor3 = Color3.fromRGB(255, 225, 210), ZIndex = 53 })
	Cartoon.Text(holder, if species then `The {string.upper(species)} got you!` else "You ran out of health!", 24, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 172), Size = UDim2.new(1, 0, 0, 28), TextColor3 = Color3.fromRGB(255, 190, 90), ZIndex = 53 })
	-- the dino that got you, as a Journal sketch on a paper card (no card when nothing did)
	local y = 222
	if species then
		local paper = Cartoon.Card(holder, Color3.fromRGB(255, 244, 222), { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(320, 210), Size = UDim2.fromOffset(330, 160), SliceScale = 0.4, ZIndex = 52 })
		local sketch = Instance.new("Frame")
		sketch.BackgroundTransparency = 1
		sketch.Position = UDim2.fromOffset(8, 6)
		sketch.Size = UDim2.new(1, -16, 1, -12)
		sketch.ZIndex = 53
		sketch.Parent = paper
		sketchFor(species, sketch)
		y = 382
	end
	local countdown = Cartoon.Text(holder, "", 20, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 24), ZIndex = 53 })
	local _, setBar = Cartoon.Bar(holder, Color3.fromRGB(90, 200, 255), { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(320, y + 30), Size = UDim2.fromOffset(300, 18), ZIndex = 53 })
	-- v154: a tip, and a reminder that your bag is waiting where you fell
	local tipCard = Cartoon.Card(holder, Color3.fromRGB(70, 150, 90), { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(320, y + 60), Size = UDim2.fromOffset(520, 44), SliceScale = 0.3, ZIndex = 52 })
	Cartoon.Icon(tipCard, "Info", 30, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), ZIndex = 53 })
	Cartoon.Text(tipCard, "TIP: " .. tipFor(species), 17, { TextWrapped = true, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -58, 1, 0), ZIndex = 53 })
	local bagLine = Cartoon.Text(holder, "", 18, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, y + 110), Size = UDim2.new(1, 0, 0, 22), TextColor3 = Color3.fromRGB(255, 200, 80), ZIndex = 53 })
	task.delay(0.6, function()
		for _, c in workspace:GetChildren() do
			if c.Name == "CargoSatchel" and c:GetAttribute("BagOwnerId") == player.UserId then
				bagLine.Text = "Your bag dropped where you fell. Go get it back!"
			end
		end
	end)

	local started = os.clock()
	local alive = true
	task.spawn(function()
		while alive do
			local t = os.clock() - started
			local left = math.max(0, math.ceil(respawnSeconds - t))
			countdown.Text = `Back to the Outpost in {left}...`
			setBar(math.clamp(t / math.max(respawnSeconds, 0.1), 0, 1))
			task.wait(0.25)
		end
	end)
	player.CharacterAdded:Once(function()
		alive = false
		TweenService:Create(screen, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(holder, TweenInfo.new(0.3), { Position = UDim2.fromScale(0.5, 0.42) }):Play()
		for _, c in screen:GetDescendants() do
			if c:IsA("TextLabel") then
				TweenService:Create(c, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			elseif c:IsA("ImageLabel") then
				TweenService:Create(c, TweenInfo.new(0.35), { ImageTransparency = 1 }):Play()
			end
		end
		task.wait(0.45)
		screen:Destroy()
	end)
end

function DownedUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Downed"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 60
	gui.Parent = player:WaitForChild("PlayerGui")
	buildDowned()

	local giveUpHeld = 0
	RunService.RenderStepped:Connect(function(dt)
		local character = player.Character
		local downed = State.Downed and character ~= nil
		if downedFrame.Visible ~= downed then
			State.SetMouseFree("Downed", downed) -- so the Revive Here button can be clicked
		end
		downedFrame.Visible = downed
		if downed then
			local untilTime = character:GetAttribute("DownedUntil") or 0
			local left = math.max(0, untilTime - workspace:GetServerTimeNow())
			downedTimer.Text = string.format("HANG ON! 0:%02d", math.ceil(left))
			setBleed(left / GameConfig.Downed.BleedOutSeconds)
			if UserInputService:IsKeyDown(Enum.KeyCode.X) or State.MobileGiveUp then
				giveUpHeld += dt
				if giveUpHeld > 1.5 then
					giveUpHeld = -10
					Net.Get("GiveUp"):FireServer()
				end
			else
				giveUpHeld = 0
			end
		end
	end)

	Net.Get("PlayerDied").OnClientEvent:Connect(function(species, respawnSeconds)
		if require(Shared.Modules.Place).IsSurvival then
			return -- (RunUI has its own screen)
		end
		showDeath(species, respawnSeconds or GameConfig.Downed.RespawnSeconds)
	end)
end

return DownedUI
