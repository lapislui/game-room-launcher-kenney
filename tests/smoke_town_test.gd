extends "res://tests/smoke_base.gd"
## The town: residents, traffic, services, boats, events, the phone.
##   godot --headless --fixed-fps 60 --path . --script res://tests/smoke_town_test.gd


func _checks() -> void:
	await _main.planets.go(Planets.ISLAND)
	await _frames(30)
	await _check_town_life()
	await _check_traffic()
	await _check_services_and_boats()
	await _check_events_sounds_phone()


## Build mode: things snap to the grid on the ground, onto walls and onto the
## car's roof rack (riding along); building pieces snap to the 2 m grid, cost
## materials and give them back; then the title screen and the pause screen.
## The town's people: homes, routines, staff services, lights, interiors and
## the World settings.
func _check_town_life() -> void:
	var main: Node = _main
	var town: TownPeople = main.town_people
	var lights: HouseLights = town.lights
	var start := _player.global_position
	if town.people.size() != Residents.count() or lights == null:
		_fail("Everyone should be in town, with house lights (%d)" % town.people.size())
		return
	var homes := {}
	for person in town.people:
		if person.home_key.is_empty() or TownPlaces.door(person.home_key) == Vector2.ZERO:
			_fail("%s should have a home with a door (%s)" % [person.person_name, person.home_key])
		homes[person.home_key] = true
	if homes.size() < 20:
		_fail("People should be spread over the houses and flats (%d homes)" % homes.size())
	# Night: everyone but the night owls (and anyone on an errand) is home, inside.
	main.day_night.set_hour(23.5)
	await _seconds(0.7)
	var out_late: Array[String] = []
	for person in town.people:
		var owl: bool = Residents.spec(person.person_name)[4]
		if not owl and not person.on_duty() and (person.plan_key != "home" or not person.indoors or person.visible):
			out_late.append(person.person_name)
	if not out_late.is_empty():
		_fail("At 23:30 non-owls should be home indoors: %s" % str(out_late))
	main.day_night.set_hour(3.0)
	await _seconds(0.7)
	var errands := {}  # a porch light stays on for someone still out on an errand
	for person in town.people:
		if person.on_duty():
			errands[person.home_key] = true
	for key: String in lights._houses:
		if not lights.state_of(key).is_empty() or (lights.porch_on(key) and not errands.has(key)):
			_fail("At 3:00 everyone's asleep: %s should be dark (%s)" % [key, lights.state_of(key)])
			break
	main.day_night.set_hour(20.5)
	await _seconds(0.7)
	var lit := 0
	for key: String in lights._houses:
		if lights.state_of(key) == "lit":
			lit += 1
	if lit < 8:
		_fail("At 20:30 most homes should have lit windows (%d)" % lit)
	# Morning: staff are at work.
	main.day_night.set_hour(10.0)
	await _seconds(0.7)
	var absent: Array[String] = []
	for person in town.people:
		if Residents.spec(person.person_name)[3] == "staff" and Residents.is_open(person.work, 10.0) and not person.on_duty() and person.plan_key != "work":
			absent.append("%s (%s)" % [person.person_name, person.plan_key])
	if not absent.is_empty():
		_fail("At 10:00 staff should be at work: %s" % str(absent))
	# The mechanic fixes your car; the doctor gives you a spring in your step.
	var mechanic: Townsperson = null
	var doctor: Townsperson = null
	for person in town.people:
		if person.work == "mechanic":
			mechanic = person
		elif person.work == "doctor":
			doctor = person
	var car: Car = main.car
	if mechanic == null or doctor == null or car == null:
		_fail("The town needs a mechanic, a doctor and your car")
	else:
		_player.global_position = mechanic.global_position + Vector3(2.0, 0.2, 0)
		_player.velocity = Vector3.ZERO
		car.global_position = mechanic.global_position + Vector3(0, 0.6, 6.0)
		car.condition = 0.3
		await _frames(3)
		if StaffServices.offer(mechanic).is_empty():
			_fail("The mechanic should offer a repair on shift (%s, %s)" % [mechanic.plan_key, str(mechanic.plan)])
		mechanic.use(_player)
		if car.condition < 0.99 or not mechanic._bubble.text.contains("100%"):
			_fail("The mechanic should fix the car (%.2f, '%s')" % [car.condition, mechanic._bubble.text])
		_player.global_position = doctor.global_position + Vector3(1.5, 0.2, 0)
		await _frames(2)
		doctor.use(_player)
		if _player.boost_until < Time.get_ticks_msec() / 1000.0 + 100.0:
			_fail("A check-up from the doctor should give you a speed boost")
		_player.boost_until = 0.0
		main.day_night.set_hour(23.0)
		await _seconds(0.7)
		if not StaffServices.offer(mechanic).is_empty():
			_fail("Off shift, the mechanic shouldn't offer anything")
	# Interiors: in through the café door to the counter with nothing in the way.
	var cafe := Interiors.info("shop:CAFE")
	var door: Vector2 = cafe["door"]
	var front: Vector2 = cafe["front"]
	var inside: Vector2 = cafe["inside"]
	var outside := door + front * 1.5
	var space := (main as Node3D).get_world_3d().direct_space_state
	var counter: Vector2 = cafe["counter_at"]
	for path: Array in [[outside, inside], [inside, counter + front * 0.6]]:
		var from: Vector2 = path[0]
		var to: Vector2 = path[1]
		var ray := PhysicsRayQueryParameters3D.create(Vector3(from.x, Island.FLAT + 1.0, from.y), Vector3(to.x, Island.FLAT + 1.0, to.y))
		ray.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and not hit["collider"] is Townsperson:
			_fail("The way %s -> %s in the café should be clear (hit %s)" % [str(from), str(to), str(hit["collider"])])
	_player.global_position = Vector3(inside.x, Interiors.FLOOR_TOP + 0.1, inside.y)
	_player.velocity = Vector3.ZERO
	await _frames(6)
	if not main.world.town.interiors.player_inside():
		_fail("Standing in the café should count as inside")
	# The World settings: fewer people drawn, and the town waits while a game runs.
	main.day_night.set_hour(12.0)
	main.settings.world["npc_cap"] = 6
	main.apply_world()
	await _seconds(0.7)
	var drawn := 0
	for person in town.people:
		if person.active:
			drawn += 1
	if drawn > 6:
		_fail("'Most people drawn' at 6 should cap the people drawn (%d)" % drawn)
	main.settings.world["day_minutes"] = 48.0
	main.apply_world()
	if not is_equal_approx(DayNight.day_minutes, 48.0):
		_fail("The day length setting should reach the clock")
	main.settings.world = LauncherSettings.WORLD_DEFAULTS.duplicate()
	main.apply_world()
	var reread := LauncherSettings.new("user://smoke_world_settings.json")
	reread.world["curfew"] = 99.0
	reread.world["npc_cap"] = 12
	reread.save_settings()
	reread.load_settings()
	if not is_equal_approx(float(reread.world["curfew"]), 26.0) or int(reread.world["npc_cap"]) != 12:
		_fail("World settings should save, load and stay in range (%s)" % str(reread.world))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://smoke_world_settings.json"))
	main.in_tray = true  # hidden (like a game running): the power check freezes the town
	main._update_power()
	var someone: Townsperson = town.people[town.people.size() - 1]
	var was := someone.global_position
	main.day_night.set_hour(17.5)
	await _seconds(0.7)
	if someone.global_position != was:
		_fail("While frozen (a game running) the town shouldn't move (%s: %s -> %s, frozen %s)" % [someone.person_name, str(was), str(someone.global_position), town.frozen])
	if not town.frozen:
		_fail("Hidden in the tray, the town should be frozen")
	main.in_tray = false
	main._update_power()
	main.day_night.set_hour(12.0)
	await _seconds(0.7)
	_player.global_position = start
	_player.velocity = Vector3.ZERO
	await _frames(3)


func _check_traffic() -> void:
	var main: Node = _main
	var traffic: TownTraffic = main.traffic
	var start := _player.global_position
	if traffic == null or traffic.signals.is_empty() or TrafficLanes.parking_spots().size() < 20:
		_fail("The town needs traffic, traffic lights and parking spots")
		return
	main.day_night.set_hour(8.5)  # rush hour
	_player.global_position = Vector3(60.0, 0.2, 40.0)
	_player.velocity = Vector3.ZERO
	await _seconds(1.5)
	if traffic.active_count() < 8:
		_fail("At rush hour there should be cars on the road (%d)" % traffic.active_count())
	var before := {}
	for v in traffic.vehicles:
		if v.in_use:
			before[v.index] = v.pos
	await _seconds(4.0)
	var moved := 0
	for v in traffic.vehicles:
		if v.in_use and before.has(v.index) and v.pos.distance_to(before[v.index]) > 3.0:
			moved += 1
	if moved < before.size() / 2.0:
		_fail("Most cars should be driving (%d of %d moved)" % [moved, before.size()])
	var closest := INF
	for v in traffic.vehicles:
		for o in traffic.vehicles:
			if v.index < o.index and v.in_use and o.in_use:
				closest = minf(closest, v.pos.distance_to(o.pos))
	if closest < 2.4:
		_fail("Cars shouldn't drive into each other (closest %.1f m)" % closest)
	# A red light holds a car at its line; one in the crossing never sits on red.
	var red_ok := true
	for v in traffic.vehicles:
		if v.in_use and TrafficLanes.kinds[v.node] == "signal" and traffic.light_state(v.node, v.axis) == "red" \
				and v.dist < v.stop_at - 6.0 and v.stop_at - v.dist < 12.0 \
				and v.speed > traffic._stop_speed(v.stop_at - v.dist - v.half_length - 0.3) + 1.5:  # its braking curve, with a little give
			red_ok = false
	if not red_ok:
		_fail("A car close to a red light should be braking")
	# A car stops for you standing in its lane.
	var car_ahead: TownTraffic.Vehicle = null
	for v in traffic.vehicles:
		if v.in_use and v.speed > 4.0 and v.stop_at - v.dist > 30.0:
			car_ahead = v
			break
	if car_ahead:
		var spot := car_ahead.pos + car_ahead.heading * 14.0
		_player.global_position = Vector3(spot.x, 0.2, spot.y)
		_player.velocity = Vector3.ZERO
		await _seconds(3.0)
		var gap := car_ahead.pos.distance_to(Vector2(_player.global_position.x, _player.global_position.z))
		if car_ahead.in_use and (gap < 2.0 or car_ahead.speed > 1.0):
			_fail("A car should stop short of you standing in its lane (%.1f m, %.1f m/s)" % [gap, car_ahead.speed])
	# Settings: fewer cars, no parked ones.
	main.settings.world["traffic_cars"] = 3
	main.settings.world["parked_cars"] = 5
	main.apply_world()
	await _seconds(1.0)
	if traffic.max_cars != 3 or traffic.parked.size() != 5:
		_fail("Traffic settings should apply (%d cars max, %d parked)" % [traffic.max_cars, traffic.parked.size()])
	# Borrow a parked car, drive it off, leave it far away: it goes back and its spot fills.
	var pc: ParkedCar = traffic.parked[0]
	_player.global_position = pc.global_position + pc.global_basis.x * 2.5 + Vector3(0, 0.3, 0)
	_player.velocity = Vector3.ZERO
	await _frames(3)
	if not pc.get_prompt().contains("Borrow"):
		_fail("A parked car should offer to be borrowed ('%s')" % pc.get_prompt())
	var borrowed: Car = traffic.borrow(pc, _player)
	await _frames(3)
	if _player.driving != borrowed or not borrowed.borrowed or traffic.parked.size() != 4:
		_fail("Borrowing should put you in the car (driving %s, parked %d)" % [str(_player.driving), traffic.parked.size()])
	var save := SaveGame.new("user://smoke_traffic_save.json").collect(main)
	if bool((save.get("player", {}) as Dictionary).get("driving", false)):
		_fail("A save in a borrowed car shouldn't say you're driving your own")
	borrowed.linear_velocity = Vector3.ZERO
	borrowed.try_exit()
	await _frames(3)
	var away := Vector3.ZERO  # the far side of town
	for spot: Vector3 in [Vector3(-25.0, 0.3, 60.0), Vector3(150.0, 0.3, 26.0), Vector3(95.0, 0.3, -50.0), Vector3(20.0, 0.3, 90.0)]:
		if spot.distance_to(borrowed.global_position) > away.distance_to(borrowed.global_position):
			away = spot
	_player.global_position = away
	_player.velocity = Vector3.ZERO
	await _seconds(1.0)
	if is_instance_valid(borrowed) and not borrowed.is_queued_for_deletion() and traffic.borrowed.has(borrowed):
		_fail("A borrowed car left far behind should go back (driver %s, driving %s, %.0f m)" % [str(borrowed.driver), str(_player.driving), borrowed.global_position.distance_to(_player.global_position)])
	if traffic.parked.size() != 5:
		_fail("The borrowed car's spot should fill again (%d parked)" % traffic.parked.size())
	# Hidden (a game running): the traffic freezes.
	main.in_tray = true
	main._update_power()
	var frozen_at := {}
	for v in traffic.vehicles:
		if v.in_use:
			frozen_at[v.index] = v.pos
	await _seconds(1.0)
	for v in traffic.vehicles:
		if v.in_use and frozen_at.has(v.index) and v.pos != frozen_at[v.index]:
			_fail("Frozen traffic shouldn't move")
			break
	main.in_tray = false
	main._update_power()
	main.settings.world = LauncherSettings.WORLD_DEFAULTS.duplicate()
	main.apply_world()
	main.day_night.set_hour(12.0)
	_player.global_position = start
	_player.velocity = Vector3.ZERO
	await _frames(3)


func _check_services_and_boats() -> void:
	var main: Node = _main
	var fleet: ServiceFleet = main.traffic.fleet
	var boats: TownBoats = main.boats
	var start := _player.global_position
	if fleet == null or fleet.bays.size() != 5 or fleet.stops.size() < 5 or fleet.bus == null or boats == null:
		_fail("The town needs its service fleet (%s), bus stops and boats" % (str(fleet.bays.keys()) if fleet else "none"))
		return
	main.day_night.set_hour(10.0)
	await _seconds(0.5)
	# The fire truck goes out with its beacons on, and parks back in its bay.
	var fire: TownTraffic.Vehicle = fleet.bays["fire"]["vehicle"]
	var bay: StaticBody3D = fleet.bays["fire"]["body"]
	if not fleet.dispatch("fire") or not fire.in_use or bay.visible or not fire.flashing:
		_fail("Dispatching the fire truck should take it out of its bay with its beacons on")
	var from := fire.pos
	await _seconds(4.0)
	if fire.pos.distance_to(from) < 5.0:
		_fail("The fire truck should drive off (%.1f m)" % fire.pos.distance_to(from))
	fleet._park_now("fire")
	if fire.in_use or not bay.visible:
		_fail("Parked again, the fire truck should stand in its bay")
	# The bus: get on at a stop, ride, get off.
	var bus := fleet.bus
	var waited := 0.0
	while not bus.at_stop() and waited < 40.0:
		await _seconds(0.5)
		waited += 0.5
	if not bus.at_stop() or not bus.get_prompt().contains("Ride the bus"):
		_fail("The bus should come to a stop and offer a ride ('%s')" % bus.get_prompt())
	else:
		_player.global_position = bus.get_stand_point() + Vector3(0, 0.3, 0)
		_player.velocity = Vector3.ZERO
		await _frames(2)
		bus.use(_player)
		var seat_from := _player.global_position
		# It waits at the stop first, then for any traffic.
		waited = 0.0
		while waited < 30.0 and _player.global_position.distance_to(seat_from) < 5.0:
			await _seconds(0.5)
			waited += 0.5
		if _player.seated_on != bus or _player.global_position.distance_to(bus.get_seat_feet()) > 0.2:
			_fail("Riding the bus you should stay in your seat (seated %s)" % str(_player.seated_on))
		if _player.global_position.distance_to(seat_from) < 5.0:
			_fail("The bus should carry you along (%.1f m)" % _player.global_position.distance_to(seat_from))
		_player.stand_up()
		if _player.seated_on != null:
			_fail("Standing up should get you off the bus")
	# The ferry: walk aboard over the gangway, and it carries you.
	var ferry := boats.ferry
	boats.dock_ferry()  # it may be out on an earlier cruise
	await _frames(3)
	if ferry.moving or boats.gangway.disabled:
		_fail("Moored, the ferry should have its gangway out")
	_player.global_position = Vector3(196.5, 0.4, 14.0)
	_player.velocity = Vector3.ZERO
	await _frames(20)
	Input.action_press("move_right")
	for _i in 90:
		_player.rotation.y = 0.0
		await physics_frame
	Input.action_release("move_right")
	await _frames(10)
	if not boats.aboard(_player):
		_fail("You should be able to walk aboard the ferry over the gangway (%s)" % str(_player.global_position))
	boats.depart_ferry()
	var ferry_from := ferry.pos
	await _seconds(8.0)
	if ferry.pos.distance_to(ferry_from) < 5.0 or not boats.aboard(_player):
		_fail("The ferry should sail off with you aboard (moved %.1f m, aboard %s)" % [ferry.pos.distance_to(ferry_from), boats.aboard(_player)])
	# Every sailing keeps its slot at any day length: a cruise and its
	# turnaround fit in the gap between sailings (sailed here frame by frame).
	boats.frozen = true
	var day_was := DayNight.day_minutes
	for minutes: float in [12.0, 24.0, 120.0]:
		DayNight.day_minutes = minutes
		boats.dock_ferry()
		boats.depart_ferry()
		var took := 0.0
		while ferry.moving and took < 3600.0:
			boats._sail(ferry, 1.0 / 30.0)
			took += 1.0 / 30.0
		var gap := TownBoats.FERRY_GAP * minutes * 60.0 / 24.0
		var turnaround: float = TownBoats.ferry_pace()["turnaround"]
		if ferry.moving or took + turnaround > gap:
			_fail("On a %d-minute day the ferry's cruise (%.0f s) and turnaround (%.0f s) should fit the %.0f s between sailings" % [minutes, took, turnaround, gap])
	# And the schedule: a whole 12-minute day, 07:50 to midnight, sailed frame
	# by frame through the scheduler. All four sailings leave, each in its slot.
	DayNight.day_minutes = 12.0
	boats.dock_ferry()
	boats._done_today.clear()
	boats._docked_at = -INF
	var step := 1.0 / 30.0
	var hour := 7.85
	var left_at: Array[float] = []
	while hour < 24.0:
		var was_moving := ferry.moving
		boats._time += step
		boats._schedule(hour)
		if ferry.moving and not was_moving:
			left_at.append(hour)
		if ferry.moving:
			boats._sail(ferry, step)
		hour += step / (DayNight.day_minutes * 60.0 / 24.0)
	var slots_ok := left_at.size() == TownBoats.FERRY_TIMES.size()
	for k in mini(left_at.size(), TownBoats.FERRY_TIMES.size()):
		var due: float = TownBoats.FERRY_TIMES[k]
		slots_ok = slots_ok and left_at[k] >= due and left_at[k] < due + 0.1
	if not slots_ok:
		_fail("On a 12-minute day the ferry should leave at 8, 12, 16 and 20 (left at %s)" % str(left_at))
	for role: String in ["fishing_a", "fishing_b"]:  # the scheduler sent them out too: home again
		var boat := boats._boat(role)
		boat.moving = false
		boat.pos = boats._out_course[role][0]
		boat.heading = Vector2(1, 0)
		boats._place(boat)
	boats._done_today.clear()
	DayNight.day_minutes = day_was
	boats.dock_ferry()
	boats.frozen = false
	# Settings and the freeze.
	main.settings.world["bus"] = false
	main.settings.world["services"] = false
	main.settings.world["boats"] = false
	main.apply_world()
	if fleet.bus_on or fleet.services_on or boats.enabled:
		_fail("The bus, services and boats switches should apply")
	main.in_tray = true
	main._update_power()
	var held_at := ferry.pos
	await _seconds(1.0)
	if ferry.pos != held_at or not boats.frozen:
		_fail("While a game runs the boats should stop")
	main.in_tray = false
	main._update_power()
	main.settings.world = LauncherSettings.WORLD_DEFAULTS.duplicate()
	main.apply_world()
	_player.global_position = start
	_player.velocity = Vector3.ZERO
	main.day_night.set_hour(12.0)
	await _frames(3)


func _check_events_sounds_phone() -> void:
	var main: Node = _main
	var events: AmbientEvents = main.events
	var sounds: TownSounds = main.town_sounds
	var phone: PhoneUI = main.phone
	var start := _player.global_position
	if events == null or sounds == null or phone == null:
		_fail("The town needs its events, sounds and the phone")
		return
	# Town sounds: the slow ones are made off the main thread, then play.
	var waited := 0.0
	while not Sfx.ready("busker") and waited < 20.0:
		await _seconds(0.25)
		waited += 0.25
	for sound: String in TownSounds.MADE_LATER:
		if not Sfx.ready(sound) or Sfx.stream(sound).data.size() < 1000:
			_fail("The town sound '%s' should be made" % sound)
	if Sfx.stream("chatter").loop_mode != AudioStreamWAV.LOOP_FORWARD:
		_fail("The café murmur should loop")
	main.day_night.set_hour(8.95)
	await _frames(2)
	sounds.heard.clear()
	main.day_night.set_hour(9.02)
	await _seconds(3.0)
	var bells := sounds.heard.filter(func(h: Array) -> bool: return h[0] == "bell").size()
	if bells < 1:
		_fail("The town hall bell should strike at 9:00 (heard %s)" % str(sounds.heard))
	# Events: each starts near you with people, talks, rewards, and tidies away.
	events.end_all()  # any that came up by themselves during the earlier checks
	main.day_night.set_hour(13.0)
	_player.global_position = Vector3(60.0, 0.5, 30.0)
	_player.velocity = Vector3.ZERO
	await _frames(5)
	var inv: Inventory = _player.inventory
	inv.clear()
	for kind: String in AmbientEvents.KINDS:
		var e := events.start(kind)
		if e.is_empty():
			_fail("The '%s' event should start at 13:00 near the town centre" % kind)
			continue
		var at: Vector3 = e["at"]
		var d := Vector2(at.x - _player.global_position.x, at.z - _player.global_position.z).length()
		if d < AmbientEvents.NEAR - 1.0 or d > AmbientEvents.FAR + 1.0 or (e["people"] as Array).is_empty():
			_fail("The '%s' event should be %d-%d m away with someone there (%.0f m)" % [kind, AmbientEvents.NEAR, AmbientEvents.FAR, d])
	if events.current.size() != AmbientEvents.KINDS.size():
		_fail("All four events should be on (%d)" % events.current.size())
	if not events.start("busker").is_empty():
		_fail("Only one busker at a time")
	var by_kind := {}
	for e in events.current:
		by_kind[e["kind"]] = e
		for person: Townsperson in e["people"]:
			if person.plan_key != "event" or not person.get_prompt().contains(person.person_name):
				_fail("%s should be taken up with the %s (%s, '%s')" % [person.person_name, e["kind"], person.plan_key, person.get_prompt()])
	if by_kind.has("breakdown"):
		var e: Dictionary = by_kind["breakdown"]
		var person: Townsperson = e["people"][0]
		person.use(_player)
		if bool(e["solved"]):
			_fail("Without a repair kit the car shouldn't get fixed")
		_player.give("repair_kit", 1)
		person.use(_player)
		if not bool(e["solved"]) or inv.count_of("repair_kit") != 0 or inv.count_of("seeds_sunflower") != 3:
			_fail("Lending a repair kit should fix the car and earn seeds")
		if not main.traffic.reserved_spots.has(int(e["spot"])):
			_fail("The broken-down car's parking spot should be kept for it")
	if by_kind.has("groceries"):
		var e: Dictionary = by_kind["groceries"]
		var person: Townsperson = e["people"][0]
		if (e["pickups"] as Array).size() != AmbientEvents.SHOPPING.size():
			_fail("The dropped shopping should lie about")
		_player.give("tomato", 2)
		person.use(_player)
		if bool(e["solved"]) or int(e["returned"]) != 2:
			_fail("Handing back part of the shopping should count it (%d)" % int(e["returned"]))
		_player.give("lettuce", 1)
		_player.give("snack", 1)
		person.use(_player)
		if not bool(e["solved"]) or inv.count_of("coffee") != 1 or inv.count_of("tomato") != 0:
			_fail("Handing back all the shopping should earn a coffee")
	if by_kind.has("picnic"):
		var e: Dictionary = by_kind["picnic"]
		(e["people"][0] as Townsperson).use(_player)
		if inv.count_of("snack") != 1:
			_fail("The picnic should share a sandwich")
	# The phone: K opens it, every app has something to say, it locks your moves.
	var k := InputEventKey.new()
	k.physical_keycode = KEY_K
	k.pressed = true
	_player.on_action(k)
	if not phone.is_open() or not _player.input_locked or main.map_hud.visible:
		_fail("K should open the phone (and lock walking, and hide the minimap)")
	if phone.map_dots().filter(func(dot: Array) -> bool: return dot[0] == "Event").size() != events.current.size():
		_fail("The phone's map should show each event")
	var transit := "\n".join(phone.transit_lines())
	if not transit.contains("Town Loop bus") or not transit.contains("ferry") or not transit.contains("Next sailing"):
		_fail("The phone's transit app should give the bus and the ferry times:\n" + transit)
	var listed := "\n".join(phone.event_lines())
	for e in events.current:
		if not listed.contains(str(e["title"])):
			_fail("The phone should list '%s'" % e["title"])
	if phone.people_lines().size() != main.town_people.people.size() * 2:
		_fail("The phone should list everyone in town")
	for k_app in PhoneUI.APPS.size():
		phone.open_app(k_app)
		await _frames(1)
	main.toggle_phone()
	if phone.is_open() or _player.input_locked or not main.map_hud.visible:
		_fail("Closing the phone should give back walking and the minimap")
	main.toggle_map()
	main._unhandled_input(k)  # K on the island map: over to the phone
	if not phone.is_open() or main.map_hud.is_full_map_open():
		_fail("K on the island map should switch to the phone")
	main.toggle_phone()
	# You walk off: once they're over, the events tidy away and people go back to their day.
	for e in events.current:
		e["age"] = AmbientEvents.LASTS + 1.0
	_player.global_position = Vector3(-150.0, 1.0, -150.0)
	await _frames(3)
	if not events.current.is_empty() or not main.town_people.claimed.is_empty():
		_fail("Events should tidy away once you've gone (%d left)" % events.current.size())
	await _frames(2)
	if main.get_tree().get_nodes_in_group("townsperson").any(func(n: Node) -> bool: return n.find_child("Guitar", true, false) != null):
		_fail("The busker's guitar should go when the event does")
	# A reminder needs someone who's in an event: the event ends and they go.
	_player.global_position = Vector3(60.0, 0.5, 30.0)
	await _frames(3)
	var control := events.start("picnic")
	if control.is_empty():
		_fail("A picnic should start again back in town")
	else:
		var friend: Townsperson = (control["people"] as Array)[0]
		main.town_people._free_from_event(friend)
		if events.current.has(control) or main.town_people.claimed.has(friend.person_name):
			_fail("A reminder taking %s should end the picnic" % friend.person_name)
	events.end_all()
	# Settings and the freeze: with events off, nothing starts even where it could.
	var busker := events.start("busker")
	if busker.is_empty():
		_fail("A busker should start in town with events on")
	events.end_all()
	main.settings.world["events"] = false
	main.settings.world["town_sounds"] = 0.0
	main.apply_world()
	if events.enabled or sounds.level > 0.0 or not events.start("busker").is_empty():
		_fail("The events and town sounds settings should apply")
	for k_style: String in [Glyphs.KEYBOARD, Glyphs.XBOX, Glyphs.PLAYSTATION]:
		var hint := PhoneUI.hint_for(k_style)
		if k_style == Glyphs.PLAYSTATION and (hint.contains("LB") or not hint.contains("Circle")):
			_fail("The phone hint should name PlayStation buttons: " + hint)
	main.in_tray = true
	main._update_power()
	if not events.frozen or not sounds.frozen:
		_fail("While a game runs events and town sounds should stop")
	main.in_tray = false
	main._update_power()
	main.settings.world = LauncherSettings.WORLD_DEFAULTS.duplicate()
	main.apply_world()
	inv.clear()
	_player.global_position = start
	_player.velocity = Vector3.ZERO
	main.day_night.set_hour(12.0)
	await _frames(3)
