-- DinoSketch: renders a species into a ViewportFrame as a field-guide sketch.
-- Silhouette mode (undiscovered) draws it as a dark outline shape.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DinoBuilder = require(ReplicatedStorage.Shared.Modules.DinoBuilder)

local DinoSketch = {}

-- Draw `species` into `parent` (a Frame). Returns the ViewportFrame.
function DinoSketch.Draw(parent: Instance, species: string, silhouette: boolean?): ViewportFrame?
	local ok, model = pcall(DinoBuilder.Build, species)
	if not ok then
		return nil
	end
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Sketch"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.LightDirection = Vector3.new(-1, -1, -0.5)
	vp.Ambient = Color3.fromRGB(180, 170, 150)
	vp.LightColor = Color3.fromRGB(255, 240, 220)
	if silhouette then
		vp.ImageColor3 = Color3.fromRGB(10, 12, 10)
		vp.ImageTransparency = 0.15
	else
		vp.ImageColor3 = Color3.fromRGB(255, 235, 205) -- warm sepia tint
	end
	model.Parent = vp
	model:PivotTo(CFrame.Angles(0, math.rad(-120), 0))
	local cf, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local dist = size.Magnitude * 1.7
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, size.Y * 0.15, dist), cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	return vp
end

return DinoSketch
