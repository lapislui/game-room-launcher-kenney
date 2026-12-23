class_name PowerField
extends Node3D
## A patch of the world a power has hold of for a few seconds: a whirlwind
## that spins things round, or a gravity field that lifts them, then slams
## them down.

var powers: Node
var kind := "whirl"
var radius := 5.0
var life := 3.0
var colour := Color.WHITE
var _age := 0.0


static func make(owner_powers: Node, field_kind: String, at: Vector3, size: float, seconds: float, shade: Color) -> PowerField:
	var field := PowerField.new()
	field.powers = owner_powers
	field.kind = field_kind
	field.radius = size
	field.life = seconds
	field.colour = shade
	(owner_powers.get("root") as Node).add_child(field)
	field.global_position = at
	var dust := PowerFx.particles(shade, 60, 1.0, 0.12, 1.2)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = size * 0.8
	dust.emission_ring_inner_radius = size * 0.3
	dust.emission_ring_height = 0.5
	dust.gravity = Vector3(0, 5.0, 0)
	field.add_child(dust)
	return field


func _physics_process(delta: float) -> void:
	_age += delta
	rotation.y += delta * 5.0
	var ending := _age >= life
	for thing: Node3D in powers.call("targets_near", global_position, radius):
		var at: Vector3 = thing.call("centre") if thing.has_method("centre") else thing.global_position
		var out := at - global_position
		out.y = 0.0
		var lift := clampf((global_position.y + 3.0 - at.y) * 2.0, -2.0, 4.0)
		var pull := Vector3(0, lift, 0)
		if kind == "whirl":
			pull += Vector3.UP.cross(out).normalized() * 7.0 - out * 1.2
		if ending:
			pull = Vector3(0, -16.0, 0) if kind == "gravity" else out.normalized() * 8.0 + Vector3(0, 3, 0)
		if thing is RigidBody3D:
			var body := thing as RigidBody3D
			body.sleeping = false
			body.linear_velocity = body.linear_velocity.lerp(pull, 0.25) if not ending else pull
		else:
			thing.call("carry", pull, 0.12)
	if ending:
		if kind == "gravity":
			PowerFx.ring(get_parent(), global_position, colour, radius)
			powers.call("shake", 0.4)
		powers.call("strike", global_position + Vector3(0, 1.5, 0), radius, 45.0 if kind == "gravity" else 20.0, 0.0, "")
		queue_free()
