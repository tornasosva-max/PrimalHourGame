-- MapPinService: world markers shown on the tablet map and the HUD compass
-- (supply drops, apex bosses, events). Stored as Configuration instances in
-- ReplicatedStorage.MapPins so they replicate regardless of streaming.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapPinService = {}

local folder: Folder

export type PinOptions = {
	Label: string?,
	Ttl: number?, -- seconds until removed
	PublicSeconds: number?, -- visible to everyone this long, then only to VIP (supply drops)
	Color: Color3?,
}

-- Returns the pin id.
function MapPinService.Add(kind: string, position: Vector3, options: PinOptions?): string
	options = options or {}
	local id = HttpService:GenerateGUID(false)
	local pin = Instance.new("Configuration")
	pin.Name = id
	pin:SetAttribute("Kind", kind)
	pin:SetAttribute("Position", position)
	pin:SetAttribute("Label", options.Label or kind)
	pin:SetAttribute("Created", workspace:GetServerTimeNow())
	if options.PublicSeconds then
		pin:SetAttribute("PublicUntil", workspace:GetServerTimeNow() + options.PublicSeconds)
	end
	if options.Color then
		pin:SetAttribute("Color", options.Color)
	end
	pin.Parent = folder
	if options.Ttl then
		task.delay(options.Ttl, function()
			pin:Destroy()
		end)
	end
	return id
end

function MapPinService.Move(id: string, position: Vector3)
	local pin = folder:FindFirstChild(id)
	if pin then
		pin:SetAttribute("Position", position)
	end
end

function MapPinService.Remove(id: string)
	local pin = folder:FindFirstChild(id)
	if pin then
		pin:Destroy()
	end
end

function MapPinService.Init()
	folder = Instance.new("Folder")
	folder.Name = "MapPins"
	folder.Parent = ReplicatedStorage
end

return MapPinService
