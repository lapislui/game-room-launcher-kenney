# CLAUDE.md — Game Room Launcher (Kenney edition)

Godot 4.8 GDScript project: a walkable 3D game room + island world that launches the user's installed PC games. Owner: Keval (lapislui).

- Active repo: https://github.com/lapislui/game-room-launcher-kenney — all new work goes here.
- Old repo: https://github.com/lapislui/game-room-launcher — frozen, do not push.

## Setup

- Godot 4.8 on PATH (also tested on 4.7.1). On Windows use Git Bash for the scripts.
- SteamGridDB covers need `SGDB_API_KEY` in the environment, or the key in the in-game settings (saved to `user://settings.json`). The key is never stored in repo files.

## Tests

Run the suite with strict warnings, and always remove the override afterwards:

```bash
cp tests/strict_warnings.cfg override.cfg
GODOT=godot timeout 580 tests/run_tests.sh
rm override.cfg
```

- `tests/mock_sgdb.py` serves fake SteamGridDB on port 8765 (`cover_art_test.gd`).
- `tests/mock_synvy.py` serves fake Synvy on port 8766, enabled with `MOCK_SYNVY` (`synvy_test.gd`).
- `smoke_test.gd` loads every scene and script.
- Tests never call the real SteamGridDB or Synvy servers.

## Workflow

1. Make the change, run the tests above.
2. Grep for secrets before every commit and export (see Security):
   `git grep -nIE 'ghp_[A-Za-z0-9]{36}|github_pat_|sk-[A-Za-z0-9_-]{32,}|AKIA[0-9A-Z]{16}|xox[abp]-|PRIVATE KEY-----'`
3. Commit to `main`, push, check GitHub Actions is green.
4. Windows export: `godot --headless --path . --export-release "Windows Desktop" build/GameRoomLauncher.exe` (`/build/` is gitignored). Grep the build for secrets too.
   GitHub Actions (`.github/workflows/build.yml`) does this on every push to `main`: tests, Windows export, a credential scan of the `.exe` (tokens/API keys, plus a private key only when a base64 body follows its header — the bare `BEGIN ... PRIVATE KEY` headers are in every Godot executable and are not a leak; the scan never prints what it matched), and uploads it as the `GameRoomLauncher-windows` artifact (also runnable by hand: Actions → Test and build → Run workflow). A `v*` tag also attaches it to a release — only on Keval's say-so.

Do not create release tags (e.g. v1.0.0) unless Keval explicitly asks.

## Models

Procedural meshes built in code — candidates to swap for Kenney models:
`scripts/world/collectibles.gd` (shells, gems), `scripts/world/wildlife.gd` (birds, rabbits, butterflies): no kit covers them yet. `scripts/world/world.gd` is terrain, sea and boundary (no models needed); `scripts/items/fishing.gd` only builds the float and line.
Staying procedural: `scripts/build.gd` (geometry helpers), `scripts/props/led_strip.gd` (a glowing bar).

Done: `scripts/vehicles/car.gd` uses Kenney Car Kit `sedan-sports.glb` (scale 1.3, so the roof rack stays below the 1.6 m eye height), with the box-built car as the fallback.
Done: `scripts/world/nature.gd` trees, rocks, shrubs and ferns are Kenney Nature Kit (3 variants each, listed in `MODELS`; own RNG so the layout is unchanged), made matte (they import as metallic = 1) and recoloured via `RECOLOUR`. Fallbacks: built-in trees and the Poly Haven rock/shrub/fern. Rocks now sit on the ground with turned box collision (before, all 13 were buried out of sight).
Done: `scripts/world/town.gd` buildings are Kenney City Kit Commercial (model per entry in `BUILDINGS`, `MODEL_SCALE` 8, fronts turned from -z to face the road; sizes in `BUILDINGS` are the scaled models', used by the map too). Night windows: an additive copy of each model textured with `Textures/windows_night.png`. Neon signs kept. Fallback: the textured box building. Street lamps (Roads `light-curved`, arm turned over the road), benches and bins (Furniture Kit), dumpster and barrels at the fuel station are Kenney too, each with the old one as fallback. Kept as built: the road ribbon (Kenney road tiles are grid-only), the fuel station canopy, pumps and kiosk (no kit has a fitting one).
Done: caught fish (`ItemDB.model`, `_kenney_fish`) are Survival Kit `fish` / `fish-large` with a plain colour per kind (the kit's texture is a brown trout); glowfin glows. Fallback: sphere-and-fin fish.
Done: townspeople are Kenney Mini Characters (`scripts/mini_character_look.gd`, a CharacterLook subclass playing the kit's clips; who is which model: `TownPeople.MODELS`). The kit has no wave/knock (interact-right stands in) and its sit is on the floor (lifted `SIT_LIFT`). Your own body stays CharacterLook (needs swim, climb, glide, crawl). Fallback: the box-built CharacterLook in each person's colours.
In progress: house furniture. `Materials.model(name)` swaps Poly Haven models for Kenney Furniture Kit pieces listed in `Materials.KENNEY_SWAPS`, stretched to the Poly Haven model's exact box (so seats, collision and tops stay put; Poly Haven is the fallback). Done for the game room: sofa, coffee table (tinted dark), plants, cardboard box (the plants also change in the bedroom and wherever `Furniture.plant` is used). Kept Poly Haven (no good Kenney match): pendant lamp, throw pillows, dartboard, wall clock, desk lamp, rubber duck. Built-in pieces use `Materials.kenney_furniture(piece, box, yaw, keep_proportions)` (null if the file is missing, so the caller keeps its own build) and `Materials.kenney_colours(node, {material name: colour})`. Done for the bedroom: bed (`bedDouble`, turned a quarter, box collision), nightstand and dresser (`cabinetBedDrawer` shell with its drawer/door hidden, our sliding drawers in flat colours in front: `drawer.setup(colour, true)`), table lamp (`lampRoundTable`, shade glows, no shadows), rug (`rugRectangle`, opt-in via `Furniture.rug`'s `kenney_colour`). Colours: `Furniture.KENNEY_*`. Kept Poly Haven: alarm clock, picture frame, wicker basket, wall clock. Next: game room floor lamp (`lampSquareFloor`), pendant (`lampSquareCeiling`?), PC desk, keyboard, mouse, rug, throw pillows; then ceiling fan, radio, and the exterior bench and bin (reuse `bench`, `trashcan`).

Scripts that already load imported models (Poly Haven CC0):
`bedroom.gd`, `game_room.gd`, `nature.gd` (fallbacks only), `house_exterior.gd`, `town.gd` (fallbacks only), `garden_bench.gd`, `chair.gd`, `console.gd`, `jerrycan.gd`, `radio.gd`, `ceiling_fan.gd`, `garage_door.gd`, `furniture.gd`.

Kenney packs are unzipped by hand into `assets_incoming/` (gitignored). Unpacked so far (Furniture Kit 2.0 zip checked CC0): Car Kit, City Kit Commercial / Industrial / Roads / Suburban, Furniture Kit, Mini Characters, Nature Kit, Survival Kit. Industrial and Suburban are not used yet. Kenney Furniture pieces go in `assets/models/kenney_furniture/`. Copy only the models actually used into `assets/`, keep a fallback to the procedural mesh if a model is missing, and credit each pack in `CREDITS.md`.

## Security and licensing rules

- Never commit, export or write down a real API key, token or password — not in code, docs, tests, notes or this file.
- Synvy (https://synvy.vercel.app/): store only the session token in `user://synvy_session.cfg`, never the password.
- CC0 assets only, each credited in `CREDITS.md`. No assets, names or logos from other games. Check the license of any model Keval supplies. No re-uploaded "All-in-1" Kenney bundles from third-party sites.
- Treat downloaded archives as untrusted: unzip each into its own empty folder.

## Open items

- House furniture: game room leftovers next (lamps, desk, keyboard/mouse, rug, pillows), then ceiling fan, radio and the exterior bench and bin.
- Collectibles and wildlife are still procedural — no Kenney kit covers them yet.
- Keval to test on his laptop: Synvy sign-in, task assign, tray notifications.
- v1.0.0 tag — only on explicit approval.
