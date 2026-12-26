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
- `smoke_test.gd` loads every scene and script. `powers_test.gd` uses every power and fights each monster.
- Tests never call the real SteamGridDB or Synvy servers.

## Workflow

1. Make the change, run the tests above. Add the update to `CHANGELOG.md` and the README's "What's new", with any screenshots shown to Keval saved as JPEG in `docs/changelog/` (it has a `.gdignore`, so Godot doesn't import them).
2. Grep for secrets before every commit and export (see Security):
   `git grep -nIE 'ghp_[A-Za-z0-9]{36}|github_pat_|sk-[A-Za-z0-9_-]{32,}|AKIA[0-9A-Z]{16}|xox[abp]-|PRIVATE KEY-----'`
3. Commit to `main`, push, check GitHub Actions is green.
4. Windows export: `godot --headless --path . --export-release "Windows Desktop" build/GameRoomLauncher.exe` (`/build/` is gitignored). Grep the build for secrets too.
   GitHub Actions (`.github/workflows/build.yml`) does this on every push to `main`: tests, Windows export, a credential scan of the `.exe` (tokens/API keys, plus a private key only when a base64 body follows its header — the bare `BEGIN ... PRIVATE KEY` headers are in every Godot executable and are not a leak; the scan never prints what it matched), and uploads it as the `GameRoomLauncher-windows` artifact (also runnable by hand: Actions → Test and build → Run workflow). A `v*` tag also attaches it to a release — only on Keval's say-so.

Do not create release tags (e.g. v1.0.0) unless Keval explicitly asks.

## Models

Swapping procedural / Poly Haven models for Kenney kits (CC0). Status, what's done and what's next: `docs/kenney-progress.md`. How to do a swap (tools, fallback, render check): the `kenney-swap` skill in `.claude/skills/`. Tools: `tests/tools/model_size.gd` (model boxes), `tests/tools/render_room.gd` (room screenshots under Xvfb), `tests/tools/render_town.gd` (town views, `VIEWS=park,harbour`, `NIGHT=1`), `tests/tools/overlap_audit.gd` (colliding hitboxes and models; must report 0 problems).
The drawn look: `Drawn` (`scripts/drawn.gd`: flattens every material as it enters the tree; `Drawn.model_path()` picks `assets/models/drawn/<kit>/<name>.glb` over the Kenney one), `InkPass` (ink lines), `tools/paint/paint.py` (ground, walls, clouds), `tools/town/buildings.py`, `props.py`, `works.py` (industrial, harbour, fuel), `boats.py`, `wild.py` (trees, rocks) and `vehicles.py` (models in code, on `kit.py`; fantasy style), `tools/hero/people.py` + `PersonLook` (townspeople; `CAST`). Pictures: `tests/tools/render_drawn.gd` (`VIEWS=main,park`), `render_people.gd`, `render_cars.gd`. Shaders must work in Forward+ (the game) and Compatibility (renders here).
Town layout: `scripts/world/town_plan.gd` (data) and `scripts/world/town_districts.gd` (build). Add buildings as lots there; `TownPlan.lot_problem` and the smoke test reject lots on streets, the shore or each other.
Town life: `Residents` (people, jobs, schedules), `TownPeople` (routines, level of detail, freeze while a game runs), `TownRoutes` (street graph), `TownPlaces` (doors, areas), `StaffServices`, `HouseLights`; traffic: `TrafficLanes` (lanes, crossings, parking spots), `TownTraffic` (AI cars, traffic lights, borrowing, routing to goals), `ParkedCar`, `ServiceFleet` (bus, police, ambulance, fire, bins, deliveries), `TownBus`, `TownBoats` (ferry, fishing boats, sailboat); `Interiors` (walk-in rooms, see-through shop glass via `shaders/shop_glass.gdshader`), `Curtains` (game room windows), `AmbientEvents` (busker, breakdown, dropped shopping, picnic), `TownSounds`, `PhoneUI` (K: map, transit, events, people); settings in the pause menu's World tab (`LauncherSettings.world`).
Planets (`scripts/planets/`): `Planets` (which one you're on, `go()`, `bring_home()`, `placed()` / `dropped()` / `of(node)`), `Moon` (extends `World`), `HomeDoor`; no gates: `PowerForms.cross_over()` (Teleport's Worlds form, or the `world_jump` key). Each world is in the other's sky (`DayNight.PLANET_WAY`, `moon_way()`). The game starts on the moon; the island and everything in it (`main.world.town`, `main.town_people`, `main.traffic`...) only exists while you're there, so null-check it. In tests: `await main.planets.go(Planets.ISLAND)` first. Test: `tests/planets_test.gd`; pictures: `tests/tools/render_planets.gd`. `PLANET=moon` for `overlap_audit.gd`.
Powers (O, `scripts/powers/`): `PowerBook` (data: every power and form), `PowerShapes` (rocks, spears, missiles, made in code), `Powers` (what the first forms do, moves; `player.gd` asks it first), `PowerForms` (the other forms, and what lasts: shields, time, gates, shadows), `BigMoves` (T: one per power; data in `PowerBook.BIG`; `BigThing`, `PowerDragon`, `StoneGiant`), `ShadowAlly`, `PowerFx`, `PowerBolt`, `PowerField`, `PowerBlock`, `Vitals` (health), `Familiar`, `TrainingDummy`; `Monsters` (the rift, waves, night spawns, safe areas) and `Monster`; `PowerUI` (O and held R: the buttons, sticks and card), `PowerDial` (draws it, says what's where), `PowerIcons`, `PowerHud`. Tests: `tests/powers_test.gd`, `tests/forms_test.gd` (every form, the waves), `tests/big_moves_test.gd` (`PART=1..4`), `tests/dial_test.gd`, `tests/effects_test.gd` (looks, nothing left behind); screenshots: `tests/tools/render_powers.gd` (`PART=first|forms|shapes|builds|body|big1|big2|big3|waves`). Guide and sources: `docs/powers.md`. Phases and what's next: `docs/kenney-progress.md`.
Keys: `KeyBinds` (`scripts/key_binds.gd`: every keyboard/mouse control, defaults, what's shared, names) and `KeysTab` (Settings, Keys); controller buttons are in `main.gd`. Never check a raw `KEY_` or write a key's name in text: use an action, and `{action}` in the text (`Glyphs.translate` fills in the user's key or the controller's button; `KeyBinds.label` for a fixed label). A new control goes in `KeyBinds.GROUPS` on a free key. Test: `tests/keys_test.gd`.
The Guild and the Crystal Mine (`scripts/dungeon/`): `Mine` (extends `World`; `Planets.MINE`, built on the way down, freed on leaving), `MineGround` (rooms and tunnels as data; floor, roof and how deep in rock a spot is), `MineMonsters` (extends `Monsters`; use `main.foes`, not `main.monsters`, for whoever's near you), `MineLift`, `OreVein`, `TreasureChest`, `Loot`, `Swordplay`, `Quests` (chain, bounties, buying; saved), `GuildUI`, `GuildStaff` (Maeve, Bram), `MineKit` (models from `tools/town/mine.py`), `QuestHud`; items in `ItemDB` (`SWORDS`, `DRINKS`). Mine monsters are in `Monster.KINDS` with `like` (whose moves): compare `monster.moves`, not `kind`. Test: `tests/dungeon_test.gd`; pictures: `tests/tools/render_mine.gd`; `PLANET=mine` for `overlap_audit.gd`.
Your body: `HeroLook` (`assets/models/hero/hero.glb`, built by `tools/hero/`; an AnimationTree made in code; `CharacterLook.build` is the fallback). Casting moves: `HeroMoves` (key poses in code), chosen per form in `PowerBook.CASTS`; `act(move, keep)` / `let_go()`. Test: `tests/moves_test.gd`; pictures: `tests/tools/render_moves.gd`. Screenshots: `tests/tools/render_hero.gd` (`OLD=1` for the box body). Looks: `Outfit` (you, Synvy, hero costumes; made by `tools/hero/outfits.py`, put on the hero skeleton by `HeroLook.wear`), `shaders/toon*.gdshader`; `HeroForms` (Light Ring, Sorcerer). Screenshots: `tests/tools/render_outfits.gd`.
Pets (`,`, `scripts/pets/`): `Pets` (data, which is out), `Pet` (follow, fight, rest), `PetLook` (moves, in code), `PetUI`, `PetDial`; models `tools/pets/pets.py`. Test: `tests/pets_test.gd`; pictures: `tests/tools/render_pets.gd`.
Riding: `player.riding`, `get_on` / `get_off`, `_ride` (you're the body that collides), `Pet.carry` / `seat` / `attack`, `ride_size` and `saddle` in `Pets.LIST`. Synvy (`scripts/synvy/`): `SynvyHelper.mode` (`WITH`, `BACK`, `BENCH`; saved) and `doing`, `SynvyMenu` (the . key); `HeroLook.resting` is the move a body falls back to, `on_back()` where someone on it is. Test: `tests/company_test.gd`; pictures: `tests/tools/render_company.gd`.
Quaternius: only the CC0 copies on OpenGameArt, not newer downloads from his site (their licence bans redistribution).
Rules: copy only used models into `assets/`, keep the old build as the fallback, credit each kit in `CREDITS.md`.

## Security and licensing rules

- Never commit, export or write down a real API key, token or password — not in code, docs, tests, notes or this file.
- Synvy (https://synvy.vercel.app/): store only the session token in `user://synvy_session.cfg`, never the password.
- CC0 assets only, each credited in `CREDITS.md`. No assets, names or logos from other games. Check the license of any model Keval supplies. No re-uploaded "All-in-1" Kenney bundles from third-party sites.
- Treat downloaded archives as untrusted: unzip each into its own empty folder.

## Open items

- Kenney swaps: next items in `docs/kenney-progress.md`.
- Keval to test on his laptop: Synvy sign-in, task assign, tray notifications.
- v1.0.0 tag — only on explicit approval.
