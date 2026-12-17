-- PlayGiftUI (v154): the playtime gift chip next to the day/night dial. It counts down to the next
-- gift (Quests.PlayGifts; RetentionService counts the minutes you play today). When a gift is ready
-- it turns green and wiggles: tap it to open it. After the last gift of the day it goes away.
-- Player attributes: GiftIndex (next gift, nil when all are open) and GiftReadyAt (server time).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local Quests = require(Shared.Config.Quests)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local Cartoon = require(UI.Cartoon)
local NotifyUI = require(UI.NotifyUI)
local Sfx = require(Controllers.SfxController)
local Device = require(Controllers.Device)

local player = Players.LocalPlayer

local PlayGiftUI = {}

local WAIT_COLOR = Color3.fromRGB(86, 67, 57)
local READY_COLOR = Color3.fromRGB(70, 190, 80)

local chip: any
local icon: ImageLabel
local label: TextLabel
local busy = false

local function readyIn(): number?
	local at = player:GetAttribute("GiftReadyAt")
	if type(at) ~= "number" or player:GetAttribute("GiftIndex") == nil then
		return nil
	end
	return at - workspace:GetServerTimeNow()
end

local function claim()
	local left = readyIn()
	if busy or not left then
		return
	end
	if left > 0 then
		NotifyUI.Toast("Keep playing! Your next gift opens when the timer runs out.", "Info")
		return
	end
	busy = true
	-- wiggle, then pop
	for k = 1, 6 do
		icon.Rotation = (if k % 2 == 0 then -1 else 1) * (4 + k * 2)
		task.wait(0.05)
	end
	icon.Rotation = 0
	local ok, res = pcall(function()
		return Net.Get("Retention"):InvokeServer("ClaimGift")
	end)
	if not ok or type(res) ~= "table" or not res.Ok then
		NotifyUI.Toast(if ok and type(res) == "table" and res.Message then res.Message else "Connection hiccup. Try again.", "Warning")
	else
		Sfx.Fx("RareDrop", nil, 1, 1.1)
		local s = chip:FindFirstChildOfClass("UIScale")
		if s then
			s.Scale = 1.4
			TweenService:Create(s, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
	end
	busy = false
end

-- PC: right of the dial (the goal card is on the left). Phones: left of it (the top-right buttons are
-- on the right, and the goal strip is under the dial).
local function place()
	local mobile = Device.IsMobile()
	chip.AnchorPoint = Vector2.new(if mobile then 1 else 0, 0.5)
	chip.Position = if mobile then UDim2.new(0, -14, 0.5, 0) else UDim2.new(1, 10, 0.5, 0)
end

local function build(dial: Frame)
	chip = Cartoon.Card(dial, WAIT_COLOR, {
		Name = "PlayGift",
		-- (placed by place(): PC right of the dial, phones left of it)
		Size = UDim2.fromOffset(104, 44),
		SliceScale = 0.3,
		ZIndex = 3,
	}, true)
	local scale = Instance.new("UIScale")
	scale.Parent = chip
	icon = Cartoon.Icon(chip, "Gift", 38, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, -2), ZIndex = 4 })
	label = Cartoon.Text(chip, "", 15, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -46, 1, 0), ZIndex = 4 })
	chip.Activated:Connect(function()
		task.spawn(claim)
	end)
end

function PlayGiftUI.Init()
	task.spawn(function()
		local playerGui = player:WaitForChild("PlayerGui")
		local dial
		repeat
			task.wait(1)
			dial = playerGui:FindFirstChild("PhaseDial", true)
		until dial
		build(dial)
		local told = 0
		local t = 0
		while chip.Parent do
			local left = readyIn()
			chip.Visible = left ~= nil
			place()
			if left then
				local ready = left <= 0
				chip.ImageColor3 = if ready then READY_COLOR else WAIT_COLOR
				if ready then
					label.Text = "OPEN!"
					t += 1
					if t % 3 == 0 and not busy then
						icon.Rotation = -12
						TweenService:Create(icon, TweenInfo.new(0.5, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
					end
					-- one heads-up per gift
					local index = player:GetAttribute("GiftIndex")
					if told ~= index then
						told = index
						NotifyUI.Toast(`A GIFT is ready! Tap the gift at the top. ({index}/{#Quests.PlayGifts})`, "Reward")
					end
				else
					local s = math.ceil(left)
					label.Text = string.format("%d:%02d", s // 60, s % 60)
				end
			end
			task.wait(1)
		end
	end)
end

return PlayGiftUI
