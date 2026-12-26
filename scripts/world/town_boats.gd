class_name TownBoats
extends Node3D
## Life on the water, from the Watercraft Kit:
##   ferry      the island ferry, moored at the end of the south pier; it
##              leaves on a cruise round the island at 8:00, 12:00, 16:00 and
##              20:00. Walk aboard over the gangway and it carries you along.
##   fishing    two boats moored off the north pier: out to the fishing
##              grounds north-east at dawn, back in the afternoon
##   sailboat   tacks to and fro off the south coast all day
## The boats follow fixed, smoothed courses that never cross (the ferry keeps
## to a ring 172 m out, inside the island's invisible wall at 180 m; the
## others stay nearer in), so they need no steering. They're kinematic bodies,
## so you can stand on them, and they stop while a game runs.

const DIR := "res://assets/models/kenney_watercraft/"
const RING := 172.0  # the ferry's course round the island, from Island.CENTER
const FERRY_SCALE := 1.5
const FERRY_SPEED := 6.0  # cruising speed, faster on short days (see ferry_pace)
const FERRY_TIMES := [8.0, 12.0, 16.0, 20.0]
const FERRY_TURNAROUND := 40.0  # seconds at the pier at least, to get on and off (half a game hour at most)
const FERRY_GAP := 4.0  # game hours between sailings: a cruise and its turnaround fit in it
## The ferry model, in its own units: where the water comes up to, the deck,
## the deckhouse and the gangway gap in the rails (both sides, near the stern).
const WATERLINE := 2.6
const DECK := 3.9
const GANGWAY_Z := -2.5
## Docked at the tip of the south pier, bow to the north, its starboard side
## (model +x, turned to face west) against the pier.
const DOCK := Vector2(201.85, 10.25)
const BOAT_SCALE := 2.2
const FISHING_OUT := 5.5
const FISHING_BACK := 15.0

## One boat on its course.
class Boat:
	var body: AnimatableBody3D
	var model: Node3D
	var role := ""
	var course := PackedVector2Array()
	var cum := PackedFloat32Array()
	var dist := 0.0
	var speed := 0.0
	var top_speed := 4.0
	var accel := 0.5
	var moving := false
	var loop := false  # the sailboat goes round and round
	var bob := 0.0  # phase
	var pos := Vector2.ZERO
	var heading := Vector2(0, 1)
	var float_y := 0.0  # body y on the water

var main: Node
var enabled := true
var frozen := false:
	set(value):
		frozen = value
		process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
var boats: Array[Boat] = []
var ferry: Boat
var gangway: CollisionShape3D
var gangway_mesh: MeshInstance3D
var ferry_light: OmniLight3D
var _done_today := {}
var _last_hour := -1.0
var _time := 0.0
var _docked_at := -INF
var _out_course := {}  # role -> the course out, and back (reversed)


func build(owner_main: Node) -> void:
	main = owner_main
	name = "Boats"
	_build_ferry()
	# Two lanes along the coast, 6 m apart, so neither crosses the other's
	# mooring, course or fishing spot (and both stay inside the ferry's ring).
	_build_fishing("fishing_a", "boat-fishing-small", Vector2(176.0, -27.0), 158.0, -0.70,
			[Vector2(182.0, -33.0), Vector2(195.0, -33.0)])
	_build_fishing("fishing_b", "boat-tug-a", Vector2(188.0, -27.0), 164.0, -0.95,
			[Vector2(197.0, -27.0)])
	_build_sailboat()
	World._set_outside_layer(self)  # built after the world's pass: lit by the sun and moon too


# ---------------------------------------------------------------- courses

## A smooth course through `points` (Catmull-Rom), sampled every few metres.
static func smooth(points: Array[Vector2], closed := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	var segments := n if closed else n - 1
	for k in segments:
		var p0: Vector2 = points[(k - 1 + n) % n] if closed or k > 0 else points[k]
		var p1: Vector2 = points[k]
		var p2: Vector2 = points[(k + 1) % n]
		var p3: Vector2 = points[(k + 2) % n] if closed or k + 2 < n else p2
		var steps := maxi(2, ceili(p1.distance_to(p2) / 3.0))
		for j in steps:
			var t := float(j) / steps
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	out.append(points[0] if closed else points[n - 1])
	return out


static func ring_point(radius: float, angle: float) -> Vector2:
	return Island.CENTER + Vector2(cos(angle), sin(angle)) * radius


## The ferry's cruise: north off the pier, out to the ring, all the way round
## (north first, so anticlockwise on the map) and in again from the south.
static func ferry_course() -> PackedVector2Array:
	var pts: Array[Vector2] = [DOCK, DOCK + Vector2(0.6, -9.0), Vector2(206.5, -13.0)]
	var a := -0.12
	while a > -TAU + 0.3:
		pts.append(ring_point(RING, a))
		a -= 0.16
	pts.append(Vector2(205.0, 32.0))
	pts.append(DOCK + Vector2(0.4, 9.0))
	pts.append(DOCK)
	return smooth(pts)


static func _cum(course: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var total := 0.0
	for k in course.size():
		if k > 0:
			total += course[k - 1].distance_to(course[k])
		out.append(total)
	return out


# ---------------------------------------------------------------- the boats

func _new_boat(role: String, path: String, size: float, waterline: float, at: Vector2, heading: Vector2) -> Boat:
	var boat := Boat.new()
	boat.role = role
	boat.body = AnimatableBody3D.new()
	boat.body.name = role.capitalize().replace(" ", "")
	boat.body.add_to_group("boats")
	# Placed before it joins the world: a kinematic body that starts at the
	# origin sweeps through the room on its first step out to sea.
	boat.body.transform = Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.y)), Vector3(at.x, Island.SEA_LEVEL, at.y))
	add_child(boat.body)
	var model: Node3D = null
	path = Drawn.model_path(path)
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		model = scene.instantiate() as Node3D if scene else null
	if model == null:  # the old box boat
		model = _box_boat(Color(0.9, 0.9, 0.95))
		size = 1.0
		waterline = 0.3
	model.name = "Model"
	model.scale = Vector3.ONE * size
	boat.model = model
	boat.body.add_child(model)
	boat.float_y = Island.SEA_LEVEL - waterline * size
	boat.pos = at
	boat.heading = heading
	boat.bob = randf() * TAU
	_place(boat)
	boats.append(boat)
	return boat


static func _box_boat(colour: Color) -> Node3D:
	var model := Node3D.new()
	var hull := Build.material(colour, 0.6)
	model.add_child(Build.box_mesh(Vector3(2.6, 1.4, 7.0), hull, Vector3(0, 0.7, 0)))
	model.add_child(Build.box_mesh(Vector3(2.0, 1.6, 2.4), Build.material(Color(0.95, 0.95, 0.95), 0.5), Vector3(0, 2.2, -1.0)))
	return model


func _place(boat: Boat) -> void:
	var yaw := atan2(boat.heading.x, boat.heading.y)
	boat.body.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(boat.pos.x, boat.float_y, boat.pos.y))


func _build_ferry() -> void:
	ferry = _new_boat("ferry", DIR + "ship-ocean-liner-small.glb", FERRY_SCALE, WATERLINE, DOCK, Vector2(0, -1))
	ferry.top_speed = FERRY_SPEED
	ferry.course = ferry_course()
	ferry.cum = _cum(ferry.course)
	var s := FERRY_SCALE
	var b := ferry.body
	# Hull and deck, the deckhouse, rails with the gangway gaps, bow and stern rails.
	b.add_child(Build.box_shape(Vector3(4.6, DECK, 14.6) * s, Vector3(0, DECK / 2.0, 3.04) * s))
	b.add_child(Build.box_shape(Vector3(2.5, 1.8, 6.0) * s, Vector3(0, DECK + 0.9, 3.0) * s))
	for x: float in [-2.3, 2.3]:
		b.add_child(Build.box_shape(Vector3(0.1, 0.7, 6.9) * s, Vector3(x, DECK + 0.35, 6.95) * s))  # GANGWAY_Z + 1 .. bow
		b.add_child(Build.box_shape(Vector3(0.1, 0.7, 1.0) * s, Vector3(x, DECK + 0.35, -4.0) * s))  # stern corner .. GANGWAY_Z - 1
	for z: float in [-4.45, 10.5]:
		b.add_child(Build.box_shape(Vector3(4.6, 0.7, 0.1) * s, Vector3(0, DECK + 0.35, z) * s))
	# The gangway over to the pier (out while it's moored).
	var pier_top := Island.FLAT + 0.1 - ferry.float_y
	var deck_y := DECK * s
	var reach := 1.5
	var edge := 2.3 * s
	var slope := atan2(deck_y - pier_top, reach)
	var centre := Vector3(edge + reach / 2.0 - 0.1, (deck_y + pier_top) / 2.0 - 0.05, GANGWAY_Z * s)
	gangway = Build.box_shape(Vector3(reach + 0.3, 0.1, 1.8), centre)
	gangway.rotation.z = -slope  # down towards the pier (model +x)
	b.add_child(gangway)
	gangway_mesh = Build.box_mesh(Vector3(reach + 0.3, 0.08, 1.6), Build.material(Color(0.45, 0.35, 0.25), 0.7), centre, Vector3(0, 0, -slope))
	b.add_child(gangway_mesh)
	# A deck light for the evening cruise.
	ferry_light = OmniLight3D.new()
	ferry_light.position = Vector3(0, DECK + 2.6, 3.0) * s
	ferry_light.light_color = Color(1.0, 0.85, 0.6)
	ferry_light.light_energy = 1.4
	ferry_light.omni_range = 16.0
	ferry_light.light_cull_mask = DayNight.OUTSIDE
	ferry_light.visible = false
	b.add_child(ferry_light)
	_set_gangway(true)


func _set_gangway(out: bool) -> void:
	gangway.set_deferred("disabled", not out)
	gangway_mesh.visible = out


func _build_fishing(role: String, model: String, mooring: Vector2, radius: float, ground_angle: float, exit: Array[Vector2]) -> void:
	var boat := _new_boat(role, DIR + model + ".glb", BOAT_SCALE, 0.45, mooring, Vector2(1, 0))
	boat.top_speed = 4.5
	boat.body.add_child(Build.box_shape(Vector3(1.7, 1.6, 3.6) * BOAT_SCALE, Vector3(0, 0.8 * BOAT_SCALE, 0)))
	# Out of the harbour past the pier ends, then north along its lane.
	var pts: Array[Vector2] = [mooring]
	pts.append_array(exit)
	var last := exit[exit.size() - 1]
	var a := atan2(last.y - Island.CENTER.y, last.x - Island.CENTER.x) - 0.12
	while a > ground_angle:
		pts.append(ring_point(radius, a))
		a -= 0.12
	pts.append(ring_point(radius, ground_angle))
	_out_course[role] = smooth(pts)


func _build_sailboat() -> void:
	var start := ring_point(158.0, 0.9)
	var boat := _new_boat("sailboat", DIR + "boat-sail-a.glb", 2.0, 0.4, start, Vector2(0, 1))
	boat.top_speed = 3.0
	boat.loop = true
	boat.body.add_child(Build.box_shape(Vector3(1.7, 1.6, 3.6) * 2.0, Vector3(0, 0.8 * 2.0, 0)))
	var pts: Array[Vector2] = []
	var a := 0.9
	while a < 1.6:
		pts.append(ring_point(158.0, a))
		a += 0.1
	a = 1.6
	while a > 0.9:
		pts.append(ring_point(165.0, a))
		a -= 0.1
	boat.course = smooth(pts, true)
	boat.cum = _cum(boat.course)
	boat.moving = true


# ---------------------------------------------------------------- moving

func _physics_process(delta: float) -> void:
	if main == null:
		return
	_time += delta
	var hour: float = main.day_night.hour if main.day_night else 12.0
	if hour < _last_hour:
		_done_today.clear()
	_last_hour = hour
	_schedule(hour)
	for boat in boats:
		if boat.moving and (enabled or not boat.loop):  # switched off: the sailboat waits where it is
			_sail(boat, delta)
		# A gentle bob for the small boats (the ferry's too big to notice, and
		# it carries you).
		if boat != ferry:
			boat.model.position.y = sin(_time * 1.3 + boat.bob) * 0.06
			boat.model.rotation.z = sin(_time * 0.9 + boat.bob) * 0.03
	var night: bool = main.day_night.is_night if main.day_night else false
	ferry_light.visible = night and ferry.moving


func _schedule(hour: float) -> void:
	if not enabled:
		return
	if not ferry.moving and _time - _docked_at >= ferry_pace()["turnaround"]:
		# Each sailing until the next one's due: on a short day a cruise can
		# run past the next time, and that sailing leaves late, not never.
		for k in FERRY_TIMES.size():
			var time: float = FERRY_TIMES[k]
			var until: float = FERRY_TIMES[k + 1] if k + 1 < FERRY_TIMES.size() else 24.0
			var key := "ferry@%.0f" % time
			if not _done_today.has(key) and hour >= time and hour < until:
				_done_today[key] = true
				depart_ferry()
				break
	for role: String in ["fishing_a", "fishing_b"]:
		var boat := _boat(role)
		if boat == null or boat.moving:
			continue
		# Stopped, it's either at its mooring or out at its fishing spot.
		var lag := 0.25 if role == "fishing_b" else 0.0
		var home := boat.pos.distance_to(_out_course[role][0]) < 1.0
		var fishing_hours := hour >= FISHING_OUT + lag and hour < FISHING_BACK + lag
		if home and fishing_hours and not _done_today.has(role + "_out"):
			_done_today[role + "_out"] = true
			_send(boat, _out_course[role])
		elif not home and not fishing_hours:
			var back: PackedVector2Array = (_out_course[role] as PackedVector2Array).duplicate()
			back.reverse()
			_send(boat, back)


func _boat(role: String) -> Boat:
	for boat in boats:
		if boat.role == role:
			return boat
	return null


func _send(boat: Boat, course: PackedVector2Array) -> void:
	boat.course = course
	boat.cum = _cum(course)
	boat.dist = 0.0
	boat.speed = 0.0
	boat.moving = true


## Off on a cruise now (also used by the tests).
func depart_ferry() -> void:
	if ferry.moving:
		return
	var pace := ferry_pace()
	ferry.top_speed = pace["speed"]
	ferry.accel = pace["accel"]
	_set_gangway(false)
	ferry.course = ferry_course()
	ferry.cum = _cum(ferry.course)
	ferry.dist = 0.0
	ferry.speed = 0.0
	ferry.moving = true


## How fast the ferry sails and how long it waits at the pier, so that a
## cruise and its turnaround fit the gap between sailings (with a little to spare) at
## the current day length (on a 12-minute day four game hours are only two
## real minutes): {speed, accel, turnaround}, in metres and real seconds.
static var _ferry_length := -1.0


static func ferry_pace() -> Dictionary:
	var hour := DayNight.day_minutes * 60.0 / 24.0  # real seconds per game hour
	var turnaround := minf(FERRY_TURNAROUND, hour * 0.5)
	if _ferry_length < 0.0:
		var course := ferry_course()
		_ferry_length = _cum(course)[course.size() - 1]
	var length := _ferry_length
	var budget := FERRY_GAP * hour * 0.95 - turnaround
	# Speeding up and easing in alongside cost about 15 s more.
	var speed := maxf(FERRY_SPEED, length / maxf(budget - 15.0, 1.0))
	return {"speed": speed, "accel": maxf(0.5, speed / 12.0), "turnaround": turnaround}


## Back at the pier at once, gangway out (used by the tests).
func dock_ferry() -> void:
	ferry.moving = false
	ferry.speed = 0.0
	ferry.pos = DOCK
	ferry.heading = Vector2(0, -1)
	_place(ferry)
	_set_gangway(true)
	_docked_at = _time


func _sail(boat: Boat, delta: float) -> void:
	var total: float = boat.cum[boat.cum.size() - 1]
	var left := total - boat.dist
	var target := boat.top_speed
	if not boat.loop:
		target = minf(target, sqrt(2.0 * 0.7 * boat.accel * maxf(0.0, left)) + 0.2)  # ease in alongside
	boat.speed = move_toward(boat.speed, target, boat.accel * delta)
	boat.dist += boat.speed * delta
	if boat.loop:
		boat.dist = fmod(boat.dist, total)
	elif boat.dist >= total:
		boat.dist = total
		boat.moving = false
		boat.speed = 0.0
		if boat == ferry:
			_set_gangway(true)
			_docked_at = _time
	# Where along the course, and which way it points (a little ahead, so it
	# turns smoothly).
	var at := _sample(boat, boat.dist)
	var ahead := _sample(boat, minf(boat.dist + 4.0, total) if not boat.loop else fmod(boat.dist + 4.0, total))
	boat.pos = at
	if ahead.distance_to(at) > 0.3:
		boat.heading = boat.heading.slerp((ahead - at).normalized(), minf(1.0, delta * 3.0)).normalized()
	if not boat.moving and boat == ferry:
		boat.heading = Vector2(0, -1)
	_place(boat)


func _sample(boat: Boat, d: float) -> Vector2:
	var lo := 0
	var hi := boat.cum.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if boat.cum[mid] < d:
			lo = mid
		else:
			hi = mid
	var length: float = boat.cum[hi] - boat.cum[lo]
	var t := (d - boat.cum[lo]) / length if length > 0.001 else 0.0
	return boat.course[lo].lerp(boat.course[hi], clampf(t, 0.0, 1.0))


## Is `node` standing on the ferry's deck?
func aboard(node: Node3D) -> bool:
	var local := ferry.body.global_transform.affine_inverse() * node.global_position
	var s := FERRY_SCALE
	return absf(local.x) < 2.4 * s and local.z > -4.6 * s and local.z < 10.7 * s and local.y > DECK * s - 0.5 and local.y < DECK * s + 3.0


func apply_world(world: Dictionary) -> void:
	enabled = bool(world.get("boats", enabled))
