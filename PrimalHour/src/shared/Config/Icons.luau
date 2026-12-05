-- Icon sprite sheets (drawn by tools/paint_icons.py). Use Icons.ClassImage / Icons.SkillImage to
-- point an ImageLabel at the right cell.

local Icons = {
	ClassSheet = "rbxassetid://99700756510035", -- 3x3 grid, 256px cells
	SkillSheet = "rbxassetid://80133957934675", -- 8x4 grid, 128px cells
	HexFill = "rbxassetid://109423391652186",
	HexRing = "rbxassetid://115475081287262",
	-- v94 cartoon UI icons (tools/paint_ui_icons.py): 8x4 grid of 128px full-colour icons
	UISheet = "rbxassetid://124717913769805",
	Stripes = "rbxassetid://134644436923585", -- tileable diagonal white stripes
}

local UI_ORDER = { "Map", "Journal", "Armory", "Gear", "Garage", "Skills", "GeneLab", "Quests",
	"Store", "Settings", "Inventory", "Crafting", "Weapons", "Gadgets", "Consumables", "Backpacks",
	"Melee", "Guns", "Boss", "All", "Bone", "Leaf", "Ammonite", "Footprint",
	"Fern", "Coin", "Amber", "Heart", "Scrap", "Armor", "Egg", "Lock" }
local uiIndex = {}
for i, id in UI_ORDER do
	uiIndex[id] = i - 1
end

-- Points an ImageLabel at one cartoon UI icon (by name, e.g. "Armory", "Bone").
function Icons.UIImage(label: ImageLabel, name: string)
	local i = uiIndex[name] or uiIndex.All
	label.Image = Icons.UISheet
	label.ImageRectSize = Vector2.new(128, 128)
	label.ImageRectOffset = Vector2.new((i % 8) * 128, math.floor(i / 8) * 128)
end

function Icons.HasUI(name: string): boolean
	return uiIndex[name] ~= nil
end

local CLASS_ORDER = { "Ranger", "FieldMedic", "Wrangler", "PaleoEngineer", "Tracker", "PyroVulcanist", "ApexHunter", "Chronoshifter", "Beastmaster" }
local SKILL_ORDER = { "WeaponDamage", "RangedDamage", "MeleeDamage", "WeakPointDamage", "ScopedDamage", "FireDamage", "ApexDamage", "UnawareDamage",
	"PetDamage", "SedationPower", "KillCredits", "CaptureCredits", "XPGain", "AmberYield", "MaxHealth", "HealthRegen",
	"DamageReduction", "SprintSpeed", "MaxStamina", "StaminaRegen", "ReviveSpeed", "BleedOutTime", "GadgetCooldown", "ScanRadius",
	"Stealth", "ConsumableHeal", "TurretPower", "UltCharge", "Ultimate" }

local classIndex, skillIndex = {}, {}
for i, id in CLASS_ORDER do
	classIndex[id] = i - 1
end
for i, id in SKILL_ORDER do
	skillIndex[id] = i - 1
end

function Icons.ClassImage(label: ImageLabel, classId: string)
	local i = classIndex[classId] or 0
	label.Image = Icons.ClassSheet
	label.ImageRectSize = Vector2.new(256, 256)
	label.ImageRectOffset = Vector2.new((i % 3) * 256, math.floor(i / 3) * 256)
end

function Icons.SkillImage(label: ImageLabel, stat: string?)
	local i = skillIndex[stat or "Ultimate"] or skillIndex.Ultimate
	label.Image = Icons.SkillSheet
	label.ImageRectSize = Vector2.new(128, 128)
	label.ImageRectOffset = Vector2.new((i % 8) * 128, math.floor(i / 8) * 128)
end

return Icons
