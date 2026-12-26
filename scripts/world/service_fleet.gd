class_name ServiceFleet
extends Node3D
## The town's working vehicles, driven through TownTraffic:
##   bus        the TOWN LOOP, 6:00 to 23:00, round six stops with shelters;
##              E at a stop to ride along (TownBus)
##   police     on patrol through the officer's shift (7:00 to 19:00)
##   ambulance  house calls at 10:30 and 17:00, beacons on the way out
##   fire       the morning drill at 11:00: out to the park and back
##   garbage    the suburbs' bins at 6:30, a stop every few houses
##   delivery   the shops' deliveries at 8:00 and 13:00
## Each has a bay (a parking spot kept for it) outside its building, where it
## stands parked when it's not out. Times are by the town's clock and every
## run is once a day; they all stop with the traffic while a game runs.

const CAR_DIR := "res://assets/models/kenney_car_kit/"
## role: model, scale, building it's kept at, beacons.
const FLEET := {
	"police": ["police", 1.3, "lot:PoliceStation", true],
	"ambulance": ["ambulance", 1.35, "lot:Hospital", true],
	"fire": ["firetruck", 1.5, "lot:FireStation", true],
	"garbage": ["garbage-truck", 1.45, "lot:Depot", false],
	"delivery": ["delivery-flat", 1.35, "lot:Warehouse", false],
}
## Daily runs: [role, start hour].
const RUNS := [["garbage", 6.5], ["delivery", 8.0], ["ambulance", 10.5], ["fire", 11.0], ["delivery", 13.0], ["ambulance", 17.0]]
const PATROL := [7.0, 19.0]
const BUS_HOURS := [6.0, 23.0]
## Where the bus stops: [name, a point it should be near].
const BUS_STOPS := [
	["Main Street", Vector2(100.0, 26.0)],
	["Harbour", Vector2(150.0, 0.0)],
	["Hospital", Vector2(128.0, -2.0)],
	["Town Hall", Vector2(60.0, -2.0)],
	["Garden Avenue", Vector2(20.0, 45.0)],
	["Maple Street", Vector2(10.0, 90.0)],
	["School", Vector2(111.0, 56.0)],
]
const BUS_WAIT := 9.0
const DELIVERY_STOPS := ["shop:PIXEL MART", "shop:CAFE", "shop:DINER", "shop:GAME SHOP", "lot:PostOffice", "lot:Hotel"]

var traffic: TownTraffic
var main: Node
var bus_on := true
var services_on := true
## role -> {spot, lane, s, centre, body (the parked model), vehicle, out}
var bays := {}
## [{name, spot, lane, s, shelter}] in the order the bus goes round.
var stops: Array[Dictionary] = []
var bus: TownBus
var bus_vehicle: TownTraffic.Vehicle
var _done_today := {}  # run key -> true
var _visiting := {}  # parking spot -> tag, from planning a visit until it's over
var _in_spot := {}  # role -> the spot it's pulled into right now
var _last_hour := -1.0
var _rng := RandomNumberGenerator.new()


func build(owner_traffic: TownTraffic, owner_main: Node) -> void:
	traffic = owner_traffic
	main = owner_main
	name = "ServiceFleet"
	_rng.seed = 4242
	traffic.halted.connect(_on_halted)
	_pick_stops()
	for role: String in FLEET:
		_make_bay(role)
	_make_bus()


# ---------------------------------------------------------------- places

## A free parking spot near `point` whose kerb lane has room for a stop.
func _spot_near(point: Vector2) -> int:
	var spots := TrafficLanes.parking_spots()
	var best := -1
	var best_d := INF
	for k in spots.size():
		if traffic.reserved_spots.has(k):
			continue
		var at: Array = TrafficLanes.spot_lane(k)
		var lane: Dictionary = TrafficLanes.lanes[int(at[0])]
		if float(at[1]) < 7.0 or float(at[1]) > float(lane["length"]) - 2.0 or TrafficLanes.stub(int(at[0])):
			continue
		var d := (spots[k][0] as Vector2).distance_to(point)
		if d < best_d:
			best_d = d
			best = k
	return best


func _pick_stops() -> void:
	var picked: Array[Dictionary] = []
	for spec: Array in BUS_STOPS:
		var spot := _spot_near(spec[1])
		if spot < 0:
			continue
		traffic.reserved_spots[spot] = true
		var at: Array = TrafficLanes.spot_lane(spot)
		picked.append({"name": spec[0], "spot": spot, "lane": int(at[0]), "s": float(at[1])})
	# Round them in the order that's shortest to drive: each next stop the
	# nearest by road from the last.
	stops.clear()
	if not picked.is_empty():
		stops.append(picked.pop_front())
	while not picked.is_empty():
		var last := stops[stops.size() - 1]
		var best := 0
		for k in picked.size():
			if _drive_length(last, picked[k]) < _drive_length(last, picked[best]):
				best = k
		stops.append(picked.pop_at(best))
	for stop in stops:
		stop["shelter"] = _shelter(stop)


## A bus shelter on the stop's spot: back wall, roof, bench and the sign.
func _shelter(stop: Dictionary) -> StaticBody3D:
	var data: Array = TrafficLanes.parking_spots()[int(stop["spot"])]
	var centre: Vector2 = data[0]
	var kerb: Vector2 = data[2]
	var out := (kerb - centre).normalized()  # towards the street
	var body := StaticBody3D.new()
	body.name = "BusStop%d" % stops.find(stop)
	body.position = Vector3(centre.x, Island.FLAT, centre.y)
	body.rotation.y = atan2(out.x, out.y)  # local +z faces the street
	add_child(body)
	var width := 3.4
	var back := -0.7
	var pole_at := Vector3(width / 2.0 + 0.5, 0, back + 1.3)  # the sign's pole at the kerb end
	var timber := Build.material(Color(0.55, 0.38, 0.25), 0.7)
	var plate_mat := Build.material(Color(0.14, 0.11, 0.13), 0.7)
	var solid: Array[Array] = [[Vector3(width, 2.3, 0.08), Vector3(0, 1.15, back)], [Vector3(width - 0.4, 0.08, 0.45), Vector3(0, 0.48, back + 0.3)],
		[Vector3(0.08, 2.6, 0.08), pole_at + Vector3(0, 1.3, 0)]]
	for x: float in [-width / 2.0, width / 2.0]:
		for z: float in [back, back + 1.3]:
			solid.append([Vector3(0.1, 2.35, 0.1), Vector3(x, 1.17, z)])
	var look := Town.prop("shelter")
	if look:
		body.add_child(look)
		for part in solid:
			body.add_child(Build.box_shape(part[0], part[1]))
	else:
		var frame := Build.material(Color(0.2, 0.45, 0.5), 0.5, 0.3)
		var glass := Build.material(Color(0.6, 0.8, 0.9, 0.35), 0.1)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var mats: Array[Material] = [glass, timber, Build.material(Color(0.3, 0.3, 0.32), 0.5, 0.5)]
		for k in solid.size():
			Build.add_box(body, solid[k][0], solid[k][1], mats[k] if k < 3 else frame)
		Build.add_box(body, Vector3(width + 0.2, 0.1, 1.6), Vector3(0, 2.35, back + 0.7), frame, false)
		plate_mat = Build.glow_material(Color(1.0, 0.75, 0.15), 0.8)
	var plate := Build.box_mesh(Vector3(0.6, 0.6, 0.04), plate_mat, pole_at + Vector3(0, 2.45, 0))
	body.add_child(plate)
	var label := Label3D.new()
	label.text = "BUS\n%s" % stop["name"]
	label.font_size = 28
	label.pixel_size = 0.0045
	label.outline_size = 6
	label.double_sided = true
	label.position = pole_at + Vector3(0, 2.45, 0.05)
	body.add_child(label)
	return body


## How far it is to drive from one stop to another ({lane, s} each).
static func _drive_length(from: Dictionary, to: Dictionary) -> float:
	var lane := int(from["lane"])
	var target := int(to["lane"])
	if lane == target and float(to["s"]) > float(from["s"]):
		return float(to["s"]) - float(from["s"])
	var total := float(TrafficLanes.lanes[lane]["length"]) - float(from["s"])
	var guard := 0
	while guard < 200:
		var step := TrafficLanes.hop(lane, target)
		if step < 0:
			return INF
		lane = step
		if lane == target:
			return total + float(to["s"])
		total += float(TrafficLanes.lanes[lane]["length"])
		guard += 1
	return INF


## Is a vehicle using parking spot `spot` for a visit?
func visiting(spot: int) -> bool:
	return _visiting.has(spot)


func _make_bay(role: String) -> void:
	var spec: Array = FLEET[role]
	var at_door := TownPlaces.door(str(spec[2]))
	var spot := _spot_near(at_door)
	if spot < 0:
		return
	traffic.reserved_spots[spot] = true
	var data: Array = TrafficLanes.parking_spots()[spot]
	var at: Array = TrafficLanes.spot_lane(spot)
	var path := CAR_DIR + str(spec[0]) + ".glb"
	var parked := StaticBody3D.new()
	parked.name = "Bay_" + role
	var centre: Vector2 = data[0]
	var heading: Vector2 = data[1]
	parked.position = Vector3(centre.x, Island.FLAT + 0.03, centre.y)
	parked.rotation.y = atan2(heading.x, heading.y)
	add_child(parked)
	var model := _model(path, float(spec[1]))
	var box := AABB(Vector3(-1, 0, -2.2), Vector3(2, 1.8, 4.4))
	if model:
		parked.add_child(model)
		box = TownTraffic.model_box(model)
	else:
		parked.add_child(Build.box_mesh(box.size, Build.material(Color(0.8, 0.8, 0.85), 0.5), box.get_center()))
	parked.add_child(Build.box_shape(Vector3(box.size.x, box.size.y * 0.8, box.size.z), Vector3(0, box.size.y * 0.42, box.get_center().z)))
	var v := traffic.service_vehicle(role, _model(path, float(spec[1])), null, bool(spec[3]))
	bays[role] = {"spot": spot, "lane": int(at[0]), "s": float(at[1]), "centre": centre, "body": parked, "vehicle": v, "out": false}


static func _model(path: String, size: float) -> Node3D:
	var model := TownTraffic.car_model(path)
	if model:
		model.scale = Vector3.ONE * size
	return model


func _make_bus() -> void:
	if stops.size() < 2:
		return
	bus = TownBus.new()
	bus.traffic = traffic
	bus.add_to_group("interactable")
	bus_vehicle = traffic.service_vehicle("bus", TownBus.build_model(), bus)
	bus.vehicle = bus_vehicle


# ---------------------------------------------------------------- the day

## From TownTraffic's slow tick: start the runs that are due.
func tick() -> void:
	var hour: float = main.day_night.hour if main.day_night else 12.0
	if hour < _last_hour:
		_done_today.clear()  # a new day (or the clock was set back)
	_last_hour = hour
	_tick_bus(hour)
	if not services_on:
		for role: String in bays:
			if bays[role]["out"] and not (bays[role]["vehicle"] as TownTraffic.Vehicle).shown:
				_park_now(role)
		return
	for run: Array in RUNS:
		var key := "%s@%.1f" % [run[0], run[1]]
		var start: float = run[1]
		if not _done_today.has(key) and hour >= start and hour < start + 1.0:
			_done_today[key] = true
			dispatch(str(run[0]))
	var patrolling := hour >= PATROL[0] and hour < PATROL[1]
	if patrolling and bays.has("police") and not bays["police"]["out"]:
		dispatch("police")


## Send `role` out on its job now (also used by the tests).
func dispatch(role: String) -> bool:
	if not bays.has(role) or bays[role]["out"]:
		return false
	var bay: Dictionary = bays[role]
	var v: TownTraffic.Vehicle = bay["vehicle"]
	var goals: Array[Dictionary] = []
	match role:
		"police":
			goals = _patrol_goals()
		"ambulance":
			var house := _random_house()
			if house != Vector2.ZERO:
				goals.append(_kerb_goal(house, 25.0, "call"))
			v.flashing = true
		"fire":
			goals.append(_kerb_goal(TownPlan.PARK.get_center(), 40.0, "drill"))
			v.flashing = true
		"garbage":
			goals = _bin_round()
		"delivery":
			for key: String in DELIVERY_STOPS:
				var door := TownPlaces.door(key)
				if door != Vector2.ZERO:
					goals.append(_kerb_goal(door, 12.0, "drop"))
	goals.append(_bay_goal(role))
	v.goals = goals
	bay["out"] = true
	(bay["body"] as StaticBody3D).visible = false
	_set_solid(bay["body"], false)
	var lane: Dictionary = TrafficLanes.lanes[int(bay["lane"])]
	traffic.send_out(v, int(bay["lane"]), minf(float(bay["s"]) + 6.0, float(lane["length"]) - 0.5), bay["centre"])
	return true


func _on_halted(v: TownTraffic.Vehicle, goal: Dictionary) -> void:
	if goal.has("spot"):
		_visit(v, goal)
		return
	match str(goal.get("tag", "")):
		"call", "drill":
			v.flashing = false  # done: home quietly
		"bay":
			traffic.park_in(v, bays[v.role]["centre"], func() -> void: _parked(v.role))
		"stop":
			_bus_arrived(v, int(goal["index"]))
		"patrol_end":
			if v.role == "police":
				var hour: float = main.day_night.hour if main.day_night else 12.0
				if hour >= PATROL[0] and hour < PATROL[1] and services_on:
					var more := _patrol_goals()
					more.append(_bay_goal("police"))
					v.goals = more


## Into the spot for the visit, wait, then back out onto the road.
func _visit(v: TownTraffic.Vehicle, goal: Dictionary) -> void:
	var spot := int(goal["spot"])
	var data: Array = TrafficLanes.parking_spots()[spot]
	_in_spot[v.role] = spot
	traffic.park_in(v, data[0], func() -> void:
		_visiting.erase(spot)
		_in_spot.erase(v.role)
		if str(goal["tag"]) in ["call", "drill"]:
			v.flashing = false
		var at: Array = TrafficLanes.spot_lane(spot)
		var length := float(TrafficLanes.lanes[int(at[0])]["length"])
		traffic.send_out(v, int(at[0]), minf(float(at[1]) + 6.0, length - 0.5), data[0]), float(goal["stay"]))


func _parked(role: String) -> void:
	var bay: Dictionary = bays[role]
	bay["out"] = false
	(bay["body"] as StaticBody3D).visible = true
	_set_solid(bay["body"], true)


## Off the road at once (out of sight, or the services were switched off).
func _park_now(role: String) -> void:
	# Let go of the spots it was going to visit, or is in.
	var v: TownTraffic.Vehicle = bays[role]["vehicle"]
	for goal: Dictionary in v.goals:
		if goal.has("spot"):
			_visiting.erase(int(goal["spot"]))
	if _in_spot.has(role):
		_visiting.erase(int(_in_spot[role]))
		_in_spot.erase(role)
	traffic.retire(v)
	_parked(role)


static func _set_solid(body: Node, on: bool) -> void:
	for child in body.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred("disabled", not on)


# ---------------------------------------------------------------- goals

## A stop near `point`: pulled into a free parking spot if there's one close
## (out of the traffic's way), else at the kerb, clear of the crossings.
func _kerb_goal(point: Vector2, wait: float, tag: String) -> Dictionary:
	var spot := traffic.free_spot_near(point, 30.0, _visiting)
	if spot >= 0:
		_visiting[spot] = tag
		var at_spot: Array = TrafficLanes.spot_lane(spot)
		return {"lane": int(at_spot[0]), "s": float(at_spot[1]) - 5.0, "wait": 0.3, "tag": tag, "spot": spot, "stay": wait}
	var at := TrafficLanes.nearest(point)
	var lane: Dictionary = TrafficLanes.lanes[int(at[0])]
	var length := float(lane["length"])
	return {"lane": int(at[0]), "s": clampf(float(at[1]), minf(8.0, length / 2.0), maxf(length / 2.0, length - 6.0)), "wait": wait, "tag": tag}


func _bay_goal(role: String) -> Dictionary:
	var bay: Dictionary = bays[role]
	return {"lane": int(bay["lane"]), "s": maxf(1.0, float(bay["s"]) - 5.0), "wait": 0.3, "tag": "bay"}


## Four places across town to drive past (no stopping), then round again.
func _patrol_goals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in 4:
		var lane := _rng.randi_range(0, TrafficLanes.lanes.size() - 1)
		if TrafficLanes.stub(lane):
			continue
		out.append({"lane": lane, "s": 1.0, "wait": 0.0, "tag": "patrol_end" if k == 3 else "via"})
	if out.is_empty() or str(out[out.size() - 1]["tag"]) != "patrol_end":
		out.append({"lane": int(bays["police"]["lane"]), "s": 1.0, "wait": 0.0, "tag": "patrol_end"})
	return out


func _random_house() -> Vector2:
	var houses: Array[Vector2] = []
	for lot in TownPlan.lots():
		if lot["kind"] == "house":
			houses.append(TownPlaces.door("lot:" + str(lot["id"])))
	return houses[_rng.randi_range(0, houses.size() - 1)] if not houses.is_empty() else Vector2.ZERO


## Down South Street and Maple Street (both sides), a stop every few houses.
func _bin_round() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lanes: Array[int] = []
	for id in TrafficLanes.lanes.size():
		var lane: Dictionary = TrafficLanes.lanes[id]
		var a: Vector2 = lane["a"]
		if int(lane["axis"]) == 0 and (absf(a.y - 56.0) < 3.0 or absf(a.y - 90.0) < 3.0) and not TrafficLanes.stub(id) \
				and float(lane["length"]) > 14.0:
			lanes.append(id)
	# Street by street from the depot side, west and back east.
	lanes.sort_custom(func(x: int, y: int) -> bool: return _lane_key(x) < _lane_key(y))
	for id in lanes:
		var length := float(TrafficLanes.lanes[id]["length"])
		var s := 5.0
		while s < length - 4.0:
			out.append({"lane": id, "s": s, "wait": 3.0, "tag": "bins"})
			s += 22.0
	return out


static func _lane_key(id: int) -> float:
	var lane: Dictionary = TrafficLanes.lanes[id]
	var a: Vector2 = lane["a"]
	var dir: Vector2 = lane["dir"]
	# Maple Street before South Street; westbound by x falling, then eastbound by x rising.
	var street := 0.0 if a.y > 70.0 else 1000.0
	return street + (500.0 - a.x if dir.x < 0.0 else 600.0 + a.x)


# ---------------------------------------------------------------- the bus

func _tick_bus(hour: float) -> void:
	if bus_vehicle == null:
		return
	var running := bus_on and hour >= BUS_HOURS[0] and hour < BUS_HOURS[1]
	if running and not bus_vehicle.in_use:
		_start_bus()
	elif not running and bus_vehicle.in_use and bus.rider == null and not bus_vehicle.shown:
		traffic.retire(bus_vehicle)  # off to the depot, out of sight
	if bus_vehicle.in_use:
		bus.next_stop = str(stops[int(bus_vehicle.goals[0]["index"])]["name"]) if not bus_vehicle.goals.is_empty() else ""


## On at the stop furthest from you, waiting there.
func _start_bus() -> void:
	var you := Vector2(main.player.global_position.x, main.player.global_position.z) if main.player else Vector2.ZERO
	var first := 0
	for k in stops.size():
		if _stop_point(k).distance_to(you) > _stop_point(first).distance_to(you):
			first = k
	var goals: Array[Dictionary] = []
	for k in stops.size():
		goals.append(_stop_goal((first + k) % stops.size()))
	bus_vehicle.goals = goals
	var lane: Dictionary = TrafficLanes.lanes[int(stops[first]["lane"])]
	traffic.send_out(bus_vehicle, int(stops[first]["lane"]), clampf(float(stops[first]["s"]) - 1.0, 0.0, float(lane["length"]) - 1.0))


func _stop_goal(index: int) -> Dictionary:
	var stop: Dictionary = stops[index]
	return {"lane": stop["lane"], "s": stop["s"], "wait": BUS_WAIT, "tag": "stop", "index": index}


func _stop_point(index: int) -> Vector2:
	var data: Array = TrafficLanes.parking_spots()[int(stops[index]["spot"])]
	return data[2]


## Round again: this stop goes back on the end of the list.
func _bus_arrived(v: TownTraffic.Vehicle, index: int) -> void:
	v.goals.append(_stop_goal(index))


## The stop names, for the tests and the map.
func stop_names() -> Array[String]:
	var out: Array[String] = []
	for stop in stops:
		out.append(str(stop["name"]))
	return out


func apply_world(world: Dictionary) -> void:
	bus_on = bool(world.get("bus", bus_on))
	services_on = bool(world.get("services", services_on))
