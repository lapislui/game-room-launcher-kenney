class_name TownRoutes
extends RefCounted
## Walking routes through town: a graph of the streets (TownPlan.STREETS and
## the main road), so people walk along the pavements and round the blocks
## instead of straight through buildings. Built once, shared.
##
##   TownRoutes.path(from, to)  the points to walk after `from`, ending at `to`

## How far from a street's centre line people walk: on the pavement.
const PAVEMENT_OFFSET := TownPlan.STREET_HALF_WIDTH + TownPlan.PAVEMENT / 2.0
## The main road's pavement is narrower (market stalls stand on it).
const ROAD_OFFSET := Island.ROAD_HALF_WIDTH + 0.6
## Closer than this, and nothing in the way: walk straight there.
const STRAIGHT := 25.0
const SNAP := 0.6  # points closer than this are one crossing

static var _graph: AStar2D
static var _points: Array[Vector2] = []
## Edges as [a id, b id, pavement offset].
static var _edges: Array = []


static func graph() -> AStar2D:
	if _graph == null:
		_build()
	return _graph


## The graph's points (crossings, corners and ends) and edges [a, b, pavement
## offset], for the traffic lanes.
static func graph_points() -> Array[Vector2]:
	graph()
	return _points


static func graph_edges() -> Array:
	graph()
	return _edges


static func node_count() -> int:
	graph()
	return _points.size()


## Everything on the street network: TownPlan streets and the main road.
static func segments() -> Array:
	var out := []
	for street: Array in TownPlan.STREETS:
		out.append([street[0], street[1], PAVEMENT_OFFSET])
	for k in Island.ROAD.size() - 1:
		out.append([Island.ROAD[k], Island.ROAD[k + 1], ROAD_OFFSET])
	return out


static func _build() -> void:
	_graph = AStar2D.new()
	_points.clear()
	_edges.clear()
	var segs := segments()
	for seg: Array in segs:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		# Where other streets cross or join this one, it's split.
		var cuts: Array[float] = [0.0, 1.0]
		for other: Array in segs:
			if other == seg:
				continue
			var hit: Variant = Geometry2D.segment_intersects_segment(a, b, other[0], other[1])
			if hit is Vector2:
				cuts.append(_t_on(a, b, hit))
			for end: Vector2 in [other[0], other[1]]:
				var near := Geometry2D.get_closest_point_to_segment(end, a, b)
				if near.distance_to(end) < 1.5:
					cuts.append(_t_on(a, b, near))
		cuts.sort()
		var prev := -1
		for t in cuts:
			var id := _point_id(a.lerp(b, t))
			if prev >= 0 and prev != id and not _graph.are_points_connected(prev, id):
				_graph.connect_points(prev, id)
				_edges.append([prev, id, seg[2]])
			prev = id


static func _t_on(a: Vector2, b: Vector2, p: Vector2) -> float:
	var length_sq := a.distance_squared_to(b)
	return clampf((p - a).dot(b - a) / length_sq, 0.0, 1.0) if length_sq > 0.0 else 0.0


static func _point_id(p: Vector2) -> int:
	for k in _points.size():
		if _points[k].distance_to(p) < SNAP:
			return k
	_points.append(p)
	_graph.add_point(_points.size() - 1, p)
	return _points.size() - 1


## [edge index, closest point on it] for `p`.
static func _nearest_edge(p: Vector2) -> Array:
	var best := [-1, p]
	var best_d := INF
	for k in _edges.size():
		var edge: Array = _edges[k]
		var q := Geometry2D.get_closest_point_to_segment(p, _points[edge[0]], _points[edge[1]])
		var d := q.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = [k, q]
	return best


## Does the straight line from `a` to `b` pass through a building lot?
static var _solid: Array[Rect2] = []


static func blocked(a: Vector2, b: Vector2) -> bool:
	if _solid.is_empty():
		_solid = TownPlaces.solid_rects()
	for rect in _solid:
		if rect.has_point(a) or rect.has_point(b):
			continue  # leaving or reaching that building's own door
		if _crosses(a, b, rect):
			return true
	return false


static func _crosses(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	var steps := maxi(2, ceili(a.distance_to(b) / 2.0))
	for k in range(1, steps):
		if rect.has_point(a.lerp(b, float(k) / steps)):
			return true
	return false


## The walk from `from` to `to`, along the streets' pavements: the points
## after `from`, the last one `to`.
static func path(from: Vector2, to: Vector2) -> Array[Vector2]:
	graph()
	var out: Array[Vector2] = []
	if from.distance_to(to) < STRAIGHT and not blocked(from, to) or _edges.is_empty():
		out.append(to)
		return out
	var start := _nearest_edge(from)
	var finish := _nearest_edge(to)
	var line: Array[Vector2] = [start[1]]
	if start[0] != finish[0]:
		var best: PackedInt64Array = PackedInt64Array()
		var best_length := INF
		for a: int in [_edges[start[0]][0], _edges[start[0]][1]]:
			for b: int in [_edges[finish[0]][0], _edges[finish[0]][1]]:
				var ids := _graph.get_id_path(a, b)
				if ids.is_empty():
					continue
				var length: float = (start[1] as Vector2).distance_to(_points[a]) + _ids_length(ids) + _points[b].distance_to(finish[1])
				if length < best_length:
					best_length = length
					best = ids
		for id in best:
			line.append(_points[id])
	line.append(finish[1])
	for p in _on_pavement(line):
		out.append(p)
	out.append(to)
	return out


static func _ids_length(ids: PackedInt64Array) -> float:
	var total := 0.0
	for k in range(1, ids.size()):
		total += _points[ids[k - 1]].distance_to(_points[ids[k]])
	return total


## The centre line moved onto the pavement on the walker's right (corners
## mitred), so people going opposite ways use opposite sides.
static func _on_pavement(line: Array[Vector2]) -> Array[Vector2]:
	var cleaned: Array[Vector2] = []
	for p in line:
		if cleaned.is_empty() or cleaned[cleaned.size() - 1].distance_to(p) > 0.3:
			cleaned.append(p)
	if cleaned.size() < 2:
		return cleaned
	var out: Array[Vector2] = []
	for k in cleaned.size():
		var dir_in := (cleaned[k] - cleaned[k - 1]).normalized() if k > 0 else (cleaned[1] - cleaned[0]).normalized()
		var dir_out := (cleaned[k + 1] - cleaned[k]).normalized() if k < cleaned.size() - 1 else dir_in
		var right_in := Vector2(-dir_in.y, dir_in.x)
		var right_out := Vector2(-dir_out.y, dir_out.x)
		var offset := _offset_at(cleaned[k])
		var miter := (right_in + right_out)
		if miter.length() < 0.2:
			miter = right_in  # a U-turn: just step across
		miter = miter.normalized()
		var scale := 1.0 / maxf(0.5, miter.dot(right_in))
		out.append(cleaned[k] + miter * offset * minf(scale, 1.6))
	return out


## The pavement offset of the street nearest `p`.
static func _offset_at(p: Vector2) -> float:
	var near := _nearest_edge(p)
	return float(_edges[near[0]][2]) if near[0] >= 0 else PAVEMENT_OFFSET


static func length_of(from: Vector2, points: Array[Vector2]) -> float:
	var total := 0.0
	var at := from
	for p in points:
		total += at.distance_to(p)
		at = p
	return total
