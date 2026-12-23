class_name TownPlaces
extends RefCounted
## Where things are in town, by key, for the people, the staff, the lights,
## the signs and the interiors (all static, from TownPlan and Town):
##
##   "lot:<TownPlan id>"        a district building or house
##   "shop:<Town.BUILDINGS>"    a shop on the main street ("shop:CAFE")
##   "apartments"               the apartment block
##   "stall:<SupplyStall>"      a market stall
##   "fuel"  "park"  "quay"  "stroll"

const DOOR_OUT := 1.3  # door points stand this far out from the front wall


## A building's footprint frame: centre, front (unit, out of the front wall),
## width (along the front) and depth, in world x/z. Empty if unknown.
static func frame(key: String) -> Dictionary:
	if key == "apartments":
		key = "shop:APARTMENTS"
	if key.begins_with("lot:"):
		var id := key.substr(4)
		for lot in TownPlan.lots():
			if lot["id"] == id:
				var face: Vector2 = lot["face"]
				var size: Vector3 = lot["size"]
				var across := size.x if absf(face.y) > 0.5 else size.z
				var deep := size.z if absf(face.y) > 0.5 else size.x
				return {"centre": lot["at"], "front": face, "width": across, "depth": deep, "height": size.y}
	elif key.begins_with("shop:"):
		var title := key.substr(5)
		for spec: Array in Town.BUILDINGS:
			if spec[0] == title:
				var size: Vector3 = spec[2]
				return {"centre": spec[1], "front": Vector2(0, float(spec[5])), "width": size.x, "depth": size.z, "height": size.y}
	return {}


static func rect_of(key: String) -> Rect2:
	var f := frame(key)
	if f.is_empty():
		return Rect2()
	var front: Vector2 = f["front"]
	var half := Vector2(f["width"], f["depth"]) / 2.0 if absf(front.y) > 0.5 else Vector2(f["depth"], f["width"]) / 2.0
	var centre: Vector2 = f["centre"]
	return Rect2(centre - half, half * 2.0)


## Where you stand to go in: just outside the middle of the front.
static func door(key: String) -> Vector2:
	match key:
		"fuel":
			return Vector2(Town.STATION.end.x - 2.0, Town.STATION.position.y + 2.5)
		"park":
			return TownPlan.PARK.get_center() + Vector2(0, TownPlan.PARK.size.y / 2.0 - 2.0)
		"quay":
			return Vector2(TownPlan.QUAY.get_center().x, TownPlan.PIERS[1])
		"stroll":
			return Vector2(120.0, Town.ROAD_Z + Island.ROAD_HALF_WIDTH + 1.2)
	if key.begins_with("stall:"):
		return stall_spot(key.substr(6)) + Vector2(0, 2.2)
	var f := frame(key)
	if f.is_empty():
		return Vector2.ZERO
	var front: Vector2 = f["front"]
	return (f["centre"] as Vector2) + front * (float(f["depth"]) / 2.0 + DOOR_OUT)


## Which way you face standing at `key`'s door, looking in.
static func facing_in(key: String) -> Vector2:
	var f := frame(key)
	return -(f["front"] as Vector2) if not f.is_empty() else Vector2(0, -1)


## Behind a market stall (its counter faces the road, +z).
static func stall_spot(title: String) -> Vector2:
	for spec: Array in SupplyStall.STALLS:
		if spec[0] == title:
			return Vector2(float(spec[1]), Town.ROAD_Z - Island.ROAD_HALF_WIDTH - 1.6 - 0.9)
	return Vector2.ZERO


## Spots to wander between for the open places.
static func area(key: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	match key:
		"park":
			var r := TownPlan.PARK.grow(-2.5)
			for k in 10:
				var t := k / 10.0 * TAU
				out.append(r.get_center() + Vector2(cos(t) * r.size.x * 0.42, sin(t) * r.size.y * 0.42))
		"quay":
			for z in range(-26, 20, 6):
				out.append(Vector2(TownPlan.QUAY.position.x + 2.5, float(z)))
		"stroll":
			var south := Town.ROAD_Z + Island.ROAD_HALF_WIDTH + 1.2
			var north := Town.ROAD_Z - Island.ROAD_HALF_WIDTH - 0.6
			for x in range(96, 146, 6):
				out.append(Vector2(x, south))
			for spec: Array in SupplyStall.STALLS:
				out.append(Vector2(float(spec[1]) + SupplyStall.WIDTH / 2.0 + 1.4, north))
	return out


## Every building rect people mustn't walk through (lots and shops).
static func solid_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for lot in TownPlan.lots():
		out.append(TownPlan.lot_rect(lot))
	for spec: Array in Town.BUILDINGS:
		out.append(rect_of("shop:" + str(spec[0])))
	return out
