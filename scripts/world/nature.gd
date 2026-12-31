class_name Nature
extends Node3D
## Trees, rocks, bushes and ferns scattered over the island: Kenney Nature
## Kit models (CC0) or the drawn ones that stand in for them (tools/town/wild.py),
## three of each kind. If those files are missing, trees
## are built here instead and rocks, shrubs and ferns are Poly Haven models. Everything is drawn with MultiMeshes in 60 m
## chunks, so the island costs a few draw calls per chunk, and far chunks are
## skipped entirely. Graphics modes thin the instances out and pull the draw
## distance in (set_quality).

const CHUNK := 60.0
const TREE_SPACING := 4.5  # candidate grid for trees; noise decides which grow
const TREE_DIR := "res://assets/models/kenney_nature_kit/"
## Kenney's mint and teal palette, swapped for greens and browns that sit
## with the photo-textured grass. Empty this to keep Kenney's own colours.
const RECOLOUR := {
	"leafsGreen": Color(0.33, 0.56, 0.2),
	"leafsDark": Color(0.17, 0.38, 0.19),
	"woodBark": Color(0.45, 0.31, 0.2),
	"woodBarkDark": Color(0.33, 0.23, 0.15),
	"stone": Color(0.42, 0.42, 0.4),
	"grass": Color(0.3, 0.5, 0.19),
}
## Kenney models per kind: [file, size, fit]. They're toy-sized in the files,
## so each is baked to `size` metres, measured along `fit`: "y" tall, "z" long
## or "w" across (wider of x and z), before the per-instance size. Rocks,
## shrubs and ferns use the sizes of the Poly Haven models they replace, so
## the per-instance sizes below mean the same thing for either.
const MODELS := {
	"broadleaf": [["tree_oak", 5.2, "y"], ["tree_default", 5.6, "y"], ["tree_detailed", 5.0, "y"]],
	"pine": [["tree_pineTallA", 6.2, "y"], ["tree_pineTallB", 7.0, "y"], ["tree_pineRoundA", 5.4, "y"]],
	"rock": [["stone_largeA", 0.32, "z"], ["stone_largeB", 0.32, "z"], ["stone_largeC", 0.32, "z"]],
	"shrub": [["plant_bush", 0.4, "y"], ["plant_bushLarge", 0.4, "y"], ["plant_bushDetailed", 0.4, "y"]],
	"fern": [["grass_large", 0.95, "w"], ["grass_leafsLarge", 0.95, "w"], ["plant_bushSmall", 0.95, "w"]],
}

const TREES := ["broadleaf", "pine"]
## Pictures of the six trees from four sides, drawn and lifelike.
const FAR_PICTURE := "res://assets/textures/far_trees/%s.png"

static var _tree_cache := {}  # tree -> Mesh (lifelike)

var _far_materials := {}
var _chunks := {}  # Vector2i -> Node3D
var _multimeshes: Array[MultiMeshInstance3D] = []
var _instance_totals := {}  # MultiMeshInstance3D -> full instance count
var _island: Island
var _drawn_meshes := {}  # kind -> [variant -> Mesh]
var _real_meshes := {}  # the same for High, once it's been on
var _far: Array[MultiMeshInstance3D] = []  # the trees far off, as flat pictures


func build(island: Island) -> void:
	name = "Nature"
	_island = island
	# kind -> its meshes (variants); each variant gets its own MultiMeshes.
	var kinds := {
		"broadleaf": _kenney_meshes("broadleaf", _broadleaf_mesh),
		"pine": _kenney_meshes("pine", _pine_mesh),
		"rock": _kenney_meshes("rock", _model_mesh.bind("rock_07")),
		"shrub": _kenney_meshes("shrub", _model_mesh.bind("shrub_03")),
		"fern": _kenney_meshes("fern", _model_mesh.bind("fern_02")),
	}
	_drawn_meshes = kinds
	var spots := {}  # kind -> [variant -> {chunk: [Transform3D]}]
	for kind in kinds:
		spots[kind] = []
		for variant in kinds[kind].size():
			spots[kind].append({})
	# Its own generator, so the variants don't move where things grow.
	var pick := RandomNumberGenerator.new()
	pick.seed = 7
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var forest := FastNoiseLite.new()
	forest.seed = 11
	forest.frequency = 0.02
	# Half-widths of each model, so nothing grows inside something else.
	var radii := {}  # kind -> [variant -> metres at size 1]
	for kind: String in kinds:
		radii[kind] = []
		for mesh: Mesh in kinds[kind]:
			var box := mesh.get_aabb()
			radii[kind].append(maxf(box.size.x, box.size.z) / 2.0)
	var placed := {}  # Vector2i (8 m cell) -> [[Vector2, radius, kind]]
	var x := Island.ORIGIN.x
	while x < Island.ORIGIN.x + Island.SIZE:
		var z := Island.ORIGIN.y
		while z < Island.ORIGIN.y + Island.SIZE:
			var px := x + rng.randf_range(-2.5, 2.5)
			var pz := z + rng.randf_range(-2.5, 2.5)
			z += TREE_SPACING
			if island.is_built_or_beach(px, pz) or _slope(px, pz) > 0.55:
				continue
			var y := island.height_at(px, pz)
			var density := forest.get_noise_2d(px, pz)  # -1..1: woods where high
			var roll := rng.randf()
			var yaw := rng.randf_range(0.0, TAU)
			var kind := ""
			var size := 1.0
			if density > -0.15 and roll < 0.8:
				kind = "pine" if (y > 6.0 or roll < 0.35) else "broadleaf"
				size = rng.randf_range(0.8, 1.35)
			elif roll < 0.12:
				kind = "broadleaf"
				size = rng.randf_range(0.8, 1.2)
			elif roll < 0.2:
				kind = "rock"
				size = rng.randf_range(5.0, 11.0)
			elif roll < 0.42:
				kind = "shrub"
				size = rng.randf_range(2.6, 4.0)
			elif roll < 0.55 and density > -0.2:
				kind = "fern"
				size = rng.randf_range(0.9, 1.4)
			if kind.is_empty():
				continue
			var sink := 0.02 * size if kind == "rock" else 0.05  # rocks settle in a little
			var xform := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(px, y - sink, pz))
			var key := Vector2i(floori(px / CHUNK), floori(pz / CHUNK))
			var variant := pick.randi_range(0, kinds[kind].size() - 1) if kinds[kind].size() > 1 else 0
			var radius: float = radii[kind][variant] * size
			if _crowded(placed, Vector2(px, pz), radius, kind):
				continue
			_place(placed, Vector2(px, pz), radius, kind)
			var bucket: Dictionary = spots[kind][variant]
			if not bucket.has(key):
				bucket[key] = []
			bucket[key].append(xform)
		x += TREE_SPACING

	var collision := StaticBody3D.new()
	collision.name = "TreeTrunks"
	add_child(collision)
	for kind in kinds:
		for variant in kinds[kind].size():
			_add_multimeshes(kind, variant, kinds[kind][variant], spots[kind][variant], collision)
	set_quality("battery")


## How close two things may grow, as a share of their radii added up. Ferns
## are low and fill gaps (only rocks keep them off); crowns may touch a little.
static func min_gap(kind_a: String, kind_b: String) -> float:
	if kind_a == "fern" or kind_b == "fern":
		return 0.9 if (kind_a == "rock" or kind_b == "rock") else 0.0
	var trees := ["broadleaf", "pine"]
	if kind_a in trees and kind_b in trees:
		return 0.8
	return 0.95


static func _crowded(placed: Dictionary, p: Vector2, radius: float, kind: String) -> bool:
	var cell := Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for other: Array in placed.get(cell + Vector2i(dx, dz), []):
				var gap := min_gap(kind, other[2])
				if gap > 0.0 and p.distance_to(other[0]) < (radius + float(other[1])) * gap:
					return true
	return false


static func _place(placed: Dictionary, p: Vector2, radius: float, kind: String) -> void:
	var cell := Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))
	if not placed.has(cell):
		placed[cell] = []
	placed[cell].append([p, radius, kind])


func _add_multimeshes(kind: String, variant: int, mesh: Mesh, bucket: Dictionary, collision: StaticBody3D) -> void:
	for key: Vector2i in bucket:
		var list: Array = bucket[key]
		list.shuffle()  # so "show the first N" thins evenly
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = list.size()
		for k in list.size():
			multimesh.set_instance_transform(k, list[k])
			if kind in ["broadleaf", "pine"]:
				var t: Transform3D = list[k]
				collision.add_child(Build.cylinder_shape(0.25 * t.basis.get_scale().x, 3.0, t.origin + Vector3(0, 1.5, 0)))
			elif kind == "rock":  # a box round the rock, turned with it
				var t: Transform3D = list[k]
				var box := mesh.get_aabb()
				var shape := Build.box_shape(box.size * t.basis.get_scale() * Vector3(0.85, 1.0, 0.85))
				shape.transform = Transform3D(t.basis.orthonormalized(), t.origin + t.basis * box.get_center())
				collision.add_child(shape)
		var node := MultiMeshInstance3D.new()
		node.name = "%s_%d_%d_%d" % [kind, key.x, key.y, variant]
		node.multimesh = multimesh
		node.set_meta("kind", kind)
		_chunk(key).add_child(node)
		node.set_meta("variant", variant)
		node.set_meta("places", list)  # (a MultiMesh forgets them with no screen: tests)
		_multimeshes.append(node)
		_instance_totals[node] = list.size()
		if kind in TREES:
			_add_far(node, kind, variant, list)


## The same trees again, flat, for beyond where the real ones stop.
func _add_far(near: MultiMeshInstance3D, kind: String, variant: int, places: Array) -> void:
	if not ResourceLoader.exists(FAR_PICTURE % "drawn"):
		return
	var flat := MultiMesh.new()  # (a duplicate loses its places)
	flat.transform_format = MultiMesh.TRANSFORM_3D
	flat.mesh = _far_quad()
	flat.instance_count = places.size()
	for k in places.size():
		flat.set_instance_transform(k, places[k])
	var node := MultiMeshInstance3D.new()
	node.name = "Far" + near.name
	node.multimesh = flat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = near.get_aabb().grow(1.0)
	node.set_meta("kind", "far")
	node.set_meta("near", near)
	node.set_meta("places", places)
	node.set_meta("look", [kind, variant])
	near.get_parent().add_child(node)
	_far.append(node)


static func _far_quad() -> QuadMesh:
	var quad := QuadMesh.new()  # the shader stands it up and turns it to you
	quad.size = Vector2.ONE
	return quad


## The far picture of one tree, drawn or lifelike. Its row and size are as
## tests/tools/bake_far_trees.gd made it.
func _far_material(kind: String, variant: int) -> ShaderMaterial:
	var look := "real" if Realism.on else "drawn"
	var key := "%s %s %d" % [look, kind, variant]
	if not _far_materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/far_tree_real.gdshader" if Realism.on else "res://shaders/far_tree.gdshader")
		mat.set_shader_parameter("picture", Realism.with_mipmaps(FAR_PICTURE % look))
		mat.set_shader_parameter("row", float(TREES.find(kind) * 3 + variant))
		mat.set_shader_parameter("size", far_size(mesh_for(kind, variant)))
		_far_materials[key] = mat
	return _far_materials[key]


## The metres a picture of this tree covers: across (from any side) and up.
static func far_size(mesh: Mesh) -> Vector2:
	var box := mesh.get_aabb()
	var half := maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))
	return Vector2(half * 2.0, box.end.y) * 1.04


## What a kind looks like now: lifelike on High, drawn otherwise.
func mesh_for(kind: String, variant: int) -> Mesh:
	if not Realism.on:
		return _drawn_meshes[kind][variant]
	if not _real_meshes.has(kind):
		_real_meshes[kind] = real_meshes(kind)
	var real: Array = _real_meshes[kind]
	return real[variant % real.size()] if not real.is_empty() else _drawn_meshes[kind][variant]


## The lifelike meshes for a kind: trees from tools/nature/trees.py, the rest
## scanned (Poly Haven, CC0). Empty if they're missing.
static func real_meshes(kind: String) -> Array:
	if kind == "shrub":
		var bush := real_tree("bush")
		return [bush] if bush else []
	if kind not in TREES:
		var scanned := _model_mesh({"rock": "rock_07", "fern": "fern_02"}[kind])
		return [_lighter(scanned, 2600)]
	var out := []
	for spec: Array in MODELS[kind]:
		var mesh := real_tree(spec[0])
		if mesh:
			out.append(mesh)
	return out


## The mesh with its simpler self (made on import, for far off) as its nearest
## one, where it has more than `most` triangles: there are hundreds of each.
static func _lighter(mesh: Mesh, most: int) -> Mesh:
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var lods := {}
		var info := RenderingServer.mesh_get_surface(mesh.get_rid(), i)
		var wide := (info["vertex_count"] as int) > 65536
		for lod: Dictionary in info.get("lods", []):  # finest first
			var data: PackedByteArray = lod["index_data"]
			var index := PackedInt32Array()
			if wide:
				index = data.to_int32_array()
			else:
				for k in range(0, data.size(), 2):
					index.append(data.decode_u16(k))
			if (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3.0 > most:
				arrays[Mesh.ARRAY_INDEX] = index
			else:
				lods[float(lod["edge_length"])] = index
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		out.surface_set_material(i, mesh.surface_get_material(i))
	return out


## One lifelike tree, with its bark and leaves on; null if there's none by that name.
static func real_tree(tree: String) -> Mesh:
	var path := "res://assets/models/real/trees/%s.glb" % tree
	if not ResourceLoader.exists(path):
		return null
	if not _tree_cache.has(tree):
		var scene := (load(path) as PackedScene).instantiate()
		var mesh := (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate() as ArrayMesh
		scene.free()
		for i in mesh.get_surface_count():
			var part := mesh.surface_get_material(i).resource_name
			var mat: Material = _leaves(part) if part != "bark" else null
			mesh.surface_set_material(i, mat if mat else Materials.surface("bark") as Material)
		_tree_cache[tree] = mesh
	return _tree_cache[tree]


## A lifelike tree as a node, grown to fill `box`.
static func tree_node(tree: String, box: AABB) -> Node3D:
	var mesh := real_tree(tree)
	if mesh == null:
		return null
	var node := MeshInstance3D.new()
	node.mesh = mesh
	return TwoLooks.fit(node, box)


static func _leaves(part: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/leaves_real.gdshader")
	mat.set_shader_parameter("picture", Realism.with_mipmaps("res://assets/textures/leaves_%s/albedo.png" % part))
	if part == "needle":
		mat.set_shader_parameter("tint", Color(0.74, 0.78, 0.74))
		mat.set_shader_parameter("cut", 0.5)
		mat.set_shader_parameter("fuller", 0.07)
	mat.set_shader_parameter("relief", Realism.with_mipmaps("res://assets/textures/leaves_%s/normal.png" % part))
	return mat


## density: share of instances drawn; distance: how far chunks are drawn.
func set_quality(mode: String) -> void:
	var density: float = {"battery": 0.55, "balanced": 0.85, "high": 1.0}.get(mode, 0.55)
	# Trees are real this near, and flat pictures from there to the fog.
	var distance: float = {"battery": 90.0, "balanced": 150.0, "high": 170.0}.get(mode, 90.0)
	var end: float = {"battery": 170.0, "balanced": 300.0, "high": 500.0}.get(mode, 170.0) + CHUNK
	var small_distance: float = {"battery": 35.0, "balanced": 60.0, "high": 90.0}.get(mode, 35.0)
	for node in _multimeshes:
		var kind: String = node.get_meta("kind")
		var small := kind in ["shrub", "fern"]
		var mesh := mesh_for(kind, node.get_meta("variant"))
		if node.multimesh.mesh != mesh:
			node.multimesh.mesh = mesh
			Drawn.draw_node(node)
		node.multimesh.visible_instance_count = int(ceil(_instance_totals[node] * density))
		node.visibility_range_end = small_distance if small else distance
		node.visibility_range_end_margin = 10.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		var shadows := mode != "battery" and not small
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for node in _far:
		var look: Array = node.get_meta("look")
		node.material_override = _far_material(look[0], look[1])
		node.multimesh.visible_instance_count = (node.get_meta("near") as MultiMeshInstance3D).multimesh.visible_instance_count
		node.visibility_range_begin = distance
		node.visibility_range_begin_margin = 10.0
		node.visibility_range_end = end
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func instance_count(kind: String) -> int:
	var total := 0
	for node in _multimeshes:
		if node.get_meta("kind") == kind:
			total += node.multimesh.instance_count
	return total


func _chunk(key: Vector2i) -> Node3D:
	if not _chunks.has(key):
		var node := Node3D.new()
		node.name = "Chunk_%d_%d" % [key.x, key.y]
		add_child(node)
		_chunks[key] = node
	return _chunks[key]


func _slope(x: float, z: float) -> float:
	var dx := _island.height_at(x + 1.0, z) - _island.height_at(x - 1.0, z)
	var dz := _island.height_at(x, z + 1.0) - _island.height_at(x, z - 1.0)
	return Vector2(dx, dz).length() / 2.0


# ---------------------------------------------------------------- meshes

## Kenney's flat colours come in marked fully metallic, which mirrors the sky
## and turns the leaves blue: a matte copy, recoloured (RECOLOUR).
static func _matte(source: Material) -> Material:
	var mat := source as BaseMaterial3D
	if mat == null:
		return source
	var copy := mat.duplicate() as BaseMaterial3D
	copy.metallic = 0.0
	copy.roughness = 0.9
	if RECOLOUR.has(mat.resource_name):
		copy.albedo_color = RECOLOUR[mat.resource_name]
	return copy


## The Kenney models for a kind, scaled (MODELS). Any that's missing is left
## out; if none load, fallback's mesh (built-in tree or Poly Haven model) is used.
static func _kenney_meshes(kind: String, fallback: Callable) -> Array:
	var meshes := []
	for spec: Array in MODELS[kind]:
		var path := Drawn.model_path(TREE_DIR + "%s.glb" % spec[0])
		if not ResourceLoader.exists(path):
			push_warning("Nature: %s is missing." % path)
			continue
		var mesh := _scaled_model_mesh(path, spec[1], spec[2])
		if mesh:
			meshes.append(mesh)
	if meshes.is_empty():
		meshes.append(fallback.call())
	return meshes


## The model's mesh, baked at a scale that makes it `length` metres along
## `fit` (see MODELS), standing on y = 0. Keeps the model's own materials.
static func _scaled_model_mesh(path: String, length: float, fit: String) -> Mesh:
	var scene := load(path) as PackedScene
	var root := scene.instantiate() if scene else null
	if root == null:
		push_warning("Nature: couldn't load %s." % path)
		return null
	var found := root.find_children("*", "MeshInstance3D", true, false)
	if found.is_empty():
		root.free()
		return null
	var source := found[0] as MeshInstance3D
	var box := source.get_aabb()
	var span: float = {"y": box.size.y, "z": box.size.z}.get(fit, maxf(box.size.x, box.size.z))
	var size := length / span
	var xform := Transform3D(Basis().scaled(Vector3.ONE * size), Vector3(0, -box.position.y * size, 0))
	# A few faces carry Kenney's plain white "_defaultMat": they get the main colour.
	var main: Material = null
	for i in source.mesh.get_surface_count():
		var candidate := source.mesh.surface_get_material(i)
		if candidate and candidate.resource_name != "_defaultMat":
			main = candidate
			break
	var mesh := ArrayMesh.new()
	for i in source.mesh.get_surface_count():
		var tool := SurfaceTool.new()
		tool.append_from(source.mesh, i, xform)
		var mat := source.mesh.surface_get_material(i)
		if main and (mat == null or mat.resource_name == "_defaultMat"):
			mat = main
		tool.set_material(_matte(mat))
		tool.commit(mesh)
	root.free()
	return mesh


## A rounded deciduous tree: trunk and three leafy blobs.
func _broadleaf_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.22
	trunk.height = 3.0
	trunk.radial_segments = 7
	trunk.rings = 1
	_append(mesh, [[trunk, Transform3D(Basis(), Vector3(0, 1.5, 0))]], Materials.surface("bark"))
	var blobs := []
	for spec in [[Vector3(0, 3.6, 0), 1.7], [Vector3(0.8, 3.1, 0.3), 1.2], [Vector3(-0.6, 3.2, -0.5), 1.25], [Vector3(0.1, 4.5, -0.1), 1.1]]:
		var blob := SphereMesh.new()
		blob.radius = spec[1]
		blob.height = spec[1] * 1.7
		blob.radial_segments = 9
		blob.rings = 5
		blobs.append([blob, Transform3D(Basis(), spec[0])])
	_append(mesh, blobs, Materials.surface("leaves"))
	return mesh


## A fir: trunk and three stacked cones.
func _pine_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.08
	trunk.bottom_radius = 0.2
	trunk.height = 2.2
	trunk.radial_segments = 6
	trunk.rings = 1
	_append(mesh, [[trunk, Transform3D(Basis(), Vector3(0, 1.1, 0))]], Materials.surface("bark"))
	var cones := []
	for spec in [[1.7, 2.6, 2.4], [1.3, 2.3, 3.8], [0.9, 2.0, 5.1]]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = spec[0]
		cone.height = spec[1]
		cone.radial_segments = 8
		cone.rings = 1
		cones.append([cone, Transform3D(Basis(), Vector3(0, spec[2], 0))])
	_append(mesh, cones, Materials.surface("pine_needles"))
	return mesh


## Adds the primitives, moved into place, as one surface with one material.
static func _append(mesh: ArrayMesh, parts: Array, mat: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		var primitive: PrimitiveMesh = part[0]
		var arrays := primitive.get_mesh_arrays()
		var piece := ArrayMesh.new()
		piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		tool.append_from(piece, 0, part[1])
	tool.set_material(mat)
	tool.commit(mesh)


## The first mesh inside a Poly Haven model (its materials come with it).
static func _model_mesh(model_name: String) -> Mesh:
	var node := Materials.poly_haven_model(model_name)
	var found := node.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else BoxMesh.new()
	node.free()
	return mesh
