-- Survival/Chests (v178): opening a chest is a small event now.
--   * Wood: opens at once, one good thing and a bit of junk
--   * Iron: locked, you have to break the lock open (a longer hold); often a better tool, sack, light, armour or a gun
--   * Gold: cursed. Touch it and Husks climb out of the ground round you. Beat them and it opens by itself; run away
--     and it closes again
--   * small helpers go to everybody who stands near, junk and materials hop out
--   * gear floats over the open chest in a beam of light until somebody TAKES it: you see what it is, and the team can
--     decide who needs it most
--   * never gear that nobody can use, and after two iron or gold chests without gear the next one has some for sure
-- What is inside: Config.Survival.Chests. What it looks like: client/Controllers/RunLoot.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Consumables = require(Shared.Config.Consumables)
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)
local Services = ServerScriptService.Server.Services
local DinoService = require(Services.DinoService)
local DownedService = require(Services.DownedService)
local ItemService = require(Services.ItemService)
local Gather = require(Services.Survival.Gather)
local Loose = require(Services.Survival.Loose)

local Chests = {}

local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()
local Run: any
type Chest = { Model: Model, Tier: string, Prompt: ProximityPrompt, Open: boolean, Fight: { [Model]: boolean }?, FarSince: number? }
local chests: { Chest } = {}
local gifts: { [Model]: boolean } = {}
local dry = 0 -- better chests in a row without gear

local function tell(player: Player, kind: string, data: any?)
	Net.Get("Run"):FireClient(player, kind, data or {})
end

local function near(pos: Vector3, studs: number): { Player }
	local out = {}
	for _, p in Run.Alive() do
		local root = Run.Root(p)
		if root and ((root.Position - pos) * FLAT).Magnitude < studs then
			table.insert(out, p)
		end
	end
	return out
end

-- What is inside -------------------------------------------------------------------------------------------------

-- the tier this entry would give the team right now, nil = nobody can use it
local function gearTier(e: any): number?
	local low = math.huge
	for _, p in Run.Alive() do
		local have = Gather.Tier(p, e.What)
		if e.What ~= "Light" or have > 0 then -- (the first light hangs in the tower)
			low = math.min(low, have)
		end
	end
	if low == math.huge then
		return nil
	end
	local tier = if e.Step then math.min(low + 1, e.Tier) else e.Tier
	return if tier > low then tier else nil
end

local function pick(list: { any }, gearOnly: boolean): any
	local fit, total = {}, 0
	for _, e in list do
		local gear = e.What ~= nil or e.Gun ~= nil
		if (gear or not gearOnly) and (not e.What or gearTier(e)) then
			table.insert(fit, e)
			total += e.W
		end
	end
	local roll = rng:NextNumber() * total
	for _, e in fit do
		roll -= e.W
		if roll <= 0 then
			return e
		end
	end
	return fit[#fit] or list[1]
end

-- Gear in a beam of light ------------------------------------------------------------------------------------------

local function gift(at: Vector3, card: any, rarity: string, take: (Player) -> (boolean, string?))
	local m = Instance.new("Model")
	m.Name = "Gift"
	local p = Instance.new("Part")
	p.Name = "At"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.one * 2
	p.CFrame = CFrame.new(at)
	p.Parent = m
	m.PrimaryPart = p
	m:SetAttribute("Item", card.Item)
	m:SetAttribute("Name", card.Name)
	m:SetAttribute("Rarity", rarity)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "TAKE", card.Name
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = p
	prompt.Triggered:Connect(function(player)
		if not gifts[m] or Run.P(player).Dead or DownedService.IsDowned(player) then
			return
		end
		local ok, why = take(player)
		if not ok then
			tell(player, "HaveBetter", { Text = why })
			return
		end
		gifts[m] = nil
		m:Destroy()
		tell(player, "Prize", card)
	end)
	gifts[m] = true
	CollectionService:AddTag(m, "RunGift")
	m.Parent = workspace:FindFirstChild("RunNodes") or workspace
end

function Chests.GearGift(at: Vector3, what: string, tier: number)
	gift(at, Gather.Card(what, tier), if tier >= 3 then "Epic" else "Rare", function(player)
		if Gather.Tier(player, what) >= tier then
			return false, "You have a better one!"
		end
		return Gather.Give(player, what, tier, true)
	end)
end

function Chests.GunGift(at: Vector3, id: string, ring: number)
	gift(at, { Item = id, Name = Weapons.List[id].Name, Title = "NEW GUN!" }, if ring >= 2 then "Epic" else "Rare", function(player)
		local got = Run.GiveGun(player, { id })
		return got ~= nil, "You have it already!"
	end)
end

-- Opening ------------------------------------------------------------------------------------------------------------

local function give(c: Chest, e: any, pos: Vector3): string
	if e.What then
		Chests.GearGift(pos + Vector3.new(0, 2.2, 0), e.What, gearTier(e) or e.Tier)
		return if (gearTier(e) or 1) >= 3 then "Epic" else "Rare"
	elseif e.Gun then
		local pool = Config.Guns[e.Gun]
		Chests.GunGift(pos + Vector3.new(0, 2.2, 0), pool[rng:NextInteger(1, #pool)], e.Gun)
		return if e.Gun >= 2 then "Epic" else "Rare"
	elseif e.Loose then
		Loose.Burst(e.Loose, e.N or 1, pos, 0.8)
		return "Good"
	end
	for _, p in near(pos, Config.ChestShare) do
		if ItemService.GiveConsumable(p, e.Item, e.N or 1) then
			tell(p, "Loot", { Item = e.Item, N = e.N or 1, Name = Consumables[e.Item].Name, Pos = pos })
		else
			Loose.Burst("Scrap", 1, pos, 0.8)
		end
	end
	return "Good"
end

local function openNow(c: Chest)
	if c.Open then
		return
	end
	c.Open = true
	c.Prompt.Enabled = false
	local def = Config.Chests[c.Tier]
	local pos = c.Model:GetPivot().Position + Vector3.new(0, 2, 0)
	local list = {}
	local better = c.Tier ~= "Wood"
	local main = pick(def.Main, better and dry >= Config.ChestPity)
	table.insert(list, main)
	if better then
		dry = if main.What or main.Gun then 0 else dry + 1
	end
	if def.Help then
		table.insert(list, pick(def.Help, false))
	end
	local best = if main.Gun or main.What then (if (main.Gun or 0) >= 2 or (main.What and (gearTier(main) or 0) >= 3) then "Epic" else "Rare") else "Good"
	c.Model:SetAttribute("Rarity", best)
	c.Model:SetAttribute("State", "Open")
	c.Model:SetAttribute("Open", true) -- (the client shakes it, throws the lid open, lets the light out)
	task.delay(Config.ChestShake, function()
		if not c.Model.Parent then
			return
		end
		for i, e in list do
			give(c, e, pos)
			task.wait(0.22)
		end
		for _ = 1, def.Junk or 0 do
			Loose.Burst(Loose.Junk(def.Ring), 1, pos, 0.8)
			task.wait(0.16)
		end
	end)
end

-- the curse: Husks come out of the ground all round you
local function curse(c: Chest, player: Player)
	local def = Config.Chests[c.Tier]
	local at = c.Model:GetPivot().Position
	c.Fight = {}
	c.FarSince = nil
	c.Prompt.Enabled = false
	c.Model:SetAttribute("State", "Fight")
	Run.Fire("Curse", { Pos = at })
	local squad = def.Curse[rng:NextInteger(1, #def.Curse)]
	local n, i = 0, 0
	for _, k in squad do
		n += k
	end
	local extra = math.max(0, #near(at, 60) - 1) -- (one more runner for every friend who helps)
	local list = {}
	for id, k in squad do
		for _ = 1, k do
			table.insert(list, id)
		end
	end
	for _ = 1, extra do
		table.insert(list, "HuskRunner")
	end
	local group = {}
	for _, id in list do
		i += 1
		local a = i / #list * math.pi * 2 + 0.6
		local spot = at + Vector3.new(math.cos(a) * 15, 0, math.sin(a) * 15)
		Run.Fire("Rise", { Pos = spot })
		task.delay(0.9 + i * 0.12, function()
			if c.Fight and c.Model.Parent then
				local m = Run.SpawnDino(id, spot, { Group = group, Index = i, Kind = "Curse", Health = 0.9 + 0.03 * Run.Night, Bite = 0.85 + 0.02 * Run.Night })
				if m then
					c.Fight[m] = true
					DinoService.Hunt(m, player)
				end
			end
		end)
	end
	task.delay(1.2 + #list * 0.12, function()
		c.Model:SetAttribute("Ready", true) -- (from now on: nobody left = beaten)
	end)
end

function Chests.Touch(c: Chest, player: Player)
	if c.Open or c.Fight or DownedService.IsDowned(player) or Run.P(player).Dead or Run.State ~= "Play" then
		return
	end
	if Config.Chests[c.Tier].Curse then
		curse(c, player)
	else
		openNow(c)
	end
end

-- twice a second: is a cursed chest free, or has everybody run away?
function Chests.Step()
	for _, c in chests do
		local f = c.Fight
		if f and c.Model:GetAttribute("Ready") then
			local left = 0
			for m in f do
				if m.Parent and (m:GetAttribute("Health") or 0) > 0 then
					left += 1
				else
					f[m] = nil
				end
			end
			c.Model:SetAttribute("Left", left)
			local at = c.Model:GetPivot().Position
			if left == 0 then
				c.Fight = nil
				c.Model:SetAttribute("Ready", nil)
				Run.Fire("CurseBroken", { Pos = at })
				openNow(c)
			elseif #near(at, 85) == 0 then
				c.FarSince = c.FarSince or os.clock()
				if os.clock() - (c.FarSince :: number) > 8 then
					for m in f do
						DinoService.Despawn(m)
					end
					c.Fight = nil
					c.Model:SetAttribute("Ready", nil)
					c.Model:SetAttribute("State", "Closed")
					c.Prompt.Enabled = true
				end
			else
				c.FarSince = nil
			end
		end
	end
end

function Chests.Tier(pos: Vector3): string
	local r = (pos * FLAT).Magnitude
	return if r < Config.ChestRings[1] then "Wood" elseif r < Config.ChestRings[2] then "Iron" else "Gold"
end

function Chests.Add(folder: Instance, cf: CFrame, tier: string?)
	local kind = tier or Chests.Tier(cf.Position)
	if not tier and kind == "Gold" and rng:NextNumber() > Config.GoldChance then
		kind = "Iron" -- (a cursed one is something special, also far out)
	end
	local def = Config.Chests[kind]
	local m = require(ServerStorage.Build.Run.RunProps).Chest(folder, cf, kind)
	m:SetAttribute("State", "Closed")
	m:SetAttribute("Tier", kind)
	CollectionService:AddTag(m, "RunChest")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = if def.Curse then "BREAK THE CURSE" else "OPEN", def.Name
	prompt.HoldDuration = def.Hold
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = m.PrimaryPart
	local c: Chest = { Model = m, Tier = kind, Prompt = prompt, Open = false }
	prompt.Triggered:Connect(function(player)
		Chests.Touch(c, player)
	end)
	-- (it shakes while somebody works on the lock)
	prompt.PromptButtonHoldBegan:Connect(function()
		m:SetAttribute("Working", true)
	end)
	prompt.PromptButtonHoldEnded:Connect(function()
		m:SetAttribute("Working", nil)
	end)
	table.insert(chests, c)
	return c
end
Gather.AddChest = Chests.Add

function Chests.Setup(run: any)
	Run = run
	dry = 0
end

function Chests.Clear()
	for m in gifts do
		m:Destroy()
	end
	table.clear(gifts)
	table.clear(chests)
end

Chests.All = chests -- (tests)
Chests.Gifts = gifts
Chests.OpenNow = openNow

return Chests