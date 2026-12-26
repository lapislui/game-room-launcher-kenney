extends SceneTree
## The drawn cars, side by side. From the project folder:
##   OUT=/some/folder xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_cars.gd

const CARS := ["sedan-sports", "sedan", "hatchback-sports", "suv", "suv-luxury", "taxi", "van", "delivery", "truck", "police",
	"ambulance", "firetruck", "garbage-truck", "delivery-flat"]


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
		model.position = Vector3((i % 5 - 2) * 3.3, 0, -6.5 * (i / 5))
		model.rotation.y = 0.55
	for i in range(8, CARS.size()):  # the working ones again, from behind
		var model := TownTraffic.car_model(TownTraffic.MODEL_DIR + CARS[i] + ".glb")
		root.add_child(model)
		model.position = Vector3((i - 10.5) * 3.3, 0, 30.0)
		model.rotation.y = 0.55 + PI
	for k in 2:
		var bus := TownBus.build_model()
		root.add_child(bus)
		bus.position = Vector3(-4.5 + k * 9.0, 0, 50.0)
		bus.rotation.y = 0.8 if k == 0 else PI + 0.8
	for shot: Array in [["all", Vector3(0, 8.5, 25), Vector3(0, 0.2, -5.0)], ["yours", Vector3(-3.6, 1.7, 6.8), Vector3(-6.6, 0.55, 0)], ["work", Vector3(0, 3.4, 5.5), Vector3(0, 0.6, -13.0)], ["back", Vector3(0, 5.0, 48.0), Vector3(0, 0.8, 30.0)], ["bus", Vector3(0, 4.6, 71.0), Vector3(0, 1.2, 50.0)]]:
		camera.look_at_from_position(shot[1], shot[2])
		for i in root.get_child_count():
			var child := root.get_child(i) as Node3D
			if child and child.name.begins_with("Model"):
				child.visible = shot[0] != "work" or child.position.z < -10.0
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join("%s.png" % shot[0]))
	quit()
