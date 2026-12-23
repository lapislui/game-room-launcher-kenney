class_name AmbientEvents
extends Node3D
## Little things that happen around town near you, now and then:
##   busker     a resident plays guitar on the street or in the park
##   breakdown  a car's broken down by the kerb: lend a repair kit
##   groceries  someone's dropped their shopping: pick it up, hand it back
##   picnic     two friends on a blanket in the park, happy to share
## Each borrows nearby residents who are free (TownPeople.claim), builds its
## few props, and tidies everything away once it's over and you've moved on.
## Nothing is saved: the next one will be something else.

const KINDS := ["busker", "breakdown", "groceries", "picnic"]
const NEAR := 25.0  # metres from you, at least (so you come across it)
const FAR := 120.0  # and at most
const MAX_AT_ONCE := 2
const LASTS := 240.0  # real seconds an event stays on, unless it's done sooner
const TIDY_RANGE := 60.0  # it's only cleared away once you're this far off
const HOURS := {"busker": [9.0, 21.0], "breakdown": [7.0, 19.0], "groceries": [8.0, 19.0], "picnic": [11.0, 17.0]}
const SHOPPING := ["tomato", "tomato", "lettuce", "snack"]

signal started(event: Dictionary)
signal finished(event: Dictionary)

var main: Node
var enabled := true
var frequency := 1.0  # 0.25 (rare) .. 2 (often)
var frozen := false:
	set(value):
		frozen = value
		process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
		for e in current:
			var music: AudioStreamPlayer3D = e.get("music")
			if music:
				music.stream_paused = value
## The events on now: {kind, title, at (Vector3), root (Node3D), people,
## age, solved, ...}.
var current: Array[Dictionary] = []
var _wait := 45.0
var _last_hour := -1.0


func build(owner_main: Node) -> void:
	main = owner_main
	name = "AmbientEvents"


func _process(delta: float) -> void:
	if main == null or main.player == null:
		return
	var you: Vector3 = main.player.global_position
	var hour: float = main.day_night.hour if main.day_night else 12.0
	var moved := absf(angle_difference(hour / 24.0 * TAU, _last_hour / 24.0 * TAU)) / TAU * 24.0
	_last_hour = hour
	if moved > TownPeople.JUMP:
		end_all(true)  # slept, or the clock was set: whatever was going on is long over
	for e in current.duplicate():
		if _due_elsewhere(e, hour):
			end(e)  # past its hours, or someone's shift is starting
			continue
		e["age"] = float(e["age"]) + delta
		if e["kind"] == "busker":
			_busker_tick(e, you, delta)
		var over := float(e["age"]) > LASTS or bool(e["solved"]) and float(e["age"]) > float(e.get("solved_at", 0.0)) + 30.0
		if over and you.distance_to(e["at"]) > TIDY_RANGE:
			end(e)
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(90.0, 200.0) / maxf(frequency, 0.1)
		if enabled and current.size() < MAX_AT_ONCE:
			var kinds := KINDS.duplicate()
			kinds.shuffle()
			for kind: String in kinds:
				if not start(kind).is_empty():
					break


## Starts one now if it can (the right time of day, a place in range, people
## free): returns the event, or {}.
func start(kind: String) -> Dictionary:
	if not enabled or main.day_night == null or main.town_people == null:
		return {}
	var hour: float = main.day_night.hour
	var hours: Array = HOURS[kind]
	if hour < float(hours[0]) or hour >= float(hours[1]):
		return {}
	if kind == "picnic" and main.weather and main.weather.rain > 0.1:
		return {}
	for e in current:
		if e["kind"] == kind:
			return {}  # one of each at a time
	var you: Vector3 = main.player.global_position
	var e := {"kind": kind, "age": 0.0, "solved": false, "people": [], "props": []}
	var ok := false
	match kind:
		"busker":
			ok = _start_busker(e, you, hour)
		"breakdown":
			ok = _start_breakdown(e, you, hour)
		"groceries":
			ok = _start_groceries(e, you, hour)
		"picnic":
			ok = _start_picnic(e, you, hour)
	if not ok:
		_clear(e)
		return {}
	World._set_outside_layer(e["root"])
	current.append(e)
	started.emit(e)
	return e


## Its hours are over, or one of its people has to be at work now.
func _due_elsewhere(e: Dictionary, hour: float) -> bool:
	var hours: Array = HOURS[e["kind"]]
	if hour < float(hours[0]) or hour >= float(hours[1]):
		return true
	for person: Townsperson in e["people"]:
		if is_instance_valid(person) and person.work != "" and Residents.is_open(person.work, hour):
			return true
	return false


## Over: everyone back to their day, the props gone.
func end(e: Dictionary, snap := false) -> void:
	current.erase(e)
	_clear(e, snap)
	finished.emit(e)


func _clear(e: Dictionary, snap := false) -> void:
	for person: Townsperson in e["people"]:
		if is_instance_valid(person):
			main.town_people.release(person, snap)
	for prop: Node in e["props"]:
		if is_instance_valid(prop):
			prop.queue_free()
	if e.has("spot"):
		main.traffic.reserved_spots.erase(int(e["spot"]))
	var root: Node3D = e.get("root")
	if root and is_instance_valid(root):
		root.queue_free()


## A planner reminder needs `person`, who's in an event: the event ends (its
## props go) and they're free to go, without snapping them anywhere.
func let_go(person: Townsperson) -> void:
	for e in current.duplicate():
		if person in (e["people"] as Array):
			end(e)


func end_all(snap := false) -> void:
	for e in current.duplicate():
		end(e, snap)


# ---------------------------------------------------------------- places

## A spot from `spots` between NEAR and FAR from you (the nearest such), or INF.
func _spot_in_range(spots: Array, you: Vector3) -> Vector2:
	var me := Vector2(you.x, you.z)
	var best := Vector2(INF, INF)
	var best_d := INF
	for p: Vector2 in spots:
		var d := p.distance_to(me)
		if d >= NEAR and d <= FAR and d < best_d and not _near_other(p):
			best_d = d
			best = p
	return best


func _near_other(p: Vector2) -> bool:
	for e in current:
		var at: Vector3 = e["at"]
		if Vector2(at.x, at.z).distance_to(p) < 20.0:
			return true
	return false


## The free residents nearest `p`, `n` of them (fewer if not enough are free).
func _borrow(p: Vector2, n: int, hour: float) -> Array[Townsperson]:
	var free: Array[Townsperson] = main.town_people.free_for_event(hour)
	free.sort_custom(func(a: Townsperson, b: Townsperson) -> bool:
		return Vector2(a.global_position.x, a.global_position.z).distance_to(p) < Vector2(b.global_position.x, b.global_position.z).distance_to(p))
	return free.slice(0, n)


func _root(e: Dictionary, at: Vector2, title: String) -> Node3D:
	var root := Node3D.new()
	root.name = str(e["kind"]).capitalize().replace(" ", "")
	add_child(root)
	root.global_position = Vector3(at.x, main.town_people.ground_at(at.x, at.y), at.y)
	e["root"] = root
	e["at"] = root.global_position
	e["title"] = title
	return root


static func _face_angle(face: Vector2) -> float:
	return atan2(face.x, face.y)


# ---------------------------------------------------------------- busker

func _start_busker(e: Dictionary, you: Vector3, hour: float) -> bool:
	var spots: Array = TownPlaces.area("park") + TownPlaces.area("stroll")
	var at := _spot_in_range(spots, you)
	if at.x == INF:
		return false
	var who := _borrow(at, 1, hour)
	if who.is_empty():
		return false
	var person := who[0]
	var face := (Vector2(you.x, you.z) - at).normalized()
	var root := _root(e, at, "%s busking" % person.person_name)
	root.rotation.y = _face_angle(face)
	# An open guitar case in front, a few coins in it.
	var case_mat := Build.material(Color(0.15, 0.12, 0.1), 0.7)
	root.add_child(Build.box_mesh(Vector3(0.4, 0.08, 1.0), case_mat, Vector3(0, 0.04, 0.9)))
	root.add_child(Build.box_mesh(Vector3(0.34, 0.02, 0.9), Build.material(Color(0.55, 0.12, 0.14), 0.9), Vector3(0, 0.085, 0.9)))
	var gold := Build.material(Color(0.95, 0.78, 0.3), 0.3, 0.8)
	for k in 4:
		root.add_child(Build.box_mesh(Vector3(0.05, 0.01, 0.05), gold, Vector3(randf_range(-0.1, 0.1), 0.1, 0.75 + k * 0.08)))
	main.town_people.claim(person, {"point": at, "face": face, "pose": "strum"}, {
		"prompt": "Listen a while",
		"use": func(player: Node) -> String:
			player.did("busker")
			return ["Thanks for stopping! This one's an old harbour tune.", "Any requests? I know four chords, so choose wisely.", "Practising for the summer fair. Am I in tune?"][randi() % 3],
	})
	_hold_guitar(e, person)
	e["people"] = who
	var music := AudioStreamPlayer3D.new()
	music.name = "Music"
	if Sfx.ready("busker"):
		music.stream = Sfx.stream("busker")
	music.unit_size = 5.0
	music.max_distance = 50.0
	music.bus = Effects.world_bus()
	root.add_child(music)
	e["music"] = music
	e["listened"] = 0.0
	return true


## A guitar in their hands (on them, so it goes where they go).
func _hold_guitar(e: Dictionary, person: Townsperson) -> void:
	var guitar := Node3D.new()
	guitar.name = "Guitar"
	var wood := Build.material(Color(0.62, 0.38, 0.18), 0.5)
	guitar.add_child(Build.box_mesh(Vector3(0.36, 0.42, 0.1), wood, Vector3.ZERO))
	guitar.add_child(Build.box_mesh(Vector3(0.06, 0.5, 0.04), Build.material(Color(0.25, 0.15, 0.08), 0.5), Vector3(0, 0.45, 0)))
	guitar.add_child(Build.box_mesh(Vector3(0.1, 0.1, 0.02), Build.material(Color(0.1, 0.08, 0.06), 0.8), Vector3(0, 0.02, 0.055)))
	guitar.position = Vector3(0.0, 0.55, -0.42)  # just out in front of the (chunky) body
	guitar.rotation = Vector3(0, 0, deg_to_rad(-60.0))
	person.add_child(guitar)
	World._set_outside_layer(guitar)
	(e["props"] as Array).append(guitar)


func _busker_tick(e: Dictionary, you: Vector3, delta: float) -> void:
	var music: AudioStreamPlayer3D = e["music"]
	var person: Townsperson = (e["people"] as Array)[0]
	if music.stream == null and Sfx.ready("busker"):
		music.stream = Sfx.stream("busker")
	var gain: float = main.town_sounds.level if main.town_sounds else 0.8
	music.volume_db = linear_to_db(maxf(gain, 0.0001)) - 6.0
	var playing: bool = is_instance_valid(person) and person.plan.get("pose", "") == "strum" and person.arrived() and gain > 0.001
	if playing and music.stream and not music.playing:
		music.play()
	elif not playing and music.playing:
		music.stop()
	if playing and you.distance_to(e["at"]) < 12.0:
		e["listened"] = float(e["listened"]) + delta
		if float(e["listened"]) > 20.0 and not bool(e["solved"]):
			e["solved"] = true
			e["solved_at"] = e["age"]
			main.player.did("busker")
			main.player.toast("You stopped to listen to %s play." % person.person_name)


# ---------------------------------------------------------------- breakdown

func _start_breakdown(e: Dictionary, you: Vector3, hour: float) -> bool:
	var traffic: TownTraffic = main.traffic
	if traffic == null:
		return false
	var spots: Array = TrafficLanes.parking_spots()
	var me := Vector2(you.x, you.z)
	var best := -1
	var best_d := INF
	for k in spots.size():
		var c: Vector2 = spots[k][0]
		var d := c.distance_to(me)
		if d < NEAR or d > FAR or d >= best_d or traffic._spot_taken.has(k) or traffic.reserved_spots.has(k) or traffic.fleet.visiting(k) or _near_other(c):
			continue
		best = k
		best_d = d
	if best < 0:
		return false
	var c: Vector2 = spots[best][0]
	var heading: Vector2 = spots[best][1]
	var who := _borrow(c, 1, hour)
	if who.is_empty():
		return false
	traffic.reserved_spots[best] = true
	e["spot"] = best
	var person := who[0]
	var root := _root(e, c, "%s's car's broken down" % person.person_name)
	root.rotation.y = _face_angle(heading)
	var body := StaticBody3D.new()
	body.name = "Car"
	root.add_child(body)
	var model := TownTraffic.car_model(TownTraffic.MODEL_DIR + str(TownTraffic.MODELS[hash(person.person_name) % TownTraffic.MODELS.size()]) + ".glb")
	var box := AABB(Vector3(-1.0, 0, -2.0), Vector3(2.0, 1.5, 4.0))
	if model:
		body.add_child(model)
		box = TownTraffic.model_box(model)
	else:
		body.add_child(Build.box_mesh(box.size, Build.material(Color(0.5, 0.6, 0.7), 0.5), box.get_center()))
	body.add_child(Build.box_shape(box.size * Vector3(1, 0.85, 1), box.get_center() - Vector3(0, box.size.y * 0.075, 0)))
	# The bonnet propped open, and the hazard lights blinking.
	var hood := Build.box_mesh(Vector3(box.size.x * 0.8, 0.05, box.size.z * 0.28), Build.material(Color(0.2, 0.2, 0.22), 0.6), Vector3(0, box.size.y * 0.75, box.end.z - box.size.z * 0.2), Vector3(deg_to_rad(-50.0), 0, 0))
	body.add_child(hood)
	var hazards: Array[MeshInstance3D] = []
	var amber := Build.glow_material(Color(1.0, 0.6, 0.1), 3.0)
	for side: float in [-1.0, 1.0]:
		for end_z: float in [box.end.z + 0.02, box.position.z - 0.02]:
			var lamp := Build.box_mesh(Vector3(0.14, 0.1, 0.04), amber, Vector3(side * (box.size.x / 2.0 - 0.2), box.size.y * 0.45, end_z))
			body.add_child(lamp)
			hazards.append(lamp)
	e["hazards"] = hazards
	var blink := Timer.new()
	blink.wait_time = 0.5
	blink.autostart = true
	blink.timeout.connect(func() -> void:
		for lamp in hazards:
			lamp.visible = not lamp.visible and not bool(e["solved"]))
	root.add_child(blink)
	# The owner stands at the open bonnet, tinkering.
	var front := c + heading * (box.end.z + 0.7)
	main.town_people.claim(person, {"point": front, "face": -heading, "pose": "tinker"}, {
		"prompt": "Help with the car",
		"use": func(player: Node) -> String: return _breakdown_help(e, player),
	})
	e["people"] = who
	e["hood"] = hood
	return true


func _breakdown_help(e: Dictionary, player: Node) -> String:
	if bool(e["solved"]):
		return "Purring like a kitten. Thanks again!"
	if not _take(player, "repair_kit", 1):
		return "It just won't start. You wouldn't have a repair kit on you? The gas station sells them."
	e["solved"] = true
	e["solved_at"] = e["age"]
	(e["hood"] as Node3D).rotation.x = 0.0
	(e["hood"] as Node3D).position.y -= 0.25
	player.give("seeds_sunflower", 3)
	player.did("help_breakdown")
	var person: Townsperson = (e["people"] as Array)[0]
	main.town_people.claimed[person.person_name] = {"point": person.plan["point"], "face": person.plan["face"]}  # done tinkering
	person.set_plan(main.town_people.claimed[person.person_name])
	return "You're a lifesaver! Here, sunflower seeds from my garden. They grow like anything."


# ---------------------------------------------------------------- groceries

func _start_groceries(e: Dictionary, you: Vector3, hour: float) -> bool:
	var at := _spot_in_range(TownPlaces.area("stroll"), you)
	if at.x == INF:
		return false
	var who := _borrow(at, 1, hour)
	if who.is_empty():
		return false
	var person := who[0]
	var root := _root(e, at, "%s dropped their shopping" % person.person_name)
	# The torn bag, and the shopping rolled about.
	root.add_child(Build.box_mesh(Vector3(0.32, 0.38, 0.22), Build.material(Color(0.72, 0.58, 0.4), 0.9), Vector3(0, 0.12, 0), Vector3(deg_to_rad(80.0), 0.3, 0)))
	var pickups: Array[ItemPickup] = []
	for k in SHOPPING.size():
		var pickup := ItemPickup.make(SHOPPING[k], 1)
		var angle := k * TAU / SHOPPING.size() + randf_range(-0.4, 0.4)
		var spot := at + Vector2.from_angle(angle) * randf_range(1.2, 2.6)
		root.add_child(pickup)
		pickup.global_position = Vector3(spot.x, main.town_people.ground_at(spot.x, spot.y) + 0.15, spot.y)
		pickup.freeze = true  # lies where it rolled until you pick it up
		pickups.append(pickup)
	e["pickups"] = pickups
	e["returned"] = 0
	main.town_people.claim(person, {"point": at + Vector2(0.9, 0.0), "face": Vector2(-1, 0), "pose": "wave"}, {
		"prompt": "Hand back the shopping",
		"use": func(player: Node) -> String: return _groceries_help(e, player),
	})
	e["people"] = who
	return true


func _groceries_help(e: Dictionary, player: Node) -> String:
	if bool(e["solved"]):
		return "All there! You're very kind."
	var needed := {}
	for id: String in SHOPPING:
		needed[id] = int(needed.get(id, 0)) + 1
	var still := SHOPPING.size() - int(e["returned"])
	for id: String in needed:
		var want := int(needed[id]) - int(e.get("back_" + id, 0))
		var got := mini(want, player.inventory.count_of(id))
		if got > 0 and _take(player, id, got):
			e["back_" + id] = int(e.get("back_" + id, 0)) + got
			e["returned"] = int(e["returned"]) + got
	still = SHOPPING.size() - int(e["returned"])
	if still > 0:
		return "Oh, my shopping's everywhere! %d more bits rolled off somewhere." % still if int(e["returned"]) > 0 else "Oh no, the bag split! Could you help me pick it up?"
	e["solved"] = true
	e["solved_at"] = e["age"]
	player.give("coffee", 1)
	player.did("help_groceries")
	var person: Townsperson = (e["people"] as Array)[0]
	main.town_people.claimed[person.person_name] = {"point": person.plan["point"], "face": person.plan["face"]}
	person.set_plan(main.town_people.claimed[person.person_name])
	return "That's everything, thank you! Have a coffee on me, I got two."


# ---------------------------------------------------------------- picnic

func _start_picnic(e: Dictionary, you: Vector3, hour: float) -> bool:
	var at := _spot_in_range(TownPlaces.area("park"), you)
	if at.x == INF:
		return false
	var who := _borrow(at, 2, hour)
	if who.size() < 2:
		return false
	var root := _root(e, at, "%s and %s's picnic" % [who[0].person_name, who[1].person_name])
	root.add_child(Build.box_mesh(Vector3(2.0, 0.02, 1.6), Build.material(Color(0.85, 0.25, 0.25), 0.95), Vector3(0, 0.01, 0)))
	for k in 4:  # gingham: paler squares
		root.add_child(Build.box_mesh(Vector3(0.5, 0.021, 0.4), Build.material(Color(0.97, 0.9, 0.88), 0.95), Vector3(-0.75 + k * 0.5, 0.012, -0.2 + (k % 2) * 0.4)))
	root.add_child(Build.box_mesh(Vector3(0.45, 0.28, 0.3), Build.material(Color(0.7, 0.5, 0.28), 0.8), Vector3(0, 0.14, 0)))
	root.add_child(Build.box_mesh(Vector3(0.5, 0.04, 0.06), Build.material(Color(0.55, 0.38, 0.2), 0.8), Vector3(0, 0.36, 0)))
	e["shared"] = false
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var spot := at + Vector2(side * 0.65, 0.0)
		main.town_people.claim(who[k], {"point": spot, "face": Vector2(-side, 0), "sit": true}, {
			"prompt": "Say hello",
			"use": func(player: Node) -> String: return _picnic_hello(e, player),
		})
	e["people"] = who
	return true


func _picnic_hello(e: Dictionary, player: Node) -> String:
	if bool(e["shared"]):
		return "Isn't it a lovely day for it?"
	e["shared"] = true
	e["solved"] = true
	e["solved_at"] = e["age"]
	player.give("snack", 1)
	player.did("picnic")
	return "Hello! Join us for a bit? Here, we made far too many sandwiches."


# ---------------------------------------------------------------- helpers

## Takes `n` of `id` from the player's backpack; false (and nothing taken)
## if they haven't got that many.
static func _take(player: Node, id: String, n: int) -> bool:
	var inventory: Inventory = player.inventory
	if inventory.count_of(id) < n:
		return false
	var left := n
	for i in inventory.slots.size():
		var s: Variant = inventory.get_slot(i)
		if left > 0 and s != null and s["id"] == id:
			left -= inventory.take(i, left)
	return true


func apply_world(world: Dictionary) -> void:
	enabled = bool(world.get("events", enabled))
	frequency = float(world.get("event_rate", frequency))
	if not enabled:
		end_all()
