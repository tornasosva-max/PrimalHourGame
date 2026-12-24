-- Survival/Stalker (v171): the thing in the dark. It can't be killed, only kept away with light.
--   * stay out in the dark too long and it comes: first it only stands there and looks at you...
--   * ...then it runs. Get back into the light and it stops at the edge, roars and is gone.
--   * after a bite it holds back for a moment, so there is always a chance to get away
--   * v174: shine your flashlight right at it for a second and it runs (that costs a lot of battery)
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
local model: Model? = nil
local restUntil = 0
local dark: { [Player]: number } = {} -- seconds in the dark

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function vanish()
	local m = model
	model = nil
	restUntil = os.clock() + S.Rest
	if m and m.Parent then
		DinoService.Despawn(m)
	end
	ReplicatedStorage:SetAttribute("Run_Stalker", nil)
end

local function spawnFor(player: Player)
	local root = Run.Root(player)
	if not root then
		return
	end
	-- out of the dark: away from the camp, a little to the side
	local out = flat(root.Position)
	out = if out.Magnitude > 1 then out.Unit else Vector3.new(0, 0, -1)
	local pos: Vector3? = nil
	for i = 0, 10 do
		local a = (if i % 2 == 0 then 1 else -1) * (0.35 + i * 0.22)
		local p = root.Position + CFrame.Angles(0, a, 0):VectorToWorldSpace(out) * S.Away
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
	Net.Get("Run"):FireClient(player, "Stalked", { Pos = pos })
	local d = DinoService.Get(m)
	local born = os.clock()
	local phase = "Watch"
	local phaseAt = born
	local beam, beamAt = 0, os.clock()
	local function go(name: string)
		phase, phaseAt = name, os.clock()
		m:SetAttribute("Stalk", name)
	end
	go("Watch")
	d.Target = player
	d.Ghost = true
	-- it is quick on its feet right after it found you, then a little slower: you can outrun it into the light
	Run.Fire("StalkerNear", { Player = player })
	d.Brain = function(dd): boolean
		local r = Run.Root(player)
		local t = os.clock() - phaseAt
		if phase == "Gone" then
			local away = flat(dd.Root.Position)
			DinoService.MoveTo(dd, dd.Root.Position + (if away.Magnitude > 1 then away.Unit else Vector3.xAxis) * 50, 30)
			if t > 3.2 then
				task.defer(vanish)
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
		if shining and beam > 1.3 then
			Run.P(shining).Battery = math.max(1, Run.P(shining).Battery - 22)
			Run.PublishPlayer(shining)
			Net.Get("Run"):FireAllClients("Scared", { Pos = dd.Root.Position })
			m:SetAttribute("RoarAt", workspace:GetServerTimeNow())
			go("Gone")
			return true
		end
		local lit = Run.Lit(r.Position)
		if (m:GetAttribute("ScaredUntil") or 0) > workspace:GetServerTimeNow() then
			m:SetAttribute("RoarAt", workspace:GetServerTimeNow())
			go("Gone")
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

-- called twice a second
function Stalker.Step(dt: number)
	local worst: Player? = nil
	local most = 0
	for _, p in Run.Alive() do
		local root = Run.Root(p)
		local need = math.huge
		if root and not p:GetAttribute("DinoSpecies") then

			-- (v175: the fog is a wall now, so nobody is past it. Big attack nights belong to the dinos)
			if Run.IsNight and not Run.Lit(root.Position) then
				if Run.Dark then
					need = S.BlackoutSeconds
				elseif Run.Nights >= S.FromNight and Run.NightKind ~= "Big" then
					need = S.DarkSeconds
				end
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
	end
	if model and not model.Parent then
		vanish()
	end
end

function Stalker.Setup(run: any)
	Run = run
	Stalker.Clear()
	restUntil = 0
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

return Stalker
