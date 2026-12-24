-- Survival/Raids (v177): the raid buildings (Build/Run/RunForts). You fight your way up three big floors:
--   * step onto a floor and it wakes up: groups come out of the dark doorways, one after the other
--   * beat them all and the gate at the foot of the next stairs slides up
--   * after the last floor the vault opens: walk up to the chest and everybody in the building gets a prize
--   * leave or fall, and only the floor you were on starts over; nothing ever happens to somebody who just walks by
--   * a few nights later the building is full again, one level harder and with a new chest
-- How they fight: Survival/Fighters. Who lives where: Config.Survival.Raids.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local Weapons = require(Shared.Config.Weapons)
local Services = ServerScriptService.Server.Services
local DinoService = require(Services.DinoService)
local MapPinService = require(Services.MapPinService)

local Raids = {}

-- State: Ready (nobody came yet), Fight, Rest (a gate is open, the next room sleeps), Open (the vault), Done
export type Raid = {
	Info: any, Def: any, State: string, Stage: number, Group: number, Mobs: { Model }, Chest: Model, Fort: any,
	Pin: string?, NextAt: number, EmptySince: number?, Level: number, BackAt: number,
}
local list: { Raid } = {}
local Run: any -- the shared run table (SurvivalService)
local makeChest: (Instance, CFrame, string) -> Model
local FLAT = Vector3.new(1, 0, 1)

local function tell(kind: string, r: Raid, extra: { [string]: any }?)
	local data = extra or {}
	data.Id, data.Name, data.Icon, data.Color = r.Info.Id, r.Def.Name, r.Def.Icon, r.Def.Color
	Net.Get("Run"):FireAllClients(kind, data)
end


local function near(r: Raid, studs: number): { Player }
	local out = {}
	for _, p in Run.Alive() do
		local root = Run.Root(p)
		if root and ((root.Position - r.Info.CFrame.Position) * FLAT).Magnitude < studs then
			table.insert(out, p)
		end
	end
	return out
end

local function living(r: Raid): number
	local n = 0
	for _, m in r.Mobs do
		if m.Parent and (m:GetAttribute("Health") or 0) > 0 then
			n += 1
		end
	end
	return n
end

local function clearMobs(r: Raid)
	for _, m in r.Mobs do
		if DinoService.Get(m) and (m:GetAttribute("Health") or 0) > 0 then
			DinoService.Despawn(m)
		end
	end
	table.clear(r.Mobs)
end

-- still in the den: the groups that did not come out yet
local function waiting(r: Raid): number
	local n = 0
	local groups = r.Def.Rooms[r.Stage + 1] or {}
	for g = r.Group + 1, #groups do
		for _, k in groups[g] do
			n += k
		end
	end
	return n
end

local shown: Raid? = nil
local function publish(r: Raid)
	r.Info.Model:SetAttribute("RaidState", r.State)
	if r.State == "Fight" or r.State == "Rest" or r.State == "Open" then
		shown = r
		ReplicatedStorage:SetAttribute("Run_Raid", r.Info.Id)
		ReplicatedStorage:SetAttribute("Run_RaidIndex", r.Info.Index)
		ReplicatedStorage:SetAttribute("Run_RaidLeft", if r.State == "Fight" then living(r) + waiting(r) else 0)
		ReplicatedStorage:SetAttribute("Run_RaidWave", math.min(3, r.Stage + 1))
		ReplicatedStorage:SetAttribute("Run_RaidState", r.State)
	elseif shown == r then
		shown = nil
		ReplicatedStorage:SetAttribute("Run_Raid", nil)
	end
end

-- a gate slides up into the wall over it (or comes down again)
local function moveGate(r: Raid, i: number, open: boolean)
	local g = r.Info.Gates[i] :: Model
	if (g:GetAttribute("Open") == true) == open then
		return
	end
	g:SetAttribute("Open", open)
	local home = g:GetAttribute("Home") or g:GetPivot()
	g:SetAttribute("Home", home)
	task.spawn(function()
		local from = g:GetPivot()
		local to = if open then home * CFrame.new(0, 7.2, 0) else home
		for k = 1, 16 do
			if not g.Parent then
				return
			end
			g:PivotTo(from:Lerp(to, k / 16))
			task.wait(0.05)
		end
	end)
	if open then
		tell("Gate", r, { Pos = home.Position, Stage = r.Stage, Vault = i == 4 })
	end
end

local function spawnGroup(r: Raid)
	r.Group += 1
	local group = r.Def.Rooms[r.Stage + 1][r.Group]
	local players = near(r, 62)
	local more = math.max(0, #players - 1)
	local pack, i = {}, 0
	for species, n in group do
		-- one more of the small ones for every second extra player
		local extra = if (Config.Fight.Kinds[species] or {}).Role ~= "Tank" and i == 0 then math.floor(more / 2 + 0.5) else 0
		for _ = 1, n + extra do
			i += 1
			local den = r.Info.Dens[r.Stage + 1][i % 2 + 1]
			local side = (r.Info.CFrame.LookVector * FLAT).Unit * (((i - 1) // 2) * 2.2 - 1.1)
			local m = Run.SpawnDino(species, den.From + side, {
				Group = pack, Index = i, Floor = true,
				Health = Config.RaidHealth[r.Info.Ring] * (1 + 0.35 * (r.Level - 1)) * (1 + 0.3 * more),
				Bite = Config.RaidBite[r.Info.Ring] * (1 + 0.15 * (r.Level - 1)),
			})
			local d = m and DinoService.Get(m) :: any
			if m and d then
				m:SetAttribute("Raid", r.Info.Index)
				d.Fort = r.Fort
				d.Leave, d.LeaveBy = den.To + side, os.clock() + 3 + i * 0.35
				d.MoveLockUntil = os.clock() + (i - 1) * 0.35 -- (not all at the same moment)
				table.insert(r.Mobs, m)
				local target = players[(i - 1) % math.max(1, #players) + 1]
				if target then
					DinoService.Hunt(m, target)
				end
			end
		end
	end
	if r.Mobs[1] then
		r.Mobs[#r.Mobs]:SetAttribute("RoarAt", workspace:GetServerTimeNow() + 0.4)
	end
	publish(r)
	tell("RaidWave", r, { Room = r.Stage + 1, Group = r.Group })
end

local function begin(r: Raid)
	r.State, r.Group, r.EmptySince = "Fight", 0, nil
	r.NextAt = os.clock() + 0.9
	publish(r)
	tell("RaidStart", r, { Room = r.Stage + 1, Level = r.Level })
end

local function clearedRoom(r: Raid)
	table.clear(r.Mobs)
	r.Stage += 1
	r.State = if r.Stage >= 3 then "Open" else "Rest"
	-- a breather: something to eat at the stairs
	local rest = r.Info.Rest[r.Stage]
	if rest then
		Run.Drop("CookedS", rest.Position, 1)
	end
	moveGate(r, r.Stage + 1, true)
	publish(r)
end

local function win(r: Raid)
	r.State = "Done"
	r.BackAt = Run.Nights + Config.RaidBack
	publish(r)
	r.Chest:SetAttribute("Open", true)
	if r.Pin then
		MapPinService.Remove(r.Pin)
		r.Pin = nil
	end
	Run.Stats.Raids += 1
	local ring = r.Info.Ring
	local pos = r.Info.Chest.Position + r.Info.CFrame.LookVector * 7 + Vector3.new(0, 1, 0)
	local Gather = require(Services.Survival.Gather)
	local here = near(r, 62)
	for _, p in here do
		local card = nil
		if math.random() < Config.RaidGun[ring] then
			local gun = Run.GiveGun(p, Config.Guns[ring])
			card = if gun then { Item = gun, Name = Weapons.List[gun].Name, Title = "NEW GUN!" } else nil
		end
		card = card or Gather.Prize(p, ring) or { Title = "YOU WIN!" }
		card.Coins, card.Color = Config.Pay.Raid * ring, r.Def.Color
		Run.Bank(p, card.Coins)
		Net.Get("Run"):FireClient(p, "Prize", card)
	end
	Run.Drop("Scrap", pos, Config.RaidScrap[ring])
	Run.Drop("Amber", pos, Config.RaidAmber[ring])
	Run.Drop("CookedM", pos, 2)
	if r.Info.Id == "Lab" then
		for _ = 1, math.max(1, #here) do
			Run.Drop("DNA", pos, 1, Config.DinoTurns[ring])
		end
	end
	tell("RaidWon", r)
end

-- called twice a second
function Raids.Step()
	local t = os.clock()
	for _, r in list do
		if r.State == "Done" then
			continue
		end
		if r.State == "Ready" or r.State == "Rest" then
			-- somebody steps onto the next floor (on the stairs doesn't count yet)
			for _, p in near(r, 52) do
				local root = Run.Root(p)
				local o = root and r.Info.CFrame:PointToObjectSpace(root.Position)
				if root and r.Fort.Zone(root.Position) == r.Stage + 1 and (r.Stage > 0 or o.Z > -31) and not p:GetAttribute("DinoSpecies") then
					begin(r)
					break
				end
			end
			if r.State == "Rest" and #near(r, Config.RaidResetStuds) == 0 and shown == r then
				shown = nil
				ReplicatedStorage:SetAttribute("Run_Raid", nil)
			end
			continue
		end
		if r.State == "Open" then
			for _, p in near(r, 62) do
				local root = Run.Root(p)
				if root and (root.Position - r.Info.Chest.Position).Magnitude < 8 then
					win(r)
					break
				end
			end
			continue
		end
		local here = near(r, Config.RaidResetStuds)
		if #here == 0 then
			r.EmptySince = r.EmptySince or t
			if t - (r.EmptySince :: number) > 5 then
				clearMobs(r)
				r.State = if r.Stage == 0 then "Ready" else "Rest"
				if shown == r then
					shown = nil
					ReplicatedStorage:SetAttribute("Run_Raid", nil)
				end
				r.Info.Model:SetAttribute("RaidState", r.State)
				tell("RaidLost", r)
			end
			continue
		end
		r.EmptySince = nil
		local left = living(r)
		-- keep them on somebody
		for _, m in r.Mobs do
			local d = DinoService.Get(m)
			if d and not d.Dead and (not d.Target or not DinoService.ValidTarget(d.Target, d)) then
				local best, bd = nil, math.huge
				for _, p in here do
					local root = Run.Root(p)
					local dist = root and (root.Position - d.Root.Position).Magnitude or math.huge
					if dist < bd and DinoService.ValidTarget(p, d) then
						best, bd = p, dist
					end
				end
				if best then
					DinoService.Hunt(m, best)
				end
			end
		end
		local groups = r.Def.Rooms[r.Stage + 1]
		if t > r.NextAt then
			if r.Group == 0 or (left <= 1 and r.Group < #groups) then
				spawnGroup(r)
				r.NextAt = t + 2.5
				left = living(r)
			elseif left == 0 and r.Group >= #groups then
				clearedRoom(r)
				continue
			end
		end
		local total = left + waiting(r)
		if shown == r and total ~= ReplicatedStorage:GetAttribute("Run_RaidLeft") then
			ReplicatedStorage:SetAttribute("Run_RaidLeft", total)
		end
	end
end

-- in a raid building the dark can't get you (the Stalker waits outside)
function Raids.Within(pos: Vector3): boolean
	for _, r in list do
		if r.State ~= "Done" and r.Fort.RoomAt(pos) > 0 then
			return true
		end
	end
	return false
end

local function freshChest(r: Raid)
	if r.Chest then
		r.Chest:Destroy()
	end
	r.Chest = makeChest(r.Info.Model, r.Info.Chest, "Raid")
	r.Chest:AddTag("RunChest")
	r.Chest:SetAttribute("Raid", true)
end

-- a beaten building fills up again after some nights
function Raids.Dawn()
	for _, r in list do
		if r.State == "Done" and Run.Nights >= r.BackAt and #near(r, 90) == 0 then
			r.Level = math.min(3, r.Level + 1)
			r.Stage, r.Group, r.State = 0, 0, "Ready"
			for i = 2, 4 do
				moveGate(r, i, false)
			end
			freshChest(r)
			publish(r)
			tell("RaidBack", r, { Level = r.Level })
		end
	end
	Raids.Reveal(Run.Open())
end

function Raids.Setup(run: any, landmarks: { any }, chestMaker: (Instance, CFrame, string) -> Model)
	Run, makeChest = run, chestMaker
	Raids.Clear()
	local RunForts = require(ServerStorage.Build.Run.RunForts)
	for i, info in landmarks do
		info.Model:SetAttribute("Index", i)
		info.Model:SetAttribute("Origin", info.CFrame)
		info.Model:AddTag("RunLandmark")
		local fort = RunForts.Fort(info.CFrame, info.Floors)
		local r = {
			Info = info, Def = Config.Raids[info.Id], State = "Ready", Stage = 0, Group = 0, Mobs = {}, Fort = fort,
			Pin = nil, NextAt = 0, EmptySince = nil, Level = 1, BackAt = 0,
		} :: any
		freshChest(r)
		list[i] = r
		publish(r)
	end
end

-- the ones the fog has let go of get a pin on the compass
function Raids.Reveal(open: number)
	for _, r in list do
		if not r.Pin and r.State ~= "Done" and (r.Info.CFrame.Position * FLAT).Magnitude < open then
			r.Pin = MapPinService.Add("Boss", r.Info.CFrame.Position, { Label = r.Def.Name, Color = r.Def.Color })
		end
	end
end

-- for tests
function Raids.Get(id: string): Raid?
	for _, r in list do
		if r.Info.Id == id then
			return r
		end
	end
	return nil
end
function Raids.All(): { Raid }
	return list
end

function Raids.Clear()
	for _, r in list do
		clearMobs(r)
		if r.Pin then
			MapPinService.Remove(r.Pin)
		end
	end
	table.clear(list)
	shown = nil
	ReplicatedStorage:SetAttribute("Run_Raid", nil)
end

return Raids