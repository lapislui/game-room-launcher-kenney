class_name PowerField
extends Node3D
## A patch of the world a power has hold of for a few seconds. Kinds: whirl
## (spins things round), gravity (lifts, then slams), pull (drags to the
## middle), hole (pull, and it hurts), sand (whirl that blinds), lava, storm
## (lightning keeps striking) and slow (monsters crawl).

var powers: Node
var kind := "whirl"
var radius := 5.0
var life := 3.0
var colour := Color.WHITE
var _age := 0.0
var _tick := 0.0
var _still: Node3D  # doesn't turn with the rest


static func make(owner_powers: Node, field_kind: String, at: Vector3, size: float, seconds: float, shade: Color) -> PowerField:
	var field := PowerField.new()
	field.powers = owner_powers
	field.kind = field_kind
	field.radius = size
	field.life = seconds
	field.colour = shade
	(owner_powers.get("root") as Node).add_child(field)
	field.global_position = at
	var dust := PowerFx.particles(shade, 40, 1.0, 0.14, 1.2, {"whirl": "air", "sand": "sand", "gravity": "rock", "lava": "fire", "storm": "electric"}.get(field_kind, "spark"))
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = size * 0.8
	dust.emission_ring_inner_radius = size * 0.3
	dust.emission_ring_height = 0.5
	dust.gravity = Vector3(0, 5.0, 0)
	field.add_child(dust)
	match field_kind:
		"whirl", "sand":
			var thick := 0.9 if field_kind == "sand" else 0.55
			for k in 2:  # one funnel inside another
				var wide := size * (0.85 - k * 0.35)
				field.add_child(PowerFx.plain(PowerShapes.funnel(wide * 0.3, wide, 6.5 - k), PowerFx.shader(PowerFx.WHIRL, {"colour": shade, "thick": thick})))
		"gravity", "slow":
			var circle := PowerFx.picture("magic_02", shade, size * 2.2)
			circle.rotation.x = -PI / 2.0
			circle.position.y = 0.12
			field.add_child(circle)
			field.add_child(_edge(size, shade))
		"hole":
			field.add_child(_shape(Build.sphere_mesh(1.0, PowerFx.glow(Color(0.02, 0.0, 0.05)))))
			field.add_child(PowerFx.plain(PowerBolt._ball(1.3), PowerFx.shader(PowerFx.SHELL, {"colour": Color(0.7, 0.4, 1.0)})))
			for k in 2:  # what it's swallowing, going round
				var swirl := PowerFx.picture("twirl_03", Color(0.75, 0.45, 1.0) if k == 0 else Color(1.0, 0.7, 0.45), 6.0 - k * 1.6)
				swirl.rotation = Vector3(-PI / 2.0 + 0.25, 0, k * PI)
				field.add_child(swirl)
		"lava":
			var pool := PlaneMesh.new()
			pool.size = Vector2.ONE * size * 2.2
			var lava := PowerFx.plain(pool, PowerFx.shader(PowerFx.LAVA, {}))
			lava.position.y = 0.1
			field.add_child(lava)
			field._still = lava
		"storm":
			var cloud := PowerFx.particles(Color(0.2, 0.18, 0.28), 26, 0.4, size * 0.16, 2.5, "smoke")
			cloud.preprocess = 1.5
			cloud.gravity = Vector3.ZERO
			cloud.position.y = 14.0
			cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			cloud.emission_box_extents = Vector3(size * 0.7, 0.6, size * 0.7)
			field.add_child(cloud)
	return field


## A low glowing edge round the patch.
static func _edge(size: float, shade: Color) -> MeshInstance3D:
	var mat := PowerFx.glow(shade, 0.5)
	mat.vertex_color_use_as_albedo = true
	var out := PowerFx.plain(PowerShapes.band(), mat)
	out.scale = Vector3(size, 0.8, size)
	return out


static func _shape(mesh: MeshInstance3D) -> MeshInstance3D:
	mesh.layers = PowerFx.LAYERS
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh


func _physics_process(delta: float) -> void:
	_age += delta
	_tick -= delta
	rotation.y += delta * float({"storm": 0.4, "slow": 0.5, "gravity": 1.5}.get(kind, 5.0))
	if _still:
		_still.global_rotation = Vector3.ZERO
	var ending := _age >= life
	if ["whirl", "sand", "gravity", "pull", "hole"].has(kind):
		_drag(ending)
	if _tick <= 0.0 and not ending:
		_tick = 0.5
		_bite()
	if not ending:
		return
	match kind:
		"gravity":
			PowerFx.ring(get_parent(), global_position, colour, radius)
			powers.call("shake", 0.4)
			powers.call("strike", global_position + Vector3(0, 1.5, 0), radius, 45.0, 0.0, "")
		"whirl", "sand":
			powers.call("strike", global_position + Vector3(0, 1.5, 0), radius, 20.0, 0.0, "")
		"hole":
			PowerFx.blast(get_parent(), global_position, colour, radius * 0.6)
			powers.call("shake", 0.4)
			powers.call("strike", global_position, radius * 0.6, 60.0, 10.0, "")
		"pull":
			powers.call("strike", global_position, 3.0, 8.0, 0.0, "stun")
	queue_free()


## What it does twice a second.
func _bite() -> void:
	var up := global_position + Vector3(0, 0.8, 0)
	match kind:
		"hole":
			powers.call("strike", global_position, radius * 0.5, 10.0, 0.0, "")
		"sand":
			powers.call("strike", up, radius, 4.0, 0.0, "stun")
		"lava":
			powers.call("strike", up, radius, 12.0, 0.0, "burn")
			PowerFx.burst(get_parent(), up, Color(1.0, 0.6, 0.15), 14, 4.0, 0.12, 0.6, "fire")
		"slow":
			for thing: Node3D in powers.call("targets_near", up, radius):
				if thing is Monster:
					(thing as Monster).slowed_for = 0.8
		"storm":
			var at := global_position + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)) * radius
			for thing: Node3D in powers.call("targets_near", up, radius):
				if thing.is_in_group("power_target"):
					at = thing.call("centre")
					break
			PowerFx.lightning(get_parent(), global_position + Vector3(0, 14, 0), at, colour, 0.1)
			PowerFx.burst(get_parent(), at, colour, 5, 2.0, 0.2, 0.35, "electric")
			powers.call("strike", at, 2.5, 26.0, 4.0, "stun")
			Sfx.play_at(powers.get("player") as Node3D, "zap", -10.0)


## Takes hold of what's in it.
func _drag(ending: bool) -> void:
	for thing: Node3D in powers.call("targets_near", global_position, radius):
		var at: Vector3 = thing.call("centre") if thing.has_method("centre") else thing.global_position
		var out := at - global_position
		out.y = 0.0
		var pull := Vector3(0, clampf((global_position.y + 3.0 - at.y) * 2.0, -2.0, 4.0), 0)
		match kind:
			"whirl", "sand":
				pull += Vector3.UP.cross(out).normalized() * 7.0 - out * 1.2
			"pull", "hole":
				pull = ((global_position - at) * 5.0).limit_length(14.0)
		if ending:
			match kind:
				"gravity":
					pull = Vector3(0, -16.0, 0)
				"pull":
					pull = Vector3.ZERO
				_:
					pull = out.normalized() * 8.0 + Vector3(0, 3, 0)
		if thing is RigidBody3D:
			var body := thing as RigidBody3D
			body.sleeping = false
			body.linear_velocity = body.linear_velocity.lerp(pull, 0.25) if not ending else pull
		else:
			thing.call("carry", pull, 0.12)
