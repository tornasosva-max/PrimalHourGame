-- Camera tuning. All "K" values are spring stiffness used as alpha = 1 - exp(-K * dt):
-- bigger = snappier, smaller = floatier.

local Camera = {
	-- Per-mode camera profiles. Dino Mode (Phase 8) switches between these.
	Profiles = {
		Ranger = {
			Offset = Vector3.new(2, 2.5, 9.5), -- right, up, back (X flips with shoulder swap)
			AimOffset = Vector3.new(1.6, 1.9, 4.2),
			PivotHeight = 0.6, -- above HumanoidRootPart (chest height keeps the whole body in frame)
			FOV = 70,
			SprintFOV = 78,
			AimFOV = 55,
		},
		Vehicle = { -- driving / riding: higher and further back
			Offset = Vector3.new(0, 6, 22),
			AimOffset = Vector3.new(1.5, 4, 12),
			PivotHeight = 2,
			FOV = 72,
			SprintFOV = 80,
			AimFOV = 60,
		},
		DinoLarge = { -- T-Rex, Titan, etc.: high and far
			Offset = Vector3.new(0, 12, 34),
			AimOffset = Vector3.new(0, 10, 26),
			PivotHeight = 6,
			FOV = 72,
			SprintFOV = 80,
			AimFOV = 64,
		},
		DinoSmall = { -- raptors: low and fast
			Offset = Vector3.new(1, 4.2, 15),
			AimOffset = Vector3.new(1, 3.2, 10),
			PivotHeight = 1.5,
			FOV = 76,
			SprintFOV = 88,
			AimFOV = 66,
		},
	},

	-- Look
	MouseSensitivity = 0.0035, -- radians per pixel
	AimSensitivityMultiplier = 0.55,
	GamepadSpeed = math.rad(240), -- radians/sec at full stick
	TouchSensitivity = 0.006,
	LookSmoothK = 28, -- smoothing on yaw/pitch
	PitchMin = -70,
	PitchMax = 60,

	-- Follow
	FollowK = 16, -- how tightly the pivot trails the character
	OffsetK = 10, -- shoulder swap / aim zoom blend
	FOVK = 7,

	-- Collision
	CollisionRadius = 0.6,
	CollisionInK = 30, -- pull in fast when something blocks the view
	CollisionOutK = 5, -- ease back out slowly (no jitter)
	MinDistance = 1.2,

	-- Feel
	RollMaxDegrees = 3,
	RollFromTurn = 0.012, -- degrees of roll per degree/sec of yaw speed
	RollFromStrafe = 1.6, -- degrees at full strafe
	RollK = 6,
	SprintBobAmplitude = 0.12,
	SprintBobFrequency = 9,
	FaceAimK = 18, -- how fast the character turns toward the aim while armed

	-- Shake (trauma model: shake = trauma^2, trauma decays per second)
	Shake = {
		TraumaDecay = 1.4,
		MaxOffset = 0.9, -- studs
		MaxAngle = 3.5, -- degrees
		Frequency = 18,
		-- Big-dino footsteps: trauma per step = size * FootstepSizeScale * (1 - distance/MaxRange)^2, capped.
		FootstepSizeScale = 0.06,
		FootstepMaxRange = 220,
		FootstepMaxTrauma = 0.75,
		DamageTraumaPerHP = 0.012,
	},

	-- Low health effects begin below this fraction of max health.
	LowHealthThreshold = 0.35,
}

return Camera
