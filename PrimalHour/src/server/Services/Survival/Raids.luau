-- Survival/Raids (v171): the raid landmarks. Every landmark has a locked gold chest and (v174) a big red button.
-- Nothing at all happens until somebody presses it: then its guards come in waves; beat them all and the chest
-- springs open: a gun or better gear for everybody who is there, scrap, amber, coins, and at the Dino Lab a DNA drop that turns you into a dino. Leave or fall, and the raid starts over.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local Weapons = require(Shared.Config.Weapons)
local Services = ServerScriptService.Server.Services
local DinoService = require(Services.DinoService)
local MapPinService = require(Services.MapPinService)

local Raids = {}

export type Raid = { Info: any, Def: any, State: string, Wave: number, Mobs: { Model }, Chest: Model, Prompt: ProximityPrompt, Pin: string?, Busy: boolean, EmptySince: number? }
local list: { Raid } = {}
local Run: any -- the shared run table (SurvivalService)

local function tell(kind: string, r: Raid, extra: { [string]: any }?)
	local data = extra or {}
	data.Id, data.Name, data.Icon, data.Color = r.Info.Id, r.Def.Name, r.Def.Icon, r.Def.Color
	Net.Get("Run"):FireAllClients(kind, data)
end

local function near(r: Raid, studs: number): { Player }
	local out = {}
	for _, p in Run.Alive() do
		local root = Run.Root(p)
		if root and (root.Position - r.Info.CFrame.Position).Magnitude < studs then
			table.insert(out, p)
		end
	end
	return out
end

local function clearMobs(r: Raid)
	for _, m in r.Mobs do
		if DinoService.Get(m) and (m:GetAttribute("Health") or 0) > 0 then
			DinoService.Despawn(m)
		end
	end
	table.clear(r.Mobs)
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

local function publish(r: Raid)
	r.Info.Model:SetAttribute("RaidState", r.State)
	ReplicatedStorage:SetAttribute("Run_Raid", if r.State == "Fight" then r.Info.Id else nil)
	ReplicatedStorage:SetAttribute("Run_RaidLeft", if r.State == "Fight" then living(r) else nil)
	ReplicatedStorage:SetAttribute("Run_RaidWave", if r.State == "Fight" then r.Wave else nil)
end

-- the two places next to the camp are for beginners: only the first two waves
local function waves(r: Raid): number
	return if r.Info.Ring == 1 then math.min(2, #r.Def.Waves) else #r.Def.Waves
end

local function spawnWave(r: Raid)
	local wave = r.Def.Waves[r.Wave]
	local players = near(r, 140)
	local group = {}
	local i = 0
	-- one extra guard for every second extra player
	local extra = math.floor(math.max(0, #players - 1) / 2 + 0.5)
	for species, n in wave do
		for _ = 1, n + (if species == next(wave) then extra else 0) do
			i += 1
			local door = r.Info.Doors[(i - 1) % #r.Info.Doors + 1] :: Vector3
			local pos = door + Vector3.new(math.random(-4, 4), 0, math.random(-4, 4))
			local m = Run.SpawnDino(species, pos, {
				Group = group, Index = i,
				Health = Config.RaidHealth[r.Info.Ring] * (1 + 0.3 * math.max(0, #players - 1)),
				Bite = 0.3 + r.Info.Ring * 0.15, -- (v174: you come with an axe, not a gun)
			})
			if m then
				m:SetAttribute("Raid", r.Info.Index)
				table.insert(r.Mobs, m)
				local target = players[(i - 1) % math.max(1, #players) + 1]
				if target then
					DinoService.Hunt(m, target)
				end
				m:SetAttribute("RoarAt", workspace:GetServerTimeNow() + 0.2)
			end
		end
	end
	publish(r)
	tell("RaidWave", r, { Wave = r.Wave, Waves = waves(r) })
end

-- the red button goes down and turns green
local function press(r: Raid, down: boolean)
	local cap = (r.Prompt.Parent :: any).Parent:FindFirstChild("Cap") :: BasePart?
	if cap then
		local up = cap:GetAttribute("Up") or cap.Position.Y
		cap:SetAttribute("Up", up)
		cap.Position = Vector3.new(cap.Position.X, up - (if down then 0.45 else 0), cap.Position.Z)
		cap.Color = if down then Color3.fromRGB(80, 220, 90) else Color3.fromRGB(255, 50, 50)
	end
end

local function reset(r: Raid, lost: boolean)
	clearMobs(r)
	r.State, r.Wave, r.EmptySince = "Ready", 0, nil
	r.Prompt.Enabled = true
	press(r, false)
	publish(r)
	if lost then
		tell("RaidLost", r)
	end
end

local function win(r: Raid)
	r.State = "Done"
	publish(r)
	r.Chest:SetAttribute("Open", true)
	if r.Pin then
		MapPinService.Remove(r.Pin)
		r.Pin = nil
	end
	Run.Stats.Raids += 1
	local pos = r.Info.Chest.Position
	local Gather = require(Services.Survival.Gather)
	for _, p in near(r, 130) do
		local card = nil
		if math.random() < Config.RaidGun[r.Info.Ring] then
			local gun = Run.GiveGun(p, Config.Guns[r.Info.Ring])
			card = if gun then { Item = gun, Name = Weapons.List[gun].Name, Title = "NEW GUN!" } else nil
		end
		card = card or Gather.Prize(p, r.Info.Ring) or { Title = "YOU WIN!" }
		card.Coins, card.Color = Config.Pay.Raid * r.Info.Ring, r.Def.Color
		Run.Bank(p, card.Coins)
		Net.Get("Run"):FireClient(p, "Prize", card)
	end
	Run.Drop("Scrap", pos, 6 + r.Info.Ring * 3)
	Run.Drop("Amber", pos, 4 + r.Info.Ring * 2)
	Run.Drop("CookedM", pos, 2)
	if r.Info.Id == "Lab" then
		for _ = 1, math.max(1, #near(r, 130)) do
			Run.Drop("DNA", pos, 1, Config.DinoTurns[r.Info.Ring])
		end
	end
	tell("RaidWon", r)
end

local function start(r: Raid, player: Player)
	if r.State ~= "Ready" or ReplicatedStorage:GetAttribute("Run_Raid") then
		if r.State == "Ready" then
			Net.Get("Notify"):FireClient(player, { Kind = "Info", Text = "Finish the other raid first!" })
		end
		return
	end
	r.State, r.Wave, r.EmptySince = "Fight", 1, nil
	r.Prompt.Enabled = false
	press(r, true)
	r.Busy = true
	tell("RaidStart", r, { By = player.DisplayName, Waves = waves(r) })
	publish(r)
	task.delay(2.2, function()
		if r.State == "Fight" and list[r.Info.Index] == r then
			spawnWave(r)
		end
		r.Busy = false
	end)
end

-- called twice a second
function Raids.Step()
	local t = os.clock()
	for _, r in list do
		if r.State ~= "Fight" or r.Busy then
			continue
		end
		local here = near(r, Config.RaidResetStuds)
		if #here == 0 then
			r.EmptySince = r.EmptySince or t
			if t - r.EmptySince > 4 then
				reset(r, true)
			end
			continue
		end
		r.EmptySince = nil
		local left = living(r)
		if left ~= ReplicatedStorage:GetAttribute("Run_RaidLeft") then
			ReplicatedStorage:SetAttribute("Run_RaidLeft", left)
		end
		-- keep them on somebody
		for _, m in r.Mobs do
			local d = DinoService.Get(m)
			if d and not d.Dead and (not d.Target or not DinoService.ValidTarget(d.Target, d)) then
				DinoService.Hunt(m, here[math.random(1, #here)])
			end
		end
		if left == 0 then
			table.clear(r.Mobs)
			if r.Wave >= waves(r) then
				win(r)
			else
				r.Wave += 1
				r.Busy = true
				publish(r)
				task.delay(2.4, function()
					if r.State == "Fight" and list[r.Info.Index] == r then
						spawnWave(r)
					end
					r.Busy = false
				end)
			end
		end
	end
end

function Raids.Setup(run: any, landmarks: { any }, makeChest: (Instance, CFrame, string) -> Model, makeButton: (Instance, CFrame) -> Model)
	Run = run
	Raids.Clear()
	for i, info in landmarks do
		local def = Config.Raids[info.Id]
		info.Model:SetAttribute("Index", i)
		info.Model:AddTag("RunLandmark")
		local chest = makeChest(info.Model, info.Chest, "Raid")
		chest:AddTag("RunChest")
		local button = makeButton(info.Model, info.Chest * CFrame.new(0, 0, -6.5))
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Raid"
		prompt.ActionText = "START RAID!"
		prompt.ObjectText = def.Name
		prompt.HoldDuration = 1
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = button.PrimaryPart
		local r: Raid = { Info = info, Def = def, State = "Ready", Wave = 0, Mobs = {}, Chest = chest, Prompt = prompt, Pin = nil, Busy = false, EmptySince = nil }
		prompt.Triggered:Connect(function(player)
			start(r, player)
		end)
		list[i] = r
		publish(r)
	end
end

-- the ones the fog has let go of get a pin on the compass
function Raids.Reveal(open: number)
	for _, r in list do
		if not r.Pin and r.State ~= "Done" and (r.Info.CFrame.Position * Vector3.new(1, 0, 1)).Magnitude < open then
			r.Pin = MapPinService.Add("Boss", r.Info.CFrame.Position, { Label = r.Def.Name, Color = r.Def.Color })
		end
	end
end

-- for tests: start / win the raid at a landmark
function Raids.Get(id: string): Raid?
	for _, r in list do
		if r.Info.Id == id then
			return r
		end
	end
	return nil
end
Raids.Start = start

function Raids.Clear()
	for _, r in list do
		clearMobs(r)
		if r.Pin then
			MapPinService.Remove(r.Pin)
		end
	end
	table.clear(list)
	ReplicatedStorage:SetAttribute("Run_Raid", nil)
end

return Raids
