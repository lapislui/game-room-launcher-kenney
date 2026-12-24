class_name PowerDragon
extends Node3D
## A dragon made of fire. It hunts monsters down by itself, goes straight
## through them, and circles over your head when there are none.

const LIFE := 9.0
const SPEED := 17.0
const PARTS := 16
const APART := 0.62
const SEES := 38.0

var big: BigMoves
var velocity := Vector3.FORWARD * SPEED
var _age := 0.0
var _tick := 0.0
var _parts: Array[Node3D] = []
var _path: Array[Vector3] = []  # where the head's been, newest first


func _ready() -> void:
	for k in PARTS:
		var share := float(k) / (PARTS - 1)
		var skin := Build.glow_material(Color(1.0, 0.42, 0.07).lerp(Color(0.6, 0.05, 0.02), share), 0.45)
		var part := PowerFx.plain(PowerShapes.dragon_head() if k == 0 else PowerShapes.dragon_part(), skin)
		part.scale = Vector3.ONE * (0.85 if k == 0 else lerpf(0.72, 0.16, share * share))
		part.top_level = true
		add_child(part)
		_parts.append(part)
		if k == 0:
			for side: float in [-1.0, 1.0]:
				part.add_child(PowerFx.plain(PowerBolt._ball(0.12), PowerFx.glow(Color(1.0, 1.0, 0.8))))
				(part.get_child(-1) as Node3D).position = Vector3(side * 0.3, 0.24, -0.45)
		if k % 3 == 0:
			var flames := PowerFx.particles(Color(1.0, 0.5, 0.12), 14, 1.0, 0.13 - share * 0.07, 0.5, "fire")
			part.add_child(flames)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 2.0
	light.omni_range = 9.0
	light.light_cull_mask = PowerFx.LAYERS
	add_child(light)
	for k in PARTS * 4:
		_path.append(global_position)
	_lay()


func _physics_process(delta: float) -> void:
	if big.frozen():
		return
	_age += delta
	_tick -= delta
	var here := global_position
	var foe := big.prey(here, SEES)
	var goal: Vector3
	if foe:
		goal = foe.call("centre")
	else:
		var turn := _age * 1.6
		goal = big.p.player.global_position + Vector3(cos(turn) * 7.0, 5.0, sin(turn) * 7.0)
	if big.p.main.is_indoors(here + velocity * 0.3):
		goal = here + Vector3(0, 8, 0)  # over the house, not through it
	var want := (goal - here).normalized()
	var way := velocity.normalized()
	var off := way.angle_to(want)
	if off > 0.01:
		var axis := way.cross(want)
		axis = axis.normalized() if axis.length() > 0.001 else Vector3.UP
		way = way.rotated(axis, minf(off, delta * 4.5))
	velocity = way * SPEED
	here += velocity * delta + way.cross(Vector3.UP) * cos(_age * 7.0) * 2.2 * delta  # it snakes
	here.y = maxf(here.y, big.floor_at(here) + 0.9)
	global_position = here
	if here.distance_to(_path[0]) > 0.05:
		_path.push_front(here)
		_path.resize(mini(_path.size(), 120))
	_lay()
	if _tick <= 0.0:
		_tick = 0.15
		big.p.strike(here, 1.9, 24.0, 5.0, "burn")
	if _age >= LIFE:
		for part in _parts:
			PowerFx.burst(get_parent(), part.global_position, Color(1.0, 0.5, 0.12), 6, 3.0, 0.14, 0.7, "fire")
		big.p._sound("flame")
		queue_free()


## Puts the body along where the head has been.
func _lay() -> void:
	var before := global_position - velocity.normalized() * -0.5
	var walked := 0.0
	var k := 0
	var at := global_position
	for j in range(0, _path.size()):
		var next := _path[j]
		var step := at.distance_to(next)
		while k < PARTS and walked + step >= k * APART:
			var spot := at.lerp(next, (k * APART - walked) / maxf(step, 0.0001))
			_put(_parts[k], spot, before)
			before = spot
			k += 1
		walked += step
		at = next
	while k < PARTS:  # not out yet
		_put(_parts[k], at, before)
		k += 1


static func _put(part: Node3D, at: Vector3, ahead: Vector3) -> void:
	var size := part.scale
	var way := ahead - at
	if way.length() > 0.02:
		way = way.normalized()
		part.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT).scaled_local(size), at)
	else:
		part.global_position = at
