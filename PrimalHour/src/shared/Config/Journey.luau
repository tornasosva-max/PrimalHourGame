-- Journey (v138): what to do next once the tutorial is done. One chapter per biome, always ONE goal,
-- a marker to it, and Explorer XP + Credits when it is done. Each chapter ends with "Reach Level N",
-- the level that opens the next biome, so a player always knows what they are working towards.
--
-- Server: JourneyService counts the goals (data.Journey = { Chapter, Step, Progress }) and mirrors them
-- to the player attributes JourneyChapter / JourneyStep / JourneyProgress / JourneyDone.
-- Client: TutorialUI turns into the Journey tracker after the last tutorial step.
--
-- Goal kinds:
--   Kill      { Count, Biome?, Species?, Night? }  hunt dinos (Biome = where you are when it drops)
--   Capture   { Count }                            sing a dino to sleep (Lullaby Conch) and capture it
--   Mine      { Count, Cave? }                     ore veins broken (Cave = inside that cave)
--   Fish      { Count, Zone? }                     fish caught (Zone "Lava" = at the Lava Dock)
--   Fossil    { Count }                            fossils dug up
--   Landmark  { Id }                               find a landmark          (done at once if found)
--   Cave      { Id }                               walk into a cave         (done at once if found)
--   Biome     { Biome }                            set foot in a biome
--   Night     { Count }                            survive nights (online from dusk to dawn)
--   Guardian  { Count, Cave? }                     help beat a cave Elder
--   Boss      { Count }                            help beat a night boss
--   Own       { Rod | Pick | Weapon | Gadget }     own one ("Any" = any rod / pickaxe besides the free one)
--   Level     { Level }                            reach an Explorer Level
--   Dino      { Biome? }                           play as a dino (Gene Lab) once (v158; done if you already have);
--                                                  with Biome: inject a look from that biome's Gene Lab tab
-- Optional = true: the tracker offers SKIP. Bosses and Elders need a group, so they are always optional
-- (a kid playing alone must never get stuck behind one).
--
-- Hints are written for PC; the client swaps "press [E]" for "tap the button" on phones.

local Journey = {}

Journey.Chapters = {
	{
		Id = "Jungle", Name = "THE JUNGLE", Biome = "Fernwood",
		Reward = { XP = 150, Credits = 100 }, Bonus = { XP = 300, Credits = 500 },
		Steps = {
			{ Kind = "Kill", Count = 3, Biome = "Fernwood", Title = "HUNT 3 JUNGLE DINOS",
				Hint = "Bigger dinos pay more!" },
			{ Kind = "Dino", Title = "BECOME A DINO!",
				Hint = "Collect dino DNA and you can PLAY AS IT!" },
			{ Kind = "Landmark", Id = "BrokenClocktower", Title = "FIND THE BROKEN CLOCKTOWER",
				Hint = "Follow the arrow for big XP!" },
			{ Kind = "Cave", Id = "MossyHollow", Title = "EXPLORE MOSSY HOLLOW",
				Hint = "A cave right by the base. Walk in!" },
			{ Kind = "Mine", Count = 5, Cave = "MossyHollow", Title = "MINE 5 ORE VEINS",
				Hint = "Find shiny ore in a cave and press [E]!" },
			{ Kind = "Night", Count = 1, Title = "SURVIVE A NIGHT",
				Hint = "Big dinos, more XP! Scared? Stay near the base." },
			{ Kind = "Level", Level = 3, Title = "REACH LEVEL 3",
				Hint = "Shipwreck Bay opens at Level 3." },
		},
	},
	{
		Id = "Shipwreck", Name = "SHIPWRECK BAY", Biome = "Riverbend",
		Reward = { XP = 250, Credits = 200 }, Bonus = { XP = 500, Credits = 1000 },
		Steps = {
			{ Kind = "Biome", Biome = "Riverbend", Title = "CROSS INTO SHIPWRECK BAY",
				Hint = "The bridge is open. Cross over!" },
			{ Kind = "Own", Rod = "Any", Title = "GET A FISHING ROD",
				Hint = "Buy a Reed Rod at the Fishing Hut." },
			{ Kind = "Fish", Count = 3, Title = "CATCH 3 FISH",
				Hint = "Throw your line in the water and wait for a bite!" },
			{ Kind = "Landmark", Id = "SandbarGraveyard", Title = "FIND SKULL ROCK",
				Hint = "Find the giant skull. Follow the arrow!" },
			{ Kind = "Cave", Id = "DrownedGrotto", Title = "EXPLORE THE DROWNED GROTTO",
				Hint = "Sapphires grow in this sea cave!" },
			{ Kind = "Level", Level = 6, Title = "REACH LEVEL 6",
				Hint = "Candy Land opens at Level 6." },
		},
	},
	{
		Id = "Candy", Name = "CANDY LAND", Biome = "TarPits",
		Reward = { XP = 400, Credits = 350 }, Bonus = { XP = 800, Credits = 1800 },
		Steps = {
			{ Kind = "Biome", Biome = "TarPits", Title = "CROSS INTO CANDY LAND",
				Hint = "The Candy Land bridge is open!" },
			{ Kind = "Dino", Biome = "TarPits", Optional = true, Title = "PLAY AS A GUMMY DINO",
				Hint = "Get Candy Land dino DNA, then pick GUMMY in the Gene Lab." },
			{ Kind = "Landmark", Id = "MethaneChimney", Title = "FIND THE SODA GEYSER",
				Hint = "Follow the fizz!" },
			{ Kind = "Fossil", Count = 1, Title = "DIG UP A FOSSIL",
				Hint = "Find bones in the ground and press [E]!" },
			{ Kind = "Capture", Count = 1, Title = "CAPTURE A DINO",
				Hint = "Put a dino to sleep, then hold [E] next to it!" },
			{ Kind = "Cave", Id = "BonepitCaverns", Title = "EXPLORE GUMDROP CAVERNS",
				Hint = "A sweet cave on the east coast, full of Amethyst." },
			{ Kind = "Level", Level = 10, Title = "REACH LEVEL 10",
				Hint = "The Toy Box opens at Level 10." },
		},
	},
	{
		Id = "ToyBox", Name = "THE TOY BOX", Biome = "Redstone",
		Reward = { XP = 600, Credits = 500 }, Bonus = { XP = 1200, Credits = 2500 },
		Steps = {
			{ Kind = "Biome", Biome = "Redstone", Title = "CROSS INTO THE TOY BOX",
				Hint = "Go through the giant toy arch!" },
			{ Kind = "Landmark", Id = "NestingCliffs", Title = "FIND THE TOY CASTLE",
				Hint = "Follow the marker to the castle." },
			{ Kind = "Kill", Count = 10, Biome = "Redstone", Title = "HUNT 10 TOY BOX DINOS",
				Hint = "Toy Box dinos are tougher, and they pay much more." },
			{ Kind = "Cave", Id = "RustVaults", Title = "EXPLORE THE TOY CHEST VAULTS",
				Hint = "A cave on the west coast of the Toy Box." },
			{ Kind = "Guardian", Count = 1, Optional = true, Title = "BEAT A CAVE ELDER",
				Hint = "Beat the giant boss deep in a cave. Bring friends!" },
			{ Kind = "Level", Level = 15, Title = "REACH LEVEL 15",
				Hint = "The Ice Age opens at Level 15." },
		},
	},
	{
		Id = "IceAge", Name = "THE ICE AGE", Biome = "Mirelight",
		Reward = { XP = 900, Credits = 800 }, Bonus = { XP = 1800, Credits = 4000 },
		Steps = {
			{ Kind = "Biome", Biome = "Mirelight", Title = "CROSS INTO THE ICE AGE",
				Hint = "Bundle up! The Ice Age bridge is open." },
			{ Kind = "Landmark", Id = "WraithHollow", Title = "FIND THE MAMMOTH GRAVEYARD",
				Hint = "Giant tusks in the snow. Follow the marker." },
			{ Kind = "Cave", Id = "GlowrootCaverns", Title = "EXPLORE FROSTBITE CAVERNS",
				Hint = "Sunstone grows deep in this icy cave." },
			{ Kind = "Mine", Count = 10, Cave = "GlowrootCaverns", Title = "MINE 10 VEINS IN FROSTBITE",
				Hint = "Make a better pick at the Pickaxe Stand." },
			{ Kind = "Kill", Count = 15, Biome = "Mirelight", Title = "HUNT 15 ICE AGE DINOS",
				Hint = "Woolly, frosty and dangerous. Team up if you can!" },
			{ Kind = "Level", Level = 20, Title = "REACH LEVEL 20",
				Hint = "The Magma Fields open at Level 20." },
		},
	},
	{
		Id = "Magma", Name = "THE MAGMA FIELDS", Biome = "Cinder",
		Reward = { XP = 1200, Credits = 1200 }, Bonus = { XP = 2500, Credits = 6000 },
		Steps = {
			{ Kind = "Biome", Biome = "Cinder", Title = "CROSS INTO THE MAGMA FIELDS",
				Hint = "The hottest place of all. Good luck!" },
			{ Kind = "Landmark", Id = "CalderaRim", Title = "FIND THE LAVA LAKE LOOKOUT",
				Hint = "Climb to the top of the volcano!" },
			{ Kind = "Cave", Id = "MagmaDepths", Title = "EXPLORE THE MAGMA DEPTHS",
				Hint = "The deepest cave of all!" },
			{ Kind = "Fish", Count = 3, Zone = "Lava", Title = "CATCH 3 LAVA FISH",
				Hint = "Fish at the Lava Dock. You need an Obsidian Rod!" },
			{ Kind = "Boss", Count = 1, Optional = true, Title = "HELP BEAT A NIGHT BOSS",
				Hint = "Beat a Magma boss at night. Something will crack open..." },
			{ Kind = "Level", Level = 25, Title = "REACH LEVEL 25",
				Hint = "Keep going! The best gear is close." },
		},
	},
	{
		Id = "Legend", Name = "LEGEND OF THE VALLEY", Biome = "Fracture",
		Reward = { XP = 1500, Credits = 1600 }, Bonus = { XP = 3000, Credits = 8000 },
		Steps = {
			{ Kind = "Biome", Biome = "Fracture", Optional = true, Title = "FIND THE FRACTURE",
				Hint = "Beat a Magma boss to open the crack in time." },
			{ Kind = "Kill", Count = 50, Title = "HUNT 50 DINOS",
				Hint = "Anywhere you like. Night hunts give x1.75 XP!" },
			{ Kind = "Mine", Count = 30, Title = "MINE 30 ORE VEINS",
				Hint = "Any cave works!" },
			{ Kind = "Fish", Count = 20, Title = "CATCH 20 FISH",
				Hint = "Water or lava. Rare fish sell for a fortune." },
			{ Kind = "Level", Level = 30, Title = "REACH LEVEL 30",
				Hint = "Ten more levels to the top." },
		},
	},
	{
		Id = "Summit", Name = "THE LAST STRETCH", Biome = "Outpost",
		Reward = { XP = 2000, Credits = 2000 }, Bonus = { XP = 0, Credits = 15000 },
		Steps = {
			{ Kind = "Kill", Count = 100, Title = "HUNT 100 DINOS",
				Hint = "A true Legend has hunted them all." },
			{ Kind = "Guardian", Count = 3, Optional = true, Title = "BEAT 3 CAVE ELDERS",
				Hint = "Cave bosses come back after 10 minutes." },
			{ Kind = "Boss", Count = 3, Optional = true, Title = "HELP BEAT 3 NIGHT BOSSES",
				Hint = "Follow the red marker at night. Team up!" },
			{ Kind = "Level", Level = 35, Title = "REACH LEVEL 35",
				Hint = "Almost there!" },
			{ Kind = "Level", Level = 40, Title = "REACH LEVEL 40",
				Hint = "Max level! Then you can REBIRTH!" },
		},
	},
}

-- The level each chapter finishes at (its last "Level" step): JourneyService jumps players who are
-- already past a chapter (they leveled before the Journey existed) straight to the right one.
for _, c in Journey.Chapters do
	c.EndLevel = 1
	for _, s in c.Steps do
		if s.Kind == "Level" then
			c.EndLevel = math.max(c.EndLevel, s.Level)
		end
	end
end

function Journey.Step(chapter: number, step: number): any
	local c = Journey.Chapters[chapter]
	return c and c.Steps[step]
end

-- How many of this goal are needed (1 for one-off goals).
function Journey.Need(def: any): number
	return if def and def.Count then def.Count else 1
end

return Journey
