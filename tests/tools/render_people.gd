extends SceneTree
## Everyone in town in rows, to check their looks. From the project folder:
##   OUT=/some/folder [WHO=Asha,Tom] [POSE=sit_read] [CLOSE=1] xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_people.gd


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.55, 0.78, 0.92)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.80, 0.84, 1.0)
	world.environment.ambient_light_energy = 0.52
	world.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	root.add_child(world)
	root.add_child(InkPass.new())
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 2.7, 0)
	sun.light_energy = 0.62
	root.add_child(sun)
	var who := Array(OS.get_environment("WHO").split(",", false))
	if who.is_empty():
		who = Residents.PEOPLE.map(func(p: Array) -> String: return p[0])
	var close := OS.get_environment("CLOSE") != ""
	var pose := OS.get_environment("POSE") if OS.get_environment("POSE") != "" else "stand"
	var each := 5 if close else 10
	var looks: Array[PersonLook] = []
	for i in who.size():
		var look := PersonLook.create(who[i])
		root.add_child(look)
		look.position = Vector3((i % each - (each - 1) / 2.0) * (0.42 if close else 0.8) * -1.0, 0, 0)
		look.rotation.y = 0.12
		if pose == "sit_read":
			look.hold("book")
		looks.append(look)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 22.0
	camera.make_current()
	for row in ceili(who.size() / float(each)):
		for i in looks.size():
			looks[i].visible = i / each == row
		camera.look_at_from_position(Vector3(0, 1.62 if close else 1.3, -3.4 if close else -11.5), Vector3(0, 1.58 if close else 0.92, 0))
		for i in 12:
			for look in looks:
				look.animate(1.0 / 60.0, pose, 1.3 if pose == "walk" else 0.0)
			await process_frame
		RenderingServer.render_loop_enabled = true
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join("%s_%d.png" % ["close" if close else pose, row]))
		RenderingServer.render_loop_enabled = false
	quit()
