extends SceneTree
## The lifelike trees in a row over the grass, with their far pictures behind
## (no island, so it's quick):
##   OUT=/some/folder xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method forward_plus --script res://tests/tools/look_at_trees.gd


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Realism.on = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -50, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	ground.mesh = plane
	ground.material_override = Build.material(Color(0.2, 0.3, 0.12))
	root.add_child(ground)
	var nature := Nature.new()
	var x := -9.0
	for kind: String in Nature.TREES:
		nature._drawn_meshes[kind] = []
		for k in 3:
			var mesh := nature.mesh_for(kind, k)
			var tree := MeshInstance3D.new()
			tree.mesh = mesh
			tree.position = Vector3(x, 0, 0)
			root.add_child(tree)
			var far := MeshInstance3D.new()
			far.mesh = Nature._far_quad()
			far.material_override = nature._far_material(kind, k)
			far.position = Vector3(x * 1.5, 0, -9)
			far.custom_aabb = mesh.get_aabb()
			root.add_child(far)
			x += 3.6
	var bush := MeshInstance3D.new()
	bush.mesh = Nature.real_tree("bush")
	bush.position = Vector3(1.0, 0, 8.5)
	bush.scale = Vector3.ONE * 2.6
	root.add_child(bush)
	var cam := Camera3D.new()
	cam.fov = 60.0
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 3.0, 13), Vector3(0, 3.0, 0))
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join("trees.png"))
	nature.free()
	quit()
