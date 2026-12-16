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
local Cartoon = require(UI.Cartoon)
local Theme = UIKit.Theme
local CLAY = Color3.fromRGB(86, 67, 57)
local PICKED = Color3.fromRGB(205, 140, 50) -- the card you're reading
local GOLD_TEXT = Color3.fromRGB(255, 214, 110)
local DIM = Color3.fromRGB(215, 195, 175)
local PAPER = Color3.fromRGB(240, 228, 198)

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
	for sp, c in cards do
		(c :: any).ImageColor3 = if sp == species then PICKED else CLAY
	end
	local def = DinosConfig.List[species]
	local e = entry(species)
	local known = discovered(e)
	local danger = DinosConfig.DangerClasses[def.Danger]

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = detail

	local art = Instance.new("Frame")
	art.BackgroundColor3 = PAPER
	art.Size = UDim2.new(1, 0, 0, 150)
	art.LayoutOrder = 0
	art.Parent = detail
	UIKit.Corner(art, 10)
	UIKit.Stroke(art, UIKit.INK, 2.5, 0)
	DinoSketch.Draw(art, species, not known)

	local order = 0
	local function line(text: string, color: Color3?, size: number?, font: Font?)
		order += 1
		local s = size or 14
		return UIKit.Label({ Text = text, TextSize = s, FontFace = font or Theme.MonoRegular, TextColor3 = color or Cartoon.CREAM, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = if s >= 15 then 0 else 1, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = order, Size = UDim2.new(1, 0, 0, s + 2), AutomaticSize = Enum.AutomaticSize.Y, Parent = detail })
	end
	if not known then
		line("UNIDENTIFIED", DIM, 24, Theme.Title)
		line(if e and e.Seen then "Sighted. Scan, photograph [P], capture or kill one to log it." else "Not yet observed.", DIM)
		return
	end
	line(string.upper(def.DisplayName), danger.Color:Lerp(Color3.new(1, 1, 1), 0.2), 24, Theme.Title)
	line(`{string.upper(def.Danger)}  ·  {def.Diet}`, danger.Color:Lerp(Color3.new(1, 1, 1), 0.3), 13, Theme.Display)
	line(def.Description or "", Cartoon.CREAM)
	local biomeNames = {}
	for _, b in def.Biomes or {} do
		table.insert(biomeNames, Biomes[b] and Biomes[b].DisplayName or b)
	end
	line("ACTIVE: " .. table.concat(def.Times, ", "), DIM)
	line("RANGE: " .. table.concat(biomeNames, ", "), DIM)
	line("WEAK POINTS: " .. weakPointsText(def), GOLD_TEXT)
	line(`PAYOUT: {def.Payout} CR (night x1.75, capture x{DinosConfig.CaptureMultiplier})`, DIM)
	-- v153: your catches (a catch can leave an egg for the Nursery)
	line(`CAUGHT: {e.Tranqs or 0}    HUNTED: {e.Kills or 0}`, Color3.fromRGB(150, 210, 255), 15, Theme.Display)
	line(" ", nil, 6)
	line("RESEARCH", GOLD_TEXT, 17, Theme.Title)
	for _, m in DinosConfig.Milestones do
		local have = (e[m.Stat] or 0)
		local done = e.Milestones and e.Milestones[m.Id]
		local what = ({ Tranqs = "Caught", Kills = "Hunted" } :: any)[m.Stat] or m.Stat
		line(`{if done then "★" else "☆"} {what} {math.min(have, m.Need)}/{m.Need}   +{m.Shards} Fossil Shards`, if done then Color3.fromRGB(130, 235, 150) else Cartoon.CREAM)
	end
end

local function refreshCards()
	for species, card in cards do
		local e = entry(species)
		local known = discovered(e)
		local def = DinosConfig.List[species]
		local label = card:FindFirstChild("Name") :: TextLabel
		label.Text = if known then string.upper(def.DisplayName) else "UNIDENTIFIED"
		label.TextColor3 = if known then DinosConfig.DangerClasses[def.Danger].Color:Lerp(Color3.new(1, 1, 1), 0.3) else DIM
		local art = card:FindFirstChild("Art") :: Frame
		local wasKnown = card:GetAttribute("Known")
		if wasKnown ~= known then
			card:SetAttribute("Known", known)
			for _, c in art:GetChildren() do
				if not c:IsA("UICorner") and not c:IsA("UIStroke") then
					c:Destroy()
				end
			end
			DinoSketch.Draw(art, species, not known)
		end
	end
	if selected then
		showDetail(selected)
	end
end

function JournalApp.Build(container: Frame)
	UIKit.Label({ Text = "DINO JOURNAL", FontFace = Theme.Title, TextSize = 24, TextColor3 = Color3.fromRGB(255, 214, 110), TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.6, 0, 0, 24), Parent = container })
	local countLabel = Cartoon.Text(container, "", 14, { TextColor3 = Color3.fromRGB(235, 220, 200), TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.6, 0, 0, 12), Size = UDim2.new(0.4, -14, 0, 18) })

	grid = Instance.new("ScrollingFrame")
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(10, 40)
	grid.Size = UDim2.new(0.58, -10, 1, -50)
	grid.ScrollBarThickness = 6
	grid.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.Parent = container
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(150, 124)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	-- v141: the page you're reading sits on a glossy clay card
	local detailCard = Cartoon.Card(container, CLAY, { Name = "DetailCard", Position = UDim2.new(0.58, 6, 0, 40), Size = UDim2.new(0.42, -18, 1, -50), SliceScale = 0.35 })
	detail = Instance.new("ScrollingFrame")
	detail.BackgroundTransparency = 1
	detail.BorderSizePixel = 0
	detail.ScrollBarThickness = 4
	detail.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	detail.AutomaticCanvasSize = Enum.AutomaticSize.Y
	detail.CanvasSize = UDim2.new()
	detail.Position = UDim2.fromOffset(12, 12)
	detail.Size = UDim2.new(1, -24, 1, -24)
	detail.Parent = detailCard

	for i, species in ORDER do
		local card = Cartoon.Card(grid, CLAY, { Name = species, LayoutOrder = i, SliceScale = 0.26 }, true) :: any
		Cartoon.Bouncy(card, 1.05, 0.95)
		local art = Instance.new("Frame")
		art.Name = "Art"
		art.BackgroundColor3 = PAPER
		art.Position = UDim2.fromOffset(7, 7)
		art.Size = UDim2.new(1, -14, 0, 84)
		art.Parent = card
		UIKit.Corner(art, 8)
		UIKit.Stroke(art, UIKit.INK, 2, 0)
		local nameLabel = Cartoon.Text(card, "", 12, { Name = "Name", TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 96), Size = UDim2.new(1, -12, 0, 18), TextScaled = true })
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 13
		cap.Parent = nameLabel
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
