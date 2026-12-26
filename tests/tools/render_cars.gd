extends SceneTree
## The drawn cars, side by side. From the project folder:
##   OUT=/some/folder xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_cars.gd

const CARS := ["sedan-sports", "sedan", "hatchback-sports", "suv", "suv-luxury", "taxi", "van", "delivery", "truck", "police"]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.55, 0.78, 0.92)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.80, 0.84, 1.0)
	world.environment.ambient_light_energy = 0.52
	world.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	root.add_child(world)
	root.add_child(Drawn.new())
	root.add_child(InkPass.new())
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.light_energy = 0.62
	sun.shadow_enabled = true
	root.add_child(sun)
	root.add_child(Build.box_mesh(Vector3(60, 0.1, 60), Build.material(Color(0.42, 0.42, 0.48)), Vector3(0, -0.05, 0)))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 26.0
	camera.make_current()
	for i in CARS.size():
		var model := TownTraffic.car_model(TownTraffic.MODEL_DIR + CARS[i] + ".glb")
		root.add_child(model)
		model.position = Vector3((i % 5 - 2) * 3.3, 0, -6.5 if i >= 5 else 0.0)
		model.rotation.y = 0.55
	for shot: Array in [["front", Vector3(0, 7.5, 26), Vector3(0, 0.2, -2.5)], ["yours", Vector3(-3.6, 1.7, 6.8), Vector3(-6.6, 0.55, 0)], ["behind", Vector3(-9.5, 1.9, -7.0), Vector3(-6.6, 0.55, 0)], ["taxis", Vector3(-4.0, 1.7, 0.5), Vector3(-5.4, 0.6, -6.5)]]:
		camera.look_at_from_position(shot[1], shot[2])
		if shot[0] == "taxis":
			for i in 5:
				root.get_child(root.get_child_count() - 10 + i).visible = false
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join("%s.png" % shot[0]))
	quit()
