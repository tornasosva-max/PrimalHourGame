-- StoreUI: the smart top-up popup (when a purchase is short on Credits, offer the smallest pack that
-- covers the gap, then retry the purchase once the Credits arrive) and the server boost timer pill.
-- v141: cartoon look (gold window, coin pictures, big green Robux button, "see all packs" link).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Products = require(Shared.Config.Products)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)

local player = Players.LocalPlayer

local StoreUI = {}

local gui: ScreenGui
local popup: Frame?

local ROBUX = utf8.char(0xE002)
local CREDIT_PACKS = { "Credits1", "Credits2", "Credits3", "Credits4", "Credits5" }

local function comma(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- Smallest Credit pack that covers `need` (or the biggest if none does).
function StoreUI.PackFor(need: number): string
	for _, key in CREDIT_PACKS do
		if Products.DevProducts[key].Grant.Credits >= need then
			return key
		end
	end
	return CREDIT_PACKS[#CREDIT_PACKS]
end

local function close()
	if popup then
		popup:Destroy()
		popup = nil
		State.SetMouseFree("TopUp", false)
	end
end

function StoreUI.ShowTopUp(missing: { [string]: number }, retry: () -> ())
	close()
	local need = missing.Credits
	if not need or need <= 0 then
		-- Amber / Fossil Shards: point at the Store instead of a one-tap pack
		local parts = {}
		for kind, amount in missing do
			table.insert(parts, `{amount} {kind}`)
		end
		require(UI.NotifyUI).Toast(`You need {table.concat(parts, ", ")} more. Packs are in the STORE (gold button).`, "Warning")
		return
	end
	local key = StoreUI.PackFor(need)
	local def = Products.DevProducts[key]
	local win = Cartoon.Window({
		Parent = gui,
		Name = "TopUp",
		Width = 440,
		Height = 300,
		Color = Color3.fromRGB(235, 170, 30),
		Title = "NEED MORE CREDITS?",
		Icon = "CoinStack",
		OnClose = close,
		Decor = false,
	})
	popup = win.Frame
	local body = win.Body
	Cartoon.Burst(body, Color3.fromRGB(255, 215, 90), 220, { Position = UDim2.fromOffset(80, 92), ImageTransparency = 0.6, ZIndex = 3 })
	Cartoon.Icon(body, if def.Grant.Credits >= 25000 then "Chest" else "CoinStack", 96, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(80, 92), ZIndex = 4 })
	Cartoon.Text(body, `You need {comma(need)} more`, 18, { Position = UDim2.fromOffset(150, 18), Size = UDim2.new(1, -164, 0, 22), TextScaled = true, ZIndex = 4 })
	Cartoon.Text(body, `+{comma(def.Grant.Credits)} CREDITS`, 26, { Position = UDim2.fromOffset(150, 50), Size = UDim2.new(1, -164, 0, 30), TextColor3 = Color3.fromRGB(255, 215, 90), TextScaled = true, ZIndex = 4 })
	Cartoon.BodyText(body, if def.Badge then `Includes {def.Badge} bonus! Your purchase finishes by itself.` else "Your purchase finishes by itself when they arrive.", 14, {
		Position = UDim2.fromOffset(150, 86),
		Size = UDim2.new(1, -164, 0, 40),
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 4,
	})
	local buy = Cartoon.GlossButton({
		Parent = body,
		Name = "Buy",
		Text = `{ROBUX} {def.Robux}`,
		Color = Color3.fromRGB(70, 205, 80),
		Position = UDim2.new(0, 150, 1, -70),
		Size = UDim2.new(1, -164, 0, 54),
		TextSize = 26,
		ZIndex = 5,
	})
	Cartoon.Shine(buy, 2.5, 16)
	local more = Cartoon.GlossButton({
		Parent = body,
		Name = "More",
		Text = "ALL PACKS",
		Color = Color3.fromRGB(150, 90, 230),
		Position = UDim2.new(0, 14, 1, -60),
		Size = UDim2.fromOffset(124, 44),
		TextSize = 15,
		ZIndex = 5,
	})
	more.Activated:Connect(function()
		close()
		require(UI.HUD).OpenStore("Credits")
	end)
	State.SetMouseFree("TopUp", true)
	Cartoon.PopIn(win.Frame)
	buy.Activated:Connect(function()
		close()
		local before = player:GetAttribute("Credits") or 0
		local res = ShopKit.Invoke("Store", "Prompt", "Product", key)
		if not res.Ok then
			return
		end
		-- retry the original purchase once the Credits land (up to 2 minutes)
		task.spawn(function()
			local start = os.clock()
			while os.clock() - start < 120 do
				if (player:GetAttribute("Credits") or 0) >= before + need then
					retry()
					return
				end
				task.wait(0.5)
			end
		end)
	end)
end

function StoreUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Store"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 80
	gui.Parent = player:WaitForChild("PlayerGui")
	ShopKit.OnMissing = StoreUI.ShowTopUp

	-- server boost pill (top right, under the phase dial): a gold chip with a lightning bolt
	local pill = Cartoon.Card(gui, Color3.fromRGB(255, 190, 40), {
		Name = "Boost",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 142),
		Size = UDim2.fromOffset(232, 38),
		SliceScale = 0.3,
		Visible = false,
	})
	Cartoon.Icon(pill, "Lightning", 34, { Position = UDim2.fromOffset(4, 2), ZIndex = 2 })
	local text = Cartoon.Text(pill, "", 15, { Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -48, 1, -2), TextScaled = true, ZIndex = 2 })
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 16
	cap.Parent = text
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		local left = (ReplicatedStorage:GetAttribute("BoostUntil") or 0) - workspace:GetServerTimeNow()
		pill.Visible = left > 0
		if left > 0 then
			text.Text = string.format("SERVER BOOST x%.1f  %d:%02d", Products.DevProducts.ServerBoost.Multiplier, left // 60, left % 60)
		end
	end)
end

return StoreUI
