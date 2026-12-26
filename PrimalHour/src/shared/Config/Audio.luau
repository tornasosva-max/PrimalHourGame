-- Sound asset ids. Leave a value as "" to keep that sound silent.
-- Code never crashes on a missing id; it just skips the sound.
-- Current picks are free Creator Store audio (mostly APM Music / Pro Sound Effects /
-- DistroKid, licensed for all Roblox experiences). Swap any id for your own uploads.

local Audio = {
	-- v169 music. Owner: "the background music is really boring ... it should change when you fight a dino ...
	-- the T-Rex start needs something intense". Every mood is a LIST of tracks: one is picked at random and the
	-- next follows when it ends, so a biome never loops one tune for ever. AudioController decides the mood.
	--   { Id, Volume, Start }   Volume evens out how loud the file itself is (all measured); Start = skip the
	--   quiet intro, in seconds. All tracks: APM Music (free to use on Roblox).
	Music = {
		-- Exploring: the time of day at the Outpost...
		Dawn = { { "1845349070", 0.28 }, { "9042799548", 0.27 } }, -- Epic Quest / Protector Of The Sky
		Day = { { "1837299746", 0.23 }, { "9042798478", 0.23 }, { "1845349070", 0.28 } }, -- Jurassic Island / Defender Of Men
		Dusk = { { "9045929119", 0.3, 12 }, { "9043371594", 0.3 } }, -- Ancient Grounds / Race to the Artifact
		-- ...and each biome's own sound from dawn to dusk
		Biomes = {
			Fernwood = { { "1835780881", 0.25 }, { "1837229461", 0.29 }, { "9039710489", 0.27 }, { "1837299746", 0.23 } }, -- Jungle Adventure / Wild Safari / Sunrise Safari drums
			Riverbend = { { "76140446141502", 0.32 }, { "9042799548", 0.27 } }, -- Epic Pirate Adventure / Protector Of The Sky
			TarPits = { { "1840783322", 0.36 }, { "1838891862", 0.32, 5 }, { "9045929119", 0.3, 12 } }, -- An African Safari / Safari Hunt
			Redstone = { { "1846271005", 0.31 }, { "1846471758", 0.25 }, { "1836289689", 0.4 } }, -- Toys For Boys / Fun Parade / Silly Chase
			Mirelight = { { "1838779199", 0.19 }, { "1838779357", 0.19 }, { "9044512469", 0.25 } }, -- Snake River / The Big Trees / Cypress Bayou (swamp blues)
			Cinder = { { "9045937563", 0.3, 12 }, { "9043653038", 0.27 } }, -- Volcanoes On Mars / Glory Awaits
			Fracture = { { "9043656661", 0.22 }, { "9039372477", 0.34 } }, -- Star Chasing / Time Explorers
		},
		Lobby = { { "1837299746", 0.21 }, { "1845349070", 0.25 }, { "9039372477", 0.3 } }, -- v170: Jurassic Island / Epic Quest / Time Explorers
		-- Night: drums and danger instead of a horror drone
		Night = { { "9048541013", 0.38 }, { "9043371594", 0.32 }, { "1838891862", 0.32, 5 } }, -- Battleground / Race to the Artifact / Safari Hunt
		BloodMoon = { { "9045951065", 0.3 }, { "1840980988", 0.27 } }, -- Darkness Incarnate / Empire Of The Apocalypse

		-- FIGHT! Starts the moment a dino bites you, hunts you, or you hit one
		Combat = {
			{ "9042642782", 0.31, 30 }, -- Alien Nation (huge monster-movie drums)
			{ "1837842549", 0.36, 17 }, -- Hell's Canyon
			{ "1836818493", 0.27, 12 }, -- Rampage
			{ "1847600858", 0.34 }, -- Hunting Fever
			{ "1845786153", 0.28 }, -- The Chase
			{ "1843011412", 0.34 }, -- War Drums Of The North
		},
		Boss = { { "1837301451", 0.34 }, { "9043173472", 0.32 } }, -- Epic Battle Simulator / Battle Divine
		BossRadius = 220,

		-- Being a dino: heavy, strutting monster rock; it goes wild when you fight
		Dino = { { "9042698873", 0.23 }, { "1845830535", 0.25 }, { "9048539429", 0.28 } }, -- War Machines / High Impact / Competitive Beast
		DinoFight = { { "9040414188", 0.25, 9 }, { "9042697273", 0.25 }, { "1845786792", 0.27 } }, -- Attack The Monsters / The Hammer / Damages
		-- The free T-Rex turn: a huge movie-trailer track from the first second, then metal for the rival at the end
		FreeDino = { { "9045953483", 0.36 }, { "9042698873", 0.28 } }, -- Last Man Standing / War Machines
		FreeRival = { { "9040414188", 0.31, 9 }, { "9042697273", 0.28 } }, -- Attack The Monsters / The Hammer

		-- v118 caves: slow, uneasy exploring music underground (the boss list takes over in a living Elder's lair)
		Cave = { { "1841178483", 0.22 } }, -- The Cavernous Deep (APM)
		Caves = {
			MossyHollow = { { "135763969159926", 0.22 } }, -- Crawling Caverns
			DrownedGrotto = { { "86797327075286", 0.22 } }, -- Luminous Depths Pt. 1
			BonepitCaverns = { { "129078333515876", 0.22 } }, -- Darkened Cavern
			RustVaults = { { "1837163051", 0.22 } }, -- The Cavern (APM)
			GlowrootCaverns = { { "1841178483", 0.22 } }, -- The Cavernous Deep (APM)
			MagmaDepths = { { "77719566372748", 0.22 } }, -- Magmatic Pressure (APM)
		},

		FadeSeconds = 3, -- between two exploring moods
		FightIn = 0.35, -- into a fight: nearly at once
		FightOut = 3.5, -- back to exploring (your tune goes on where it stopped)
		FightHold = 10, -- seconds after the last hit before the fight is over
		FightWin = 4, -- ...after you beat the dino (longer if another one is on you)
		Threat = 0.45, -- a hunter this close (player attribute Threat, 0..1) counts as a fight
		Hit = { "1842491883", 0.32 }, -- one big drum hit as a fight starts (Trailer Hit 1)
	},
	Ambience = {
		Birdsong = "9114892930", -- Jungle Birds Ambience 3 (Pro Sound Effects)
		NightInsects = "9117114084", -- Night Jungle 6 (Pro Sound Effects)
		Rain = "5911952995", -- Rain seamless loop
		Wind = "88113568272089", -- v123: wind rush loop (the Ice Age blizzard; same sound as the wingsuit's)
		Volume = 0.4,
	},
	-- v115 caves: a looping bed per cave + random short "accents" (a few seconds cut from a longer
	-- file). The surface birds / insects / rain fade out while you're underground.
	Caves = {
		Beds = {
			Drip = "9120505101", -- Water Cave Trickle Into Small Puddles (Pro Sound Effects)
			Lava = "318794788", -- Lava Bubbling Boiling Loop
		},
		-- v118: a deep, hollow drone under every cave (the "something is down here" feeling)
		Drone = { Id = "9112795463", Volume = 0.32 }, -- Hollow Rumble 1: deep, steady, foreboding (Pro Sound Effects)
		Accents = {
			Drip = { Id = "9120526794", Length = 45 }, -- Water Drip Single Drops (Pro Sound Effects)
			Creak = { Id = "9114496156", Length = 8.7 }, -- Floor Creaks, wood creaks (Pro Sound Effects)
			-- v118 unsettling extras, mixed into every cave now and then
			Rumble = { Id = "9114223511", Length = 90, Volume = 0.45 }, -- Earthquake, deep subterranean boom (PSE)
			Rocks = { Id = "9118691572", Length = 5.2, Volume = 0.35 }, -- Rocks slide and fall (PSE)
			Growl = { Id = "140520408524334", Length = 3, Volume = 0.16, Pitch = 0.55 }, -- a dino, far away in the dark
			Presence = { Id = "9112775898", Length = 66, Volume = 0.3 }, -- Eerie Presence 1 (PSE)
		},
		Extras = { "Rumble", "Rocks", "Growl", "Presence" },
		ExtraChance = 0.4, -- each accent: this chance to be one of the Extras instead of the cave's own
		List = {
			MossyHollow = { Bed = "Drip", Volume = 0.35, Accent = "Drip" },
			DrownedGrotto = { Bed = "Drip", Volume = 0.6, Accent = "Drip" },
			BonepitCaverns = { Bed = "Lava", Volume = 0.22, Accent = "Creak" },
			RustVaults = { Bed = "Drip", Volume = 0.2, Accent = "Creak" },
			GlowrootCaverns = { Bed = "Drip", Volume = 0.4, Accent = "Drip" },
			MagmaDepths = { Bed = "Lava", Volume = 0.5, Accent = "Creak" },
		},
		AccentGap = { 6, 14 }, -- seconds between accents
	},
	Stingers = {
		DuskSiren = "9073808042", -- outpost siren at dusk
		Nightfall = "115253554508615", -- dark horn
		BloodMoon = "115253554508615",
	},
	Player = {
		Heartbeat = "9043365842", -- Heartbeat 96 BPM (APM); loops faster as health drops
	},

	-- 3D sound effects (played by SfxController). Pitch < 1 = deeper/heavier, > 1 = lighter/snappier.
	Sfx = {
		Footstep = "74732964293646", -- gravel step (players; big dinos use it pitched way down)
		WetStep = "106996643110996", -- mud / shallow water / swamp
		-- v117 footsteps by surface (free Creator Store audio): a random one of each set per step
		GrassSteps = { "129956418693357", "78534941650081", "110522236020035" }, -- footstep grass 1-3
		StoneSteps = { "133325104274958", "93803555891980", "85682518019906", "80346333847986" }, -- Stone Footstep 1-4 (YuvoNet)
		WoodSteps = { "116028889166618", "92705710431057" }, -- footstep wood 1 / 3
		Roar = "140520408524334", -- mid-size dinos (raptors, dilos, herbivores...)
		SmallRoar = "257002167", -- size <= 6 (compies, gallimimus, raptors)
		BigRoar = "89654743385917", -- size >= 12 (T-rex, mutants, Apex)
		Gunshot = "82375898235574", -- fallback for any gun with Id = ""
		Reload = "127374386997069",
		HitMarker = "124972635680154", -- 2D, only you hear it
		UiClick = "15675059323", -- 2D, every button in the UI

		-- Per weapon:
		--   Id        sound id ("" = use Gunshot)
		--   Pitch     1 = as uploaded
		--   Volume    0..1+
		--   MaxSeconds  cut the sound off (with a short fade) after this long
		--   Restart   reuse one sound per player and restart it on every use instead of layering
		Weapons = {
			-- melee
			Machete = { Id = "7118966167", Pitch = 1, Volume = 0.8 },
			BoneClub = { Id = "86787215839515", Pitch = 1, Volume = 0.9 },
			ObsidianSpear = { Id = "98314099917500", Pitch = 1, Volume = 0.9, MaxSeconds = 1.2, Restart = true },
			RaptorClaws = { Id = "78858462817589", Pitch = 1, Volume = 0.85, MaxSeconds = 1.2, Restart = true },
			-- guns
			SurveyPistol = { Id = "", Pitch = 1.1, Volume = 0.7 },
			FlareRevolver = { Id = "3634981288", Pitch = 1, Volume = 0.8 },
			TranqRifle = { Id = "111839206301052", Pitch = 1, Volume = 0.7 },
			ScatterBlaster = { Id = "132711300701696", Pitch = 1, Volume = 1 },
			VolcanicRepeater = { Id = "5319503743", Pitch = 1, Volume = 0.6, MaxSeconds = 0.45 }, -- one shot per round fired
			ChronoRifle = { Id = "118615484029122", Pitch = 1, Volume = 0.75, MaxSeconds = 1.8 },
			BigGameExpress = { Id = "136523485", Pitch = 1, Volume = 1, MaxSeconds = 2.5 },
			-- launchers / special
			HarpoonGun = { Id = "94601065295612", Pitch = 1, Volume = 0.85, MaxSeconds = 1.6 },
			BolaLauncher = { Id = "70851649321506", Pitch = 1, Volume = 0.8, MaxSeconds = 1.6 },
			SonicEmitter = { Id = "131848559180789", Pitch = 1, Volume = 0.8, MaxSeconds = 2, Restart = true },
			AmberCannon = { Id = "70599989654197", Pitch = 1, Volume = 1, MaxSeconds = 3 },
			-- boss drops (v92)
			TyrantCleaver = { Id = "7118966167", Pitch = 0.78, Volume = 1, MaxSeconds = 1 },
			QuakeMaul = { Id = "86787215839515", Pitch = 0.7, Volume = 1, MaxSeconds = 1.4 },
			EmberLance = { Id = "118615484029122", Pitch = 0.82, Volume = 0.9, MaxSeconds = 1.6 },
			ShadowfangSMG = { Id = "6224645687", Pitch = 1.1, Volume = 0.5, MaxSeconds = 0.35 },
			Tidebreaker = { Id = "132711300701696", Pitch = 0.82, Volume = 1, MaxSeconds = 2 },
			-- fishing drops (v107; v110 water guns: short, pitched-up water splashes instead of bangs)
			ReefRepeater = { Id = "9119481921", Pitch = 1.9, Volume = 0.35, MaxSeconds = 0.22 },
			RiptideRifle = { Id = "9119481921", Pitch = 1.4, Volume = 0.55, MaxSeconds = 0.35 },
			LeviathanRailgun = { Id = "9119481921", Pitch = 0.85, Volume = 0.9, MaxSeconds = 0.9 },
			-- crystal weapons (v113 mining drops): bright, glassy versions of the usual shots
			GeodeCarbine = { Id = "5319503743", Pitch = 1.35, Volume = 0.5, MaxSeconds = 0.3 },
			PrismScatter = { Id = "132711300701696", Pitch = 1.2, Volume = 0.9, MaxSeconds = 1.5 },
			SunstoneSaber = { Id = "7118966167", Pitch = 0.9, Volume = 0.9, MaxSeconds = 0.9 },
			VoidheartRailgun = { Id = "118615484029122", Pitch = 0.7, Volume = 0.95, MaxSeconds = 1.6 },
			-- rebirth weapons (v139): the "time" sounds, pitched up and bright
			ParadoxPistol = { Id = "118615484029122", Pitch = 1.45, Volume = 0.6, MaxSeconds = 0.6 },
			EchoBlade = { Id = "7118966167", Pitch = 1.15, Volume = 0.9, MaxSeconds = 0.9 },
			TimewarpScatter = { Id = "132711300701696", Pitch = 1.35, Volume = 0.9, MaxSeconds = 1.4 },
			EpochRifle = { Id = "5319503743", Pitch = 1.2, Volume = 0.55, MaxSeconds = 0.35 },
			DawnbreakerHammer = { Id = "86787215839515", Pitch = 0.8, Volume = 1, MaxSeconds = 1.4 },
			FractureCannon = { Id = "70599989654197", Pitch = 1.25, Volume = 1, MaxSeconds = 2.5 },
			-- v143 BIOME ARSENAL: every biome has its own sound family. Layer = a second sound on top.
			-- jungle: pops, wood and buzzing
			BambooPopper = { Id = "134633278315554", Pitch = 1.35, Volume = 0.7, MaxSeconds = 0.4 },
			LeafbladeMachete = { Id = "7118966167", Pitch = 1.15, Volume = 0.8, MaxSeconds = 0.8 },
			ThornBow = { Id = "9113612888", Pitch = 1.7, Volume = 0.6, MaxSeconds = 0.5 },
			BeehiveLauncher = { Id = "9120809603", Pitch = 1.4, Volume = 0.7, MaxSeconds = 0.6, Layer = { Id = "93161411388250", Pitch = 1.1, Volume = 0.45, MaxSeconds = 1.2 } },
			-- shipwreck: black powder, conch, iron
			Blunderbuss = { Id = "132049253240174", Pitch = 1.45, Volume = 0.95, MaxSeconds = 1.3, Layer = { Id = "132711300701696", Pitch = 0.8, Volume = 0.6, MaxSeconds = 1 } },
			LullabyConch = { Id = "9113888413", Pitch = 1.2, Volume = 0.7, MaxSeconds = 1.4, Restart = true },
			AnchorSmasher = { Id = "86787215839515", Pitch = 0.75, Volume = 0.95, MaxSeconds = 1.2, Layer = { Id = "9125672562", Pitch = 0.9, Volume = 0.45, MaxSeconds = 0.8 } },
			SkippingCannon = { Id = "125205557479599", Pitch = 1.1, Volume = 1, MaxSeconds = 1.6 },
			SharkHarpoon = { Id = "94601065295612", Pitch = 0.9, Volume = 0.85, MaxSeconds = 1.6 },
			-- candy: pops, squishes, boings
			GumballBouncer = { Id = "132948338000932", Pitch = 1, Volume = 0.8, MaxSeconds = 0.5 },
			LollipopHammer = { Id = "86787215839515", Pitch = 1.3, Volume = 0.85, MaxSeconds = 0.9 },
			JellyBeanBlaster = { Id = "109359226723492", Pitch = 1.4, Volume = 0.5, MaxSeconds = 0.25 },
			CandyBomb = { Id = "114084372675009", Pitch = 0.8, Volume = 0.9, MaxSeconds = 0.8 },
			-- toy box: clicky plastic, springs and fireworks
			DartStorm = { Id = "9117054401", Pitch = 1.8, Volume = 0.35, MaxSeconds = 0.15 },
			SpringPunch = { Id = "111237552536869", Pitch = 0.9, Volume = 0.85, MaxSeconds = 0.8 },
			BottleRocket = { Id = "126697483821683", Pitch = 1.2, Volume = 0.8, MaxSeconds = 1.5 },
			WindUpWalker = { Id = "9120224646", Pitch = 1, Volume = 0.8, MaxSeconds = 1 },
			-- ice age: glassy cracks and crunching snow
			GlacierLance = { Id = "543280386", Pitch = 1.3, Volume = 0.8, MaxSeconds = 1, Layer = { Id = "118615484029122", Pitch = 1.5, Volume = 0.45, MaxSeconds = 1 } },
			BlizzardCannon = { Id = "9119315072", Pitch = 1.3, Volume = 0.9, MaxSeconds = 1, Layer = { Id = "70599989654197", Pitch = 1.4, Volume = 0.55, MaxSeconds = 1.5 } },
			FrostbiteGreatsword = { Id = "7118966167", Pitch = 0.8, Volume = 0.9, MaxSeconds = 1, Layer = { Id = "9114863539", Pitch = 1.3, Volume = 0.4, MaxSeconds = 0.6 } },
			-- (v164: it was the shock rod's quiet idle hum cut to 0.3 s, which you couldn't hear. Now a crackling
			-- zap restarted on every shot while you hold fire, with a bright shimmer on top)
			AuroraBeam = { Id = "9116275998", Pitch = 1.45, Volume = 0.75, MaxSeconds = 0.6, Restart = true, Layer = { Id = "118615484029122", Pitch = 2.2, Volume = 0.3, MaxSeconds = 0.18 } },
			-- magma: deep booms, roaring fire and rock
			MoltenCoreRifle = { Id = "5319503743", Pitch = 0.85, Volume = 0.6, MaxSeconds = 0.45 },
			VolcanoGreataxe = { Id = "86787215839515", Pitch = 0.65, Volume = 1, MaxSeconds = 1.4, Layer = { Id = "9118628381", Pitch = 0.9, Volume = 0.6, MaxSeconds = 1 } },
			DragonsBreath = { Id = "9114463219", Pitch = 1, Volume = 0.6, MaxSeconds = 0.5, Restart = true },
			MeteorMortar = { Id = "70599989654197", Pitch = 0.7, Volume = 1, MaxSeconds = 3 },
			-- not player-held
			JeepGun = { Id = "5319503743", Pitch = 1, Volume = 0.6, MaxSeconds = 0.45 }, -- the Ranger Jeep's mounted gun
			AutoTurret = { Id = "5319503743", Pitch = 1.3, Volume = 0.4, MaxSeconds = 0.3 },
			BaseTurret = { Id = "5319503743", Pitch = 1.15, Volume = 0.5, MaxSeconds = 0.35 }, -- outpost wall turrets
		},
	},

	-- Game event sounds (GameSfxController / SfxController.Fx). Same fields as Weapons above.
	-- Picked from free Creator Store audio (mostly Pro Sound Effects / APM); swap any Id freely.
	Fx = {
		-- mining / cargo / shops
		PickaxeHit = { Id = "9116676213", Pitch = 1.35, Volume = 0.55, MaxSeconds = 0.6 }, -- railroad hammer ring, pitched up = pick on crystal
		ShovelDig = { Id = "9114083260", Volume = 0.75, MaxSeconds = 1 }, -- Dirt Dig / Throws From Shovel 1
		ShovelToss = { Id = "9114083746", Volume = 0.65, MaxSeconds = 0.8 }, -- Dirt Dig / Throws From Shovel 12
		Pickup = { Id = "7381723507", Volume = 0.5 }, -- cargo added (amber, fossils, loot)
		Sell = { Id = "90531793028786", Volume = 0.6 }, -- cash register "ka-ching" when cargo is sold
		Purchase = { Id = "134821092416328", Volume = 0.5 }, -- spending Credits / Amber / Shards
		-- progress / UI
		LevelUp = { Id = "112485797063762", Volume = 0.7 },
		Reward = { Id = "102917398394442", Volume = 0.45 }, -- contracts, discoveries, named rewards
		TabletOpen = { Id = "107252455676581", Volume = 0.3, MaxSeconds = 1 }, -- hologram blip
		BossRisen = { Id = "1837950656", Volume = 0.8 }, -- APM "Brute Force Sting 3"
		BossKilled = { Id = "9067124098", Volume = 0.7 }, -- victory fanfare
		Downed = { Id = "122835002033356", Volume = 0.7 }, -- body hits the ground
		Revived = { Id = "90531047892742", Volume = 0.6 },
		-- dinos
		DinoBite = { Id = "9125466705", Volume = 0.9 }, -- PSE Creature Bite crunch / wet snap
		DinoBigStep = { Id = "9114078861", Volume = 1, MaxSeconds = 1.6 }, -- PSE Dinosaur Footsteps Boomy Thumps
		DinoBodyFall = { Id = "9125404769", Volume = 1, MaxSeconds = 2.2 }, -- PSE giant thumpy impact
		WingFlap = { Id = "9120773574", Volume = 0.7 }, -- PSE Wing Flaps, giant leathery
		Spit = { Id = "9120086770", Volume = 0.8, MaxSeconds = 0.8 },
		FireBreath = { Id = "9120009360", Volume = 1 }, -- PSE Thruster Blast, fiery bursts
		Stomp = { Id = "9114362625", Volume = 1 }, -- PSE dull thuddy explosion
		-- vehicles (engines loop; pitch rises with speed)
		BikeEngine = { Id = "134638037198140", Volume = 0.5 }, -- Motorcycle Idle 450cc
		CarEngine = { Id = "76770609315880", Volume = 0.55 }, -- Truck Engine Idle (looping)
		AirboatEngine = { Id = "4690306390", Volume = 0.55 },
		Horn = { Id = "127513531122725", Volume = 0.8, MaxSeconds = 1.5 },
		VehicleCrash = { Id = "9116546593", Volume = 0.8, MaxSeconds = 2 }, -- PSE Metal Crash
		GlideWind = { Id = "88113568272089", Volume = 0.6 }, -- wind rush loop (wingsuit)
		EngineStart = { Id = "104166405240929", Volume = 0.7, MaxSeconds = 2.5 },
		DoorClose = { Id = "121381393291287", Volume = 0.6, MaxSeconds = 1.5 },
		Skid = { Id = "103723782639124", Volume = 0.5, MaxSeconds = 1.4 }, -- dirt skid when sliding through turns
		Splash = { Id = "9119481921", Volume = 0.7, MaxSeconds = 2 }, -- airboat hitting the water
		-- items
		Throw = { Id = "127385391673824", Volume = 0.6, MaxSeconds = 0.6 },
		Heal = { Id = "90485274470422", Volume = 0.6 },
		Warning = { Id = "4940109913", Pitch = 0.6, Volume = 0.6, MaxSeconds = 0.18 }, -- backpack full / errors: one short, low tick (v177)
		Equip = { Id = "127374386997069", Pitch = 1.4, Volume = 0.3, MaxSeconds = 0.4 }, -- weapon swap click (reload sound, short + high)
		-- base / world
		GateMove = { Id = "9116799448", Volume = 1 }, -- PSE huge steel rolling groan
		GateAlarm = { Id = "77365376516479", Volume = 0.45, MaxSeconds = 3 },
		SupplyDropLand = { Id = "9119634730", Volume = 1, MaxSeconds = 3 }, -- PSE steel pallet drop
		-- throwables
		Explosion = { Id = "138533090376585", Volume = 1 },
		Flashbang = { Id = "130435518414889", Volume = 0.9 },
		SmokeHiss = { Id = "9116496074", Volume = 0.6 }, -- PSE pressure air release
		TarSplat = { Id = "9120086770", Pitch = 0.7, Volume = 0.9, MaxSeconds = 1 },
		SnareSnap = { Id = "9116702270", Pitch = 1.2, Volume = 0.8, MaxSeconds = 0.6 },
		PinPull = { Id = "9114659833", Pitch = 1.1, Volume = 0.7, MaxSeconds = 0.5 }, -- grenade pin / spoon ping
		GrenadeBounce = { Id = "9116537007", Volume = 0.6, MaxSeconds = 0.5 }, -- metal can hits the ground
		-- heals / placing (v92)
		BandageWrap = { Id = "9113836270", Volume = 0.55, MaxSeconds = 1 }, -- cloth wrap / rip
		SyringeInject = { Id = "9116496074", Pitch = 1.8, Volume = 0.5, MaxSeconds = 0.4 }, -- short pressure hiss
		Adrenaline = { Id = "9116496074", Pitch = 2.2, Volume = 0.55, MaxSeconds = 0.35 },
		PlaceDown = { Id = "9119634730", Pitch = 1.6, Volume = 0.35, MaxSeconds = 0.5 }, -- kit set on the ground
		BaitDrop = { Id = "9120086770", Pitch = 1.3, Volume = 0.6, MaxSeconds = 0.6 }, -- wet meat plop
		SnareSet = { Id = "9116702270", Pitch = 0.85, Volume = 0.6, MaxSeconds = 0.5 },
		-- deployables
		TurretDeploy = { Id = "9118941667", Volume = 0.7, MaxSeconds = 1.6 }, -- servo motor whirr
		ElectricZap = { Id = "9116275998", Volume = 0.6, MaxSeconds = 0.6 }, -- shock rod zaps a dino
		ElectricHum = { Id = "9112823813", Volume = 0.25 }, -- shock rod idle buzz (looped)
		-- grapple hook
		GrappleFire = { Id = "109834909805935", Volume = 0.8, MaxSeconds = 1 },
		GrappleLatch = { Id = "135577483608941", Volume = 0.8, MaxSeconds = 1 },
		GrappleReel = { Id = "91159774426415", Volume = 0.45 }, -- winch (looped while pulling)
		-- loot / crafting
		Craft = { Id = "9118578917", Volume = 0.6, MaxSeconds = 1.5 },
		ArmorEquip = { Id = "130560557198529", Volume = 0.6, MaxSeconds = 1.5 },
		RareDrop = { Id = "132574644259001", Volume = 0.8 },
		RareMaterial = { Id = "102917398394442", Pitch = 1.2, Volume = 0.5 },
		-- melee
		MeleeWhoosh = { Id = "5789211405", Volume = 0.7, MaxSeconds = 0.7 }, -- fast blade whoosh (pitched per weapon / combo step)
		-- fossil excavation minigame
		DigSuccess = { Id = "4612374393", Volume = 0.55, MaxSeconds = 1.2 }, -- clean brush stroke chime
		DigPerfect = { Id = "79130903404606", Volume = 0.6, MaxSeconds = 1.5 }, -- perfect stroke sparkle
		DigMiss = { Id = "9114083746", Pitch = 0.65, Volume = 0.7, MaxSeconds = 0.6 }, -- rough scrape
		DigComplete = { Id = "102917398394442", Volume = 0.7 }, -- fossil lifted out
		DigFail = { Id = "9125404769", Pitch = 1.4, Volume = 0.6, MaxSeconds = 1.2 }, -- crumble
		-- amber mining minigame
		AmberTap = { Id = "4612374495", Volume = 0.35, MaxSeconds = 0.6 }, -- 2D click confirm
		AmberCrack = { Id = "86693923170549", Volume = 0.8, MaxSeconds = 0.8 }, -- crystal cracking
		AmberShatter = { Id = "103542464561281", Pitch = 0.8, Volume = 1, MaxSeconds = 2 }, -- the deposit bursts
		-- dino mode
		DinoAbility = { Id = "74248579135630", Pitch = 0.8, Volume = 0.8, MaxSeconds = 0.8 }, -- swipes, sweeps, charges, pounces
		DinoBuff = { Id = "80273888863922", Volume = 0.6, MaxSeconds = 1.5 }, -- shell / sprint / fade / side switch / stat point
		DinoHeal = { Id = "113813942754476", Volume = 0.6, MaxSeconds = 2 }, -- herd hum, guardian healing
		-- bosses
		BossWarn = { Id = "77365376516479", Pitch = 0.8, Volume = 0.5, MaxSeconds = 0.6 }, -- red telegraph appears
		BossPower = { Id = "1837950656", Volume = 0.6, MaxSeconds = 2.5 }, -- a boss uses a signature power
		-- ultimates / level up (v96)
		UltCast = { Id = "93989620006639", Volume = 0.7 }, -- magic spell cast: every ultimate starts with it
		UltRush = { Id = "119573908217733", Volume = 0.55, MaxSeconds = 1.6 }, -- dash wind burst under the cast
		UltReady = { Id = "72113358333237", Pitch = 1.1, Volume = 0.45 }, -- the meter just filled up
		LevelUpFanfare = { Id = "9047102381", Volume = 0.55 }, -- APM "Game Day Warrior Sting 1"

		-- v98 geysers (3D, at the pool)
		GeyserRumble = { Id = "9116799448", Pitch = 0.45, Volume = 0.7, MaxSeconds = 7 }, -- deep groan while it charges
		GeyserErupt = { Id = "9120009360", Pitch = 0.55, Volume = 1, MaxSeconds = 3.5 }, -- roaring blast of steam
		GeyserSplash = { Id = "9119481921", Pitch = 0.8, Volume = 0.9, MaxSeconds = 3 }, -- water crashing back down
		GeyserHiss = { Id = "9116496074", Pitch = 0.6, Volume = 0.7, MaxSeconds = 3 },

		-- v97 hit feedback
		Crit = { Id = "79130903404606", Pitch = 1.35, Volume = 0.55, MaxSeconds = 0.7 }, -- sparkle "ding" on a weak-point hit
		CritPunch = { Id = "9116546593", Pitch = 1.8, Volume = 0.3, MaxSeconds = 0.35 }, -- metallic thunk under it

		-- v132 creature hits: each attack style sounds different (bite crunch / claw slash / horn bonk / tail whack)
		ClawSlash = { Id = "88967797911082", Volume = 0.75, MaxSeconds = 0.8 }, -- claw rake
		Bonk = { Id = "3765689841", Volume = 0.7, MaxSeconds = 0.7 }, -- cartoon bonk: dome / horn hits, dizzy crashes
		TailWhack = { Id = "9114362625", Pitch = 1.5, Volume = 0.7, MaxSeconds = 0.6 }, -- heavy thud of a tail / club

		-- v136 biome creature moves (CreatureMoves `Sound` on a move = plays as it starts; on a hop = plays on landing)
		RockRoll = { Id = "9113924520", Pitch = 0.75, Volume = 0.9, MaxSeconds = 2 }, -- Glyptodon rolling over the ground
		ShellClack = { Id = "9118689425", Pitch = 1.3, Volume = 0.8, MaxSeconds = 0.7 }, -- plates clacking shut
		TigerPurr = { Id = "9120038042", Pitch = 0.9, Volume = 0.6, MaxSeconds = 2 }, -- low breathy purr as it goes see-through
		GummySquish = { Id = "128864526583649", Pitch = 1.2, Volume = 0.9, MaxSeconds = 1.2 }, -- wet sticky splat
		GummyPop = { Id = "9120313398", Pitch = 1.7, Volume = 0.8, MaxSeconds = 0.8 }, -- bloop! as it splits
		Boing = { Id = "111237552536869", Pitch = 1, Volume = 0.9, MaxSeconds = 1.3 }, -- squeaky spring
		RocketLaunch = { Id = "9120009360", Pitch = 1.7, Volume = 0.6, MaxSeconds = 0.8 }, -- fizzy toy rockets
		RobotBeep = { Id = "9119100184", Pitch = 0.75, Volume = 0.6, MaxSeconds = 0.8 }, -- laser charge-up bleep
		WindUp = { Id = "9118203389", Pitch = 1, Volume = 0.9, MaxSeconds = 0.4 }, -- key winding click
		RobotServo = { Id = "9118340555", Pitch = 1.2, Volume = 0.7, MaxSeconds = 2 }, -- whirring spin
		SnowThump = { Id = "9119315072", Pitch = 1, Volume = 0.85, MaxSeconds = 1.6 }, -- snow piling up / dumping
		IceCrack = { Id = "9114863539", Pitch = 0.8, Volume = 0.8, MaxSeconds = 1.6 }, -- ice shards rattling
		PigSqueal = { Id = "9117370251", Pitch = 1, Volume = 0.85, MaxSeconds = 1.4 },
		Snort = { Id = "9113634896", Pitch = 1.3, Volume = 0.9, MaxSeconds = 0.4 }, -- ash blown out of the snout
		LavaBloop = { Id = "9120313398", Pitch = 0.45, Volume = 0.9, MaxSeconds = 1.4 }, -- thick lava bubbling
		Rubble = { Id = "9118692384", Pitch = 0.8, Volume = 0.9, MaxSeconds = 2 }, -- rocks grinding into armour

		-- v137 creature move sounds (every move starts with one and lands with one; ids already used above, re-pitched)
		TrackLock = { Id = "9114659833", Pitch = 1.5, Volume = 0.6, MaxSeconds = 0.4 }, -- ping! a following warning just locked
		LeapWhoosh = { Id = "5789211405", Pitch = 0.55, Volume = 0.85, MaxSeconds = 0.7 }, -- big body leaving the ground
		DashWhoosh = { Id = "119573908217733", Pitch = 1.3, Volume = 0.6, MaxSeconds = 0.8 }, -- a burst of speed
		Burrow = { Id = "9116799448", Pitch = 0.6, Volume = 0.8, MaxSeconds = 1.4 }, -- deep rumble under the ground
		DirtBurst = { Id = "9114083746", Pitch = 0.6, Volume = 1, MaxSeconds = 0.8 }, -- earth thrown up
		BeamHum = { Id = "9112823813", Pitch = 1.5, Volume = 0.7, MaxSeconds = 2.2 }, -- a beam firing
		Whirr = { Id = "9118340555", Pitch = 1.9, Volume = 0.65, MaxSeconds = 1.6 }, -- spinning blades / boomerangs
		BigThud = { Id = "9125404769", Pitch = 0.9, Volume = 1, MaxSeconds = 1.6 }, -- something huge landing
		CannonBoom = { Id = "138533090376585", Pitch = 0.85, Volume = 0.8, MaxSeconds = 1.2 },
		Sparkle = { Id = "79130903404606", Pitch = 1.1, Volume = 0.6, MaxSeconds = 1 },
		ToyClack = { Id = "9116537007", Pitch = 1.4, Volume = 0.7, MaxSeconds = 0.5 }, -- plastic / tin clatter
		Freeze = { Id = "86693923170549", Pitch = 1.2, Volume = 0.8, MaxSeconds = 0.8 }, -- ice forming
		Shatter = { Id = "103542464561281", Pitch = 1.3, Volume = 0.8, MaxSeconds = 1.2 }, -- ice / crystal breaking
		Hiss = { Id = "9116496074", Pitch = 1.2, Volume = 0.6, MaxSeconds = 0.8 },
		Sizzle = { Id = "9116496074", Pitch = 0.75, Volume = 0.7, MaxSeconds = 1.2 }, -- lava / fire hiss
		Boom = { Id = "9114362625", Pitch = 0.7, Volume = 1, MaxSeconds = 1.2 }, -- deep sonic boom
		Fizz = { Id = "9120009360", Pitch = 2.2, Volume = 0.5, MaxSeconds = 0.6 }, -- soda / sugar fizz
		WindRush = { Id = "88113568272089", Volume = 0.6, MaxSeconds = 1.5 },

		-- v143 Biome Arsenal weapon effects
		SeedPop = { Id = "134633278315554", Pitch = 0.85, Volume = 0.9, MaxSeconds = 0.6 }, -- giant seed bursting
		BeeBuzz = { Id = "93161411388250", Pitch = 1, Volume = 0.6, MaxSeconds = 2.5 }, -- angry swarm
		Firework = { Id = "118238322532880", Pitch = 1, Volume = 0.9, MaxSeconds = 2 },
		Confetti = { Id = "85683717759388", Pitch = 1, Volume = 0.7, MaxSeconds = 1.5 },
		MeteorFall = { Id = "118217695193917", Pitch = 0.8, Volume = 0.9, MaxSeconds = 1.2 }, -- burning rock whoosh
		Firebomb = { Id = "127421570919272", Pitch = 1, Volume = 1, MaxSeconds = 2 },
		MetalClang = { Id = "9125672562", Pitch = 1, Volume = 0.7, MaxSeconds = 0.9 },
		ArrowHit = { Id = "106904683521469", Pitch = 1, Volume = 0.7, MaxSeconds = 0.6 },
		Splat = { Id = "123010080760049", Pitch = 1.2, Volume = 0.7, MaxSeconds = 0.8 }, -- jelly / honey splat
		Avalanche = { Id = "9125366799", Pitch = 1.2, Volume = 0.6, MaxSeconds = 2 }, -- blizzard roar
		WindUpKey = { Id = "9120220652", Pitch = 1, Volume = 0.8, MaxSeconds = 1 }, -- toy key ratchet

		-- v163: things that had no sound at all (ids already used above, re-pitched)
		ScanPulse = { Id = "9119100184", Pitch = 1.5, Volume = 0.6, MaxSeconds = 1.2 }, -- motion scanner ping
		DinoCall = { Id = "9114300941", Pitch = 0.8, Volume = 0.9, MaxSeconds = 2.5 }, -- the dino call horn
		Goggles = { Id = "9118941667", Pitch = 2, Volume = 0.4, MaxSeconds = 0.45 }, -- night vision on / off whirr
		Spray = { Id = "9116496074", Pitch = 1.7, Volume = 0.5, MaxSeconds = 0.8 }, -- scent mask spray
		Toast = { Id = "15675059323", Pitch = 1.35, Volume = 0.3 }, -- a message pops up
		TabletClose = { Id = "107252455676581", Pitch = 0.75, Volume = 0.25, MaxSeconds = 0.8 },
	},

	-- v132: every creature has its own voice (spotting you, its powers, hurt yelps, death cries) instead of
	-- three shared roars. Ids are PSE / Creator Store sounds (checked to load); Pitch is the voice's base pitch.
	Voices = {
		Raptor = { Ids = { "9125474229", "9125474505", "9125474511" }, Pitch = 1.15 }, -- sharp shrieks
		BigRaptor = { Ids = { "9125474511", "9125474878" }, Pitch = 0.9 }, -- lower, longer screech
		Compy = { Ids = { "9125473039", "9113991277" }, Pitch = 1.75 }, -- chirps
		Bird = { Ids = { "9118066964", "9118066003", "9118066673" }, Pitch = 0.75 }, -- raucous caws
		Ptero = { Ids = { "9125475148", "9125474878", "9125474235" }, Pitch = 1 },
		Parrot = { Ids = { "9117238720" }, Pitch = 0.85 },
		Honker = { Ids = { "9114300941" }, Pitch = 1.2 }, -- crest trumpet
		Penguin = { Ids = { "9114300941" }, Pitch = 1.75 }, -- squeaky trumpet
		Ram = { Ids = { "9116302323", "9116302511" }, Pitch = 1.4 }, -- short punchy bellow
		Horned = { Ids = { "9114300941", "9116304872" }, Pitch = 0.7 }, -- deep trumpet
		Turtle = { Ids = { "9114628818" }, Pitch = 0.65 },
		Tank = { Ids = { "9114628620", "9114628818", "9114630281" }, Pitch = 0.8 }, -- low rumbling growls
		Hisser = { Ids = { "9113989919", "9113991846", "9113991080" }, Pitch = 1 }, -- hiss and rattle
		Stalker = { Ids = { "9116302511", "9125629454" }, Pitch = 0.8 }, -- big cat roar, pitched down
		Night = { Ids = { "9125478014", "9113991846" }, Pitch = 0.62 }, -- v177 the Stalker of a survival run: a deep, hollow screech
		Spino = { Ids = { "9116303194", "9125629454" }, Pitch = 0.62 },
		Claws = { Ids = { "9125475729", "9125478014" }, Pitch = 0.7 }, -- weird hissing screech
		Ape = { Ids = { "9125438563", "9113792410" }, Pitch = 0.6 }, -- huge ape hoots
		Ash = { Ids = { "9125629454", "9116303194" }, Pitch = 0.72 },
		Croc = { Ids = { "9114808824", "119942673321708", "71315213217187" }, Pitch = 0.8 }, -- gator hiss
		Shark = { Ids = { "9114808824", "71315213217187" }, Pitch = 0.55 },
		Wraith = { Ids = { "9125478014", "9113991846" }, Pitch = 1.3 }, -- eerie screech
		Howl = { Ids = { "9120790529" }, Pitch = 1.25 }, -- raptor pack howl
		-- v136: the v135 biome creatures each get a voice of their own
		Glypto = { Ids = { "9117352464", "9117352636" }, Pitch = 0.55 }, -- deep snuffly pig grunts
		SabreCat = { Ids = { "9120051242", "9120050240", "9120050566" }, Pitch = 0.9 }, -- tiger snarls
		Gummy = { Ids = { "9114628321", "9114628113" }, Pitch = 1.6 }, -- silly squeaky mumble-growl
		JellyBat = { Ids = { "117491181431951", "9113988764" }, Pitch = 1.4 }, -- bat squeaks
		Toad = { Ids = { "9113859538", "9113858648", "9113857965" }, Pitch = 0.95 }, -- comic ribbits
		Robot = { Ids = { "9118272977", "9118272119", "9119100090" }, Pitch = 1 }, -- beeps and borps
		Rhino = { Ids = { "9113634952", "9113635074", "9113636194" }, Pitch = 0.8 }, -- bull snorts and grunts
		Yeti = { Ids = { "9125470784", "9125438563" }, Pitch = 0.72 }, -- big beast growl and hoot
		Hog = { Ids = { "9117369876", "9117344600", "9117370218" }, Pitch = 0.9 }, -- pig squeals
		Golem = { Ids = { "9125842137", "9118692384" }, Pitch = 0.55 }, -- grinding rumbly growl
	},
	-- species (or Theme_Species) -> voice; anything not listed keeps the size-based roar
	VoiceOf = {
		Velociraptor = "Raptor", Utahraptor = "BigRaptor", Compsognathus = "Compy", Gallimimus = "Bird", Pteranodon = "Ptero",
		Parasaurolophus = "Honker", Pachycephalosaurus = "Ram", Triceratops = "Horned", Ankylosaurus = "Tank",
		Dilophosaurus = "Hisser", ShadowbackAllosaurus = "Stalker", GlowjawSpinosaurus = "Spino", Therizinosaurus = "Claws", Stalker = "Night",
		AshbornCarnotaurus = "Ash", Deinosuchus = "Croc", MireWraith = "Wraith",
		Gloomstalker = "Raptor", Grottosuchus = "Croc", Tarclaw = "Hisser", Emberfang = "BigRaptor",
		Pirate_Parasaurolophus = "Penguin", Pirate_Pteranodon = "Parrot", Pirate_Therizinosaurus = "Ape",
		Pirate_Deinosuchus = "Shark", Pirate_Triceratops = "Turtle", Pirate_Utahraptor = "Raptor",
		-- v135 biome creatures
		Glyptodon = "Glypto", Smilodon = "SabreCat", GummyBear = "Gummy", JellyBat = "JellyBat", SqueakyToad = "Toad",
		TinRobot = "Robot", WoollyRhino = "Rhino", Yeti = "Yeti", EmberHog = "Hog", MagmaGolem = "Golem",
		-- v178 the Stalker's pack and (v179) the wild dinos
		HuskPup = "Compy", HuskRunner = "Raptor", HuskHunter = "BigRaptor", HuskThrower = "Hisser", HuskWitch = "Wraith", HuskBrute = "Rhino",
		HuskHorn = "Horned", HuskSail = "Spino", HuskTomb = "Tank", HuskBone = "Golem", HuskLord = "Night", -- (v180 bosses; the Bone King: big roar)
		Microceratus = "Compy", Ouranosaurus = "Honker", Styracosaurus = "Horned", Deinonychus = "Raptor", Stegosaurus = "Tank", MoonRaptor = "Bird",
	},

	-- Each Ultimate's own sound, keyed by the node's Effect (Config.Classes). Layers play together
	-- on top of UltCast + UltRush. Delay = seconds after activation.
	Ult = {
		WeakSight = { { Id = "9125598512", Volume = 0.8 } }, -- PSE hawk screech (Eagle Eye)
		SecondWind = { { Id = "9043365842", Pitch = 1.4, Volume = 0.9, MaxSeconds = 1.6 }, { Id = "90531047892742", Volume = 0.6, Delay = 0.4 } },
		TeamHaste = { { Id = "119573908217733", Pitch = 1.25, Volume = 0.8 }, { Id = "80273888863922", Pitch = 1.2, Volume = 0.6, MaxSeconds = 1.5 } },
		HealZone = { { Id = "90485274470422", Pitch = 0.85, Volume = 0.8 }, { Id = "4612374393", Pitch = 0.8, Volume = 0.5, Delay = 0.2 } },
		MassRevive = { { Id = "90531047892742", Pitch = 0.8, Volume = 0.9 }, { Id = "79130903404606", Pitch = 0.9, Volume = 0.6, Delay = 0.3 } },
		Stampede = { { Id = "140520408524334", Pitch = 1.25, Volume = 0.9 }, { Id = "9114078861", Pitch = 0.8, Volume = 1, MaxSeconds = 2, Delay = 0.3 } },
		SedationBurst = { { Id = "9116496074", Pitch = 0.75, Volume = 0.9 }, { Id = "79130903404606", Pitch = 0.6, Volume = 0.4 } },
		SummonPack = { { Id = "257002167", Pitch = 1, Volume = 0.9 }, { Id = "257002167", Pitch = 1.2, Volume = 0.7, Delay = 0.35 } },
		Lockdown = { { Id = "9116275998", Pitch = 0.75, Volume = 0.9, MaxSeconds = 1 }, { Id = "9116275998", Pitch = 1.1, Volume = 0.7, MaxSeconds = 0.8, Delay = 0.25 } },
		TurretDrop = { { Id = "9118941667", Volume = 0.8, MaxSeconds = 1.6 }, { Id = "9119634730", Volume = 0.8, MaxSeconds = 2, Delay = 0.5 } },
		Barrier = { { Id = "9112823813", Pitch = 1.6, Volume = 0.7, MaxSeconds = 1.8 }, { Id = "9116275998", Pitch = 0.6, Volume = 0.6, MaxSeconds = 0.8 } },
		Wallhack = { { Id = "107252455676581", Pitch = 0.6, Volume = 0.8, MaxSeconds = 1.5 }, { Id = "107252455676581", Pitch = 0.6, Volume = 0.5, MaxSeconds = 1.5, Delay = 0.6 } },
		Vanish = { { Id = "9116496074", Pitch = 1.6, Volume = 0.8, MaxSeconds = 0.8 }, { Id = "101785500992899", Volume = 0.6 } },
		SnareField = { { Id = "9116702270", Pitch = 0.85, Volume = 0.8, MaxSeconds = 0.5 }, { Id = "9116702270", Pitch = 1, Volume = 0.7, MaxSeconds = 0.5, Delay = 0.15 }, { Id = "9116702270", Pitch = 1.15, Volume = 0.6, MaxSeconds = 0.5, Delay = 0.3 } },
		Bombard = { { Id = "9120009360", Pitch = 0.7, Volume = 0.9 }, { Id = "9114362625", Pitch = 0.8, Volume = 0.8, Delay = 0.3 } },
		Inferno = { { Id = "9114446277", Volume = 1 }, { Id = "9120009360", Pitch = 0.85, Volume = 0.7, Delay = 0.15 } },
		AshCloud = { { Id = "9114362625", Pitch = 0.55, Volume = 1 }, { Id = "9116496074", Pitch = 0.5, Volume = 0.7 } },
		TrophyShot = { { Id = "127374386997069", Pitch = 0.8, Volume = 0.9 }, { Id = "102917398394442", Pitch = 1.1, Volume = 0.5, Delay = 0.3 } },
		MarkPrey = { { Id = "77365376516479", Pitch = 1.6, Volume = 0.6, MaxSeconds = 0.5 }, { Id = "77365376516479", Pitch = 1.9, Volume = 0.6, MaxSeconds = 0.5, Delay = 0.2 } },
		Fortitude = { { Id = "130560557198529", Pitch = 0.75, Volume = 0.9, MaxSeconds = 1.5 }, { Id = "9116546593", Pitch = 1.4, Volume = 0.4, MaxSeconds = 0.6 } },
		Rewind = { { Id = "91159774426415", Pitch = 2.2, Volume = 0.8, MaxSeconds = 1.2 }, { Id = "79130903404606", Pitch = 0.7, Volume = 0.5, Delay = 0.5 } },
		TimeStop = { { Id = "91185928326622", Pitch = 0.6, Volume = 0.9 }, { Id = "9116799448", Pitch = 1.6, Volume = 0.5, MaxSeconds = 1.5 } },
		TimeHaste = { { Id = "91185928326622", Pitch = 1.4, Volume = 0.8 }, { Id = "119573908217733", Pitch = 1.4, Volume = 0.6 } },
		AlphaRoar = { { Id = "89654743385917", Volume = 1 }, { Id = "9114362625", Pitch = 0.7, Volume = 0.6 } },
		FeralLink = { { Id = "140520408524334", Pitch = 0.8, Volume = 0.9 }, { Id = "113813942754476", Pitch = 0.8, Volume = 0.5, MaxSeconds = 1.5 } },
	},
}

-- v144: the opening cutscene (Controllers/IntroCutscene). Music = true plays on the cutscene's
-- music group (ducked in slow motion). All ids are Roblox / APM library sounds.
Audio.Intro = {
	-- lab
	LabHum = { Id = "9112823813", Volume = 0.35 },
	LabMusic = { Id = "1838405554", Volume = 0.45, Music = true }, -- "Watching and Waiting"
	Door = { Id = "9116799448", Volume = 0.7, Pitch = 0.9 },
	Lever = { Id = "9120094991", Volume = 0.9 },
	Click = { Id = "9120094991", Volume = 0.6, Pitch = 1.7 },
	PowerUp = { Id = "9125446911", Volume = 0.8 },
	CoilZap = { Id = "9116275998", Volume = 0.6 },
	Zap1 = { Id = "9116276051", Volume = 0.7 },
	Zap2 = { Id = "9116277954", Volume = 0.8 },
	Charge = { Id = "1837831943", Volume = 0.7 },
	PortalHum = { Id = "9119845261", Volume = 0.5 },
	Warp = { Id = "9040280833", Volume = 0.9 },
	WarpOut = { Id = "9040285219", Volume = 0.9 },
	Rush = { Id = "119573908217733", Volume = 0.7 },
	Whoosh = { Id = "5789211405", Volume = 0.7 },
	-- prehistoric
	Jungle = { Id = "9114892930", Volume = 0.55 },
	DangerMusic = { Id = "1839295059", Volume = 0.5, Music = true }, -- "Growing Danger"
	ChaseMusic = { Id = "1839653785", Volume = 0.55, Music = true }, -- "Suspenseful Chase"
	SinisterMusic = { Id = "1837107302", Volume = 0.5, Music = true }, -- "Sinister Thoughts"
	Raptor1 = { Id = "9125474229", Volume = 0.8 },
	Raptor2 = { Id = "9125474505", Volume = 0.8 },
	Raptor3 = { Id = "9125474511", Volume = 0.9 },
	Compy1 = { Id = "9125473039", Volume = 0.6, Pitch = 1.3 },
	Compy2 = { Id = "9113991277", Volume = 0.6, Pitch = 1.4 },
	Heartbeat = { Id = "9043365842", Volume = 0.8 },
	Roar = { Id = "89654743385917", Volume = 1 },
	Boom = { Id = "9114362625", Volume = 0.8 },
	Rumble = { Id = "9114223511", Volume = 0.7 },
	Presence = { Id = "9112775898", Volume = 0.8 },
	BigStep = { Id = "9114078861", Volume = 0.9 },
	Bite = { Id = "9125466705", Volume = 1 },
	Thud = { Id = "9125404769", Volume = 0.8 },
	TimeStop = { Id = "91185928326622", Volume = 0.9, Pitch = 0.6 },
	Pistol = { Id = "134633278315554", Volume = 0.9, Pitch = 1.2 },
	Step = { Id = "74732964293646", Volume = 0.45 },
	Gasp = { Id = "9125572759", Volume = 0.9 }, -- v144: frightened gasp (Pro Sound Effects) when the pack spots them
	-- malfunction
	GenDown = { Id = "79370982847210", Volume = 0.9 },
	PowerDown = { Id = "118112255053318", Volume = 0.8 },
	ElecDown = { Id = "135847326073354", Volume = 0.8 },
	Creak = { Id = "9125666044", Volume = 1 },
	MetalHit = { Id = "9116684901", Volume = 1 },
	-- title + captions
	Tick = { Id = "4940109913", Volume = 0.7 },
	Type = { Id = "2111554497", Volume = 0.12, Pitch = 1.8 },
	TrailerHit = { Id = "1842491883", Volume = 1, Music = true }, -- "Trailer Hit 1"
	AnnihilationHit = { Id = "1835341617", Volume = 0.8, Music = true },
	MayhemHit = { Id = "9039938025", Volume = 0.7, Music = true },
}

return Audio
