-- Survival/Loose (v174): real things lying around: logs, amber, junk, meat, claws, seeds, batteries.
--   * TAKE one into your sack, or DRAG it by hand (the client moves it while the server lets it)
--   * DROP takes the last one out of the sack again. Close to the campfire or the grinder it flies right in
--   * anything that burns and touches the fire is fuel; anything the grinder can eat turns into scrap
--   * v175: raw meat at the fire is cooked and hops out again; EAT eats something cooked
--   * a dropped seed plants itself and grows into a tree
--   * v180: gear is a real thing too (Modules/RunGear): EQUIP puts it on and what you had falls out, or drag it to a
--     friend. What creatures drop fades away when nobody wants it, so the camp stays tidy
-- A thing that lies still is anchored and lets you walk through it, so a messy camp costs nothing.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local RunGear = require(Shared.Modules.RunGear)
local RunItems = require(Shared.Modules.RunItems)
local WorldShape = require(Shared.Modules.WorldShape)
local DownedService = require(ServerScriptService.Server.Services.DownedService)

local Loose = {}

local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()
local Run: any
local folder: Folder
type Thing = { Kind: string, Root: BasePart, At: number, Held: Player?, Still: number, Moving: boolean, Fade: boolean }
local things: { [Model]: Thing } = {}
local count = 0
local holding: { [Player]: Model } = {}
local lastFull = 0

local function tell(player: Player, kind: string, data: any?)
	Net.Get("Run"):FireClient(player, kind, data or {})
end
local function all(kind: string, data: any?)
	Net.Get("Run"):FireAllClients(kind, data or {})
end

local function remove(m: Model)
	local t = things[m]
	if t then
		things[m] = nil
		count -= 1
		if t.Held then
			holding[t.Held] = nil
		end
	end
	m:Destroy()
end

local function rest(t: Thing)
	t.Moving = false
	t.Root.AssemblyLinearVelocity = Vector3.zero
	t.Root.Anchored = true
	t.Root.CanCollide = false
end

local function wake(t: Thing)
	t.Moving, t.Still = true, 0
	t.Root.Anchored = false
end

local function makeRoom()
	-- too many: the oldest one far from everybody goes
	local best, bestScore = nil, -math.huge
	for m, t in things do
		if not t.Held then
			local near = math.huge
			for _, p in Run.Alive() do
				local r = Run.Root(p)
				if r then
					near = math.min(near, (r.Position - t.Root.Position).Magnitude)
				end
			end
			local score = (os.clock() - t.At) + (if near > 70 then 1000 else 0) - (if RunGear.Def(t.Kind) or t.Kind == "Serum" then 1e6 else 0)
			if score > bestScore then
				best, bestScore = m, score
			end
		end
	end
	if best then
		remove(best)
	end
end

function Loose.Spawn(kind: string, cf: CFrame, velocity: Vector3?): Model
	if count >= Config.ItemsMax then
		makeRoom()
	end
	local m = RunItems.Build(kind)
	m:PivotTo(cf)
	local root = m.PrimaryPart :: BasePart
	local t: Thing = { Kind = kind, Root = root, At = os.clock(), Held = nil, Still = 0, Moving = velocity ~= nil, Fade = Config.Items[kind].Trade == true }
	root.Anchored = velocity == nil
	root.CanCollide = velocity ~= nil
	CollectionService:AddTag(m, "RunItem")
	if RunGear.Def(kind) or kind == "Serum" then
		CollectionService:AddTag(m, "RunGear") -- (the client puts a beam of light on it)
	end
	m.Parent = folder
	if velocity then
		root:SetNetworkOwner(nil)
		root.AssemblyLinearVelocity = velocity
		root.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6), rng:NextNumber(-6, 6))
	end
	things[m] = t
	count += 1
	return m
end

-- lies on the ground from the start
function Loose.Place(kind: string, x: number, z: number)
	local m = Loose.Spawn(kind, CFrame.new(x, WorldShape.Height(x, z) + 0.75, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), if kind == "Battery" then math.pi / 2 else 0))
	local at, box = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() + Vector3.new(0, WorldShape.Height(x, z) - (at.Position.Y - box.Y / 2), 0))
end

-- some thing from a lost house (ring 1 = small stuff, ring 3 = washing machines and car engines)
function Loose.Junk(ring: number): string
	local list = Config.Junk[math.clamp(ring, 1, #Config.Junk)]
	local total = 0
	for _, w in list do
		total += w
	end
	local roll = rng:NextNumber() * total
	for id, w in list do
		roll -= w
		if roll <= 0 then
			return id
		end
	end
	return "Pan"
end

-- hops out of a tree, a rock, a chest
function Loose.Burst(kind: string, n: number, pos: Vector3, power: number?)
	local k = power or 1
	local a0 = rng:NextNumber(0, math.pi * 2)
	for i = 1, n do
		local a = a0 + i / n * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		Loose.Spawn(kind, CFrame.new(pos + dir * 1.6 + Vector3.new(0, 1.5 + i * 0.3, 0)) * CFrame.Angles(0, a, 0), dir * rng:NextNumber(7, 11) * k + Vector3.new(0, rng:NextNumber(24, 32) * k, 0))
	end
end

-- The two machines ---------------------------------------------------------------------------------------------

local MOUTH = { Fire = Vector3.new(0, 24, 0), Grinder = Config.Grinder.Pos + Vector3.new(0, 26, 0) }
Loose.Mouth = MOUTH

local function feed(where: string, kind: string, from: Vector3, player: Player?): boolean
	local def = Config.Items[kind]
	if where == "Fire" then
		if def.Cook then
			-- the meat sizzles for a moment, then hops out on the side it came from
			local to = from * FLAT
			to = if to.Magnitude > 0.5 then to.Unit else Vector3.xAxis
			local token = Run.Token
			all("Cook", { Kind = kind, From = from, To = MOUTH.Fire, Seconds = Config.CookSeconds, By = player and player.UserId })
			task.delay(Config.CookSeconds, function()
				if Run.Token == token then
					Loose.Spawn(def.Cook, CFrame.new(MOUTH.Fire + to * 3), to * 9 + Vector3.new(0, 22, 0))
				end
			end)
			return true
		end
		if not def.Fire then
			return false
		end
		if Run.FireFull() then
			if player and os.clock() - lastFull > 1.5 then
				lastFull = os.clock()
				tell(player, "FireFull")
			end
			return false
		end
		all("Toss", { Kind = kind, From = from, To = MOUTH.Fire, Where = where, N = def.Fire, By = player and player.UserId })
		Run.AddFuel(def.Fire * Config.Heat * (player and Run.Class(player).Fuel or 1))
	else
		if not def.Scrap then
			return false
		end
		all("Toss", { Kind = kind, From = from, To = MOUTH.Grinder, Where = where, N = def.Scrap, By = player and player.UserId })
		-- (an engineer gets more out of it: the halves are kept until they make a whole bolt)
		local n = def.Scrap * (player and Run.Class(player).Bolts or 1)
		if player then
			local p = Run.P(player)
			n += p.HalfBolt or 0
			p.HalfBolt = n % 1
		end
		Run.AddGears(math.floor(n))
	end
	return true
end

-- the machine this position belongs to, for a thing of this kind
local function machineAt(pos: Vector3, kind: string, reach: string): string?
	local def = Config.Items[kind]
	local fire = (pos * FLAT).Magnitude - (Config.Fire :: any)[reach]
	local grind = ((pos - Config.Grinder.Pos) * FLAT).Magnitude - (Config.Grinder :: any)[reach]
	local best: string? = nil
	if (def.Fire or def.Cook) and fire < 0 then
		best = "Fire"
	end
	if def.Scrap and grind < 0 and (best == nil or grind < fire) then
		best = "Grinder"
	end
	return best
end

-- Seeds --------------------------------------------------------------------------------------------------------

local function plant(player: Player, pos: Vector3): boolean
	if Run.Plant(pos) then
		all("Planted", { Pos = pos, By = player.UserId })
		return true
	end
	tell(player, "NoPlant")
	return false
end

-- What players do ------------------------------------------------------------------------------------------------

local function free(player: Player): BasePart?
	if Run.State ~= "Play" or DownedService.IsDowned(player) or Run.P(player).Dead or player:GetAttribute("DinoSpecies") then
		return nil
	end
	return Run.Root(player)
end

function Loose.Room(player: Player): number
	local p = Run.P(player)
	return Config.Sacks[p.SackTier] - #p.Sack
end

function Loose.Grab(player: Player, m: any)
	local root = free(player)
	local t = typeof(m) == "Instance" and things[m :: any]
	if not root or not t or t.Held or holding[player] or (t.Root.Position - root.Position).Magnitude > 19 then
		return
	end
	t.Held = player
	holding[player] = m
	wake(t)
	t.Root.CanCollide = false
	t.Root:SetNetworkOwner(player)
	m:SetAttribute("Held", player.UserId)
end

function Loose.LetGo(player: Player)
	local m = holding[player]
	local t = m and things[m]
	holding[player] = nil
	if not t then
		return
	end
	t.Held = nil
	m:SetAttribute("Held", nil)
	local at = t.Root.Position
	if t.Kind == "Seed" and plant(player, at) then
		remove(m)
		return
	end
	-- (never let go of something inside the ground)
	local ground = WorldShape.Height(at.X, at.Z)
	if at.Y < ground + 0.8 then
		t.Root.CFrame = CFrame.new(at.X, ground + 1, at.Z) * t.Root.CFrame.Rotation
	end
	t.Root:SetNetworkOwner(nil)
	t.Root.CanCollide = true
	local v = t.Root.AssemblyLinearVelocity
	if v.Magnitude > 45 then
		t.Root.AssemblyLinearVelocity = v.Unit * 45
	end
	t.Still, t.At = 0, os.clock()
end

function Loose.Take(player: Player, m: any)
	local root = free(player)
	local t = typeof(m) == "Instance" and things[m :: any]
	if not root or not t or (t.Held and t.Held ~= player) or (t.Root.Position - root.Position).Magnitude > 19 then
		return
	end
	local pos = t.Root.Position
	if t.Kind == "Battery" then
		Run.AddBattery(player)
	elseif t.Kind == "Serum" then
		Run.AddSerum(player, 1)
	else
		if Loose.Room(player) <= 0 then
			tell(player, "Full")
			return
		end
		table.insert(Run.P(player).Sack, t.Kind)
		Run.PublishPlayer(player)
	end
	remove(m)
	tell(player, "Got", { Kind = t.Kind, Pos = pos, N = 1 })
end

-- v180: put on what lies there. The old one falls out right where the new one was, for somebody else
function Loose.Equip(player: Player, m: any)
	local root = free(player)
	local t = typeof(m) == "Instance" and things[m :: any]
	if not root or not t or not RunGear.Def(t.Kind) or (t.Held and t.Held ~= player) or (t.Root.Position - root.Position).Magnitude > 19 then
		return
	end
	local kind, pos = t.Kind, t.Root.Position
	local ok, old, why = Run.Equip(player, kind)
	if not ok then
		tell(player, "HaveBetter", { Text = why })
		return
	end
	remove(m)
	if old then
		local away = (pos - root.Position) * FLAT
		away = if away.Magnitude > 0.5 then away.Unit else root.CFrame.LookVector
		Loose.Spawn(old, CFrame.new(pos + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), away * 6 + Vector3.new(0, 17, 0))
	end
	tell(player, "Equipped", { Kind = kind, Old = old, Pos = pos })
end

-- something cooked: from the ground or your hands (m), else the last bite in your sack
function Loose.Eat(player: Player, m: any)
	local root = free(player)
	if not root then
		return
	end
	local kind: string
	local pos = root.Position
	local t = typeof(m) == "Instance" and things[m :: any]
	local sack = Run.P(player).Sack
	local at: number? = nil
	if t then
		if (t.Held and t.Held ~= player) or (t.Root.Position - root.Position).Magnitude > 19 then
			return
		end
		kind, pos = t.Kind, t.Root.Position
	else
		for i = #sack, 1, -1 do
			if Config.Items[sack[i]].Food then
				at = i
				break
			end
		end
		if not at then
			return
		end
		kind = sack[at]
	end
	local food = Config.Items[kind].Food
	if not food then
		return
	end
	if not Run.Eat(player, food * Config.FoodUnit * (if Run.Has.Pot then Config.Builds.Pot.Food else 1)) then
		return -- (not hungry: keep it)
	end
	if t then
		remove(m)
	else
		table.remove(sack, at)
		Run.PublishPlayer(player)
	end
	tell(player, "Ate", { Kind = kind, Pos = pos, N = food })
end

-- all the raw meat out of the sack into the fire (v176: one key at the campfire)
function Loose.Cook(player: Player)
	local root = free(player)
	if not root or (root.Position * FLAT).Magnitude > Config.CookStuds + 2 then
		return
	end
	local sack = Run.P(player).Sack
	local n = 0
	for i = #sack, 1, -1 do
		local kind = sack[i]
		if Config.Items[kind].Cook then
			table.remove(sack, i)
			task.delay(n * 0.22, feed, "Fire", kind, root.Position + Vector3.new(0, 1.5, 0), player)
			n += 1
		end
	end
	if n > 0 then
		Run.PublishPlayer(player)
	end
end

-- the trader's price: claws out of the sack
function Loose.Pay(player: Player, kind: string, n: number): boolean
	local sack = Run.P(player).Sack
	local have = 0
	for _, k in sack do
		if k == kind then
			have += 1
		end
	end
	if have < n then
		return false
	end
	for i = #sack, 1, -1 do
		if n > 0 and sack[i] == kind then
			table.remove(sack, i)
			n -= 1
		end
	end
	Run.PublishPlayer(player)
	return true
end

-- one thing out of the sack: the last one, or the last of a kind. Next to the fire or the grinder: the last one
-- that goes in there
function Loose.Drop(player: Player, kind: any)
	local root = free(player)
	if not root then
		return
	end
	if holding[player] then
		Loose.LetGo(player)
		return
	end
	local sack = Run.P(player).Sack
	local i = #sack
	if type(kind) == "string" then
		while i > 0 and sack[i] ~= kind do
			i -= 1
		end
	else
		for k = #sack, 1, -1 do
			if not RunGear.Def(sack[k]) and machineAt(root.Position, sack[k], "Drop") then
				i = k
				break
			end
		end
	end
	local id = sack[i]
	if not id then
		return
	end
	local front = root.CFrame * CFrame.new(0, 0.6, -3.4)
	local where = not RunGear.Def(id) and machineAt(root.Position, id, "Drop") -- (gear only goes in when you drag it in)
	if where then
		if not feed(where, id, front.Position, player) then
			return -- (the machine is full: keep it)
		end
	elseif id == "Seed" then
		if not plant(player, root.CFrame * Vector3.new(0, 0, -6)) then
			return
		end
	else
		Loose.Spawn(id, front, root.CFrame.LookVector * 11 + Vector3.new(0, 9, 0))
	end
	table.remove(sack, i)
	Run.PublishPlayer(player)
end

-- everything out at once (you were knocked out)
function Loose.Spill(player: Player, pos: Vector3)
	if holding[player] then
		Loose.LetGo(player)
	end
	local sack = Run.P(player).Sack
	for _, kind in sack do
		Loose.Burst(kind, 1, pos, 0.8)
	end
	table.clear(sack)
	Run.PublishPlayer(player)
end

-- five times a second
function Loose.Step(dt: number)
	local now = os.clock()
	for m, t in things do
		local root = t.Root
		if not root.Parent or root.Position.Y < -40 then
			remove(m)
			continue
		end
		local pos = root.Position
		local who = t.Held
		if who then
			local r = who.Parent and free(who)
			if not r or (r.Position - pos).Magnitude > 34 then
				Loose.LetGo(who)
				if not who.Parent then
					holding[who] = nil
				end
				continue
			end
		end
		if t.Fade and not who and now - t.At > Config.DropFade then
			remove(m)
			continue
		end
		if t.Held == nil and now - t.At < 3 and Run.IntoCrate(t.Kind, pos) then -- (let go over a crate: it goes in)
			remove(m)
			continue
		end
		local where = machineAt(pos, t.Kind, "Zone")
		if where and (who or now - t.At > 0.5) then
			if feed(where, t.Kind, pos, who) then
				remove(m)
				continue
			end
		end
		if t.Moving and not who then
			if root.AssemblyLinearVelocity.Magnitude < 1 and now - t.At > 0.4 then
				t.Still += dt
				if t.Still > 0.35 then
					rest(t)
				end
			else
				t.Still = 0
				if now - t.At > 9 then
					rest(t) -- (rolling forever)
				end
			end
		end
	end
end

-- is one of these lying close to this place?
function Loose.Near(kind: string, pos: Vector3, studs: number): boolean
	for _, t in things do
		if t.Kind == kind and t.Root.Parent and (t.Root.Position - pos).Magnitude < studs then
			return true
		end
	end
	return false
end

function Loose.Setup(run: any)
	Run = run
	folder = workspace:FindFirstChild("RunItems") or Instance.new("Folder")
	folder.Name = "RunItems"
	folder.Parent = workspace
	Loose.Clear()
end

function Loose.Clear()
	for m in things do
		m:Destroy()
	end
	table.clear(things)
	table.clear(holding)
	count = 0
end

function Loose.All(): { [Model]: Thing }
	return things
end

return Loose
