extends SceneTree
## Renders your own body in the game, in several moves. Needs a display (Xvfb
## on Linux). From the project folder:
##   OUT=/some/folder TAG=after xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_hero.gd
## OLD=1 draws the built-in box body instead. Uses its own user:// files.

const AT := Vector3(-9.0, 0.0, 13.0)

var _main: Node3D
var _look: CharacterLook
var _camera: Camera3D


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
	await _main.planets.go(Planets.ISLAND)
	_main.day_night.set_hour(15.0)
	_main.day_night.paused = true
	var player: CharacterBody3D = _main.player
	player.global_position = Vector3(AT.x, _main.world.island.height_at(AT.x, AT.z) + 0.02, AT.z)
	for i in 30:
		await physics_frame
	if not OS.get_environment("OLD").is_empty():
		player.body_look.queue_free()
		player.body_look = CharacterLook.new().build(Color(0.86, 0.66, 0.5), Color(0.33, 0.42, 0.92), Color(0.2, 0.22, 0.3), Color(0.12, 0.08, 0.06))
		player.add_child(player.body_look)
		player.body_look.set_layers(1 | 2 | DayNight.OUTSIDE)
	_look = player.body_look
	_look.set_shadow_only(false)
	player.set_physics_process(false)
	player.set_process(false)
	for layer: CanvasLayer in _main.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	_camera = Camera3D.new()
	_camera.fov = 45.0
	root.add_child(_camera)
	_camera.make_current()
	_look.travel = Vector2(0, -4)
	await _shot("face", "stand", 0.0, Vector3(0.55, 1.62, -1.15), Vector3(0, 1.55, 0))
	await _shot("stand", "stand", 0.0, Vector3(1.4, 1.3, -2.6), Vector3(0, 0.95, 0))
	await _shot("back", "stand", 0.0, Vector3(0.6, 1.9, 3.0), Vector3(0, 1.0, 0))
	await _shot("jog", "walk", 4.0, Vector3(2.7, 1.2, -1.6), Vector3(0, 0.95, 0))
	await _shot("sprint", "walk", 7.0, Vector3(3.0, 1.2, -1.2), Vector3(0, 0.95, 0))
	await _shot("crouch", "crouch", 0.0, Vector3(2.4, 1.1, -1.8), Vector3(0, 0.6, 0))
	await _shot("crawl", "crawl", 0.8, Vector3(2.6, 1.0, -1.6), Vector3(0, 0.4, 0))
	await _shot("fly", "fly", 12.0, Vector3(2.6, 1.6, -2.2), Vector3(0, 1.0, 0))
	quit()


func _shot(label: String, pose: String, speed: float, from: Vector3, at: Vector3) -> void:
	var player: Node3D = _main.player
	_camera.global_position = player.global_transform * from
	_camera.look_at(player.global_transform * at)
	for i in 34:
		_look.animate(1.0 / 60.0, pose, speed)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), OS.get_environment("TAG"), label])
