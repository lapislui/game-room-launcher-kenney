class_name MineKit
extends RefCounted
## The models of the Crystal Mine and the Guild's room (made by
## tools/town/mine.py). Their crystals, lamps and the golem's heart shine by
## themselves, through one picture they all share.

const FOLDER := "res://assets/models/drawn/mine/%s.glb"
const GLOW := "res://assets/models/drawn/mine_glow.png"

static var _lit := {}  # materials already given their glow


static func has(id: String) -> bool:
	return ResourceLoader.exists(FOLDER % id)


## A fresh copy, or an empty node (with a warning) if the file is missing.
static func model(id: String, size := 1.0) -> Node3D:
	if not has(id):
		push_warning("MineKit: %s is missing." % id)
		return Node3D.new()
	var out := (load(FOLDER % id) as PackedScene).instantiate() as Node3D
	out.scale = Vector3.ONE * size
	for part: MeshInstance3D in out.find_children("*", "MeshInstance3D", true, false):
		light_up(part)
	return out


static func light_up(node: MeshInstance3D) -> void:
	for i in node.mesh.get_surface_count():
		var mat := node.mesh.surface_get_material(i) as BaseMaterial3D
		if mat == null or _lit.has(mat.get_instance_id()) and mat.emission_enabled:
			continue
		_lit[mat.get_instance_id()] = true
		mat.emission_enabled = true
		mat.emission = Color.BLACK  # added to the picture
		mat.emission_texture = load(GLOW)
		mat.emission_energy_multiplier = 1.0
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST


## One mesh out of a model, for drawing many at once.
static func mesh(id: String) -> Mesh:
	var whole := model(id)
	var first := whole.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	var out: Mesh = first.mesh if first else null
	whole.free()
	return out
