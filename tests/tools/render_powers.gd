extends SceneTree
## Renders screenshots of the powers in use, the monsters and the powers
## window. Needs a display (Xvfb on Linux). From the project folder:
##   OUT=/some/folder xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_powers.gd
## Uses its own user:// files, never your save.

var _main: Node3D
var _player: CharacterBody3D
var _powers: Powers


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.library_path = "user://render_library.json"
	_main.settings_path = "user://render_settings.json"
	_main.save_path = "user://render_save.json"
	_main.planner_path = "user://render_planner.json"
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	_main.weather.set_kind("clear", 100000.0, true)
	_main.day_night.set_hour(16.0)
	_player = _main.player
	_powers = _main.powers
	for i in 30:
		await physics_frame
	_main.monsters.set_physics_process(false)
	var dummy: Vector3 = _main.world.get_node("TrainingDummy2").global_position
	await _shot("fire", dummy + Vector3(6, 0.1, 1), dummy + Vector3(0, 1.2, 0), "fire", "use_held", 30)
	await _shot("storm", dummy + Vector3(8, 0.1, 1), dummy + Vector3(0, 0.2, 0), "storm", "use_held", 2)
	await _shot("nova", Vector3(-8, 0.1, 13), Vector3(-15, 0.5, -6), "nova", "throw", 82)
	_player.set_third_person(true)
	await _shot("swing", Vector3(56, 0.1, 27), Vector3(75, 16, 20), "web", "throw", 50)
	_powers.set_current("suit")
	_player.global_position = Vector3(40, 26, 32)
	_powers._start_flying()
	_look_at(Vector3(75, 14, 15))
	Input.action_press("move_forward")
	for i in 40:
		await physics_frame
	await _save("suit")
	Input.action_release("move_forward")
	_player.set_third_person(false)
	var rift: Vector3 = _main.monsters.rift.global_position
	_powers.set_current("summon")
	_player.global_position = rift + Vector3(9, 1, 3)
	for i in 30:
		await physics_frame
	_look_at(rift + Vector3(0, 1.5, 0))
	_powers.primary()
	var k := 0
	for kind: String in Monster.KINDS:
		_main.monsters.spawn(kind, rift + Vector3(3, 0.5, -3 + k * 3))
		k += 1
	for i in 25:
		await physics_frame
	await _save("monsters")
	_main.monsters.clear()
	_player.global_position = Vector3(-8, 0.1, 13)
	_powers.set_current("earth")
	_main.open_powers()
	for i in 10:
		await physics_frame
	await _save("window")
	quit()


func _look_at(at: Vector3) -> void:
	var to: Vector3 = at - _player.head.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func _shot(tag: String, from: Vector3, at: Vector3, power: String, action: String, wait: int) -> void:
	_powers.set_current("")
	_player.global_position = from
	_player.velocity = Vector3.ZERO
	for i in 20:
		await physics_frame
	_look_at(at)
	_powers.set_current(power)
	Input.action_press(action)
	if action == "throw":
		_powers.primary()
	else:
		_powers.secondary()
	for i in wait:
		await physics_frame
	await _save(tag)
	Input.action_release(action)
	_powers.stop()


func _save(tag: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var folder := OS.get_environment("OUT")
	if folder.is_empty():
		folder = OS.get_user_data_dir()
	var path := "%s/powers_%s.png" % [folder, tag]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("render_powers: ", path)
