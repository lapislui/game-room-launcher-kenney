class_name Interiors
extends Node3D
## Walk-in rooms in five buildings: the café, Pixel Mart, the clinic
## (hospital), the police front desk and the Adventurers' Guild. Each building's solid collision box
## is swapped for walls with a doorway in the middle of its front; inside are
## a floor, a ceiling, a counter with its staff member behind it, and seats or
## shelves. Stepping in hides the building's outside model (its walls face
## outwards), stepping out shows it again.
##
## Where the building is a Kenney model, its ground-floor window glass is made
## see-through instead (shaders/shop_glass.gdshader) and the model is drawn
## both sides: the room's own plain walls are left out, the model stays shown,
## and you see in from the street and out from inside through the same panes.
##
## Built in world space under Town/Interiors; spots for people come from
## info(key) without building anything.

const KEYS := ["shop:CAFE", "shop:PIXEL MART", "lot:Hospital", "lot:PoliceStation", "lot:Guild"]
const KIND := {"shop:CAFE": "cafe", "shop:PIXEL MART": "shop", "lot:Hospital": "clinic", "lot:PoliceStation": "police", "lot:Guild": "guild"}
const WALL := 0.3
const DOOR_WIDTH := 2.0
const DOOR_HEIGHT := 2.6
const ROOM_HEIGHT := 3.1
const FLOOR_TOP := Island.FLAT + 0.12
const SEAT_HEIGHT := 0.45
const GlassShader := preload("res://shaders/shop_glass.gdshader")
## Where each kit paints its window glass on its colormap: [u0, v0, u1, v1].
const GLASS_UV := {
	"kenney_city_commercial": Vector4(0.5, 0.25, 0.75, 0.5),
	"drawn": Vector4(0.0, 0.0, 6.0 / 128.0, 1.0),  # tools/town/kit.py: the first six swatches
	"kenney_city_industrial": Vector4(0.5, 0.75, 0.625, 1.0),
}

var _town: Town
var _hidden := {}  # key -> the building you're in (its outside is hidden unless it has glass)
var _glazed := {}  # key -> true when the building's model has see-through windows


static func has(key: String) -> bool:
	return KEYS.has(key)


## Room geometry and spots, in world x/z:
##   centre, front, right, half (inner half width, half depth),
##   door (outside), inside (just in), staff, staff_face, seats [[pos, face]],
##   browse [pos], rect (the room)
static func info(key: String) -> Dictionary:
	var f := TownPlaces.frame(key)
	if f.is_empty():
		return {}
	var front: Vector2 = f["front"]
	var right := Vector2(-front.y, front.x)
	var centre: Vector2 = f["centre"]
	var w2: float = float(f["width"]) / 2.0 - WALL
	var d2: float = float(f["depth"]) / 2.0 - WALL
	var at := func(u: float, v: float) -> Vector2: return centre + right * u + front * v
	var out := {
		"centre": centre, "front": front, "right": right, "half": Vector2(w2, d2),
		"door": TownPlaces.door(key), "inside": at.call(0.0, d2 - 1.2),
		"staff": at.call(-w2 * 0.25, -d2 + 1.0), "staff_face": front,
		"counter": [-w2 * 0.25, -d2 + 1.9, minf(w2 * 1.1, 4.2)],  # u, v, length
		"counter_at": at.call(-w2 * 0.25, -d2 + 1.9),
		"rect": TownPlaces.rect_of(key).grow(-WALL), "kind": KIND[key],
	}
	var seats: Array = []
	var browse: Array[Vector2] = []
	match KIND[key]:
		"cafe":
			for u in [-w2 * 0.55, w2 * 0.5]:
				for side in [-1.0, 1.0]:
					seats.append([at.call(u + side * 0.75, d2 * 0.15), -right * side])
		"shop":
			for v in [-d2 * 0.1, d2 * 0.35]:
				browse.append(at.call(-w2 + 1.1, v))
				browse.append(at.call(w2 - 1.1, v))
		"clinic", "police":
			for k in 3:
				seats.append([at.call(w2 - 0.7, d2 * 0.5 - k * 0.9), -right])
		"guild":  # tables on the left, the forge on the right, the lift at the back
			for side in [-1.0, 1.0]:
				seats.append([at.call(-w2 * 0.5 + side * 0.75, d2 * 0.35), -right * side])
			out["smith"] = at.call(w2 - 1.7, 1.0)
			out["smith_face"] = -right
			out["anvil"] = at.call(w2 - 2.6, 1.0)
			out["forge"] = at.call(w2 - 0.65, 1.0)
			out["rack"] = at.call(w2 - 0.25, 3.3)
			out["board"] = at.call(-w2 + 0.25, -0.4)
			out["lift"] = at.call(w2 - 1.5, -d2 + 1.2)
			out["lift_front"] = at.call(w2 - 1.5, -d2 + 3.3)
	out["seats"] = seats
	out["browse"] = browse
	return out


## Builds every room (the buildings' own builders leave their solid box out).
func build(town: Town) -> void:
	_town = town
	name = "Interiors"
	for key: String in KEYS:
		var room := info(key)
		if room.is_empty():
			continue
		var body := _building_body(key)
		_build_room(key, room, body)


func _building_body(key: String) -> Node3D:
	if key.begins_with("shop:"):
		return _town.root.get_node_or_null(key.substr(5).to_pascal_case().replace(" ", "")) as Node3D
	return _town.root.get_node_or_null("Districts/" + key.substr(4)) as Node3D


func _build_room(key: String, room: Dictionary, building: Node3D) -> void:
	var f := TownPlaces.frame(key)
	var node := Node3D.new()
	node.name = key.substr(key.find(":") + 1).to_pascal_case().replace(" ", "")
	add_child(node)
	var centre: Vector2 = room["centre"]
	var front: Vector2 = room["front"]
	node.position = Vector3(centre.x, Island.FLAT, centre.y)
	node.rotation.y = atan2(front.x, front.y)  # local +z = the front
	var width: float = f["width"]
	var depth: float = f["depth"]
	var height: float = f["height"]
	var kind: String = room["kind"]
	var palette := {
		"cafe": [Color(0.55, 0.36, 0.24), Color(0.93, 0.86, 0.74), Color(0.35, 0.22, 0.14)],
		"shop": [Color(0.75, 0.76, 0.78), Color(0.95, 0.96, 0.98), Color(0.2, 0.55, 0.3)],
		"clinic": [Color(0.82, 0.88, 0.9), Color(0.97, 0.98, 1.0), Color(0.3, 0.6, 0.75)],
		"guild": [Color(0.50, 0.33, 0.23), Color(0.90, 0.82, 0.68), Color(0.36, 0.22, 0.15)],
		"police": [Color(0.4, 0.42, 0.46), Color(0.85, 0.87, 0.92), Color(0.15, 0.25, 0.5)],
	}
	var floor_mat := Build.material(palette[kind][0], 0.7)
	var wall_mat := Build.material(palette[kind][1], 0.9)
	var trim_mat := Build.material(palette[kind][2], 0.6)

	# The shell: walls round the edge of the building, a doorway in the front.
	var walls := StaticBody3D.new()
	walls.name = "Walls"
	node.add_child(walls)
	var hw := width / 2.0
	var hd := depth / 2.0
	var side_w := (width - DOOR_WIDTH) / 2.0
	var shapes := [
		[Vector3(width, height, WALL), Vector3(0, height / 2.0, -hd + WALL / 2.0)],  # back
		[Vector3(WALL, height, depth), Vector3(-hw + WALL / 2.0, height / 2.0, 0)],
		[Vector3(WALL, height, depth), Vector3(hw - WALL / 2.0, height / 2.0, 0)],
		[Vector3(side_w, height, WALL), Vector3(-hw + side_w / 2.0, height / 2.0, hd - WALL / 2.0)],
		[Vector3(side_w, height, WALL), Vector3(hw - side_w / 2.0, height / 2.0, hd - WALL / 2.0)],
		[Vector3(DOOR_WIDTH, height - DOOR_HEIGHT, WALL), Vector3(0, DOOR_HEIGHT + (height - DOOR_HEIGHT) / 2.0, hd - WALL / 2.0)],
		[Vector3(width, 0.3, depth), Vector3(0, ROOM_HEIGHT + 0.15, 0)],  # ceiling
	]
	for s: Array in shapes:
		walls.add_child(Build.box_shape(s[0], s[1]))
	# The raised floor you walk on, and a short ramp up to it through the doorway.
	walls.add_child(Build.box_shape(Vector3(width - WALL, 0.12, depth - WALL), Vector3(0, 0.06, 0)))
	var edge := hd - WALL / 2.0
	var run := 0.8
	var tilt := atan2(0.12, run)
	var ramp := Build.box_shape(Vector3(DOOR_WIDTH, 0.06, run / cos(tilt)), Vector3(0, 0.06 - cos(tilt) * 0.03, edge + run / 2.0 - sin(tilt) * 0.03))
	ramp.rotation.x = tilt
	walls.add_child(ramp)
	# What you see from inside (the outside model is hidden then).
	var inner := Node3D.new()
	inner.name = "Room"
	node.add_child(inner)
	inner.add_child(Build.box_mesh(Vector3(width - WALL, 0.12, depth - WALL), floor_mat, Vector3(0, 0.06, 0)))
	var has_glass := _glaze(building)
	_glazed[key] = has_glass
	inner.visible = has_glass  # with plain windows, only from inside: outside you see the building itself
	var room_walls := Node3D.new()
	room_walls.name = "RoomWalls"
	room_walls.visible = not has_glass  # the model's own walls (with glass) stand in for them
	inner.add_child(room_walls)
	var r_h := ROOM_HEIGHT
	inner.add_child(Build.box_mesh(Vector3(width, 0.2, depth), wall_mat, Vector3(0, r_h + 0.1, 0)))  # ceiling
	for s: Array in [
		[Vector3(width, r_h, WALL), Vector3(0, r_h / 2.0, -hd + WALL / 2.0)],
		[Vector3(WALL, r_h, depth), Vector3(-hw + WALL / 2.0, r_h / 2.0, 0)],
		[Vector3(WALL, r_h, depth), Vector3(hw - WALL / 2.0, r_h / 2.0, 0)],
		[Vector3(side_w, r_h, WALL), Vector3(-hw + side_w / 2.0, r_h / 2.0, hd - WALL / 2.0)],
		[Vector3(side_w, r_h, WALL), Vector3(hw - side_w / 2.0, r_h / 2.0, hd - WALL / 2.0)],
		[Vector3(DOOR_WIDTH, r_h - DOOR_HEIGHT, WALL), Vector3(0, DOOR_HEIGHT + (r_h - DOOR_HEIGHT) / 2.0, hd - WALL / 2.0)],
	]:
		room_walls.add_child(Build.box_mesh(s[0], wall_mat, s[1]))
	room_walls.add_child(Build.box_mesh(Vector3(width - 2 * WALL, 0.18, 0.04), trim_mat, Vector3(0, 0.21, -hd + WALL + 0.02)))  # skirting

	# Counter, with the staff member behind it (TownPeople put them there).
	var counter_at := _local(node, room["counter_at"])
	var cw: float = room["counter"][2]
	var desk := StaticBody3D.new()
	desk.name = "Counter"
	desk.position = Vector3(counter_at.x, 0.0, counter_at.z)
	inner.add_child(desk)
	desk.add_child(Build.box_mesh(Vector3(cw, 0.85, 0.6), trim_mat, Vector3(0, 0.545, 0)))
	desk.add_child(Build.box_mesh(Vector3(cw + 0.1, 0.05, 0.7), Build.material((palette[kind][1] as Color).darkened(0.1), 0.4), Vector3(0, 0.995, 0)))
	desk.add_child(Build.box_shape(Vector3(cw, 0.95, 0.6), Vector3(0, 0.595, 0)))

	match kind:
		"cafe":
			var seats: Array = room["seats"]
			for seat: Array in seats:
				inner.add_child(_chair(node, seat[0], seat[1], trim_mat))
			for k in range(0, seats.size() - 1, 2):
				var a: Vector2 = seats[k][0]
				var b: Vector2 = seats[k + 1][0]
				inner.add_child(_table(_local(node, (a + b) / 2.0), floor_mat))
		"shop":
			for side in [-1.0, 1.0]:
				var shelf := StaticBody3D.new()
				shelf.name = "Shelf"
				inner.add_child(shelf)
				var x: float = side * (hw - WALL - 0.35)
				shelf.add_child(Build.box_mesh(Vector3(0.6, 1.8, depth * 0.55), trim_mat, Vector3(x, 1.02, 0)))
				shelf.add_child(Build.box_shape(Vector3(0.6, 1.8, depth * 0.55), Vector3(x, 1.02, 0)))
				for level in 3:
					for k in 6:
						var colour := Color.from_hsv(fmod(k * 0.17 + level * 0.31 + side * 0.5 + 1.0, 1.0), 0.6, 0.9)
						shelf.add_child(Build.box_mesh(Vector3(0.25, 0.28, 0.3), Build.material(colour, 0.6),
							Vector3(x - side * 0.18, 0.57 + level * 0.55, -depth * 0.22 + k * depth * 0.09)))
		"guild":
			for seat: Array in room["seats"]:
				inner.add_child(_chair(node, seat[0], seat[1], trim_mat))
			inner.add_child(_table(_local(node, ((room["seats"][0][0] as Vector2) + (room["seats"][1][0] as Vector2)) / 2.0), floor_mat))
			var right: Vector2 = room["right"]
			for spec: Array in [["anvil", -front, Vector3(0.7, 0.9, 0.6)], ["forge", -right, Vector3(1.7, 1.0, 1.1)], ["rack", -right, Vector3(1.8, 1.8, 0.3)], ["board", right, Vector3(2.0, 2.0, 0.2)]]:
				inner.add_child(_furniture(node, spec[0], room[spec[0]], spec[1], spec[2]))
			# Timbers up the walls and across the ceiling, and a rug to the counter.
			for k in 4:
				var x := lerpf(-hw + WALL + 0.1, hw - WALL - 0.1, k / 3.0)
				inner.add_child(Build.box_mesh(Vector3(0.2, r_h - 0.12, 0.2), trim_mat, Vector3(x, r_h / 2.0 + 0.06, -hd + WALL + 0.1)))
				inner.add_child(Build.box_mesh(Vector3(0.2, 0.2, depth - 2 * WALL), trim_mat, Vector3(x, r_h - 0.1, 0)))
			for k in 2:
				var rug := Color(0.62, 0.16, 0.2) if k == 0 else Color(0.93, 0.72, 0.36)
				inner.add_child(Build.box_mesh(Vector3(1.7 + k * 0.3, 0.02 - k * 0.01, depth * 0.55 + k * 0.3), Build.material(rug, 0.95), Vector3(counter_at.x, 0.13, depth * 0.12)))
			var lift := MineLift.make("down")
			lift.position = _local(node, room["lift"])
			lift.rotation.y = atan2(-front.x, -front.y) - node.rotation.y
			inner.add_child(lift)
		"clinic", "police":
			for seat: Array in room["seats"]:
				inner.add_child(_chair(node, seat[0], seat[1], trim_mat))
			var seat_x: float = _local(node, room["seats"][0][0]).x
			if kind == "clinic":
				var bed := StaticBody3D.new()
				bed.name = "Bed"
				bed.position = Vector3(-signf(seat_x) * (hw - WALL - 0.8), 0.0, 0.3)
				bed.add_child(Build.box_mesh(Vector3(0.9, 0.55, 2.0), Build.material(Color(0.95, 0.97, 1.0), 0.6), Vector3(0, 0.4, 0)))
				bed.add_child(Build.box_shape(Vector3(0.9, 0.55, 2.0), Vector3(0, 0.395, 0)))  # on the raised floor
				inner.add_child(bed)
			else:
				inner.add_child(Build.box_mesh(Vector3(1.6, 1.0, 0.04), Build.material(Color(0.85, 0.75, 0.55), 0.9), Vector3(counter_at.x, 1.7, -hd + WALL + 0.03)))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.88, 0.7) if kind in ["cafe", "guild"] else Color(0.95, 0.97, 1.0)
	lamp.light_energy = 0.8 if kind == "clinic" else 1.1  # the clinic's white walls bounce plenty
	lamp.omni_range = maxf(width, depth) * 0.8
	lamp.position = Vector3(0, ROOM_HEIGHT - 0.3, 0)
	lamp.shadow_enabled = false
	inner.add_child(lamp)
	for mesh: GeometryInstance3D in inner.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	# Step in: hide the outside; step out: show it.
	var zone := Area3D.new()
	zone.name = "Inside"
	zone.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width - 2 * WALL, ROOM_HEIGHT, depth - 2 * WALL - 0.4)
	shape.shape = box
	shape.position = Vector3(0, ROOM_HEIGHT / 2.0, -0.2)
	zone.add_child(shape)
	node.add_child(zone)
	zone.body_entered.connect(func(b: Node3D) -> void: _entered(key, building, inner, b, true))
	zone.body_exited.connect(func(b: Node3D) -> void: _entered(key, building, inner, b, false))


## World x/z to this room node's local position (on the floor). Interiors
## sits at the world origin, so the node's own transform is enough.
static func _local(node: Node3D, p: Vector2) -> Vector3:
	var local := node.transform.affine_inverse() * Vector3(p.x, Island.FLAT, p.y)
	return Vector3(local.x, 0.12, local.z)


## A chair whose sitter faces `face` (world x/z); its back is behind them.
func _chair(node: Node3D, at: Vector2, face: Vector2, mat: Material) -> Node3D:
	var chair := StaticBody3D.new()
	chair.name = "Chair"
	chair.position = _local(node, at)
	chair.add_child(Build.box_mesh(Vector3(0.45, 0.06, 0.45), mat, Vector3(0, SEAT_HEIGHT - 0.03, 0)))
	for x in [-0.18, 0.18]:
		for z in [-0.18, 0.18]:
			chair.add_child(Build.box_mesh(Vector3(0.05, SEAT_HEIGHT - 0.06, 0.05), mat, Vector3(x, (SEAT_HEIGHT - 0.06) / 2.0, z)))
	chair.add_child(Build.box_mesh(Vector3(0.45, 0.5, 0.05), mat, Vector3(0, SEAT_HEIGHT + 0.25, 0.2)))
	chair.add_child(Build.box_shape(Vector3(0.45, SEAT_HEIGHT, 0.45), Vector3(0, SEAT_HEIGHT / 2.0, 0)))
	chair.rotation.y = atan2(-face.x, -face.y) - node.rotation.y  # sitter faces the chair's -z
	return chair


## One of the Guild's models (MineKit), its front to `face` (world x/z).
func _furniture(node: Node3D, id: String, at: Vector2, face: Vector2, solid: Vector3) -> Node3D:
	var out := StaticBody3D.new()
	out.name = id.capitalize()
	out.position = _local(node, at)
	out.rotation.y = atan2(-face.x, -face.y) - node.rotation.y
	out.add_child(MineKit.model(id))
	out.add_child(Build.box_shape(solid, Vector3(0, solid.y / 2.0, 0)))
	return out


func _table(pos: Vector3, mat: Material) -> Node3D:
	var table := StaticBody3D.new()
	table.name = "Table"
	table.position = pos
	table.add_child(Build.box_mesh(Vector3(0.8, 0.05, 0.8), mat, Vector3(0, 0.75, 0)))
	table.add_child(Build.box_mesh(Vector3(0.08, 0.72, 0.08), mat, Vector3(0, 0.36, 0)))
	table.add_child(Build.box_shape(Vector3(0.8, 0.78, 0.8), Vector3(0, 0.39, 0)))
	return table


## Gives the building's Kenney model see-through ground-floor glass. False
## (nothing changed) when there's no model or its kit's glass isn't known.
func _glaze(building: Node3D) -> bool:
	if building == null:
		return false
	var meshes: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		if not _is_copy(building, mesh):
			meshes.append(mesh)
	var done := false
	for mesh in meshes:
		for i in mesh.mesh.get_surface_count():
			var base := mesh.get_active_material(i) as BaseMaterial3D
			if base == null or base.albedo_texture == null:
				continue
			var folder := base.albedo_texture.resource_path.get_base_dir()
			var kit := "drawn" if folder == Drawn.MODELS.trim_suffix("/") else folder.get_base_dir().get_file()
			if not GLASS_UV.has(kit):
				continue
			var glass := ShaderMaterial.new()
			glass.shader = GlassShader
			glass.set_shader_parameter("albedo_tex", base.albedo_texture)
			glass.set_shader_parameter("glass_uv", GLASS_UV[kit])
			glass.set_shader_parameter("glass_top", Island.FLAT + ROOM_HEIGHT)
			mesh.set_surface_override_material(i, glass)
			done = true
	if done:
		building.set_meta("hollow", true)  # a shell round the room (tests/tools/overlap_audit.gd)
	return done


## The lit-windows copies (night glow) aren't the building itself.
static func _is_copy(building: Node3D, mesh: Node) -> bool:
	var n := mesh
	while n != null and n != building:
		if n.name == "NightWindows" or n.name == "HouseWindows":
			return true
		n = n.get_parent()
	return false


## Does this building have see-through windows (for tests)?
func glazed(key: String) -> bool:
	return _glazed.get(key, false)


func _entered(key: String, building: Node3D, room: Node3D, body: Node3D, inside: bool) -> void:
	if not body.is_in_group("player"):
		return
	if inside:
		_hidden[key] = building
	else:
		_hidden.erase(key)
	if _glazed.get(key, false):
		return  # seen through its own windows: the room and the model both stay
	room.visible = inside
	if building == null:
		return
	for mesh: VisualInstance3D in building.find_children("*", "VisualInstance3D", true, false):
		if not mesh is Label3D:
			mesh.visible = not inside


## Is the player inside one of the rooms right now?
func player_inside() -> bool:
	return not _hidden.is_empty()
