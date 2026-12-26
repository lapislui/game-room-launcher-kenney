class_name TownPlan
extends RefCounted
## The town's plan, as data: which parts of the island are which district,
## where the streets run, and every building lot. Island flattens the ground
## under it, TownDistricts builds it, the map draws it and the tests check
## that no two lots overlap and none sits on a street.
##
## The island is about 300 m across with the house on the west side. The west
## and the north-west stay forest (hills, trees, wildlife, collectibles). The
## rest is town, in districts round the old main street:
##   downtown  the original shops either side of Main Street, plus two towers
##   civic     north of downtown: town hall, police, fire station, library,
##             hospital, and the central park with its fountain and playground
##   industrial north of the civic district: warehouses, a factory, tanks,
##             a water tower, stacked containers
##   suburbs   south of downtown: two streets of houses and the school with
##             its sports field
##   harbour   the east coast: a quay road, piers out over the sea, a crane,
##             containers and a lighthouse
## Streets run on a grid (x = east, z = south), so every crossing is square.

## Districts: the ground in these is pressed flat (and no trees grow).
const DISTRICTS := {
	"downtown": Rect2(56.0, -6.0, 96.0, 66.0),
	"civic": Rect2(46.0, -60.0, 96.0, 56.0),
	"industrial": Rect2(46.0, -104.0, 84.0, 46.0),
	"suburbs": Rect2(-58.0, 36.0, 200.0, 88.0),
	"harbour": Rect2(140.0, -38.0, 26.0, 70.0),
}
## District flattening stops short of the sea: full out to here from
## Island.CENTER, back to the natural shore over FLAT_EDGE metres.
const FLAT_RADIUS := 122.0
const FLAT_EDGE := 14.0
## Along the harbour the hills give way, so the land runs gently down to the
## sea under the piers instead of rising into dunes.
const CALM_SHORE := Rect2(140.0, -40.0, 80.0, 74.0)
## No lot reaches further than this from Island.CENTER (keeps the beach clear).
const LOT_RADIUS := 114.0

## Streets: straight, along x or z, [from, to]. Main Street (Island.ROAD)
## runs east-west at z = 26 and is a ribbon of its own.
const STREETS := [
	[Vector2(20.0, 24.0), Vector2(20.0, 90.0)],  # Garden Avenue: from the house down to the suburbs
	[Vector2(-28.0, 24.0), Vector2(-28.0, 90.0)],  # Hill Avenue: west of the house, Main Street to Maple Street
	[Vector2(50.0, -82.0), Vector2(50.0, 90.0)],  # West Avenue: the length of town
	[Vector2(96.0, -82.0), Vector2(96.0, -2.0)],  # Park Avenue
	[Vector2(96.0, 56.0), Vector2(96.0, 90.0)],  # School Lane
	[Vector2(152.0, -30.0), Vector2(152.0, 26.0)],  # Harbour Road
	[Vector2(50.0, -82.0), Vector2(96.0, -82.0)],  # Factory Road
	[Vector2(50.0, -56.0), Vector2(128.0, -56.0)],  # Mill Street
	[Vector2(50.0, -2.0), Vector2(152.0, -2.0)],  # Civic Street, behind the shops
	[Vector2(-56.0, 56.0), Vector2(140.0, 56.0)],  # South Street
	[Vector2(-28.0, 90.0), Vector2(116.0, 90.0)],  # Maple Street
]
const STREET_HALF_WIDTH := 3.5
## Pavement either side of a street, beyond its edge.
const PAVEMENT := 2.0

## Model sizes in the files (w, h, d), fronts facing -z. Placed at SCALE.
const SCALE := 8.0  # one Kenney city floor (0.4) is 3.2 m
const KITS := {
	"suburban": "res://assets/models/kenney_city_suburban/",
	"industrial": "res://assets/models/kenney_city_industrial/",
	"commercial": "res://assets/models/kenney_city_commercial/",
	"guild": "res://assets/models/drawn/guild/",  # ours alone
}
const SIZES := {
	"guild/guild": Vector3(1.8, 1.62, 1.38),
	"suburban/building-type-a": Vector3(1.3, 0.834, 1.028),
	"suburban/building-type-c": Vector3(1.286, 1.034, 1.028),
	"suburban/building-type-d": Vector3(1.756, 1.238, 1.028),
	"suburban/building-type-e": Vector3(1.3, 1.138, 1.028),
	"suburban/building-type-h": Vector3(1.3, 0.738, 0.916),
	"suburban/building-type-i": Vector3(1.286, 0.738, 1.028),
	"suburban/building-type-j": Vector3(1.37, 1.038, 0.916),
	"suburban/building-type-k": Vector3(0.921, 1.15, 1.02),
	"suburban/building-type-l": Vector3(1.034, 1.049, 1.02),
	"suburban/building-type-o": Vector3(1.27, 1.138, 1.028),
	"suburban/building-type-p": Vector3(1.24, 0.918, 0.99),
	"suburban/building-type-q": Vector3(1.24, 0.918, 0.886),
	"suburban/building-type-r": Vector3(1.028, 1.141, 1.02),
	"industrial/building-a": Vector3(2.084, 1.47, 1.242),
	"industrial/building-f": Vector3(1.79, 1.925, 1.28),
	"industrial/building-k": Vector3(1.303, 0.773, 0.914),
	"industrial/building-r": Vector3(2.484, 1.393, 1.272),
	"industrial/building-s": Vector3(2.12, 0.837, 0.916),
	"industrial/detail-tank": Vector3(0.848, 0.415, 0.515),
	"industrial/water-tower": Vector3(0.852, 2.142, 0.832),
	"industrial/windmill": Vector3(0.605, 2.314, 1.127),
	"industrial/shipping-container-a": Vector3(0.3726, 0.348, 0.8226),
	"industrial/shipping-container-b": Vector3(0.3726, 0.348, 0.8226),
	"industrial/shipping-container-c": Vector3(0.3726, 0.348, 0.8226),
	"commercial/building-a": Vector3(0.884, 1.293, 0.94),
	"commercial/building-d": Vector3(0.84, 1.293, 0.9),
	"commercial/building-i": Vector3(1.24, 1.68, 1.302),
	"commercial/building-j": Vector3(2.084, 1.693, 1.34),
	"commercial/building-l": Vector3(1.37, 2.27, 1.402),
	"commercial/building-n": Vector3(2.32, 2.48, 1.82),
	"commercial/building-skyscraper-b": Vector3(1.36, 4.48, 1.36),
	"commercial/building-skyscraper-d": Vector3(1.28, 5.47, 1.388),
}
## Houses shallow enough for two rows back to back between South and Maple Street.
const HOUSES := ["building-type-a", "building-type-c", "building-type-d", "building-type-e", "building-type-h",
	"building-type-i", "building-type-j", "building-type-k", "building-type-l", "building-type-o",
	"building-type-p", "building-type-q", "building-type-r"]
## Front of a house to the street's centre line: half the street, the
## pavement and a front garden.
const HOUSE_SETBACK := 8.0

## Open spaces: nothing else is built on them.
const PARK := Rect2(102.0, -50.0, 30.0, 22.0)
const SPORTS_FIELD := Rect2(103.0, 74.0, 22.0, 10.0)
const QUAY := Rect2(156.0, -32.0, 8.0, 56.0)  # concrete edge east of Harbour Road
## Piers out over the sea from the quay: z of each pier's centre line.
const PIERS := [-22.0, -4.0, 14.0]
const PIER_LENGTH := 34.0
const PIER_WIDTH := 3.0

static var _lots: Array[Dictionary] = []


## Every building lot: {id, model (res path), size (world footprint, x along
## world x), at (centre, x/z), face (unit direction its front faces), sign,
## colour, kind}. Same every time (seeded).
static func lots() -> Array[Dictionary]:
	if _lots.is_empty():
		_lots = _make_lots()
	return _lots


## Footprints of every lot, for the map.
static func footprints() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for lot in lots():
		out.append(lot_rect(lot))
	return out


static func lot_rect(lot: Dictionary) -> Rect2:
	var at: Vector2 = lot["at"]
	var size: Vector3 = lot["size"]
	return Rect2(at.x - size.x / 2.0, at.y - size.z / 2.0, size.x, size.z)


## A street as the ground it covers (without pavements).
static func street_rect(street: Array, extra := 0.0) -> Rect2:
	var a: Vector2 = street[0]
	var b: Vector2 = street[1]
	var half := STREET_HALF_WIDTH + extra
	var r := Rect2(a, Vector2.ZERO).expand(b)
	return r.grow(half)


## Distance to the nearest district, counting the shore cut-off: 0 inside.
static func flat_distance(p: Vector2) -> float:
	var best := INF
	for key: String in DISTRICTS:
		var r: Rect2 = DISTRICTS[key]
		var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
		var dz := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
		best = minf(best, Vector2(dx, dz).length())
	var past_shore := maxf(0.0, p.distance_to(Island.CENTER) - FLAT_RADIUS) * (14.0 / FLAT_EDGE)
	return maxf(best, past_shore)


## 1 where the coast's hills are smoothed away (the harbour), 0 elsewhere.
static func shore_calm(p: Vector2) -> float:
	var r := CALM_SHORE
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return 1.0 - smoothstep(0.0, 16.0, Vector2(dx, dz).length())


## Distance from p to the nearest street's centre line.
static func street_distance(p: Vector2) -> float:
	var best := INF
	for street: Array in STREETS:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, street[0], street[1])))
	return best


## Problems with a footprint: off the plan, over a street, or over something.
static func lot_problem(rect: Rect2, others: Array[Rect2]) -> String:
	for corner in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
		if (corner as Vector2).distance_to(Island.CENTER) > LOT_RADIUS:
			return "too near the shore"
	for street: Array in STREETS:
		if street_rect(street, PAVEMENT).intersects(rect):
			return "on a street"
	for k in Island.ROAD.size() - 1:
		var road := Rect2(Island.ROAD[k], Vector2.ZERO).expand(Island.ROAD[k + 1]).grow(Island.ROAD_HALF_WIDTH + PAVEMENT)
		if road.intersects(rect):
			return "on Main Street"
	for other in others:
		if other.intersects(rect):
			return "on another lot"
	return ""


## Things already there before the plan: the house, the old shops, the
## fuel station, the open spaces.
static func reserved() -> Array[Rect2]:
	var out: Array[Rect2] = [Island.PLOT, PARK, SPORTS_FIELD, QUAY, Town.STATION.grow_individual(0, 0, 0, 5.0)]
	for spec: Array in Town.BUILDINGS:
		var c: Vector2 = spec[1]
		var size: Vector3 = spec[2]
		out.append(Rect2(c.x - size.x / 2.0, c.y - size.z / 2.0, size.x, size.z).grow(1.0))
	return out


# ---------------------------------------------------------------- lots

static func _make_lots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var taken := reserved()
	var rng := RandomNumberGenerator.new()
	rng.seed = 314
	# Downtown: two office towers on Main Street's north side, a hotel on the south.
	_lot(out, taken, "OfficeTower", "commercial/building-skyscraper-d", Vector2(66.0, 0.0), Vector2(0, 1), 26.0, "OFFICES", Color(0.6, 0.85, 1.0), "tower")
	_lot(out, taken, "SkyTower", "commercial/building-skyscraper-b", Vector2(82.0, 0.0), Vector2(0, 1), 26.0, "SKY TOWER", Color(0.7, 0.6, 1.0), "tower")
	_lot(out, taken, "Hotel", "commercial/building-l", Vector2(65.0, 0.0), Vector2(0, -1), 26.0, "HOTEL", Color(1.0, 0.8, 0.3), "civic")
	# Civic district, round Civic Street (z = -2) and West Avenue (x = 50).
	_lot(out, taken, "TownHall", "commercial/building-n", Vector2(73.0, 0.0), Vector2(0, 1), -2.0, "TOWN HALL", Color(1.0, 0.92, 0.6), "civic")
	_lot_x(out, taken, "PoliceStation", "industrial/building-k", 50.0, -40.0, Vector2(-1, 0), "POLICE", Color(0.35, 0.55, 1.0), "civic")
	_lot(out, taken, "FireStation", "industrial/building-r", Vector2(80.0, 0.0), Vector2(0, -1), -56.0, "FIRE STATION", Color(1.0, 0.3, 0.25), "civic")
	_lot(out, taken, "Library", "commercial/building-i", Vector2(107.0, 0.0), Vector2(0, 1), -2.0, "LIBRARY", Color(0.6, 1.0, 0.75), "civic")
	_lot(out, taken, "Hospital", "commercial/building-l", Vector2(128.0, 0.0), Vector2(0, 1), -2.0, "HOSPITAL", Color(1.0, 0.25, 0.3), "civic")
	_lot(out, taken, "PostOffice", "commercial/building-d", Vector2(117.3, 0.0), Vector2(0, 1), -2.0, "POST OFFICE", Color(1.0, 0.85, 0.3), "civic")
	_lot_x(out, taken, "Bank", "commercial/building-a", 50.0, -16.0, Vector2(-1, 0), "BANK", Color(0.4, 1.0, 0.6), "civic")
	_lot_x(out, taken, "Museum", "commercial/building-d", 50.0, -28.0, Vector2(-1, 0), "MUSEUM", Color(0.9, 0.75, 1.0), "civic")
	_lot_x(out, taken, "HarbourOffice", "industrial/building-k", 152.0, -19.0, Vector2(1, 0), "HARBOUR", Color(0.4, 0.8, 1.0), "civic")
	# Industrial, north of Mill Street (z = -56) and Factory Road (z = -82).
	_lot(out, taken, "Warehouse", "industrial/building-a", Vector2(64.0, 0.0), Vector2(0, 1), -56.0, "WAREHOUSE", Color(1.0, 0.7, 0.3), "industrial")
	_lot(out, taken, "Depot", "industrial/building-s", Vector2(81.5, 0.0), Vector2(0, 1), -56.0, "DEPOT", Color(1.0, 0.7, 0.3), "industrial")
	_lot(out, taken, "WaterTower", "industrial/water-tower", Vector2(106.0, 0.0), Vector2(0, 1), -56.0, "", Color.WHITE, "industrial")
	_lot(out, taken, "Tank", "industrial/detail-tank", Vector2(116.0, 0.0), Vector2(0, 1), -56.0, "", Color.WHITE, "industrial")
	_lot(out, taken, "Factory", "industrial/building-f", Vector2(67.0, 0.0), Vector2(0, 1), -82.0, "FACTORY", Color(1.0, 0.55, 0.25), "industrial")
	for k in 3:  # a row of containers by the factory
		_free(out, taken, "Container%d" % k, "industrial/shipping-container-%s" % "abc"[k], Vector2(77.0 + k * 3.2, -91.0), Vector2(0, 1), "industrial")
	_free(out, taken, "Windmill", "industrial/windmill", Vector2(30.0, 108.0), Vector2(0, -1), "industrial")
	# School on South Street, its field behind.
	_lot(out, taken, "School", "commercial/building-j", Vector2(111.0, 0.0), Vector2(0, -1), 56.0, "SCHOOL", Color(1.0, 0.85, 0.3), "civic")
	# Suburbs: houses along both sides of the residential streets.
	for span: Vector2 in [Vector2(-54.0, -33.5), Vector2(-22.5, 14.5), Vector2(25.5, 44.5), Vector2(55.5, 90.5)]:
		_row(out, taken, rng, 56.0, span, -1.0)  # South Street, north side
		_row(out, taken, rng, 56.0, span, 1.0)  # South Street, south side
		_row(out, taken, rng, 90.0, span, -1.0)  # Maple Street, north side
		_row(out, taken, rng, 90.0, span, 1.0)  # Maple Street, south side
	# The Adventurers' Guild on Park Avenue, facing the park (last, so the houses keep their numbers).
	_lot_x(out, taken, "Guild", "guild/guild", 96.0, -32.0, Vector2(1, 0), "ADVENTURERS' GUILD", Color(1.0, 0.8, 0.4), "civic")
	return out


## A lot facing a street along x (at z = street_z): `face` (0, ±1) points at
## the street, x is the lot's centre.
static func _lot(out: Array[Dictionary], taken: Array[Rect2], id: String, model: String, centre: Vector2, face: Vector2,
		street_z: float, title: String, colour: Color, kind: String) -> void:
	var size := _footprint(model, face)
	var z := street_z - face.y * (STREET_HALF_WIDTH + PAVEMENT + 0.5 + size.z / 2.0)
	_add(out, taken, id, model, Vector2(centre.x, z), face, size, title, colour, kind)


## A lot facing a street along z (at x = street_x).
static func _lot_x(out: Array[Dictionary], taken: Array[Rect2], id: String, model: String, street_x: float, z: float, face: Vector2,
		title: String, colour: Color, kind: String) -> void:
	var size := _footprint(model, face)
	var x := street_x - face.x * (STREET_HALF_WIDTH + PAVEMENT + 0.5 + size.x / 2.0)
	_add(out, taken, id, model, Vector2(x, z), face, size, title, colour, kind)


## A lot at a given centre (props in yards and open ground).
static func _free(out: Array[Dictionary], taken: Array[Rect2], id: String, model: String, centre: Vector2, face: Vector2, kind: String) -> void:
	_add(out, taken, id, model, centre, face, _footprint(model, face), "", Color.WHITE, kind)


static func _add(out: Array[Dictionary], taken: Array[Rect2], id: String, model: String, at: Vector2, face: Vector2, size: Vector3,
		title: String, colour: Color, kind: String) -> void:
	var rect := Rect2(at.x - size.x / 2.0, at.y - size.z / 2.0, size.x, size.z)
	var problem := lot_problem(rect, taken)
	if not problem.is_empty():
		push_warning("TownPlan: %s left out (%s)." % [id, problem])
		return
	taken.append(rect)
	out.append({"id": id, "model": model_path(model), "key": model, "at": at, "face": face, "size": size,
		"sign": title, "colour": colour, "kind": kind})


## Houses side by side along a street at z = street_z, between x = span.x and
## span.y, on the street's south (side +1) or north (-1) side, facing it.
static func _row(out: Array[Dictionary], taken: Array[Rect2], rng: RandomNumberGenerator, street_z: float, span: Vector2, side: float) -> void:
	var x := span.x
	var face := Vector2(0, -side)
	while x < span.y:
		var house: String = "suburban/" + HOUSES[rng.randi_range(0, HOUSES.size() - 1)]
		var size := _footprint(house, face)
		if x + size.x > span.y:
			break
		var at := Vector2(x + size.x / 2.0, street_z + side * (HOUSE_SETBACK + size.z / 2.0))
		var rect := Rect2(at.x - size.x / 2.0, at.y - size.z / 2.0, size.x, size.z)
		if lot_problem(rect, taken).is_empty():
			taken.append(rect)
			out.append({"id": "House%d" % out.size(), "model": model_path(house), "key": house, "at": at, "face": face,
				"size": size, "sign": "", "colour": Color.WHITE, "kind": "house"})
			x += size.x + 2.0
		else:
			x += 1.0


## World footprint (x, height, z) of a model facing `face`.
static func _footprint(model: String, face: Vector2) -> Vector3:
	var s: Vector3 = SIZES[model] * SCALE
	return Vector3(s.z, s.y, s.x) if absf(face.x) > 0.5 else s


static func model_path(key: String) -> String:
	var parts := key.split("/")
	return KITS[parts[0]] + parts[1] + ".glb"


## The yaw that turns a model's front (-z in the file) to face `face`.
static func yaw_for(face: Vector2) -> float:
	return atan2(-face.x, -face.y)
