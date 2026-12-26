class_name TownTraffic
extends Node3D
## Cars driving round town on TrafficLanes: they keep their distance from
## whatever is ahead (other cars, you, your car, people crossing), stop at red
## lights, give way on the side road at a T, take turns where there are no
## lights, and turn round if you've blocked the road for a while. Busy at the
## rush hours, quiet at night.
##
## Light on the laptop: the cars are simple kinematic bodies moved along their
## lanes (no wheel physics), only those within `view_range` are drawn and
## collide, and the whole lot stops while a game runs (`frozen`).
##
## Also the parked cars on their driveway pads: E borrows one (a real Car with
## that model), and once you've left it far behind it's parked back in town.

const MODEL_DIR := "res://assets/models/kenney_car_kit/"
const MODELS := ["sedan", "hatchback-sports", "suv", "suv-luxury", "taxi", "van", "delivery", "truck"]
const SCALE := 1.3
  # the same as your car
const PARKED_AWAY := Vector3(0.0, -400.0, 0.0)  # where pooled cars wait (the room is at the origin)
const ROAD_Y := Island.FLAT + 0.04
const ACCEL := 2.8
const BRAKE := 6.5
const GAP := 2.2  # bumper to bumper, stopped
const HALF_WIDTH := 1.0
const LOOK := 9.0  # how far ahead they look, plus two seconds of speed
const STUCK_TURN := 9.0  # stuck behind you this long: turn round
## Stuck nose to nose with a car from another lane this long (a knot in a
## crossing, not a queue at a red light): squeeze past.
const STUCK_GHOST := 30.0
const RETURN_DISTANCE := 90.0  # a borrowed car left this far behind goes home
const SPAWN_CLEAR := 40.0  # new cars appear at least this far from you
## Traffic lights: green, amber and all-red for one direction, then the other.
const GREEN := 14.0
const AMBER := 3.0
const ALL_RED := 1.5
const LIGHT_MODEL := "res://assets/models/kenney_city_roads/traffic-light.glb"
const LIGHT_SCALE := 8.0  # like the other city pieces
## Lamp positions on the light's head, in metres (the model faces -x).
## (measured from a render: the face is at x -0.41, the hoods reach -0.59).
const LAMP_X := -0.44
const LAMP_YS := [3.86, 3.49, 3.13]  # red, amber, green
const LAMP_COLOURS := [Color(1.0, 0.15, 0.1), Color(1.0, 0.65, 0.05), Color(0.15, 1.0, 0.35)]


## One car in the traffic.
class Vehicle:
	var index := 0
	var body: AnimatableBody3D
	var shape: CollisionShape3D
	var lamps: Node3D
	var wheels: Array[Node3D] = []
	var wheel_radius := 0.4
	var half_length := 1.8
	var in_use := false  # out driving (else waiting in the pool, hidden)
	var shown := false
	var lane := -1
	var next := -1
	var node := -1  # the crossing at the end of this lane
	var axis := 0
	var turn_speed := 5.5
	var route: Array[Vector2] = []
	var cum: Array[float] = []
	var seg := 0
	var stop_at := 0.0
	var dist := 0.0
	var speed := 0.0
	var pos := Vector2.ZERO
	var heading := Vector2(0, 1)
	var yaw := 0.0
	var waited := 0.0
	var stuck := 0.0
	var blocker: Vehicle = null
	var static_block := false
	var ghost_until := 0.0
	var gap := INF  # room ahead, re-measured every few steps
	## Service vehicles (ServiceFleet): their job ("bus", "police"...), the
	## kerb stops still to make ({lane, s, wait, tag}), where on the route the
	## next stop is, how long it's waited there, roof beacons, and pulling
	## into a bay ({from, to, t}).
	var role := ""
	var goals: Array[Dictionary] = []
	var halt_at := INF
	var dwell := 0.0
	var beacons: Array[MeshInstance3D] = []
	var flashing := false
	var parking := {}
	var rest_until := -1.0  # pulled into a spot on a visit, until then
	var rest_done := Callable()


var main: Node
var max_cars := 14  # at the busiest hours; past about 20 the streets gridlock
var parked_count := 16
var lights_on := true
var view_range := 150.0
var frozen := false:
	set(value):
		frozen = value
		process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
var vehicles: Array[Vehicle] = []
var parked: Array[ParkedCar] = []
var borrowed: Array[Car] = []
## Traffic lights: {node, axis, lamps [red, amber, green], state}.
var signals: Array[Dictionary] = []
## Parking spots kept for bus stops and service bays (no parked cars there).
var reserved_spots := {}
var fleet: ServiceFleet
## A service vehicle reached a stop (and waited there): (vehicle, its goal).
signal halted(v: Vehicle, goal: Dictionary)
var _spot_taken := {}  # parking spot index -> ParkedCar
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _slow_timer := 0.0
var _frame := 0
var _occupied := {}  # crossing -> the cars in it
var _obstacles: Array[Vector3] = []  # x, z, radius
var _night := false
var _lamp_on: Array[StandardMaterial3D] = []
var _lamp_off: StandardMaterial3D
var _head_mat: StandardMaterial3D
var _tail_mat: StandardMaterial3D


func build(owner_main: Node) -> void:
	main = owner_main
	name = "Traffic"
	_rng.seed = 20261222
	TrafficLanes.build()
	_head_mat = Build.glow_material(Color(1.0, 0.95, 0.8), 2.5)
	_tail_mat = Build.glow_material(Color(1.0, 0.1, 0.05), 2.0)
	for colour: Color in LAMP_COLOURS:
		_lamp_on.append(Build.glow_material(colour, 3.0))
	_lamp_off = Build.material(Color(0.12, 0.12, 0.13), 0.6)
	_build_signals()
	_build_pads()
	fleet = ServiceFleet.new()
	add_child(fleet)
	fleet.build(self, main)  # before the parked cars: it keeps its bays and stops free
	_sync_parked()
	World._set_outside_layer(self)  # built after the world's pass: lit by the sun and moon too
	for _k in _wanted():
		_spawn(false)


# ---------------------------------------------------------------- models

## A Car Kit model at traffic scale, or null if the file is missing.
static func car_model(path: String) -> Node3D:
	path = Drawn.model_path(path)
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	var model := scene.instantiate() as Node3D if scene else null
	if model:
		model.name = "Model"
		model.scale = Vector3.ONE * SCALE
	return model


## The model's box in its parent's space.
static func model_box(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := (model.transform * mesh.transform) * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


func _new_vehicle(custom_model: Node3D = null, custom_body: AnimatableBody3D = null) -> Vehicle:
	var v := Vehicle.new()
	v.index = vehicles.size()
	var body := custom_body if custom_body else AnimatableBody3D.new()
	body.name = "Traffic%d" % v.index
	body.collision_mask = 0
	body.add_to_group("traffic")
	body.position = PARKED_AWAY  # waiting in the pool: far from anything it could hit
	add_child(body)
	v.body = body
	var model := custom_model if custom_model else car_model(MODEL_DIR + str(MODELS[v.index % MODELS.size()]) + ".glb")
	var box := AABB(Vector3(-1.0, 0, -2.0), Vector3(2.0, 1.5, 4.0))
	if model:
		body.add_child(model)
		box = model_box(model)
		_wheel_pivots(v, model)
	else:
		body.add_child(Build.box_mesh(box.size, Build.material(Color(0.6, 0.6, 0.65), 0.5), box.get_center()))
	v.half_length = box.size.z / 2.0
	v.shape = Build.box_shape(Vector3(box.size.x, box.size.y * 0.8, box.size.z), Vector3(0, box.size.y * 0.42, box.get_center().z))
	v.shape.disabled = true
	body.add_child(v.shape)
	v.lamps = Node3D.new()
	v.lamps.name = "Lamps"
	body.add_child(v.lamps)
	var lamp_y := box.size.y * 0.32
	for side: float in [-1.0, 1.0]:
		var x := side * (box.size.x / 2.0 - 0.28)
		v.lamps.add_child(Build.box_mesh(Vector3(0.3, 0.12, 0.04), _head_mat, Vector3(x, lamp_y, box.end.z + 0.02)))
		v.lamps.add_child(Build.box_mesh(Vector3(0.3, 0.12, 0.04), _tail_mat, Vector3(x, lamp_y, box.position.z - 0.02)))
	for mesh: GeometryInstance3D in v.lamps.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	World._set_outside_layer(body)
	_show(v, false)
	vehicles.append(v)
	return v


## Each road wheel on a pivot at its hub, so it can spin.
func _wheel_pivots(v: Vehicle, model: Node3D) -> void:
	for mesh in model.get_children():
		if not (mesh is MeshInstance3D and Car.is_road_wheel(String(mesh.name))):
			continue
		var tyre := mesh as MeshInstance3D
		var aabb := tyre.get_aabb()
		var hub := tyre.transform * aabb.get_center()
		var pivot := Node3D.new()
		pivot.name = "Spin" + String(tyre.name)
		pivot.position = hub
		model.add_child(pivot)
		model.remove_child(tyre)
		tyre.transform = Transform3D(tyre.basis, tyre.transform.origin - hub)
		pivot.add_child(tyre)
		v.wheels.append(pivot)
		v.wheel_radius = aabb.size.y / 2.0 * SCALE


func _show(v: Vehicle, on: bool) -> void:
	v.shown = on
	v.body.visible = on
	v.shape.set_deferred("disabled", not on)
	if on:
		_place_body(v)
	else:
		v.body.global_position = PARKED_AWAY


func _place_body(v: Vehicle) -> void:
	v.body.global_transform = Transform3D(Basis(Vector3.UP, v.yaw), Vector3(v.pos.x, ROAD_Y, v.pos.y))
	if v.body.has_method("carry_rider"):
		v.body.carry_rider()


# ---------------------------------------------------------------- service vehicles

## A vehicle for the fleet: its own model (or body), kept out of the pool.
## Starts off the road; `send_out` puts it on.
func service_vehicle(role: String, model: Node3D, body: AnimatableBody3D = null, beacons := false) -> Vehicle:
	var v := _new_vehicle(model, body)
	v.role = role
	if beacons:
		var box := model_box(model) if model else AABB(Vector3(-1, 0, -2), Vector3(2, 1.6, 4))
		var mats := [Build.glow_material(Color(1.0, 0.1, 0.1), 4.0), Build.glow_material(Color(0.15, 0.35, 1.0), 4.0)]
		for k in 2:
			var lamp := Build.box_mesh(Vector3(0.35, 0.14, 0.3), mats[k], Vector3((k - 0.5) * 0.55, box.end.y + 0.07, box.get_center().z + 0.2))
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lamp.visible = false
			lamp.layers = DayNight.OUTSIDE
			v.body.add_child(lamp)
			v.beacons.append(lamp)
	return v


## Put `v` on the road at `along` metres down `lane` (pulling out from `from`
## if given), heading for its goals.
func send_out(v: Vehicle, lane: int, along: float, from: Variant = null) -> void:
	v.in_use = true
	v.speed = 0.0
	v.parking = {}
	v.dwell = 0.0
	_set_route(v, lane, along, from)
	_sample(v)
	v.yaw = atan2(v.heading.x, v.heading.y)
	v.lamps.visible = _night
	_show(v, v.pos.distance_to(_you()) < view_range if main and main.player else false)


## Pull `v` off the road into `to` (a bay); `done` is called once it's in.
func park_in(v: Vehicle, to: Vector2, done: Callable, stay := -1.0) -> void:
	v.parking = {"from": v.pos, "to": to, "t": 0.0, "done": done, "stay": stay}


## A free parking spot within `reach` of `point` whose kerb lane has room to
## pull in and out, or -1. `busy` are spots other visits are using.
func free_spot_near(point: Vector2, reach: float, busy: Dictionary) -> int:
	var spots := TrafficLanes.parking_spots()
	var best := -1
	var best_d := reach
	for k in spots.size():
		if reserved_spots.has(k) or _spot_taken.has(k) or busy.has(k):
			continue
		var d := (spots[k][0] as Vector2).distance_to(point)
		if d >= best_d:
			continue
		var at: Array = TrafficLanes.spot_lane(k)
		var length := float(TrafficLanes.lanes[int(at[0])]["length"])
		if float(at[1]) < 8.0 or float(at[1]) > length - 7.0 or TrafficLanes.stub(int(at[0])):
			continue
		best = k
		best_d = d
	return best


# ---------------------------------------------------------------- routes

## Start `v` on lane `lane`, `along` metres in (from `from`, if it's coming
## from somewhere off the lane, like turning round).
func _set_route(v: Vehicle, lane: int, along: float, from: Variant = null) -> void:
	var l: Dictionary = TrafficLanes.lanes[lane]
	v.lane = lane
	while not v.goals.is_empty() and int(v.goals[0]["lane"]) == lane and float(v.goals[0]["wait"]) <= 0.0:
		halted.emit(v, v.goals.pop_front())  # just driving past it
	v.next = _choose_next(v, lane, along)
	v.node = l["to"]
	v.axis = l["axis"]
	v.turn_speed = TrafficLanes.turn_speed(lane, v.next)
	var pts: Array[Vector2] = []
	if from is Vector2:
		pts.append(from)
	pts.append(l["a"] + (l["dir"] as Vector2) * clampf(along, 0.0, float(l["length"])))
	pts.append(l["b"])
	var stop_index := pts.size() - 1
	pts.append_array(TrafficLanes.turn(lane, v.next))
	v.route = pts
	v.cum.clear()
	var total := 0.0
	for k in pts.size():
		if k > 0:
			total += pts[k - 1].distance_to(pts[k])
		v.cum.append(total)
	v.stop_at = v.cum[stop_index]
	v.halt_at = INF
	if not v.goals.is_empty() and int(v.goals[0]["lane"]) == lane and float(v.goals[0]["s"]) >= along + 0.5:
		var lane_start := v.cum[stop_index - 1] - clampf(along, 0.0, float(l["length"]))
		v.halt_at = lane_start + float(v.goals[0]["s"])
	v.dist = 0.0
	v.seg = 0
	v.waited = 0.0
	v.stuck = 0.0


## Where `v` goes at the end of `lane`: on towards its next stop if it has
## one, else wherever (mostly straight on).
func _choose_next(v: Vehicle, lane: int, along: float) -> int:
	if v.goals.is_empty():
		return TrafficLanes.pick_next(lane, _rng)
	var target := int(v.goals[0]["lane"])
	if target == lane and float(v.goals[0]["s"]) >= along + 0.5:
		# Stops on this lane first: then on towards the first one past them.
		var k := 0
		var last_s := along
		while k < v.goals.size() and int(v.goals[k]["lane"]) == lane and float(v.goals[k]["s"]) >= last_s + 0.5:
			last_s = float(v.goals[k]["s"])
			k += 1
		if k >= v.goals.size():
			return TrafficLanes.pick_next(lane, _rng)
		target = int(v.goals[k]["lane"])
	var step := TrafficLanes.hop(lane, target)
	return step if step >= 0 else TrafficLanes.pick_next(lane, _rng)


## Position and direction `d` metres along the route.
func _sample(v: Vehicle) -> void:
	var last := v.route.size() - 1
	while v.seg < last - 1 and v.cum[v.seg + 1] < v.dist:
		v.seg += 1
	var a := v.route[v.seg]
	var b := v.route[mini(v.seg + 1, last)]
	var length := v.cum[mini(v.seg + 1, last)] - v.cum[v.seg]
	var t := clampf((v.dist - v.cum[v.seg]) / length, 0.0, 1.0) if length > 0.001 else 1.0
	v.pos = a.lerp(b, t)
	if a.distance_to(b) > 0.01:
		v.heading = (b - a).normalized()


# ---------------------------------------------------------------- driving

func _physics_process(delta: float) -> void:
	if main == null or main.player == null:
		return
	_time += delta
	_collect_obstacles()
	_occupied.clear()
	for v in vehicles:
		if v.in_use and v.dist > v.stop_at - 0.1:
			if not _occupied.has(v.node):
				_occupied[v.node] = []
			(_occupied[v.node] as Array).append(v)
	_frame += 1
	for v in vehicles:
		if v.in_use:
			_drive(v, delta)
	_slow_timer -= delta
	if _slow_timer <= 0.0:
		_slow_timer = 0.25
		_slow_tick()


func _drive(v: Vehicle, delta: float) -> void:
	if not v.parking.is_empty():
		_pull_in(v, delta)
		return
	if v.rest_until >= 0.0:
		v.speed = 0.0
		if _time >= v.rest_until:
			v.rest_until = -1.0
			var then := v.rest_done
			v.rest_done = Callable()
			then.call()
		return
	var lane: Dictionary = TrafficLanes.lanes[v.lane]
	var target: float = lane["limit"]
	if v.halt_at < INF:
		var room := v.halt_at - v.dist
		target = minf(target, _stop_speed(room - 0.1))
		if room < 0.5 and v.speed < 0.6:
			v.speed = 0.0
			v.dwell += delta
			if v.dwell >= float(v.goals[0]["wait"]):
				_halt_done(v)
	if v.dist < v.stop_at:
		var to_line := v.stop_at - v.dist - v.half_length
		target = minf(target, sqrt(v.turn_speed * v.turn_speed + BRAKE * maxf(0.0, v.stop_at - v.dist)))
		if to_line < 40.0 and not _may_go(v, to_line):
			target = minf(target, _stop_speed(to_line - 0.3))
			if to_line < 3.0 and v.speed < 0.5:
				v.waited += delta
	else:
		target = minf(target, v.turn_speed)
	# The look ahead is the costly part: each car does it every third step
	# (in turn), and counts its last answer down in between.
	if (_frame + v.index) % 3 == 0 or v.gap - GAP < 3.0:
		v.gap = _gap_ahead(v)
	var gap := v.gap
	target = minf(target, _stop_speed(gap - GAP))
	if target < v.speed:
		v.speed = maxf(target, v.speed - BRAKE * 1.6 * delta)
	else:
		v.speed = minf(target, v.speed + ACCEL * delta)
	if gap - GAP < 0.05:
		v.speed = 0.0
	_unstick(v, gap, delta)
	v.dist += v.speed * delta
	v.gap -= v.speed * delta
	var guard := 0
	while v.dist >= v.cum[v.cum.size() - 1] and guard < 4:
		var carry := v.dist - v.cum[v.cum.size() - 1]
		_set_route(v, v.next, 0.0)
		v.dist = carry
		guard += 1
	_sample(v)
	var want := atan2(v.heading.x, v.heading.y)
	v.yaw = lerp_angle(v.yaw, want, minf(1.0, delta * 10.0))
	if v.shown:
		_place_body(v)
		var spin := v.speed * delta / v.wheel_radius
		for wheel in v.wheels:
			wheel.rotate_x(spin)
		if not v.beacons.is_empty():
			var on := v.flashing and fmod(_time, 0.5) < 0.25
			v.beacons[0].visible = v.flashing and on
			v.beacons[1].visible = v.flashing and not on
	if v.halt_at < INF and v.dist > v.halt_at:
		v.dist = v.halt_at  # never past the stop


## Done at a stop: on to the next (the fleet may add more, or park it).
func _halt_done(v: Vehicle) -> void:
	var goal: Dictionary = v.goals.pop_front()
	v.halt_at = INF
	v.dwell = 0.0
	halted.emit(v, goal)
	if v.in_use and v.parking.is_empty() and not v.goals.is_empty() and int(v.goals[0]["lane"]) == v.lane \
			and int(goal["lane"]) == v.lane and float(v.goals[0]["s"]) > float(goal["s"]) + 0.5:
		v.halt_at = v.dist + float(v.goals[0]["s"]) - float(goal["s"])  # the next stop's further along


## Off the road into a bay beside the pavement, then parked.
func _pull_in(v: Vehicle, delta: float) -> void:
	var t: float = minf(1.0, float(v.parking["t"]) + delta / 2.5)
	v.parking["t"] = t
	var from: Vector2 = v.parking["from"]
	var to: Vector2 = v.parking["to"]
	v.pos = from.lerp(to, smoothstep(0.0, 1.0, t))
	v.speed = 0.0
	if v.shown:
		_place_body(v)
	if t >= 1.0:
		var done: Callable = v.parking["done"]
		var stay: float = v.parking.get("stay", -1.0)
		v.parking = {}
		if stay >= 0.0:
			v.rest_until = _time + stay  # a visit: wait here, then carry on
			v.rest_done = done
		else:
			retire(v)
			done.call()


## Take a service vehicle off the road (back into storage, not the pool).
func retire(v: Vehicle) -> void:
	v.in_use = false
	v.rest_until = -1.0
	v.parking = {}
	v.goals.clear()
	v.halt_at = INF
	v.flashing = false
	_show(v, false)


func _stop_speed(room: float) -> float:
	return sqrt(2.0 * BRAKE * 0.8 * room) if room > 0.0 else 0.0


## May `v` go into the crossing ahead?
func _may_go(v: Vehicle, to_line: float) -> bool:
	var node := v.node
	if TrafficLanes.kinds[node] == "plain":
		return true
	if not _room_after(v):
		return false  # don't block the crossing: wait until there's room beyond it
	match TrafficLanes.kinds[node]:
		"signal":
			if not lights_on:
				return _take_turns(v)
			match light_state(node, v.axis):
				"green":
					return not _crossing_used(v) and not _oncoming(v)
				"amber":  # go only if it's too late to stop
					return to_line < v.speed * v.speed / (2.0 * BRAKE) + 0.5 and not _crossing_used(v)
			return false
		"priority":
			if v.axis == TrafficLanes.priority_axis[node]:
				return not _crossing_used(v) and not _oncoming(v)
			return v.waited > 0.6 and not _crossing_used(v) and not _priority_coming(v)
	return _take_turns(v)


## Is there room for `v` at the start of the lane it's turning into?
func _room_after(v: Vehicle) -> bool:
	var need := v.half_length * 2.0 + GAP + 1.0
	for other in vehicles:
		if other == v or not other.in_use:
			continue
		if other.lane == v.next and other.dist - other.half_length < need and other.speed < 3.0:
			return false
		if other.next == v.next and other.dist > other.stop_at and other.lane != v.lane:
			return false  # someone else is turning into it right now
	return true


## Nobody in the crossing, and nobody else has been waiting longer.
func _take_turns(v: Vehicle) -> bool:
	if _occupied.has(v.node) or v.waited < 0.4:
		return false
	for other in vehicles:
		if other == v or not other.in_use or other.node != v.node or other.dist >= other.stop_at:
			continue
		if other.stop_at - other.dist - other.half_length < 3.0 and other.speed < 0.5:
			if other.waited > v.waited or (is_equal_approx(other.waited, v.waited) and other.index < v.index):
				return false
	return true


## Is anyone in the crossing whose path crosses the one `v` wants?
func _crossing_used(v: Vehicle) -> bool:
	for other: Vehicle in _occupied.get(v.node, []):
		if other != v and _conflict(v, other):
			return true
	return false


## Do the paths of `v` and `o` through their crossing cross? Following each
## other doesn't; opposite ways don't unless one of them turns left.
func _conflict(v: Vehicle, o: Vehicle) -> bool:
	if v.lane == o.lane:
		return false
	var dv: Vector2 = TrafficLanes.lanes[v.lane]["dir"]
	var d_o: Vector2 = TrafficLanes.lanes[o.lane]["dir"]
	if dv.dot(d_o) < -0.7:
		return _turns_left(v) or _turns_left(o)
	return true


func _turns_left(v: Vehicle) -> bool:
	var d_in: Vector2 = TrafficLanes.lanes[v.lane]["dir"]
	var d_out: Vector2 = TrafficLanes.lanes[v.next]["dir"]
	return d_out.dot(Vector2(-d_in.y, d_in.x)) < -0.5 or d_out.dot(d_in) < -0.7


## Turning left: wait for cars coming the other way (still moving) that go
## straight on or turn right.
func _oncoming(v: Vehicle) -> bool:
	if not _turns_left(v):
		return false
	var dv: Vector2 = TrafficLanes.lanes[v.lane]["dir"]
	for other in vehicles:
		if other == v or not other.in_use or other.node != v.node or other.dist >= other.stop_at:
			continue
		if (TrafficLanes.lanes[other.lane]["dir"] as Vector2).dot(dv) < -0.7 and not _turns_left(other) \
				and other.speed > 0.5 and (other.stop_at - other.dist) / other.speed < _gap_needed(v, 3.5):
			return true
	return false


## The gap (seconds until the other car arrives) `v` waits for: shorter once
## it's been waiting a while, like any driver on a busy road.
func _gap_needed(v: Vehicle, calm: float) -> float:
	return lerpf(calm, 1.4, clampf((v.waited - 6.0) / 6.0, 0.0, 1.0))


## A car on the through road close to the T: the side road waits.
func _priority_coming(v: Vehicle) -> bool:
	var node := v.node
	var axis: int = TrafficLanes.priority_axis[node]
	var gap := _gap_needed(v, 4.0)
	for other in vehicles:
		if other.in_use and other.node == node and other.axis == axis and other.dist < other.stop_at \
				and other.speed > 0.5 and (other.stop_at - other.dist) / other.speed < gap:
			return true
	return false


## Room ahead of `v`: from its front bumper to the first thing on the road
## it's about to drive along (its lane, the curve through the crossing, the
## next lane), so a car turning doesn't stop for one waiting beside its path.
func _gap_ahead(v: Vehicle) -> float:
	v.blocker = null
	v.static_block = false
	var look := LOOK + v.speed * 2.0
	var reach := look + v.half_length + 3.5
	var reach_sq := reach * reach
	var points: Array[Vector3] = []  # x, z, radius
	var owners: Array[Vehicle] = []  # the car each point belongs to (null: you, a person...)
	if _time >= v.ghost_until:
		var clearing := v.dist > v.stop_at - 0.5  # in the crossing: get out of it
		for o in vehicles:
			if o == v or not o.in_use or o.pos.distance_squared_to(v.pos) > reach_sq:
				continue
			if clearing and o.lane != v.lane and o.lane != v.next and o.dist < o.stop_at and o.speed < 1.0:
				continue  # waiting at its line on another road (its nose may poke over): not in our way
			for k in 3:
				var p := o.pos + o.heading * o.half_length * 0.75 * float(k - 1)
				points.append(Vector3(p.x, p.y, 1.0))
				owners.append(o)
	for ob in _obstacles:
		if Vector2(ob.x, ob.y).distance_squared_to(v.pos) <= reach_sq:
			points.append(ob)
			owners.append(null)
	if points.is_empty():
		return INF
	var u := 0.5
	while u <= look + v.half_length:
		var at := _path_point(v, v.dist + u)
		for k in points.size():
			var room := HALF_WIDTH + points[k].z + 0.2
			if Vector2(points[k].x, points[k].y).distance_squared_to(at) < room * room:
				v.blocker = owners[k]
				v.static_block = owners[k] == null
				return u - v.half_length - points[k].z
		u += 1.5
	return INF


## The point `d` metres along `v`'s route, carrying on down the next lane past
## its end.
func _path_point(v: Vehicle, d: float) -> Vector2:
	var last := v.route.size() - 1
	if d >= v.cum[last]:
		return v.route[last] + (TrafficLanes.lanes[v.next]["dir"] as Vector2) * (d - v.cum[last])
	var k := v.seg
	while k < last - 1 and v.cum[k + 1] < d:
		k += 1
	var length := v.cum[k + 1] - v.cum[k]
	var t := clampf((d - v.cum[k]) / length, 0.0, 1.0) if length > 0.001 else 1.0
	return v.route[k].lerp(v.route[k + 1], t)


## Stuck behind you (or your car) for a while: turn round. Stuck in a knot
## of cars: squeeze through.
func _unstick(v: Vehicle, gap: float, delta: float) -> void:
	if v.speed > 0.3 or gap - GAP > 1.0:
		v.stuck = 0.0
		return
	v.stuck += delta
	if v.static_block and v.stuck > STUCK_TURN and v.dist < v.stop_at:
		var back: Dictionary = TrafficLanes.lanes[TrafficLanes.lanes[v.lane]["reverse"]]
		var along := (v.pos - (back["a"] as Vector2)).dot(back["dir"]) + 5.0
		_set_route(v, TrafficLanes.lanes[v.lane]["reverse"], along, v.pos)
	elif v.blocker != null and v.blocker.blocker == v and v.stuck > 3.0 and v.index < v.blocker.index:
		v.ghost_until = _time + 3.0  # nose to nose: one of them edges past
		v.stuck = 0.0
	elif v.blocker != null and v.blocker.lane != v.lane and v.stuck > STUCK_GHOST:
		v.ghost_until = _time + 3.0
		v.stuck = 0.0


## You, the cars you drive or park, and the people out walking.
func _collect_obstacles() -> void:
	_obstacles.clear()
	var player: Node3D = main.player
	if player.get("driving") == null and player.get("seated_on") == null:  # sitting: on a bench, or aboard the bus
		_obstacles.append(Vector3(player.global_position.x, player.global_position.z, 0.5))
	for node in get_tree().get_nodes_in_group("car"):
		var car := node as Node3D
		var fwd := car.global_basis.z
		for k in 3:
			var p := car.global_position + fwd * 1.4 * float(k - 1)
			_obstacles.append(Vector3(p.x, p.z, 1.1))
	if main.town_people:
		for person: Townsperson in main.town_people.people:
			if person.visible:
				_obstacles.append(Vector3(person.global_position.x, person.global_position.z, 0.45))


# ---------------------------------------------------------------- the town's day

## Twice a second or so: who's drawn, cars joining or going home, the lights,
## headlights, borrowed cars to tidy away.
func _slow_tick() -> void:
	var you := _you()
	for v in vehicles:
		var near := v.in_use and v.pos.distance_to(you) < view_range
		if near != v.shown:
			_show(v, near)
	var count := 0
	for v in vehicles:
		if v.in_use and v.role == "":
			count += 1
	var want := _wanted()
	if count < want:
		_spawn(true)
	elif count > want:
		for v in vehicles:
			if v.in_use and not v.shown and v.role == "":
				v.in_use = false
				break
	var night: bool = main.day_night.is_night if main.day_night else false
	if night != _night:
		_night = night
		for v in vehicles:
			v.lamps.visible = night
	_update_signals()
	_return_borrowed()
	if fleet:
		fleet.tick()


func _you() -> Vector2:
	var p: Vector3 = main.player.global_position
	return Vector2(p.x, p.z)


## How many cars should be out at this hour: busy mornings and evenings,
## quiet at night.
func _wanted() -> int:
	var hour: float = main.day_night.hour if main.day_night else 12.0
	return roundi(max_cars * demand(hour))


static func demand(hour: float) -> float:
	var h := fposmod(hour, 24.0)
	if h < 5.0:
		return 0.2
	if h < 7.0:
		return lerpf(0.2, 1.0, (h - 5.0) / 2.0)
	if h < 10.0:
		return 1.0
	if h < 16.0:
		return 0.7
	if h < 19.0:
		return 1.0
	if h < 23.0:
		return lerpf(1.0, 0.3, (h - 19.0) / 4.0)
	return 0.25


## One more car on the road, out of your sight if `out_of_sight`.
func _spawn(out_of_sight: bool) -> bool:
	var you := _you()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	for _try in 16:
		var lane := _rng.randi_range(0, TrafficLanes.lanes.size() - 1)
		var l: Dictionary = TrafficLanes.lanes[lane]
		if float(l["length"]) < 6.0 or TrafficLanes.stub(lane):
			continue
		var along := _rng.randf_range(0.0, float(l["length"]) - 3.0)
		var p: Vector2 = l["a"] + (l["dir"] as Vector2) * along
		var d := p.distance_to(you)
		if d < (SPAWN_CLEAR if out_of_sight else 15.0):
			continue
		if out_of_sight and d < view_range and camera and camera.is_position_in_frustum(Vector3(p.x, ROAD_Y + 1.0, p.y)):
			continue
		var crowded := false
		for other in vehicles:
			if other.in_use and other.pos.distance_to(p) < 12.0:
				crowded = true
				break
		if crowded:
			continue
		var v: Vehicle = null
		for spare in vehicles:
			if not spare.in_use and spare.role == "":
				v = spare
				break
		if v == null:
			v = _new_vehicle()
		v.in_use = true
		v.speed = float(l["limit"]) * 0.6
		_set_route(v, lane, along)
		_sample(v)
		v.yaw = atan2(v.heading.x, v.heading.y)
		v.lamps.visible = _night
		if p.distance_to(you) < view_range:
			_show(v, true)
		return true
	return false


# ---------------------------------------------------------------- lights

func _build_signals() -> void:
	var light_path := Drawn.model_path(LIGHT_MODEL)
	var drawn := light_path != LIGHT_MODEL
	var scene := load(light_path) as PackedScene if ResourceLoader.exists(light_path) else null
	for lane: Dictionary in TrafficLanes.lanes:
		var node: int = lane["to"]
		if TrafficLanes.kinds[node] != "signal":
			continue
		var dir: Vector2 = lane["dir"]
		var right: Vector2 = lane["right"]
		var at: Vector2 = TrafficLanes.nodes[node] - dir * 5.3 + right * 5.3
		var post := StaticBody3D.new()
		post.name = "TrafficLight%d_%d" % [node, signals.size()]
		post.position = Vector3(at.x, Island.FLAT, at.y)
		post.rotation.y = atan2(-dir.y, dir.x)  # the lamps (model -x) face the oncoming cars
		add_child(post)
		post.add_child(Build.box_shape(Vector3(0.3, 3.0, 0.3), Vector3(0, 1.5, 0)))
		if scene:
			var model := scene.instantiate() as Node3D
			model.scale = Vector3.ONE * LIGHT_SCALE
			post.add_child(model)
		else:
			post.add_child(Build.box_mesh(Vector3(0.16, 4.1, 0.16), Build.material(Color(0.3, 0.32, 0.36), 0.5), Vector3(0, 2.05, 0)))
		var lamps: Array[MeshInstance3D] = []
		for k in 3:
			var side := 0.2 if drawn else 0.25  # drawn: a crystal set on its corner
			var lamp := Build.box_mesh(Vector3(0.05, side, side), _lamp_off, Vector3(LAMP_X, LAMP_YS[k], 0.0), Vector3(PI / 4.0 if drawn else 0.0, 0, 0))
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			post.add_child(lamp)
			lamps.append(lamp)
		signals.append({"node": node, "axis": lane["axis"], "lamps": lamps, "state": ""})


## "green", "amber" or "red" for cars going along `axis` into crossing `node`.
func light_state(node: int, axis: int) -> String:
	var half := GREEN + AMBER + ALL_RED
	var t := fposmod(_time + node * 7.3, half * 2.0)
	var mine := t if axis == 0 else fposmod(t - half, half * 2.0)
	if mine < GREEN:
		return "green"
	if mine < GREEN + AMBER:
		return "amber"
	return "red"


func _update_signals() -> void:
	for light in signals:
		var state := light_state(light["node"], light["axis"]) if lights_on else "off"
		if state == light["state"]:
			continue
		light["state"] = state
		var lamps: Array[MeshInstance3D] = light["lamps"]
		for k in 3:
			var lit: bool = ["red", "amber", "green"][k] == state
			lamps[k].material_override = _lamp_on[k] if lit else _lamp_off


# ---------------------------------------------------------------- parking

## The driveway pads, one mesh for all of them.
func _build_pads() -> void:
	var spots := TrafficLanes.parking_spots()
	if spots.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for spot: Array in spots:
		var c: Vector2 = spot[0]
		var along: Vector2 = spot[1]
		var across := Vector2(-along.y, along.x)
		var hl := along * TrafficLanes.PARK_LENGTH / 2.0
		var hd := across * TrafficLanes.PARK_DEPTH / 2.0
		var corners: Array[Vector2] = [c - hl - hd, c + hl - hd, c + hl + hd, c - hl + hd]
		var y := Island.FLAT + 0.03
		for tri: Array in [[0, 1, 2], [0, 2, 3]]:
			for i: int in tri:
				st.add_vertex(Vector3(corners[i].x, y, corners[i].y))
	var pads := MeshInstance3D.new()
	pads.name = "ParkingPads"
	pads.mesh = st.commit()
	var asphalt := Materials.surface("asphalt").duplicate() as BaseMaterial3D  # shared: don't change the original
	asphalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	pads.material_override = asphalt
	pads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pads)


## As many parked cars as the setting says, in seeded spots.
func _sync_parked() -> void:
	var spots := TrafficLanes.parking_spots()
	var want := mini(parked_count, spots.size())
	while parked.size() > want:
		var gone: ParkedCar = parked.pop_back()
		_spot_taken.erase(gone.spot)
		gone.queue_free()
	var order: Array[int] = []
	for k in spots.size():
		order.append(k)
	var shuffle := RandomNumberGenerator.new()
	shuffle.seed = 99
	for k in range(order.size() - 1, 0, -1):
		var j := shuffle.randi_range(0, k)
		var swap := order[k]
		order[k] = order[j]
		order[j] = swap
	var you := _you() if main and main.player else Vector2(INF, INF)
	for k in order:
		if parked.size() >= want:
			break
		if _spot_taken.has(k) or reserved_spots.has(k) or (fleet and fleet.visiting(k)) or (spots[k][0] as Vector2).distance_to(you) < 12.0:
			continue
		_park_at(k, MODEL_DIR + str(MODELS[(k * 3 + 1) % MODELS.size()]) + ".glb")


func _park_at(spot: int, path: String) -> void:
	var data: Array = TrafficLanes.parking_spots()[spot]
	var c: Vector2 = data[0]
	var heading: Vector2 = data[1]
	var pc := ParkedCar.new()
	pc.position = Vector3(c.x, Island.FLAT + 0.03, c.y)
	pc.rotation.y = atan2(heading.x, heading.y)
	add_child(pc)
	pc.setup(self, path, spot)
	World._set_outside_layer(pc)
	parked.append(pc)
	_spot_taken[spot] = pc


## E on a parked car: it's yours to drive for now.
func borrow(pc: ParkedCar, player: Node) -> Car:
	var car := Car.new(pc.model_path)
	car.borrowed = true
	car.fuel = _rng.randf_range(0.45, 0.9) * Car.FUEL_CAPACITY
	add_child(car)
	World._set_outside_layer(car)
	car.global_transform = Transform3D(pc.global_basis, pc.global_position + Vector3(0, 0.6, 0))
	main.watch_car(car)
	parked.erase(pc)
	_spot_taken.erase(pc.spot)
	pc.queue_free()
	borrowed.append(car)
	car.enter(player)
	return car


## Borrowed cars you've left far behind go home; their spot gets a car again.
func _return_borrowed() -> void:
	var you: Vector3 = main.player.global_position
	for car in borrowed.duplicate():
		if not is_instance_valid(car):
			borrowed.erase(car)
			continue
		if car.driver == null and main.player.get("driving") != car and car.global_position.distance_to(you) > RETURN_DISTANCE:
			borrowed.erase(car)
			car.queue_free()
			_sync_parked()


# ---------------------------------------------------------------- settings

## Settings from the World tab.
func apply_world(world: Dictionary) -> void:
	max_cars = int(world.get("traffic_cars", max_cars))
	lights_on = bool(world.get("traffic_lights", lights_on))
	view_range = float(world.get("traffic_range", view_range))
	if fleet:
		fleet.apply_world(world)
	var new_parked := int(world.get("parked_cars", parked_count))
	if new_parked != parked_count:
		parked_count = new_parked
		_sync_parked()
	if main and main.player:
		_slow_tick()


## Cars out driving right now (not counting the bus and service vehicles).
func active_count() -> int:
	var count := 0
	for v in vehicles:
		if v.in_use and v.role == "":
			count += 1
	return count
