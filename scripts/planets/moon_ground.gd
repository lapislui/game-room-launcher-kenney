class_name MoonGround
extends Island
## The moon's ground, as heights: level under the dome, craters beyond it,
## falling away towards the horizon because it's a small moon.

const MIDDLE := Vector2(2.5, 5.0)
const LEVEL := 27.0  # flat this far out from the middle
const REACH := 132.0  # drawn this far out
const GRID := 4.0

var _craters: Array[Vector3] = []  # x, z, radius


func _fill(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for k in 46:
		var at := MIDDLE + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(LEVEL + 9.0, REACH)
		_craters.append(Vector3(at.x, at.y, rng.randf_range(2.5, 11.0)))
	verts_per_side = int(REACH * 2.0 / GRID) + 1


func height_at(x: float, z: float) -> float:
	var out := Vector2(x, z).distance_to(MIDDLE) - LEVEL
	if out <= 0.0:
		return FLAT
	var h := _noise.get_noise_2d(x * 3.0, z * 3.0) * 2.2 + 0.6
	for crater in _craters:
		var share := Vector2(x - crater.x, z - crater.y).length() / crater.z
		if share < 1.0:
			h -= (1.0 - share * share) * crater.z * 0.28
		elif share < 1.5:
			h += pow(1.0 - (share - 1.0) * 2.0, 2.0) * crater.z * 0.12
	h -= out * out / 300.0
	return lerpf(FLAT, h, smoothstep(0.0, 10.0, out))
