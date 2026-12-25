-- Survival/Stalker (v171): the thing in the dark. It can't be killed, only kept away with light.
--   * stay out in the dark too long and it comes: first it only stands there and looks at you...
--   * ...then it runs. Get back into the light and it stops at the edge, roars and is gone.
--   * after a bite it holds back for a moment, so there is always a chance to get away
--   * v177: shine your flashlight at it and it freezes, shakes with its arms over its eyes, then turns round and
--     runs (that costs some battery). It comes every night now, and soon
--   * v178: when everybody stays in the light it walks round the edge of it and looks for somebody to step out. When
--     the fire is low it dares to come IN for one bite. And by day it sometimes stands far away between the trees
-- One at a time for the whole team; it goes for whoever has been in the dark the longest.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local WorldShape = require(Shared.Modules.WorldShape)
local Services = ServerScriptService.Server.Services
local DinoService = require(Services.DinoService)

local S = Config.Stalker
local Stalker = {}

local Run: any
local rng = Random.new()
local model: Model? = nil
local restUntil = 0
local prowlAt, glimpseAt = 0, math.huge
local wasNight, firstUntil = false, 0
local dark: { [Player]: number } = {} -- seconds in the dark

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local scared = false
local function vanish()
	local m = model
	model = nil
	restUntil = os.clock() + (if scared then S.RestScared else S.Rest) * (if Run and Run.RestK then Run.RestK() else 1)
	prowlAt = restUntil + rng:NextNumber(0.4, 1) * S.Prowl
	scared = false
	if m and m.Parent then
		DinoService.Despawn(m)
	end
	ReplicatedStorage:SetAttribute("Run_Stalker", nil)
end

-- the fire is so low that it dares to come in
local function lowFire(): boolean
	return not Run.Dark and Run.Fuel / Run.FuelMax() < S.LowFire
end

-- prowl = everybody is in the light: it starts at the edge
local function spawnFor(player: Player, prowl: boolean?)
	local root = Run.Root(player)
	if not root then
		return
	end
	if model then -- (only ever one)
		vanish()
	end
	-- out of the dark: away from the camp, a little to the side
	local out = flat(root.Position)
	out = if out.Magnitude > 1 then out.Unit else Vector3.new(0, 0, -1)
	local pos: Vector3? = nil
	for i = 0, 10 do
		local a = (if i % 2 == 0 then 1 else -1) * (0.35 + i * 0.22)
		local p = if prowl
			then CFrame.Angles(0, a, 0):VectorToWorldSpace(out) * (Run.LightRadius() + 34)
			else root.Position + CFrame.Angles(0, a, 0):VectorToWorldSpace(out) * S.Away
		if not Run.Lit(p) and WorldShape.CellAt(p.X, p.Z).Kind ~= "wall" then
			pos = p
			break
		end
	end
	if not pos then
		return
	end
	local m = DinoService.Spawn("Stalker", pos, {})
	if not m then
		return
	end
	m:SetAttribute("SafeUntil", math.huge) -- nothing hurts it
	m:SetAttribute("NoBar", true)
	m:SetAttribute("Power", 1)
	model = m
	ReplicatedStorage:SetAttribute("Run_Stalker", player.UserId)
	if prowl then
		Net.Get("Run"):FireAllClients("Prowl", { Pos = pos })
	else
		Net.Get("Run"):FireClient(player, "Stalked", { Pos = pos })
	end
	local d = DinoService.Get(m)
	local born = os.clock()
	local phase = "Watch"
	local phaseAt = born
	local beam, beamAt = 0, os.clock()
	local function go(name: string)
		phase, phaseAt = name, os.clock()
		m:SetAttribute("Stalk", name)
	end
	local from: Vector3? = nil -- (where the light came from: it runs the other way)
	local function fright(at: Vector3)
		scared, from = true, at
		Net.Get("Run"):FireAllClients("Scared", { Pos = d.Root.Position })
		go("Scared")
	end
	go(if prowl then "Prowl" else "Watch")
	local side = if rng:NextNumber() < 0.5 then 1 else -1
	d.Target = player
	d.Ghost = true
	-- it is quick on its feet right after it found you, then a little slower: you can outrun it into the light
	Run.Fire("StalkerNear", { Player = player })
	d.Brain = function(dd): boolean
		local r = Run.Root(player)
		local t = os.clock() - phaseAt
		if phase == "Scared" then -- stands there and shakes, looking at the light
			DinoService.Stop(dd)
			DinoService.Face(dd, from :: Vector3)
			if t > S.Scared then
				go("Gone")
			end
			return true
		elseif phase == "Gone" then
			local away = flat(dd.Root.Position - (from or Vector3.zero))
			DinoService.MoveTo(dd, dd.Root.Position + (if away.Magnitude > 1 then away.Unit else Vector3.xAxis) * 50, 33)
			if t > S.Flee then
				task.defer(function()
					if model == m then
						vanish()
					elseif m.Parent then
						DinoService.Despawn(m)
					end
				end)
			end
			return true
		end
		if not r or not DinoService.ValidTarget(player, dd) or os.clock() - born > 45 then
			go("Gone")
			return true
		end
		-- the flashlight right in its face
		local step = math.min(0.3, os.clock() - beamAt)
		beamAt = os.clock()
		local shining: Player? = nil
		for _, p in Run.Alive() do
			if Run.Shines(p, dd.Root.Position) then
				shining = p
			end
		end
		beam = if shining then beam + step else math.max(0, beam - step)
		if shining and beam > S.Flash then
			Run.P(shining).Battery = math.max(1, Run.P(shining).Battery - S.Cost)
			Run.PublishPlayer(shining)
			local lamp = Run.Root(shining)
			fright(if lamp then lamp.Position else r.Position)
			return true
		end
		local lit = Run.Lit(r.Position)
		if phase == "Prowl" then
			-- round and round, always just outside of the light
			for _, p in Run.Alive() do -- (somebody stepped out: it has a new favourite)
				local q = Run.Root(p)
				if q and not Run.Lit(q.Position) and flat(q.Position - dd.Root.Position).Magnitude < 90 then
					player = p
					dd.Target = p
					ReplicatedStorage:SetAttribute("Run_Stalker", p.UserId)
					go("Chase")
					return true
				end
			end
			local here = flat(dd.Root.Position)
			local angle = math.atan2(here.Z, here.X) + side * 0.35
			local far = Run.LightRadius() + 9
			if t > 3 and t % 4 < 1 then -- stops, looks in
				DinoService.Stop(dd)
				DinoService.Face(dd, r.Position)
			else
				DinoService.MoveTo(dd, Vector3.new(math.cos(angle) * far, dd.Root.Position.Y, math.sin(angle) * far), 12)
			end
			if t > 5 and lowFire() then
				m:SetAttribute("RoarAt", workspace:GetServerTimeNow())
				Net.Get("Run"):FireAllClients("Dare", { Pos = dd.Root.Position })
				go("Dare")
			elseif t > 15 then
				go("Gone")
			end
			return true
		elseif phase == "Dare" then
			-- one bite in the light of the weak fire (feed the fire or shine at it, and it runs)
			if not lowFire() or t > 9 then
				go("Gone")
				return true
			end
			local to = flat(r.Position - dd.Root.Position)
			if t < 1.1 then
				DinoService.Stop(dd)
				DinoService.Face(dd, r.Position)
			elseif to.Magnitude > 5.5 then
				DinoService.MoveTo(dd, r.Position, dd.Def.Speed.Run * S.Chase * 0.9)
			else
				DinoService.Stop(dd)
				DinoService.Face(dd, r.Position)
			end
			if t > 1.1 and DinoService.Bite(dd, player) then
				from = r.Position
				go("Gone")
			end
			return true
		end
		if (m:GetAttribute("ScaredUntil") or 0) > workspace:GetServerTimeNow() then
			fright(r.Position)
			return true
		end
		if phase == "Watch" then
			DinoService.Stop(dd)
			DinoService.Face(dd, r.Position)
			if t > 1 and not m:GetAttribute("RoarAt") then
				m:SetAttribute("RoarAt", workspace:GetServerTimeNow())
			end
			if t > S.Watch then
				go(if lit then "Edge" else "Chase")
			end
		elseif phase == "Chase" then
			if lit then
				go("Edge")
				m:SetAttribute("RoarAt", workspace:GetServerTimeNow())
				return true
			end
			dd.LastSeenTarget = os.clock()
			local to = flat(r.Position - dd.Root.Position)
			if to.Magnitude > 5.5 then
				local goal = r.Position
				DinoService.MoveTo(dd, goal, dd.Def.Speed.Run * S.Chase)
			else
				DinoService.Stop(dd)
				DinoService.Face(dd, r.Position)
			end
			if DinoService.Bite(dd, player) then
				go("Back")
			end
		elseif phase == "Back" then
			-- it lets go for a moment
			if t > 0.7 then
				local away = flat(dd.Root.Position - r.Position)
				DinoService.MoveTo(dd, dd.Root.Position + (if away.Magnitude > 1 then away.Unit else Vector3.xAxis) * 14, 12)
			end
			if t > 3.6 then
				go("Chase")
			end
		else -- Edge: it can't come in
			DinoService.Stop(dd)
			DinoService.Face(dd, r.Position)
			if not lit and t > 1.2 then
				go("Chase")
			elseif t > 3 then
				go("Gone")
			end
		end
		-- never into the light
		if Run.Lit(dd.Root.Position) and phase ~= "Gone" then
			go("Gone")
		end
		return true
	end
end

-- by day: it stands far away and looks at you. Come closer or look away for a moment, and it is gone
local function glimpse(player: Player)
	local root = Run.Root(player)
	if not root or model or Run.Lit(root.Position) then
		return
	end
	for _ = 1, 14 do
		local a = rng:NextNumber(0, math.pi * 2)
		local p = root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(S.GlimpseAway[1], S.GlimpseAway[2])
		if flat(p).Magnitude < Run.Open() - 4 and not Run.Lit(p) and WorldShape.CellAt(p.X, p.Z).Kind == "ground" then
			local m = DinoService.Spawn("Stalker", p, {})
			local d = m and DinoService.Get(m)
			if not m or not d then
				return
			end
			m:SetAttribute("SafeUntil", math.huge)
			m:SetAttribute("NoBar", true)
			m:SetAttribute("Stalk", "Watch")
			model = m
			d.Ghost = true
			local born, leave = os.clock(), nil :: number?
			Net.Get("Run"):FireClient(player, "Glimpse", { Pos = p })
			d.Brain = function(dd): boolean
				local r = Run.Root(player)
				local close = r and flat(r.Position - dd.Root.Position).Magnitude < 42
				if not leave and (not r or close or os.clock() - born > 6) then
					leave = os.clock()
					m:SetAttribute("Stalk", "Gone")
				end
				if leave then
					local away = if r then flat(dd.Root.Position - r.Position) else Vector3.xAxis
					DinoService.MoveTo(dd, dd.Root.Position + (if away.Magnitude > 1 then away.Unit else Vector3.xAxis) * 50, 36)
					if os.clock() - (leave :: number) > 2.4 then
						task.defer(function()
							if model == m then
								vanish()
							end
						end)
					end
				else
					DinoService.Stop(dd)
					DinoService.Face(dd, (r :: BasePart).Position)
				end
				return true
			end
			return
		end
	end
end

-- called twice a second
function Stalker.Step(dt: number)
	if Run.IsNight and not wasNight then
		prowlAt = os.clock() + S.Prowl * 0.8
		firstUntil = os.clock() + 40 -- (the first night: a while to breathe)
	end
	wasNight = Run.IsNight
	local worst: Player? = nil
	local most = 0
	for _, p in Run.Alive() do
		local root = Run.Root(p)
		local need = math.huge
		if root and not p:GetAttribute("DinoSpecies") then
			-- (v175: the fog is a wall now, so nobody is past it)
			if Run.IsNight and not Run.Lit(root.Position) then
				need = if Run.Dark then S.BlackoutSeconds else S.DarkSeconds * (if Run.Nights == 1 then S.FirstNight elseif Run.NightKind == "Big" then S.BigNight else 1)
			end
		end
		local had = dark[p] or 0
		if need == math.huge then
			had = math.max(0, had - dt * 3)
		else
			had += dt / need
		end
		dark[p] = math.min(had, 1.4)
		-- (0..1: the client's heartbeat and dark edges grow with it)
		local shown = math.round(math.min(had, 1) * 20) / 20
		if (p:GetAttribute("Run_Danger") or 0) ~= shown then
			p:SetAttribute("Run_Danger", shown)
		end
		if had >= 1 and had > most then
			worst, most = p, had
		end
	end
	for p in dark do
		if not p.Parent then
			dark[p] = nil
		end
	end
	if worst and not model and os.clock() > restUntil then
		spawnFor(worst)
	elseif Run.IsNight and not Run.Dark and not worst and not model and os.clock() > prowlAt then
		prowlAt = os.clock() + S.Prowl
		local list = Run.Alive()
		if #list > 0 and not (Run.Nights == 1 and os.clock() < firstUntil) then
			spawnFor(list[rng:NextInteger(1, #list)], true)
		end
	elseif not Run.IsNight and Run.Nights > 1 and not model then
		if glimpseAt == math.huge then
			glimpseAt = os.clock() + rng:NextNumber(S.Glimpse[1], S.Glimpse[2])
		elseif os.clock() > glimpseAt then
			glimpseAt = math.huge
			local list = Run.Alive()
			if #list > 0 then
				glimpse(list[rng:NextInteger(1, #list)])
			end
		end
	end
	if model and not model.Parent then
		vanish()
	end
end

function Stalker.Setup(run: any)
	Run = run
	Stalker.Clear()
	restUntil, prowlAt, glimpseAt, wasNight = 0, 0, math.huge, false
end

function Stalker.Clear()
	if model then
		vanish()
	end
	table.clear(dark)
end

function Stalker.Model(): Model?
	return model
end

Stalker.SpawnFor = spawnFor -- (tests)
Stalker.Glimpse = glimpse

return Stalker
