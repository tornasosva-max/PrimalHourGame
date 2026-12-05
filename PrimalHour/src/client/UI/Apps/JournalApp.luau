-- JournalApp: the Dino Journal field guide. Undiscovered species show a dark outline
-- and "UNIDENTIFIED". Scanning, killing, tranquilizing or photographing a dino fills in
-- its page: sketch, times, biomes, diet, weak points, danger, research milestones.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DinosConfig = require(Shared.Config.Dinos)
local Biomes = require(Shared.Config.Biomes).List

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local DinoSketch = require(UI.DinoSketch)
local Theme = UIKit.Theme

local JournalApp = {}

local ORDER = {
	"Compsognathus", "Gallimimus", "Parasaurolophus", "Pachycephalosaurus", "Triceratops", "Ankylosaurus",
	"Dilophosaurus", "Pteranodon", "Velociraptor", "Utahraptor", "Therizinosaurus", "Deinosuchus",
	"MireWraith", "AshbornCarnotaurus", "ShadowbackAllosaurus", "GlowjawSpinosaurus", "TyrannusRex", "Cinderwing", "HollowTitan",
}

local grid: ScrollingFrame
local detail: Frame
local cards: { [string]: Frame } = {}
local selected: string? = nil

local function entry(species: string)
	local journal = ClientData.Get("Journal") or {}
	return journal[species]
end

local function discovered(e): boolean
	return e ~= nil and (e.Scanned or (e.Kills or 0) > 0 or (e.Tranqs or 0) > 0 or (e.Photos or 0) > 0)
end

local function weakPointsText(def): string
	local zones = { "Head x2" }
	if def.Form == "Quad" or def.Form == "Sauropod" or def.Look.LowBody then
		table.insert(zones, "Belly x1.5")
	end
	if def.Look.Frill or def.Look.Crest or def.Look.Dome or def.Look.Sail or def.Look.Horns or def.Look.BrowRidges or def.Look.DoubleCrest then
		table.insert(zones, "Crest/Horns x1.75")
	end
	table.insert(zones, "Tail x0.8")
	return table.concat(zones, ", ")
end

local function showDetail(species: string)
	selected = species
	detail:ClearAllChildren()
	local def = DinosConfig.List[species]
	local e = entry(species)
	local known = discovered(e)
	local danger = DinosConfig.DangerClasses[def.Danger]

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = detail

	local art = Instance.new("Frame")
	art.BackgroundColor3 = Color3.fromRGB(226, 214, 186)
	art.Size = UDim2.new(1, 0, 0, 150)
	art.LayoutOrder = 0
	art.Parent = detail
	UIKit.Corner(art, 6)
	DinoSketch.Draw(art, species, not known)

	local order = 0
	local function line(text: string, color: Color3?, size: number?, font: Font?)
		order += 1
		return UIKit.Label({ Text = text, TextSize = size or 13, FontFace = font or Theme.MonoRegular, TextColor3 = color or Theme.Text, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = order, Size = UDim2.new(1, 0, 0, (size or 13) + 2), AutomaticSize = Enum.AutomaticSize.Y, Parent = detail })
	end
	if not known then
		line("UNIDENTIFIED", Theme.TextDim, 22, Theme.Display)
		line(if e and e.Seen then "Sighted. Scan, photograph [P], tranq or kill one to log it." else "Not yet observed.", Theme.TextDim)
		return
	end
	line(string.upper(def.DisplayName), danger.Color, 22, Theme.Display)
	line(`{string.upper(def.Danger)}  ·  {def.Diet}`, danger.Color, 13, Theme.Mono)
	line(def.Description or "", Theme.Text)
	local biomeNames = {}
	for _, b in def.Biomes or {} do
		table.insert(biomeNames, Biomes[b] and Biomes[b].DisplayName or b)
	end
	line("ACTIVE: " .. table.concat(def.Times, ", "), Theme.TextDim)
	line("RANGE: " .. table.concat(biomeNames, ", "), Theme.TextDim)
	line("WEAK POINTS: " .. weakPointsText(def), Theme.Accent)
	line(`PAYOUT: {def.Payout} CR (night x1.75, capture x{DinosConfig.CaptureMultiplier})`, Theme.TextDim)
	line(" ", nil, 6)
	line("RESEARCH", Theme.Accent, 13, Theme.Mono)
	for _, m in DinosConfig.Milestones do
		local have = (e[m.Stat] or 0)
		local done = e.Milestones and e.Milestones[m.Id]
		line(`{if done then "■" else "X"} {m.Stat} {math.min(have, m.Need)}/{m.Need}   +{m.Shards} Fossil Shards`, if done then Color3.fromRGB(110, 220, 140) else Theme.Text)
	end
end

local function refreshCards()
	for species, card in cards do
		local e = entry(species)
		local known = discovered(e)
		local def = DinosConfig.List[species]
		local label = card:FindFirstChild("Name") :: TextLabel
		label.Text = if known then string.upper(def.DisplayName) else "UNIDENTIFIED"
		label.TextColor3 = if known then DinosConfig.DangerClasses[def.Danger].Color else Theme.TextDim
		local art = card:FindFirstChild("Art") :: Frame
		local wasKnown = card:GetAttribute("Known")
		if wasKnown ~= known then
			card:SetAttribute("Known", known)
			art:ClearAllChildren()
			DinoSketch.Draw(art, species, not known)
		end
	end
	if selected then
		showDetail(selected)
	end
end

function JournalApp.Build(container: Frame)
	UIKit.Label({ Text = "DINO JOURNAL", FontFace = Theme.Display, TextSize = 20, TextColor3 = Theme.Accent, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(0.6, 0, 0, 24), Parent = container })
	local countLabel = UIKit.Label({ Text = "", TextSize = 13, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.6, 0, 0, 12), Size = UDim2.new(0.4, -14, 0, 18), Parent = container })

	grid = Instance.new("ScrollingFrame")
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(10, 40)
	grid.Size = UDim2.new(0.58, -10, 1, -50)
	grid.ScrollBarThickness = 5
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.Parent = container
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(150, 120)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	detail = Instance.new("Frame")
	detail.BackgroundTransparency = 1
	detail.Position = UDim2.new(0.58, 14, 0, 40)
	detail.Size = UDim2.new(0.42, -28, 1, -50)
	detail.Parent = container

	for i, species in ORDER do
		local card = Instance.new("TextButton")
		card.Text = ""
		card.LayoutOrder = i
		card.BackgroundColor3 = Theme.PanelLight
		card.AutoButtonColor = true
		card.Parent = grid
		UIKit.Corner(card, 8)
		local art = Instance.new("Frame")
		art.Name = "Art"
		art.BackgroundColor3 = Color3.fromRGB(226, 214, 186)
		art.Position = UDim2.fromOffset(6, 6)
		art.Size = UDim2.new(1, -12, 0, 84)
		art.Parent = card
		UIKit.Corner(art, 6)
		UIKit.Label({ Name = "Name", Text = "", TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(4, 94), Size = UDim2.new(1, -8, 0, 20), TextScaled = true, Parent = card })
		card.Activated:Connect(function()
			showDetail(species)
		end)
		cards[species] = card
	end

	local function update()
		refreshCards()
		local n = 0
		for _, species in ORDER do
			if discovered(entry(species)) then
				n += 1
			end
		end
		countLabel.Text = `{n}/{#ORDER} SPECIES LOGGED`
	end
	update()
	showDetail(ORDER[1])
	ClientData.Changed:Connect(function(key)
		if key == "Journal" then
			update()
		end
	end)
end

return {
	Id = "Journal",
	Title = "Journal",
	Order = 2,
	Build = JournalApp.Build,
}
