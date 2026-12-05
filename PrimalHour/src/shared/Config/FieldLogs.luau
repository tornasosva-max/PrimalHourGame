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
	{ Id = "FL_RaptorClaws", Biome = "Fernwood", Author = "Dr. Pell Varga", Title = "Claw Study, Specimen 4", Blueprint = "RaptorClaws",
		Text = "Recovered a raptor sickle claw and bonded it to a work glove. With a servo in the wrist it punches like a pneumatic hammer. Schematic attached." },
	{ Id = "FL_009", Biome = "Fernwood", Author = "Ranger Tomas Iwu", Title = "Patrol Report 6",
		Text = "Compies stripped a supply crate in under a minute. Recommend drones drop crates closer to camp. Crane refused. 'They'll learn to fetch.'" },
	{ Id = "FL_010", Biome = "Fernwood", Author = "Dr. Saoirse Lin", Title = "Amber Glow",
		Text = "The amber here glows faintly orange in the dark. Normal resin doesn't do that. It's absorbing something from the gate leak. It's a sponge." },
	{ Id = "FL_011", Biome = "Fernwood", Author = "Ranger Tomas Iwu", Title = "Night Shift",
		Text = "Something big walked the tree line at 03:00. I felt it in my teeth before I heard it. The ground counted its steps for me." },

	-- Riverbend -------------------------------------------------------------------------
	{ Id = "FL_012", Biome = "Riverbend", Author = "Ranger Tomas Iwu", Title = "The Rover",
		Text = "Lost Rover 2 at the ford. Deinosuchus came up under it like a log with teeth. I swam. I don't recommend swimming." },
	{ Id = "FL_Bola", Biome = "Riverbend", Author = "Tech Marisol Rhee", Title = "Leg Tethers (Prototype)", Blueprint = "BolaLauncher",
		Text = "Weighted cable launcher. Wraps a raptor's legs in half a second; slows the big ones to a crawl. Built it from fence spool and a spring gun." },
	{ Id = "FL_014", Biome = "Riverbend", Author = "Dr. Saoirse Lin", Title = "Water Samples",
		Text = "River water downstream of camp carries trace residue. The fish have extra fins. Two of them had eyes on the wrong side." },
	{ Id = "FL_015", Biome = "Riverbend", Author = "Dr. Imani Okoro", Title = "The Weir",
		Text = "There's a stone weir across the delta. Perfectly square blocks, no tool marks. Lin thinks it fell through the rift from somewhere else. Somewhen else." },
	{ Id = "FL_016", Biome = "Riverbend", Author = "Ranger Ama Osei", Title = "Sandbar",
		Text = "Counted thirty skeletons on one sandbar. Half of them are species Pell can't name. One had a radio collar. Ours." },

	-- Tar Pits --------------------------------------------------------------------------
	{ Id = "FL_017", Biome = "TarPits", Author = "Dr. Pell Varga", Title = "Hollow Titan",
		Text = "The titanosaur skeleton is still warm. The bones are hollow and hum when the wind passes. Something lives inside the ribs." },
	{ Id = "FL_018", Biome = "TarPits", Author = "Tech Marisol Rhee", Title = "Methane Warning",
		Text = "Vents here burp methane every few minutes. One spark and the whole chimney goes up. Lost my eyebrows. Keep the flares holstered." },
	{ Id = "FL_019", Biome = "TarPits", Author = "Dr. Saoirse Lin", Title = "Tar Doesn't Lie",
		Text = "Dug up a Dilophosaurus from the tar. The bones are older than the tar layer above them. Time is folding here, not just leaking." },
	{ Id = "FL_020", Biome = "TarPits", Author = "Ranger Ama Osei", Title = "Dig Site Abandoned",
		Text = "Crane pulled us off the dig the moment we found residue crystals. He boxed them himself. Nobody has seen the boxes since." },
	{ Id = "FL_021", Biome = "TarPits", Author = "Dr. Imani Okoro", Title = "Mutation Index",
		Text = "Mutation rate correlates with distance from the gate and with nightfall. Residue rises like mist after dark. The night dinos breathe it in." },

	-- Redstone --------------------------------------------------------------------------
	{ Id = "FL_Sonic", Biome = "Redstone", Author = "Dr. Saoirse Lin", Title = "They Hate the Tone", Blueprint = "SonicEmitter",
		Text = "At 19 kilohertz the Pteranodons scatter and the raptors drop like stunned birds. I wired a field emitter. Cone pattern, short range, loud." },
	{ Id = "FL_023", Biome = "Redstone", Author = "Ranger Tomas Iwu", Title = "Nesting Cliffs",
		Text = "Pteranodons nest on the high ledges. Took one egg for study. They followed me for four kilometers. They remember faces." },
	{ Id = "FL_024", Biome = "Redstone", Author = "Ranger Ama Osei", Title = "Bridges",
		Text = "Strung three rope bridges across the slot canyons. Something chewed through the middle one overnight. Something that can climb." },
	{ Id = "FL_025", Biome = "Redstone", Author = "Dr. Pell Varga", Title = "Echo",
		Text = "In the slot canyon my voice came back a second late. Then it came back again, saying something I hadn't said yet." },
	{ Id = "FL_026", Biome = "Redstone", Author = "Tech Marisol Rhee", Title = "Beacon Log",
		Text = "Survey beacon on Red Mesa is still broadcasting Team Kestrel's ID. Team Kestrel never made it to the mesa. Or they haven't yet." },

	-- Mirelight -------------------------------------------------------------------------
	{ Id = "FL_Chrono", Biome = "Mirelight", Author = "Director Abel Crane", Title = "Residual Field Harvest", Blueprint = "ChronoRifle",
		Text = "Concentrated residue slows local time when discharged. Weaponize it. A rifle that freezes a charging predator mid-stride sells itself." },
	{ Id = "FL_028", Biome = "Mirelight", Author = "Dr. Imani Okoro", Title = "The First Outpost",
		Text = "Crane lied. We are not the first team. There's a flooded Chronos outpost in the swamp with our logo on it. Older. Rusted. Same serial numbers." },
	{ Id = "FL_029", Biome = "Mirelight", Author = "Ranger Ama Osei", Title = "Voices",
		Text = "Heard Tomas calling for help in the swamp. Tomas was standing next to me. We ran. The voice laughed in his voice." },
	{ Id = "FL_030", Biome = "Mirelight", Author = "Dr. Saoirse Lin", Title = "Bioluminescence",
		Text = "Swamp fungi glow brighter near residue. Map their light and you've mapped the leak. It's spreading toward the volcano." },
	{ Id = "FL_031", Biome = "Mirelight", Author = "Ranger Tomas Iwu", Title = "Glowjaw",
		Text = "There's a Spinosaurus with a glowing lure under its jaw. The fireflies follow it. So did Ranger Ekko. Don't follow the light." },

	-- Mount Cinder ----------------------------------------------------------------------
	{ Id = "FL_AmberCannon", Biome = "Cinder", Author = "Dr. Imani Okoro", Title = "Resin Under Pressure", Blueprint = "AmberCannon",
		Text = "Superheated amber fired as a slug encases its target, then fractures under thermal stress. Crude. Devastating. Plans attached." },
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
