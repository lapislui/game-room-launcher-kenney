class_name TrafficLanes
extends RefCounted
## The roads as cars see them: every street of the TownRoutes graph has two
## lanes (drive on the right), each running from just past one crossing to
## the stop line of the next. At a crossing a car picks its next lane and
## follows a curve into it. Crossings are one of:
##   "signal"    four ways: traffic lights (or, with them off, take turns)
##   "priority"  a T: the through road goes, the side road gives way
##   "allway"    take turns
##   "plain"     a bend, or the end of a road (turn round)
## Also: the parking spots beside the pavements, in the gaps between lots.

const LANE := 1.75  # lane centre to the street's centre line
const SETBACK := 4.8  # crossing centre to the stop line
const CRUISE := 11.0  # m/s (about 40 km/h) on the streets
const ROAD_CRUISE := 13.0  # on Main Street
const TURN_SPEED := 5.5
const UTURN_SPEED := 3.5
## Parking: a car-sized pad beside the pavement.
const PARK_LENGTH := 5.4
const PARK_DEPTH := 3.0
const PARK_EVERY := 9.0

## {from, to (node ids), a (start), b (stop line), dir, right, axis (0 along
## x, 1 along z), length, limit (m/s), reverse (the other lane's id)}
static var lanes: Array[Dictionary] = []
static var nodes: Array[Vector2] = []
static var kinds: Array[String] = []
## For "priority" crossings: the axis that goes first.
static var priority_axis: Array[int] = []
static var _out: Dictionary = {}  # node -> Array of lane ids leaving it
static var _spots: Array = []
static var _hops: Array = []  # [from lane][to lane] -> the next lane to take (-1: no way)


static func build() -> void:
	_hops.clear()
	if not lanes.is_empty():
		return
	nodes = TownRoutes.graph_points().duplicate()
	var edges := TownRoutes.graph_edges()
	var links: Array = []  # node -> directions of its edges
	for _k in nodes.size():
		links.append([])
	for edge: Array in edges:
		var a: int = edge[0]
		var b: int = edge[1]
		(links[a] as Array).append((nodes[b] - nodes[a]).normalized())
		(links[b] as Array).append((nodes[a] - nodes[b]).normalized())
	kinds.clear()
	priority_axis.clear()
	for k in nodes.size():
		var dirs: Array = links[k]
		var kind := "plain"
		var axis := -1
		if dirs.size() >= 4:
			kind = "signal"
		elif dirs.size() == 3:
			kind = "allway"
			for i in 3:
				for j in range(i + 1, 3):
					if (dirs[i] as Vector2).dot(dirs[j]) < -0.95:
						kind = "priority"
						axis = axis_of(dirs[i])
		kinds.append(kind)
		priority_axis.append(axis)
	lanes.clear()
	_out.clear()
	for edge: Array in edges:
		var a: int = edge[0]
		var b: int = edge[1]
		var main_road: bool = is_equal_approx(float(edge[2]), TownRoutes.ROAD_OFFSET)
		var forward := _make_lane(a, b, links, main_road)
		var back := _make_lane(b, a, links, main_road)
		forward["reverse"] = lanes.size() + 1
		back["reverse"] = lanes.size()
		for lane in [forward, back]:
			var id := lanes.size()
			lanes.append(lane)
			if not _out.has(lane["from"]):
				_out[lane["from"]] = []
			(_out[lane["from"]] as Array).append(id)


static func _make_lane(a: int, b: int, links: Array, main_road: bool) -> Dictionary:
	var dir := (nodes[b] - nodes[a]).normalized()
	var right := Vector2(-dir.y, dir.x)
	var length := nodes[a].distance_to(nodes[b])
	var start := minf(_setback(a, dir, links), length * 0.4)
	var stop := minf(_setback(b, -dir, links), length * 0.4)
	return {
		"from": a, "to": b, "dir": dir, "right": right, "axis": axis_of(dir),
		"a": nodes[a] + dir * start + right * LANE,
		"b": nodes[b] - dir * stop + right * LANE,
		"length": length - start - stop,
		"limit": ROAD_CRUISE if main_road else CRUISE,
	}


## How far from node `k` its lanes stop: a crossing's width, a bend's curve,
## nothing for a straight join.
static func _setback(k: int, away: Vector2, links: Array) -> float:
	var dirs: Array = links[k]
	if dirs.size() >= 3:
		return SETBACK
	if dirs.size() == 1:
		return 2.5  # a dead end: room to turn round
	for d: Vector2 in dirs:
		if d.dot(away) < 0.95:  # the other edge
			return 0.0 if d.dot(away) < -0.95 else 3.5
	return 0.0


static func axis_of(dir: Vector2) -> int:
	return 0 if absf(dir.x) >= absf(dir.y) else 1


## Lanes leaving node `k`.
static func out_of(k: int) -> Array:
	return _out.get(k, [])


## Where a car on lane `id` can go at its end: every lane out of the crossing
## but straight back, unless that's the only way (a dead end).
static func next_options(id: int) -> Array[int]:
	var lane := lanes[id]
	var out: Array[int] = []
	for next: int in out_of(lane["to"]):
		if next != lane["reverse"] and not stub(next):
			out.append(next)
	if out.is_empty():
		out.append(lane["reverse"])
	return out


## A lane into a short dead end (Main Street's stubs past the last
## crossings): too tight to turn round in, so nobody drives into it.
static func stub(id: int) -> bool:
	var lane := lanes[id]
	return out_of(lane["to"]).size() == 1 and nodes[lane["from"]].distance_to(nodes[lane["to"]]) < 10.0


## The lane to take after `from` on the shortest way (by length) to the
## start of lane `to`. With from == to it's the way round the block back to
## it. -1 if there's no way.
static func hop(from: int, to: int) -> int:
	if _hops.is_empty():
		_make_hops()
	return _hops[from][to]


static func _make_hops() -> void:
	_hops.clear()
	for source in lanes.size():
		var row: Array[int] = []
		row.resize(lanes.size())
		row.fill(-1)
		var best: Array[float] = []
		best.resize(lanes.size())
		best.fill(INF)
		var done: Array[bool] = []
		done.resize(lanes.size())
		done.fill(false)
		for first in next_options(source):
			best[first] = 0.0
			row[first] = first
		while true:
			var pick := -1
			for k in lanes.size():
				if not done[k] and best[k] < INF and (pick < 0 or best[k] < best[pick]):
					pick = k
			if pick < 0:
				break
			done[pick] = true
			for next in next_options(pick):
				var cost := best[pick] + float(lanes[pick]["length"])
				if cost < best[next]:
					best[next] = cost
					row[next] = row[pick]
		_hops.append(row)


## Lane and distance along it (from its start) of the kerb beside parking
## spot `spot`, on the side the spot is on.
static func spot_lane(spot: int) -> Array:
	var data: Array = parking_spots()[spot]
	return nearest(data[2], data[1])


## Pick the next lane: mostly straight on, sometimes a turn.
static func pick_next(id: int, rng: RandomNumberGenerator) -> int:
	var options := next_options(id)
	var dir: Vector2 = lanes[id]["dir"]
	var weights: Array[float] = []
	var total := 0.0
	for next in options:
		var w := 2.5 if (lanes[next]["dir"] as Vector2).dot(dir) > 0.7 else 1.0
		weights.append(w)
		total += w
	var roll := rng.randf() * total
	for k in options.size():
		roll -= weights[k]
		if roll <= 0.0:
			return options[k]
	return options[options.size() - 1]


## The curve from the end of lane `id` into the start of lane `next`
## (points after the stop line, ending at the next lane's start).
static func turn(id: int, next: int) -> Array[Vector2]:
	var from: Vector2 = lanes[id]["b"]
	var to: Vector2 = lanes[next]["a"]
	var d_in: Vector2 = lanes[id]["dir"]
	var d_out: Vector2 = lanes[next]["dir"]
	var out: Array[Vector2] = []
	var gap := from.distance_to(to)
	if gap < 0.3:
		out.append(to)
		return out
	var k := 3.0 if d_in.dot(d_out) < -0.7 else gap * 0.55
	var c1 := from + d_in * k
	var c2 := to - d_out * k
	var steps := 8 if gap > 3.0 else 3
	for s in range(1, steps + 1):
		var t := float(s) / steps
		var u := 1.0 - t
		out.append(from * u * u * u + c1 * 3.0 * u * u * t + c2 * 3.0 * u * t * t + to * t * t * t)
	return out


## How fast to take the turn from lane `id` into `next`. Straight on into a
## short stretch: slow enough to still stop at the crossing on its far end.
static func turn_speed(id: int, next: int) -> float:
	var dot := (lanes[id]["dir"] as Vector2).dot(lanes[next]["dir"])
	if dot > 0.7:
		var limit := float(lanes[next]["limit"])
		if kinds[lanes[next]["to"]] == "plain":
			return limit
		return minf(limit, maxf(TURN_SPEED, sqrt(1.6 * TownTraffic.BRAKE * maxf(0.0, float(lanes[next]["length"]) - 3.0))))
	return UTURN_SPEED if dot < -0.7 else TURN_SPEED


## The lane nearest `p` (going roughly along `heading`, if given), and how far
## along it `p` is: [lane id, distance from its start].
static func nearest(p: Vector2, heading := Vector2.ZERO) -> Array:
	var best := [-1, 0.0]
	var best_d := INF
	for id in lanes.size():
		var lane := lanes[id]
		if heading != Vector2.ZERO and (lane["dir"] as Vector2).dot(heading) < 0.3:
			continue
		var q := Geometry2D.get_closest_point_to_segment(p, lane["a"], lane["b"])
		var d := q.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = [id, (lane["a"] as Vector2).distance_to(q)]
	return best


# ---------------------------------------------------------------- parking

## Spots for parked cars: [centre, heading (unit, along the street), kerb
## point (where the pad meets the pavement)]. In the gaps between lots, off
## the streets and pavements, on flat ground. Same every time.
static func parking_spots() -> Array:
	if not _spots.is_empty():
		return _spots
	var taken: Array[Rect2] = TownPlan.reserved()
	taken.append_array(TownPlan.footprints())
	var stalls: Array[Rect2] = []  # market stalls and street trees
	for spec: Array in SupplyStall.STALLS:
		var at := TownPlaces.stall_spot(str(spec[0]))
		stalls.append(Rect2(at - Vector2(4.0, 4.0), Vector2(8.0, 8.0)))
	var streets: Array = []
	for street: Array in TownPlan.STREETS:
		streets.append([street[0], street[1], TownPlan.STREET_HALF_WIDTH])
	for k in Island.ROAD.size() - 1:
		streets.append([Island.ROAD[k], Island.ROAD[k + 1], Island.ROAD_HALF_WIDTH])
	for tree in TownDistricts.street_tree_spots():
		stalls.append(Rect2(tree - Vector2(1.2, 1.2), Vector2(2.4, 2.4)))
	var placed: Array[Rect2] = []
	for street: Array in streets:
		var a: Vector2 = street[0]
		var b: Vector2 = street[1]
		var dir := (b - a).normalized()
		var side_dir := Vector2(-dir.y, dir.x)
		var length := a.distance_to(b)
		for side: float in [1.0, -1.0]:
			var t := 10.0
			while t < length - 10.0:
				var kerb := a + dir * t + side_dir * side * (float(street[2]) + TownPlan.PAVEMENT)
				var centre := kerb + side_dir * side * (PARK_DEPTH / 2.0)
				var rect := _oriented_rect(centre, dir, PARK_LENGTH, PARK_DEPTH)
				if _spot_ok(rect, centre, taken, stalls, placed, streets):
					placed.append(rect.grow(1.5))
					# Cars park facing the way traffic goes on that side.
					_spots.append([centre, dir * side, kerb])
					t += PARK_EVERY
				else:
					t += 2.0
	return _spots


static func _oriented_rect(centre: Vector2, dir: Vector2, length: float, depth: float) -> Rect2:
	var half := Vector2(absf(dir.x) * length + absf(dir.y) * depth, absf(dir.y) * length + absf(dir.x) * depth) / 2.0
	return Rect2(centre - half, half * 2.0)


static func _spot_ok(rect: Rect2, centre: Vector2, taken: Array[Rect2], stalls: Array[Rect2], placed: Array[Rect2], streets: Array) -> bool:
	for corner: Vector2 in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
		if TownPlan.flat_distance(corner) > 0.0 or corner.distance_to(Island.CENTER) > TownPlan.LOT_RADIUS:
			return false
	var padded := rect.grow(0.6)
	for other in taken:
		if other.intersects(padded):
			return false
	for other in stalls:
		if other.intersects(padded):
			return false
	for other in placed:
		if other.intersects(rect):
			return false
	for street: Array in streets:
		var s := Rect2(street[0], Vector2.ZERO).expand(street[1]).grow(float(street[2]) + TownPlan.PAVEMENT - 0.05)
		if s.intersects(rect):
			return false
	return TownPlan.street_distance(centre) > 0.0
