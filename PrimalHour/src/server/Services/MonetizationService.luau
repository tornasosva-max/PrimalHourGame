-- MonetizationService: game passes, developer products (idempotent ProcessReceipt that
-- only returns PurchaseGranted once the grant is saved), server boosts, Blood Moon summon,
-- redeem codes, the Like + Join group reward, and AnalyticsService economy/funnel logging.

local AnalyticsService = game:GetService("AnalyticsService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Products = require(Shared.Config.Products)
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)
local DayNightService = require(Services.DayNightService)
local DownedService = require(Services.DownedService)

local MonetizationService = {}

local passById: { [number]: string } = {}
local productById: { [number]: string } = {}

-- v179: the lobby sells passes and coins too, but nobody fights there: the parts about hunting, nights and
-- boosts for a whole server stay out
local LOBBY = require(Shared.Modules.Place).IsLobby

local function result(ok: boolean, message: string)
	return { Ok = ok, Message = message }
end

local function announce(title: string, subtitle: string, icon: string, color: Color3)
	Net.Get("Announce"):FireAllClients({ Icon = icon, Text = title, Subtext = subtitle, Color = color })
end

-- Game passes ---------------------------------------------------------------------------------

function MonetizationService.HasPass(player: Player, key: string): boolean
	return player:GetAttribute("Pass_" .. key) == true
end

local function applyPass(player: Player, key: string)
	player:SetAttribute("Pass_" .. key, true)
	local def = Products.GamePasses[key]
	if key == "ChronosVIP" then
		player:SetAttribute("VIP", true) -- supply drops stay on your map, VIP tag
	end
	if def.LoadoutSlots then
		player:SetAttribute("LoadoutSlots", def.LoadoutSlots)
	end
	if def.ExtraPetSlot then
		player:SetAttribute("ExtraPetSlot", true)
	end
end

local function checkPasses(player: Player)
	for key, def in Products.GamePasses do
		if def.Id ~= 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, def.Id)
			if ok and owns then
				applyPass(player, key)
			end
		end
	end
end

-- Developer products ---------------------------------------------------------------------------

local serverBlood = { Last = -math.huge }

-- Grant the product's effect. Returns true if something was granted.
local function grantProduct(player: Player, key: string): boolean
	local def = Products.DevProducts[key]
	if not def then
		return false
	end
	if LOBBY and (def.Action == "ServerBoost" or def.Action == "BloodMoon") then
		return false -- (a boost bought in the open world and not handed out yet waits for the open world)
	end
	if def.Grant then
		RewardService.Grant(player, def.Grant, "Purchase", { TimeOfDay = false, Exact = true, Text = "PURCHASE COMPLETE" })
		-- v138: count currency bought with Robux (a rebirth keeps what's left of it: PROGRESSION_PLAN 12)
		local data = DataService.GetData(player)
		if data and type(data.Rebirth) == "table" then
			data.Rebirth.Paid = data.Rebirth.Paid or {}
			for kind, n in def.Grant do
				if (kind == "Credits" or kind == "Amber" or kind == "FossilShards") and type(n) == "number" then
					data.Rebirth.Paid[kind] = (data.Rebirth.Paid[kind] or 0) + n
				end
			end
		end
		return true
	end
	if def.Action == "Revive" then
		if DownedService.IsDowned(player) then
			DownedService.Revive(player, nil)
			RewardService.Toast(player, "Medevac drone revived you.", "Reward")
		else
			RewardService.Grant(player, Products.ReviveFallback, "Purchase", { TimeOfDay = false, Exact = true, Text = "REVIVE REFUNDED AS COINS" })
		end
		return true
	elseif def.Action == "ServerBoost" then
		local now = workspace:GetServerTimeNow()
		local current = math.max(now, ReplicatedStorage:GetAttribute("BoostUntil") or 0)
		ReplicatedStorage:SetAttribute("BoostUntil", current + def.Duration)
		ReplicatedStorage:SetAttribute("BoostBy", player.DisplayName)
		announce("SERVER BOOST", `{player.DisplayName} boosted Coins ×{def.Multiplier} for everyone (30 min)`, "Sun", Color3.fromRGB(255, 200, 60))
		return true
	elseif def.Action == "BloodMoon" then
		local now = os.clock()
		if now - serverBlood.Last < def.ServerCooldown or DayNightService.IsBloodMoon() then
			-- already summoned recently: refund in Fossil Shards so the purchase isn't wasted
			RewardService.Grant(player, { FossilShards = 15 }, "Purchase", { TimeOfDay = false, Exact = true, Text = "BLOOD MOON ON COOLDOWN: REFUNDED" })
			return true
		end
		serverBlood.Last = now
		ReplicatedStorage:SetAttribute("BloodMoonSummonedAt", workspace:GetServerTimeNow())
		DayNightService.TriggerBloodMoon(true)
		announce("BLOOD MOON SUMMONED", `{player.DisplayName} called it down. Everything is hunting.`, "BloodMoon", Color3.fromRGB(200, 20, 40))
		return true
	end
	return false
end

local function hasReceipt(list, purchaseId: string): boolean
	return type(list) == "table" and table.find(list, purchaseId) ~= nil
end

-- Core of ProcessReceipt, keyed by our product key. Also used by the Studio debug "buy".
function MonetizationService.HandlePurchase(player: Player, key: string, purchaseId: string): Enum.ProductPurchaseDecision
	DataService.WaitForData(player)
	local profile = DataService.GetProfile(player)
	if not profile or not profile:IsActive() then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = profile.Data
	if not hasReceipt(data.GrantedReceipts, purchaseId) then
		if not grantProduct(player, key) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		table.insert(data.GrantedReceipts, purchaseId)
		while #data.GrantedReceipts > Products.ReceiptHistory do
			table.remove(data.GrantedReceipts, 1)
		end
		local def = Products.DevProducts[key]
		pcall(function()
			AnalyticsService:LogCustomEvent(player, "RobuxPurchase", def.Robux, {
				[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = key,
			})
		end)
		MonetizationService.Funnel(player, 5, "First purchase")
	end
	-- Only report success once the receipt id is in the saved data.
	if hasReceipt(profile.LastSavedData and profile.LastSavedData.GrantedReceipts, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local saved = false
	local conn = profile.OnAfterSave:Connect(function(last)
		if hasReceipt(last and last.GrantedReceipts, purchaseId) then
			saved = true
		end
	end)
	profile:Save()
	local start = os.clock()
	while not saved and os.clock() - start < 20 and profile:IsActive() do
		task.wait(0.2)
	end
	conn:Disconnect()
	return if saved then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local key = productById[info.ProductId]
	if not player or not key then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, decision = pcall(MonetizationService.HandlePurchase, player, key, tostring(info.PurchaseId))
	if not ok then
		warn("[Monetization] receipt error:", decision)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return decision
end

-- Codes and group reward ------------------------------------------------------------------------

local function redeem(player: Player, code: any)
	if type(code) ~= "string" or #code > 30 then
		return result(false, "Invalid code.")
	end
	code = string.upper((code:gsub("%s", "")))
	local def = Products.Codes[code]
	if not def or (def.Expires and os.time() > def.Expires) then
		return result(false, "That code isn't valid (or has expired).")
	end
	local data = DataService.GetData(player)
	if not data then
		return result(false, "Still loading your save.")
	end
	if data.RedeemedCodes[code] then
		return result(false, "You already redeemed that code.")
	end
	data.RedeemedCodes[code] = os.time()
	RewardService.Grant(player, def.Reward, "Code", { TimeOfDay = false, Exact = true, Text = `CODE {code}` })
	DataService.Replicate(player, "RedeemedCodes")
	return result(true, "Code redeemed!")
end

local function claimGroup(player: Player)
	if Products.GroupId == 0 then
		return result(false, "The group reward isn't set up yet.")
	end
	local data = DataService.GetData(player)
	if not data then
		return result(false, "Still loading your save.")
	end
	if data.GroupRewardClaimed then
		return result(false, "Already claimed. Thanks for the support!")
	end
	local ok, inGroup = pcall(player.IsInGroup, player, Products.GroupId)
	if not ok then
		return result(false, "Couldn't check the group right now. Try again.")
	end
	if not inGroup then
		return result(false, "Join the group (and like the game), then claim again.")
	end
	data.GroupRewardClaimed = true
	RewardService.Grant(player, Products.GroupReward, "Group", { TimeOfDay = false, Exact = true, Text = "THANKS FOR JOINING" })
	DataService.Replicate(player, "GroupRewardClaimed")
	return result(true, "Reward claimed!")
end

local function prompt(player: Player, kind: any, key: any)
	if kind == "Pass" then
		local def = Products.GamePasses[key]
		if not def then
			return result(false, "Unknown pass.")
		end
		if MonetizationService.HasPass(player, key) then
			return result(false, "You already own this.")
		end
		if def.Id == 0 then
			return result(false, "This pass isn't on sale yet.")
		end
		MarketplaceService:PromptGamePassPurchase(player, def.Id)
		return result(true, "")
	elseif kind == "Product" then
		local def = Products.DevProducts[key]
		if not def then
			return result(false, "Unknown product.")
		end
		if LOBBY and not def.Grant then
			return result(false, "Buy this in the open world!")
		end
		if def.Action == "Revive" and not DownedService.IsDowned(player) then
			return result(false, "You can only buy a revive while downed.")
		end
		if def.Id == 0 then
			return result(false, "This item isn't on sale yet.")
		end
		MarketplaceService:PromptProductPurchase(player, def.Id)
		return result(true, "")
	end
	return result(false, "Unknown item.")
end

-- Analytics -----------------------------------------------------------------------------------------

local TRANSACTION = {
	Purchase = Enum.AnalyticsEconomyTransactionType.IAP.Name,
	Streak = Enum.AnalyticsEconomyTransactionType.TimedReward.Name,
	Code = "Code",
	Group = "Group",
}

local funnelDone: { [Player]: { [number]: boolean } } = {}

-- One-time onboarding funnel: 1 joined, 2 left the outpost, 3 first kill or capture,
-- 4 first shop purchase, 5 first Robux purchase, 6 survived a night.
function MonetizationService.Funnel(player: Player, step: number, name: string)
	funnelDone[player] = funnelDone[player] or {}
	if funnelDone[player][step] then
		return
	end
	funnelDone[player][step] = true
	pcall(AnalyticsService.LogOnboardingFunnelStepEvent, AnalyticsService, player, step, name)
end

local function hookAnalytics()
	DataService.CurrencyChanged:Connect(function(player, kind, newValue, delta, reason)
		if delta == 0 then
			return
		end
		local flow = if delta > 0 then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink
		local transaction = TRANSACTION[reason]
			or (if delta < 0 then Enum.AnalyticsEconomyTransactionType.Shop.Name else Enum.AnalyticsEconomyTransactionType.Gameplay.Name)
		pcall(function()
			AnalyticsService:LogEconomyEvent(player, flow, kind, math.abs(delta), newValue, transaction, tostring(reason))
		end)
		if delta < 0 then
			MonetizationService.Funnel(player, 4, "First shop purchase")
		end
	end)
	if LOBBY then
		return
	end
	local HuntService = require(Services.HuntService)
	HuntService.Killed:Connect(function(player)
		MonetizationService.Funnel(player, 3, "First kill or capture")
	end)
	HuntService.Captured:Connect(function(player)
		MonetizationService.Funnel(player, 3, "First kill or capture")
	end)
	DayNightService.PhaseChanged:Connect(function(phase)
		if phase == "Dawn" then
			for _, p in Players:GetPlayers() do
				local data = DataService.GetData(p)
				if data and data.Stats.NightsSurvived > 0 then
					MonetizationService.Funnel(p, 6, "Survived a night")
				end
			end
		end
	end)
	-- step 2: walked out of the outpost gate
	task.spawn(function()
		while true do
			task.wait(5)
			for _, p in Players:GetPlayers() do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if root and (root :: BasePart).Position.Z < 840 then
					MonetizationService.Funnel(p, 2, "Left the outpost")
				end
			end
		end
	end)
end

function MonetizationService.Init()
	for key, def in Products.GamePasses do
		if def.Id ~= 0 then
			passById[def.Id] = key
		end
	end
	for key, def in Products.DevProducts do
		if def.Id ~= 0 then
			productById[def.Id] = key
		end
	end

	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local key = passById[passId]
		if purchased and key then
			applyPass(player, key)
			RewardService.Toast(player, `{Products.GamePasses[key].Name} unlocked. Thank you!`, "Reward")
			pcall(function()
				AnalyticsService:LogCustomEvent(player, "RobuxPurchase", Products.GamePasses[key].Robux, {
					[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = key,
				})
			end)
			MonetizationService.Funnel(player, 5, "First purchase")
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		MonetizationService.Funnel(player, 1, "Joined")
		checkPasses(player)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(checkPasses, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		funnelDone[player] = nil
	end)

	-- Pass + boost effects on rewards
	RewardService.AddModifier(function(player, kind)
		local m = 1
		if kind == "Credits" then
			if MonetizationService.HasPass(player, "ChronosVIP") then
				m *= 1 + Products.GamePasses.ChronosVIP.CreditMultiplier
			end
			if workspace:GetServerTimeNow() < (ReplicatedStorage:GetAttribute("BoostUntil") or 0) then
				m *= Products.DevProducts.ServerBoost.Multiplier
			end
		elseif kind == "Amber" and MonetizationService.HasPass(player, "AmberMagnet") then
			m *= 1 + Products.GamePasses.AmberMagnet.AmberMultiplier
		end
		return m
	end)
	if not LOBBY then
		local HuntService = require(Services.HuntService)
		table.insert(HuntService.PayoutModifiers, function(player, _, kind)
			if kind == "Kill" and MonetizationService.HasPass(player, "DoubleHunt") then
				return Products.GamePasses.DoubleHunt.KillCreditMultiplier
			end
			return 1
		end)
		local ShopService = require(Services.ShopService)
		table.insert(ShopService.SkipsBlueprints, function(player)
			return MonetizationService.HasPass(player, "BlueprintArchive")
		end)
	end

	Net.OnServerInvoke("Store", 4, 10, function(player, action, id, extra)
		if action == "Prompt" then
			return prompt(player, id, extra)
		elseif action == "Redeem" then
			return redeem(player, id)
		elseif action == "ClaimGroup" then
			return claimGroup(player)
		end
		return result(false, "Unknown action.")
	end)

	hookAnalytics()
end

-- Studio testing: run a purchase through the real receipt path with a fake purchase id.
function MonetizationService.DebugBuy(player: Player, key: string, purchaseId: string?)
	if Products.DevProducts[key] then
		return MonetizationService.HandlePurchase(player, key, purchaseId or ("DEBUG-" .. os.clock()))
	elseif Products.GamePasses[key] then
		applyPass(player, key)
		return "PassApplied"
	end
	return nil
end

return MonetizationService
