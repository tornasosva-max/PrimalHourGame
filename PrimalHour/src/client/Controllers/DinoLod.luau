-- DinoLod (v130): level of detail for the box-rig dinos on phones and low graphics settings.
-- A box-rig dino is 70-130 studded Parts (the old MeshPart dinos had ~12), so a herd is heavy on a phone.
-- Further away a dino drops what you can't see at that size anyway:
--   level 1 (past Radius): the smallest blocks (teeth, claws, stud trims, stripes thinner than 12% of its
--     Size) go, and nothing on it casts a shadow or lights the ground;
--   level 2 (past 2 x Radius): every block under 20% of its Size goes too (eyes included). The big body,
--     neck, head, leg and tail blocks keep the silhouette, and glowing (Neon) blocks always stay so dinos
--     still read at night.
-- Blocks are hidden with a client-only Transparency = 1 (DinoClient uses LocalTransparencyModifier for death
-- fades and stealth, so the two never fight). Hidden blocks still take hits (CanQuery is untouched).
-- DinoClient also asks Radius() how often to animate a dino (DinoClient.Init, PreSimulation).
-- PC on normal graphics: nothing changes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Device = require(script.Parent.Device)

local DinoLod = {}

local SMALL, MEDIUM = 0.12, 0.2 -- block size (longest side) as a share of the dino's Size
local EYE = { Eye = true, EY = true, WH = true, SH = true, PU = true }

-- 0 = PC / normal graphics, 1 = low graphics setting, 2 = phone
local tier, tierAt = 0, -10
function DinoLod.Tier(): number
	local t = os.clock()
	if t - tierAt > 3 then -- the graphics slider can move mid-game
		tierAt = t
		local ok, level = pcall(function()
			return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		end)
		if Device.IsMobile() then
			tier = 2
		elseif ok and level > 0 and level <= 4 then
			tier = 1
		else
			tier = 0
		end
	end
	return tier
end

-- full detail inside this distance (studs); a Compsognathus 60, a raptor 60, a Parasaurolophus ~95, a Rex 220
function DinoLod.Radius(size: number): number
	local r = math.clamp(40 + size * 6, 60, 260)
	return if DinoLod.Tier() == 1 then r * 1.5 else r
end

type State = {
	Level: number,
	Small: { BasePart }?,
	Medium: { BasePart }?,
	Shadow: { BasePart }?,
	Lights: { Light }?,
	Orig: { [BasePart]: number }?,
}
local states: { [Model]: State } = setmetatable({}, { __mode = "k" }) :: any

local function collect(model: Model, st: State)
	local s = model:GetAttribute("Size") or 4
	local small, medium, shadow, lights, orig = {}, {}, {}, {}, {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			if p.Transparency < 1 and p.Material ~= Enum.Material.Neon then
				local mx = math.max(p.Size.X, p.Size.Y, p.Size.Z)
				if mx < s * SMALL and not EYE[p.Name] then
					table.insert(small, p)
					orig[p] = p.Transparency
				elseif mx < s * MEDIUM then
					table.insert(medium, p)
					orig[p] = p.Transparency
				end
			end
			if p.CastShadow then
				table.insert(shadow, p)
			end
		elseif p:IsA("Light") then
			table.insert(lights, p)
		end
	end
	st.Small, st.Medium, st.Shadow, st.Lights, st.Orig = small, medium, shadow, lights, orig
end

local function apply(model: Model, st: State, level: number)
	if level == st.Level then
		return
	end
	if not st.Small then
		collect(model, st)
	end
	local orig = st.Orig :: { [BasePart]: number }
	for _, p in st.Small :: { BasePart } do
		p.Transparency = if level >= 1 then 1 else orig[p]
	end
	for _, p in st.Medium :: { BasePart } do
		p.Transparency = if level >= 2 then 1 else orig[p]
	end
	for _, p in st.Shadow :: { BasePart } do
		p.CastShadow = level == 0
	end
	for _, l in st.Lights :: { Light } do
		l.Enabled = level == 0
	end
	st.Level = level
end

local function update()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local t = DinoLod.Tier()
	local char = Players.LocalPlayer.Character
	for _, model in CollectionService:GetTagged("Dino") do
		if model:IsA("Model") and model:GetAttribute("BoxRig") then
			local st = states[model]
			if not st then
				st = { Level = 0 }
				states[model] = st
			end
			local root = model.PrimaryPart
			local level = 0
			if t > 0 and root and not (char and model:IsDescendantOf(char)) and not model:GetAttribute("Dead") then
				local r = DinoLod.Radius(model:GetAttribute("Size") or 4)
				local d = (root.Position - camPos).Magnitude
				-- a 10% band so a dino on the line doesn't flicker between levels
				local band = if st.Level >= 1 then 0.9 else 1
				if d > r * 2 * (if st.Level >= 2 then 0.9 else 1) then
					level = 2
				elseif d > r * band then
					level = 1
				end
			end
			apply(model, st, level)
		end
	end
end

function DinoLod.Init()
	task.spawn(function()
		while true do
			local ok, err = pcall(update)
			if not ok then
				warn("[DinoLod]", err)
			end
			task.wait(0.4)
		end
	end)
end

return DinoLod
