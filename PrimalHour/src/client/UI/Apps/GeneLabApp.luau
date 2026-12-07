-- GeneLabApp: the dino progression path.
--   1. HUNT a species to collect its DNA (kill 1, capture 3, apex / boss 3-5)
--   2. SEQUENCE its Primal Serum (DNA + Fossil Shards + Credits; rarer = far more)
--   3. INJECT and play as it: Guardian (helps Rangers) or Rogue (hunts them)
--   4. LEVEL UP and EVOLVE its stats
-- Rarer species are much stronger to play (Config.DinoMode.Rarity Power).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DinosConfig = require(Shared.Config.Dinos)
local DinoMode = require(Shared.Config.DinoMode)
local DinoBuilder = require(Shared.Modules.DinoBuilder)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Theme = UIKit.Theme

local GeneLabApp = {}

local MAGENTA = Color3.fromRGB(220, 50, 200)
local ORDER = {
	"Compsognathus", "Gallimimus", "Parasaurolophus", -- common
	"Pachycephalosaurus", "Triceratops", "Ankylosaurus", "CrystalbackGeodon", "Rubyhorn", -- uncommon
	"Dilophosaurus", "Pteranodon", "Velociraptor", "Utahraptor", "Therizinosaurus", "Deinosuchus", -- rare
	"Gloomstalker", "Tarclaw", "Emberfang", "Glowmaw", "Grottosuchus", -- rare (caves)
	"MireWraith", "AshbornCarnotaurus", "ShadowbackAllosaurus", "GlowjawSpinosaurus", "Magmajaw", -- epic
	"TyrannusRex", "Cinderwing", "HollowTitan", -- legendary
}

local grid: ScrollingFrame

local function short(n: number): string
	if n >= 1000 then
		local k = n / 1000
		return (if k == math.floor(k) then tostring(math.floor(k)) else string.format("%.1f", k)) .. "K"
	end
	return tostring(n)
end

local function dinoModel(species: string, locked: boolean): Model?
	local ok, m = pcall(DinoBuilder.Build, species, math.min(DinosConfig.List[species].Size, 12))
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

local function render()
	for _, c in grid:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local unlocked = ClientData.Get("DinoSpecies") or {}
	local dna = ClientData.Get("DinoDNA") or {}
	local levels = ClientData.Get("DinoLevels") or {}
	local current = Players.LocalPlayer:GetAttribute("DinoSpecies")
	for i, species in ORDER do
		local def = DinosConfig.List[species]
		local rarity = DinoMode.Rarity[def.Danger] or DinoMode.Rarity.Docile
		local owned = unlocked[species] == true
		local have = dna[species] or 0
		local need = DinoMode.DNARequired[def.Danger] or 20
		local ready = have >= need
		local shards = DinoMode.ShardCost[def.Danger] or 20
		local credits = DinoMode.CreditCost[def.Danger] or 10000
		local lv = levels[species] or {}

		local card = Instance.new("TextButton")
		card.Text = ""
		card.AutoButtonColor = false
		card.LayoutOrder = i
		card.BackgroundColor3 = Color3.new(1, 1, 1)
		card.Parent = grid
		UIKit.Corner(card, 10)
		local cg = Instance.new("UIGradient")
		cg.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rarity.Color:Lerp(Color3.new(0, 0, 0), 0.6)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(32, 34, 30)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 26, 22)),
		})
		cg.Rotation = 90
		cg.Parent = card
		local stroke = UIKit.Stroke(card, rarity.Color, 2.5, if owned then 0 else 0.35)
		ShopKit.HoverLift(card, stroke, if owned then 0 else 0.35)

		-- 3D model
		local art = Instance.new("Frame")
		art.BackgroundTransparency = 1
		art.Position = UDim2.fromOffset(6, 6)
		art.Size = UDim2.new(1, -12, 0, 140)
		art.Parent = card
		ShopKit.Preview(art, dinoModel(species, not owned and have == 0), 0.7)
		local tag = UIKit.Label({ Text = rarity.Name, FontFace = Theme.Mono, TextSize = 10, TextColor3 = Color3.fromRGB(20, 20, 18), TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = rarity.Color, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(84, 16), ZIndex = 3, Parent = art })
		UIKit.Corner(tag, 4)
		local power = UIKit.Label({ Text = string.format("POWER x%.2f", rarity.Power), FontFace = Theme.Mono, TextSize = 10, TextColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.4), TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.4, Position = UDim2.fromOffset(6, 24), Size = UDim2.fromOffset(110, 14), ZIndex = 3, Parent = art })
		power.Active = false

		if owned then
			local badge = UIKit.Label({ Text = `LV {lv.Level or 1}` .. (if (lv.Points or 0) > 0 then `  +{lv.Points} PTS` else ""), FontFace = Theme.Mono, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0.1, BackgroundColor3 = if (lv.Points or 0) > 0 then Theme.Accent else Theme.Panel, TextColor3 = if (lv.Points or 0) > 0 then Theme.Panel else Theme.Text, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(84, 16), ZIndex = 3, Parent = art })
			UIKit.Corner(badge, 4)
			local evo = Instance.new("TextButton")
			evo.Text = "EVOLVE"
			evo.FontFace = Theme.Display
			evo.TextSize = 11
			evo.TextColor3 = Theme.Text
			evo.BackgroundColor3 = Color3.fromRGB(110, 40, 120)
			evo.AnchorPoint = Vector2.new(1, 0)
			evo.Position = UDim2.new(1, -6, 0, 26)
			evo.Size = UDim2.fromOffset(84, 20)
			evo.ZIndex = 4
			evo.Parent = art
			UIKit.Corner(evo, 4)
			evo.Activated:Connect(function()
				require(UI.DinoEvolveUI).Open(species)
			end)
		end

		UIKit.Label({ Text = string.upper(def.DisplayName), FontFace = Theme.Display, TextSize = 16, TextColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.3), TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(10, 150), Size = UDim2.new(1, -20, 0, 20), Parent = card })
		local abilities = {}
		for _, a in DinoMode.Abilities[species] or {} do
			table.insert(abilities, a.Name)
		end
		UIKit.Label({ Text = table.concat(abilities, " · "), FontFace = Theme.MonoRegular, TextSize = 11, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(200, 204, 192), Position = UDim2.fromOffset(10, 172), Size = UDim2.new(1, -20, 0, 28), Parent = card })

		-- DNA progress
		local k = math.clamp(have / need, 0, 1)
		UIKit.Label({ Text = if owned then "SERUM SEQUENCED" else `DNA  {math.min(have, need)}/{need}`, FontFace = Theme.Mono, TextSize = 11, TextColor3 = if owned or ready then Color3.fromRGB(130, 240, 150) else Theme.Text, Position = UDim2.fromOffset(10, 204), Size = UDim2.new(1, -20, 0, 14), Parent = card })
		local track = Instance.new("Frame")
		track.BackgroundColor3 = Color3.fromRGB(16, 18, 14)
		track.BorderSizePixel = 0
		track.Position = UDim2.fromOffset(10, 220)
		track.Size = UDim2.new(1, -20, 0, 8)
		track.Parent = card
		UIKit.Corner(track, 4)
		local fill = Instance.new("Frame")
		fill.BorderSizePixel = 0
		fill.BackgroundColor3 = if owned or ready then Color3.fromRGB(110, 230, 130) else rarity.Color
		fill.Size = UDim2.fromScale(if owned then 1 else k, 1)
		fill.Parent = track
		UIKit.Corner(fill, 4)
		if not owned then
			UIKit.Label({ Text = `+ {shards} SHARDS · {short(credits)} CR`, FontFace = Theme.Mono, TextSize = 10, TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(10, 232), Size = UDim2.new(1, -20, 0, 14), Parent = card })
		end

		local button = Instance.new("TextButton")
		button.FontFace = Theme.Display
		button.TextSize = 14
		button.Position = UDim2.new(0, 8, 1, -36)
		button.Size = UDim2.new(1, -16, 0, 28)
		button.Parent = card
		UIKit.Corner(button, 6)
		if current == species then
			button.Text = "REVERT TO RANGER"
			button.BackgroundColor3 = Theme.Danger
			button.TextColor3 = Theme.Text
			button.Activated:Connect(function()
				ShopKit.Invoke("DinoMode", "Revert", species)
			end)
		elseif owned then
			button.Text = "INJECT SERUM"
			button.BackgroundColor3 = MAGENTA
			button.TextColor3 = Theme.Text
			button.Activated:Connect(function()
				ShopKit.Invoke("DinoMode", "Inject", species)
			end)
		elseif ready then
			button.Text = "SEQUENCE SERUM"
			button.BackgroundColor3 = Color3.fromRGB(110, 230, 130)
			button.TextColor3 = Color3.fromRGB(20, 30, 16)
			button.Activated:Connect(function()
				ShopKit.Invoke("DinoMode", "Unlock", species)
			end)
		else
			button.Text = if have == 0 then "HUNT IT FOR DNA" else `NEED {need - have} MORE DNA`
			button.BackgroundColor3 = Color3.fromRGB(58, 60, 54)
			button.TextColor3 = Theme.TextDim
			button.AutoButtonColor = false
		end
	end
end

function GeneLabApp.Build(container: Frame)
	UIKit.Label({ Text = "GENE LAB", FontFace = Theme.Display, TextSize = 24, TextColor3 = MAGENTA, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.3, 0, 0, 28), Parent = container })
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
	for i, text in { "HUNT FOR DNA", "SEQUENCE SERUM", "INJECT: PLAY AS IT", "LEVEL UP + EVOLVE" } do
		local chip = UIKit.Label({ Text = `{i}  {text}`, FontFace = Theme.Mono, TextSize = 12, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(60, 30, 66), Size = UDim2.fromOffset(176, 26), LayoutOrder = i, Parent = path })
		UIKit.Corner(chip, 13)
		UIKit.Stroke(chip, MAGENTA, 1.5, 0.3)
	end
	UIKit.Label({ Text = "Rarer dinos need more DNA but are MUCH stronger. Guardians help Rangers, Rogues hunt them. Wild dinos fight both.", FontFace = Theme.MonoRegular, TextSize = 12, TextWrapped = true, TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(14, 74), Size = UDim2.new(1, -230, 0, 30), Parent = container })

	-- side you inject as: Guardian (blue eyes, helps Rangers) or Rogue (red eyes, hunts them)
	local sideButtons = {}
	local function paintSides()
		local pref = Players.LocalPlayer:GetAttribute("DinoSide") or Players.LocalPlayer:GetAttribute("PreferredDinoSide") or DinoMode.DefaultSide
		for side, b in sideButtons do
			local cfg = DinoMode.Sides[side]
			local on = pref == side
			b.BackgroundColor3 = if on then cfg.Color else Theme.PanelLight
			b.TextColor3 = if on then Theme.Panel else cfg.Color
		end
	end
	for i, side in { "Good", "Bad" } do
		local cfg = DinoMode.Sides[side]
		local b = Instance.new("TextButton")
		b.Text = string.upper(cfg.Name)
		b.FontFace = Theme.Display
		b.TextSize = 13
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.new(1, -14 - (2 - i) * 104, 0, 8)
		b.Size = UDim2.fromOffset(98, 26)
		b.Parent = container
		UIKit.Corner(b, 6)
		UIKit.Stroke(b, cfg.Color, 1.5, 0.2)
		b.Activated:Connect(function()
			ShopKit.Invoke("DinoMode", "SetSide", side)
			task.wait(0.2)
			paintSides()
		end)
		sideButtons[side] = b
	end
	paintSides()
	Players.LocalPlayer:GetAttributeChangedSignal("PreferredDinoSide"):Connect(paintSides)
	Players.LocalPlayer:GetAttributeChangedSignal("DinoSide"):Connect(paintSides)

	grid = ShopKit.Grid(container, Vector2.new(160, 220))
	grid.Position = UDim2.fromOffset(10, 108)
	grid.Size = UDim2.new(1, -20, 1, -116)
	render()
	ClientData.Changed:Connect(function(key)
		if key == "DinoSpecies" or key == "DinoDNA" or key == "DinoLevels" then
			render()
		end
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("DinoSpecies"):Connect(render)
end

return {
	Id = "GeneLab",
	Title = "Gene Lab",
	Order = 7,
	Build = GeneLabApp.Build,
}
