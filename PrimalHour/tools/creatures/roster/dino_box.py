# Creature file for the skill's studlib.py: builds the species named by the PH_DINO environment variable
# from species.py with dino_kit (dinosaurs) or creature_kit (v135 biome creatures, creature=True).
# Run every species with build_roster.ps1.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dino_kit, creature_kit, run_kit, people_kit, species

spec = species.SPECS[os.environ['PH_DINO']]
(people_kit if spec.get('people') else run_kit if spec.get('run') else creature_kit if spec.get('creature') else dino_kit).setup(globals(), spec)
