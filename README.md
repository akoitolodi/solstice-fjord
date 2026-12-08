# Solstice Fjord

A relaxing, open-world coastal-to-alpine Roblox experience built with **Unified Realistic Lighting**, **2022 PBR Materials**, **chunked Smooth Voxel Terrain**, a **Warm Storybook-Cozy Mobile HUD (`v3.0`)**, and a zero-pressure exploration progression loop.

## Scenery & Landmarks

1. **Solstice River Bridge** (Spawn Terrace, 34 m) — Stone-and-cedar suspension bridge spanning a turquoise river canyon facing the sunset ocean.
2. **Golden Cove Beach & Pier** (3 m) — Sandy crescent bay, driftwood bonfire, fishing pier, and wooden kayak dock.
3. **Headland Sunset Lighthouse** (42 m) — Dramatic basalt coastal cliff with a rotating beacon light.
4. **Emerald Waterfall Basin** (18 m) — Upper river waterfall canyon, mist effects, fishing shore, and gorge kayak dock.
5. **Whispering Pine Camp** (16 m) — Forest meadow clearing with a walk-in cozy cabin (`6` personalizable decor slots + Living Fjord Fish Tank), crackling campfire, and twilight fireflies.
6. **Timberline Switchback Rest** (74 m) — Snowline lookout shelter and warming stone brazier.
7. **Frostpeak Hot Spring & Cabin** (118 m) — Steaming geothermal alpine pool and glowing A-frame cabin.
8. **Solstice Glacier Summit** (162 m) — 360° snow-capped overlook with a Hang-Glider launch deck and the unlockable Northern Lights Aurora Finale.

## Features

- **Warm Storybook-Cozy Mobile UI & Photo Studio**: Nunito cream-parchment HUD with `ZIndexBehavior.Sibling`, smooth tween motion, `3P` / `1P` view toggle, and **Photo Mode** (free orbit, pinch zoom, FOV & DoF sliders, `4` filters, HUD hide, and Landmark Postcard stamping).
- **Dynamic 4-Season Sky & Wildlife**: Transitions live across **Spring Blossom**, **Golden Summer**, **Autumn Fjord**, **Winter Snow**, or **Auto Cycle**, alongside `6` sky presets, `3` weather overlays, `3` quality tiers (`Performance`, `HD Balanced`, `Ultra 2K`), ambient wildlife (`AmbientLife`), and a `6`-channel Spatial Audio Mixer (`Ocean`, `River`, `Wind`, `Campfire`, `Chimes`, `Music`).
- **Smooth Traversal & Cozy Fishing**: Buoyant custom-finish **Wooden Kayaks**, aerodynamic **Alpine Hang-Gliders**, `8`-landmark **Fast Travel**, resting benches, and `12`-species Fishing with unlockable rods & bobbers.
- **Zero-Pressure Progression (`v3.0`) & DataStore `v2`**: Server-authoritative **Solstice Coins**, **Walk-In Pine Camp Cabin Decor** (`6` slots incl. animated Fish Tank), **Cozy Kit** (`3` Holdables, `4` Rods, `4` Kayak Finishes, `4` Emotes), `8` **Landmark Postcards**, `3` **Daily Gentle Suggestions**, `5`-subtab **Journal**, and **Northern Lights Finale** — auto-saved in `SolsticeFjord_PlayerData_v2` with automatic `v1 → v2` migration.

## Project Structure

- `src/shared/` — Terrain math, landmark layout, game & reward catalogs (`GameConfig`, `RewardCatalog`), fish catalog, icon & normalized DSP sound catalogs (`IconCatalog`, `SoundCatalog`), interaction registry
- `src/server/` — Bootstrap, voxel terrain sculptor, dynamic cycle director, raycast terrain snapping & prompts (`WorldBuilder`), DataStore `v2` persistence (`PlayerDataService`), progression/kayak/glider/fishing server logic (`ActivityService`)
- `src/client/` — Atmosphere renderer, camera & Photo Mode, traversal physics, fishing visualiser, cabin/holdables/emotes/aurora renderer (`CosmeticsAndCabin`), wildlife (`AmbientLife`), spatial audio mixer, Warm Storybook HUD (`GlassHUD`), and toggleable `TEST v3` diagnostic overlay (`SelfTest`)
- `src/character/` — Character movement tuning and respawn cleanup
- `tools/build_rbxlx.py` — Generates `SolsticeFjord.rbxlx`
- `tools/validate_project.py` — Runs XML/spatial checks, `luau-compile` compiler gate, Roblox datatype API whitelist, HUD/SelfTest contracts, and Rojo manifest verification
- `tools/publish_roblox.py` — Publishes `SolsticeFjord.rbxlx` to Roblox via Open Cloud

## Build, Validate & Publish

```bash
python3 tools/build_rbxlx.py
python3 tools/validate_project.py
python3 tools/publish_roblox.py --universe-id <UNIVERSE_ID> --place-id <PLACE_ID> --api assets
```
