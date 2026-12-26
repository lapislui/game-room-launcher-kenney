class_name MineGround
extends Island
## The shape of the Crystal Mine: round rooms joined by tunnels. One function
## says how deep into the rock a spot is, another how high the floor is, and
## the mesh, the walls you bump into, the monsters and the powers all ask them.

## id, middle (x, z), radius, floor, how tall, name
const ROOMS := [
	["landing", Vector2(0, 0), 5.5, 0.0, 5.0, ""],
	["gallery", Vector2(0, -22), 9.0, -1.0, 6.5, "Slime Gallery"],
	["ore", Vector2(-20, -30), 7.5, -2.0, 5.5, "Ore Cave"],
	["bats", Vector2(19, -40), 10.5, -2.5, 8.5, "Bat Hall"],
	["rest", Vector2(12, -62), 5.0, -4.0, 5.0, ""],
	["hall", Vector2(0, -88), 15.0, -5.0, 12.0, "Golem's Hall"],
]
const TUNNELS := [[0, 1], [1, 2], [1, 3], [3, 4], [4, 5]]
const HALF := 2.6  # of a tunnel's width
const TUNNEL_TALL := 4.9
const BLEND := 1.4


func _fill(_seed_value: int) -> void:
	verts_per_side = 0


static func room(id: String) -> Array:
	for entry: Array in ROOMS:
		if entry[0] == id:
			return entry
	return []


## The middle of a room, on its floor.
static func middle_of(id: String) -> Vector3:
	var r := room(id)
	return Vector3(r[1].x, r[3], r[1].y)


## Which room a spot is in ("" in a tunnel).
static func room_at(at: Vector3) -> String:
	for entry: Array in ROOMS:
		if Vector2(at.x, at.z).distance_to(entry[1]) < float(entry[2]):
			return entry[0]
	return ""


## A tunnel's ends, at the edges of the two rooms: [from, to] in x, z.
static func ends(tunnel: Array) -> Array[Vector2]:
	var a: Array = ROOMS[tunnel[0]]
	var b: Array = ROOMS[tunnel[1]]
	var way := ((b[1] as Vector2) - (a[1] as Vector2)).normalized()
	return [(a[1] as Vector2) + way * float(a[2]), (b[1] as Vector2) - way * float(b[2])]


## How far into the rock: below 0 is open ground.
func rock(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := INF
	for entry: Array in ROOMS:
		best = minf(best, p.distance_to(entry[1]) - float(entry[2]))
	for tunnel: Array in TUNNELS:
		best = minf(best, _segment_distance(p, ROOMS[tunnel[0]][1], ROOMS[tunnel[1]][1]) - HALF)
	return best + _detail.get_noise_2d(x * 2.0, z * 2.0) * 0.45


## [floor height, height of the roof over it], easing from one place to the next.
func levels(x: float, z: float) -> Vector2:
	var p := Vector2(x, z)
	var sum := Vector2.ZERO
	var weight := 0.0
	for entry: Array in ROOMS:
		var w := exp(-BLEND * clampf(p.distance_to(entry[1]) - float(entry[2]), -12.0, 12.0))
		sum += Vector2(entry[3], entry[4]) * w
		weight += w
	for tunnel: Array in TUNNELS:
		var line := ends(tunnel)
		var spot := Geometry2D.get_closest_point_to_segment(p, line[0], line[1])
		var w := exp(-BLEND * clampf(p.distance_to(spot) - HALF, -12.0, 12.0))
		var along := line[0].distance_to(spot) / line[0].distance_to(line[1])
		sum += Vector2(lerpf(ROOMS[tunnel[0]][3], ROOMS[tunnel[1]][3], along), TUNNEL_TALL) * w
		weight += w
	return sum / weight


## The floor, anywhere (as if there were no walls).
func height_at(x: float, z: float) -> float:
	return levels(x, z).x


## The floor's mesh: the walls are the floor rising out of sight.
func floor_point(x: float, z: float) -> Vector3:
	var level := levels(x, z)
	var deep := rock(x, z)
	var out := Vector3(x, level.x, z)
	if deep > 0.0:
		out.y += smoothstep(0.0, 1.5, deep) * (level.y + 1.5) + _noise.get_noise_2d(x * 23.0, z * 23.0) * 0.7
		out.x += _noise.get_noise_2d(x * 31.0, z * 17.0 + 90.0) * 0.6
		out.z += _noise.get_noise_2d(x * 17.0 + 50.0, z * 31.0) * 0.6
	return out


func roof_point(x: float, z: float) -> Vector3:
	var level := levels(x, z)
	var deep := rock(x, z)
	var lumps := _noise.get_noise_2d(x * 19.0 + 200.0, z * 19.0)
	return Vector3(x, level.x + level.y * lerpf(1.0, 0.72, smoothstep(-4.5, 0.5, deep)) + lumps * level.y * 0.11, z)
