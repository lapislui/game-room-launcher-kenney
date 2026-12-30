class_name Drawn
extends Node
## Makes the whole game look drawn, like you and Synvy: every material gets
## flat light with one hard step into shadow and no shine, and InkPass draws
## ink lines round things. Imported models are caught as they enter the tree,
## so nothing that builds the world has to know about it.

const EDGE := 0.07  # how soft the step into shadow is

static var _known: Array[WeakRef] = []  # every material met, so the look can change while you play
## What Drawn takes off a material and Realism puts back.
const KEPT := ["roughness", "roughness_texture", "metallic", "metallic_texture", "normal_enabled", "normal_texture",
	"ao_enabled", "ao_texture", "clearcoat_enabled", "rim_enabled"]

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
	var scale := node.global_basis.get_scale().x if node.is_inside_tree() else 1.0
	flat(node.material_override, scale)
	var mesh: Mesh = null
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		mesh = instance.mesh
		for i in instance.get_surface_override_material_count():
			flat(instance.get_surface_override_material(i), scale)
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh:
		mesh = (node as MultiMeshInstance3D).multimesh.mesh
	if mesh:
		for i in mesh.get_surface_count():
			flat(mesh.surface_get_material(i), scale)


## Changes a standard material in place to the drawn look. Its colour,
## picture, glow and see-through stay as they are.
static func flat(material: Material, scale := 1.0) -> void:
	if material is ShaderMaterial:
		if not material.has_meta("drawn_known"):
			material.set_meta("drawn_known", true)
			_known.append(weakref(material))
		Realism.swap(material as ShaderMaterial)
		return
	var mat := material as BaseMaterial3D
	if mat == null or mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	var was: Dictionary = mat.get_meta("drawn_was", {})
	if was.get("id", 0) == mat.get_instance_id():
		return
	if was.is_empty():
		was = _put_away(mat)
		was["scale"] = scale
	else:  # a copy of one we know
		was = was.duplicate()
	was["id"] = mat.get_instance_id()
	mat.set_meta("drawn_was", was)
	_known.append(weakref(mat))
	_draw(mat, was)


## What a material came with. Pictures by where they are, not held on to: on
## battery saver they'd only fill the memory.
static func _put_away(mat: BaseMaterial3D) -> Dictionary:
	var was := {}
	for key: String in KEPT:
		var value: Variant = mat.get(key)
		if value is Texture2D and not (value as Texture2D).resource_path.is_empty() and not (value as Texture2D).resource_path.contains("::"):
			value = (value as Texture2D).resource_path
		was[key] = value
	return was


static func _draw(mat: BaseMaterial3D, was: Dictionary) -> void:
	if Realism.on:
		Realism.dress(mat, was)
		return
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


## Everything met so far, over again: the graphics setting changed between
## drawn and lifelike.
static func redo_all() -> void:
	var still: Array[WeakRef] = []
	for ref in _known:
		var mat: Variant = ref.get_ref()
		if mat == null:
			continue
		still.append(ref)
		if mat is ShaderMaterial:
			Realism.swap(mat as ShaderMaterial)
			continue
		var was: Dictionary = (mat as BaseMaterial3D).get_meta("drawn_was")
		if not Realism.on:
			Realism.undress(mat as BaseMaterial3D, was)
		_draw(mat as BaseMaterial3D, was)
	_known = still


## Forgets the materials that are gone (the island's, once you leave it).
static func drop_unused() -> void:
	_known = _known.filter(func(ref: WeakRef) -> bool: return ref.get_ref() != null)
