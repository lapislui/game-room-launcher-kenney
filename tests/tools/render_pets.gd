extends SceneTree
## Renders the pets on their own, in each of their moves. From the project folder:
##   OUT=/some/folder WHO=dragon,fox xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_pets.gd
## SHOTS=face,stand limits the views. ICONS=1 makes the dial's pictures instead.

const SHOTS := {
	"face": ["stand", 0.0, 0.0], "stand": ["stand", 0.0, 0.0], "back": ["stand", 0.0, 0.0], "go": ["go", 5.0, 0.0], "fly": ["fly", 3.0, 0.0],
	"sit": ["sit", 0.0, 0.0], "sleep": ["sleep", 0.0, 0.0], "strike": ["stand", 0.0, 0.0],
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var icons := not OS.get_environment("ICONS").is_empty()
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.45, 0.60, 0.72)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.8, 0.95)
	world.environment.ambient_light_energy = 0.6
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 2.6, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	root.add_child(sun)
	if icons:
		root.transparent_bg = true
		world.environment.background_mode = Environment.BG_CLEAR_COLOR
		RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	else:
		root.add_child(Build.box_mesh(Vector3(16, 0.1, 16), Build.material(Color(0.36, 0.5, 0.3)), Vector3(0, -0.05, 0)))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var only := OS.get_environment("SHOTS").split(",", false)
	for who in OS.get_environment("WHO").split(",", false):
		var look := PetLook.create(who)
		root.add_child(look)
		var tall: float = PetLook.TALL[who]
		for label: String in ["face"] if icons else SHOTS.keys():
			if not icons and not only.is_empty() and not only.has(label):
				continue
			var spec: Array = SHOTS[label]
			for i in 40:
				if label == "strike" and i == 28:
					look.strike(0.6, who == "dragon")
				look.animate(1.0 / 60.0, spec[0], spec[1], spec[2])
				await process_frame
			var head: Vector3 = (look.skeleton.global_transform * look.skeleton.get_bone_global_pose(look.skeleton.find_bone("head"))).origin
			var wide := tall * (1.9 if who == "dragon" else 1.35)
			camera.fov = 36.0
			match label:
				"face":
					camera.look_at_from_position(head + Vector3(0.75, 0.12, -1.0).normalized() * tall * (1.25 if icons else 0.95), head + Vector3(0, 0.0, -0.09 * tall))
				"back":
					camera.look_at_from_position(Vector3(-1.0, 0.9, 1.3) * wide, Vector3(0, tall * 0.4, 0))
				_:
					camera.look_at_from_position(Vector3(1.25, 0.6, -1.15) * wide, Vector3(0, tall * 0.42, 0))
			await process_frame
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			if icons:
				picture = picture.get_region(Rect2i(280, 0, 720, 720))
				picture.resize(160, 160, Image.INTERPOLATE_LANCZOS)
				for y in 160:  # a soft round edge
					for x in 160:
						var dot := picture.get_pixel(x, y)
						dot.a *= smoothstep(80.0, 66.0, Vector2(x - 79.5, y - 79.5).length())
						picture.set_pixel(x, y, dot)
				picture.save_png("res://assets/models/pets/%s_icon.png" % who)
			else:
				picture.save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), who, label])
		look.queue_free()
		await process_frame
	quit()
