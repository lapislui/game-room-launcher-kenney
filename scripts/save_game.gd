class_name SaveGame
extends RefCounted
## Remembers the house and the island between runs: where you are, the time of day, which doors, drawers and lights are
## open or on, the TV and radio, where every loose object is, and the car:
## where it's parked, its fuel, lights, radio and what's on its seat. Also
## your backpack, everything you've put down (panels, planters, crates and
## what's in them), goods lying around, and the car's boot and condition.
## Game cases aren't saved: they live on their shelves, built from the library.
##
## Saved as JSON at user://save.json, written to a temporary file first and
## then moved over the old one, so a crash mid-write can't leave a half file.
##
## When what's saved changes shape: raise VERSION and add a step to STEPS that
## turns the version before into it. Old saves are brought up to date as they're
## loaded, and a copy of the old file is kept next to it. A save that can't be
## read, or from a newer game, is put aside too, never written over.

const DEFAULT_PATH := "user://save.json"
const VERSION := 1
## version -> what turns a save of that version into the next one (Dictionary -> Dictionary).
static var STEPS: Dictionary[int, Callable] = {}
## The jerrycan's name in saves, from when the garage was always there.
const JERRYCAN := "World/HouseExterior/Garage/Jerrycan"

var path := DEFAULT_PATH
var last_error := ""


func _init(save_path := DEFAULT_PATH) -> void:
	path = save_path


## Gives every loose object a stable name to be saved under (its path when the
## world was built). Call once after building, before anything moves.
static func tag_objects(main: Node) -> void:
	for item in _loose_objects(main):
		item.set_meta("home_parent", item.get_parent())
		if not item.has_meta("save_id"):
			item.set_meta("save_id", str(main.get_path_to(item)))


## Which doors under a node stand open: node path (or "garage") -> open.
static func doors_in(main: Node, under: Node) -> Dictionary:
	var out := {}
	for door in under.find_children("*", "AnimatableBody3D", true, false):
		if door.has_method("_set_swing"):
			out[str(main.get_path_to(door))] = door.is_open
		elif door.name == "GarageDoor":
			out["garage"] = door.is_open
	return out


static func set_doors(main: Node, doors: Dictionary) -> void:
	for key: String in doors:
		var open := bool(doors[key])
		var door: Node = main.world.find_child("GarageDoor", true, false) if key == "garage" else main.get_node_or_null(NodePath(key))
		if door == null:
			continue
		if door.has_method("_set_swing"):
			door.is_open = open
			door._set_swing(door.OPEN_ANGLE if open else 0.0)
		elif key == "garage" and open != door.is_open:
			door.is_open = open
			door._set_closed_amount(0.0 if open else 1.0)


func save(main: Node) -> bool:
	var data := collect(main)
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		last_error = "Couldn't save the game (%s)." % error_string(FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var err := DirAccess.rename_absolute(temp, path)
	if err != OK:
		last_error = "Couldn't save the game (%s)." % error_string(err)
		return false
	return true


## Loads the save if there is one. Returns true if a save was applied.
func load_into(main: Node) -> bool:
	last_error = ""
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		var kept := put_aside("unreadable")
		last_error = "The saved game couldn't be read, so the house starts fresh. It's kept as %s." % kept
		return false
	var data: Dictionary = parsed
	var version := int(data.get("version", 0))
	if version != VERSION:
		var kept := put_aside("v%d" % version)
		data = upgrade(data, STEPS, VERSION)
		if data.is_empty():
			last_error = ("The saved game is from a newer version, so the house starts fresh. It's kept as %s." if version > VERSION \
				else "The saved game is too old to read, so the house starts fresh. It's kept as %s.") % kept
			return false
	apply(main, data)
	return true


## `data` brought up to version `to`, a step at a time; {} if there's no way there.
static func upgrade(data: Dictionary, steps: Dictionary[int, Callable], to: int) -> Dictionary:
	var out := data.duplicate(true)
	var version := int(out.get("version", 0))
	while version < to:
		if not steps.has(version):
			return {}
		out = steps[version].call(out)
		version += 1
		out["version"] = version
	return out if version == to else {}


## Copies the save as it is, so nothing written later can lose it. Returns the copy's name.
func put_aside(why: String) -> String:
	var copy := "%s_%s_%s.json" % [path.get_basename(), why, Time.get_datetime_string_from_system().replace(":", "-")]
	if DirAccess.copy_absolute(path, copy) != OK:
		push_warning("SaveGame: couldn't keep a copy of %s." % path)
	return copy.get_file()


func delete() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


# ---------------------------------------------------------------- collect

func collect(main: Node) -> Dictionary:
	var player: Node3D = main.player
	var car: Car = main.car
	var planets: Planets = main.planets
	var data := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"hour": main.day_night.hour if main.day_night else 17.0,
		"player": {
			"position": _vec(player.global_position),
			"yaw": player.rotation.y,
			"pitch": player.head.rotation.x,
			"planet": planets.here,
			"flashlight": player.flashlight_on,
			"power": player.powers.current if player.powers else "",
			"forms": player.powers.picked.duplicate() if player.powers else {},
			"pet": main.pets.current if main.pets else "",
			"synvy": main.synvy_helper.mode if main.synvy_helper else SynvyHelper.WITH,
			"best_wave": main.monsters.best_wave if main.monsters else 0,
		},
		"doors": {},
		"drawers": {},
		"switches": {},
		"objects": {},
	}
	for door in main.find_children("*", "AnimatableBody3D", true, false):
		var key := str(main.get_path_to(door))
		if door.get("contents") != null:
			data["drawers"][key] = door.is_open
	data["doors"] = planets.island_doors.duplicate()
	data["doors"].merge(doors_in(main, main), true)
	data["switches"] = {
		"game_room_lights": main.game_room.light_switch.is_on,
		"bedroom_lights": main.bedroom.light_switch.is_on,
		"tv": main.tv.is_on,
		"radio": main.bedroom.radio.is_on,
	}
	data["curtains"] = main.game_room.curtains.map(func(c: Curtains) -> bool: return c.is_open)
	for item in _loose_objects(main):
		if not item.has_meta("save_id") or item.held:
			continue
		var entry := {"transform": _xform(item.global_transform), "planet": planets.of(item)}
		if item.get("litres") != null:
			entry["litres"] = item.litres
		data["objects"][item.get_meta("save_id")] = entry
	if car:
		var cargo := []
		for item in car.cargo:
			if is_instance_valid(item) and item.has_meta("save_id"):
				cargo.append(item.get_meta("save_id"))
		data["car"] = {
			"transform": _xform(car.global_transform),
			"fuel": car.fuel,
			"headlights": car.headlights_on,
			"radio": car.radio_on,
			"chase_camera": car.chase_camera,
			"cargo": cargo,
			"condition": car.condition,
			"boot": car.boot.to_data(),
		}
	if main.get("weather"):
		data["weather"] = main.weather.get_state()
		data["goals"] = main.goals.get_state()
		data["collectibles"] = main.collectibles.get_state()
		data["post"] = main.post.get_state()
		data["quests"] = main.quests.get_state()
	data["inventory"] = player.inventory.to_data()
	data["selected"] = player.selected
	var placed := []
	for planet: String in planets.things:
		for node in planets.placed(planet).get_children():
			if node is Placeable and not node.is_queued_for_deletion():
				placed.append({"planet": planet, "id": node.item_id, "transform": _xform(node.global_transform), "state": node.get_state()})
	if car:  # up on the roof rack: kept relative to the car
		for node in car.get_children():
			if node is Placeable and not node.is_queued_for_deletion():
				placed.append({"id": node.item_id, "transform": _xform(node.transform), "state": node.get_state(), "on_car": true})
	data["placed"] = placed
	var drops := []
	for planet: String in planets.things:
		for node in planets.dropped(planet).get_children():
			if node is ItemPickup and not node.is_queued_for_deletion() and not node.held:
				drops.append({"planet": planet, "id": node.item_id, "count": node.count, "data": node.data, "transform": _xform(node.global_transform)})
	data["drops"] = drops
	return data


# ---------------------------------------------------------------- apply

func apply(main: Node, data: Dictionary) -> void:
	var planets: Planets = main.planets
	Sfx.muted = true  # no door slams and clicks while the house is put back
	if main.day_night and data.has("hour"):
		main.day_night.set_hour(float(data["hour"]))
	var doors: Dictionary = data.get("doors", {})
	set_doors(main, doors)
	for key: String in doors:  # the island's, for when it's built
		if key == "garage" or key.begins_with("World/"):
			planets.island_doors[key] = bool(doors[key])
	var drawers: Dictionary = data.get("drawers", {})
	for key in drawers:
		var drawer: Node = main.get_node_or_null(NodePath(key))
		if drawer and drawer.get("contents") != null:
			drawer.is_open = bool(drawers[key])
			drawer.position.z = drawer._closed_z + (drawer.SLIDE if drawer.is_open else 0.0)
	var switches: Dictionary = data.get("switches", {})
	_set_toggle(main.game_room.light_switch, switches.get("game_room_lights"))
	_set_toggle(main.bedroom.light_switch, switches.get("bedroom_lights"))
	_set_toggle(main.tv, switches.get("tv"))
	_set_toggle(main.bedroom.radio, switches.get("radio"))
	var curtains: Variant = data.get("curtains")
	if curtains is Array:
		for i in mini(curtains.size(), main.game_room.curtains.size()):
			main.game_room.curtains[i].set_open(bool(curtains[i]), false)

	var by_id := {}
	for item in _loose_objects(main):
		if item.has_meta("save_id"):
			by_id[item.get_meta("save_id")] = item
	var objects: Dictionary = data.get("objects", {})
	for id in objects:
		var item: Pickable = by_id.get(id)
		if item == null:
			continue
		var entry: Dictionary = objects[id]
		var at := _to_xform(entry.get("transform", []), item.global_transform)
		var planet := _planet_of(main, entry, at.origin)
		if planet != planets.of(item):
			item.reparent(planets.things[planet])
		item.global_transform = at
		item.linear_velocity = Vector3.ZERO
		item.angular_velocity = Vector3.ZERO
		item.sleeping = true
		if entry.has("litres") and item.get("litres") != null:
			item.litres = float(entry["litres"])

	var car: Car = main.car
	var car_data: Dictionary = data.get("car", {})
	if car and not car_data.is_empty():
		car.global_transform = _to_xform(car_data.get("transform", []), car.global_transform)
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		car.fuel = clampf(float(car_data.get("fuel", car.fuel)), 0.0, Car.FUEL_CAPACITY)
		if bool(car_data.get("headlights", false)) != car.headlights_on:
			car.toggle_headlights()
		if bool(car_data.get("radio", false)) != car.radio_on:
			car.toggle_radio()
		car.chase_camera = bool(car_data.get("chase_camera", false))
		for id in car_data.get("cargo", []):
			if by_id.has(id):
				car.store(by_id[id])
		car.condition = clampf(float(car_data.get("condition", 1.0)), 0.0, 1.0)

	# Pocketed things are found by their save id; game cases by their exe.
	var find_object := func(ref: String) -> Pickable:
		if ref.begins_with("case:"):
			return main._case_for_exe(ref.substr(5)) as Pickable
		return by_id.get(ref)
	Placeable.object_finder = find_object
	if car and car_data.has("boot"):
		car.boot.from_data(car_data["boot"], find_object)
	if data.has("placed"):
		main.player.clear_focus()
		for planet: String in planets.things:
			for node in planets.placed(planet).get_children():
				node.free()
		if car:
			for node in car.get_children():
				if node is Placeable:
					node.free()
		for entry: Variant in data["placed"]:
			if not entry is Dictionary:
				continue
			var placed := Placeable.create(str(entry.get("id", "")))
			if placed == null:
				continue
			var state: Variant = entry.get("state", {})
			if entry.get("on_car", false) and car:
				car.add_child(placed)
				placed.transform = _to_xform(entry.get("transform", []), Transform3D.IDENTITY)
				car.add_collision_exception_with(placed)
				placed.set_state(state if state is Dictionary else {})
				Placeable.apply_layer(placed, 1 | 2 | DayNight.OUTSIDE)
				continue
			var at := _to_xform(entry.get("transform", []), Transform3D.IDENTITY)
			var planet := _planet_of(main, entry, at.origin)
			planets.placed(planet).add_child(placed)
			placed.global_transform = at
			placed.set_state(state if state is Dictionary else {})
			Placeable.apply_layer(placed, main.layer_on(planet, at.origin))
	if data.has("drops"):
		for planet: String in planets.things:
			for node in planets.dropped(planet).get_children():
				node.free()
		for entry: Variant in data["drops"]:
			if not entry is Dictionary or not ItemDB.has(str(entry.get("id", ""))):
				continue
			var extra: Variant = entry.get("data", {})
			var pickup := ItemPickup.make(str(entry["id"]), maxi(1, int(entry.get("count", 1))), extra if extra is Dictionary else {})
			var at := _to_xform(entry.get("transform", []), Transform3D.IDENTITY)
			var planet := _planet_of(main, entry, at.origin)
			planets.dropped(planet).add_child(pickup)
			pickup.global_transform = at
			Placeable.apply_layer(pickup, main.layer_on(planet, at.origin))
	if data.has("inventory"):
		var inv: Variant = data["inventory"]
		main.player.inventory.from_data(inv if inv is Array else [], find_object)
		main.player.select(clampi(int(data.get("selected", 0)), 0, 8))
	Placeable.object_finder = Callable()
	if main.get("weather"):
		if data.get("weather") is Dictionary:
			main.weather.set_state(data["weather"])
		if data.get("goals") is Dictionary:
			main.goals.set_state(data["goals"])
		if data.get("collectibles") is Array:
			main.collectibles.set_state(data["collectibles"])
		if data.get("post") is Dictionary:
			main.post.set_state(data["post"])
		if data.get("quests") is Dictionary:
			main.quests.set_state(data["quests"])

	var p: Dictionary = data.get("player", {})
	var player: Node3D = main.player
	if not p.is_empty():
		# You always start at home. If you were out on the island (or the save's
		# from before the moon and you were outside), that's in your room.
		var at := _to_vec(p.get("position", []), player.global_position)
		if planets.here == Planets.MOON and _planet_of(main, p, at) == Planets.MOON:
			player.global_position = at
			player.rotation.y = float(p.get("yaw", player.rotation.y))
			player.head.rotation.x = float(p.get("pitch", 0.0))
		player.velocity = Vector3.ZERO
		if bool(p.get("flashlight", false)) != player.flashlight_on:
			player.toggle_flashlight()
		if player.powers:
			player.powers.forms.reset()
			var picked: Dictionary = p.get("forms", {})
			for id: String in picked:
				player.powers.picked[id] = int(picked[id])
			player.powers.set_current(str(p.get("power", "")))
		if main.monsters:
			main.monsters.best_wave = int(p.get("best_wave", 0))
		if main.pets:
			main.pets.choose(str(p.get("pet", "")))
		if main.synvy_helper:
			main.synvy_helper.set_mode(str(p.get("synvy", SynvyHelper.WITH)), false)
	Sfx.muted = false


## The planet something was saved on. Saves from before the moon don't say:
## what was in the house is on the moon now, the rest stayed on the island.
static func _planet_of(main: Node, entry: Dictionary, at: Vector3) -> String:
	var planet := str(entry.get("planet", ""))
	if Planets.TITLES.has(planet):
		return planet
	return Planets.MOON if main._in_rooms(at) else Planets.ISLAND


static func _set_toggle(node: Node, wanted: Variant) -> void:
	if node != null and wanted != null and bool(wanted) != node.is_on:
		node.use(null)


static func _loose_objects(main: Node) -> Array[Pickable]:
	var found: Array[Pickable] = []
	for node in main.find_children("*", "RigidBody3D", true, false):
		if node is Pickable and node.get("kind") != "game":
			found.append(node)
	return found


static func _vec(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _to_vec(a: Variant, fallback: Vector3) -> Vector3:
	if a is Array and a.size() == 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


static func _xform(t: Transform3D) -> Array:
	var q := t.basis.get_rotation_quaternion()
	return [t.origin.x, t.origin.y, t.origin.z, q.x, q.y, q.z, q.w]


static func _to_xform(a: Variant, fallback: Transform3D) -> Transform3D:
	if not a is Array or a.size() != 7:
		return fallback
	var q := Quaternion(float(a[3]), float(a[4]), float(a[5]), float(a[6])).normalized()
	return Transform3D(Basis(q), Vector3(float(a[0]), float(a[1]), float(a[2])))
