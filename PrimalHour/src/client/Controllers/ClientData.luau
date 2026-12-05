-- ClientData: read-only mirror of the player's profile (minus private keys).
-- The server sends a full snapshot on join and path updates afterwards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Modules.Net)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)

local ClientData = {}
ClientData.Data = nil :: { [string]: any }?
ClientData.Changed = Signal.new() -- (topLevelKey, value)
ClientData.Loaded = Signal.new()

-- Returns the value at a top-level key (or nil before load).
function ClientData.Get(key: string): any
	return ClientData.Data and ClientData.Data[key]
end

-- Yields until the snapshot arrives.
function ClientData.Wait()
	if not ClientData.Data then
		ClientData.Loaded:Wait()
	end
	return ClientData.Data
end

function ClientData.Init()
	Net.Get("DataSnapshot").OnClientEvent:Connect(function(snapshot)
		ClientData.Data = snapshot
		ClientData.Loaded:Fire(snapshot)
		for key, value in snapshot do
			ClientData.Changed:Fire(key, value)
		end
	end)
	Net.Get("DataChanged").OnClientEvent:Connect(function(path: string, value)
		local data = ClientData.Data
		if not data then
			return
		end
		local keys = string.split(path, ".")
		local node = data
		for i = 1, #keys - 1 do
			node[keys[i]] = node[keys[i]] or {}
			node = node[keys[i]]
		end
		node[keys[#keys]] = value
		ClientData.Changed:Fire(keys[1], data[keys[1]])
	end)
end

return ClientData
