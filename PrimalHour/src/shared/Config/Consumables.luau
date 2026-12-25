-- One-use consumables. MaxStack = how many you can carry. Thrown/placed items land where you aim.

local Consumables = {
	Bandage = { Name = "Bandage", Short = "BNDG", Cost = 40, MaxStack = 10, Heal = 25, UseTime = 2, Rarity = "Common" },
	MedSyringe = { Name = "Med-Syringe", Short = "MED", Cost = 150, MaxStack = 5, Heal = 70, UseTime = 1, Rarity = "Uncommon" },
	Adrenaline = { Name = "Adrenaline Shot", Short = "ADR", Cost = 120, MaxStack = 5, Duration = 12, SprintMultiplier = 1.2, UseTime = 0.5, Rarity = "Uncommon" },
	MeatBait = { Name = "Meat Bait", Short = "MEAT", Cost = 80, MaxStack = 5, Duration = 15, Radius = 120, Placed = true, Attracts = "Carnivore", Rarity = "Common" },
	FernBundle = { Name = "Fern Bundle", Short = "FERN", Cost = 60, MaxStack = 5, Duration = 20, Radius = 80, Placed = true, Calms = "Herbivore", Rarity = "Common" },
	SmokeBomb = { Name = "Smoke Bomb", Short = "SMK", Cost = 100, MaxStack = 5, Radius = 16, Duration = 8, Thrown = true, Rarity = "Common" },
	Flashbang = { Name = "Flashbang", Short = "FLSH", Cost = 140, MaxStack = 5, Radius = 20, StunTime = 2.5, Thrown = true, Rarity = "Uncommon" },
	TarGrenade = { Name = "Tar Grenade", Short = "TAR", Cost = 180, MaxStack = 5, Radius = 12, Duration = 8, Slow = 0.5, Thrown = true, Rarity = "Uncommon" },
	TripwireSnare = { Name = "Tripwire Snare", Short = "SNR", Cost = 160, MaxStack = 4, RootTime = 3, Placed = true, Rarity = "Uncommon" },
	FencePost = { Name = "Electric Fence Post", Short = "FNC", Cost = 250, MaxStack = 4, Duration = 45, Health = 300, Dps = 20, Placed = true, Rarity = "Rare" },
	AutoTurret = { Name = "Auto-Turret", Short = "TUR", Cost = 600, MaxStack = 2, Duration = 240, Damage = 8, FireRate = 4, Range = 80, Placed = true, Rarity = "Rare" },
}

-- v171: in a survival run what you build at the camp stands for a day and a night
if require(script.Parent.Parent.Modules.Place).IsSurvival then
	local Run = require(script.Parent.Survival)
	local day = (Run.Clock.Dawn + Run.Clock.Day + Run.Clock.Dusk + Run.Clock.Night) * Run.DeployNights
	Consumables.FencePost.Duration = day
	Consumables.AutoTurret.Duration = day
	Consumables.AutoTurret.Damage, Consumables.AutoTurret.Range = 4, 55 -- (v178: enemies have little health here)
	Consumables.FencePost.Dps = 12
end

return Consumables
