extends SceneTree
## Your two planets: you start on the moon with no island in memory; going
## there builds it, coming back frees it, and what's yours is still where you
## left it. Also old saves, reminders, and a PC game starting while you're out.

const SAVE := "user://test_planets_save.json"
const PLANNER := "user://test_planets_planner.json"
const LIBRARY := "user://test_planets_library.json"
const SETTINGS := "user://test_planets_settings.json"
const EXE := "C:/Games/Test One/one.exe"

var _failures: Array[String] = []
var _main: Node
var _player: CharacterBody3D
var _running: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path: String in [SAVE, PLANNER, LIBRARY, SETTINGS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var file := FileAccess.open(LIBRARY, FileAccess.WRITE)
	file.store_string(JSON.stringify([{"name": "Test One", "exe": EXE}, {"name": "Test Two", "exe": "C:/Games/Two/two.exe"}]))
	file.close()
	await _start(false)
	await _check_moon()
	await _check_trip()
	await _check_yours_stays()
	await _check_nothing_left()
	await _check_reminder()
	await _check_crossing()
	await _check_save()
	await _check_game_brings_you_home()
	await _check_old_save()
	_main.queue_free()
	await _frames(5)
	for failure in _failures:
		printerr("FAIL: ", failure)
	print("PLANETS TEST PASSED" if _failures.is_empty() else "PLANETS TEST FAILED: %d" % _failures.size())
	quit(mini(_failures.size(), 1))


func _fail(text: String) -> void:
	_failures.append(text)


func _expect(ok: bool, text: String) -> void:
	if not ok:
		_fail(text)


func _frames(count: int) -> void:
	for k in count:
		await physics_frame


func _start(load_save: bool) -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.library_path = LIBRARY
	_main.settings_path = SETTINGS
	_main.save_path = SAVE
	_main.planner_path = PLANNER
	_main.show_main_menu = false
	_main.load_save_on_start = load_save
	_main.cover_cache_dir = "user://test_planets_covers"
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never the real API from tests
	_main.synvy_session_path = "user://test_planets_session.cfg"
	_main.desktop_folder = "user://planets_desktop/"  # its own, so tests can run side by side
	root.add_child(_main)
	_main.notifier.sender = func(_script: String, _xml: String) -> void: pass
	_main.desktop.run_script = func(_script: String) -> void: pass
	_main.desktop.run_script_wait = func(_script: String) -> void: pass
	_main.synvy.base_url = "http://127.0.0.1:1"
	_main.game_monitor.auto_poll = false
	_main.game_monitor.lister = func() -> Array: return _running
	_player = _main.player
	await _frames(20)


func _go(to: String, indoors := false) -> void:
	_main.planets.go(to, indoors)
	for k in 400:
		if _main.planets.here == to and not _main.planets.travelling:
			break
		await process_frame
	await _frames(20)
	_expect(_main.planets.here == to and not _main.planets.travelling, "never got to %s" % to)


func _loose(id: String) -> Pickable:
	for item in SaveGame._loose_objects(_main):
		if item.get_meta("save_id", "") == id:
			return item
	_fail("%s is gone" % id)
	return null


func _check_moon() -> void:
	_expect(_main.planets.here == Planets.MOON and not _main.has_node("World"), "The island is there at the start")
	for part: String in ["town_people", "traffic", "boats", "town_sounds", "events", "nature", "wildlife"]:
		_expect(_main.get(part) == null, "%s is there at the start" % part)
	_expect(_player.is_on_floor(), "You don't stand on your floor")
	_expect(_main.synvy_helper.is_inside_tree() and _main.synvy_helper.is_visible_in_tree(), "Synvy isn't on the moon")
	_expect(not _main.day_night.env.fog_enabled, "There's fog on the moon")
	# Outside: ground to stand on, and the dome stops you.
	_player.global_position = Planets.ARRIVE_AT
	await _frames(20)
	_expect(_player.is_on_floor() and _player.global_position.y > -0.3, "No ground on the moon")
	_expect(not _main.is_indoors(_player.global_position), "The moon's yard counts as indoors")
	for way: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3(0.5, 0.6, 0.5).normalized()]:
		var from: Vector3 = Vector3(2.5, 4.5, 14.0)
		var query := PhysicsRayQueryParameters3D.create(from, from + way * 60.0)
		_expect(not _main.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "A way out of the dome: %s" % way)
	_main.toggle_map()
	_expect(not _main.map_hud.is_full_map_open(), "The island's map opened on the moon")
	_main.toggle_phone()
	_expect(not _main.phone.is_open(), "The phone opened on the moon")
	var targets: Dictionary = _main.soundscape.targets()
	_expect(targets.values().max() == 0.0, "You hear the island from the moon")


func _check_trip() -> void:
	await _go(Planets.ISLAND)
	_expect(_main.has_node("World/Town") and _main.town_people != null and _main.traffic != null, "The island isn't built")
	_expect(_player.is_on_floor() and not _player.input_locked, "You don't arrive on your feet")
	_expect(not _main.game_room.visible and not _main.planets.moon.visible, "The moon's still showing")
	_expect(_main.car.is_visible_in_tree() and _main.map_hud.visible and _main.map_hud.map_texture != null, "No car or map")
	_expect(_main.collectibles.spots.size() == Collectibles.TOTAL, "%d treasures" % _main.collectibles.spots.size())
	# Nobody gets into the shut house, and its door leads home.
	var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
	var into := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 1.2, 9), Vector3(0, 1.2, 0)))
	_expect(not into.is_empty() and into["position"].z > 4.0, "The island's house is open")
	var door: Node = _main.world.find_child("HomeDoor", true, false)
	_expect(door != null and door.is_in_group("interactable"), "No door home")
	door.use(_player)
	for k in 300:
		await process_frame
		if _main.planets.here == Planets.MOON and not _main.planets.travelling:
			break
	await _frames(10)
	_expect(_main.is_indoors(_player.global_position), "The front door didn't take you to your room")
	_expect(not _main.has_node("World") and _main.traffic == null, "The island's still there")


func _check_yours_stays() -> void:
	# Pocket the duck and a game, hold the mug.
	var duck := _loose("GameRoom/RubberDuck")
	var mug := _loose("Bedroom/Mug")
	var case_body: Pickable = _main._case_for_exe(EXE)
	_player.pocket(duck)
	_player.pocket(case_body)
	_player.select(5)
	_player.pick_up(mug)
	await _go(Planets.ISLAND)
	_expect(not Inventory.is_stashed(case_body) and case_body.is_home(), "The game case came along")
	_expect(_player.held == null and _main.planets.of(duck) == Planets.ISLAND and _main.planets.of(mug) == Planets.ISLAND, "The mug and the duck stayed behind")
	# Put the duck down here, move the car, open the garage, plant something.
	for i in _player.inventory.size():
		var slot: Variant = _player.inventory.get_slot(i)
		if slot != null and slot["id"] == "object" and slot["node"] == duck:
			_player.inventory.set_slot(i, null)
	Inventory.unstash(duck, Vector3(0.0, 0.3, 11.0))
	_expect(duck.is_visible_in_tree(), "The duck doesn't show on the island")
	_main.car.global_position = Vector3(15.0, 0.6, 14.0)
	_main.car.fuel = 12.5
	_main.world.find_child("GarageDoor", true, false).use(_player)
	var planter := Placeable.create("planter")
	_main.placed_root.add_child(planter)
	planter.global_position = Vector3(-8.0, 0.0, 12.0)
	await _frames(60)
	var car_at: Vector3 = _main.car.global_position
	await _go(Planets.MOON)
	_expect(not duck.is_visible_in_tree() and not planter.is_visible_in_tree(), "The island's things show on the moon")
	_expect(not _main.dream_tidy.strays().has(duck), "Tidying up reaches the other planet")
	await _go(Planets.ISLAND)
	_expect(_main.world.find_child("GarageDoor", true, false).is_open, "The garage door shut itself")
	_expect(is_instance_valid(planter) and planter.is_visible_in_tree(), "The planter's gone")
	_expect(_main.car.global_position.distance_to(car_at) < 0.3 and is_equal_approx(_main.car.fuel, 12.5), "The car moved (%s)" % _main.car.global_position)
	_expect(duck.global_position.distance_to(Vector3(0, 0.0, 11.0)) < 0.6, "The duck moved: %s" % duck.global_position)
	# Tidying sends the duck home, to the moon.
	await _main.tidy_up()
	_expect(_main.planets.of(duck) == Planets.MOON and duck.is_home(), "The duck didn't fly home")
	await _go(Planets.MOON, true)
	_expect(duck.is_visible_in_tree(), "The duck isn't in the room")


func _check_nothing_left() -> void:
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	await _go(Planets.ISLAND)
	var there := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	await _go(Planets.MOON, true)
	await _frames(30)
	print("  nodes: %d on the moon, %d on the island" % [nodes, there])
	var grew := Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - nodes
	_expect(there > nodes * 2.5, "The moon isn't much lighter than the island")
	_expect(grew < 15, "%d nodes left behind by a trip" % grew)
	_expect(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orphans < 5, "Orphans left behind")
	_expect(Performance.get_monitor(Performance.OBJECT_COUNT) - objects < 200, "%d objects left behind" % (Performance.get_monitor(Performance.OBJECT_COUNT) - objects))


func _check_reminder() -> void:
	_main._on_reminder({"id": 3, "text": "Water the plants", "time": "10:00", "alarm": false}, true)
	_expect(_main._reminder_panel.visible and _main.synvy_helper._bubble.text.contains("Water the plants"), "Synvy doesn't pass on reminders")
	_expect(_main.planner.travel_seconds.call({}) < 0.0, "Someone from town sets off for the moon")
	# A friend beams up next to you, in your room, and tells you.
	var visitors: MoonVisitors = _main.moon_visitors
	var plans: Planner = _main.planner
	var now := {"year": 2026, "month": 12, "day": 7, "weekday": 1, "hour": 14, "minute": 0, "second": 0}
	plans.clock = func() -> Dictionary: return now
	visitors.waiting.clear()
	_main.dismiss_alarm()
	_player.global_position = _main.PLAYER_SPAWN
	_player.velocity = Vector3.ZERO
	var call_mum := plans.add("Call mum", "14:10", "once", true, "Meera")
	plans.add("Gym", "18:00")
	plans.add("Buy milk")
	plans.check()
	await _frames(120)
	var friends := visitors.here()
	_expect(friends.size() == 1, "%d friends came for one reminder" % friends.size())
	if friends.is_empty():
		return
	var meera := friends[0]
	var gap := meera.global_position.distance_to(_player.global_position)
	_expect(meera.person_name == "Meera" and gap > 1.2 and gap < 4.0 and _main.is_indoors(meera.global_position), "%s came, %.1f m away" % [meera.person_name, gap])
	_expect(meera._bubble.visible and meera._bubble.text.contains("Call mum in 10 minutes"), "She says '%s'" % meera._bubble.text)
	_expect(_player.is_on_floor(), "She pushed you off the floor")
	await _frames(520)
	_expect(meera._bubble.text.contains("Gym at 18:00, Buy milk"), "Not the rest of your day: '%s'" % meera._bubble.text)
	# Go out into the yard: she's there too, not in a wall or a tree.
	_player.global_position = Planets.ARRIVE_AT
	_player.velocity = Vector3.ZERO
	await _frames(90)
	_expect(meera.global_position.distance_to(_player.global_position) < 4.0 and meera._bubble.text.begins_with("Don't forget"), "She doesn't come after you")
	_expect(absf(meera.global_position.y) < 0.3, "She stands at %.2f m" % meera.global_position.y)
	meera.use(_player)
	await _frames(200)
	_expect(visitors.here().is_empty(), "She doesn't go home")
	# Due: she's back, with someone else for the other one, until the alarm's off.
	var stretch := plans.add("Stretch", "14:15")
	now["minute"] = 10
	plans.check()
	await _frames(240)
	friends = visitors.here()
	_expect(friends.size() == 2 and friends[0].person_name == "Meera" and friends[1].job == stretch, "%d friends came for two reminders" % friends.size())
	if friends.size() == 2:
		_expect(friends[0].global_position.distance_to(friends[1].global_position) > 0.6, "They stand in each other")
	await _frames(1500)
	friends = visitors.here()
	_expect(_main.is_alarm_ringing() and friends.size() == 1 and friends[0].job == call_mum, "She doesn't stay while the alarm rings")
	_main.dismiss_alarm(5)
	await _frames(200)
	_expect(visitors.here().is_empty(), "She stays after a snooze")
	# In a window: they wait. Ticked off meanwhile: nobody comes.
	_main.open_planner()
	now["minute"] = 15
	plans.check()
	await _frames(120)
	_expect(visitors.here().is_empty() and visitors.waiting.size() == 2, "They came while a window was open (%d waiting)" % visitors.waiting.size())
	plans.set_done(int(stretch["id"]), true)
	_main.planner_ui.close()
	await _frames(240)
	friends = visitors.here()
	_expect(friends.size() == 1 and friends[0].job == call_mum, "Not just the one that's still to do")
	_main.dismiss_alarm()
	# Nobody lands in the furniture, wherever you stand.
	await _frames(200)
	var none := 0
	for x in range(-4, 5, 2):
		for z in range(-3, 4, 2):
			_player.global_position = Vector3(x, 0.05, z)
			var spot: Variant = visitors.spot_by_you()
			none += int(spot == null)
			_expect(spot == null or absf((spot as Vector3).y) < 0.25 and _main.is_indoors(spot), "A bad place to land: %s" % str(spot))
	_expect(none < 4, "No room in %d places" % none)
	# Off to the island with someone here: they don't stay behind.
	visitors.bring(plans.add("Water the plants", "14:20"))
	_player.global_position = _main.PLAYER_SPAWN
	await _frames(100)
	_expect(visitors.here().size() == 1, "Nobody came for the plants")
	plans.items.clear()
	plans.save()
	plans.clock = func() -> Dictionary: return Time.get_datetime_dict_from_system()
	await _go(Planets.ISLAND)
	_expect(visitors.here().is_empty(), "A friend is left on the moon")
	await _go(Planets.MOON, true)


## No gates: the power, or its own key, takes you straight there.
func _check_crossing() -> void:
	_expect(_main.find_children("*Gate*", "StaticBody3D", true, false).is_empty(), "There's still a gate in the yard")
	var powers: Powers = _main.powers
	powers.set_current("blink")
	var forms: Array = PowerBook.info("blink")["forms"]
	for k in forms.size():
		if forms[k]["id"] == "blink_world":
			powers.set_form(k)
	_expect(powers.form_id() == "blink_world", "No Worlds form")
	_player.global_position = Vector3(2.0, 0.05, 11.0)
	await _frames(10)
	powers.primary()
	await _wait_for(Planets.ISLAND)
	_expect(_main.planets.here == Planets.ISLAND, "LMB doesn't take you to the island")
	powers.secondary()
	await _wait_for(Planets.MOON)
	_expect(_main.planets.here == Planets.MOON and _main.is_indoors(_player.global_position), "RMB doesn't take you to your room")
	powers.set_current("")
	var press := InputEventAction.new()
	press.action = "world_jump"
	press.pressed = true
	_player.on_action(press)
	await _wait_for(Planets.ISLAND)
	_expect(_main.planets.here == Planets.ISLAND, "The key doesn't take you there")
	_player.on_action(press)
	await _wait_for(Planets.MOON)
	_expect(_main.planets.here == Planets.MOON, "The key doesn't bring you home")
	await _frames(10)


func _wait_for(planet: String) -> void:
	for k in 400:
		await process_frame
		if _main.planets.here == planet and not _main.planets.travelling:
			break
	await _frames(20)


## Saved out on the island, loaded at home.
func _check_save() -> void:
	await _go(Planets.ISLAND)
	var duck := _loose("GameRoom/RubberDuck")
	duck.reparent(_main.planets.things[Planets.ISLAND])
	duck.global_position = Vector3(1.0, 0.1, 10.0)
	await _frames(20)
	_expect(_main.save_now(), "Couldn't save on the island")
	var car_at: Vector3 = _main.car.global_position
	_main.free()
	await _frames(3)
	await _start(true)
	_expect(_main.planets.here == Planets.MOON and _main.is_indoors(_player.global_position), "You don't wake up at home")
	_expect(_main.planets.of(_loose("GameRoom/RubberDuck")) == Planets.ISLAND, "The duck came home by itself")
	_expect(_main.car.global_position.distance_to(car_at) < 0.1, "The car's place wasn't saved")
	_expect(_main.planets.placed(Planets.ISLAND).get_child_count() == 2, "%d things on the island, not 2" % _main.planets.placed(Planets.ISLAND).get_child_count())
	_expect(_main.save_now(), "Couldn't save on the moon")
	await _go(Planets.ISLAND)
	_expect(_main.world.find_child("GarageDoor", true, false).is_open, "The garage door wasn't saved")
	await _go(Planets.MOON, true)


func _check_game_brings_you_home() -> void:
	await _go(Planets.ISLAND)
	_main.car.enter(_player)
	await _frames(5)
	_running = [{"pid": 41, "path": EXE, "name": "one.exe", "started": 0.0}]
	_main.game_monitor.running = {EXE: [41]}
	_main.game_monitor.started_at[EXE] = Time.get_unix_time_from_system()
	_main._sync_running()
	for k in 400:
		await process_frame
		if _main.planets.here == Planets.MOON and not _main.planets.travelling:
			break
	await _frames(20)
	_expect(_main.planets.here == Planets.MOON and not _main.has_node("World"), "The island's still loaded while a game runs")
	_expect(_player.driving == null and _main.is_indoors(_player.global_position), "You're not in your room")
	_player.travel_requested.emit(Planets.ISLAND, false)
	await _frames(10)
	_expect(not _main.planets.travelling, "You can leave while a game runs")
	_main.game_monitor.running = {}
	_main._sync_running()


## A save from before the moon: no planets in it, and you were out driving.
func _check_old_save() -> void:
	var data: Dictionary = _main.save_game.collect(_main)
	data["player"].erase("planet")
	data["player"]["driving"] = true
	data["player"]["position"] = [90.0, 0.2, 24.0]
	for id: String in data["objects"]:
		data["objects"][id].erase("planet")
	data["objects"]["Bedroom/Mug"]["transform"] = [30.0, 0.1, 20.0, 0.0, 0.0, 0.0, 1.0]
	data["placed"] = [
		{"id": "planter", "transform": [-8.0, 0.0, 12.0, 0.0, 0.0, 0.0, 1.0], "state": {}},
		{"id": "potted_plant", "transform": [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0], "state": {}}]
	data["drops"] = []
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	_main.free()
	await _frames(3)
	await _start(true)
	_expect(_main.is_indoors(_player.global_position) and _player.driving == null, "An old save doesn't start at home")
	_expect(_main.planets.placed(Planets.ISLAND).get_child_count() == 1 and _main.planets.placed(Planets.MOON).get_child_count() == 1, "Old placed things aren't sorted")
	_expect(_main.planets.of(_loose("Bedroom/Mug")) == Planets.ISLAND and _main.planets.of(_loose("Bedroom/Notebook")) == Planets.MOON, "Old loose things aren't sorted")
	_expect(_main.planets.of(_loose(SaveGame.JERRYCAN)) == Planets.ISLAND, "The jerrycan isn't on the island")
