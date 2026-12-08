# Solstice Fjord: Antigravity Master Prompt (4 Parts)

> **INSTRUCTIONS FOR ANTIGRAVITY (read first):** This file holds 3 separate parts of work. Do ONLY Part 1 now, or whichever single part I name. When a part is done, stop and wait for me to say "Do Part N" (or "Do Part N from PROMPTS.md"). Never start the next part on your own and never combine parts. The "Order" and "Notes for me" sections are notes for me, not tasks for you. Only the code blocks under each Part heading are tasks. Save a copy of this file in the project root as PROMPTS.md so I can refer to it later without pasting it again.
>
> **IF I RUN /grill-me:** Interview me about the part I name before building anything. Ask all questions in ONE batch (maximum 8), not one at a time, and give your recommended answer for each so I can reply "use recommended". Ask only about things that are genuinely open or risky after you have read the real code (for example thresholds, color and brightness choices, reward amounts, performance limits, asset load permissions, props or activities you think should be cut, conflicts with existing scripts). Do not re-ask anything this file already decides. Also tell me any problems you see in the plan, with your recommendation. After my answers, list the final decisions in a short table, then start building. Still do NOT publish unless I am in Part 3.

## Order

| Part | What it does |
|---|---|
| 1 | Visual fix: lighting, terrain, trees, asset system, tree house and Christmas tree |
| 2 | Props and cozy activities |
| 3 | Final check and publish |

## Notes for me

- After Parts 1 and 2: play on your phone and send AG a screenshot with one line on what you like and don't like. Also press Play in Studio, wait about 10 seconds, and paste any `[SF-ASSET]` or `[SF-TEST]` FAIL lines from the Output window.
- Every asset ID needs "Get Model" tapped on the Creator Store with the Roblox account that owns Solstice Fjord.
- More IDs later: add them to your message, like "Also use PineTree_A = 123, Flower_A = 456".
- The button audit and fixes and the reward loop (coins, cabin, postcards, journal) are already done in v3, so they are not in this file.

---

## Part 1: Visual fix

### Asset slots for Part 1

| Slot | What it is | Asset ID |
|---|---|---|
| PineTree_A | stylized pine tree / low poly pine | (blank unless I add one) |
| PineTree_B | stylized spruce / snowy pine | (blank unless I add one) |
| BroadleafTree_A | stylized tree | 580221169 |
| CherryTree_A | cherry blossom tree; leave blank to tint BroadleafTree_A pink | (blank unless I add one) |
| Bush_A | stylized bush | (blank unless I add one) |
| Rock_A | stylized rock / low poly boulder | (blank unless I add one) |
| Rock_B | mossy rock | (blank unless I add one) |
| Flower_A | stylized flowers / flower patch | (blank unless I add one) |
| Flower_B | wildflowers (second color) | (blank unless I add one) |
| Flower_C | tall flowers / lavender | (blank unless I add one) |
| GrassTuft_A | stylized grass tuft | (blank unless I add one) |
| Mushroom_A | stylized mushroom | (blank unless I add one) |
| Driftwood_A | driftwood log (optional) | (blank unless I add one) |
| Shell_A | seashell / starfish (optional) | (blank unless I add one) |
| TreeHouse_A | one hero prop | 15761692261 |
| ChristmasTree_A | winter only | 8348481002 |

```text
Visual fix pass for Solstice Fjord v3. Do NOT add gameplay features. Do NOT publish. Keep reports short (tables and one-liners).

BACKGROUND
From my phone playtest screenshots, the world still looks like default Roblox terrain: flat saturated colors, a hard snow line, blocky repeated trees, and no ground detail. I currently play on the Noon preset because GoldenSunset looks too dark to me. The OK 126/126 and TEST v3 badges are showing in the live game.

For every change below: regenerate the place file, run validate_project.py, run the SelfTest suites, and make a git commit per numbered section so I can roll back one section.

1. DEBUG BADGES
Show SelfTest (the TEST pill and the OK counter) only when RunService:IsStudio() is true. Players in the live game must never see them.

2. LIGHTING AND COLOR GRADE
a) GoldenSunset is too dark. Brighten it without losing the warm mood: raise ExposureCompensation (try +0.35 to +0.6), lift Ambient and OutdoorAmbient so shadows do not crush, and soften shadow contrast. It should be as readable on a phone at normal brightness as Noon is, while still feeling like golden hour. Make GoldenSunset the default again once it passes this check.
b) Noon looks flat and over-saturated (pure green grass, pure blue sea and sky, pure white snow). Fix it with a gentle color grade: a slight warm tint in ColorCorrection, saturation reduced about 10 to 15 percent, a touch more contrast, and a muted palette for Terrain.MaterialColors (grass toward olive or sage instead of pure green, water toward a calmer teal, snow slightly warm white).
c) Add depth: Atmosphere haze so far mountains fade softly into the sky, tuned per sky preset (stronger at dawn and sunset, light at noon). No pop when switching presets.
d) Check all 6 sky presets from the bridge spawn and from the lighthouse viewpoint. Report any that look washed out or too dark.

3. NIGHT
a) The sea currently glows as a bright blue band at night. Make the water, sky horizon and Atmosphere at night deep navy with only a soft moonlit shimmer. Find the actual cause of the bright band (water color, Atmosphere, sky preset or Bloom) and fix that, not just one symptom.
b) Make lanterns, cabin windows, camp fires and the lighthouse cast warm amber light pools on the ground and nearby props. The ground around lanterns should visibly glow.
c) Keep the moon and stars as they are. They look great.

4. TERRAIN
a) The snow ends in a hard line above bright green grass. Replace it with a gradual transition band 40 to 60 studs tall made from Rock, Slate, Ground and sparse grass, using noise so the edge is irregular. Steep slopes should show Rock instead of Snow or Grass. Snow should gather mostly on flatter ground and ridges.
b) Add ground color variation: patches of Ground, LeafyGrass, moss and darker soil on the meadows, with no repeating pattern.
c) Add shoreline detail: soft foam strips where water meets sand and rock at the cove, the river banks and the waterfall pool. Keep it cheap (reuse the existing surf spray approach or thin semi-transparent strips) and cheaper still on the Smooth tier.
d) Keep trails readable.

5. TREE AND FLOWER ASSET SYSTEM
I filled in some Creator Store model IDs in the Part 1 asset table. Build the system now so blank slots still work.
a) Create AssetCatalog.luau in the shared modules. It maps each slot name (PineTree_A, PineTree_B, BroadleafTree_A, CherryTree_A, Bush_A, Rock_A, Rock_B, Flower_A, Flower_B, Flower_C, GrassTuft_A, Mushroom_A, Driftwood_A, Shell_A, TreeHouse_A, ChristmasTree_A) to an asset ID. A blank or 0 means "use the procedural fallback".
b) Loader (server side, in WorldBuilder or a new AssetLoader): load each non-blank ID once with InsertService:LoadAsset inside pcall, cache the result, and clone it for every placement. Note: LoadAsset only works for assets owned by the experience creator, so IDs I got through "Get Model" on the creator account should work. If any load fails, keep the procedural fallback for that slot and print a clear line.
c) Print one line per slot at boot in Studio: [SF-ASSET] OK/FAIL | slot | id | reason | part count. I will paste these lines back to you if anything fails.
d) SAFETY: free models can contain scripts. After loading each asset, destroy every Script, LocalScript and ModuleScript inside it, plus any Sound, Fire, Smoke, Sparkles, ForceField, SelectionBox or other unexpected instance. Keep only Models, Parts, MeshParts, SpecialMesh, SurfaceAppearance, Decal, Texture, Attachment and ParticleEmitter that I allow. Print what was removed. Never require() or run code from a loaded asset.
e) Normalize each loaded asset: pivot at the base, scale to a sensible real-world size per slot (pine 28 to 45 studs, broadleaf 20 to 32, cherry 18 to 26, bush 3 to 6, rock 3 to 14, flower patch 1.5 to 3, grass tuft 1 to 2.5, mushroom 0.8 to 2), and make sure it sits correctly on terrain.
f) Performance flags: Anchored = true on everything. CanCollide = false, CanTouch = false and CanQuery = false on flowers, grass, mushrooms, shells and bushes. Trees collide only on the trunk. CastShadow = false on small props. Use the existing runtime terrain-snapping step for every placement, and destroy any placement that lands in water.
g) Placement by biome, replacing or supplementing the current procedural trees where a slot is filled:
   - Alpine and meadow slopes: pines and spruces, snow-dusted above the snow band, with clusters and clearings instead of an even spread.
   - Valley: broadleaf trees mixed with bushes and boulders.
   - Waterfall basin: cherry trees clearly pink. If CherryTree_A is blank but BroadleafTree_A is filled, clone BroadleafTree_A and tint its canopy parts a soft cherry pink (via the Color property) for these trees.
   - Pine camp and forest floor: mushrooms and ferns.
   - Meadows: flower patches in groups of 3 to 9 in different colors, plus grass tufts.
   - Beach: driftwood and shells.
   - Vary scale (plus or minus 20 percent), rotation and a slight tilt on every placement so nothing repeats visibly. Keep trails, the bridge, docks, decks and landmark footprints clear (use the WorldLayout exclusion zones).
h) Seasons: make loaded trees respond to the season system as well as possible (for example by tinting canopy MeshParts with their Color property, and swapping a snow-dusted variant for Winter). Anything that cannot be tinted should be reported in the final table.
i) Budget: report the part and instance count before and after. Keep the added parts under 1500 for the Performance tier and use distance-based hiding or StreamingEnabled so phones do not struggle. Give the Smooth tier fewer flowers and grass tufts.
j) The procedural fallback trees must still work. Also fix the cherry trees there: the spring blossom canopy currently renders gray-purple. Find out why (material, color or lighting) and make it a clear soft pink.
k) HERO PROPS (one-offs, not scattered). These two slots are exceptions to the light rule in 5d: keep their lights, but cap them as described. If a slot is blank, skip it.
   - TreeHouse_A: place exactly ONE, on flat ground near Whispering Pine Camp, outside the trails and the cabin footprint, scaled so it looks natural next to the pines. Keep collision so players can walk around it and keep any stairs or ladder only if they are plain parts. Keep at most 3 warm lights with Range under 16 and Brightness under 1.2. Remove scripts, sounds and anything that flickers.
   - ChristmasTree_A: visible ONLY in the Winter season (including the winter phase of the Auto cycle). Place one beside the Pine Camp campfire and one outside the cabin doorway. Fade it in and out gently on season change. Keep at most 2 warm lights per tree with Range under 12, and no blinking or strobing lights or particles. Gift boxes and ornaments are fine.
   - Both props count toward the budgets: keep total lights at 60 or fewer (currently 43) and report the part and light counts for each prop.
   - Keep the world uncluttered: no more than 1 tree house and 2 Christmas trees in total.

6. FIRST-TIME HINT
Show one gentle toast the first time a new player joins (cozy style from DESIGN.md): something like "Fish at the bridge, explore the trails, and earn coins for your cabin." Show it once per player and save the flag in the DataStore so it never repeats.

7. VERIFY AND REPORT
- Run validate_project.py and all SelfTest suites (they must still pass in Studio).
- Give me a table: section | what changed | anything you could not do and why.
- Give the before and after instance, part, light and particle counts.
- List every [SF-ASSET] line and every slot that is still blank.
- Do NOT publish. Wait for my approval.
```

---

## Part 2: Props and cozy activities

This part builds on Part 1 (AssetCatalog.luau and the asset loader).

### Asset slots for Part 2

| Slot | Used for | Asset ID |
|---|---|---|
| StringLights_A | String lights at camp, pier and bridge | 5651835124 |
| LanternPost_A | Trail lantern posts | 94709305362635 |
| Signpost_A | Landmark and junction signs | 8941428475 |
| Rowboat_A | Moored rowboats | 639159447 |
| Sailboat_A | Distant sailboats | 8713461501 |
| Hammock_A | Relax spots | 104710947189377 |
| TreeSwing_A | Swing spot | 5062531363 |
| PicnicSet_A | Picnic spots | 122803412472851 |
| Tent_A | Camp tents | 341666811 |
| Firewood_A | Firewood stacks | 2931657008 |
| Telescope_A | Viewpoint telescopes | 1748881264 |

```text
Add props and cozy activities to Solstice Fjord (Part 2). This builds on Part 1: AssetCatalog.luau and the asset loader. If they do not exist yet, build them first exactly as described in Part 1 (section 5, parts a to f). Do NOT publish. Keep reports short (tables and one-liners). Make a git commit after each section (A, B, C) so I can roll back one section.

GLOBAL RULES
- Extend AssetCatalog.luau with the 11 new slots from the Part 2 table (StringLights_A, LanternPost_A, Signpost_A, Rowboat_A, Sailboat_A, Hammock_A, TreeSwing_A, PicnicSet_A, Tent_A, Firewood_A, Telescope_A). Print one [SF-ASSET] OK/FAIL line per slot in Studio. A blank or failing slot falls back to a simple procedural version or is skipped. Say which in the report.
- SAFETY for every loaded asset: destroy every Script, LocalScript, ModuleScript, Sound, Fire, Smoke and Sparkles inside it. Never run code from a loaded asset. Keep lights only where this prompt allows them.
- PERFORMANCE: Anchored = true on decor, CanCollide = false for decor you do not need to walk on, CanQuery and CanTouch = false and CastShadow = false on small props. Snap everything to terrain with the existing raycast step. The whole game stays at or under 60 lights in total (currently about 43, plus the Christmas trees and tree house from Part 1). Use Neon material and particles for glow instead of new lights wherever possible. Distance-cull anything decorative and animated. Give the Smooth tier fewer or simpler versions.
- Every new interaction (ProximityPrompt, button, card) uses cozy ActionText, follows DESIGN.md, and is added to the SelfTest suites and to validate_project.py. Every reward is granted by the server after validation. Rate-limit every new RemoteEvent.
- Extend the DataStore save with the new fields (with defaults for old saves). Existing v2 saves must keep working, including discoveries, fish log, cabin decor and preferences.
- No combat, timers, pressure or punishment. Keep the world uncluttered.

========== SECTION A: PROP PLACEMENT (hand-placed at chosen spots, not scattered) ==========
Use WorldLayout so nothing blocks trails, the bridge, docks, decks or landmark footprints. Scale each prop to a believable size next to the existing structures.

1. StringLights_A: hang them at Whispering Pine Camp (between the cabin roof corner, a lantern post and a pine), along the Golden Cove Pier posts, and on the Solstice Bridge west balcony railing. Bulbs use Neon material and follow the existing evening glow logic (dim by day, warm from 17.35 to 6.8). At most 1 real light per string.
2. LanternPost_A: 10 to 14 along the main trails, 40 to 60 studs apart, concentrated near landmarks. Replace the existing trailside lanterns that overlap so lights do not pile up. Each has one warm light with Range at most 14 that follows the day/night lantern logic. Enable lights only on posts within 120 studs of the player (client side) to protect phones.
3. Signpost_A: one at each of the 8 landmarks showing the landmark name and elevation on a SurfaceGui in the DESIGN.md font and palette, plus 4 trail-junction signs pointing to the two nearest landmarks with approximate distances. Text must be readable from about 12 studs on a phone.
4. Rowboat_A: 2 moored rowboats, one at Golden Cove Pier and one at the Emerald Lagoon ledge, tied with a short rope, floating at the water surface with a gentle client-side bob. Decorative only and must not interfere with kayak launch or paths.
5. Sailboat_A: 2 distant sailboats on the western ocean, well beyond the play area, on slow looping drift paths. Client-side only, distance-culled, and they should read as silhouettes against the sunset. Hide them on the Smooth tier.
6. Hammock_A: 2 placements, one between two pines at Pine Camp and one at the Emerald Waterfall viewpoint. Interaction: ProximityPrompt "Relax". It seats the player (use an invisible Seat if the model has none), adds a gentle sway tween, and the player leaves with the existing Stand Up pill or by jumping. Grants the "Rest" first-time moment.
7. TreeSwing_A: 1 on a large broadleaf tree in the meadow near the bridge. ProximityPrompt "Swing". The player sits and the swing sways in a gentle arc (if tweening a seat causes physics jitter, sway only the swing model while occupied). Grants "Rest".
8. PicnicSet_A: 2 placements, one on the meadow by the bridge west terrace facing the sunset and one on the lighthouse headland. 3 sit points around each blanket with ProximityPrompt "Sit". No food gameplay. Grants "Rest".
9. Tent_A: 2 at Pine Camp near the fire, entrances facing the fire, clear of trails. Decor only, with a soft Neon glow inside instead of a light.
10. Firewood_A: stacks beside every campfire, the Timberline brazier, the lodge hearth and the cabin door (6 to 8 stacks total), rotated randomly, snapped to terrain.
11. Telescope_A: 2 placements, at the Headland Lighthouse viewpoint and on the Glacier Summit deck. ProximityPrompt "Look through telescope". The camera zooms smoothly to a narrow field of view (about 18 to 25), the player can drag to look around within about 60 degrees of the facing direction, a soft circular vignette appears, and a "Done" pill (same style as the context pill) exits. Leaving also happens on movement input. It must not conflict with Photo Mode, the 3P/1P toggle, the kayak or the glider (disable the prompt while those are active). Grants "Telescope".

========== SECTION B: COZY ACTIVITIES (server-authoritative) ==========
B1. First-time cozy moments
Add five first-time moments to RewardCatalog, each giving +20 Solstice Coins once: Rest (hammock, swing or picnic), Cook, Telescope, Sky Lantern, Rainbow. Show them as soft checkmarks in the Journal Overview under a "Cozy moments" row.

B2. Cook your catch
- Data: add fishStock (species to count, capped at 10 per species, increased by every successful catch) and cooked (species to true) to the player data.
- At every lit fire in the game (campfires, the Timberline brazier, the lodge hearth), add ProximityPrompt "Cook a fish". If the player has no fish, show a gentle toast "Catch a fish first". Otherwise show a small cozy card listing the species the player holds with counts, and tap one to cook it.
- Cooking: a 4 second sequence with a fish on a stick over the fire (procedural), soft sizzle sound (add a Sizzle slot to SoundCatalog with the built-in fallback) and small steam particles. Walking away cancels it and the fish is not consumed. The server validates that the player holds the fish and stands within 12 studs of a lit fire, and allows at most 1 cook per 4 seconds.
- Rewards (non-grindy): the first time each species is cooked gives +15 coins and marks the recipe as learned. Every later cook gives +2 coins and a warm toast like "Delicious Fjord Silver Salmon!". Also grants the Cook first-time moment once.
- Use the existing emote system for a happy finish (Cheers with Tea if unlocked, otherwise just the toast and a small heart or steam particle). No new animation assets are needed.

B3. Sky lanterns
- Locations: the Solstice Bridge west balcony, Whispering Pine Camp and the end of Golden Cove Pier.
- ProximityPrompt "Release a sky lantern" is available only in the evening and night window (17.35 to 6.8, the existing lantern-glow window). Outside it, show "Come back at dusk".
- Server validates a 15 second cooldown per player and at most 3 active lanterns per player, then tells all clients with a RemoteEvent (position and seed). Clients render a paper lantern (Neon material plus a soft particle glow, no PointLight) that floats up about 150 studs over about 45 seconds with a gentle sway and fades near the end. Cap rendered lanterns at 20 per client (6 on Smooth) and let older ones fade first.
- Rewards: first release grants the Sky Lantern moment. Add a "Lanterns released" counter to the Journal Spots subtab. No coins for repeats.

B4. Beach finds
- 12 collectibles: 8 shells or starfish (use Shell_A when filled, otherwise a simple procedural shell) and 4 messages in bottles (procedural glass bottle).
- Place them at fixed seeded positions on Golden Cove beach, the river mouth, the lagoon shore and the lighthouse cove, snapped to the sand and at least 8 studs from trails. Each shows a faint sparkle only within 30 studs.
- ProximityPrompt "Pick up". Once per player, saved, and hidden for that player afterwards (client side). Shells give +10 coins and bottles give +25.
- Each bottle contains a short warm note (1 to 3 sentences). Write 4 different notes (for example a traveler's wish, a tea recipe, a lighthouse keeper's remark, a postcard from the mountain). Show it on a small cozy card and let the player re-read found bottles in the Journal Spots subtab.
- Add "Beach finds X/12" to the Journal Spots subtab. Do NOT change the Northern Lights finale requirements.

B5. Rainbow after Soft Mist
- When the player switches the Soft Mist weather overlay off during a daytime sky preset after it was on for at least 20 seconds, show a soft rainbow arc over the valley for about 60 seconds. Fade it in and out over 4 seconds each.
- Use the cheapest approach: a Beam with a rainbow ColorSequence and curved ends, or thin semi-transparent Neon segments. Client side only. Create it on trigger and destroy it afterwards.
- Grants the Rainbow moment once.

B6. Journal updates
- Overview: add the "Cozy moments" row (5 soft checkmarks).
- Fish subtab: show "Recipes learned X/12" and a small cooked mark per species.
- Spots subtab: show "Beach finds X/12", re-readable bottle notes, and "Lanterns released".
- Use the cozy style from DESIGN.md. No red or warning colors. Keep everything mobile safe.

========== SECTION C: VERIFY AND REPORT ==========
- Run validate_project.py and all SelfTest suites, including every new interaction. All must pass in Studio.
- List every [SF-ASSET] line for the 11 new slots and say which slots use a fallback.
- Give before and after counts: instances, parts, lights and particles, and an estimate for the Smooth, HD and Ultra tiers.
- Give a table: section | what changed | anything you could not do and why.
- Do NOT publish. Wait for my approval.
```

---

## Part 3: Final check and publish

```text
Final pass before publishing Solstice Fjord.
1. Re-run the full [SF-TEST] self-test and validate_project.py, and review every script for runtime errors, nil references and memory leaks (disconnected connections, leftover tweens, undestroyed instances).
2. Confirm no debug UI (the TEST pill and OK counter) shows outside Studio.
3. Estimate mobile performance: part, particle, light and active sound counts. Reduce anything excessive on the Smooth tier.
4. Make sure joining, respawning, leaving and rejoining all keep data and UI working, including existing v2 save data and the new fields.
5. List the [SF-ASSET] results for every slot and say which slots use a fallback.
6. Update the game guide with everything that changed.
7. Only if there are zero FAIL results: back up the previous revision, commit with a clear message, publish as the next revision, and tell me the new revision number. If anything fails, do not publish. Tell me what failed instead.
Keep reports short: tables and one-liners.
```
