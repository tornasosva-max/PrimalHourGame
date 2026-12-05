-- StoreUI: the smart top-up popup (when a purchase is short on Credits, offer the smallest
-- pack that covers the gap, then retry the purchase once the Credits arrive) and the
-- server boost timer pill.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Products = require(Shared.Config.Products)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local StoreUI = {}

local gui: ScreenGui
local popup: Frame?

local CREDIT_PACKS = { "Credits1", "Credits2", "Credits3", "Credits4", "Credits5" }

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

local function button(parent: Instance, text: string, color: Color3, x: number, onClick)
	local b = Instance.new("TextButton")
	b.FontFace = Theme.Mono
	b.TextSize = 13
	b.Text = text
	b.BackgroundColor3 = color
	b.TextColor3 = if color == Theme.Accent then Theme.Panel else Theme.Text
	b.Position = UDim2.new(x, 8, 1, -46)
	b.Size = UDim2.new(0.5, -16, 0, 34)
	b.Parent = parent
	UIKit.Corner(b, 6)
	b.Activated:Connect(onClick)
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
		require(UI.NotifyUI).Toast(`You need {table.concat(parts, ", ")} more. Packs are in the Store app.`, "Warning")
		return
	end
	local key = StoreUI.PackFor(need)
	local def = Products.DevProducts[key]
	popup = UIKit.Panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(380, 170), Parent = gui })
	UIKit.Stroke(popup, Theme.Accent, 2, 0)
	UIKit.Label({ Text = "SHORT ON CREDITS", FontFace = Theme.Display, TextSize = 20, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 24), Parent = popup })
	UIKit.Label({ Text = `You need {need} more Credits.`, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 18), Parent = popup })
	UIKit.Label({ Text = `Get {def.Grant.Credits} Credits for R$ {def.Robux}{if def.Badge then "  (" .. def.Badge .. ")" else ""} and finish the purchase.`, TextSize = 12, TextWrapped = true, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(16, 68), Size = UDim2.new(1, -32, 0, 34), Parent = popup })
	State.SetMouseFree("TopUp", true)
	button(popup, "NOT NOW", Color3.fromRGB(60, 62, 56), 0, close)
	button(popup, `GET  R$ {def.Robux}`, Theme.Accent, 0.5, function()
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

	-- server boost pill (top right, under the phase dial)
	local pill = UIKit.Panel({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 142), Size = UDim2.fromOffset(190, 26), Visible = false, Parent = gui })
	UIKit.Stroke(pill, Color3.fromRGB(255, 200, 60), 1, 0.2)
	local text = UIKit.Label({ TextSize = 12, TextColor3 = Color3.fromRGB(255, 210, 90), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = pill })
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
			text.Text = string.format("SERVER BOOST ×%.1f  %d:%02d", Products.DevProducts.ServerBoost.Multiplier, left // 60, left % 60)
		end
	end)
end

return StoreUI
