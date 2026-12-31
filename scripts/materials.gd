class_name Materials
extends RefCounted
## Drawn surface materials: one painted picture each, made by
## tools/paint/paint.py (assets/textures/painted/<name>.png). A set with no
## painting falls back to its Poly Haven photo (CC0, assets/textures/<name>/).
## Materials use triplanar mapping in the mesh's own space, so a texture
## tiles at a real-world size on boxes of any size, and moving parts (drawers,
## doors) carry their texture with them instead of sliding through it.

const PAINTED := "res://assets/textures/painted/%s.png"
const TEXTURE_DIR := "res://assets/textures/%s/%s.jpg"

# Named surfaces used around the rooms: texture set, tint, tile size in metres,
# and optionally a roughness multiplier (below 1 = glossier) and normal strength.
const SURFACES := {
	"game_floor": ["laminate_floor_02", Color(0.8, 0.66, 0.56), 2.0, 0.42],  # waxed: catches the neon
	"game_wall": ["stucco_grey", Color(0.42, 0.42, 0.48), 1.4, 1.0, 1.8],  # trowelled stucco
	"game_accent_wall": ["dark_brick_wall", Color(1.0, 0.82, 0.78), 1.6, 1.0, 1.4],
	"game_ceiling": ["beige_wall_001", Color(0.16, 0.15, 0.18), 2.0],
	"black_wood": ["flamed_black_veneer", Color(1.0, 1.0, 1.0), 0.9],
	"shelf_wood": ["smoked_walnut_veneer", Color(1.0, 0.95, 0.92), 0.8],
	"leather": ["brown_leather", Color(0.5, 0.45, 0.45), 0.5],
	"metal": ["metal_plate", Color(0.32, 0.32, 0.36), 0.6],
	"bedroom_floor": ["herringbone_parquet", Color(0.82, 0.68, 0.58), 2.0, 0.8],
	"bedroom_wall": ["plastered_wall_04", Color(0.6, 0.54, 0.72), 1.6, 1.0, 1.2],
	"bedroom_ceiling": ["beige_wall_001", Color(0.2, 0.18, 0.22), 2.0],
	"furniture_wood": ["dark_wood", Color(1.0, 1.0, 1.0), 0.9],
	"drawer_wood": ["dark_wood", Color(1.15, 1.08, 1.0), 0.9],
	"linen": ["rough_linen", Color(0.95, 0.95, 0.97), 0.5],
	"blanket": ["knitted_fleece", Color(0.45, 0.55, 0.85), 0.5],
	"velvet": ["velour_velvet", Color(1.0, 1.0, 1.0), 0.6],
	"bedroom_rug": ["wool_boucle", Color(1.0, 0.95, 0.88), 0.8],
	# Outside
	"siding": ["white_planks_clean", Color(0.9, 0.9, 0.92), 1.6],
	"siding_dark": ["white_planks_clean", Color(0.22, 0.22, 0.26), 1.6],
	"roof": ["concrete_pavement", Color(0.45, 0.45, 0.48), 3.0],
	"concrete": ["concrete_pavement", Color(0.85, 0.85, 0.85), 2.5],
	"asphalt": ["asphalt_02", Color(0.75, 0.75, 0.78), 4.0],
	"fence_wood": ["brown_planks_05", Color(0.9, 0.82, 0.75), 1.2],
	"bark": ["bark_brown_02", Color(0.85, 0.8, 0.75), 1.0],
	"leaves": ["forest_leaves_02", Color(0.55, 0.85, 0.45), 1.5],
	"pine_needles": ["forest_leaves_02", Color(0.3, 0.55, 0.35), 1.2],
	"town_brick": ["brick_wall_10", Color(1.0, 0.92, 0.88), 2.0],
	"town_concrete": ["concrete_tile_facade", Color(0.95, 0.95, 0.98), 3.0],
	"town_plaster": ["plastered_wall_04", Color(1.0, 0.86, 0.68), 2.0],
	"roof_tiles": ["grey_roof_tiles", Color(0.8, 0.78, 0.8), 2.0],
}

static var _cache := {}


## Lets go of the materials nothing uses any more (the island's, once it's gone).
static func drop_unused() -> void:
	Drawn.drop_unused()
	for key: String in _cache.keys():
		var mat: Variant = _cache[key]
		if mat is RefCounted and (mat as RefCounted).get_reference_count() <= 2:  # the cache, and mat here
			_cache.erase(key)



## A named surface from SURFACES, optionally re-tinted (velvet takes any colour).
static func surface(surface_name: String, tint_override := Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var spec: Array = SURFACES[surface_name]
	var tint: Color = spec[1] if tint_override.a == 0.0 else tint_override
	var rough: float = spec[3] if spec.size() > 3 else 1.0
	var bump: float = spec[4] if spec.size() > 4 else 1.0
	return textured(spec[0], tint, spec[2], rough, bump)


## The painted picture for a texture set, or its photo.
static func picture(texture_set: String) -> Texture2D:
	var painted := PAINTED % texture_set
	return load(painted if ResourceLoader.exists(painted) else TEXTURE_DIR % [texture_set, "albedo"])


## A picture from the set, tinted, tiling
## every `tile_metres`. Shared: the same arguments return the same material.
static func textured(texture_set: String, tint := Color.WHITE, tile_metres := 1.0, rough := 1.0, bump := 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [texture_set, tint.to_html(), tile_metres]
	if _cache.has(key):
		return _cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = picture(texture_set)
	mat.albedo_color = tint
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE / tile_metres
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Drawn.flat(mat)
	(mat.get_meta("drawn_was") as Dictionary)["photo"] = [texture_set, rough, bump]
	if Realism.on:
		Realism.dress(mat, mat.get_meta("drawn_was"))
	_cache[key] = mat
	return mat


## Poly Haven models drawn as a Kenney Furniture Kit piece (CC0) instead:
## [Kenney file, turn (radians) before fitting]. The Kenney piece is stretched
## to exactly the Poly Haven model's box, so seats, collision and anything
## standing on it stay where they were. The Poly Haven model is the fallback.
const KENNEY_SWAPS := {
	"sofa_02": ["loungeSofa", 0.0],
	"modern_coffee_table_01": ["tableCoffee", PI / 2.0],  # Kenney's is long along x
	"potted_plant_01": ["pottedPlant", 0.0],
	"potted_plant_02": ["plantSmall2", 0.0],
	"potted_plant_04": ["plantSmall1", 0.0],
	"cardboard_box_01": ["cardboardBoxClosed", 0.0],
	"ceiling_fan": ["ceilingFan", 0.0],
	"boombox": ["radio", 0.0],
	"painted_wooden_bench": ["bench", 0.0],
}
const KENNEY_FURNITURE := "res://assets/models/kenney_furniture/%s.glb"
const KENNEY_FOOD := "res://assets/models/kenney_food/%s.glb"

static var _poly_haven_bounds := {}  # model name -> AABB


## A CC0 model by its Poly Haven name (real-world metres): the Poly Haven glTF
## from assets/models/<name>/, or its Kenney stand-in (KENNEY_SWAPS).
static func model(model_name: String, scale := 1.0) -> Node3D:
	var node := _kenney_swap(model_name)
	if node == null:
		node = poly_haven_model(model_name)
	else:  # High shows the scanned one it stands in for
		node = TwoLooks.new(node, poly_haven_model.bind(model_name))
	node.name = model_name.to_pascal_case()
	node.scale = Vector3.ONE * scale
	return node


static func poly_haven_model(model_name: String) -> Node3D:
	var scene: PackedScene = load("res://assets/models/%s/%s_1k.gltf" % [model_name, model_name])
	return scene.instantiate() as Node3D


## The Kenney piece for model_name, fitted into the Poly Haven model's box;
## null if there's no swap or its file is missing.
static func _kenney_swap(model_name: String) -> Node3D:
	if not KENNEY_SWAPS.has(model_name):
		return null
	var spec: Array = KENNEY_SWAPS[model_name]
	if not ResourceLoader.exists(KENNEY_FURNITURE % spec[0]):
		push_warning("Materials: %s is missing, using Poly Haven's %s." % [KENNEY_FURNITURE % spec[0], model_name])
		return null
	if not _poly_haven_bounds.has(model_name):
		var original := poly_haven_model(model_name)
		_poly_haven_bounds[model_name] = mesh_bounds(original)
		original.free()
	return kenney_furniture(spec[0], _poly_haven_bounds[model_name], spec[1])


## A Kenney Furniture Kit piece (CC0) turned by yaw, then stretched to fill
## `box` exactly (in the returned node's space). With keep_proportions it is
## scaled evenly to box's height instead, centred on the box's footprint.
## Null (with a warning) if the file is missing, so callers keep their own
## build as the fallback.
static func kenney_furniture(piece_name: String, box: AABB, yaw := 0.0, keep_proportions := false) -> Node3D:
	return kenney_model(KENNEY_FURNITURE % piece_name, box, yaw, keep_proportions)


## kenney_furniture for a model from any kit, by its res:// path.
static func kenney_model(path: String, box: AABB, yaw := 0.0, keep_proportions := false) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("Materials: %s is missing, using the built-in look." % path)
		return null
	# holder (placed by the caller) > fit (stretch, move) > turned (yaw) > piece
	var piece := (load(path) as PackedScene).instantiate() as Node3D
	var turned := Node3D.new()
	turned.rotation.y = yaw
	turned.add_child(piece)
	var own: AABB = Transform3D(Basis(Vector3.UP, yaw)) * mesh_bounds(piece)
	var stretch := box.size / own.size
	var offset := box.position
	if keep_proportions:
		stretch = Vector3.ONE * (box.size.y / own.size.y)
		offset += Vector3(box.size.x - own.size.x * stretch.x, 0, box.size.z - own.size.z * stretch.z) / 2.0
	var fit := Node3D.new()
	fit.scale = stretch
	fit.position = offset - own.position * stretch
	fit.add_child(turned)
	var holder := Node3D.new()
	holder.add_child(fit)
	return holder


## Recolours a Kenney piece by material name (the kits name them: "wood",
## "carpet", "metal", ...). Names in `glowing` also emit their colour, at glow_energy.
static func kenney_colours(node: Node, colours: Dictionary, glowing: Array[String] = [], glow_energy := 1.0) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		for i in mesh_node.mesh.get_surface_count():
			var source := mesh_node.get_active_material(i) as BaseMaterial3D
			if source and colours.has(source.resource_name):
				var copy := source.duplicate() as BaseMaterial3D
				copy.albedo_color = colours[source.resource_name]
				if source.resource_name in glowing:
					copy.emission_enabled = true
					copy.emission = copy.albedo_color
					copy.emission_energy_multiplier = glow_energy
				mesh_node.set_surface_override_material(i, copy)
	for child in node.get_children():
		kenney_colours(child, colours, glowing, glow_energy)


## Every mesh under root, as one box in root's space.
static func mesh_bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var xform := Transform3D()
		var node: Node = mesh
		while node != root:
			xform = (node as Node3D).transform * xform
			node = node.get_parent()
		var part := xform * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


## Recolours a model (multiplies every surface's albedo), e.g. brown leather to black.
## emission scales any glowing parts (a lamp's bulb).
static func tint_model(node: Node, tint: Color, emission := 1.0) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		for i in mesh_node.mesh.get_surface_count():
			var source := mesh_node.get_active_material(i) as BaseMaterial3D
			if source:
				var copy := source.duplicate() as BaseMaterial3D
				copy.albedo_color = source.albedo_color * tint
				copy.emission_energy_multiplier = source.emission_energy_multiplier * emission
				mesh_node.set_surface_override_material(i, copy)
	for child in node.get_children():
		tint_model(child, tint, emission)


## Stops a model casting shadows (for things hanging right next to a light).
static func no_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		no_shadows(child)
