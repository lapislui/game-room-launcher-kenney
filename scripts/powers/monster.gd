class_name Monster
extends CharacterBody3D
## Something out of the rift. Three kinds: slimes hop at you, wisps float and
## shoot, golems are slow and hit hard. They live in the woods: they won't
## come into your yard, onto a road or into town, and they only go for you.

const KINDS := {
	"slime": {"name": "Slime", "health": 45.0, "speed": 3.6, "damage": 8.0, "size": 0.5, "colour": Color(0.35, 0.9, 0.45), "weak": "burn", "say": "Jelly with opinions. Hates fire."},
	"wisp": {"name": "Wisp", "health": 30.0, "speed": 4.5, "damage": 9.0, "size": 0.4, "colour": Color(0.75, 0.45, 1.0), "weak": "stun", "say": "Keeps its distance and spits sparks. Hates lightning."},
	"golem": {"name": "Golem", "health": 160.0, "speed": 2.0, "damage": 24.0, "size": 1.0, "colour": Color(0.5, 0.5, 0.55), "weak": "wet", "say": "Slow, and hits like a truck. Water wears it down."},
}
const SEES := 26.0
const HIT_EVERY := 1.3

var monsters: Node  # Monsters
var kind := "slime"
var health := 1.0
var burning := 0.0
var frozen_for := 0.0
var stunned := 0.0
var _carried := 0.0
var _carry_speed := Vector3.ZERO
var _cool := 1.0
var _hop := 0.0
var _think := 0.0
var _goal := Vector3.ZERO
var _age := randf() * 10.0
var _look := Node3D.new()
var _label: Label3D
var _ice: MeshInstance3D


func setup(owner_monsters: Node, which: String) -> void:
	monsters = owner_monsters
	kind = which
	health = float(KINDS[kind]["health"])


func _ready() -> void:
	add_to_group("monster")
	add_to_group("power_target")
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(60.0)
	var radius := size()
	var ball := SphereShape3D.new()
	ball.radius = radius
	var shape := CollisionShape3D.new()
	shape.shape = ball
	shape.position.y = radius
	add_child(shape)
	add_child(_look)
	var shade: Color = KINDS[kind]["colour"]
	var eye := PowerFx.glow(Color(1.0, 0.95, 0.6))
	match kind:
		"slime":
			var body := Build.sphere_mesh(radius, Build.glow_material(shade, 0.35), Vector3(0, radius * 0.8, 0))
			body.scale = Vector3(1.1, 0.8, 1.1)
			_look.add_child(body)
			_eyes(eye, 0.17, 0.5, 0.45)
		"wisp":
			_look.add_child(Build.sphere_mesh(radius * 0.6, PowerFx.glow(shade), Vector3(0, radius, 0)))
			_look.add_child(Build.sphere_mesh(radius, PowerFx.glow(shade, 0.3), Vector3(0, radius, 0)))
			var trail := PowerFx.particles(shade, 16, 0.6, 0.08, 0.8)
			trail.position.y = radius
			_look.add_child(trail)
			_eyes(eye, 0.1, radius, 0.24)
		"golem":
			var stone := Build.material(shade, 0.95)
			_look.add_child(Build.box_mesh(Vector3(1.5, 1.3, 1.0), stone, Vector3(0, 1.4, 0)))
			_look.add_child(Build.box_mesh(Vector3(0.7, 0.6, 0.6), stone, Vector3(0, 2.35, -0.1)))
			for side: float in [-1.0, 1.0]:
				_look.add_child(Build.box_mesh(Vector3(0.45, 1.5, 0.5), stone, Vector3(side * 1.0, 1.2, -0.1)))
				_look.add_child(Build.box_mesh(Vector3(0.5, 0.8, 0.5), stone, Vector3(side * 0.4, 0.4, 0)))
			_look.add_child(Build.box_mesh(Vector3(0.3, 0.3, 0.05), PowerFx.glow(Color(0.3, 0.9, 1.0)), Vector3(0, 1.5, -0.51)))
			_eyes(eye, 0.15, 2.4, 0.41)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 48
	_label.pixel_size = 0.004
	_label.outline_size = 12
	_label.position.y = 2.95 if kind == "golem" else radius * 2.0 + 0.4
	_label.visible = false
	add_child(_label)
	_ice = Build.box_mesh(Vector3.ONE * radius * 2.6, PowerFx.glow(Color(0.7, 0.92, 1.0), 0.45), Vector3(0, radius * 1.1, 0))
	_ice.visible = false
	add_child(_ice)
	Placeable.apply_layer(self, DayNight.OUTSIDE)


func _eyes(mat: Material, apart: float, up: float, out: float) -> void:
	for side: float in [-1.0, 1.0]:
		_look.add_child(Build.box_mesh(Vector3(0.09, 0.13, 0.06), mat, Vector3(side * apart, up, -out)))


func size() -> float:
	return float(KINDS[kind]["size"])


func centre() -> Vector3:
	return global_position + Vector3(0, 1.3 if kind == "golem" else size(), 0)


func describe() -> String:
	return "%s. Health %d of %d. %s" % [KINDS[kind]["name"], ceili(health), roundi(float(KINDS[kind]["health"])), KINDS[kind]["say"]]


# ---------------------------------------------------------------- being hit

func hurt(amount: float, push: Vector3, effect: String) -> void:
	if health <= 0.0:
		return
	if effect == KINDS[kind]["weak"]:
		amount *= 1.6
	match effect:
		"burn":
			burning = 3.0
			frozen_for = 0.0
		"ice":
			frozen_for = 4.0
			burning = 0.0
		"wet":
			burning = 0.0
		"stun":
			stunned = maxf(stunned, 1.2)
	health -= amount
	velocity += push * (0.35 if kind == "golem" else 1.0)
	_stagger(push)
	_label.text = "%s  %d" % [KINDS[kind]["name"], maxi(0, ceili(health))]
	_label.visible = true
	if health <= 0.0:
		_die()


func _stagger(push: Vector3) -> void:
	if push.length() > 3.0:
		stunned = maxf(stunned, 0.35)


## Held up by a power: goes where it's taken.
func carry(speed: Vector3, seconds: float) -> void:
	_carry_speed = speed
	_carried = seconds


func _die() -> void:
	PowerFx.burst(get_parent(), centre(), KINDS[kind]["colour"], 50, 7.0, 0.18, 0.9)
	Sfx.play_at(get_parent() as Node3D, "pickup", -4.0, 0.6)
	monsters.call("beaten", self)
	queue_free()


# ---------------------------------------------------------------- every frame

func _physics_process(delta: float) -> void:
	if monsters.get("frozen"):
		return
	_age += delta
	_cool -= delta
	var floor_y: float = monsters.call("ground", global_position)
	if global_position.y < floor_y - 1.5:
		global_position.y = floor_y + 0.2  # fell through or under something
	if burning > 0.0:
		burning -= delta
		health -= 5.0 * delta
		if randf() < delta * 12.0:
			PowerFx.burst(get_parent(), centre(), Color(1.0, 0.5, 0.15), 4, 2.0, 0.1, 0.4)
		if health <= 0.0:
			_die()
			return
	frozen_for = maxf(0.0, frozen_for - delta)
	stunned = maxf(0.0, stunned - delta)
	_ice.visible = frozen_for > 0.0
	var flying := kind == "wisp"
	if _carried > 0.0:
		_carried -= delta
		velocity = velocity.lerp(_carry_speed, 0.4)
	else:
		if not flying or frozen_for > 0.0:
			velocity.y -= 14.0 * delta
		var walk := Vector3.ZERO
		if frozen_for <= 0.0 and stunned <= 0.0:
			walk = _decide(delta)
		var grip := clampf(delta * (6.0 if stunned <= 0.0 else 1.5), 0.0, 1.0)
		velocity.x = lerpf(velocity.x, walk.x, grip)
		velocity.z = lerpf(velocity.z, walk.z, grip)
		if flying and frozen_for <= 0.0:
			velocity.y = lerpf(velocity.y, (floor_y + 2.2 + sin(_age * 2.0) * 0.4 - global_position.y) * 2.0, grip)
	move_and_slide()
	if kind == "slime":
		var squash := clampf(velocity.y * 0.05, -0.2, 0.25)
		_look.scale = Vector3(1.0 - squash, 1.0 + squash, 1.0 - squash)
	elif kind == "golem":
		_look.rotation.z = sin(_age * 5.0) * 0.05 * minf(1.0, velocity.length())


## Where to go now, as a flat speed; attacks on the way.
func _decide(delta: float) -> Vector3:
	var speed: float = KINDS[kind]["speed"]
	var prey: Vector3 = monsters.call("prey")
	var hunting := prey.is_finite() and prey.distance_to(global_position) < SEES
	if hunting:
		_goal = prey
	else:
		_think -= delta
		speed *= 0.4
		if _think <= 0.0:
			_think = randf_range(2.0, 5.0)
			_goal = global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
	var to := _goal - global_position
	to.y = 0.0
	var away := to.length()
	if away < 0.3:
		return Vector3.ZERO
	var dir := to / away
	_look.rotation.y = lerp_angle(_look.rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 6.0, 0.0, 1.0))
	if hunting:
		if kind == "wisp":
			if _cool <= 0.0 and away < 18.0:
				_cool = 2.2
				var shot := PowerBolt.make(monsters.get("powers"), centre(), (prey + Vector3(0, 1.0, 0) - centre()).normalized() * 13.0, KINDS[kind]["colour"], 0.14)
				shot.from_monster = true
				shot.damage = KINDS[kind]["damage"]
			if away < 9.0:
				dir = -dir  # keeps its distance
			elif away < 12.0:
				return Vector3.ZERO
		elif away < size() + 1.0 and absf(prey.y - global_position.y) < 2.0:
			if _cool <= 0.0:
				_cool = HIT_EVERY
				monsters.call("bite", float(KINDS[kind]["damage"]))
				velocity.y = 3.0
			return Vector3.ZERO
	if not monsters.call("wild", global_position + dir * 2.5):
		_think = 0.0
		return Vector3.ZERO  # the edge of the woods: no further
	if kind == "slime":  # hops
		_hop -= delta
		if is_on_floor() and _hop <= 0.0:
			_hop = randf_range(0.7, 1.1)
			velocity.y = 4.5
		return dir * speed * (1.4 if not is_on_floor() else 0.3)
	return dir * speed
