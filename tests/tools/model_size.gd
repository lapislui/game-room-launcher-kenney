extends SceneTree
## Prints each model's box as Godot imports it, and every mesh part's box
## (to find a piece's facing and parts to hide). Copy the .glb into the
## project and import first. From the project folder:
##   MODELS=res://assets/models/kenney_furniture/bedDouble.glb,res://... \
##     godot --headless --path . --script res://tests/tools/model_size.gd


func _init() -> void:
	for path in OS.get_environment("MODELS").split(",", false):
		var scene := load(path) as PackedScene
		if scene == null:
			push_error("model_size: can't load %s (imported?)" % path)
			continue
		var node := scene.instantiate() as Node3D
		print(path.get_file(), "  all ", Materials.mesh_bounds(node))
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var materials: Array[String] = []
			for i in mesh.mesh.get_surface_count():
				var mat := mesh.get_active_material(i)
				materials.append(mat.resource_name if mat else "-")
			print("    ", mesh.name, " ", _bounds_in(node, mesh), " ", materials)
		node.free()
	quit()


func _bounds_in(root_node: Node3D, mesh: MeshInstance3D) -> AABB:
	var xform := Transform3D()
	var node: Node = mesh
	while node != root_node:
		xform = (node as Node3D).transform * xform
		node = node.get_parent()
	return xform * mesh.get_aabb()
