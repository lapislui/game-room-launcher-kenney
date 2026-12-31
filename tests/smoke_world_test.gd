extends "res://tests/smoke_base.gd"
## The island, the town plan and the car.
##   godot --headless --fixed-fps 60 --path . --script res://tests/smoke_world_test.gd


func _checks() -> void:
	await _main.planets.go(Planets.ISLAND)
	await _frames(30)
	await _check_world()
	await _check_car()


## The island outside: terrain under the plot, walking out of the front door,
## day and night, the garage door, and the world following the graphics mode.
## The planned town: every lot built, on flat ground, clear of the streets
## and of every other lot; no tree or rock grows on a street or in a building.
func _check_town(island: Island) -> void:
	var lots := TownPlan.lots()
	if lots.size() < 40:
		_fail("The town should have at least 40 lots, has %d" % lots.size())
	var rects: Array[Rect2] = []
	var houses := 0
	for lot in lots:
		var rect := TownPlan.lot_rect(lot)
		var problem := TownPlan.lot_problem(rect, rects)
		if not problem.is_empty():
			_fail("Town lot %s: %s" % [lot["id"], problem])
		rects.append(rect)
		var at: Vector2 = lot["at"]
		if absf(island.height_at(at.x, at.y) - Island.FLAT) > 0.05:
			_fail("Town lot %s isn't on flat ground (%.2f)" % [lot["id"], island.height_at(at.x, at.y)])
		if not ResourceLoader.exists(lot["model"]):
			_fail("Town lot %s's model %s is missing" % [lot["id"], lot["model"]])
		if not _main.has_node("World/Town/Districts/%s" % lot["id"]):
			_fail("Town lot %s wasn't built" % lot["id"])
		if lot["kind"] == "house":
			houses += 1
	if houses < 25:
		_fail("The suburbs should have at least 25 houses, have %d" % houses)
	for path in ["Streets", "StreetPavements", "TownHall", "PoliceStation", "FireStation", "Hospital", "School", "Library",
			"CentralPark/Fountain", "CentralPark/Playground", "SportsField", "Harbour/Quay", "Harbour/Pier0", "Harbour/Lighthouse", "Harbour/Crane"]:
		if not _main.has_node("World/Town/Districts/" + path):
			_fail("The town is missing %s" % path)
	for street: Array in TownPlan.STREETS:
		for end: Vector2 in street:
			if absf(island.height_at(end.x, end.y) - Island.FLAT) > 0.05:
				_fail("Street end %s isn't flat (%.2f)" % [end, island.height_at(end.x, end.y)])
	# The piers reach the sea.
	var pier_end := Vector2(TownPlan.QUAY.end.x + TownPlan.PIER_LENGTH, TownPlan.PIERS[1])
	if island.height_at(pier_end.x, pier_end.y) > Island.SEA_LEVEL - 1.0:
		_fail("The piers should end over the sea (%.2f there)" % island.height_at(pier_end.x, pier_end.y))
	var bad := 0
	for mm: MultiMeshInstance3D in _main.nature.find_children("*", "MultiMeshInstance3D", true, false):
		var places: Array = mm.get_meta("places")
		if places.size() != mm.multimesh.instance_count:
			_fail("%s has %d places for %d things" % [mm.name, places.size(), mm.multimesh.instance_count])
		for place: Transform3D in places:
			var p := place.origin
			var flat := Vector2(p.x, p.z)
			if Island.road_distance(flat) < TownPlan.STREET_HALF_WIDTH + 0.5:
				bad += 1
			for rect in rects:
				if rect.has_point(flat):
					bad += 1
	if bad > 0:
		_fail("%d trees, rocks or bushes grow on a street or inside a building" % bad)


func _check_world() -> void:
	var world: World = _main.world
	for path in ["World/Terrain", "World/Sea", "World/Boundary", "World/HouseExterior/Garage/GarageDoor",
			"World/HouseExterior/HomeDoor", "Moon/Yard/Mailbox", "World/Town/Road", "World/Nature", "DayNight/Sun", "DayNight/Moon"]:
		if not _main.has_node(path):
			_fail("World is missing %s" % path)
	var island := world.island
	if absf(island.height_at(0.0, 12.0) - Island.FLAT) > 0.01 or absf(island.height_at(120.0, 26.0) - Island.FLAT) > 0.01:
		_fail("The plot and the town should be flat")
	if island.height_at(Island.CENTER.x + Island.RADIUS + 30.0, Island.CENTER.y) > Island.SEA_LEVEL - 2.0:
		_fail("Past the shore the ground should be under the sea")
	if _main.nature.instance_count("pine") + _main.nature.instance_count("broadleaf") < 200:
		_fail("The island should have woods, found %d trees" % (_main.nature.instance_count("pine") + _main.nature.instance_count("broadleaf")))
	_check_town(island)

	# The terrain is solid where the height map says it is, hills included.
	var space := _player.get_world_3d().direct_space_state
	for spot in [Vector2(0.0, 12.0), Vector2(-60.0, 80.0), Vector2(60.0, -60.0)]:
		var expected := island.height_at(spot.x, spot.y)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(spot.x, expected + 40.0, spot.y), Vector3(spot.x, expected - 40.0, spot.y))
		ray.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or absf(float(hit.position.y) - expected) > 1.6:  # a tree or rock may stand there
			_fail("No ground at %s (expected y %.2f, hit %s)" % [spot, expected, str(hit.get("position"))])

	# Lights: only the outside is lit by the sun; the rooms' lamps stay in.
	if _main.day_night.sun.light_cull_mask != DayNight.OUTSIDE:
		_fail("The sun should only light the outside layer")
	for light: Light3D in _main.game_room.find_children("*", "Light3D", true, false):
		if light.light_cull_mask & DayNight.OUTSIDE:
			_fail("Room light %s shines outside" % light.name)
			break

	# Walk out of the front door.
	_main.day_night.paused = true
	_main.day_night.set_hour(13.0)
	var door: Node = _main.game_room.front_door
	if not door.is_open:
		door.use(_player)
	await _seconds(0.8)
	_player.input_locked = false
	_player.global_position = Vector3(GameRoom.FRONT_DOOR_X, 0.05, 3.6)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = PI  # facing south, out of the door
	Input.action_press("move_forward")
	await _seconds(1.6)
	Input.action_release("move_forward")
	await _seconds(0.3)
	var pos := _player.global_position
	if pos.z < 5.5 or _main.is_indoors(pos):
		_fail("Couldn't walk out of the front door (ended at %s)" % pos)
	if absf(pos.y) > 0.3:
		_fail("Outside, the player should stand on the porch or lawn (y %.2f)" % pos.y)
	await _seconds(1.0)
	var outdoor: Array = _main.day_night.outdoor_ambient()
	if absf(_main._env.ambient_light_energy - float(outdoor[1])) > 0.05:
		_fail("Outside, the ambient light should be the sky's (%.2f vs %.2f)" % [_main._env.ambient_light_energy, outdoor[1]])
	if _main.get_viewport().get_camera_3d().far < 150.0:
		_fail("The camera should see across the island")

	# Day and night.
	var lamp: Node3D = world.night_lights[0]
	if lamp.visible or _main.day_night.is_night or not _main.day_night.sun.visible:
		_fail("At 13:00 it should be day: sun up, street lamps off")
	_main.day_night.set_hour(23.0)
	if not lamp.visible or not _main.day_night.is_night or _main.day_night.daylight > 0.05:
		_fail("At 23:00 it should be night with the lamps on")
	_main.day_night.set_hour(13.0)

	# The garage door rolls up and lets you in.
	var garage_door: Node = _main.find_child("GarageDoor", true, false)
	garage_door.use(_player)
	await _seconds(2.0)
	if not garage_door.is_open or garage_door._shape.size.y > 0.3:
		_fail("The garage door should roll up")
	garage_door.use(_player)
	if not String(_main.find_child("Mailbox", true, false).get_prompt()).contains("Mailbox"):
		_fail("The mailbox should say what it is")

	# Graphics: battery draws fewer trees, less far, than high.
	_main.settings.graphics = "high"
	_main.apply_graphics()
	var high_far: float = _player.camera.far
	var tree_node: MultiMeshInstance3D = _main.nature.find_children("pine_*", "MultiMeshInstance3D", true, false)[0]
	var high_count: int = tree_node.multimesh.visible_instance_count
	_main.settings.graphics = "battery"
	_main.apply_graphics()
	if _player.camera.far >= high_far or tree_node.multimesh.visible_instance_count > high_count:
		_fail("Battery saver should draw less of the island than High")
	if not _main.day_night.sun.shadow_enabled:
		_fail("The sun keeps (cheap) shadows on battery")

	# Back inside for anything after this.
	_player.global_position = GameRoom.SPAWN
	_player.velocity = Vector3.ZERO
	door.use(_player)
	_main.day_night.paused = false


## The car: parked in the garage on its wheels; cargo; getting in; driving
## out; cameras, lights, radio; no getting out at speed; fuel running out;
## the jerrycan and the pump; righting itself.
func _check_car() -> void:
	var car: Car = _main.car
	var garage_door: Node = _main.find_child("GarageDoor", true, false)
	if car == null or not HouseExterior.GARAGE.has_point(Vector2(car.global_position.x, car.global_position.z)):
		_fail("The car should be in the garage")
		return
	if car._wheels_on_ground() < 4 or absf(car.global_position.y - car.ride_height()) > 0.12:
		_fail("The parked car should stand on its four wheels (y %.2f, %d wheels down)" % [car.global_position.y, car._wheels_on_ground()])
	if not car.get_prompt().contains("Get in"):
		_fail("Car prompt is '%s'" % car.get_prompt())

	# Put something in it.
	var pad: Pickable = _main.get_node("GameRoom/Gamepad")
	_player.pick_up(pad)
	_player.focused = car
	if not _player.current_prompt().contains("Put"):
		_fail("Holding something at the car should offer to put it in (prompt '%s')" % _player.current_prompt())
	_player._on_interact_pressed()
	_player._on_interact_released()
	if car.cargo.size() != 1 or pad.get_parent() != car:
		_fail("The gamepad should ride on the passenger seat")
	var pad_offset := car.to_local(pad.global_position)

	# Drive out of the garage.
	if not garage_door.is_open:
		garage_door.use(_player)
	await _seconds(1.8)
	_player.focused = car
	car.use(_player)
	if _player.driving != car or _player.get_viewport().get_camera_3d() != car.cockpit_camera:
		_fail("Getting in should put you in the driver's seat, looking out of the windscreen")
	if _main._hint_label.text != Glyphs.drive_hint(_main.DRIVE_HINT):
		_fail("In the car, the controls hint should show the driving keys")
	var start := car.global_position
	var fuel_before := car.fuel
	Input.action_press("move_forward")
	await _seconds(1.2)
	Input.action_release("move_forward")
	var moved := car.global_position - start
	if moved.z < 4.0 or car.speed_kmh() < 15.0:
		_fail("W should drive the car out of the garage (moved %s, %d km/h)" % [moved, car.speed_kmh()])
	if car.fuel >= fuel_before:
		_fail("Driving should burn fuel")
	if car.to_local(pad.global_position).distance_to(pad_offset) > 0.05:
		_fail("The gamepad should ride along in the car")
	if car.try_exit() or _player.driving != car:
		_fail("You shouldn't be able to get out at speed")
	if not _player.current_prompt().contains("Stop to get out"):
		_fail("While moving the hint should say to stop first (prompt '%s')" % _player.current_prompt())

	# Cameras, lights, radio.
	car.toggle_camera()
	if _player.get_viewport().get_camera_3d() != car.follow_camera:
		_fail("C should switch to the chase camera")
	car.toggle_camera()
	car.toggle_headlights()
	if not car._headlights[0].visible:
		_fail("L should switch the headlights on")
	car.toggle_headlights()
	car.toggle_radio()
	if not car._radio.playing:
		_fail("R should play the radio")
	car.toggle_radio()

	# Brake to a stop and get out.
	Input.action_press("move_back")
	await _seconds(1.5)
	Input.action_release("move_back")
	Input.action_press("jump")  # handbrake
	await _seconds(1.5)
	Input.action_release("jump")
	if not car.try_exit():
		_fail("Stopped, you should be able to get out (%.1f km/h)" % car.speed_kmh())
		return
	await _frames(4)
	if _player.driving != null or _player.collision_layer == 0 or _player.get_viewport().get_camera_3d() != _player.camera:
		_fail("Getting out should give you your legs and eyes back")
	if _main._hint_label.text != Glyphs.walk_hint(_main.WALK_HINT):
		_fail("Out of the car, the controls hint should be the walking keys again")
	if _player.global_position.distance_to(car.global_position) > 3.5:
		_fail("You should get out right beside the car")

	# Take the gamepad back out.
	_player.pick_up(pad)
	await _frames(3)
	if pad.get_parent() == car or car.cargo.has(pad):
		_fail("Picking the gamepad up should take it out of the car")
	_player.drop_held()

	# Out of fuel: the engine does nothing.
	await _seconds(1.5)  # let it settle on the handbrake
	car.fuel = 0.0
	car.use(_player)
	var parked_at := car.global_position
	Input.action_press("move_forward")
	await _seconds(1.0)
	Input.action_release("move_forward")
	if car.global_position.distance_to(parked_at) > 0.5:
		_fail("With an empty tank the car shouldn't drive (moved %.2f m)" % car.global_position.distance_to(parked_at))
	if not car.dashboard_text().contains("OUT OF FUEL"):
		_fail("The dashboard should say it's out of fuel")
	car.try_exit()

	# The jerrycan.
	var can: Pickable = _main.find_child("Jerrycan", true, false)
	_player.pick_up(can)
	_player.focused = car
	if not _player.current_prompt().contains("Pour"):
		_fail("Holding the jerrycan at the car should offer to pour (prompt '%s')" % _player.current_prompt())
	can.use_held(_player)
	if absf(car.fuel - 10.0) > 0.01 or can.litres > 0.0:
		_fail("Pouring the jerrycan should put its 10 litres in (fuel %.1f)" % car.fuel)

	# The pump: refills the can, fills the car.
	var pump: Node3D = _main.get_tree().get_nodes_in_group("fuel_pump")[0]
	_player.focused = pump
	can.use_held(_player)
	if can.litres < 10.0:
		_fail("RMB at the pump should fill the jerrycan")
	_player.drop_held()
	car.global_transform = Transform3D(Basis(), pump.global_position + Vector3(3.0, 0.6, 0))
	car.linear_velocity = Vector3.ZERO
	await _seconds(0.5)
	if not pump.get_prompt().contains("Fill up"):
		_fail("Parked at the pump, it should offer to fill up (prompt '%s')" % pump.get_prompt())
	pump.use(_player)
	await _seconds(5.0)
	if car.fuel < Car.FUEL_CAPACITY - 0.5:
		_fail("The pump should fill the tank (%.1f litres)" % car.fuel)

	# Rolled onto its roof: it rights itself.
	car.global_transform = Transform3D(Basis(Vector3.FORWARD, PI), car.global_position + Vector3(0, 1.0, 0))
	await _seconds(3.5)
	if car.global_basis.y.dot(Vector3.UP) < 0.8:
		_fail("The car should get back on its wheels after being flipped")
