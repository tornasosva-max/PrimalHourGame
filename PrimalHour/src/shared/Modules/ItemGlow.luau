-- ItemGlow (v145): the one place item lights get their look, so every weapon, tool, armour piece,
-- backpack, deployable and pickup glows the same way instead of each builder picking its own numbers
-- (they ran from 0.9 to 4 brightness and 7 to 40 range, and a stack of them on one player washed out).
--   ItemGlow.Light(part, color, "Gear")   -- held / worn / placed gear: a soft halo round the glowing bit
--   ItemGlow.Light(part, color, "Beacon") -- pickups you should spot from a distance (supply drop, cargo)
-- No shadows (cheap on phones), and a part only ever gets ONE item light: calling again re-uses it.

local ItemGlow = {}

local PRESETS = {
	Gear = { Range = 8, Brightness = 1 },
	Beacon = { Range = 20, Brightness = 1.4 },
}

local NAME = "ItemGlow"

function ItemGlow.Light(part: BasePart, color: Color3, kind: string?): PointLight
	local p = PRESETS[kind or "Gear"] or PRESETS.Gear
	local l = part:FindFirstChild(NAME) :: PointLight?
	if not l then
		l = Instance.new("PointLight")
		l.Name = NAME
	end
	local light = l :: PointLight
	light.Color = color
	light.Range = p.Range
	light.Brightness = p.Brightness
	light.Shadows = false
	light.Parent = part
	return light
end

ItemGlow.Presets = PRESETS

return ItemGlow
