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
var shape := "orb"
var style := "spark"
var _age := 0.0
var _spin := 0.0
var _prey: Node3D
var _homes := false
var _spot := Vector3.ZERO


## `shape`: orb, fire, water, air, spear, rock, shard, disc, missile, web, hole, sword or circle.
## `style`: what its trail and its burst are made of (PowerFx).
static func make(owner_powers: Node, at: Vector3, speed: Vector3, shade: Color, size: float, form := "orb", made_of := "spark") -> PowerBolt:
	var bolt := PowerBolt.new()
	bolt.powers = owner_powers
	bolt.velocity = speed
	bolt.colour = shade
	bolt.shape = form
	bolt.style = made_of
	bolt.add_child(bolt._body(size))
	bolt._add_trail(size)
	powers_root(owner_powers).add_child(bolt)
	bolt.global_position = at
	bolt._aim()
	return bolt


func _body(size: float) -> MeshInstance3D:
	var out: MeshInstance3D
	match shape:
		"rock":
			out = PowerFx.plain(PowerShapes.rock(randi()), Build.material(colour, 0.95))
			out.scale = Vector3.ONE * size
		"spear":
			out = PowerFx.plain(PowerShapes.spear(), PowerFx.ice_material(0.92))
			out.scale = Vector3(1, 1, 1.2) * size * 4.0
		"shard":
			out = PowerFx.plain(PowerShapes.shard(), Build.material(colour, 0.25, 0.7))
			out.scale = Vector3.ONE * size * 3.2
		"disc":
			out = PowerFx.plain(PowerShapes.disc(), Build.glow_material(colour, 1.6))
			out.scale = Vector3.ONE * size * 1.7
		"sword":
			out = PowerFx.plain(PowerShapes.sword(), PowerFx.shader(PowerFx.LIGHT, {"colour": colour}))
			out.scale = Vector3.ONE * size * 2.6
		"circle":
			out = HeroForms.rim(colour, size)
			out.rotation = Vector3.ZERO  # lying flat: it flies edge first
			var face := PowerFx.picture("magic_02", colour, size * 2.2)
			face.rotation.x = PI / 2.0
			out.add_child(face)
		"missile":
			out = PowerFx.plain(PowerShapes.missile(), Build.material(Color(0.82, 0.84, 0.88), 0.35, 0.3))
			out.scale = Vector3.ONE * size * 2.8
		"web":
			out = PowerFx.plain(PowerShapes.web(), PowerFx.glow(Powers.WEB_COLOUR, 0.95))
			out.scale = Vector3.ONE * size * 3.5
		"water":
			var water := Build.material(Color(colour, 0.8), 0.05)
			water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			water.emission_enabled = true
			water.emission = colour.darkened(0.5)
			out = PowerFx.plain(PowerShapes.rock(2), water)
			out.scale = Vector3(1, 1, 1.4) * size
		"hole":
			out = Build.sphere_mesh(size, PowerFx.glow(Color(0.02, 0.0, 0.05)))
			out.add_child(PowerFx.plain(_ball(size * 1.4), PowerFx.shader(PowerFx.SHELL, {"colour": colour.lightened(0.3)})))
		"air":
			out = PowerFx.plain(_ball(size), PowerFx.shader(PowerFx.SHELL, {"colour": colour, "body": 0.12, "rim": 0.7}))
		_:  # orb, fire: a hot middle in a glow
			out = Build.sphere_mesh(size * 0.7, PowerFx.glow(colour.lightened(0.6)))
			out.add_child(PowerFx.plain(_ball(size * 1.3), PowerFx.shader(PowerFx.SHELL, {"colour": colour, "body": 0.35, "rim": 0.3})))
	out.layers = PowerFx.LAYERS
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


static func _ball(size: float) -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radius = size
	ball.height = size * 2.0
	ball.radial_segments = 20
	ball.rings = 10
	return ball


func _add_trail(size: float) -> void:
	if shape == "web" or shape == "shard" or shape == "circle":
		return
	var with := style
	var shade := colour
	if shape == "rock" and style == "rock":
		with = "sand"  # dust comes off it, not more rocks
	elif shape == "missile":
		with = "smoke"
		shade = Color(0.8, 0.8, 0.82)
	elif shape == "spear":
		with = "spark"
	var trail := PowerFx.particles(shade, 20, 1.0, size * (0.8 if with == "fire" else 0.45), 0.35, with)
	trail.gravity = Vector3.ZERO
	add_child(trail)


## Long things fly point first.
func _aim() -> void:
	if ["spear", "shard", "missile", "web", "water", "disc", "circle", "sword"].has(shape) and velocity.length() > 0.1:
		var way := velocity.normalized()
		look_at(global_position + way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)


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
	if shape == "disc" or shape == "circle":
		_spin += delta * 18.0
	elif shape == "rock" or shape == "web":
		_spin += delta * 6.0
	_aim()
	if shape == "rock":
		rotation.x = _spin
	elif _spin > 0.0:
		rotate_object_local(Vector3.UP if shape == "disc" or shape == "circle" else Vector3.BACK, _spin)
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
	PowerFx.burst(get_parent(), at, colour, 24, 6.0, 0.12, 0.6, style)
	if boom:
		PowerFx.blast(get_parent(), at, colour, radius, 0.4, style)
	if not from_monster:
		powers.call("strike", at, radius, damage, push, effect)
	if on_burst.is_valid():
		on_burst.call(at)
	global_position = at
	Sfx.play_at(get_parent().get_parent() as Node3D, "thud", -8.0)
	queue_free()
