class_name Drawn
extends Node
## Makes the whole game look drawn, like you and Synvy: every material gets
## flat light with one hard step into shadow and no shine, and InkPass draws
## ink lines round things. Imported models are caught as they enter the tree,
## so nothing that builds the world has to know about it.

const EDGE := 0.07  # how soft the step into shadow is

static var _done := {}  # instance ids of materials already seen, so a model used 100 times costs once

const MODELS := "res://assets/models/drawn/"
## The drawn town's colours with only the window glass lit, for the night.
const NIGHT_WINDOWS := "res://assets/models/drawn/town_night.png"

var _waiting: Array[WeakRef] = []


func _enter_tree() -> void:
	name = "Drawn"
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is MeshInstance3D or node is MultiMeshInstance3D:
		_waiting.append(weakref(node))  # its material may be set just after it's added


func _process(_delta: float) -> void:
	if _waiting.is_empty():
		return
	var now := _waiting
	_waiting = []
	for ref in now:
		var node := ref.get_ref() as GeometryInstance3D
		if node:
			draw_node(node)


## The drawn model that stands in for a Kenney one (tools/town/ makes them, to
## the same size), or the Kenney one when there's none.
static func model_path(path: String) -> String:
	var drawn := MODELS + path.trim_prefix("res://assets/models/")
	return drawn if ResourceLoader.exists(drawn) else path


## The lit-windows picture that fits a building's model.
static func night_windows(path: String, kenney: String) -> String:
	return NIGHT_WINDOWS if path.begins_with(MODELS) else kenney


## Flattens every material on one mesh.
static func draw_node(node: GeometryInstance3D) -> void:
	flat(node.material_override)
	var mesh: Mesh = null
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		mesh = instance.mesh
		for i in instance.get_surface_override_material_count():
			flat(instance.get_surface_override_material(i))
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh:
		mesh = (node as MultiMeshInstance3D).multimesh.mesh
	if mesh:
		for i in mesh.get_surface_count():
			flat(mesh.surface_get_material(i))


## Changes a standard material in place to the drawn look. Its colour,
## picture, glow and see-through stay as they are.
static func flat(material: Material) -> void:
	var mat := material as BaseMaterial3D
	if mat == null or mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	var id := mat.get_instance_id()
	if _done.has(id) and mat.diffuse_mode == BaseMaterial3D.DIFFUSE_TOON:
		return
	_done[id] = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = EDGE
	mat.roughness_texture = null
	mat.metallic = 0.0
	mat.metallic_specular = 0.0
	mat.metallic_texture = null
	mat.normal_enabled = false
	mat.normal_texture = null
	mat.ao_enabled = false
	mat.ao_texture = null
	mat.clearcoat_enabled = false
	mat.rim_enabled = false
