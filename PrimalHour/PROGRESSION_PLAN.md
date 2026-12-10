# PRIMAL HOUR - Progression plan: levels that unlock the biomes

Status: **design only, nothing built yet.** Numbers are starting points to tune with playtesters.

## 1. The problem

Playtesters say they don't know what to do. Here is why, from the code:
- The tutorial (`TutorialService`, 7 steps) is over in about a minute: leave base, hit a dino, mine
  amber, sell, craft, open the Armory, open the Gene Lab. After that nothing points the way.
- All six biomes are open from the first second, so a new player has 2,400 x 2,400 studs and no reason
  to pick one direction.
- XP only comes from kills and captures (`HuntService`), and it only levels the class you are playing
  (`ProgressionService`). Mining, fishing and exploring give no level progress at all.
- Weapons, pickaxes, rods and classes are gated only by price, so there is no "next thing" to aim for
  except saving Credits.

## 2. The idea in one line

**Explorer Level** (one number for the whole account) -> every few levels a **new biome opens**, with
**new gear and features** -> an always-on **Journey tracker** says exactly what to do next -> **Magma
last** (best loot), **The Fracture** as the secret finale.

## 3. What we already have and will reuse

| Already in the game | Used for |
|---|---|
| `TutorialUI` objective tracker + waypoint arrow | The Journey tracker (it just keeps going after the tutorial) |
| `ProgressionService` LEVEL UP pop-up, fist pump, golden burst | Explorer level-ups |
| Border bridges with themed gateway arches (10 bridges, 20 arches) | The locked "doors" between biomes |
| `BiomeBannerUI` (banner when you enter a biome) | Unlock banner |
| Map fog of war (`MapRevealed`, `MapApp`) | Lock icons on locked biomes |
| 2 night bosses per biome (`NightBosses`) | Optional big Journey goals |
| One cave per biome, better ore deeper and further out (`Mining.Caves`) | Mining progression follows the biome order |
| Fishing Hut in Shipwreck Bay, Lava Dock in Magma | Fishing unlocks with Shipwreck Bay, lava fishing with Magma |
| Daily contracts, weekly expedition, streaks, leaderboards | Extra XP sources, unchanged otherwise |
| `AnalyticsService` onboarding funnel events | Seeing where new players stop |

## 4. Explorer Level

- One account-wide level, **1 to 30**, shown on the HUD as `LV 7` with a thin XP bar.
- Class levels stay (they give skill points), but the UI calls them **Class Rank** so kids never see
  two different "levels".
- Every XP source feeds the Explorer Level. Kills and captures still also feed the active class, as now.
- The night bonus (x1.75) and Blood Moon (x2) apply as they do now.

### XP from everything

| Activity | XP (start values) |
|---|---|
| Kill a dino | Payout x 2 (as now: Parasaurolophus 24, Velociraptor 110, Mutants 400+) |
| Capture a dino | As now (capture payout x 2) |
| Break an ore vein | Ore XP in `Config.Mining` x 4 (Ironstone 24 ... Voidcrystal 480) |
| Catch a fish | Common 15, Uncommon 30, Rare 70, Epic 160, Legendary 400, Junk 2 |
| Dig a fossil / amber | 40 |
| Find a landmark / field log / cave | 100 / 60 / 150 |
| Open a supply drop | 80 |
| Survive a night | 300 |
| Help beat a biome boss | 1,500 (jungle) rising to 3,000 (Magma) |
| Daily contract / weekly expedition step | 400 / 1,000 |
| Journey step | 150 rising to 600 |
| Revive a teammate | 50 |

So someone who only fishes or only mines still levels up. They just do it their own way.

### Level curve

A table in a new `Config.Levels`, not a formula, so each unlock time can be tuned on its own.
Assumes about 250 XP a minute early on, 400 in the middle biomes and 600 late.

| Reach level | XP for that level | Total XP | About | Unlock |
|---|---|---|---|---|
| 2 | 1,000 | 1,000 | 4 min | |
| 3 | 1,500 | 2,500 | 10 min | **Shipwreck Bay** |
| 4 / 5 / 6 | 1,500 / 1,700 / 1,800 | 7,500 | 30 min | **Candy Land** at 6 |
| 7 - 10 | 2,600 / 2,900 / 3,100 / 3,400 | 19,500 | 1 h | **Toy Box** at 10 |
| 11 - 15 | 4,200 / 4,500 / 4,800 / 5,100 / 5,400 | 43,500 | 2 h | **Ice Age** at 15 |
| 16 - 20 | 9,600 / 10,300 / 10,800 / 11,400 / 11,900 | 97,500 | 3.5 h | **Magma Fields** at 20 |
| 21 - 30 | 18,000 rising to 28,500 | ~330,000 | ~10 h | Elite classes, best gear, titles |

The first unlock comes in about 10 minutes, on purpose. On Roblox, players decide in the first few
minutes whether to stay.

## 5. The unlock path

The bridges already make a natural order. Every new biome has a bridge from one that is already open,
and Magma can only be reached through Toy Box or Ice Age:

```
                 Shipwreck Bay (3) --- Toy Box (10) --- Magma (20)
                        |                 |               |
 Outpost --- Fernwood Jungle (1) ---------+               |
                        |                                 |
                 Candy Land (6) ------ Ice Age (15) ------+       The Fracture: secret
```

Fernwood also has a bridge straight to Ice Age.

What each level gives. Prices stay as they are: the level only opens the shop slot.

| Level | Biome | New gear and features |
|---|---|---|
| 1 | **Fernwood Jungle** + Outpost | Survey Pistol, Machete, Stone Pick, Mossy Hollow cave |
| 2 | | Flare Revolver, Bone Club, Daily Contracts |
| 3 | **Shipwreck Bay** | Fishing (Reed Rod at the Fishing Hut), Drowned Grotto, Tranq Rifle + capturing, Swamp Airboat |
| 4 | | Iron Pickaxe, Mud Runner |
| 5 | | Harpoon Gun, Bone Rod, Field Medic class, Dino Nursery |
| 6 | **Candy Land** | Gumdrop Caverns, Scatter Blaster, Sapphire Pickaxe, Wrangler class |
| 8 | | Obsidian Spear, Ranger Jeep, Glider Wingsuit |
| 10 | **Toy Box** | Toy Chest Vaults, Bola Launcher, Amethyst Pickaxe, Geode Carbine recipe, Paleo-Engineer class |
| 12 | | Sonic Emitter, Obsidian Rod, Tracker class |
| 15 | **Ice Age** | Frostbite Caverns (first Voidcrystal), Raptor Claws, Sunstone Pickaxe, Prism Scatter recipe, Hauler Truck |
| 18 | | Chrono Rifle, Amber Rod |
| 20 | **Magma Fields** | Magma Depths (the best ore), Lava Dock (lava fishing), Volcanic Repeater, Big Game Express, Voidbreaker, Sunstone Saber recipe, Pyro-Vulcanist class (lava immune) |
| 22 | | Apex Hunter class, Amber Cannon, Leviathan Rod |
| 25 | | Chronoshifter class, Voidheart Railgun recipe |
| 28 | | Beastmaster class |
| 30 | | Max level: gold title and outfit |
| - | **The Fracture** | Opens the first time you help beat a Magma boss (Volcano Rex or Obsidian Trike) |

Boss drops, fish drops and ore drops need no level: they already only come from their own biome.

## 6. The Journey (always know what to do)

The tutorial tracker never switches off. After step 7 it carries on with one **chapter per biome**:
always **one** goal, an arrow to it, and XP + Credits when it is done. While a player is waiting for a
level, the tracker shows the XP bar and the fastest way to get there ("Hunt at night: XP x1.75!").

Example chapters (about 5 steps each, short ones first):

1. **Jungle:** hunt 3 raptors, mine 5 ore in Mossy Hollow, find the Broken Clocktower, survive your
   first night, reach Level 3.
2. **Shipwreck Bay:** cross the bridge, buy a Reed Rod at the Fishing Hut, catch 3 fish, find Skull Rock,
   capture a dino with the Tranq Rifle, explore the Drowned Grotto, reach Level 6.
3. **Candy Land:** find the Soda Geyser, dig a fossil, get the Sapphire Pickaxe, find Gumdrop
   Caverns, (optional) help beat the Gummy King, reach Level 10.
4. **Toy Box:** ... and so on up to **Magma**, which ends with the hunt for Volcano Rex and the hidden
   crack into **The Fracture**.

Bosses are **optional** big steps. They only come out at night and usually need a group, so a kid
playing alone must never get stuck behind one.

## 7. The unlock moment

- A big full-screen card: **"NEW BIOME UNLOCKED: SHIPWRECK BAY!"** in that biome's colours, with icons
  for the new gear ("NEW: Fishing! Tranq Rifle! Swamp Airboat!"), a fanfare and confetti.
- The glowing barrier on that biome's gateway arches breaks apart, and the map uncovers the biome.
- The Journey arrow points straight at the bridge.
- Levels without a new biome get a smaller "NEW GEAR" card on top of the usual LEVEL UP pop-up.

## 8. How locked biomes look and how the lock works

- **You can see them, you just can't go in.** Seeing the volcanoes in the distance is the motivation.
  Each gateway arch into a locked biome gets a glowing barrier and a sign: `LOCKED: Level 6`. The
  barriers are client-side, because every player has different unlocks.
- **The server holds the real lock.** The channels can be swum across, and there are the Wingsuit,
  vehicles and the Grapple Hook. So a new `BiomeLockService` checks each player's position about twice a
  second (`WorldShape.BiomeAt`). Anyone inside a biome they have not unlocked is pushed back to their
  last safe spot, with a friendly message ("Candy Land opens at Level 6!").
- **Map:** locked biomes show a lock and their level.
- No Lighting changes (owner rule): barriers are plain parts and particles only.

## 9. Playing with friends

Roblox servers mix levels, so a Level 20 player and their brand-new friend can't explore together.
Options (owner's choice):
- **Friend pass (recommended):** you may enter a locked biome while you stay near a friend or party
  member (`Player.PartyId`) who has it unlocked. You earn XP and loot there, but your own unlock still
  needs the level.
- **Strict:** no exceptions. Simpler, and it pushes the new friend to catch up, but it can feel bad.

## 10. Players who already played

Nobody who already played may lose what they had. On their first load after the update:
- Starting Explorer XP = all class XP they ever earned + their fish, ore and exploration totals at the
  new rates.
- Every biome they have already been to (map reveal, landmarks, field logs, cave finds) stays unlocked,
  whatever their level.
- Gear they own stays usable. Level gates only affect buying new things.

## 11. After Magma

- **The Fracture** as the secret finale.
- Levels 21-30: elite classes and the best gear.
- A **Field Guide %** built from the Journal, fish log and ore log ("Field Guide: 64%"), with rewards
  at 25 / 50 / 75 / 100%.
- The daily contracts, weekly expedition and leaderboards already exist and keep players coming back.

## 12. Phones

- The tracker and XP bar are small, top-left / under the health bar, the same size as the tutorial
  tracker now.
- Unlock cards can be tapped away.
- About 20 barrier models in total (a few parts each). No new lights.

## 13. Build order

1. **Explorer Level:** `Config.Levels`, data fields, XP from every source, HUD bar, level-up pop-up.
2. **Biome locks:** `BiomeLockService`, gateway barriers, map locks, the unlock card, keeping old
   players' progress.
3. **Gear gates:** a `Level` field on weapons, pickaxes, rods, vehicles and classes; shops show
   "Unlocks at LV X" and the server checks it on every purchase.
4. **The Journey:** chapter goals in the tracker after the tutorial.
5. **Polish and tune:** barrier break effect, Field Guide %, an analytics funnel step for every
   Journey step and level, then a playtest to tune the XP table.

Steps 1, 2 and 4 together are the fix for "I don't know what to do". Step 3 makes the unlocks exciting.

### Files it touches

- New: `Config/Levels.luau`, `Services/BiomeLockService.luau`, a Journey list in `Config/Quests.luau`.
- Changed:
  - `Data/Template`, `ProgressionService`, `HuntService`, `MiningService`, `FishingService`,
    `QuestService`, `ExplorationService`.
  - `ShopService` / `WeaponService` / `ClassService` / `VehicleService` (server checks).
  - `TutorialService` + `TutorialUI` (Journey), `HUD`, `MapApp`, `ArmoryApp`.
  - The pickaxe stand and fishing hut shops.
  - `Voxel/Gateways` (barrier spots on each arch).

## 14. Things to check while building

- Fernwood has Velociraptors by day and Utahraptors / Shadowback Allosaurus at night, which may be too
  hard for Level 1-2. Either the Journey sends new players back to base for their first night, or the
  start biome's night spawns get softer.
- Mining XP in `Config.Mining` is small next to kill XP (hence x4). Check that a mining trip and a
  hunting trip level about equally fast.
- The weekly expedition asks for Mutant kills and 2 survived nights. That has to be doable with only the
  jungle open (Shadowback Allosaurus is a jungle Mutant at night, so it is).

## 15. Decisions for the owner

1. One **Explorer Level** for unlocks, with class levels renamed **Class Rank**? (recommended)
2. Order: Jungle -> Shipwreck Bay -> Candy Land -> Toy Box -> Ice Age -> Magma, Fracture secret?
3. Unlock by **level only** (recommended), or level + beating the previous biome's boss?
4. Friends: **friend pass** (recommended) or strict?
5. Do weapons and classes also get level gates (recommended), or only biomes?
6. Max level 30?
