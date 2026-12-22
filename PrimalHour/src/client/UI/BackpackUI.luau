-- BackpackUI (v108): everything you carry, opened by the backpack button left of the quick bar.
--   GUNS       every gun / melee weapon you own   -> EQUIP puts it in the gun bar and in your hands
--   UTILITY    heals, throwables, turrets, gadgets -> EQUIP puts it in the utility bar
--   FISH       your fish bucket                    -> SHOW OFF holds the fish up for everyone to see
--   MATERIALS  crafting materials                  -> info only
-- Server side: ShopService SetHotbar / SetUtilityBar, FishingService Flex.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Weapons = require(Shared.Config.Weapons)
local Fishing = require(Shared.Config.Fishing)
local Loot = require(Shared.Config.Loot)
local Icons = require(Shared.Config.Icons)
local Items = require(Shared.Modules.Items)
local ItemModels = require(Shared.Modules.ItemModels)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local State = require(Controllers.State)
local Cartoon = require(UI.Cartoon)
local ShopKit = require(UI.ShopKit)
local UIKit = require(UI.UIKit)
local NotifyUI = require(UI.NotifyUI)

local player = Players.LocalPlayer

local BackpackUI = {}

local RARITY_COLOR = {
	Junk = Color3.fromRGB(168, 137, 119),
	Common = Color3.fromRGB(175, 180, 185),
	Uncommon = Color3.fromRGB(90, 200, 110),
	Rare = Color3.fromRGB(80, 150, 255),
	Epic = Color3.fromRGB(170, 90, 240),
	Legendary = Color3.fromRGB(255, 160, 30),
	Mythic = Color3.fromRGB(255, 60, 70),
	Rebirth = Color3.fromRGB(70, 235, 255),
}
local LEATHER = Color3.fromRGB(125, 85, 50)
local GREEN = Color3.fromRGB(70, 175, 75)
local BLUE = Color3.fromRGB(60, 140, 230)
local GOLD = Color3.fromRGB(230, 170, 40)
local GREY = Color3.fromRGB(128, 114, 106)
local CLAY = Color3.fromRGB(107, 59, 38) -- v141 card colour
local RARITY_RANK = { Junk = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Rebirth = 7 }

local W, H = 760, 430
local gui: ScreenGui
local panel: Frame
local grid: ScrollingFrame
local detail: GuiObject
local selectTab: (string) -> ()
local tab = "Guns"
local selected: string? = nil
local busy = false

-- Entries ---------------------------------------------------------------------------------------------
-- { Id, Name, Rarity, Count?, Kind = "Gun" | "Utility" | "Fish" | "Material", Desc }

local function entries(which: string): { any }
	local list = {}
	if which == "Guns" then
		for id, owned in ClientData.Get("Weapons") or {} do
			local def = Weapons.List[id]
			if def then
				local tier = type(owned) == "table" and owned.Tier or 1
				table.insert(list, { Id = id, Name = def.Name, Rarity = def.Rarity or "Common", Kind = "Gun",
					Desc = `{def.Category or "Weapon"} · Tier {tier}` })
			end
		end
	elseif which == "Utility" then
		local cons = ClientData.Get("Consumables") or {}
		local gads = ClientData.Get("Gadgets") or {}
		for id, n in cons do
			local info = Items.Get(id)
			if info and n > 0 then
				local d = info.Def
				local what = if d.Heal then `Heals {d.Heal} HP` elseif d.Thrown then "Throw it where you aim" elseif d.Placed then "Place it where you aim" else "Use it any time"
				table.insert(list, { Id = id, Name = d.Name, Rarity = d.Rarity or "Common", Count = n, Kind = "Utility", Desc = what })
			end
		end
		-- v114: the tools (everyone has the Pickaxe; the rod once you own one)
		local data = { Fishing = ClientData.Get("Fishing"), Gadgets = gads, Weapons = {}, Consumables = {} }
		for _, id in { "Pickaxe", "FishingRod" } do
			local info = Items.Get(id)
			if info and Items.Owns(data, id) then
				table.insert(list, { Id = id, Name = info.Def.Name, Rarity = "Common", Kind = "Utility", Desc = info.Def.Description or "" })
			end
		end
		for id, owned in gads do
			local info = Items.Get(id)
			if info and owned and not info.Def.Tool then
				table.insert(list, { Id = id, Name = info.Def.Name, Rarity = info.Def.Rarity or "Common", Kind = if info.Def.Passive then "Passive" else "Utility",
					Desc = info.Def.Description or "" })
			end
		end
	elseif which == "Fish" then
		local bag = (ClientData.Get("Fishing") or {}).Fish or {}
		for i, id in Fishing.FishOrder do
			local n = bag[id] or 0
			local def = Fishing.Fish[id]
			if n > 0 and def then
				table.insert(list, { Id = id, Name = def.Name, Rarity = def.Rarity, Count = n, Kind = "Fish", Order = i,
					Desc = `Caught in {if def.Zone == "Lava" then "the lava" else "the river"}. Sells for {def.Price} CR at a Fishing Hut.` })
			end
		end
	else
		local mats = ClientData.Get("Materials") or {}
		for i, id in Loot.MaterialOrder do
			local n = mats[id] or 0
			local def = Loot.Materials[id]
			if n > 0 and def then
				table.insert(list, { Id = id, Name = def.Name, Rarity = def.Rarity, Count = n, Kind = "Material", Order = i, Desc = def.Desc or "" })
			end
		end
	end
	if which == "Fish" or which == "Materials" then
		table.sort(list, function(a, b)
			return a.Order < b.Order
		end)
	else
		table.sort(list, function(a, b)
			local ra, rb = RARITY_RANK[a.Rarity] or 0, RARITY_RANK[b.Rarity] or 0
			if ra ~= rb then
				return ra > rb
			end
			return a.Name < b.Name
		end)
	end
	return list
end

-- Where is this item on your bars right now? (slot 1-10 or nil)
local function barSlot(id: string): number?
	local hb = ClientData.Get("Hotbar") or {}
	local ub = ClientData.Get("UtilityBar") or {}
	for i = 1, Items.BarSize do
		if hb[i] == id then
			return i
		end
		if ub[i] == id then
			return i + Items.BarSize
		end
	end
	return nil
end

-- Pictures --------------------------------------------------------------------------------------------

local function render(parent: Instance, id: string, size: number, color: Color3)
	if Icons.HasItem(id) then
		local medal = Cartoon.ItemMedal(parent, size, color, id)
		medal.AnchorPoint = Vector2.new(0.5, 0)
		medal.Position = UDim2.new(0.5, 0, 0, 6)
		medal.ZIndex = 3
		medal:FindFirstChild("Icon").ZIndex = 4
		return
	end
	local ok, model = pcall(ItemModels.Build, id)
	if not ok or not model then
		return
	end
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.AnchorPoint = Vector2.new(0.5, 0)
	vp.Position = UDim2.new(0.5, 0, 0, 4)
	vp.Size = UDim2.fromOffset(size + 10, size)
	vp.Ambient = Color3.fromRGB(215, 212, 200)
	vp.LightColor = Color3.fromRGB(255, 248, 235)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.4)
	vp.ZIndex = 4
	vp.Parent = parent
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	model:PivotTo(CFrame.new())
	model.Parent = vp
	local cf, s = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local dist = math.max(s.X, s.Y, s.Z) * 1.75 + 0.3
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(-dist, dist * 0.22, -dist * 0.08), cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	require(script.Parent.ViewportInk).Add(vp, model) -- v128 cartoon outline
end

local function txt(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = Cartoon.Text(parent, text, size, props)
	l.TextXAlignment = (props and props.TextXAlignment) or Enum.TextXAlignment.Left
	return l
end

local function small(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = UIKit.Label({ Text = text, TextSize = size, TextColor3 = Color3.fromRGB(235, 228, 210), TextWrapped = true, Parent = parent })
	for k, v in props or {} do
		(l :: any)[k] = v
	end
	return l
end

-- Actions ---------------------------------------------------------------------------------------------

local Loadout = require(UI.Loadout)

local function equip(e)
	Loadout.Equip(e.Id, { Hold = true })
end

local function flex(e)
	local showing = player.Character and player.Character:GetAttribute("FlexFish") == e.Id
	ShopKit.Invoke("Fishing", "Flex", if showing then nil else e.Id)
	if not showing then
		BackpackUI.Close()
	end
end

-- Drawing ---------------------------------------------------------------------------------------------

local redraw: () -> ()

local function drawDetail(e)
	for _, c in detail:GetChildren() do
		if not c:IsA("UICorner") and not c:IsA("UIStroke") then
			c:Destroy()
		end
	end
	if not e then
		local empty = small(detail, if tab == "Fish" then "No fish yet! Find a fishing spot, face the water and press B."
			elseif tab == "Materials" then "No materials yet. Dino kills, fossil digs, amber and fishing all drop them."
			else "Pick something on the left to see it here.", 14,
			{ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center })
		empty.TextColor3 = Color3.fromRGB(200, 195, 180)
		return
	end
	local color = RARITY_COLOR[e.Rarity] or LEATHER
	local pic = Instance.new("Frame")
	pic.BackgroundTransparency = 1
	pic.Position = UDim2.fromOffset(0, 8)
	pic.Size = UDim2.new(1, 0, 0, 120)
	pic.Parent = detail
	render(pic, e.Id, 110, color)
	Cartoon.TitleText(detail, string.upper(e.Name), 21, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(12, 132), Size = UDim2.new(1, -24, 0, 26), ZIndex = 3, TextColor3 = Cartoon.Lighten(color, 0.45) })
	small(detail, if e.Count then `{e.Rarity}  ·  you have {e.Count}` else e.Rarity, 13, { Position = UDim2.fromOffset(12, 160), Size = UDim2.new(1, -24, 0, 18), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color })
	small(detail, e.Desc or "", 12, { Position = UDim2.fromOffset(14, 182), Size = UDim2.new(1, -28, 0, 44), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top })

	local text, col, enabled, fn
	if e.Kind == "Gun" or e.Kind == "Utility" then
		local slot = barSlot(e.Id)
		local holding = slot ~= nil and State.ActiveSlot == slot
		text = if holding then "IN YOUR HANDS" elseif slot then "TAKE IT OUT" else "EQUIP"
		col = if e.Kind == "Gun" then GREEN else BLUE
		enabled = not holding
		fn = function()
			equip(e)
		end
		-- say plainly where it is (v110)
		local barName = if e.Kind == "Gun" then "GUN BAR" else "UTILITY BAR"
		local status = if slot then `On your {barName}  ·  key {(slot - 1) % Items.BarSize + 1}` else `Not on your {barName} yet`
		small(detail, status, 13, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -64), Size = UDim2.new(1, -24, 0, 18), ZIndex = 3,
			TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = if slot then Color3.fromRGB(150, 235, 140) else Color3.fromRGB(255, 210, 140) })
		if slot and e.Kind == "Gun" then
			local off = Cartoon.Card(detail, Cartoon.RED, {
				Name = "TakeOff",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -8, 0, 8),
				Size = UDim2.fromOffset(34, 32),
				SliceScale = 0.22,
				ZIndex = 5,
			}, true) :: any
			Cartoon.Icon(off, "Close", 22, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 6 })
			Cartoon.Bouncy(off, 1.1)
			local tip = small(detail, "take off bar", 10, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 40), Size = UDim2.fromOffset(70, 12), ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Right })
			tip.TextColor3 = Color3.fromRGB(230, 170, 160)
			off.Activated:Connect(function()
				if busy then
					return
				end
				busy = true
				Loadout.Remove(e.Id)
				busy = false
				redraw()
			end)
		end
	elseif e.Kind == "Fish" then
		local showing = player.Character and player.Character:GetAttribute("FlexFish") == e.Id
		text = if showing then "PUT IT AWAY" else "SHOW OFF!"
		col = if showing then GREY else GOLD
		enabled = true
		fn = function()
			flex(e)
		end
	elseif e.Kind == "Passive" then
		text, col, enabled = "WORKS ON ITS OWN", GREY, false
	else
		text, col, enabled = "USED FOR CRAFTING", GREY, false
	end
	local b = Cartoon.GlossButton({
		Parent = detail,
		Name = "Action",
		Text = text,
		Color = if enabled then col else GREY,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -28, 0, 46),
		TextSize = 17,
		ZIndex = 4,
	})
	if enabled and e.Kind == "Fish" then
		Cartoon.Shine(b, 3.5, 14)
	end
	if enabled then
		b.Activated:Connect(function()
			if busy then
				return
			end
			busy = true
			fn()
			busy = false
			redraw()
		end)
	end
end

redraw = function()
	if not panel or not panel.Visible then
		return
	end
	-- v145: tiles are updated in place. Only a tile whose look changed (picked, count, bar slot...) is
	-- rebuilt; the rest stay, so equipping no longer rebuilds the whole bag or scrolls it to the top.
	local keepScroll = grid.CanvasPosition
	local old: { [string]: GuiObject } = {}
	for _, c in grid:GetChildren() do
		if c:IsA("GuiObject") then
			local key = c:GetAttribute("EntryKey")
			if key and not old[key] then
				old[key] = c
			else
				c:Destroy()
			end
		end
	end
	local list = entries(tab)
	local found = nil
	for _, e in list do
		if e.Id == selected then
			found = e
		end
	end
	if not found then
		found = list[1]
		selected = found and found.Id
	end
	for i, e in list do
		local key = `{tab}:{e.Kind or ""}:{e.Id}`
		local slotNow = (e.Kind == "Gun" or e.Kind == "Utility") and barSlot(e.Id)
		local showing = e.Kind == "Fish" and player.Character and player.Character:GetAttribute("FlexFish") == e.Id
		local sig = `{e.Name}|{e.Rarity or ""}|{e.Count or ""}|{slotNow or 0}|{showing == true}|{e.Id == selected}`
		local prev = old[key]
		if prev then
			old[key] = nil
			if prev:GetAttribute("EntrySig") == sig then
				prev.LayoutOrder = i
				continue
			end
			prev:Destroy()
		end
		local color = RARITY_COLOR[e.Rarity] or LEATHER
		local tile = Instance.new("TextButton")
		tile.Text = ""
		tile.AutoButtonColor = false
		tile.BackgroundTransparency = 1
		tile.LayoutOrder = i
		tile:SetAttribute("EntryKey", key)
		tile:SetAttribute("EntrySig", sig)
		tile.Parent = grid
		-- v141: glossy cards (the picked one is bright with a gold ring)
		local slab = Cartoon.Card(tile, if e.Id == selected then Cartoon.Lighten(color, 0.12) else CLAY:Lerp(color, 0.35), {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			SliceScale = 0.3,
			ZIndex = 2,
		})
		if e.Id == selected then
			local ring = Instance.new("Frame")
			ring.Name = "Ring"
			ring.BackgroundTransparency = 1
			ring.Size = UDim2.fromScale(1, 1)
			ring.ZIndex = 2
			ring.Parent = slab
			UIKit.Corner(ring, 14)
			UIKit.Stroke(ring, Color3.fromRGB(255, 215, 70), 3.5, 0)
		end
		render(tile, e.Id, 64, color)
		txt(tile, e.Name, 12, { Position = UDim2.new(0, 4, 1, -24), Size = UDim2.new(1, -8, 0, 18), ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Center, TextScaled = true })
		if e.Count then
			txt(tile, `x{e.Count}`, 14, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(40, 18), ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Right })
		end
		local slot = (e.Kind == "Gun" or e.Kind == "Utility") and barSlot(e.Id)
		if slot then
			local badge = Instance.new("Frame")
			badge.BackgroundColor3 = if e.Kind == "Gun" then GREEN else BLUE
			badge.Position = UDim2.fromOffset(5, 5)
			badge.Size = UDim2.fromOffset(22, 22)
			badge.ZIndex = 6
			badge.Parent = tile
			UIKit.Corner(badge, 11)
			UIKit.Stroke(badge, Cartoon.INK, 2, 0)
			txt(badge, tostring((slot - 1) % Items.BarSize + 1), 13, { Size = UDim2.fromScale(1, 1), ZIndex = 7, TextXAlignment = Enum.TextXAlignment.Center })
		end
		if e.Kind == "Fish" and player.Character and player.Character:GetAttribute("FlexFish") == e.Id then
			txt(tile, "SHOWING", 11, { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(70, 16), ZIndex = 7, TextColor3 = GOLD })
		end
		tile.MouseEnter:Connect(function()
			TweenService:Create(slab, TweenInfo.new(0.1), { Size = UDim2.new(1, 6, 1, 6), Position = UDim2.fromOffset(-3, -3) }):Play()
		end)
		tile.MouseLeave:Connect(function()
			TweenService:Create(slab, TweenInfo.new(0.1), { Size = UDim2.fromScale(1, 1), Position = UDim2.new() }):Play()
		end)
		tile.Activated:Connect(function()
			selected = e.Id
			redraw()
		end)
	end
	for _, c in old do
		c:Destroy() -- entries that are gone
	end
	grid.CanvasPosition = keepScroll
	drawDetail(found)
end

-- Panel -----------------------------------------------------------------------------------------------

function BackpackUI.IsOpen(): boolean
	return panel ~= nil and panel.Visible
end

function BackpackUI.Close()
	if panel and panel.Visible then
		panel.Visible = false
		State.SetMouseFree("Backpack", false)
	end
end

function BackpackUI.Open(which: string?)
	if which then
		tab = which
	end
	panel.Visible = true
	State.SetMouseFree("Backpack", true)
	local scale = panel:FindFirstChildOfClass("UIScale") :: UIScale
	local fit = scale:GetAttribute("Fit") or 1
	scale.Scale = fit * 0.85
	panel.Position = UDim2.new(0.5, 0, 1, -150)
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = fit }):Play()
	TweenService:Create(panel, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 1, -170) }):Play()
	selectTab(tab)
end

function BackpackUI.Toggle()
	if BackpackUI.IsOpen() then
		BackpackUI.Close()
	else
		-- open on the page that matches the bar you're looking at
		BackpackUI.Open(if State.BarPage == "Utility" then "Utility" else nil)
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Backpack"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 55
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.BackgroundTransparency = 1
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -170)
	panel.Size = UDim2.fromOffset(W, H)
	panel.Visible = false
	panel.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function fit()
		local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local s = math.min(require(Controllers.Device).MenuScale(), (vp.X - 20) / W, (vp.Y - 200) / H)
		s = math.max(s, 0.5)
		scale:SetAttribute("Fit", s)
		scale.Scale = s
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	Cartoon.Slab(panel, LEATHER, 0.6)
	-- v141: the dark well of the new windows + a glossy clay card for the details
	local inner = Instance.new("Frame")
	inner.BackgroundColor3 = Cartoon.WELL
	inner.BackgroundTransparency = 0.04
	inner.Position = UDim2.fromOffset(16, 104)
	inner.Size = UDim2.new(1, -32 - 250, 1, -120)
	inner.ZIndex = 2
	inner.Parent = panel
	UIKit.Corner(inner, 14)
	UIKit.Stroke(inner, Cartoon.INK, 2.5, 0)

	detail = Cartoon.Card(panel, CLAY, {
		Name = "Detail",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 104),
		Size = UDim2.new(0, 240, 1, -120),
		SliceScale = 0.35,
		ZIndex = 2,
	})

	-- header: backpack medal, title, close
	local medal = Instance.new("ImageLabel")
	medal.BackgroundTransparency = 1
	medal.Image = Icons.Pre.Medallion
	medal.ImageColor3 = Color3.fromRGB(230, 190, 130)
	medal.Position = UDim2.fromOffset(-14, -22)
	medal.Size = UDim2.fromOffset(84, 84)
	medal.ZIndex = 6
	medal.Parent = panel
	local bag = Instance.new("ImageLabel")
	bag.BackgroundTransparency = 1
	bag.AnchorPoint = Vector2.new(0.5, 0.5)
	bag.Position = UDim2.fromScale(0.5, 0.5)
	bag.Size = UDim2.fromScale(0.8, 0.8)
	bag.ZIndex = 7
	Icons.UIImage(bag, "Backpacks")
	bag.Parent = medal
	Cartoon.TitleText(panel, "BACKPACK", 32, { Position = UDim2.fromOffset(80, 8), Size = UDim2.new(1, -200, 0, 38), ZIndex = 3 })
	Cartoon.BodyText(panel, "Everything you carry. Equip gear, show off your fish!", 14, { Position = UDim2.fromOffset(82, 42), Size = UDim2.new(1, -200, 0, 18), ZIndex = 3, TextWrapped = false, TextColor3 = Color3.fromRGB(255, 232, 200), TextStrokeColor3 = Cartoon.INK, TextStrokeTransparency = 0.5 })

	local x = Cartoon.Card(panel, Cartoon.RED, {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(46, 42),
		SliceScale = 0.3,
		ZIndex = 5,
	}, true) :: any
	Cartoon.Icon(x, "Close", 30, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 6 })
	Cartoon.Bouncy(x, 1.1)
	x.Activated:Connect(BackpackUI.Close)

	local _, sel = Cartoon.TabRow(panel, {
		{ "Guns", "GUNS", "Guns" },
		{ "Utility", "UTILITY", "Gadgets" },
		{ "Fish", "FISH", "Fishing" },
		{ "Materials", "MATERIALS", "Crafting" },
	}, function(id)
		if id ~= tab then
			selected = nil
			if grid then
				grid.CanvasPosition = Vector2.zero -- (v145) a new tab starts at the top
			end
		end
		tab = id
		redraw()
	end, { Position = UDim2.fromOffset(84, 60), Size = UDim2.new(1, -100, 0, 44), Width = 150, Height = 38 })
	selectTab = sel

	grid = Instance.new("ScrollingFrame")
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(6, 6)
	grid.Size = UDim2.new(1, -12, 1, -12)
	grid.ScrollBarThickness = 7
	grid.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.ZIndex = 3
	grid.Parent = inner
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = grid
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(102, 108)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
end

function BackpackUI.Init()
	build()
	ClientData.Changed:Connect(function(key)
		if key == "Weapons" or key == "Gadgets" or key == "Consumables" or key == "Hotbar" or key == "UtilityBar"
			or key == "Fishing" or key == "Materials" then
			redraw()
		end
	end)
	State.Changed:Connect(function(key)
		if key == "ActiveSlot" then
			redraw()
		end
	end)
	local function watch(character: Model)
		character:GetAttributeChangedSignal("FlexFish"):Connect(redraw)
	end
	if player.Character then
		watch(player.Character)
	end
	player.CharacterAdded:Connect(watch)
	-- Tab / Escape closes it, like the other panels
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.Escape then
			BackpackUI.Close()
		end
	end)
end

return BackpackUI
