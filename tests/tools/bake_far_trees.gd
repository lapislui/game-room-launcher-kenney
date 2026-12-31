extends SceneTree
## Makes the flat pictures of the far trees (assets/textures/far_trees/): each of
## Nature's six trees from four sides, unlit, drawn and lifelike. Run it again
## after changing a tree:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/tools/bake_far_trees.gd

const CELL := Vector2i(192, 256)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder := ProjectSettings.globalize_path("res://assets/textures/far_trees")
	DirAccess.make_dir_recursive_absolute(folder)
	var view := SubViewport.new()
	view.size = CELL * 2
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 60.0
	view.add_child(cam)
	var tree := MeshInstance3D.new()
	view.add_child(tree)
	for look: String in ["drawn", "real"]:
		var sheet := Image.create_empty(CELL.x * 4, CELL.y * 6, false, Image.FORMAT_RGBA8)
		var row := 0
		for kind: String in Nature.TREES:
			for spec: Array in Nature.MODELS[kind]:
				tree.mesh = Nature.real_tree(spec[0]) if look == "real" \
					else Nature._scaled_model_mesh(Drawn.model_path(Nature.TREE_DIR + "%s.glb" % spec[0]), spec[1], spec[2])
				for i in tree.mesh.get_surface_count():
					tree.set_surface_override_material(i, _unlit(tree.mesh.surface_get_material(i)))
				var size := Nature.far_size(tree.mesh)
				# Square metres into a cell of its own shape: the picture is stretched back in the game.
				cam.size = size.y
				cam.keep_aspect = Camera3D.KEEP_HEIGHT
				tree.scale = Vector3.ONE
				var squeeze := (float(CELL.x) / CELL.y) / (size.x / size.y)
				for side in 4:
					var turn := side * TAU / 4.0
					cam.position = Vector3(sin(turn) * 25.0, size.y / 2.0, cos(turn) * 25.0)
					cam.rotation = Vector3(0, turn, 0)
					# squeezed across the way the camera sees it
					tree.scale = Vector3(squeeze, 1, 1) if side % 2 == 0 else Vector3(1, 1, squeeze)
					for i in 4:
						await process_frame
					await RenderingServer.frame_post_draw
					var shot := view.get_texture().get_image()
					shot.convert(Image.FORMAT_RGBA8)
					shot.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
					sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(side * CELL.x, row * CELL.y))
				row += 1
		sheet.fix_alpha_edges()
		sheet.save_png(folder.path_join(look + ".png"))
		print("baked ", look)
	quit()


func _unlit(material: Material) -> Material:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if material is ShaderMaterial:
		mat.albedo_texture = (material as ShaderMaterial).get_shader_parameter("picture")
		var tint: Variant = (material as ShaderMaterial).get_shader_parameter("tint")
		if tint is Color:
			mat.albedo_color = tint
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.35
	elif material is BaseMaterial3D:
		var from := material as BaseMaterial3D
		mat.albedo_texture = from.albedo_texture
		mat.albedo_color = from.albedo_color
		mat.vertex_color_use_as_albedo = from.vertex_color_use_as_albedo
		mat.uv1_scale = from.uv1_scale
		mat.uv1_triplanar = from.uv1_triplanar
		mat.uv1_world_triplanar = from.uv1_world_triplanar
	return mat
