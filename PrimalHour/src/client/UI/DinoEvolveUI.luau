-- DinoEvolveUI: the per-species evolution tree. Each Dino Mode level gives stat points to put
-- into Speed, Damage or Durability (Config.DinoMode.Stats). Opened with P while you're a dino,
-- or from a species card in the Gene Lab.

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
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local DinoEvolveUI = {}

local STAT_ICON = { Speed = "SprintSpeed", Damage = "MeleeDamage", Durability = "DamageReduction" }
local MAGENTA = Color3.fromRGB(220, 50, 200)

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
	b.ZIndex = 3
	b.Parent = parent
	local r = Instance.new("ImageLabel")
	r.BackgroundTransparency = 1
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = UDim2.fromScale(0.5, 0.5)
	r.Size = UDim2.fromScale(1.12, 1.12)
	r.Image = Icons.HexRing
	r.ImageColor3 = ring
	r.ZIndex = 2
	r.Parent = b
	return b, r
end

local function line(parent: Instance, a: Vector2, b: Vector2, color: Color3)
	local d = b - a
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0.35
	f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
	f.Size = UDim2.fromOffset(d.Magnitude, 3)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
	f.ZIndex = 1
	f.Parent = parent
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
	refs.title.Text = `EVOLVE · {string.upper(def.DisplayName)}`
	refs.level.Text = tostring(e.Level)
	refs.xpText.Text = if maxed then "MAX LEVEL" else `{math.floor(xp)} / {need} XP`
	refs.xpBar.Size = UDim2.fromScale(if maxed then 1 else math.clamp(xp / need, 0, 1), 1)
	refs.points.Text = if e.Points > 0 then `{e.Points} STAT POINT{if e.Points == 1 then "" else "S"} TO SPEND` else "EARN XP AS THIS DINO TO LEVEL UP"
	refs.points.TextColor3 = if e.Points > 0 then Theme.Accent else Theme.TextDim
	for _, st in DinoMode.Stats do
		local r = refs.stats[st.Id]
		local v = e[st.Id] or 0
		r.count.Text = `{v}/{L.StatMax}`
		r.bonus.Text = `+{math.floor(v * st.PerPoint * 1000 + 0.5) / 10}%`
		local canBuy = e.Points > 0 and v < L.StatMax
		r.plus.BackgroundColor3 = if canBuy then st.Color else Color3.fromRGB(60, 62, 56)
		r.plus.TextColor3 = if canBuy then Theme.Panel else Theme.TextDim
		r.plus.AutoButtonColor = canBuy
		r.hex.ImageColor3 = if v > 0 then st.Color:Lerp(Color3.new(0, 0, 0), 0.35) else Theme.PanelLight
		r.ring.ImageColor3 = if canBuy then Theme.Accent else st.Color
		r.link.BackgroundColor3 = if v > 0 then st.Color else Theme.TextDim
		r.fill.Size = UDim2.fromScale(v / L.StatMax, 1)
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
		r.hex.Size = UDim2.fromOffset(96, 96)
		TweenService:Create(r.hex, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(84, 84) }):Play()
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
	panel = UIKit.Panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(600, 470), Parent = gui })
	UIKit.Stroke(panel, MAGENTA, 2, 0.1)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		-- fit under the top bar on short phone screens too
		local usable = vp.Y - game:GetService("GuiService"):GetGuiInset().Y
		scale.Scale = math.clamp(math.min(vp.X / 680, usable / 500), 0.5, 1.15)
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

	refs.title = UIKit.Label({ Text = "", FontFace = Theme.Display, TextSize = 22, TextColor3 = MAGENTA, Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -80, 0, 26), Parent = panel })
	local close = Instance.new("TextButton")
	close.Text = "X"
	close.FontFace = Theme.Mono
	close.TextSize = 16
	close.TextColor3 = Theme.Text
	close.BackgroundColor3 = Theme.PanelLight
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -12, 0, 12)
	close.Size = UDim2.fromOffset(30, 30)
	close.Parent = panel
	UIKit.Corner(close, 6)
	close.Activated:Connect(function()
		DinoEvolveUI.Close()
	end)

	-- XP bar
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Theme.PanelLight
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(18, 48)
	track.Size = UDim2.new(1, -36, 0, 12)
	track.Parent = panel
	UIKit.Corner(track, 4)
	refs.xpBar = Instance.new("Frame")
	refs.xpBar.BackgroundColor3 = MAGENTA
	refs.xpBar.BorderSizePixel = 0
	refs.xpBar.Size = UDim2.fromScale(0, 1)
	refs.xpBar.Parent = track
	UIKit.Corner(refs.xpBar, 4)
	refs.xpText = UIKit.Label({ Text = "", TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 3, TextStrokeTransparency = 0.4, Parent = track })
	refs.points = UIKit.Label({ Text = "", FontFace = Theme.Mono, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 0, 18), Parent = panel })

	-- tree: species hex in the middle, three stat hexes around it
	local tree = Instance.new("Frame")
	tree.BackgroundTransparency = 1
	tree.Position = UDim2.fromOffset(0, 88)
	tree.Size = UDim2.new(1, 0, 0, 370)
	tree.Parent = panel
	local center = Vector2.new(300, 150)
	local core = hex(tree, UDim2.fromOffset(center.X, center.Y), 104, Theme.PanelLight, MAGENTA)
	core.AutoButtonColor = false
	local art = Instance.new("Frame")
	art.BackgroundTransparency = 1
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.42)
	art.Size = UDim2.fromScale(0.72, 0.42)
	art.ZIndex = 4
	art.Parent = core
	refs.art = art
	UIKit.Label({ Text = "LVL", TextSize = 10, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromScale(0, 0.62), Size = UDim2.new(1, 0, 0, 12), ZIndex = 5, Parent = core })
	refs.level = UIKit.Label({ Text = "1", FontFace = Theme.Display, TextSize = 20, TextColor3 = MAGENTA, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromScale(0, 0.7), Size = UDim2.new(1, 0, 0, 20), ZIndex = 5, Parent = core })

	refs.stats = {}
	local spots = { Vector2.new(110, 105), Vector2.new(490, 105), Vector2.new(300, 300) }
	for i, st in DinoMode.Stats do
		local p = spots[i]
		local link = line(tree, center, p, Theme.TextDim)
		local h, ring = hex(tree, UDim2.fromOffset(p.X, p.Y), 84, Theme.PanelLight, st.Color)
		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.42)
		icon.Size = UDim2.fromScale(0.5, 0.5)
		icon.ZIndex = 4
		icon.Parent = h
		Icons.SkillImage(icon, STAT_ICON[st.Id])
		local count = UIKit.Label({ Text = "0/20", FontFace = Theme.Mono, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromScale(0, 0.7), Size = UDim2.new(1, 0, 0, 14), ZIndex = 5, TextStrokeTransparency = 0.4, Parent = h })
		h.Activated:Connect(function()
			invest(st.Id)
		end)
		-- caption + progress + plus button under the hex
		local cap = Instance.new("Frame")
		cap.BackgroundTransparency = 1
		cap.AnchorPoint = Vector2.new(0.5, 0)
		cap.Position = UDim2.fromOffset(p.X, p.Y + 48)
		cap.Size = UDim2.fromOffset(190, 64)
		cap.Parent = tree
		UIKit.Label({ Text = string.upper(st.Name), FontFace = Theme.Display, TextSize = 14, TextColor3 = st.Color, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 16), Parent = cap })
		local bonus = UIKit.Label({ Text = "+0%", FontFace = Theme.Mono, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 14), Parent = cap })
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = Theme.PanelLight
		bar.BorderSizePixel = 0
		bar.Position = UDim2.fromOffset(20, 34)
		bar.Size = UDim2.new(1, -78, 0, 6)
		bar.Parent = cap
		UIKit.Corner(bar, 3)
		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = st.Color
		fill.BorderSizePixel = 0
		fill.Size = UDim2.fromScale(0, 1)
		fill.Parent = bar
		UIKit.Corner(fill, 3)
		local plus = Instance.new("TextButton")
		plus.Text = "+"
		plus.FontFace = Theme.Display
		plus.TextSize = 18
		plus.AnchorPoint = Vector2.new(1, 0)
		plus.Position = UDim2.new(1, -16, 0, 26)
		plus.Size = UDim2.fromOffset(36, 22)
		plus.Parent = cap
		UIKit.Corner(plus, 5)
		plus.Activated:Connect(function()
			invest(st.Id)
		end)
		UIKit.Label({ Text = st.Desc, TextSize = 9, TextWrapped = true, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 22), Parent = cap })
		refs.stats[st.Id] = { hex = h, ring = ring, count = count, bonus = bonus, plus = plus, link = link, fill = fill }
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
	pcall(DinoSketch.Draw, refs.art, species, false)
	gui.Enabled = true
	State.SetMouseFree("DinoEvolve", true)
	panel.Position = UDim2.fromScale(0.5, 0.54)
	TweenService:Create(panel, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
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
