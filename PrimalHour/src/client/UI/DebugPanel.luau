-- DebugPanel: Studio-only test buttons, toggled with F2. Only appears when the
-- server says debug is enabled (Studio + Config.Game.DEBUG).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local Clock = require(Shared.Modules.DayNightClock)

local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local UIKit = require(script.Parent.UIKit)
local Theme = UIKit.Theme

local DebugPanel = {}

local BUTTONS = {
	{ "Spawn: Raptor pack", "SpawnDino", "Velociraptor" },
	{ "Spawn: Triceratops herd", "SpawnDino", "Triceratops" },
	{ "Spawn: Parasaurolophus", "SpawnDino", "Parasaurolophus" },
	{ "Spawn: Pteranodons", "SpawnDino", "Pteranodon" },
	{ "Spawn: Dilophosaurus", "SpawnDino", "Dilophosaurus" },
	{ "Spawn: Tyrannus Rex", "SpawnDino", "TyrannusRex" },
	{ "Spawn: Hollow Titan", "SpawnDino", "HollowTitan" },
	{ "Sedate nearest dino", "SedateNearest" },
	{ "Despawn all dinos", "KillDinos" },
	{ "Genome: Velociraptor", "UnlockGenome", "Velociraptor" },
	{ "Genome: Tyrannus Rex", "UnlockGenome", "TyrannusRex" },
	{ "Genome: Pteranodon", "UnlockGenome", "Pteranodon" },
	{ "Class +10 levels / points", "LevelUp" },
	{ "Fill ultimate", "FullUlt" },
	{ "Complete contracts + weekly step", "CompleteQuests" },
	{ "Reset contracts / weekly", "ResetQuests" },
	{ "Refresh leaderboards", "RefreshBoards" },
	{ "Night boss: random", "NightBoss" },
	{ "Night boss: Iron Matriarch", "NightBoss", "IronMatriarch" },
	{ "Bring night boss to me", "NightBossNearMe" },
	{ "Open / close main gate", "ToggleGate" },
	{ "Intruders in base (turret test)", "IntruderTest" },
	{ "Give cargo (30 amber, 3 fossils)", "GiveCargo" },
	{ "Camp: Fernwood", "Camp", "Fernwood" },
	{ "Camp: Redstone (desert)", "Camp", "Redstone" },
	{ "Camp: Tar Pits", "Camp", "TarPits" },
	{ "Camp: Mirelight", "Camp", "Mirelight" },
	{ "Camp: Cinder", "Camp", "Cinder" },
	{ "Buy: 3000 Credits (test receipt)", "Buy", "Credits2" },
	{ "Buy: Server Boost", "Buy", "ServerBoost" },
	{ "Buy: Summon Blood Moon", "Buy", "SummonBloodMoon" },
	{ "Buy: Revive Here", "Buy", "ReviveHere" },
	{ "Pass: Chronos VIP", "Buy", "ChronosVIP" },
	{ "Pass: Double Hunt", "Buy", "DoubleHunt" },
	{ "Give ALL items", "GiveAllItems" },
	{ "Spawn training target", "SpawnTarget" },
	{ "Loadout: Guns", "Loadout", "Guns" },
	{ "Loadout: Special", "Loadout", "Special" },
	{ "Loadout: Melee", "Loadout", "Melee" },
	{ "Loadout: Gadgets", "Loadout", "Gadgets" },
	{ "Loadout: Throwables", "Loadout", "Throwables" },
	{ "Upgrade held weapon", "UpgradeEquipped" },
	{ "+10,000 Credits", "GiveCurrency", { Kind = "Credits", Amount = 10000 } },
	{ "+500 Amber", "GiveCurrency", { Kind = "Amber", Amount = 500 } },
	{ "+50 Fossil Shards", "GiveCurrency", { Kind = "FossilShards", Amount = 50 } },
	{ "Skip 60 s", "SkipSeconds", 60 },
	{ "Next phase", "NextPhase" },
	{ "Go to Dusk", "SetPhase", "Dusk" },
	{ "Go to Night", "SetPhase", "Night" },
	{ "Blood Moon now", "BloodMoon" },
	{ "Weather: Rain", "SetWeather", { Biome = "Fernwood", Type = "Rain" } },
	{ "Weather: Ash", "SetWeather", { Biome = "Fernwood", Type = "AshFall" } },
	{ "Weather: Fog", "SetWeather", { Biome = "Fernwood", Type = "Fog" } },
	{ "Weather: Clear", "SetWeather", { Biome = "Fernwood", Type = "Clear" } },
	{ "Spawn rumbler (footstep shake)", "SpawnRumbler" },
	{ "Give Pickaxe", "GiveGadget", "Pickaxe" },
	{ "Give Fossil Brush", "GiveGadget", "FossilBrush" },
	{ "Spawn supply drop", "SpawnSupplyDrop" },
	{ "TP: Fernwood", "Teleport", "Fernwood" },
	{ "TP: Tar Pits", "Teleport", "TarPits" },
	{ "TP: Redstone", "Teleport", "Redstone" },
	{ "TP: Mirelight", "Teleport", "Mirelight" },
	{ "TP: Magma Fields", "Teleport", "Cinder" },
	{ "TP: Outpost", "Teleport", "Outpost" },
	{ "Reset exploration", "ResetProgress" },
	{ "Explosion shake", "Explosion" },
	{ "Take 25 damage", "Hurt", 25 },
	{ "Heal", "Heal" },
	{ "Get downed", "Hurt", 1000 },
	{ "Threat pulse (5 s)", "Threat" },
	{ "Feed test", "FeedTest" },
}

function DebugPanel.Init()
	if ReplicatedStorage:GetAttribute("DebugEnabled") ~= true then
		ReplicatedStorage:GetAttributeChangedSignal("DebugEnabled"):Wait()
	end

	local remote = Net.Get("DebugCommand")

	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_Debug"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local panel = UIKit.Panel({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.new(0, 250, 0.8, 0),
		Parent = gui,
	})
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(0, 30)
	list.Size = UDim2.new(1, 0, 1, -36)
	list.CanvasSize = UDim2.fromOffset(0, 8 + #BUTTONS * 30)
	list.ScrollBarThickness = 4
	list.Parent = panel
	UIKit.Stroke(panel, Theme.Accent, 1.5, 0.2)

	UIKit.Label({
		Text = "DEBUG  [F2]",
		TextColor3 = Theme.Accent,
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -24, 0, 18),
		Parent = panel,
	})
	local status = UIKit.Label({
		Text = "",
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		FontFace = Theme.MonoRegular,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -24, 0, 18),
		Parent = panel,
	})

	for i, def in BUTTONS do
		local button = Instance.new("TextButton")
		button.Text = def[1]
		button.FontFace = Theme.MonoRegular
		button.TextSize = 13
		button.TextColor3 = Theme.Text
		button.BackgroundColor3 = Theme.PanelLight
		button.AutoButtonColor = true
		button.Position = UDim2.fromOffset(10, 4 + (i - 1) * 30)
		button.Size = UDim2.new(1, -24, 0, 26)
		button.Parent = list
		UIKit.Corner(button, 6)
		button.Activated:Connect(function()
			remote:FireServer(def[2], def[3])
		end)
	end

	local function setOpen(open: boolean)
		gui.Enabled = open
		State.SetMouseFree("DebugPanel", open)
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.F2 then
			setOpen(not gui.Enabled)
		end
	end)

	task.spawn(function()
		while true do
			if gui.Enabled then
				local player = Players.LocalPlayer
				local info = Clock.GetPhaseInfo(Clock.GetCycleTime())
				status.Text = string.format("CR %d  %s", player:GetAttribute("Credits") or 0, info.Name)
			end
			task.wait(0.25)
		end
	end)
end

return DebugPanel
