extends SceneTree
## Renders screenshots of the powers in use, the monsters and the powers
## window. Needs a display (Xvfb on Linux). From the project folder:
##   OUT=/some/folder xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_powers.gd
## PART=first, forms, shapes, builds, body or waves draws only those (run them side by side).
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
	var part := OS.get_environment("PART")
	if part.is_empty() or part == "first":
		await _first_forms()
	if part.is_empty() or part == "forms":
		await _more_forms()
	if part.is_empty() or part == "shapes":
		await _forms_on_golem([["earth", "throw", 3], ["water", "throw", 3], ["water_ice", "throw", 3], ["suit_heavy", "throw", 8],
			["earth_lava", "throw", 3], ["earth_metal", "throw", 2], ["nova_cut", "throw", 3], ["storm", "throw", 3], ["fire", "throw", 16], ["web_trap", "throw", 2]])
	if part.is_empty() or part == "builds":
		await _forms_on_golem([["earth", "use_held", 25], ["water_ice", "use_held", 20], ["air", "use_held", 50], ["earth_sand", "use_held", 50],
			["gravity", "use_held", 40], ["shield", "throw", 25], ["suit_nano", "use_held", 20], ["time_haste", "use_held", 30], ["blink_gate", "throw", 20]], "2")
	if part.is_empty() or part == "body":
		await _body()
	if part.is_empty() or part == "waves":
		await _waves()
	quit()


func _first_forms() -> void:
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


func _more_forms() -> void:
	var shots := [
		["fire_blue", "use_held", 25], ["fire_burst", "use_held", 22], ["water_heal", "use_held", 5], ["earth_lava", "use_held", 30],
		["gravity_hole", "throw", 45], ["storm_black", "use_held", 33], ["master", "use_held", 9], ["nova_star", "throw", 60],
		["shield", "use_held", 6], ["suit_nano", "throw", 5]]
	await _forms_on_golem(shots)


## Each shot: form, button, how many frames to wait.
func _forms_on_golem(shots: Array, tag := "") -> void:
	var yard := Vector3(-8, 0.1, 13)
	for shot: Array in shots:
		var foe: Monster = _main.monsters.spawn("golem", yard + Vector3(-7, 0.2, 0))
		_choose(shot[0])
		await _shot(shot[0] + (tag if shot[1] == "use_held" or not tag.is_empty() else "_lmb"), yard, foe.centre(), _powers.current, shot[1], shot[2])
		_main.monsters.clear()
		_powers.forms.reset()
		for node in _main.world.get_node("PowerEffects").get_children():
			node.queue_free()
		for i in 5:
			await physics_frame


## Your body casting, seen from in front and to the side.
func _body() -> void:
	var yard := Vector3(-8, 0.1, 13)
	_player.set_third_person(true)
	for layer: CanvasLayer in _main.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	var camera := Camera3D.new()
	camera.fov = 50.0
	root.add_child(camera)
	camera.make_current()
	for shot: Array in [["fire", "throw", 6], ["fire", "use_held", 25], ["suit_heavy", "use_held", 11], ["storm", "use_held", 10], ["nova", "throw", 55], ["water_ice", "throw", 6],
			["nova_cut", "throw", 9], ["shield_wrath", "throw", 9], ["earth", "use_held", 11], ["light", "throw", 14], ["web", "throw", 25], ["air", "throw", 7]]:
		_choose(shot[0])
		camera.global_position = yard + Vector3(-3.6, 1.5, 2.6)
		camera.look_at(yard + Vector3(-0.8, 1.15, 0))
		await _shot("body_%s_%s" % [shot[0], shot[1]], yard, yard + Vector3(-12, 1.6, 0), _powers.current, shot[1], shot[2])
		_powers.forms.reset()
		for node in _main.world.get_node("PowerEffects").get_children():
			node.queue_free()
		for i in 40:
			await physics_frame
	camera.queue_free()


func _choose(form: String) -> void:
	for power in Powers.LIST:
		for k in (power["forms"] as Array).size():
			if power["forms"][k]["id"] == form:
				_powers.picked[power["id"]] = k
				_powers.set_current(power["id"])


func _waves() -> void:
	var monsters: Monsters = _main.monsters
	var rift: Vector3 = monsters.rift.global_position
	_choose("shadow")
	_player.global_position = rift + Vector3(12, 1, 4)
	for i in 20:
		await physics_frame
	for k in 3:
		monsters.spawn(["golem", "slime", "bat"][k], rift + Vector3(6, 0.5, k * 2.0)).hurt(9999.0, Vector3.ZERO, "")
	await physics_frame
	_powers.primary()
	monsters.set_physics_process(true)
	for i in 5:
		await physics_frame
	monsters.wave = 4
	monsters._count = 0.0
	_look_at(rift + Vector3(0, 2.0, 0))
	for i in 110:
		await physics_frame
	_look_at(rift + Vector3(0, 2.0, 0))
	await _save("wave")
	_main.show_toast("")
	_main._open_menu()
	for page: Node in _main._menu.find_children("SettingsTabs", "TabContainer", true, false):
		(page as TabContainer).current_tab = 2
	_main._show_page(_main._menu)
	for i in 5:
		await process_frame
	await _save("settings")
	_main._close_menu()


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
