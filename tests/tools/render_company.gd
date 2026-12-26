extends SceneTree
## Pictures of you riding each pet, and of Synvy coming along. Needs a display:
##   OUT=/some/folder VIEWS=dragon,back xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_company.gd
## VIEWS: dragon, dragon_fly, fox, wolf, owl, owl_fly, golem, walk, back, back_run, fly, car, chase, sky

const AT := Vector3(-8, 0.1, 24)

var _main: Node
var _player: CharacterBody3D
var _camera: Camera3D


func _init() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	_main = load("res://scenes/main.tscn").instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set(file + "_path", "user://render_%s_%d.json" % [file, OS.get_process_id()])
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never the real API
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	_player = _main.player
	await _frames(10)
	await _main.planets.go(Planets.ISLAND)
	_main.monsters.set_physics_process(false)
	_main.day_night.set_hour(14.0)
	_main.day_night.paused = true
	_main.hud.visible = false
	_camera = Camera3D.new()
	_camera.fov = 45.0
	_camera.far = 400.0
	_camera.cull_mask = _player.camera.cull_mask
	_main.add_child(_camera)
	for view in OS.get_environment("VIEWS").split(",", false):
		await _shoot(view)
	quit()


func _shoot(view: String) -> void:
	_player.global_position = AT
	_player.rotation.y = 0.6
	_player.velocity = Vector3.ZERO
	var kind := view.get_slice("_", 0)
	var back := 6.0
	_main.synvy_helper._greet_cool = INF
	_main.synvy_helper._bubble_time = 0.01
	if not Pets.info(kind).is_empty():
		_main.pets.choose(kind)
		await _frames(20)
		_main.pets.pet.global_position = AT
		_player.get_on(_main.pets.pet)
		back = 7.5 if kind in ["dragon", "owl"] else 5.0
		if view.ends_with("fly"):
			_player.global_position.y += 9.0
			_main.pets.pet.airborne = true
			back = 9.0
	elif view == "back" or view == "back_run":
		_main.synvy_helper.set_mode(SynvyHelper.BACK, false)
		_player.set_third_person(true)
		back = 4.0
	elif view == "fly":
		_main.powers.set_current("suit")
		_player.set_third_person(true)
		_main.powers._start_flying()
		_player.global_position.y += 9.0
	elif view == "car":
		_main.car.global_position = Vector3(6, 0.8, 24)
		await _frames(30)
		_player.global_position = _main.car.global_position + Vector3(3, 0.3, 0)
		await _frames(5)
		_main.car.use(_player)
	elif view == "sky":
		_main.day_night.set_hour(22.0)
		RenderingServer.render_loop_enabled = true
		_camera.fov = 26.0
		_camera.current = true
		for k in 3:
			_camera.look_at_from_position(Vector3(40, 8, 30), Vector3(40, 8, 30) + _main.day_night.moon_way())
			_main.day_night._spin = 50.0 * k
			await _save("sky_%d" % k)
		_camera.fov = 45.0
		return
	else:
		_player.set_third_person(true)
	if view.ends_with("run") or view.ends_with("fly") or view == "walk":
		Input.action_press("move_forward")
	await _frames(45 if view.ends_with("fly") or view == "walk" else 70)
	RenderingServer.render_loop_enabled = true
	if view == "car":
		var car: Node3D = _player.driving
		_camera.look_at_from_position(car.global_transform * Vector3(-2.2, 1.9, 2.6), car.global_transform * Vector3(0, 0.6, 0))
		_camera.current = true
		await _save(view)
		car.toggle_camera()
		_camera.look_at_from_position(car.global_transform * Vector3(-2.2, 1.9, 2.6), car.global_transform * Vector3(0, 0.6, 0))
		_camera.current = true
		await _save(view + "_shell")
	elif view == "chase" or view == "dragon_chase":
		_player.camera.current = true
		await _save(view)
	else:
		for side: Array in [["", Vector3(-0.75, 0.35, -0.8)], ["_b", Vector3(0.95, 0.3, 0.55)]]:
			var middle: Vector3 = _player.global_position + Vector3(0, 1.3 if _player.riding == null else _player.riding.saddle_height() + 0.2, 0)
			_camera.look_at_from_position(middle + (_player.global_basis * (side[1] as Vector3)).normalized() * back, middle)
			_camera.current = true
			await _save(view + str(side[0]))
	RenderingServer.render_loop_enabled = false
	Input.action_release("move_forward")
	if _player.driving:
		_main.car.try_exit()
	_player.get_off()
	_main.powers.set_current("")
	_main.synvy_helper.set_mode(SynvyHelper.WITH, false)
	_main.pets.choose("")
	await _frames(10)


func _save(file: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join(file + ".png"))
