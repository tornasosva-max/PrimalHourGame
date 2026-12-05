-- EffectsService: server-triggered client effects (camera shake for roars, explosions...).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Modules.Net)

local EffectsService = {}

-- Shake every client's camera based on distance to `position`.
-- intensity: trauma added at the center (0..1). radius: studs until it fades out.
function EffectsService.ShakeAt(position: Vector3, intensity: number, radius: number)
	Net.Get("CameraShake"):FireAllClients(position, intensity, radius)
end

function EffectsService.Init() end

return EffectsService
