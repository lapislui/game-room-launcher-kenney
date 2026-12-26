extends SceneTree
## Audits the built world for props that sit inside each other: every
## collision box of a static or rigid body against every other body's, plus
## bodies whose collision is far off from what you see. Headless is fine:
##   godot --headless --path . --script res://tests/tools/overlap_audit.gd
## MIN_OVERLAP (metres, default 0.05): how deep two boxes must overlap on every
## axis to count. Prints one line per problem; exits 1 if there are any.
## Uses its own user:// files, never your save.

## Structure: walls, floors, ground. Two structures may meet; a prop poking
## into one is reported.
const STRUCTURE_NAMES := ["CaveRock", "Terrain", "Sea", "Boundary", "Floor", "Wall", "Ceiling", "Roof", "Road", "Pavement",
	"Ground", "Plot", "Lawn", "Path", "Driveway", "Stair", "Step", "Fence", "Trim", "Frame",
	"GarageBack", "GarageWest", "GarageEast", "GarageFront", "SportsField", "Quay", "Pier", "Dome"]
## Single-mesh models whose crown or arm overhangs a slim collider on purpose.
const OVERHANG_NAMES := ["Lamp", "Tree", "Crane", "Lighthouse", "TrafficLight"]
## People sit on benches and walk about: not props.


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.library_path = "user://audit_library.json"
	main.settings_path = "user://audit_settings.json"
	main.save_path = "user://audit_save.json"
	main.planner_path = "user://audit_planner.json"
	main.show_main_menu = false
	main.load_save_on_start = false
	main.cover_api_url = "http://127.0.0.1:1/api/v2"
	root.add_child(main)
	main.synvy.base_url = "http://127.0.0.1:1"
	for _i in 30:
		await process_frame
	if OS.get_environment("PLANET") != "moon":
		await main.planets.go(Planets.MINE if OS.get_environment("PLANET") == "mine" else Planets.ISLAND)
	for gate: WorldGate in main.find_children("*", "WorldGate", true, false):
		gate.set_physics_process(false)
		gate._swirl.rotation.z = 0.0  # its square picture is widest half-turned
	var min_overlap := float(OS.get_environment("MIN_OVERLAP")) if OS.get_environment("MIN_OVERLAP") != "" else 0.05
	var problems := audit(main, min_overlap)
	for line in problems:
		print(line)
	print("overlap_audit: %d problem(s)" % problems.size())
	quit(1 if problems.size() > 0 else 0)


## On the planet you're not on: hidden and out of the physics world.
static func _parked(body: Node) -> bool:
	return not (body as Node3D).can_process()


static func ignored(body: Node) -> bool:
	if body is CharacterBody3D or _has_person(body):
		return true  # a person
	if body.is_in_group("traffic"):
		return true  # a car driving past: it keeps its distance by itself
	if body.is_in_group("boats"):
		return true  # out at sea, or the ferry with its gangway resting on the pier
	return false


static func is_structure(body: Node) -> bool:
	if body is StaticBody3D and _is_flat_slab(body):
		return true  # pavements and pads: things stand on them
	var path := String(body.get_path())
	for word: String in STRUCTURE_NAMES:
		if path.contains(word):
			return true
	return false


## Every problem found under `root`, as text lines.
static func audit(scene_root: Node, min_overlap := 0.05) -> Array[String]:
	var problems: Array[String] = []
	var boxes: Array = []  # [body, AABB]
	var visuals: Array = []  # [body, AABB] of what you see
	for body: CollisionObject3D in scene_root.find_children("*", "CollisionObject3D", true, false):
		if not (body is StaticBody3D or body is RigidBody3D) or ignored(body) or not body.is_visible_in_tree() and _parked(body):
			continue
		if body is RigidBody3D and (body as RigidBody3D).freeze and body.get("locked"):
			continue  # held in something (a case in the console)
		var shapes := shape_boxes(body)
		for box: AABB in shapes:
			boxes.append([body, box])
		var look := visual_box(body)
		if not is_structure(body) and not body.has_meta("hollow"):  # a walk-in building's shell: its room is inside
			for part in visual_parts(body):
				# What you see near the ground, pulled in 10% so touching isn't overlapping.
				var low := _clip_height(part, look.position.y, look.position.y + 2.0)
				if low.size.y > 0.05:
					var inset := 0.1 * minf(low.size.x, low.size.z)  # sideways only: thin parts keep their height
					visuals.append([body, AABB(low.position + Vector3(inset, 0, inset), low.size - Vector3(inset, 0, inset) * 2.0)])
		if shapes.is_empty() or look.size == Vector3.ZERO or is_structure(body) or _overhangs(body):
			continue
		var hit := merged(shapes)
		# What you'd walk into: up to 2 m above its base (lamp arms and awnings overhang).
		look = _clip_height(look, look.position.y, look.position.y + 2.0)
		hit = _clip_height(hit, look.position.y, look.position.y + 2.0)
		# Big things you can walk through, or invisible walls well outside the model.
		var poking := look.size - look.intersection(hit).size
		if (poking.x > 0.6 or poking.z > 0.6) and look.size.y > 0.5 and hit.get_volume() < look.get_volume() * 0.5:
			problems.append("LOOSE   %s: model %s, collision covers %s" % [body.get_path(), _fmt(look), _fmt(hit)])
	_pairs(boxes, min_overlap, "OVERLAP", problems)
	_pairs(visuals, 0.25, "MODELS ", problems)
	return problems


## Pairs of boxes from different bodies that overlap by more than min_overlap
## on every axis, bucketed on a 4 m grid so it isn't every box against every box.
static func _pairs(boxes: Array, min_overlap: float, tag: String, problems: Array[String]) -> void:
	var grid := {}
	for k in boxes.size():
		var box: AABB = boxes[k][1]
		for gx in range(floori(box.position.x / 4.0), floori(box.end.x / 4.0) + 1):
			for gz in range(floori(box.position.z / 4.0), floori(box.end.z / 4.0) + 1):
				var key := Vector2i(gx, gz)
				if not grid.has(key):
					grid[key] = []
				grid[key].append(k)
	var seen := {}
	for key: Vector2i in grid:
		var cell: Array = grid[key]
		for i in cell.size():
			for j in range(i + 1, cell.size()):
				var a: int = mini(cell[i], cell[j])
				var b: int = maxi(cell[i], cell[j])
				var body_a: Node = boxes[a][0]
				var body_b: Node = boxes[b][0]
				if body_a == body_b or body_a.is_ancestor_of(body_b) or body_b.is_ancestor_of(body_a):
					continue
				if is_structure(body_a) and is_structure(body_b):
					continue
				var pair := "%d:%d" % [body_a.get_instance_id(), body_b.get_instance_id()]
				if seen.has(pair):
					continue
				var overlap: AABB = (boxes[a][1] as AABB).intersection(boxes[b][1])
				if overlap.size.x > min_overlap and overlap.size.y > min_overlap and overlap.size.z > min_overlap:
					seen[pair] = true
					problems.append("%s %s  x  %s  (%.2f x %.2f x %.2f m)" % [tag, body_a.get_path(), body_b.get_path(), overlap.size.x, overlap.size.y, overlap.size.z])


static func _clip_height(box: AABB, y0: float, y1: float) -> AABB:
	var bottom := maxf(box.position.y, y0)
	var top := maxf(bottom, minf(box.end.y, y1))
	return AABB(Vector3(box.position.x, bottom, box.position.z), Vector3(box.size.x, top - bottom, box.size.z))


## World boxes of a body's own collision shapes (not those of bodies inside it).
static func shape_boxes(body: CollisionObject3D) -> Array[AABB]:
	var out: Array[AABB] = []
	for shape_node: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
		if shape_node.disabled or shape_node.shape == null or _owner_body(shape_node) != body:
			continue
		if shape_node.shape is WorldBoundaryShape3D or shape_node.shape is HeightMapShape3D or shape_node.shape is ConcavePolygonShape3D:
			continue
		var local := shape_node.shape.get_debug_mesh().get_aabb()
		out.append(shape_node.global_transform * local)
	return out


## World boxes of each mesh you see of a body (not other bodies').
static func visual_parts(body: Node3D) -> Array[AABB]:
	var out: Array[AABB] = []
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null and mesh.is_visible_in_tree() and _owner_body(mesh) == body:
			out.append(mesh.global_transform * mesh.get_aabb())
	return out


## World box of what you see of a body (its own meshes, not other bodies').
static func visual_box(body: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree() or _owner_body(mesh) != body:
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


static func merged(boxes: Array[AABB]) -> AABB:
	var out := boxes[0]
	for box in boxes:
		out = out.merge(box)
	return out


static func _overhangs(body: Node) -> bool:
	for word: String in OVERHANG_NAMES:
		if String(body.name).contains(word):
			return true
	return false


static func _has_person(body: Node) -> bool:
	for child in body.get_children():
		if child is CharacterLook:
			return true
	return false


## A wide, thin box (a pavement, a pad): made to be stood on.
static func _is_flat_slab(body: CollisionObject3D) -> bool:
	var shapes := shape_boxes(body)
	if shapes.size() != 1:
		return false
	var box: AABB = shapes[0]
	return box.size.y < 0.3 and maxf(box.size.x, box.size.z) > 2.0


static func _owner_body(node: Node) -> Node:
	var p := node.get_parent()
	while p and not (p is CollisionObject3D):
		p = p.get_parent()
	return p


static func _fmt(box: AABB) -> String:
	return "(%.1f, %.1f, %.1f) size (%.1f, %.1f, %.1f)" % [box.position.x, box.position.y, box.position.z, box.size.x, box.size.y, box.size.z]
