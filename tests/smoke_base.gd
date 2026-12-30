extends SceneTree
## What the smoke tests share: a house built with its own library, settings and
## cover cache (never your real ones), and helpers to play it like a person
## would. Each area is a script of its own: tests/smoke_<area>_test.gd.

## "smoke_room" and so on: keeps each area's files apart, so they can run side by side.
var _tag: String = (get_script() as Script).resource_path.get_file().trim_suffix("_test.gd")
var TEST_LIBRARY := "user://%s_test_games.json" % _tag
var TEST_LIBRARY_2 := "user://%s_test_games_roundtrip.json" % _tag
var TEST_SETTINGS := "user://%s_test_settings.json" % _tag
var TEST_SAVE := "user://%s_test_save.json" % _tag
var TEST_PLANNER := "user://%s_test_planner.json" % _tag
var TEST_DESKTOP := "user://%s_test_desktop/" % _tag
var TEST_SETTINGS_2 := "user://%s_test_settings_roundtrip.json" % _tag
var SCAN_ROOT := "user://%s_scan_test" % _tag
var TEST_SYNVY := "user://%s_synvy_session.cfg" % _tag
var TEST_COVERS := "user://%s_test_covers" % _tag

var _main: Node3D
var _player: CharacterBody3D
var _failures: Array[String] = []
## What the fake process list returns (the test plays the part of Windows).
var _fake_processes: Array = []
## Windows notifications and scripts the launcher would have run.
var _toasts: Array = []
var _windows_scripts: Array = []
var _closed_pids: Array = []
var _close_result := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path: String in [TEST_LIBRARY, TEST_LIBRARY_2, TEST_SETTINGS, TEST_SETTINGS_2, TEST_SAVE]:  # left by a run that was stopped
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_write_test_library()
	_write_test_cover_cache()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.library_path = TEST_LIBRARY
	_main.settings_path = TEST_SETTINGS
	_main.save_path = TEST_SAVE
	_main.planner_path = TEST_PLANNER
	_main.show_main_menu = false
	if FileAccess.file_exists(TEST_PLANNER):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PLANNER))
	_main.load_save_on_start = false
	_main.cover_cache_dir = TEST_COVERS
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never touch the real API from tests
	_main.desktop_folder = TEST_DESKTOP
	_main.synvy_session_path = TEST_SYNVY
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SYNVY))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_DESKTOP))
	for leftover in DirAccess.get_files_at(TEST_DESKTOP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_DESKTOP.path_join(leftover)))
	root.add_child(_main)
	_main.notifier.sender = func(script: String, xml: String) -> void: _toasts.append([script, xml])
	_main.desktop.run_script = func(script: String) -> void: _windows_scripts.append(script)
	_main.desktop.run_script_wait = func(script: String) -> void: _windows_scripts.append(script)
	_main.synvy.base_url = "http://127.0.0.1:1"  # never the real server from tests
	_main.weather.set_kind("clear", 100000.0, true)  # no surprise rain in the tests
	_main.game_monitor.auto_poll = false
	_main.game_monitor.lister = func() -> Array: return _fake_processes
	_main.game_monitor.closer = func(pids: Array) -> String:
		_closed_pids = pids.duplicate()
		return _close_result
	_player = _main.get_node("Player")
	await _frames(90)

	await _checks()
	await _finish()


## The area's own checks.
func _checks() -> void:
	await process_frame


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _seconds(duration: float) -> void:
	await create_timer(duration).timeout


func _write_test_library() -> void:
	var games := [
		{"name": "Test Game One", "exe": "C:/Games/Test Game One/game.exe"},
		{"name": "Test Game Two", "exe": "C:/Games/[Repack] Two/bin/two.exe"},
	]
	var file := FileAccess.open(TEST_LIBRARY, FileAccess.WRITE)
	file.store_string(JSON.stringify(games))
	file.close()


func _write_test_cover_cache() -> void:
	_remove_dir(ProjectSettings.globalize_path(TEST_COVERS))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_COVERS))
	var image := Image.create(60, 90, false, Image.FORMAT_RGB8)
	image.fill(Color(0.8, 0.2, 0.2))
	image.save_png(ProjectSettings.globalize_path(TEST_COVERS.path_join("one.png")))
	var index := {
		GameLibrary.normalize_path("C:/Games/Test Game One/game.exe"): {"file": "one.png", "game_id": 1},
		GameLibrary.normalize_path("C:/Games/[Repack] Two/bin/two.exe"): {"missing": true},
	}
	var file := FileAccess.open(TEST_COVERS.path_join("index.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(index))
	file.close()


func _press_escape() -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_ESCAPE
		key.keycode = KEY_ESCAPE
		key.pressed = pressed
		Input.parse_input_event(key)
		await process_frame
	await process_frame


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = true
	return event


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_dir(path.path_join(sub))
	for file in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


func _fail(message: String) -> void:
	_failures.append(message)


func _finish() -> void:
	if is_instance_valid(_main):
		_main.queue_free()  # let the house go before quitting, so nothing's left playing
		await _frames(10)
	for path in [TEST_LIBRARY, TEST_LIBRARY_2, TEST_SETTINGS, TEST_SETTINGS_2, TEST_PLANNER]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_remove_dir(ProjectSettings.globalize_path(SCAN_ROOT))
	_remove_dir(ProjectSettings.globalize_path(TEST_COVERS))
	if _failures.is_empty():
		print("%s TEST PASSED" % _tag.to_upper().replace("_", " "))
		quit(0)
		return
	for f in _failures:
		printerr("FAIL: ", f)
	quit(1)
