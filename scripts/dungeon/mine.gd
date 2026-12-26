class_name Mine
extends World
## The Crystal Mine under the Guild. Built when you take the lift down, freed
## when you leave, so it costs nothing anywhere else. Rock is one mesh in
## pieces, one colour per face, with the crystals' light painted on; a few real
## lamps light you and the monsters.

const CaveShader := preload("res://shaders/cave.gdshader")
const CELL := 1.0
const PIECE := 14.0  # metres to a side: few lamps reach any one piece
const FLOOR := [Color("8a7c98"), Color("9688a2"), Color("7f728e")]
const TRACK := [Color("a88c76"), Color("b4977f"), Color("9c816c")]
const WALL := [Color("7d78a6"), Color("8a85b4"), Color("716c98")]
const ROOF := [Color("5c5782"), Color("66618c"), Color("524e76")]
const BLUE := Color(0.42, 0.85, 1.0)
const VIOLET := Color(0.72, 0.5, 1.0)
const WARM := Color(1.0, 0.68, 0.35)
## Veins: kind, x, z. Chests: x, z, yaw.
const VEINS := [["crystal", Vector2(-6.4, -26.5)], ["ore", Vector2(6.6, -18.0)], ["ore", Vector2(-25.4, -32.5)], ["ore", Vector2(-22.6, -24.6)],
	["crystal", Vector2(-17.0, -35.6)], ["crystal", Vector2(27.6, -36.0)], ["crystal", Vector2(12.4, -47.4)], ["crystal", Vector2(-12.4, -84.0)], ["crystal", Vector2(12.6, -93.0)]]
const LIFT_AT := Vector2(0.0, 2.6)
const WAY_OUT := Vector2(-6.2, -96.8)

var ground: MineGround
var chests := {}  # id -> TreasureChest
var _glows: Array = []  # [where, colour, how far]
var _safe := Vector3.ZERO


func build(_house: HouseExterior = null) -> void:
	name = "Mine"
	ground = MineGround.new(23)
	island = ground
	middle = Vector2(0.0, -44.0)
	edge = 75.0
	ceiling = 8.0
	_plan_lights()
	_dress()
	_build_rock()
	_set_outside_layer(self)
	_safe = MineGround.middle_of("landing")


## Nothing changes at night down here.
func set_night(_night: bool) -> void:
	pass


## Where you stand when you come down.
static func arrival() -> Vector3:
	return Vector3(0.0, 0.1, 0.3)


# ---------------------------------------------------------------- what's in it

func _put(id: String, at: Vector2, yaw := 0.0, size := 1.0, sink := 0.0) -> Node3D:
	var thing := MineKit.model(id, size)
	thing.position = Vector3(at.x, ground.height_at(at.x, at.y) - sink, at.y)
	thing.rotation.y = yaw
	add_child(thing)
	return thing


func _lamp(at: Vector3, colour: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = colour
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.position = at
	add_child(lamp)


func _plan_lights() -> void:
	for spec: Array in [["landing", WARM, 0.9, 11.0], ["gallery", BLUE, 1.0, 14.0], ["ore", WARM, 0.8, 11.0], ["bats", VIOLET, 1.1, 16.0], ["rest", WARM, 0.8, 9.0]]:
		_lamp(MineGround.middle_of(spec[0]) + Vector3(0, 3.4, 0), spec[1], spec[2], spec[3])
	var hall := MineGround.middle_of("hall")
	_lamp(hall + Vector3(-7, 5, 3), BLUE, 1.1, 18.0)
	_lamp(hall + Vector3(7, 5, -4), VIOLET, 1.1, 18.0)


func _dress() -> void:
	# Beams down the tunnels, every one with a lantern.
	for tunnel: Array in MineGround.TUNNELS:
		var line := MineGround.ends(tunnel)
		var way := line[1] - line[0]
		var yaw := atan2(-way.x, -way.y)
		var count := maxi(1, roundi(way.length() / 5.5))
		for k in count + 1:
			var at := line[0] + way * (float(k) / count)
			_put("timber", at, yaw)
			var hung := Vector3(at.x, ground.height_at(at.x, at.y) + 2.9, at.y)
			_glows.append([hung, WARM * 1.25, 6.5])
			if k % 2 == 0:
				_lamp(hung + Vector3(0, -0.5, 0), WARM, 0.7, 6.0)
	_lay_rails()
	var cart := StaticBody3D.new()
	cart.name = "Cart"
	cart.position = Vector3(1.1, ground.height_at(1.1, -21.0), -21.0)
	cart.rotation.y = 0.5
	cart.add_child(MineKit.model("cart"))
	cart.add_child(Build.box_shape(Vector3(1.0, 1.1, 1.5), Vector3(0, 0.6, 0)))
	add_child(cart)
	for spec: Array in VEINS:
		var vein := OreVein.make(spec[0])
		vein.position = Vector3(spec[1].x, ground.height_at(spec[1].x, spec[1].y), spec[1].y)
		vein.rotation.y = hash(spec[1]) % 6
		add_child(vein)
		_glows.append([vein.position + Vector3(0, 0.9, 0), BLUE if spec[0] == "crystal" else WARM * 0.6, 4.0])
	_chest("ore", Vector2(-25.6, -27.6), -1.25, {"coin": 25, "iron_ore": 3, "potion_health": 1})
	_chest("bats", Vector2(26.8, -45.2), 2.2, {"coin": 20, "crystal": 3, "potion_speed": 1})
	_chest("rest", Vector2(15.4, -64.0), 1.9, {"potion_health": 1, "potion_strength": 1})
	_chest("hall", Vector2(0.0, -100.2), PI, {"coin": 60, "crystal": 5, "scroll_home": 1}, "The golem's still standing.")
	var up := MineLift.make("up")
	up.position = Vector3(LIFT_AT.x, ground.height_at(LIFT_AT.x, LIFT_AT.y), LIFT_AT.y)
	add_child(up)
	var out := MineLift.make("out")
	out.position = Vector3(WAY_OUT.x, ground.height_at(WAY_OUT.x, WAY_OUT.y), WAY_OUT.y)
	out.rotation.y = Build.yaw_towards(out.position, MineGround.middle_of("hall"))
	add_child(out)
	_grow_crystals()


func _chest(id: String, at: Vector2, yaw: float, loot: Dictionary, shut := "") -> void:
	var chest := TreasureChest.make(loot, shut)
	chest.name = "Chest_" + id
	chest.position = Vector3(at.x, ground.height_at(at.x, at.y), at.y)
	chest.rotation.y = yaw
	add_child(chest)
	chests[id] = chest


## From the landing to the Slime Gallery, then left to the ore.
func _lay_rails() -> void:
	var path: Array[Vector2] = [Vector2(1.0, -1.5), Vector2(1.0, -19.0)]
	var spots: Array[Transform3D] = []
	for k in path.size() - 1:
		var way := path[k + 1] - path[k]
		for n in int(way.length() / 2.0):
			var at := path[k] + way.normalized() * (n * 2.0 + 1.0)
			var from := at - way.normalized()
			var to := at + way.normalized()
			var a := Vector3(from.x, ground.height_at(from.x, from.y), from.y)
			var b := Vector3(to.x, ground.height_at(to.x, to.y), to.y)
			spots.append(Transform3D(Basis.looking_at(b - a), (a + b) / 2.0))
	_many("rails", spots)


func _many(id: String, spots: Array[Transform3D]) -> void:
	var mesh := MineKit.mesh(id)
	if mesh == null or spots.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	for k in spots.size():
		many.set_instance_transform(k, spots[k])
	var node := MultiMeshInstance3D.new()
	node.name = id.to_pascal_case()
	node.multimesh = many
	add_child(node)


## Clusters along the walls, leaning out of the rock.
func _grow_crystals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var taken: Array[Vector2] = [LIFT_AT, WAY_OUT]
	for spec: Array in VEINS:
		taken.append(spec[1])
	for id: String in chests:
		taken.append(Vector2(chests[id].position.x, chests[id].position.z))
	var spots := {"crystals_a": [] as Array[Transform3D], "crystals_b": [] as Array[Transform3D], "crystals_c": [] as Array[Transform3D]}
	for entry: Array in MineGround.ROOMS:
		var radius: float = entry[2]
		var kinds: Array = {"bats": ["crystals_b", "crystals_b", "crystals_c"], "hall": ["crystals_a", "crystals_b", "crystals_c"]}.get(entry[0], ["crystals_a", "crystals_c"])
		for k in int(radius * 2.6):
			var way := Vector2.from_angle(rng.randf() * TAU)
			var at: Vector2 = entry[1]
			while ground.rock(at.x, at.y) < -0.35:
				at += way * 0.2
				if at.distance_to(entry[1]) > radius + 1.0:
					break  # out through a tunnel
			if at.distance_to(entry[1]) > radius + 1.0 or taken.any(func(p: Vector2) -> bool: return p.distance_to(at) < 2.3):
				continue
			taken.append(at)
			var kind: String = kinds[rng.randi() % kinds.size()]
			var size := rng.randf_range(0.7, 1.5) * (1.5 if entry[0] == "hall" else 1.0)
			var lean := Basis(Vector3(way.y, 0, -way.x).normalized(), rng.randf_range(0.15, 0.45)) * Basis(Vector3.UP, rng.randf() * TAU)
			var base := Vector3(at.x, ground.height_at(at.x, at.y) - 0.05, at.y)
			spots[kind].append(Transform3D(lean.scaled(Vector3.ONE * size), base))
			_glows.append([base + Vector3(-way.x, 0.8, -way.y) * size, (VIOLET if kind == "crystals_b" else BLUE) * 1.15, 3.2 + size * 2.4])
	for kind: String in spots:
		_many(kind, spots[kind])


# ---------------------------------------------------------------- the rock

func _build_rock() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = CaveShader
	var low := Vector2(-31.0, -106.0)
	var wide := 64
	var long := 114
	var floors: Array[Vector3] = []
	var roofs: Array[Vector3] = []
	var deep := PackedFloat32Array()
	for j in long + 1:
		for i in wide + 1:
			var x := low.x + i * CELL
			var z := low.y + j * CELL
			var inside := ground.rock(x, z)
			deep.append(inside)
			floors.append(ground.floor_point(x, z) if inside < 4.0 else Vector3.ZERO)
			roofs.append(ground.roof_point(x, z) if inside < 4.0 else Vector3.ZERO)
	var pieces := {}
	var solid := PackedVector3Array()
	for j in long:
		for i in wide:
			var a := j * (wide + 1) + i
			var corners: Array[int] = [a, a + 1, a + wide + 2, a + wide + 1]
			if corners.all(func(k: int) -> bool: return deep[k] > 2.0):
				continue
			var key := Vector2i(floori((low.x + i) / PIECE), floori((low.y + j) / PIECE))
			if not pieces.has(key):
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				pieces[key] = tool
			for k: Array in [[0, 1, 2], [0, 2, 3]]:
				var tri: Array[Vector3] = [floors[corners[k[0]]], floors[corners[k[1]]], floors[corners[k[2]]]]
				_face(pieces[key], solid, tri, false)
				tri = [roofs[corners[k[0]]], roofs[corners[k[2]]], roofs[corners[k[1]]]]
				_face(pieces[key], solid, tri, true)
	var body := StaticBody3D.new()
	body.name = "CaveRock"
	for key: Vector2i in pieces:
		var piece := MeshInstance3D.new()
		piece.mesh = (pieces[key] as SurfaceTool).commit()
		piece.material_override = mat
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(piece)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(solid)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)


## One face, wound to be seen from inside: its shade of rock and its light.
func _face(tool: SurfaceTool, solid: PackedVector3Array, tri: Array[Vector3], roof: bool) -> void:
	var normal := (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
	var at := (tri[0] + tri[1] + tri[2]) / 3.0
	var pick := absi(hash(Vector3i(roundi(at.x * 10.0), roundi(at.z * 10.0), 1 if roof else 0))) % 3
	var shade: Color = (ROOF if roof else (WALL if normal.y < 0.75 else (TRACK if _on_path(at) else FLOOR)))[pick]
	var light := Color(0, 0, 0)
	for glow: Array in _glows:
		var to: Vector3 = glow[0] - at
		var share := to.length() / float(glow[2])
		if share < 1.0:
			var strong := (1.0 - share) * (0.35 + 0.65 * maxf(0.0, normal.dot(to.normalized())))
			light += (glow[1] as Color) * strong * 1.9
	light = Color(minf(snappedf(light.r, 0.14), 1.7), minf(snappedf(light.g, 0.14), 1.7), minf(snappedf(light.b, 0.14), 1.7))
	for point in tri:
		tool.set_normal(normal)
		tool.set_color(shade)
		tool.set_uv(Vector2(light.r, light.g))
		tool.set_uv2(Vector2(light.b, 0.0))
		tool.add_vertex(point)
		solid.append(point)


## The trodden way through the rooms.
static func _on_path(at: Vector3) -> bool:
	var p := Vector2(at.x, at.z)
	for tunnel: Array in MineGround.TUNNELS:
		var spot := Geometry2D.get_closest_point_to_segment(p, MineGround.ROOMS[tunnel[0]][1], MineGround.ROOMS[tunnel[1]][1])
		if p.distance_to(spot) < 1.5:
			return true
	return false


# ---------------------------------------------------------------- staying in it

## A blink or a dash can put you in the rock: back to where you last stood.
func keep_inside(player: CharacterBody3D) -> void:
	var at := player.global_position
	var level := ground.levels(at.x, at.z)
	if ground.rock(at.x, at.z) > 1.3 or at.y < level.x - 2.5 or at.y > level.x + level.y + 2.0:
		player.global_position = _safe + Vector3(0, 0.1, 0)
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	elif player.is_on_floor() and ground.rock(at.x, at.z) < -0.6:
		_safe = at
