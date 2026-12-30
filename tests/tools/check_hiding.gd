extends SceneTree
## Does anything you can see go missing with occlusion culling on? The same
## frozen moment from spots along every street, drawn without it and with it.
##   xvfb-run -a -s "-screen 0 480x270x24" godot --path . --rendering-driver opengl3 \
##     --resolution 480x270 --fixed-fps 60 --script res://tests/tools/check_hiding.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		main.set(file + "_path", "user://check_hiding_%s.json" % file)
	main.desktop_folder = "user://check_hiding_%d" % OS.get_process_id()
	main.show_main_menu = false
	main.load_save_on_start = false
	main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never the real API
	root.add_child(main)
	main.synvy.base_url = "http://127.0.0.1:1"
	await main.planets.go(Planets.ISLAND)
	main.day_night.paused = true
	main.day_night.hour = 11.0
	for i in 10:
		await physics_frame
	var cam := Camera3D.new()
	cam.far = 300.0
	main.add_child(cam)
	cam.make_current()
	main.hud.visible = false
	for node: Node in main.find_children("*", "CPUParticles3D", true, false):
		(node as CPUParticles3D).visible = false
	paused = true
	var bad := 0
	var before := 0
	var after := 0
	var shots := 0
	for street: Array in TownPlan.STREETS:
		var rect := TownPlan.street_rect(street)
		var along := rect.size.x > rect.size.y
		for t: float in [0.15, 0.5, 0.85]:
			var at := rect.get_center()
			if along:
				at.x = lerpf(rect.position.x, rect.end.x, t)
			else:
				at.y = lerpf(rect.position.y, rect.end.y, t)
			for turn in 4:
				cam.global_position = Vector3(at.x, main.world.island.height_at(at.x, at.y) + 1.7, at.y)
				cam.rotation = Vector3(0.05, turn * PI / 2.0 + 0.3, 0)
				var pictures: Array[Image] = []
				var drawn: Array[int] = []
				for hiding: bool in [false, true]:
					root.use_occlusion_culling = hiding
					RenderingServer.render_loop_enabled = true
					for i in 2:
						await process_frame
					await RenderingServer.frame_post_draw
					RenderingServer.render_loop_enabled = false
					pictures.append(root.get_texture().get_image())
					drawn.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
				before += drawn[0]
				after += drawn[1]
				shots += 1
				var off := _difference(pictures[0], pictures[1])
				if off > 0.001:
					bad += 1
					print("differs %.2f%% at %s turned %d" % [off * 100.0, at, turn])
					if OS.has_environment("OUT"):
						pictures[0].save_png("%s/hide%d_off.png" % [OS.get_environment("OUT"), bad])
						pictures[1].save_png("%s/hide%d_on.png" % [OS.get_environment("OUT"), bad])
	print("%d spots, %d differ. Draw calls %d without, %d with." % [shots, bad, before / shots, after / shots])
	quit(0 if bad == 0 else 1)


static func _difference(a: Image, b: Image) -> float:
	var count := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var one := a.get_pixel(x, y)
			var two := b.get_pixel(x, y)
			if absf(one.r - two.r) + absf(one.g - two.g) + absf(one.b - two.b) > 0.12:
				count += 1
	return float(count) / (a.get_width() * a.get_height() / 4.0)
