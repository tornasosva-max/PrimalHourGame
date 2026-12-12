-- DinoEvolveUI: the per-species evolution tree. Each Dino Mode level gives stat points to put
-- into Speed, Damage or Durability (Config.DinoMode.Stats). Opened with P while you're a dino,
-- or from a species card in the Gene Lab.
-- v141: rebuilt in the cartoon style: a purple stone window, a chunky XP bar, a gold "points to
-- spend" chip, glossy hexes with ink outlines and a big coloured + button under each stat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local DinoMode = require(Shared.Config.DinoMode)
local Dinos = require(Shared.Config.Dinos).List
local Icons = require(Shared.Config.Icons)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local State = require(Controllers.State)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local DinoSketch = require(UI.DinoSketch)
local Cartoon = require(UI.Cartoon)

local player = Players.LocalPlayer

local DinoEvolveUI = {}

local STAT_ICON = { Speed = "SprintSpeed", Damage = "MeleeDamage", Durability = "DamageReduction" }
local MAGENTA = Color3.fromRGB(200, 70, 190)
local HEX_EMPTY = Color3.fromRGB(96, 78, 70)
local GREY = Color3.fromRGB(120, 108, 100)
local W, H = 600, 574

local gui: ScreenGui
local panel: Frame
local current: string? = nil
local refs = {} :: any

local function entry(species: string)
	local all = ClientData.Get("DinoLevels") or {}
	return all[species] or { Level = 1, XP = 0, Points = 0, Speed = 0, Damage = 0, Durability = 0 }
end

local function hex(parent: Instance, pos: UDim2, size: number, fill: Color3, ring: Color3): (ImageButton, ImageLabel)
	local b = Instance.new("ImageButton")
	b.BackgroundTransparency = 1
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.Size = UDim2.fromOffset(size, size)
	b.Image = Icons.HexFill
	b.ImageColor3 = fill
	b.ZIndex = 5
	b.Parent = parent
	local r = Instance.new("ImageLabel")
	r.BackgroundTransparency = 1
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = UDim2.fromScale(0.5, 0.5)
	r.Size = UDim2.fromScale(1.16, 1.16)
	r.Image = Icons.HexRing
	r.ImageColor3 = ring
	r.ZIndex = 4
	r.Parent = b
	return b, r
end

local function line(parent: Instance, a: Vector2, b: Vector2, color: Color3)
	local d = b - a
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
	f.Size = UDim2.fromOffset(d.Magnitude, 6)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
	f.ZIndex = 3
	f.Parent = parent
	UIKit.Corner(f, 3)
	UIKit.Stroke(f, UIKit.INK, 2, 0)
	return f
end

local function render()
	if not current or not refs.title then
		return
	end
	local species = current
	local def = Dinos[species]
	local e = entry(species)
	local L = DinoMode.Levels
	local maxed = e.Level >= L.Max
	local need = if maxed then 1 else DinoMode.XPForLevel(e.Level)
	-- live XP while you're this dino (attributes update every hit)
	local xp = e.XP
	if player:GetAttribute("DinoSpecies") == species and player:GetAttribute("DinoXP") then
		xp = player:GetAttribute("DinoXP")
	end
	refs.title.Text = `EVOLVE: {string.upper(def.DisplayName)}`
	refs.level.Text = `LV {e.Level}`
	refs.xpText.Text = if maxed then "MAX LEVEL!" else `{math.floor(xp)} / {need} XP`
	refs.setXp(if maxed then 1 else xp / need)
	local hasPoints = e.Points > 0
	refs.pointsChip.ImageColor3 = if hasPoints then Cartoon.GOLD else Color3.fromRGB(70, 55, 48)
	refs.points.Text = if hasPoints then `{e.Points} POINT{if e.Points == 1 then "" else "S"} TO SPEND! TAP A +` else "Earn XP as this dino to level up"
	refs.pointsIcon.Visible = hasPoints
	for _, st in DinoMode.Stats do
		local r = refs.stats[st.Id]
		local v = e[st.Id] or 0
		r.count.Text = `{v}/{L.StatMax}`
		r.bonus.Text = `+{math.floor(v * st.PerPoint * 1000 + 0.5) / 10}%`
		local canBuy = hasPoints and v < L.StatMax
		r.plus.ImageColor3 = if canBuy then Cartoon.GREEN else GREY
		r.hex.ImageColor3 = if v > 0 then st.Color:Lerp(Color3.new(0, 0, 0), 0.25) else HEX_EMPTY
		r.ring.ImageColor3 = if canBuy then Cartoon.GOLD else st.Color
		r.link.BackgroundColor3 = if v > 0 then st.Color else Color3.fromRGB(110, 95, 88)
		r.setFill(v / L.StatMax)
	end
end

local function invest(stat: string)
	if not current then
		return
	end
	local res = ShopKit.Invoke("DinoMode", "Invest", current, stat)
	if type(res) == "table" and res.Ok then
		require(Controllers.SfxController).Fx("DinoBuff", nil, 0.8, 1.35)
	end
	local r = refs.stats[stat]
	if r then
		r.hex.Size = UDim2.fromOffset(100, 100)
		TweenService:Create(r.hex, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(88, 88) }):Play()
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_DinoEvolve"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local dim = Instance.new("Frame")
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.Size = UDim2.fromScale(1, 1)
	dim.Parent = gui

	local win = Cartoon.Window({
		Parent = gui,
		Name = "Evolve",
		Width = W,
		Height = H,
		Color = MAGENTA,
		Title = "EVOLVE",
		Subtitle = "Level up as this dino and make it stronger!",
		Icon = "DinoHead",
		OnClose = function()
			DinoEvolveUI.Close()
		end,
	})
	panel = win.Frame
	panel.Active = true
	refs.title = win.Title
	local body = win.Body

	-- XP bar
	local _, setXp = Cartoon.Bar(body, MAGENTA, {
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.new(1, -32, 0, 24),
		ZIndex = 3,
	})
	refs.setXp = setXp
	refs.xpText = Cartoon.Text(body, "", 13, {
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.new(1, -32, 0, 22),
		ZIndex = 5,
	})
	-- "3 POINTS TO SPEND!" chip
	local chip = Cartoon.Card(body, Cartoon.GOLD, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.fromOffset(330, 32),
		SliceScale = 0.24,
		ZIndex = 3,
	})
	refs.pointsChip = chip
	refs.pointsIcon = Cartoon.Icon(chip, "Sparkle", 26, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), ZIndex = 4 })
	refs.points = Cartoon.Text(chip, "", 14, {
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(30, 0),
		Size = UDim2.new(1, -40, 1, 0),
		TextScaled = true,
		ZIndex = 4,
	})
	local pcap = Instance.new("UITextSizeConstraint")
	pcap.MaxTextSize = 14
	pcap.Parent = refs.points

	-- tree: species hex in the middle, three stat hexes around it
	local tree = Instance.new("Frame")
	tree.BackgroundTransparency = 1
	tree.Position = UDim2.fromOffset(0, 80)
	tree.Size = UDim2.new(1, 0, 0, 380)
	tree.ZIndex = 3
	tree.Parent = body
	local cx = (W - 32) / 2
	local center = Vector2.new(cx, 122)
	local core = hex(tree, UDim2.fromOffset(center.X, center.Y), 116, Color3.fromRGB(245, 232, 210), MAGENTA)
	core.AutoButtonColor = false
	local art = Instance.new("Frame")
	art.BackgroundTransparency = 1
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.42)
	art.Size = UDim2.fromScale(0.72, 0.42)
	art.ZIndex = 6
	art.Parent = core
	refs.art = art
	refs.level = Cartoon.TitleText(core, "LV 1", 18, {
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.fromRGB(255, 225, 120),
		Position = UDim2.fromScale(0, 0.66),
		Size = UDim2.new(1, 0, 0, 22),
		ZIndex = 7,
	})

	refs.stats = {}
	local spots = { Vector2.new(cx - 182, 88), Vector2.new(cx + 182, 88), Vector2.new(cx, 244) }
	for i, st in DinoMode.Stats do
		local p = spots[i]
		local link = line(tree, center, p, Color3.fromRGB(110, 95, 88))
		local h, ring = hex(tree, UDim2.fromOffset(p.X, p.Y), 88, HEX_EMPTY, st.Color)
		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.4)
		icon.Size = UDim2.fromScale(0.5, 0.5)
		icon.ZIndex = 6
		icon.Parent = h
		Icons.SkillImage(icon, STAT_ICON[st.Id])
		local count = Cartoon.Text(h, "0/20", 13, {
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromScale(0, 0.66),
			Size = UDim2.new(1, 0, 0, 16),
			ZIndex = 7,
		})
		h.Activated:Connect(function()
			invest(st.Id)
		end)
		-- caption + progress + plus button under the hex
		local cap = Instance.new("Frame")
		cap.BackgroundTransparency = 1
		cap.AnchorPoint = Vector2.new(0.5, 0)
		cap.Position = UDim2.fromOffset(p.X, p.Y + 52)
		cap.Size = UDim2.fromOffset(200, 80)
		cap.ZIndex = 4
		cap.Parent = tree
		Cartoon.Text(cap, string.upper(st.Name), 17, {
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Cartoon.Lighten(st.Color, 0.25),
			Size = UDim2.new(1, 0, 0, 20),
			ZIndex = 5,
		})
		local bonus = Cartoon.BodyText(cap, "+0%", 13, {
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 20),
			Size = UDim2.new(1, 0, 0, 16),
			ZIndex = 5,
		})
		local _, setFill = Cartoon.Bar(cap, st.Color, {
			Position = UDim2.fromOffset(16, 40),
			Size = UDim2.new(1, -78, 0, 16),
			ZIndex = 5,
		})
		local plus = Cartoon.GlossButton({
			Parent = cap,
			Name = "Plus",
			Text = "+",
			Color = Cartoon.GREEN,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 34),
			Size = UDim2.fromOffset(44, 30),
			TextSize = 22,
			ZIndex = 5,
		})
		plus.Activated:Connect(function()
			invest(st.Id)
		end)
		Cartoon.BodyText(cap, st.Desc, 11, {
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Color3.fromRGB(225, 210, 195),
			Position = UDim2.fromOffset(-10, 63),
			Size = UDim2.new(1, 20, 0, 32),
			ZIndex = 5,
		})
		refs.stats[st.Id] = { hex = h, ring = ring, count = count, bonus = bonus, plus = plus, link = link, setFill = setFill }
	end

	ClientData.Changed:Connect(function(key)
		if key == "DinoLevels" then
			render()
		end
	end)
	for _, a in { "DinoXP", "DinoLevel", "DinoPoints" } do
		player:GetAttributeChangedSignal(a):Connect(render)
	end
end

function DinoEvolveUI.IsOpen(): boolean
	return gui ~= nil and gui.Enabled
end

function DinoEvolveUI.Open(species: string)
	if not gui then
		build()
	end
	current = species
	for _, c in refs.art:GetChildren() do
		c:Destroy()
	end
	local drawn, vp = pcall(DinoSketch.Draw, refs.art, species, false)
	if drawn and vp then
		vp.ZIndex = 6 -- above the hex (this screen sorts every layer by ZIndex)
	end
	gui.Enabled = true
	State.SetMouseFree("DinoEvolve", true)
	Cartoon.PopIn(panel)
	render()
end

function DinoEvolveUI.Close()
	if gui then
		gui.Enabled = false
	end
	State.SetMouseFree("DinoEvolve", false)
end

function DinoEvolveUI.Toggle(species: string)
	if DinoEvolveUI.IsOpen() then
		DinoEvolveUI.Close()
	else
		DinoEvolveUI.Open(species)
	end
end

return DinoEvolveUI
