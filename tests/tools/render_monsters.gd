extends SceneTree
## Renders the monsters that have a model, in several moves and by day and
## night. Needs a display (Xvfb on Linux). From the project folder:
##   OUT=/some/folder TAG=after xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_monsters.gd
## KIND=golem picks another. Uses its own user:// files.

var _main: Node3D
var _camera: Camera3D
var _foe: Monster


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
	_main.day_night.set_hour(15.0)
	_main.day_night.paused = true
	var monsters: Monsters = _main.monsters
	monsters.set_physics_process(false)
	for i in 30:
		await physics_frame
	var at := monsters.rift.global_position + Vector3(17.8, 0, 8.7)  # a clearing
	at.y = monsters.ground(at)
	_main.player.global_position = at + Vector3(0, 0.3, 9)
	_main.player.body_look.visible = false
	for layer: CanvasLayer in _main.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	_camera = Camera3D.new()
	_camera.fov = 45.0
	root.add_child(_camera)
	_camera.make_current()
	var kind := OS.get_environment("KIND")
	_foe = monsters.spawn(kind if not kind.is_empty() else "golem", at)
	_foe.set_physics_process(false)
	_foe.global_position = at
	await _shot("front", "", 0.0, 80, Vector3(1.9, 1.7, -4.6))
	await _shot("back", "", 0.0, 10, Vector3(-2.2, 2.4, 4.4))
	await _shot("walk", "", 2.0, 48, Vector3(4.6, 1.5, -2.2))
	await _shot("raise", "attack", 0.0, 29, Vector3(3.6, 1.5, -4.0))
	await _shot("slam", "attack", 0.0, 42, Vector3(3.6, 1.5, -4.0))
	_main.day_night.set_hour(23.5)
	await _shot("night", "", 0.0, 60, Vector3(-1.9, 1.7, -4.6))
	_main.day_night.set_hour(15.0)
	_foe.hurt(99999.0, Vector3.ZERO, "")
	await _shot("remains", "", 0.0, 90, Vector3(1.9, 2.0, -4.6))
	quit()


func _shot(label: String, move: String, speed: float, frames: int, from: Vector3) -> void:
	var here := _camera.global_position
	if is_instance_valid(_foe):
		here = _foe.global_position
	_camera.global_position = here + from if is_instance_valid(_foe) else _camera.global_position
	if is_instance_valid(_foe):
		_camera.look_at(here + Vector3(0, 1.25, 0))
		if _foe._body and not move.is_empty():
			_foe._body.act(move)
	for i in frames:
		if is_instance_valid(_foe) and _foe._body and _foe.health > 0.0:
			_foe._body.animate(1.0 / 60.0, speed)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), OS.get_environment("TAG"), label])
