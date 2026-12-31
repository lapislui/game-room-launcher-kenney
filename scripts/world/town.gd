class_name Town
extends RefCounted
## The road from the house to town, and downtown: shops either side of Main
## Street with lit windows and neon signs, pavements, street lamps, benches and
## bins, the fuel station. Lamps and windows light up at night. The rest of
## the town (streets, districts, park, harbour) is TownDistricts, laid out by
## TownPlan.
##
## The buildings are Kenney City Kit (Commercial) models (CC0), all at one
## scale so the floors line up; their painted windows glow at night. If a
## model is missing, that building is a textured box with windows instead.

const BUILDINGS := [
	# name, centre (x, z), size (w, h, d), surface, sign colour, faces road (+1 = south side faces north), Kenney model
	# Sizes are the models' at MODEL_SCALE; shop fronts stay on the lines they always were.
	["ARCADE", Vector2(100.0, 12.97), Vector3(13.12, 7.14, 8.06), "town_concrete", Color(0.8, 0.25, 1.0), 1.0, "building-e"],
	["GAME SHOP", Vector2(115.0, 12.97), Vector3(7.07, 10.34, 8.06), "town_brick", Color(0.2, 0.85, 1.0), 1.0, "building-h"],
	["CAFE", Vector2(129.0, 12.64), Vector3(7.07, 7.14, 8.72), "town_plaster", Color(1.0, 0.65, 0.25), 1.0, "building-c"],
	["PIXEL MART", Vector2(143.0, 13.31), Vector3(7.76, 13.54, 7.38), "town_brick", Color(0.3, 1.0, 0.45), 1.0, "building-g"],
	["APARTMENTS", Vector2(104.0, 41.36), Vector3(16.67, 13.54, 10.72), "town_concrete", Color(0.95, 0.95, 1.0), -1.0, "building-j"],
	["WORKSHOP", Vector2(122.0, 38.77), Vector3(16.67, 11.76, 7.54), "town_plaster", Color(1.0, 0.35, 0.3), -1.0, "building-k"],
	["DINER", Vector2(139.0, 39.26), Vector3(7.07, 10.34, 7.52), "town_brick", Color(1.0, 0.3, 0.55), -1.0, "building-a"],
]
const MODEL_DIR := "res://assets/models/kenney_city_commercial/"
const MODEL_SCALE := 8.0  # a Kenney floor is 0.4 units: 3.2 m floors
## The kit's palette with only the window glass lit, warm: added on top of a
## building at night, so exactly its painted windows glow.
const NIGHT_WINDOWS := "res://assets/models/kenney_city_commercial/Textures/windows_night.png"
## Street furniture, also Kenney (CC0): lamps from City Kit Roads, benches and
## bins from the Furniture Kit, a barrel from the Survival Kit. Each falls back
## to the old one if its file is missing.
const LAMP_MODEL := "res://assets/models/kenney_city_roads/light-curved.glb"
const LAMP_SCALE := 6.8  # 4.6 m tall
const BENCH_MODEL := "res://assets/models/kenney_furniture/bench.glb"
const BENCH_SCALE := Vector3(2.9, 2.0, 2.4)  # a 1.16 m bench for two, seat at knee height
const BIN_MODEL := "res://assets/models/kenney_furniture/trashcan.glb"
const BIN_SCALE := 2.3
const DUMPSTER_MODEL := "res://assets/models/kenney_city_roads/dumpster.glb"
const DUMPSTER_SCALE := 6.0
const BARREL_MODEL := "res://assets/models/kenney_survival/barrel.glb"
const BARREL_SCALE := 1.6
const LAWN := Color(0.29, 0.38, 0.15)  # cut grass, a shade off the wild grass round it
const GARLANDS := [96.5, 109.5, 118.0, 133.0]  # where strings of lights cross Main Street
const ROAD_Z := 26.0  # the road through town runs along here
const LAMP_SPACING := 22.0
## The fuel station's forecourt, south of the road at the west end of town.
const STATION := Rect2(78.0, 30.0, 14.0, 10.0)

var root: Node3D
var night_lights: Array[Node3D] = []
## Walk-in rooms (café, Pixel Mart, clinic, police desk).
var interiors: Interiors
var _island: Island


func build(world: World) -> void:
	_island = world.island
	root = Node3D.new()
	root.name = "Town"
	world.add_child(root)
	_build_road()
	for spec in BUILDINGS:
		_build_building(spec)
	_build_pavements()
	_build_fuel_station()
	_build_lamps()
	_build_garlands()
	var districts := TownDistricts.new()
	districts.build(self, _island)
	night_lights.append_array(districts.night_lights)
	interiors = Interiors.new()
	root.add_child(interiors)
	interiors.build(self)
	world.night_lights.append_array(night_lights)


# ---------------------------------------------------------------- road

## The road is a ribbon of asphalt following Island.ROAD, laid on the ground.
func _build_road() -> void:
	var points: Array[Vector2] = []
	for k in Island.ROAD.size() - 1:
		var a: Vector2 = Island.ROAD[k]
		var b: Vector2 = Island.ROAD[k + 1]
		var steps := maxi(1, int(a.distance_to(b) / 2.0))
		for s in steps:
			points.append(a.lerp(b, float(s) / steps))
	points.append(Island.ROAD[Island.ROAD.size() - 1])
	var half := Island.ROAD_HALF_WIDTH
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for k in points.size():
		var prev: Vector2 = points[maxi(k - 1, 0)]
		var next: Vector2 = points[mini(k + 1, points.size() - 1)]
		var dir := (next - prev).normalized()
		var side := Vector2(-dir.y, dir.x) * half
		for p in [points[k] + side, points[k] - side]:
			verts.append(Vector3(p.x, _island.height_at(p.x, p.y) + 0.035, p.y))
			normals.append(Vector3.UP)
		if k > 0:
			var a := (k - 1) * 2
			indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Materials.surface("asphalt"))
	var road := MeshInstance3D.new()
	road.name = "Road"
	road.add_to_group("gets_wet")
	road.mesh = mesh
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(road)


# ---------------------------------------------------------------- town

func _build_building(spec: Array) -> void:
	var title: String = spec[0]
	var c: Vector2 = spec[1]
	var size: Vector3 = spec[2]
	var facing: float = spec[5]
	var building := StaticBody3D.new()
	building.name = title.to_pascal_case().replace(" ", "")
	building.position = Vector3(c.x, Island.FLAT, c.y)
	building.rotation.y = 0.0 if facing > 0 else PI  # front (+z) faces the road
	root.add_child(building)
	if not Interiors.has("shop:" + title):  # those get walls and a room instead
		building.add_child(Build.box_shape(size, Vector3(0, size.y / 2.0, 0)))
	var color: Color = spec[4]
	var model_path := Drawn.model_path(MODEL_DIR + "%s.glb" % spec[6])
	if ResourceLoader.exists(model_path):
		_kenney_building(building, model_path)
		_neon_sign(building, title, color, Vector3(0, 4.1, size.z / 2.0 + 0.12))  # over the models' awnings
		return
	push_warning("Town: %s is missing, %s is a box." % [model_path, title])
	var walls := Materials.surface(spec[3])
	building.add_child(Build.box_mesh(size, walls, Vector3(0, size.y / 2.0, 0)))
	var trim := Materials.surface("siding_dark")
	building.add_child(Build.box_mesh(Vector3(size.x + 0.3, 0.4, size.z + 0.3), trim, Vector3(0, size.y + 0.2, 0)))
	building.add_child(Build.box_mesh(Vector3(size.x - 0.2, 0.02, size.z - 0.2), Materials.surface("roof"), Vector3(0, size.y + 0.41, 0)))

	# Shop front: a door and a big window on the ground floor, rows of windows above.
	var front := size.z / 2.0 + 0.03
	var glass := Build.material(Color(0.04, 0.05, 0.07), 0.08)
	var lit := Build.glow_material(Color(1.0, 0.72, 0.42), 0.45)
	building.add_child(Build.box_mesh(Vector3(1.3, 2.3, 0.06), Materials.surface("black_wood"), Vector3(-size.x / 2.0 + 1.6, 1.15, front)))
	var shop_window := Vector3(size.x - 4.2, 1.8, 0.04)
	building.add_child(Build.box_mesh(shop_window, glass, Vector3(1.0, 1.4, front)))
	_night_glow(building, Build.box_mesh(shop_window, lit, Vector3(1.0, 1.4, front + 0.005)))
	var floors := int((size.y - 3.2) / 2.6)
	for f in floors:
		var y := 4.2 + f * 2.6
		var count := int(size.x / 2.6)
		for w in count:
			var x := -size.x / 2.0 + (w + 0.5) * size.x / count
			var pane := Vector3(1.2, 1.3, 0.04)
			building.add_child(Build.box_mesh(pane, glass, Vector3(x, y, front)))
			if (w + f) % 3 != 1:  # not every flat has the lights on
				_night_glow(building, Build.box_mesh(pane, lit, Vector3(x, y, front + 0.005)))
	_neon_sign(building, title, color, Vector3(0, minf(3.4, size.y - 0.8), front + 0.08))
	# Awning.
	building.add_child(Build.box_mesh(Vector3(size.x - 1.0, 0.08, 1.2), Build.material(color.darkened(0.4), 0.7), Vector3(0, 2.75, front + 0.6)))


## The Kenney model, turned so its shop front (-z in the file) faces the
## building's front (+z), and a copy that lights its windows at night.
func _kenney_building(building: Node3D, path: String) -> void:
	var scene := load(path) as PackedScene
	var model := scene.instantiate() as Node3D
	model.rotation.y = PI
	model.scale = Vector3.ONE * MODEL_SCALE
	building.add_child(model)
	if not ResourceLoader.exists(NIGHT_WINDOWS):
		return
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_texture = load(Drawn.night_windows(path, NIGHT_WINDOWS))
	glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var lit := scene.instantiate() as Node3D
	lit.name = "NightWindows"
	lit.rotation.y = PI
	lit.scale = Vector3.ONE * MODEL_SCALE
	for mesh: MeshInstance3D in lit.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = glow
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lit.visible = false
	building.add_child(lit)
	night_lights.append(lit)


func _neon_sign(building: Node3D, title: String, color: Color, at: Vector3) -> void:
	var shop_sign := Label3D.new()
	shop_sign.text = title
	shop_sign.font_size = 160
	shop_sign.pixel_size = 0.006
	shop_sign.outline_size = 18
	# Gilded letters with a little of the shop's own colour round them.
	shop_sign.modulate = Color(0.93, 0.76, 0.42).lerp(color, 0.12)
	shop_sign.outline_modulate = Color(0.12, 0.08, 0.07)
	shop_sign.shaded = false
	shop_sign.position = at
	building.add_child(shop_sign)


func _night_glow(building: Node3D, mesh: MeshInstance3D) -> void:
	mesh.visible = false
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	building.add_child(mesh)
	night_lights.append(mesh)


func _build_pavements() -> void:
	var concrete := Materials.surface("concrete")
	var x0: float = STATION.end.x + 1.0  # the station's forecourt meets the road west of here
	var x1: float = Island.TOWN.end.x - 2.0
	for z in [ROAD_Z - Island.ROAD_HALF_WIDTH - 1.2, ROAD_Z + Island.ROAD_HALF_WIDTH + 1.2]:
		var curb := Build.static_box_mat("Pavement", Vector3(x1 - x0, 0.16, 2.4), Vector3((x0 + x1) / 2.0, Island.FLAT + 0.08 - 0.03, z), concrete)
		root.add_child(curb)
	# Benches and bins along the pavement.
	for k in 4:
		var x := x0 + 8.0 + k * 13.0
		for side in [-1.0, 1.0]:
			var z: float = ROAD_Z + side * (Island.ROAD_HALF_WIDTH + 1.9)
			var bench_look := kenney_model(BENCH_MODEL, BENCH_SCALE)
			var bench: StaticBody3D
			if bench_look:
				# The Kenney bench sits from x 0 to its width, z -1 to 0: centre it. It faces +z.
				bench_look.position = Vector3(-0.58, 0, 0.24)
				bench = Build.model_body("TownBench", TwoLooks.scanned(bench_look, "painted_wooden_bench"), Vector3(1.16, 0.45, 0.48))
				bench.rotation.y = 0.0 if side < 0 else PI
			else:
				bench = Build.model_body("TownBench", Materials.model("painted_wooden_bench"), Vector3(1.16, 0.45, 0.5))
				bench.rotation.y = 0.0 if side < 0 else PI
			bench.position = Vector3(x, Island.FLAT + 0.13, z)
			root.add_child(bench)
		var bin_look := kenney_model(BIN_MODEL, Vector3.ONE * BIN_SCALE)
		var bin := Build.model_body("TownBin", bin_look if bin_look else Materials.model("metal_trash_can"), Vector3(0.5, 0.98, 0.54))
		bin.position = Vector3(x + 2.0, Island.FLAT + 0.13 if bin_look else Island.FLAT + 0.2, ROAD_Z - Island.ROAD_HALF_WIDTH - 1.8)
		root.add_child(bin)


# ---------------------------------------------------------------- fuel

func _build_fuel_station() -> void:
	var station := Node3D.new()
	station.name = "FuelStation"
	root.add_child(station)
	var r := STATION
	var y := Island.FLAT
	var pad := Build.box_mesh(Vector3(r.size.x, 0.04, r.size.y + 3.5), Materials.surface("concrete", Color(0.7, 0.7, 0.72)), Vector3(r.get_center().x, y + 0.02, r.get_center().y - 1.75))
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	station.add_child(pad)
	# Canopy on four posts, with a neon sign along the road side.
	var metal := Materials.surface("metal", Color(0.8, 0.8, 0.84))
	var canopy_y := y + 4.6
	var look := prop("fuel_canopy")
	if look:
		look.position = Vector3(r.get_center().x, y, r.get_center().y)
		station.add_child(look)
	else:
		_box_canopy(station, canopy_y)
	var posts := StaticBody3D.new()
	posts.name = "CanopyPosts"
	station.add_child(posts)
	for dx in [-1.0, 1.0]:
		for dz in [-1.0, 1.0]:
			var p := Vector3(r.get_center().x + dx * (r.size.x / 2.0 - 1.4), y, r.get_center().y + dz * 2.8)
			if look == null:
				posts.add_child(Build.box_mesh(Vector3(0.3, 4.6, 0.3), metal, p + Vector3(0, 2.3, 0)))
			posts.add_child(Build.box_shape(Vector3(0.3, 4.6, 0.3), p + Vector3(0, 2.3, 0)))
	var station_sign := Label3D.new()
	station_sign.text = "FUEL"
	station_sign.font_size = 160
	station_sign.pixel_size = 0.007
	station_sign.outline_size = 18
	station_sign.modulate = Color(0.93, 0.76, 0.42) if look else Color(1.4, 0.3, 0.35)
	station_sign.outline_modulate = Color(0.12, 0.08, 0.07) if look else Color(1.0, 0.1, 0.15, 0.45)
	station_sign.shaded = false
	station_sign.position = Vector3(r.get_center().x, canopy_y + 0.05, r.get_center().y - 3.56)
	if look:  # on the board under the eaves
		station_sign.position = Vector3(r.get_center().x, y + 3.88, r.get_center().y - 3.2)
	station_sign.rotation.y = PI  # faces the road (north)
	station.add_child(station_sign)
	# Two pumps on an island between the lanes.
	station.add_child(Build.box_mesh(Vector3(8.0, 0.15, 1.0), Materials.surface("concrete"), Vector3(r.get_center().x, y + 0.075, r.get_center().y)))
	for x in [-2.2, 2.2]:
		var pump: Node3D = preload("res://scripts/vehicles/fuel_pump.gd").new()
		pump.position = Vector3(r.get_center().x + x, y + 0.15, r.get_center().y)
		pump.rotation.y = PI / 2.0  # screens face the lanes either side
		station.add_child(pump)
	if look:  # flames in the three lanterns
		for x: float in [-4.0, 0.0, 4.0]:
			_night_glow(station, Build.box_mesh(Vector3(0.2, 0.36, 0.2), Build.glow_material(Color(1.0, 0.72, 0.36), 1.6), Vector3(r.get_center().x + x, y + 3.66, r.get_center().y)))
	var light := OmniLight3D.new()
	light.position = Vector3(r.get_center().x, canopy_y - 1.4, r.get_center().y)
	light.light_color = Color(1.0, 0.98, 0.92)
	light.light_energy = 1.3
	light.omni_range = 12.0
	light.light_cull_mask = DayNight.OUTSIDE
	light.visible = false
	station.add_child(light)
	night_lights.append(light)
	# The kiosk behind.
	var kiosk := StaticBody3D.new()
	kiosk.name = "Kiosk"
	kiosk.position = Vector3(r.get_center().x, y, r.end.y + 1.5)
	station.add_child(kiosk)
	kiosk.add_child(Build.box_shape(Vector3(6.0, 3.0, 3.0), Vector3(0, 1.5, 0)))
	var hut := prop("fuel_kiosk")
	if hut:
		kiosk.add_child(hut)
		for k in 5:  # the panes between its bars
			_night_glow(kiosk, Build.box_mesh(Vector3(0.6, 1.3, 0.02), Build.glow_material(Color(1.0, 0.72, 0.42), 0.45), Vector3(0.6 + (k - 2) * 0.7, 1.69, -1.50)))
	else:
		kiosk.add_child(Build.box_mesh(Vector3(6.0, 3.0, 3.0), Materials.surface("town_plaster"), Vector3(0, 1.5, 0)))
		kiosk.add_child(Build.box_mesh(Vector3(3.6, 1.5, 0.04), Build.material(Color(0.04, 0.05, 0.07), 0.08), Vector3(0.6, 1.4, -1.52)))
		_night_glow(kiosk, Build.box_mesh(Vector3(3.6, 1.5, 0.04), Build.glow_material(Color(1.0, 0.85, 0.6), 0.45), Vector3(0.6, 1.4, -1.525)))
	# Round the side of the kiosk: a dumpster and a couple of oil barrels.
	var dumpster := kenney_model(DUMPSTER_MODEL, Vector3.ONE * DUMPSTER_SCALE)
	if dumpster:
		var body := Build.model_body("Dumpster", dumpster, Vector3(1.65, 1.26, 2.22))
		body.position = Vector3(r.get_center().x + 4.4, y, r.end.y + 1.5)
		station.add_child(body)
	for k in 2:
		var barrel := kenney_model(BARREL_MODEL, Vector3.ONE * BARREL_SCALE)
		if barrel:
			var body := Build.model_body("Barrel", TwoLooks.scanned(barrel, "Barrel_01"), Vector3(0.6, 0.9, 0.6))
			body.position = Vector3(r.get_center().x - 3.6 - k * 0.75, y, r.end.y + 0.6 + k * 0.3)
			station.add_child(body)


## The canopy without its model: a slab with a red stripe and light panels.
func _box_canopy(station: Node3D, canopy_y: float) -> void:
	var canopy := Build.box_mesh(Vector3(STATION.size.x - 1.0, 0.4, 7.0), Build.material(Color(0.92, 0.92, 0.94), 0.4), Vector3(STATION.get_center().x, canopy_y, STATION.get_center().y))
	station.add_child(canopy)
	# A red stripe round the canopy's edge.
	var stripe := Build.glow_material(Color(0.85, 0.15, 0.2), 0.8)
	var cw := STATION.size.x - 0.9
	for dz in [-3.55, 3.55]:
		station.add_child(Build.box_mesh(Vector3(cw, 0.14, 0.04), stripe, Vector3(STATION.get_center().x, canopy_y - 0.05, STATION.get_center().y + dz)))
	for dx in [-cw / 2.0, cw / 2.0]:
		station.add_child(Build.box_mesh(Vector3(0.04, 0.14, 7.1), stripe, Vector3(STATION.get_center().x + dx, canopy_y - 0.05, STATION.get_center().y)))
	var lights := Build.glow_material(Color(1.0, 0.98, 0.92), 0.7)
	for x in [-4.0, 0.0, 4.0]:
		var panel := Build.box_mesh(Vector3(1.6, 0.03, 0.8), lights, Vector3(STATION.get_center().x + x, canopy_y - 0.22, STATION.get_center().y))
		_night_glow(station, panel)


# ---------------------------------------------------------------- lamps

func _build_lamps() -> void:
	# Along the road from the gate to town, then both sides through town.
	var spots: Array[Vector3] = []
	var spot_roads: Array[Vector2] = []  # the road centre each lamp leans over
	var travelled := 0.0
	for k in Island.ROAD.size() - 1:
		var a: Vector2 = Island.ROAD[k]
		var b: Vector2 = Island.ROAD[k + 1]
		var length := a.distance_to(b)
		var dir := (b - a) / length
		var side := Vector2(-dir.y, dir.x) * (Island.ROAD_HALF_WIDTH + 1.0)
		var t := 0.0
		while t < length:
			var p := a + dir * t + side
			# Not in the way of the driveway, where the car pulls out onto the road,
			# nor in the mouth of a side street.
			var by_driveway := p.distance_to(Vector2(HouseExterior.GARAGE.get_center().x, 27.0)) < 7.0
			var by_street := TownPlan.street_distance(p) < TownPlan.STREET_HALF_WIDTH + 2.0
			if travelled + t > 14.0 and not by_driveway and not by_street:
				spots.append(Vector3(p.x, 0, p.y))
				spot_roads.append(a + dir * t)
			t += LAMP_SPACING
		travelled += length
	for k in spots.size():
		var spot := spots[k]
		var y := _island.height_at(spot.x, spot.z)
		if absf(spot.z - ROAD_Z) > Island.ROAD_HALF_WIDTH and spot.x > STATION.end.x + 0.6 and spot.x < Island.TOWN.end.x - 1.6:
			y = Island.FLAT + 0.13  # on the town pavement, not sunk into it
		street_lamp(Vector3(spot.x, y, spot.z), spot_roads[k])


## Strings of lanterns and pennants over Main Street, each between two posts.
func _build_garlands() -> void:
	for k in GARLANDS.size():
		var path := Drawn.MODELS + "props/garland%d.glb" % (k % 2)
		if not ResourceLoader.exists(path):
			return
		var garland := StaticBody3D.new()
		garland.name = "Garland"
		garland.position = Vector3(GARLANDS[k], Island.FLAT + 0.13, ROAD_Z)
		root.add_child(garland, true)
		garland.add_child((load(path) as PackedScene).instantiate())
		for side: float in [-1.0, 1.0]:
			garland.add_child(Build.cylinder_shape(0.12, 7.0, Vector3(0, 3.5, side * 6.35)))


## One of our own models for the town (tools/town/), at its real size; null if
## its file is missing (callers build a box one).
static func prop(prop_name: String) -> Node3D:
	var path := Drawn.MODELS + "props/%s.glb" % prop_name
	return (load(path) as PackedScene).instantiate() as Node3D if ResourceLoader.exists(path) else null


## A Kenney model, scaled; null if the file is missing (callers fall back).
static func kenney_model(kenney_path: String, scale: Vector3) -> Node3D:
	var path := Drawn.model_path(kenney_path)
	if not ResourceLoader.exists(path):
		push_warning("Town: %s is missing, using the built-in one." % path)
		return null
	var scene := load(path) as PackedScene
	var node := scene.instantiate() as Node3D if scene else null
	if node:
		node.scale = scale
	return node


## A street lamp at pos, its arm reaching out over the road (towards `road`).
## with_light false: the head glows at night but casts no light (cheaper,
## for every other lamp on the side streets).
func street_lamp(pos: Vector3, road: Vector2, with_light := true, parent: Node3D = null) -> void:
	var lamp := StaticBody3D.new()
	lamp.name = "StreetLamp"
	lamp.position = pos
	(parent if parent else root).add_child(lamp, true)
	var look := kenney_model(LAMP_MODEL, Vector3.ONE * LAMP_SCALE)
	if look:
		var out := road - Vector2(pos.x, pos.z)
		lamp.rotation.y = atan2(-out.x, -out.y)  # the model's arm points down -z
		lamp.add_child(look)
		lamp.add_child(Build.cylinder_shape(0.18, 4.6, Vector3(0, 2.3, 0)))
		var head := Vector3(0, 4.35, -1.3)  # under the end of the arm
		var bulb := Vector3(0.3, 0.03, 0.3)
		var bulb_at := head + Vector3(0, -0.04, 0)
		if Drawn.model_path(LAMP_MODEL) != LAMP_MODEL:  # inside the drawn lantern's cage
			bulb = Vector3(0.20, 0.36, 0.20)
			bulb_at = Vector3(0, 3.84, -1.3)
			head.y = 3.8
		var glow := Build.box_mesh(bulb, Build.glow_material(Color(1.0, 0.72, 0.36), 1.6), bulb_at)
		_night_glow(lamp, glow)
		if with_light:
			_lamp_light(lamp, head + Vector3(0, -0.25, 0))
		return
	var metal := Materials.surface("metal", Color(0.2, 0.2, 0.22))
	lamp.add_child(Build.cylinder_mesh(0.07, 4.6, metal, Vector3(0, 2.3, 0)))
	lamp.add_child(Build.cylinder_shape(0.1, 4.6, Vector3(0, 2.3, 0)))
	lamp.add_child(Build.box_mesh(Vector3(0.5, 0.12, 0.28), metal, Vector3(0, 4.62, 0)))
	var bulb_off := Build.material(Color(0.6, 0.6, 0.55), 0.3)
	var bulb_on := Build.glow_material(Color(1.0, 0.85, 0.6), 3.0)
	lamp.add_child(Build.box_mesh(Vector3(0.4, 0.03, 0.22), bulb_off, Vector3(0, 4.55, 0)))
	var glow := Build.box_mesh(Vector3(0.4, 0.03, 0.22), bulb_on, Vector3(0, 4.548, 0))
	_night_glow(lamp, glow)
	if with_light:
		_lamp_light(lamp, Vector3(0, 4.3, 0))


func _lamp_light(lamp: Node3D, at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color(1.0, 0.8, 0.55)
	light.light_energy = 1.6
	light.omni_range = 11.0
	light.omni_attenuation = 1.2
	light.light_cull_mask = DayNight.OUTSIDE
	light.distance_fade_enabled = true
	light.distance_fade_begin = 55.0
	light.distance_fade_length = 15.0
	light.visible = false
	lamp.add_child(light)
	night_lights.append(light)
