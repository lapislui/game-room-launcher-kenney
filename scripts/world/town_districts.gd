class_name TownDistricts
extends RefCounted
## Builds the town that TownPlan lays out: the street grid with pavements and
## lane markings, every lot's Kenney building (CC0, City Kit Commercial /
## Industrial / Suburban) with its sign, the central park with its fountain
## and playground, the school's sports field, the harbour with its piers,
## crane, boats and lighthouse, street lamps and street trees. (The working
## traffic lights belong to TownTraffic.)
## A missing model leaves a plain box of the same size, so nothing goes missing.

const NIGHT_WINDOWS := "res://assets/models/kenney_city_commercial/Textures/windows_night.png"
const TREE_MODELS := ["res://assets/models/kenney_city_suburban/tree-large.glb", "res://assets/models/kenney_city_suburban/tree-small.glb"]
const ROAD_LIFT := 0.035  # streets sit this far over the ground, like Main Street
const PAVEMENT_LIFT := 0.07
const LAMP_SPACING := 28.0
## Houses and small props past this distance aren't drawn (towers and civic
## buildings always are, for the skyline).
const HOUSE_DRAW_DISTANCE := 260.0

var root: Node3D
var night_lights: Array[Node3D] = []
var _town: Town
var _island: Island
var _model_bounds := {}  # path -> AABB in the file


func build(town: Town, island: Island) -> void:
	_town = town
	_island = island
	root = Node3D.new()
	root.name = "Districts"
	town.root.add_child(root)
	_build_streets()
	for lot in TownPlan.lots():
		_build_lot(lot)
	_build_park()
	_build_sports_field()
	_build_harbour()
	_build_street_lamps()
	_build_street_trees()


# ---------------------------------------------------------------- streets

## Each street cut at its crossings: [from, to] pieces, and the crossing squares.
static func street_pieces() -> Dictionary:
	var hw := TownPlan.STREET_HALF_WIDTH
	var pieces: Array = []
	var squares: Array[Vector2] = []
	for street: Array in TownPlan.STREETS:
		var a: Vector2 = street[0]
		var b: Vector2 = street[1]
		var along_x := absf(b.x - a.x) > absf(b.y - a.y)
		var lo := minf(a.x, b.x) if along_x else minf(a.y, b.y)
		var hi := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
		var line := a.y if along_x else a.x
		var cuts: Array[float] = []
		for other: Array in TownPlan.STREETS:
			if other == street:
				continue
			var p: Variant = _crossing(street, other)
			if p != null:
				cuts.append((p as Vector2).x if along_x else (p as Vector2).y)
				if not squares.has(p):
					squares.append(p)
		# Main Street: straight east-west where streets meet it; its ribbon covers the crossing.
		for k in Island.ROAD.size() - 1:
			var ra: Vector2 = Island.ROAD[k]
			var rb: Vector2 = Island.ROAD[k + 1]
			if absf(ra.y - rb.y) > 0.01 or along_x:
				continue
			if line >= minf(ra.x, rb.x) - 0.01 and line <= maxf(ra.x, rb.x) + 0.01 and ra.y >= lo - 0.01 and ra.y <= hi + 0.01:
				cuts.append(ra.y)
		cuts.sort()
		var start := lo
		for c in cuts:
			if c - hw > start + 0.1:
				pieces.append([_point(along_x, line, start), _point(along_x, line, c - hw)])
			start = maxf(start, c + hw)
		if hi > start + 0.1:
			pieces.append([_point(along_x, line, start), _point(along_x, line, hi)])
	return {"pieces": pieces, "squares": squares}


static func _point(along_x: bool, line: float, t: float) -> Vector2:
	return Vector2(t, line) if along_x else Vector2(line, t)


## Where two streets cross or meet (one along x, one along z), or null.
static func _crossing(s1: Array, s2: Array) -> Variant:
	var h: Array = s1 if absf(s1[1].x - s1[0].x) > 0.01 else s2
	var v: Array = s2 if h == s1 else s1
	if absf(h[1].x - h[0].x) < 0.01 or absf(v[1].y - v[0].y) < 0.01:
		return null  # parallel
	var x: float = v[0].x
	var z: float = h[0].y
	var on_h := x >= minf(h[0].x, h[1].x) - 0.01 and x <= maxf(h[0].x, h[1].x) + 0.01
	var on_v := z >= minf(v[0].y, v[1].y) - 0.01 and z <= maxf(v[0].y, v[1].y) + 0.01
	if on_h and on_v:
		return Vector2(x, z)
	return null


func _build_streets() -> void:
	var cut := street_pieces()
	var hw := TownPlan.STREET_HALF_WIDTH
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walk := SurfaceTool.new()
	walk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dashes: Array[Transform3D] = []
	for piece: Array in cut["pieces"]:
		var a: Vector2 = piece[0]
		var b: Vector2 = piece[1]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		_quad(road, a + side * hw, b + side * hw, b - side * hw, a - side * hw, ROAD_LIFT)
		for s in [-1.0, 1.0]:
			var near: float = s * hw
			var far: float = s * (hw + TownPlan.PAVEMENT)
			_quad(walk, a + side * far, b + side * far, b + side * near, a + side * near, PAVEMENT_LIFT)
		var length := a.distance_to(b)
		var t := 2.0
		while t < length - 2.0:
			var p := a + dir * t
			dashes.append(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), Vector3(p.x, Island.FLAT + ROAD_LIFT + 0.01, p.y)))
			t += 4.0
	for c: Vector2 in cut["squares"]:
		_quad(road, c + Vector2(-hw, -hw), c + Vector2(hw, -hw), c + Vector2(hw, hw), c + Vector2(-hw, hw), ROAD_LIFT)
	var road_node := MeshInstance3D.new()
	road_node.name = "Streets"
	road_node.mesh = road.commit()
	road_node.material_override = Materials.surface("asphalt")
	road_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(road_node)
	var walk_node := MeshInstance3D.new()
	walk_node.name = "StreetPavements"
	walk_node.mesh = walk.commit()
	walk_node.material_override = Materials.surface("concrete")
	walk_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(walk_node)
	var dash := BoxMesh.new()
	dash.size = Vector3(0.14, 0.01, 1.6)
	dash.material = Build.material(Color(0.92, 0.9, 0.8), 0.6)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = dash
	multi.instance_count = dashes.size()
	for k in dashes.size():
		multi.set_instance_transform(k, dashes[k])
	var dash_node := MultiMeshInstance3D.new()
	dash_node.name = "StreetLines"
	dash_node.multimesh = multi
	dash_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dash_node)


## A flat quad (corners in order, either winding), facing up.
func _quad(st: SurfaceTool, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, lift: float) -> void:
	var y := Island.FLAT + lift
	var v := [Vector3(p0.x, y, p0.y), Vector3(p1.x, y, p1.y), Vector3(p2.x, y, p2.y), Vector3(p3.x, y, p3.y)]
	# Godot draws clockwise faces: wind clockwise seen from above.
	if ((v[1] - v[0]).cross(v[2] - v[0])).y > 0.0:
		v.reverse()
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.add_vertex(v[k])


# ---------------------------------------------------------------- lots

func _build_lot(lot: Dictionary) -> void:
	var face: Vector2 = lot["face"]
	var at: Vector2 = lot["at"]
	var body := StaticBody3D.new()
	body.name = lot["id"]
	body.position = Vector3(at.x, Island.FLAT, at.y)
	body.rotation.y = TownPlan.yaw_for(face)
	root.add_child(body)
	# In the body's own space the model is unturned: w along x, d along z.
	var local: Vector3 = TownPlan.SIZES[lot["key"]] * TownPlan.SCALE
	if not Interiors.has("lot:" + str(lot["id"])):  # those get walls and a room instead
		body.add_child(Build.box_shape(local, Vector3(0, local.y / 2.0, 0)))
	var model := fitted_model(lot["model"], TownPlan.SCALE)
	if model == null:
		body.add_child(Build.box_mesh(local, Materials.surface("town_concrete"), Vector3(0, local.y / 2.0, 0)))
	else:
		body.add_child(model)
		if lot["kind"] == "house" or lot["kind"] == "industrial" and local.y < 6.0:
			_draw_distance(model, HOUSE_DRAW_DISTANCE)
		if String(lot["model"]).contains("commercial") or Drawn.model_path(lot["model"]).begins_with(Drawn.MODELS):
			_night_windows(body, lot["model"])
	if not String(lot["sign"]).is_empty():
		var colour: Color = lot["colour"]
		var sign_label := Label3D.new()
		sign_label.text = lot["sign"]
		sign_label.font_size = 160 if lot["kind"] != "tower" else 220
		sign_label.pixel_size = 0.006
		sign_label.outline_size = 18
		sign_label.modulate = Color(colour.r * 1.3, colour.g * 1.3, colour.b * 1.3)
		sign_label.outline_modulate = Color(colour.r, colour.g, colour.b, 0.45)
		sign_label.shaded = false
		# The front is -z in the body's space; the label faces out of it.
		sign_label.position = Vector3(0, minf(4.4, local.y - 0.6), -local.z / 2.0 - 0.15)
		sign_label.rotation.y = PI
		body.add_child(sign_label)


## A Kenney model scaled, centred over the origin and standing on it; null
## (with a warning) if the file is missing.
func fitted_model(kenney_path: String, scale: float) -> Node3D:
	var path := Drawn.model_path(kenney_path)
	if not ResourceLoader.exists(path):
		push_warning("TownDistricts: %s is missing, using a box." % path)
		return null
	var scene := load(path) as PackedScene
	var model := scene.instantiate() as Node3D
	if not _model_bounds.has(path):
		# The drawn ones already stand in the middle; awnings reach out at the front.
		_model_bounds[path] = AABB() if path.begins_with(Drawn.MODELS) else Materials.mesh_bounds(model)
	var box: AABB = _model_bounds[path]
	var centre := box.get_center()
	model.scale = Vector3.ONE * scale
	model.position = Vector3(-centre.x, -box.position.y, -centre.z) * scale
	return model


func _draw_distance(node: Node, distance: float) -> void:
	for mesh: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		mesh.visibility_range_end = distance
		mesh.visibility_range_end_margin = 10.0


## A copy of a commercial building with only its windows lit, shown at night.
func _night_windows(body: Node3D, path: String) -> void:
	if not ResourceLoader.exists(NIGHT_WINDOWS):
		return
	var lit := fitted_model(path, TownPlan.SCALE)
	if lit == null:
		return
	lit.name = "NightWindows"
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_texture = load(Drawn.night_windows(Drawn.model_path(path), NIGHT_WINDOWS))
	glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for mesh: MeshInstance3D in lit.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = glow
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lit.visible = false
	body.add_child(lit)
	night_lights.append(lit)


# ---------------------------------------------------------------- park

func _build_park() -> void:
	var r := TownPlan.PARK
	var park := Node3D.new()
	park.name = "CentralPark"
	root.add_child(park)
	var centre := r.get_center()
	var y := Island.FLAT
	var grass := Build.box_mesh(Vector3(r.size.x, 0.04, r.size.y), Build.material(Color(0.33, 0.55, 0.24), 0.95), Vector3(centre.x, y + 0.02, centre.y))
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	park.add_child(grass)
	var path_mat := Materials.surface("concrete", Color(0.8, 0.76, 0.7))
	for along_x in [true, false]:
		var size := Vector3(r.size.x, 0.04, 2.4) if along_x else Vector3(2.4, 0.04, r.size.y)
		var path := Build.box_mesh(size, path_mat, Vector3(centre.x, y + 0.035, centre.y))
		path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		park.add_child(path)
	_fountain(park, Vector3(centre.x, y, centre.y))
	# Benches round the fountain, facing it, on the paths' corners.
	for k in 4:
		var angle := PI / 4.0 + k * PI / 2.0
		var spot := centre + Vector2.from_angle(angle) * 6.5
		var bench := _bench()
		bench.position = Vector3(spot.x, y + 0.04, spot.y)
		bench.rotation.y = Build.yaw_towards(bench.position, Vector3(centre.x, y, centre.y))
		park.add_child(bench, true)
	# Trees round the edge, leaving the path openings clear.
	var tree_count := 0
	for edge in 4:
		var from: Vector2 = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)][edge]
		var to: Vector2 = [Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position][edge]
		var length := from.distance_to(to)
		var t := 2.5
		while t < length - 2.0:
			var p := from.lerp(to, t / length)
			var inward := (centre - p).normalized() * 1.6
			p += Vector2(inward.x if absf(from.y - to.y) < 0.01 else 0.0, inward.y if absf(from.x - to.x) < 0.01 else 0.0)
			if absf(p.x - centre.x) > 3.0 and absf(p.y - centre.y) > 3.0:
				park.add_child(_tree(Vector3(p.x, y, p.y), tree_count), true)
				tree_count += 1
			t += 6.0
	_playground(park, Vector3(r.end.x - 7.0, y, r.position.y + 7.0))
	var park_sign := Label3D.new()
	park_sign.text = "CENTRAL PARK"
	park_sign.font_size = 96
	park_sign.pixel_size = 0.006
	park_sign.outline_size = 12
	park_sign.modulate = Color(0.75, 1.0, 0.7)
	park_sign.position = Vector3(centre.x, y + 2.6, r.end.y - 0.4)
	park.add_child(park_sign)


func _fountain(parent: Node3D, at: Vector3) -> void:
	var fountain := StaticBody3D.new()
	fountain.name = "Fountain"
	fountain.position = at
	parent.add_child(fountain)
	var stone := Materials.surface("concrete", Color(0.78, 0.76, 0.72))
	var water := Build.material(Color(0.25, 0.55, 0.75, 0.8), 0.05)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.emission_enabled = true
	water.emission = Color(0.1, 0.25, 0.35)
	fountain.add_child(Build.cylinder_mesh(3.2, 0.6, stone, Vector3(0, 0.3, 0)))
	fountain.add_child(Build.cylinder_shape(3.2, 0.6, Vector3(0, 0.3, 0)))
	fountain.add_child(Build.cylinder_mesh(2.9, 0.02, water, Vector3(0, 0.56, 0)))
	fountain.add_child(Build.cylinder_mesh(0.35, 1.6, stone, Vector3(0, 1.1, 0)))
	fountain.add_child(Build.cylinder_shape(0.35, 1.6, Vector3(0, 1.1, 0)))
	fountain.add_child(Build.cylinder_mesh(1.1, 0.25, stone, Vector3(0, 1.9, 0)))
	fountain.add_child(Build.cylinder_mesh(1.0, 0.02, water, Vector3(0, 2.03, 0)))
	# The spout's spray: a few falling drops of light.
	var spray := CPUParticles3D.new()
	spray.name = "Spray"
	spray.position = Vector3(0, 2.1, 0)
	spray.amount = 60
	spray.lifetime = 1.1
	spray.direction = Vector3.UP
	spray.spread = 18.0
	spray.initial_velocity_min = 2.6
	spray.initial_velocity_max = 3.2
	spray.gravity = Vector3(0, -6.0, 0)
	var drop := SphereMesh.new()
	drop.radius = 0.04
	drop.height = 0.08
	drop.material = water
	spray.mesh = drop
	fountain.add_child(spray)


func _playground(parent: Node3D, at: Vector3) -> void:
	var play := StaticBody3D.new()
	play.name = "Playground"
	play.position = at
	parent.add_child(play)
	var red := Build.material(Color(0.85, 0.2, 0.2), 0.6)
	var yellow := Build.material(Color(0.95, 0.8, 0.2), 0.6)
	var blue := Build.material(Color(0.2, 0.45, 0.9), 0.6)
	# Swings: a frame with two seats on chains.
	for x in [-1.6, 1.6]:
		play.add_child(Build.box_mesh(Vector3(0.12, 2.4, 0.12), red, Vector3(x, 1.2, 0)))
		play.add_child(Build.box_shape(Vector3(0.12, 2.4, 0.12), Vector3(x, 1.2, 0)))
	play.add_child(Build.box_mesh(Vector3(3.4, 0.12, 0.12), red, Vector3(0, 2.4, 0)))
	for x in [-0.7, 0.7]:
		for dx in [-0.2, 0.2]:
			play.add_child(Build.box_mesh(Vector3(0.02, 1.8, 0.02), Build.material(Color(0.6, 0.6, 0.6), 0.4, 0.8), Vector3(x + dx, 1.5, 0)))
		play.add_child(Build.box_mesh(Vector3(0.5, 0.05, 0.22), blue, Vector3(x, 0.6, 0)))
	# Slide: a platform with a ladder and a ramp down.
	var slide := Vector3(0, 0, -3.2)
	play.add_child(Build.box_mesh(Vector3(1.0, 0.1, 1.0), yellow, slide + Vector3(0, 1.4, 0)))
	for c in [Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
		play.add_child(Build.box_mesh(Vector3(0.08, 1.4, 0.08), red, slide + Vector3(c.x, 0.7, c.y)))
	play.add_child(Build.box_shape(Vector3(1.0, 1.45, 1.0), slide + Vector3(0, 0.72, 0)))
	var ramp := Build.box_mesh(Vector3(2.6, 0.06, 0.6), blue, slide + Vector3(1.55, 0.72, 0), Vector3(0, 0, -0.55))
	play.add_child(ramp)
	for step in 5:
		play.add_child(Build.box_mesh(Vector3(0.6, 0.05, 0.08), yellow, slide + Vector3(-0.75, 0.25 + step * 0.27, 0)))


func _bench() -> StaticBody3D:
	var look := Town.kenney_model(Town.BENCH_MODEL, Town.BENCH_SCALE)
	if look:
		look.position = Vector3(-0.58, 0, 0.24)
		return Build.model_body("ParkBench", look, Vector3(1.16, 0.45, 0.48))
	return Build.model_body("ParkBench", Materials.model("painted_wooden_bench"), Vector3(1.16, 0.45, 0.5))


## `slim`: trimmed narrow, for between a street and the house fronts.
func _tree(at: Vector3, variant: int, slim := false) -> StaticBody3D:
	var tree := StaticBody3D.new()
	tree.name = "Tree"
	tree.position = at
	tree.rotation.y = variant * 1.7
	var model := fitted_model(TREE_MODELS[variant % 2], TownPlan.SCALE)
	if model:
		if slim and Drawn.model_path(TREE_MODELS[0]) != TREE_MODELS[0]:
			model.scale *= Vector3(0.5, 0.82, 0.5) if variant % 2 == 0 else Vector3(0.66, 0.92, 0.66)
		tree.add_child(model)
		_draw_distance(model, HOUSE_DRAW_DISTANCE)
	else:
		tree.add_child(Build.cylinder_mesh(0.2, 2.0, Materials.surface("bark"), Vector3(0, 1.0, 0)))
		tree.add_child(Build.sphere_mesh(1.3, Materials.surface("leaves"), Vector3(0, 3.0, 0)))
	tree.add_child(Build.cylinder_shape(0.25, 2.5, Vector3(0, 1.25, 0)))
	return tree


# ---------------------------------------------------------------- school field

func _build_sports_field() -> void:
	var r := TownPlan.SPORTS_FIELD
	var field := StaticBody3D.new()
	field.name = "SportsField"
	root.add_child(field)
	var c := r.get_center()
	var y := Island.FLAT
	var turf := Build.box_mesh(Vector3(r.size.x, 0.04, r.size.y), Build.material(Color(0.2, 0.55, 0.22), 0.9), Vector3(c.x, y + 0.02, c.y))
	turf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.add_child(turf)
	var white := Build.material(Color(0.95, 0.95, 0.95), 0.7)
	var inset := 0.8
	var w := r.size.x - inset * 2.0
	var h := r.size.y - inset * 2.0
	for line in [[Vector3(w, 0.01, 0.1), Vector2(0, -h / 2.0)], [Vector3(w, 0.01, 0.1), Vector2(0, h / 2.0)],
			[Vector3(0.1, 0.01, h), Vector2(-w / 2.0, 0)], [Vector3(0.1, 0.01, h), Vector2(w / 2.0, 0)], [Vector3(0.1, 0.01, h), Vector2.ZERO]]:
		var at: Vector2 = line[1]
		field.add_child(Build.box_mesh(line[0], white, Vector3(c.x + at.x, y + 0.045, c.y + at.y)))
	for end in [-1.0, 1.0]:  # goals at both ends
		var gx: float = c.x + end * (w / 2.0)
		for dz in [-1.5, 1.5]:
			field.add_child(Build.box_mesh(Vector3(0.1, 2.0, 0.1), white, Vector3(gx, y + 1.0, c.y + dz)))
			field.add_child(Build.box_shape(Vector3(0.1, 2.0, 0.1), Vector3(gx, y + 1.0, c.y + dz)))
		field.add_child(Build.box_mesh(Vector3(0.1, 0.1, 3.1), white, Vector3(gx, y + 2.0, c.y)))


# ---------------------------------------------------------------- harbour

func _build_harbour() -> void:
	var harbour := Node3D.new()
	harbour.name = "Harbour"
	root.add_child(harbour)
	var q := TownPlan.QUAY
	var top := Island.FLAT + 0.1
	var concrete := Materials.surface("concrete", Color(0.72, 0.72, 0.74))
	var quay := Build.static_box_mat("Quay", Vector3(q.size.x, 2.0, q.size.y), Vector3(q.get_center().x, top - 1.0, q.get_center().y), concrete)
	harbour.add_child(quay)
	# Bollards along the quay edge.
	var iron := Build.material(Color(0.15, 0.15, 0.17), 0.5, 0.6)
	var bollards := StaticBody3D.new()
	bollards.name = "Bollards"
	harbour.add_child(bollards)
	var z := q.position.y + 2.0
	while z < q.end.y - 1.0:
		bollards.add_child(Build.cylinder_mesh(0.18, 0.6, iron, Vector3(q.end.x - 0.5, top + 0.3, z)))
		bollards.add_child(Build.cylinder_shape(0.18, 0.6, Vector3(q.end.x - 0.5, top + 0.3, z)))
		z += 7.0
	var wood := Materials.surface("fence_wood", Color(0.7, 0.6, 0.5))
	var post := Materials.surface("fence_wood", Color(0.4, 0.33, 0.28))
	for k in TownPlan.PIERS.size():
		var pz: float = TownPlan.PIERS[k]
		var x0 := q.end.x
		var pier := Build.static_box_mat("Pier%d" % k, Vector3(TownPlan.PIER_LENGTH, 0.25, TownPlan.PIER_WIDTH),
			Vector3(x0 + TownPlan.PIER_LENGTH / 2.0, top - 0.125, pz), wood)
		harbour.add_child(pier)
		# Posts down to the sea floor, wherever the ground is below the deck.
		var x := x0 + 2.0
		while x < x0 + TownPlan.PIER_LENGTH:
			for side in [-1.0, 1.0]:
				var px := x
				var pzz: float = pz + side * (TownPlan.PIER_WIDTH / 2.0 - 0.15)
				var floor_y := _island.height_at(px, pzz)
				var height := top - 0.25 - floor_y + 0.3
				if height > 0.4:
					pier.add_child(Build.cylinder_mesh(0.15, height, post, Vector3(px - pier.position.x, -0.125 - height / 2.0, pzz - pz)))
			x += 4.0
	# The lighthouse at the end of the north pier.
	_lighthouse(harbour, Vector3(q.end.x + TownPlan.PIER_LENGTH - 2.0, top, TownPlan.PIERS[0]))
	# A crane over the middle pier's root, and containers stacked on the quay.
	_crane(harbour, Vector3(q.get_center().x, top, TownPlan.PIERS[1]))
	var stack := 0
	for k in 3:
		for level in (2 if k != 1 else 1):
			var path := "res://assets/models/kenney_city_industrial/shipping-container-%s.glb" % "abc"[(k + level) % 3]
			var box := fitted_model(path, TownPlan.SCALE)
			if box == null:
				continue
			var size: Vector3 = TownPlan.SIZES["industrial/shipping-container-a"] * TownPlan.SCALE
			var container := Build.model_body("QuayContainer%d" % stack, box, size)
			container.position = Vector3(q.get_center().x, top + level * size.y, q.end.y - 5.0 - k * (size.z + 0.4))
			harbour.add_child(container, true)  # long side along the quay
			stack += 1
	# Boats moored beside the piers, riding at sea level.
	for k in 2:
		var bz: float = TownPlan.PIERS[k + 1] - TownPlan.PIER_WIDTH / 2.0 - 2.0
		_boat(harbour, Vector3(q.end.x + 16.0 + k * 8.0, Island.SEA_LEVEL, bz), [Color(0.9, 0.9, 0.95), Color(0.85, 0.3, 0.25)][k])


func _lighthouse(parent: Node3D, at: Vector3) -> void:
	var tower := StaticBody3D.new()
	tower.name = "Lighthouse"
	tower.position = at
	parent.add_child(tower)
	tower.add_child(Build.cylinder_mesh(1.6, 0.4, Materials.surface("concrete"), Vector3(0, 0.2, 0)))
	var white := Build.material(Color(0.95, 0.95, 0.95), 0.6)
	var red := Build.material(Color(0.8, 0.15, 0.15), 0.6)
	for band in 5:
		tower.add_child(Build.cylinder_mesh(1.0 - band * 0.06, 2.0, white if band % 2 == 0 else red, Vector3(0, 1.4 + band * 2.0, 0)))
	tower.add_child(Build.cylinder_shape(1.0, 10.0, Vector3(0, 5.4, 0)))
	var lamp_y := 10.9
	tower.add_child(Build.cylinder_mesh(0.9, 0.2, red, Vector3(0, lamp_y - 0.5, 0)))
	var off := Build.material(Color(0.9, 0.85, 0.6), 0.2)
	tower.add_child(Build.cylinder_mesh(0.6, 0.9, off, Vector3(0, lamp_y, 0)))
	var glow := Build.cylinder_mesh(0.61, 0.9, Build.glow_material(Color(1.0, 0.9, 0.55), 4.0), Vector3(0, lamp_y, 0))
	glow.visible = false
	tower.add_child(glow)
	night_lights.append(glow)
	tower.add_child(Build.cylinder_mesh(0.95, 0.6, red, Vector3(0, lamp_y + 0.75, 0)))
	var light := OmniLight3D.new()
	light.position = Vector3(0, lamp_y, 0)
	light.light_color = Color(1.0, 0.9, 0.6)
	light.light_energy = 3.0
	light.omni_range = 26.0
	light.light_cull_mask = DayNight.OUTSIDE
	light.visible = false
	tower.add_child(light)
	night_lights.append(light)


func _crane(parent: Node3D, at: Vector3) -> void:
	var crane := StaticBody3D.new()
	crane.name = "Crane"
	crane.position = at
	parent.add_child(crane)
	var yellow := Build.material(Color(0.95, 0.72, 0.1), 0.5, 0.3)
	var height := 12.0
	for c in [Vector2(-1.8, -1.8), Vector2(1.8, -1.8), Vector2(-1.8, 1.8), Vector2(1.8, 1.8)]:
		crane.add_child(Build.box_mesh(Vector3(0.4, height, 0.4), yellow, Vector3(c.x, height / 2.0, c.y)))
		crane.add_child(Build.box_shape(Vector3(0.4, height, 0.4), Vector3(c.x, height / 2.0, c.y)))
	crane.add_child(Build.box_mesh(Vector3(4.4, 1.2, 4.4), yellow, Vector3(0, height + 0.6, 0)))
	crane.add_child(Build.box_mesh(Vector3(2.0, 1.6, 2.0), Build.material(Color(0.2, 0.22, 0.25), 0.4), Vector3(0, height + 2.0, 0)))
	# The boom reaches out over the water (+x), the counterweight back over the quay.
	crane.add_child(Build.box_mesh(Vector3(20.0, 0.8, 0.8), yellow, Vector3(7.0, height + 1.6, 0)))
	crane.add_child(Build.box_mesh(Vector3(2.0, 1.4, 1.6), Materials.surface("concrete"), Vector3(-3.5, height + 1.1, 0)))
	crane.add_child(Build.box_mesh(Vector3(0.05, 6.0, 0.05), Build.material(Color(0.15, 0.15, 0.15), 0.4), Vector3(14.0, height - 1.8, 0)))
	crane.add_child(Build.box_mesh(Vector3(0.6, 0.5, 0.6), Build.material(Color(0.15, 0.15, 0.15), 0.4), Vector3(14.0, height - 5.0, 0)))


func _boat(parent: Node3D, at: Vector3, colour: Color) -> void:
	var boat := StaticBody3D.new()
	boat.name = "Boat"
	boat.position = at
	parent.add_child(boat)
	# A Watercraft Kit speedboat, long side along the pier (the kit's boats point +z).
	var path := "res://assets/models/kenney_watercraft/boat-speed-a.glb"
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene:
		var model := scene.instantiate() as Node3D
		model.scale = Vector3.ONE * 2.2
		model.position.y = -0.4 * 2.2 + 0.4
		model.rotation.y = PI / 2.0
		boat.add_child(model)
		boat.add_child(Build.box_shape(Vector3(3.4 * 2.2, 1.4 * 2.2, 1.7 * 2.2), Vector3(0, 0.7 * 2.2 - 0.48, 0)))
		return
	var hull := Build.material(colour, 0.6)
	boat.add_child(Build.box_mesh(Vector3(7.0, 1.4, 2.6), hull, Vector3(0, 0.4, 0)))
	boat.add_child(Build.box_mesh(Vector3(2.0, 1.4, 2.0), hull, Vector3(3.6, 0.4, 0), Vector3(0, PI / 4.0, 0)))
	boat.add_child(Build.box_mesh(Vector3(7.2, 0.15, 2.7), Build.material(Color(0.25, 0.2, 0.18), 0.7), Vector3(0, 1.15, 0)))
	boat.add_child(Build.box_mesh(Vector3(2.4, 1.6, 2.0), Build.material(Color(0.95, 0.95, 0.95), 0.5), Vector3(-1.0, 2.0, 0)))
	boat.add_child(Build.box_mesh(Vector3(2.45, 0.5, 2.05), Build.material(Color(0.1, 0.15, 0.2), 0.1), Vector3(-1.0, 2.3, 0)))
	boat.add_child(Build.box_shape(Vector3(8.5, 2.0, 2.7), Vector3(0.6, 0.7, 0)))


# ---------------------------------------------------------------- street furniture

## Lamps along every street, alternating sides, arms over the road.
func _build_street_lamps() -> void:
	var cut := street_pieces()
	var count := 0
	for piece: Array in cut["pieces"]:
		var a: Vector2 = piece[0]
		var b: Vector2 = piece[1]
		var length := a.distance_to(b)
		if length < 8.0:
			continue
		var dir := (b - a) / length
		var side := Vector2(-dir.y, dir.x)
		var t := minf(6.0, length / 2.0)
		while t <= length - 4.0:
			var road := a + dir * t
			var s := 1.0 if count % 2 == 0 else -1.0
			var p := road + side * s * (TownPlan.STREET_HALF_WIDTH + 1.0)
			if _clear_for_lamp(p):
				_town.street_lamp(Vector3(p.x, Island.FLAT + PAVEMENT_LIFT, p.y), road, count % 2 == 0, root)
				count += 1
			t += LAMP_SPACING


func _clear_for_lamp(p: Vector2) -> bool:
	if TownPlan.PARK.grow(0.5).has_point(p) or TownPlan.QUAY.has_point(p):
		return false
	for lot in TownPlan.lots():
		if TownPlan.lot_rect(lot).grow(0.4).has_point(p):
			return false
	return true


## Trees on the suburban pavements' garden side, between the houses' fronts and the street.
func _build_street_trees() -> void:
	var k := 0
	for p in street_tree_spots():
		root.add_child(_tree(Vector3(p.x, Island.FLAT, p.y), k, true), true)
		k += 1


## Where the street trees stand (the parking pads keep clear of them).
static func street_tree_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var cut := street_pieces()
	for piece: Array in cut["pieces"]:
		var a: Vector2 = piece[0]
		var b: Vector2 = piece[1]
		if a.y < 52.0 or absf(a.y - b.y) > 0.01:
			continue  # only the east-west streets in the suburbs
		var length := a.distance_to(b)
		var dir := (b - a) / length
		var t := 5.0
		while t < length - 5.0:
			for s in [-1.0, 1.0]:
				var p: Vector2 = a + dir * t + Vector2(0, s * (TownPlan.STREET_HALF_WIDTH + TownPlan.PAVEMENT + 0.9))
				if _clear_for_tree(p):
					out.append(p)
			t += 13.0
	return out


static func _clear_for_tree(p: Vector2) -> bool:
	if TownPlan.SPORTS_FIELD.grow(1.0).has_point(p) or p.distance_to(Island.CENTER) > TownPlan.LOT_RADIUS:
		return false
	for lot in TownPlan.lots():
		if TownPlan.lot_rect(lot).grow(1.2).has_point(p):
			return false
	return TownPlan.street_distance(p) > TownPlan.STREET_HALF_WIDTH + TownPlan.PAVEMENT
