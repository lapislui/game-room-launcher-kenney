extends SceneTree
## Renders screenshots of the town from the air and from the street, for
## checking the layout by eye. Needs a display (Xvfb on Linux). From the
## project folder:
##   OUT=/some/folder TAG=town [NIGHT=1 | HOUR=20.5] xvfb-run -a -s "-screen 0 1280x720x24" \
##     godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_town.gd
## VIEWS=name,name renders only those. Uses its own user:// files, never your save.

const VIEWS := {
	"island": [Vector3(40.0, 170.0, 190.0), Vector3(50.0, 0.0, 10.0)],
	"overhead": [Vector3(55.0, 280.0, 11.0), Vector3(55.0, 0.0, 10.0)],
	"downtown": [Vector3(30.0, 30.0, 45.0), Vector3(100.0, 0.0, 15.0)],
	"civic": [Vector3(70.0, 35.0, 20.0), Vector3(100.0, 0.0, -35.0)],
	"park": [Vector3(95.0, 12.0, -20.0), Vector3(118.0, 0.0, -40.0)],
	"suburbs": [Vector3(10.0, 25.0, 45.0), Vector3(50.0, 0.0, 85.0)],
	"street": [Vector3(52.0, 1.7, 62.0), Vector3(90.0, 1.5, 56.0)],
	"industrial": [Vector3(40.0, 35.0, -40.0), Vector3(85.0, 0.0, -80.0)],
	"harbour": [Vector3(140.0, 25.0, 30.0), Vector3(175.0, 0.0, -10.0)],
	"school": [Vector3(95.0, 18.0, 45.0), Vector3(112.0, 0.0, 72.0)],
	"mainstreet": [Vector3(100.0, 2.2, 31.0), Vector3(135.0, 1.0, 24.0)],
	"houses": [Vector3(-10.0, 6.0, 56.0), Vector3(10.0, 2.0, 70.0)],
	"crossing": [Vector3(38.0, 7.0, 66.0), Vector3(50.0, 0.0, 56.0)],
	"traffic": [Vector3(60.0, 2.0, 30.0), Vector3(30.0, 1.0, 25.0)],
	"signal": [Vector3(39.0, 3.2, 21.0), Vector3(45.0, 3.4, 21.0)],
	"parking": [Vector3(66.0, 6.0, -2.0), Vector3(80.0, 0.0, 5.0)],
	"ferry": [Vector3(186.0, 9.0, 34.0), Vector3(201.0, 1.0, 10.0)],  # the ferry at the south pier
	"cafe": [],  # inside the café, the shop, the clinic and the police desk
	"shop": [],
	"clinic": [],
	"police": [],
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
	await main.planets.go(Planets.ISLAND)
	if OS.get_environment("HOUR") != "":
		main.day_night.set_hour(float(OS.get_environment("HOUR")))
	elif OS.get_environment("NIGHT") != "":
		main.day_night.set_hour(22.0)
	else:
		main.day_night.set_hour(12.0)
	for _i in 60:
		await process_frame
	# No fog, so the aerial views reach across the island.
	for env_node: WorldEnvironment in main.find_children("*", "WorldEnvironment", true, false):
		env_node.environment.fog_enabled = false
		env_node.environment.volumetric_fog_enabled = false
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 2000.0
	cam.cull_mask = 0xFFFFF
	root.add_child(cam)
	cam.current = true
	var out := OS.get_environment("OUT")
	if out == "":
		out = OS.get_user_data_dir()
	var tag := OS.get_environment("TAG")
	if tag == "":
		tag = "town"
	var only := OS.get_environment("VIEWS").split(",", false)
	for view: String in VIEWS:
		if not only.is_empty() and not only.has(view):
			continue
		var spot: Array = VIEWS[view]
		if spot.is_empty():  # an interior: from just inside the door, looking at the counter
			var room := Interiors.info({"cafe": "shop:CAFE", "shop": "shop:PIXEL MART", "clinic": "lot:Hospital", "police": "lot:PoliceStation", "guild": "lot:Guild"}[view])
			var inside: Vector2 = room["inside"]
			var staff: Vector2 = room["staff"]
			spot = [Vector3(inside.x, Interiors.FLOOR_TOP + 1.6, inside.y), Vector3(staff.x, Interiors.FLOOR_TOP + 1.2, staff.y)]
		# Only people near you are shown: stand the player at the camera (out at
		# sea that's on the sea floor: no swimming, no underwater tint).
		main.player.water_level = -1000.0
		main.player.global_position = Vector3(spot[0].x, main.world.island.height_at(spot[0].x, spot[0].z) + 0.1, spot[0].z)
		main.player.velocity = Vector3.ZERO
		cam.look_at_from_position(spot[0], spot[1])
		for _i in 50:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%s.png" % [out, tag, view]
		root.get_viewport().get_texture().get_image().save_png(path)
		print("render_town: ", path)
	quit()
