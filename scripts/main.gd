extends Node3D
## The launcher: builds the game room and the bedroom, puts a game case on a
## shelf for every game in the library, and handles launching, adding,
## removing, scanning and cover art. The rooms themselves are built by
## rooms/game_room.gd and rooms/bedroom.gd.

const PLAYER_SPAWN := GameRoom.SPAWN
const RECENT_SHELF_COUNT := 4  # face-out ledges by the TV, for recently played games

const MAIN_LIGHTS := GameRoom.LIGHTS
const BEDROOM_LIGHTS := Bedroom.LIGHTS

const PlayerScript := preload("res://scripts/player.gd")
const GameCaseScript := preload("res://scripts/game_case.gd")
const ShelfScript := preload("res://scripts/props/shelf.gd")

## Overridable before the node enters the tree (the smoke test uses its own files).
var library_path := GameLibrary.DEFAULT_PATH
var settings_path := LauncherSettings.DEFAULT_PATH
var save_path := SaveGame.DEFAULT_PATH
## Loads the last save on start (tests switch this off for the first run).
var load_save_on_start := true
var save_game: SaveGame
var pause_menu: PauseMenu
var library_dialogs: LibraryDialogs
var _autosave_timer := AUTOSAVE_SECONDS
const AUTOSAVE_SECONDS := 60.0
var scan_on_startup := true
var cover_cache_dir := CoverArt.CACHE_DIR
var cover_api_url := CoverArt.BASE_URL

var library: GameLibrary
var settings: LauncherSettings
var cover_art: CoverArt
var world: World
var day_night: DayNight
var nature: Nature
var car: Car
var placed_root: Node3D  # things put down from the inventory
var drops_root: Node3D  # goods dropped on the ground
var item_systems: ItemSystems
var inventory_ui: InventoryUI
var map_hud: MapHUD
var phone: PhoneUI
var powers: Powers
var polish: Polish  # being tried out (Settings, "Extra polish")
var monsters: Monsters
var power_hud: PowerHud
var den: MineMonsters  # who lives in the mine, while you're down there
## Whoever's about to fight where you are.
var foes: Monsters:
	get:
		return den if den else monsters
var quests: Quests
var guild_ui: GuildUI
var power_ui: PowerUI
var pets: Pets
var pet_ui: PetUI
var synvy_menu: SynvyMenu
var hud: CanvasLayer
var _fade: ColorRect  # black, for falling asleep
var _underwater: ColorRect
var sleeping := false
var dream_tidy: DreamTidy
var soundscape: Soundscape
var weather: Weather
var wildlife: Wildlife
var collectibles: Collectibles
var post: Post
var mailbox: Node
var goals: Goals
var planner: Planner
var planner_path := "user://planner.json"
## The moon you live on and the island; world is the one you're on. The town
## and what lives in it (down to events) are null while you're on the moon.
var planets: Planets
var town_people: TownPeople
var traffic: TownTraffic
var boats: TownBoats
var town_sounds: TownSounds
var events: AmbientEvents
var fishing: Fishing
var photo_mode: PhotoMode
var journal_ui: JournalUI
var planner_ui: PlannerUI
## Synvy, your task app: the client, its window, and Synvy on her bench.
var synvy: SynvyClient
var synvy_ui: SynvyUI
var synvy_helper: SynvyHelper
var synvy_session_path := "user://synvy_session.cfg"
var letter_ui: LetterUI
var moon_visitors: MoonVisitors
var _reminder_panel: PanelContainer
var _reminder_label: Label
var _alarm_item := {}  # the alarm ringing now, if any
var _alarm_ring := 0.0
var _binocular_overlay: ColorRect
var build_mode: BuildMode
var build_bar: BuildBar
var main_menu: MainMenu
## Windows side: notifications, the tray icon, one copy at a time, gameroom: links.
var notifier: Notifier
var desktop: DesktopLink
var desktop_folder := "user://"
## Notices when the game stopped badly (not while a test or tool runs it).
var watch_crashes := not OS.get_cmdline_args().has("--script")
var crash_report: CrashReport
var tray: Tray
var close_dialog: CloseDialog
## Hidden in the tray: paused, nothing drawn, reminders still running.
var in_tray := false
var _paused_before_tray := false
var _told_about_tray := false
var _handed_off := false  # another copy was already running: this one quits
var _desktop_applied := ""
var _played_from := 0.0
## Show the title screen at start (tests turn it off).
var show_main_menu := true
var _goal_poll := 0.0
var _glide_from := Vector3.ZERO
var _last_fuel := -1.0
const WAKE_HOUR := 7.0
const COME_ROUND := Vector3(HouseExterior.FRONT_DOOR_X, 0.2, HouseExterior.GAME_Z1 + 2.6)  # by the island's front door
const SLEEP_FROM := 18.0
## 0 = inside the house, 1 = outside (eased as you walk through a door).
var _outdoors := 0.0
var _indoor_ambient := 0.2
var game_monitor: GameMonitor
var player: CharacterBody3D
var game_room: GameRoom
var bedroom: Bedroom
var tv: StaticBody3D
var console: StaticBody3D

var _env: Environment
## The ink lines round everything (Settings: Ink lines).
var ink_pass: InkPass
var effects: Effects
var _lights_on := {MAIN_LIGHTS: true, BEDROOM_LIGHTS: true}

var _games_root: Node3D
var _prompt_label: Label
var _raw_prompt := ""
var _toast_label: Label
var _toast_tween: Tween
var _hint_label: Label

## A game the console just started that hasn't shown up as running yet.
var _pending_launch := ""
var _pending_deadline := 0.0
var _last_running := ""
## Power saving: the window has focus (not tabbed away into a game).
var _focused := true
var _power_timer := 0.0
## Frame cap while you're in the room, per graphics mode (0 = the monitor's refresh rate).
const MODE_FPS := {"battery": 30, "balanced": 60, "high": 0}
const BACKGROUND_FPS := 10
const WALK_HINT := "{move} move   {sprint} sprint   {interact} use / pocket   hold {interact} carry   {slots} / {hotbar_prev} {hotbar_next} select   {inventory} backpack   {throw} use / throw   {use_held+} use carried   {drop_item} drop   {pocket} pocket carried   {build_mode} build   {place} place   {rotate_item} rotate   {crouch_toggle} crouch / crawl   {lean}+{move_left}/{move_right} lean   {jump} at a ledge climb / vault   {zoom} zoom   {map} map   {phone} phone   {powers} powers   {pets} pets   {synvy} Synvy   {world_jump} other world   {view_toggle} view   {photo_mode} photo   {journal} journal   {planner} planner   {tidy_up} tidy up   {flashlight} flashlight   {sleep} sleep (bed)   Esc menu"
const DRIVE_HINT := "{move_forward} drive   {move_back} brake / reverse   {move_left} {move_right} steer   {jump} handbrake   {car_camera} camera   {car_headlights} lights   {car_radio} radio   {interact} get out   Esc menu"
const HIDDEN_FPS := 2  # minimised, or a game is running: nothing is drawn

const LAUNCH_TIMEOUT := 45.0  # seconds to wait for a started game to show up


func _ready() -> void:
	pause_menu = PauseMenu.new(self)  # first: the rooms connect to these
	library_dialogs = LibraryDialogs.new(self)
	desktop = DesktopLink.new(desktop_folder)
	if desktop.other_copy_running():
		desktop.send("gameroom:open")  # show the copy in the tray instead
		_handed_off = true
		desktop.free()
		get_tree().quit()
		return
	_setup_input_map()
	add_child(Drawn.new())
	_build_environment()
	_build_rooms()
	_spawn_player()
	_build_hud()
	add_child(library_dialogs)
	library_dialogs._build_dialogs()
	_build_life()
	effects = Effects.new(self)
	add_child(effects)
	polish = Polish.new(self)
	add_child(polish)

	library = GameLibrary.new(library_path)
	if not library.load_games():
		show_toast(library.last_error, true)
	settings = LauncherSettings.new(settings_path)
	if not settings.load_settings():
		show_toast(settings.last_error, true)
	add_child(pause_menu)
	pause_menu._build_menu()
	_apply_settings()

	cover_art = CoverArt.new()
	cover_art.name = "CoverArt"
	cover_art.cache_dir = cover_cache_dir
	cover_art.base_url = cover_api_url
	cover_art.api_key = settings.get_api_key()
	cover_art.art_ready.connect(_on_art_ready)
	cover_art.progress.connect(_on_art_progress)
	cover_art.batch_finished.connect(_on_art_finished)
	add_child(cover_art)

	game_monitor = GameMonitor.new()
	game_monitor.name = "GameMonitor"
	game_monitor.running_changed.connect(_sync_running)
	add_child(game_monitor)

	_games_root = Node3D.new()
	_games_root.name = "Games"
	add_child(_games_root)
	rebuild_games()
	collectibles.build_display()
	cover_art.fetch_missing(library.games)

	save_game = SaveGame.new(save_path)
	SaveGame.tag_objects(self)
	if load_save_on_start and save_game.load_into(self):
		show_toast("Welcome back.")
	elif not save_game.last_error.is_empty():
		show_toast(save_game.last_error, true)

	if scan_on_startup:
		library_dialogs._start_scan(false)
	_build_synvy()
	_build_desktop()
	_watch_for_crashes()
	var start_in_tray := OS.get_cmdline_user_args().has("--tray")
	if start_in_tray:
		hide_to_tray.call_deferred()
	elif show_main_menu and not MainMenu.skip_once:
		main_menu.open.call_deferred()
	MainMenu.skip_once = false


func _exit_tree() -> void:
	if _handed_off:
		return
	if crash_report and watch_crashes:
		crash_report.end()
	if get_tree():
		get_tree().paused = false  # (a reload or quit from the pause screen)
	if library_dialogs._scan_thread != null:
		library_dialogs._scan_thread.wait_to_finish()
		library_dialogs._scan_thread = null
	if soundscape:
		soundscape.stop_all()  # streams still playing at exit would leak
		soundscape.set_process(false)


# ---------------------------------------------------------------- controls

# Controls live in code (not in project.godot): the keyboard and mouse in
# KeyBinds, which you can change in Settings, the controller here.
func _setup_input_map() -> void:
	KeyBinds.apply()
	for action: String in ["look_left", "look_right", "look_up", "look_down", "car_throttle", "car_brake"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	_add_pad_bindings()


## Controller buttons, in SDL's standard layout (Xbox names; a PlayStation pad's
## Cross is A, Circle B, Square X, Triangle Y). Generic USB pads map the same.
func _add_pad_bindings() -> void:
	var buttons := {
		"jump": [JOY_BUTTON_A],
		"crouch_toggle": [JOY_BUTTON_B],
		"interact": [JOY_BUTTON_X],
		"inventory": [JOY_BUTTON_Y],
		"sleep": [JOY_BUTTON_Y],
		"car_camera": [JOY_BUTTON_Y],
		"sprint": [JOY_BUTTON_LEFT_STICK],
		"hotbar_prev": [JOY_BUTTON_LEFT_SHOULDER],
		"hotbar_next": [JOY_BUTTON_RIGHT_SHOULDER],
		"car_headlights": [JOY_BUTTON_LEFT_SHOULDER],
		"car_radio": [JOY_BUTTON_RIGHT_SHOULDER],
		"flashlight": [JOY_BUTTON_DPAD_UP],
		"drop_item": [JOY_BUTTON_DPAD_DOWN],
		"power_big": [JOY_BUTTON_DPAD_DOWN],
		"pocket": [JOY_BUTTON_DPAD_LEFT],
		"rotate_item": [JOY_BUTTON_DPAD_RIGHT],
		"menu": [JOY_BUTTON_START],
		"map": [JOY_BUTTON_BACK],
		"tidy_up": [JOY_BUTTON_RIGHT_STICK],
	}
	var axes := {
		"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
		"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0],
		"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0],
		"throw": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "use_held": [JOY_AXIS_TRIGGER_LEFT, 1.0],
		"car_throttle": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "car_brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	}
	for action: String in buttons:
		if _has_pad_event(action):
			continue
		for button: JoyButton in buttons[action]:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			event.device = -1  # any controller
			InputMap.action_add_event(action, event)
	for action: String in axes:
		if _has_pad_event(action):
			continue
		var motion := InputEventJoypadMotion.new()
		motion.axis = axes[action][0]
		motion.axis_value = axes[action][1]
		motion.device = -1
		InputMap.action_add_event(action, motion)
		InputMap.action_set_deadzone(action, 0.25 if action.begins_with("move") or action.begins_with("look") else 0.4)


func _has_pad_event(action: String) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			return true
	return false


## Whichever was used last, keyboard and mouse or a controller, sets the
## button names in prompts and the controls bar.
func _input(event: InputEvent) -> void:
	if _handed_off:
		return
	if is_alarm_ringing() and (event.is_action_pressed("interact") or event.is_action_pressed("sleep")):
		dismiss_alarm(5 if event.is_action_pressed("sleep") else 0)
		get_viewport().set_input_as_handled()
		return
	note_device(event)


func note_device(event: InputEvent) -> void:
	var wanted := Glyphs.style
	if event is InputEventJoypadButton:
		wanted = Glyphs.style_for(Input.get_joy_name(event.device))
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4:
		wanted = Glyphs.style_for(Input.get_joy_name(event.device))
	elif event is InputEventKey or event is InputEventMouseButton:
		wanted = Glyphs.KEYBOARD
	if wanted != Glyphs.style:
		set_input_style(wanted)


func set_input_style(style: String) -> void:
	Glyphs.style = style
	refresh_key_names()


## Your keys as they are now, into the game and everything on screen that names them.
func apply_keys() -> void:
	KeyBinds.apply()
	set_input_style(Glyphs.style)


func refresh_key_names() -> void:
	for node: Node in get_tree().get_nodes_in_group("key_text"):
		node.set("text", Glyphs.translate(node.get_meta("key_text")))
	_prompt_label.text = Glyphs.translate(_raw_prompt)
	_hint_label.text = Glyphs.drive_hint(DRIVE_HINT) if player.driving else Glyphs.walk_hint(WALK_HINT)
	if power_ui and power_ui.visible:
		power_ui.refresh()


# ---------------------------------------------------------------- rooms

func _build_environment() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.02, 0.02, 0.04)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.5, 0.42, 0.7)
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR  # colours come out as painted
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED  # nothing drawn shines
	_env.glow_enabled = true
	_env.glow_intensity = 1.0
	_env.glow_strength = 1.1
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.0
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for level in 7:
		_env.set_glow_level(level, level >= 2 and level <= 5)
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 0.96
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = _env
	add_child(world_env)
	ink_pass = InkPass.new()
	add_child(ink_pass)
	_apply_ambient()


func _build_rooms() -> void:
	game_room = GameRoom.new()
	game_room.build()
	add_child(game_room)
	tv = game_room.tv
	console = game_room.console
	console.game_inserted.connect(_launch_case)
	console.close_requested.connect(func(case_body: Node) -> void:
		_close_game(case_body.exe_path if case_body != null and is_instance_valid(case_body) else game_monitor.current())
	)
	tv.close_requested.connect(func() -> void: _close_game(game_monitor.current()))
	tv.launch_requested.connect(_launch_from_remote)
	game_room.pc_monitor.library_requested.connect(library_dialogs._open_scan_dialog)
	game_room.arcade.random_game_requested.connect(_launch_random_game)
	game_room.light_switch.toggled.connect(_on_switch_toggled)

	bedroom = Bedroom.new()
	var bedroom_center := Vector3(GameRoom.SIZE.x / 2.0 + GameRoom.WALL + Bedroom.SIZE.x / 2.0, 0.0, GameRoom.DOOR_Z + GameRoom.DOOR_WIDTH / 2.0)
	bedroom.build(bedroom_center, GameRoom.DOOR_Z, GameRoom.DOOR_WIDTH, GameRoom.DOOR_HEIGHT)
	add_child(bedroom)
	bedroom.light_switch.toggled.connect(_on_switch_toggled)
	_build_world()


## Outside: the sun and stars, your two planets, and the moon you start on.
## The island is built when you first go there (Planets).
func _build_world() -> void:
	# Room lights stay inside: they don't reach the outdoor layer (no
	# shadows on battery, so they'd shine straight through the walls).
	for light: Light3D in game_room.find_children("*", "Light3D", true, false) + bedroom.find_children("*", "Light3D", true, false):
		light.light_cull_mask &= ~DayNight.OUTSIDE
	day_night = DayNight.new()
	add_child(day_night)
	day_night.setup(_env)
	day_night.sun.set_meta("battery_shadow", true)  # outside needs its shadows, kept cheap on battery
	day_night.set_space(true)
	planets = Planets.new(self)
	add_child(planets)
	planets.moon = Moon.new()
	add_child(planets.moon)
	planets.moon.build(make_house())
	world = planets.moon
	car = HouseExterior.make_car()
	planets.things[Planets.ISLAND].add_child(car)
	watch_car(car)
	var can := HouseExterior.make_jerrycan()
	can.set_meta("save_id", SaveGame.JERRYCAN)
	planets.things[Planets.ISLAND].add_child(can)
	day_night.night_changed.connect(func(night: bool) -> void: world.set_night(night))
	# The game room's curtains shut at nightfall and open in the morning
	# (E on them changes that whenever you like).
	day_night.night_changed.connect(func(night: bool) -> void: game_room.set_curtains(not night))
	_build_items()


func make_house() -> HouseExterior:
	return HouseExterior.new(bedroom.center.x + Bedroom.WINDOW_LEFT, bedroom.center.x + Bedroom.WINDOW_RIGHT)


## Where placed and dropped things live, what runs them, and the starter crate
## in the garage.
func _build_items() -> void:
	placed_root = planets.placed(Planets.MOON)
	drops_root = planets.dropped(Planets.MOON)
	item_systems = ItemSystems.new()
	item_systems.name = "ItemSystems"
	item_systems.root = placed_root
	item_systems.day_night = day_night
	item_systems.is_indoors = func(node: Node3D) -> bool: return planets.of(node) == Planets.MOON and _in_rooms(node.global_position)
	item_systems.gets_rain = func(node: Node3D) -> bool: return planets.of(node) == Planets.ISLAND
	item_systems.planet_of = planets.of
	add_child(item_systems)
	var crate := Placeable.create("storage_crate")
	crate.title = "Starter crate"
	crate.contents = Inventory.new(27)  # a bigger one, so everything fits
	for item: Array in [["planter", 2], ["seeds_tomato", 6], ["seeds_lettuce", 6], ["seeds_sunflower", 4],
			["watering_can", 1, {"water": WateringCan.CAPACITY}], ["solar_panel", 2], ["battery", 1],
			["solar_lamp", 4], ["rain_barrel", 1], ["repair_kit", 2], ["lantern", 1], ["paraglider", 1], ["fishing_rod", 1], ["binoculars", 1],
			["planks", 32], ["stone", 24], ["glass", 12], ["wall_lamp", 2], ["potted_plant", 1]]:
		crate.contents.add(item[0], item[1], item[2] if item.size() > 2 else {})
	planets.placed(Planets.ISLAND).add_child(crate)
	var g := HouseExterior.GARAGE
	crate.global_position = Vector3(g.end.x - 0.6, 0.0, g.position.y + 2.4)
	crate.rotation.y = PI / 2.0
	Placeable.apply_layer(crate, DayNight.OUTSIDE)


## Render layer for a spot: game room 1, bedroom 2, outside DayNight.OUTSIDE.
func layer_for(pos: Vector3) -> int:
	return layer_on(planets.here, pos)


func layer_on(planet: String, pos: Vector3) -> int:
	if planet != Planets.MOON or not _in_rooms(pos):
		return DayNight.OUTSIDE
	var bed := bedroom.center
	if absf(pos.x - bed.x) < Bedroom.SIZE.x / 2.0 + 0.4 and absf(pos.z - bed.z) < Bedroom.SIZE.z / 2.0 + 0.1:
		return 2
	return 1


## Inside your house (either room). The island's house is shut, so never there.
func is_indoors(pos: Vector3) -> bool:
	return planets.here == Planets.MOON and _in_rooms(pos)


func _in_rooms(pos: Vector3) -> bool:
	var in_game_room := absf(pos.x) < GameRoom.SIZE.x / 2.0 + 0.1 and absf(pos.z) < GameRoom.SIZE.z / 2.0 + 0.1
	var bed := bedroom.center
	var in_bedroom := absf(pos.x - bed.x) < Bedroom.SIZE.x / 2.0 + 0.4 and absf(pos.z - bed.z) < Bedroom.SIZE.z / 2.0 + 0.1
	return (in_game_room or in_bedroom) and pos.y < GameRoom.SIZE.y


func _on_switch_toggled(group_name: String, is_on: bool) -> void:
	_lights_on[group_name] = is_on
	for light in get_tree().get_nodes_in_group(group_name):
		light.visible = is_on
	if group_name == MAIN_LIGHTS:  # the ceiling panel itself goes dark too
		game_room.main_panel_material.albedo_color = Color(0.78, 0.75, 0.7) if is_on else Color(0.08, 0.08, 0.09)
	_apply_ambient()


func _apply_ambient() -> void:
	var on_count := 0
	for group_name: String in _lights_on:
		if _lights_on[group_name]:
			on_count += 1
	# The RGB strips, TV and monitor keep glowing, so even "off" isn't pitch black.
	var fx_off := settings == null or settings.graphics == "battery"
	# Battery saver switches the wall-wash lights off: a little more ambient makes up for them.
	_indoor_ambient = 0.16 + 0.14 * on_count + (0.07 if fx_off else 0.0)
	_blend_ambient()


## Indoors: the neon room's dim purple ambient. Outdoors: the sky's light for
## the time of day. In between while walking through a door.
func _blend_ambient() -> void:
	var indoor_color := Color(0.5, 0.42, 0.7)
	if day_night == null:
		_env.ambient_light_color = indoor_color
		_env.ambient_light_energy = _indoor_ambient
		return
	var outdoor: Array = day_night.outdoor_ambient()
	_env.ambient_light_color = indoor_color.lerp(outdoor[0], _outdoors)
	_env.ambient_light_energy = lerpf(_indoor_ambient, outdoor[1], _outdoors)
	# On High the sky itself lights the island; the rooms have their own.
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if Realism.on else Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_sky_contribution = _outdoors if planets and planets.here == Planets.ISLAND else 0.0
	_env.sdfgi_energy = lerpf(1.0, 2.4, _env.ambient_light_sky_contribution)  # or the shaded side of a street is too dark


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.name = "Player"
	player.position = PLAYER_SPAWN
	add_child(player)
	player.focus_changed.connect(_on_player_focus_changed)
	player.prompt_changed.connect(func(text: String) -> void:
		_raw_prompt = text
		_prompt_label.text = Glyphs.translate(text))
	player.interacted.connect(_on_player_interacted)
	player.remove_requested.connect(library_dialogs._on_player_remove_requested)
	player.menu_requested.connect(pause_menu._open_menu)
	player.island = world.island
	player.water_level = Planets.NO_SEA
	player.placed_root = placed_root
	player.drops_root = drops_root
	player.layer_for = layer_for
	player.toast_requested.connect(show_toast)
	player.sleep_requested.connect(sleep_till_morning)
	player.map_requested.connect(toggle_map)
	player.travel_requested.connect(_on_travel_requested)
	player.tidy_requested.connect(tidy_up)


# ---------------------------------------------------------------- game shelves

## Puts every game in the room: the most recently played face-out on the
## ledges beside the TV, everything else spine-out in the bookcases.
func rebuild_games() -> void:
	if player.held and player.held.get("kind") != null:
		player.release_held()
	player.clear_focus()
	console.forget()
	for child in _games_root.get_children():
		_games_root.remove_child(child)
		child.queue_free()

	var order := library.recent_order()
	var ledge_spots := game_room.ledge_transforms().slice(0, RECENT_SHELF_COUNT)
	var shelves: Array[StaticBody3D] = []
	for i in ledge_spots.size():
		shelves.append(_make_shelf("Ledge%d" % i, ShelfScript.LEDGE, GameRoom.LEDGE_WIDTH, ledge_spots[i]))
	var face_out := 0
	for shelf in shelves:
		face_out += shelf.capacity()

	var spine_games := maxi(0, order.size() - face_out)
	if spine_games > 0:
		var probe := ShelfScript.new()  # capacity depends only on layout and width
		probe.layout = ShelfScript.BOOKCASE
		probe.width = GameRoom.BOOKCASE_WIDTH
		var per_bookcase := probe.capacity()
		probe.free()
		var bookcase_count := ceili(float(spine_games) / per_bookcase)
		var spots := game_room.bookcase_transforms(bookcase_count)
		for i in bookcase_count:
			shelves.append(_make_shelf("Bookcase%d" % i, ShelfScript.BOOKCASE, GameRoom.BOOKCASE_WIDTH, spots[i]))

	var shelf_index := 0
	var slot := 0
	for game_index in order:
		while slot >= shelves[shelf_index].capacity():
			shelf_index += 1
			slot = 0
		var shelf := shelves[shelf_index]
		var game: Dictionary = library.games[game_index]
		var case_body: Pickable = GameCaseScript.new()
		case_body.setup(game["name"], game["exe"], _color_for(game["name"]))
		case_body.name = "Case%d" % slot
		case_body.transform = shelf.slot_transform(slot)
		_apply_cached_cover(case_body)
		shelf.add_child(case_body)
		shelf.cases.append(case_body)
		slot += 1

	_refresh_tv_channels()
	_refresh_posters()
	game_room.pc_monitor.set_game_count(library.games.size())
	var exes := []
	for game in library.games:
		exes.append(game["exe"])
	game_monitor.set_games(exes)
	_sync_running()
	_apply_light_quality()  # the shelves were rebuilt with their lights
	if post:
		post.check_games(post.known_games.is_empty())


func _make_shelf(node_name: String, layout: String, width: float, xform: Transform3D) -> StaticBody3D:
	var shelf: StaticBody3D = ShelfScript.new()
	shelf.name = node_name
	shelf.setup(layout, width, GameRoom.SHELF_WOOD)
	shelf.transform = xform
	_games_root.add_child(shelf)
	return shelf


func _apply_cached_cover(case_body: Node) -> void:
	var cover := cover_art.cached_texture(case_body.exe_path)
	if cover:
		case_body.set_cover(cover)


## Every game case in the room.
func _all_cases() -> Array[Node]:
	var found: Array[Node] = []
	for case_body in get_tree().get_nodes_in_group("game_case"):
		if _games_root.is_ancestor_of(case_body):
			found.append(case_body)
	return found


func _refresh_tv_channels() -> void:
	var channels: Array[Dictionary] = []
	for case_body in _all_cases():
		channels.append({"name": case_body.game_name, "color": case_body.case_color, "cover": case_body.cover_texture, "exe": case_body.exe_path})
	tv.set_channels(channels)


## The framed posters show the covers of the three most recently played games.
func _refresh_posters() -> void:
	var order := library.recent_order()
	var shown := 0
	for game_index in order:
		if shown >= game_room.poster_materials.size():
			break
		var cover := cover_art.cached_texture(library.games[game_index]["exe"])
		if cover:
			game_room.poster_materials[shown].albedo_texture = cover
			shown += 1


func _case_for_exe(exe_path: String) -> Node:
	var key := GameLibrary.normalize_path(exe_path)
	for case_body in _all_cases():
		if GameLibrary.normalize_path(case_body.exe_path) == key:
			return case_body
	return null


func _color_for(title: String) -> Color:
	var hue := float(absi(title.hash()) % 360) / 360.0
	return Color.from_hsv(hue, 0.55, 0.7)


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "HUD"
	add_child(hud)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(center)

	var crosshair := ColorRect.new()
	crosshair.custom_minimum_size = Vector2(6, 6)
	crosshair.color = Color(1, 1, 1, 0.85)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(crosshair)

	var hint := Label.new()
	_hint_label = hint
	hint.text = Glyphs.walk_hint(WALK_HINT)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 16
	hint.offset_right = 335  # clear of the hotbar
	hint.offset_top = -190
	hint.offset_bottom = -12
	hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.modulate = Color(1, 1, 1, 0.85)
	hint.add_theme_constant_override("outline_size", 5)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hud.add_child(hint)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -130.0
	bottom.offset_bottom = -40.0
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bottom)

	_toast_label = _make_hud_label(20)
	_toast_label.modulate.a = 0.0
	bottom.add_child(_toast_label)

	_prompt_label = _make_hud_label(24)
	bottom.add_child(_prompt_label)
	bottom.offset_top = -190.0
	bottom.offset_bottom = -88.0

	_underwater = ColorRect.new()
	_underwater.name = "Underwater"
	_underwater.color = Color(0.05, 0.3, 0.45, 0.55)
	_underwater.set_anchors_preset(Control.PRESET_FULL_RECT)
	_underwater.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_underwater.visible = false
	hud.add_child(_underwater)
	hud.move_child(_underwater, 0)

	map_hud = MapHUD.new()
	map_hud.visible = false  # nothing to map up here
	hud.add_child(map_hud)
	phone = PhoneUI.new()
	hud.add_child(phone)
	phone.setup(self, null)
	phone.closed.connect(func() -> void:
		map_hud.visible = planets.here == Planets.ISLAND
		_unlock_input())
	player.phone_requested.connect(toggle_phone)

	inventory_ui = InventoryUI.new()
	hud.add_child(inventory_ui)
	inventory_ui.setup(player)
	player.inventory_requested.connect(inventory_ui.open)

	var dream_overlay := ColorRect.new()
	dream_overlay.name = "DreamHaze"
	dream_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	dream_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dream_material := ShaderMaterial.new()
	dream_material.shader = preload("res://shaders/dream.gdshader")
	dream_overlay.material = dream_material
	dream_overlay.visible = false
	hud.add_child(dream_overlay)
	dream_tidy = DreamTidy.new(self, dream_overlay)
	add_child(dream_tidy)

	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_fade)


## The island's map, drawn the first time you're there.
func set_up_map() -> void:
	if map_hud.map_texture:
		return
	var gr := GameRoom.SIZE
	var bed_c := bedroom.center
	var g := HouseExterior.GARAGE
	var structures: Array[Rect2] = [Rect2(-gr.x / 2.0, -gr.z / 2.0, gr.x, gr.z),
		Rect2(bed_c.x - Bedroom.SIZE.x / 2.0, bed_c.z - Bedroom.SIZE.z / 2.0, Bedroom.SIZE.x, Bedroom.SIZE.z), g, Town.STATION]
	for spec: Array in Town.BUILDINGS:
		var centre: Vector2 = spec[1]
		var size: Vector3 = spec[2]
		structures.append(Rect2(centre.x - size.x / 2.0, centre.y - size.z / 2.0, size.x, size.z))
	structures.append_array(TownPlan.footprints())
	map_hud.setup(player, world.island, structures, map_markers)
	phone.map_texture = map_hud.map_texture


func _make_hud_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func show_toast(text: String, is_error := false) -> void:
	if text.is_empty():
		return
	if is_error:
		push_warning(text)
	_toast_label.text = Glyphs.translate(text)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if is_error else Color.WHITE)
	_toast_label.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(3.0)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.6)


# ---------------------------------------------------------------- Esc menu

func _apply_settings() -> void:
	if KeyBinds.custom != settings.keys:
		KeyBinds.read(settings.keys)
		settings.keys = KeyBinds.custom
		apply_keys()
		pause_menu.keys_tab.refresh()
	player.sensitivity_scale = settings.mouse_sensitivity
	player.invert_y = settings.invert_y
	player.base_fov = settings.fov
	player.camera.fov = settings.fov / player.zoom
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(settings.volume, 0.0001)))
	_hint_label.visible = settings.show_hints
	player.head_bob = settings.head_bob
	player.dress(settings.glasses, settings.headphones, settings.costumes)
	if soundscape:
		soundscape.set_music_volume(settings.music_volume)
	if player.third_person != settings.third_person:
		player.set_third_person(settings.third_person)
	polish.apply(settings.polish)
	apply_graphics()
	apply_world()


## The driving / walking hints follow you in and out of a car (yours, or one
## you borrowed in town).
func watch_car(vehicle: Car) -> void:
	vehicle.entered.connect(func(_p: Node) -> void: _hint_label.text = Glyphs.drive_hint(DRIVE_HINT))
	vehicle.exited.connect(func(_p: Node) -> void: _hint_label.text = Glyphs.walk_hint(WALK_HINT))


## The World tab's settings, onto the clock and the town.
func apply_world() -> void:
	DayNight.day_minutes = float(settings.world["day_minutes"])
	if town_people:
		town_people.apply_world(settings.world)
	if traffic:
		traffic.apply_world(settings.world)
	if boats:
		boats.apply_world(settings.world)
	if town_sounds:
		town_sounds.apply_world(settings.world)
	if events:
		events.apply_world(settings.world)
	if monsters:
		monsters.apply_world(settings.world)
	if den:
		den.apply_world(settings.world)


## Battery saver turns off the screen-space effects, shadows and decorative
## lights, draws the 3D at 75% resolution (FSR upscaled) and caps at 30 fps.
## Balanced keeps lights, shadows and ambient occlusion at 60 fps. High adds
## reflections and bounce light at the monitor's refresh rate.
func apply_graphics() -> void:
	var mode := settings.graphics if settings else "battery"
	var battery := mode == "battery"
	for level in 7:  # fewer glow passes on battery
		_env.set_glow_level(level, level >= 2 and level <= (3 if battery else 5))
	var real := mode == "high"
	if real != Realism.on:
		Realism.on = real
		Drawn.redo_all()
		get_tree().call_group("two_looks", "refresh")
	Realism.light_up(_env, get_viewport(), day_night)
	ink_pass.visible = not real and (settings == null or settings.ink_lines)
	var viewport := get_viewport()
	viewport.msaa_3d = Viewport.MSAA_DISABLED if battery else Viewport.MSAA_2X
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if battery else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = 0.75 if battery else 1.0
	viewport.positional_shadow_atlas_size = 2048 if mode == "balanced" else 4096
	# The island: how far you can see, how much grows, how far the sun's shadows reach.
	var far: float = {"battery": 170.0, "balanced": 300.0, "high": 500.0}[mode]
	if player:
		player.camera.far = far
	if car:
		car.set_view_distance(far)
	_env.fog_depth_begin = far * 0.35
	_env.fog_depth_end = far * 0.95
	if day_night:
		day_night.fog_begin = far * 0.35
		day_night.fog_end = far * 0.95
	if nature:
		nature.set_quality(mode)
	if wildlife:
		wildlife.set_detail(mode)
	if day_night:
		day_night.sun.directional_shadow_max_distance = {"battery": 35.0, "balanced": 70.0, "high": 120.0}[mode]
		day_night.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if battery else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		RenderingServer.directional_shadow_atlas_set_size(1024 if battery else (2048 if mode == "balanced" else 4096), true)
	if effects:
		effects.set_quality(mode)
	_apply_light_quality()
	_update_power()


func _apply_light_quality() -> void:
	var battery := settings == null or settings.graphics == "battery"
	for light: Light3D in find_children("*", "Light3D", true, false):
		if not light.has_meta("wants_shadow"):
			light.set_meta("wants_shadow", light.shadow_enabled)
		light.shadow_enabled = bool(light.get_meta("wants_shadow")) and (not battery or light.has_meta("battery_shadow"))
	for light in get_tree().get_nodes_in_group("fx_lights"):
		light.visible = not battery
	_apply_ambient()


## Draws nothing while a game runs in front or the window is minimised, and
## slows right down when tabbed away; full speed only while you're in the room.
func _update_power() -> void:
	var minimised := DisplayServer.get_name() != "headless" \
		and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED
	var hidden := minimised or in_tray or (not _focused and game_monitor != null and not game_monitor.current().is_empty())
	RenderingServer.render_loop_enabled = not hidden
	if town_people:
		town_people.frozen = hidden  # a game's running: the town waits (and catches up after)
	if traffic:
		traffic.frozen = hidden
	if boats:
		boats.frozen = hidden
	if town_sounds:
		town_sounds.frozen = hidden
	if events:
		events.frozen = hidden
	if monsters:
		monsters.frozen = hidden
	if den:
		den.frozen = hidden
	if moon_visitors:
		moon_visitors.frozen = hidden
	if hidden:
		Engine.max_fps = HIDDEN_FPS
	elif not _focused:
		Engine.max_fps = BACKGROUND_FPS
	else:
		Engine.max_fps = MODE_FPS.get(settings.graphics if settings else "battery", 30)


func _notification(what: int) -> void:
	if _handed_off:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_close()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		_update_power()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		_update_power()


func _unhandled_input(event: InputEvent) -> void:
	if map_hud and map_hud.is_full_map_open() and (event.is_action_pressed("phone")
			or event is InputEventJoypadButton and event.is_action_pressed("inventory")):
		toggle_map()  # K (Y on a pad) on the map: the phone
		toggle_phone()
		get_viewport().set_input_as_handled()
		return
	if map_hud and map_hud.is_full_map_open() and (event.is_action_pressed("powers")
			or event is InputEventJoypadButton and event.is_action_pressed("interact")):
		toggle_map()  # O (X on a pad) on the map: your powers
		open_powers()
		get_viewport().set_input_as_handled()
		return
	if map_hud and map_hud.is_full_map_open() and (event.is_action_pressed("map") or event.is_action_pressed("menu")
			or (event.is_action_pressed("ui_cancel") and event is InputEventJoypadButton)):
		toggle_map()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- life on the island

## Weather, sound, wildlife, townspeople, shells and gems, the post, fishing,
## goals, the planner, photo mode and their windows.
func _build_life() -> void:
	soundscape = Soundscape.new(self)
	add_child(soundscape)
	weather = Weather.new()
	weather.setup(day_night)
	weather.camera_source = func() -> Camera3D: return get_viewport().get_camera_3d()
	weather.is_outdoors = func(_pos: Vector3) -> bool: return planets.here == Planets.ISLAND
	weather.changed.connect(func(kind: String) -> void:
		if not player.input_locked and planets.here == Planets.ISLAND:
			show_toast(Weather.SAY[kind]))
	add_child(weather)
	item_systems.weather = weather
	collectibles = Collectibles.new(self)
	planets.things[Planets.ISLAND].add_child(collectibles)
	mailbox = planets.moon.mailbox
	post = Post.new(self, mailbox)
	add_child(post)
	mailbox.contents.changed.connect(post.refresh_pending)
	post.delivered.connect(func(what: String) -> void:
		if what == "package" and not sleeping:
			show_toast("The post's been: there's something in the mailbox."))
	goals = Goals.new()
	add_child(goals)
	goals.completed.connect(func(_id: String, title: String) -> void:
		Sfx.play_at(player, "chime", -2.0, 1.15)
		show_toast("Achievement: %s" % title))
	player.did_something.connect(goals.note)
	collectibles.found.connect(func(_k: int, total: int) -> void: goals.set_count("collectible", total))
	planner = Planner.new()
	planner.path = planner_path
	planner.load_file()
	planner.reminder.connect(_on_reminder)
	add_child(planner)
	_build_powers()
	# Someone from town brings your reminders on the island; on the moon they
	# beam up to you (_on_reminder).
	moon_visitors = MoonVisitors.new(self)
	planets.moon.add_child(moon_visitors)
	planner.travel_seconds = func(item: Dictionary) -> float: return town_people.travel_seconds(item) if town_people else -1.0
	planner.send_messenger.connect(func(item: Dictionary) -> void:
		if town_people:
			town_people.send(item))
	planets.arrived.connect(_on_arrived)
	fishing = Fishing.new(self)
	add_child(fishing)
	player.fishing_requested.connect(fishing.use)
	photo_mode = PhotoMode.new(self)
	add_child(photo_mode)
	photo_mode.photo_taken.connect(func(_path: String) -> void: goals.note("photo"))
	player.photo_requested.connect(open_photo_mode)
	player.journal_requested.connect(open_journal)
	player.planner_requested.connect(open_planner)
	player.letter_requested.connect(func(data: Dictionary) -> void: letter_ui.show_letter(data))
	dream_tidy.finished.connect(func(count: int) -> void:
		if count > 0:
			goals.note("tidy"))
	journal_ui = JournalUI.new()
	journal_ui.setup(player, goals)
	planner_ui = PlannerUI.new()
	planner_ui.setup(player, planner)
	letter_ui = LetterUI.new()
	letter_ui.setup(player)
	_binocular_overlay = ColorRect.new()
	_binocular_overlay.name = "Binoculars"
	_binocular_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_binocular_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var binocular_mat := ShaderMaterial.new()
	binocular_mat.shader = preload("res://shaders/binoculars.gdshader")
	_binocular_overlay.material = binocular_mat
	_binocular_overlay.visible = false
	hud.add_child(_binocular_overlay)
	hud.move_child(_binocular_overlay, 1)
	_reminder_panel = PanelContainer.new()
	_reminder_panel.name = "Reminder"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.08, 0.2, 0.92)
	style.border_color = Color(1.0, 0.8, 0.35)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	_reminder_panel.add_theme_stylebox_override("panel", style)
	_reminder_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_reminder_panel.offset_left = -300
	_reminder_panel.offset_right = 300
	_reminder_panel.offset_top = 72
	_reminder_panel.grow_vertical = Control.GROW_DIRECTION_END
	_reminder_panel.visible = false
	_reminder_label = Label.new()
	_reminder_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reminder_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reminder_label.add_theme_font_size_override("font_size", 19)
	_reminder_panel.add_child(_reminder_label)
	hud.add_child(_reminder_panel)
	for window: Control in [journal_ui, planner_ui, letter_ui]:
		hud.add_child(window)
	build_mode = BuildMode.new(self)
	add_child(build_mode)
	player.builder = build_mode
	build_bar = BuildBar.new()
	hud.add_child(build_bar)
	build_bar.setup(build_mode)
	build_mode.changed.connect(func() -> void:
		inventory_ui.get_node("Hotbar").visible = not build_mode.active
		# The build bar is taller than the hotbar: lift the prompt above it.
		var prompt_box := _prompt_label.get_parent() as Control
		prompt_box.offset_top = -250.0 if build_mode.active else -190.0
		prompt_box.offset_bottom = -148.0 if build_mode.active else -88.0)
	main_menu = MainMenu.new(self)
	add_child(main_menu)


## Your powers and the monsters (who only come out on the island).
func _build_powers() -> void:
	var holder := Node3D.new()
	holder.name = "PowerEffects"
	add_child(holder)
	powers = Powers.new()
	player.add_child(powers)
	powers.setup(self, player, holder)
	player.powers = powers
	powers.changed.connect(player.update_costume)
	powers.vitals.knocked_out.connect(_on_knocked_out)
	monsters = Monsters.new()
	planets.things[Planets.ISLAND].add_child(monsters)
	monsters.build(self, powers)
	if settings:
		monsters.apply_world(settings.world)
	quests = Quests.new(self)
	add_child(quests)
	power_ui = PowerUI.new()
	power_ui.setup(player, powers)
	hud.add_child(power_ui)
	power_hud = PowerHud.new()
	hud.add_child(power_hud)
	power_hud.setup(powers, monsters)
	hud.move_child(power_hud, 1)
	var quest_hud := QuestHud.new()
	hud.add_child(quest_hud)
	quest_hud.setup(self)
	hud.move_child(quest_hud, 1)
	player.powers_requested.connect(open_powers)
	pets = Pets.new(self)
	add_child(pets)
	player.pets = pets
	pet_ui = PetUI.new()
	pet_ui.setup(player, pets)
	hud.add_child(pet_ui)


func open_powers() -> void:
	if not _any_window_open():
		power_ui.open()


## holding: its key is down, and letting go picks.
func open_pets(holding := true) -> void:
	if not _any_window_open():
		pet_ui.open(holding)


## Talking to someone at the Guild.
func open_guild(who: String) -> void:
	if _any_window_open():
		return
	if guild_ui == null:
		guild_ui = GuildUI.new()
		guild_ui.setup(player, quests)
		hud.add_child(guild_ui)
	guild_ui.open(who)


## The cage between the Guild and the mine.
func take_lift(down: bool) -> void:
	if down and not quests.joined:
		show_toast("Guild members only. Talk to Maeve at the counter first.")
		return
	_on_travel_requested(Planets.MINE if down else Planets.ISLAND, true)


## R held down with a power in hand: the dial of its forms.
func open_form_dial() -> void:
	if not _any_window_open():
		power_ui.open_forms()


## Beaten by a monster: you come round by your front door, no harm done.
func _on_knocked_out() -> void:
	powers.stop()
	player.get_off(false)
	player.set_gliding(false)
	player.velocity = Vector3.ZERO
	player.global_position = {Planets.ISLAND: COME_ROUND, Planets.MINE: Mine.arrival()}.get(planets.here, PLAYER_SPAWN)
	powers.forms.reset()
	powers.vitals.heal()
	var how_far := foes.knocked_out()
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 1.5)
	show_toast(("Knocked out! Someone carried you back to the lift." if planets.here == Planets.MINE else "Knocked out! Someone carried you to your front door.") + how_far)


func open_journal() -> void:
	if not _any_window_open():
		journal_ui.open()


func open_planner() -> void:
	if not _any_window_open():
		planner_ui.open()


func open_photo_mode() -> void:
	if not _any_window_open() and not player.driving:
		photo_mode.open()


func _any_window_open() -> bool:
	return pause_menu.is_menu_open() or planets.travelling or inventory_ui.is_open() or map_hud.is_full_map_open() or sleeping \
		or (phone != null and phone.is_open()) or journal_ui.visible or planner_ui.visible or power_ui.visible or pet_ui.visible or letter_ui.visible or (guild_ui != null and guild_ui.visible) or (synvy_ui != null and synvy_ui.visible) or (synvy_menu != null and synvy_menu.visible) or photo_mode.active


## A reminder from the planner: a banner (an alarm keeps ringing until
## dismissed). Someone from town also tells you in person: on the island they
## walk over, on the moon they beam up. Synvy calls it out if she's with you.
func _on_reminder(item: Dictionary, soon: bool) -> void:
	var text := Planner.describe(item)
	if notifier:
		if soon:
			notifier.notify("Coming up in %d minutes" % Planner.HEADS_UP, text, "plan%d" % int(item["id"]))
		elif item["alarm"]:
			notifier.alarm("Alarm", text, int(item["id"]))
		else:
			notifier.notify("It's time", text, "plan%d" % int(item["id"]))
	if planets.here == Planets.MOON:
		moon_visitors.bring(item)
	if soon:
		if town_people:
			town_people.wait_for(item)  # someone comes to wait in the garden
		_reminder_label.text = "Coming up in %d minutes: %s" % [Planner.HEADS_UP, text]
	elif item["alarm"]:
		_reminder_label.text = Glyphs.translate("ALARM: %s\n[E]  Dismiss      [Z]  Snooze 5 min" % text)
		_alarm_item = item
		_alarm_ring = 0.0
	else:
		_reminder_label.text = "Now: %s" % text
	if synvy_helper.is_here():
		synvy_helper.announce(("In %d minutes: %s" % [Planner.HEADS_UP, text]) if soon else "It's time: %s" % text)
	_reminder_panel.visible = true
	Sfx.play_at(player, "chime", 0.0, 1.0)
	if _alarm_item.is_empty():
		var shown := _reminder_label.text
		get_tree().create_timer(10.0).timeout.connect(func() -> void:
			if _reminder_label.text == shown and _alarm_item.is_empty():
				_reminder_panel.visible = false)


func _ring_alarm(delta: float) -> void:
	if _alarm_item.is_empty():
		return
	_alarm_ring -= delta
	if _alarm_ring <= 0.0:
		_alarm_ring = 2.5
		Sfx.play_at(player, "chime", 2.0, 1.3)


func dismiss_alarm(snooze_minutes := 0) -> void:
	if _alarm_item.is_empty():
		return
	if notifier:
		notifier.withdraw("plan%d" % int(_alarm_item["id"]))
	if snooze_minutes > 0:
		planner.snooze(int(_alarm_item["id"]), snooze_minutes)
		show_toast("Snoozed for %d minutes." % snooze_minutes)
	_alarm_item = {}
	_reminder_panel.visible = false


func is_alarm_ringing() -> bool:
	return not _alarm_item.is_empty()


## Goals you get by being somewhere or doing something over time.
func _poll_goals() -> void:
	if goals == null or player == null:
		return
	var pos := player.global_position
	if player.driving and pos.x > 90.0:
		goals.note("drive_town")
	if car:
		if _last_fuel >= 0.0 and car.fuel > _last_fuel + 0.5:
			goals.note("refuel")
		_last_fuel = car.fuel
	if HouseExterior.GARAGE.has_point(Vector2(pos.x, pos.z)) and pos.y > 2.8:
		goals.note("on_garage_roof")
	var hollow: Node3D = world.find_child("HollowLog", true, false)
	if player.crawling and hollow and pos.distance_to(hollow.global_position) < 0.8:
		goals.note("crawled_log")
	if player.swimming:
		goals.note("swim")
	if player.gliding:
		if _glide_from == Vector3.ZERO:
			_glide_from = pos
		elif Vector2(pos.x - _glide_from.x, pos.z - _glide_from.z).length() >= 100.0:
			goals.note("glide_100")
	else:
		_glide_from = Vector3.ZERO
	if weather.rain > 0.5 and not is_indoors(pos) and not player.driving:
		goals.note("in_rain")
	for node in placed_root.get_children():
		if node.get("item_id") == "solar_lamp" and node.lit:
			goals.note("lamp_lit")
		elif node.get("item_id") == "battery" and node.charge >= node.CAPACITY - 0.5:
			goals.note("battery_full")


# ---------------------------------------------------------------- planets

func _on_travel_requested(planet: String, indoors: bool) -> void:
	if not game_monitor.current().is_empty() and planet != Planets.MOON:
		show_toast("A game's running: you're staying home till it's closed.")
	elif not _any_window_open() and not sleeping:
		planets.go(planet, indoors)


func _on_arrived(planet: String) -> void:
	goals.note("travel")
	match planet:
		Planets.MINE:
			show_toast("The Crystal Mine." if foes.enabled else "The Crystal Mine. Monsters are off, so it's empty. Turn them on in Settings, Monsters.")
		Planets.ISLAND:
			show_toast(Glyphs.translate("The island. {world_jump} takes you home again."))
		_:
			show_toast("Home.")
	_sync_running()


# ---------------------------------------------------------------- map

## The places on the compass, minimap and full map.
func map_markers() -> Array:
	var markers := [
		["Home", Vector3(HouseExterior.FRONT_DOOR_X, 0.0, GameRoom.SIZE.z / 2.0 + 1.0), Color(0.55, 0.85, 1.0)],
		["Town", Vector3(120.0, 0.0, Town.ROAD_Z), Color(1.0, 0.6, 0.85)],
		["Fuel", Vector3(Town.STATION.get_center().x, 0.0, Town.STATION.get_center().y), Color(1.0, 0.4, 0.35)],
		["Market", Vector3(SupplyStall.STALLS[1][1], 0.0, Town.ROAD_Z - 5.0), Color(0.55, 1.0, 0.5)],
		["Park", Vector3(TownPlan.PARK.get_center().x, 0.0, TownPlan.PARK.get_center().y), Color(0.5, 0.95, 0.5)],
		["Harbour", Vector3(TownPlan.QUAY.end.x, 0.0, TownPlan.PIERS[1]), Color(0.45, 0.8, 1.0)],
		["Suburbs", Vector3(50.0, 0.0, 73.0), Color(1.0, 0.85, 0.6)],
		["Factory", Vector3(80.0, 0.0, -70.0), Color(1.0, 0.7, 0.3)],
	]
	var guild := TownPlaces.door("lot:Guild")
	markers.append(["Guild", Vector3(guild.x, 0.0, guild.y), Color(1.0, 0.8, 0.4)])
	if monsters and monsters.enabled:
		markers.append(["Rift", monsters.rift.global_position, Color(0.7, 0.4, 1.0)])
	if car and player.driving != car:
		markers.append(["Car", car.global_position, Color(0.75, 0.45, 1.0)])
	return markers


## K: your phone (map, bus and ferry times, events, where everyone is).
func toggle_phone() -> void:
	if phone == null:
		return
	if phone.is_open():
		phone.set_open(false)
		return
	if planets.here == Planets.MOON:
		show_toast("No signal up here. Your phone works on the island.")
		return
	if planets.here == Planets.MINE:
		show_toast("No signal down here. Your phone works on the island.")
		return
	if _any_window_open():
		return
	phone.set_open(true)
	map_hud.visible = false  # the phone has the map: no minimap underneath
	_lock_input()


func toggle_map() -> void:
	if map_hud == null or pause_menu.is_menu_open() or inventory_ui.is_open() or sleeping or planets.travelling:
		return
	if planets.here == Planets.MOON:
		show_toast("There's only the one house up here. The map's for the island.")
		return
	if planets.here == Planets.MINE:
		show_toast("Nobody's drawn a map of the mine. Follow the lanterns.")
		return
	var open := not map_hud.is_full_map_open()
	map_hud.set_full_map(open)
	player.input_locked = open


## H: every loose thing floats back to where it started, like a dream.
func tidy_up() -> void:
	if dream_tidy and not sleeping and not pause_menu.is_menu_open():
		await dream_tidy.run()


# ---------------------------------------------------------------- sleeping

## On the bed from 6 pm: fade out, let the night pass (crops grow, panels and
## barrels do their thing), save, and wake at 7:00.
func sleep_till_morning() -> void:
	if sleeping or day_night == null:
		return
	var hour := day_night.hour
	if hour >= WAKE_HOUR and hour < SLEEP_FROM:
		show_toast("You're not tired yet. The bed's for after 6 pm.")
		return
	sleeping = true
	player.input_locked = true
	var fade_out := create_tween()
	fade_out.tween_property(_fade, "color:a", 1.0, 1.0)
	await fade_out.finished
	var hours := pass_time(fposmod(WAKE_HOUR - hour, 24.0))
	goals.note("sleep")
	save_now()
	await get_tree().create_timer(0.6).timeout
	var fade_in := create_tween()
	fade_in.tween_property(_fade, "color:a", 0.0, 1.2)
	await fade_in.finished
	player.input_locked = false
	sleeping = false
	show_toast("Good morning. You slept %d hours." % roundi(hours))


## Moves the clock on, running everything placed outside for those hours.
func pass_time(hours: float) -> float:
	var start := day_night.hour
	var step := 0.25
	var done := 0.0
	while done < hours - 0.0001:
		var chunk := minf(step, hours - done)
		done += chunk
		day_night.set_hour(start + done)
		var real_seconds := chunk * DayNight.day_minutes * 60.0 / 24.0
		item_systems.tick(real_seconds, chunk)
		weather.advance(chunk)
		if Post._crossed(start + done - chunk, start + done, Post.DELIVERY_HOUR):
			post.morning()
	world.set_night(day_night.is_night)
	if town_people:
		town_people.snap_all(true)  # the town lived its night while you slept
	return hours


# ---------------------------------------------------------------- dialogs

func _lock_input() -> void:
	player.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unlock_input() -> void:
	player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- player events

func _on_player_focus_changed(target: Node) -> void:
	if target and target.get("kind") == GameCaseScript.KIND_GAME:
		tv.preview(target.game_name, target.case_color, target.cover_texture)


func _on_player_interacted(_target: Node) -> void:
	pass  # game cases no longer launch on a tap: they go in the console


## A case that landed in the console (dropped in, thrown in, or the arcade's pick).
func _launch_case(case_body: Node) -> void:
	if game_monitor.is_running(case_body.exe_path):
		_sync_running()  # already running: just show it
		return
	var error := GameLauncher.launch(case_body.exe_path)
	if error.is_empty():
		library.mark_played(case_body.exe_path)
		show_toast("Starting %s..." % case_body.game_name)
		if effects:
			effects.burst(console.global_position + Vector3(0, 0.15, 0), case_body.case_color, 40)
		goals.note("launch")
		tv.now_playing(case_body.game_name, case_body.case_color, case_body.cover_texture)
		game_room.set_curtains(false)  # no glare on the screen
		_pending_launch = case_body.exe_path
		_pending_deadline = Time.get_ticks_msec() / 1000.0 + LAUNCH_TIMEOUT
		save_now()  # you're off to play: keep the house as you left it
		game_monitor.poll_soon()
	else:
		show_toast(error, true)
		console.eject()


func _launch_random_game() -> void:
	if console.is_busy():
		show_toast("%s is in the console. Close it first ({interact} on the console)." % console.loaded_case.display_name, true)
		return
	var cases := _all_cases().filter(func(c: Node) -> bool: return not c.held)
	if cases.is_empty():
		show_toast("No games in the room yet. Use the PC to add some.", true)
		return
	console.insert(cases.pick_random())


## The remote's PLAY: the game on the TV goes in the console and starts.
func _launch_from_remote(exe: String) -> void:
	var case_body := _case_for_exe(exe)
	if case_body == null:
		show_toast("That game isn't in the room any more.", true)
		return
	if console.is_busy():
		if console.loaded_case == case_body:
			return
		show_toast("%s is in the console. Close it first (STOP on the remote)." % console.loaded_case.display_name, true)
		return
	if case_body.held:
		show_toast("Put %s down first." % case_body.display_name, true)
		return
	console.insert(case_body)


## Puts what's running into the console and on the TV, and takes it out when it stops.
func _sync_running() -> void:
	var exe := game_monitor.current()
	_update_power()
	if not exe.is_empty() and (planets.here != Planets.MOON or planets.travelling):
		planets.bring_home()  # comes back here once you're in your room
		return
	if exe.is_empty():
		tv.clear_running()
		if console.holds_running_game():
			console.eject()
		if not _last_running.is_empty():
			var gone := _case_for_exe(_last_running)
			var gone_name: String = gone.game_name if gone else _last_running.get_file().get_basename()
			show_toast("%s closed." % gone_name)
			if notifier:
				var played := Time.get_unix_time_from_system() - _played_from
				notifier.notify("%s closed" % gone_name, "You played for %s." % _duration_words(played) if _played_from > 0.0 else "", "game")
		_last_running = ""
		return
	if exe == _pending_launch:
		_pending_launch = ""
	var case_body := _case_for_exe(exe)
	if case_body == null:
		return
	if exe != _last_running and not console.is_busy() and _pending_launch.is_empty():
		library.mark_played(exe)  # started outside the launcher
	if exe != _last_running:
		_played_from = float(game_monitor.started_at.get(exe, Time.get_unix_time_from_system()))
		if notifier:
			notifier.notify("Now playing", case_body.game_name, "game")
	_last_running = exe
	if not case_body.held:
		console.show_running(case_body)
	tv.set_running(case_body.game_name, case_body.case_color, case_body.cover_texture, float(game_monitor.started_at[exe]))


func _close_game(exe: String) -> void:
	if exe.is_empty() or not game_monitor.is_running(exe):
		return
	var case_body := _case_for_exe(exe)
	var title: String = case_body.game_name if case_body else exe.get_file().get_basename()
	var error := game_monitor.close(exe)
	if not error.is_empty():
		show_toast("%s: %s" % [title, error], true)
		return
	show_toast("Asked %s to close. It can take a moment if it's saving." % title)
	console.mark_closing()
	tv.closing = true
	tv.show_running()
	game_monitor.poll_soon()


func _process(delta: float) -> void:
	if _handed_off:
		return
	if _underwater:
		_underwater.visible = not player.driving and player.is_underwater()
	if _binocular_overlay:
		_binocular_overlay.visible = player.binocular_view
	_ring_alarm(delta)
	_goal_poll -= delta
	if _goal_poll <= 0.0:
		_goal_poll = 0.5
		_poll_goals()
	_autosave_timer -= delta
	if _autosave_timer <= 0.0:
		save_now()
	if player and bedroom:
		var target := 0.0 if is_indoors(player.global_position) else 1.0
		_outdoors = move_toward(_outdoors, target, delta * 1.5)
		_blend_ambient()
	_power_timer -= delta
	if _power_timer <= 0.0:  # catches minimising, which sends no focus change on every system
		_power_timer = 1.0
		_update_power()
	# A game the console started that never showed up as running: give the case back.
	if not _pending_launch.is_empty() and Time.get_ticks_msec() / 1000.0 > _pending_deadline:
		var case_body := _case_for_exe(_pending_launch)
		if console.is_starting():
			console.eject()
		if case_body:
			show_toast("%s started, but it doesn't show up as running, so it can't be closed from here." % case_body.game_name)
		_pending_launch = ""


# ---------------------------------------------------------------- cover art
func _on_art_ready(exe_path: String, texture: Texture2D) -> void:
	var case_body := _case_for_exe(exe_path)
	if case_body == null:
		return
	case_body.set_cover(texture)
	if player.focused == case_body:
		tv.preview(case_body.game_name, case_body.case_color, texture)
	_refresh_tv_channels()


func _on_art_progress(done: int, total: int) -> void:
	if total > 1:
		show_toast("Cover art %d/%d..." % [done, total])


func _on_art_finished(found: int, missing: int, failed: int) -> void:
	if failed > 0 and not cover_art.last_error.is_empty():
		show_toast("Cover art: %s" % cover_art.last_error, true)
	elif found + missing > 0:
		var text := "Cover art: %d found" % found
		if missing > 0:
			text += ", %d not on SteamGridDB" % missing
		show_toast(text)
	if library_dialogs._scan_dialog.visible:
		library_dialogs._update_art_status()


# ---------------------------------------------------------------- scanning

## Saves the house and island now (also every minute, when a game starts,
## and on quitting).
func save_now(setting_off := false) -> bool:
	_autosave_timer = AUTOSAVE_SECONDS
	if planets.travelling and not setting_off:
		return true  # half a planet: it was saved as you set off
	if save_game == null:
		return false
	var ok := save_game.save(self)
	if not ok:
		show_toast(save_game.last_error, true)
	return ok


## Forgets the save and builds everything fresh.
func reset_world(reload := true) -> void:
	save_game.delete()
	load_save_on_start = false
	if reload:
		get_tree().reload_current_scene()


# ---------------------------------------------------------------- Windows: tray, notifications, closing

func _build_desktop() -> void:
	notifier = Notifier.new()
	add_child(desktop)
	desktop.command.connect(_on_desktop_command)
	tray = Tray.new(self)
	add_child(tray)
	close_dialog = CloseDialog.new()
	add_child(close_dialog)
	close_dialog.chosen.connect(_on_close_chosen)
	# Reminders and game detection keep running while the game waits in the tray.
	planner.process_mode = Node.PROCESS_MODE_ALWAYS
	game_monitor.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	if _windows_build():
		var icon := ProjectSettings.globalize_path(desktop_folder.path_join("tray_icon.png"))
		(load("res://assets/icons/tray.png") as Texture2D).get_image().save_png(icon)
		desktop.register(icon)
	apply_desktop_settings()


## Running as the exported .exe on Windows (not from the editor or tests).
func _windows_build() -> bool:
	return OS.get_name() == "Windows" and OS.has_feature("template")


## Notifications on or off, start with Windows or not (only touches the
## registry when that setting actually changed).
func apply_desktop_settings() -> void:
	notifier.enabled = settings.notifications
	var wanted := "autostart=%s" % settings.start_with_windows
	if _windows_build() and wanted != _desktop_applied:
		desktop.set_autostart(settings.start_with_windows, OS.get_executable_path())
	_desktop_applied = wanted
	settings.save_settings()
	if tray:
		tray.refresh()


## The window's X (or Alt+F4): ask, hide to the tray, or quit, as set.
func request_close() -> void:
	save_now()
	match settings.close_action:
		"tray":
			hide_to_tray()
		"quit":
			quit_launcher()
		_:
			if not close_dialog.visible:
				close_dialog.open()


func _on_close_chosen(choice: String, remember: bool) -> void:
	if remember:
		settings.close_action = choice
		settings.save_settings()
	match choice:
		"tray":
			hide_to_tray()
		"quit":
			quit_launcher()


func _watch_for_crashes() -> void:
	crash_report = CrashReport.new(desktop_folder)
	if not watch_crashes:
		return
	crash_report.secrets = _secrets()
	var report := crash_report.begin(_about_now())
	if not report.is_empty():
		show_toast("The game didn't close properly last time. A report was saved (Settings, Save a problem report, opens the folder).", true)


## What a problem report says about the game itself.
func _about_now() -> Dictionary:
	return {
		"Graphics setting": settings.graphics, "Extra polish": settings.polish,
		"Renderer": RenderingServer.get_current_rendering_method(), "Window": "%s" % get_window().size,
		"Planet": planets.here if planets else "", "Games": library.games.size(),
		"Started": Time.get_datetime_string_from_system(false, true),
	}


func _secrets() -> Array[String]:
	var out: Array[String] = [settings.get_api_key()]
	return out


func save_problem_report() -> void:
	crash_report.secrets = _secrets()
	var about := _about_now()
	about.erase("Started")
	about["Frames a second"] = Engine.get_frames_per_second()
	var path := crash_report.write_now(about)
	if path.is_empty():
		show_toast("Couldn't save the report.", true)
		return
	show_toast("Report saved. Nothing was sent.")
	if DisplayServer.get_name() != "headless":
		OS.shell_show_in_file_manager(ProjectSettings.globalize_path(path))


func quit_launcher() -> void:
	save_now()
	if notifier and game_monitor and not game_monitor.current().is_empty():
		var case_body := _case_for_exe(game_monitor.current())
		notifier.notify("Still running", "%s is still running." % (case_body.game_name if case_body else game_monitor.current().get_file().get_basename()), "game")
	get_tree().quit()


## Off the screen and the taskbar, into the tray: the island pauses and
## nothing is drawn, but reminders, alarms and game detection carry on.
func hide_to_tray() -> void:
	if in_tray:
		return
	in_tray = true
	_paused_before_tray = get_tree().paused
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		if tray.indicator:
			desktop.set_window_hidden(true)
	_update_power()
	if not _told_about_tray:
		_told_about_tray = true
		notifier.notify("Game Room is in the tray", "Your reminders and alarms keep coming. Click the icon to open it, or right-click it to quit.", "tray")


func show_from_tray() -> void:
	if DisplayServer.get_name() != "headless":
		if in_tray and tray.indicator:
			desktop.set_window_hidden(false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_move_to_foreground()
	if not in_tray:
		return
	in_tray = false
	get_tree().paused = _paused_before_tray
	_update_power()


## A gameroom: link from a notification (or another copy of the game).
func _on_desktop_command(text: String) -> void:
	var parsed := DesktopLink.parse(text)
	var id: int = parsed[1]
	match str(parsed[0]):
		"open":
			show_from_tray()
		"snooze", "dismiss":
			if is_alarm_ringing() and (id < 0 or int(_alarm_item["id"]) == id):
				dismiss_alarm(5 if parsed[0] == "snooze" else 0)


static func _duration_words(seconds: float) -> String:
	var minutes := floori(seconds / 60.0)
	if minutes < 1:
		return "under a minute"
	if minutes < 60:
		return "%d min" % minutes
	return "%d h %d min" % [floori(minutes / 60.0), minutes % 60]


# ---------------------------------------------------------------- Synvy (task app)

func _build_synvy() -> void:
	synvy = SynvyClient.new()
	synvy.base_url = settings.synvy_url.strip_edges().trim_suffix("/")
	synvy.session_path = synvy_session_path
	add_child(synvy)
	synvy_ui = SynvyUI.new(self, synvy)
	synvy_ui.player = player
	hud.add_child(synvy_ui)
	var bench := planets.moon.find_child("SynvyBench", true, false) as Node3D
	synvy_helper = SynvyHelper.new(self, bench)
	add_child(synvy_helper)  # not the moon's: she comes along
	synvy_menu = SynvyMenu.new()
	synvy_menu.setup(player, synvy_helper)
	hud.add_child(synvy_menu)
	# Tasks with a due time live in the planner too (so townspeople bring them).
	synvy.tasks_changed.connect(func() -> void: SynvyPlannerLink.sync(synvy, planner))
	synvy.signed_in_changed.connect(func(_on: bool) -> void: SynvyPlannerLink.sync(synvy, planner))
	planner.changed.connect(func() -> void: SynvyPlannerLink.push_done(synvy, planner))
	synvy.new_assignments.connect(_on_synvy_assignments)


func open_synvy_menu() -> void:
	if not _any_window_open():
		synvy_menu.open()


func open_synvy() -> void:
	if not _any_window_open():
		synvy_ui.open()


## Someone gave you a task in Synvy: Synvy calls it out, plus a toast and a
## Windows notification.
func _on_synvy_assignments(alerts: Array) -> void:
	for alert: Variant in alerts:
		if not alert is Dictionary:
			continue
		var body := str(alert.get("body", "You've been given a task"))
		show_toast("Synvy: " + body)
		if notifier:
			notifier.notify("New task in Synvy", body, "synvy")
		synvy_helper.announce("New task! " + body)
