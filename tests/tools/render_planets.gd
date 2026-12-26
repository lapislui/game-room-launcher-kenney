extends SceneTree
## Screenshots of the moon, the island's sky and the trip between them (Xvfb on Linux):
##   OUT=/some/folder xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_planets.gd
## PART: moon, island or both (default). SHADOWS=1 for the balanced look.

const MOON_VIEWS := {
	"moon_yard": [Vector3(-11.0, 3.2, 16.5), Vector3(1.5, 1.0, 5.5)],
	"moon_sky": [Vector3(3.0, 1.7, 12.0), Vector3(-14.0, 9.5, 10.0)],
	"moon_chair": [Vector3.ZERO, Vector3.ZERO],  # from the gaming chair
	"moon_synvy": [Vector3(-0.2, 1.6, 9.0), Vector3(-1.2, 1.0, 5.0)],
	"moon_door": [Vector3(-3.4, 1.7, 2.2), Vector3(-3.9, 1.3, 9.0)],
	"moon_back": [Vector3(-16.0, 7.0, -8.0), Vector3(3.0, 0.5, 4.0)],
}
const ISLAND_VIEWS := {
	"island_house": [Vector3(3.5, 2.0, 15.0), Vector3(-3.0, 1.4, 4.8)],
}

var _main: Node
var _camera: Camera3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set(file + "_path", "user://render_%s.json" % file)
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never the real API
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	if OS.get_environment("SHADOWS") != "":
		_main.settings.graphics = "balanced"
		_main.apply_graphics()
	for i in 20:
		await process_frame
	_main.hud.visible = false
	_camera = Camera3D.new()
	_camera.fov = 70.0
	_camera.far = 400.0
	_camera.cull_mask = _main.player.camera.cull_mask
	_main.add_child(_camera)
	var part := OS.get_environment("PART")
	if part != "island":
		await _shoot(MOON_VIEWS)
	if part != "moon":
		_main.planets.go(Planets.ISLAND)
		await create_timer(0.55).timeout
		await _save("travel")
		while _main.planets.travelling:
			await process_frame
		_main.day_night.set_hour(15.0)
		await _shoot(ISLAND_VIEWS)
		for hour: float in [12.0, 17.5, 22.0]:
			_main.day_night.set_hour(hour)
			var way: Vector3 = _main.day_night.moon_way()
			var from := Vector3(40.0, 6.0, 30.0)
			await _shoot({"island_sky_%d" % int(hour): [from, from + way * Vector3(20, 11, 20)]})
	quit()


func _shoot(views: Dictionary) -> void:
	for view: String in views:
		_main.player.global_position = views[view][0] - Vector3(0, 1.6, 0) + (views[view][0] - views[view][1]).normalized() * Vector3(1.5, 0, 1.5)
		if view == "moon_chair":
			var chair: Node3D = _main.game_room.get_node("DeskChair")
			_camera.look_at_from_position(chair.get_seat_feet() + Vector3(0, 1.6, 0), chair.global_position + Vector3(-1.3, 1.62, 0))
		else:
			_camera.look_at_from_position(views[view][0], views[view][1])
		_camera.current = true
		for i in 25:
			await process_frame
		await _save(view)


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join(file + ".png"))
