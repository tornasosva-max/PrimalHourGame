# PRIMAL HOUR - Progression plan: levels that unlock the biomes

Status: **all 6 steps built**: steps 1-5 in v138 (Explorer Level 1-40, biome locks, gear gates, the
Journey, analytics funnels) and Rebirths (step 6) in v139. The real numbers live in `Config/Levels.luau`,
`Config/Journey.luau` and `Config/Rebirth.luau`; the numbers here are starting points to tune with
playtesters.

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
last** (best loot), **The Fracture** as the secret finale -> at max level, **rebirth** for tokens that
buy the best gear in the game.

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

- One account-wide level, **1 to 40**, shown on the HUD as `LV 7` with a thin XP bar.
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
| 21 - 30 | 18,000 rising to 28,500 | ~330,000 | ~10 h | Elite classes, best gear |
| 31 - 40 | 30,000 rising to 42,000 | ~692,000 | ~18 h | Titles, then **Rebirth** at 40 |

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
| 2 | | Flare Revolver, Bone Club, Fossil Brush, Daily Contracts |
| 3 | **Shipwreck Bay** | Fishing (Reed Rod at the Fishing Hut), Drowned Grotto, Tranq Rifle + capturing, Swamp Airboat |
| 4 | | Iron Pickaxe, Mud Runner, Motion Scanner |
| 5 | | Harpoon Gun, Bone Rod, Field Medic class, Scent Mask, Dino Nursery |
| 6 | **Candy Land** | Gumdrop Caverns, Scatter Blaster, Sapphire Pickaxe, Wrangler class, Predator dinos in Dino Mode |
| 8 | | Obsidian Spear, Ranger Jeep, Glider Wingsuit, Dino Call |
| 10 | **Toy Box** | Toy Chest Vaults, Bola Launcher, Amethyst Pickaxe, Geode Carbine recipe, Paleo-Engineer class, Night Vision, Mutant dinos |
| 12 | | Sonic Emitter, Obsidian Rod, Tracker class, Grapple Hook |
| 15 | **Ice Age** | Frostbite Caverns (first Voidcrystal), Raptor Claws, Sunstone Pickaxe, Prism Scatter recipe, Hauler Truck, Apex dinos |
| 18 | | Chrono Rifle, Amber Rod |
| 20 | **Magma Fields** | Magma Depths (the best ore), Lava Dock (lava fishing), Volcanic Repeater, Big Game Express, Voidbreaker, Sunstone Saber recipe, Pyro-Vulcanist class (lava immune), Magma dinos |
| 24 | | Apex Hunter class, Amber Cannon, Leviathan Rod |
| 28 | | Chronoshifter class, Voidheart Railgun recipe |
| 32 | | Beastmaster class |
| 36 | | Veteran Explorer title |
| 40 | | Max level: gold Legend title, **REBIRTH** unlocked |
| - | **The Fracture** | Opens the first time you help beat a Magma boss (Volcano Rex or Obsidian Trike) |

`Config/Levels.luau` (`Levels.Unlocks`) is the list the game really uses.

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
- This happens once, at the update. After a rebirth (section 12), unlocks follow the level again.

## 11. After Magma

- **The Fracture** as the secret finale.
- Levels 21-40: elite classes, the best gear and titles.
- **Rebirths** (section 12) are the main goal once you are max level.
- For players who never want to rebirth:
  - An extra-hard, repeatable Fracture boss.
  - A **Field Guide %** built from the Journal, fish log and ore log ("Field Guide: 64%"), with
    rewards at 25 / 50 / 75 / 100%.
  - The daily contracts, weekly expedition and leaderboards, which already exist.

## 12. Rebirths (the max-level grind)

At **Level 40** you can **rebirth**: you go back to Level 1 and most of your progress resets. In
return you get **Rebirth Tokens**, which buy the best items in the game. **Rebirth items can only be
had by rebirthing**: they are never sold for Robux or Credits and never drop.

Story: the base is the **Chronos** Outpost, and The Fracture is a crack in time. A rebirth is the Chronos
time machine rewinding you to your first day, with the tokens still in your pocket. The tab is just
called **REBIRTH**.

### Keep or lose

Owner's rules:
- Nothing bought with Robux is ever taken away, and neither are the things kids get attached to.
- Everything that makes you stronger goes back to level 1: classes, Dino Mode dinos and pets. Nobody
  should be Level 1 with an overpowered dino. You keep owning them and level them up again.

| You KEEP | You LOSE (back to a new player's start) |
|---|---|
| Everything bought with Robux: game passes (VIP, Double Hunt, Amber Magnet, ...) | Explorer Level and XP |
| Credits, Amber and Fossil Shards bought with Robux and not spent yet (see below) | Every biome unlock (they open again by level) |
| Rebirth Tokens, rebirth items, rebirth count and bonus | Earned Credits, Amber and Fossil Shards |
| **Classes you own**, but at Class Rank 1 with no skill points or skill nodes | Class Ranks, skill points and skill choices |
| **Dino Mode species you sequenced**, but at evolution level 1 with no stat points | Dino Mode evolution levels and stat points (Speed, Damage, Durability) |
| **Nursery pets** (name and species), but back to a Level 1 Hatchling | Pet levels: pets grow up again as you play |
| Cosmetics / outfits | Shop weapons and their upgrades, armour, pickaxes, rods |
| Lucky drop weapons: boss, fish and ore drops (the 1-in-thousands finds) | Vehicles, backpacks, mining bags and lamps, gadgets, consumables |
| Blueprints you found | Crafting materials, ore and fish waiting to be sold |
| Journal, DNA counts, fish log, ore log, stats, leaderboards | Map fog, landmarks and field logs (explore again for XP again) |
| Daily streak, contracts, weekly progress, codes, settings | The Journey restarts (the tutorial does not) |

**Strong dinos wait for your level.** Even at evolution level 1, a Mutant or Apex dino is far stronger
than a jungle player. So Dino Mode species open up by their danger rating (`Config/Dinos` gives every
species one):

| Danger | Playable from |
|---|---|
| Docile, Territorial | Any level |
| Predator | Level 6 |
| Mutant | Level 10 |
| Apex | Level 15 |
| Species that only live in Magma (`Config/SpawnTables`), such as Ashborn Carnotaurus and Cinderwing | Level 20, when Magma opens |

After a rebirth your sequenced dinos come back as you level up again. This applies on the first run
too. Pets don't need it: a pet's bite grows with its level (`Config/Nursery`: 35% of the adult bite
at Level 1, 160% at Level 20). So a Level 1 Hatchling Rex bites for about 16 instead of about 72.

**Currency bought with Robux** is counted from the update on (`Rebirth.Paid`: Credits, Amber and Fossil
Shards from dev products). On rebirth you keep `min(what you have, what you bought)`. Bought currency
is counted as spent last, which is the player-friendly way round.

### What a rebirth gives

- **Tokens:** 2 per rebirth, plus 1 bonus token every 5th rebirth.
- **A permanent bonus:** +25% XP and Credits per rebirth, up to +250% at Rebirth 10. Later rebirths
  still give tokens and show-off rewards. Each run is faster than the one before:

  | Run | XP and Credits | About to Level 40 |
  |---|---|---|
  | First | x1 | ~18 h |
  | After Rebirth 1 | x1.25 + rebirth gear | ~13 h |
  | After Rebirth 5 | x2.25 | ~8 h |
  | After Rebirth 10 | x3.5 | ~5 h |

- **Show-off:**
  - The rebirth count next to your name (name tag and player list).
  - A name colour at Rebirth 1 (bronze), 5 (silver), 10 (gold) and 25 (time-cyan).
  - A **MOST REBIRTHS** leaderboard.

### The REBIRTH tab

- It appears on the tablet at Level 30 (so you can see what tokens buy before you get there) and
  stays forever after your first rebirth. The REBIRTH button works at Level 40.
- The **REBIRTH** button opens a confirm screen that lists exactly what you keep, what you lose and what
  you get. You have to **hold** the button for 3 seconds, so nobody rebirths by mis-tap.
- Then the screen spins back like a clock, and you wake up at the Outpost at Level 1 with your rebirth
  items. The profile saves straight away.

### The rebirth shop

A new top rarity, **Rebirth**, above Mythic, with its own colour. All 13 items cost 36 tokens in
total, so everything is owned after about 16 rebirths. The first rebirth already buys something.

| Item | What it is | Tokens |
|---|---|---|
| Rift Pick | Pickaxe | 1 |
| Rift Rod | Fishing rod | 1 |
| Chrono Vest | Armour | 1 |
| Paradox Pistol | Gun (sidearm) | 2 |
| Echo Blade | Melee | 2 |
| Chrono Plate | Armour (better) | 3 |
| Timewarp Scatter | Gun (shotgun) | 3 |
| Eternity Pick | Pickaxe (the best) | 3 |
| Eternity Rod | Fishing rod (the best) | 3 |
| Epoch Rifle | Gun (rifle) | 4 |
| Dawnbreaker Hammer | Melee (the best) | 4 |
| Infinity Armour | Armour (the best) | 4 |
| Fracture Cannon | Gun (the best) | 5 |

Names and prices are proposals. A rebirth pet or vehicle can come later.

### Keeping the jungle fair for new players

A player on their second run with the best rebirth gun would one-shot everything in the start biome,
and new players would never get a kill. Two rules prevent that:
- **Shared kill rewards for every dino.** Bosses and Apex dinos already pay everyone by damage share
  (`DamageService.GetShares`, at least 10% each). The same goes for every dino: anyone who did 10%+ of
  the damage gets their share of Credits and XP. A newcomer who helped always gets paid.
- **Rebirth gear grows with your level.** It is always about 20% stronger than the best normal gear
  for your current level, and reaches full power at Level 20 (Magma). It stays the best you can have
  at every level, but run 2 doesn't turn into a boring one-shot fest.
  - The Rift and Eternity picks mine up to your level's best ore, with extra luck.
  - The rods fish with extra luck.

## 13. Phones

- The tracker and XP bar are small, top-left / under the health bar, the same size as the tutorial
  tracker now.
- Unlock cards can be tapped away.
- About 20 barrier models in total (a few parts each). No new lights.
- The rebirth rewind effect is a short screen effect, no new parts in the world.

## 14. Build order

1. **Explorer Level:** `Config.Levels`, data fields, XP from every source, HUD bar, level-up pop-up.
2. **Biome locks:** `BiomeLockService`, gateway barriers, map locks, the unlock card, keeping old
   players' progress.
3. **Gear gates:** a `Level` field on weapons, pickaxes, rods, vehicles and classes; shops show
   "Unlocks at LV X" and the server checks it on every purchase.
4. **The Journey:** chapter goals in the tracker after the tutorial.
5. **Polish and tune:** barrier break effect, Field Guide %, an analytics funnel step for every
   Journey step and level, then a playtest to tune the XP table.
6. **Rebirths:**
   - Shared kill rewards first (good for group play anyway).
   - Then `RebirthService` (the reset with the keep list), the REBIRTH tab and shop, rebirth gear that
     grows with your level, the name tag and colours, and the MOST REBIRTHS board.
   - The bought-currency counter goes in with step 1, so it starts counting as early as possible.

Steps 1, 2 and 4 together are the fix for "I don't know what to do". Step 3 makes the unlocks exciting.
Step 6 gives max-level players something to grind for.

### Files it touches

- New:
  - `Config/Levels.luau`, `Services/BiomeLockService.luau`, a Journey list in `Config/Quests.luau`.
  - `Config/Rebirth.luau` (shop items, prices, bonus, keep list), `Services/RebirthService.luau`.
- Changed:
  - `Data/Template` (new `Rebirth = { Count, Tokens, Items, Paid }`), `ProgressionService`,
    `HuntService` (shared rewards), `MiningService`, `FishingService`, `QuestService`,
    `ExplorationService`, `MonetizationService` (counts bought currency), `LeaderboardService`.
  - `ShopService` / `WeaponService` / `ClassService` / `VehicleService` (server checks).
  - `DinoModeService` (level check by danger, reset on rebirth) and `NurseryService` (reset on rebirth).
  - `TutorialService` + `TutorialUI` (Journey), `HUD`, `MapApp`, `ArmoryApp`.
  - The pickaxe stand and fishing hut shops.
  - `Voxel/Gateways` (barrier spots on each arch).
  - The shop UI (REBIRTH tab) and the name tag.

## 15. Things to check while building

- Fernwood has Velociraptors by day and Utahraptors / Shadowback Allosaurus at night, which may be too
  hard for Level 1-2. Either the Journey sends new players back to base for their first night, or the
  start biome's night spawns get softer.
- Mining XP in `Config.Mining` is small next to kill XP (hence x4). Check that a mining trip and a
  hunting trip level about equally fast.
- The weekly expedition asks for Mutant kills and 2 survived nights. That has to be doable with only the
  jungle open (Shadowback Allosaurus is a jungle Mutant at night, so it is).
- Robux currency bought **before** the update can't be counted afterwards: purchase logs only keep the
  receipt ids, and the list is capped. So it isn't in `Rebirth.Paid`. Nobody can rebirth before
  reaching Level 40 under the new system, which takes hours, so that money will almost always be spent
  by then.
- The rebirth bonus stacks with the night x1.75 / Blood Moon x2 and the Double Hunt pass. Check that a
  Rebirth 10 player at night doesn't level too fast.
- Rebirth gear "20% above the best normal gear for your level" needs a small table of what "best normal"
  means at each level (from the unlock list in section 5).

## 16. Decisions

Decided by the owner:
- Levels unlock the biomes, with Magma last.
- **Rebirths** at max level for tokens; rebirth items can **only** come from rebirthing.
- Keep everything bought with Robux, plus cosmetics, collections and lucky drops (the section 12
  table).
- **Classes stay owned on rebirth**, but their Class Rank, skill points and skill choices reset.
- **Dinos reset too:** Dino Mode species stay sequenced and pets stay yours, but both go back to level
  1 ("imagine having an overpowered dino and being level 1").
- **Dino Mode by danger:** Docile and Territorial at any level, Predator at Level 6, Mutant 10, Apex
  15, Magma-only dinos 20 (section 12), on every run.

- **Max level 40** (rebirth at 40), and the recommended answers to everything else:
  - One **Explorer Level** for unlocks; class levels are called **Class Rank**.
  - Order: Jungle -> Shipwreck Bay (3) -> Candy Land (6) -> Toy Box (10) -> Ice Age (15) -> Magma (20),
    The Fracture secret (opened by a Magma boss).
  - Biomes unlock by **level only**.
  - Friends: the **friend pass**.
  - Weapons, gear and classes get level gates too.
  - 2 tokens per rebirth + 1 every 5th; the 13-item shop costs 36 tokens in total.
