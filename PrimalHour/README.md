# PRIMAL HOUR

Roblox dinosaur survival shooter, laid out for Rojo (`src/server`, `src/client`, `src/shared`).

## Syncing into Studio without Rojo

1. Start the local sync server: `py tools/sync_server.py` (serves http://127.0.0.1:34872/tree)
2. Run `tools/sync.luau` in Studio's Edit DataModel (command bar or through the MCP).
   It rebuilds `ReplicatedStorage.Shared`, `ServerScriptService.Server` and
   `StarterPlayer.StarterPlayerScripts.Client` from the files.

Studio must allow `127.0.0.1:34872` in Assistant Settings → MCP Permissions → HTTP domain allow list.
If you install real Rojo later, `default.project.json` works with `rojo serve` unchanged.

## Studio settings

- Saving in Studio: Game Settings → Security → Enable Studio Access to API Services
  (without it ProfileStore runs in mock mode and nothing is saved).
- Lighting looks best with `Lighting.Technology = Future` (set it in the Properties panel).

## Debug (Studio only)

`Config/Game.luau` → `DEBUG = true`. In a playtest press **F2** for the panel:
currency, skip time, set phase, Blood Moon, weather, rumbler (footstep shake), damage/heal.

## Controls

Mouse look · Shift sprint · RMB aim · Q swap shoulder · hold Alt for the cursor.
Gamepad: right stick look, L3 sprint, L2 aim, D-pad right swap. Touch: drag right side to look, on-screen Sprint/Aim/Swap.
