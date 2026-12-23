class_name Monsters
extends Node3D
## Where monsters come from. A rift hangs in the woods west of the house: come
## near and they start climbing out, day or night. After dark a few also roam
## the woods wherever you are. Your yard, the roads and the town are safe.

const RIFT_AT := Vector2(-52.0, 4.0)  # about here, moved to the nearest clearing
const RIFT_RANGE := 45.0
const RIFT_MOST := 4
const NIGHT_MOST := 3
const FAR := 90.0

var main: Node
var powers: Powers
var enabled := true
var frozen := false  # a game's running
var rift: Node3D
var beaten_count := 0
var _wait := 3.0
var _settle := 4
var _rift_spin: Node3D


func _init() -> void:
	name = "Monsters"


func build(owner_main: Node, owner_powers: Powers) -> void:
	main = owner_main
	powers = owner_powers
	rift = Node3D.new()
	rift.name = "Rift"
	add_child(rift)
	_rift_spin = Node3D.new()
	_rift_spin.position.y = 2.4
	rift.add_child(_rift_spin)
	var violet := Color(0.65, 0.3, 1.0)
	for k in 3:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 1.2 - k * 0.3
		mesh.outer_radius = 1.35 - k * 0.3
		mesh.material = PowerFx.glow(violet.lightened(k * 0.2))
		var ring := MeshInstance3D.new()
		ring.mesh = mesh
		ring.rotation.x = PI / 2.0
		ring.scale = Vector3(0.75, 1.0, 1.4)
		_rift_spin.add_child(ring)
	var core := Build.sphere_mesh(1.0, PowerFx.glow(Color(0.08, 0.0, 0.16)))
	core.scale = Vector3(0.75, 1.4, 0.1)
	_rift_spin.add_child(core)
	var sparks := PowerFx.particles(violet, 24, 1.5, 0.1, 1.6)
	sparks.gravity = Vector3(0, 0.8, 0)
	_rift_spin.add_child(sparks)
	Placeable.apply_layer(rift, DayNight.OUTSIDE)
	var light := OmniLight3D.new()
	light.light_color = violet
	light.light_energy = 2.0
	light.omni_range = 10.0
	light.light_cull_mask = DayNight.OUTSIDE
	light.position.y = 2.4
	rift.add_child(light)
	_place_rift(RIFT_AT)


func apply_world(world: Dictionary) -> void:
	enabled = bool(world.get("monsters", true))
	rift.visible = enabled
	if not enabled:
		clear()


func clear() -> void:
	for node in get_tree().get_nodes_in_group("monster"):
		node.queue_free()


func _place_rift(at: Vector2) -> void:
	rift.global_position = Vector3(at.x, ground(Vector3(at.x, 0, at.y)), at.y)


## A clearing for the rift: no trees or rocks within 3 m. Needs physics.
func _find_clearing() -> void:
	var ball := SphereShape3D.new()
	ball.radius = 3.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	for step in 80:
		var p := RIFT_AT + Vector2.from_angle(step * 2.4) * sqrt(step) * 2.0
		var here := Vector3(p.x, 0, p.y)
		here.y = ground(here)
		if not wild(here):
			continue
		query.transform = Transform3D(Basis(), here + Vector3(0, 2.0, 0))
		var hits := get_world_3d().direct_space_state.intersect_shape(query, 8)
		if hits.all(func(hit: Dictionary) -> bool: return (hit["collider"] as Node).name == "Terrain"):
			_place_rift(p)
			return


func ground(at: Vector3) -> float:
	return main.world.island.height_at(at.x, at.z)


## Open country, off the plot, the roads, the town and the beach.
func wild(at: Vector3) -> bool:
	return Island.flatness(at.x, at.z) < 0.3 and ground(at) > 0.2


## Where you are, if monsters may go for you; INF if they can't.
func prey() -> Vector3:
	var player := powers.player
	if player.input_locked or player.driving or player.seated_on or not wild(player.global_position):
		return Vector3.INF
	return player.global_position


func bite(damage: float) -> void:
	powers.vitals.hurt(damage)
	powers.shake(0.3)


func beaten(_monster: Monster) -> void:
	beaten_count += 1
	powers.player.did("monster")


func alive() -> int:
	return get_tree().get_nodes_in_group("monster").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()


func _physics_process(delta: float) -> void:
	if frozen or main == null:
		return
	_rift_spin.rotation.z += delta * 0.8
	var from_rift := powers.player.global_position - rift.global_position if powers else Vector3.BACK
	rift.rotation.y = atan2(from_rift.x, from_rift.z)  # always facing you
	if _settle > 0:
		_settle -= 1
		if _settle == 0:
			_find_clearing()
		return
	if not enabled:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 4.0
	var you := powers.player.global_position
	var hour: float = main.day_night.hour
	var night := hour >= 20.0 or hour < 5.0
	for node: Node3D in get_tree().get_nodes_in_group("monster"):
		var near_rift := node.global_position.distance_to(rift.global_position) < RIFT_RANGE
		if node.global_position.distance_to(you) > FAR or not night and not near_rift:
			node.queue_free()
	if you.distance_to(rift.global_position) < RIFT_RANGE:
		if alive() < RIFT_MOST:
			var out := Vector2.from_angle(randf() * TAU) * 2.0
			spawn(_any_kind(), rift.global_position + Vector3(out.x, 0.5, out.y))
	elif night and prey().is_finite() and alive() < NIGHT_MOST:
		var way := Vector2.from_angle(randf() * TAU) * randf_range(18.0, 25.0)
		var at := you + Vector3(way.x, 0, way.y)
		if wild(at):
			spawn(_any_kind(), at)


func _any_kind() -> String:
	var roll := randf()
	return "slime" if roll < 0.5 else ("wisp" if roll < 0.82 else "golem")


func spawn(kind: String, at: Vector3) -> Monster:
	var monster := Monster.new()
	monster.setup(self, kind)
	add_child(monster)
	at.y = maxf(at.y, ground(at) + 0.3)
	monster.global_position = at
	PowerFx.burst(self, at + Vector3(0, 0.6, 0), Color(0.65, 0.3, 1.0), 24, 4.0)
	return monster
