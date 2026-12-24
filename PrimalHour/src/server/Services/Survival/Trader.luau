-- Survival/Trader (v175): a hooded wanderer who comes to the camp on day 2 and then every third day, and leaves when
-- it gets dark. Everybody can pick ONE of three better things per visit and pays with dino claws from the sack.
-- Numbers: Config.Survival.Trader. The window is on the client (RunUI "Trader").

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local Services = ServerScriptService.Server.Services
local Gather = require(Services.Survival.Gather)
local ItemService = require(Services.ItemService)
local Loose = require(Services.Survival.Loose)

local Trader = {}

local Run: any
local map: any
local model: Model? = nil
local visits = 0
local nextDay = Config.Trader.First
local done: { [number]: boolean } = {} -- [UserId] = traded on this visit

local function price(): number
	return Config.Trader.Price[math.clamp(visits, 1, #Config.Trader.Price)]
end

-- the three things for this player: one step better than what they have; bandages when it can't get better
local function offers(player: Player): { any }
	local out = {}
	for _, what in Config.Trader.Offers do
		local tier = Gather.Tier(player, what) + 1
		if tier <= Gather.Max[what] then
			table.insert(out, { Id = what, Tier = tier })
		else
			table.insert(out, { Id = "Bandage", N = 5 })
		end
	end
	return out
end

local function open(player: Player)
	Net.Get("Run"):FireClient(player, "Trader", { Price = price(), Offers = offers(player), Done = done[player.UserId] == true })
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
	visits += 1
	table.clear(done)
	local angle = 2.6 -- (on the far side of the fire, across from the workbench)
	local at = map.Camp.CFrame * Vector3.new(math.cos(angle) * Config.Trader.At, 0, math.sin(angle) * Config.Trader.At)
	local m = require(ServerStorage.Build.Run.RunProps).Trader(map.Camp.Model, CFrame.lookAt(at, map.Camp.CFrame.Position))
	model = m
	m:SetAttribute("Price", price())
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

function Trader.Trade(player: Player, id: any)
	local root = Run.Root(player)
	if not model or not root or Run.State ~= "Play" or Run.P(player).Dead or done[player.UserId] then
		return
	end
	if (root.Position - model:GetPivot().Position).Magnitude > 22 then
		return
	end
	local offer
	for _, o in offers(player) do
		if o.Id == id then
			offer = o
			break
		end
	end
	if not offer then
		return
	end
	if not Loose.Pay(player, "Claw", price()) then
		Net.Get("Notify"):FireClient(player, { Kind = "Warning", Text = "You need more dino claws!" })
		return
	end
	done[player.UserId] = true
	if offer.Tier then
		Gather.Give(player, offer.Id, offer.Tier)
	else
		ItemService.GiveConsumable(player, offer.Id, offer.N)
	end
	Net.Get("Run"):FireClient(player, "Traded", { Id = id })
end

function Trader.Setup(run: any, built: any)
	Run, map = run, built
	Trader.Clear()
end

function Trader.Clear()
	if model then
		model:Destroy()
		model = nil
	end
	visits, nextDay = 0, Config.Trader.First
	table.clear(done)
end

return Trader