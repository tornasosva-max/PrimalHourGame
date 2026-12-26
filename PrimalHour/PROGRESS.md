# PRIMAL HOUR — build progress

Each phase: what was built, how it was tested, how you can test it. Debug panel = **F2** in a Studio playtest.

## Phase 1 — setup, saving, camera, day/night ✅
See README.md. Tested: camera, phases, Blood Moon, weather, low-health FX, debug commands.

## Phase 2 — world, landmarks, logs, drops, nodes, map ✅
**Built**
- 2400×2400 terrain valley generated from `Shared/Modules/WorldShape` (edit-time builders in `src/build`, mounted at ServerStorage.Build). Biomes: Outpost, Fernwood, Riverbend (river + water), Tar Pits (tar = slows you), Redstone mesas/slot canyons, Mirelight swamp (glowing fungi at night), Mount Cinder (volcano, lava rivers burn), secret Fracture (reached by a pass from the swamp's NE corner).
- Chronos Outpost: fenced yard, broken sparking time gate, Armory, Labs/Gene Lab, Garage, Mess Hall, comms tower, spawn, shop terminals (open apps in Phase 6). Electric fence turns on at dusk.
- 24 landmarks with fly-by camera + stamped "LANDMARK LOGGED" card + Credits.
- 40 Field Logs (full lore written, `Config/FieldLogs.luau`) with typewriter reader; 5 unlock blueprints.
- Supply drops every 3–5 min (parachute, smoke, toast, map pin; VIP keeps the pin).
- 55 Amber deposits (need Pickaxe), 36 fossil digs (timing minigame), 12 nests (steal eggs), methane vents (erupt), lava.
- Tablet (Tab / M for Map): topographic map coloured by biome, animated "NO SIGNAL" fog that clears as you explore, landmark/drop/teammate/you icons, legend + progress.
- Studio streaming enabled.

**Tested in Studio**: landmark discovery (+CR, fly-by, card), map + fog reveal, Field Log reader + blueprint unlock, amber mining (blocked without pickaxe, then +Amber), supply drop land/open/reward/pin removal, night fungi glow + live fence, fossil minigame start.

**You test**: Play → walk to the time gate (fly-by). Press M for the map. F2 → "TP: …" buttons to jump around biomes; "Give Pickaxe" then hold E on orange crystals; "Spawn supply drop".

## Phase 3 — HUD, downed/revive, death screen ✅
**Built**: wrist-tablet HUD (heart-rate health ring that beats faster when hurt, stamina arc, armor pips, class + level ring, weapon card with ammo/tier stars/ultimate ring, fading hex quick bar, compass with landmarks/drops/teammates/outpost, rolling currency counters with +ticker, squad cards, kill feed, threat border pulse). Sprint now uses stamina. Downed instead of dying: crawl, 30 s bleed-out, teammates hold E to revive, hold X to give up. "SIGNAL LOST" glitch death screen with respawn countdown at the outpost.
**Tested**: HUD layout, currency ticker, feed, threat pulse, damage → downed → give up → death screen → respawn.
**You test**: F2 → "Take 25 damage", "Get downed" (then hold X), "Threat pulse", "Feed test".

## Phase 4 — weapons, gadgets, consumables ✅
**Built**: custom 5-slot quick bar (1–5 / wheel / L1-R1), server-authoritative combat (fire-rate, ammo, origin and ownership checks; server raycasts). All 15 weapons with their mechanics: melee swings (Machete cuts vines, Club staggers, Spear jab + hold-G charged throw/pin + G recall, Claws lunge + bleed), hitscan (Pistol, Flare burn + light + Tier V ping, Tranq sedation, Scatter pellets + knockback, Repeater automatic + magma patches, Chrono slow bubble, Express weak-point ×3), projectiles (Harpoon tether + hold-G reel / double-tap release, Bola root/slow, Amber Cannon encase → shatter), cone (Sonic stun/scare, ×2.5 vs flyers). Weak-point zones (Head ×2, Belly ×1.5, Crest ×1.75, Tail ×0.8) with orange hit markers + damage numbers. Amber/Credit tier upgrades I→V with per-tier bonuses and Tier V perks. Gadgets: Motion Scanner, Dino Call, Grapple Hook, Night-Vision, Scent Mask (+ passive Pickaxe/Brush). All 11 consumables (heals, adrenaline, baits, smoke, flashbang, tar, snare, fence post, auto-turret). Held item models built from parts, raised-arm pose (works on both classic and new avatar joints), tracers/muzzle flash/recoil.
**Tested**: every weapon and most items against a training target (damage, zones, all status effects, shatter kill + respawn, turret, scanner).
**You test**: F2 → "Give ALL items", "Spawn training target", "Loadout: …" buttons, "Upgrade held weapon". Then 1–5, click to fire, R reload, G alt.

## Phase 5 — dinos, AI, spawns, bosses, Blood Moon, Journal ✅
**Built**: 19 species built from parts with a procedural rig (`Shared/Modules/DinoBuilder`): bipeds, quadrupeds, sauropod, flyers, croc; crests, frills, horns, sails, plates, clubs, feathers, glowing mutant cracks/eyes/lures. Server AI (`DinoService`): graze/wander → alerted → stalk → attack → flee/regroup, territorial charges + return home, docile herds stampede, packs flank, flyers circle and dive, aquatic dinos stay in water; sight/hearing (louder at night, rain, gunshots, sprinting), scent mask, smoke, bait/lures, calming ferns; status effects from weapons. Abilities: Dilophosaurus blinding spit, Ashborn/Cinderwing fire breath, T-Rex 3 phases + roar stun + tail sweep, Hollow Titan earthquake stomp, Mire Wraith voice mimic, Shadowback night stealth, Glowjaw lure light. Spawning by biome × time of day (day/night tables), group sizes, despawn when far, night species retreat at dawn, Apex at nightfall (guaranteed on Blood Moon) with server-wide announcement + map pin, stolen eggs spawn an enraged parent, supply drops attract carnivores. Rewards: kill payouts (weak-point +25%, night ×1.75), Apex split by damage share, XP + level-ups, Amber/Fossil drops, captures (hold E by a sleeping dino) pay ×1.5. Dino Journal app with sketch art (silhouette until discovered), research milestones → Fossil Shards; [P] takes photos. Nametags with danger badge/level/health/sedation; footstep shake for big dinos.
**Tested**: natural + debug spawns, raptor pack stalk→flank→attack, kill payout + XP + drops, tranq → sleep → capture, Tyrannus Rex attack/tail sweep, Journal UI.
**Tuned**: raptor damage lowered after they downed a fresh player in 2 s.
**Note**: screenshots don't render BillboardGuis, so nametags weren't visually checked; they exist and are enabled.
**You test**: F2 → "Spawn: …", "Sedate nearest dino", then hold E next to it. M / T opens the tablet (Map, Journal).

## Phase 6 — tablet shops, vehicles, blueprints ✅
**Built**: `ShopService` (server-validated buys/upgrades, blueprint locks, outpost-only purchases, returns missing amounts for the Phase 10 smart top-up). Tablet apps: **Armory** (15 weapons, rarity cards with rotating 3D previews, Amber tier upgrades, detail panel with stats and Tier V perk, blueprint hints), **Gear** (gadgets, consumables, quick-bar loadout editor), **Garage** (buy/deploy/recall, 8 paints + 4 stripe styles). Outpost terminals open their app. Vehicles built from parts with arcade raycast suspension driven on the driver's client: Mud Runner, Ranger Jeep (4 seats + rear gunner seat with a mounted gun), Swamp Airboat (water only), Hauler Truck (armored, rams dinos, +25% captures nearby), Glider Wingsuit (Space mid-fall). Big dinos damage and flip vehicles; the Repair prompt fixes them; F flip, H horn (scares small dinos); vehicle camera.
**Tested**: every shop action incl. blueprint lock, jeep buy → deploy → drive out of the gate, Armory UI.
**Fixed**: vehicle spawn faced a wall; a fence post blocked the gate.

## Phase 7 — classes, skill trees, Ultimates ✅
**Built**: 9 classes (Ranger free; 5 Specialists for Credits; 3 Elites for Credits + Fossil Shards), each with 3 branches × (3 perks of 3 ranks + 1 Ultimate). Node gates 0/3/6/9 points, so an Ultimate costs 10 points in one branch. 1 point per class level, only the active class earns XP, one Ultimate equipped on F, respec for Credits. 27 Ultimates implemented (Eagle Eye, Second Wind, Trailblazer, Field Hospital, Lazarus, Stampede, Sleep Mist, Pack Leader, Lockdown, Turret Drop, Arc Barrier, Predator's Eye, Vanish, Snare Field, Eruption, Inferno, Ash Cloud, Trophy Shot, Mark the Beast, Fortitude, Rewind, Time Stop, Overclock, Alpha Roar, Pack Call, Feral Link, Adrenal Surge). Perks plug into damage, payouts, XP, Amber, health/regen, damage reduction, stealth, bleed-out, sprint/stamina, gadget cooldowns, scanner radius, heals, turrets, sedation and pets. Ultimate charge fills over time and per kill (HUD ring). Pets: Beastmaster companion (raptor → Triceratops calf at level 20, damage scales with level), Wrangler "Tame" turns captured small dinos into 3-minute pets, summoned packs. Skills app with class roster + tree.
**Tested**: spending points incl. gate and no-points errors, auto-equip Ultimate, buying/switching to Beastmaster, companion follows, Alpha Roar growth, Skills UI.
**You test**: F2 → "Class +10 levels / points", "Fill ultimate"; open Skills (M → SKILLS), spend points, press F.

## Phase 8 — Dino Mode (Gene Lab) ✅
**Built**: Gene Lab app (outpost terminal): sequence a genome with Fossil Shards once the species is researched in the Journal (Apex needs all research milestones), then inject Primal Serum. You keep your Humanoid (smooth movement/camera) with the avatar hidden and the species model welded on; Rangers shoot you like any dino, weak points included; AI dinos ignore you. Bite (LMB) + 3 abilities per species (1/2/3, mobile buttons): pounce, pack call, sprint, roar stun, tail sweep, bite-and-shake, spit, fire breath, stomp, shell, stealth, herd hum, glow lure, flight, dive bomb, snatch-carry, charge. Hunger meter (drains, bites refill it, starving hurts, well-fed bites harder). Credits for damaging/downing Rangers; Rangers earn 2× payout for hunting you. Caps (1 + 1 per 4 players, +1 at night), 3-minute cooldown after dying, the outpost fence throws dinos out. Revert anytime in the Gene Lab.
**Tested**: unlock → inject → transformed (HUD, speed, hp), abilities via keys + remote, pack call spawns hunting raptors, revert back to Ranger.
**Fixed**: small-dino camera was inside the tail.
**You test**: F2 → "Genome: …", then at the outpost M → GENE LAB → INJECT SERUM.

## Phase 9 — quests, leaderboards, squad bonus, login streak ✅
**Built**: `QuestService`: 3 daily contracts per day, rolled from a pool of 14 so everyone gets the same ones (kill / night kill / capture / photo / supply drop / landmark / field log / amber / fossil / earn credits / survive a night), plus a 5-step weekly expedition chain (25 FS + 5000 CR). There's a 7-day login streak (day 7 gives the Amber Stalker outfit), "Nights survived" for players who stay the whole night without dying, and a squad bonus of +10% Credits per friend in the server (max +30%, cached `IsFriendsWith`). `LeaderboardService` keeps 4 global OrderedDataStore top-10s (Biggest Kill, Captures, Nights Survived, Credits Earned), refreshed every 2 min. It falls back to the players in the current server when DataStores aren't reachable. Boards show on the mess hall wall and in the new **Quests** tablet app (contracts with claim buttons, expedition steps, streak, squad bonus).
**Tested**: completing contracts, claiming, the double-claim block, the weekly claim staying locked, the mess hall wall render, and the Quests UI.
**You test**: F2 → "Complete contracts + weekly step", then M → QUESTS → CLAIM.

## Phase 10 — monetization ✅
**Built**: `MonetizationService`.
- **Game passes**: ownership is checked on join and on purchase.
  - Chronos VIP: +25% Credits, and supply drops stay on your map.
  - Double Hunt: 2× kill Credits.
  - Amber Magnet: +50% Amber.
  - Blueprint Archive: skips blueprint locks.
  - Extra Loadouts and Pet Companion Plus: these only set player attributes. Their loadout and pet systems aren't built yet.
- **Developer products**: Credit / Amber / Fossil packs, Revive Here, Server Boost (×1.5 Credits for everyone for 30 min, with a timer pill) and Summon Blood Moon (1 h server cooldown; refunds 15 FS if it's on cooldown).
- **ProcessReceipt is idempotent**:
  - Purchase ids are stored in the profile (last 100).
  - It returns PurchaseGranted only once the saved data contains the id.
  - A repeat receipt never grants twice.
  - Purchases ignore every multiplier, so you get exactly what's listed.
- **Smart top-up**: any "not enough Credits" buy offers the smallest pack that covers the gap, then retries the buy when the Credits arrive.
- **Store app**: reachable from the tablet, the Supply Store terminal, or the Codes terminal. It has passes, packs, server items, redeem codes (PRIMALHOUR, FIRSTNIGHT, AMBERRUSH, FOSSILFIND) and the Like + Join group reward (`IsInGroup`).
- **Revive Here** button on the downed screen.
- **AnalyticsService**:
  - Economy events on every currency change (IAP / TimedReward / Shop / Gameplay).
  - An onboarding funnel: joined → left the outpost → first kill/capture → first shop buy → first Robux purchase → survived a night.
  - Robux purchase custom events.

**Tested**:
- The same receipt id granted only once, and both calls returned PurchaseGranted after the save.
- Codes: valid, already used, and invalid.
- The group reward while not set up.
- Prompt blocked while Id = 0.
- Revive only allowed while downed.
- Boost, VIP, Blood Moon and its cooldown refund, Revive Here.
- The Store UI and the top-up popup.

**YOU NEED TO DO** (before publishing):
1. Create the passes and products on the Creator Dashboard (Monetization → Passes / Developer Products). Prices are in `src/shared/Config/Products.luau`.
2. Paste each Id into that file. Items with Id = 0 say "not on sale yet".
3. Set `GroupId` for the Like + Join reward.
4. Edit or add codes in the same file.

**You test**: F2 → "Buy: …" / "Pass: …" (runs the real receipt path with a fake purchase id). M → STORE.

## Phase 11 — polish ✅
**Built**:
- **Audio**: music for each phase (calm dawn and day, a building dusk cue, a tense night track, an orchestral Blood Moon track), crossfaded between phases. Also day birdsong, night insects, rain, a dusk siren, a nightfall horn, and a low-health heartbeat. All ids are free Creator Store audio (mostly APM / Pro Sound Effects / DistroKid) and every one was checked to load. Swap any of them in `Config/Audio.luau`.
- **Mobile**:
  - Hotbar slots are tappable.
  - New on-screen Photo button, plus Horn and Flip buttons while in a vehicle.
  - The downed screen frees the cursor so Revive Here can be tapped.
  - Already in place: Fire, Aim, Reload, Alt, Sprint, Ultimate, Tablet, Dino abilities, and UI scaling.
- **Performance**: a client light LOD, since the world has 240 glow-fungus and lava lights. Only nearby lights are on: 160 studs on desktop, 70 on phones or low graphics. StreamingEnabled is on, and no lights cast shadows. Measured server heartbeat was about 0.5 ms with 21 dinos.
- **Anti-exploit**:
  - Every RemoteEvent and RemoteFunction is rate-limited, and NaN/inf numbers, vectors and over-long strings are rejected (`Net.ArgsAreSane`).
  - A server movement check pulls players back after repeated impossible speeds. Vehicles, Dino Mode, server teleports and Rewind are excused, and it never kicks.
  - Everything that pays out or costs money was already server-validated.

**Tested**:
- Music and ambience play.
- A simulated speed hack was pulled back, and a debug teleport was not flagged.
- RemoteFunction spam got "Slow down."
- The light LOD near the fungus cluster.
- Hotbar tap buttons exist and the Photo action is bound.

**Sound effects (added after Phase 11, with your IDs)**: `SfxController` plays 3D sounds.
- **Gunshot**: every hitscan gun, the turret and the jeep gun. Each weapon has its own pitch and volume in `Config/Audio.luau → Sfx.Weapons`.
- **Roar**: when a dino roars, plus a quieter growl when a predator turns hostile. It's pitched by body size, so compies squeal and Apex predators rumble. Dino Mode roars use it too.
- **Gravel footstep**: for players (replaces the default Roblox step), and big dinos get it as heavy, low footfalls.
- **Second batch (your IDs)**:
  - Every weapon now has its own sound. Melee and Sonic Emitter swings are sent to other players too. Projectiles play for everyone, and the shooter hears them instantly.
  - Obsidian Spear and Raptor Claws restart their sound on each use, cut at 1.2 s. Long sounds are cut with a short fade (Amber Cannon 3 s, Express 2.5 s, Sonic 2 s, and so on). Volcanic Repeater plays one short shot per round fired.
  - Small / mid / big roars by dino size.
  - Wet steps on mud and in shallow water.
  - Reload sound when a reload starts, a hit marker (higher pitch on weak points, deeper on kills), and a click on every UI button.
- Everything is tunable in `Config/Audio.luau → Sfx` (Id, Pitch, Volume, MaxSeconds, Restart).
- Also fixed: the Map app threw an error once the whole map was revealed.

**Not done / your call**:
- `Lighting.Technology` can't be set any more; Roblox hid that setting, and the game didn't need it.

## Map overhaul — fortress, camps, cargo, biome lighting ✅
**Main base (`build/OutpostBuilder`)**:
- 24-stud concrete walls with a walkway on top and stairs up (two by the gate, one at the back), plus 4 corner towers with floodlights.
- A big sliding gate on the north wall. Panels inside, outside and on the gatehouse open/close it, and red beacons flash while it's open. It shuts itself after 2 min if nobody is near it (`Config/World.luau → Base.Gate.AutoCloseSeconds`).
- Two-story Command HQ:
  - Ground floor: Store, Codes, Contracts and the leaderboard wall.
  - Balcony + 2nd floor: Map, Dino Journal, Skills and Gene Lab.
- Armory (Armory + Gear), Garage, Salvage Trader stall, and the Time Gate.
- Every tablet app now has a terminal in the base.

**Turrets (`BaseService`)**:
- 9 turrets (towers, gate, side walls, HQ roof). They only shoot dinos *inside* the walls.
- Damage drops steeply with size. Tested: compy and raptor died instantly, Utahraptor in a few seconds, T-rex lost 5 of 21,250 HP. Tune with `Base.Turrets`.

**Gate and dinos**:
- Gate shut: dinos ignore players in the base and can't get in.
- Gate open: dinos within ~160 studs of the gate that spot you come through the opening. They walk around the walls to reach it.
- Dinos caught inside when it shuts are trapped.
- Tested: an allosaurus came through the open gate and attacked. With the gate shut it ignored me.

**Biome camps (`build/CampBuilder`)**: a small palisade camp per biome with a Trader, Armory and Gear terminal, a campfire, lanterns and a tall beacon. Dinos never enter and can't hurt you inside. Each camp shows on the map. Dino Mode players get pushed out.

**Cargo (`CargoService`)**:
- Amber, fossils and dino loot go into a carried bag (shown under your currencies) instead of your wallet.
- Sell at any trader: **Cash in** (fossils → Credits, keep the Amber) or **Sell everything for Credits**.
- Die and the bag drops as a glowing satchel on the map for 2.5 min, and anyone can grab it.

**Richer = deadlier**: each biome has `Richness` (share of Amber/Fossil nodes) and `DinoPower` (dino health + damage) in `Config/Biomes.luau`:
- Tar Pits: most fossils, ×1.4
- Mount Cinder: most Amber, ×1.75
- Fernwood: ×1

There are now 75 Amber and 55 fossil nodes.

**Per-biome lighting**: each biome has its own look (tint, fog color, haze, saturation) plus ambient particles, blended over ~1 s on *your* client only:
- Fernwood: green, pollen
- Riverbend: cool blue
- Tar Pits: brown murk, dust
- Redstone: orange desert haze, dust
- Mirelight: teal fog, glowing spores
- Cinder: red smoke, embers
- Fracture: purple

Tune it in `Config/Biomes.luau → Look`.

**You test**: F2 → "Open / close main gate", "Intruders in base (turret test)", "Give cargo", "Camp: …" (then press E on the TRADER terminal).

**Detail pass (`build/OutpostDetail`)**:
- **Walls:** outer buttresses and a dark plinth, pipe runs with brackets on the inner face, junction boxes, warning signs, grime streaks, and flags on the towers.
- **Yard:** two-tone concrete slabs with joints, road edge lines, hazard striping at the gate and garage, parking bays with a parked jeep, manholes and oil stains.
- **Props:**
  - Fuel depot, shipping containers, and a smoking generator with a cable run to the HQ.
  - Barrels and tire stacks, sandbag gun nests by the gate, and tarped pallets.
  - Roof AC units, a satellite dish, a lit door canopy, a ladder, the garage shutter and a workbench.
- **Fixes:**
  - Terrain voxels had been covering the concrete yard the whole time. The builder now clears terrain inside the walls.
  - Removed the old randomly scattered crates.
- **Tested:** walked from spawn to the gate, trader, HQ, garage side and armory with nothing in the way.

## Fixes + night bosses ✅
- **Gear "Save loadout" did nothing.** The server read the wrong argument and silently saved nothing (while still saying "Loadout saved."). Fixed in `ShopService`. Tested: the saved slots now show on the quick bar.
- **Hit feedback (`HitFeedbackController`)**: whenever a dino or a Dino Mode player hurts you, you get:
  - a red flash on the screen edges, strongest on the side the hit came from, plus a red tint over the whole screen
  - screen shake and a low thud
  - a knockback push away from the attacker (not while driving, downed or in Dino Mode)
  
  Everything scales with damage and attacker size.
- **Biome music**: each biome has its own theme from dawn to dusk (`Config/Audio.luau → Music.Biomes`), crossfaded when you cross a border. Nights keep the tense night / Blood Moon tracks. The base plays the time-of-day tracks. Boss battle music plays when you're within 220 studs of the night boss.
- **Night bosses (`Config/NightBosses.luau`)**:
  - Every nightfall exactly one boss spawns somewhere random in the valley (any biome, away from the outpost and camps).
  - It's never the same boss two nights in a row.
  - The 8 bosses: The Red King, Hollow Colossus, Cinderwing Ash Tyrant, Shadowback Alpha, Glowjaw Leviathan, The Iron Matriarch, Ashborn Warlord, Mire Wraith Queen.
  - Each is a scaled-up species with its own name, health that grows with player count, damage, speed and bounty.
  - It can't be tranquilized.
- **When a boss rises**:
  - a big announcement, a kill-feed line, and a screen shake
  - a **red glow visible through walls for 30 s**
  - a map/compass pin that follows it, and a ☠ nametag
  - a boss health bar under the compass with its distance
- **When it dies**: the bounty is split by damage share (min 10% each), and everyone who helped gets Fossil Shards. Blood Moon bosses have ×1.5 health and pay ×1.5. Bosses leave at dawn if nobody kills them. They replaced the old random Apex spawns.
- **Tested**: loadout save, hits (flash, shake, knockback measured), music per biome, Iron Matriarch spawn (announcement, glow, bar, music).
- **You test**: F2 → "Night boss: random" / "Night boss: Iron Matriarch", then "Bring night boss to me" (step outside the base first).

**Rebuild the world** (after editing builders): run in the command bar  
`require(game.ServerStorage.Build.TerrainBuilder).BuildAsync(); require(game.ServerStorage.Build.WorldBuilder).BuildAsync()`

## Custom textures (v42)
- User-supplied textures, made tileable (scratchpad tex_make.py: wrap-blend seams, period-aligned for patterns) and resized to 1024px; normal maps generated from luminance. Source PNGs: `assets/textures/`.
- `Config/Materials.luau` lists material -> Color/Normal asset IDs, StudsPerTile, Tint. Covered: Concrete, DiamondPlate, CorrodedMetal, WoodPlanks, Wood, Fabric, Rubber, Sandstone + Sand (desert terrain).
- `Modules/MaterialSkins.luau`: `Apply()` creates MaterialVariants `PH_<Material>` in MaterialService + SetBaseMaterialOverride + lightens terrain tint; `TintParts(root)` lightens part colors toward white by Tint (original kept in `BaseColor` attribute, idempotent).
- Called from server and client Main at startup, and at the end of `WorldBuilder.BuildAsync`.
- Not textured yet (no image): Metal, Grass, LeafyGrass, Ground, Mud, Rock, Slate, Basalt, CrackedLava, Limestone, Salt, Asphalt, Brick.
## Admin panel (live, owner-only)
- `Config/Admins.luau`: extra admin UserIds + GroupMinRank. Owner (game.CreatorId, user-owned) is always admin; Studio = everyone admin.
- `Services/AdminService.luau`: `Admin` RemoteFunction (Net), rate-limited; IsAdmin checked server-side on every call; args flattened (strings cut to 200, NaN dropped); non-admin attempts logged. Sets player attribute `IsAdmin`.
  Commands: Info, Goto, Bring, Heal, Down, Respawn, Freeze, God (hidden ForceField "AdminGod", survives respawn), Invisible, GiveCurrency (+/-), GiveAllItems, Kick, Ban (Players:BanAsync, days 0 = permanent), Unban, SetPhase, Skip, BloodMoon, NightBoss(Id), BossToMe, KillBoss, SpawnDino, ClearDinos, Weather (all biomes), SupplyDrop, Gate, TeleportTo, Announce (TextService-filtered), Shutdown.
- `UI/AdminPanel.luau`: F4 or the ADMIN edge tab; tabs Players / World / Server; dangerous buttons need a 2nd click.
- Tested in Studio: all commands via remote, F4 open, player row select. Ban/Unban only fully work in live servers.
## Animation, movement, settings and balance pass (v44)
- **Stamina removed**: sprint is unlimited (State.Stamina stays 1). Walk 17 / sprint 27. Stamina perks now add sprint speed (descriptions updated).
- **Road slowdown bug**: tar slow (World.Hazards.TarSlow) only applies when a down-raycast hits Terrain Asphalt; base road parts made of Asphalt no longer slow you to 45%.
- **Settings app** (tablet, Order 20): `Config/Settings.luau` (keys, ranges, defaults), `Controllers/SettingsController` (apply + debounced save), `Services/SettingsService` (SaveSettings remote, validated). Music / SFX / Ambience SoundGroups (AudioController.SetVolumes, GetSfxGroup), CameraShake.Scale (default 0.6), hit flash / knockback toggles, dino tags toggle (bosses always tagged), shoulder side.
- **Flyer hitboxes**: invisible "Hitbox" part on Flyer-form dinos (DinoBuilder) + WeaponService.flyerAssist (hitscan and projectiles count a hit when the shot passes within size*0.55+3.5 studs of a flyer now or 0.2 s ago). Dead flyers drop to the ground (HuntService, RespectCanCollide raycast).
- **Dino rig**: new invisible "Pelvis" part + Motor6D between Root and everything else. DinoClient animator rewritten: pelvis bob/lean/bank/breathing, shaped strides with lean counter, footfall dust for Size >= 10, travelling tail wave + turn curl, head tracking nearest Ranger, idle glances, grazing chew, 3-stage bite (wind-up, lunge, snap), roar rear-up, hit flinch, sedation droop, stunned wobble, lie-down sleep, fall-over death; flyers flap/glide/bank/pitch with tucked legs. Far dinos (>350 studs) animate at ~10 fps.
- **Player poses** (`Controllers/PlayerPoseController`): character attribute `Action` = "Mining" (set by ResourceService while the Mine prompt is held) -> two-handed pickaxe swings + amber chips; "Digging" (during the fossil dig) -> shovel plunge/lift/toss + dirt. Mud Runner rider: speed-scaled racing tuck, leans into turns, idle hand-on-knee; other drivers steer a wheel; wingsuit spread pose. Tools are local visual models. CombatController skips its arm pose while busy/seated.
- **Balance**: herbivore payouts up (Parasaur 12, Galli 9, Trike 45, Ankylo 45, Theri 110, Deino 110), Compy 8; Utahraptor dmg 11, packs 2-3; Mire Wraith dmg 18 / 1.4 s. Biome scaling softened: health (1 + (tier-1)*0.08) * (1 + (power-1)*0.8), damage 1 + (power-1)*0.6; kills/captures pay +50% of extra power.
## Game sound effects pass (v47)
- 35 new sounds in `Config/Audio.luau` -> `Fx` table (free Creator Store, mostly Pro Sound Effects / APM). All verified to load in a playtest (ContentProvider preload 35/35). AutoTurret gadget now has a shot sound.
- `SfxController.Fx(name, at?, volMul?, pitchMul?, maxDist?)` plays an Fx entry (2D when `at` is nil); `SfxController.RoarFor` exported. Big dinos (Size >= 14) use the PSE dinosaur footstep.
- `Controllers/GameSfxController`: dino bite (AttackAt), hurt yelp (Health drop, throttled), death cry + body fall (Dead), flyer wing flaps; vehicle engine loops (pitch/volume by speed, driver present), crash (vehicle Health drop), wingsuit wind loop; gate grind + alarm (MainGateOpen); ItemFx sounds (Spit, Breath, Stomp, Burst explosion, Flash, Smoke, TarSplat, SnareTrip, DropLanded, Horn); local player pickup / sell / purchase / level up / named rewards / tablet open; downed + revived for everyone; boss risen / killed stings from Announce text.
- PlayerPoseController plays PickaxeHit on the swing impact and ShovelDig / ShovelToss on the plunge / toss.
- Server: ItemService fires ItemFx "Smoke" and "TarSplat"; SupplyDropService "DropLanded"; VehicleService "Horn".
## Hand-painted texture pass (v48)
- `tools/paint_textures.py` draws 13 seamless 1024px textures + normal maps in a graphic-novel painted style (flat value bands, mottled paint, ink linework, crosshatch clusters): Metal (corrugated panels), Roof, Road, Brick, Grass, LeafyGrass, Ground, Rock, Slate, Mud, Basalt, CrackedLava, Crystal (Salt + Pavement). Output: `assets/textures/painted/` (+ All_Painted_Textures.png sheet).
- `Config/Materials.luau` gained `Base`, `Override = false` + `Parts` (part-specific variants: Road on parts "Road"/"OuterRoad" so tar-pit terrain keeps Asphalt; Roof on parts "Roof" so barrels keep the rusty plate) and `Pattern = "Organic"` for natural materials (breaks up tiling; uses MaterialVariant.MaterialPattern).
- MaterialSkins assigns part-specific variants in TintParts.
- OutpostBuilder: RoofTrim is now a 4-strip orange border (`roofTrim`) instead of a slab covering the roof; existing map converted.
## Downed animation + treasure nodes (v50)
- PlayerPoseController "Downed" mode (character attribute Downed): body lowered and laid prone; moving = arm-over-arm crawl with leg pushes (cycle by dt + speed); still = clutching side, head up, breathing, occasional twitch. Blends in/out like the other poses.
- `build/NodeBuilder.luau` replaces the old amber/fossil models:
  - Amber: granite outcrop with a cleft, 6-8 two-prism amber crystals with caps + neon cores, a big amber chunk with a mosquito inside, loose nuggets, warm PointLight + sparkle particles.
  - Fossil: dirt pit with spoil heaps, skull (eye sockets, teeth, jaw), 9-vertebra spine with spikes, arched two-segment ribs, femur; survey stakes + sagging orange tape, shovel, bucket, brush, bone glint.
  - Both oriented to the real terrain slope (groundFrame raycasts) and store a `Ground` attribute.
- Tags: AmberCrystal (hidden when mined), FossilBone (hidden when dug; pit/stakes stay). ResourceService also disables ParticleEmitters while depleted.
- `WorldBuilder.RebuildNodes()` rebuilds all nodes in place (used to update the saved map: 131 nodes).
## Big polish pass (v62)
- **Loading screen** (`src/first/LoadingScreen.client.luau`, ReplicatedFirst mount `Loading`): cinematic letterboxed flyover of the outpost and biomes (StreamingEnabled areas requested), PRIMAL HOUR title, tips, progress bar. Waits for game load, map, `ServerReady` (set by server Main), `DataLoaded`, character, then preloads MaterialVariants / icons / sounds (4 s per batch, 25 s cap). DEPLOY button (Space/Enter/A, auto after 25 s). Hides other ScreenGuis while up and restores what scripts wanted; sets player attribute `PH_Loaded`.
- **Daily Supply** (`UI/DailyRewardsUI.luau`): 7 crates (day 7 = wide Chronos Cache), claim button. Server `QuestService` now uses a claim action `Quest:"ClaimStreak"` (no auto-grant); attributes StreakDay/StreakCount/StreakClaimable. Pops up after loading when claimable; also from Quests app and HUD Quests tile (orange dot).
- **Controls card** (`UI/ControlsUI.luau`): bottom-right list of keys, swaps to vehicle / gamepad sets; ✕ hides it (setting `ShowControls`), C toggles.
- **UI**: `UI/TextFit.luau` makes every label shrink to fit (TextScaled + max = designed size). Tablet restyled (header strip, icon sidebar with active marker, red close). HUD quick-launch tiles (Map/Skills/Gear/Quests/Store) on the left; squad cards moved right.
- **Sounds**: Equip on slot change, airboat Splash (landing + skimming), landing thump, repair clanks, backpack-full Warning.
- **Textures**: new painted Bone (Limestone), Granite (amber rock), CarPaint (worn paint on vehicle body panels, `PH_CarPaint`), GunMetal (steel gun parts, `PH_GunMetal`).
- Admin GiveAllItems also gives every vehicle + backpack.
- Verified in play: loading -> deploy -> daily supply + controls; claim (250 CR, second claim refused); jeep ride height 2.96 vs rest 3.1 with a driver; vehicle HP HUD; repair prompt off while occupied; Flashbang buy + G throw; all tablet apps build without errors.

## Vehicle + loading fixes (v63)
- Loading screen: title, progress bar, DEPLOY button (320x72) and tips are all centered; title up to 160px.
- Can't get in: the invisible Chassis box surrounded the seats and was solid. Chassis is now non-colliding; a low Hull under the seats and the Skid do collision. New E prompt 'Get in' (owner takes the wheel, others ride).
- Vehicles not driving: with a rider the suspension sagged onto the Skid plate, whose friction beat the engine. Springs now carry the weight up front, and Skid/Hull are frictionless on the driver's client.
- Tested in play: E enters bike and jeep, dropping onto a passenger seat sits you, bike reaches 33 studs/s, jeep 56 studs/s.

## Loadout bar + money strip (v65)
- Hotbar rebuilt as a loadout bar: five 92px tiles with a 3D render of each item, key badge, stack count, rarity stripe, corner brackets; the active slot lifts, glows orange and its full name shows above the bar. Hidden while driving.
- Credits / Amber / Fossils moved from top-right (under the player list) to a centered strip just above the loadout bar, bigger numbers, gain ticker floats up.
- HUD scale now goes up to 1.3x on big monitors (root resized 1/scale so edge panels stay put). Controls card moved up to clear the weapon card. Vehicle panel sits at the bottom for drivers, above the bars for passengers.

## Base + map visual pass (v68)
- New build/Stands.luau: themed shopfronts replace the console terminals (same App attribute / Terminal + Trader tags, prompt on the Counter). Armory gun pegboard, Gear shelves + backpacks, Motor Pool tool wall, Supply Store crates + ad screen, Contracts cork board, Radio/Codes, Map wall + holo table, Journal bookshelves, Skills banners + dummy, Gene Lab tanks + DNA helix, Salvage Trader amber jars.
- Buildings: concrete pilasters + footing, framed windows, door awnings + lamps, parapet + roof vents, finished interiors (panelled walls, wainscot, I-beam ceilings, pendant lamps, floor lines). Armory gun lockers + Amber Cannon display; Garage service bays with lifts, display bike + jeep on turntables, tool chests, hoist, tyre rack; HQ mess tables, vending machine, lab benches, flagpoles.
- Trees: CanopyTree rebuilt from low-poly leaf clumps (no more balls), new Araucaria (monkey puzzle) and TreeFern; Cypress uses clumps; boulders are chunky low-poly rocks with moss; grass tufts + flower patches in Fernwood/Riverbend.
- Clock tower: stone plinth, quoins, cornices, arched windows, four detailed clock faces, belfry with bell, copper roof + spire + vane, ivy, rubble.
- Rebuild: require(ServerStorage.Build.WorldBuilder).BuildAsync() in Edit (about 20 s). World is ~60k parts.

## v70: bug-fix pass (map overlaps, hauler, dinos, nests, vehicles, wingsuit)
- `build/Polish.luau` (new, runs at the end of WorldBuilder.BuildAsync):
  - FixZFighting: buckets every block face by normal + plane, finds same-facing coplanar overlapping faces, lifts the smaller part 0.06 along the normal (~2.8k fixes).
  - TagProps: small parts (<7.5 magnitude), plants, fungus, bones, field boulders, and tree parts other than trunks go in collision group "Props". "Vehicles" (Skid/Hull) and "Props" don't collide. Groups are also registered in VehicleService.Init.
- Hauler: hollow cab (floor, roof at y 6, back wall, firewall, doors, pillars, windows, dash, steering wheel). A seated driver's head is ~1.4 studs under the roof.
- Vehicles:
  - Hull clearance is ground*0.5 and 0.8 of the length. The client turns off Skid collision while driving.
  - Driving: power tapers toward top speed, extra low-end torque, hard braking, engine braking, slope hold (gravity cancel), stronger side grip.
  - Self-righting spring toward the ground normal; upward speed capped at 10 when grounded.
  - Accel: MudRunner 52, Jeep 32, Airboat 38, Hauler 15.
  - Dino hits: Armored vehicles aren't shoved. The shove is sent to the driver via the `VehicleShove` remote, because the driver's client owns the physics.
- Dinos:
  - Bipeds have arms (ArmL/ArmR Motor6Ds: upper arm, elbow, forearm, hand, claws), animated in DinoClient.
  - DinoService: `steer()` raycasts against World (RespectCanCollide) and tries ±30..135°; `separation()` pushes packmates apart, also while idle.
  - Spawns: `goodGround` (slope + nothing built) and a `nearBase` buffer (x ±220, z 730..1400). Groups spawn in a ring.
  - Damage sets `HurtAt`; being shot from any range sets the target, extends the territorial leash to max(territory*2.5, sight*4, 260), and keeps the chase alive for 15 s.
- Nests: the "tiny eggs" were white flowers. No more white in the Flowers palette; plants are cleared within 10 studs of nests; the prompt shows eggs left / "Empty Nest" and disables when empty.
- Wingsuit: glide stops on a real ground raycast (<4.5) or on ground states. It can only start >12 studs up and not while tumbling. Stopping stands the body up and kills the glide speed.

## v73: Dino Mode overhaul (sides, stamina, abilities, prices, levels)
- Sides:
  - Guardian (Good, blue neon eyes) and Rogue (Bad, red neon eyes). G (gamepad D-pad left) or the HUD chip switches side, with a 20 s cooldown.
  - The Gene Lab has Guardian/Rogue buttons that set `PreferredDinoSide`.
  - Guardians:
    - can't hurt Rangers, and player weapons can't hurt them (DamageService.Apply checks `DinoSide`);
    - heal Rangers within 24 studs at 3 HP/s, and Hum heals Rangers too;
    - earn Credits for damaging wild dinos;
    - camps don't push them out;
    - show as Docile on nametags.
- Movement:
  - `DinoMode.Movement`: walk = clamp(Walk*1.7, 18, 26), run = clamp(Run*1.25, 30, 50).
  - Dinos have their own stamina in MovementController: 160 max, 8/s drain, 26/s regen.
- Abilities:
  - Server handlers worked, but there was no feedback. Now:
    - every ability sets AbilityKind/AbilityAt/AbilityDuration on DinoForm, and DinoClient poses it (sweep spin, stomp rear-up, charge head-down, pounce crouch, bite-shake);
    - `DinoAbility` ItemFx draws an area ring (and a Highlight for Shell/Sprint);
    - the server tallies hits and sends `DinoHits`, so the attacker sees "HIT ×n DMG" / "MISS".
  - Abilities now also hit wild dinos (Spit, FireBreath, Snatch fallback).
  - Inputs are bound with BindActionAtPriority (1/2/3, ButtonX/Y/B, G, P) and sink while a dino, so Ranger binds can't swallow them.
  - Leap enters the Jumping state first so the Humanoid doesn't eat the impulse.
  - Bite damage is max(14, Damage*1.4).
- Prices:
  - Shards: Docile 6, Territorial 15, Predator 30, Mutant 75, Apex 160.
  - Credits: 1.5k, 4k, 12k, 40k, 120k.
  - Mutants and Apex need every Journal milestone.
- Levels:
  - `data.DinoLevels[species] = {Level, XP, Points, Speed, Damage, Durability}`.
  - XP for level L = 120*L^1.45, max level 30, 2 points per level, 20 points max per stat.
  - XP: 0.6 per damage dealt, 1 per HP healed, 150 per Ranger downed.
  - Speed +2.5% move and -2% drain per point; Damage +5% per point; Durability +5% HP and +1.5% resist (`DinoResist`) per point.
  - UI: `client/UI/DinoEvolveUI.luau` (hex tree) opens with P or the card's EVOLVE button. The HUD shows HP, stamina, hunger and XP bars and ability cooldown fills.
- Admin GiveAllItems also unlocks every dino species.

## v79: melee animations, dig + amber minigames, boss powers, sounds
- Melee (`client/Controllers/MeleeAnim.luau`):
  - Keyed combos per weapon, posed after the Animator (arm transform = Ry(yaw) * Rx(pitch) * Rz(roll), mirrored for the left arm, plus waist):
    - Machete: 3 hits (chop / backhand / spin sweep).
    - Bone Club: 2 hits, two-handed (overhead smash / haymaker).
    - Spear: 3 thrusts via the two-handed weld offset.
    - Claws: 3 hits (right rake / left rake / double X).
  - Blade trails during the strike.
  - WeaponService.swing sets SwingAt/SwingCombo, so everyone sees the swing. Combo finishers do +25-30% damage. Hit box width differs per weapon.
  - Raptor Claws now have a mirrored second gauntlet, `HeldItemL`, on the left hand.
- Fossil dig: `client/UI/DigUI.luau` replaces the bar in DiscoveryUI.
  - A bone buried under dirt clods that clear with each good hit.
  - PERFECT core, slips crack the bone, sounds on every stroke, a lift-out shine at the end.
  - `World.Fossil.Hits` raised from 3 to 4.
- Amber:
  - Click minigame: `AmberMineStart`/`AmberMineHit`/`AmberMineEnd` (ResourceService) and `client/UI/AmberUI.luau`.
  - Random 4-7 hits; targets with a closing ring (Space also hits).
  - Each hit sets `MineSwingAt` so PlayerPoseController plays one pickaxe swing (`MineClick` mode).
  - The deposit shakes and glows as it cracks; the shatter bursts amber for everyone.
  - Prompt hold is now 0.3 s.
- Bosses: `server/Services/BossPowers.luau`, called from DinoService's Attack state for night bosses and Apex species.
  - Three telegraphed powers per boss, plus an enrage at 50% HP (powers 35% faster, extra waves). Client visuals are in `client/Controllers/BossFx.luau`.
  - Red King / T-Rex: Tyrant Charge, Quake Roar, Call the Pack.
  - Colossus / Titan: Earthsplitter (jump the rings), Boulder Rain, Quake Roar.
  - Ash Tyrant / Cinderwing: Firestorm, Ember Dive, Terror Howl.
  - Shadow Alpha: Vanish Strike, Shadow Clones, Terror Howl.
  - Glowjaw: Hypnotic Lure, Abyssal Pools, Charge.
  - Iron Matriarch: Spin Fortress, Iron Hide, Bulldoze.
  - Warlord: Burning Charge, Magma Eruption, Quake Roar.
  - Wraith Queen: Swarm, Phase Pounce, Mimic Scream.
- Sounds (`Audio.Fx`): MeleeWhoosh, DigSuccess / DigPerfect / DigMiss / DigComplete / DigFail, AmberTap / AmberCrack / AmberShatter, DinoAbility / DinoBuff / DinoHeal, BossWarn, BossPower.
  - Wired into dino abilities, hit/miss popups, side switch, stat invest, dino level up, vehicle shove, and both minigames.

## v81: holster, tablet + store redesign
- Holster: pressing the slot you're holding again sends `EquipSlot(0)`. WeaponService.EquipSlot accepts 0 and leaves the hands empty. The controls card says so.
- Auto-holster: CombatController watches the character's `Action`. On Mining/Digging it holsters and remembers the slot; when Action clears it re-equips that slot.
- Tablet:
  - Centred on screen (AnchorPoint 0.5,0.5), with a dim backdrop (click it to close).
  - UIScale = clamp(min((vpX-40)/980, (vpY-70)/600), 0.45, 1.55), so it scales up on big monitors and every app's text gets bigger.
  - Bigger sidebar. Close glyphs "✕"/"□" (missing in the font) replaced with "X".
- ShopKit.Card redesign:
  - Art fills the card (white base + rarity gradient), rarity tag and OWNED tag.
  - Display-font title at 16, wrapped 12 pt description, 28 px button.
  - Hover lift (`ShopKit.HoverLift`).
  - Grid cells are 1.12× wider and +64 tall, centred.
  - `ShopKit.Preview(parent, model, zoom?)`.
- StoreApp rewrite:
  - Featured Chronos VIP banner with a spinning 3D crown, perks and price.
  - Five big game-pass cards with 3D pictures, ribbons, ✓ perk lists and a shine sweep:
    - crossed rifles;
    - magnet + amber;
    - blueprint + rifle;
    - two raptors;
    - weapon fan.
  - Pack cards with coin stacks / amber clusters / fossil shards that grow per tier, big amounts and bonus badges.
  - Server boost / Blood Moon cards; larger codes row.

## v82: death satchel fix
- CargoService.dropSatchel stores the owner's UserId on the prompt; the server refuses the owner's pickup ("You lost this cargo...").
- CargoUI hides that prompt locally for the owner. Other Rangers can still loot it.

## v83 (2026-12-04): first-minute onboarding (tutorial)
- Goal: a new player understands the game within 30-60 s ("fix your first 10 seconds").
- `server/Services/TutorialService.luau`:
  - `data.Tutorial` (Template: 0 = not started, 1..5 = step, 6 = done), mirrored to the player attribute `TutorialStep`.
  - Veterans (kills, >1500 Credits earned, or Journal entries) skip it automatically.
  - Steps: LeaveBase (InMainBase false) -> HitDino (DamageService.Damaged on a wild dino) -> MineAmber (AmberMined) -> SellCargo (CargoService.Sold) -> OpenArmory (Tablet reports "Opened" Armory/Gear, or any ShopService purchase).
  - Rewards 100/150/200/250/300 CR, +500 at the end.
  - Step 2 spawns a 3-Parasaurolophus practice herd outside the gate if nothing is near.
  - Step 3 grants a free Pickaxe. Skipping also grants it.
  - Remote `Tutorial` (Skip / Opened / Restart; s->c StepDone).
- `client/UI/TutorialUI.luau` (DisplayOrder 45):
  - Welcome card after deploy: HUNT -> MINE & SELL -> UPGRADE, "LET'S GO" / skip.
  - Top-left tracker: step n/5, title, hint with keys that adapt to touch, progress pips, distance, SKIP.
  - Waypoint: billboard marker + distance over the goal, ground guide beam from your feet, and an edge arrow when the goal is off screen.
  - STEP COMPLETE bursts; "YOU'RE READY" card (go deeper / night bosses / skills + contracts), shown after the tablet closes.
- The DailyRewardsUI popup waits until the tutorial is done (+12 s).
- The CombatController auto re-equip after mining/digging also checks for empty hands.
- v87: tutorial step 5 now points at the Armory stand inside the main base (camps have Armory terminals too). Its hint says to walk to the base Armory or press T anywhere.

## v88 (2026-12-04): dino overhaul (progression, fairness, animation, skins)
- Progression / grind:
  - `Config.DinoMode.Rarity` by Danger: Common 1.0, Uncommon 1.2, Rare 1.45, Epic 1.8, Legendary 2.3. Power multiplies player-dino HP and all damage.
  - `DNARequired`: 6 / 15 / 30 / 45 / 60.
  - `data.DinoDNA[species]`, added by `HuntService.AddDNA`: kill 1, capture 3, apex kill 3, night boss 5 (boss species). Toast per sample, banner when complete.
  - Unlocking needs DNA + Shards + Credits; the Journal research gate is gone.
- Gene Lab rewrite:
  - Path chips (hunt DNA → sequence → inject → evolve).
  - Spinning 3D dino per card (dark silhouette until you have its DNA).
  - Rarity tag, POWER xN, DNA bar, cost; button states: HUNT IT FOR DNA / NEED N MORE / SEQUENCE / INJECT / REVERT, plus EVOLVE.
- Tutorial step 6 "BECOME A DINOSAUR" (open the Gene Lab, +300 CR). DONE is now 7, so players who had finished get this step once.
  - Welcome and "you're ready" cards mention dinos. Daily popup waits for step 7.
- Fairness:
  - Wild dinos now target dino players of either side (`validTarget`). `damagePlayer` applies DamageService damage (x1.1) to the dino's Health attribute.
  - Rogue Pack Call minions are real targets: HP = clamp(def.Health*0.3, 12, 45), Damageable, `Minion`. Minion / pet kills pay 15 CR and give no DNA.
  - Guardian packs fight wild dinos and can't be shot by Rangers.
- Animation (DinoClient):
  - Attack styles from `AttackStyle` (server picks per species): Bite / Swipe (arms rake) / Headbutt / TailWhip (body + tail crack).
  - Bigger hit stagger, and slash VFX on hits by big / boss / player dinos.
  - Wild/boss SweepAt / StompAt map to TailSweep / BigStomp poses.
  - New poses: Spin, Windup, Power, Dive.
  - BossPowers drive poses: Power on every announce, Windup → Charge, Spin, Dive, Pounce, Hum. Bosses think at 0.1 s while fighting.
  - Enraged bosses get a fire aura; Epic/Legendary player dinos get a sparkle aura (`DinoRarity`).
  - Player ability VFX: stomp dust + rock spikes, sweep dust ring, roar shockwave, charge/sprint/pounce trails, hum rings, shell bubble, bite-shake slashes.
  - Player bites combo with swipe / headbutt / tail whip.
- Skins: painted `PaintDinoScales` / `PaintDinoHide` (tools/paint_textures.py) → `Config.Materials` DinoScales / DinoHide (MaterialVariant PH_Dino*). DinoBuilder applies them to plain block parts: hide on belly/jaw/snout/secondary, scales elsewhere.

## v90 - Mobile overhaul (phones + tablets)
- `Controllers/Device.luau`: one shared "is this mobile?" check (touch + no keyboard; in Studio also touch + small viewport so the Device Simulator counts). `IsPhone()` for short screens.
- `UI/MobileControls.luau` (new): labelled, colour-coded touch buttons in a right-thumb arc, replacing Roblox's grey CAS circles (which also capped at 7 buttons, so TABLET/AIM/SPRINT were silently missing before) and Roblox's jump button.
  - Layouts by context: Ranger (FIRE w/ ammo, AIM toggle, RELOAD, SPRINT, HEAL, THROW, ALT only for Harpoon/Claws/Spear with its real name, ULT w/ charge %, CAPTURE hold when a sleeping dino is near, JUMP), Dino (BITE hold-to-chomp, 3 abilities named per species with cooldown sweep, SPRINT, GO ROGUE/GO GUARD, EVOLVE w/ points), flying (JUMP->UP hold, SPRINT->DOWN hold), Drive (EXIT, HORN, FLIP), Gunner (GUN hold, EXIT), Passenger, Downed (GIVE UP hold). JUMP becomes GLIDE/DROP for the wingsuit.
  - MENU / MAP / PHOTO pills in the top-right strip. Pad hides while the tablet, a minigame or any menu owns the screen.
  - Presses are detected from UserInputService (GuiObject.InputBegan doesn't fire for simulated touch); drag on FIRE/BITE turns the camera.
  - Jump is applied in a BindToRenderStep after Roblox's ControlModule (it rewrites Humanoid.Jump every frame); EXIT also sets Sit=false.
- `Controllers/Actions.luau` (new): every CAS action is bound through `Actions.Bind/BindAtPriority`, so the pad can run the same handler (`ContextActionService:CallFunction` is engine-only).
- HUD on mobile: stats top-left, wallet top-right (0.75), slimmer compass, phase dial in the top strip, kill feed bottom-centre, smaller loadout bar without number badges, no weapon card (ammo on FIRE, charge on ULT), no launch column (MENU/MAP), vitals hidden in Dino Mode (dino panel takes top-left). Backpack pill tracks the bottom of the stats/dino panel. Boss bar, capture bar, downed panel, Evolve panel and tutorial tracker resized/moved; tracker hides under menus and while downed.
- ControlsUI keybind card never shows on mobile. Key hints swap to button names (tutorial, dino panel, capture, downed, serum/wingsuit messages).
- StarterGui.ScreenOrientation = LandscapeSensor; PlayerGui is set to it on mobile too.
- Admin toggle moves to the top strip on mobile.
- Tested in the Device Simulator: iPhone 17 Pro, iPhone 13 Pro Max, Galaxy A06, a tablet-size viewport.

## v91 (2026-12-05): mobile loading screen + HUD tidy-up
- LoadingScreen: `label()` always re-parented to root, so the kicker/title/subtitle ignored `titleBlock` and stretched over the whole screen (the "clumped" look). Fixed; plus a `layout()` for short screens (< 560 px tall): thinner letterbox, smaller deploy button, title/bar/deploy/tip spaced in their own bands. Re-runs on viewport change.
- MobileControls: Ranger / Passenger / Dino buttons re-laid on an even ring (r = 86) around FIRE / BITE, every gap ≥ 4 px; HEAL / ULT / CAPTURE / SIDE / EVOLVE on an outer row.
- HUD (phones): compass 300 wide, wallet scale 0.6 on narrow screens, so the top row (stats · compass · wallet) never overlaps.
- TutorialUI tracker on phones sits right under the compass (was mid-screen over the crosshair).
- Checked on iPhone 17 Pro in the Device Simulator.
## v92 (2026-12-05): loot, armour crafting, boss drops, throw/heal animations, new models + sounds
- **Materials** (`Config/Loot.luau`, new): Raw Hide, Old Bone, Hard Scales, Ancient Resin, Apex Tooth, one signature material per night boss (King's Fang, Colossus Plate, Ember Scale, Shadow Pelt, Lure Crystal, Iron Shell, Magma Horn, Wraith Veil) and the Primal Core. Profile key `Materials` ([id] = count). Kills roll `KillDrops` by Danger (x1.25 at night), fossils roll `Fossil`, amber rolls `Amber`.
- **Night bosses** (`LootService.BossReward`, called from HuntService's damage-share loop): every hunter who hit it gets its material (guaranteed, 35% for a 2nd), Scales, 25% Apex Tooth, 8% Primal Core, and a **4% boss weapon** (server announce + mythic banner; a duplicate becomes 25 Shards).
- **Boss weapons** (Config.Weapons, `BossDrop`, Rarity "Mythic", Cost 0 so they can't be bought): Tyrant Cleaver (Red King), Quake Maul (Colossus / Iron Matriarch), Ember Lance (Ash Tyrant / Warlord), Shadowfang SMG (Shadow Alpha / Wraith Queen), Tidebreaker (Glowjaw). Armory shows them as "BOSS DROP ONLY" with the chance.
- **Drop chances near the boss**: BossBarUI shows a POSSIBLE DROPS panel when you're within 300 studs (`Loot.BossTable`). Server sets `ReplicatedStorage.NightBossId`.
- **Armour** (`Loot.Armor`, profile `Armor = { Owned, Equipped }`): Hide Vest +15, Bone Plate +25, Scale Mail +35/-2%, Apex Harness +45/-3%, eight boss sets +55-70 HP / -3..6% (6 boss material each), Primal Warplate +80/-7% (Primal Cores + 4 boss materials). LootService sets player attributes ArmorHP / ArmorDR; `ClassService.ApplyToCharacter` adds them (DR still capped at 60%). Chest plate model welded to UpperTorso (`Modules/ArmorModels.luau`).
- **Inventory app** (`Apps/InventoryApp.luau`, tablet + HUD "ITEMS" tile + key **I**): materials grid, recipe panel (have/need), armour cards with 3D previews, craft / equip / remove through the `Craft` RemoteFunction.
- **Throw animation**: character `Action = "Throwing"` (+ ActionItem / ActionAt). The weapon is holstered (CombatController watcher now covers Throwing / Healing / Placing), pin pull, wind-up, release at 0.38 s (`ItemService.THROW_RELEASE` = PlayerPoseController's), follow-through, weapon comes back. ItemFx "Thrown": every client flies the real grenade model on an arc with a trail, bounce, roll and fuse effects; the server detonates after flight + fuse.
- **Heal animation**: `Action = "Healing"`: bandage wrap loop with a final tug (2 s) or syringe flick-jab-press (1 s). HP is applied at the end, then ItemFx "Healed" (green crosses + "+N HP"). Placed items get a crouch-and-set `Placing` pose.
- **Grapple hook**: three-prong claw on a cable (Beam) flies out, bites with sparks, winch whirr while pulling, snaps back. Relayed to other players via the `GrappleFx` remote. New gun model with winch drum, gauge, loaded claw.
- **Deployables** (`Modules/DeployModels.luau`): Auto-Turret = tripod on a diamond plate, ammo can, twin-barrel head behind armour shields, sensor eye, antenna; turns to aim (alternating barrels) and idle-sweeps. Shock Rod = capacitor box, insulator stacks, copper coil, glowing orb with sparks + hum; lightning bolts (ItemFx "Zap") to every dino it shocks. Both rise out of the ground and sink when they expire. (Parent first, then move: WeldConstraints only hold in the workspace.)
- **Item models**: every weapon got extra detail; distinct Flashbang / Smoke Bomb / Tar Grenade, Bandage roll, Med Syringe, Adrenaline pen, Meat Bait, Fern Bundle, Snare, Shock Rod kit, Turret case.
- **Sounds** (Config.Audio): PinPull, GrenadeBounce, BandageWrap, SyringeInject, Adrenaline, PlaceDown, BaitDrop, SnareSet, TurretDeploy, ElectricZap, ElectricHum, GrappleFire/Latch/Reel, Craft, ArmorEquip, RareDrop, RareMaterial + the 5 boss weapons. All ids checked to load.
- **Skill tree**: the tree is a fixed 540x470 board centred in the canvas and scaled to fit (it used AbsoluteSize under the tablet's UIScale, so it drifted off-centre and buttons were off). Checked: centred, nodes clickable.
- Debug commands: `GiveMaterials`, `BossLoot <bossId>`.
- Tested in a Studio playtest: heal, throw, turret + rod deploy, crafting (100 -> 135 -> 160 HP), boss loot roll, inventory screen, boss drop panel.
## v93 (2026-12-05): mythic rebalance, upright melee, boss drops tab, admin Testing tab
- **Mythic weapons buffed** (Config.Weapons): now about twice the DPS of the best Legendary. Tyrant Cleaver 105 dmg / 0.5 s, bleed 30/s. Quake Maul 175 / 0.8 s, wide swing, short stun. Ember Lance 135 @ 1.8/s, burn 25/s, 2.5x weak points. Shadowfang 19 @ 14/s, 55-round mag. Tidebreaker 12x28 pellets @ 1.4/s.
- New per-weapon fields: `BossBonus` (+35% damage to bosses, +60% at Tier V; applied in `WeaponService.damageMult`), `Stats.LifeSteal` (heals that share of the damage dealt: 10% Cleaver, 8% Maul, 4% guns), `MeleeWidth`, plus a `Stun` on-hit effect.
- **Melee held upright**: bladed and hafted melee weapons are now gripped in the fist with the blade out of the thumb side (`WeaponService.attachModel`), instead of continuing straight along the forearm. Raptor Claws keep the old along-the-arm grip.
- **Boss UI** (BossBarUI): slimmer health bar placed under the compass and phase dial (measured from the HUD at runtime). Drops are a small "BOSS DROPS" tab next to the app-button column, closed by default. Click or tap to open, or press **L**; it pulses when you come into range. It is pushed down so it never covers the compass or the boss bar; bigger touch target on phones.
- **Admin panel** (F4) has a new **Testing** tab that acts on yourself:
  - XP and levels: give XP (box or +10k / +100k / +1M), set level, max level.
  - Skill points: +1 / +10 / +50, free reset, charge ultimate.
  - Materials: +10 / +50 / +500, clear.
  - Armour: own all, wear any piece, take off, clear all.
  - Weapons and money: mythic weapons, all items, max tier V, credits, amber.
  - Roll any boss's loot; god mode, heal, respawn.
  - Server side: new AdminService commands; `ProgressionService.AddXP(..., raw)` skips multipliers; `ClassService.Recompute` is exposed.
- Tested in a Studio playtest: upright cleaver and maul, drops tab opens with L, every Testing command (XP 1 -> 18, armour 180 max HP, level 40, materials, boss loot), no console errors.
- v93b: the boss bar and drops tab now copy the HUD's screen-size UIScale (shrink on small windows, grow up to 1.1x on big monitors) instead of a fixed pixel size.
## v94 (2026-12-05): cartoon UI, Crafting Station, reload ring
- **Cartoon UI kit** (`client/UI/Cartoon.luau`): chunky buttons with a painted icon and the name next to it in bold white with a dark outline. Each app and tab has its own colour (`Cartoon.Colors`), plus a gloss gradient, faint diagonal stripes and a thick ink border. Unselected buttons are dimmed, and buttons bounce on hover and press. `Cartoon.TabRow` builds a row of tabs, and `Cartoon.Decorate` tucks ferns, leaves, bones and ammonites around a panel's edges.
- **Icons**: `tools/paint_ui_icons.py` (Pillow) paints a sheet of 32 full-colour 128 px cartoon icons (`Icons.UISheet`, 8x4 grid) and a tileable stripes texture. Use `Icons.UIImage(label, name)` / `Icons.HasUI(name)`.
- **Tablet**: the side bar is made of cartoon buttons, the header rule takes the open app's colour, and fossil and fern decor is placed around the device.
- **Gear tabs**: Weapons / Gadgets / Heals & Bombs / Backpacks, each with a picture.
- **Armory tabs**: All / Guns / Melee / Boss Drops; they filter the cards.
- **HUD launch column**: the Map / Skills / Gear / Items / Quests / Store tiles are colourful cartoon tiles with M / I key badges. A red dot shows when a daily reward is ready, and a fern and a bone sit behind the column.
- **Reload ring** (`Reticle.Progress(kind, seconds, text)`): a ring of white dots fills clockwise around the crosshair over the reload time, labelled "RELOADING". It pops and fades out when the reload is done, and the grapple cooldown ("GRAPPLE RECHARGING") uses the same ring. It is triggered from the AmmoUpdate reloadSeconds and is hidden while the mouse is free, like the reticle.
- **Crafting Station**: a new stall in the base at (-52, 23, 903), next to the Salvage Trader (`OutpostBuilder.CraftingStall`, `Stands` theme "Crafting"). It has a tool pegboard, a forge with fire and an anvil, scrap and bone bins, and an armour dummy, plus an indigo awning, a lamp and a sign.
- **Scrap Metal** material: dropped by every dino kill tier and by fossil digs, and opening a supply drop gives 4-7 (`Loot.SupplyDrop`).
- **Kit recipes** (`Loot.Recipes`): Bandage, Meat Bait, Med-Syringe, Adrenaline, Smoke Bomb, Flashbang, Tar Grenade, Snare, Fence Post and Auto-Turret, made from scrap and materials.
- **Crafting app** (`Apps/CraftingApp.luau`, opened from the station's prompt or the tablet):
  - a status pill that says whether you are at the station;
  - a materials strip with pictures;
  - Heals & Bombs and Armour tabs;
  - cards with the cost, and a recipe panel with a tick or cross for each material.
- **Crafting only works at the station**: armour and kits need you within 22 studs (`Loot.NearStation`, checked again on the server in `LootService`). The Craft remote has a new "Kit" action. The Inventory's armour button says "CRAFT AT STATION" and opens the crafting screen when you are away.
- Tested in a Studio playtest: Crafting, Armory (Melee filter) and Gear screens, HUD tiles, reload ring, and a Bandage crafted at the station (Ok). No script errors.
## v95 (2026-12-05): prehistoric tablet, stalls face the runway, crafting in the tutorial
- **Prehistoric UI art** (`tools/paint_ui_prehistoric.py`, ids in `Icons.Pre`):
  - a carved stone tablet body (9-slice);
  - a grey chiselled stone button slab (9-slice, tinted per button);
  - a round stone medallion for icons;
  - a wooden header plank, hanging vines, bone corner brackets, a fern cluster, claw slashes;
  - a tileable dark clay screen with fern, ammonite, footprint and bone imprints.
- **Buttons** (`Cartoon.Button`): each one is a stone slab painted in its own colour, with the icon on a medallion that sticks out on the left. The selected button is brighter and slightly bigger, with claw marks; buttons wiggle on hover and squash on press. Long names shrink to fit instead of wrapping. The tablet side menu is smaller (28–34 px rows, was 34–44), and tabs went from 42 to 36 px tall.
- **Tablet**: a stone body, a plank header with the app name in the middle (tinted with that app's colour) and vines hanging from both ends, a red stone close button, the fossil-imprint screen, bone brackets on the screen corners and ferns growing in from the bottom corners.
- **Base layout**: the Salvage Trader and the Crafting Station now stand along the west edge of the runway, open side facing it, right next to the spawn pad (`OutpostBuilder.TRADER_SPOT` (-36, 903) and `CRAFTING_SPOT` (-34, 869)). Both stall builders take a CFrame. To make room:
  - the flood pole moved to (-52, 919);
  - the cargo pallets moved a little west;
  - the FL_001 field log moved to (-49, 857).
- **Tutorial**: a new step 5, **CRAFT SOMETHING**, comes after selling. It gives 4 Hide and 3 Scrap so a Bandage can always be made, puts a waypoint on the Crafting Station, and counts any kit or armour you craft. There are now 7 steps (done = 8). Saved progress from before the change is shifted by `data.TutorialV`. The welcome card says "SELL & CRAFT", and the final card has a "CRAFT BETTER GEAR" tile.
- Tested in a Studio playtest: new tablet (Map, Armory, Crafting), the welcome card, tutorial step 5/7 with its marker, both stalls facing the runway from the spawn pad. No script errors.
- **v95b**: the Crafting Station moved across the runway from the Salvage Trader (east side, `CRAFTING_SPOT` (32, 895), facing the runway), where the parking bays were. Nothing stands in front of the Armory or Garage doors anymore, and the spawn pad has the trader on the left and crafting on the right.
  - Cleared for it: the parked jeep and the bay lines are gone (the Garage still shows the vehicles), the flood pole moved to (50, 914), and barrels and tyres can no longer spawn on either stall.
  - FL_001 went back to (-40, 870); FL_002 moved to (48, 888).
  - The "CRAFTING STATION" sign was facing backwards: it now faces the runway, raised clear of the awning.
  - Hint texts now say "across the runway from the Salvage Trader".
- **v95c**: **Alt is now a toggle**: press it once to unlock the mouse, press again to lock it (it used to only stay free while held). `MovementController.onFreeMouse`; the controls card says "Free / lock the mouse". Tested in a playtest: LockCenter -> Default -> LockCenter.

## v96: Ultimate meter, ultimate sounds and banner, level-up fanfare, real wingsuit

- **Ultimate meter**: a big bar under the weapon (bottom-right of the weapon card, which is now 134 tall). It reads "ULTIMATE 64%", flashes white on every chunk of charge, and when full shimmers and says "PRESS F: <ULT NAME>!" while the F key bounces. With no Ultimate unlocked it says "ULTIMATE: UNLOCK ONE IN SKILLS". The controls card moved up to clear it (`ControlsUI`, -172).
  - **Charge** (`Config.Classes.Progression`): damage to dinos gives `UltChargePerDamage` 0.0007 per point (about 1400 damage fills it, at most `UltChargeMaxHit` 0.08 per hit), each kill gives `UltChargePerKill` 0.1, and a slow trickle fills it in `UltChargeTime` 240 s. `ClassService` listens to `DamageService.Damaged`. Damage dealt by players, the Stampede, or in the 8 s after using an Ultimate doesn't count.
- **Using an Ultimate** (`UI/UltimateUI`, new): the server fires ItemFx "UltUsed" (Player, Effect, Name).
  - Everyone nearby hears the shared spell-cast + wind-rush (`Audio.Fx.UltCast` / `UltRush`) plus that Ultimate's own sound from `Audio.Ult[Effect]`, which has 1 to 3 layers each (hawk screech for Eagle Eye, fire whoosh for Inferno, roar for Alpha Roar, clock-charge for Time Stop, ...).
  - The caster gets a slam-in title ("ULTIMATE!" and "EAGLE EYE!") on a slanted plate in that Ultimate's colour, a coloured screen flash, an FOV kick (`CameraController.FovPunch`) and a little shake. A coloured ring and sparkle burst appear on the ground.
  - When the meter fills: the `UltReady` chime and an "ULTIMATE READY! PRESS F" pop.
- **Level up**: `ProgressionService` fires ItemFx "RangerLevelUp" instead of the old top banner. The levelling player gets a fanfare (`LevelUp` + `LevelUpFanfare`, APM sting) and a big "LEVEL UP! / LEVEL N / +1 SKILL POINT" pop-up. Everyone sees a golden ring burst. The old ClassLevel sound in GameSfxController was removed so it doesn't double up.
- **Wingsuit**:
  - The "Gliding" attribute was never set, so the glide pose, the wind sound and the anti-cheat excuse never ran. `VehicleController` now sets it locally and sends `VehicleInput` "GlideOn"/"GlideOff"; the server sets it for everyone, but only if you own the suit.
  - Flying: the body is nearly flat and face-down (-78 deg) and banks into turns. New glide pose: arms locked out to the sides, legs in a wide V, head up, light flutter.
  - While gliding, the held weapon is hidden and its hand IK is turned off (`setHeldItemHidden` now also toggles the `PH_` IKControls), and `CombatController` leaves the arms alone.
  - Look: orange fabric wings (shoulder to hand to hip, plus a leg wing), built on every client (`PlayerPoseController.buildWings`), white air trails off both hands and feet, an orange ribbon off the body, and wind puffs.
  - The camera FOV goes up by 16 while gliding (`CameraController.ExtraFov`), and a wind whoosh plays when the suit opens.
- Tested in a Studio playtest:
  - the meter at 58% and when ready;
  - the Eagle Eye banner;
  - charge from pistol hits on a Triceratops (0.23 -> 0.31);
  - gliding: Gliding attribute on, wings, FOV 70 -> 86, hands out at the wing tips, 4 white trails;
  - the LEVEL 2 pop-up.
  - No script errors.
## v97: Cleaner HUD right side, mobile ULT glow, wingsuit flight + sky course, damage numbers, dino hit reactions, kill streaks

- **Right side tidied**:
  - The controls card (`ControlsUI`) now shows only 8 essential keys, with a "MORE KEYS +" / "FEWER KEYS -" button for the full list.
  - It scales down (UIScale 0.55 to 1) when the screen is short.
  - The discovery card (`DiscoveryUI`) sits bottom-centre above the hotbar (y -230) and scales with screen height.
- **Mobile ULT button** (`MobileControls`): when the Ultimate is ready it pulses gold, the ring glows thicker, the icon wiggles, and the label reads "READY!".
- **Wingsuit flight** (`VehicleController.updateGlide`, `Config.Vehicles.Wingsuit`: MinSpeed 32, MaxSpeed 115, DiveAccel 70, Drag 0.35):
  - Look down to dive and build speed; look up to spend speed and climb. The camera's normal slight downward look counts as level flight.
  - FOV widens with speed.
  - Landing gives a forward tuck-and-roll (`LandRollAt` attribute, `PlayerPoseController.rollPose`, 0.6 s), a dust puff, a thump, and some speed carried forward.
- **Sky course** (`Config.Vehicles.SkyCourse`, `Modules/SkyCourse`, `SkyCourseService`):
  - 8 updrafts (Gate, Canopy, Caldera, Ember Falls, Nesting Cliffs, Red Mesa, Chimney, Riverbend). Each has a glowing pad, rising wind particles and an "UPDRAFT" sign, built into a Persistent `workspace.SkyCourse`.
  - Walking into one with a wingsuit launches you up (LaunchSpeed 200). The suit opens by itself near the top of the climb, so no timing is needed. While gliding inside, you're lifted (LiftSpeed 34) and slowed, like a thermal, up to Height 260. The column widens with height (+0.3 radius per stud).
  - Each updraft has a chain of 4 glowing rings that follow a normal glide slope away from the top (`top - 10 - dist*0.33`, distance 60 + 70n).
  - Flying through a ring: the client detects the crossing and sends `SkyRing`. The server checks you're gliding and within 36 studs, then pays 20 Credits once per ring every 5 minutes. You also get a sound, an FOV kick and +12 speed; collected rings dim until they're ready again.
  - Tested: launch, auto-open, climb to y 284, glide out, Gate3 and Gate4 paid. The Canopy chain now points east because it overlapped the Gate chain.
- **Damage numbers** (`Reticle.DamageNumber`):
  - Billboards pinned where the hit landed. They pop in, drift up and fade out.
  - Hits landing close together within 0.15 s (shotgun pellets, SMGs) add up into one number.
  - Weak-point hits are big (40) and orange with a tilted yellow "CRITICAL!" tag, plus a crit "ding" and thunk (`Audio.Fx.Crit` / `CritPunch`, at most one every 0.12 s). The killing blow is red.
- **Dino hit reactions** (`DinoClient.animate`):
  - A stronger flinch: body jolt, head jerks away, jaw yelps.
  - A stagger, on `StaggerUntil` or a client "stumble" when a hit takes more than 12% of health (6% on a crit): a wobbling body, splayed legs, a dazed head shake and a swishing tail.
  - Below 30% health dinos limp: one leg barely swings, the body dips onto the good leg, and the head and tail droop. `DinoService.speedFactor` also slows them by x0.82 (never bosses).
- **Kill streaks** (`ClassService`, `UltimateUI.onKillStreak`):
  - Kills less than `StreakWindow` 4.5 s apart chain into DOUBLE / TRIPLE / MEGA / ULTRA KILL / UNSTOPPABLE.
  - Each step adds extra Ultimate charge (`StreakUltBonus` 0.04 x (streak - 1), up to 0.16).
  - The killer gets ItemFx "KillStreak": a slam-in banner ("2 DINOS IN A ROW · ULTIMATE BOOST!"), a rising-pitch sound (`Streak`, plus the `StreakBig` brass sting from MEGA up), an FOV kick, a shake, and a colour flash from TRIPLE up.
- Tested in a Studio playtest: sky course, ring payouts, the DOUBLE KILL banner, normal (12) and crit (24, orange, CRITICAL!) numbers. No script errors.
## v98: Geysers replace the updrafts

- The wind-column updrafts are now **geysers** (same 8 places, `Config.Vehicles.SkyCourse`, smaller radius 9 to 12).
  - Look: a ring of basalt rocks (not solid) on a pale limestone crust with an orange rim, a glowing pool, a point light, steam, bubbles, a water-jet particle column, spray, a solid water "Jet" cylinder and a foam "Crown". Sign: "GEYSER / Stand in it when it ERUPTS to fly!".
  - `SkyCourseService.clearGlades` removes plant models (CanopyTree, Cycad, Fern, TreeFern, Flowers, GrassTuft) within about 2.6 x radius at server start, so eruptions can be seen. (The Gate geyser stood in thick forest.)
- **Cycle** (`SkyCourse.GeyserPhase`, pure maths on server time, so everyone sees the same thing with no network). `Geyser` = Charge 7 s, Erupt 3.5 s, Rest 4.5 s, each geyser shifted by `GeyserStagger` 3.7 s.
  - **Charge**: the pool goes deep blue -> bright cyan -> white, and the glow pulses faster and harder. Steam and bubbles build and a deep rumble plays (`Audio.Fx.GeyserRumble`). In the last 20% it sputters small spurts.
  - **Erupt**: the jet shoots up to 120 studs, wobbles and bounces, then the top falls back in the last quarter. Particles and spray rain down, with a roar, hiss and splash (`GeyserErupt` / `GeyserHiss` / `GeyserSplash`), and the camera shakes within 80 studs.
  - **Rest**: calms down.
  - Animated by the new client `GeyserController` (30 Hz, within 650 studs; sounds within 260).
- **Launch** (`VehicleController.checkLaunch`): anyone standing in a geyser while it erupts is blasted up (LaunchSpeed 200, about 110 studs; there's no fall damage).
  - With a wingsuit, the suit still opens by itself near the top, and the hot air above a geyser still lifts gliders.
  - Without a wingsuit, a one-time tip says to get one at the Garage.
- Tested in a Studio playtest: phases in order, launch without a wingsuit to +110 studs, a 113-stud jet during the eruption, no plants left near the Gate geyser. No script errors.
## v99 - Dino Nursery, Boss Calendar, Weekly Leaderboards, Friends Bonus, Free Crate
- **Dino Nursery** (Config/Nursery, server NurseryService, tablet app NurseryApp, HUD tile "PETS").
  Buy an egg (7 species, Compy 1,500 CR ... Rex 80,000 CR + 60 FS) -> it sits in one of 2 nests and
  hatches after real time (15 min ... 20 h, also offline) -> HATCH -> the baby follows you as an
  invulnerable ally (DinoService Owner pet) and bites what hunts you.
  Levels 1-20 (XP from its bites, +8 per kill you make, +1 per 30 s out, FEED every 20 h for 80+5/lv).
  Stages: Hatchling (Lv1, 45% size), Juvenile (Lv5, 70%), Adult (Lv10), Alpha (Lv15, 130%); the
  pet respawns bigger at each stage with a "GREW UP!" banner. Bite = adult bite x (0.35 + 0.065 x (lv-1)).
  1 pet out at once, 2 with Pet Companion Plus (ExtraPetSlot). The app shows a 5-step path (GET AN
  EGG > HATCH IT > HUNT TOGETHER > FEED DAILY > RAISE AN ALPHA) with the current step lit, pet cards
  (3D preview at its stage size, stage stepper, XP bar, "NEXT: grows into ... at Lv x"), nests with
  live countdowns, the egg shop and a "how it grows" footer. NurseryDot attribute = red dot when an
  egg is ready or a pet is hungry. ItemFx PetHatched / PetGrew -> banners in UltimateUI.
- **Free supply crate** every 4 h of real time (RetentionService.claimCrate, RetentionUI pop-up,
  HUD "CRATE" tile that counts down and shows FREE!). 400-900 CR, maybe Amber / Fossil Shards,
  12% chance of a free nursery egg (Credits if the nests are full). Player attribute CrateReadyAt.
- **Boss Calendar** (Modules/Calendar): one featured night boss per UTC day (BossFor(day) walks all
  bosses, never the same two days running). SpawnNightBoss prefers today's boss. First kill of the
  featured boss each day pays Quests.BossBounty (1500 CR + 10 FS) + double boss material.
  Quests app shows TONIGHT / TOMORROW / IN 2 DAYS with a "new boss in" countdown.
- **Weekly leaderboards** (Quests.WeeklyBoards: kills, biggest kill, boss damage, sky rings) from
  data.WeeklyStats, reset Monday 00:00 UTC, OrderedDataStore PH_LBW_<Id>_<week>. Top 10 get
  Quests.WeeklyPrizes the next time they join. Shown in the Quests app (THIS WEEK + ALL-TIME); the
  mess hall wall alternates every 15 s between all-time and this week.
- **Friends**: +25% Credits per friend in the server (max +50%), "your friend is here" toasts for
  both, a rescue reward for reviving someone (x2.5 for a friend), INVITE FRIENDS button in Quests.
- Debug: DebugCommand "NurseryRush" {PetXP?} finishes eggs, makes pets hungry and the crate ready.
## v100 - Reset Character, Turn Human, dino flight, dino camera, dino death fixes
- **Reset Character works.** Our humanoids have the Dead state off (downed system), so Roblox's reset
  only set HP to 0. MovementController now sets StarterGui ResetButtonCallback -> remote
  "ResetCharacter" -> DownedService: Rangers die (death screen) and respawn at the outpost; dinos die
  and come back as a Ranger (normal 180 s dino cooldown). Rate limited to one per 3 s.
- **TURN HUMAN**: key H or the button on top of the dino panel (under it on phones). Calls
  DinoMode "Revert"; back to the outpost as a Ranger, then DinoMode.RevertCooldown (20 s) before
  you can inject again.
- **Dino death never leaves you "already a dino"**: DinoModeService.EndSession clears the session
  whenever the dino's character goes away (death, reset, void, LoadCharacter) and on any new
  character; DownedService sends a dino whose humanoid hits 0 HP to Revert instead of "downed".
  Player attribute DinoCooldownUntil (server time) shows when you can inject again.
- **No pets as a dino**: on transform PetService.DismissAll (Beastmaster companion + tamed dinos)
  and NurseryService.Refresh (nursery pets go home); the companion stays away while IsDino. They
  come back with your Ranger body. (The dino's own Pack Call minions still work.)
- **Flying dinos (Pteranodon, Cinderwing) rewritten**: PlatformStand + LinearVelocity +
  AlignOrientation. WASD flies level relative to the camera (look clearly up/down + W to
  climb/dive), Space up, Ctrl down, Shift faster, let go = hover, banking into turns. Hold Ctrl near
  the ground to land (otherwise you skim it), or press Flight again. Flyers also take off with a
  second Space while in the air. Input comes from Humanoid.MoveDirection (this game has no
  PlayerModule), so keyboard / gamepad / touch all work.
- **Dino camera zoomed out**: DinoLarge/DinoSmall offsets raised, plus CameraController.DinoScale
  (big dinos up to 2x further, x1.25 while flying), pivot height scales too.

## v101 — Pet formation, pack cap, faster despawn, class change clears the pack
- **Formation:** `DinoService.allyThink` no longer uses `4 + GroupIndex*2` sideways (GroupIndex grew
  forever, so summons stood further and further out). Each ally of an owner now ranks itself by
  GroupIndex among the owner's live, non-scripted allies and takes a slot from `FOLLOW_SLOTS`
  (two at the shoulders, a row of three, then more rows), scaled by pet size; dino owners push the
  formation back by half their root size. Stop radius 4 → 2.5 studs.
- **PetService.SpawnTemporary(player, species, count, duration, damage, kind)**: kind is "Pack",
  "Tame" (default) or "Stampede". A new "Pack" call replaces the old pack (max = the ult's Count,
  e.g. 2 raptors), all temporary followers capped at 4 (oldest leave first), dead models pruned.
  Temp GroupIndex = 10 + a global spawn counter. `PetService.DismissTemporary(player)`.
- **Shorter:** Pack Leader 60 → 30 s, Beastmaster Pack Call 45 → 25 s, dino Pack Call 30 → 20 s,
  Compy Swarm 25 → 15 s.
- **Class change:** ClassService.Changed with a different ActiveClass than last time dismisses all
  temporary pets (pack + tames). Tested: ult x3 → still 2 raptors; switching class → 0 allies.

## v102 — Care package & satchel models, geysers on terraces, geyser-only rings, reload animation, scrappier small dinos
- **Supply drop (SupplyDropService.buildCrate):** framed olive crate with orange band, lid + handles,
  latches, skids, "SUPPLY / CHRONOS FIELD DROP" SurfaceGuis, beacon on an antenna; 8-panel striped
  parachute with cords. Whole model moves with PivotTo (sway + slow spin on the way down); on landing the
  canopy drifts down and fades (Debris). Pivot = invisible "Base" part on the ground; prompt still on
  "Crate". `SupplyDropService.BuildModel` exported for previews.
- **Death satchel (CargoService.dropSatchel):** raycast down (terrain + World/Map/Outpost) so it lies on
  the ground, aligned to the slope; canvas bag, leather flap/straps, brass buckles, pocket, bedroll,
  amber chunk; light + sparkles come off the bag (no floating ball).
- **Geysers (SkyCourseService.flattenPad):** each geyser gets a carved terrain terrace (air cone above,
  rock mound below, limestone top), then `SkyCourse.Reset()` after `task.wait(0.3)` (terrain edits reach
  raycasts a frame later) so Base = the real pad height. Crust/Mat discs thicker and on top of the pad.
- **Sky rings:** server builds Seg parts at Transparency 1. VehicleController `geyserFlight` is set by a
  geyser launch with a wingsuit and cleared on stopGlide (or if the suit never opens). Rings fade in only
  while `gliding and geyserFlight` (local Transparency, 0.75 when on cooldown), and checkRings only runs
  then. Tested: hidden on the ground, shown after the auto-open, gone 0.3 s after landing.
- **Reload animation:** WeaponService.Reload sets character `ReloadAt`/`ReloadTime` (cleared on equip).
  CombatController.reloadPose (all clients): gun rolls/tips, the Foregrip IK target walks the support
  hand grip -> mag well -> belt -> well -> slap -> grip; old mag drops (unanchored part, Debris 3 s), new
  mag rides in the left hand. Guns only (grapple hook never gets ReloadAt).
- **Small-dino fights (DinoService.skirmish):** non-boss, non-pet ground dinos with Size <= 6.5 and
  Damage > 0 weave in, pounce from <20 studs (one pack member at a time, respects AttackCooldown),
  dodge sideways when shot (55%, 2.2 s cd), hop back after a bite. Burst moves lock thinking via
  `MoveLockUntil`. Small dinos in a fight think every 0.1 s. Small territorial dinos also charge anyone
  within 70% of their sight. Packs take turns: tryAttack skips if a groupmate bit in the last 0.9 s.
  Gallimimus now kicks when cornered (Damage 6). Compys Damage 3 / Sight 55 / Territory 35. Pachy
  Damage 22 -> 12 for wild ones, `PlayerBite = 22` keeps the Dino Mode headbutt (DinoModeService uses
  `def.PlayerBite or def.Damage`).

## v103 - Cartoon map pass, Magma Fields, biome banners
- **Mount Cinder -> Magma Fields** (biome key stays `Cinder`). WorldShape: the cone + crater is gone; it is
  a nearly flat basalt plain (~33 + gentle fbm). `WorldShape.MagmaLava(x, z)` (0..1) = lava lake (r ~46,
  rock island in the middle) + 3 winding rivers (`MagmaRivers` angles, meander, rock-bridge gaps, taper)
  + 5 small pools (`MagmaPools`), never inside the camp. rawHeight flattens lava to `MagmaLevel` (26) -0.4,
  so lava sits ~7 studs under the rock. `IsLava` = MagmaLava > 0.5 (CrackedLava terrain still does the
  damage). Ground = Basalt (dark red, Materials Basalt Tint 0.35) with Ground ash patches.
- **Glowing lava surfaces:** WorldBuilder builds `World.Hazards.LavaSurface` neon parts (lake disc, pool
  discs, river segments) at `MagmaLevel + 2.8` (smooth terrain voxels sit ~2.5 above the math height).
  Look only: no collide/query/touch. Lake has an ember emitter. Glow lights follow the new lava.
- NOTE: screen_capture with a camera param shows far terrain LOD (shallow channels vanish); move
  `workspace.CurrentCamera` there first to check terrain detail in Edit.
- **No more overlapping props:** Kit spacing grid (`ResetSpacing`, `IsFree`, `Reserve`, `SpacedSpot`).
  Each VEGETATION entry is `{ builder, count, footprint }`; collectibles (logs, nodes, nests, vents) are
  now placed BEFORE plants and reserve their space; geyser pads are reserved too. Kit.Buildable refuses
  lava (and its rim).
- **New cartoon props (Flora):** GiantMushroom, BigFlower (Fernwood/Riverbend), LilyPads (on water,
  Riverbend + Mirelight), Driftwood, RiverStones, TarBubble, BoneArch, Hoodoo, MiniArch, GlowShroom
  (night glow, Bioluminescent tag), BasaltColumns, LavaVent (smoke), MagmaRock (glowing cracks),
  FloatingRock (Fracture). Squashed round shapes use `blob` (block + sphere SpecialMesh): Ball parts are
  always perfect spheres. Brighter terrain palette (WorldShape.MaterialColors). Ember Falls cliff is
  now stacked rocks. Landmark "Caldera Rim" renamed "Lava Lake Lookout" (id unchanged).
- **Biome banner (client/UI/BiomeBannerUI):** entering a biome pops a stone slab in the biome's map color
  at the top: emoji medallion, "NOW ENTERING", name, description (Biomes `Emoji` / `Description`). Waits
  for PH_Loaded, 0.8 s settle (no border flicker), same biome not repeated within 25 s, holds 3.6 s.

## v104 - Pickup feed with item pictures, cartoon HUD (wallet, clock, backpack)
- **Item picture sheet:** `tools/paint_item_icons.py` (Pillow) paints 32 item icons (8x4, 128 px) ->
  rbxassetid://112849884402555 = `Icons.ItemSheet`. Order in `Icons.ITEM_ORDER` (Credits, Amber, Fossil,
  Shard, every Loot material, XP, Egg, DNA, Sun/Moon/Dusk/BloodMoon/Dawn, Backpack, Heart, Ammo, Trophy,
  Unknown). `Icons.ItemImage(imageLabel, id)` sets the rect (aliases FossilShards->Shard, Fossils->Fossil,
  Day->Sun, Night->Moon; unknown ids show "Unknown"); `Icons.HasItem(id)`.
- **Pickup feed (client/UI/PickupFeedUI):** right side of the screen, one row PER item: stone slab in the
  item's colour, medallion with its picture, "+N Name", small subtitle ("In your backpack", "Crafting
  material"). Slides in, same item while visible merges (+N bounce), 3.4 s life, max 6, rare glow ring
  for Rare/Epic/Legendary. API `PickupFeedUI.Add(id, amount, subtitle?)`.
- **Routing:** Notify payloads with `Items = { {id, n}, ... }` go to the feed (NotifyUI). CargoService.Add
  sends Amber/Fossil/Shard items; LootService.AddMaterials sends materials. Currency rewards
  (NotifyUI.Chip / Reward) go to the feed too; the old flying chip is `NotifyUI.FlyChip`.
- **Cartoon helpers:** `Cartoon.Slab`, `Cartoon.ItemMedal`, `Cartoon.Text`.
- **HUD restyle:** wallet chips = tinted slab + item medallion + outlined text; PhaseUI dial = slab that
  recolours per phase (day blue, dawn green, dusk orange, night navy, blood moon red) with the phase
  picture and a fat bar (banner uses item pictures too, Dawn gets its own); backpack pill = leather slab,
  backpack medallion, amber picture + bar, fossil picture + count.
- NOTE: in Studio without API access there is no profile, so LootService.AddMaterials returns early; test
  the feed by firing Notify with `Items` directly.

## v105 - Gap filler: no more bare patches
- WorldBuilder `fillGaps` runs after the normal vegetation scatter (which samples a circle around each
  biome's centre and left the irregular outer parts bare: 30-60% of open 30x30 cells were empty).
  It walks the whole map on a 24-stud jittered grid; where nothing is reserved within 10 studs and the
  spot is buildable + clear of roads/camps, it plants a weighted pick from `FILLER[biome]` (trees, rocks,
  ferns, hoodoos, dead trees, basalt etc. per biome) using the same Kit spacing (no overlaps).
  Goes to `World.Vegetation.Filler`, seed 31337; count in Vegetation attribute `GapFill` (3132).
- Result: empty cells now ~1-10% per biome. Vegetation ~90k parts (was ~46k); StreamingEnabled (512)
  keeps the client load local. To thin it out, raise FILL_STEP / FILL_EMPTY.

## v106 - Thinner gap filler (less lag)
- `fillGaps` thinned: FILL_STEP 24 -> 34, FILL_EMPTY 10 -> 16, and FILLER weights moved from heavy props
  (CanopyTree ~55 parts, Cypress ~41, TreeFern ~22, BasaltColumns ~21, Bones ~30 removed) to light ones
  (rocks, cycads, ferns, dead trees). Filler: 1221 props / 11k parts (was 3132 / 44k). Vegetation total
  ~57k parts (v104 ~46k, v105 ~90k). Empty 30x30 cells now ~6-28% per biome (v104: 30-60%).

## v107 - Fishing
- **How it plays:** get a rod at a Fishing Hut, face water (or lava with a HEATPROOF rod) and press **B**
  (or tap FISH). The line casts out with a bobber; when a fish bites a big "HOOK IT!" pops up (click /
  Space / B / tap within 1.6 s). Then the **reel minigame**: hold to lift the green catch bar and keep the
  fish inside it until the meter fills (fish dart around more for rarer catches; the bar starts on the
  fish, 1.2 s grace, slow drain - tuned for kids). Win = catch card ("YOU CAUGHT ...") + pickup feed.
- **Catches** (Config/Fishing `Roll`): fish 72%, crafting materials 18%, junk 5%, sunken treasure 4%
  (Credits, sometimes Amber / Fossil Shards), night-boss materials 0.4%, and fishing-only guns:
  Rare **Reef Repeater** 0.5%, Legendary **Riptide Rifle** 0.1%, Mythic **Leviathan Railgun** 0.015%
  (a duplicate gun turns into Fossil Shards). Better rods (Luck) shift all of it toward rarer results.
- **Water fish:** Pebble Minnow, Mud Skipper, Spotted Gar, Bony Armorfish, Coelacanth, Glowgill Eel,
  Dunkleosteus, Titan Sturgeon (+ Soggy Boot junk). **Lava fish:** Ember Minnow, Cinder Eel, Magma Puffer,
  Obsidian Pike, Phoenix Koi (+ Melted Helmet). Fish go in a fish bucket (`data.Fishing.Fish`) and are
  sold at a hut for Credits (8 - 1600 each).
- **Materials:** Fish Bones, Shimmer Scales, River Pearls, Leviathan Scales (water), Molten Scales and
  Magma Pearls (lava). Used for rods and 3 new fishing armours in Crafting: Tidescale Vest (Rare),
  Magmafin Plate (Epic), Leviathan Scalemail (Legendary).
- **Rods** (Config/Fishing `Rods`): Reed (buy 250 CR) -> Bone -> Obsidian (HEATPROOF) -> Amber -> Leviathan,
  crafted at the hut from fishing materials + Credits. Each has Luck, faster bites and an easier reel.
- **Fishing Huts** (build/FishingBuilder, positions in `Fishing.Spots`): a big blue bait shop on stilts on
  the Riverbend bank (-594, 300) with a red/white striped roof, giant jumping-fish sign, rods on the wall,
  hanging fish, a long dock with buoys and a rowing boat; and a basalt LAVA FISHING hut on the lava river
  east of the lava lake (100, -864) with a stone jetty to the river edge. Counter = tag "FishingHut" +
  prompt "FishingShop" (E). Both show on the map and have a floating fishing icon you see from far away.
  WorldBuilder builds them (step "Fishing") and reserves their footprints; to rebuild only the huts run
  `require(game.ServerStorage.Build.FishingBuilder).Build(workspace.World)` (also clears plants there).
- **Shop** (client/UI/FishingShopUI): SELL FISH (per fish / SELL ALL), RODS (buy / craft / equip, with luck
  and gun odds), FISH LOG (all fish, uncaught ones as shadows). Closes when you walk away.
- **Code:** server/Services/FishingService (remote `Fishing`: Cast / Hook / Land / Lose / Stop / Buy / Craft /
  Equip / Sell; event `FishingEvent`: Bite / Escaped / Stopped; the server rolls the catch and checks reel
  time), client/UI/FishingUI (button, bite alert, minigame, catch card), PlayerPoseController (cast / wait /
  reel / catch poses, bobber, line beam, splashes), ItemModels (rods + 3 guns), tools/paint_fish_icons.py
  (fish sheet rbxassetid://99123570747680, `Icons.FishSheet`).
- **Admin panel (Testing tab -> FISHING):** give all rods, +3 of every fish, teleport to either hut.
## v108 - Utility bar + Backpack
- **Two quick bars.** Slots 1-5 = GUN bar (`data.Hotbar`, guns + melee), slots 6-10 = UTILITY bar
  (`data.UtilityBar`: heals, throwables, turrets, placeables, gadgets). An arrow button right of the
  bar (shows the other page's icon: UTILITY / GUNS) flips between them with a drop-and-bounce tween
  (`HUD.SetBarPage`, `State.BarPage`). Number keys, wheel and bumpers pick from the page you see.
- `Items.SlotItem / IsUtility / UtilityOrder / FillUtility`: the server keeps the bars tidy - non-weapons
  leave the gun bar, every owned utility item gets a utility slot (empty or used-up slot first).
  `WeaponService.RefreshBars` runs on ProfileLoaded and on `DataService.Replicated` (new signal) for
  Consumables / Gadgets / Weapons. Buying a consumable no longer touches the gun bar.
  New Shop action `SetUtilityBar` (anywhere). `EquipSlot` accepts 0-10.
- **Backpack** button left of the bar opens `UI/BackpackUI`: tabs GUNS / UTILITY / FISH / MATERIALS,
  grid of everything you own (pictures, counts, bar-slot badge), detail panel on the right.
  EQUIP puts a gun/utility item into its bar (first empty slot, else the slot you hold) and into your hands.
  Fish: SHOW OFF / PUT AWAY -> `Fishing:Flex(id)`.
- **Fish flex.** `Shared/Modules/FishModels` builds a 3D model of every fish (size by rarity, eels,
  puffer spikes, glowing lava fish); `ItemModels.Build` uses it for fish ids. Server `Flex` holsters
  and sets character attribute `FlexFish`; PlayerPoseController "Flex" pose holds it up high.
  Equipping anything, casting, or selling the last one clears it.
- `Cartoon.Icon` falls back to item/fish pictures for names that aren't UI icons.
## v109 - E flips the quick bar
- Pressing **E** swaps between the GUN and UTILITY bars (same as clicking the arrow), so you don't
  have to free the mouse. The arrow button wears a small "E" key badge.
- E is still the interact key and interact always wins: the flip is skipped while any E
  ProximityPrompt is showing (tracked via PromptShown/PromptHidden in HUD), while a sleeping dino can be
  captured (`State.CaptureAvailable`), in Dino Mode, in a vehicle, or with the tablet open.
- ControlsUI lists the new E use.
## v110 - Fishing fixes, water guns, simple equipping
- **Real water only.** `Fishing.ZoneAt` now raycasts the real terrain (Water / CrackedLava) instead
  of trusting the WorldShape maths alone - about a third of the old "water" samples were rock
  (Limestone) and some "lava" was Basalt crust, so you could cast onto dry ground.
- **Easier rare catches** (kid-friendly). Non-fish difficulty: Material 1.5, Treasure 2, Boss 3,
  GunRare 2.5, GunLegendary 3.2, GunMythic 3.8 (was up to 6.5). Reel minigame: difficulty above 3 is
  halved, bigger catch bar (min 20%), slower fish, gentler drain, 1.5 s grace, and the fish gets
  TIRED as the meter fills (slower, fewer darts). Gun odds up a bit: 0.6 / 0.15 / 0.03 %.
- **STOP FISHING** button (FishingUI `CancelFishing`) next to the pill while waiting / biting /
  reeling; the mouse is freed while you wait so you can click it (`FishingWait` mouse reason).
- **Fishing hut moved** off the Riverbend camp's east gate: River spot (-570, 356), Dock 40.
  FishingBuilder puts the floor just above the HIGHEST ground under the whole (scaled) deck + dock,
  buoys sit on the real water height, wider plant clearing. Rebuild: destroy World.Fishing, then
  `FishingBuilder.Build(workspace.World)`.
- **Water guns.** Reef Repeater / Riptide Rifle / Leviathan Railgun shoot water: `CombatFx`
  WATER_GUNS draws a glass jet + core, droplets, splash (and a ring for the railgun), blue muzzle
  flash, splash sounds (Audio). Rebalanced, all automatic: ~70 / ~160 / ~310 DPS (rarer = stronger).
- **Equipping made simple.**
  - New guns go straight into an empty gun-bar slot with a toast (WeaponService.RefreshBars tracks
    known weapons); full bar -> toast says to use the BAG.
  - `UI/Loadout.luau`: shared one-click Equip / Remove / SlotOf used by BackpackUI and GearApp.
  - GearApp rewritten: MY GUNS cards say EQUIP or "ON YOUR BAR - KEY n"; the bottom strip shows the
    gun bar with pictures and X buttons; click a slot to pick which one a new gun replaces
    ("SWAP INTO SLOT n"). No SAVE button - changes happen right away.
  - BAG detail says "On your GUN BAR - key n" / "Not on your bar yet", X to take a gun off.
  - Empty hot-bar slots say "+ ADD" and open the BAG on the right tab.

## v111 - UI layout pass (PC, phones, tablets)
Checked every screen with the Studio Device Simulator (1080p, 1366x768, iPhone 17 Pro, Galaxy A06,
iPad). Note: a playtest must START with the simulated device - Device.IsMobile() layouts lock in
at startup. AbsolutePosition is in the same below-topbar space for every ScreenGui.
- **Fishing (FishingUI.layout).** The FISH pill, STOP FISHING button and fishing message now stack
  straight up from the top of the HUD's bottom row, measured live: above the money strip on PC
  (it used to cover AMBER / CREDITS / FOSSILS), above the hotbar on phones, centred on the bar,
  scaled with the HUD. The reel panel sits just right of the crosshair on phones (off FIRE/JUMP).
- **Phone hotbar.** The hotbar slides left so the UTILITY arrow clears RELOAD / AIM / FIRE (it was
  hidden under RELOAD), never into the move stick.
- **Tutorial card.** Phones: right under the compass (it covered the compass and the day dial).
  PC: to the right of the MAP / SKILLS button column (it covered the MAP icon).
- **Toasts (NotifyUI).** Phones: just under the crosshair, smaller (they landed on the FISH pill).
- **Pickup feed.** Phones: top-right under the money strip, 3 rows max, smaller (it sat on the
  action buttons).
- **ADMIN tab** (owner only): top-right corner on PC (was on the CONTROLS card).

## v112 - Smaller phone UI (PC unchanged)
Measured on a Galaxy A06 (705x338 usable). Everything below only changes on phones/tablets.
- **Backpack pill (CargoUI)**: compact phone version, no title, bigger numbers, scale
  0.56 x clamp(h/340, 1, 1.6): 140x39 (was 256x66). Fixed the bump animation snapping it back to
  full size (`pillBase`). Full bag says "FULL! GO SELL" on phones.
- **Day dial (PhaseUI)**: UIScale 0.66 x clamp(h/340, 1, 1.5): 165x36 (was 254x56).
- **Touch buttons (MobileControls)**: ring scale clamp(h/400, 0.82, 1.4) (was h/381, min 0.9):
  FIRE 70, JUMP 54, small ones ~40. PHOTO / MAP / MENU pills 58x30 base (were 66x34).
- **HUD**: phone scale clamp(h/610, 0.54, 1) (was h/560, min 0.6); hotbar quickScale 0.67 so the
  slots keep their tap size.
- **Fishing**: FISH pill / STOP / message at 0.9 x HUD scale; bite alert + catch card pop to
  clamp(h/520, 0.62, 1) on phones (`popScale`).
- **Vehicle panel**: UIScale on phones; passengers' panel sits just above the loadout bar.

## v113 - Cooler loading screen + THE DEEP MINES (mining system)
- **Loading screen** (first/LoadingScreen.client.luau, tools/paint_logo.py): painted PRIMAL HOUR
  logo, sun-ray burst, floating embers, cinematic world flyby behind it, DEPLOY button, ranger tips.
- **The cave** (build/CaveBuilder.luau, Config/Mining.Cave): a ramp from the south edge of the
  Magma Fields (top at 48,33,-1012) down into a 28x10-cell seeded maze (Cell 32, floor y=12) inside
  the mountain, with braided loops, 5 domed chambers (biggest at the far end), stalactites, crystal
  veins, mushrooms, rails, timber supports, lanterns and a mine cart. TerrainBuilder.BuildAsync
  calls CaveBuilder.Carve() (fills the hollow mountain solid first), WorldBuilder builds World.Mines.
  Rebuild only the cave: `require(game.ServerStorage.Build.CaveBuilder).BuildAll()` (~8 s, Edit).
- **Ores** (Config/Mining.Ores): Ironstone (Common), Jade (Uncommon), Sapphire (Rare), Amethyst (Epic),
  Sunstone (Legendary), Voidcrystal (Mythic). Rarity follows walking depth (DepthBands, depth is the
  rank percentile of BFS distance). Each drops its own material (IronOre, JadeShard, Sapphire,
  Amethyst, Sunstone, VoidCrystal in Config/Loot, Mining=true) and respawns after a while.
- **Mining minigame** (client/UI/MiningUI.luau + server/Services/MiningService.luau): press Mine on a
  vein -> a stone arc meter on the right of the screen, needle ping-pongs; strike (click/tap/Space/
  STRIKE) in the glow. PERFECT = 2 dmg (+pick damage), GOOD = 1, MISS = 0 (glancing pose). Zone jumps
  after each strike. 3 PERFECTs in a row = +1 ore, all-PERFECT = FLAWLESS +1. Rarer ore = smaller
  zone, faster needle. Camera swings to a 3/4 view of the vein (CameraController.LookToward).
  Server validates tokens, strike gap (0.3 s), distance and pick Power ("Too hard!").
- **Pickaxes**: Stone (free) -> Iron (3500 CR) -> Sapphire / Amethyst / Sunstone / Voidbreaker (crafted
  from ore + Credits). Power gates which ores you can break; Luck multiplies crystal-weapon odds;
  Zone widens the sweet spot. New models in ItemModels (pickPoint/pickHaft/crystalPick).
- **Mining animation** (PlayerPoseController MINE_* poses): ready stance with breathing, overhead
  wind-up, two-handed bite, shudder, recoil; glance pose on MISS; sparks, ore chips, rock dust, flash.
- **Crystal weapons** (Config/Weapons, MineDrop): Geode Carbine (Rare), Prism Scatter (Epic),
  Sunstone Saber (Legendary), Voidheart Railgun (Mythic). Rare drop from veins (rarer ore = better
  odds, x pick Luck; duplicates -> Fossil Shards) OR forge them at the stand (expensive). Custom
  shots in CombatFx (crystalShot).
- **Pickaxe Stand** (client/UI/MiningShopUI.luau, "PickaxeStand" prompt by the cave mouth): tabs
  PICKAXES (buy/craft/equip), FORGE (crystal weapons), KITS (ore -> fence posts, flashbangs,
  syringes, adrenaline, turrets), SELL ORE.
- **Mining armour** (Config/Loot, Tier "Mining"): Ironclad Vest, Jadeguard Plate, Geode Cuirass,
  Sunforged Mail, Voidcrystal Aegis - craft them from ore instead of dino loot.
- **Cave dinos** (Config/Dinos, Cave=true): Gloomstalker (pale eyeless raptor pack, glowing eyes)
  and Crystalback Geodon (armoured quad with glowing gem spikes, drops ore on kill via
  HuntService.Killed in MiningService). DinoService: caveGround() floor raycast, terrain walls in
  steer(), pathfinding round maze corners, wander between "CaveSpawn" points, spawnCaveNear()
  replaces surface spawns while a player is Mining.InCave (max ~5 nearby).
- **Atmosphere**: LightingController blends a CAVE preset (violet ambient, short fog, strong bloom,
  no rain/ash/fireflies, no lava tint) while the camera is in the cave; CaveController gives every
  Ranger in the cave a headlamp SpotLight + soft glow.
- **Icons**: tools/paint_mine_icons.py -> Icons.MineSheet (ores, picks, crystal weapons, kits, armour).
- **Debug**: DebugCommand "GivePickaxe" (default VoidPick).
## v114 - Tools in hand, six biome caves, cave dinos with powers, focus mode
- **Equip to mine / fish**: the Pickaxe and the Fishing Rod are utility-bar TOOLS now (Gadgets.Tool,
  forced onto the bar once via data.ToolsOnBar). Mining (ore + amber) needs Equipped == "Pickaxe",
  fishing needs "FishingRod" (server checks; "Take out your PICKAXE first!"). Click / tap with the
  tool out = use it (CombatController -> State "ToolUse"; MiningUI mines the vein you face within
  11 studs, FishingUI casts). The held model is your chosen pick / rod (WeaponService.ToolModelId,
  character attribute ToolModel). CombatController no longer stows the tool when Action becomes
  Mining / Fishing (that bug ended the session with "You put your pickaxe away").
- **Two-handed grips + smoother animation** (PlayerPoseController): TOOL_GRIPS per type (Pick/Rod),
  a local left-hand IKControl "PHP_LeftGrip" (not "PH_" so gun code leaves it alone), a Carry pose
  while the tool is out, and per-joint exponential smoothing (rig.Smooth) so poses blend instead
  of snapping.
- **Focus mode** (client/UI/Focus.luau): Focus.Enter(key, keep) fades every other ScreenGui out
  (0.32 s smooth), Exit fades them back. Used by mining (keeps PH_Mining) and the fishing reel
  (keeps PH_Fishing), on PC and mobile. Toasts / damage FX / downed screen always stay.
- **Six caves** (Config/Mining.Caves, one in each biome's mountain): Mossy Hollow (Fernwood),
  Drowned Grotto (Riverbend), Bonepit Caverns (TarPits), Rust Vaults (Redstone), Glowroot Caverns
  (Mirelight), Magma Depths (Cinder, biggest: 20x9 cells, 5 chambers, richest bands - Voidcrystal
  up to 50%). Mining.CaveAt(p) / CaveById. Wider tunnels (Cell 40, Width 24, Height 28), braided
  maze (0.7) + extra openings so it's loops, not one path. Each cave has its own theme (wall /
  floor material, decor: moss, water pools, bones + tar, rust + carts, roots, lava), light colour
  (LightingController tints the CAVE preset with cave.Ambient) and a Pickaxe Stand at the mouth.
  Build: require(ServerStorage.Build.CaveBuilder).BuildAll() (Carve + Build); parts only: .Build(workspace.World).
- **New ore models** (CaveBuilder oreNode): iron boulder with nuggets + glowing seams, jade pebbles,
  open amethyst geode, sapphire / sun / void crystal clusters; Sunstone + Void have a floating heart
  with a halo (and orbiting shards for Void) that bob and spin (CaveController, tag "OreFloat").
  Sparkle "Glint" emitters. Veins snap to the real terrain floor (raycast).
- **Cave dinos per cave** (cave.Dinos weights, MinDepth): new Grottosuchus (pale cave croc, tail
  slap), Tarclaw (tar-spitting raptor pack), Rubyhorn (ruby-horned quad, roar), Glowmaw (lantern
  lure hunter), Emberfang (Magma raptors: FireSpit lob + burning puddle, Pounce leap) and Magmajaw
  (Magma Mutant: fire Breath + Eruption lava stomp). New wild abilities in DinoService.useAbilities:
  FireSpit, Pounce, Eruption; Spit can carry a Color (tar). Geodon got a Stomp.
  All 8 cave dinos are playable with the serum (DinoMode.Abilities + Gene Lab ORDER).
- **No x-ray nametags**: DinoClient hides a dino's tag/health bar when a wall or rock is between you
  and it (two raycasts per 0.15 s; pinged dinos still show).
- **Stand fixes**: Cartoon.Decorate overlay is Interactable=false; action buttons can't get stuck if a
  call errors; Forge rows show real damage; stand message points to every cave.
- Note: Studio's device simulator gives a 1x1 viewport while the Studio window is minimized, so the
  phone layout was checked from code (panel scales with screen height, tap anywhere strikes).
## v115 - Cave polish: guardians, map, sounds, pouch, headlamps, streaks
- **Softer Magma arrival** (DinoService): 25 s of calm after you walk into any cave, no spawns in the
  entrance tunnel (ENTRANCE_SAFE 110), spawn points 75+ studs away. Cave dinos roar ("Spotted") when
  they first see you and hold 1.6 s before charging. Emberfangs toned down (speed, damage, pairs).
- **E at the Pickaxe Stand** always opens the stand (MiningShopUI fallback + State.InteractNear, so
  HUD's E no longer flips the Guns/Utility bar there).
- **Vein target**: holding the pickaxe, the vein a click would mine gets an outline + "CLICK: MINE X" tag.
- **Cave map** (new UI/CaveMapUI): minimap in every cave, top left. Tunnels fill in as you explore,
  ore you've seen = coloured dots, EXIT marked, star = the Elder's lair. Deeper = up. Built from the
  cave folder attributes Map / EntranceI / LairCenter (CaveBuilder; needs a parts rebuild).
- **Cave discovery**: first time in a cave = "CAVE DISCOVERED!" banner + Credits (cave.Find), stored in
  data.Mining.Found (ExplorationService). The world map shows all 6 caves (grey "?" until found).
- **Cave guardians** (MiningService): an Elder (big version of the cave's dino, cave.Guardian) wakes in
  the deepest chamber when someone is in its cave. Everyone who hurt it gets Credits, rare ore and the
  cave's trophy (data.Mining.Trophies, TROPHY WON card + server announce). Back after 10 min.
  Model attributes Guardian / DisplayName (not "Boss", so night-boss code ignores it).
- **Cave sounds** (Config.Audio.Caves, AudioController): drip trickle / bubbling lava beds per cave plus
  random drips or timber creaks; birds, insects and rain fade out underground.
- **Ore pouch**: mined ore goes into data.Mining.Pouch (cap by Mining.Pouches level, 30-250). Walk up to
  any Pickaxe Stand to empty it into your materials. Full pouch = can't start a vein.
- **Stand GEAR tab**: upgrade pouch + headlamp (Mining.Headlamps: range / angle / brightness, read by
  CaveController from the character attribute "Headlamp"), Auto-sell toggle (Ironstone + Jade sold on
  deposit), and the cave trophy list.
- **Perfect streak**: PERFECT strikes in a row across veins; every 5 = +1 ore on the next vein (max +4).
  Badge above the mining panel; any non-perfect strike or 40 s idle resets it.
- Tested in Studio: discovery payout, Elder spawn + kill reward, pouch fill + deposit, upgrades,
  streak, cave sounds, map. Still needs a real-phone check (Studio's simulator can't run here).
## v116 - Caves, round two: lifts, Hall of Elders, blooms, quests, pet sniffing
- **Cave map remembers**: explored cells are saved per cave (data.Mining.Explored, "0"/"1" per cell,
  MiningService player loop) and merged into the map by CaveMapUI. Teammates in the same cave show as
  green dots.
- **Elders scale + leash**: +60% health per extra Ranger in the cave (Mining.GuardianPerPlayer; only goes
  up). Dragged more than LairRadius + 45 from its chamber, it teleports home, heals and roars.
- **Deep Lift**: reaching an Elder's chamber unlocks that cave's lift (data.Mining.Lift, banner). A lift
  platform is built at runtime on the nearest tunnel cell outside the chamber (prompt "Ride up to the
  surface" -> the stand). Ride down from the stand's GEAR tab (Mining action "Lift").
- **Trophies on show**: "★ N ELDER TROPHIES" badge over your head (server BillboardGui, player attribute
  Trophies). Hall of Elders in the outpost yard (Mining.Hall.Center, between the Garage and Time Gate,
  built at server start): one pedestal per Elder; your own trophies glow (CaveController, tag EldersTrophy).
- **Cave contracts** (Config.Quests DailyPool): mine 8 veins, 3 Sapphire, 2 Amethyst, 25 PERFECT strikes,
  beat an Elder, discover a cave. QuestService matches def.Ore; MiningService.Perfect / GuardianBeaten signals.
- **Crystal Bloom** (Mining.Bloom): every 15-25 min one cave blooms for 4 min: all its veins regrow at
  once, +1 ore per vein, 4x faster regrowth. Server announce + feed, "BLOOM! m:ss" on the cave map, the
  cave pulses on the world map. ReplicatedStorage attributes BloomCave / BloomUntil.
  MiningService.StartBloom(caveId) to trigger one by hand.
- **Pets help mine**: a pet out with you in a cave = +15 pouch space (Mining.PetPouch) and every 25 s it
  sniffs the nearest Rare+ vein within 140 studs: sparkly beam from the pet to it + it shows on your map.
- **Perf**: MiningUI vein targeting and the cave map only look at the current cave's veins (cached index)
  instead of scanning every ore node several times a second.
- Tested in Studio: lifts built in all 6 caves, ride down, Elder kill -> badge + glowing hall gem, bloom
  timer, saved map. Still needs a real-phone check.
## v117 - Polish pass: animation, models, effects, lighting, sound
- **Dino life** (DinoClient): idle breathing/tail sway/head looks, wind-up lean before bites and
  abilities (server AttackSlowAt, 0.45 s bite), death sink + fade, sparkle on capture.
- **Player poses** (PlayerPoseController): pickaxe follow-through (MINE_FOLLOW), a hop on PERFECT strikes,
  cheers driven by character attributes CheerKind/CheerAt: "Break" (vein dug out, MiningService),
  "Trophy" (Elder beaten), "Level" (ProgressionService level-up). 1.5 s, skipped in vehicles.
- **Elder entrance** (new client/Controllers/ElderFx.luau): first time per session you walk into a living
  Elder's lair -> 3.4 s camera shot (CameraController.PlayShot, picks a clear angle by raycast, keeps
  out of the centre crystal), roar + shake, letterbox name card "GUARDIAN OF <cave>". Server freezes the
  Elder meanwhile: MiningService lairEntryLoop sets "WakingUntil" (DinoService treats it like a stun).
  PlayShot has a watchdog so a death mid-shot can't leave the camera stuck.
- **Elder looks** (ElderFx): crown spikes, scars, glowing chevron markings, sparkle aura + light.
  Tag reads "★ NAME ★  CAVE ELDER". Cave dinos: eye lights, pulsing GlowCracks/crystals; DinoBuilder has
  jagged cracks + spine vein and a new Shards look (Gloomstalker, Grottosuchus, Glowmaw).
- **Cave decor** (CaveBuilder, separate drng = Seed+117 so ore layouts are unchanged): stalactites,
  mushrooms (Water/Bones/Rust caves), miner camps in dead ends (max 2/cave), chamber crystal clusters,
  bones in lairs. Rebuilt in the place.
- **Hall of Elders**: compact 32-wide hall with columns, torches, lintel, gold keystone, red ★ banners,
  rotated 90° to face the yard.
- **Impact FX** (new client/Controllers/ImpactFx.luau): hit sparks + camera shake scaled to damage
  (more on kills); per footstep (SfxController.OnStep) water splash rings + sound, footprints on
  Mud/Sand/Snow (three-toed for big dinos, fade after 6 s, max 90), dust puffs when sprinting.
- **Mining FX** (MiningUI): shockwave ring and gems that fly to you on crystal shatter.
- **Lighting** (LightingController ATMOS per biome): Fernwood/Riverbend god rays (sun rays + soft beam
  panels facing the camera), more fireflies at night in forests/swamp, Mirelight ground fog,
  Cinder + Magma Depths heat haze.
- **Sound** (SfxController, Audio GrassSteps/StoneSteps/WoodSteps): footsteps by surface, distant biome
  dino calls (more often at night, not in caves/cutscenes), varied UI click pitch + hover tick.
- CaveMapUI banners queue up and wait for cutscenes instead of stacking.
- Tested in Studio: Elder intro (head on screen, name card, Elder held), mining cheer, Hall, forest
  beams, swamp fog, heat haze, mud footprints. Still needs a real-phone check.
## v118 - Darker caves, echo map, cave mood, no floating rock, harpoon + Elder intro fixes
- **Sun beams removed** (LightingController): the v117 light-shaft panels and the forest SunRays boost are gone.
- **Darker caves**: cave ambient is now ~20% of the cave's colour (CAVE_DIM), no sun brightness, no
  exposure boost. The Atmosphere is taken out underground (it is lit by the sky and glowed blue in the
  tunnels) and plain black distance fog (20-160 studs) is used instead. The headlamp is what you see by;
  crystals, veins, mushrooms and lanterns are the bright spots.
- **No floating rock** (CaveBuilder): roofs/walls are carved lumpy, so hanging decor now raycasts the
  terrain (roofAt / floorAt helpers, wall raycast for wall crystals). Floating decor went 1376 -> 1 in
  the check. Ore layout unchanged (same rng calls). Cave parts rebuilt in the place.
- **New cave map** (CaveMapUI): round "echo map" that scrolls with you (you stay in the middle, arrow =
  where you look). Tunnels are dark stone with a glow edge in the cave's crystal colour, chambers are
  blobs, the Elder lair is red. Lair star and EXIT pins stick to the rim when off the map. Depth gauge
  under it ("DEPTH 40%" -> "ELDER'S LAIR"). CanvasGroup clips the round shape.
- **Cave mood** (AudioController + Config.Audio): every cave plays its own slow, uneasy music
  (Music.Caves / Music.Cave, CaveVolume 0.22), a deep "Hollow Rumble" drone under everything, and
  extra accents now and then (far rumble, falling rocks, a distant pitched-down growl, eerie presence).
  Inside a living Elder's lair the boss track takes over. No dusk siren / nightfall horn underground.
- **Elder intro safety**: when the intro starts the player gets SafeUntil (intro + 0.6 s; DinoService
  damagePlayer and DamageService.Apply both skip) and every dino within 160 studs gets WakingUntil too.
  Tested: chased by 3 cave dinos, no damage after the intro began, all 3 froze.
- **Harpoon fixed** (WeaponService): the line is a Beam now, not a RopeConstraint. The old attachment
  was given its WorldPosition before being parented (so it sat far away) and the physics rope yanked
  players across the map. Small dinos (Size <= 6, not Elders, not players) are dragged in by the server
  while you hold [G]; big ones just hold the line ("Too big to reel in!"). Hit a wall/cliff: the client
  pulls you there with a capped LinearVelocity (CombatController.pullToTether, character attribute
  TetherAt). The line snaps past 140 studs or when the dino dies. Tested: small dino 28 -> 5 studs with
  the player not moving, big dino no movement, wall pull 48 studs in 2.2 s (max ~51 studs/s).
## v119 - VFX overhaul: original sprite sheets, one Vfx library, every effect redone
- **Original sprites**: `tools/vfx_textures.py` draws all VFX sprites (PNGs in `assets/vfx`: glow, flare,
  spark, star, impact, rings, smoke/fire/flame/explosion flipbooks (Grid4x4), muzzle/debris/shards/
  splash/leaf (Grid2x2), slash/tracer/trail/pillar/lightning beams, droplet, plus, swirl, crack,
  scorch, claw, bubble, orb, wisp). Uploaded to Roblox; ids in `shared/Config/VfxTextures.luau`.
  No more Roblox stock particle textures (`rbxasset://textures/particles/...`) anywhere in src.
- **client/Controllers/Vfx.luau** = the one effects library. Presets (Emit/Loop by name with Color/
  Scale/Size/Speed/Spread/Props), and ready-made effects: Hit, Muzzle, Tracer, Explosion, FireJet,
  Smoke (multi-puff cloud over the whole radius), FireArea (tall tongues + wide low licks, scorch/glow/
  crack decals, flickering light), Heal, LevelUp, Capture, Shatter, Chip, Splash, Dust, Stomp, Burst,
  Shockwave, Lightning, Projectile, Sparkle, ClawSwipe, Slash, Decal, Trail, Light. FlameSize/
  FlameSquash give every flame its own height/width. Distance LOD + quality scaling (mobile 0.8).
- **shared/Modules/VfxEmitters.luau** = server-safe looping emitters (Fire, Smoke, Embers, Sparkle,
  Sparks, Motes, Glow, Fade) used by campfires, torches, flares, wrecks, supply beacons, cargo.
- **Rewired**: CombatFx (muzzles, tracers, impacts, eruption = FireJet, vent hiss, ash cloud, patches,
  tar, encase, supply-drop landing dust ring), ImpactFx, MeleeAnim trails, BossFx (telegraph rings,
  blasts, fire/toxic pools, shockwaves, boulders), DinoClient (claw/tail/headbutt swipes, auras, spit,
  fire breath cone, stomps, roars, charges, level-up, capture, death dust), UltimateController (heal
  dome, sleep mist, inferno = dense ring of varied flames + smoke, rewind), UltimateUI (level-up/pet
  pillars), MiningUI + AmberUI (strike chips, crystal shatter, glassy physical chips that shrink away),
  PlayerPoseController (pick strike sparks, shovel dirt, fishing splashes incl. lava embers, glider wind
  wisps), VehicleController (glide landing dust ring / splash), LightingController (rain streaks, ash
  flakes, glow fireflies/biome motes, flipbook fog + heat haze), ElderFx motes, CaveController pet
  sniff trail. Server: Weapon flare, Hazard vents, Vehicle wrecks, SupplyDrop beacon, Mining torches,
  Cargo, SkyCourse, DamageService patches; builders (camps, outposts, nodes, caves, flora, world).
- **Graphics-quality finding**: Studio on Automatic runs at a low level that thins particles a lot, so
  effects looked weak in tests. Test VFX with `settings().Rendering.QualityLevel = Level21`, then put
  it back to Automatic (done).
- Tested at Level21 with frozen-frame screenshots: eruption fire column, supply-drop dust ring, ash
  cloud, fire/toxic boss pools, boss blast, fire breath cone, acid spit, ore + amber shatter, heal
  zone, inferno ring, campfire, torch. No script errors on boot. Not yet checked on a real phone.

## v120 - Blocky restyle: Blender pipeline + first test area (waiting for owner approval)
- Plan + every owner decision for the restyle: `PrimalHour/RESTYLE_PLAN.md` (read it before restyle work).
- **Blender -> Roblox pipeline** (no API key; Studio MCP `open_cloud_invoke` uploads .glb from
  `PrimalHour/exports`): `tools/blender/voxel_kit.py` (box builder with hidden-face culling, real
  hexagonal studs on exposed top faces, float vertex colours, glTF export + bbox manifest),
  `fernwood_kit.py`, `dino_kit.py`, `manifest_to_luau.py`, `rig_to_luau.py`. Vertex colours must be a
  FLOAT_COLOR layer of sRGB values and the MeshPart.Color white, or they come out nearly black.
- **src/build/Voxel/**: `VoxelKit` (stud blocks, greedy merge, noise helpers), `PropKit` (installs an
  imported kit into `ServerStorage.PropKits.<Kit>`, places props, adds trunk colliders), `DinoRig`
  (imported dino -> rigged template in `ReplicatedStorage.DinoModels`), `Kits/Fernwood` and
  `Rigs/Parasaurolophus` (generated data), `TestArea` (the test piece of Fernwood).
- **DinoBuilder.Build** now clones `ReplicatedStorage.DinoModels.<Species>` when it exists (scaled to
  the dino's size, same motor names/Zone attributes so DinoClient animates it as before); otherwise
  the old procedural build.
- **Test area** `workspace.RestyleTest` at x -1900 (off the live map): flat stud grass with calm patches,
  path, stream + stepped waterfall, tiered cliff, stairs, arched bridge, 29 Blender props, glowing
  mushrooms, a herd of 3 blocky Parasaurolophus. Checked by day and night (lighting untouched) and in a
  playtest (spawned dino animates and dies correctly, no errors).
- Assets: Fernwood kit 137241538780005, Parasaurolophus 88650648979536.
- Heads-up: when this session resumed, every synced script and the dino template were missing from
  the place (cause unknown). Re-synced from the repo (188 scripts) and re-rigged from the asset.
  If scripts ever go missing again, just run the sync.
- To fix next: cliff tiers too even, pale Glass water from above, and the density (~1,500 blocks +
  300 props for 160x160) must be thinned out for the full map.
## v121 - Blocky restyle: the whole valley is stud blocks + Fernwood done
- **New ground** (`src/build/Voxel/Ground.luau`): the smooth terrain is gone. The valley is Plastic stud
  blocks in `workspace.Landscape` (100 chunk folders), built from `WorldShape` (now a 4-stud cell grid
  with whole-stud heights: `WorldShape.CellAt(x, z)` -> {H, Kind, Biome, Water, Edge, Tier}).
  Caps 2 studs thick, cliff faces ("skirts") in colour bands, greedy-merged. ~46k blocks (first try was
  142k; walls are now decided on a 16-stud grid and capped at 10 terraces, features on 8/16-stud grids,
  colour patches on 16-stud grids).
- Every biome is mostly flat at its own level (`WorldShape.Level`), separated by **water channels** along
  the biome borders, with a low ledge + 1-stud steps out of the water. Valley walls = 12-stud terraces,
  cave spurs behind each mine mouth, flat pads under the outpost, camps, landmarks and cave mouths.
- Terrain now only holds INVISIBLE water (swimming, fishing, airboat) + the cave mazes. The water you
  see is see-through slabs at SeaLevel 18; waterfalls where a channel meets a wall.
- Biome features: Magma lava = Neon blocks (lake + rivers), Candy (TarPits) = melted chocolate pits that
  slow you (WorldShape.IsTar), Toy (Redstone) = towers of 16x16 toy blocks (one muted colour each, two
  shades), Ice Age (Mirelight) = walkable frozen lakes, Riverbend = reedy ponds.
- **Bridges** (`Voxel/Network.luau` finds them, `Voxel/Bridges.luau` builds them): 12 bridges (10 over
  biome borders, 2 over the river), styled like the biome you walk INTO: wood, candy-cane, toy brick,
  ice (icicles), basalt (lava lanterns). They are in `Landscape.Bridges` so ground raycasts see them.
  Network also lays the **dirt trails** (per-biome tree over camp, landmarks, cave mouth, bridge ends,
  outpost gate) that the ground paints and the props keep clear of.
- **Fernwood is finished**: `Voxel/Scatter.luau` places the Blender kit over the whole biome (~3.7k
  props: groves + open meadows, 2 giant hero trees, ferns/grass/flowers denser along trails, boulders at
  cliff feet and banks, glowing mushrooms at the wall foot). Old Fernwood Flora removed (~20k parts ->
  4.2k). The other biomes still have their old Flora until their own passes.
- Gameplay hooks: `GroundFilter` (Terrain + Landscape) for dinos, items, supply drops, ultimates, VFX,
  cargo, sky course; lava hazard = Neon floor + WorldShape.IsLava; chocolate slow = SmoothPlastic +
  IsTar; footstep sounds pick grass/snow/basalt by cell; resource nodes stand upright on blocks;
  Kit.Buildable rejects water/lava/chocolate/ice/walls.
- Build order (Edit mode): `TerrainBuilder.BuildAsync()` -> `Voxel.Ground.BuildAsync()` ->
  `Voxel.Bridges.Build()` -> `WorldBuilder.BuildAsync()` (~3 min total).
- Checked: screenshots of Fernwood, every bridge style, a cave mouth, Magma, Toy; playtest: spawn at the
  outpost, walking on blocks, river swimming, lava damage, chocolate slow (7.7 speed), dinos standing on
  the ground, no script errors. Not checked yet: vehicles on the new water, every cave from inside.
- Next passes (one biome at a time): Riverbend, Candy, Toy, Ice Age (themed lighting + kits + dinos),
  Magma, Fracture, the Outpost remodel, blocky caves.

## v122 - Candy Land, Toy Box, Ice Age: renamed, rebuilt from blocks, themed dinos
Owner feedback: old titles still showing, old parts in the new biomes, Candy looked like tar pits,
remodel the dinos to fit their biome. Internal keys stay TarPits / Redstone / Mirelight.
- **Names**: Candy Land / Toy Box / Ice Age everywhere players read them (debug camp + TP labels, the
  survey quest note). Caves: GUMDROP CAVERNS (BonepitCaverns), TOY CHEST VAULTS (RustVaults),
  FROSTBITE CAVERNS (GlowrootCaverns) in `Config/Mining` (Ids unchanged) + the cave dino descriptions.
- **Candy Land really is candy now**: pink frosting ground, milk-chocolate pools (`Palettes` TarPits
  Special (176,104,56)/(164,96,52), `Ground` refl 0.03 on chocolate so the sky no longer greys it),
  lollipop / cotton-candy trees, gingerbread houses, peppermint camp.
- **No old parts in the fantasy biomes** - `src/build/Voxel/FantasyObjects.luau` (new):
  * block versions of the gameplay objects, same names / tags / attributes / prompts as the originals:
    amber deposit (chocolate pile + caramel / toy blocks / frosted stone + snow cap, stepped glass
    crystals, mosquito chunk), fossil dig (biscuit / sandbox / packed-snow pit, blocky bones, candy-cane
    / crayon / post stakes), field-log recorder, nest (cookie / toy blocks / snow, block eggs).
    `NodeBuilder` and `WorldBuilder` call them when `FantasyObjects.Theme(biome)` is set.
  * `FantasyObjects.Restyle(model, theme)`: wood / stone / metal / cloth and round parts -> studded
    theme blocks (used on cave stands and mouths).
  * Camps (`CampBuilder` themed pass): every part is a block, no metal left (locker, armory + trader
    terminals, flag pole -> painted blocks).
  * Landmarks: Toy Train track fits its pad and lies level; outpost sign, candy spoon and toy-castle
    nest sticks are studded blocks.
  * Survey: no Metal / Slate / Wood / Grass etc. left on the fantasy surface (only 4 leaves of one
    Riverbend tree that hangs over the border).
- **Themed cave entrances** (`CaveBuilder.lineEntrance`, fantasy biomes only): the open cut is walled
  with courses of the biome's blocks up to the ground, a block facade over the opening, the first ~40
  studs of tunnel lined (walls, plank roof, floor), hanging cliff faces carried down to the floor, and
  every rock voxel left at the surface around the mouth replaced by a block. They live in
  `workspace.Landscape.CaveEntrances.<cave id>` so ground raycasts see them. Step 1 of `carveCave` now
  keeps the cave rock a cell back from every cliff face (smooth rock bulged ~1 stud through the hollow
  block cliffs as a grey coat - this was in every cave, not just the fantasy ones).
- **Fantasy cave interiors** (still smooth terrain, but no longer the old rock): `CaveBuilder` THEMES give
  them plain, untextured materials nothing else uses, coloured in `ApplyColors`: Gumdrop Caverns =
  pink Cobblestone (236,158,196), Toy Chest Vaults = plastic-blue Glacier (84,136,214), Frostbite
  Caverns = Ice (176,214,240); all three floor in white Snow. The crystal veins of every cave moved
  from Glacier to Ice; Drowned Grotto / Magma Depths floors are Slate / Basalt (Cobblestone is Candy's
  now). Asphalt was ruled out: terrain Asphalt is tar (MovementController slows you on it).
  End of `buildCave`: in the fantasy caves every old-style prop inside (timbers, carts, ore rocks,
  stalactites, bones, miner camps) goes through `FantasyObjects.Restyle`, and the Bonepit tar puddles
  become dark chocolate. Applied in place this time (ReplaceMaterial per cave box + Restyle), so no
  terrain rebuild was needed. Note: Studio meshes far terrain lazily after a big ReplaceMaterial, so a
  screen capture can show a cave with no rock; park `workspace.CurrentCamera` there a few seconds first.
  Truly blocky cave interiors are still their own phase.
- **Themed look, fantasy biomes only** (the owner's 'themed lighting for new biomes'; every other biome's
  lighting untouched): Config/Biomes Look / MapColor / Weather for Candy (pink sugary glow, Sugar
  particles), Toy (clean playroom light, Confetti) and Ice Age (cold blue light, Snowflakes, weather
  Snow 60 / Clear 40 instead of swamp fog); DayNight weather "Snow" + a snowfall emitter in
  LightingController (swamp fog removed from Mirelight, fewer fireflies in the three). Candy's methane
  vents erupt as soda (HazardService / CombatFx Soda flag).
- **Themed dinos** (18 new models, 6 species per biome):
  * Blender: `tools/blender/themed_dinos.py` (parametric generator: Gummy candy dinos with frosting,
    candy-cane horns, licorice; Toy dinos as painted toys with wind-up keys; Woolly Ice dinos with
    chunky fur, coats, ruffs, ice sails), `contact_sheet.py` (one render per species, tiled),
    `themed_rigs_to_luau.py` (rig json -> one Rigs module per species).
  * Assets: Candy 116459127389393, Toy 85732375261692, Ice 99050235761165 -> templates
    `ReplicatedStorage.DinoModels.<Theme>_<Species>` (rigged by `DinoRig.Rig(name, imported, keep)`;
    look per theme: Candy glossy, Toy smooth, Ice matte; Glow parts take GlowColor).
  * `DinoBuilder.Build(species, size, theme)` uses the themed template when there is one;
    `DinoService` picks the theme from the biome it spawns in (not pets, not cave dinos) and names them
    "Gummy ..." / "Toy ..." / "Woolly ...".
  * Animations (`DinoClient`, by the Theme attribute): Candy hop, idle bounce and jelly jiggle; Toy
    stepped clicky waddle + spinning wind-up key; Ice slow lumbering roll, idle shiver and frosty breath.
- Checked: 29 screenshots in `PrimalHour/screenshots/v122` (every fantasy biome: aerial, camp,
  landmarks, nodes, nests, cave mouth + inside, dino lineup; one normal cave); terrain + world rebuild
  runs clean. The dino lineup was a photo-only showcase (`workspace.ThemedLineup`, removed before
  saving). Not checked yet: a playtest of themed dino spawns / animations.
- Studio crashed once mid-session (new studio id); Team Create kept everything.

## v123 - Map feedback: wide water, giant gateways, roads, block forests, biome air, blizzard, biome effects
The owner liked the map but asked for: a real jungle (can't see over the trees, not copy-pasted), room to
drive, much more water between the biomes with big bridges and a giant decoration showing the biome
across, a car trail joining every biome to the bridges, Magma-style lighting in every biome, an Ice Age
blizzard, and a themed effect per biome (geysers didn't fit). The Outpost restyle comes after the map.
- **Wider water** (`WorldShape` channelHalfWidth): border channels ~30 studs half-width (narrowing to 10
  only near cave mouths). Terrain + ground + bridges rebuilt. AshShelter moved to (-230, -800).
- **Big bridges + gateways** (`Voxel/Bridges`, new `Voxel/Gateways`): decks 22 studs wide
  (`Network.BridgeHalf` 11) with kerbs, stringers, an arch, piers, rails and lamp posts. Each border
  bridge end gets a GIANT gateway in the style of the biome you are walking into (Fernwood trunk arch,
  Riverbend stone + leaping fish, Candy canes + giant lollipops, Toy blocks + rockets + letter blocks, Ice
  pillars + giant neon snowflake, Magma basalt + braziers + smoking volcano), 28 studs tall, with a board:
  the biome's name on the inside, "TO <other biome>" on the outside.
- **Road network** (`Voxel/Network` roads): Dijkstra over a 8-stud grid per biome from every bridge end
  (and the Outpost gate) to the biome camp, straightened and smoothed, avoiding water / walls / lava /
  tar / landmarks / camps / geyser pads. 23 roads, 0 unreached. `Network.RoadDist` paints the ground
  (`Voxel/Ground`, per-biome Road + Kerb colours in `Palettes`), and every prop / tree keeps clear of it.
- **Block trees** (new `Voxel/BlockTrees`): procedural trees grown from studded blocks, every one
  different (height, lean, branches, canopy blobs, colours): Jungle + Palm (Fernwood), Willow / Cypress /
  Palm (Riverbend), Gumdrop / Cotton-cloud / Swirl (Candy), Brick / Toy-ball (Toy), Frost pine / Crystal
  (Ice), Charred (Magma). Groves (noise patches) with clearings, mostly mid-size with a few giants,
  trunks solid, leaves walk-through. ~375 trees. Kit trees in `Voxel/Scatter` got random scale / yaw /
  grove tints and road clearance; old Flora CanopyTree / Araucaria / DeadTree removed.
- **Biome air** (`Config/Biomes` Look): every biome now has thick coloured air like the Magma Fields
  (Density ~0.2, Haze ~1.5-2.4, Blend ~0.75-0.88): jungle mist, misty river blue, pink candy floss,
  lavender toy haze, white-out ice. Fernwood / Riverbend also get low ground mist (LightingController
  ATMOS Fog). Global Lighting presets untouched.
- **Ice Age blizzard**: new weather `Blizzard` (`Config/DayNight`, density +0.22, haze +3, dinos see
  less), Ice Age weather is always Blizzard. LightingController: a wall of wind-driven snow streaks +
  big gust clouds upwind of the camera and fast flakes round it, swinging and gusting; a howling wind
  loop (`Audio.Ambience.Wind`, `AudioController.SetWind`). Admin panel has the new weather button.
- **Themed geysers** (`SkyCourseService` THEMES, `GeyserController` reads Deep / Hot / Peak attributes):
  Spore Bloom (Fernwood), Water Spout (Riverbend), Soda Fountain (Candy), Toy Launcher (Toy), Frost
  Geyser (Ice), Lava Vent (Magma): own rim blocks, pad colours, pool colours, particles and sign. New
  geysers Glacier (Ice Age) and SodaSprings (Candy); Riverbend's moved off the bridge landing.
- **Biome effect spots** (new `Voxel/BiomeFx` + client `BiomeFxController`): 60 small features that burst
  on a shared server clock (only near the camera, no network): spore pods puffing glowing spores
  (Fernwood), fish leaping out of the river (Riverbend, client-built fish), giant cupcakes blasting
  sprinkles + fizz (Candy), toy cannons firing confetti + stars (Toy), frost vents blasting snow +
  glitter (Ice), lava spouts spitting lava, fire and black smoke (Magma).
- Checked: world rebuild clean (Ground + Bridges ~28 s, World ~66 s); playtest: blizzard white-out,
  pink candy haze, jungle mist, every geyser themed, soda fountain eruption, confetti cannon, lava spout,
  fish leap (in code); no script errors. Not checked in play: Spore pod / cupcake / frost vent bursts
  (same code path as the others), driving every road end to end.

## v124 - Shipwreck Bay (Riverbend restyle), pirate creatures, Toy Box party, mesh-facing fix
The owner found Riverbend "SO boring" and picked a pirate cove. It is now SHIPWRECK BAY (the internal
key stays `Riverbend`). The owner also said creatures no longer have to be dinosaurs: any big
prehistoric creature fits. The Toy Box feedback: it needed falling confetti and cheerful music, and its
confetti cannons were firing into walls.
- **Biome config**: name, palette (sand, turquoise lagoons), Look and weather (`Config/Biomes`,
  `Voxel/Palettes`, `Voxel/Ground` water colours), pirate music (`Audio` Riverbend), tropical
  LightingController ATMOS, beach fishing texts (Fishing UI / shop / service), FieldLogs and Landmarks
  renamed.
- **Pirate prop kit** (`tools/blender/pirate_kit.py`, 32 props, asset 98995437821947,
  `Voxel/Kits/Pirate.luau`): barrels, crates, chests, gold, cannons and balls, anchor, rowboat, mast,
  skull, tiki torch, shells, bottle, agave, palms, flag, plus heroes Hut, Sloop, Galleon, Skull Rock,
  Lighthouse and Wreck. `Scatter.Pirate` (seed 8484) dresses the whole bay (~880 props) with 3 huts,
  2 sloops, 3 wrecks and up to 26 burning tiki torches along the trails (Neon flame + light). The old
  Riverbend VEGETATION / FILLER / lily pads / reeds are gone.
- **Block trees**: `TropicPalm` (curved banded trunk, 7-9 fronds, coconuts, some twin trunks) and
  `Mangrove` (stilt roots, blob canopy, aerial roots) replace willow / cypress in the bay.
- **Landmarks** (`LandmarkBuilder`): Wrecked Galleon (beached on a tilt, sunk 2.6, stern lantern glow,
  cargo spilled on the sand), Skull Rock (faces the trail, glowing green eyes, gold glowing in its
  mouth), Old Lighthouse (lamp + a 150-stud beam the client spins, `WorldFXController`
  "LighthouseBeam", brighter at night; rowboat and barrels).
- **Themed bits**: ship-mast gateway (two banded masts with crow's nests and skull flags, yard with a
  furled sail, giant skull and crossbones, barrels, cannons, lanterns), driftwood pirate camp, pirate
  FantasyObjects (sandstone ore piles, plank-and-rope nests), BLOWHOLE geysers (`SkyCourseService`),
  leaping tropical fish over floating planks / barrels (`BiomeFx` + `BiomeFxController`).
- **Pirate creatures** (`tools/blender/pirate_creatures.py`, asset 127105572245150, rigs
  `Voxel/Rigs/Pirate_*`, `DinoService` BIOME_THEME Riverbend = "Pirate" + THEME_NAMES):
  Colossus Penguin (Parasaurolophus, tricorn), Terror Bird (Gallimimus, bandana), Archelon
  (Triceratops, palm island on its shell), Giant Parrot (Pteranodon), Megalodon (Deinosuchus, land
  shark with an eye patch and gold tooth), Bone Buccaneer (Utahraptor, glowing skeleton with a
  cutlass), Gigantopithecus (Therizinosaurus, giant ape with tricorn, sash, earring). `DinoClient`
  gives them a rolling "sea legs" walk. (pirate_creatures.py adds Parasaurolophus and Gallimimus to
  the Blender species table.)
- **Toy Box**: party confetti always drifting down round the camera (6 colours, tumbling paper strips,
  `LightingController` PH_ConfettiVolume), a cheerful music track (`Audio` Redstone "Jack In A Box"),
  and the confetti cannons now aim at open ground (`BiomeFx` aimYaw: 48-60 studs clear in front).
- **Mesh facing fix (all Blender models)**: every imported Blender mesh came in turned half round
  about its own centre, so every Blender dino looked backwards over its neck and kit props faced away.
  Fixed once: `PropKit.MeshTurn` is applied in `PropKit.Place` (pivot kept) and `DinoRig.Rig` turns
  each piece (all 26 Blender creature templates re-rigged: plain, Candy, Toy, Ice, Pirate).
- Checked: world rebuild clean; screenshots in `screenshots/v124` (galleon, Skull Rock, lighthouse,
  gateway, creatures facing forward with hats, Toy Box confetti + cannon). Playtest: all 7 pirate
  creatures spawn in the bay with their names, Toy Box music and confetti play, no script errors.
  Note: spawning dinos from the MCP command line gets a separate DinoService copy and they vanish;
  use the DebugCommand remote (`SpawnDino`) from the client instead. Not checked in play: the
  lighthouse beam at night, a blowhole eruption, the gateway board text up close.

## Tooling - LihFolk Stud Voxel skill installed (no game change)
The owner supplied a creature-making skill for the coming "restyle EVERY dino" job (every creature
fits its biome and gets cool abilities). Installed for this project at
`.claude/skills/lihfolk-stud-voxel` (SKILL.md, BRIEF.md, scripts, 25 examples with concept sheets and
previews; its __pycache__ left out). Two pipelines: box rig (small critters/pets -> Luau Data + Clips
for ModelBuild / ModelAnimator) and brick pipeline (bosses / big mobs -> skinned GLB, one MeshPart per
bone, <= 20k tris each). Its rules differ from ours in one place: it uses the default Roblox SQUARE
stud as a texture (never modelled studs). Needs Blender 4.2+ (5.3 here) and `py` with Pillow +
numpy (numpy installed on this PC; on another PC run `py -m pip install --user numpy pillow`).
Tested: the duck example builds, renders and exports cleanly.
## Creature skill test - Ashborn Carnotaurus (not in the game yet)
First creature built with the LihFolk skill, as a test for the owner: `tools/creatures/ashborn_carnotaurus`
(`ashborn_carnotaurus_brick.py` = the skill's tyrant_rex example run through `patch_from_rex.py`).
Charcoal ash hide with a mirrored Voronoi network of SOLID lava cracks, pale ash belly, short deep skull,
obsidian bull horns with hot tips, yellow-hot eyes in dark sockets, glowing molten throat (fire charge),
tiny arms, low obsidian back scutes. Brick pipeline, 112k bricks, 16 colours, rigged (20 bones, 22
pieces, max 6k tris each, RIG_OK). 3 rounds: thinner cracks, horns out sideways, eyes not lava-coloured,
subtle glow (strong glow tinted the head). Sheet + posed rig in `screenshots/creature_test`.
Open point: at the skill's native scale (1 brick = 2.5 studs) it is ~200 studs tall / 460 long; the game's
Ashborn is Size 15, so scaling it down shrinks the studs too. Real creatures should be built at game scale.
## Creature skill test 2 - cartoony Ashborn Carnotaurus (not in the game yet)
Owner picked "more cartoony" over the realistic brick version. Rebuilt with the skill's BOX-RIG method (the
duck / fox critter style) at game size: `tools/creatures/ashborn_carnotaurus/ashborn_carnotaurus_box.py`
(STUDS 5 -> ~12 studs tall, ~19 long; 134 boxes, 1.6k tris, 11 bones).
Ash-grey hide in 4 tones, 3+3 orange lava stripes (a `stripe()` helper repaints a slice of every stepped
layer), lava belly + chest, head scaled 1.3 with a longer blunt snout, big corner eyes (they wrap the skull's
front-top corners so they read from the front AND the side) under a grumpy brow, tapered horns angled out and
up with hot tips (K.spike), tiny light-grey stub arms, thick legs, ember tail tip, throat glow inside the mouth.
Clips: Idle, Walk (stomp), Roar, FireCharge (crouch -> lunge, jaw open). Output (ignored by git, rebuild with
`run.ps1`): out/AshbornCarnotaurus/ with sheet, loop.gif and the Roblox `...Data.luau` + `...Clips.luau`
for ModelBuild / ModelAnimator. Lessons: the stud overlay darkens colours ~25%, so pick the hide much lighter
than it should look; front-only eyes + a short snout read as a hippo; flat horn steps read as ears.
Sheet + walk GIF in `screenshots/creature_test`.
## Creature skill test 3 - Ashborn Carnotaurus with real dino proportions (not in the game yet)
Owner feedback on test 2: "four eyes" (the corner eyes showed an iris on the front AND the side), stubby
chubby body, no neck. Want the same proportions as the game's own dinos, just nicer and kid-friendly.
`ashborn_carnotaurus_box.py` rewritten on the DinoBuilder `forms.Biped` proportions (units of Size s):
body 1.0 x 0.5 x 0.45, hip ~0.92, legs 0.85, neck 0.4 rising ~35 deg, head ~0.42 + snout, tail 1.15.
s = 1 m with STUDS 15, so it is exactly game size (Size 15 = body 15 studs, ~24 studs tall).
New: `neck` bone (3 stair-step boxes, lava throat), head scale 1.2 (was 1.3), ONE eye per side on the
side of the skull (amber iris, pupil in the front half so it looks ahead, 2 shines, brow ridge), digitigrade
zig-zag legs (thigh, shin set back, ankle forward, 3 clawed toes), long level tail. Clips use the neck too.
Game-size studs are denser and so darker: hide raised to b6b0ba / d6d0da / 9c96a2 / 767080.
Sheet + walk GIF: `screenshots/creature_test/AshbornCarnotaurus_v3_*`.
## v125 - New Ashborn Carnotaurus in the game (first creature from the LihFolk skill)
Owner approved test 3 ("Yes, put it in"). The cartoony box-rig Ashborn Carnotaurus now replaces the old
procedural one everywhere (spawns, Journal, Gene Lab, Dino Mode: all go through DinoBuilder.Build).
- `src/build/Voxel/BoxDino.luau` (edit time): turns a skill box rig (`Voxel/BoxRigs/<Species>.luau`, the
  generated `<Name>Data.luau`) into a template at `ReplicatedStorage.DinoModels.<Species>` with the
  DinoRig contract: invisible Root + Pelvis, one invisible carrier per bone on the animator's Motor6Ds
  (body->Body welded, neck->NeckPart/Neck, head->Skull/Head, jaw->Jaw, tail1..3->Tail1..3, leg.L/R->LegL/R,
  arm.L/R->ArmL/R), one studded Part per box welded to its carrier (Plastic + Studs on all faces; eyes /
  teeth / claws / mouth SmoothPlastic; glow keys Neon), Zones (lava belly = Belly, horns = Crest, head,
  tail, body), attributes Species / Size / Form / HipHeight (13.8) / Blocky / BoxRig.
  Later boxes grow a hair (0.004 + 0.0016 x index studs) so stripe boxes don't z-fight the body.
- `src/build/Voxel/BoxRigs/AshbornCarnotaurus.luau`: 133 boxes, 12 bones, 26 x 10 x 48 studs.
- Palette re-tuned for the game (857e8e / a29bab / 726b7b / 575160 hide, ff8c2a stripes): the first
  try (b6b0ba) read almost white under the game's sun.
- Checked in a playtest: spawns, stands on its feet, every Motor6D is driven by DinoClient (walk, attack,
  tail sway). Screenshots `screenshots/v125`. Place saved (version 245).
- Rebuild after changing the model: run `run.ps1` on `tools/creatures/ashborn_carnotaurus/ashborn_carnotaurus_box.py`,
  copy `out/AshbornCarnotaurus/AshbornCarnotaurusData.luau` to `Voxel/BoxRigs/AshbornCarnotaurus.luau`
  (keep the header), sync, then `require(game.ServerStorage.Build.Voxel.BoxDino).Rig("AshbornCarnotaurus")`.
- Open points: 146 parts per Ashborn (the Blender dinos are ~12 MeshParts), fine for a solo night mutant
  but heavy if every dino goes this way; the skill's own clips (Roar, FireCharge) are not wired in yet.
## v126 - Black cartoon outline on the new dinos
Owner asked for the cartoony black outline many games have.
- `DinoClient`: an outline manager (every 0.4 s) gives each dino whose model has the `Outline` attribute
  a client Highlight named `CartoonOutline` (no fill, black outline, DepthMode Occluded) on the camera.
  Roblox draws at most 31 Highlights at once and the game uses them elsewhere (abilities, Eagle Eye, boss
  glow, mining), so only the nearest 12 outlined dinos within 360 studs get one.
- `Voxel/BoxDino` sets `Outline` on every box-rig template (so far the Ashborn Carnotaurus). Old dinos
  can get it later by setting the same attribute.
- `BoxDino` also: boxes now sit in one sub-Model per hit zone (`Skin_Head`, `Skin_Belly`, `Skin_Crest`,
  `Skin_Body`, `Skin_Tail`); each carrier part is the bounding box of its bone's boxes (like the old one-part
  pieces), so the fire breath starts at the snout (front face of `Skull`) instead of the neck pivot.
- `UltimateController` Eagle Eye: one Highlight per weak-point zone group instead of one per box (the
  Ashborn would have needed ~50, far over the 31 limit).
- Checked in a playtest: the outline appears on the spawned Ashborn. Screenshots `screenshots/v126`.
  Place saved (version 246).
## v127 - Whole dino roster restyled as box rigs
Owner: "Yes, start the rest". All 26 other normal dinos are now cartoony box rigs like the Ashborn.
- `tools/creatures/roster/dino_kit.py`: one shared generator for the skill's studlib. It builds a dino from
  its DinoBuilder form (Biped / Quad / Croc / Flyer / Sauropod, in units of Size) plus the species' traits
  (tube crest, dome, double crest, sail, frill, horns, plates + tail club, crystals, shards, feathers, big
  claws, glow eyes / lure / cracks, stripes, bumps) and a few colours (main, belly, accent, stripes, crest,
  horns, beak, iris, glow). Same look rules as the Ashborn: real neck, head x1.2, one big eye per side.
- `tools/creatures/roster/species.py`: the 26 specs (form, size, colours, traits, optional head_scale, hf,
  teeth, lite). `dino_box.py` is the creature file studlib runs (env `PH_DINO` picks the species).
- `tools/creatures/roster/build_roster.ps1 [names]`: builds them in headless Blender (4 at a time, about
  2 minutes for all) and copies each `<Name>Data.luau` to `src/build/Voxel/BoxRigs/<Name>.luau`.
- `Voxel/BoxDino`: quad legs (LegFL/FR/BL/BR) and wings (WingL/R); bone parents come from the data (a
  carrier joins its nearest animated ancestor); crest and horn boxes go to the Crest zone; iris and glowing
  eye boxes are named `Eye` (cave eye glow); one soft PointLight for glow lures and crystals; the anti
  z-fight growth now scales with model size. `BoxDino.RigAll()` rigs every BoxRigs module.
- Themed variants (Candy_/Ice_/Pirate_/Toy_ templates) are untouched: fantasy biomes still dress their
  dinos as before.
- Checked: 27 box templates in DinoModels (68-131 boxes each). In a playtest Triceratops, Ankylosaurus,
  Deinosuchus, Pteranodon, Spinosaurus, Parasaurolophus, Hollow Titan, raptors and Compsognathus spawned as
  box rigs, their motors animate (quad legs, croc, wings) and the outline shows. Screenshots
  `screenshots/v127` (1-8 all at one size to compare shapes, 9 at real size). Place saved (version 252).
- Rebuild one dino: edit `species.py` / `dino_kit.py`, run `.\build_roster.ps1 <Name>` in
  `tools/creatures/roster`, sync, then `require(game.ServerStorage.Build.Voxel.BoxDino).RigAll()`.
- Open points: 70-130 parts per dino (the old MeshPart dinos had about 12), so watch performance with big
  herds; the Hollow Titan body is still on the slim side; themed variants keep the old look.

## v128 - Every holdable, shop item and car restyled (blocky cartoon + black outlines)
Owner: "restyle every holdable in the game (guns, utility, turrets, etc.) ... everything you can buy in the
shops, including the cars ... cartoony black outline ... make the weapons look really nice and cool".
- New `Shared/Modules/BlockKit`: shared pieces for the look. `Ink(model)` tags a model "Ink" for the black
  outline; `Round` / `Drum` / `Knob` are "pixel round" bars, drums and balls (2-3 crossed boxes, no
  cylinders or spheres); `Rarity` colours; `Shade(c, k)`.
- `ItemModels` rewritten: all 30 weapons, 6 picks, 5 rods, gadgets and consumables are chunky toys made only
  of boxes and wedges, flat SmoothPlastic colours (no PH_GunMetal), glowing bits in Neon, crystals in Glass.
  Every weapon has its own idea (lava cracks on the Volcanic Repeater, a clock dial on the Chrono Rifle, a
  glowing amber cage on the Amber Cannon, bone teeth on the Tyrant Cleaver, a sunstone sword...) and a small
  glowing rarity gem on both sides (Config.Weapons Rarity). Same ids, Handle, Muzzle / Foregrip points, Hold
  types and HoldOffsets, so poses and shots are unchanged. New `Wingsuit` model (garage preview, was the
  grapple hook).
- `DeployModels` (Auto-Turret, Shock Rod), `BackpackBuilder`, `ArmorModels` (wedge teeth and horns instead
  of cone meshes) and `VehicleBuilder` restyled the same way, keeping every part / motor / seat name other
  code uses. Cars: studs on painted tops, square lamps, pixel-round wheels with a gold hub cap (still
  Motor6D "Wheel.." + Radius, so they spin and steer), brighter `Config.Vehicles.Paints` (same names).
- Outline in the world: new client `Controllers/InkOutlines` took over DinoClient's dino outline. One
  budget for outlined dinos and "Ink" models: it counts the game's other Highlights and gives the rest
  (max 30) to the closest things, your own held item / backpack / vehicle first. Small things only get an
  outline when close (pistol ~90 studs, truck 360).
- Outline in 3D previews: new `UI/ViewportInk` puts 4 black copies, nudged 2 px, behind a ViewportFrame
  (Highlights don't draw there). Used by ShopKit.Preview (shop cards, spins with it), the HUD hotbar and
  BackpackUI.
- Wingsuit fabric, the pose tools (shovel / fallback pick) and the grapple claw lost their textures too.
- Baked map models swapped in place (77): outpost stands (armory, supplies, gear backpacks, crafting
  dummy armour), the armory Amber Cannon, the garage display bike and jeep, cave pickaxe stands and fishing
  rod racks. A full WorldBuilder rebuild would make the same models.
- Checked: every item / deployable / car / backpack / armour builds without errors; playtest: rifles,
  pistols and the spear sit right in the hands, held item + backpack get outlines, hotbar icons have the
  outline, a Ranger Jeep deploys, rests on its tires and drives (wheels spin). Screenshots
  `screenshots/v128`. Place saved (version 255).
- Open points: boss / fishing / crystal guns are on the dark side in dim light; ViewportInk costs 4 extra
  renders per preview (watch big shop grids on phones); fish models are unchanged (only outlined).

## v129 - Phone performance pass on the restyle, brighter dark guns, blocky fish
Owner: "Yeah do the things your telling me are worth a look. Make sure that everything here dosent cause
mobile to lag." (the v128 open points)
- `UI/ViewportInk` rebuilt: instead of 4 extra ViewportFrames with 4 copies, ONE all-black copy goes into
  the same ViewportFrame, k times further from the camera and k times bigger (lines up exactly on screen,
  sits behind the model), every part grown by ~2 px: its rim is the outline. One render per preview, not five.
  Same API (`Add` -> copies, `Sync`).
- `UI/ShopKit` spin loop: only previews really on screen turn (parent chain visible, ScreenGui enabled,
  inside the visible part of a scrolling list; checked 4x a second). Closed apps and scrolled-away cards cost
  nothing. Phones turn them 30 times a second instead of every frame.
- `Controllers/InkOutlines`: outline budget by device. Phones (Device.IsMobile) 10 outlines and 0.6x range,
  low graphics (quality 1-4) 16 and 0.8x, otherwise 30. Updates every 0.5 s on phones. Dinos win ties
  with props (distance x 0.75).
- Small car / turret / shock rod parts no longer cast shadows (VehicleBuilder: parts under 2.5 studs and
  wheel rims; DeployModels: under 1.6).
- Dark guns brightened: DARKG (grips/frames) 80,88,110, INK details 46,48,62 (no longer the same black as
  the outline), plus every boss / fishing / crystal gun body, the dark picks and rods. Quake Maul has a wooden
  haft; the Ember Lance scope and muzzle are basalt instead of black.
- `FishModels` rewritten blocky: pixel-round body, wedge snout with a mouth line, big square eyes (one block
  through the head), shark-fin dorsal, forked tail; specials: gar spots + needle teeth, armour plates, eel
  wiggle with a glowing ridge, puffer = blocky ball with spikes, Dunkleosteus jaw and fangs, sturgeon scutes,
  koi flame crest, pike glowing fins. Soggy Boot and Melted Helmet blocky too. 10-22 parts each.
- Measured: weapons 34 parts on average (max 50, Amber Cannon), fish 10-22, cars 58-192, turret 55, shock
  rod 37, backpacks 23-34, armour 35. In a Studio playtest on a simulated iPhone 17 Pro: Device.IsMobile
  true, 10 outlines with 28 outlined models nearby, no errors. A 30-card spinning preview grid: the v128
  outline dropped the test from 14 to 8 FPS, the new one to 12 (Studio on this laptop runs slowly, so read
  it as a comparison only). Baked map displays swapped again (74 items + 2 cars). Place saved (version 258).
  Screenshots `screenshots/v129`.

## v130 - Dino LOD on phones + the main base rebuilt twice as big in the voxel style
Owner: "remodel the base because its full of different textures that dont belong in the game anymore so
restyle the base in the voxel style please make it bigger allowing more space for the stand and everythinf
... Make the base look really cool and bigger with the voxel style".
- Dino LOD (client): new `Controllers/DinoLod`; `DinoClient` throttles far dinos in PreSimulation (fewer
  animation / pose updates the further away they are). Started from `Main.client`.
- Bigger base: `Config.World.Outpost` is now x -170..170, z 800..1060 (was ~210 x 200); `Base.Inner`
  -164..164 x 806..1054. The gate stays at x 0, z 800 (BaseService, tutorial, roads, vehicle deploy point
  unchanged). `WorldShape`: a flat pad x -215..215, z 725..1075 (height of Fernwood), the Outpost biome only
  inside the walls + 6 (so the Fernwood roads still start at the gate). `Biomes.Outpost` centre (0,930)
  radius 205. Other users of the old size moved: DinoService trapped-inside clamp (Base.Inner) and retreat
  centre, admin teleport (0,30,900), HUD map marker (0,930), loading-screen shot, Time Gate landmark (0,942),
  Hall of Elders spot (92,23,925), TutorialUI "inside the base" test (now Config.World.Outpost; the gate
  target skips the panel on the wall walk), one Outpost field log moved to (-40,818).
- Ground: `Voxel/Ground` keeps road paint off the base floor and has `Ground.RebuildChangedAsync(area?,
  dryRun?)`: builds every chunk off-screen, compares a signature and swaps only changed chunks (10 changed
  for the pad, ~50 s). Meadow-green Outpost palette.
- `build/OutpostBuilder` rewritten in studded blocks (calm stone / wood / orange palette), ~6.6k parts, 43
  lights (old base 3.6k parts, but concrete / metal textures). `build/OutpostDetail` deleted (dressing is in
  the builder). Layout:
  - Walls: running-bond stone courses on a dark plinth, cornice, merlons every 8, stepped buttresses,
    lanterns under the walk; 4 corner towers (22 wide, 34 tall) + 2 side towers, slits, orange pennants.
    Stairs up to the walk on both sides of the gatehouse and in both back corners.
  - Gatehouse: two towers with a walk-through tunnel, "CHRONOS OUTPOST 7" board, wooden plank leaves with
    iron bands, red beacons inside lantern cages, 3 lever panels (inside, outside, on the walk).
  - Avenue (paved road with lawns, lamps, planters) -> round sandstone plaza with the spawn pad and the
    broken Time Gate (pixel ring, flickering pixel-disc core, two pylons with glowing conduits).
  - West front: ARMORY (Armory + Gear stands, Amber Cannon under glass, lockers). East front: GARAGE
    (Garage stand, MudRunner + Ranger Jeep on turntables). West street: the market (Salvage Trader +
    Crafting stalls with striped stepped awnings, MARKET arch). East street: Hall of Elders.
  - South: COMMAND HQ, 120 x 56, two floors. Ground: Store, Contracts, Radio/Codes stands, the leaderboard
    wall, mess tables. Balcony with stairs at both ends, upper floor: Map, Journal, Skills, Gene Lab. Stepped
    orange roof, clock tower with a pixel clock and a turret on top.
  - Free plots kept for new stands (`OutpostBuilder.PLOTS`, invisible markers in `Outpost.Plots`):
    NorthWest (-160,816)-(-96,878), NorthEast (100,816)-(160,878), MarketNorth (-150,890)-(-80,914),
    MarketSouth (-150,936)-(-80,960), East (110,892)-(160,958), SouthWest (-152,972)-(-92,1046),
    SouthEast (92,972)-(152,1046).
  - `OutpostBuilder.Rebuild()` redoes just the base in Edit (plus Polish). `OutpostBuilder.Terminal` kept for
    the camps.
- `build/Stands` voxel shell (plank deck, stone + plank back wall, wooden header with a cartoon sign board,
  two hanging lanterns, studded counter, "OPEN!" chalkboard; one hidden spot light instead of three) and
  `blockify()`: round parts become blocks, metal / wood / fabric become Plastic (studs on big level tops),
  holograms see-through Neon, labels in FredokaOne. Showcased item models keep their look.
- Hall of Elders (`MiningService.buildHall`) rebuilt blocky: stepped platform, coursed walls, four square
  columns, purple stepped roof with a pixel crystal crest, purple banners with gold stars, stepped-flame
  braziers. Same pedestal / trophy contract (Cave attribute, EldersTrophy tag).
- Turret fix: each turret has an ObjectValue "Platform" (the walls / towers, or the HQ) and BaseService's
  line-of-sight ray ignores it; before, the battlements hid every target near the walls.
- World clean-up: 66 old trees / plants inside or on the new walls removed, 9 floating plants on the pad
  lowered.
- Checked (playtest): all 12 stands + trader present with prompts, gate opens/closes (leaves slide into the
  towers, beacons blink), turrets kill compys and damage a Parasaurolophus inside the walls, leaderboard
  wall renders, Hall of Elders builds (6 trophies), spawn on the plaza, no errors. Place saved (version 265).
  Screenshots `screenshots/v130`.
- Open points: indoor rooms are lit by lanterns only (fine in game, dim in Edit); the stands' item displays
  (Armory/Gear) are still the part-heavy item models (~300 parts each).

## v131 - Day and night creatures, no more pile-ups at night, 12 new biome night bosses
Owner: day creatures leave at night and night creatures at dawn; fix dinos stacking on players at night;
remove all the old night bosses and add "new night bosses that spawn in their specific biome ... Each biome
should have two different bosses ... the more players that attack it the more hp it has so solo players dont
find it too hard."
- Day / night creatures: every species in `Config.Dinos` has clean `Times`: day species
  `{ "Dawn", "Day", "Dusk" }`, night species `{ "Night" }` (Therizinosaurus and Deinosuchus are night-only
  now). `Config.SpawnTables`: DayTable = Dawn/Day/Dusk, NightTable = Night only (Fernwood night: Utahraptor
  40, Therizinosaurus 30, Shadowback Allosaurus 30). `DinoService.pickSpecies` follows that.
  When night falls (and at dawn) a wild dino whose `Times` doesn't include the phase drops its target and
  goes to the new `Retreat` state: runs away from the nearest player (within 170) at 80% run speed and
  vanishes after 14 s (2 s if no player is near). Apex dinos, cave dinos, enraged egg parents, bosses and
  boss minions stay. Bosses and Apex still leave at dawn (bosses run away from the outpost); also when an
  admin skips straight to Day.
- No more pile-ups: attack slots per player (`SLOT_MAX = 3`; dinos Size >= 12 take 2 slots). A dino with
  no free slot circles the player at 20-32 studs (spread by its group index) and waits its turn; stale
  slots are pruned (dead, retargeted, not attacking). Apex, enraged and boss dinos ignore slots. Group
  spawns are trimmed to the room left under `MaxDinosPerPlayer` (owned pets, retreating dinos and bosses
  don't count).
- Old night bosses removed (Red King, Hollow Colossus, Ash Tyrant, Shadowback Alpha, Glowjaw Leviathan,
  Iron Matriarch, Ashborn Warlord, Mire Wraith Queen). 12 new ones, two per biome (`Config.NightBosses`,
  own species in `Config.Dinos` with `NightBoss = true` and `Base` = the dino they are built on):

  | Biome | Boss | Solo HP | Powers (last = rage power, below 50% HP) |
  |---|---|---|---|
  | Fernwood Jungle | Thornjaw Rex (flower crown, leaf mane) | 7000 | Vine Snare, Thorn Volley, Raptor Call, Jungle Stampede |
  | Fernwood Jungle | Mossback Matriarch (tree on her back) | 7500 | Spore Bloom, Timber!, Root Quake, Forest's Wrath |
  | Shipwreck Bay | Captain Snapjaw (pirate croc, hat + eye patch) | 8500 | Cannon Barrage, Tidal Wave, Crew To Me!, Death Roll |
  | Shipwreck Bay | The Ghostsail (Spinosaurus with a ship's mast) | 8500 | Whirlpool, Geyser Burst, Ghost Step, Anchor Storm |
  | Candy Land | The Gummy King (gold crown, sprinkles) | 10000 | Gumdrop Bombs, Caramel Flood, Royal Stomp, Sugar Rush |
  | Candy Land | Sir Jawbreaker (candy canes, jawbreaker tail) | 10500 | Candy Cane Spikes, Sprinkle Storm, Hard Candy Shell, Jawbreaker Roll |
  | Toy Box | Wind-Up Tyrant (spinning wind-up key) | 10000 | Toy Rockets, Block Drop, March Of The Toys, Wind-Up Rush |
  | Toy Box | Boingo the Bouncy (sauropod in a beanie) | 10500 | Marble Avalanche, Jack-In-The-Box, Tail Spin, Mega Bounce |
  | Ice Age | Big Frostbite (woolly mammoth) | 12000 | Avalanche, Ice Spikes, Blizzard Breath, Deep Freeze |
  | Ice Age | Frostwing (icy flyer) | 11000 | Icicle Rain, Frost Dive, Whiteout, Ice Prison |
  | Magma Fields | Volcano Rex (a volcano on its back) | 14000 | Meteor Shower, Lava Charge, Magma Roar, Eruption |
  | Magma Fields | Obsidian Trike | 14500 | Molten Charge, Lava Geysers, Obsidian Shell, Fissure |

  The Fracture has no creatures, so it has no bosses.
- Models: Blender box rigs like the rest of the roster (`tools/creatures/roster/species.py` 12 specs,
  `dino_kit.py` new `extras()` traits: Crown gold/flower, PirateHat, EyePatch, Beanie, Mast, WindKey,
  Volcano, TreeBack, CandyCanes, Jawbreaker, Sprinkles, LeafMane, BackSpikes, Mammoth).
  `build_roster.ps1` takes `$env:PH_MODE` (export / render / all; render one model at a time, 4 at once
  crashes Blender). `Voxel/BoxDino` maps the `key` bone to a `WindKey` Motor6D (spun by BossFx, fast
  during Wind-Up Rush) and gives GX lava a point light. Rigged in Studio with `BoxDino.Rig(name)` (87-181
  boxes each).
- Spawning (`DinoService`): tonight's boss = the Calendar's featured boss if it didn't come last night,
  otherwise a biome (weight 1 + 3 per player standing in it) and then whichever of its two bosses didn't
  come last time there. It rises on a dry, fairly flat spot inside its own biome, 320+ from the outpost and
  140+ from camps. The announcement and feed name the biome.
- Health by hunters: `Health` is the solo value. Anyone who hits the boss joins the hunt for 40 s
  (`HunterWindow`); each extra hunter adds 80% (`PerHunter`), e.g. 3 hunters = 2.6x. Rescaling keeps the
  health bar's fraction, the feed says "X grows stronger: 3 hunters!", the boss bar shows "solo" / "N
  hunters". Blood Moon x1.5 health and payout as before. Bite damage 22-30, power damage x1.0-1.4 by
  biome tier (`PowerDamage` -> `BossDamage` attribute).
- `BossPowers` rewritten for the new set (helpers: telegraphed circles + projectiles, lingering patches,
  charges, summons, shock rings, rollers, spike lines, vortex, spin, shell, coloured breath, leap, ghost
  step, toy blocks, dive). Rage: below 50% HP the boss is ENRAGED (feed, +15% speed), its rage power goes
  first and cooldowns drop to 65%. Apex sets (Tyrannus, Hollow Titan, Cinderwing) kept.
  `DinoService.ForceBossPower(model, player, name)` + debug command `BossPower` run one on demand.
- `BossFx` (client): projectile styles (cannonball, gumdrop, rocket, icicle, meteor, anchor, thorn,
  sprinkle), rollers (log, wave, snowball, jawbreaker, marble), spike lines/bursts (ice, candy, obsidian,
  thorn; one Heartbeat loop), vortex, water/lava geysers, jack-in-the-box, freeze, slow, ice patches, the
  wind-up key spin.
- Loot: the old boss material / armour ids are kept (saved inventories keep them) but renamed and pointed at
  the new bosses (Thorn Pelt, Mossback Bark, Captain's Doubloon, Ghost Sailcloth, King's Fang, Jawbreaker
  Shell, Magma Horn, Obsidian Scale + armour Thornguard, Mossback Bulwark, Captain's Coat, Ghostsail
  Shroud, Gummy Mantle, Hard Candy Aegis, Volcano Plate, Obsidian Mail). New: Wind-Up Key, Bouncy Spring,
  Frost Tusk, Frost Feather + Clockwork Plate, Bounce Padding, Woolly Coat, Frostfeather Mail. Boss weapons
  remapped (Tyrant Cleaver: Thornjaw / Wind-Up; Quake Maul: Mossback / Jawbreaker / Boingo / Frostbite;
  Tidebreaker: Snapjaw / Ghostsail; Shadowfang SMG: Gummy King / Frostwing; Ember Lance: Volcano Rex /
  Obsidian Trike). The 4 new materials borrow item pictures for now (`Icons` aliases, tinted chip).
- `HuntService`: a boss kill's Journal kill, DNA and kill quests count for its `Base` species.
- Debug / admin defaults: Debug panel "Night boss: Gummy King", Admin / Debug boss reward default
  Thornjaw Rex.
- Checked (playtest): all 12 bosses rise in their own biome with their solo health, all 48 powers forced
  through the `BossPower` debug command with no server or client errors, Gummy King's rage power fires
  once below 50%, the boss bar shows "solo", the rise banner names the biome. Fernwood day -> night:
  Gallimimus left within 4 s, Utahraptors came, 3 raptors attacked at 11-15 studs while the 4th circled
  at 30. Bite damage was lowered after the first test (a solo player went down in seconds). Place saved (version 272).
  Screenshots `screenshots/v131` (daylight lineups placed in Edit and removed again; night shots; Blender
  model sheets).
- Testing note: `execute_luau` on the Server runs in its own script VM, so `require(DinoService)` there is
  a separate, un-started copy (its dinos never get parented). Drive tests through the debug / admin
  remotes from the Client instead.
- Open points: health scaling with 2+ hunters only checked by reading the code (one player in Studio);
  the 4 new boss materials need their own item pictures.

## v132 - Every creature fights differently: signature moves, own voices, own hits

Owner: fighting got repetitive - creatures only chased and bit, all roared the same and hit the same.
- `CreatureMoves` (server, new): 31 telegraphed signature moves for 17 creature kinds, with themed names
  for the Pirate / Candy / Toy / Ice look-alikes (e.g. Pirate Triceratops = SHELL RAM). Every move warns
  first (a ground circle or lane, drawn as a "Quiet" telegraph: softer warning sound, only within 220
  studs), its NAME pops up over the creature, then the move happens.
  - Parasaurolophus HONK BLAST (cone knockback) | Gallimimus SAND KICK (blind), DASH KICK (when hurt)
  - Pachycephalosaurus DOME RAM | Triceratops HORN CHARGE, HORN TOSS | Ankylosaurus CLUB SPIN,
    TAIL QUAKE, ARMOR UP (when hurt)
  - Dilophosaurus FRILL FLARE (venom cone + blind), VENOM VOLLEY | Compsognathus SWARM CALL (2 minions,
    no rewards, gone after 30 s), NIBBLE LATCH (rides your back - jump to shake it off)
  - Pteranodon DIVE BOMB, WING GUST | Velociraptor PACK HOWL (pack frenzy), POUNCE PIN | Utahraptor
    CLAW COMBO, FLANK LEAP (lands behind you)
  - Shadowback SHADOW AMBUSH, JAW LUNGE | Glowjaw LURE FLASH, TAIL SPLASH | Therizinosaurus CLAW WHIRL,
    SCYTHE SLASH | Gigantopithecus GROUND POUND, CANNONBALL TOSS | Ashborn BLAZING CHARGE (fire trail)
  - Deinosuchus DEATH ROLL, TAIL SPLASH | Mire Wraith WISP LIGHTS, FADE STRIKE
- Pacing: first move 1.2-3 s into a fight, then one every 3-5.5 s (+ a bit for big ones), per-move
  cooldowns, at most 8 moves server-wide per 3 s (phones), one pack member at a time. Pets, cave dinos,
  bosses and summoned minions have none. Enraged / frenzied creatures move 30% sooner.
- Misses matter: a charge, ram or lunge that misses leaves the creature DIZZY (big stars + "DIZZY!",
  stunned, takes +25% damage) - the window to punish it. Ice-themed hits also slow you.
- Hit and run: after a bite, 45% of mid-size creatures back off and circle for 1.3-2.3 s
  (`RegroupUntil`) instead of chewing on you. Pack frenzy: +30% speed, bites 30% quicker, red glints.
- Voices: `Audio.Voices` + `Audio.VoiceOf` give each creature family its own call (raptor, big raptor,
  compy, bird, ptero, parrot, honker, penguin, ram, horned, turtle, tank, hisser, stalker, spino, claws,
  ape, ash, croc, shark, wraith), pitched per creature. Used for roars, hurt, death, move calls and 35%
  of bites (`SfxController.RoarFor(size, model)`).
- Hits: `AttackStyle` Swipe (claw slash fx + claw sound; big-clawed creatures mostly swipe), Headbutt
  (bonk + yellow sparkle), TailWhip (whack + air ring), Bite; `CreatureHit` fx shows them to everyone.
- Client `CreatureFx` (new): name tags, your-screen prompts, dizzy stars, impacts, honk / sand / gust /
  howl / lure blasts, slashes, splats, frenzy glints; all camera-distance gated.
- `BossPowers.Lib` exposes the boss helpers (+ `Quiet`) for creature moves; `BossFx` draws quiet
  telegraphs lighter. `DinoService.ForceCreatureMove` + debug command `CreatureMove <name>` (result in
  the player attribute `DebugLastCreatureMove`).
- Fixed during testing: charge lanes stopped at camp edges (now they only stop at the base); SWARM CALL
  stored its cooldown inside the pack list and broke the pack AI loop (moved to its own table); dizzy
  stars made bigger.
- Checked (playtest): all 31 moves forced on their creatures with no server or client errors; a raptor
  pack left alone: the leader howled, the pack went into frenzy, 5 telegraphed pounces in 12 s taken in
  turns; Swarm Call spawned 2 minions, no errors after the fix; a missed Dome Ram left the pachy dizzy.
  Place saved (version 277). Screenshots `screenshots/v132`.
- Testing note: Studio's `screen_capture` does not draw AlwaysOnTop BillboardGuis (they do show in the
  game); for screenshots copy them with AlwaysOnTop off.
- Open points: the voice ids are Roblox library animal sounds - owner should listen and say which to
  swap; not tested with several players; Gigantopithecus moves were forced on a normal Therizinosaurus.

## v133 - Map fixes: no z-fighting, sealed mines, mountain borders, Magma restyle + ash storm
- Z-fighting: `Polish.FixZFighting(roots, fixed)` rewritten. It checks the ground (`workspace.Landscape`)
  and every World part (block Parts, wedge bottoms and backs), rotated ones with an exact overlap test;
  same-look pairs are skipped; ground blocks only move for ground-vs-ground pairs. Rounds repeat until
  nothing moves (two faces pushed off one plane could land together on the next). Fixed at the source
  too: waterfall sheets vs water, foam, the old cave-entrance kits (deleted). Whole-workspace scan:
  5,486 overlapping pairs before -> 30 tiny ones left on tilted display items (outpost gear stand).
- Mines:
  - The old entrance kits (`lineEntrance`) are gone. Each tunnel is a block "sleeve" built by
    `Voxel.Ground` from `CaveBuilder.SleeveAt`: walls 14 studs thick, studded floor, 4-stud roof, from
    the mouth down to the first maze cell; the terrain inside it is cleared, so no old map shows through.
    Open cutting in front of the cliff, roofed under it.
  - Portal at the cliff face (`CaveBuilder.FaceAlong` scans across the tunnel, which drifts sideways to
    the maze, and takes the first row where the whole width has a roof): stone pillars, timber lintel
    with the cave name, keystone, lanterns, danger sign, ore cart. Cave decor uses the biome theme
    (Magma too).
  - Checked: top-down raycasts every 6 studs over the whole map: no holes, no old terrain on top (only
    the swimmable river water); tunnel walk test (floor / roof / walls every 3 studs) on all 6 caves;
    playtest drops in every tunnel and at every tunnel-maze junction: the character stands everywhere.
- Pickaxe stands: 4 of them stood ~33 studs up on wall ledges. `CaveBuilder.StandPos` now finds a flat
  spot of plain ground beside the mouth (same height across +-14 studs, off paths, bridges, sleeves,
  cracks and volcanoes). All 6 are on the ground.
- Borders:
  - `WorldShape.wallTier`: ridged skyline peaks past the playable square (up to 26 terraces, 32-stud
    grid past HALF+16), ridges on the inner walls too. Ground now reaches LIMIT 1520.
  - `Voxel.Ground`: strata colour bands (an accent band every 4th terrace), grass / snow / icing drips
    over every terrace lip, peak rock and caps per biome (`Palettes` Drip, Accent, Peak, PeakTier,
    PeakDrip, PeakRock: snow, jungle, whipped cream, toy blocks, ash...).
  - Part budget: the first build was 136k ground blocks; bands two terraces tall from 48 studs up and on
    the far peaks, even drips there and no separate dirt strip -> 89k.
  - `Voxel.Ledges` (new): 314 of each biome's cheap block trees (Cypress, Palm, Swirl, BrickTree,
    FrostPine, Charred, basalt...) in clumps on terrace lips up to the 13th terrace, ~4k parts, none
    near mine mouths.
- Magma Fields (`Cinder`):
  - New palette: ash-purple ground, red and charcoal strata, glowing Neon cracks in the ground.
  - `WorldShape.Volcanoes`: 3 stepped volcanoes, each with a lava crater and a lava stream down one
    flank into a pool (glowing lava falls on the steps); `WorldShape.VolcanoAt`. HazardService and
    Fishing read lava height from `WorldShape.Height`. Lava rivers a little wider.
  - `Voxel.MagmaProps` (new, studded blocks, no lights): Basalt columns, MagmaRock with a lava seam,
    Obsidian spikes, smoking Vent (smoke + sparks), FireFlowers, DinoSkull. They replace the old Flora
    props. Smoke plumes, sparks and a crater glow over each volcano. Cinder themes for camps and caves.
  - Ash storm (Magma's version of the Ice Age blizzard): weather `AshStorm` (`Config.DayNight`), Magma
    is always in it (`Config.Biomes`, thicker redder Look). `LightingController`: dark ash streaks,
    glowing ember streaks, red-brown smoke gusts, ash flakes and sparks past the camera, falling ash,
    wind sound. Admin weather buttons include AshStorm. Global lighting untouched.
- Checked: playtest in Magma: AshStorm on, all emitters running, no errors. Place saved (version 288).
  Screenshots `screenshots/v133`.
- Open points: not run on a real phone (Landscape 89k parts, World 84k, StreamingEnabled 512);
  ash storm thickness judged by eye in Studio; the off-map `workspace.RestyleTest` was left as it is.

## v134 - Biome decorations on the mountains

The wall shapes are unchanged. What changed is that every biome's mountains now carry that biome's own
things. New `Build.Voxel.Mountains`; `WorldBuilder.buildVegetation` calls it after `Voxel.Ledges`,
into `World.Vegetation.Mountains` (attributes `MountainProps`, `MountainHangs`).
- One pass over the wall ring's 4-stud cells (cached) finds the flat terrace spots and the cliff lips
  that face into the valley. It skips cave mouths (80 studs), landmarks and mine sleeves.
- Terrace tops (lower terraces favoured, in clumps; each needs a lip within 14 studs so it shows from
  below), with small props scaled up because they are seen from the valley floor:
  - Jungle: kit trees, bushes, cycads, boulders.
  - Shipwreck Bay: palms, agave, pirate flags, cannons, barrels, chests.
  - Candy Land: lollipops, cotton candy trees, candy canes, giant gumdrops, cupcakes, ice cream, donuts.
  - Toy Box: toy trees, giant toy blocks, crayons, soldiers, balls, dice, ducks, ring stacks.
  - Ice Age: snowy pines, ice spikes, ice rocks, dead trees, drifts, a few snowmen.
  - Magma: block basalt, obsidian, magma rocks, charred trees.
  - The Blender kit props are one MeshPart each; trunk colliders are dropped up there.
- Cliff lips, in long curtains (Perlin score along the walls; lower terraces favoured):
  - Jungle and Shipwreck Bay: leafy vines spilling over the edge, with pink, yellow, white and purple
    flowers.
  - Ice Age: a snow cornice with blue icicles.
  - Candy Land: chocolate, strawberry and mint icing with drips and sprinkles. Each curtain is one
    flavour.
  - Toy Box: rainbow party bunting along the lips and big studded toy bricks stuck in the rock.
  - Magma: 45 lava falls, each welling up on the terrace above and landing in a pool with smoke and
    embers. Lava falls only drop onto terraces nobody walks on.
  - All hanging pieces are deco blocks (no collision, query or shadow). They stand proud of the rock,
    and each is exactly one cell wide so neighbours butt up instead of overlapping.
- 22 waterfalls down terrace faces: blue water in the jungle and Shipwreck Bay, a chocolate fall with
  frothy foam in Candy Land.
- 7 smoking vents on Magma's high terraces.
- Counts: 1,330 terrace props, 1,175 lip cells, 22 falls. Mountains folder 10,258 parts (7,909 deco,
  1,200 MeshParts, 105 particle emitters). World 94k, Landscape 89k unchanged. The decoration pass
  takes ~11 s.
- Z-fighting: `FixZFighting({ World, Landscape }, { Landscape })` and `TagProps` run again. A scan of
  the 7,050 axis-aligned new pieces left only 3 basalt column bottoms, which are underground. A magma
  rock seam and a charred-tree piece were nudged by hand in the saved place
  (the fixer misses these two, so a full rebuild brings them back).
- Lighting untouched. Place saved (version 291). Screenshots `screenshots/v134` (one per biome).
- Open points: not run on a real phone (+10k parts, mostly deco; StreamingEnabled is on). The secret
  Fracture biome has no wall terraces, so it gets nothing.

## v135 - Day and night creatures in every biome

Five biomes now have two creatures of their own as well as dinos: one roams in daytime (Dawn, Day, Dusk), one comes out at night. Shipwreck Bay is left out because it already has its pirate creatures. Each creature makes up about a quarter of its biome's spawns; the rest are still dinos.

| Biome | Day | Night |
|---|---|---|
| Jungle (Fernwood) | Glyptodon | Sabre-Tooth (`Smilodon`) |
| Candy Land (TarPits) | Gummy Bear | Jelly Bat (flies, flocks of 2-3) |
| Toy Box (Redstone) | Squeaky Toad (herds of 2-3) | Tin Robot (biped) |
| Ice Age (Mirelight) | Woolly Rhino | Yeti (biped) |
| Magma (Cinder) | Ember Hog | Magma Golem (biped) |

- **Models.** Built as box rigs in headless Blender.
  - New `tools/creatures/roster/creature_kit.py`: `class Creature(dino_kit.Dino)` with one geo/build pair per creature, plus shared front-facing eyes, mammal head, paw legs, upright legs and a wind-up key.
  - `species.py` gets a `creature(...)` helper, and `dino_box.py` switches to creature_kit when a spec has `creature=True`.
  - Output goes to `src/build/Voxel/BoxRigs/<Name>.luau`. Rig them in Edit with `Voxel.BoxDino.Rig(name)`.
  - Size: 146-258 parts each.
  - The Yeti's fur is tinted pale blue-grey so it shows up against Ice Age snow.
- **Stats** (`Config/Dinos.luau`, each def has `Creature = true`):

  | Creature | HP | Payout | Danger |
  |---|---|---|---|
  | Glyptodon | 520 | 38 | Territorial |
  | Sabre-Tooth | 380 | 100 | Predator (runs 32) |
  | Gummy Bear | 650 | 50 | Territorial |
  | Jelly Bat | 140 | 60 | Predator |
  | Squeaky Toad | 300 | 40 | Territorial |
  | Tin Robot | 900 | 120 | Predator |
  | Woolly Rhino | 800 | 55 | Territorial |
  | Yeti | 1300 | 180 | Mutant |
  | Ember Hog | 450 | 45 | Territorial |
  | Magma Golem | 1600 | 230 | Mutant |

  Ember Hog and Magma Golem are LavaImmune.
- **Spawns.** `Config/SpawnTables.luau`: each of the five biomes adds its day creature to the day table and its night creature to the night table. Riverbend and Apex are unchanged.
- **Moves.** 24 new moves in `CreatureMoves.luau`, 2-3 per creature in `SETS`:
  - Glyptodon: Roll Out (rolls at you, then is dizzy), Shell Hide (shell up when hurt), Club Thump (shock rings).
  - Sabre-Tooth: Prowl (goes see-through), Sabre Pounce (stun), plus Claw Combo.
  - Gummy Bear: Belly Flop (sticky goo pool), Gumdrop Toss, Gummy Split.
    - Gummy Split: below half health, once, it splits off 2 Mini Gummy Bears (110 HP, no payout). They despawn after 30 s.
  - Jelly Bat: Sonic Screech (stun + blind), Sugar Swoop (dive that heals it).
  - Squeaky Toad: Boing Hop, Tongue Yank (pulls you in).
  - Tin Robot: Rocket Volley, Laser Eyes, Wind-Up Whirl.
  - Woolly Rhino: Snow Plow (ice trail), Horn Fling (rolling snowballs).
  - Yeti: Snowball Barrage (slows), Frost Roar (freeze), Ice Spikes.
  - Ember Hog: Tusk Charge (fire trail), Ash Snort (blinds).
  - Magma Golem: Lava Fist (lava pool), Magma Bombs, Rock Armor.
- **Engine additions.**
  - `BossPowers.Lib.SpikeLines` is now exposed.
  - New `Snowball` projectile in `BossFx`.
  - New CreatureFx blast kinds: `Screech`, `Tongue` and `Laser`. The laser light is kept soft so it doesn't white out the robot.
  - New `Roll` ability pose in `DinoClient`.
- **Animation.** New def field `AnimStyle` lets a creature borrow a theme's walk (Candy, Toy or Ice) without the theme's name prefix, colours or Ice slow. `DinoBuilder` sets it as an attribute; `DinoClient` reads `Theme` or else `AnimStyle`.
- **Dino Mode and voices.** 3 abilities each in `DinoMode.luau`, and a voice for each in `Audio.VoiceOf`.
- **Tested** in a playtest:
  - All 24 moves fire (checked with the `CreatureMove` debug command and the client move events).
  - Gummy Split makes 2 minis.
  - The Sabre-Tooth also picks Prowl by itself between forced moves.
  - Wild Glyptodons and Gummy Bears spawn on their own.
  - No console errors.
- Lighting untouched. Place saved (version 293). Screenshots in `screenshots/v135`: `creatures_overview.png`, two lineups and in-game shots.
- **Open points:**
  - Not tried on a real phone.
  - Cinder's haze makes the dark Magma Golem hard to see from a distance.
  - The new creatures have no themed (`<Theme>_<Species>`) templates and no rebirth or progression hooks yet.

## v136 - Own sounds for the biome creatures

In v135 the new creatures borrowed dino voices, and two pairs even shared one: Tin Robot and Glyptodon both used the Ankylosaurus growl, and Gummy Bear and Yeti both used the ape hoot. Now each one has its own voice, and the signature moves have their own sound effects too. All sounds are free Creator Store audio, mostly Pro Sound Effects, and each was checked to load in Studio.

- **Voices** (`Config/Audio.luau` `Voices` + `VoiceOf`). They are used for spotting you, using a power, getting hurt and dying (the v132 voice system).

  | Creature | Voice key | Sound |
  |---|---|---|
  | Glyptodon | `Glypto` | deep snuffly grunts (pig grunts pitched down) |
  | Sabre-Tooth | `SabreCat` | tiger snarls |
  | Gummy Bear | `Gummy` | silly squeaky mumble-growl |
  | Jelly Bat | `JellyBat` | bat squeaks |
  | Squeaky Toad | `Toad` | comic ribbits |
  | Tin Robot | `Robot` | beeps and borps |
  | Woolly Rhino | `Rhino` | bull snorts |
  | Yeti | `Yeti` | big beast growl and hoot |
  | Ember Hog | `Hog` | pig squeals |
  | Magma Golem | `Golem` | grinding rumbly growl |

- **Move sounds.** 16 new `Audio.Fx` entries: `RockRoll`, `ShellClack`, `TigerPurr`, `GummySquish`, `GummyPop`, `Boing`, `RocketLaunch`, `RobotBeep`, `WindUp`, `RobotServo`, `SnowThump`, `IceCrack`, `PigSqueal`, `Snort`, `LavaBloop`, `Rubble`. There are three ways to hook them up in `CreatureMoves.luau`:
  - `Sound` on a move plays as it starts, on top of the voice. It rides in the `CreatureMove` event.
  - `Sound` in a hop's options plays on landing. It rides in `CreatureImpact`.
  - A new `sound(api, d, key, delay?)` helper fires a new `CreatureSound` event for exact timing:
    - the roll setting off (1.0 s);
    - the toad's spring as it leaves the ground;
    - the robot's whirr as the spin starts;
    - the ice crack as Frost Roar freezes you;
    - the lava bloop when Lava Fist's pool appears;
    - a pop for each Mini Gummy Bear.
- **Which move gets which sound:**

  | Move | Sound |
  |---|---|
  | Roll Out | rolling |
  | Shell Hide | clack |
  | Prowl | purr |
  | Belly Flop | squish on landing |
  | Gumdrop Toss | throw |
  | Gummy Split | pops |
  | Boing! | spring |
  | Rocket Volley | fizzy launch |
  | Laser Eyes | charge-up bleep, then the zap |
  | Wind-Up Whirl | key click, then servo whirr |
  | Snow Plow | snow thump |
  | Horn Fling | snow thump |
  | Snowball Barrage | throw |
  | Frost Roar | ice crack |
  | Ice Spikes | ice crack |
  | Tusk Charge | squeal |
  | Ash Snort | snort |
  | Lava Fist | lava bloop |
  | Magma Bombs | lava bloop |
  | Rock Armor | rubble |

- **Client.** `CreatureFx` plays `data.Sound` on `CreatureMove` and `CreatureImpact`, and handles the new `CreatureSound` kind (within 220 studs, at the creature's head).
- **Tested** in a playtest: a sound logger on the client recorded each creature's own voice plus its move sound for 15 forced moves. No console errors.
- Lighting untouched. Place saved (version 294).
- **Open points:**
  - Picked from sound names and descriptions; nobody has listened to them in game yet. Swap any Id or Pitch in `Audio.luau`.
  - Dino Mode (playing as a creature) still uses the shared ability sounds.

## v137 - Tracking moves, a moveset for every enemy, no walk-away cheese, footsteps

Owner feedback:
- Leaps, dives and throws landed where you *were* when the move started, so they were easy to dodge.
- Most enemies shared the same few moves, and the moves felt flat.
- Big enemies stood over you with their legs above your head.
- Walking away (not even sprinting) meant nothing could hit you.
- Enemies chased you in silence.

- **Tracking (lock-on before impact).** All aimed moves now use `BossPowers.Lib.Track`:
  - The warning circle or aim line follows you, then locks a moment before the hit (`BossTelegraphLock`), so you still get a short window to dodge.
  - Covered: rushes and charges (lane turns with you, locks at min(0.42 s, 55% of the wind-up)), hops and leaps (re-read the locked spot in flight), dives, lobs, shots (aim line per shot, locks 0.22 s before firing) and chained circles.
  - `BossPowers` `toyBlocks` falling blocks track you too (`Lib.ToyBlocks`).
- **A moveset per enemy** (`CreatureMoves.luau`, fully rewritten). There are now 85 moves, and every species has its own set, so no two enemies share a move (the table lists base and themed moves together):

  | Enemy | Moves |
  |---|---|
  | Parasaurolophus | HonkBlast, EchoBoom, PenguinBowl |
  | Gallimimus | SandKick, ZigzagDash, BeakBarrage |
  | Pachycephalosaurus | DomeRam, SkullBounce, PinballRam |
  | Triceratops | Trample, HornToss, SprinkleStorm, TidalWave |
  | Ankylosaurus | ClubSpin, BoulderBat, SpikeShell, TaffyTrap, IcePrison |
  | Dilophosaurus | FrillFlare, VenomSpit, JellyBeanBlast, IcicleSnipe |
  | Compsognathus | SwarmCall, NibbleLatch, BellySlide |
  | Pteranodon | SkySnatch, WingGust, WindupDive, Whirlwind |
  | Velociraptor | PackHowl, PouncePin, JackInTheBox |
  | Utahraptor | ClawCombo, FlankLeap, LicoriceWhip, DartVolley, PowderKeg |
  | Shadowback | ShadowAmbush, JawLunge, GumdropCage, BlockDrop |
  | Glowjaw | LureFlash, GlowBeam, TailSplash, IcebergBreach |
  | Therizinosaurus | ScytheSlash, ClawBoomerang, SpinningTop, GroundPound, CannonballToss |
  | Ashborn | BlazingCharge, MagmaSteps |
  | Deinosuchus | DeathRoll, Submerge, UnderIce, SharkFrenzy |
  | Mire Wraith | WispSwarm, FadeStrike, CottonCloud, SoulFreeze |
  | Glyptodon | RollOut, ShellHide, ClubThump |
  | Sabre-Tooth | Prowl, SabreRend |
  | Gummy Bear | BellyFlop, GumdropToss, GummySplit |
  | Jelly Bat | SonicScreech, JellyRain |
  | Squeaky Toad | BoingHop, TongueYank |
  | Tin Robot | RocketVolley, LaserEyes, SpringTraps |
  | Woolly Rhino | SnowPlow, HornFling |
  | Yeti | GiantSnowball, FrostRoar, IceSpikes |
  | Ember Hog | FireCircle, EmberSneeze |
  | Magma Golem | LavaFist, MeteorCall, MoltenCore |

  - **Themed sets.** The biome versions get their own themed moves on top of the base set (`SETS`, keys `Theme_Species`):
    - Pirate: cannonballs, powder kegs, tidal waves.
    - Toy: jack-in-the-box, falling blocks, wind-up dive.
    - Candy: taffy, sprinkles, jelly beans, licorice, gumdrops, cotton candy.
    - Ice: ice prison, icicles, iceberg breach, soul freeze.
  - **New move tools (server):** `rush`, `hop`, `dive`, `lob`, `shots` (straight, fanned, boomerang or piercing projectiles), `beam` (sweep or aimed, or a tether), `chain`, `burrow` (sinks underground, leaves a dig trail, bursts up under you), `roll`, `chaser` (a drifting cloud that follows you).
  - Each move has a `Sound` (all from `Audio.Fx`), and a `KeepColor` flag replaces the old name list.
- **Punchier FX** (`CreatureFx.luau`):
  - New event kinds: `CreatureShot`, `CreatureBeam`, `CreatureDig`, `CreatureOrbit` and `CreatureCloud`.
  - Shots have their own looks: ice, dart, blade, wisp, candy, glob.
  - Impacts have their own styles: sonic rings, candy, ice, boom, lava, shadow, water.
  - `BossFx` gained an `Ember` projectile.
  - 18 new `Audio.Fx` sounds (ids already in the game, re-pitched): `TrackLock` (a ping when a following warning locks on), `LeapWhoosh`, `DashWhoosh`, `Burrow`, `DirtBurst`, `BeamHum`, `Whirr`, `BigThud`, `CannonBoom`, `Sparkle`, `ToyClack`, `Freeze`, `Shatter`, `Hiss`, `Sizzle`, `Boom`, `Fizz`, `WindRush`.
- **Big enemies toned down** (`Config/Dinos.luau` sizes; models rescale from the template):

  | Group | Size changes |
  |---|---|
  | Wild dinos | Glowjaw 22→16, Shadowback 18→14, Therizinosaurus 16→13, Ashborn 15→12.5, Triceratops 14→12, Magma Golem 13→11.5 |
  | Wild bosses | Tyrannus Rex 30→26, Hollow Titan 60→48, Cinderwing 34→30 |
  | Night bosses | Boingo Bronto 34→28, Volcano Rex 28→25, Frostwing 30→26, Thornjaw Rex 26→23 |

  - They also stop short of you now (`standOff` = 45% of their size) instead of walking right over your head.
- **Walk-away cheese fixed** (`DinoService.luau`):
  - `retreatSpeed` measures how fast you're moving away.
  - `chaseSpeed`: a hunter speeds up to just beat a walking player (up to 23, still under sprint speed 27).
  - Bites trigger a stride sooner when you're leaving, and lunge to where you'll be at the end of the wind-up.
  - The hop-back after a bite only happens once the bite has landed and you're not walking off.
  - The circle-round-you (regroup) cancels when you walk off.
  - Stalkers switch to attacking if you walk away.
- **Footsteps** (`SfxController.luau`):
  - Every enemy now has footsteps that you hear from further away the bigger it is (55 / 90 / 150+ studs): heavy thuds for size 14+, normal steps from size 6, a soft patter for small ones.
  - A few creatures have their own steps: Tin Robot clack, Gummy Bear squish, Magma Golem thud, Yeti and Woolly Rhino snow thumps.
  - Packs (models tagged `Pack` at spawn) play at 22% volume, with at most 2 pack steps every 0.35 s, so a raptor pack doesn't sound like a drumroll.
  - No steps while an enemy is underground.
- **Tested** in a playtest through the client `DebugCommand`:
  - All 85 moves force-started with no script errors.
  - Most moves landed hits from 22 studs. The ones that didn't were just out of range in the test.
  - Walking away at 17 studs/s: Dilophosaurus hit 5 times in 16 s, and Shadowback hit 3 times and used 6 moves in 18 s (before: 0 hits). A territorial Ankylosaurus still gives up once you leave its patch, as designed.
  - The server reads the player's velocity correctly (17 while walking).
- Lighting untouched. Place saved (version 296).
- **Open points:**
  - Move timings and damage were checked by script; nobody has played them by hand yet.
  - Footstep volumes may need tuning by ear.

## v138 - Explorer Level 1-40, biome locks, level gates and the Journey

Fixes "I don't know what to do": one level for the whole account opens the biomes one by one, and a
Journey tracker always shows the next goal. Design: `PROGRESSION_PLAN.md` (owner picked max level 40
and every recommended answer). Rebirths come next (v139).

- **Explorer Level** (`Config/Levels.luau`, `Services/LevelService.luau`):
  - One level for the account, 1 to 40. `Levels.XPToNext` is a table (not a formula) so each unlock can
    be tuned: Shipwreck Bay ~10 min, Candy Land ~30 min, Toy Box ~1 h, Ice Age ~2 h, Magma ~3.5 h,
    Level 40 ~18 h (692,100 XP in total).
  - XP from everything (`Levels.XP`): kills and captures (the same XP they give the class), ore x4,
    fish by rarity, fossils / amber / eggs, landmarks / field logs / caves, cave Elders, supply drops,
    survived nights, night bosses (1,500-3,000 by biome tier), contracts, the weekly, revives, Journey
    steps and the tutorial (120 per step, 400 for the last: the tutorial ends at Level 2). Night x1.75 /
    Blood Moon x2 apply; `LevelService.Modifiers` is the hook for more (rebirth bonus, v139).
  - Class levels are called **Class Rank** now (HUD, Skills app, Ultimate UI), so kids see one level.
  - HUD: an `EXPLORER LV n` chip with a thin XP bar. `LevelUI`: the LEVEL UP card; on biome levels a
    big "NEW BIOME UNLOCKED!" card in the biome's colour with icons of the new gear and an ALSO NEW line.
  - Old saves: a one-time catch-up (`Explorer.Migrated`) turns past class XP, fish, ore and exploration
    into Explorer XP, and every biome already visited stays open whatever the level
    (`Explorer.Unlocked`).
- **Biome locks** (`Services/BiomeLockService.luau`, `Controllers/BiomeLockController.luau`):
  - Riverbend (Shipwreck Bay) 3, TarPits (Candy Land) 6, Redstone (Toy Box) 10, Mirelight (Ice Age)
    15, Cinder (Magma) 20. The Fracture opens the first time you help beat Volcano Rex or Obsidian
    Trike. The open list is the player attribute `OpenBiomes`.
  - The server checks every player twice a second (`WorldShape.BiomeAt`); anyone inside a locked biome
    goes back to their last safe spot with a friendly message. **Friend pass:** you may stay in a
    locked biome within 110 studs of a friend or party member who has it open.
  - Client barriers on the 20 gateway arches: a glowing wall, a tinted pane in the biome colour and an
    "OPENS AT LEVEL n" sign. They shatter when the level is reached. Spots come from
    `ReplicatedStorage.GateSpots` (20 parts made in Edit by `Voxel/Bridges.BuildSpots()`, saved with
    the place). Plain parts, client only, no lights.
- **Level gates on gear** (`Levels.Unlocks` is the full list): weapons, gadgets, vehicles, classes,
  pickaxes, rods and forge recipes open by level (prices unchanged). Shop cards show "Unlocks at LV n"
  (`ShopKit`, pickaxe stand, fishing hut) and the server checks every purchase (Shop, Vehicle, Class,
  Mining, Fishing services). Daily Contracts open at 2, the Nursery at 5. Dino Mode species open by
  danger: Predator 6, Mutant 10, Apex 15, Magma-only dinos 20.
- **Map** (`MapApp`): a lock badge with the level on every locked biome, "LOCKED (LV n)" in the
  legend; the Fracture stays hidden until it opens.
- **The Journey** (`Config/Journey.luau`, `Services/JourneyService.luau`, `UI/TutorialUI.luau`):
  - 8 chapters after the tutorial: Jungle, Shipwreck Bay, Candy Land, Toy Box, Ice Age, Magma, Legend
    (The Fracture) and Summit, 5-6 goals each (hunt, explore a landmark or cave, mine in a cave, fish,
    dig a fossil, capture, survive a night, cross into a biome, get a rod, reach a level). Every goal
    pays XP and Credits, every chapter a bonus.
  - Bosses and cave Elders are **optional** goals with a SKIP GOAL button, so nobody gets stuck alone.
  - The tracker keeps the tutorial's place and takes the chapter's biome colour. The arrow and marker
    point at the goal: a wild dino of the right biome, the cave entrance or (inside) an ore your pick
    can break, a fossil, a fishing spot, the landmark, or the bridge into the next biome. Level goals
    show the XP bar and a tip ("Hunt at night: XP x1.75!").
  - HIDE folds it into a "+ JOURNEY" pill. "GOAL COMPLETE!" / "CHAPTER COMPLETE!" bursts wait for any
    level-up card. After the tutorial a "YOU'RE READY" card explains the Journey and levels. The
    tracker hides while the daily supply window is open.
  - Old saves skip chapters they have outgrown. The state is `data.Journey` and the player attribute
    `Journey` ("chapter:step:progress").
- **Analytics** funnels: `Journey` (one step per goal) and `ExplorerLevel` (one step per level), with
  session id `{userId}:run{rebirths}` so every run is its own funnel.
- **Bought currency is counted** from now on (`MonetizationService` -> `data.Rebirth.Paid`), so a
  rebirth can give back Credits / Amber / Shards bought with Robux and not spent.
- Data: `Explorer`, `Journey` and `Rebirth` in `Data/Template`. Net: `Journey`, `Rebirth`.
- Debug commands (Studio): `ExplorerXP n`, `ExplorerLevel n`, `ExplorerReset`, `ExplorerMigrate`,
  `ExplorerInfo`, `JourneySet c:s`, `JourneyTick n`, `GiveRod id`.
- **Tested** in playtests through the client `DebugCommand`:
  - The Toy Box arch shows its barrier and "OPENS AT LEVEL 10"; at Level 10 the Redstone walls break
    while Mirelight and Cinder stay shut.
  - Server gates refuse Chrono Rifle (18), Grapple Hook (12), Tracker class (12) and Hauler Truck (15)
    below their level.
  - A fresh profile gets the Journey after the tutorial skip (1:1). A walked-in landmark, crossing
    into Shipwreck Bay, getting a rod and reaching a level completed their goals through the real
    hooks; count goals (kills, fish, capture, night) through debug ticks. A chapter end pays the bonus
    and turns the tracker blue for chapter 2. Skip works only on optional goals.
  - HIDE -> pill -> tracker back works by mouse. No script errors.
- Lighting untouched. Place saved (version 299).
- **Open points:**
  - The XP table needs real players to tune it.
  - Kill, mining, fishing, fossil, capture and night goals were completed by debug ticks; their hooks
    have not been played by hand.
  - Not checked on a phone screen yet.

## v139 - Rebirths at Level 40, the REBIRTH app and the rebirth shop

The last step of `PROGRESSION_PLAN.md` (section 12): at Explorer Level 40 the Chronos time machine
rewinds you to Level 1. You get Rebirth Tokens, a bonus that never goes away, and gear you can only get
by rebirthing.

- **Rules** (`Config/Rebirth.luau`):
  - Rebirth at Level 40. The REBIRTH app shows from Level 30, and always after a first rebirth.
  - Tokens: 2 per rebirth, +1 on every 5th. Bonus: +25% XP and Credits per rebirth, up to +250%.
    Name titles: BRONZE 1, SILVER 5, GOLD 10, TIMELESS (time-cyan) 25.
  - **Keep:** Robux things, bought Credits / Amber / Shards not spent yet (`min(have, Rebirth.Paid)`),
    tokens and rebirth gear, owned classes (back to Rank 1, no points or nodes), Dino Mode species
    (`DinoLevels` cleared, back to level 1), Nursery pets (back to Level 1), boss / fish / ore drop
    weapons with their tiers, cosmetics, blueprints, journal and logs, stats, streaks, codes.
  - **Lose:** Explorer Level, biome unlocks, earned currency, shop weapons and upgrades, normal armour /
    picks / rods, vehicles, backpacks (back to the Field Satchel), gadgets, consumables, materials, fish,
    pouch, map fog, landmarks, field logs. The Journey restarts at 1:1 (the tutorial does not).
- **Rebirth shop**: 13 items, 36 tokens in total, new top rarity **Rebirth** (time-cyan, above Mythic).
  Never sold, never dropped, kept through every rebirth (weapons keep their upgrade tier).
  - Weapons (`Config/Weapons.luau`): Paradox Pistol (2.5x weak points; Tier V refunds a round on a
    weak-point hit), Echo Blade (every slash hits again for 40%), Timewarp Scatter (knockback shotgun),
    Epoch Rifle (automatic), Dawnbreaker Hammer (wide smash, stun), Fracture Cannon (time blast that
    stuns everything near). All heal a little and hit bosses +25% (+50% at Tier V).
  - Rift / Eternity picks (`Config/Mining.luau`) and rods (`Config/Fishing.luau`): they work as the
    best normal pick / rod of your level plus extra luck (`Rebirth.Pick`, `Rebirth.Rod`,
    `Mining.PickFor`, `Fishing.RodFor`).
  - Chrono Vest, Chrono Plate, Infinity Armour (`Config/Loot.luau`).
  - **Power grows with your level** (`Rebirth.PowerAt`): weapon damage and armour HP / DR are 25% at
    Level 1, rising to full power at Level 20, so run 2 doesn't one-shot the jungle.
- **Fair jungle: shared kill rewards** (`HuntService`): every dino kill now pays everyone who did 10%+
  of the damage their share of Credits and XP (toast "ASSIST: name"). The killer keeps the rest.
- **Server** (`Services/RebirthService.luau`): the `Rebirth` remote (Rebirth / Buy / Equip). It checks
  level 40, not downed, one at a time, then ends Dino Mode, recalls the vehicle, stops fishing, wipes,
  refreshes every system (classes, armour, nursery, cargo, journey, levels), saves the profile at once,
  announces "NAME REBIRTHED!" and respawns you at the Outpost. The bonus plugs into
  `LevelService.Modifiers`, `ProgressionService.XPModifiers` and `RewardService` (Credits only).
  - Show-off: a "★ n" tag over the head in the title colour, `Level` and `Rebirths` columns in the
    player list (leaderstats), and a **MOST REBIRTHS** column on the mess hall wall (0 is never saved).
- **REBIRTH app** (`UI/Apps/RebirthApp.luau`, ammonite tab icon):
  - Status: rebirth count and title, tokens, bonus, gear power, Explorer Level bar, and a pulsing
    REBIRTH! button at Level 40.
  - The shop grid with BUY / EQUIP / EQUIPPED.
  - The confirm screen lists YOU KEEP / YOU LOSE / YOU GET, and the button must be **held 3 seconds**
    (letting go anywhere cancels).
  - Then the rewind: a clock spinning backwards, rings, a flash and "REBIRTH n!". Screen GUI only, no
    world parts, no lights.
  - Tablet apps can now hide (`Visible`, `Tablet.RefreshApps`). Fixed the tab label of fallback icons.
- Other UI: Armory and Inventory list owned rebirth gear first with its stats at your level
  ("REBIRTH GEAR: X% power"). The pick stand and the tutorial ore arrow use the level-scaled pick. The
  Rebirth colour is in every rarity list. The max-level card points to the REBIRTH app.
- Models: the 6 weapons reuse existing shapes repainted in the time palette (navy, chrono blue,
  silver, gold, cyan glow). There are new pick, rod and armour looks, and no PointLights (mobile rule).
- Data: `Stats.Rebirths`; `Rebirth = {Count, Tokens, Items, Paid}` (from v138). Debug:
  `RebirthTokens n`, `RebirthNow`, `RebirthInfo`.
- **Tested** in playtests:
  - The app is hidden at Level 1, shows at Level 30, and the button lights up at 40.
  - Buying works both with the mouse and through the remote. A second buy of the same item is
    refused, and the 13 items cost exactly 36 tokens.
  - Rebirthing: a quick tap does nothing. A real 3-second hold plays the rewind, banner and respawn.
  - After a rebirth:
    - Level 1, Journey 1:1, only Fernwood open, currencies 0.
    - The Tyrant Cleaver (Tier 2) and the Paradox Pistol (Tier 3) are kept. Shop guns, the Void Pick
      and all materials are gone.
    - The rebirth rod, pick and armour are equipped, and the class is back to Rank 1.
  - Scaling:
    - Infinity Armour gives 25 HP at Level 1 and 100 HP at Level 35.
    - Paradox Pistol body hits do 14.4 at Level 1 and 57.6 at Level 20.
    - The bonus works: 100 XP became 125, and a jungle kill paid 11 Credits and 23 XP.
  - The star tag shows, the player list shows 1 / 1, and the wall shows 5 columns. No script errors.
- Lighting untouched. Place saved (version 301).
- **Open points:**
  - Shared kill rewards need two players to test (code-reviewed only).
  - Token prices and the power curve need real players to tune.
  - DataStores are off in Studio, so the MOST REBIRTHS board's live data and saving right after a
    rebirth are untested.
  - Not checked on a phone screen yet.

## v140 - A simple tablet: shops live at their stands

The owner found the 14 tablet tabs too much for kids. Now the tablet only carries your own things, and
every shop opens only at its own stand.

- **Tablet** (`UI/Tablet.luau`):
  - Six big picture tiles (icon on top, name underneath, like the HUD's launch column): MAP, ITEMS,
    SKILLS, QUESTS, PETS, SETTINGS (`Tablet.Pocket`).
  - "Inventory" shows as ITEMS and "Nursery" as PETS, on the tile and in the header.
- **Stand mode**: pressing E at a stand opens just that one screen with no tab list (the window is
  136 narrower, so app screens keep their size), and walking 20+ studs away closes it.
  - Shops that now open only at their stands:
    - Armory and Gear: the Outpost and every biome camp.
    - Crafting, Motor Pool (Garage) and the Supply Store.
    - Gene Lab and Dino Journal: upstairs in the Command HQ.
    - The new **Time Machine** (Rebirth).
  - The Map, Skills and Contracts stands open the tablet on that tab.
- **HUD**: the GEAR button is gone (Gear is a shop). STORE still opens the Store anywhere, on its
  own (stand mode).
- **Time Machine stand** (`Build/Stands.luau` `themes.Rebirth`, placed by `OutpostBuilder` upstairs in
  the Command HQ next to Training · Skills):
  - Chrono-blue boards, a blocky clock with a gold rim and a glowing minute hand, two glowing time
    coils and an hourglass on a gold counter.
  - No spot light and no lanterns (`NoLight`, `NoLanterns`): Neon only, 0 lights, 95 parts. Built
    into the live place with `Stands.Build`, so the world did not need a rebuild.
- Texts follow the change:
  - The tutorial now says to walk to the ARMORY and to go upstairs to the GENE LAB.
  - The Inventory's "CRAFT AT STATION" gives a "walk to the CRAFTING stand" tip.
  - The max-level card and the rebirth toast point to the TIME MACHINE.
  - The controls card reads "Tablet (map, items, pets...)".
- **Tested** in a playtest:
  - The tablet shows the 6 tiles and the HUD has no GEAR.
  - Pressing E at the Armory counter opened the Armory alone, and walking 26 studs away closed it.
  - The Time Machine opened the Rebirth screen.
  - T then T reopened the full tablet on PETS.
  - The HUD STORE button opened the Store alone.
  - No script errors.
- Lighting untouched. Place saved (version 302).
- **Open points:**
  - The tiles have not been checked on a phone screen.
  - Contracts and Map still have stands that open tablet tabs; they could get their own stand-only
    screens later.

## v141 - All new cartoon UI, and a Robux store that stands out most

The owner asked for every screen to look new (some were still from the first versions) and for the
Robux store to be the most noticeable thing, so more players buy. Every window, button, banner and
HUD piece now shares one cartoon kit: glossy plastic cards, a thick dark ink outline, chunky fonts
and sun rays.

- **The kit** (`UI/Cartoon.luau`; art painted by `tools/paint_ui_v141.py`, image ids in
  `Config/Icons.luau`):
  - `Card` (a glossy 9-slice card in any colour), `GlossButton` (bouncy press), `Bar`, `Ribbon`,
    `Sticker`, `Burst` (sun rays), `Glow`, `Shine`, `PopIn`, `FitToScreen`, and `Window` (the new
    pop-up window: coloured slab, medallion, title, dark well, red close button).
  - Text: `TitleText` (Luckiest Guy), `Text` (Gotham Heavy with the ink outline), `BodyText`
    (Fredoka). Luckiest Guy has no small letters, so counts like "x0" use `Text`.
  - A second icon sheet: crown, gem, gift, coin stack, chest, lightning, lock, clock and more.
  - `UIKit` panels and the fonts and colours in `Config/Game.luau` follow the new look, so screens
    built on UIKit changed too. The old scanline overlay is gone.
- **Robux store** (`Apps/StoreApp.luau`, rebuilt):
  - A tab row (PASSES / CREDITS / AMBER / SERVER / FREE) that scrolls to each part.
  - A gold Chronos VIP hero card: sun rays, a spinning 3D crown, the perks and a big Robux button.
  - Game passes on glossy colour cards (3D picture, ribbon, perks). Credit, Amber and Fossil packs
    with pictures that grow with the pack, bonus stickers and BEST VALUE.
  - Server boosts, codes and the Like + Join reward at the bottom.
  - Made the most noticeable thing on screen:
    - The HUD's STORE tile is first and biggest (gold, sun rays, VIP sticker, shine).
    - On phones STORE is first in the button strip, wider and gold.
    - Every wallet chip has a green "+" that opens the Store at its packs.
    - The small buy pop-up (`StoreUI`) has a gold window and a big green Robux button.
- **HUD** (`HUD.luau`, `MobileControls.luau`, `PhaseUI.luau`, `CargoUI.luau`, `PickupFeedUI.luau`):
  - A beating heart medallion with your health, a chunky health bar, a stamina bar with five armour
    shields, the weapon card (name, gold stars, big ammo count), hotbar slots, BAG / UTILITY,
    wallet chips, compass, friend cards and the level and class chips: all glossy cards with ink
    outlines.
  - Day / night dial: a glossy card in the phase colour with a medal and a chunky bar. The phase
    and server announcement banner is a big glossy card with a medal on sun rays.
  - Pickup feed rows and the backpack pill got the same look. Phone buttons got the ink outline.
- **Pop-ups rebuilt**: daily rewards, the treasure chest (`RetentionUI`), dino evolve, digging,
  amber cracking, the downed screen, place discovered and field notes, toasts (`NotifyUI`), the
  boss bar, the controls card, the tutorial card and window, the Ultimate titles, the NOW ENTERING
  biome banner, the level-up card (`LevelUI`) and the loading screen.
- **Tablet and every app**: the tablet body takes the open app's colour. Map (storm-cloud fog with
  "?" marks, an orange lock chip per locked region), Items, Skills, Quests, Pets, Settings, Gear,
  Armory, Crafting, Garage, Gene Lab, Journal and Rebirth all use the new cards, bars and buttons.
  The shop cards (`ShopKit`) match the Store.
- **Stands and minigames**:
  - The Salvage Trader is a cartoon window with a row card per thing you carry and two big
    buttons (cash in fossils / sell everything).
  - The Backpack, Fishing Hut and Pickaxe Stand use glossy tiles and buttons. EQUIPPED / OWNED /
    MAX buttons stay green.
  - Fishing: the FISH button, HOOK IT!, HOLD and the catch card (sun rays, shine) are glossy cards.
  - Mining: the result card is a glossy card in the ore's colour with sun rays.
  - Caves: CAVE DISCOVERED / DEEP LIFT / TROPHY WON banners are glossy cards in the cave's colour
    under a ribbon (gold cards get a red ribbon).
- **Fixes on the way**:
  - The SERVER BOOST announcement showed a broken "×" sign (`MonetizationService`).
  - Map: fishing hut pins in a biome that is still locked stay hidden (their names sat under the
    lock badge), and locked rows in the regions list say "UNKNOWN" beside the level chip, so
    nothing is cut off.
  - Pale colours (Apex Tooth, Common fish) are darkened on cards so white letters read.
- **Phones**: no new lights and no lighting changes. Endless pulse loops became a shine sweep that
  only runs while it is on screen, the map fog no longer redraws every frame, and the loading-screen
  sunburst is one turning image (was 16 frames).
- **Tested** in playtests:
  - Every tablet app, the Store, the stands, banners, trader, backpack, level-up card, mining
    result and cave banners were checked in screenshots (`PrimalHour/screenshots/v141`). The
    fishing pieces were checked by building them with the same code (they only show mid-cast).
  - iPhone 17 Pro in the Device Simulator: the HUD, phone buttons and a banner all fit.
  - Every sync: 296 scripts, 0 errors. No script errors in the console.
- Lighting untouched. Place saved (version 318).
- **Open points:**
  - All Robux products still have Id 0: create the game passes and developer products on the
    Creator Dashboard and put their ids in `Config/Products.luau`, or nothing can be bought.
  - Not restyled: the admin and debug panels (not seen by players), and the mining strike arc,
    which keeps its carved-stone look on purpose.

## v142 - Class picker: you on a spinning stand, class gear, skill tree in its own tab

The owner sent a video of a class screen they liked and asked for it in our game, keeping our skill
tree. The tablet's SKILLS app is now the CLASSES app with two tabs:

- **CLASSES** (opens first, `client/UI/ClassPicker.luau`):
  - Left: your Credits and Shards with a green + to the Credits offers, then a grid of class cards.
    Each card has the emblem on the class colour, a STARTER / SPECIALIST / ELITE tag, and a status
    line: EQUIPPED, OWNED, LEVEL n (lock), or the price (red if you can't afford it).
  - Middle: the class name, a short tagline and an underline in the class colour.
    - Below that is a copy of YOUR character on a stand (ViewportFrame + WorldModel). Picking a class
      spins you one full turn and swaps your gear to that class's. The stand's rim takes the class
      colour. You can drag to turn yourself.
    - Under the stand is one big button: EQUIP / EQUIPPED / UNLOCK 2,500 / NEED X MORE (opens the
      Credits offer) / OPENS AT LEVEL n.
    - Unlocking at the outpost puts the class straight on.
  - Right: PERKS. The status, the tier and a one-line blurb. Then three kid-simple perk rows with
    icons, the class's three Ultimates, and a SKILL TREE button that opens the tree for that class.
- **SKILL TREE**: the old hex tree, unchanged, on its own tab.

**Class gear** (`shared/Modules/ClassGear.luau`)
- Your real character wears it too. ClassService.ApplyToCharacter puts it on when your class changes
  and when you respawn; dinos are skipped.
- Gear goes on the head, face, left arm and right hip, so the backpack (back) and armour (chest)
  stay free.
- The sets:
  - Medic: head mirror and red-cross armband.
  - Wrangler: cowboy hat and lasso.
  - Engineer: hard hat with a lamp, and goggles.
  - Tracker: bucket hat with a feather, and a face bandana.
  - Pyro: welding helmet with a glowing visor slit, and a fuel can.
  - Apex Hunter: pith helmet with a tooth, and a knife.
  - Chronoshifter: brass goggles and a floating clock ring.
  - Beastmaster: dino-skull helmet and a claw charm.
  - Ranger (starter) keeps the classic look.
- The parts are massless, can't be collided with or hit (ShotIgnore), and use no lights.
- While a class hat is on, your avatar's own hats are hidden. Hair and other accessories stay, and the
  hats come back with a class that has no hat.

**Config** (`Config/Classes.luau`): every class gained Tagline, Color, Blurb and Perks.

**Renames**
- The HUD tile and the tablet tile now say CLASSES. HUD tile labels shrink to fit.
- The outpost signs were renamed (CLASSES · SKILL TREE), in code and in the saved world.
- "Unlock one in Classes" / "spend it on the skill tree" texts updated.

**Phones**: one viewport, and it only redraws while spinning or dragging. The copy of you is made when
the page opens and removed when the tablet closes.

**Tested in a playtest**
- All 9 classes spin and show their gear.
- Buying Field Medic at Level 6 took 2,500 Credits and equipped it. The real character wore the gear,
  and the TV hat was hidden.
- The SKILL TREE tab and switching back both work.
- On an iPhone 17 Pro the whole screen fits.
- 0 script errors. Lighting untouched.
- Screenshots are in `PrimalHour/screenshots/v142`.

Place saved (version 321).

## v143 - Biome Arsenal (all-new weapons that level up with you)

Every shop weapon was replaced by 25 new ones, sorted by biome. Each biome you unlock sells its own
themed weapons, and each weapon has its OWN mechanic (not just more damage), its own model, shot effect
and sound. Later biomes = higher rarity and stronger.

| Biome (level) | Weapons (unlock level) |
|---|---|
| Jungle / Fernwood (1) | Bamboo Popper (starter, every 5th shot a popping seed), Leafblade Machete (leaf wave finisher), Thorn Bow (hold to draw, full draw pierces) L2, Beehive Launcher (homing poison bees) L2 + blueprint |
| Shipwreck / Riverbend (3) | Pirate Blunderbuss (knockback, rocket-jump kick) L3, Lullaby Conch (sleepy cone, slows) L3, Anchor Smasher (spin finisher) L4, Skipping Cannon (bouncing cannonball) L4 + blueprint, Shark Harpoon (reel) L5 |
| Candy / TarPits (6) | Gumball Bouncer (ricochet) L6, Lollipop Hammer (BONK stun + sugar rush speed) L6, Jelly Bean Blaster (random flavours: fire/ice/zap/poison/purple crit) L7, Candy Bomb (sticky bomb + bomblets) L8 |
| Toy Box / Redstone (10) | Dart Storm (spin-up minigun) L10, Spring Punch (boxing glove, haymaker) L11, Bottle Rocket (homing firework + confetti) L12, Wind-Up Walker (tin robot walks to a dino and blows up) L13 + blueprint |
| Ice Age / Mirelight (15) | Glacier Lance (piercing ice rail, chill) L15, Blizzard Cannon (snow storm zone) L16, Frostbite Greatsword (ice spikes, FREEZE + shatter) L17, Aurora Beam (ramping chain beam) L18 + blueprint |
| Magma / Cinder (20) | Molten Core Rifle (kills erupt) L20, Volcano Greataxe (lava fissure) L21, Dragon's Breath (flame cone + burning ground) L22, Meteor Mortar (meteor shower) L24 + blueprint |

How it works
- `shared/Config/Weapons.luau`: new fields Biome, Trick, Anim (Blade/Heavy/Punch), Trail; `ShopOrder`,
  `BiomeLabels`, `Renamed` (old -> new) and `RenamedBlueprints`. StatsFor scales every *Damage stat.
- `server/Services/WeaponPowers.luau` (new): every Trick (Fire / AfterShot / Swing / PreHit / OnHit /
  OnKill, its own projectile sim with homing, bounce, pierce). WeaponService calls it.
- `server/Services/DamageService.luau`: Chill (fills to a FREEZE), Freeze (x1.3 damage taken, bosses half).
- `client/Controllers/WeaponFx.luau` (new): per-weapon tracers, muzzles, projectiles and every ItemFx
  (bees, notes, gumballs, robot, ice block, aurora, meteors, eruptions...). No lights (mobile rule).
- `shared/Modules/WeaponModels.luau` (new): the 25 blocky models, registered from ItemModels.
- Sounds: `Audio.Sfx.Weapons` per weapon, some with a 2nd `Layer` sound; new Audio.Fx entries.
- MeleeAnim: Punch combo set; trails use def.Trail. CombatController: bow draw, spin-up, self-kick.
- Levels.Unlocks gate the new weapons; the 5 blueprint Field Logs give the new blueprint weapons.
- Armory: biome-by-biome order, biome line + level on the detail card, "REACH LEVEL n" button.
- Old saves: `DataService.MigrateWeapons` swaps old weapons (keeps the best tier), hotbar, loadouts and
  blueprints to the new ids, and makes sure the Bamboo Popper is owned.
- Outpost stands now show the new weapons (patched in the saved place; Stands.luau for rebuilds).
- Debug: `Loadout <BiomeKey>` (Fernwood, Riverbend, TarPits, Redstone, Mirelight, Cinder) = that
  biome's weapons on the hotbar.
- Tested in a playtest: all 25 weapons fire and hit the training target, no errors. Place v324.

## v144 - Opening cutscene (time lab, raptors, the rex, stranded)

New players now get a ~72 second opening cutscene before the game: a CHRONOS scientist (your own
avatar, "DR. <your name>") opens a time portal, is spotted by a raptor pack 66 million years ago, runs
back to the lab and is dragged back through by a T. rex. One pistol shot on the nose scares the rex off,
compies chew the gate's cables, the gate breaks and you're stranded: PRIMAL HOUR. It plays once per
player (hold Space / B / the button to skip) and hands straight over to the game and the "WELCOME,
RANGER" tutorial. All of it is scripted (no animation assets, none of the game's dino animations), built
on the client and cheap for mobile: no lights, no post effects, Lighting untouched.

The scenes (`Intro/Director`, one clock, S1..S7 start at 0 / 9 / 17.5 / 29.6 / 40.1 / 48.1 / 59.1 s)
- S1 the lab: CHRONOS and the machine first, the scientist walks in through the sliding door and pulls
  the lever (one push-in from the front: the face and the red knob in frame).
- S2 the machine powers up (coils, pylons, screens), the portal opens, the scientist steps through.
- S3 the outpost 66 million years ago: exploring, then the pack notices them: the leader's shriek, a
  stinger, the music turns to danger, a gasp and a heartbeat, the scientist spins to face the pack, a
  quick reaction cut, then the run and the dive back into the gate with a raptor leaping after.
- S4 back in the lab: a giant rex head (head and neck only) pushes through the portal, roars and
  catches the scientist by the legs as they leap away.
- S5 the same instant at the outpost: the rex at the gate, only its head and neck in the portal, yanks
  its catch out (same pose, place and size across the cut) and shakes it. Slow motion: the scientist
  twists up in the jaws, draws and fires (muzzle flash, tracer, hit burst on the nose, the bang on the
  flash). The rex yelps, throws its head back and lets go, cringes (head ducked, little arms up, teeth
  chattering, tail clamped, trembling), backs off, turns tail and runs off with a scared look back.
- S6 the malfunction: compies chew the cables, the portal flickers and collapses, the ring breaks,
  "TIME GATE OFFLINE".
- S7 alone at the broken gate, pull back, black, the PRIMAL HOUR title.

How it works
- `client/Controllers/IntroCutscene.luau` (new): plays it once (IntroSeen), hides other players, turns
  controls off, binds the camera (RenderStep "PH_IntroCamera"), skip, hand-off with the loading screen
  (PH_IntroPlay / PH_IntroState), restores everything at the end.
- `client/Controllers/Intro/` (new): Director (scenes, camera shots, sound beats), Kit (clock, easing,
  sounds, bursts, tracer, shake), Lab (the CHRONOS time lab: door, lever, coils, screens), Gate (a local
  copy of the outpost Time Gate that breaks onto the real wreckage), Portal (the swirl disc), Puppet
  (posable copies of the game's dino models, not tagged Dino), Moves (scripted dino behaviours: idle,
  sniff, alert, stalk, roar, chew, cower, flee...), Actor (a local copy of your avatar; the saved avatar
  is never touched), Overlay (bars, fades, captions, name card, skip hint).
- `server/Services/IntroService.luau` (new): the IntroSeen flag in the save (`Data/Template.luau`),
  mirrored to a player attribute; the character is kept safe (SafeUntil) while it plays.
- `first/TitleCard.luau` (new): the new PRIMAL HOUR title (cast metal letters, a clock O, claw marks)
  on the loading screen and at the end of the cutscene. `first/LoadingScreen.client.luau` holds on
  black while the cutscene plays.
- `shared/Config/Audio.luau`: Audio.Intro (lab hum and music, lever, coils, portal, raptors, roars,
  pistol, gasp, danger and chase music...).
- Debug: `ResetIntro` plays it again. Player attributes PH_IntroRate / PH_IntroHold speed up, slow or
  freeze the clock for reviews (PH_IntroT shows it).
- Fix passes: camera shots, the compies and the loading-screen hand-off; then ~2 min cut to ~72 s
  (shorter shots, fewer cuts, CHRONOS and the machine in the first shot); the lab door flicker fixed
  (the halves slide as whole pieces, the stripe stops short of their edges, no visible coplanar faces
  left in the lab); a clearly visible shot; the rex only ever shows its head and neck in the portal
  and keeps its pose across the cut; one grab carried straight through (no drop-and-pickup); a real
  fear reaction; the portal kept out of every shot's way; a sudden S3 notice; no random one-frame
  portal blinks.
- Tested in a playtest: the whole cutscene, the door from several angles while opening and closing,
  every changed shot, the hand-off into the game (HUD + tutorial), no errors. Place v346.

## v145 - Fix & polish pass: lighting, UI, lag, Z-fighting, boss animations, outlines, glows

**Lighting (no more flashbang).** Root cause: the place had 1492 lights (≈1100 in the mines), 119 pairs
closer than 6 studs, campfire/lantern lights at 2 brightness, glow particles at 3-3.5 brightness, and a
night Exposure of +0.4 with Bloom 1.2 / threshold 0.85 (caves 1.4 / 0.78) - everything stacked into
white hot spots.
- `build/LightBudget.luau` (new, runs at the end of WorldBuilder.BuildAsync and Polish.FinishWorld):
  merges PointLights closer than 9 studs into one (range/brightness capped), caps every light at
  1.4 brightness / 36 range, turns off light shadows, gives fire lights (Flame/Torch/Coals/Brazier...)
  a warm 255,150,74 at <= 1.15 and tags them "FlickerLight", and caps glow emitters (VfxFlame 1.3,
  Embers 2, Sparkle/Sparks 2.2, Glow 1.2 ...). Dynamic lights (bioluminescence, beacons, time gates)
  are skipped. Applied to the saved place: 1492 -> 1330 lights (162 merged, 469 clamped); a second
  run changes nothing.
- `CampBuilder` campfire 20 / 1.15 warm, lanterns 20 / 1.1. `VfxEmitters` flame/ember/spark/glow
  brightness lowered. `WorldFXController`: soft per-light flicker for FlickerLight lights near the
  camera; bioluminescence and time-gate lights toned down. `PerfController` treats the Mines as decor
  and honours ore veins' Depleted flag.
- Runtime lights: `Vfx.Light` keeps at most 8 flash lights, re-uses a live light near the same spot
  instead of stacking another, one Heartbeat fades them all; ground fire, dino status/breath,
  ultimate and glow-lure lights lowered.
- Post: Night Exposure 0.15 (was 0.4), Bloom per phase ~0.35-0.6 with thresholds 1.5-2 (was
  1.2 / 0.85), caves Bloom 0.7 / threshold 1.2.

**Day/night + Blood Moon.** `DayNightClock` ClockTime is now a cubic Hermite per phase (same start and
end times, continuous rate - no speed kinks at dawn/dusk). Fireflies fade in/out. Blood Moon blends in
over 45 s and out over 30 s (smoothstep), deep-red ambient/atmosphere at comfortable exposure, and a
red tint on the real moon: `LightingController` puts a BillboardGui on the moon's direction
(PH_BloodMoon, follows Lighting:GetMoonDirection, hidden in caves/below the horizon). Same epoch
attributes as before, so it stays in sync for everyone.

**UI.**
- Equip lag + scroll resets: every app rebuilt ALL its cards (each a 3D ViewportFrame model + ink
  copies) on every ClientData change, even while the tablet was closed - equipping a gun or a kill
  that dropped a material rebuilt Gear/Inventory/Crafting/Armory/Garage behind the scenes (Gear twice),
  and emptying the grid threw the list back to the top. Now `ShopKit.BeginCards / Card / EndCards`
  keep every card whose look did not change (signature attribute CardSig; models built lazily, only
  for new cards; kept cards run the latest click callbacks), remove stale ones and keep the
  CanvasPosition. `Tablet.Showing(app)`: closed apps skip redraws (OnOpen catches up). The BAG
  (`BackpackUI`) and the materials grid are keyed the same way; changing tabs still starts at the top.
- Text: `TextFit`'s minimum size is now capped at the label's real (UIScale'd) height - on small/phone
  screens a fixed 8-px minimum pushed text out of ~7-px boxes.

**Z-fighting.** `Polish.FinishWorld()` (new) = FixZFighting(World + Landscape) + LightBudget. Partial
rebuild tools never re-ran the polish - Bridges.Build, Ground.BuildAsync / RebuildAt /
RebuildChangedAsync and WorldBuilder.RebuildNodes now end with it. The saved place had 239 coplanar
face pairs left; fixed (re-scan: 0). Runtime-built geometry scanned in a playtest: 0.

**Boss animations.** `client/Controllers/BossAnims.luau` (new) layers each boss's own character on top
of DinoClient's pose (Motor6D Transforms only - AI, hitboxes and timings untouched): a signature idle
(Rex prowl, Gummy jiggle, Wind-Up tick, Mammoth shiver, Volcano smoulder, Trike pawing...), its own
stride (weight, swagger, crouch, bounce), heavier attack wind-up/follow-through, its own hit reaction
(snarl, shrug, jelly wobble, clank, flicker) and a one-off thrash when ENRAGED. Every boss power used
to play the same rear-up roar; now announce()'s power name picks a pose: Slam, SkyCast, Breath,
Charge, Guard, Spin, Summon or Roar, driven by the same AbilityAt/BossPowerAt timestamps.

**Outlines.** The themed dino models (Ice_/Toy_/Candy_/Pirate_, 25 of them) had no Outline attribute,
so dinos in those biomes had no cartoon outline - `DinoBuilder` now flags every template build.
`InkOutlines` fades each outline out over the last 45% of its reach, and the reach is capped by the
fog (Atmosphere density / FogEnd), so no crisp black shapes float in fog; outlines fade in instead of
popping; DepthMode stays Occluded (never through scenery).

**Item glows.** `shared/Modules/ItemGlow.luau` (new): one light per glowing item part, two presets -
Gear (8 range / 1 brightness) for held, worn and placed gear and Beacon (20 / 1.4) for pickups and
the tesla coil; no shadows. Used by ItemModels (void pick), ArmorModels (boss armour gem),
BackpackBuilder (Chronos vault), DeployModels (turret eye, tesla coil), FishModels, SupplyDrop beacon
(was 26 / 3), Cargo bag (was 14 / 2) and the signal flare (was 40 / 4, now 32 / 2).

**Tested (Studio playtest):** no script errors; equip from the BAG with the list scrolled - scroll kept,
3 of 43 tiles rebuilt; frame time across equips avg 27 ms / max 72 ms and around dino kills max 58 ms
(Studio window baseline ~26 ms, no ~1 s spikes); ShopKit reconcile 41/43 cards kept, scroll kept;
fight with the night boss + raptor/gallimimus packs + weapon swaps avg 32 ms / p99 114 ms; boss powers
show distinct poses (Thorn Volley head to the sky, Jungle Stampede crouch); outline fade values by
distance; Blood Moon blend sampled over 45 s (no steps), red moon visible, scene readable. Not
covered: a real phone (only design-unit text checks in the small Studio window), MicroProfiler
captures (frame-time monitors used instead).

## v146 - Our own sun, moon and Blood Moon; the sky sweeps at each phase change

**The sky holds still, then sweeps.** The sun and moon no longer drift with the clock. Each phase
holds one spot (`Config.DayNight.SkyHold`: Dawn = sun just over the eastern hills, Day = sun high in
the west, Dusk = sun sinking on the western horizon, Night = moon 40 deg up in the east), so shadows
stay still through a phase. When the next phase starts, the sky sweeps to the new spot in one clear,
eased glide (5-10 s depending on how far: `SkyMove`), with a small settle past the spot at the end.
Night to Dawn: the moon arcs across and sets in the west while the sun comes up in the east.
Dusk to Night: the sun drops below the horizon while the moon rises. The lighting preset (sky colour,
fog, ambient, grading) now blends per phase, from the old phase's preset over the sweep (x1.6), so
the whole scene changes together. It is all computed from server time
(`DayNightClock.GetSky` / `GetClockTime` / `GetPresetBlend`), so everyone sees the same sweep at the
same moment. `Keyframes` is gone from the config.

**Our own sun, moon and Blood Moon.** `client/Controllers/SkyBodies.luau` (new) replaces Roblox's
small stock discs (the Sky's sun/moon angular size is set to 0 on the client; stars stay). Each body
is one BillboardGui 700 studs out along the real sun/moon direction, so it sits exactly where the
light comes from, and nearby hills, trees and buildings still hide it:
- SUN: layered warm glow, 12 chunky cartoon rays with ink edges that slowly turn, an ink-outlined
  gradient disc with a rim and shine. Near the horizon it grows, deepens to orange-red and is drawn
  nearer and brighter, so the haze doesn't wash it out.
- MOON: 8.5 deg, a pale gradient disc with craters, soft shading, ink outline, blue halo and glow.
- BLOOD MOON: the moon turns deep red with `BloodMoonAmount` (craters darken, it grows a little),
  with a breathing red glow and a slowly turning red corona ring. This replaces v145's tinted copy
  of the stock moon (PH_BloodMoon).
- During a sweep the rays spin up, and both bodies leave a short comet trail of 8 afterglows along
  their path.
It adds no lights and no particles: about 180 GUI objects and ~0.035 ms per frame. Colours are only
rewritten when the sun's height or the Blood Moon amount changes. Everything is hidden underground
and fades in thick weather.

**Tested (Studio playtest):** sweep timings Dawn 9.6 s / Day 8.8 s / Dusk 5.0 s / Night 5.4 s, top speed
~28 deg/s; screenshots of every hold (dawn sunrise, day sun, dusk sun behind the town roofs, night
moon), mid-sweep with the comet trail, and the Blood Moon after 50 s; trail values sampled through a
whole sweep; no script errors. Not covered: a real phone.


## v147 - Phone pass: one smart FIRE button, auto reload, aim assist, tidy UI, visible moon

The owner tried the game on a phone: buttons off-centre, notifications in the middle of the screen,
the Journey card and the "now entering" banner covering half the view, hard to hit dinos, no moon,
and the sun showing through mountains.

**Buttons (`client/UI/MobileControls.luau`).** The HEAL and THROW buttons are gone. The big FIRE button
now changes with what you hold: HEAL (bandage/syringe, pink, shows x count), THROW (grenades),
PLACE (bait), the gadget's verb (MINE / CAST / GRAPPLE / GOGGLES), SWING for melee, FIRE for guns
(sub text shows ammo, or RELOAD while reloading). AIM and RELOAD hide when you are not holding a gun.
New tidy layout: JUMP in the corner, the big button, then the small buttons packed evenly on one ring
around it (only visible ones take a place), Capture / Evolve on an outer ring. Each mode (Ranger,
Passenger, Dino, Drive, Gunner, Downed) has its own list. G / H keys still heal / throw on PC (no
on-screen buttons for them any more).

**Auto reload (`CombatController`).** Empty mag: reloads by itself. On phones it also tops up a
part-empty mag after 1.6 s without shooting.

**Aim assist (`client/Controllers/AimAssist.luau`, new, phones only).** A shot fired within 3 deg of a
dino's body goes in; out to 8 deg it bends part of the way (less the further off), so a real miss
still misses. While FIRE is held the view drifts gently toward that dino (max 22 deg/s, uses
`CameraController.Nudge`). Only dinos you can hurt and can see (no pets, allies, player dinos; walls
and bushes block it). Tested: 3.3 deg off the body = hit with assist (miss without), 5.8 deg off = still
a miss.

**Journey card (`TutorialUI`).** On touch it is a slim one-line strip (goal + distance) at the top. It
opens fully for 6 s when a new goal appears (only once the card is actually on screen), and a tap
opens/closes it. Smaller edge arrow (circles the crosshair) and completion pop.

**Notifications (`NotifyUI`).** On phones toasts sit at the top just under the Journey strip (or the
compass), smaller, newest 2 only. The rare-item banner is half size and up high.

**Banners.** "Now entering <area>" (`BiomeBannerUI`) on phones: a slim name strip just above the quick
bar, no description, shorter hold. The landmark-found card (`DiscoveryUI`) also small and low.

**Sun and moon (`SkyBodies`).** Now drawn on a screen layer under the HUD (ScreenGui `PH_Sky`,
DeviceSafeInsets + IgnoreGuiInset so it lines up with the camera; ScreenInsets.None was ~60 px off on
an iPhone) instead of BillboardGuis 700 studs out, which sat in front of far mountains and got fogged
grey. Rays from the camera (centre + 4 round the edge, ~12 times a second, out to 6000 studs, see-through
parts ignored) fade a body out behind mountains, hills and buildings. `Config.DayNight.SkyHold.Night`
21.0 -> 19.8, so the moon is ~24 deg up instead of ~40 (it was above the top of the screen).

**Tested (Studio, Device Simulator iPhone 17 Pro, then iPhone 7 and Galaxy A06):** layout on all three,
HEAL x10 with a bandage, auto reload after a burst, aim-assist numbers above, Journey strip compact /
6 s expand / tap, toast under the strip, Fernwood banner above the quick bar, moon visible at night,
sun hidden behind a cliff and in the right spot in open sky, no script errors. Not covered: a real
phone; the Dino / Drive / Gunner button rings were only checked in code.
## v148 - Sky that sits behind things, Blood Moon, 3D block clouds, SPRINT off the quick bar

**SPRINT over UTILITY (`MobileControls`).** On wide phones the first ring slot (bottom-left of FIRE /
USE) sat on top of the quick bar's UTILITY (flip) button; with a melee weapon that slot is SPRINT.
The ring now measures the quick bar (`PH_HUD.Root.QuickBar` + its BAG / UTILITY buttons, re-read 4x a
second) and starts at the first angle where the button clears it by 6 px. The rest are spread up to
where the full ring would end, so nothing reaches round into JUMP; if that squeezes them the ring
gets a little wider so buttons never touch. Tested on iPhone 17 Pro: gun = RELOAD 9 px clear of
UTILITY, melee = SPRINT beside USE.

**Sun / moon behind things, cut not faded (`SkyBodies`, rewritten).** The discs are back in the Sky
object's sun and moon slots, with our own textures (`tools/sky_textures.py` -> `assets/sky/*.png`,
uploaded as Images: sun 73130914012674, moon 107949470517561, blood moon 101842468828250). The engine
draws those behind everything, so a roof, a mountain or your own character covers exactly the part
in front of it (half behind a roof = half shown) and fog never greys them. Sky textures are ADDED to
the sky colour, so they are light on black: the sun is white-hot at midday, gold with chunky rays at
dawn / dusk. Angular size = wanted disc size / the disc's share of the texture (sun 0.36, moon 0.62).
The client sets them every frame only when they change (and again if the Sky is ever replaced); the
place's Sky keeps the stock textures for Edit mode.
* Moon 8.5 -> 11 deg, a bit bigger low in the sky.
* Blood Moon: past half way in, the moon swaps to the red texture, grows 22% and gets a soft red glow
  that breathes on the screen layer (hidden when something is in front). It was there before, just
  rare: `Config.DayNight.BloodMoon.Chance` = 1 in 6 nights (admin / debug "BloodMoon" forces one).
* The screen-layer discs / rays / craters are gone; only the sweep trails and the blood glow remain.

**Clouds (`client/Controllers/SkyClouds.luau`, new).** 22 (phones) / 34 chunky block clouds, client
only: a slab on a 4-stud grid, 2-5 boxy puffs on top, a shaded underside, sometimes a side lump.
Y 430-580 (above the highest peak, 338), over +-2600 studs, drifting 7 studs/s and wrapping. No
collisions / queries / touches / shadows; one BulkMoveTo 20x a second. They stay out of the world
until the loading screen's flyover is over (`LoadingScreen` sets player attribute `PH_Loaded`; 2 min
fallback) and while the intro plays (`PH_IntroState`), then fade in over 4 s; hidden in caves.

**Tested (Studio, iPhone 17 Pro sim):** no clouds during the loading flyover, in after it; button
rects above; midday + evening sun; night moon 11 deg; a Blood Moon rolled - red texture + glow; a roof
edge cutting the Blood Moon in half; clouds from the ground and from a mountain; no script errors.
Not covered: a real phone (frame rate with the clouds), the Dino / Drive ring layouts.
## v149 - Downed tint edge to edge, own revive prompt hidden, smaller bag + quick bar, ADMIN tab

**Full-screen tints reach the real screen edges (`client/UI/FullBleed.luau`, new).** On notched phones
every ScreenGui lays out inside the safe area and clips to it, so the red DOWNED tint (and the menu /
popup backdrops) stopped short, leaving bright strips down both sides. FullBleed watches PlayerGui: a
frame straight in a ScreenGui that is full-screen (1x1 scale at 0,0) gets, once it shows a colour or
an image, the gui's `ClipToDeviceSafeArea` off, stretched out to the real edges (measured with a
`ScreenInsets.None` probe gui) and a UIPadding of the same amount so its contents don't move.
Transparent containers (the HUD root etc.) are left alone. The low-health red edges
(`LowHealthController`), the hit flash (`HitFeedbackController`) and the Elder intro letterbox
(`ElderFx`) are now `ScreenInsets.None` too - the low-health edges were the "dark box" in the middle
of the downed screen. (The intro cutscene keeps its insets: its HOLD TO SKIP sits in the corner.)

**Your own revive prompt.** The downed player saw "Revive" with their own name on it. The prompt now
carries `OwnerId`, and CargoUI already hides prompts with your OwnerId on your screen.

**Phones: smaller bag panel + quick bar.** Backpack pill 0.56 -> 0.42 base scale (`CargoUI`), quick
bar 0.67 -> 0.56 (`HUD`).

**ADMIN tab** (phones) sits right after Roblox's own buttons, from `GuiService.TopbarInset` in a
DeviceSafeInsets gui (it was at a fixed x, under the chat button on real phones).

**Tested (Studio, iPhone 17 Pro sim):** downed screen tinted edge to edge (also the KNOCKED OUT
screen), own revive prompt disabled, ADMIN tab just right of the Roblox buttons, no overlaps between
HUD / buttons (rect check), no script errors.
## v150 - Phone screen decluttered (one thing at a time, smaller pop-ups)

The owner's phone (same screen as the iPhone 17 Pro sim) showed everything piled on top of each
other: CLASS RANK UP over the Journey card, the streak pop behind it, two toasts, kill feed lines in
the middle, big pickup rows. Phones only:
* **Compass hidden** (`HUD`). The top middle is now just the day dial and the Journey card right under
  it (`TutorialUI` follows the dial when the compass is hidden). The Journey arrow round the
  crosshair and the MAP show the way.
* **No kill feed** (`HUD.FeedEntry` returns on phones): it repeated the "+75 Credits" pickup row.
* **Big titles half size, one shared spot** (`UltimateUI`): CLASS RANK UP / ULTIMATE / DOUBLE KILL
  scale to ~0.53 (vpY/760, 0.42-0.62) at 52% height (under the Journey card, over the quick bar).
  A new one replaces the old; a streak doesn't show over a rank-up (its sound still plays).
  ULTIMATE READY 0.7.
* **Level-up card** (`LevelUI`) smaller (vpY/800, 0.4-0.6) and lower (56%).
* **Toasts** (`NotifyUI`): newest ONE only, a bit smaller, 3 s, first sentence only
  ("BACKPACK FULL! (Field Satchel)").
* **Pickup rows** (`PickupFeedUI`): 2 rows, smaller (vpY/900, 0.42-0.62), no subtitle line.

**Tested (Studio, iPhone 17 Pro sim):** rank-up + streak + pickups + bag-full + kill feed fired
together: one toast, one small title in the middle, 2 small rows top right, no kill feed, Journey
card right under the dial; no script errors.
## v151 - Class gear redrawn + black outline

The owner said the class accessories looked bad. `Shared/Modules/ClassGear` redraws all 8 sets
bigger and chunkier, in the blocky cartoon style: stacked-block domes with a lighter top and a darker
trim, "pixel round" crossed boxes instead of cylinders (new local builders box / round / drum / ring
/ dome).
* Field Medic: white cap with a big red cross + red band, head mirror, red-cross armband, first-aid kit.
* Wrangler: tall pinched cowboy hat, curled brim, gold buckle, red neck bandana, rope lasso rings.
* Paleo-Engineer: round hard hat with ridge, glowing headlamp, goggles, big red-handled wrench + pouch.
* Tracker: floppy bucket hat with a drooping brim, orange/yellow feather, face bandana with a knot,
  blocky binoculars.
* Pyro-Vulcanist: welding helmet, glowing visor slit, big neon flame crest, red fuel tank.
* Apex Hunter: tall pith helmet with a front peak, bone trophy teeth on the band, hunting knife.
* Chronoshifter: brass goggles with glowing lenses, gold clock halo with cyan gems and a floating
  hourglass, gold pocket watch.
* Beastmaster: dino-skull helmet (snout, eye holes, nostrils, teeth, curved horns, back spikes),
  claw charm + fur pouch.
**Black outline:** the gear model is tagged `Ink`, so `InkOutlines` draws it (your own gear always;
other players' in range). The class picker (`ClassPicker`) adds a `ViewportInk` copy of the gear that
turns with you (gear model PrimaryPart set so its pivot follows); `ViewportInk` now strips welds from
its black copy.
**Tested (Studio):** all 8 sets on a lineup with outlines, Wrangler / Beastmaster / Chronoshifter on
a real avatar in game (outline on), picker shows the outline copy (no welds); no script errors.
## v152 - Capturing made crystal clear + dinos fight instead of just running
The capture goal never said WHAT captures a dino, and gentle dinos bolted faster than you can sprint.
- **Capture guide (client/UI/TutorialUI.luau):** the Journey "CAPTURE A DINO" card now walks you through it
  live, one stage at a time (`captureStage()`), with its own hint and marker each:
  get the Lullaby Conch (marker: ARMORY, says how many Credits you still need) -> "Hold your LULLABY CONCH:
  press [n]" (the real gun-bar slot) -> "Aim at a dino and play the Conch until its SLEEP bar is full"
  (marker: the nearest easy dino) -> "It's ASLEEP! HOLD [E] / the CAPTURE button" (marker: the sleeping
  dino). The card pops open again at every stage on phones.
- **Free Conch (server/Services/JourneyService.luau):** reaching the capture goal gives you a Lullaby Conch
  if you don't own one (toast + pickup card, it lands on the gun bar). No more 3,500 Credit wall at Level 6.
- **Sleep you can see (client/Controllers/DinoClient.luau):** nametag gets a blue SLEEP bar while the Conch
  works ("SLEEPY n%"), then a big yellow "ASLEEP! CAPTURE IT  12s" countdown. Sleepy / sleeping dinos always
  show their tag (not hidden behind ferns).
- **Conch up close (server/Services/WeaponPowers.luau):** anything near and roughly in front hears the song
  (the narrow cone used to miss a dino right in front of you).
- **Dinos (server/Services/DinoService.luau):** gentle dinos run at most 18 studs/s (you sprint 27) for 3.5 s,
  then stand TIRED (panting, 3.5 s); hits no longer keep them running forever. Walking up only makes them
  trot off a little ("Shy"), they don't stampede. A sleepy dino (50%+) only stumbles off at a walk, and the
  Conch slows dinos more the sleepier they get (down to half speed). Big gentle dinos (Parasaurolophus,
  now Damage 8) turn and DEFEND for 7 s (honk + headbutt) instead of fleeing. Hurt predators only break
  off at 12% HP and limp away at a walk. Day dinos no longer head home mid-fight at night.
- Texts: Journey hint, Wrangler class/perks/ult, Ranger + "scoped rifles" perks (now "long-range weapons"),
  the Triceratops quest, loading tip and Journal no longer mention tranq rifles / darts.
## v153 - Polish pass ("Do 1-9")
1. **Pop-up queue** - new `client/UI/Popups.luau`: `Popups.Busy(except)` / `Popups.WaitTurn(except, calm, maxWait)`.
   Daily Rewards, the tutorial "You're Ready" card, level-up cards and the Controls card now wait their turn
   (intro, loading, tablet, downed, crate, evolve, Field Log all count as "busy"). No more pile-ups on join.
2. **Overlap + dots** - ControlsUI measures the Backpack pill and scales itself into the space below it
   (0.45-1x); if it can't fit it hides. HUD side buttons show ONE red dot at a time (Crate > Quests > Nursery).
3. **Hold to fire** - every weapon except bows repeats while the button is held (was only Automatic ones),
   so the Lullaby Conch / shotguns / launchers fire on hold. Reload requests throttled to 2/s.
4. **Phone check** - Device Simulator (Samsung Galaxy A06): HUD clean, 3 outlines, no errors. ~150 particle
   emitters are on across the map (geysers, camps, spore pods); the engine culls off-screen ones. A real-phone
   test is still needed.
5. **Shorter text** - welcome / ready / level cards (max 4 item tiles, no "+N more"), longest Journey hints.
6. **Captures matter** - `HuntService.CaptureEgg`: first capture of each species that has a Nursery egg gives
   its egg (then 12/6/3/1% by rarity); needs the Nursery (Level 5); full nests -> a toast. Journal shows
   CAUGHT / HUNTED counts and milestones say "Caught"/"Hunted".
7. **Fuller world** - MaxDinosPerPlayer 6 -> 8; tiny dinos (Size < 3) count as half.
8. **Fight feel** - `InkOutlines.Flash(model, strength)`: dinos flash white when hit (reuses the outline
   Highlight, free). Kill = FOV thump 5, crit = 2. (Damage numbers / hit markers / flinch already existed.)
9. **Small fixes** - ClassGear hip items moved to the back-right of the hips, turned 42 deg (visible from the
   game camera, not under the arm). Biome unlocks give a NEW PLACE GIFT of 250 x level Credits (Riverbend 750,
   Tar Pits 1500, Redstone 2500...) because biome gear cost more than players had saved.
## v154 - Keep your bag, death tips, Spanish, goal pictures, cozy campfire, Big Text, playtime gifts
- **Keep your bag** (CargoService, CargoUI, World.SatchelSeconds 150 -> 240): when you die your cargo drops as
  a satchel YOU can pick back up. Only you can take it for the first 2 minutes (others get "this is X's bag").
  Your own bag shows a "YOUR BAG" marker through walls with distance and time left (red under 30 s).
- **Clearer death screen** (DownedUI): a green TIP card about what got you (by danger class, or the head/horns
  crit tip), and a line that your bag is waiting where you fell.
- **Spanish** (client/UI/Lang + shared/Config/LangEs, Settings > Language: Auto / English / Español; Auto =
  Spanish when the Roblox language is Spanish). Lang watches every label in PlayerGui and swaps known
  English lines (exact, ALL CAPS, touch wording swaps, patterns with numbers) for Spanish; prompts too.
  Unknown lines stay English. Labels with the NoTranslate attribute are skipped. Switching back restores
  English. To add a line: put the exact English text in LangEs.Exact. (Roblox auto-translation in Creator
  Dashboard > Localization can cover the rest.)
- **Goal pictures** (TutorialUI): the tutorial / Journey card has a round picture badge of the goal
  (target, pickaxe, map, moon...) so kids who can't read yet still get it. Phones: left edge, PC: right edge.
- **Cozy campfire** (OutpostBuilder.CozyCampfire at (46, FloorY, 924) on the plaza, built in the place;
  new server CozyService): hold E to roast a marshmallow on a stick = full heal. Roast one at night and stay
  in the base till dawn = COZY NIGHT BONUS +40 Credits. At nightfall, Rangers up to level 12 who are out in
  the wild get "Scared? The BASE and CAMPS are safe".
- **Big Text** (Settings > SCREEN "Bigger text"): TextFit lets every label grow to 1.25x (still capped by its box).
- **Playtime gifts** (Quests.PlayGifts, RetentionService, new PlayGiftUI, Template.PlayGifts): a gift chip by
  the day dial counts down; gifts at 5/10/15/25/35/50/60/90 minutes played today (Credits 100/150/250/300/400,
  Amber 8/15, Fossil Shards 2/3/5; ~1,200 Credits a day in total). Time only counts with a character; resets
  each UTC day. PC: chip right of the dial; phones: left of it. Debug: "GiftTime 300" sets today's seconds.
- Tested in Play (PC + Galaxy A06 sim): gift 1 claim (100 -> 200 CR), Spanish HUD/Journey/death screen,
  bag drop + pick-up, campfire heal (61 -> 100) and dawn bonus (100 -> 140), 0 errors.
## v154b - FREE REWARDS window (playtime gifts + the 4-hour crate together)
- The small gift chip next to the day dial is gone (client/UI/PlayGiftUI deleted). Both free rewards now
  live in ONE window, RetentionUI "FREE REWARDS!", opened by the left-column tile (renamed CRATE -> GIFTS,
  gift picture; its label counts down to whichever free thing is next and says FREE! + red dot when one is ready).
- Top: PLAYTIME GIFTS ribbon, "Played today: N min", and a row of 8 gift boxes (5/10/15/25/35/50/60/90 min)
  with each prize. States: opened (dim + green check), READY (green, spinning sun rays, wiggling box,
  CLAIM!), next (orange, filling timer bar), later (brown, countdown). Tap a ready box: it shakes, bursts,
  "+100 CREDITS" floats up, the check stamps on. A box that isn't ready only says "keep playing".
- Bottom: the FREE CRATE (every 4 h): chest on rays, timer, OPEN IT!, rewards pop out in a grid.
- RetentionService publishes GiftStart (server time; played today = now - GiftStart) and GiftClaimed; the
  claim allows 6 s slack (time counts in 5 s steps).
- Phones: the side column is hidden there, so a GIFTS button sits left of the day dial (countdown / green
  FREE!). The owner's ADMIN tab on phones moved to the left edge under the backpack card.
- Fixed (old bug): the crate window and the Daily Rewards window never freed the mouse, so PC players
  (mouse locked to the crosshair) couldn't click OPEN IT / CLAIM. Both call State.SetMouseFree now.
- Toasts say where to tap ("on the left" on PC, "at the top" on phones); Spanish lines added to LangEs.
- Tested: PC gift claim (+100 CR), not-ready box doesn't claim, crate open (+574 CR, +6 Amber, +3 Shards),
  mouse free while open and locked again after; phone sim layout; 0 errors.
## v155 - Toy-brick UI: our own studs on every window, button and card
- Owner: "the UI looks boring, give it that stud texture, more detail, cool things, for ALL the UI".
- New art 	ools/paint_ui_studs.py (white/grey, tinted): StudSide 137954433092567 (a stud seen from the
  front, sticking up from a brick's top edge) and StudTop 115375571826982 (seen from above, a surface tile).
  Icons.Pre.StudSide / StudTop.
- Cartoon kit (so nearly every screen got it at once):
  - Cartoon.StudTop(brick, color, opts) - a row of studs on a top edge; count from the brick's unscaled
    width; follows the card's ImageColor3 / ImageTransparency (ready / locked states repaint them).
  - Cartoon.StudFace(surface, color, opts) - tiled top-view studs, a whole number of them (TileSize in
    scale); Follow = take the surface's colour.
  - Both re-lay out only when the real size changes, never per frame, never catch clicks. ZIndex: the
    surface's own on Global-layered guis (most of ours), 0 on Sibling ones.
  - Window: studs on the top edge + over the header, a faint studded baseplate in the dark well.
  - GlossButton (>= 34 px tall): a brick with studs on top. Card: any card >= 90x70 (offset size) gets studs
    on top by itself; Studs = "Top" | "Face" | "Both" | false to choose.
  - Text: thick round ink outline (UIStroke "Ink", follows TextTransparency and TextStrokeColor3) instead of
    the 1 px text stroke; titles also get a white-to-gold shine. Labels that asked for no stroke get none.
- Tablet: studs on the slab's top edge and header, in the open app's colour.
- YOU'RE READY / WELCOME cards rebuilt: orange brick with studs, slow sun rays turning behind the card,
  gold rocking title, subtitle on a red ribbon, twinkling sparkles, studded baseplate, tiles that hop in
  one by one with a picture each (rotating rays behind a bobbing icon), nudging arrows, green brick button
  with a pulsing glow. Every animation is a tween the card owns and cancels on close.
- About 150 stud images across the whole UI; 0 errors.
## v156 - Fair nights, a real conch, a sleeping Elder, random caves, tidier tags (NOT TESTED YET)
Studio's MCP connection was down ("Server's protocol version is not supported") so this went in as code only:
no sync, no playtest, no place save. Test everything below as soon as Studio reconnects.
- Night swarm (user: "I get jumped by like 15 dinos" when the gate opens):
  - DinoService spawnLoop: nothing spawns for a player who is InSafeZone (outpost or camp). Dinos used to
    keep spawning round you while you waited inside, piled up at the walls and all came in at once.
  - Hunter cap (perceive + alertGroup): at most 3 wild hunters on one player (level 8+: 4, level 20+: 5).
    Bosses, Apex and dinos you shot yourself don't count against it.
  - Gate grace: HazardService sets LeftBaseAt when you step out of the outpost; for 8 s nothing new starts
    hunting you.
  - Turrets (Config.World Base.Turrets): Falloff 2 -> 1.5, MinScale 0.008 -> 0.03 (a Utahraptor took ~2 a
    shot, now ~4), every hit slows the dino (0.6 for 0.7 s, DamageService.Slow), and with the gate open
    they also shoot wild dinos within 55 studs outside it (GateCover). Still not a kill machine.
- Lullaby Conch (WeaponPowers FIRE.Lullaby): sedates ONE dino (closest to the aim line), not the whole cone,
  and works at half strength on a dino at full health (x0.5 -> x1.25 near death). Fight it, then sing it
  to sleep. Weapon Role text + loading tip updated.
- Cave Elders (MiningService guardianLoop / spawnGuardian, DinoService validTarget):
  - only spawn when someone walks INTO the chamber (the entrance cutscene plays right then); before, they
    woke as soon as anyone entered the cave and roamed the tunnels
  - only target Rangers inside their chamber (LairCenter / LairRadius attributes on the model)
  - with nobody left in the chamber they walk back to the middle; 15 s after everyone leaves the cave
    they despawn (back to sleep, no respawn wait). Teleport leash kept as a last resort.
- Cave RNG (MiningService rerollVein / regrow / shuffleCaves): the built vein spots stay, but the ore in
  each spot is rolled fresh every server start and every regrow (cave Bands by how deep the spot is, with
  some wobble). 6% LUCKY veins come up one ore better (+1 ore, "LUCKY VEIN +1"). ~30% of spots start
  empty. CaveBuilder now exports OreNode / PickOre; MiningService requires ServerStorage.Build.CaveBuilder
  at run time. MiningUI + CaveMapUI drop removed veins from their indexes.
- Studs (Cartoon.StudTop): the row starts after the brick's rounded corner (9-slice SliceCenter x
  SliceScale, or UICorner) and every stud sits fully inside it (AnchorPoint = Position). No more studs
  hanging over the corners.
- Phone clutter, first pass:
  - your own ELDER TROPHIES and rebirth star billboards are hidden from you (PlayerToHideFrom)
  - dino nametags: only the closest 3 (phone) / 5 (PC) show, plus bosses, Elders, sleepy dinos, pinged
    dinos and the one you just hit (DinoClient rankTags / mustShowTag)
- Dino skills "don't work": the code path (keys 1/2/3 + phone buttons -> DinoAbility remote -> handlers)
  reads correctly; needs a live playtest to find. NOT fixed yet.
### v156 tested in Studio (place version 393)
- Studio reconnected. The new Studio blocks execute_luau from reaching 127.0.0.1 ("Request to private/reserved
  IP addresses is not allowed"), so tools/sync.luau no longer works through MCP. v156 went in with the
  multi_edit tool instead, then every changed script was checked against disk (same length + hash, all compile).
  For future syncs: multi_edit per changed script, or paste tools/sync.luau into Studio's command bar by hand.
- Playtest results:
  - cave RNG: all 370 vein spots re-rolled at server start, 116 started empty, 26 LUCKY
  - hunter cap: 12 Utahraptors round a level-1 player at night, only 3 hunting at once
  - Elder: none in the tunnels; spawns with its intro on entering the chamber; walks home and wanders when you
    leave; gone 15 s after you leave the cave. Fix found in testing: the walk-home used "Investigate", which made
    it drift out until the teleport leash caught it; now it uses "Return" with Home = the chamber centre.
  - studs: 18 rows / 115 studs on screen, none over a corner (YOU'RE READY card checked by eye)
  - no script errors in the output
- Note for testing: execute_luau runs in its own VM, so require()-ing a service there gives a dead copy. Drive
  tests through Remotes.DebugCommand (client) or read instance attributes (dino "State").
- Not tested yet: turret damage / stagger / gate cover, gate grace, Lullaby Conch single target, nametag cap
  on a phone, own-trophy billboard hiding.
### v151-v156 PUBLISHED (2026-12-17)
- The user said "Publish it". Published from Studio (File > Publish); Studio confirmed "was published to Roblox".
  The live game now has everything up to v156.
### v157 — Armory back, voxel Pickaxe Stands / Fishing Huts / camps (place version 395)
- **Armory building restored.** It had gone missing from the place; no code deleted it, so it was probably
  deleted in Studio by accident. `OutpostBuilder.RebuildArmory()` rebuilds only the Armory house + yard and keeps the Armory/Gear stands
  that are already inside. `OutpostBuilder.Pieces` now exports the base's voxel kit (fbox, blk, board, stall,
  lantern, lampAt, crate, barrel, bench, ... + Palette) so builders outside the base match it.
- **Stands.luau:** `Stands.Custom(parent, name, F, label, opts, decorate)` = the stand shell for non-app counters
  (no Terminal tag / App attribute); `Stands.Lantern / CartoonText / Blockify` exported; `Stands.Build(..., extra)`
  merges extra opts; `Light = true` uses a lighter dressing (2 guns / 1 shelf) for the camps.
- **Pickaxe Stands (6 caves):** rebuilt as a striped market stall "PICKAXES & FORGE": stand shell counter with the 6
  pickaxes on a rack, block forge with Neon coals + fire, anvil on a stump, ore crates, sign post with the cave name.
  Same contract (model "PickaxeStand" + tag, Cave attribute, PrimaryPart = counter, prompt "PickaxeStand").
  `CaveBuilder.RebuildStands()` rebuilds them in place (uses the StandPos attribute / old base position).
- **Fishing Huts:** all blocks (no balls / cylinders), blocky fish, stepped striped gable roof, plank-row deck, base
  block lanterns, Stands.Blockify over the hut. `FishingBuilder.Rebuild()`.
- **Biome camps (6):** rewritten in voxel style. Round studded floor in two shades, a low post-and-rail fence in the
  biome colours (was a tall round-log wall), block gates with torches and "<NAME> CAMP" boards, TRADING POST stall
  (Trader + Armory stands), GEAR stall, block campfire with benches, street lamps, crates (gift-box ribbons in the
  themed biomes), block beacon tower with a flag. Fernwood got its own theme. Same contract (tag Camp, Biome / Radius /
  Center, CampFloor disc, Terminal/Trader stands). `CampBuilder.Rebuild()`. Camps went from 1954 to 3994 parts in total (about 670 each);
  the number of lights is the same (42).
- Note: in Edit, `require` caches a module after its first require. After changing a builder's Source a second time,
  require a Clone of it.
- Tested: every tag and prompt is present (6 PickaxeStand, 2 FishingShop, 6 camps with Trader/Armory/Gear),
  Mining.NearStand / Fishing.NearHut work on the client, no script errors.
- Still open from the big list: mobile UI declutter, dino skills, Gene Lab roster, fishing/mining purpose, voxel caves/ores.
### v158 — Play as a dino: biome Gene Lab, DNA cards, free first dino, phone skill fix (place version 399)
- **Dino skills on phones fixed** (client/UI/MobileControls): the touch hit-test ignored the top-bar inset, so every tap was tested ~58 px above the finger and the small ring buttons (dino abilities, reload, aim) missed. Now adds `GuiService:GetGuiInset()`. PC keys 1/2/3 already worked.
- The dino "Sprint" ability is now called **Dash** (Config.DinoMode), so phones no longer show two SPRINT buttons.
- **Config.DinoForms (new)**: the playable dinos as you MEET them. One group per biome (from SpawnTables, DAY/NIGHT), Caves (Mining.Caves Dinos) and Legends (apex). Themed looks only where `DinoModels.<Theme>_<Species>` exists (Gummy / Toy / Woolly / Shipwreck names). DinoService now uses these theme tables too.
- **Gene Lab** (Apps/GeneLabApp) rewritten: biome tabs (JUNGLE, SHIPWRECK, CANDY, TOY BOX, ICE AGE, MAGMA, CAVES, LEGENDS; "!" when a serum is ready), cards show the themed model and name, plus DAY/NIGHT chip, "PLAY AT LEVEL n" gate, and "YOUR FIRST DINO IS FREE!". Adds the 10 biome creatures (Glyptodon, Smilodon, Gummy Bear, Jelly Bat, Squeaky Toad, Tin Robot, Woolly Rhino, Yeti, Ember Hog, Magma Golem). DNA / sequencing / levels stay per species.
- **Inject plays the look you picked**: DinoMode "Inject" takes the theme (server checks it against DinoForms), transform builds `DinoBuilder.Build(species, size, theme)`, nametag / feed use the form name (player attr DinoFormName).
- **First dino is free** to sequence (only its DNA). **Photos give DNA**: 1 per wild dino you snap (PhotoBy attribute stops repeats; not pets/minions/owned species).
- **DinoRevealUI (new)**: ItemFx DnaGained (small card with the dino, +DNA and its bar), NEW DINO READY! big card when the bar fills, SERUM READY! on sequencing, YOU ARE A ...! on inject (side + the 3 moves). Popups waits for its big card.
- **Journey**: new step "BECOME A DINO!" (Kind Dino) in the Jungle after "HUNT 3 JUNGLE DINOS", with a live 3-stage hint (get DNA / sequence / inject) and marker. Optional "PLAY AS A GUMMY DINO" in Candy Land. Inserting steps shifts players already past them in those chapters by one step. data.DinoTried added to the Template.
- Welcome card's third box is now "BECOME A DINO!"; the controls card says photos give DNA.
- Still to do from the big list: fishing / mining purpose, hand-built voxel caves + voxel ores / fish + ore icons, phone UI declutter (dino HUD, backpack card over buttons, ADMIN over STORE).
### v158 PUBLISHED (2026-12-17)
- The user said "Publish it". Published from Studio (File > Publish).
### v159 — Random voxel caves, fishing & mining with a purpose, phone UI tidy-up (place version 407)
- **Random voxel caves (build/CaveBuilder rewritten).** Caves are no longer carved Roblox terrain. Each cave is a
  maze of studded voxel blocks (floor, stepped ceiling, three wall bands, ledges; greedy-meshed, ~7k blocks a cave,
  ~13k for Magma) in World.CaveRock.<id>, coloured per theme. `CaveBuilder.Generate(cave, seed)` builds a NEW maze
  from a seed: layout, chambers, ore veins, decor, dino spawns, deep lift spot and the map string (cave folder
  attributes Map + Seed). The entrance sleeve / Pickaxe Stand live in an "Entrance" folder and are kept.
  `CaveBuilder.Build(world)` only builds the outside if the stand is missing. ClearTerrain removes the old terrain caves.
- **A new layout every server start:** MiningService.Init calls Generate for every cave with a random seed
  (~50-80 s in the background; the saved layout is used until then). `MiningService.CavesReady` turns true after;
  console prints "[MiningService] 6 caves rolled". Explored map tiles reset per layout (m.ExploredSeed); CaveMapUI
  rebuilds when the Map attribute changes. GroundFilter / DinoService cave ground include World.CaveRock.
- **Ore veins** are voxel crystal clusters. **Ore icons:** the MINE tag shows the ore's picture (ItemMedal), and every
  vein within 60 studs gets a small ORE BUBBLE (billboard picture of its ore; hidden while broken or while aimed at).
- **GEODES (Config.Mining GeodeChance / GeodeMax 25 / GeodePrizes / GeodeOre):** breaking a vein sometimes drops a geode
  (rarer ore = more often; "GEODE!" bonus). Pickaxe Stand > SELL ORE has a GEODES row: CRACK! opens one with a shake +
  pop reveal (Credits / Amber / ore you can mine / Fossil Shards / Amber JACKPOT / rare GeodeCarbine). Server
  `Mining` remote "Crack" (needs the stand).
- **Fish sizes + GOLDEN fish (Config.Fishing):** every fish rolls a Size (0.65-1.3, sometimes a TROPHY 1.4-1.9) and a
  weight in kg (Kg x Size^3). TROPHY pays a bonus on the spot; ~1 in 40 is GOLDEN (gold model, pays Amber + extra,
  server feed). FishModels.Build(id, { Size, Golden }) + Fishing.ModelScale (a minnow is small, a sturgeon huge).
- **Catch card:** the real 3D fish spins in the medal at its size (gold if golden), with the size word + kg, and tags
  GOLDEN / NEW IN YOUR FISH BOOK / NEW RECORD / TROPHY BONUS.
- **FISH BOOK** (Fishing Hut tab, was FISH LOG): every new species pays (BookReward by rarity), your best kg per fish,
  a crown for a golden one, and milestones at 5 / 10 / 15 kinds (Credits + Amber). Profile Fishing.Book[id] = { Kg, Gold }.
- **DAILY ORDERS** (new Config.Orders, server/Services/OrderService, client/UI/OrdersKit): an ORDERS tab at the Fishing
  Hut and the Pickaxe Stand. Three orders a day per board (EASY / MEDIUM / HARD: "bring 4 Mud Skippers"), the same on
  server and client (from UserId + day + what you could reach that day). Pays Credits (1.6x the sell price) + Amber
  (6 / 14 / 30) and +400 CR +20 Amber for all three. Remotes: Fishing / Mining "Orders" (make today's) and "Order" i
  (hand in; at the hut / stand). Stored as Fishing.Orders / Mining.Orders = { Day, Ctx, Done = {"1".."3"}, Bonus }.
  A harder order of the same ore always asks for more.
- **Phone UI:** the dino card is now a small readable card at the top-left (name, level, HEALTH / STAMINA / HUNGER / XP,
  TURN HUMAN inside it; the ability list / side chip are left out on phones, the round buttons already have them);
  TURN HUMAN used to sit under the backpack pill and the ADMIN tab. While you're a dino the backpack pill (unless it
  has cargo) and the Ranger tutorial tracker are hidden. The loading screen and the intro letterbox bars now reach the
  real screen edges on notched phones (ScreenInsets None; intro words keep a margin). Checked on the iPhone 17 Pro
  simulator: ADMIN no longer covers STORE and the backpack pill no longer covers buttons.
- **Debug commands:** FishCatch ("Id" or { Id, Size, Golden }: lands a fish and shows its card) and GiveGeodes (n).
- Dev tool: game.ServerStorage.PH_Patch (applies git-diff hunks to a script's Source with a hash + compile check).
- Tested in play: all 6 caves roll on start, every lift + dino spawn stands on a floor block, ore orders pay with
  the bonus, geodes crack, fish card + golden/trophy tags, dino card on a phone, TURN HUMAN works.
### v159 PUBLISHED (2026-12-17)
- Published from Studio (File > Publish). On a real phone the round buttons then pressed the wrong thing (see v160).
### v160 — Phone buttons hit where you tap (place version 409)
- **Bug (from v158):** MobileControls found the tapped button with its own maths: touch Position + GuiService:GetGuiInset().
  That matched Studio's device simulator, but on a real phone the touch Position already counts from the top of the
  screen, so every tap was tested one top bar (~58 px) BELOW the finger: you had to tap above JUMP, and taps pressed
  the button underneath.
- **Fix:** no more position maths. Each button (a TextButton) listens to its own InputBegan, so Roblox decides what the
  finger is on, the same on every device. One finger presses one button (weak `claimed` table). buttonAt() and the
  GuiService import are gone. Release (InputEnded) and FIRE/BITE drag-to-look are unchanged.
- Note: Studio's user_mouse_input does not reach the device simulator, so taps can't be tested from the MCP; test on a phone.
### v160 PUBLISHED (2026-12-18)
- Roblox's version history: v159 = place version 408 (published 2026-12-17 6:39 PM Pacific), v160 = place version 410
  (published 2026-12-18 7:16 AM Pacific). The button fix still needs a real-phone check.
- How to confirm a publish: Studio MCP open_cloud_invoke GET /assets/v1/assets/117158961346097/versions?maxPageSize=8
  (scope asset:read). Live versions have "published": true. File > Publish with nothing new to publish shows
  "Processing place..." but adds no version.
### v161 — Pictures first: every confusing screen rebuilt for younger players
- **Why:** the user said the menus were confusing (no pictures, hard requirements, lots of reading).
- **The idea on every screen:** picture tiles sorted into "what can I do NOW", one big panel with the thing spinning on a
  stage, what you need as pictures with have/need and a green tick, and ONE big button. If something is missing the button
  is FIND <it>, which closes the menu and starts the tracker card + arrow.
- **New shared kits (use these for any new screen):** `UI/PicKit` (List of tiles, Panel, Cost/Slots, FindButton, TopUp, the
  YAY pop-up, short names, colours), `UI/ShopRow` (picture row cards for stands and quests), `UI/FindIt` (where each
  material, dino or place is, and the arrow to it; ores pick the nearest open cave with a good amount of that ore).
- **Rebuilt:** Crafting, Items, Pets/Nursery, Armory, Gene Lab, Quests, Rebirth (+ the KEEP / LOSE / GET screen), Garage,
  Journal (unmet dinos are dark shadows), Pickaxe Stand (6 tabs), Fishing Hut (4 tabs), ore + fish orders.
- **Words:** quest jobs in plain words (Config/Quests), CREDITS on buttons became COINS, no more "geodes"/"log landmarks".
- TutorialUI.Find / StopFinding: the tracker card can show a "FIND IT" goal (with STOP) over the Journey goal.
- After buying, Rebirth and Garage stay on what you bought (a second tap can't buy the next thing).
- Cartoon.Button: labels may shrink to 5 px so tab names aren't cut off on phones.
- Tested in play: every screen on PC and on the iPhone 17 Pro simulator (Garage on PC only); buy a weapon, pickaxe, ride
  and rebirth item, craft at the station, crack a geode, hand in an order, FIND arrows. NOT tested: making a fishing rod,
  mining guns, kits and stand upgrades with the new buttons. No prices or drop rates changed.
### v161 PUBLISHED (2026-12-19)
- Published from Studio (File > Publish) about 11:15 AM Pacific. Live = place version 422 (saved 2026-12-19 10:48 AM
  Pacific), confirmed with "published": true. All 332 scripts in the place were checked against the repo first: same code.
- Still not tested: making a fishing rod, mining guns, kits and stand upgrades with the new buttons; v160's phone button
  fix on a real phone.
- The Studio MCP now refuses requests to 127.0.0.1 (execute_luau: "private/reserved IP addresses is not allowed"), so
  tools/sync.luau could not be run through the MCP this day. ServerStorage.PH_Patch is a leftover dev tool, not in the repo.
### v162 — Bridges on solid ground, no flicker, HIDE UI button (place version 432, published with v163 as version 436)
- **Bridges:** some bridge ends led into a pond or hung in the air. `WorldShape.BRIDGE_ENDS` now pins all 12 bridges, and
  `WorldShape.Landings` gives each end a flat dry apron (no pond, tar, ice, mound or tower inside) joined to the road.
  - Roads are still planned without the landings (`WorldShape.WithoutLandings`), so no road cell moved.
  - New `Ground.RebuildChunksAsync({ "3_4", ... })` rebuilds only some ground chunks. 26 chunks, the 12 bridges and their
    gates were rebuilt, the swimmable water under the new land was removed and 45 props were moved to the new height.
- **Flicker (z-fighting):** `Polish.FixZFighting` gives every overlapping face its own level (0.05 studs apart) instead of
  pushing pair by pair, also looks at the flat ends of cylinders and at parts with decals, and has a report mode
  (`FixZFighting(roots, nil, list)` only lists the pairs).
  - Things built fresh on every server get the pass there too: caves, lifts and the Hall of Elders at the very end of
    MiningService's start-up (nobody waits for it), and each ore vein when it grows back. FishingBuilder runs it itself.
    Geyser pads no longer lie level with the ground.
  - Live server scan: 4,201 pairs before, 7 after (small spots deep in the caves). Saved map: 0.
- **HIDE UI** (`UI/HideUI`, `State.HideUI`): key U, a button in the top bar on PC, a HIDE / SHOW pill under the money strip on
  phones. Stays: health, quick bar + BAG, backpack card, ammo, crosshair, boss bar, dino / vehicle panels, phone action
  buttons, MENU, warnings, all menus. Hides: the rest (its TUCK list: compass, day dial, money, left buttons, tracker card +
  arrow, class + level chips, squad cards, kill and pickup feeds, cave map, controls card, ADMIN tab), the biome banner and
  Roblox's player list. Hidden panels wait in an invisible frame "HiddenUI" inside their own parent and keep updating.
  Survives respawning, isn't saved between visits. New screen furniture that isn't vital: add it to TUCK.
- Tested in play: walked all 12 bridges road to road at level 40 (no swimming); HIDE on PC (key, respawn, tablet open) and
  on the iPhone 17 Pro simulator (pill). Studio's simulated clicks land 62 px left and 20 px up there: aim that much further.
- Not tested: a real phone, tablets, HIDE inside caves / vehicles / Dino Mode. No controller button for HIDE yet.
- `workspace.RestyleTest` (the old off-map test area) still has flicker; players never see it.

## v163 — UI sizes on PC, one font, text that fits its box, sounds for everything (place version 436, published 2026-12-21 together with v162)
- **Size (PC only, phones unchanged):** new `Device.HudScale()` (on-screen HUD: clamp(min(w/1800, h/1040), 0.6, 0.9) → 74 % on a
  1366 x 768 laptop, 90 % at 1080p; it used to be 96–110 %) and `Device.MenuScale()` (windows: clamp(min(w/1500, h/880), 0.6, 1)).
  Both are 1 on phones. Used by HUD, FishingUI, the tutorial tracker + big panel, the day dial (it had no scale on PC),
  the cargo pill, controls card, pickup feed, `Cartoon.FitToScreen` (every shop window), Backpack, Fishing Hut, Pickaxe Stand,
  DigUI, MiningUI and the PicKit "Yay" card. New screens: size them with these two.
- **Tablet on PC** now takes about 76 % x 80 % of the screen (cap 120 %) instead of filling it (up to 155 %), and Roblox's
  player list hides while the tablet or any menu is open (it covered the tablet's red X). HideUI's loop does it.
- **Tutorial arrow** on PC goes round an oval in the middle of the screen, not along the edges (it sat on the class chip).
- **Font:** the theme's Display font (and the loading screen's) was Gotham Heavy, a square font next to the round cartoon ones.
  It's Fredoka One now; also the damage-number font (CombatFx) and the SkyCourse / Supply Drop sign subtitles. Titles stay
  Luckiest Guy. The intro (Kit / Lab / Overlay) keeps its own fonts on purpose.
- **Text fits its box (TextFit):** text is never taller than 84 % of its box. Labels TextFit makes scaled also follow the
  UIScale above them; labels their builder already made TextScaled (most of the HUD and the Cartoon kit) keep their own
  maximum but get the same 84 % cap (`trim`, which also tracks later changes to their constraint).
- **Sounds for everything:** new Fx `ScanPulse`, `DinoCall`, `Goggles`, `Spray`, `Toast`, `TabletClose`.
  - Motion Scanner, Dino Call, night-vision on/off, Scent Mask spray, tablet close, the U key, and every toast message
    (Toast, or Warning for warnings) now make a sound.
  - `GameSfxController.FALLBACK`: ItemFx kinds with no sound of their own (Frozen, Encased, SpearStuck, Echo, SlowBubble,
    SugarRush, Haste, RevealRangers, Capture, BiomeUnlocked, DnaGained, DinoUnlocked, DinoTransformed, PetGrew, Stun, Blind,
    Patch, VentHiss, Eruption, Grapple) play one 0.15 s later, only if nothing else played in between.
    `SfxController.LastPlay` (os.clock of the last sound that wasn't a footstep, hover tick or far-off call) tells them.
- Tested in play on simulated 1366 x 768, 1080p and iPhone 17 Pro: no errors, no Gotham left, the tablet's X is clear, and the
  new sounds play (checked by the sounds created). Not tested by ear, nor the fallback sounds from real server events.
  Studio's 3D view captured black during these tests (the Studio window was minimized), so only the UI was looked at.

## v164 — v163's layout fixed on a real 1366 x 768 screen, Aurora Beam sound (place version 437, published with v165 as version 442)
- Looked at the published game on the owner's laptop (1366 x 768, in the Roblox app) and fixed what overlapped:
  - The STORE tile's sun rays and VIP badge sat on the Journey / tutorial card: the left button column now starts under
    the card (`HUD` rescale: topLimit = 70 + 174 px x scale; it was 64).
  - The tutorial / Journey arrow (v163's big oval) floated in the world and sat on the money strip: on PC it now circles
    the crosshair like on phones (radius min(17 % of height, 140), 75 % size).
  - The tablet no longer fills the PC screen, so the backpack card (same DisplayOrder, 40) showed on top of it: the
    tablet is now DisplayOrder 47 (TutorialUI 48, still above it) and its backdrop is darker (0.3).
- **Aurora Beam** had the shock rod's quiet idle hum (9112823813) cut to 0.3 s, so it sounded silent. Now the zap
  (9116275998) restarted on every shot plus a shimmer layer. All 253 sound ids in Config.Audio load (ContentProvider check).
- Tested in a Studio playtest at 1366 x 768 with Studio in front (the 3D view draws then): HUD, tablet, Store, Bag.

## v165 - washed-out look fixed, hand-made looking UI (place version 442, published 2026-12-22; includes v164)
- **Fog was the main washed-out cause:** each biome added thick fog on top of the time of day, so everything past ~100 studs
  turned one flat colour. `LightingController`: BIOME_AIR 0.45 and WEATHER_AIR 0.6 scale the biome / weather fog. The base fog of
  Dawn, Dusk, Night and Blood Moon is lower too (`Config/DayNight`).
- **Light:** Day has cool, deeper shadows, Brightness 2 (3 burned pale walls and sand to white) and more colour. Dusk and Dawn
  more colour; Night a brighter ambient and exposure 0.4, because the fog used to light it.
- **UI art** repainted by `tools/paint_ui_handmade.py` (uneven corners, brush ink line, dry-brush streaks). New ids in
  `Config/Icons`, same sizes and 9-slice rects as before. `Shine` is a separate white brush stroke (ImageColor3 multiplies, so a
  tinted picture can't hold a white highlight).
- **UIKit.HandCorner** = lopsided corners. **Cartoon:** stronger colours, unselected buttons are a darker shade of their own
  colour (no grey), small hand-placed tilts, wiggle on hover, and `Cartoon.Alive`: one on-screen icon hops every 1-2 s through
  ONE shared loop. New icons should use it, not their own loops. Greyish browns warmed in all of client/UI.
- **Compass** (PC) sat under the day dial whenever Roblox's top bar was loaded; it now goes below it (`HUD` rescale).
- **Syncing:** Studio now refuses requests to 127.0.0.1 ("private/reserved IP"), so sync_server.py + sync.luau don't work. This
  update was sent through `execute_luau` + `ScriptEditorService:UpdateSourceAsync`, with a hash check per script.
- Tested in Studio at 1366 x 768 (HUD, tablet Items / Quests / Classes, Store, Bag; day, dusk, night; outpost and jungle) and on
  the iPhone 17 Pro simulator (HUD, Items, before the fog change). Snow and candy were viewed by camera with their fog worked out
  by hand (level 1 gets sent back). The compass was checked with the top bar's height put in by hand.
- Not tested: a real phone, frame rate (this PC was too busy: ~7 fps even with all UI off), dawn, Blood Moon, magma, the bay,
  the toy area, storms, tablet Map / Pets / Settings pages.

## v166 - no more flinging, a useful airboat, fewer words, softer bright spots (place version 456, published with v168)
- **Driving:** `client/Controllers/VehicleDrive` (new) drives every car; `VehicleController` only wraps it. The old code pushed the
  car up with a spring that blew up in lag (2378 studs/s up). The new one follows the ground under four corners, limits how fast a
  car can rise, climbs ledges (`Climb` in Config/Vehicles) and won't climb crates, rocks or trees.
- **Dino hits:** `client/Controllers/Knock` (new) is the ONE place a hit moves your character: capped at 30 sideways / 24 up, a rest
  time between pushes, nothing while seated or downed. New dino moves must keep using the server's `api.Knock`.
- **Airboat:** spawns IN the river when the owner is within 168 studs of it (at the gate road from the base). 40 floating treasure
  crates while an airboat is out (`BoatLootService`, numbers in `Vehicles.BoatLoot`), with an arrow to the nearest one. It drives
  out of rivers and is light enough to float when parked.
- **Finding any ride:** `client/UI/RideUI` (new): name + distance over the car and an arrow until you sit in it.
- **Fewer words:** Skills tab rebuilt (3 columns of pictures; one short line, one number, one button; `Say` texts in
  Config/Classes), class page shows 3 picture powers, about 110 messages shortened (Spanish too), controls card 6 rows,
  map shows "???" for unfound places.
- **Bright spots:** `LightBudget.Surfaces()` caps how light any block can be (.76), glowing blocks (.62) and lava (.42); it runs at
  the end of `Apply()` and was run on the saved place. Time Gate see-through, geysers' glow 6 -> 1.5.
- **Tested** in Studio playtests: airboat out of the river and 100+ studs over land (up speed max 16), crate gives coins, jeep 330 studs
  with turns at 72 studs/s (up speed max 26, no fling), raptor + T-Rex bites and the strongest special pushes (under 1 stud on the
  ground, about 3 in mid-jump), base by day, candy + magma at night, tablet Map / Items / Quests / Pets / Classes / Skills, and
  HUD / Map / Classes / Skills on the iPhone 17 Pro simulator. No script errors.
- **Not tested:** a real phone, two players, real lag, the Garage / Gear / Armory / Store pages after their words changed.
- `StudioDeviceSimulatorService`: use SetDeviceAsync("iphone_17_pro") / StopSimulationAsync(). On that device a simulated click needs
  the button's AbsolutePosition + (62, 20).

## v167 - the whole UI redesigned: new look, new loading screen, new pictures (place version 468, published with v168)
- **Look:** navy wells inside one bright frame colour per window, thick ink outlines, big title font, a large picture poking out of
  each window's corner. Kit art is painted by `tools/paint_ui_kit.py`; everything goes through `client/UI/Cartoon`, `PicKit`,
  `ShopKit`. Never put a UICorner on Card / Btn / Bar 9-slice art.
- **Pictures:** 234 on 7 sheets (`Config/Icons`), rendered as 3D toys in Blender (`tools/blender/icon_studio.py`, one recipe per
  picture) and packed by `tools/pack_icons.py`. `PicKit.PicOf(id)` = the painted picture; guns and swords keep their real 3D model
  (also on the level-up card).
- **Loading screen:** `first/LoadingScreen.client` + `TitleCard`: sunset, T-Rex, Trike, baby in an egg, clock for the O. Art from
  `tools/blender/key_art.py`, `tools/paint_backdrop.py`, `tools/prep_loading_art.py`. It measures its own ScreenGui, not the camera
  (the camera stops at a phone's notch).
- **Words:** Credits are called **Coins** everywhere the player can see (the code id is still `Credits`). Day / night / boss
  messages, Trader, daily prizes and the level-up card are shorter; Spanish follows.
- **`client/UI/Lanes` (new): one big card at a time.** Day/night banner, "now entering" card, level-up card and small messages ask
  it for a free spot below the dial / compass / boss bar / goal strip, and wait for menus and each other. Small messages: 3 at most
  (1 on phones), held back while a level-up card is up. New pop-ups in the middle of the screen should use it.
- **Tested** in Studio playtests at 1365 x 768: loading, intro, HUD, day and night, level-up, area card, downed, all tablet pages,
  Store, Crafting, Garage, Armory, Gene Lab, Journal, Rebirth, Gear, Trader, Pickaxe Stand, Fishing Hut (before its blue colour), daily prize. On the
  iPhone 17 Pro simulator: loading, HUD, night boss, level-up, messages, Pets, Crafting, Classes, daily prize. No script errors.
  Studio and repo scripts matched by hash.
- **Not tested:** a real phone, frame rate, two players, tablets, Spanish on screen, the class picker.

## v168 - be a T-Rex for free, and dino attacks you can really see (place version 487, PUBLISHED 2026-12-23: the live version)
- **Free turn:** new players get a "BE A T-REX! FREE!" card right after the intro, before the tutorial (returning players without a
  dino get it too). One turn per player (`DinoFreeUsed` in the save), numbers in `DinoMode.Free`. Server: `freeTurn` in
  DinoModeService (action "FreeTurn", attributes `DinoFree` / `DinoFreeUntil`), prey keeps coming. Client: `UI/FreeDinoUI` (new):
  offer card, timer, "THAT WAS AWESOME!" card that shows how to get your own dino. "Not now" leaves a small BE A T-REX button
  (PC: above STORE; phone: beside the health card). During the turn everything else on screen is hidden.
- **Attacks:** `Controllers/DinoFx` (new) draws every dino power as big comic art on the screen: jaws that snap shut, claw marks,
  shout rings, flames, spit, heal, comic words (CHOMP! ROOOAR! KABOOM! MISS!), damage numbers, KO!, shake and sound. Art is painted
  by `tools/paint_dino_fx.py`. It uses screen Frames pinned to a point in the world (AlwaysOnTop billboards don't render in Studio).
- **Hits land:** bites are measured from the feet and land on what you aim at (`DinoMode.BiteReach`); lunges, pounces, charges and
  dives push with a LinearVelocity (`push` in DinoModeController) because the Humanoid was braking the old way.
- **`UI/DinoHud` (new):** one row of picture buttons with cooldowns, "TRY IT!" on a power you haven't used. Phones get the same
  pictures on the round buttons; long names show one word (CHARGE). T-Rex "Bite and Shake" is now "Mega Bite".
- **Camera:** `clearView` in DinoClient turns big dinos between you and your camera to glass while you are a dino.
- **Tested** in Studio playtests at 1365 x 768: offer, whole turn, end card, second turn refused, T-Rex, Velociraptor, Triceratops,
  Dilophosaurus, Parasaurolophus and Ashborn Carnotaurus powers. On the iPhone 17 Pro simulator: offer, turn, end card, dying in the
  turn, small button, T-Rex roar, fire breath, Pteranodon flight and dive. No script errors. Studio and repo scripts matched by hash.
- **Not tested:** a real phone, frame rate, two players, the other dinos' powers one by one, Spanish on screen. The T-Rex missed 2 of
  about 12 bites on prey more than 50 studs away while Studio ran at 7-8 fps; cause not found.

## v169 - New music, fight music, a T-Rex turn with a climax, dino zoom + camera, stronger phone aim assist (2026-12-23)
Owner: the music is boring, it doesn't change in a fight, the free T-Rex was anticlimactic, no zoom as a dino, you
can't see the dinos under a big one, better aim assist on phones.
- **Music** (`Config/Audio.Music`, `AudioController`): every mood is a LIST `{ id, volume, start }` (47 APM tracks,
  picked and levelled by measuring loudness, all checked to load). Moods: time of day, each biome, Night, BloodMoon,
  Combat, Boss, Dino, DinoFight, FreeDino, FreeRival, caves. `AudioController.Fight(seconds)` / `FightWon()`; hits
  both ways and the player's `Threat` start the fight track in 0.35 s with a drum hit; 10 s after the last hit the
  exploring tune goes on where it stopped (it is only parked). `PrepareMusic(mood)` loads ahead.
- **Free T-Rex turn**: `FreeDinoUI.entrance()` = camera shot from the ground, ROOOAR, then the title. At 90 s
  `DinoMode.Free.Rival` (giant Spino, 14 bites) comes for you with its own track; beaten = "KING OF THE DINOS!".
  It despawns when the turn ends (it hunted the player as a human in the first test).
- **Dino camera** (`Config/Camera.DinoLarge`): higher, further, `PitchBias` looks down over your head; tree trunks
  no longer pull it in. Zoom 0.55-2.2x: wheel, I / O, right stick click, pinch, ZOOM pill on phones.
- **Seeing small dinos**: the next bite target glows through your body (`updateMark`), and wild dinos count your
  body size (`DinoService.bulk / reachTo / standOff`), so they stand round you instead of inside you.
- **Phone aim assist** (`AimAssist`): lock, magnet (toward the trunk, not the tail), slow-down, bullet bend, lead
  for slow shots, sword swings, gunner seat; a firm drag away lets go. Test: 10.4 deg off -> 3 deg in 0.2 s.
- **Sync note**: Studio now refuses `HttpService` calls to 127.0.0.1 ("private/reserved IP addresses is not
  allowed"), so `tools/sync.luau` can't fetch. v169 went in as exact script edits through the MCP, then both sides
  were compared by hash.
- Not play-tested: boss and cave music, zoom by real pinch / gamepad, camera on dinos other than the T-Rex.
- PUBLISHED 2026-12-23 (place version 493 is live).

## v170 - SURVIVAL MODE, step 1: three places with one code, and the LOBBY (2026-12-23, NOT published, not in the live place)
Owner wants a co-op Survival mode like 99 Nights / Dead Rails: a long lobby hallway with play pads, a big OPEN WORLD portal at the
end, a cutscene into survival, a RANDOM MAP every run, landmarks with small raids and good rewards, all models our own.
Plan: 30 nights, amber generator, The Stalker (black Rex that hates light), a boss every 5 nights, 4 lost scientists, helicopter
ending, Endless. Players keep today's game until everything is ready; the start place is swapped LAST and only with the owner's yes.
- **One code, three places:** `Shared.Modules.Place` reads `ReplicatedStorage.PlaceKind` ("Lobby" / "Survival"; missing = open world).
  Both Main files pick their list of services/controllers from it. Place ids live in `Config/Places` (0 = not made yet).
- **Making a place:** `py PrimalHour/tools/make_place.py Lobby` writes `PrimalHour/places/Lobby.rbxlx` (generated, not in git) ->
  open it in Studio -> insert the kit model 137241538780005 into ServerStorage as `Kit_Fernwood` -> Edit mode:
  `require(game.ServerStorage.Build.PlaceSetup).RunAsync()` (pass `true` only for the copy that goes to Roblox).
- **Lobby** (`build/LobbyBuilder`, `LobbyService`, `LobbyController`, `UI/LobbyUI`): glass time-lab hallway, dinos walking outside, 8 pads
  (SOLO / DUO / TRIO / SQUAD) with a 15 s countdown, GO! and ANYONE/FRIENDS for the leader, class stand, MOST NIGHTS board
  (OrderedDataStore `PH_LB_BestNight`), OPEN WORLD portal, `TimeTunnel` = the fall through time. `TravelService` moves a team with a RunId.
- **Tested** in Studio playtests (computer size and iPhone 17 Pro simulator): loading, camera, pads, countdown, team card, tunnel, portal,
  class picker, no script errors. **Not tested:** real teleports (the places don't exist on Roblox yet), two players, a real phone.
- Still to come in the lobby: daily gifts and the free T-Rex turn.

## v171 - SURVIVAL MODE, step 2: the run itself, first land + first boss (2026-12-23, NOT published, not in the live place)
- **Playing it in Studio:** `py PrimalHour/tools/make_place.py Survival`, open `places/Survival.rbxlx`, insert the kit model, run PlaceSetup
  (same steps as the Lobby in v170), then Play.
- **Numbers:** everything you may want to tune is in `Config/Survival` (clock, generator, bench costs, attacks, raids, Stalker, lives).
- **Map** (`Modules/RunShape` = the plan from a seed, `build/Run/RunBuilder` + `RunProps` = the models): new seed every run; river, trails,
  walls, camp in the middle, 6 raid landmarks in 3 rings (Dino Lab, Raptor Nest, Temple, Amber Cave, Lost Plane, Watchtower).
  120 seeds checked: the two nearest landmarks are always within 130 studs, never closer than 70 to each other.
- **Run** (`SurvivalService`, `Survival/Raids`, `Survival/Stalker`): Day = amber, scrap, berries, chests, raids. Night = packs spread over the
  night, some chew on the generator. Generator empty = lights out. Workbench: light, bandage, trap, shock rod, turret, bag, gun.
  Shared lives; no lives left = GAME OVER, PLAY AGAIN builds a new map (about 4-9 s). Night 5 = Thornjaw Rex.
  DNA from a raid = a T-Rex turn of about 40 s. The Stalker hunts you in the dark and lets go in the light.
- **Screen** (`RunArrival`, `SurvivalController`, `UI/RunUI`): arrival film (tunnel, helicopter, flying dino, crash), hold 1.2 s to skip; dark
  block clouds round the lit land; one small card, one hint at a time, bench, prize card, end screen. What you build at the bench goes
  straight into your hands, and your gun comes back when it stands.
- **Other shared code touched:** DinoService (hunters walk through obstacles, wild dinos leave the camp alone by day), DownedService, DataService
  (a run has its own bag), ItemService, WeaponService, HUD, MobileControls. The OPEN WORLD has not been re-tested with these yet: do that
  before the next publish.
- **Test hook:** in Studio only, `ServerStorage.RunTest:Invoke(name, ...)` -> `SurvivalService.Test`.
- **Tested** in Studio, one player: film + skip, gathering, bench, turret, shock rod, all six raids to the end (waves ended by the test hook),
  Stalker, blackout, dying, game over, play again, boss arriving, T-Rex turn. A bot with perfect aim lived through nights 1 and 3.
  Screens looked at in 1366 x 768 and the iPhone 17 Pro simulator. Fog on / off = same frame rate (about 40 fps in Studio on the laptop).
- **Not tested:** two or more players (reviving), a real phone, killing the boss, Blood Moon, starving, nights 6+, real teleports.
- **Not built yet:** the other five lands and bosses, scientists, radio + helicopter ending, rewards to keep, Endless.

## v172 - Lobby and Survival are on Roblox (2026-12-23)
- Two new places in the PRIMAL HOUR experience (ids in `shared/Config/Places.luau`): **Lobby** 77177898662932
  (Roblox name "osvaldito5's Place: 12242026_2") and **Survival** 116862601856811 ("..._1"). Both published with
  the v171 content and both ids. The live open world (117158961346097) is untouched: still version 493 (v169) and
  still the start place, so players do not see the lobby yet.
- `TravelService.CanGo` also allows trips in Studio when the place belongs to the experience (Studio can test
  teleports between places of the same experience).
- Tested with real teleports in Studio, one player: lobby SOLO pad -> Survival, Survival "Lobby" action -> lobby,
  lobby portal -> live open world. Saves are switched off in Studio, so saves across a trip are NOT tested yet.
- Publishing a place: open `places/<Kind>.rbxlx`, PlaceSetup.RunAsync(true), save, File > Publish As > Primal Hour >
  pick the right place > Overwrite. Never pick "Primal Hour" itself unless the start place is meant.
- **Changing the start place:** Roblox has no switch for it; the lobby must be published OVER 117158961346097. So the
  open world must first be published as another place, then `Places.luau` changes (Lobby = 117158961346097,
  World = the other id) and all three places are published again with the new ids. Needs the owner's yes.
- Still to do: names of the two places, server sizes (both 50; wanted Lobby 24, Survival 5).

## v173 - The lobby is the start place (2026-12-23, owner said yes)
- **Place ids changed.** Everybody who presses Play now lands in the lobby:
  - Lobby = **117158961346097** (the start place, Roblox name "Primal Hour"; live version 496)
  - World = **77177898662932** (the open world, Roblox name "osvaldito5's Place: 12242026_2"; an exact copy of v169)
  - Survival = 116862601856811 ("..._1", live version 6)
- **Careful:** for open world work open place 77177898662932, NOT "Primal Hour". Never run WorldBuilder in the lobby.
- Going back: in the version history of 117158961346097, version 493 is the last live open world.
- Tested after publishing with real teleports in Studio (one player): lobby -> Survival -> lobby -> open world.
  Not tested: saves across a trip in the real game, 2+ players, a real phone.
- The open world (v169 code) has no way back to the lobby yet: players leave and join again.
- Studio: do not start a second Studio while one is open (the computer-use open_application call did that): Roblox
  dropped the sign-in and Publish As only said "Fetch failed" until the owner signed in again.
- Still to do: names of the two places, server sizes (all 50; wanted Lobby 24, Survival 5; needs universe.place:write).

## v174 - Survival plays like a survival game: axe, dragging, grinder, no guns (2026-12-23, PUBLISHED as Survival version 7)
The owner's list, all built (format like 99 Nights; map, names, dinos and models are our own):
- **Calm days.** No wild dinos at all until the light was made bigger once; then 3-5 that only bite when you come close (`Wild.Count`, `Sight`).
- **Start gear:** Old Axe, Old Pickaxe, flashlight, a sack for 5. No gun. Run tools live in `Config/Weapons` (RunAxe1-3, RunPick1-3), only
  defined in the survival place, so the open-world shop never sees them.
- **Breaking things** (`Services/Survival/Gather`): axe = trees (they fall over, 2-5 logs, half the time a seed), pickaxe = amber rocks
  (3 pieces), both = scrap piles. Rocks and scrap grow back at sunrise.
- **Real things** (`Services/Survival/Loose`, models in `shared/Modules/RunItems`): E = into the sack, hold the mouse = drag, X = DROP one,
  Z = flashlight, B = second bar page (E no longer flips the bar there). Phones: TAKE / CARRY / LET GO / DROP buttons. The owner of a dragged
  thing moves it on the client (`Controllers/RunHands`), the server only allows it. At rest things are anchored and you walk through them.
- **Big lamp** eats wood (6) and amber (13). **Grinder** (new, in camp) turns wood (1) and scrap (3) into gears, the workbench money.
- **Chests by distance** (`ChestRings` 140 / 262 studs): Wood, Iron, Gold. A better axe / pickaxe / sack / light / armour replaces the old one.
- **Raids** start only with the red button (hold E) next to the gold chest. Prize: gun by chance (`RaidGun`), else better gear.
- **First night** = tiny Compsognathus only, most go for the lamp. Over the lamp: dino head, how many, falling amber (`Run_Chewers`).
- **Flashlight** drains; batteries lie around (14 a map); one second of light in its face sends the Stalker away (costs 22 %).
- **Armour** in chests (rare): more health, less damage. **Seeds:** DROP = plant, about 3 minutes to a tree you can chop.
- **Tested** in Studio, one player, PC and iPhone 17 Pro simulator: everything above except the last growth step and chopping a grown tree;
  the raid waves were ended by the test hook. A simple bot with the first axe killed 6 of the 10 first-night dinos in 40 s without trouble.
- **Not tested:** 2+ players (two people grabbing one log!), a real phone, nights 3+ with an axe only, the boss with an axe.
- Testing notes: `screen_capture` does not show AlwaysOnTop billboards. `require` from `execute_luau` gets its OWN copy of a module, so
  use real input or `RunTest`. This laptop needs 10-40 s for a map when Studio and the game run together.
- **Published** 2026-12-23: Survival 116862601856811 version 7 (going back = version 6). Lobby and open world were not touched.

## v175 - The campfire opens the map; quiet camp, quiet screen (2026-12-24, NOT published yet)
The owner's list after playing v174, plus the plan from studying 99 Nights (format only; map, names and models are our own):
- **Camp:** only campfire, workbench, grinder and three logs on a round meadow (`build/Run/RunProps`, `RunBuilder`). Beds and the trader join later.
- **Campfire = the map key.** It burns down all the time (`Burn`); fill the bar and it goes up a level by itself (`Generator`: 48 / 90 / 140 / 200 / 260 fuel)
  and the fog moves back (92 / 155 / 230 / 330 studs). Bar over the fire, sign at the fog: "LEVEL 2 opens this".
- **Fog:** black, no see-through, no light on it (Neon, else the sun turns it into slabs), a solid ring behind it, and the server puts anyone past it back.
- **Things** (`shared/Modules/RunItems`): microwave, TV, radio, fan, tire, chair, pan, washer, engine, fuel can... The label over a thing shows
  little pictures: every flame = 6 fuel, every bolt = 1 scrap, every fork = 24 food.
- **Meat:** dinos drop small / normal / big meat by size; put it in the fire, it hops out cooked; E or F eats it. Claws are the trader's money.
- **Chests:** wooden ones never hold better gear, iron ones in about 45 of 100 cases, golden ones often.
- **Nights** (`planNight`): small attack on night 1, BIG one every 3rd night (told the day before, drums at dusk), the Stalker on the others.
  A boss waits for the next big attack, so sleeping past its day does not lose it.
- **Beds** (workbench, 8 scrap): each one makes a night count one day more. **Trader** (`Services/Survival/Trader`): day 2, then every 3rd day, pick 1 of 3.
- **Dinos stand on the ground:** `DinoClient.standOn` finds the floor, `readSoles` + `plant` keep the lowest foot on it while walking.
- **Stalker:** about 13 studs with antlers, twice a player.
- **Screen** (`UI/Plain`, `UI/RunHud`, `UI/RunUI`, `UI/PlainPrompt`): day + one line, thin food bar, small tiles; health only when hurt; small [E] pills
  instead of Roblox's bubbles; no dino names, only a thin bar while it is hurt; no red "dino near" edge.
- **Tested** in Studio, one player, PC and iPhone 17 Pro simulator, with real keys, clicks and taps: feeding, level up, fog wall, cooking, eating, bench,
  beds (day 1 > 4 > 7), trader, sack tray, chests, big attack, Stalker, game over. Feet measured: standing within 0.1 stud, walking within about 0.5 on
  average; on steep steps a foot can still dip for a moment.
- **Not tested:** 2+ players, a real phone, the boss nights, winning at night 30, labels as "always on top" on a real screen, how fast the fire feels over a whole run.
- The shared files DinoClient, DinoService, HUD, MobileControls, PhaseUI, CombatController, UltimateController and HitFeedbackController changed too:
  test the open world and the lobby again before their next publish.
- Next: 4 lost scientists, more to build in camp, diamonds + starter classes, other lands and the ending.

## v176 - real fights, raid buildings, building bench (survival)
Owner's list: better axe/pick only from chests, dinos take a few hits, dinos you can outrun, flashlight cone, meat cooked at the
fire, enemies with roles, head can be hit, no knockback, raids = whole buildings with stages, zoom back, workbench with beds and base building.
- **Fighting** (`Services/Survival/Fighters.luau`, `Config.Survival.Fight`): every dino of the run has a role (model attribute `Role`):
  Chase (runs and bites), Shoot (keeps far away and spits), Ram (marks a stripe, then charges), Tank (slow, a lot of health, marks a circle
  and slams). Dinos with a Role never use `CreatureMoves` (no grabs or throws). First axe: 20 on the body, 30 on the head, up to 38 seen in play; a Velociraptor
  (115) takes 4 hits. Speed cap 14 (you walk 17). Hits never push the player in survival (`Knock.luau`). Night bosses have axe-sized health.
- **Zoom**: mouse wheel, pinch, I/O, R3 (`CameraController`, `CombatController`).
- **Raids** (`Raids.luau`, `RunProps.Fort`): six buildings with one floor plan: 3 rooms, dens at the sides where the dinos come from, gates that
  open when a room is empty, a treasure room with the chest. Walk in to start; everybody out = the room starts again. Roof hides while
  you are inside. They come back stronger after 4 nights.
- **Workbench** (`RunBuilds.luau` models + rules, `Builds.luau` server, `Controllers/RunBuild.luau` placing, `RunUI.luau` window): tabs CAMP
  (beds: every night counts more days, berry farm, cook pot, clock, drill, time gate), BASE (wall, gate, spikes, crate, torch, strong wall,
  radar, hammer, turret) and YOU. The bench has 4 levels, bought with scrap. Click = build, R = turn, X = done; phone: BUILD / TURN / DONE.
  Dinos bite walls that are in the way, spikes hurt them.
- **Cooking**: raw meat in the sack + standing at the fire = E / COOK cooks all of it.
- **Flashlight cone**: `PlaceSetup` cuts it from blocks (`ReplicatedStorage.RunModels.LightCone`), so RunAsync must run before a publish.
- Better axe and pick: no recipe; only from iron chests (tier 2) and golden chests (tier 3), by luck.
- Checked in Studio: 374 scripts compile, real clicks on PC, phone simulator, one raid played to the chest with test damage, beds (night 2 -> 6
  with three), crate, spikes + walls, leaving a raid, one big attack. NOT checked: two or more players, a whole run by hand, and the
  lobby / open world with the shared-code changes (test them before their next publish).
- **Published** 2026-12-24 12:23 (v175 + v176 together) over the Survival place 116862601856811. Lobby and open world were not touched.

## v177 - a much bigger map, big raid buildings, flashlight tower, lost scientists (survival)
Owner's list of 20 fixes after playing v176.
- **Map** (`shared/Modules/RunShape`): radius 520 (was about 330), two rivers, 15 places laid out by ring. The fire opens 100 / 192 / 292 / 402 / 560 studs.
  A level never goes down, so the fog never closes on somebody. The build takes 20-25 s, about 22,600 parts.
- **Raids** (`build/Run/RunForts`, `Survival/Raids`, `Fighters`): only 3 per map, one per ring, the first one from fire level 3. Six looks, each three big halls
  (64 x 76) on three floors with real stairs. Dinos come out of dark doorways, follow you over the stairs; a gate opens when a floor is empty; vault on
  floor 3. No giants: nothing longer than about 19 studs in the Lab raid.
- **Places** (`build/Run/RunPlaces`, `Survival/Places`): light tower, two old mines, gas station, barn, school bus, lost camp, cabin, four cages.
- **Flashlight:** nobody starts with one. A shelf in the light tower (opens at fire level 2) has one for each player; a mark on the screen shows
  the way until you have it. The first one is weak and short, points where the BODY points. Better ones by luck in chests.
- **Shift lock:** Left Ctrl, or the LOCK button on a phone.
- **Better pickaxes** lie at the two mines (tier 2 and 3), not in chests. Fewer amber rocks; most are at the mines. Gas cans are rare fire fuel.
- **Axe** 12 / 22 / 40. The swing box nearly always touched the head, so every hit counted as a head shot (x1.5, 18-23 damage instead of 12).
  Fixed for the run's tools in `WeaponService.swing`. A Velociraptor (115) now takes 9 hits with the first axe.
- **Stalker** (`Survival/Stalker`, `client/Controllers/StalkerAnims`): comes every night and sooner; walk, run and lunge animation; sounds; light in its face =
  freezes 1.4 s, turns round and runs for 4 s, comes back about 11 s later.
- **Lost scientists** (`Survival/Lost`): Dr. Rosa, Finn, Mei, Otto in guarded cages. Click the MISSING board (or FIND) = a mark on the screen.
  Beat the guards, open the cage, carry them over the shoulder to the fire. Each one makes every night count one day more, like a bed.
- **Less loot:** 10 wooden chests gave about 12 small things in a test.
- **Sound:** error sound cut to 0.18 s. The 12 s outpost siren that played at every dusk is off in survival (perhaps the long sound the owner meant).
- **Look:** BuilderSans + Oswald in survival (also intro and loading screen, with its own tips); double / triple kill is gone everywhere.
- **Checked in Studio** (one player): 379 scripts compile; 60 random layouts without overlaps; three raid buildings cleared to the vault with test damage; stairs up
  and down with dinos behind; flashlight, shift lock, Stalker phases, one scientist from cage to camp, real axe hits; PC and iPhone 17 Pro simulator.
- **NOT checked:** two or more players, a real phone (speed!), a whole run by hand, the Stalker's sounds by ear, the hangar raid. Lobby and open world got shared changes
  (fonts, kill streak, sounds, camera, weapons): test them before their next publish.
- **Random maps, checked** (owner's question): 300 layouts put the places evenly all round the camp, 107 different raid line-ups. Two real runs in a row:
  0 of 31 chests and 0 of 30 berry bushes on the same spot. New: `RunShape.NewSeed` makes "play again" pick a map where every place is far from
  its last spot (60 runs: at least 92 studs, before that sometimes 0). A new server just rolls a random map. The fixed test map (`RunSeedForce`)
  works in Studio only. Always the same: the camp in the middle, how far out each kind of place is, the 12 other places, the insides of buildings.
- **Published** 2026-12-24 15:20 (commit ae9de90) over the Survival place 116862601856811. Lobby and open world were not touched.

## v178 - the Stalker's pack, wild animals, new nights, better chests and real-looking buildings (survival)
Owner's list of 16 wishes after playing v177 with a friend.
- **Creatures** (made with the skill `lihfolk-stud-voxel`, roster kit: `tools/creatures/roster/run_kit.py`). ALWAYS make creatures this way.
  - The **Husks** = the Stalker's pack: bone mask, antlers, violet marks, red eyes. In raids, at night and at the cages. Three groups
    (`Fighters.luau`, `Config.Fight.Kinds`): chasers (Pup, Runner, Hunter: jump at you, step back after a bite), throwers (Thrower, Witch:
    stay 17-20 studs away; hit the stone with your axe and it flies back), a slow tank (Brute: big hit, then out of breath).
  - **Wild animals**: hare, goat, boar, wolf, bear, moon fox. No dinos in the wild any more.
- **Nights** (`Survival/Events`): a night without a big attack always has its own event: the hunt, thieves (steal bolts, catch them), falling
  stars (amber), dark totems (eat the fire), ice night (fire burns twice as fast), little ones. Never the same twice in a row.
- **Stalker**: sooner and more often, walks round the light, comes in when the fire is low, sometimes watches from far away by day.
- **Boss**: about a fifth less health, 15 % less damage, a third smaller (was 48 studs long), calls 2 Husk Pups, no Brutes on its night.
- **Chests** (`Survival/Chests`, `RunNight.luau`): wood, iron and cursed gold; the chest shakes, opens, light and a prize card. Gold: beat its guards first.
- **Trader**: three wishes (easy, harder, really hard), others every visit. Every creature drops its own thing. Harder = better gift.
- **Tools**: `ToolPower` 1 / 2.6 / 6, so the first axe and pickaxe are slow. Weapons balanced (`Config/Weapons`). No meat heap at the fire.
- **Scientists**: each has a task (key from the keeper, curse stones, a wheel), then a chase home, and a perk for everybody.
- **Map**: radius 760 (was 520), three rivers, far fewer trees, fewer amber rocks and gas cans.
- **Look**: `RunProps.MatFor` picks a real material for every colour; `Pen:Ball / Pipe / Limb / Log` for round things. New scientists, trader, camp
  (campfire, logs, grinder, workbench), chests, cages, cars, windows, shingle roofs, log cabin. Survival has calmer colours (`LightingController`).
- **Fixed while testing**: the Husks were "day" creatures, so the old rule sent thieves and guards away at nightfall (`Times` in Config.Dinos).
- **Studio gotcha**: `screen_capture` leaves BillboardGuis out. Look at the real window to check signs.
- **Checked in Studio** (one player): 394 scripts compile, no script errors; 250 random maps without overlaps, all 20 raid mixes; each Husk against a standing
  player; thieves, stars, totems, ice night, little ones, hunt; night attackers leave at dawn; boss night; a trade by real clicks; Rosa, Mei and Otto
  from cage to camp, Finn's stones broken with the axe; wood, iron and gold chests; iPhone 17 Pro simulator; about 55 FPS on the laptop.
- **NOT checked:** two or more players, a real phone (speed!), a whole run by hand, a whole raid by hand with the new Husks, the balance of every gun by
  feel, sounds by ear. Lobby and open world got shared changes: test them before their next publish.
- **Published** 2026-12-24 18:39 (commit 6fcb6e5) over the Survival place 116862601856811. Lobby and open world were not touched.

## v179 (2026-12-24): lobby island, new loading screen, classes in survival, dinos back in the wild
Owner's words: terrain too realistic; loading screen must show off the lobby; lobby plain and bad, make it open and cool; classes tab like the open
world's, a shop and a full-screen skills page in the lobby; "dont lose that dinos are this whole game"; classes usable in survival.
- **Survival ground** is bright studs again (`Run/RunBuilder`, `LightingController`). Buildings, camp and scientists keep their v178 detail.
- **Wild animals are dinos** (made with the skill, `tools/creatures/roster`): Microceratus, Ouranosaurus, Styracosaurus, Deinonychus, Stegosaurus,
  Moon Raptor instead of hare, goat, boar, wolf, bear, moon fox. Each keeps its role and has its own drop.
- **Lobby** (`build/LobbyBuilder.luau`, rewritten): an island under open sky. Tusk gate, three stands (CLASSES, SHOP, SKILLS: tag `LobbyStand`,
  attribute `Opens`), MOST NIGHTS board, eight pads inside giant rib cages, amber fountain, bone bridge, giant T. rex skull with the OPEN WORLD portal
  in its mouth, volcano, waterfalls, far islands. About 4,300 parts. `LobbyController` moves the dinos (`DinoWalk`, each on its own stretch), flyers,
  clouds and smoke. Outdoor light is in `PlaceSetup`.
- **Lobby screens**: three picture buttons (left on a computer, right on a phone). They are the open world's own apps on `UI/Tablet`: Classes (POWERS
  shows SURVIVAL or WORLD), Shop (no server boosts there), Skills over the whole screen (`Tablet.SetFull`, all class pictures on the left).
  `MonetizationService` runs in the lobby without the hunting, night and server-boost parts. On phones you always run in the lobby.
- **Loading screen** (`first/LoadingScreen`): a picture of the lobby; in the lobby itself the picture comes alive (camera starts on the same spot, three
  flights, `SHOTS`). Logo, tip and PLAY on the left, bar with the running raptor along the bottom edge. A run shows the picture night-tinted. All places
  share this file. New picture after a lobby change: narrow captures from one spot, `tools/stitch_shot.py`, upload both halves.
- **Classes in survival** (`Config/RunClasses`): starting kit, what the class is good at, its power (C, POWER on a phone; the class picture fills up).
  You earn class XP for the real save at dawn.
- **Studio gotchas**: `sync.luau` no longer works (Studio refuses requests to 127.0.0.1): make the place files again with `tools/make_place.py`, or edit
  `Script.Source` in the open place. On the phone simulator, press a button with `GuiService.SelectedObject` + Return.
- **Checked in Studio** (one player): all scripts compile, console clean. Lobby on a computer and on the iPhone 17 Pro simulator: loading, all three
  screens, the Classes stand with E, pad countdown and take-off, board. Survival: start, all nine class powers go off, POWER button on the phone screen.
- **NOT checked**: a real purchase or class change in the lobby (needs the live game), two or more players, a real phone (speed!), some class numbers
  (speed, healing, fuel, meat), sounds by ear. **The open world was not tested with this code** (classes, powers, pets, tablet, shop, loading screen
  are shared): test it before its next publish.
- **Published** 2026-12-25 (commit 75b9ab8): Survival 116862601856811 at 13:06 (online version 15) and the lobby 117158961346097 at 13:08. Before it the lobby was
  at version 497 (go back to that one if needed). The open world 77177898662932 was not touched and still has the old code and loading screen.

## v180 (2026-12-25): own night bosses, six different raids, real rescues, better building, an ending
Owner beat 30 nights with a friend and sent a long list. What was asked and where it lives:
- **Night bosses** (`Config/NightBosses`, `BossAnims`, `BossFx`, `BossPowers`, rigs `BoxRigs/Husk{King,Horn,Sail,Tomb,Bone,Lord}`): The Bone King (5),
  Gravehorn (10), Blood Sail (15), Tombback (20), Old Bonecoat (25), The Hollow Lord (30), each with its own model, animations and powers.
- **Boss warning**: "Boss in N nights" under the day, and a big banner the day before.
- **Drops** much rarer (`Config.Drops`): 40 dead attackers left 6 things. A little less meat. Owner: "No items that are on the ground should despawn", so there
  is no timer and no limit any more (`Survival/Loose`); what falls out of the map comes back up.
- **Gear falls on the ground** (`Modules/RunGear`, `Loose.Equip`, `Gather.Equip`): bosses, raids and chests drop it, you put it on, your old one falls out for a
  friend. Full bar: the gun in your hand is swapped. Full bag: the thing stays on the ground. Nothing is ever lost.
- **Crate** (`UI/RunCrate`): two sides, tap to move, TAKE ALL / PUT ALL IN.
- **Building** (`Modules/RunBuilds`, `UI/RunUI` workbench with CAMP / BASE / TRAPS / YOU): a lot cheaper, walls snap. **Traps** (`Survival/Traps`,
  `RunTraps`): spikes, tar, boom barrel, swinging log, saw, dart totem, fire grate, ice, zapper, turret.
- **Scientists** (`Survival/Lost`): six jobs (key, dark stones, wheel, lock breaker, rune order, key thieves), four random ones a run, and every one you bring
  home makes the next harder (`Config.LostHard`). Models for the scientists and the trader are made with the skill (`people_kit.py`), poses in
  `Controllers/RunPeople`.
- **Raids** (`Survival/Raids`, `Survival/RaidGoals`, buildings `build/Run/RunHalls`, `RunForts`): LOST HOTEL (search for keys), AIR HANGAR (fuel, then guard),
  OLD TEMPLE (fire bowls), RADIO STATION (power, then the roof), AMBER FACTORY (smash the giant amber), DINO LAB (switches, then the tank). Bigger map, 4 or
  5 raids on the maps looked at, 20 minutes until one can be done again.
- **Dino serum** from the lab: you keep it (J) and drink it when you want. Which dino is luck (`Config.Serum`), only real dinosaurs.
- **Harder with more players** (`Config.Team`, plus the old PerPlayer numbers).
- **Ending** (`Controllers/RunFinale`, about 38 s, hold to skip): the fire goes out, the Stalker stands over you, the sunrise breaks its curse and a white dino
  walks out of it... "But there are more of them".
- **Test tools**: `ServerStorage.RunTest` got Boss(day), Power(model, name, player), Press(prompt, player), Lost, Finish(won). `Level` goes to 5 only.
- **Checked in Studio** (one player): 417 scripts compile; lobby starts clean; all six bosses with all powers and their loot; all six raids from start to loot, and
  the loot can be reached on foot (hotel floor by floor, the others with their gates open; the temple was not on that map); all six rescue jobs;
  all nine floor traps placed and hit by Husks (the turret is an item you carry, not tried); crate, bench, trader, serum, full bar, full bag; the ending on a computer and on the iPhone simulator.
- **Speed**: v179 and v180 side by side on the same laptop (on battery, phone simulator): both 28 FPS in the camp. Boss fight with 12 Husks: 23.
- **NOT checked**: two or more players (so the harder-with-more-players numbers, giving gear to a friend), a real phone, a whole run by hand, balance by feel,
  sounds by ear. **The open world was not tested with this code.**
- **PUBLISHED 2026-12-25** to Survival only (116862601856811; the version before it, 15, is the one to go back to). Lobby and open world not touched: they still have v179 and the
  older code. Studio stacked 11 "Modifying packages" notices on top of each other: press OK on every one, never Revert Changes.

## v181 (2026-12-25): studded buildings, scientists with jobs, reconnect, new code in the open world
The owner's list and where it lives:
- **Buildings, camp and building things remade with the dino skill** (Blender, `tools/voxel`): 6 raid buildings, 9 small places, chests, covers, totem,
  board, campfire, bench, grinder, seats and 31 props. The blocks from `RunHalls/RunForts/RunPlaces/RunProps` and `PropData` stay the truth for walking,
  gates and objectives: they turn invisible and `Run/RunSkin` (halls, places, chests) / `Modules/PropModel` (props) put the meshes over them. No kit in the
  place = the old blocks show.
  - Make them again: `tools/voxel/build.ps1` (dump props -> read the blocks from a place with `workspace.VoxSource` -> `vox.py make` -> `vox.py kits`).
    Hand-made details: `extras.py`. Look at one: `look.ps1 HallLab:ai,PlaceBarn`. It also writes `RunSkinData` and `PropSkinData` (never edit those by hand).
  - Uploaded kits (private): Things 132908070317241, HallsA 138838044933242, HallsB 130514823121561, Places 89003139185966. Update in place with PATCH
    `/assets/v1/assets/<id>`. The Assistant's upload permission belongs to the Primal Hour experience, so an online place of it must be open.
  - Building meshes stand 0.12 higher than the blocks: their floor was exactly as high as the dirt and flickered.
- **Survival place, how to make it**: `make_place.py Survival` -> open -> insert the five kits into ServerStorage as `Kit_Fernwood` (137241538780005),
  `Kit_RunVoxThings`, `Kit_RunVoxHallsA`, `Kit_RunVoxHallsB`, `Kit_RunVoxPlaces` -> `PlaceSetup.RunAsync(true)` -> save.
- **Scientists** (`Survival/Helpers`, `Config.Survival`, `RunPeople`): in the camp each one walks around and has a job: heals (throws it at you), food (brings
  meat, cooks it), wood and materials, fighting. They have HP, a bandage heals them or gets them back up.
- **Reconnect** (`Survival/Keep`): the run is saved as it goes (map seed, day, fire, bench, builds, chests, raids, scientists, things on the ground, and what every
  player had). Lose the connection -> the lobby shows YOUR RUN IS STILL ON! / GO BACK -> same server, or a new one that builds the same run again.
  The run id comes from the lobby, so **lobby and Survival must be published together**.
- **Camp** things stand farther apart. **Beds** only after the first boss (server and bench: BOSS / BEAT THE FIRST BOSS).
- **Traps** that looked like squares (spikes, snare, meat bait, fern bundle, dino lure...) are real models.
- **Faster**: plants on the survival map use the light mesh (`RenderFidelity.Performance`, set in PlaceSetup). Same spot in the camp, four directions: from
  906k-1473k triangles to 338k-608k. Indoor lamps dimmer (white rooms glared).
- **Open world on the same code**: `make_place.py Code` packs all scripts into `places/Code.rbxm`; uploaded as a private model, inserted into the open world
  place (77177898662932) and the five folders swapped (423 scripts, same bytes as the repo). This replaces `sync.luau`, which Studio no longer lets run. The
  studded props are in there too (`ReplicatedStorage.RunKit`). Saved as a draft, not published.
- **Checked in Studio** (one player): all scripts compile; a saved run comes back (day, fire, scrap, builds, scientists); lobby card and its trip start; chest
  opens; bench, bed lock, preview; snare and baits; raid start in the lab, hotel and radio station; scientists fight at night; open world: intro, HUD, store, daily
  gifts, hunting a dino, free T-Rex.
- **NOT checked**: the real reconnect between two real servers and the real save (Studio has neither), two or more players, a real phone, a whole raid to the
  end in the new buildings, balance by feel.
- **PUBLISHED 2026-12-25, about 21:42-21:47** (owner's yes), all three places. Online versions: Survival 22 (go back = 17), lobby 501 (go back = 499), open world 9 (go back = 5).
  The open world is published with File > Publish while the place itself is open; Studio then closes the place. After Publish As, Studio opens the online copy: close it.
