-- GeneLabApp: the dino progression path.
--   1. HUNT a species to collect its DNA (kill 1, capture 3, photo 1, apex / boss 3-5)
--   2. SEQUENCE its Primal Serum (DNA + Fossil Shards + Credits; rarer = far more; the FIRST one is free)
--   3. INJECT and play as it: Guardian (helps Rangers) or Rogue (hunts them)
--   4. LEVEL UP and EVOLVE its stats
-- Rarer species are much stronger to play (Config.DinoMode.Rarity Power).
-- v158: one tab per biome (+ Caves and Legends) showing the creatures as you MEET them there
-- (Config.DinoForms): Gummy dinos in Candy Land, the Megalodon in Shipwreck Bay, Toy dinos in the Toy Box...
-- You play as the look you inject. DNA, sequencing and levels stay per species, so every look of a
-- species shares one bar.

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
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local Theme = UIKit.Theme
local CLAY = Color3.fromRGB(86, 67, 57)

local GeneLabApp = {}

local MAGENTA = Color3.fromRGB(220, 50, 200)
local TAB_NAMES = {
	Fernwood = "JUNGLE", Riverbend = "SHIPWRECK", TarPits = "CANDY", Redstone = "TOY BOX",
	Mirelight = "ICE AGE", Cinder = "MAGMA", Caves = "CAVES", Legends = "LEGENDS",
}
local TAB_COLORS = {
	Caves = Color3.fromRGB(120, 110, 150),
	Legends = Color3.fromRGB(235, 165, 40),
}

local grid: ScrollingFrame
local tabSetters: { [string]: (boolean) -> () } = {}
local tabLabels: { [string]: TextButton } = {}
local selected = "Fernwood"
local player = Players.LocalPlayer

local function short(n: number): string
	if n >= 1000 then
		local k = n / 1000
		return (if k == math.floor(k) then tostring(math.floor(k)) else string.format("%.1f", k)) .. "K"
	end
	return tostring(n)
end

local function dinoModel(species: string, theme: string?, locked: boolean): Model?
	local ok, m = pcall(DinoBuilder.Build, species, math.min(DinosConfig.List[species].Size, 12), theme)
	if not ok or not m then
		return nil
	end
	if locked then
		-- a dark silhouette until you've started collecting its DNA
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Color = Color3.fromRGB(28, 26, 30)
				p.Material = Enum.Material.SmoothPlastic
				p.MaterialVariant = ""
			end
		end
	end
	return m
end

local function groupById(id: string)
	for _, g in DinoForms.Groups do
		if g.Id == id then
			return g
		end
	end
	return DinoForms.Groups[1]
end

-- a group has a dino whose serum is waiting to be made (a "!" on its tab)
local function groupReady(g): boolean
	local unlocked = ClientData.Get("DinoSpecies") or {}
	local dna = ClientData.Get("DinoDNA") or {}
	for _, f in g.Forms do
		local def = DinosConfig.List[f.Species]
		if not unlocked[f.Species] and (dna[f.Species] or 0) >= (DinoMode.DNARequired[def.Danger] or 20) then
			return true
		end
	end
	return false
end

local function paintTabs()
	for _, g in DinoForms.Groups do
		local set = tabSetters[g.Id]
		if set then
			set(g.Id == selected)
		end
		local b = tabLabels[g.Id]
		local label = b and b:FindFirstChildWhichIsA("TextLabel", true)
		if label and label:IsA("TextLabel") then
			label.Text = (TAB_NAMES[g.Id] or g.Name) .. (if groupReady(g) then " !" else "")
		end
	end
end

local function render()
	for _, c in grid:GetChildren() do
		if c:IsA("GuiButton") or c:IsA("ImageLabel") then
			c:Destroy()
		end
	end
	paintTabs()
	local unlocked = ClientData.Get("DinoSpecies") or {}
	local dna = ClientData.Get("DinoDNA") or {}
	local levels = ClientData.Get("DinoLevels") or {}
	local current = player:GetAttribute("DinoSpecies")
	local currentForm = player:GetAttribute("DinoFormName")
	local firstFree = next(unlocked) == nil
	local myLevel = player:GetAttribute("ExplorerLevel") or 1
	local group = groupById(selected)
	for i, form in group.Forms do
		local species = form.Species
		local def = DinosConfig.List[species]
		local rarity = DinoMode.Rarity[def.Danger] or DinoMode.Rarity.Docile
		local owned = unlocked[species] == true
		local have = dna[species] or 0
		local need = DinoMode.DNARequired[def.Danger] or 20
		local ready = have >= need
		local shards = DinoMode.ShardCost[def.Danger] or 20
		local credits = DinoMode.CreditCost[def.Danger] or 10000
		local lv = levels[species] or {}
		local playing = current == species and (currentForm == nil or currentForm == form.Name)
		local needLevel = Levels.DinoLevel(species)

		-- v141: the same glossy card as the shops (purple-tinted while you're playing as it)
		local card = Cartoon.Card(grid, if playing then CLAY:Lerp(MAGENTA, 0.35) elseif owned then CLAY:Lerp(Cartoon.GREEN, 0.2) else CLAY, {
			Name = form.Id,
			LayoutOrder = i,
			SliceScale = 0.3,
		}, true) :: any
		Cartoon.Bouncy(card, 1.03, 0.97)

		-- 3D model on a rarity-coloured backdrop
		local art = Instance.new("Frame")
		art.BackgroundColor3 = Color3.new(1, 1, 1)
		art.ClipsDescendants = true
		art.Position = UDim2.fromOffset(8, 8)
		art.Size = UDim2.new(1, -16, 0, 136)
		art.Parent = card
		UIKit.Corner(art, 10)
		UIKit.Stroke(art, UIKit.INK, 2, 0)
		local ag = Instance.new("UIGradient")
		ag.Rotation = 90
		ag.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rarity.Color:Lerp(Color3.new(1, 1, 1), 0.1)),
			ColorSequenceKeypoint.new(0.6, rarity.Color:Lerp(Color3.new(0, 0, 0), 0.45)),
			ColorSequenceKeypoint.new(1, rarity.Color:Lerp(Color3.new(0, 0, 0), 0.7)),
		})
		ag.Parent = art
		Cartoon.Burst(art, Color3.new(1, 1, 1), 200, { ImageTransparency = 0.82 })
		ShopKit.Preview(art, dinoModel(species, form.Theme, not owned and have == 0), 0.7)
		-- rarity pill: sizes itself to the word, so UNCOMMON / LEGENDARY always fit
		local tag = UIKit.Label({
			Text = string.upper(rarity.Name),
			FontFace = Theme.Display,
			TextSize = 11,
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeColor3 = UIKit.INK,
			TextStrokeTransparency = 0,
			TextXAlignment = Enum.TextXAlignment.Center,
			BackgroundTransparency = 0,
			BackgroundColor3 = rarity.Color:Lerp(Color3.new(0, 0, 0), 0.1),
			Position = UDim2.fromOffset(5, 5),
			Size = UDim2.fromOffset(0, 20),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = 3,
			Parent = art,
		})
		local tagPad = Instance.new("UIPadding")
		tagPad.PaddingLeft = UDim.new(0, 8)
		tagPad.PaddingRight = UDim.new(0, 8)
		tagPad.Parent = tag
		UIKit.Corner(tag, 10)
		UIKit.Stroke(tag, UIKit.INK, 2, 0)
		Cartoon.Text(art, string.format("POWER x%.2f", rarity.Power), 11, { TextColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.45), Position = UDim2.fromOffset(7, 29), Size = UDim2.fromOffset(110, 14), ZIndex = 3 })
		-- when you meet it (bottom-left): DAY / NIGHT
		if form.When then
			local night = form.When == "NIGHT"
			local chip = Cartoon.Card(art, if night then Color3.fromRGB(60, 60, 130) else Color3.fromRGB(230, 170, 40), {
				Position = UDim2.new(0, 5, 1, -25),
				Size = UDim2.fromOffset(if form.When == "DAY & NIGHT" then 96 else 58, 20),
				SliceScale = 0.14,
				ZIndex = 3,
			})
			Cartoon.Text(chip, form.When, 10, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		end

		if owned then
			local hasPts = (lv.Points or 0) > 0
			local badge = Cartoon.Card(art, if hasPts then Color3.fromRGB(255, 186, 50) else Color3.fromRGB(70, 56, 50), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 5), Size = UDim2.fromOffset(84, 19), SliceScale = 0.14, ZIndex = 3 })
			Cartoon.Text(badge, `LV {lv.Level or 1}` .. (if hasPts then `  +{lv.Points} PTS` else ""), 10, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 4 })
			local evo = Cartoon.GlossButton({
				Parent = art,
				Name = "Evolve",
				Text = "EVOLVE",
				Color = Cartoon.PURPLE,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -5, 0, 28),
				Size = UDim2.fromOffset(84, 26),
				TextSize = 12,
				ZIndex = 4,
			})
			if hasPts then
				Cartoon.Shine(evo, 3, 8)
			end
			evo.Activated:Connect(function()
				require(UI.DinoEvolveUI).Open(species)
			end)
		end

		Cartoon.Text(card, string.upper(form.Name), 15, { TextColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.45), TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(10, 149), Size = UDim2.new(1, -20, 0, 18) })
		local abilities = {}
		for _, a in DinoMode.Abilities[species] or {} do
			table.insert(abilities, a.Name)
		end
		Cartoon.BodyText(card, table.concat(abilities, " · "), 11, { TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(240, 225, 205), Position = UDim2.fromOffset(10, 169), Size = UDim2.new(1, -20, 0, 28) })

		-- DNA progress: a chunky bar
		local k = math.clamp(have / need, 0, 1)
		Cartoon.Text(card, if owned then "SERUM SEQUENCED" else `DNA  {math.min(have, need)}/{need}`, 11, { TextColor3 = if owned or ready then Color3.fromRGB(150, 245, 160) else Color3.new(1, 1, 1), Position = UDim2.fromOffset(10, 199), Size = UDim2.new(1, -20, 0, 14) })
		local track = Instance.new("Frame")
		track.BackgroundColor3 = Color3.fromRGB(40, 30, 27)
		track.BorderSizePixel = 0
		track.Position = UDim2.fromOffset(10, 215)
		track.Size = UDim2.new(1, -20, 0, 11)
		track.Parent = card
		UIKit.Corner(track, 6)
		UIKit.Stroke(track, UIKit.INK, 2, 0)
		local fill = Instance.new("Frame")
		fill.BorderSizePixel = 0
		fill.BackgroundColor3 = if owned or ready then Color3.fromRGB(110, 230, 130) else rarity.Color
		fill.Size = UDim2.fromScale(if owned then 1 else k, 1)
		fill.Parent = track
		UIKit.Corner(fill, 6)
		local fg = Instance.new("UIGradient")
		fg.Rotation = 90
		fg.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 175, 165))
		fg.Parent = fill
		if not owned then
			local cost = if firstFree then "YOUR FIRST DINO IS FREE!" else `+ {shards} SHARDS · {short(credits)} CR`
			Cartoon.BodyText(card, cost, 10, { TextColor3 = if firstFree then Color3.fromRGB(255, 214, 110) else Color3.fromRGB(220, 200, 180), TextWrapped = false, Position = UDim2.fromOffset(10, 229), Size = UDim2.new(1, -20, 0, 13) })
		end

		local text, color, onClick
		if playing then
			text, color = "REVERT TO RANGER", Cartoon.RED
			onClick = function()
				ShopKit.Invoke("DinoMode", "Revert", species)
			end
		elseif owned and myLevel < needLevel then
			text, color = `PLAY AT LEVEL {needLevel}`, Color3.fromRGB(128, 114, 106)
		elseif owned then
			text, color = "INJECT: PLAY AS IT", MAGENTA
			onClick = function()
				ShopKit.Invoke("DinoMode", "Inject", species, form.Theme)
			end
		elseif ready then
			text, color = if firstFree then "SEQUENCE: FREE!" else "SEQUENCE SERUM", Cartoon.GREEN
			onClick = function()
				ShopKit.Invoke("DinoMode", "Unlock", species)
			end
		else
			text, color = if have == 0 then "HUNT IT FOR DNA" else `NEED {need - have} MORE DNA`, Color3.fromRGB(128, 114, 106)
		end
		local button = Cartoon.GlossButton({
			Parent = card,
			Name = "Action",
			Text = text,
			Color = color,
			Position = UDim2.new(0, 8, 1, -40),
			Size = UDim2.new(1, -16, 0, 34),
			TextSize = 14,
			ZIndex = 2,
		})
		if onClick then
			button.Activated:Connect(onClick)
		end
		if (ready and not owned) or (owned and not playing and myLevel >= needLevel and current == nil) then
			Cartoon.Shine(button, 3, 10)
		end
	end
	grid.CanvasPosition = Vector2.zero
end

function GeneLabApp.Build(container: Frame)
	Cartoon.TitleText(container, "GENE LAB", 26, { TextColor3 = Color3.fromRGB(245, 130, 235), Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.3, 0, 0, 30) })
	-- the path, as four numbered chips
	local path = Instance.new("Frame")
	path.BackgroundTransparency = 1
	path.Position = UDim2.fromOffset(14, 40)
	path.Size = UDim2.new(1, -28, 0, 30)
	path.Parent = container
	local pl = Instance.new("UIListLayout")
	pl.FillDirection = Enum.FillDirection.Horizontal
	pl.Padding = UDim.new(0, 6)
	pl.VerticalAlignment = Enum.VerticalAlignment.Center
	pl.Parent = path
	for i, text in { "GET DNA: HUNT / CAPTURE / PHOTO", "SEQUENCE SERUM", "INJECT: PLAY AS IT", "LEVEL UP + EVOLVE" } do
		local chip = Cartoon.Card(path, Color3.fromRGB(130, 60, 150), { Name = "Step" .. i, Size = UDim2.fromOffset(if i == 1 then 240 else 170, 30), LayoutOrder = i, SliceScale = 0.16 })
		Cartoon.TitleText(chip, tostring(i), 18, { TextColor3 = Color3.fromRGB(255, 214, 110), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 3), Size = UDim2.fromOffset(20, 24) })
		Cartoon.Text(chip, text, 12, { Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -32, 1, 0) })
	end

	-- side you inject as: Guardian (blue eyes, helps Rangers) or Rogue (red eyes, hunts them)
	local sideButtons = {}
	local function paintSides()
		local pref = player:GetAttribute("DinoSide") or player:GetAttribute("PreferredDinoSide") or DinoMode.DefaultSide
		for side, b in sideButtons do
			local cfg = DinoMode.Sides[side]
			local on = pref == side
			b.ImageColor3 = if on then cfg.Color else Color3.fromRGB(110, 92, 82)
		end
	end
	for i, side in { "Good", "Bad" } do
		local cfg = DinoMode.Sides[side]
		local b = Cartoon.Card(container, Color3.fromRGB(110, 92, 82), {
			Name = "Side" .. side,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14 - (2 - i) * 108, 0, 6),
			Size = UDim2.fromOffset(102, 32),
			SliceScale = 0.18,
		}, true) :: any
		Cartoon.Bouncy(b, 1.06, 0.94)
		Cartoon.Text(b, string.upper(cfg.Name), 14, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
		b.Activated:Connect(function()
			ShopKit.Invoke("DinoMode", "SetSide", side)
			task.wait(0.2)
			paintSides()
		end)
		sideButtons[side] = b
	end
	paintSides()
	player:GetAttributeChangedSignal("PreferredDinoSide"):Connect(paintSides)
	player:GetAttributeChangedSignal("DinoSide"):Connect(paintSides)

	-- v158: one tab per biome: the dinos you meet there, in the look you meet them in
	local tabs = Instance.new("ScrollingFrame")
	tabs.Name = "BiomeTabs"
	tabs.BackgroundTransparency = 1
	tabs.BorderSizePixel = 0
	tabs.Position = UDim2.fromOffset(10, 76)
	tabs.Size = UDim2.new(1, -20, 0, 44)
	tabs.ScrollingDirection = Enum.ScrollingDirection.X
	tabs.ScrollBarThickness = 4
	tabs.AutomaticCanvasSize = Enum.AutomaticSize.X
	tabs.CanvasSize = UDim2.new()
	tabs.ElasticBehavior = Enum.ElasticBehavior.Never
	tabs.Parent = container
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0, 6)
	tl.VerticalAlignment = Enum.VerticalAlignment.Center
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Parent = tabs
	local tp = Instance.new("UIPadding")
	tp.PaddingLeft = UDim.new(0, 2)
	tp.Parent = tabs
	for i, g in DinoForms.Groups do
		local b, set = Cartoon.Button({
			Parent = tabs,
			Name = g.Id,
			Text = TAB_NAMES[g.Id] or g.Name,
			Color = TAB_COLORS[g.Id] or Levels.BiomeColors[g.Id] or Cartoon.PURPLE,
			LayoutOrder = i,
			Size = UDim2.fromOffset(112, 36),
			TextSize = 13,
		})
		tabSetters[g.Id] = set
		tabLabels[g.Id] = b
		b.Activated:Connect(function()
			selected = g.Id
			render()
		end)
	end

	grid = ShopKit.Grid(container, Vector2.new(160, 220))
	grid.Position = UDim2.fromOffset(10, 124)
	grid.Size = UDim2.new(1, -20, 1, -132)

	-- open on the biome you're in (or the first one with a serum waiting)
	local here = player:GetAttribute("Biome")
	selected = "Fernwood"
	for _, g in DinoForms.Groups do
		if groupReady(g) then
			selected = g.Id
			break
		end
	end
	if type(here) == "string" and TAB_NAMES[here] and not groupReady(groupById(selected)) then
		selected = here
	end
	render()
	ClientData.Changed:Connect(function(key)
		if key == "DinoSpecies" or key == "DinoDNA" or key == "DinoLevels" then
			render()
		end
	end)
	player:GetAttributeChangedSignal("DinoSpecies"):Connect(render)
	player:GetAttributeChangedSignal("DinoFormName"):Connect(render)
end

return {
	Id = "GeneLab",
	Title = "Gene Lab",
	Order = 7,
	Build = GeneLabApp.Build,
}
