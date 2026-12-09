# Creature file for the skill's studlib.py: builds the species named by the PH_DINO environment variable
# from species.py with dino_kit. Run every species with build_roster.ps1.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dino_kit, species

dino_kit.setup(globals(), species.SPECS[os.environ['PH_DINO']])
