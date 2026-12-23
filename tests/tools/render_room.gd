extends SceneTree
## Renders screenshots of a room, for checking model swaps by eye. Needs a
## display (Xvfb on Linux); headless can't render. From the project folder:
##   ROOM=bedroom OUT=/some/folder TAG=before xvfb-run -a -s "-screen 0 1280x720x24" \
##     godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_room.gd
## ROOM: bedroom (default), game_room, or items (ITEMS, comma-separated item
## ids, lined up on the game room floor: placeables full size, other items'
## hand models x3). OPEN=1 opens the bedroom drawers first.
## Writes OUT/TAG_<view>.png. Uses its own user:// files, never your save.

const VIEWS := {
	"bedroom": {
		"overview": [Vector3(-2.2, 2.3, 2.2), Vector3(1.0, 0.4, -0.3)],
		"bed": [Vector3(0.2, 1.5, -1.6), Vector3(1.6, 0.4, 0.5)],
		"stand": [Vector3(0.6, 1.2, -1.0), Vector3(2.2, 0.5, -0.7)],
		"dresser": [Vector3(0.0, 1.4, 1.2), Vector3(0.4, 0.6, -2.3)],
		"ceiling": [Vector3(-1.8, 1.2, 1.8), Vector3(0.0, 2.6, 0.0)],
	},
	"items": {
		"row": [Vector3(0.0, 1.5, 2.0), Vector3(0.0, 0.3, -0.5)],
		"high": [Vector3(0.0, 2.8, 1.8), Vector3(0.0, 0.0, -0.4)],
	},
	"game_room": {
		"overview": [Vector3(3.5, 2.4, 3.5), Vector3(-1.0, 0.6, -1.5)],
		"seating": [Vector3(0.0, 1.6, 1.5), Vector3(0.0, 0.5, -2.0)],
		"pc_corner": [Vector3(-1.5, 1.5, 0.5), Vector3(-4.8, 0.8, -1.6)],
		"back": [Vector3(-3.0, 2.0, -3.0), Vector3(3.0, 0.8, 3.0)],
		"tv_stand": [Vector3(0.0, 1.2, -2.6), Vector3(0.0, 0.5, -4.4)],
		"windows": [Vector3(0.5, 1.6, -2.5), Vector3(-0.5, 1.4, 4.5)],
	},
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.library_path = "user://render_library.json"
	main.settings_path = "user://render_settings.json"
	main.save_path = "user://render_save.json"
	main.planner_path = "user://render_planner.json"
	main.show_main_menu = false
	main.load_save_on_start = false
	main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never the real API
	root.add_child(main)
	main.synvy.base_url = "http://127.0.0.1:1"
	main.weather.set_kind("clear", 100000.0, true)
	await _frames(60)

	var room := OS.get_environment("ROOM")
	if room == "":
		room = "bedroom"
	if not VIEWS.has(room):
		push_error("render_room: unknown ROOM %s (use %s)" % [room, ", ".join(VIEWS.keys())])
		quit(1)
		return
	var centre: Vector3 = main.bedroom.center if room == "bedroom" else (main.game_room as Node3D).global_position
	if room == "items":
		centre = (main.game_room as Node3D).global_position + Vector3(0, 0, 2.0)
		var ids := OS.get_environment("ITEMS").split(",", false)
		for i in ids.size():
			var thing: Node3D = Placeable.create(ids[i])
			if thing == null:
				thing = ItemDB.model(ids[i])
				thing.scale = Vector3.ONE * 3.0
			main.add_child(thing)
			thing.global_position = centre + Vector3((i - (ids.size() - 1) / 2.0) * 1.3, 0, 0)
		await _frames(10)
	if OS.get_environment("OPEN") != "":
		for drawer: Node in main.bedroom.dresser_drawers + main.bedroom.nightstand_drawers:
			drawer.call("use", null)
		await _frames(40)

	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.cull_mask = 0xFFFFF  # the bedroom draws on layer 2
	root.add_child(cam)
	cam.current = true
	var out := OS.get_environment("OUT")
	if out == "":
		out = OS.get_user_data_dir()
	var tag := OS.get_environment("TAG")
	if tag == "":
		tag = room
	var views: Dictionary = VIEWS[room]
	for view: String in views:
		var spot: Array = views[view]
		cam.look_at_from_position(centre + (spot[0] as Vector3), centre + (spot[1] as Vector3))
		await _frames(8)
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%s.png" % [out, tag, view]
		root.get_viewport().get_texture().get_image().save_png(path)
		print("render_room: ", path)
	quit()


func _frames(count: int) -> void:
	for i in count:
		await process_frame
