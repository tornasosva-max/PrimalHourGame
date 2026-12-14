-- Intro/Portal (v144): the time portal used by the intro cutscene (one in the lab machine, one in
-- the outpost Time Gate). A Neon disc plus a face of LightInfluence-0 swirl images on both sides
-- and a few motes. No lights. The portal faces the look direction of the CFrame it is built at.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local Kit = require(script.Parent.Kit)

local SWIRL = "rbxassetid://80370544387831"
local RIM = "rbxassetid://137450631660961"
local GLOW = "rbxassetid://121879433493269"
local FACE_DEPTH = 0.3 -- swirl faces 0.15 either side of the plane, outside the 0.12-thick disc

local Portal = {}
Portal.__index = Portal

export type Portal = typeof(setmetatable(
	{} :: {
		CF: CFrame,
		Radius: number,
		Open: number,
		Flicker: number,
		Spin: number,
		Color: Color3,
		Edge: Color3,
		Disc: Part,
		Face: Part,
		MoteBox: Part,
		Motes: ParticleEmitter,
		Layers: { { Image: ImageLabel, Speed: number, Base: number, Size: number } },
		Guis: { SurfaceGui },
		_angle: number,
		_noise: number,
		_shown: number,
	},
	Portal
))

local function layer(gui: SurfaceGui, image: string, size: number, z: number): ImageLabel
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Image = image
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(size, size)
	img.ZIndex = z
	img.Parent = gui
	return img
end

function Portal.new(cf: CFrame, radius: number, parent: Instance?): Portal
	local self = setmetatable({}, Portal) :: any
	self.CF = cf
	self.Radius = radius
	self.Open = 0
	self.Flicker = 0
	self.Spin = 1
	self.Color = Color3.fromRGB(70, 170, 255)
	self.Edge = Color3.fromRGB(190, 240, 255)
	self._angle = 0
	self._noise = math.random() * 100
	self._shown = -1

	local folder = Instance.new("Folder")
	folder.Name = "Portal"
	folder.Parent = parent or Kit.Folder
	self.Folder = folder

	-- the disc: a Neon cylinder turned so its round faces point along the portal's look direction
	self.Disc = Kit.Part({
		Name = "Disc",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(28, 80, 190),
		Transparency = 1,
		Size = Vector3.new(0.12, 1, 1),
		CFrame = cf * CFrame.Angles(0, math.rad(90), 0),
		Parent = folder,
	})

	-- the face carries the swirl images on both sides (the canvas stretches with the part). It is
	-- thicker than the disc so the swirls always draw just in front of it (no flicker between them).
	self.Face = Kit.Part({
		Name = "Face",
		Transparency = 1,
		Size = Vector3.new(1, 1, FACE_DEPTH),
		CFrame = cf,
		Parent = folder,
	})
	self.Layers = {}
	self.Guis = {}
	for _, faceId in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Swirl" .. faceId.Name
		gui.Face = faceId
		gui.LightInfluence = 0
		gui.Brightness = 1.6
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(512, 512)
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.Enabled = false
		gui.Parent = self.Face
		table.insert(self.Guis, gui)
		-- size in canvas units (the face is 2.7 radii wide, so 0.74 = the disc edge)
		table.insert(self.Layers, { Image = layer(gui, GLOW, 1, 1), Speed = 0, Base = 0.25, Size = 1 })
		table.insert(self.Layers, { Image = layer(gui, SWIRL, 0.76, 2), Speed = 1.4, Base = 0.05, Size = 0.76 })
		table.insert(self.Layers, { Image = layer(gui, SWIRL, 0.6, 3), Speed = -2.3, Base = 0.25, Size = 0.6 })
		table.insert(self.Layers, { Image = layer(gui, RIM, 0.8, 4), Speed = 0.5, Base = 0, Size = 0.8 })
		table.insert(self.Layers, { Image = layer(gui, GLOW, 0.34, 5), Speed = 0, Base = 0.15, Size = 0.34 })
	end

	-- motes drifting out of the surface (box = the square inside the disc)
	self.MoteBox = Kit.Part({
		Name = "MoteBox",
		Transparency = 1,
		Size = Vector3.new(1, 1, 0.1),
		CFrame = cf,
		Parent = folder,
	})
	local e = Instance.new("ParticleEmitter")
	e.Name = "Motes"
	e.Texture = VfxTextures.Glow
	e.Shape = Enum.ParticleEmitterShape.Box
	e.EmissionDirection = Enum.NormalId.Front
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Brightness = 2
	e.Color = ColorSequence.new(Color3.fromRGB(200, 245, 255), Color3.fromRGB(60, 160, 255))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = NumberRange.new(2, 7)
	e.SpreadAngle = Vector2.new(35, 35)
	e.Lifetime = NumberRange.new(0.5, 1.1)
	e.Drag = 1
	e.Rate = 0
	e.Parent = self.MoteBox
	self.Motes = e

	return self
end

function Portal.SetColor(self: Portal, main: Color3, edge: Color3?)
	self.Color = main
	self.Edge = edge or main:Lerp(Color3.new(1, 1, 1), 0.6)
end

-- k = 0..1 (0 = closed). Scales the disc, face and mote box.
function Portal.SetOpen(self: Portal, k: number)
	self.Open = math.max(k, 0)
end

function Portal.Step(self: Portal, dt: number)
	local k = self.Open
	local flick = 1
	if self.Flicker > 0 then
		local n = math.noise(os.clock() * 9, self._noise)
		flick = 1 - self.Flicker * math.clamp(0.5 + n * 1.6, 0, 1)
		-- whole-frame dropouts only while it is meant to look unstable: at the low "calm" flicker a rare
		-- single blank frame just read as a rendering glitch
		if self.Flicker >= 0.2 and math.random() < self.Flicker * 0.08 then
			flick = 0.1
		end
	end
	local shown = if k > 0.01 then 1 else 0
	if shown ~= self._shown then
		self._shown = shown
		for _, g in self.Guis do
			g.Enabled = shown == 1
		end
	end
	if shown == 0 then
		self.Disc.Transparency = 1
		self.Motes.Rate = 0
		return
	end
	local pulse = 1 + math.sin(os.clock() * 3.1) * 0.015
	local r = self.Radius * k * pulse
	local d = r * 2
	self.Disc.Size = Vector3.new(0.12, d, d)
	self.Disc.CFrame = self.CF * CFrame.Angles(0, math.rad(90), 0)
	self.Disc.Color = self.Color:Lerp(Color3.new(0, 0, 0), 0.45)
	self.Disc.Transparency = 1 - (0.85 * flick)
	local f = r * 2.7
	self.Face.Size = Vector3.new(f, f, FACE_DEPTH)
	self.Face.CFrame = self.CF
	self.MoteBox.Size = Vector3.new(r * 1.35, r * 1.35, 0.1)
	self.MoteBox.CFrame = self.CF
	self.Motes.Rate = 26 * k * flick
	self._angle += dt * 60 * self.Spin
	for i, l in self.Layers do
		local img = l.Image
		if l.Speed ~= 0 then
			img.Rotation = (self._angle * l.Speed) % 360
		end
		local color = if i % 5 == 4 or i % 5 == 0 then self.Edge else self.Color
		img.ImageColor3 = color
		img.ImageTransparency = 1 - (1 - l.Base) * flick
	end
end

-- shrinks away with a white pop (no light). Yields for `time` seconds.
function Portal.Collapse(self: Portal, time: number)
	local t0 = os.clock()
	local start = self.Open
	while os.clock() - t0 < time do
		local k = (os.clock() - t0) / time
		self:SetOpen(start * (1 - k * k))
		task.wait()
	end
	self:SetOpen(0)
	local pop = Kit.Part({
		Name = "Pop",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(225, 245, 255),
		Size = Vector3.one * 0.5,
		CFrame = self.CF,
		Parent = self.Folder,
	})
	TweenService:Create(pop, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.one * self.Radius * 1.3,
		Transparency = 1,
	}):Play()
	Kit.Burst("BlueSparks", self.CF.Position, 40)
	Kit.Burst("Flash", self.CF.Position, 1)
end

function Portal.Destroy(self: Portal)
	self.Folder:Destroy()
end

return Portal
