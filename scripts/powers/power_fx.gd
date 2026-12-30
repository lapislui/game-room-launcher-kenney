class_name PowerFx
extends RefCounted
## Looks for the powers: sparks, flames, smoke, beams, rings and explosions.
## Everything here tidies itself away.
##
## A *style* says what something is made of: spark, star, fire, smoke, electric,
## water, air, sand (sprites) or ice, rock, metal (little solid pieces). The
## sprites are from Kenney's Particle Pack; without them it's square sparks.

const LAYERS := 1 | 2 | DayNight.OUTSIDE
const SPRITES := "res://assets/effects/%s.png"
const BEAM := preload("res://shaders/power_beam.gdshader")
const SHELL := preload("res://shaders/power_shell.gdshader")
const LIGHT := preload("res://shaders/power_light.gdshader")
const WHIRL := preload("res://shaders/power_whirl.gdshader")
const LAVA := preload("res://shaders/power_lava.gdshader")
## sprites: pick one. size: next to the old square sparks. fall: gravity.
## alpha: at birth. swell: how much it grows. fade_to: darker or lighter at the end.
const STYLES := {
	"spark": {"sprites": ["circle_05", "star_06"], "size": 3.2, "fall": -4.0, "alpha": 1.0},
	"star": {"sprites": ["star_08", "star_06"], "size": 4.5, "fall": 0.6, "alpha": 1.0},
	"fire": {"sprites": ["flame_01", "flame_03", "flame_04", "fire_01"], "size": 5.0, "fall": 3.0, "alpha": 1.0, "swell": 1.5, "hot": true},
	"smoke": {"sprites": ["smoke_07", "smoke_08"], "size": 5.0, "fall": 1.0, "alpha": 0.7, "swell": 1.8},
	"electric": {"sprites": ["spark_01", "spark_04"], "size": 6.0, "fall": 0.0, "alpha": 1.0},
	"water": {"mesh": "drop", "size": 0.75, "fall": -9.0},
	"air": {"sprites": ["smoke_07", "smoke_08"], "size": 6.5, "fall": 0.0, "alpha": 0.32, "swell": 1.8},
	"sand": {"sprites": ["smoke_08", "smoke_07"], "size": 6.5, "fall": -2.0, "alpha": 0.6, "swell": 1.6},
	"ice": {"mesh": "ice", "size": 0.85, "fall": -7.0},
	"rock": {"mesh": "rock", "size": 0.7, "fall": -11.0},
	"metal": {"mesh": "metal", "size": 0.7, "fall": -9.0},
}

static var _shared := {}  # materials and particle meshes, made once


## Bright, unshaded and see-through: magic doesn't take shadows.
static func glow(colour: Color, alpha := 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(colour.r, colour.g, colour.b, alpha)
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


## One of the pictures in assets/effects, or null.
static func sprite(id: String) -> Texture2D:
	if not _shared.has(id):
		var path := SPRITES % id
		_shared[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _shared[id]


## A picture on a flat square, coloured. Seen from both sides.
static func picture(id: String, colour: Color, size: float) -> MeshInstance3D:
	var mat := glow(colour, 0.99)
	mat.albedo_texture = sprite(id)
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	mesh.material = mat
	if mat.albedo_texture == null:
		mat.albedo_color.a = 0.0  # no picture: better nothing than a square
	return plain(mesh)


## A mesh in the powers' layers, without a shadow.
static func plain(mesh: Mesh, mat: Material = null) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = mat
	out.layers = LAYERS
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


static func shader(code: Shader, values: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = code
	for key: String in values:
		mat.set_shader_parameter(key, values[key])
	return mat


## Ice you can nearly see through.
static func ice_material(alpha := 0.8) -> StandardMaterial3D:
	var mat := Build.material(Color(0.72, 0.92, 1.0, alpha), 0.08)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.35, 0.65, 0.9)
	mat.emission_energy_multiplier = 0.35
	return mat


static func particles(colour: Color, count: int, speed: float, size: float, life: float, style := "spark") -> CPUParticles3D:
	var out := CPUParticles3D.new()
	var kind: Dictionary = STYLES[style]
	var mesh := _bit(style)
	var bigger: float = kind["size"]
	if mesh == null:  # the picture's missing
		mesh = _bit("square")
		bigger = 1.0
	out.mesh = mesh
	out.amount = count
	out.lifetime = life
	out.spread = 180.0
	out.initial_velocity_min = speed * 0.4
	out.initial_velocity_max = speed
	out.gravity = Vector3(0, kind["fall"], 0)
	out.scale_amount_min = 0.4 * size * bigger
	out.scale_amount_max = 1.2 * size * bigger
	out.angle_min = -180.0
	out.angle_max = 180.0
	out.color_ramp = _ramp(colour, kind)
	var grow := Curve.new()
	var swell: float = kind.get("swell", 0.0)
	grow.max_value = maxf(1.0, swell)
	grow.add_point(Vector2(0, 0.5 if swell > 0.0 else 1.0))
	grow.add_point(Vector2(1, swell))
	out.scale_amount_curve = grow
	out.layers = LAYERS
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


## Its colours from first to last: fire starts white-hot and ends as smoke.
static func _ramp(colour: Color, kind: Dictionary) -> Gradient:
	var ramp := Gradient.new()
	var alpha: float = kind.get("alpha", 1.0)
	if kind.has("mesh"):
		ramp.set_color(0, colour)
		ramp.set_color(1, colour)
	elif kind.get("hot", false):
		ramp.set_color(0, Color(colour.lerp(Color(1.0, 0.97, 0.8), 0.7), alpha))
		ramp.set_color(1, Color(colour.darkened(0.75), 0.0))
		ramp.add_point(0.3, Color(colour, alpha))
		ramp.add_point(0.65, Color(colour.darkened(0.35), alpha * 0.6))
	else:
		ramp.set_color(0, Color(colour.lightened(0.3), alpha))
		ramp.set_color(1, Color(colour, 0.0))
		ramp.add_point(0.4, Color(colour, alpha))
	return ramp


## The mesh one particle of this style is drawn with. Shared by all of them.
static func _bit(style: String) -> Mesh:
	var kind: Dictionary = STYLES.get(style, {"mesh": "square"})
	var id := "bit_"
	var picture_id := ""
	if kind.has("sprites"):
		picture_id = (kind["sprites"] as Array).pick_random()
		id += picture_id
		if sprite(picture_id) == null:
			return null
	else:
		id += str(kind["mesh"])
	if _shared.has(id):
		return _shared[id]
	var mat := Build.material(Color.WHITE, 0.85)
	var mesh: Mesh
	match str(kind.get("mesh", "")):
		"drop":
			var drop := SphereMesh.new()
			drop.radius = 0.5
			drop.height = 1.2
			drop.radial_segments = 8
			drop.rings = 4
			mesh = drop
			mat.roughness = 0.05
			mat.emission_enabled = true
			mat.emission = Color(0.1, 0.16, 0.22)
		"ice":
			mesh = PowerShapes.spear().duplicate() as ArrayMesh
			mat = ice_material(0.9)
			mat.albedo_color = Color(1, 1, 1, 0.9)
		"rock":
			mesh = PowerShapes.rock(1).duplicate() as ArrayMesh
		"metal":
			mesh = PowerShapes.shard().duplicate() as ArrayMesh
			mat.roughness = 0.3
			mat.metallic = 0.6
		"square":
			mesh = BoxMesh.new()
			mat = glow(Color.WHITE)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_:
			mesh = QuadMesh.new()
			mat = glow(Color.WHITE, 0.99)
			mat.albedo_color = Color.WHITE
			mat.albedo_texture = sprite(picture_id)
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			mat.billboard_keep_scale = true
			mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA  # clear right in front of your eyes
			mat.distance_fade_min_distance = 0.6
			mat.distance_fade_max_distance = 5.0
	mat.vertex_color_use_as_albedo = true
	if mesh is PrimitiveMesh:
		(mesh as PrimitiveMesh).material = mat
	else:
		mesh.surface_set_material(0, mat)
	_shared[id] = mesh
	return mesh


static func burst(parent: Node, at: Vector3, colour: Color, count := 24, speed := 6.0, size := 0.12, life := 0.6, style := "spark") -> void:
	var out := particles(colour, count, speed, size, life, style)
	out.emitting = false  # not before it's in place
	out.one_shot = true
	out.explosiveness = 1.0
	parent.add_child(out)
	out.global_position = at
	out.finished.connect(out.queue_free)
	out.emitting = true


## A straight glowing rod between two points (a web line).
static func rod(parent: Node, from: Vector3, to: Vector3, colour: Color, width := 0.04) -> MeshInstance3D:
	var out := Build.cylinder_mesh(width, 1.0, glow(colour))
	(out.mesh as CylinderMesh).cap_top = false  # no flat disc in your face
	(out.mesh as CylinderMesh).cap_bottom = false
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


## White-hot in the middle, coloured outside. Dark colours stay dark.
static func beam(parent: Node, from: Vector3, to: Vector3, colour: Color, width := 0.04, life := 0.18) -> void:
	# Thin at your hand, so it doesn't fill the screen.
	var full := from.move_toward(to, minf(3.0, from.distance_to(to) * 0.4))
	_tube(parent, PackedVector3Array([from, full, to]), colour, width * 1.4, [0.25, 1.0, 1.0], life)


static func _tube(parent: Node, points: PackedVector3Array, colour: Color, width: float, shares: Array[float], life: float) -> void:
	var out := plain(PowerShapes.tube(points, width, shares), shader(BEAM, {"colour": colour, "heat": _heat(colour)}))
	parent.add_child(out)
	out.global_transform = Transform3D.IDENTITY
	_fade_out(out, life)


static func _heat(colour: Color) -> float:
	return clampf((colour.get_luminance() - 0.3) * 4.0, 0.0, 1.0)


## A jagged bolt of lightning, with a few forks.
static func lightning(parent: Node, from: Vector3, to: Vector3, colour: Color, width := 0.05) -> void:
	var steps := maxi(4, int(from.distance_to(to) / 0.8))
	var points := PackedVector3Array([from])
	for k in range(1, steps):
		points.append(from.lerp(to, float(k) / steps) + Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.4, 0.4)))
	points.append(to)
	var paths: Array[PackedVector3Array] = [points]
	for k in mini(4, floori(steps / 4.0)):
		var start := randi_range(1, steps - 2)
		var fork := PackedVector3Array([points[start]])
		var way := ((to - from).normalized() + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.9).normalized()
		for j in 3:
			fork.append(fork[j] + way * 0.9 + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)))
		paths.append(fork)
	for k in paths.size():
		var shares: Array[float] = []
		for j in paths[k].size():
			shares.append(0.3 if j == 0 or j == paths[k].size() - 1 else 1.0)
		_tube(parent, paths[k], colour, width * (1.6 if k == 0 else 0.7), shares, 0.35)


## A wave spreading over the ground.
static func ring(parent: Node, at: Vector3, colour: Color, radius: float, life := 0.5) -> void:
	var mat := glow(colour, 0.8)
	mat.vertex_color_use_as_albedo = true
	var out := plain(PowerShapes.band(), mat)
	parent.add_child(out)
	out.global_position = at + Vector3(0, 0.1, 0)
	out.scale = Vector3(0.1, 0.6, 0.1)
	var tall := clampf(radius * 0.12, 0.4, 1.4)
	out.create_tween().tween_property(out, "scale", Vector3(radius, tall, radius), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_fade_out(out, life)


## A magic circle on the ground, turning.
static func sigil(parent: Node, at: Vector3, colour: Color, radius: float, life := 1.2) -> void:
	var out := picture("magic_02", colour, radius * 2.2)
	parent.add_child(out)
	out.global_position = at + Vector3(0, 0.12, 0)
	out.rotation.x = -PI / 2.0
	out.create_tween().tween_property(out, "rotation:y", 1.5, life)
	_fade_out(out, life)


## A crescent of cut air flying from one place to another. `side` is which way
## its horns point.
static func slash(parent: Node, from: Vector3, to: Vector3, side: Vector3, colour: Color, life := 0.35) -> void:
	var dir := (to - from).normalized()
	if dir.is_zero_approx():
		return
	var out := picture("slash_02", colour, 4.2)
	parent.add_child(out)
	var across := side.normalized()
	var up := across.cross(dir).normalized()
	var back := -(dir * 0.75 + up * 0.65).normalized()  # leaning, so you see it from behind
	out.global_transform = Transform3D(Basis(across, back, across.cross(back)), from + dir * 1.5)
	out.create_tween().tween_property(out, "global_position", to, life)
	_fade_out(out, life * 1.3)


## An explosion. Fire rolls out in flames and smoke, stone in dust and lumps,
## anything else as a shell of energy.
static func blast(parent: Node, at: Vector3, colour: Color, radius: float, life := 0.4, style := "spark") -> void:
	Polish.blast_mark(parent, at, style, radius)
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
	match style:
		"fire", "smoke":
			_cloud(parent, at, colour, radius, life * 2.0, "fire", 22)
			_cloud(parent, at + Vector3(0, radius * 0.25, 0), Color(0.22, 0.18, 0.17), radius, life * 3.2, "smoke", 8)
			burst(parent, at, colour.lightened(0.4), 16, radius * 3.5, 0.07, life * 2.0)
		"rock", "sand", "metal":
			_cloud(parent, at, colour.lightened(0.2), radius, life * 2.5, "sand", 12)
			burst(parent, at, colour, 14, radius * 3.0, 0.16, life * 2.0, "rock" if style == "sand" else style)
			return
		"air":
			_cloud(parent, at, colour, radius, life * 2.0, "air", 14)
		"electric":
			burst(parent, at, colour, 8, radius, radius * 0.16, life, "electric")
		"ice", "water":
			burst(parent, at, colour, 26, radius * 3.0, 0.16, life * 2.0, style)
	var hot := style == "fire" or style == "smoke"
	var ball := SphereMesh.new()
	ball.radial_segments = 32
	ball.rings = 16
	var shell := plain(ball, shader(SHELL, {"colour": colour.lightened(0.3) if hot else colour, "body": 0.1 if hot else 0.16, "rim": 0.45 if hot else 0.9}))
	parent.add_child(shell)
	shell.global_position = at
	shell.scale = Vector3.ONE * 0.2
	shell.create_tween().tween_property(shell, "scale", Vector3.ONE * radius * 2.0, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade_out(shell, life)


## Puffs that swell out to about this radius.
static func _cloud(parent: Node, at: Vector3, colour: Color, radius: float, life: float, style: String, count: int) -> void:
	var out := particles(colour, count, radius * 0.9, radius * 0.9 / float(STYLES[style]["size"]), life, style)
	out.emitting = false  # not before it's in place
	out.one_shot = true
	out.explosiveness = 0.92
	out.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	out.emission_sphere_radius = radius * 0.35
	out.damping_min = radius * 0.8 / life
	out.damping_max = radius * 1.2 / life
	out.gravity = Vector3(0, 0.8, 0)
	parent.add_child(out)
	out.global_position = at
	out.finished.connect(out.queue_free)
	out.emitting = true


static func _fade_out(mesh: MeshInstance3D, life: float) -> void:
	var tween := mesh.create_tween()
	var mat := mesh.material_override
	if mat == null and mesh.mesh is PrimitiveMesh:
		mat = (mesh.mesh as PrimitiveMesh).material
	if mat is ShaderMaterial:
		tween.tween_method(func(left: float) -> void: (mat as ShaderMaterial).set_shader_parameter("fade", left), 1.0, 0.0, life)
	elif mat is StandardMaterial3D:
		(mat as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tween.tween_property(mat, "albedo_color:a", 0.0, life)
	tween.tween_callback(mesh.queue_free)
