class_name Outfit
extends RefCounted
## A character's looks (assets/models/hero/<name>.glb, made by
## tools/hero/outfits.py) put on the hero's skeleton: its meshes, its face that
## blinks, and the extra bones that let a cloak or long hair swing.

const FOLDER := "res://assets/models/hero/%s.glb"
## Chains of bones that swing: stiffness, drag, how much they hang.
const SWING := {"cloak": [0.35, 0.45, 0.9], "hair": [0.9, 0.5, 0.5]}

static var _kept := {}  # scenes already loaded, so a costume you had on before comes straight back

var name := ""
var parts: Array[MeshInstance3D] = []
var _skeleton: Skeleton3D
var _springs: SpringBoneSimulator3D
var _face: ShaderMaterial
var _next_blink := 2.0


static func exists(outfit: String) -> bool:
	return ResourceLoader.exists(FOLDER % outfit)


## Starts reading one in the background, so putting it on doesn't hold the game up.
static func fetch(outfit: String) -> void:
	if not outfit.is_empty() and not _kept.has(outfit) and exists(outfit):
		ResourceLoader.load_threaded_request(FOLDER % outfit)


## Puts it on, or returns null if the model's missing or doesn't fit.
static func wear(outfit: String, skeleton: Skeleton3D, layers := 1) -> Outfit:
	if not exists(outfit):
		push_warning("Outfit: %s is missing." % outfit)
		return null
	return _put_on(outfit, skeleton, layers)


## A townsperson's, from its own file: no second ink line, as the ink pass
## draws them (a street full of people costs half as much).
static func wear_file(file: String, skeleton: Skeleton3D, layers := 1) -> Outfit:
	return _put_on(file, skeleton, layers)


static func _put_on(outfit: String, skeleton: Skeleton3D, layers: int) -> Outfit:
	var own_file := outfit.begins_with("res://")
	if not _kept.has(outfit):
		var path := outfit if own_file else FOLDER % outfit
		var waiting := ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
		_kept[outfit] = ResourceLoader.load_threaded_get(path) if waiting else load(path)
	var scene := _kept[outfit] as PackedScene
	var model := scene.instantiate() if scene else null
	var from := model.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D if model else null
	if from == null:
		push_warning("Outfit: couldn't load %s." % outfit)
		if model:
			model.free()
		return null
	var out := Outfit.new()
	out.name = outfit.get_file().get_basename() if own_file else outfit
	out._skeleton = skeleton
	var chains := {}
	for bone in from.get_bone_count():
		var id := from.get_bone_name(bone)
		if skeleton.find_bone(id) < 0:
			var added := skeleton.add_bone(id)
			skeleton.set_bone_parent(added, skeleton.find_bone(from.get_bone_name(from.get_bone_parent(bone))))
		var kind := id.get_slice("_", 0)
		if SWING.has(kind):
			var mine := skeleton.find_bone(id)
			var parent := skeleton.get_bone_parent(mine)
			# From the two whole rests, as the two files' bones needn't turn the same way.
			skeleton.set_bone_rest(mine, skeleton.get_bone_global_rest(parent).affine_inverse() * from.get_bone_global_rest(bone))
			skeleton.reset_bone_pose(mine)
			var chain := "%s_%s" % [kind, id.get_slice("_", 1)]
			chains[chain] = maxi(int(chains.get(chain, 0)), id.get_slice("_", 2).to_int())
	for mesh: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		mesh.get_parent().remove_child(mesh)
		mesh.owner = null
		skeleton.add_child(mesh)
		mesh.skeleton = NodePath("..")
		mesh.layers = layers
		mesh.extra_cull_margin = 0.6
		var made := out._material(mesh, not own_file)
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, made)
		out.parts.append(mesh)
	out._swing(chains)
	model.free()
	return out


func _material(mesh: MeshInstance3D, inked := true) -> ShaderMaterial:
	var toon := ShaderMaterial.new()
	toon.shader = load("res://shaders/toon.gdshader")
	if inked:
		var ink := ShaderMaterial.new()
		ink.shader = load("res://shaders/toon_ink.gdshader")
		toon.next_pass = ink
	var source := mesh.mesh.surface_get_material(0) as BaseMaterial3D
	var picture := source.albedo_texture if source else null
	if mesh.name == "Face":
		toon.set_shader_parameter("is_face", true)
		toon.set_shader_parameter("face", picture)
		_face = toon
	else:
		toon.set_shader_parameter("paint", picture)
	return toon


func _swing(chains: Dictionary) -> void:
	if chains.is_empty():
		return
	_springs = SpringBoneSimulator3D.new()
	_springs.name = "Swing"
	_skeleton.add_child(_springs)
	_springs.setting_count = chains.size()
	var i := 0
	for chain: String in chains:
		var how: Array = SWING[chain.get_slice("_", 0)]
		_springs.set_root_bone_name(i, chain + "_0")
		_springs.set_end_bone_name(i, "%s_%d" % [chain, chains[chain]])
		_springs.set_stiffness(i, how[0])
		_springs.set_drag(i, how[1])
		_springs.set_gravity(i, how[2])
		_springs.set_radius(i, 0.03)
		_springs.set_enable_all_child_collisions(i, true)
		i += 1
	for spec: Array in [["thigh_l", "calf_l", 0.10], ["thigh_r", "calf_r", 0.10], ["calf_l", "foot_l", 0.075], ["calf_r", "foot_r", 0.075], ["pelvis", "neck_01", 0.13]]:
		var from := _skeleton.get_bone_global_rest(_skeleton.find_bone(spec[0]))
		var to := _skeleton.get_bone_global_rest(_skeleton.find_bone(spec[1])).origin
		var shape := SpringBoneCollisionCapsule3D.new()
		_springs.add_child(shape)
		shape.bone_name = spec[0]
		shape.radius = spec[2]
		shape.height = from.origin.distance_to(to) + float(spec[2]) * 2.0
		var way := from.basis.inverse() * (to - from.origin)
		shape.position_offset = way / 2.0
		shape.rotation_offset = Quaternion(Vector3.UP, way.normalized())


## Shows or hides one of its pieces ("Glasses", "Headphones", "Cloak").
func show_part(part: String, on: bool) -> void:
	for mesh in parts:
		if mesh.name == part:
			mesh.visible = on


func has_part(part: String) -> bool:
	return parts.any(func(mesh: MeshInstance3D) -> bool: return mesh.name == part)


## Blinks now and then.
func animate(delta: float) -> void:
	_next_blink -= delta
	if _face:
		_face.set_shader_parameter("shut", 1.0 if _next_blink < 0.0 else 0.0)
	if _next_blink < -0.12:
		_next_blink = randf_range(1.8, 5.5)


func take_off() -> void:
	for mesh in parts:
		mesh.queue_free()
	parts.clear()
	if _springs:
		_springs.queue_free()
		_springs = null
