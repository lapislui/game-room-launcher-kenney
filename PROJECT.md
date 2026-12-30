# Game Room Launcher (Kenney edition): project overview

Owner: Keval ([lapislui](https://github.com/lapislui)) · Engine: Godot 4.8 (GDScript, Forward+) · Platform: Windows desktop · Status as of December 2026

This file is the one-page picture of the whole project: what it is, how it's built, where things stand and what's next. The player-facing guide is [README.md](README.md), every update with screenshots is in [CHANGELOG.md](CHANGELOG.md), working rules for Claude sessions are in [CLAUDE.md](CLAUDE.md), and asset sources are in [CREDITS.md](CREDITS.md).

---

## 1. What it is

A game launcher you walk around in. Your installed PC games become real-size game cases in a 3D gamer's room. Recently played ones stand face-out on ledges by the TV, and the rest are spine-out in bookcases. Pick a case up, carry it to the console, drop it in, and the game starts. The launcher knows when a game is running, however it was started, and can close it the normal way so the game saves.

Around that core is a small life sim. Step out of the front door and the house sits on an island with a yard, garage, sports car, road, town, woods, hills, sea, weather and a day/night cycle. There's an inventory, gardening, solar power, building, fishing, townspeople, a real-clock planner with reminders, and a link to Keval's Synvy task app.

- Active repo: https://github.com/lapislui/game-room-launcher-kenney (all new work)
- Old repo: https://github.com/lapislui/game-room-launcher (frozen, history carried over)
- What sets this edition apart: Kenney's CC0 kits are replacing the models that were built in code or came from Poly Haven.

## 2. Current status

| Area | State |
| --- | --- |
| Core launcher (library, scan, cover art, launch, running-game detection, close) | Done, covered by tests |
| Rooms (game room, bedroom) and island (house, town, nature, sea, day/night) | Done |
| Two planets: the moon (your house, small) and the island (built when you go, freed when you leave) | Done |
| Car, inventory, garden, solar power, build mode, fishing, collectibles, post, weather, wildlife | Done |
| Town life: 40 residents, staff, traffic, bus, service vehicles, boats, events, town sounds, phone | Done (4 phases, PRs #5 and #6) |
| Game room windows and curtains, see-through shop glass | Done (PR #7) |
| Planner, alarms, tray icon, Windows notifications | Done. Tray and notifications still need testing on Keval's laptop |
| Synvy integration | Done. Sign-in and task assign still need testing on Keval's laptop |
| Kenney model migration | Mostly done (see section 7) |
| CI (strict tests, Windows export, credential scan, artifact) | Green on `main` (run 50586483569, Dec 2026) |
| Release `v1.0.0` | Not tagged. Only on Keval's explicit approval |

Size: about 114 GDScript files, about 26,000 lines. 13 Kenney model folders and 28 Poly Haven model folders in `assets/models/`.

## 3. Tech stack

- **Engine:** Godot 4.8 stable (also tested on 4.7.1), Forward+ renderer, GDScript only.
- **Target:** Windows desktop. The export is a single `.exe` with the game embedded, not code-signed.
- **Windows glue:** PowerShell and .NET `ProcessStartInfo` to launch games, `Get-Process` to see what's running, `taskkill` (never `/F`) to close, and toast notifications and a tray icon through scripts in `scripts/desktop/`.
- **External services:** SteamGridDB for cover art (user's own API key) and Synvy (https://synvy.vercel.app/) for tasks.
- **Tests:** a headless Godot smoke test plus two HTTP tests against Python mock servers.
- **CI:** GitHub Actions (`.github/workflows/build.yml`).
- **Assets:** CC0 only, from Kenney (models), Poly Haven (textures, remaining models) and sounds synthesized in code.

## 4. Features at a glance

- **Launcher:** add one game or scan folders plus the Windows registry, with an untick-to-ignore checklist. SteamGridDB covers are cached on disk. A game launches only from the console. Running games are detected by exe name or folder (handles starter exes and skips shared folders). Closing is polite and never forced.
- **Rooms:** doors, drawers that carry their contents, light switches per room, a TV with remote, a radio, an arcade cabinet, a PC with the library UI, chairs, a bean bag, a sofa and a bed with their own seated eye heights, and things to pick up and throw.
- **Island:** terrain from one height function, sea shader, house exterior, garage with a roll-up door and ladder, a town with shops, neon and street lamps, MultiMesh woods, and sun, moon and fog through the day.
- **Car:** arcade driving, cockpit and chase cameras, lights, radio, fuel (pumps and a jerrycan), cargo on the seat and roof rack, damage and repair, self-righting.
- **Survival-lite:** inventory with hotbar and backpack, seeds, planters, watering and rain, harvests, solar panels, wind turbines, battery banks, lamps, rain barrel, storage crate and stalls.
- **Build mode (B):** place decor on a 0.25 m grid, and build floors, walls, windows, doorways, stairs and roofs from planks, stone and glass.
- **Moving about:** crouch, crawl, slide, vault, climb, ladders, lean, swim and dive, paraglider, and sleep from 22:00.
- **Town life:** 40 residents with homes, jobs and daily routines, one person per staff job with shift hours and a service, walk-in rooms with see-through windows, lit windows at night, AI traffic with traffic lights, borrowable parked cars, a bus, service vehicles, a ferry and boats, ambient events, town sounds and the phone (K). All set in the pause menu's World tab, and frozen while a game runs.
- **Windows:** three real game room windows with purple curtains (E; they shut at night and when a game is started from the room).
- **Life:** fishing (glowfin at night), 30 shells and gems with a bedroom shelf, morning post and mailbox deliveries, weather that matters, wildlife, townspeople who chat and bring reminders, a journal of goals and achievements, photo mode, and "tidy up" (H), where everything floats home.
- **Planner and desktop:** to-dos and alarms on the real clock, heads-ups 10 minutes before, a townsperson who brings the reminder, a tray menu, notifications with Snooze and Dismiss, hide-to-tray, single instance.
- **Feel and atmosphere** (`scripts/fx/effects.gd`, plus camera code in `player.gd` and `car.gd`):
  - In every mode: the field of view widens when you sprint, slide or drive fast; hard landings and crashes shake the camera; there's road rumble in the cockpit; and there's a soft vignette that deepens underwater.
  - Colour grading by time of day: warm at golden hour, cooler and deeper at night.
  - Sound: effects and ambience run through a "World" bus with room echo indoors (bigger in the garage), muffling underwater (500 Hz) and in the cockpit. Music stays on its own bus.
  - Sparkle bursts when you find a shell or gem and when a game goes into the console. The focused game case glows and breathes.
  - Balanced and High only: volumetric fog outdoors (sunbeams, dawn and dusk haze, thicker in fog), kept out of the rooms by negative fog volumes, and dust motes in both rooms.
  - Head bob off (Settings) turns all camera motion off too.
- **Comfort:** three graphics modes (Battery saver is the default and caps at 30 fps). The game stops drawing while minimised or while a game runs. Controller support with Xbox, PlayStation and generic prompts. Full save and load.

## 5. Code map

```
scenes/main.tscn            Entry scene (root node + main.gd)
scripts/main.gd             Wiring: rooms, shelves, HUD, launching and art flow (menus and dialogs: scripts/ui/pause_menu.gd, library_dialogs.gd)
scripts/rooms/              game_room.gd, bedroom.gd, furniture.gd (shared furniture builders)
scripts/world/              island, world (terrain/sea), day_night, house_exterior, town, nature,
                            weather, wildlife, collectibles, townspeople, post/mailbox, garage door;
                            town life: town_plan/town_districts (layout), residents, town_people,
                            town_routes, town_places, staff_services, house_lights, interiors,
                            traffic_lanes, town_traffic, service_fleet, town_boats,
                            ambient_events, town_sounds
scripts/vehicles/           car.gd, fuel_pump.gd, jerrycan.gd, parked_car.gd, town_bus.gd
scripts/items/              item_db.gd (every item + its small model), inventory, placeable.gd,
                            placeables/ (panel, battery, turbine, lamps, planter, barrel, crate, decor),
                            item_systems, fishing, stalls, pickups, watering can, garden tap
scripts/build/              build_mode.gd, structure.gd
scripts/props/              pickable, shelf, door, drawer, switches, curtains, tv, remote, radio, chair,
                            console, led_strip, pc_monitor, arcade, ceiling_fan, ladder
scripts/ui/                 inventory, map/compass, phone (K), glyphs, menus, journal, planner, build bar, Synvy
scripts/synvy/              Synvy client and planner link
scripts/desktop/            tray, notifier, desktop links, single-instance
scripts/materials.gd        CC0 surfaces, model loading, Kenney swap/fit/recolour helpers
scripts/build.gd            Geometry helpers (stays procedural)
scripts/player.gd           First-person controller and everything the player does
scripts/character_body_look.gd, mini_character_look.gd   Bodies: yours (built) and townspeople (Kenney)
scripts/game_*.gd, cover_art.gd, launcher_settings.gd    Library, launcher, monitor, scanner, covers, settings
scripts/save_game.gd, planner.gd, goals.gd, dream_tidy.gd, photo_mode.gd, sfx.gd, audio/
scripts/fx/effects.gd       World audio bus (reverb/muffle), vignette, grading, fog, dust, sparkles
shaders/                    terrain, sea, dream haze
tests/                      smoke_*_test.gd, cover_art_test.gd, synvy_test.gd, mock_sgdb.py, mock_synvy.py,
                            run_tests.sh, strict_warnings.cfg
tests/tools/                render_room.gd (screenshots), model_size.gd (model boxes)
.claude/skills/kenney-swap/ The Kenney swap recipe for Claude sessions
docs/                       Screenshots for the README, kenney-progress.md
assets/textures/, assets/models/   CC0 assets (Kenney kits in kenney_* folders)
```

Patterns worth knowing:
- **Built in code, with models layered on.** Every model swap keeps the old build as its fallback, so a missing file never breaks the game.
- **`Materials` is the model gateway.**
  - `Materials.model(name)` loads a Poly Haven model, or its Kenney stand-in from `KENNEY_SWAPS`, stretched to the Poly Haven model's box.
  - `Materials.kenney_furniture(piece, box, yaw, keep_proportions)` and `Materials.kenney_model(path, ...)` fit any Kenney model into a box, returning null if the file is missing.
  - `Materials.kenney_colours(node, {material: colour}, glowing, glow_energy)` recolours by material name.
- **Render layers:** the bedroom draws on layer 2, so game room wall-wash lights don't bleed through, and the outdoors has its own layer.
- **User data** lives in Godot's user folder (`%APPDATA%\Godot\app_userdata\Game Room Launcher\`): `games.json`, `settings.json` (scan folders, ignored games, SteamGridDB key, options), `covers/`, the save file, the planner file and `synvy_session.cfg` (session token only).

## 6. Getting it running

**Play it:** download `GameRoomLauncher-windows` from the latest green run on the [Actions tab](https://github.com/lapislui/game-room-launcher-kenney/actions). It's one `.exe`. SmartScreen warns the first time (More info, then Run anyway).

**From source (Windows):** install Godot 4.8, open `project.godot`, and press F5. Use Git Bash for the shell scripts. For covers, paste a SteamGridDB key into the library screen on the PC, or set `SGDB_API_KEY`.

**Cloud (Claude Code sessions):** the `game-room-launcher-kenney` environment's setup script installs Godot 4.8 to `/opt/godot/godot` and links it to `/usr/local/bin/godot`. Its network allows `kenney.nl` for official kit downloads.

## 7. Assets, licensing and the Kenney migration

Rules: CC0 only, every asset credited in `CREDITS.md`, no assets, names or logos from other games, no third-party "All-in-1" Kenney bundles, and the license of any model Keval supplies gets checked first. Downloaded archives are untrusted, so each is unzipped into its own empty folder. Only the models actually used get copied into `assets/`.

Kits on hand (all checked CC0): Car, City Commercial, City Industrial, City Roads, City Suburban, Furniture 2.0, Mini Characters, Nature, Survival, Food, Retro Urban, Toy Car, Train, Blocky Characters.

| Area | Now Kenney | Still built / Poly Haven, and why |
| --- | --- | --- |
| Car | Car Kit `sedan-sports` | |
| Nature | Nature Kit trees, rocks, bushes and ferns (recoloured, made matte) | |
| Town | City Commercial buildings (with night windows), Roads street lamps and dumpster, Furniture benches and bins, Survival barrels | Road ribbon, fuel station canopy, pumps and kiosk (no fitting kit) |
| Townspeople | Mini Characters | Your own body stays built (needs swim, climb, glide and crawl) |
| Fish | Survival `fish`, `fish-large`, coloured per kind | |
| Game room | Sofa, coffee table, plants, cardboard box, PC desk, keyboard, mouse, floor lamp, rug; toy car on the TV stand (Toy Car Kit) | Pendant (Kenney's stretched into a block), dartboard, wall clock, desk lamp, rubber duck, gaming chair, bean bag, arcade, console |
| Bedroom | Bed, nightstand and dresser shells (working drawers in front), table lamp, rug, ceiling fan, radio, mug (Food Kit) | Alarm clock, picture frame, wicker basket, wall clock |
| Yard | Garden benches, bin | Crate, tyre, fire pit, jerrycan, garage door |
| Items | Tomato and lettuce (Food Kit), planks and stone (Retro Urban) | Glass panes and the other tools (no kit match) |
| Placeables | Bench, table, potted plant, rug | Wall lamp (on/off glow tied to its bulb), rain barrel (water level), storage crate, planter, wall shelf, poster, solar and wind gear |
| Not covered | | Collectibles (shells, gems) and wildlife: no kit has them |
| Unused kits | | Train (would be a new feature), Blocky Characters (no swim/climb), City Industrial and Suburban |

Full history and next steps: [docs/kenney-progress.md](docs/kenney-progress.md). How to do a swap: the `kenney-swap` skill.

## 8. Testing

```bash
cp tests/strict_warnings.cfg override.cfg
GODOT=godot timeout 580 tests/run_tests.sh
rm override.cfg
```

- `smoke_room`, `smoke_world`, `smoke_moves`, `smoke_town` and `smoke_home` (on `smoke_base.gd`) play the whole thing headless: rooms, library, launching and closing (fake processes), the island, car, inventory, garden, power, building, moving about, sleep, controllers, map, weather, townspeople, planner, tidy-up, save and load, tray and notifications, scanner and launch scripts. Any script error fails it.
- `cover_art_test.gd` runs against `mock_sgdb.py` (port 8765), and `synvy_test.gd` runs against `mock_synvy.py` (port 8766, via `MOCK_SYNVY`).
- Tests never call the real SteamGridDB or Synvy.
- Strict warnings turn every GDScript warning into an error, as CI does.

## 9. Dev tools

- `tests/tools/render_room.gd`: screenshots under Xvfb. `ROOM=bedroom|game_room|items`, `ITEMS=` item IDs for the items line-up, `OPEN=1` opens the drawers, `OUT=` and `TAG=` name the files. Views include overview, bed, stand, dresser, ceiling, seating, PC corner and TV stand.
- `tests/tools/render_town.gd`: town views (`VIEWS=park,harbour`, `NIGHT=1`).
- `tests/tools/overlap_audit.gd`: colliding hitboxes and models across the whole world; must report 0 problems. Walk-in buildings marked `hollow` are skipped as solid boxes.
- `tests/tools/model_size.gd`: a model's imported box, each part's box and its material names (`MODELS=res://...glb,...`).
- `.claude/skills/kenney-swap/`: the step-by-step swap recipe: measure, fit, recolour, fallback, render, test, credit.

## 10. CI, builds and releases

- Every push to `main` runs, in order: strict tests, Windows export, a credential scan of the `.exe`, and upload as the `GameRoomLauncher-windows` artifact.
  - The scan looks for tokens and API keys, and flags a private key only when a key body follows its header. Bare `BEGIN ... PRIVATE KEY` headers appear in every Godot executable and aren't a leak.
  - The scan never prints what it matched.
- The workflow can also be run by hand (Actions, then Test and build, then Run workflow).
- A `v*` tag attaches the build to a GitHub release. Tags are created only on Keval's say-so.
- Local export: `godot --headless --path . --export-release "Windows Desktop" build/GameRoomLauncher.exe` (`/build/` is gitignored). Grep the build for secrets too.

## 11. Security rules

- Never commit, export or write down a real API key, token or password, anywhere.
- The SteamGridDB key lives only in `settings.json` or the `SGDB_API_KEY` environment variable.
- Synvy stores only the session token (`user://synvy_session.cfg`), never the password.
- Before every commit and export:
  `git grep -nIE 'ghp_[A-Za-z0-9]{36}|github_pat_|sk-[A-Za-z0-9_-]{32,}|AKIA[0-9A-Z]{16}|xox[abp]-|PRIVATE KEY-----'`
  Only the pattern itself (in `build.yml`, `CLAUDE.md` and this file) should match.

## 12. Workflow

1. Make the change on a branch.
2. Run the strict tests. For visual changes, render before and after with `render_room.gd`.
3. Credit any new asset and update `docs/kenney-progress.md` if models changed. Add the update, with its screenshots (JPEG in `docs/changelog/`), to `CHANGELOG.md`.
4. Run the secret grep, commit and push.
5. Merge to `main` when Keval approves, then check GitHub Actions is green and grab the artifact.

## 13. Open items and roadmap

- **Keval to test on his laptop:** Synvy sign-in and task assign, tray notifications, the latest build's new models, the curtains shutting when a game is started from the console (the tests only have fake game paths), and town-life performance on battery.
- **Kenney leftovers:** wall lamp and rain barrel (need their glow and water-level logic moved onto a model), glass item, and the pendant if a better match turns up.
- **No kit yet:** collectibles (shells, gems) and wildlife (birds, rabbits, butterflies).
- **Possible new features with kits on hand:** a railway (Train Kit), more town variety (City Industrial and Suburban), and a toy car track (Toy Car Kit).
- **`v1.0.0` release:** only on explicit approval.
