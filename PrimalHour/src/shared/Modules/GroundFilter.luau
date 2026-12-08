-- GroundFilter: what counts as "the ground" for raycasts (v121 blocky valley).
-- The valley floor is blocks in workspace.Landscape; Terrain still holds the cave mazes and the
-- invisible water. Use List() wherever a raycast used to include only workspace.Terrain.
-- (Call it per raycast, not once at load: on clients the folder may arrive a moment later.)

local GroundFilter = {}

function GroundFilter.List(): { Instance }
	local list: { Instance } = { workspace.Terrain }
	local land = workspace:FindFirstChild("Landscape")
	if land then
		table.insert(list, land)
	end
	return list
end

-- Is this raycast hit the ground (blocks or terrain)?
function GroundFilter.IsGround(inst: Instance?): boolean
	if not inst then
		return false
	end
	if inst:IsA("Terrain") then
		return true
	end
	local land = workspace:FindFirstChild("Landscape")
	return land ~= nil and inst:IsDescendantOf(land)
end

return GroundFilter
