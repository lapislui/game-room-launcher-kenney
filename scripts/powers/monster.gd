class_name Monster
extends CharacterBody3D
## Something out of the rift. Slimes hop at you, bats swarm, wisps float and
## shoot, golems are slow and hit hard, and the Rift King does all of it. They live in the woods: they won't
## come into your yard, onto a road or into town, and they only go for you.

const KINDS := {
	"slime": {"name": "Slime", "health": 45.0, "speed": 3.6, "damage": 8.0, "size": 0.5, "colour": Color(0.35, 0.9, 0.45), "weak": "burn", "say": "Jelly with opinions. Hates fire."},
	"wisp": {"name": "Wisp", "health": 30.0, "speed": 4.5, "damage": 9.0, "size": 0.4, "colour": Color(0.75, 0.45, 1.0), "weak": "stun", "say": "Keeps its distance and spits sparks. Hates lightning."},
	"golem": {"name": "Golem", "health": 160.0, "speed": 2.0, "damage": 24.0, "size": 1.0, "colour": Color(0.5, 0.5, 0.55), "weak": "wet", "say": "Slow, and hits like a truck. Water wears it down."},
	"bat": {"name": "Rift Bat", "health": 18.0, "speed": 6.5, "damage": 5.0, "size": 0.3, "colour": Color(0.45, 0.2, 0.55), "weak": "ice", "say": "Comes in numbers. Ice drops it."},
	"king": {"name": "Rift King", "health": 650.0, "speed": 2.6, "damage": 26.0, "size": 1.7, "colour": Color(0.3, 0.12, 0.42), "weak": "", "say": "Throws sparks in a fan and slams the ground. Keep moving."},
}
const SEES := 26.0
const HIT_EVERY := 1.3
const SWING := 0.58  # from raising its fists to them landing: your chance to get out of the way
const RISES := 1.0  # a golem puts itself together before it comes for you

var monsters: Node  # Monsters
var kind := "slime"
var health := 1.0
var full := 1.0
var hunter := false  # part of a wave: it knows where you are
var held_for := 0.0  # webbed, caged or gripped: can't move or hit
var slowed_for := 0.0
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
var _bind: MeshInstance3D
var _special := 4.0
var _body: MonsterLook  # its model, if it has one
var _swing := 0.0  # until the blow lands
var _flinch := 0.0


func setup(owner_monsters: Node, which: String, toughness := 1.0) -> void:
	monsters = owner_monsters
	kind = which
	full = float(KINDS[kind]["health"]) * toughness
	health = full


static func flies(which: String) -> bool:
	return which == "wisp" or which == "bat"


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
	dress(_look, kind, KINDS[kind]["colour"], Color(1.0, 0.95, 0.6))
	_body = _look.get_node_or_null("Body") as MonsterLook
	if _body:
		_body.act("rise")
		stunned = RISES
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 48
	_label.pixel_size = 0.004
	_label.outline_size = 12
	_label.position.y = {"golem": 2.95, "king": 5.4}.get(kind, radius * 2.0 + 0.4)
	_label.visible = false
	add_child(_label)
	_ice = Build.box_mesh(Vector3.ONE * radius * 2.6, PowerFx.glow(Color(0.7, 0.92, 1.0), 0.45), Vector3(0, radius * 1.1, 0))
	_ice.visible = false
	add_child(_ice)
	_bind = Build.sphere_mesh(radius * 1.5, PowerFx.glow(Color(0.9, 0.95, 1.0), 0.3), Vector3(0, radius * 1.1, 0))
	_bind.visible = false
	add_child(_bind)
	Placeable.apply_layer(self, DayNight.OUTSIDE)


## Builds a monster's look (its shadow's too, in other colours).
static func dress(look: Node3D, which: String, shade: Color, eyes: Color, shadow := false) -> void:
	var model := MonsterLook.create(which, shadow, eyes)
	if model:
		look.add_child(model)
		return
	var radius: float = KINDS[which]["size"]
	var eye := PowerFx.glow(eyes)
	match which:
		"slime":
			var body := Build.sphere_mesh(radius, Build.glow_material(shade, 0.35), Vector3(0, radius * 0.8, 0))
			body.scale = Vector3(1.1, 0.8, 1.1)
			look.add_child(body)
			_eyes(look, eye, 0.17, 0.5, 0.45)
		"wisp":
			look.add_child(Build.sphere_mesh(radius * 0.6, PowerFx.glow(shade), Vector3(0, radius, 0)))
			look.add_child(Build.sphere_mesh(radius, PowerFx.glow(shade, 0.3), Vector3(0, radius, 0)))
			var trail := PowerFx.particles(shade, 16, 0.6, 0.08, 0.8)
			trail.position.y = radius
			look.add_child(trail)
			_eyes(look, eye, 0.1, radius, 0.24)
		"bat":
			var fur := Build.glow_material(shade, 0.25)
			look.add_child(Build.sphere_mesh(radius * 0.6, fur, Vector3(0, radius, 0)))
			for side: float in [-1.0, 1.0]:
				var wing := Node3D.new()
				wing.name = "Wing%d" % int(side)
				wing.position = Vector3(side * 0.12, radius, 0)
				wing.add_child(Build.box_mesh(Vector3(0.45, 0.03, 0.26), fur, Vector3(side * 0.24, 0, 0)))
				look.add_child(wing)
				look.add_child(Build.box_mesh(Vector3(0.05, 0.12, 0.03), fur, Vector3(side * 0.08, radius + 0.19, 0)))
			_eyes(look, eye, 0.07, radius + 0.02, 0.16)
		"golem", "king":
			var stone := Build.material(shade, 0.95)
			var body := look
			if which == "king":
				body = Node3D.new()
				body.scale = Vector3.ONE * 1.75
				look.add_child(body)
				var gold := PowerFx.glow(Color(1.0, 0.75, 0.25))
				for k in 5:  # a crown
					var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 5.0)
					body.add_child(Build.box_mesh(Vector3(0.12, 0.35, 0.12), gold, Vector3(way.x * 0.28, 2.8, way.z * 0.25 - 0.1)))
			body.add_child(Build.box_mesh(Vector3(1.5, 1.3, 1.0), stone, Vector3(0, 1.4, 0)))
			body.add_child(Build.box_mesh(Vector3(0.7, 0.6, 0.6), stone, Vector3(0, 2.35, -0.1)))
			for side: float in [-1.0, 1.0]:
				body.add_child(Build.box_mesh(Vector3(0.45, 1.5, 0.5), stone, Vector3(side * 1.0, 1.2, -0.1)))
				body.add_child(Build.box_mesh(Vector3(0.5, 0.8, 0.5), stone, Vector3(side * 0.4, 0.4, 0)))
			var core := Color(0.3, 0.9, 1.0) if which == "golem" else Color(0.8, 0.3, 1.0)
			body.add_child(Build.box_mesh(Vector3(0.3, 0.3, 0.05), PowerFx.glow(core), Vector3(0, 1.5, -0.51)))
			_eyes(body, eye, 0.15, 2.4, 0.41)


static func _eyes(look: Node3D, mat: Material, apart: float, up: float, out: float) -> void:
	for side: float in [-1.0, 1.0]:
		look.add_child(Build.box_mesh(Vector3(0.09, 0.13, 0.06), mat, Vector3(side * apart, up, -out)))


func size() -> float:
	return float(KINDS[kind]["size"])


func centre() -> Vector3:
	return global_position + Vector3(0, {"golem": 1.3, "king": 2.2}.get(kind, size()), 0)


func describe() -> String:
	return "%s. Health %d of %d. %s" % [KINDS[kind]["name"], ceili(health), roundi(full), KINDS[kind]["say"]]


# ---------------------------------------------------------------- being hit

func hurt(amount: float, push: Vector3, effect: String) -> void:
	if health <= 0.0:
		return
	if effect == KINDS[kind]["weak"]:
		amount *= 1.6
	var firm := 0.35 if kind == "king" else 1.0  # the king shakes things off
	match effect:
		"burn":
			burning = 3.0
			frozen_for = 0.0
		"ice":
			frozen_for = 4.0 * firm
			burning = 0.0
		"wet":
			burning = 0.0
		"stun":
			stunned = maxf(stunned, 1.2 * firm)
		"slow":
			slowed_for = 2.5
		"web", "cage", "hold":
			held_for = maxf(held_for, {"web": 5.0, "cage": 6.0, "hold": 3.0}[effect] * firm)
			((_bind.mesh as SphereMesh).material as StandardMaterial3D).albedo_color = {"web": Color(0.95, 0.97, 1.0, 0.45),
				"cage": Color(0.4, 0.95, 0.6, 0.4), "hold": Color(0.8, 0.2, 0.35, 0.25)}[effect]
	health -= amount
	velocity += push * ({"golem": 0.35, "king": 0.1}.get(kind, 1.0) as float)
	_stagger(push)
	_label.text = "%s  %d" % [KINDS[kind]["name"], maxi(0, ceili(health))]
	_label.visible = true
	if _body:
		_body.flash()
	if health <= 0.0:
		_die()


func _stagger(push: Vector3) -> void:
	if push.length() > 3.0 and kind != "king":
		stunned = maxf(stunned, 0.35)
		if _body and _flinch <= 0.0:
			_flinch = 0.9
			_body.act("hit")


## Held up by a power: goes where it's taken.
func carry(speed: Vector3, seconds: float) -> void:
	_carry_speed = speed * (0.25 if kind == "king" else 1.0)
	_carried = seconds


func _die() -> void:
	if _body:
		_body.die(get_parent(), _ground_at(0.0, 0.0), (_ground_at(0.0, 1.0) - _ground_at(0.0, -1.0)).cross(_ground_at(1.0, 0.0) - _ground_at(-1.0, 0.0)).normalized())
		PowerFx.burst(get_parent(), centre(), Color(0.55, 0.52, 0.48), 20, 3.0, 0.14, 0.9)  # dust
	else:
		PowerFx.burst(get_parent(), centre(), KINDS[kind]["colour"], 50, 7.0, 0.18, 0.9)
	Sfx.play_at(get_parent() as Node3D, "pickup", -4.0, 0.6)
	monsters.call("beaten", self)
	queue_free()


## The ground this far from it.
func _ground_at(x: float, z: float) -> Vector3:
	var at := global_position + Vector3(x, 0.0, z)
	at.y = monsters.call("ground", at)
	return at


# ---------------------------------------------------------------- every frame

func _physics_process(delta: float) -> void:
	if monsters.call("is_still"):
		if _body:
			_body.pause()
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
	held_for = maxf(0.0, held_for - delta)
	slowed_for = maxf(0.0, slowed_for - delta)
	_ice.visible = frozen_for > 0.0
	_bind.visible = held_for > 0.0
	_flinch -= delta
	if _swing > 0.0:
		_land_swing(delta)
	var flying := flies(kind)
	if _carried > 0.0:
		_carried -= delta
		velocity = velocity.lerp(_carry_speed, 0.4)
	else:
		if not flying or frozen_for > 0.0:
			velocity.y -= 14.0 * delta
		var walk := Vector3.ZERO
		if frozen_for <= 0.0 and stunned <= 0.0 and held_for <= 0.0:
			walk = _decide(delta) * (0.3 if slowed_for > 0.0 else 1.0)
		var grip := clampf(delta * (6.0 if stunned <= 0.0 else 1.5), 0.0, 1.0)
		velocity.x = lerpf(velocity.x, walk.x, grip)
		velocity.z = lerpf(velocity.z, walk.z, grip)
		if flying and frozen_for <= 0.0:
			velocity.y = lerpf(velocity.y, (floor_y + (2.2 if kind == "wisp" else 1.0) + sin(_age * 2.0) * 0.4 - global_position.y) * 2.0, grip)
	move_and_slide()
	if _body:
		if frozen_for > 0.0:
			_body.pause()
		else:
			_body.animate(delta, Vector2(velocity.x, velocity.z).length() if is_on_floor() and stunned <= 0.0 else 0.0)
	elif kind == "slime":
		var squash := clampf(velocity.y * 0.05, -0.2, 0.25)
		_look.scale = Vector3(1.0 - squash, 1.0 + squash, 1.0 - squash)
	elif kind == "bat":
		for side: float in [-1.0, 1.0]:
			(_look.get_node("Wing%d" % int(side)) as Node3D).rotation.z = sin(_age * 22.0) * 0.7 * side
	elif kind == "golem" or kind == "king":
		_look.rotation.z = sin(_age * 5.0) * 0.05 * minf(1.0, velocity.length())


## Where to go now, as a flat speed; attacks on the way.
func _decide(delta: float) -> Vector3:
	var speed: float = KINDS[kind]["speed"]
	if _swing > 0.0:
		return Vector3.ZERO  # feet planted
	var prey: Vector3 = monsters.call("prey")
	var hunting := prey.is_finite() and (hunter or prey.distance_to(global_position) < SEES)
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
		if kind == "king":
			_king_moves(delta, prey, away)
		if kind == "wisp":
			if _cool <= 0.0 and away < 18.0:
				_cool = 2.2
				var shot := PowerBolt.make(monsters.get("powers"), centre(), (prey + Vector3(0, 1.0, 0) - centre()).normalized() * 13.0, KINDS[kind]["colour"], 0.14)
				shot.from_monster = true
				shot.damage = float(KINDS[kind]["damage"]) * float(monsters.get("level"))
			if away < 9.0:
				dir = -dir  # keeps its distance
			elif away < 12.0:
				return Vector3.ZERO
		elif away < size() + 1.0 and absf(prey.y - global_position.y) < 2.0:
			if _cool <= 0.0:
				_cool = HIT_EVERY
				if _body:
					_swing = SWING
					_body.act("attack")
					return Vector3.ZERO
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


## Its fists come down: they only hurt if you're still in front of it, and
## stopping it in time (stunned, held, frozen) calls the blow off.
func _land_swing(delta: float) -> void:
	if stunned > 0.0 or held_for > 0.0 or frozen_for > 0.0 or _carried > 0.0:
		_swing = 0.0
		return
	_swing -= delta
	if _swing > 0.0:
		return
	var front := -_look.global_basis.z
	PowerFx.burst(get_parent(), global_position + front * 1.5, Color(0.55, 0.5, 0.42), 24, 4.0, 0.12, 0.5)
	Sfx.play_at(self, "thud", -2.0, 0.6)
	var prey: Vector3 = monsters.call("prey")
	var to := prey - global_position
	if prey.is_finite() and absf(to.y) < 1.5 and Vector2(to.x, to.z).length() < size() + 1.6 and to.dot(front) > 0.0:
		monsters.call("bite", float(KINDS[kind]["damage"]))


## The Rift King: a fan of sparks from afar, a slam up close.
func _king_moves(delta: float, prey: Vector3, away: float) -> void:
	_special -= delta
	if _special > 0.0:
		return
	_special = 4.0
	if away < 7.0:
		PowerFx.ring(get_parent(), global_position, Color(0.8, 0.3, 1.0), 7.5, 0.8)  # a second to jump clear or get away
		get_tree().create_timer(0.8, false, true).timeout.connect(_slam)
		return
	for k in 5:
		var dir := (prey + Vector3(0, 1.0, 0) - centre()).normalized().rotated(Vector3.UP, (k - 2) * 0.16)
		var shot := PowerBolt.make(monsters.get("powers"), centre(), dir * 14.0, Color(0.8, 0.35, 1.0), 0.2)
		shot.from_monster = true
		shot.damage = 12.0 * float(monsters.get("level"))


func _slam() -> void:
	if health <= 0.0 or monsters.call("is_still") or stunned > 0.0 or held_for > 0.0 or frozen_for > 0.0:
		return
	PowerFx.burst(get_parent(), global_position, Color(0.5, 0.3, 0.6), 60, 9.0, 0.2)
	var prey: Vector3 = monsters.call("prey")
	if prey.is_finite() and Vector2(prey.x - global_position.x, prey.z - global_position.z).length() < 7.5 and prey.y < global_position.y + 0.8:
		monsters.call("bite", 30.0)
