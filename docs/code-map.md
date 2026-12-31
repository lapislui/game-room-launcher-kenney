# Code map

Moved out of CLAUDE.md to keep it short. Read only the section you need: `grep -n "^## " docs/code-map.md`.

## Model tools

Tools: `tests/tools/model_size.gd` (model boxes), `tests/tools/render_room.gd` (room screenshots under Xvfb), `tests/tools/render_town.gd` (town views, `VIEWS=park,harbour`, `NIGHT=1`), `tests/tools/overlap_audit.gd` (colliding hitboxes and models; must report 0 problems).

## Drawn look

The drawn look: `Drawn` (`scripts/drawn.gd`: flattens every material as it enters the tree; `Drawn.model_path()` picks `assets/models/drawn/<kit>/<name>.glb` over the Kenney one), `InkPass` (ink lines), `tools/paint/paint.py` (ground, walls, clouds), `tools/town/buildings.py`, `props.py`, `works.py` (industrial, harbour, fuel), `boats.py`, `wild.py` (trees, rocks) and `vehicles.py` (models in code, on `kit.py`; fantasy style), `tools/hero/people.py` + `PersonLook` (townspeople; `CAST`). Pictures: `tests/tools/render_drawn.gd` (`VIEWS=main,park`), `render_people.gd`, `render_cars.gd`. Shaders must work in Forward+ (the game) and Compatibility (renders here).

## The realistic look (High)

`Realism` (`scripts/fx/realism.gd`; `Realism.on`): `light_up` (environment), `dress` (a drawn material's lifelike self), `swap` (each drawn shader's `*_real` twin takes the same uniforms: change both). `Drawn` keeps every material it meets and what it came with (meta `drawn_was`), and `redo_all` switches them. A new custom shader needs a twin in `Realism.SHADERS`, or it stays drawn. The mine's rock (`cave.gdshader`) and the power effects have none yet. Test: `tests/realism_test.gd`; pictures: `tests/tools/render_real.gd` (use `MODES=high`, one at a time: it takes 6 GB without a graphics card).

Models: `TwoLooks` (`scripts/fx/two_looks.gd`, group `two_looks`) holds a drawn model and makes the lifelike one only while High is on; `TwoLooks.scanned(drawn, "poly_haven_name", turn)` fits a scanned model into its box, and `Materials.model` does it for every `KENNEY_SWAPS` entry. Trees: `tools/nature/trees.py` (meshes, leaf pictures), `Nature.mesh_for`, `shaders/leaves_real.gdshader`. After changing any tree run `tests/tools/bake_far_trees.gd` (the far flat pictures, `far_tree*.gdshader`). Quick look: `tests/tools/look_at_trees.gd`.

## Looking after you

Saves: raise `SaveGame.VERSION` and add a step to `SaveGame.STEPS` when the shape of what's saved changes. `CrashReport` (`scripts/desktop/crash_report.gd`; `main.watch_crashes`, off under `--script`): `clean` takes private things out. Aim assist: `Powers.nearly_aimed_at`, `aim(reach, true)`. Test: `tests/care_test.gd`.

## Town

Town life: `Residents` (people, jobs, schedules), `TownPeople` (routines, level of detail, freeze while a game runs), `TownRoutes` (street graph), `TownPlaces` (doors, areas), `StaffServices`, `HouseLights`; traffic: `TrafficLanes` (lanes, crossings, parking spots), `TownTraffic` (AI cars, traffic lights, borrowing, routing to goals), `ParkedCar`, `ServiceFleet` (bus, police, ambulance, fire, bins, deliveries), `TownBus`, `TownBoats` (ferry, fishing boats, sailboat); `Interiors` (walk-in rooms, see-through shop glass via `shaders/shop_glass.gdshader`), `Curtains` (game room windows), `AmbientEvents` (busker, breakdown, dropped shopping, picnic), `TownSounds`, `PhoneUI` (K: map, transit, events, people); settings in the pause menu's World tab (`LauncherSettings.world`).

## Planets

Planets (`scripts/planets/`): `Planets` (which one you're on, `go()`, `bring_home()`, `placed()` / `dropped()` / `of(node)`), `Moon` (extends `World`), `HomeDoor`; no gates: `PowerForms.cross_over()` (Teleport's Worlds form, or the `world_jump` key). Each world is in the other's sky (`DayNight.PLANET_WAY`, `moon_way()`). The game starts on the moon; the island and everything in it (`main.world.town`, `main.town_people`, `main.traffic`...) only exists while you're there, so null-check it. In tests: `await main.planets.go(Planets.ISLAND)` first. Test: `tests/planets_test.gd`; pictures: `tests/tools/render_planets.gd`. `PLANET=moon` for `overlap_audit.gd`.

Reminders on the moon: `MoonVisitors` (`main.moon_visitors`, under the moon: who comes, where they can stand, what else is on today) and `MoonFriend` (a `Townsperson` who beams in, tells you and goes). Test: `_check_reminder` in `tests/planets_test.gd`.

## Powers

Powers (O, `scripts/powers/`): `PowerBook` (data: every power and form), `PowerShapes` (rocks, spears, missiles, made in code), `Powers` (what the first forms do, moves; `player.gd` asks it first), `PowerForms` (the other forms, and what lasts: shields, time, gates, shadows), `BigMoves` (T: one per power; data in `PowerBook.BIG`; `BigThing`, `PowerDragon`, `StoneGiant`), `ShadowAlly`, `PowerFx`, `PowerBolt`, `PowerField`, `PowerBlock`, `Vitals` (health), `Familiar`, `TrainingDummy`; `Monsters` (the rift, waves, night spawns, safe areas) and `Monster`; `PowerUI` (O and held R: the buttons, sticks and card), `PowerDial` (draws it, says what's where), `PowerIcons`, `PowerHud`. Tests: `tests/powers_test.gd`, `tests/forms_test.gd` (every form, the waves), `tests/big_moves_test.gd` (`PART=1..4`), `tests/dial_test.gd`, `tests/effects_test.gd` (looks, nothing left behind); screenshots: `tests/tools/render_powers.gd` (`PART=first|forms|shapes|builds|body|big1|big2|big3|waves`). Guide and sources: `docs/powers.md`. Phases and what's next: `docs/kenney-progress.md`.

## Guild and mine

The Guild and the Crystal Mine (`scripts/dungeon/`): `Mine` (extends `World`; `Planets.MINE`, built on the way down, freed on leaving), `MineGround` (rooms and tunnels as data; floor, roof and how deep in rock a spot is), `MineMonsters` (extends `Monsters`; use `main.foes`, not `main.monsters`, for whoever's near you), `MineLift`, `OreVein`, `TreasureChest`, `Loot`, `Swordplay`, `Quests` (chain, bounties, buying; saved), `GuildUI`, `GuildStaff` (Maeve, Bram), `MineKit` (models from `tools/town/mine.py`), `QuestHud`; items in `ItemDB` (`SWORDS`, `DRINKS`). Mine monsters are in `Monster.KINDS` with `like` (whose moves): compare `monster.moves`, not `kind`. Test: `tests/dungeon_test.gd`; pictures: `tests/tools/render_mine.gd`; `PLANET=mine` for `overlap_audit.gd`.

## Your body

Your body: `HeroLook` (`assets/models/hero/hero.glb`, built by `tools/hero/`; an AnimationTree made in code; `CharacterLook.build` is the fallback). Casting moves: `HeroMoves` (key poses in code), chosen per form in `PowerBook.CASTS`; `act(move, keep)` / `let_go()`. Test: `tests/moves_test.gd`; pictures: `tests/tools/render_moves.gd`. Screenshots: `tests/tools/render_hero.gd` (`OLD=1` for the box body). Looks: `Outfit` (you, Synvy, hero costumes; made by `tools/hero/outfits.py`, put on the hero skeleton by `HeroLook.wear`), `shaders/toon*.gdshader`; `HeroForms` (Light Ring, Sorcerer). Screenshots: `tests/tools/render_outfits.gd`.

## Pets

Pets (`,`, `scripts/pets/`): `Pets` (data, which is out), `Pet` (follow, fight, rest), `PetLook` (moves, in code), `PetUI`, `PetDial`; models `tools/pets/pets.py`. Test: `tests/pets_test.gd`; pictures: `tests/tools/render_pets.gd`.

## Riding and Synvy

Riding: `player.riding`, `get_on` / `get_off`, `_ride` (you're the body that collides), `Pet.carry` / `seat` / `attack`, `ride_size` and `saddle` in `Pets.LIST`. Synvy (`scripts/synvy/`): `SynvyHelper.mode` (`WITH`, `BACK`, `BENCH`; saved) and `doing`, `SynvyMenu` (the . key); `HeroLook.resting` is the move a body falls back to, `on_back()` where someone on it is. Test: `tests/company_test.gd`; pictures: `tests/tools/render_company.gd`.

## Extra polish

Extra polish (`settings.polish`, experimental): `Polish` (`scripts/fx/polish.gd`; `Polish.on` is the switch everything checks): hit stops, `burn_away`, `mark` (decals, Forward+ only), room probes, `hide_behind` (occluders in town), puddles (group `gets_wet`), blur and colour split (`lens.gdshader`). `LimbReach`: foot and hand IK on `HeroLook`. `SunFlare`. Battle music: `Soundscape.heat`. Coyote time, early jumps and `step_towards`: `player.gd`. Test: `tests/polish_test.gd`; pictures off and on: `tests/tools/render_polish.gd`; after changing town buildings, `tests/tools/check_hiding.gd` (nothing visible may go missing).
