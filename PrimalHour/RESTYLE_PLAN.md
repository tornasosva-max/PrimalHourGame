# PRIMAL HOUR - Blocky restyle plan (the owner's decisions, collected 2026-12-07)

Read this before any restyle work. It is everything the owner has asked for, in one place.
Section A is the owner's decisions from chat; section B is the owner's style-guide prompt, word for word.
Where they differ, the newer instruction wins (noted below).

## Status
- 2026-12-08: test area approved by the owner ("Looks good, go").
- 2026-12-08 (v121): THE WHOLE VALLEY IS BLOCKY + FERNWOOD DONE.
  Framework (all biomes): `WorldShape` = 4-stud cell grid (CellAt -> H/Kind/Biome), `Voxel/Ground`
  (stud blocks in `workspace.Landscape`, ~46k blocks), `Voxel/Network` (bridges + trails),
  `Voxel/Bridges` (12 bridges in the style of the biome you enter), `Voxel/Palettes` (calm colours per
  biome), `Voxel/Scatter` (Blender kit placement). Water channels separate the biomes; Terrain only
  keeps invisible water + caves. Candy/Toy/Ice Age already have their GROUND (chocolate pits, toy-block
  towers, frozen lakes, palettes) but still the old Flora props, old names and no themed lighting yet.
  Fernwood: complete (Blender kit over the whole biome, ~3.7k props).
- 2026-12-08 (v122): CANDY LAND / TOY BOX / ICE AGE reworked after owner feedback: renamed everywhere
  (caves too), Candy really candy, no old parts left (FantasyObjects block nodes / nests / recorders,
  camps all blocks, landmarks fixed), themed cave entrances lined with biome blocks, cave interiors in
  themed colours (still smooth terrain), 18 themed dino models + animations (Gummy / Toy / Woolly).
  Screenshots in `screenshots/v122`. WAITING for the owner's confirmation before moving on.
- 2026-12-08 (v123): MAP FEEDBACK ROUND (owner liked the map, asked for changes): wide water between
  the biomes, 22-stud bridges with a GIANT themed gateway at each end (biome name boards), a car road
  network linking every camp to every bridge, procedural block trees (every tree different, varied
  heights, groves + clearings, road corridors), thick coloured air in every biome (Magma was the model),
  an Ice Age blizzard, themed geysers per biome and 60 effect spots (spore pods, leaping fish, sprinkle
  cupcakes, confetti cannons, frost vents, lava spouts). Owner's NEXT: the Outpost base restyle (it
  "doesn't fit the map at all"), only once the owner calls the map perfect.
- 2026-12-08 (v124): RIVERBEND BECAME SHIPWRECK BAY (owner: Riverbend was "SO boring", picked the
  pirate cove; key stays `Riverbend`): pirate prop kit, palm/mangrove block trees, Wrecked Galleon /
  Skull Rock / Old Lighthouse landmarks, ship-mast gateway, pirate camp, blowhole geysers, turquoise
  lagoons, pirate music, and 7 pirate creatures. Toy Box got falling confetti, cheerful music and
  cannons aimed at open ground. Also found + fixed: every Blender mesh came in turned half round
  (dino heads looked backwards) - fixed once in PropKit.Place / DinoRig.
- OWNER DECISION (v124): creatures do NOT have to be dinosaurs any more - any big PREHISTORIC creature
  fits (giant penguin, terror bird, sea turtle, megalodon, giant ape...). Don't over-think "dino".
- 2026-12-09 (v130): OUTPOST REMODEL DONE (owner has not reviewed it yet): the base is twice as big
  (walls x -170..170, z 800..1060), all studded blocks in the calm stone / wood / orange palette, every
  stand kept and restyled (voxel shell), blocky Hall of Elders, 7 free plots for future stands
  (OutpostBuilder.PLOTS). Screenshots in screenshots/v130.
- Next, one at a time: Magma -> Fracture -> Outpost remodel (done v130) ->
  blocky caves (the cave mazes are still smooth terrain inside) -> dinos + goofy night bosses.
- Part budget learned the hard way: decide shapes and colour patches on 8/16-stud grids (4-stud noise
  gave 142k ground blocks); keep dense detail along trails, open meadows elsewhere. StreamingEnabled is
  on (target radius 512).
- Still open from the test area: Glass water looked pale from above (the live map uses see-through
  SmoothPlastic slabs instead, looks fine).
- Workflow: ONE small test area first (a piece of one biome + one dino), screenshots, owner approves,
  then biome by biome. After the map, the owner reviews flaws; a separate prompt for guns etc. comes later.
- The owner gave full permission to do the whole restyle without asking at each step.
- 2026-12-09 (v128): GUNS, GADGETS, TURRETS, BACKPACKS, ARMOUR AND CARS DONE (owner: "restyle every
  holdable ... everything you can buy in the shops, including the cars ... cartoony black outline ...
  make the weapons look really nice and cool"). Look rules for items: boxes + wedges only, round things
  pixel-round (`Shared/Modules/BlockKit` Round/Drum/Knob), flat SmoothPlastic colours, Neon only for glow,
  Glass only for crystals, chunky toy proportions, one clear idea per weapon, a rarity gem on both sides,
  bores as dark squares, studs on car tops. Every model calls `BlockKit.Ink` -> black outline
  (`Controllers/InkOutlines` in the world, `UI/ViewportInk` in previews). Models baked into the map
  (stands, displays) must be swapped when a builder changes (or rebuild the world).
- 2026-12-09 (v129): owner asked that none of it lags on phones. Rules since: preview outlines = one black
  copy in the same ViewportFrame (never extra frames), previews only spin while on screen, world outlines
  capped by device (phones 10), small parts cast no shadow, fish are blocky too, keep dark colours above
  ~80 brightness (INK details 46,48,62 so they don't merge with the black outline).
- 2026-12-09 (v131): NIGHT BOSSES DONE. Owner decisions: all old night bosses removed; TWO bosses per
  biome that only rise in their own biome, with powers that fit the biome (goofy look, cool powers); lots
  of health that grows with every player hitting it, so a solo player can still win; day creatures leave
  at night and night creatures leave at dawn; dinos must not pile up on a player at night. The Fracture
  has no creatures, so no bosses there. Boss models are Blender box rigs with themed extras (crowns,
  pirate hat, wind-up key, volcano, tree...), see `tools/creatures/roster`.
- 2026-12-09 (v132): CREATURE MOVES. Owner: fights were repetitive (endless chasing, same roar, same
  hit) and creatures needed powers players can SEE. Rule from now on: every regular creature has 1-3
  telegraphed signature moves (warning on the ground first, move name over its head), its own voice and
  its own hit style; misses leave it DIZZY (the punish window); packs take turns. New creatures need a
  move set in `CreatureMoves.SETS` and a voice in `Audio.VoiceOf`.

## Reference videos (owner sent 2026-12-07; frames looked at, videos not in the repo)
1. "Make Your Roblox Map Look 10x Better" TikTok (source of the style prompt): a plain classic-Roblox
   house + stud grass turned into a rich scene - studded grass with colour patches, stone path, flowers,
   lamp posts, warm sunset. => classic STUDS on top surfaces, scenery/props make it rich.
2. Voxel map clip: round stone plaza hub with square building pads around it and dirt paths leading out,
   rivers looping around; terrain of small stepped blocks (terraces) with per-block colour variation;
   blocky trees with layered canopies and stacked-cone pines; biomes: pink cherry-blossom forest with a
   blue pond, waterfall and wooden bridge; green terraced jungle with one GIANT hero tree; snowy pine
   forest on stepped snow; pale sand canyon with terraced walls, a wooden lookout tower and blocky rocks.
   => terrain shape, colour variation, prop density, hero landmarks. The hub layout is a good model for
   the bigger Outpost. (This clip shows no studs; the studs come from video 1 + the prompt.)

### Owner's verdict on the references (overrides the notes above and the style prompt where they differ)
- Video 1: ONLY its advice counts. Do not copy or look at the map/house it shows.
- Video 2: go for something LIKE it, but:
  - it has too many different colours and looks bad -> keep each biome's palette tight and calm
    (a few close shades, subtle variation, no rainbow noise);
  - it is very round/hilly -> our biomes are MOSTLY FLAT with a LOT of detail (props, paths, small
    raised blocks, rocks, fences, structures). Height lives at the edges (cliffs/walls), in landmarks
    and in a few features - not rolling hills everywhere. This overrides "height variation everywhere".
- Lighting: the three NEW biomes (Candy, Toy, Ice Age) get lighting that fits their theme (their
  per-biome Look in Config/Biomes). Everything else about lighting stays untouched.

## A. Decisions from chat

### Why
Players said the game is too realistic/complex for the Roblox audience. New target: blocky, cartoony,
"detailed classic voxel", aimed at a younger audience.

### Studs
- Studs on EVERYTHING: map, dinos, night bosses, weapons, armour (top-facing surfaces).
- Owner first said built-in Roblox studs, then said make OUR OWN studs matching their reference videos.
  The style prompt says "SurfaceType Studs if it renders properly, otherwise a tiled stud Texture".
  -> SETTLED (test area): ground/cliff blocks are Plastic Parts with built-in SurfaceType.Studs on top;
  Blender models (props, dinos) get REAL modelled studs (low hexagonal bumps, r 0.27, h 0.11) on every
  exposed upward face with whole-number size, so both read as the same classic stud.

### Biomes
| Old biome | New | Notes |
|---|---|---|
| Outpost (base) | Outpost, blocky | Make it a little BIGGER and much cooler/more detailed; current buildings look choppy. Keep every stand/terminal (trader, armory, gear, etc.), remodel them to fit. |
| Fernwood | blocky jungle | stays, restyled |
| Riverbend | **Shipwreck Bay** (v124) | pirate cove: palm beaches, lagoons, wrecks, treasure, pirate creatures |
| Tar Pits | **Candy** | tar becomes melted chocolate/caramel that still slows you |
| Redstone | **Toy** | mesas/slot canyons become stacked toy blocks |
| Mirelight | **Ice Age** | owner dislikes the swamp; water freezes, glowing fungi become glowing ice crystals |
| Magma Fields (key `Cinder`) | blocky lava | stays, restyled |
| The Fracture (secret) | blocky crystal time-rift | stays; floating blocky islands, purple crystals, landmarks Wrong Star + Mirror Bones |

- Biomes are separated by WATER, joined by BRIDGES; each bridge is styled like the biome you are
  entering (candy-cane bridge into Candy, toy-block bridge into Toy, ice bridge into Ice Age, ...).
- Caves must be blocky, not round/spherical.

### Dinos
- Modelled in Blender (for quality), blocky but much more detailed, for a younger audience.
- Kept as SEPARATE PIECES (body, neck, head, jaw, legs, tail segments, wings) joined by the same named
  Motor6Ds DinoBuilder uses, so the procedural animator in DinoClient keeps working. Carry over the Zone
  weak-point attributes and skin colours.
- Fantasy-biome dinos match their biome perfectly, INCLUDING animations: toy dinos move like toys
  (wind-up waddle, stiff clicky joints, maybe a spinning wind-up key), candy dinos bouncy/jelly-wobbly,
  ice-age dinos woolly/heavy, sliding on ice, shaking off snow. Their attacks/powers fit the theme.
  (The "never stiff or robotic" rule in section B applies to normal dinos; toy stiffness is on purpose.)
- Night bosses: goofier, but with cool powers.
- 2026-12-08/09, creature restyle with the owner's `lihfolk-stud-voxel` skill (test = Ashborn Carnotaurus):
  - Owner picked CARTOONY (the skill's box-rig / duck style) over the realistic brick-pipeline version.
  - Proportions = the game's own dinos (DinoBuilder `forms.<Form>`, units of Size), NOT the skill's chibi
    critter shape: owner rejected a stubby, chubby, neckless body ("would look like a big chubby dino").
    Real neck, long legs, long tail; only the head a bit bigger (x1.2) and big friendly eyes.
  - Eyes: ONE per side on the side of the head. Corner eyes with an iris on the front AND the side read
    as "four eyes".
  - Build at game size: s = 1 m, STUDS = Size (Ashborn 15). Colours are tuned for the game (Roblox studs
    + sunlight read much lighter than the Blender preview).
  - Into the game: copy `out/<Name>/<Name>Data.luau` to `src/build/Voxel/BoxRigs/<Species>.luau`, then
    `require(ServerStorage.Build.Voxel.BoxDino).Rig("<Species>")` -> `ReplicatedStorage.DinoModels`.
    No asset upload needed (plain studded Parts). The skill's own Roblox clips (Roar, FireCharge...) are
    not used yet: DinoClient's procedural animator drives the Motor6Ds.
  - Owner wants the cartoony BLACK OUTLINE on dinos (v126): model attribute `Outline` -> DinoClient adds a
    black, fill-less Highlight (nearest 12 only, Roblox draws max 31 Highlights). BoxDino sets it.
  - Whole roster done the same way (v127, owner: "Yes, start the rest"): `tools/creatures/roster`
    (`dino_kit.py` generator per DinoBuilder form + traits, `species.py` specs, `build_roster.ps1`).
    Lessons from the review rounds: glowing eyes = a smaller socket with 2 crossed glow boxes (a wide glow
    bar reads as a visor); crests and frills must lean back and be thick (thin ones read as sticks / fins);
    big dark dinos need lighter hides and bright stripes; quad legs stay chunky; glow lights stay soft
    (Range 16, Brightness 0.9) or a whole herd turns the colour of the glow.

### Blender -> Roblox pipeline
- Blender is connected through the Blender MCP connector (see the owner's PC notes).
- Export .glb into `PrimalHour/exports` (approved as an Open Cloud upload directory in
  Studio -> Assistant Settings -> MCP Permissions). Upload with the Studio MCP `open_cloud_invoke`
  (asset:read + asset:write are granted, no API key needed), insert, then fix scale/rotation/colours/anchoring.
- Uploads are permanent assets on the owner's account: one upload per finished model, no re-upload spam.
- Proven details (2026-12-08):
  - Model in ROBLOX axes in Blender (1 unit = 1 stud; Blender (x, y, z) = Roblox (x, -z, y)), export glTF
    with +Y up. Scripts: `tools/blender/voxel_kit.py` (boxes, face culling, studs, export),
    `fernwood_kit.py` (props), `dino_kit.py` (dinos + rig json).
  - Colours: a FLOAT_COLOR vertex layer holding the sRGB values you want; in Roblox set MeshPart.Color
    to white (vertex colour x Color). Byte colours come out far too dark.
  - The importer centres each MeshPart on its bounding box; the exported json manifest holds the
    centres. `tools/blender/manifest_to_luau.py` / `rig_to_luau.py` turn it into
    `src/build/Voxel/Kits/<Kit>.luau` / `Voxel/Rigs/<Species>.luau`.
  - Props: `Voxel/PropKit.Install` -> `ServerStorage.PropKits.<Kit>`, `PropKit.Place` to put one down.
    Dinos: `Voxel/DinoRig.Rig(species, InsertService:LoadAsset(id))` -> `ReplicatedStorage.DinoModels`,
    and `DinoBuilder.Build` clones that template (falls back to the old procedural dino when none).
  - Asset ids: Fernwood kit 137241538780005, Parasaurolophus 88650648979536.
  - Spawn a dino in a playtest: from the Client, fire the Studio debug remote
    (`Net.Get("DebugCommand")`) with "SpawnDino" (the command bar can't reach the live DinoService).

## B. Owner's style-guide prompt (verbatim)

```
VISUAL STYLE OVERHAUL — "Detailed Classic Voxel"

DO NOT change any lighting. Leave the Lighting service, Atmosphere, fog, sky, ColorCorrection, bloom, day/night lighting and any lighting scripts exactly as they are. The lighting is already done. This remodel is only models, blocks, colors, textures and animations.

We're remodeling the whole game: map, all biomes, all dinosaurs, and their animations. Read this whole style guide before changing anything, and apply it the same way everywhere so the game looks like one world.

== THE CORE LOOK ==
Classic Roblox meets detailed voxel art. Everything is built from blocks and the classic Roblox stud texture is on top surfaces. It must NOT look plain, empty or low-effort. The goal is "blocky but rich": lots of small blocks, color variation, layering and props, like a high-quality voxel diorama. If an area looks flat or repetitive, it isn't done.

Rules that apply everywhere:
- Blocks and wedges only. No smooth terrain, no spheres, no organic meshes. Curves and slopes are made by stepping blocks.
- Use a consistent grid. Main building block = 1 stud cube or 2x2x2 chunks; fine detail can go down to 0.5 studs. Keep everything aligned to the grid so it looks intentional.
- Stud texture: top-facing surfaces (ground, platforms, roofs, dino backs) get the classic stud look. Use SurfaceType Studs if it renders properly, otherwise a tiled stud Texture with the correct StudsPerTile. Sides and bottoms stay smooth/plastic so the studs read as "the top of a block," like real LEGO/classic Roblox.
- Material: mostly Plastic/SmoothPlastic for the classic feel. Use Neon only for glowing things (lava, eyes, bioluminescent plants, fire). Glass only for water/ice where needed.

== HOW TO PAINT (most important part) ==
You are painting the world by hand through block colors. Never fill a big area with one single color.
- Every material uses a palette of 3–5 shades (e.g. grass: dark green, mid green, light green, yellow-green, a few dirt-brown blocks). Mix them in a natural-looking pattern, not random noise: clusters, patches and gradients.
- Shade the colors: tops slightly lighter, undersides and crevices darker, edges of cliffs a shade lighter for an outline effect. (This is done with block colors only, not lighting settings.)
- Transitions between materials are gradual and blocky: grass → patchy grass/dirt → dirt → stone, over several blocks, never a hard straight line.
- Add wear and life: moss on stone, cracks (darker block lines), wet darker ground near water, scorched blocks near lava, footprint dents, scattered bones.
- Saturated but not neon-bright. Each biome has its own clear color identity so players instantly know where they are.

== MAP DETAIL REQUIREMENTS ==
The map has to feel dense and handcrafted while staying voxel.
- Terrain has height variation everywhere: layered cliffs with visible strata (stripes of different rock shades), stepped hills, ravines, overhangs, caves, rock arches. No big flat open fields without features.
- Big hero landmarks in each biome (a giant tree, a volcano, a skull rock, a waterfall, ruins, a fossil site) that are visible from far away and help navigation.
- Medium props spread everywhere: voxel trees in several sizes and shapes (not one tree copy-pasted), bushes, ferns, giant leaves, boulders, fallen logs, stumps, mushrooms, nests with eggs, dino bones and skulls, rocks in rivers.
- Small detail scattered on top: flowers, grass tufts, pebbles, vines hanging off cliffs, roots, puddles, insects/fireflies (particles).
- Trees: blocky trunks with bark color variation, roots that step into the ground, canopies made of multiple layered leaf blocks in 3+ greens, with some leaves hanging down.
- Water: blocky stepped waterfalls, shallow edges a lighter color, deeper water darker, foam blocks where water hits rocks.
- Biome borders blend over a transition zone (e.g. jungle plants thin out into grassland), never a sharp line.

== PER-BIOME APPROACH ==
For each existing biome, before building, write a short plan with:
1. Color palette (ground, rock, foliage, accent)
2. 2–3 hero landmarks
3. Signature props unique to that biome
Then build it. Each biome should look different enough that a screenshot alone tells you which one it is, using only its blocks, colors and props.

== NIGHT ==
Don't touch the existing night lighting. Just add glowing props in the map (Neon fungi, lava glow, glowing dino eyes, fireflies) so the world still has readable accents at night. Check how your colors look under the current night lighting and adjust the block colors (not the lighting) if anything becomes unreadable.

== DINOSAURS ==
- Built entirely from blocks (Parts, wedges for jaws/claws/spikes), rigged with Motor6Ds: head, jaw, neck, body, tail (3+ segments so it can sway), legs (upper/lower/foot), arms where relevant.
- Blocky but detailed: teeth as small white blocks, claws, nostrils, eye blocks with a bright pupil, scales/stripes/spots painted with block colors, belly a lighter shade, back darker, stud texture on the back.
- Every species has a clear silhouette and its own color scheme, recognizable from far away. Bigger and more dangerous = more spikes, darker colors, glowing eyes at night.
- Size matters: small dinos are quick and twitchy, big ones are huge and heavy compared to the player.
- Always grounded: feet touch the ground, never floating.

== ANIMATIONS ==
Blocky models with smooth, lively animation. Never stiff or robotic.
- Idle: breathing (body rises/falls), head looks around, tail sways, occasional blink or snort.
- Walk/run: weight shifts, head bobs, tail counterbalances, big dinos stomp (add camera shake + dust particles near the player).
- Attack: clear windup (so players can react), fast strike, recovery.
- Roar: head back, jaw wide open, body tenses, plus a shockwave/dust effect.
- Hurt and death: knockback flinch, then a heavy fall that settles on the ground.
- Use easing (not linear) on all keyframes. Overlapping motion: the tail and head lag slightly behind the body.

== PERFORMANCE (must still run on phones) ==
Detail must not destroy frame rate.
- Use StreamingEnabled.
- Build repeated props (trees, rocks, bushes) as reusable models with a few variations, then place copies with rotation/scale/color changes so they don't look identical.
- Anchor all static parts, disable CanCollide/CanTouch/CastShadow on small decorative pieces, and keep collision simple.
- Combine tiny detail parts where it doesn't hurt the look.
- Test the part count and frame rate per biome and report it.

== WORKFLOW ==
1. Do ONE small test area first (a piece of one biome + one dinosaur). Take screenshots and show me before doing everything.
2. After my approval, do the biomes one at a time, screenshotting each one from the ground and from above, and fix anything that looks flat, empty, repetitive or plain before moving on.
3. Keep the existing gameplay systems (spawning, day/night, weapons, lighting, etc.) working and unchanged. This is a visual remodel of models, colors and animations only.
```

Note on B vs. per-biome lighting: the per-biome Look/ATMOS tints in `Config/Biomes.luau` and
LightingController count as lighting -> leave them as they are, EXCEPT the three new fantasy biomes
(Candy, Toy, Ice Age), which the owner wants re-lit to fit their themes.

v133 additions:
- Magma (Cinder) joins those exceptions: the owner asked for a screen-covering ash storm like the Ice
  Age blizzard, so its weather (`AshStorm`) and its own Look in `Config/Biomes.luau` changed. Global
  lighting (Lighting service, presets, sky, bloom, day/night) is still untouched.
- No z-fighting: every build ends with `Polish.FixZFighting({ World, Landscape }, { Landscape })`, run
  again after any separate ground or mines rebuild. New pieces should avoid shared face planes anyway
  (sink a piece half a stud into what it touches, or stand it proud by 0.1+).
- Mines: each tunnel is a solid block sleeve (`CaveBuilder.SleeveAt`, built by `Voxel.Ground`): walls,
  floor and roof of blocks from the mouth to the first maze cell, no old terrain inside it. The mouth
  portal goes where the whole tunnel width has a roof (`CaveBuilder.FaceAlong`).
- Borders: ridged skyline peaks past the playable square, strata bands + drips on every terrace, a
  light scatter of each biome's cheap block trees on the lower terraces (`Voxel.Ledges`). Keep the
  ground under ~90k blocks: wide bands up high, no extra thin strips.

- v134 mountain decor (`Voxel.Mountains`): each biome's own props on the terraces (Blender kit props,
  small ones scaled up) and curtains of hanging deco along the cliff lips (vines, icicles, icing drips,
  bunting + toy bricks, lava falls), waterfalls, Magma peak smoke. Hanging pieces are deco blocks one
  cell wide, standing proud of the rock. Budget ~10k parts for the whole ring; keep new decor deco-only.
