# Solstice Fjord: Antigravity Prompts (3 Rounds)

> **INSTRUCTIONS FOR ANTIGRAVITY (read first):** This file holds 3 separate rounds of work. Do ONLY Round 1 now. When Round 1 is done, stop and wait for me to tell you to continue. Never start Round 2 or Round 3 on your own, and never combine rounds. The "Order" and "How to use" sections below are notes for me, not tasks for you. Only the code blocks under each Round heading are tasks. When I later say "Do Round 2" or "Do Round 3", do only that round, following its prompt exactly. Save a copy of this file in the project root as PROMPTS.md so I can refer to it later without pasting it again.

The original 7 prompts, grouped into 3 rounds to save usage. Send **one round at a time**, in order, and test between rounds.

## Order

| Round | What it does | Covers |
|---|---|---|
| 1 | Fix every button | Button audit and self-test |
| 2 | Make it look and sound cozy | Design, lighting, world polish, audio |
| 3 | Add depth and ship | Reward loop, final check, publish |

## How to use

- **Round 1:** After AG finishes, open the build in Studio, press Play, wait about 10 seconds, and copy every `[SF-TEST]` line from the Output window. Send those lines back to AG if anything failed. If everything passed, go to Round 2.
- **Round 2:** After AG finishes, play the new build on your phone and send AG one screenshot plus one line on what you like and don't like. Then go to Round 3.
- **Round 3:** AG writes a plan first and stops. Read it, then reply `Approved` (or tell it what to change). It will then build, check and publish.
- To make it feel like a specific game, add this line to the start of Round 2: `Reference attached screenshots of [game] and match its UI feel (spacing, button shape, color warmth) without copying its assets.`
- Roblox audio and icons have to be uploaded or picked from the Creator Store, so AG will give you slot lists where you only paste the IDs.

---

## Round 1: Button and interaction audit

```text
Do a full button and interaction audit of Solstice Fjord. Do NOT change visuals or add features in this pass. The only goal is that every button and prompt works on mobile touch and desktop.

Context: the last build was validated statically only (XML, syntax, geometry). Nothing was ever run or tapped, so assume some interactions are broken.

Keep your report short: tables and one-line reasons, no long explanations.

STEP 1 - INVENTORY
List every interactive element:
- GlassHUD: Photo, 3P/1P, Menu, all 5 tabs (Seasons, Sky, Travel, Finds, Audio), season buttons, sky presets, weather buttons, Visit buttons on the 8 landmark cards, Viewpoints/Fish Log toggles, graphics tier selector, mute, volume +/- for all 5 channels
- Context pill buttons: Reel In!, Cancel Cast, Stow Glider, Exit Kayak, Stand Up, Deploy Glider
- Photo Mode capsule: FOV, blur, 4 filters, Snap, Hide, tap-to-restore
- All ProximityPrompts: both kayak docks, glider launch, 4 campfires/braziers/hearths, fishing spots, benches

STEP 2 - TRACE EACH ONE
For every element, trace the full chain: click -> client handler -> ClientBus or RemoteEvent -> server handler -> visible result. Report any broken link:
- name mismatches between buttons, scripts and remotes
- handlers never connected, or events fired but never listened to (or the reverse)
- nil references and WaitForChild calls that can hang or time out
- ProximityPrompts with wrong parent, missing ActionText, or bad MaxActivationDistance
- script type or location mistakes (Script vs LocalScript, wrong container, load order)

STEP 3 - CHECK THE UI LAYOUT
Check these for every button: Visible, Active, Interactable, AbsoluteSize above 0, ZIndex and sibling order. Check that no full-screen or larger frame with Active=true sits above it and swallows touches. Check that buttons do not overlap the Roblox mobile thumbstick and jump button.

STEP 4 - BUILD A SELF-TEST
Create a Studio-only module that runs only when RunService:IsStudio() and a DEBUG flag is true. After the HUD loads, it should:
- use PlayerGui:GetGuiObjectsAtPosition at the center of every button and confirm the topmost object is that button or its child
- call each button's handler through an exposed handler table and catch errors with pcall
- confirm each RemoteEvent has both a client and a server listener
- print one line per element in this format: [SF-TEST] PASS/FAIL | element | reason
- finish with a summary count

STEP 5 - FIX
Fix every FAIL at its root cause. Add on-screen error toasts or logging for any action that fails silently. Add the new checks to validate_project.py so a button with no handler or a remote with a missing end fails validation.

STEP 6 - REPORT
Give me a table of: element | what was wrong | how you fixed it. Then regenerate the place file and run validate_project.py. Do NOT publish yet. Wait for my confirmation.
```

---

## Round 2: Design, lighting, world polish and audio

```text
Make Solstice Fjord feel cozy, warm and hand-made. This round has 4 parts, A to D. Do them in order. Do NOT change gameplay logic or add new gameplay features in this round.

RULES FOR THE WHOLE ROUND
- After each part: regenerate the place file, run validate_project.py, re-run the [SF-TEST] self-test from the button audit, and make a git commit named after the part (so I can roll back one part if it breaks).
- Never break any button. If a part causes an [SF-TEST] FAIL, fix it before moving on.
- Keep performance reasonable for phones. Give the Smooth tier a cheaper version of every new effect.
- Keep reports short: tables and one-liners, no long explanations.
- Do NOT publish. Give me ONE combined report at the very end and wait for my approval.

========== PART A: DESIGN (HUD and look) ==========
Restyle the UI so it feels cozy and hand-made instead of dark and techy. Only visuals.

FIRST write DESIGN.md in the project root and follow it for every UI change from now on. It must define:
- Palette: warm cream panels (about RGB 250,244,232), sunset amber and coral accents, soft sage and teal secondary, warm brown text instead of black, a muted mint for success. No pure black, no pure white.
- One rounded font family used everywhere (a friendly Roblox font like Nunito or FredokaOne).
- Shape rules: large UICorner radii on everything, a soft UIStroke on panels, a subtle UIGradient, a soft drop shadow, consistent padding on a fixed spacing scale.
- Motion rules: TweenService only. Buttons scale to about 0.96 on press and 1.04 on hover, panels slide and fade in with an ease-out back curve, tab switches cross-fade, toasts float up gently. Nothing snappy or flashy.
- Sound rules: a soft tap sound on every button, a gentle open/close sound for the menu.

THEN restyle, keeping the current layout and mobile safe areas:
- Top-left location pill, top-right 3-icon strip, bottom-center context pill, and the 5-tab bottom sheet (Seasons, Sky, Travel, Finds, Audio).
- Photo Mode capsule, toasts, the fishing Reel In button, and the Fish Log and Viewpoints cards.
- Replace plain text icons with friendly, consistent icons. If you need uploaded image assets, give me a list of the icons needed (names and sizes) and wire them through a single IconCatalog module where I only paste asset IDs. Until then, use clean placeholders.
- Keep every button's ZIndex, size and touch area safe for mobile. Keep text readable on bright sunset backgrounds and at night. Check phone portrait, phone landscape and desktop sizes.

========== PART B: LIGHTING AND ATMOSPHERE ==========
Improve the mood of the world itself without adding new objects. Do NOT touch the UI.

1. Per-area atmosphere: the beach and cove soft teal-gold, the bridge warm amber, the pine camp green and dappled, the waterfall cool and misty, the alpine zones crisp and pale blue, the summit bright and airy. Blend smoothly between areas using the player's position (no hard pops) by adjusting Atmosphere, ColorCorrection, Bloom and fog gently.
2. Make GoldenSunset the best-looking default: stronger warm light on the bridge and ocean, long soft shadows, light shafts through the pines, a subtle warm haze at the horizon.
3. Night: more lantern glow pools on the ground, a soft moonlight tint, visible stars, gentle bloom, but still readable.
4. Water: tune color and transparency so the river, the ocean and the lagoon each look different (clear turquoise, deeper blue, emerald).
5. Check each of the 8 landmarks from the player's typical approach direction and fix anything flat, blown out, too dark or too foggy.
6. Arrival moment: when a player joins, fade in from warm white while the camera glides slightly over the bridge view.

========== PART C: WORLD POLISH (hand-made feel) ==========
Make the world feel hand-placed instead of generated. No gameplay or UI changes.

- Replace obvious repetition: vary tree sizes, tilt and spacing, add clusters and clearings, keep trails readable.
- Add small details: flower patches, tall grass tufts, mushrooms, stepping stones, driftwood, shells and tide pools near the cove, mossy rocks near the waterfall, wildflowers on the meadow.
- Add landmark storytelling: wooden signposts with landmark names, hanging string lights at the camp and pier, a small tea table and blankets at the camp, flag lines at the cove, a fishing hut or rod rack at the pier.
- Add very light ambient life: seagulls circling the lighthouse headland, koi in the Emerald Lagoon, butterflies at the pine camp, a few birds crossing the sky at sunset. Make each of them client-side only and distance-culled.
- Make trails more obvious with subtle ground material and color variation instead of hard stripes.
- Make sure nothing floats or clips into terrain. Reuse the runtime terrain-snapping step for every new prop.
- Keep part count and particle count reasonable for mobile. Report the new instance and part counts.

========== PART D: AUDIO ==========
Improve the audio. No visual or gameplay changes except the new Audio tab controls.

1. Keep the current 5-channel mixer and spatial logic, but make it richer with layers: ocean = two wave layers with different pitch and slow volume swells, wind = soft low layer plus occasional gust, forest = birds by day and crickets by night, river and falls = low rush plus brighter splash near the falls.
2. Add a soft background music channel, very low by default, with its own slider and mute in the Audio tab. Support looping and a gentle crossfade between a day track and a night track depending on ClockTime.
3. Add soft one-shots: footsteps by surface (grass, wood, stone, snow, sand), a sit sound, a kayak paddle splash, a glider whoosh, a camera shutter, and a warm chime for discoveries.
4. Wire everything through SoundCatalog.CustomOverrides so I can paste uploaded or Creator Store rbxassetid values later. Produce a table of every audio slot: slot name, what it should sound like, loop or one-shot, suggested length, and the exact field where I paste the ID. Until I add IDs, keep built-in fallbacks working with no errors.
5. Never let any single sound be harsh or loud. Normalize volumes and cap the maximum.

========== FINAL REPORT ==========
When all 4 parts are done, give me:
- a short summary per part of what changed
- the list of icons needed (Part A) and the audio slot table (Part D)
- the new part, light and particle counts
- the [SF-TEST] summary and validate_project.py result
Then wait for my approval.
```

---

## Round 3: Reward loop, final check and publish

```text
This round adds depth to Solstice Fjord and then ships it. It has two stages.

STAGE 1 - PLAN (stop after this stage)
Write a short design doc for a gentle reward loop and STOP. Do not write any code until I reply "Approved". The doc must be short, with a table per system. No combat, no timers, no pressure, no punishment, no streak loss.

Systems to cover:
1. Coins: caught fish, new viewpoints, and first-time activities give coins. Rarer fish give more. Server-authoritative: the server validates catches and discoveries before granting anything.
2. Cabin at Whispering Pine Camp: a decorate mode with placeable items (lanterns, rugs, plants, shelves, trophies, a fish tank showing fish the player has caught). Save placements per player.
3. Shop-free unlocks: coins unlock decorations, new holdables (tea cup, lantern, journal), cosmetic fishing rods and kayak colors, and emotes (sit anywhere, stargaze, wave, cheers with tea).
4. Postcards: using Photo Mode at each of the 8 landmarks stores a postcard stamp in a collection page.
5. Daily gentle suggestions, not quests with penalties: for example "watch the sunset from the lighthouse" or "catch a fish at the waterfall". They give small bonus coins and are never required.
6. A collection journal: viewpoints, fish, postcards, decorations. When the whole journal is complete, trigger a special Northern Lights night over the Glacier Summit.
7. UI: a Journal tab in the bottom sheet using the cozy style from DESIGN.md. Soft progress bars, no red or warning colors.
8. Persistence: bump the DataStore to a new version with migration from v1 so nobody loses their discoveries, fish log or preferences.

For each system also list the cost estimate in coins, so the economy feels relaxed (no grinding).

STAGE 2 - BUILD, CHECK AND PUBLISH (only after I reply "Approved")
Build in small steps: data and server logic first, then UI, then content. Keep the client/server separation and the ClientBus pattern. Add every new button to the [SF-TEST] self-test and to validate_project.py. Make a git commit after each step.

Then do the final pass:
1. Re-run the full [SF-TEST] self-test and validate_project.py, and review every script for runtime errors, nil references and memory leaks (disconnected connections, leftover tweens, undestroyed instances).
2. Estimate mobile performance: part count, particle count, light count and active sounds. Reduce anything excessive on the Smooth tier.
3. Make sure joining, respawning, leaving and rejoining all keep data and UI working, including migration of existing v1 save data.
4. Update the game guide with everything that changed.
5. Only if there are zero FAIL results: back up the previous revision, commit with a clear message, publish as the next revision, and tell me the new revision number. If anything fails, do not publish. Tell me what failed instead.

Keep reports short: tables and one-liners.
```
