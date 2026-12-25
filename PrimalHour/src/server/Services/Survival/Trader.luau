-- Survival/Trader (v175, new in v178): a hooded wanderer who comes to the camp on day 2 and then every second day, and
-- leaves when it gets dark. Every visit he has three WISHES: an easy one, a harder one and a hard one, different from
-- last time. They are things that only one kind of creature drops, and the harder it is to get, the better his gift.
-- Everybody can fill each wish once per visit. Numbers: Config.Survival.Trader. The window: client/RunUI "Trader".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local Weapons = require(Shared.Config.Weapons)
local Services = ServerScriptService.Server.Services
local Gather = require(Services.Survival.Gather)
local ItemService = require(Services.ItemService)
local Loose = require(Services.Survival.Loose)

local Trader = {}

type Wish = { Id: string, N: number, Give: any }

local rng = Random.new()
local Run: any
local map: any
local model: Model? = nil
local nextDay = Config.Trader.First
local wishes: { Wish } = {}
local before: { [string]: boolean } = {} -- what he wanted last time
local done: { [number]: { [number]: boolean } } = {} -- [UserId][wish] = traded on this visit

-- one of a list that fits the level of the fire and wasn't there last time
local function pick(list: { any }, taken: { [string]: boolean }): any
	local fit = {}
	for _, w in list do
		if Run.Level >= (w.Level or 1) and not taken[w.Id or ""] and not before[w.Id or ""] then
			table.insert(fit, w)
		end
	end
	return if #fit > 0 then fit[rng:NextInteger(1, #fit)] else list[rng:NextInteger(1, #list)]
end

local function newWishes()
	table.clear(wishes)
	local taken = {}
	for step = 1, #Config.Trader.Wants do
		local w = pick(Config.Trader.Wants[step], taken)
		taken[w.Id] = true
		table.insert(wishes, { Id = w.Id, N = w.N, Give = pick(Config.Trader.Gives[step], {}) })
	end
	before = taken
end

-- the gift as this player gets it: gear is one step better than what they have, bandages when there is nothing better
local function gift(player: Player, give: any): any
	if give.Gear then
		local tier = Gather.Tier(player, give.Gear) + 1
		if tier <= Gather.Max[give.Gear] then
			return { Id = give.Gear, Tier = tier }
		end
		return { Item = "MedSyringe", N = 4 }
	end
	return give
end

local function have(player: Player, id: string): number
	local n = 0
	for _, k in Run.P(player).Sack do
		if k == id then
			n += 1
		end
	end
	return n
end

local function open(player: Player)
	local list = {}
	local mine = done[player.UserId] or {}
	for i, w in wishes do
		table.insert(list, { Id = w.Id, N = w.N, Have = have(player, w.Id), Give = mine[i] or gift(player, w.Give), Done = mine[i] ~= nil })
	end
	Net.Get("Run"):FireClient(player, "Trader", { Wishes = list })
end

function Trader.Leave()
	if model then
		model:Destroy()
		model = nil
		Run.Fire("TraderGone")
	end
end

function Trader.Day(day: number)
	Trader.Leave()
	if day < nextDay then
		return
	end
	nextDay = day + Config.Trader.Every
	table.clear(done)
	newWishes()
	local angle = 2.6 -- (on the far side of the fire, across from the workbench)
	local at = map.Camp.CFrame * Vector3.new(math.cos(angle) * Config.Trader.At, 0, math.sin(angle) * Config.Trader.At)
	local m = require(ServerStorage.Build.Run.RunProps).Trader(map.Camp.Model, CFrame.lookAt(at, map.Camp.CFrame.Position))
	model = m
	for i, w in wishes do -- (the pictures in the bubble over his head)
		m:SetAttribute(`Wish{i}`, w.Id)
		m:SetAttribute(`Wish{i}N`, w.N)
	end
	m:AddTag("RunTrader")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Trade"
	prompt.ActionText, prompt.ObjectText = "TRADE", "Trader"
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = m:FindFirstChild("Prompt")
	prompt.Triggered:Connect(open)
	Run.Fire("TraderHere", { Pos = at })
end

function Trader.Trade(player: Player, index: any)
	local wish = typeof(index) == "number" and wishes[index]
	local root = Run.Root(player)
	if not wish or not model or not root or Run.State ~= "Play" or Run.P(player).Dead then
		return
	end
	local mine = done[player.UserId] or {}
	done[player.UserId] = mine
	if mine[index] or (root.Position - model:GetPivot().Position).Magnitude > 22 then
		return
	end
	if not Loose.Pay(player, wish.Id, wish.N) then
		Net.Get("Notify"):FireClient(player, { Kind = "Warning", Text = "You don't have that yet!" })
		return
	end
	local g = gift(player, wish.Give)
	mine[index] = g -- (the finished row keeps showing what you got)
	if g.Tier then
		Gather.Give(player, g.Id, g.Tier)
	elseif g.Gun then
		local gun = Run.GiveGun(player, Config.Guns[g.Gun])
		if gun then
			Net.Get("Run"):FireClient(player, "Prize", { Item = gun, Name = Weapons.List[gun].Name, Title = "NEW GUN!", Color = Color3.fromRGB(255, 214, 60) })
		else
			ItemService.GiveConsumable(player, "MedSyringe", 4)
		end
	elseif g.Item then
		ItemService.GiveConsumable(player, g.Item, g.N)
	elseif g.Loose then
		Loose.Burst(g.Loose, g.N, root.Position + root.CFrame.LookVector * 3, 0.4)
	end
	Net.Get("Run"):FireClient(player, "Traded", { Index = index })
	if not g.Tier and not g.Gun then -- (new gear gets its big prize card: no window in front of it)
		open(player)
	end
end

Trader.Wishes = wishes -- (tests)
Trader.NewWishes = newWishes

function Trader.Setup(run: any, built: any)
	Run, map = run, built
	Trader.Clear()
end

function Trader.Clear()
	if model then
		model:Destroy()
		model = nil
	end
	nextDay = Config.Trader.First
	table.clear(done)
	table.clear(wishes)
	table.clear(before)
end

return Trader