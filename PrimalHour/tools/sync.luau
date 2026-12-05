-- Studio-side half of the mini sync. Run in the Edit DataModel (command bar or MCP).
-- Fetches the project tree from tools/sync_server.py and rebuilds each mount
-- (ReplicatedStorage.Shared, ServerScriptService.Server, StarterPlayerScripts.Client).
-- Managed folders are replaced wholesale, so deleted files disappear too.

local HttpService = game:GetService("HttpService")

local raw = HttpService:GetAsync("http://127.0.0.1:34872/tree", true)
local tree = HttpService:JSONDecode(raw)

local count = 0
local function build(node, parent)
	local inst = Instance.new(node.class)
	inst.Name = node.name
	if node.source then
		inst.Source = node.source
		count += 1
	end
	if node.children then
		for _, child in node.children do
			build(child, inst)
		end
	end
	inst.Parent = parent
	return inst
end

for _, mount in tree.mounts do
	local parent: Instance = game
	for _, name in mount.parent do
		parent = if parent == game then game:GetService(name) else parent:FindFirstChild(name)
	end
	local existing = parent:FindFirstChild(mount.node.name)
	if existing then
		existing:Destroy()
	end
	build(mount.node, parent)
end

return `synced {count} scripts into {#tree.mounts} mounts`
