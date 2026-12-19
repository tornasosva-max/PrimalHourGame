-- State: small shared client state that several controllers read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)

local State = {
	Aiming = false,
	Sprinting = false, -- true only while sprint is held AND the character is moving
	ShoulderRight = true,
	CameraProfile = "Ranger", -- "Ranger" | "DinoLarge" | "DinoSmall"
	Biome = "Fernwood", -- updated by WorldFXController from the character position
	Cinematic = false, -- true during landmark fly-bys (hides reticle/HUD)
	TabletOpen = false,
	HideUI = false, -- v162: the HIDE UI button (UI/HideUI)
	Downed = false,
	Stamina = 1, -- 0..1, written every frame by MovementController (no Changed event)
	-- Weapon HUD state, written by the weapon system (Phase 4)
	WeaponInfo = nil :: { Name: string, Ammo: number?, MaxAmmo: number?, Reserve: number?, Tier: number?, Melee: boolean? }?,
	Hotbar = {} :: { [number]: { Id: string, Name: string, Short: string, Count: number? }? },
	ActiveSlot = 0, -- 1-5 gun bar, 6-10 utility bar (v108)
	BarPage = "Guns", -- which bar the HUD shows: "Guns" | "Utility"; number keys pick from it
	UltCharge = 0, -- 0..1
	Changed = Signal.new(), -- (key, value)
}

-- Reasons the mouse cursor should be free (menus, debug panel, Alt held...).
local mouseFreeReasons: { [string]: boolean } = {}

function State.Set(key: string, value: any)
	if State[key] ~= value then
		State[key] = value
		State.Changed:Fire(key, value)
	end
end

function State.SetMouseFree(reason: string, free: boolean)
	mouseFreeReasons[reason] = free or nil
	State.Changed:Fire("MouseFree", State.IsMouseFree())
end

function State.IsMouseFree(): boolean
	return next(mouseFreeReasons) ~= nil
end

-- true when a menu / minigame other than the listed reasons has the cursor (mobile buttons hide)
function State.MouseFreeExcept(ignore: { [string]: boolean }): boolean
	for reason in mouseFreeReasons do
		if not ignore[reason] then
			return true
		end
	end
	return false
end

-- Mobile button pad (MobileControls) writes these; controllers read them like held keys.
State.MobileFire = false -- FIRE held (vehicle gunner seat)
State.MobileUp = false -- flying dino: climb
State.MobileDown = false -- flying dino: dive
State.MobileGiveUp = false -- downed: hold to give up

return State
