class_name PowerBolt
extends Node3D
## Something thrown by a power (a fireball, a rock, a water orb) or by a
## monster. Flies on by itself and bursts on the first thing it meets.

const LIFE := 4.0

var powers: Node
var velocity := Vector3.ZERO
var fall := 0.0  # how hard gravity pulls on it
var radius := 1.6  # everything this near the burst is hit
var damage := 10.0
var push := 4.0
var effect := ""
var colour := Color.WHITE
var from_monster := false
var boom := false  # a proper explosion, not just sparks
var on_burst := Callable()  # called with where it burst
var _age := 0.0
var _prey: Node3D
var _homes := false
var _spot := Vector3.ZERO


static func make(owner_powers: Node, at: Vector3, speed: Vector3, shade: Color, size: float, solid := false) -> PowerBolt:
	var bolt := PowerBolt.new()
	bolt.powers = owner_powers
	bolt.velocity = speed
	bolt.colour = shade
	var ball: MeshInstance3D
	if solid:  # a rock
		ball = Build.box_mesh(Vector3.ONE * size * 1.6, Build.material(shade, 0.95))
	else:
		ball = Build.sphere_mesh(size, PowerFx.glow(shade))
		var trail := PowerFx.particles(shade, 20, 1.0, size * 0.5, 0.35)
		trail.gravity = Vector3.ZERO
		bolt.add_child(trail)
	ball.layers = PowerFx.LAYERS
	bolt.add_child(ball)
	powers_root(owner_powers).add_child(bolt)
	bolt.global_position = at
	return bolt


static func powers_root(owner_powers: Node) -> Node:
	return owner_powers.get("root") as Node


## Steers towards `prey`, or a spot when there's none (or it's gone).
func home_on(prey: Node3D, spot: Vector3) -> void:
	_homes = true
	_prey = prey
	_spot = spot


func _physics_process(delta: float) -> void:
	if from_monster and (powers as Powers).main.monsters.is_still():
		return
	_age += delta
	if _age > LIFE:
		queue_free()
		return
	velocity.y -= fall * delta
	if _homes:
		var goal: Vector3 = _prey.call("centre") if is_instance_valid(_prey) else _spot
		var way := (goal - global_position).normalized() * velocity.length()
		velocity = velocity.lerp(way, clampf(delta * (2.0 + _age * 8.0), 0.0, 1.0))
	rotate_object_local(Vector3.RIGHT, delta * 6.0)
	var from := global_position
	var to := from + velocity * delta
	var player: CharacterBody3D = powers.get("player")
	if from_monster:
		var chest := player.global_position + Vector3(0, 1.0, 0)
		if Geometry3D.get_closest_point_to_segment(chest, from, to).distance_to(chest) < 0.75:
			if (powers as Powers).forms.send_back(self):
				return
			(powers.get("vitals") as Vitals).hurt(damage)
			_burst(chest)
			return
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and not (from_monster and hit["collider"] is Monster):
		_burst(hit["position"])
		return
	if to.y < Island.SEA_LEVEL:
		_burst(to)
		return
	global_position = to


func _burst(at: Vector3) -> void:
	PowerFx.burst(get_parent(), at, colour)
	if boom:
		PowerFx.blast(get_parent(), at, colour, radius)
	if not from_monster:
		powers.call("strike", at, radius, damage, push, effect)
	if on_burst.is_valid():
		on_burst.call(at)
	global_position = at
	Sfx.play_at(get_parent().get_parent() as Node3D, "thud", -8.0)
	queue_free()
