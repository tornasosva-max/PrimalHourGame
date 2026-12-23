-- GeneLabApp (rebuilt v161 "pictures first"): turn into a dino.
--   1. GET DNA      beat that dino (1), catch it asleep (3), photo (1), apex / boss 3-5
--   2. MAKE IT      DNA + Fossil Shards + Credits; rarer = far more; the FIRST one is free
--   3. PLAY AS IT   GOOD dinos help Rangers (Guardian), BAD dinos hunt them (Rogue)
--   POWER UP opens its evolve screen. Rarer species are much stronger (Config.DinoMode.Rarity Power).
-- v158: one tab per biome (+ Caves and Legends) showing the creatures as you MEET them there
-- (Config.DinoForms): Gummy dinos in Candy Land, the Megalodon in Shipwreck Bay, Toy dinos in the Toy Box...
-- You play as the look you pick. DNA and levels stay per species, so every look of a species shares them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DinosConfig = require(Shared.Config.Dinos)
local DinoMode = require(Shared.Config.DinoMode)
local DinoForms = require(Shared.Config.DinoForms)
local Levels = require(Shared.Config.Levels)
local DinoBuilder = require(Shared.Modules.DinoBuilder)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local PicKit = require(UI.PicKit)

local player = Players.LocalPlayer

local GeneLabApp = {}

local DNA_PINK = Color3.fromRGB(230, 90, 215)
local TAB_NAMES = {
	Fernwood = "JUNGLE", Riverbend = "PIRATES", TarPits = "CANDY", Redstone = "TOYS",
	Mirelight = "ICE", Cinder = "LAVA", Caves = "CAVES", Legends = "LEGENDS",
}
local TAB_COLORS = {
	Caves = Color3.fromRGB(120, 110, 150),
	Legends = Color3.fromRGB(235, 165, 40),
}

local list: any
local panel: any
local tabSetters: { [string]: (boolean) -> () } = {}
local tabButtons: { [string]: TextButton } = {}
local sides: { [string]: any } = {} -- the GOOD / BAD buttons under the panel
local group = "Fernwood"
local selected: { [string]: string? } = {}

local function dinoModel(form)
	return function()
		local ok, m = pcall(DinoBuilder.Build, form.Species, math.min(DinosConfig.List[form.Species].Size, 12), form.Theme)
		return if ok then m else nil
	end
end

local function groupById(id: string)
	for _, g in DinoForms.Groups do
		if g.Id == id then
			return g
		end
	end
	return DinoForms.Groups[1]
end

local function need(species: string): number
	return DinoMode.DNARequired[DinosConfig.List[species].Danger] or 20
end

local function owns(species: string): boolean
	return (ClientData.Get("DinoSpecies") or {})[species] == true
end

local function dna(species: string): number
	return (ClientData.Get("DinoDNA") or {})[species] or 0
end

local function playingAs(form): boolean
	local name = player:GetAttribute("DinoFormName")
	return player:GetAttribute("DinoSpecies") == form.Species and (name == nil or name == form.Name)
end

-- a group has a dino with enough DNA (a "!" on its tab)
local function groupReady(g): boolean
	for _, f in g.Forms do
		if not owns(f.Species) and dna(f.Species) >= need(f.Species) then
			return true
		end
	end
	return false
end

local function paintTabs()
	for _, g in DinoForms.Groups do
		local set, b = tabSetters[g.Id], tabButtons[g.Id]
		if set and b then
			set(g.Id == group)
			local bang = b:FindFirstChild("Bang") :: GuiObject?
			if bang then
				bang.Visible = groupReady(g)
			end
		end
	end
end

local function show(form)
	local species = form.Species
	local def = DinosConfig.List[species]
	local rarity = DinoMode.Rarity[def.Danger] or DinoMode.Rarity.Docile
	local mine, have, want = owns(species), dna(species), need(species)
	local free = next(ClientData.Get("DinoSpecies") or {}) == nil
	local lv = (ClientData.Get("DinoLevels") or {})[species] or {}
	local points = lv.Points or 0
	local playing = playingAs(form)
	local gate = Levels.DinoLevel(species)
	local myLevel = player:GetAttribute("ExplorerLevel") or 1
	local enough = have >= want

	local needs, button, button2, note, needTitle
	if mine then
		if playing then
			button = { Text = "TURN BACK", Icon = "Close", Color = Cartoon.RED, OnTap = function()
				ShopKit.Invoke("DinoMode", "Revert", species)
			end }
		elseif myLevel < gate then
			button = { Text = `PLAY AT LEVEL {gate}`, Icon = "Lock", Color = PicKit.OFF }
		else
			button = { Text = "PLAY AS IT!", Icon = "DinoHead", Color = PicKit.GO, Shine = true, OnTap = function()
				if ShopKit.Invoke("DinoMode", "Inject", species, form.Theme).Ok then
					require(UI.Tablet).Close()
				end
			end }
		end
		button2 = { Text = if points > 0 then `POWER UP! ({points})` else "POWER UP", Icon = "Lightning", Color = if points > 0 then Color3.fromRGB(235, 160, 40) else Cartoon.PURPLE, OnTap = function()
			require(UI.DinoEvolveUI).Open(species)
		end }
		local moves = {}
		for _, a in DinoMode.Abilities[species] or {} do
			table.insert(moves, a.Name)
		end
		note = if #moves > 0 then "Moves: " .. table.concat(moves, ", ") else nil
	else
		local cost = if free then {} else { FossilShards = DinoMode.ShardCost[def.Danger] or 20, Credits = DinoMode.CreditCost[def.Danger] or 10000 }
		local _, canPay, missing
		needs, canPay, missing = PicKit.Cost(cost)
		table.insert(needs, 1, { Id = "DNA", Need = want, Have = have })
		needTitle = if free then "YOUR FIRST ONE IS FREE!" else "YOU NEED"
		if not enough then
			button = { Text = "GO FIND ONE", Icon = "Target", Color = PicKit.FIND, Shine = true, OnTap = function()
				require(UI.FindIt).Dino(species, form.Name)
			end }
		else
			local function make()
				if ShopKit.Invoke("DinoMode", "Unlock", species).Ok then
					PicKit.Yay({ Title = `YOU MADE IT!`, Sub = `Now you can play as {form.Name}!`, Model = dinoModel(form), Color = rarity.Color, Pic = nil, Egg = rarity.Color, Sound = "LevelUp", Time = 2.6 })
				end
			end
			if canPay then
				button = { Text = if free then "MAKE IT FREE!" else "MAKE IT!", Icon = "DNA", Color = PicKit.GO, Shine = true, OnTap = make }
			else
				button = PicKit.FindButton(missing :: string, cost[missing])
				button2 = PicKit.TopUp(needs, make)
			end
		end
	end
	panel:SetHeight(if mine then 424 else 496)
	for _, side in sides do
		side.Button.Visible = mine -- (GOOD or BAD only matters once you can play as it)
	end
	panel:Show({
		Key = form.Id, Name = string.upper(form.Name), Color = rarity.Color, Model = dinoModel(form),
		Tag = if playing then "THIS IS YOU!" elseif mine then `LV {lv.Level or 1}` elseif enough then "READY!" else nil,
		TagColor = if playing or enough then Cartoon.GREEN else Cartoon.PINK,
		Steps = if mine then nil else {
			{ "DNA", 30, "GET DNA", if enough then "done" else "now" },
			{ "Crafting", 30, "MAKE IT", if enough then "now" else "later" },
			{ "DinoHead", 30, "BE IT!", "later" },
		},
		Bars = { { "Skull", "STRONG", (rarity.Power - 0.6) / 1.7, Cartoon.RED } },
		Need = needs, NeedTitle = needTitle,
		OnMissing = function(id: string, n: number)
			if id == "DNA" then
				require(UI.FindIt).Dino(species, form.Name)
			else
				require(UI.FindIt).Start(id, n)
			end
		end,
		Note = note, Button = button, Button2 = button2,
	})
end

local function select(form)
	selected[group] = form.Id
	list:Select(form.Id)
	show(form)
end

local function render()
	if not list then
		return
	end
	paintTabs()
	local g = groupById(group)
	local byId = {}
	local sets: { [string]: { any } } = { Ready = {}, Mine = {}, Get = {} }
	for _, form in g.Forms do
		byId[form.Id] = form
		local mine = owns(form.Species)
		table.insert(sets[if mine then "Mine" elseif dna(form.Species) >= need(form.Species) then "Ready" else "Get"], form)
	end
	local first: any = nil
	local myLevel = player:GetAttribute("ExplorerLevel") or 1
	list:Begin()
	for _, s in { { "Ready", "READY TO MAKE!", PicKit.GO, "Check" }, { "Mine", "YOURS: TAP TO PLAY", PicKit.MINE, "DinoHead" }, { "Get", "GET THEIR DNA", DNA_PINK, "DNA" } } do
		list:Section(g.Id .. s[1], s[2], s[3], s[4])
		for _, form in sets[s[1]] do
			local species = form.Species
			local rarity = DinoMode.Rarity[DinosConfig.List[species].Danger] or DinoMode.Rarity.Docile
			local lv = (ClientData.Get("DinoLevels") or {})[species] or {}
			local have, want = dna(species), need(species)
			first = first or form
			if playingAs(form) then
				first = form
			end
			list:Tile({
				Id = form.Id, Name = string.upper(form.Name), Color = rarity.Color, Model = dinoModel(form),
				Look = if s[1] == "Ready" then "Ready" elseif s[1] == "Get" then "Plain" elseif playingAs(form) then "On" else "Mine",
				Count = if s[1] == "Mine" then `LV {lv.Level or 1}` .. (if (lv.Points or 0) > 0 then " !" else "") else nil,
				Level = if s[1] == "Mine" and myLevel < Levels.DinoLevel(species) then Levels.DinoLevel(species) else nil,
				Price = if s[1] == "Get" then { "DNA", `{have}/{want}`, have > 0 } else nil,
				OnTap = function()
					select(form)
				end,
			})
		end
	end
	list:End()
	local form = byId[selected[group] or ""] or first
	if form then
		select(form)
	end
end

function GeneLabApp.Build(container: Frame)
	-- v158: one tab per biome: the dinos you meet there, in the look you meet them in
	local tabs = Instance.new("ScrollingFrame")
	tabs.Name = "BiomeTabs"
	tabs.BackgroundTransparency = 1
	tabs.BorderSizePixel = 0
	tabs.Position = UDim2.fromOffset(6, 0)
	tabs.Size = UDim2.new(1, -312, 0, 102)
	tabs.ScrollingEnabled = false
	tabs.ScrollBarThickness = 0
	tabs.CanvasSize = UDim2.new()
	tabs.Parent = container
	local tl = Instance.new("UIGridLayout")
	tl.CellSize = UDim2.fromOffset(112, 40)
	tl.CellPadding = UDim2.fromOffset(8, 9)
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Parent = tabs
	local tp = Instance.new("UIPadding")
	tp.PaddingLeft, tp.PaddingTop = UDim.new(0, 4), UDim.new(0, 6)
	tp.Parent = tabs
	for i, g in DinoForms.Groups do
		local b, set = Cartoon.Button({
			Parent = tabs,
			Name = g.Id,
			Text = TAB_NAMES[g.Id] or g.Name,
			Color = TAB_COLORS[g.Id] or Levels.BiomeColors[g.Id] or Cartoon.PURPLE,
			LayoutOrder = i,
			Size = UDim2.fromOffset(112, 40),
			TextSize = 16,
		})
		local bang = PicKit.Badge(b, "!", nil, Color3.fromRGB(235, 60, 50), 24, 8, { Name = "Bang", Position = UDim2.new(1, -6, 0, 5), Visible = false })
		bang.Name = "Bang"
		tabSetters[g.Id] = set
		tabButtons[g.Id] = b
		b.Activated:Connect(function()
			group = g.Id
			list:Top()
			render()
		end)
	end

	list = PicKit.List(container, { Position = UDim2.fromOffset(8, 108), Size = UDim2.new(1, -316, 1, -114), Cell = Vector2.new(144, 142) })
	panel = PicKit.Panel(container, { Position = UDim2.new(1, -298, 0, 12), Width = 288, Height = 496 })

	-- GOOD (Guardian: blue eyes, helps Rangers) or BAD (Rogue: red eyes, hunts them)
	local function paintSides()
		local pref = player:GetAttribute("DinoSide") or player:GetAttribute("PreferredDinoSide") or DinoMode.DefaultSide
		for side, s in sides do
			local on = pref == side
			s.Button.ImageColor3 = if on then DinoMode.Sides[side].Color else Color3.fromRGB(46, 59, 154)
			s.Label.TextTransparency = if on then 0 else 0.35
		end
	end
	for i, s in { { "Good", "GOOD DINO", "helps people", "Heart" }, { "Bad", "BAD DINO", "hunts people", "Skull" } } do
		local b = Cartoon.Card(container, Color3.fromRGB(46, 59, 154), {
			Name = "Side" .. s[1], Position = UDim2.new(1, -298 + (i - 1) * 147, 0, 444), Size = UDim2.fromOffset(141, 50), SliceScale = 0.25,
		}, true) :: any
		Cartoon.Bouncy(b, 1.05, 0.94)
		Cartoon.Icon(b, s[4], 32, { Position = UDim2.fromOffset(6, 8), ZIndex = 3 })
		local l = Cartoon.Text(b, s[2], 16, { Position = UDim2.fromOffset(42, 6), Size = UDim2.new(1, -46, 0, 20), ZIndex = 3 })
		Cartoon.Text(b, s[3], 13, { Position = UDim2.fromOffset(42, 26), Size = UDim2.new(1, -46, 0, 16), ZIndex = 3 })
		b.Activated:Connect(function()
			ShopKit.Invoke("DinoMode", "SetSide", s[1])
			task.wait(0.2)
			paintSides()
		end)
		sides[s[1]] = { Button = b, Label = l }
	end
	paintSides()
	player:GetAttributeChangedSignal("PreferredDinoSide"):Connect(paintSides)
	player:GetAttributeChangedSignal("DinoSide"):Connect(paintSides)

	local function refresh()
		if require(UI.Tablet).Showing("GeneLab") then
			render()
		end
	end
	ClientData.Changed:Connect(function(key)
		if key == "DinoSpecies" or key == "DinoDNA" or key == "DinoLevels" then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("DinoSpecies"):Connect(refresh)
	player:GetAttributeChangedSignal("DinoFormName"):Connect(refresh)
end

return {
	Id = "GeneLab",
	Title = "Gene Lab",
	Order = 7,
	Build = GeneLabApp.Build,
	OnOpen = function()
		-- open on a biome with a dino ready to make, else the one you're in
		local here = player:GetAttribute("Biome")
		group = if type(here) == "string" and TAB_NAMES[here] then here else "Fernwood"
		if not groupReady(groupById(group)) then
			for _, g in DinoForms.Groups do
				if groupReady(g) then
					group = g.Id
					break
				end
			end
		end
		render()
	end,
}
