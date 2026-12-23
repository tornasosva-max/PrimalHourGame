-- HideUI (v162): the HIDE UI button. Clears everything off the screen that isn't needed to play, and
-- brings it back. Key U, a small button in the top bar on PC, a HIDE / SHOW pill on phones.
--   stays:  health, quick bar + BAG, backpack card, ammo card, crosshair, boss bar, dino / vehicle
--           panels, phone action buttons, warnings and every menu you open yourself
--   hides:  the TUCK list below, the biome name banner and Roblox's player list
-- How: a hidden panel moves into an invisible frame inside its own parent, so the code that owns it
-- keeps updating it (and can set Visible as it likes) and it comes back exactly as it should be.
-- Not saved: you always start a visit with the full screen.

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local Device = require(Controllers.Device)
local Actions = require(Controllers.Actions)

local HideUI = {}

local player = Players.LocalPlayer
local HOLDER = "HiddenUI"

local TUCK = {
	{ "PH_HUD", "Root", "Compass" },
	{ "PH_HUD", "Root", "Wallet" },
	{ "PH_HUD", "Root", "Launch" },

	{ "PH_HUD", "Root", "Squad" },
	{ "PH_HUD", "Root", "Feed" },
	{ "PH_HUD", "Root", "Vitals", "Class" },
	{ "PH_HUD", "Root", "Vitals", "Explorer" },
	{ "PH_Phase", "PhaseDial" },
	{ "PH_Tutorial", "Tracker" },
	{ "PH_Tutorial", "JourneyPill" },
	{ "PH_Tutorial", "EdgeArrow" },
	{ "PH_CaveMap", "CaveMap" },
	{ "PH_PickupFeed", "List" },
	{ "PH_Controls", "Card" },
	{ "PH_Admin", "AdminTab" },
	{ "PH_AdminTab", "AdminTab" },
}

local tucked: { [GuiObject]: Instance } = {} -- panel -> the parent it belongs to

local function tuckAll()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	for _, path in TUCK do
		local node: Instance? = pg
		for _, name in path do
			node = node and node:FindFirstChild(name)
		end
		if node and node:IsA("GuiObject") then
			local home = node.Parent :: Instance
			local holder = home:FindFirstChild(HOLDER)
			if not holder then
				local f = Instance.new("Frame")
				f.Name = HOLDER
				f.BackgroundTransparency = 1
				f.Size = UDim2.fromScale(1, 1)
				f.Visible = false
				f.Parent = home
				holder = f
			end
			tucked[node] = home
			node.Parent = holder
		end
	end
end

local function untuckAll()
	for node, home in tucked do
		if node.Parent and home.Parent then
			node.Parent = home
		end
	end
	table.clear(tucked)
end

local function setPlayerList(on: boolean)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, on)
	end)
end

function HideUI.Set(hidden: boolean)
	if State.HideUI == hidden then
		return
	end
	State.Set("HideUI", hidden)
	if hidden then
		tuckAll()
	else
		untuckAll()
	end
	setPlayerList(not hidden and not require(UI.Focus).IsActive())
end

function HideUI.Toggle()
	HideUI.Set(not State.HideUI)
end

-- menus own the screen while they are open; these reasons for a free mouse are not menus
local KEEP = { Downed = true, AltHeld = true, AdminPanel = true, DebugPanel = true }

function HideUI.Init()
	local Cartoon = require(UI.Cartoon)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_HideUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 36
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- PC: in the top bar, right after Roblox's own buttons
	local button, label = Cartoon.GlossButton({
		Parent = gui,
		Name = "HideButton",
		Text = "HIDE UI [U]",
		Color = Color3.fromRGB(66, 78, 204),
		Size = UDim2.fromOffset(118, 30),
		TextSize = 14,
	})
	button.Activated:Connect(HideUI.Toggle)
	local function place()
		local free = GuiService.TopbarInset
		local barHeight = if free.Height > 0 then free.Height else 58
		button.Position = UDim2.fromOffset(free.Min.X + 10, free.Min.Y + math.floor((barHeight - 30) / 2))
	end
	place()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(place)

	State.Changed:Connect(function(key)
		if key == "HideUI" then
			label.Text = if State.HideUI then "SHOW UI [U]" else "HIDE UI [U]"
			button.ImageTransparency = if State.HideUI then 0.4 else 0
		end
	end)

	Actions.Bind("PH_HideUI", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and player:GetAttribute("PH_Loaded") and not State.Cinematic then
			HideUI.Toggle()
			require(Controllers.SfxController).Fx("Toast", nil, 1, if State.HideUI then 0.9 else 1.1) -- (v163: a click, like the button)
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.U)

	-- v163: Roblox's player list also steps aside while a menu is open (on PC it covered the
	-- tablet's red X in the top-right corner)
	local menuWasOpen = false
	task.spawn(function()
		while gui.Parent do
			local menuOpen = State.TabletOpen == true or State.MouseFreeExcept(KEEP)
			if menuOpen ~= menuWasOpen then
				menuWasOpen = menuOpen
				setPlayerList(not menuOpen and not State.HideUI and not require(UI.Focus).IsActive())
			end
			-- (phones have the pill in MobileControls)
			gui.Enabled = player:GetAttribute("PH_Loaded") == true
				and not Device.IsMobile()
				and not State.Cinematic
				and not menuOpen
				and not player:GetAttribute("DinoFree") -- (v168: FreeDinoUI cleared the screen)
			if State.HideUI then
				tuckAll() -- a panel that was only built just now
			end
			task.wait(0.2)
		end
	end)
end

return HideUI
