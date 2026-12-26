extends SceneTree
## Pictures of the drawn look: streets, park, sea, sunset, night, your rooms.
##   OUT=/some/folder [VIEWS=main,park] xvfb-run -a -s "-screen 0 1280x720x24" \
##     godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/render_drawn.gd
## Uses its own user:// files, never your save.

## name: [camera, looking at, hour, where you stand (or null)]
const VIEWS := {
	"main": [Vector3(108.0, 2.2, 31.5), Vector3(124.0, 3.4, 14.0), 11.0, null],
	"shops": [Vector3(93.0, 5.0, 29.5), Vector3(125.0, 3.0, 25.0), 11.0, null],
	"south": [Vector3(112.0, 2.2, 20.5), Vector3(124.0, 3.8, 38.0), 11.0, null],
	"street": [Vector3(52.0, 1.8, 62.0), Vector3(90.0, 2.5, 56.0), 14.0, null],
	"suburb": [Vector3(22.0, 9.0, 48.0), Vector3(50.0, 1.0, 75.0), 10.0, null],
	"park": [Vector3(98.0, 4.0, -24.0), Vector3(118.0, 2.0, -40.0), 15.0, null],
	"harbour": [Vector3(140.0, 14.0, 30.0), Vector3(175.0, 0.0, -10.0), 12.0, null],
	"downtown": [Vector3(30.0, 30.0, 45.0), Vector3(100.0, 8.0, 15.0), 12.0, null],
	"dusk": [Vector3(100.0, 2.0, 30.0), Vector3(60.0, 5.0, 22.0), 17.5, null],
	"night": [Vector3(100.0, 2.0, 30.0), Vector3(135.0, 2.6, 24.0), 21.0, null],
	"works": [Vector3(92.0, 7.0, -52.0), Vector3(68.0, 4.0, -66.0), 10.0, null],
	"factory": [Vector3(88.0, 9.0, -80.0), Vector3(66.0, 6.0, -94.0), 10.0, null],
	"civic": [Vector3(92.0, 4.0, -60.0), Vector3(78.0, 3.5, -46.0), 15.0, null],
	"tower": [Vector3(97.0, 3.0, -52.0), Vector3(109.0, 7.0, -64.0), 10.0, null],
	"police": [Vector3(46.0, 2.6, -46.0), Vector3(56.0, 3.0, -38.0), 15.0, null],
	"desk": [Vector3(50.0, 1.7, -40.0), Vector3(56.0, 1.4, -40.0), 15.0, null],
	"cafe": [Vector3(127.5, 1.9, 24.0), Vector3(129.5, 2.0, 16.0), 15.0, null],
	"fuel": [Vector3(75.0, 3.4, 23.0), Vector3(86.0, 2.4, 37.0), 10.0, null],
	"quay": [Vector3(168.0, 5.0, 24.0), Vector3(166.0, 5.0, -6.0), 11.0, null],
	"ferry": [Vector3(188.0, 5.0, 22.0), Vector3(200.0, 3.5, 8.0), 11.0, null],
	"light": [Vector3(178.0, 4.0, -33.0), Vector3(194.0, 5.5, -22.0), 11.0, null],
	"windmill": [Vector3(20.0, 5.0, 96.0), Vector3(30.0, 7.0, 108.0), 10.0, null],
	"signal": [Vector3(41.0, 3.0, 20.0), Vector3(45.0, 3.2, 21.0), 10.0, null],
	"fuel_night": [Vector3(75.0, 3.4, 23.0), Vector3(86.0, 2.4, 37.0), 21.0, null],
	"quay_night": [Vector3(150.0, 8.0, 26.0), Vector3(185.0, 4.0, -8.0), 21.0, null],
	"forest": [Vector3(-30.0, 6.0, 20.0), Vector3(-55.0, 3.0, 0.0), 9.0, null],
}

var _main: Node3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	_main = load("res://scenes/main.tscn").instantiate()
	_main.library_path = "user://drawn_library.json"
	_main.settings_path = "user://drawn_settings.json"
	_main.save_path = "user://drawn_save.json"
	_main.planner_path = "user://drawn_planner.json"
	_main.desktop_folder = "user://drawn_desktop_%d/" % OS.get_process_id()  # so several can run at once
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never the real API
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	_main.weather.set_kind("clear", 100000.0, true)
	_main.day_night.paused = true
	await _wait(20)
	for layer: CanvasLayer in _main.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	var only := OS.get_environment("VIEWS").split(",", false)
	for room: Array in [["room", _main.player.global_position + Vector3(0, 1.5, 0), Vector3(2.6, 1.1, -3.0)], ["moon", Vector3(2.0, 2.4, 13.0), Vector3(6.0, 1.4, 4.0)]]:
		if only.is_empty() or only.has(room[0]):
			await _shoot(room[0], room[1], room[2], room[0] == "moon")
	if only.is_empty() or VIEWS.keys().any(func(v: String) -> bool: return only.has(v)):
		await _main.planets.go(Planets.ISLAND)
		_main.day_night.paused = true
	for view: String in VIEWS:
		if not only.is_empty() and not only.has(view):
			continue
		var spot: Array = VIEWS[view]
		_main.day_night.set_hour(spot[2])
		await _shoot(view, spot[0], spot[1], true, spot[3])
	quit()


func _shoot(view: String, from: Vector3, to: Vector3, outside: bool, stand: Variant = null) -> void:
	var player: Node3D = _main.player
	player.global_position = from - Vector3(0, 1.6, 0) if stand == null else stand as Vector3
	await _wait(40)
	_main._outdoors = 1.0 if outside else 0.0
	_main._blend_ambient()
	if stand != null and player.get("look"):
		player.look.set_shadow_only(false)
	var camera := Camera3D.new()
	camera.fov = 65.0
	camera.far = 400.0
	root.add_child(camera)
	camera.look_at_from_position(from, to)
	camera.make_current()
	RenderingServer.render_loop_enabled = true
	await _wait(5)
	root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join(view + ".png"))
	RenderingServer.render_loop_enabled = false
	camera.queue_free()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
