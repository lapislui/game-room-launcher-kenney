class_name PowerFx
extends RefCounted
## Looks for the powers, built in code: sparks, beams, rings and flashes.
## Everything here tidies itself away.

const LAYERS := 1 | 2 | DayNight.OUTSIDE


## Bright, unshaded and see-through: magic doesn't take shadows.
static func glow(colour: Color, alpha := 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(colour.r, colour.g, colour.b, alpha)
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func particles(colour: Color, count: int, speed: float, size: float, life: float) -> CPUParticles3D:
	var out := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	mesh.material = glow(colour)
	out.mesh = mesh
	out.amount = count
	out.lifetime = life
	out.spread = 180.0
	out.initial_velocity_min = speed * 0.4
	out.initial_velocity_max = speed
	out.gravity = Vector3(0, -4.0, 0)
	out.scale_amount_min = 0.4
	out.scale_amount_max = 1.2
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	out.scale_amount_curve = fade
	out.layers = LAYERS
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


static func burst(parent: Node, at: Vector3, colour: Color, count := 24, speed := 6.0, size := 0.12, life := 0.6) -> void:
	var out := particles(colour, count, speed, size, life)
	out.one_shot = true
	out.explosiveness = 1.0
	parent.add_child(out)
	out.global_position = at
	out.finished.connect(out.queue_free)
	out.emitting = true


## A straight glowing rod between two points (a beam, a web line).
static func rod(parent: Node, from: Vector3, to: Vector3, colour: Color, width := 0.04) -> MeshInstance3D:
	var out := Build.cylinder_mesh(width, 1.0, glow(colour))
	out.layers = LAYERS
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)
	stretch(out, from, to)
	return out


## Lays a 1 m rod from one point to another.
static func stretch(line: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var along := to - from
	var length := maxf(along.length(), 0.01)
	var up := along / length if along.length() > 0.01 else Vector3.UP
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	line.global_transform = Transform3D(Basis(side, up * length, side.cross(up)), (from + to) / 2.0)


static func beam(parent: Node, from: Vector3, to: Vector3, colour: Color, width := 0.04, life := 0.18) -> void:
	_fade_out(rod(parent, from, to, colour, width), life)


## A jagged bolt of lightning.
static func lightning(parent: Node, from: Vector3, to: Vector3, colour: Color, width := 0.05) -> void:
	var steps := maxi(3, int(from.distance_to(to) / 2.0))
	var last := from
	for k in range(1, steps + 1):
		var next := from.lerp(to, float(k) / steps)
		if k < steps:
			next += Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.4), randf_range(-0.6, 0.6))
		beam(parent, last, next, colour, width, 0.25)
		last = next


## A ring spreading over the ground.
static func ring(parent: Node, at: Vector3, colour: Color, radius: float, life := 0.5) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.9
	mesh.outer_radius = 1.0
	mesh.material = glow(colour, 0.7)
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.layers = LAYERS
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)
	out.global_position = at + Vector3(0, 0.1, 0)
	out.scale = Vector3.ONE * 0.1
	out.create_tween().tween_property(out, "scale", Vector3(radius, 1.0, radius), life)
	_fade_out(out, life)


## A ball of light swelling up and fading (explosions).
static func blast(parent: Node, at: Vector3, colour: Color, radius: float, life := 0.4) -> void:
	var out := Build.sphere_mesh(1.0, glow(colour, 0.55))
	out.layers = LAYERS
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)
	out.global_position = at
	out.scale = Vector3.ONE * 0.1
	out.create_tween().tween_property(out, "scale", Vector3.ONE * radius, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade_out(out, life)
	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = 4.0
	light.omni_range = radius * 3.0
	light.light_cull_mask = LAYERS
	parent.add_child(light)
	light.global_position = at + Vector3(0, 0.5, 0)
	var dim := light.create_tween()
	dim.tween_property(light, "light_energy", 0.0, life * 1.5)
	dim.tween_callback(light.queue_free)


static func _fade_out(mesh: MeshInstance3D, life: float) -> void:
	var mat := (mesh.mesh as PrimitiveMesh).material as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tween := mesh.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, life)
	tween.tween_callback(mesh.queue_free)
