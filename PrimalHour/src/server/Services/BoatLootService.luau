-- BoatLootService (v166): what the Swamp Airboat is FOR. While anyone has an airboat out, treasure crates
-- float on the river, the channels and the ponds. Drive an airboat into one and everybody on board gets
-- coins (gold crates: a lot more, and Amber). A new crate floats up somewhere else a bit later.
-- No airboats out = no crates at all, so they cost nothing the rest of the time.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Loot = require(Shared.Config.Vehicles).BoatLoot
local Levels = require(Shared.Config.Levels)
local WorldShape = require(Shared.Modules.WorldShape)
local RewardService = require(ServerScriptService.Server.Services.RewardService)

local BoatLootService = {}

local spots: { Vector3 }? = nil
local crates: { [Model]: Vector3 } = {}
local folder: Folder
local rng = Random.new()
local nextAt = 0

-- The river, the channels and the bays are one big water. The little ponds are not: a boat put in one is
-- stuck. So look the map over once (8-stud squares) and only ever use waters you can really drive on.
local CELL = 8
local BIG = 100 -- squares (the river is three stretches of 130 and up; every pond is under 30)
local main: { [number]: boolean } = {}
local surveyed, surveying = false, false
local function key(i: number, j: number): number
	return i * 1000 + j
end

-- open water you can drive away from: this spot and the ones around it
function BoatLootService.OpenWater(x: number, z: number, room: number): boolean
	if not main[key(math.round(x / CELL), math.round(z / CELL))] then
		return false
	end
	for _, o in { Vector2.zero, Vector2.new(room, 0), Vector2.new(-room, 0), Vector2.new(0, room), Vector2.new(0, -room) } do
		if WorldShape.WaterLevel(x + o.X, z + o.Y) == nil then
			return false
		end
	end
	return true
end

function BoatLootService.Survey()
	if surveying then
		while not surveyed do
			task.wait()
		end
	end
	if surveyed then
		return
	end
	surveying = true
	local seen: { [number]: boolean } = {}
	local work = 0
	local function water(i: number, j: number): boolean
		work += 1
		if work % 2500 == 0 then
			task.wait()
		end
		return WorldShape.WaterLevel(i * CELL, j * CELL) ~= nil
	end
	for i = -135, 135 do
		for j = -135, 135 do
			if not seen[key(i, j)] then
				seen[key(i, j)] = true
				if water(i, j) then
					local all, at = { { i, j } }, 1
					while at <= #all do
						local c = all[at]
						at += 1
						for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
							local a, b = c[1] + d[1], c[2] + d[2]
							if math.abs(a) <= 135 and math.abs(b) <= 135 and not seen[key(a, b)] then
								seen[key(a, b)] = true
								if water(a, b) then
									table.insert(all, { a, b })
								end
							end
						end
					end
					if #all >= BIG then
						for _, c in all do
							main[key(c[1], c[2])] = true
						end
					end
				end
			end
		end
	end
	local list = {}
	for k in main do
		local i = math.round(k / 1000)
		local x, z = i * CELL, (k - i * 1000) * CELL
		if BoatLootService.OpenWater(x, z, 7) and Levels.Biomes[WorldShape.BiomeAt(x, z)] then
			table.insert(list, Vector3.new(x, WorldShape.SeaLevel, z))
		end
	end
	spots = list
	surveyed = true
end

local function brick(model: Model, name: string, size: Vector3, offset: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = CFrame.new(offset)
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = model
	return p
end

local function makeCrate(at: Vector3)
	local gold = rng:NextNumber() < Loot.GoldChance
	local m = Instance.new("Model")
	m.Name = "FloatingTreasure"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- the TREASURE sign points at far ones too
	local body = brick(m, "Body", Vector3.new(5, 2.4, 3.6), Vector3.new(0, 0.7, 0), if gold then Color3.fromRGB(246, 178, 40) else Color3.fromRGB(150, 92, 48))
	brick(m, "Lid", Vector3.new(5.4, 1, 4), Vector3.new(0, 2.4, 0), if gold then Color3.fromRGB(255, 208, 74) else Color3.fromRGB(196, 126, 62))
	brick(m, "Band", Vector3.new(1, 3.6, 4.2), Vector3.new(0, 1.3, 0), if gold then Color3.fromRGB(214, 60, 60) else Color3.fromRGB(240, 186, 60))
	m.PrimaryPart = body
	m:SetAttribute("Gold", gold or nil)
	m:PivotTo(CFrame.new(at + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	m.Parent = folder
	CollectionService:AddTag(m, "BoatLoot")
	crates[m] = at
end

local function count(): number
	local n = 0
	for _ in crates do
		n += 1
	end
	return n
end

local function addOne()
	local list = spots
	if not list or #list == 0 then
		return
	end
	for _ = 1, 12 do
		local at = list[rng:NextInteger(1, #list)]
		local clear = true
		for _, p in crates do
			if (p - at).Magnitude < 70 then
				clear = false
				break
			end
		end
		if clear then
			makeCrate(at)
			return
		end
	end
end

local function collect(crate: Model, boat: Model)
	crates[crate] = nil
	local gold = crate:GetAttribute("Gold") == true
	crate:Destroy()
	for _, s in boat:GetDescendants() do
		if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then
			local player = Players:GetPlayerFromCharacter(s.Occupant.Parent)
			if player then
				local coins = Loot.Credits + Loot.PerLevel * (player:GetAttribute("ExplorerLevel") or 1)
				if gold then
					RewardService.Grant(player, { Credits = coins * Loot.GoldTimes, Amber = Loot.GoldAmber }, "BoatLoot", { Text = "GOLD TREASURE!" })
				else
					RewardService.Grant(player, { Credits = coins }, "BoatLoot", { Text = "TREASURE!" })
				end
			end
		end
	end
end

local function step()
	local vehicles = workspace:FindFirstChild("Vehicles")
	local boats = {}
	for _, m in if vehicles then vehicles:GetChildren() else {} do
		if m:GetAttribute("VehicleId") == "SwampAirboat" and m.PrimaryPart then
			table.insert(boats, m)
		end
	end
	if #boats == 0 then
		for m in crates do
			m:Destroy()
		end
		table.clear(crates)
		return
	end
	BoatLootService.Survey()
	local have = count()
	if have == 0 then
		for _ = 1, Loot.Count do
			addOne()
		end
		nextAt = os.clock() + Loot.Respawn / 6
	elseif have < Loot.Count and os.clock() > nextAt then
		nextAt = os.clock() + Loot.Respawn / 6
		addOne()
	end
	for _, boat in boats do
		local seat = boat:FindFirstChild("DriverSeat")
		if boat.PrimaryPart and seat and seat:IsA("VehicleSeat") and seat.Occupant and not boat:GetAttribute("Wrecked") then
			local p = boat.PrimaryPart.Position
			for crate, at in table.clone(crates) do
				if (Vector3.new(at.X, 0, at.Z) - Vector3.new(p.X, 0, p.Z)).Magnitude < Loot.Reach and math.abs(p.Y - at.Y) < 14 then
					collect(crate, boat)
				end
			end
		end
	end
end

function BoatLootService.Init()
	folder = Instance.new("Folder")
	folder.Name = "BoatLoot"
	folder.Parent = workspace
	task.delay(20, BoatLootService.Survey) -- ready before anyone needs it
	task.spawn(function()
		while true do
			task.wait(0.15)
			local ok, err = pcall(step)
			if not ok then
				warn("[BoatLoot]", err)
				task.wait(5)
			end
		end
	end)
end

return BoatLootService
