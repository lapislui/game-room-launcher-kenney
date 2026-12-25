extends SceneTree
## Renders the characters on their own, close up and in moves. From the project folder:
##   OUT=/some/folder WHO=you,synvy xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_outfits.gd
## SHOTS=face,front limits the views.

const SHOTS := {
	"face": ["stand", 0.0, Vector3(0.12, 1.68, -0.95), Vector3(0, 1.64, 0), 30.0],
	"side": ["stand", 0.0, Vector3(-0.85, 1.70, -0.35), Vector3(0, 1.64, 0), 32.0],
	"front": ["stand", 0.0, Vector3(0.5, 1.25, -3.0), Vector3(0, 0.95, 0), 38.0],
	"back": ["stand", 0.0, Vector3(-0.9, 1.4, 2.9), Vector3(0, 0.95, 0), 38.0],
	"run": ["walk", 6.5, Vector3(2.8, 1.1, -1.4), Vector3(0, 0.95, 0), 38.0],
	"cast": ["stand", 0.0, Vector3(1.0, 1.2, -2.8), Vector3(0, 1.0, 0), 38.0],
	"sit": ["sit", 0.0, Vector3(1.4, 1.2, -2.2), Vector3(0, 0.8, 0), 38.0],
	"fly": ["fly", 12.0, Vector3(2.6, 1.6, -2.0), Vector3(0, 1.0, 0), 38.0],
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.45, 0.60, 0.72)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.8, 0.95)
	world.environment.ambient_light_energy = 0.25
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 2.6, 0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := Build.box_mesh(Vector3(12, 0.1, 12), Build.material(Color(0.36, 0.5, 0.3)), Vector3(0, -0.05, 0))
	root.add_child(ground)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var only := OS.get_environment("SHOTS").split(",", false)
	for who in OS.get_environment("WHO").split(",", false):
		var look := HeroLook.create(who)
		root.add_child(look)
		look.set_shadow_only(false)
		look.set_extras(OS.get_environment("PLAIN").is_empty(), OS.get_environment("PLAIN").is_empty())
		look.travel = Vector2(0, -4)
		for label: String in SHOTS:
			if not only.is_empty() and not only.has(label):
				continue
			var spec: Array = SHOTS[label]
			camera.look_at_from_position(spec[2], spec[3])
			camera.fov = spec[4]
			if label == "cast":
				look.act("palm")
			for i in 30 if label != "cast" else 14:
				look.animate(1.0 / 60.0, spec[0], spec[1])
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), who, label])
		look.queue_free()
		await process_frame
	quit()
