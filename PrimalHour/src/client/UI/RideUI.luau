-- RideUI (v166): "where did my car go?" A little sign over your own parked ride (YOUR BOAT, how far), and
-- right after DRIVE IT! the goal tracker's arrow walks you to it. In an airboat, the same arrow leads you to
-- the nearest floating treasure (server BoatLootService). STOP on the tracker turns it off for that ride.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local UI = script.Parent
local State = require(UI.Parent.Controllers.State)
local Cartoon = require(UI.Cartoon)

local player = Players.LocalPlayer

local RideUI = {}

local NAMES = { MudRunner = "YOUR BIKE", RangerJeep = "YOUR JEEP", SwampAirboat = "YOUR BOAT", HaulerTruck = "YOUR TRUCK" }

local function sign(name: string, icon: string, color: Color3): (BillboardGui, TextLabel, TextLabel)
	local b = Instance.new("BillboardGui")
	b.Name = name
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.ResetOnSpawn = false
	b.Size = UDim2.fromOffset(124, 58)
	b.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	b.Enabled = false
	b.Parent = player:WaitForChild("PlayerGui")
	local card = Cartoon.Card(b, color, { Size = UDim2.new(1, 0, 0, 34), SliceScale = 0.2 })
	Cartoon.Icon(card, icon, 26, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 5, 0.5, -1), ZIndex = 3 })
	local title = Cartoon.Text(card, "", 14, { TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(33, 6), Size = UDim2.new(1, -40, 1, -14), ZIndex = 3 })
	local far = Cartoon.Text(b, "", 14, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 18) })
	return b, title, far
end

local function mine(): Model?
	local folder = workspace:FindFirstChild("Vehicles")
	for _, m in if folder then folder:GetChildren() else {} do
		if m:GetAttribute("Owner") == player.UserId and m:IsA("Model") and m.PrimaryPart then
			return m
		end
	end
	return nil
end

local function run()
	local Tutorial = require(UI.TutorialUI)
	local ride, rideName, rideFar = sign("PH_MyRide", "Garage", Color3.fromRGB(60, 150, 235))
	local treasure: Model? = nil
	local hunting, noHunt = false, false
	local known: Model? = nil
	while true do
		task.wait(0.15)
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local m = mine()
		local driving = State.Vehicle
		local quiet = State.TabletOpen == true or root == nil
		-- a new ride: walk me to it
		if m ~= known then
			known = m
			if m and root and (m.PrimaryPart.Position - root.Position).Magnitude > 40 then
				local name = NAMES[m:GetAttribute("VehicleId")] or "YOUR RIDE"
				Tutorial.Find({
					Key = "Ride", Title = `GET IN {name}!`, Hint = "Follow the arrow.", Label = name, Icon = "Garage", Color = Color3.fromRGB(60, 150, 235),
					Target = function()
						return m
					end,
				})
			elseif Tutorial.FindingKey() == "Ride" then
				Tutorial.StopFinding()
			end
		end
		if m and driving == m and Tutorial.FindingKey() == "Ride" then
			Tutorial.StopFinding() -- you're in
		end
		if m and root and not quiet and driving ~= m and Tutorial.FindingKey() ~= "Ride" then
			local d = (m.PrimaryPart.Position - root.Position).Magnitude
			ride.Adornee = m.PrimaryPart
			ride.Enabled = d > 16
			rideName.Text = NAMES[m:GetAttribute("VehicleId")] or "YOUR RIDE"
			rideFar.Text = `{math.floor(d)} m`
		else
			ride.Enabled = false
		end
		-- the nearest floating treasure, only in an airboat
		local inBoat = root ~= nil and driving ~= nil and driving:GetAttribute("VehicleId") == "SwampAirboat"
		local best, bestD = nil, 1200
		if inBoat then
			for _, t in CollectionService:GetTagged("BoatLoot") do
				if t:IsA("Model") and t.PrimaryPart then
					local d = (t.PrimaryPart.Position - root.Position).Magnitude
					if d < bestD then
						best, bestD = t, d
					end
				end
			end
		else
			noHunt = false
		end
		treasure = best
		local key = Tutorial.FindingKey()
		if best then
			if hunting and key ~= "Loot" then
				hunting, noHunt = false, true -- they pressed STOP
			elseif not hunting and not noHunt and key == nil then
				hunting = true
				Tutorial.Find({
					Key = "Loot", Title = "GRAB THE TREASURE!", Hint = "Drive into it!", Label = "TREASURE", Icon = "Coin", Color = Color3.fromRGB(240, 170, 40),
					Target = function()
						return treasure
					end,
				})
			end
		elseif hunting then
			hunting = false
			if key == "Loot" then
				Tutorial.StopFinding()
			end
		end
	end
end

function RideUI.Init()
	task.spawn(run)
end

return RideUI
