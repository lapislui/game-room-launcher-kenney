class_name WorldGate
extends StaticBody3D
## A gate to the other planet. The one in each yard stays put: E goes through.
## The one the World Gate power opens is walked into, and shuts by itself.

const WALK_IN := 1.0
const OPEN_FOR := 20.0

var to := ""
var summoned := false
var _player: CharacterBody3D
var _left := OPEN_FOR
var _swirl: Node3D
var _clear := false  # you've been far enough away that stepping in counts


static func make(planet: String, summoned_by: CharacterBody3D = null) -> WorldGate:
	var gate := WorldGate.new()
	gate.name = "WorldGate"
	gate.to = planet
	gate.summoned = summoned_by != null
	gate._player = summoned_by
	var glow := Color(0.35, 0.7, 1.0) if planet == Planets.ISLAND else Color(0.7, 0.45, 1.0)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.12
	ring.outer_radius = 1.32
	ring.rings = 32
	ring.ring_segments = 8
	ring.material = PowerFx.glow(glow) if gate.summoned else Build.material(Color(0.3, 0.3, 0.36), 0.6, 0.4)
	var ring_node := MeshInstance3D.new()
	ring_node.mesh = ring
	ring_node.rotation.x = PI / 2.0
	ring_node.position.y = 1.35
	gate.add_child(ring_node)
	if not gate.summoned:
		for k in 8:  # lights set round the stone
			var way := Vector2.from_angle(k * TAU / 8.0) * 1.22
			gate.add_child(Build.sphere_mesh(0.07, Build.glow_material(glow, 2.2), Vector3(way.x, 1.35 + way.y, 0.12)))
		gate.add_child(Build.box_mesh(Vector3(1.9, 0.24, 0.8), Build.material(Color(0.26, 0.26, 0.32), 0.8), Vector3(0, 0.06, 0)))
		for side: float in [-1.0, 1.0]:
			gate.add_child(Build.box_shape(Vector3(0.22, 2.6, 0.35), Vector3(side * 1.22, 1.3, 0)))
	gate.add_child(Build.box_shape(Vector3(2.2, 2.4, 0.08), Vector3(0, 1.3, 0)))
	if gate.summoned:
		gate.collision_layer = 0
	gate._swirl = Node3D.new()
	gate._swirl.position.y = 1.35
	gate.add_child(gate._swirl)
	for k in 2:
		var picture := PowerFx.picture("twirl_03", glow.lightened(k * 0.35), 2.35 - k * 0.6)
		picture.position.z = 0.02 + k * 0.02
		gate._swirl.add_child(picture)
	Placeable.apply_layer(gate, PowerFx.LAYERS)
	return gate


func _ready() -> void:
	if not summoned:
		add_to_group("interactable")


func get_prompt() -> String:
	return "[E]  Travel to %s" % Planets.TITLES[to]


func use(player: Node) -> void:
	player.travel(to)


func _physics_process(delta: float) -> void:
	_swirl.rotation.z -= delta * 1.6
	if not summoned:
		return
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	var away := global_position.distance_to(_player.global_position)
	if away > WALK_IN + 0.4:
		_clear = true
	elif _clear and away < WALK_IN:
		queue_free()
		_player.travel(to)
