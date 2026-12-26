-- Survival/Raids (v177): the raid buildings (Build/Run/RunForts, RunHalls). v180: every raid is its own building with its
-- own job to do (Survival/RaidGoals).
--   * walk in and it wakes up: the pack comes out of the dark doorways, and a line on the screen says what to do
--   * do it and the vault opens: walk up to the chest and real things fall out for everybody who is there
--   * everybody gone? The pack goes back to sleep, what you had finished stays finished
--   * a beaten building sleeps for 20 minutes (a clock over the door), then it is full again, one level harder
-- How they fight: Survival/Fighters. Who lives where: Config.Survival.Raids.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local Services = ServerScriptService.Server.Services
local DinoService = require(Services.DinoService)
local MapPinService = require(Services.MapPinService)
local RaidGoals = require(script.Parent.RaidGoals)

local Raids = {}

-- State: Ready (nobody came yet), Fight, Rest (everybody left), Open (the vault), Done (sleeps until BackAt)
export type Raid = {
	Info: any, Def: any, State: string, Phase: number, Mobs: { Model }, Chest: Model, Fort: any, Goal: any, Things: Instance,
	Pin: string?, NextAt: number, EmptySince: number?, Level: number, BackAt: number, Begun: boolean,
	Sent: { [number]: number }, Turn: number, Clock: any,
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

-- the line on the screen: Run_Raid (which), Run_RaidState, and what to do: Run_RaidIcon / Run_RaidText / Run_RaidN / Run_RaidOf
local shown: Raid? = nil
local function hide(r: Raid)
	if shown == r then
		shown = nil
		ReplicatedStorage:SetAttribute("Run_Raid", nil)
	end
end
local function publish(r: Raid)
	r.Info.Model:SetAttribute("RaidState", r.State)
	if r.State == "Fight" or r.State == "Open" then
		shown = r
		ReplicatedStorage:SetAttribute("Run_Raid", r.Info.Id)
		ReplicatedStorage:SetAttribute("Run_RaidIndex", r.Info.Index)
		ReplicatedStorage:SetAttribute("Run_RaidState", r.State)
	else
		hide(r)
	end
end
local function goalLine(r: Raid, icon: string, text: string, n: number, of: number)
	if shown == r then
		ReplicatedStorage:SetAttribute("Run_RaidIcon", icon)
		ReplicatedStorage:SetAttribute("Run_RaidText", text)
		ReplicatedStorage:SetAttribute("Run_RaidN", n)
		ReplicatedStorage:SetAttribute("Run_RaidOf", of)
	end
end

-- a gate slides up into the wall over it (or comes down again)
local function moveGate(r: Raid, key: any, open: boolean)
	local g = r.Info.Gates[key] :: Model?
	if not g or (g:GetAttribute("Open") == true) == open then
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
		tell("Gate", r, { Pos = home.Position, Vault = key == "Vault" })
	end
end

-- one of the pack, out of a door (den) or right there
local function spawnOne(r: Raid, species: string, pos: Vector3, health: number, bite: number, group: any?, index: number?): (Model?, any)
	local m = Run.SpawnDino(species, pos, {
		Group = group, Index = index, Floor = true,
		Health = Config.RaidHealth[r.Info.Ring] * (1 + 0.35 * (r.Level - 1)) * health,
		Bite = Config.RaidBite[r.Info.Ring] * (1 + 0.15 * (r.Level - 1)) * bite,
	})
	local d = m and DinoService.Get(m) :: any
	if m and d then
		m:SetAttribute("Raid", r.Info.Index)
		d.Fort = r.Fort
		table.insert(r.Mobs, m)
	end
	return m, d
end

-- the next group comes out of the doors of a room
local function send(r: Raid, room: number)
	local dens = r.Info.Dens[math.min(room, #r.Info.Dens)]
	local groups = r.Def.Rooms[math.min(room, #r.Def.Rooms)]
	r.Sent[room] = (r.Sent[room] or 0) + 1
	r.Turn += 1
	local group = groups[(r.Sent[room] - 1) % #groups + 1]
	local players = near(r, 62)
	local more = math.max(0, #players - 1)
	local pack, i = {}, 0
	for species, n in group do
		-- one more of the small ones for every second extra player
		local extra = if (Config.Fight.Kinds[species] or {}).Role ~= "Tank" and i == 0 then math.floor(more / 2 + 0.5) else 0
		for _ = 1, n + extra do
			i += 1
			if living(r) >= Config.RaidMost then
				break
			end
			local den = dens[(i + r.Turn) % #dens + 1]
			local side = (r.Info.CFrame.RightVector * FLAT).Unit * (((i - 1) // #dens) % 3 * 2 - 2)
			local m, d = spawnOne(r, species, den.From + side * 0.6, 1, 1, pack, i)
			if m and d then
				d.Leave, d.LeaveBy = den.To + side, os.clock() + 3 + i * 0.35
				d.MoveLockUntil = os.clock() + (i - 1) * 0.35 -- (not all at the same moment)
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
	tell("RaidWave", r, { Group = r.Turn })
end

local function wake(r: Raid)
	local first = not r.Begun
	r.State, r.EmptySince = "Fight", nil
	r.NextAt = os.clock() + 1.6
	if first then
		r.Begun = true
		r.Goal.Begin(r)
	end
	publish(r)
	tell("RaidStart", r, { Level = r.Level, First = first })
end

local function win(r: Raid)
	r.State = "Done"
	r.BackAt = os.clock() + Config.RaidCooldown
	publish(r)
	r.Chest:SetAttribute("Open", true)
	if r.Pin then
		MapPinService.Remove(r.Pin)
		r.Pin = nil
	end
	Run.Stats.Raids += 1
	local ring = r.Info.Ring
	local pos = (r.Info.Chest * CFrame.new(0, 2.5, -4)).Position
	local Gather = require(Services.Survival.Gather)
	local here = near(r, 62)
	-- v180: everything falls out of the chest as a real thing, one piece of gear for everybody. Equip it, or give it away
	local taken = {}
	for _, p in here do
		local kind = if math.random() < Config.RaidGun[ring] then `Gun:{Run.NewGun(p, Config.Guns[ring])}:1` else Gather.Upgrade(ring + 1, taken)
		Run.Drop(kind or `Gun:{Run.NewGun(p, Config.Guns[ring])}:1`, pos, 1)
		local coins = Config.Pay.Raid * ring
		Run.Bank(p, coins)
		Net.Get("Run"):FireClient(p, "Prize", { Title = "YOU WIN!", Name = "Grab the loot!", Coins = coins, Color = r.Def.Color })
	end
	Run.Drop("Scrap", pos, Config.RaidScrap[ring])
	Run.Drop("Amber", pos, Config.RaidAmber[ring])
	Run.Drop("CookedM", pos, 1)
	if r.Info.Id == "Lab" then -- (a serum for everybody: keep it and drink it whenever you want)
		Run.Drop("Serum", pos, math.max(1, #here))
	end
	tell("RaidWon", r)
end

-- the clock over the door of a building that sleeps
local function clockAt(r: Raid): any
	local p = Instance.new("Part")
	p.Name = "RaidClock"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.one
	p.CFrame = r.Info.CFrame * CFrame.new(0, 9, -48)
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromScale(13, 5)
	b.MaxDistance, b.LightInfluence = 260, 0
	b.Enabled = false
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.TextScaled = true
	l.FontFace = require(Shared.Config.Game).Theme.Title
	l.TextColor3 = Color3.fromRGB(255, 226, 150)
	l.TextStrokeTransparency = 0.3
	l.Parent = b
	b.Parent = p
	p.Parent = r.Info.Model
	return { Gui = b, Label = l, Last = -1 }
end

local function freshChest(r: Raid)
	if r.Chest then
		r.Chest:Destroy()
	end
	r.Chest = makeChest(r.Info.Model, r.Info.Chest, "Raid")
	r.Chest:AddTag("RunChest")
	r.Chest:SetAttribute("Raid", true)
end

-- full again: everything as it was, one level harder
local function comeBack(r: Raid)
	r.Level = math.min(3, r.Level + 1)
	r.State, r.Begun, r.Phase = "Ready", false, 0
	table.clear(r.Sent)
	for key in r.Info.Gates do
		moveGate(r, key, false)
	end
	r.Things:ClearAllChildren()
	freshChest(r)
	r.Clock.Gui.Enabled = false
	publish(r)
	tell("RaidBack", r, { Level = r.Level })
	Raids.Reveal(Run.Open())
end

-- v181: a run that goes on on a new server: this level, and beaten for so many seconds more (0 = not beaten)
function Raids.Sleep(r: Raid, level: number, seconds: number)
	r.Level = level
	if seconds > 0 then
		r.State, r.BackAt = "Done", os.clock() + seconds
		r.Chest:SetAttribute("Open", true)
		publish(r)
	end
end

local last = os.clock()
-- called twice a second
function Raids.Step()
	local t = os.clock()
	local dt = math.min(1.5, t - last)
	last = t
	for _, r in list do
		if r.State == "Done" then
			local left = math.max(0, math.ceil(r.BackAt - t))
			if left ~= r.Clock.Last then
				r.Clock.Last = left
				r.Clock.Gui.Enabled = true
				r.Clock.Label.Text = `BACK IN\n{left // 60}:{string.format("%02d", left % 60)}`
			end
			if left <= 0 and #near(r, 90) == 0 then
				comeBack(r)
			end
			continue
		end
		if r.State == "Ready" or r.State == "Rest" then
			for _, p in near(r, 60) do
				local root = Run.Root(p)
				if root and r.Fort.RoomAt(root.Position) > 0 and (r.State == "Rest" or not p:GetAttribute("DinoSpecies")) then
					local o = r.Info.CFrame:PointToObjectSpace(root.Position)
					if o.Z > -33 then -- (a few steps inside, not just in the door)
						wake(r)
						break
					end
				end
			end
			continue
		end
		local here = near(r, Config.RaidResetStuds)
		if r.State == "Open" then
			for _, p in here do
				local root = Run.Root(p)
				if root and (root.Position - r.Info.Chest.Position).Magnitude < 8 then
					win(r)
					break
				end
			end
			if #here == 0 then
				hide(r)
			elseif shown ~= r then
				publish(r)
			end
			continue
		end
		if #here == 0 then
			r.EmptySince = r.EmptySince or t
			if t - (r.EmptySince :: number) > 5 then
				clearMobs(r)
				r.Goal.Pause(r)
				r.State = "Rest"
				publish(r)
				tell("RaidLost", r)
			end
			continue
		end
		r.EmptySince = nil
		-- keep them on somebody
		for i = #r.Mobs, 1, -1 do
			local m = r.Mobs[i]
			local d = DinoService.Get(m)
			if not m.Parent then
				table.remove(r.Mobs, i)
			elseif d and not d.Dead and (not d.Target or not DinoService.ValidTarget(d.Target, d)) then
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
		if r.Goal.Step(r, here, t, dt) then
			if r.Goal.Stop then
				r.Goal.Stop(r)
			end
			r.State = "Open"
			moveGate(r, "Vault", true)
			publish(r)
			tell("RaidOpen", r, { Pos = r.Info.Chest.Position })
			-- (those who are left have seen enough)
			for _, m in r.Mobs do
				if m.Parent and (m:GetAttribute("Health") or 0) > 0 then
					task.delay(math.random() * 2, DinoService.Despawn, m)
				end
			end
			table.clear(r.Mobs)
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

function Raids.Setup(run: any, landmarks: { any }, chestMaker: (Instance, CFrame, string) -> Model)
	Run, makeChest = run, chestMaker
	Raids.Clear()
	RaidGoals.Setup({
		Run = run, Living = living, Send = send, Goal = goalLine,
		Say = function(r, kind, data)
			tell(kind, r, data)
		end,
		Near = function(r)
			return near(r, 62)
		end,
		Open = function(r, key)
			moveGate(r, key, true)
		end,
		Spawn = function(r, species, pos, health, bite)
			local m, d = spawnOne(r, species, pos, health, bite)
			local target = near(r, 62)[1]
			if m and d and target then
				DinoService.Hunt(m, target)
				m:SetAttribute("RoarAt", workspace:GetServerTimeNow() + 0.4)
			end
			return m
		end,
	})
	local RunForts = require(ServerStorage.Build.Run.RunForts)
	for i, info in landmarks do
		info.Model:SetAttribute("Index", i)
		info.Model:SetAttribute("Origin", info.CFrame)
		info.Model:AddTag("RunLandmark")
		local things = Instance.new("Folder")
		things.Name = "Things"
		things.Parent = info.Model
		local r = {
			Info = info, Def = Config.Raids[info.Id], State = "Ready", Phase = 0, Mobs = {}, Fort = RunForts.Fort(info.Id, info.CFrame, info.Floors),
			Goal = RaidGoals[info.Id], Things = things, Begun = false, Sent = {}, Turn = 0,
			Pin = nil, NextAt = 0, EmptySince = nil, Level = 1, BackAt = 0,
		} :: any
		r.Clock = clockAt(r)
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
