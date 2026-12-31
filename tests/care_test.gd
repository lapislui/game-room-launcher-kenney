extends SceneTree
## Looking after you: saves from older versions, reports when the game stops
## badly, and aim assist on a controller.
##   godot --headless --fixed-fps 60 --path . --script res://tests/care_test.gd

const FOLDER := "user://care_test"

var _failures := 0
var _main: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(good: bool, text: String) -> void:
	if not good:
		_failures += 1
		print("FAIL: ", text)


func _run() -> void:
	_clear(FOLDER)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_check_reports()
	_main = load("res://scenes/main.tscn").instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set(file + "_path", FOLDER.path_join(file + ".json"))
	_main.desktop_folder = FOLDER
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	for i in 20:
		await physics_frame
	_check(not FileAccess.file_exists(FOLDER.path_join("running.json")), "tests aren't watched for crashes")
	_check_saves()
	await _check_aim()
	_main.save_problem_report()
	_check(_files("reports").size() >= 1, "Settings can save a report")
	_clear(FOLDER)
	print("CARE TEST PASSED" if _failures == 0 else "CARE TEST FAILED: %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_reports() -> void:
	var logs := FOLDER.path_join("logs")
	DirAccess.make_dir_recursive_absolute(logs)
	var key := "k3y-" + "a1b2".repeat(9)
	_write(logs.path_join("godot2026-01-01T10.00.00.log"), "\n".join([
		"first line", "loaded C:\\Users\\Somebody\\AppData\\x.png", "Authorization: Bearer abc.def-123", "mail me@example.com",
		"password=hunter22", "key " + key, "short: hush-hush", "the last thing that happened"]))
	_write(logs.path_join("godot.log"), "this run")
	var first := CrashReport.new(FOLDER)
	first.logs = logs
	_check(first.begin({"Graphics setting": "high"}) == "", "the first start has nothing to report")
	first.end()
	_check(first.begin({"Graphics setting": "high"}) == "", "nor has one after closing properly")
	# No end() this time: it stopped badly.
	var next := CrashReport.new(FOLDER)
	next.logs = logs
	next.secrets = ["hush-hush"]
	var path := next.begin({"Graphics setting": "battery"})
	var text := FileAccess.get_file_as_string(path)
	_check(text.contains("without closing properly") and text.contains("Graphics setting: high"), "the report is about the run that stopped: " + text.left(200))
	_check(text.contains("the last thing that happened") and not text.contains("this run"), "with the end of that run's log")
	for hidden: String in ["Somebody", "abc.def", "me@example", "hunter22", key, "hush-hush"]:
		_check(not text.contains(hidden), "a report must never have %s in it" % hidden)
	for k in 14:
		_write(FOLDER.path_join("reports/report_2020-01-%02d.txt" % (k + 1)), "old")
	next.write_now({})
	_check(_files("reports").size() == CrashReport.KEEP, "only the last %d are kept" % CrashReport.KEEP)
	next.end()


func _check_saves() -> void:
	var save: SaveGame = _main.save_game
	_check(save.save(_main), "saves")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save.path))
	_check(int(data["version"]) == SaveGame.VERSION, "with its version")
	# Two steps in a row, on a copy.
	var steps: Dictionary[int, Callable] = {
		1: func(d: Dictionary) -> Dictionary:
			d["coins"] = d["money"]
			d.erase("money")
			return d,
		2: func(d: Dictionary) -> Dictionary:
			d["coins"] = int(d["coins"]) * 10
			return d,
	}
	var old := {"version": 1, "money": 7}
	_check(SaveGame.upgrade(old, steps, 3) == {"version": 3, "coins": 70}, "brought up two versions")
	_check(old == {"version": 1, "money": 7}, "without touching the original")
	_check(SaveGame.upgrade({"version": 0}, steps, 3).is_empty() and SaveGame.upgrade({"version": 9}, steps, 3).is_empty(), "no way there from 0, or back from 9")
	# An old file is upgraded for real as it loads, and a copy kept.
	data["version"] = 0
	data["hour"] = -1.0
	data["old_hour"] = 13.5
	SaveGame.STEPS[0] = func(d: Dictionary) -> Dictionary:
		d["hour"] = d["old_hour"]
		return d
	_write(save.path, JSON.stringify(data))
	_check(save.load_into(_main) and is_equal_approx(_main.day_night.hour, 13.5), "an old save loads, upgraded: hour %s" % _main.day_night.hour)
	SaveGame.STEPS.clear()
	_check(_kept("save_v0_").contains("old_hour"), "and a copy is kept as it was")
	# From a newer game, or broken: fresh start, and the file is kept.
	_write(save.path, '{"version": 99, "precious": true}')
	_check(not save.load_into(_main) and save.last_error.contains("newer"), "a newer save is refused: " + save.last_error)
	save.save(_main)
	_check(_kept("save_v99_").contains("precious"), "but never lost")
	_write(save.path, "{ half a fi")
	_check(not save.load_into(_main) and _kept("save_unreadable_").contains("half a fi"), "nor is one that can't be read")


func _check_aim() -> void:
	var powers: Powers = _main.player.powers
	var dummy := StaticBody3D.new()
	dummy.set_script(load("res://scripts/powers/training_dummy.gd"))
	_main.add_child(dummy)
	var player: Node3D = _main.player
	player.global_position = Vector3(0, 300, 0)  # up in the empty air
	player.set_physics_process(false)
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3.ZERO
	var eyes: Vector3 = player.head.global_position
	await physics_frame
	# off: degrees past its edge, 12 m away
	var place := func(off: float) -> void:
		var angle := deg_to_rad(off) + atan(float(dummy.call("size")) / 12.0)
		dummy.global_position += eyes + Vector3(sin(angle), 0, -cos(angle)) * 12.0 - (dummy.call("centre") as Vector3)
	place.call(3.0)
	await physics_frame
	await physics_frame
	_main.settings.aim_assist = true
	_main.set_input_style(Glyphs.KEYBOARD)
	_check(powers.nearly_aimed_at(60.0) == null and powers.helped_look(60.0).is_equal_approx(powers.look()), "a mouse aims for itself")
	_main.set_input_style(Glyphs.XBOX)
	_check(powers.nearly_aimed_at(60.0) == dummy, "a near miss on a controller is helped")
	var hit := powers.aim(60.0, true)
	_check(hit["collider"] == dummy, "onto the target, not %s" % hit["collider"])
	_check(powers.aim(60.0)["collider"] != dummy, "but looking at things isn't bent")
	_main.settings.aim_assist = false
	_check(powers.nearly_aimed_at(60.0) == null, "off is off")
	_main.settings.aim_assist = true
	place.call(9.0)
	await physics_frame
	_check(powers.nearly_aimed_at(60.0) == null, "nine degrees off is a miss")
	place.call(3.0)
	var wall := StaticBody3D.new()
	wall.add_child(Build.box_shape(Vector3(20, 20, 0.5)))
	wall.position = eyes + Vector3(0, 0, -6)
	_main.add_child(wall)
	await physics_frame
	await physics_frame
	_check(powers.nearly_aimed_at(60.0) == null, "nor through a wall")
	_main.set_input_style(Glyphs.KEYBOARD)


func _kept(prefix: String) -> String:
	for file in DirAccess.get_files_at(FOLDER):
		if file.begins_with(prefix):
			return FileAccess.get_file_as_string(FOLDER.path_join(file))
	return ""


func _files(sub: String) -> PackedStringArray:
	return DirAccess.get_files_at(FOLDER.path_join(sub))


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


func _clear(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for sub in DirAccess.get_directories_at(folder):
		_clear(folder.path_join(sub))
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
