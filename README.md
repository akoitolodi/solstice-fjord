# Solstice Fjord

A relaxing, open-world coastal-to-alpine Roblox experience built with **Unified Realistic Lighting**, **2022 PBR Materials**, **chunked Smooth Voxel Terrain**, and a **mobile-first Frosted-Glass UI**.

## Scenery & Landmarks

1. **Solstice River Bridge** (Spawn Terrace, 34 m) — Stone-and-cedar suspension bridge spanning a turquoise river canyon facing the sunset ocean.
2. **Golden Cove Beach & Pier** (3 m) — Sandy crescent bay, driftwood bonfire, fishing pier, and wooden kayak dock.
3. **Headland Sunset Lighthouse** (42 m) — Dramatic basalt coastal cliff with a rotating beacon light.
4. **Emerald Waterfall Basin** (18 m) — Upper river waterfall canyon, mist effects, fishing shore, and gorge kayak dock.
5. **Whispering Pine Camp** (16 m) — Forest meadow clearing with a crackling campfire and twilight fireflies.
6. **Timberline Switchback Rest** (74 m) — Snowline lookout shelter and warming stone brazier.
7. **Frostpeak Hot Spring & Cabin** (118 m) — Steaming geothermal alpine pool and glowing A-frame cabin.
8. **Solstice Glacier Summit** (162 m) — 360° snow-capped overlook with a Hang-Glider launch deck.

## Features

- **Dynamic Living Sky & Atmosphere Picker**: Starts at Golden-Hour Sunset (`17.65`) with presets for `Golden Sunset`, `Pink Dusk`, `Starry Night`, `Misty Dawn`, `Crisp Day`, and `Live Cycle`, plus `Clear`, `Gentle Snow`, and `Light Rain`.
- **Smooth Traversal**: Third-person & First-person camera toggle, **Photo Mode** (free orbit, zoom, FOV & Depth-of-Field sliders, 4 color filters, HUD hide), buoyant **Wooden Kayaks**, and aerodynamic **Alpine Hang-Gliders**.
- **Relaxing Activities & DataStore Persistence**: 8 discoverable Viewpoint Postcards, 12-species Cozy Fishing Log, Fast-Travel Fjord Map, 3 Graphics Tiers (`Performance`, `HD Balanced`, `Ultra 2K`), and a 5-channel Ambient Audio Mixer — auto-saved via `DataStoreService` with graceful offline fallback.

## Project Structure

- `src/shared/` — Terrain math, landmark layout, lighting presets, fish catalog, DSP sound catalog
- `src/server/` — Voxel terrain sculptor, dynamic weather/cycle & interactive landmark wiring, DataStore persistence, activity service
- `src/client/` — Atmosphere renderer, camera & Photo Mode, kayak/glider physics, fishing visualiser, spatial audio mixer, Frosted-Glass UI
- `src/character/` — Character movement tuning and respawn cleanup
- `tools/build_rbxlx.py` — Generates `SolsticeFjord.rbxlx`
- `tools/validate_project.py` — Validates XML, Luau contracts, spatial clearances, and Rojo manifest
- `tools/publish_roblox.py` — Publishes `SolsticeFjord.rbxlx` to Roblox via Open Cloud

## Build, Validate & Publish

```bash
python3 tools/build_rbxlx.py
python3 tools/validate_project.py
python3 tools/publish_roblox.py --universe-id <UNIVERSE_ID> --place-id <PLACE_ID> --api assets
```
