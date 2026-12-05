# PRIMAL HOUR (Roblox game) — instructions for Claude Code

This folder is the source code for **PRIMAL HOUR**, a Roblox dinosaur survival shooter.
The owner works on it from more than one computer, synced through GitHub.

## Read first, every new session
1. `PrimalHour/PROGRESS.md` — the full history of every update (newest at the bottom), how each
   system works and which files do what. Treat it as the project's memory.
2. `PrimalHour/README.md` — how the code gets into Roblox Studio.

## How changes reach the game
- Code lives in `PrimalHour/src` (server / client / shared / build / first), mapped by
  `PrimalHour/default.project.json`.
- Start the sync server: `py PrimalHour/tools/sync_server.py` (serves http://127.0.0.1:34872/tree).
- With Studio open (Edit mode, MCP connected), run `PrimalHour/tools/sync.luau` through the Roblox
  Studio MCP `execute_luau` tool to rebuild the scripts in the place. Stop any playtest first.
- World geometry is generated: `require(game.ServerStorage.Build.WorldBuilder).BuildAsync()` in Edit.
- The place itself is saved to Roblox (Team Create) — save with the Studio MCP `save_place` tool.

## Working rules
- After every finished update: append a short section to `PrimalHour/PROGRESS.md`, save the place,
  then commit and push (if git is available) so the other computer gets it.
- Before starting work on a computer, pull the latest changes first.
- Write files as UTF-8 without BOM.
