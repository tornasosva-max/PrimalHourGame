-- 40 Field Logs: audio diaries and torn notes from missing Chronos scientists.
-- Read in order, they tell how the time gate broke and why the valley's dinos mutate.
-- Logs with Blueprint unlock that weapon in the Armory. Recorders are placed in their
-- biome by ServerStorage.Build.WorldBuilder.

local Logs = {
	-- Outpost ---------------------------------------------------------------------------
	{ Id = "FL_001", Biome = "Outpost", Author = "Dr. Imani Okoro", Title = "Day One, Late Cretaceous",
		Text = "Gate transit successful. Sixty-six million years in eleven seconds. The air tastes like iron and wet ferns. Director Crane says we're here for six weeks." },
	{ Id = "FL_002", Biome = "Outpost", Author = "Tech Marisol Rhee", Title = "Gate Maintenance Note",
		Text = "Return coil is running hot. Crane told me to stop logging the heat readings. I'm logging them anyway. 412 kelvin and climbing." },
	{ Id = "FL_003", Biome = "Outpost", Author = "Director Abel Crane", Title = "Memo: Priorities",
		Text = "Research is secondary. The board wants residue samples. Whatever leaks out of that gate is worth more than every fossil on Earth." },
	{ Id = "FL_004", Biome = "Outpost", Author = "Dr. Imani Okoro", Title = "The Night the Gate Screamed",
		Text = "At 02:14 the gate fired on its own. No input. Every light in camp died. When they came back on, the return coil was slag and the sky was the wrong color." },
	{ Id = "FL_005", Biome = "Outpost", Author = "Tech Marisol Rhee", Title = "Fence Wiring",
		Text = "Rigged the perimeter to go live at dusk. Raptors tested it twice last night. They learn fast. Too fast." },

	-- Fernwood --------------------------------------------------------------------------
	{ Id = "FL_006", Biome = "Fernwood", Author = "Dr. Pell Varga", Title = "First Contact",
		Text = "A Parasaurolophus herd walked right past the rover. They hummed to each other like tuning forks. I cried a little. Don't tell Rhee." },
	{ Id = "FL_007", Biome = "Fernwood", Author = "Dr. Pell Varga", Title = "Clocktower?",
		Text = "There's a clocktower in the jungle. Victorian. Rusted. It should not exist for sixty-five million years. Its hands run backward." },
	{ Id = "FL_RaptorClaws", Biome = "Fernwood", Author = "Dr. Pell Varga", Title = "Angry Bees, Useful Bees", Blueprint = "BeehiveLauncher",
		Text = "The jungle bees here are the size of grapes and they HATE dinos. Stuffed a hive in a bamboo launcher. Lob it, and the bees do the rest. Schematic attached." },
	{ Id = "FL_009", Biome = "Fernwood", Author = "Ranger Tomas Iwu", Title = "Patrol Report 6",
		Text = "Compies stripped a supply crate in under a minute. Recommend drones drop crates closer to camp. Crane refused. 'They'll learn to fetch.'" },
	{ Id = "FL_010", Biome = "Fernwood", Author = "Dr. Saoirse Lin", Title = "Amber Glow",
		Text = "The amber here glows faintly orange in the dark. Normal resin doesn't do that. It's absorbing something from the gate leak. It's a sponge." },
	{ Id = "FL_011", Biome = "Fernwood", Author = "Ranger Tomas Iwu", Title = "Night Shift",
		Text = "Something big walked the tree line at 03:00. I felt it in my teeth before I heard it. The ground counted its steps for me." },

	-- Shipwreck Bay (key Riverbend) -------------------------------------------------------
	{ Id = "FL_012", Biome = "Riverbend", Author = "Ranger Tomas Iwu", Title = "The Galleon",
		Text = "A whole pirate ship came through the rift and landed on the beach. Three masts, forty cannons, zero pirates. Something with fins lives in the hold now." },
	{ Id = "FL_Bola", Biome = "Riverbend", Author = "Tech Marisol Rhee", Title = "Skipping Stones", Blueprint = "SkippingCannon",
		Text = "Took a cannon off the galleon and sawed it down to carry. The balls skip along the sand like stones on water and blow up every time they land. Plans in the margin." },
	{ Id = "FL_014", Biome = "Riverbend", Author = "Dr. Saoirse Lin", Title = "Message in a Bottle",
		Text = "Found a bottle on the sand. The note inside is a treasure map of THIS bay, drawn 300 years ago. The X is next to our camp." },
	{ Id = "FL_015", Biome = "Riverbend", Author = "Dr. Imani Okoro", Title = "The Lighthouse",
		Text = "The old lighthouse still turns on every night. Nobody lights it. The giant parrots sit on the rail and watch the sea like they're waiting for a ship." },
	{ Id = "FL_016", Biome = "Riverbend", Author = "Ranger Ama Osei", Title = "Skull Rock",
		Text = "There's a rock shaped like a skull with gold in its mouth. The penguins won't go near it. The ape with the hat sleeps inside. Don't wake the ape with the hat." },

	-- Candy Land (key TarPits) -----------------------------------------------------------
	{ Id = "FL_017", Biome = "TarPits", Author = "Dr. Pell Varga", Title = "Sugar Titan",
		Text = "There's a skeleton out here made of rock candy. Ribs like stained glass. It hums when the wind blows through. Something lives inside it." },
	{ Id = "FL_018", Biome = "TarPits", Author = "Tech Marisol Rhee", Title = "Fizz Warning",
		Text = "The soda vents here fizz up every few minutes. One spark and the whole fountain goes off like a shaken bottle. Lost my eyebrows. Keep the flares holstered." },
	{ Id = "FL_019", Biome = "TarPits", Author = "Dr. Saoirse Lin", Title = "Chocolate Doesn't Lie",
		Text = "Dug a Dilophosaurus out of the chocolate. It was made of gummy candy. It bit me anyway. The rift isn't just leaking time, it's leaking somewhere else." },
	{ Id = "FL_020", Biome = "TarPits", Author = "Ranger Ama Osei", Title = "Cookie Dig Abandoned",
		Text = "Crane pulled us off the cookie dig the moment we found residue crystals inside the chocolate chips. He boxed them himself. Nobody has seen the boxes since." },
	{ Id = "FL_021", Biome = "TarPits", Author = "Dr. Imani Okoro", Title = "Mutation Index",
		Text = "Mutation rate correlates with distance from the gate and with nightfall. Here it doesn't make dinos bigger. It makes them sweeter. And meaner." },

	-- Toy Box (key Redstone) ---------------------------------------------------------------
	{ Id = "FL_Sonic", Biome = "Redstone", Author = "Dr. Saoirse Lin", Title = "Wind-Up Volunteers", Blueprint = "WindUpWalker",
		Text = "The wind-up soldiers here walk straight at whatever moves. So I packed one with fireworks and wound it up. It found the nearest raptor all by itself. Diagram attached." },
	{ Id = "FL_023", Biome = "Redstone", Author = "Ranger Tomas Iwu", Title = "The Toy Castle",
		Text = "There's a castle of building blocks taller than our gate. Pteranodons nest on the turrets. Took one egg for study. It was plastic. They followed me anyway." },
	{ Id = "FL_024", Biome = "Redstone", Author = "Ranger Ama Osei", Title = "Train Tracks",
		Text = "A toy railway runs between the block towers. No train. Something chewed through the middle of the track overnight. Something that can climb." },
	{ Id = "FL_025", Biome = "Redstone", Author = "Dr. Pell Varga", Title = "Clicking",
		Text = "Every dino here ticks like a clock. Wind-up keys turning on their backs. When one runs down it just stops. Then it winds itself back up." },
	{ Id = "FL_026", Biome = "Redstone", Author = "Tech Marisol Rhee", Title = "Rocket Beacon",
		Text = "The toy rocket is still broadcasting Team Kestrel's ID. Team Kestrel never made it to the Toy Box. Or they haven't yet." },

	-- Ice Age (key Mirelight) ---------------------------------------------------------------
	{ Id = "FL_Chrono", Biome = "Mirelight", Author = "Director Abel Crane", Title = "Bottled Northern Lights", Blueprint = "AuroraBeam",
		Text = "The aurora over the ice is charged with rift energy. Caught some in a crystal and pointed it at a woolly rhino. The light jumped from beast to beast. Crane wants a hundred." },
	{ Id = "FL_028", Biome = "Mirelight", Author = "Dr. Imani Okoro", Title = "The First Outpost",
		Text = "Crane lied. We are not the first team. There's a frozen Chronos outpost under the ice with our logo on it. Older. Rusted. Same serial numbers." },
	{ Id = "FL_029", Biome = "Mirelight", Author = "Ranger Ama Osei", Title = "Voices",
		Text = "Heard Tomas calling for help out on the ice. Tomas was standing next to me. We ran. The voice laughed in his voice." },
	{ Id = "FL_030", Biome = "Mirelight", Author = "Dr. Saoirse Lin", Title = "Glowing Ice",
		Text = "The ice crystals glow brighter near residue. Map their light and you've mapped the leak. The dinos here grew wool overnight." },
	{ Id = "FL_031", Biome = "Mirelight", Author = "Ranger Tomas Iwu", Title = "Glowjaw",
		Text = "There's a woolly Spinosaurus with a glowing lure under its jaw. It fishes through holes in the ice. So did Ranger Ekko. Don't follow the light." },

	-- Magma Fields ----------------------------------------------------------------------
	{ Id = "FL_AmberCannon", Biome = "Cinder", Author = "Dr. Imani Okoro", Title = "Calling Down the Sky", Blueprint = "MeteorMortar",
		Text = "The rift above the volcano drops burning rocks wherever its energy lands. Built a mortar that fires a marker of that energy. Point it, and the sky does the rest. Plans attached." },
	{ Id = "FL_033", Biome = "Cinder", Author = "Tech Marisol Rhee", Title = "Shelter 7",
		Text = "Ash shelters 1 through 6 went silent one per night. I'm in 7. Something big is circling. The ash shows its footprints, bigger every lap." },
	{ Id = "FL_034", Biome = "Cinder", Author = "Dr. Saoirse Lin", Title = "Caldera Readings",
		Text = "Residue concentration in the caldera is ten thousand times background. Something is nesting in it. It's drinking the leak." },
	{ Id = "FL_035", Biome = "Cinder", Author = "Director Abel Crane", Title = "Override",
		Text = "I fired the gate at 02:14. A full-power pulse into the past would flood the valley with residue. Collect it, go home rich. The coil was not supposed to melt." },
	{ Id = "FL_036", Biome = "Cinder", Author = "Ranger Ama Osei", Title = "Cinderwing",
		Text = "A Quetzalcoatlus as big as a jet, wings glowing like coals. It doesn't hunt us. It hunts the amber we carry." },

	-- The Fracture ----------------------------------------------------------------------
	{ Id = "FL_037", Biome = "Fracture", Author = "Dr. Imani Okoro", Title = "The Fracture",
		Text = "The pulse tore a hole here. Things fall through from every era: a satellite, a clocktower, animals that never were. The gate didn't break. It's still open." },
	{ Id = "FL_038", Biome = "Fracture", Author = "Unknown", Title = "A Note in My Handwriting",
		Text = "If you're reading this, you are the next team. The serial numbers on the old outpost match ours because they ARE ours. We have done this before." },
	{ Id = "FL_039", Biome = "Fracture", Author = "Dr. Saoirse Lin", Title = "Closing the Rift",
		Text = "The gate can be closed, or used to go home. It needs a new return coil. Amber holds residue, so an amber coil could hold the charge. A lot of amber." },
	{ Id = "FL_040", Biome = "Fracture", Author = "Dr. Imani Okoro", Title = "Last Entry",
		Text = "Rangers, keep collecting. Every shard of amber you bring back is a piece of the way home. Don't let the night take you. Okoro out." },
}

return {
	Total = #Logs,
	RewardCredits = 75,
	Logs = Logs,
	ById = (function()
		local map = {}
		for i, log in Logs do
			log.Index = i
			map[log.Id] = log
		end
		return map
	end)(),
}
