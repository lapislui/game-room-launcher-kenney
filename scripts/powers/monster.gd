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
	# The Crystal Mine's. like: whose moves it has. model: MineKit's.
	"crystal_slime": {"name": "Crystal Slime", "health": 40.0, "speed": 3.6, "damage": 7.0, "size": 0.55, "colour": Color(0.3, 0.8, 0.78), "weak": "burn", "like": "slime", "model": "slime", "say": "Ate one crystal too many. Hates fire."},
	"cave_bat": {"name": "Cave Bat", "health": 16.0, "speed": 6.2, "damage": 5.0, "size": 0.34, "colour": Color(0.55, 0.42, 0.8), "weak": "ice", "like": "bat", "model": "bat", "say": "Hangs about in numbers. Ice drops it."},
	"crystal_golem": {"name": "Crystal Golem", "health": 520.0, "speed": 2.4, "damage": 16.0, "size": 1.45, "colour": Color(0.45, 0.8, 1.0), "weak": "wet", "like": "king", "model": "golem", "say": "Slams the ground and throws its crystals. Water gets in the cracks."},
}
const SEES := 26.0
const HIT_EVERY := 1.3
const GOLEM_SCALE := 1.35

var monsters: Node  # Monsters
var kind := "slime"
var moves := "slime"  # whose moves it has: a crystal slime hops like any slime
var asleep := false
var health := 1.0
var full := 1.0
var hunter := false  # part of a wave: it knows where you are
var held_for := 0.0  # webbed, caged or gripped: can't move or hit
var slowed_for := 0.0
var burning := 0.0
var frozen_for := 0.0
var stunned := 0.0
var _still := 0.0  # stopped for a moment by a hit (Polish)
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
var _parts := {}
var _windup := 0.0  # seconds its fists stay up
var _raise := 0.0
var _rest := 1.0


func setup(owner_monsters: Node, which: String, toughness := 1.0) -> void:
	monsters = owner_monsters
	kind = which
	moves = like(kind)
	full = float(KINDS[kind]["health"]) * toughness
	health = full


static func like(which: String) -> String:
	return str(KINDS[which].get("like", which))


static func flies(which: String) -> bool:
	return like(which) == "wisp" or like(which) == "bat"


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
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 48
	_label.pixel_size = 0.004
	_label.outline_size = 12
	_label.position.y = {"golem": 2.95, "king": 5.4, "crystal_golem": 5.0}.get(kind, radius * 2.0 + 0.4)
	_label.visible = false
	add_child(_label)
	_ice = PowerFx.plain(PowerShapes.crystals(), PowerFx.ice_material(0.7))
	_ice.scale = Vector3.ONE * radius * 1.15
	_ice.visible = false
	add_child(_ice)
	_bind = Build.sphere_mesh(radius * 1.5, PowerFx.glow(Color(0.9, 0.95, 1.0), 0.3), Vector3(0, radius * 1.1, 0))
	_bind.visible = false
	add_child(_bind)
	Placeable.apply_layer(self, DayNight.OUTSIDE)


## Builds a monster's look (its shadow's too, in other colours).
static func dress(look: Node3D, which: String, shade: Color, eyes: Color) -> void:
	var radius: float = KINDS[which]["size"]
	if KINDS[which].has("model"):
		_dress_model(look, which, shade)
		return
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


## The mine's: models with parts that move (tools/town/mine.py).
static func _dress_model(look: Node3D, which: String, shade: Color) -> void:
	var model := MineKit.model(KINDS[which]["model"], GOLEM_SCALE if which == "crystal_golem" else 1.0)
	if like(which) == "bat":
		model.position.y = float(KINDS[which]["size"])
	look.add_child(model)
	if shade != KINDS[which]["colour"]:  # its shadow
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = Build.glow_material(shade, 0.35)


static func _eyes(look: Node3D, mat: Material, apart: float, up: float, out: float) -> void:
	for side: float in [-1.0, 1.0]:
		look.add_child(Build.box_mesh(Vector3(0.09, 0.13, 0.06), mat, Vector3(side * apart, up, -out)))


func size() -> float:
	return float(KINDS[kind]["size"])


func centre() -> Vector3:
	return global_position + Vector3(0, {"golem": 1.3, "king": 2.2, "crystal_golem": 2.1}.get(kind, size()), 0)


func describe() -> String:
	return "%s. Health %d of %d. %s" % [KINDS[kind]["name"], ceili(health), roundi(full), KINDS[kind]["say"]]


# ---------------------------------------------------------------- being hit

func hurt(amount: float, push: Vector3, effect: String) -> void:
	if health <= 0.0:
		return
	if asleep:
		wake()
	if effect == KINDS[kind]["weak"]:
		amount *= 1.6
	var firm := 0.35 if moves == "king" else 1.0  # the king shakes things off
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
	velocity += push * ({"golem": 0.35, "king": 0.1}.get(moves, 1.0) as float)
	_stagger(push)
	_label.text = "%s  %d" % [KINDS[kind]["name"], maxi(0, ceili(health))]
	_label.visible = true
	if health <= 0.0:
		_die()


func _stagger(push: Vector3) -> void:
	if push.length() > 3.0 and moves != "king":
		stunned = maxf(stunned, 0.35)


## Held up by a power: goes where it's taken.
func carry(speed: Vector3, seconds: float) -> void:
	_carry_speed = speed * (0.25 if moves == "king" else 1.0)
	_carried = seconds


func hold_still(seconds: float) -> void:
	_still = maxf(_still, seconds)


func _die() -> void:
	Polish.mark(get_parent(), global_position, "crack" if like(kind) == "golem" else "splat", Color(KINDS[kind]["colour"], 0.85).darkened(0.25), size() * 3.2 + 0.6)
	Polish.burn_away(_look, get_parent(), KINDS[kind]["colour"])
	PowerFx.burst(get_parent(), centre(), KINDS[kind]["colour"], 50, 7.0, 0.18, 0.9)
	Sfx.play_at(get_parent() as Node3D, "pickup", -4.0, 0.6)
	monsters.call("beaten", self)
	queue_free()


# ---------------------------------------------------------------- every frame

func _physics_process(delta: float) -> void:
	if monsters.call("is_still"):
		return
	if _still > 0.0:
		_still -= delta
		_look.position.x = sin(_still * 140.0) * 0.04 if _still > 0.0 else 0.0
		return
	_age += delta
	_cool -= delta
	if asleep:
		_pose_golem(delta)
		return
	var floor_y: float = monsters.call("ground", global_position)
	if global_position.y < floor_y - 1.5:
		global_position.y = floor_y + 0.2  # fell through or under something
	if burning > 0.0:
		burning -= delta
		health -= 5.0 * delta
		if randf() < delta * 12.0:
			PowerFx.burst(get_parent(), centre(), Color(1.0, 0.5, 0.15), 5, 2.0, 0.1, 0.4, "fire")
		if health <= 0.0:
			_die()
			return
	frozen_for = maxf(0.0, frozen_for - delta)
	stunned = maxf(0.0, stunned - delta)
	held_for = maxf(0.0, held_for - delta)
	slowed_for = maxf(0.0, slowed_for - delta)
	_ice.visible = frozen_for > 0.0
	_bind.visible = held_for > 0.0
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
			velocity.y = lerpf(velocity.y, (floor_y + (2.2 if moves == "wisp" else 1.0) + sin(_age * 2.0) * 0.4 - global_position.y) * 2.0, grip)
	move_and_slide()
	if moves == "slime":
		var squash := clampf(velocity.y * 0.05, -0.2, 0.25)
		_look.scale = Vector3(1.0 - squash, 1.0 + squash, 1.0 - squash)
	elif kind == "cave_bat":
		var flap := sin(_age * 20.0) * 0.75
		_part("WingR").rotation.z = flap
		_part("WingL").rotation.z = -flap
	elif kind == "crystal_golem":
		_pose_golem(delta)
	elif kind == "bat":
		for side: float in [-1.0, 1.0]:
			(_look.get_node("Wing%d" % int(side)) as Node3D).rotation.z = sin(_age * 22.0) * 0.7 * side
	elif kind == "golem" or kind == "king":
		_look.rotation.z = sin(_age * 5.0) * 0.05 * minf(1.0, velocity.length())


## Where to go now, as a flat speed; attacks on the way.
func _decide(delta: float) -> Vector3:
	var speed: float = KINDS[kind]["speed"]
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
		if moves == "king":
			_king_moves(delta, prey, away)
		if moves == "wisp":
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
				monsters.call("bite", float(KINDS[kind]["damage"]))
				velocity.y = 3.0
			return Vector3.ZERO
	if not monsters.call("wild", global_position + dir * 2.5):
		_think = 0.0
		dir = monsters.call("way_round", global_position, dir)  # nowhere, at the edge of the woods
		if dir.is_zero_approx():
			return Vector3.ZERO
	if moves == "slime":  # hops
		_hop -= delta
		if is_on_floor() and _hop <= 0.0:
			_hop = randf_range(0.7, 1.1)
			velocity.y = 4.5
		return dir * speed * (1.4 if not is_on_floor() else 0.3)
	return dir * speed


## The Rift King: a fan of sparks from afar, a slam up close.
func _king_moves(delta: float, prey: Vector3, away: float) -> void:
	_special -= delta
	if _special > 0.0:
		return
	_special = 4.0
	var crystal := kind == "crystal_golem"
	var shade := Color(0.45, 0.85, 1.0) if crystal else Color(0.8, 0.3, 1.0)
	_windup = 0.8 if away < 7.0 else 0.35
	if away < 7.0:
		PowerFx.ring(get_parent(), global_position, shade, 7.5, 0.8)  # a second to jump clear or get away
		get_tree().create_timer(0.8, false, true).timeout.connect(_slam)
		return
	for k in 5:
		var dir := (prey + Vector3(0, 1.0, 0) - centre()).normalized().rotated(Vector3.UP, (k - 2) * 0.16)
		var shot := PowerBolt.make(monsters.get("powers"), centre(), dir * 14.0, shade, 0.2, "shard" if crystal else "orb", "ice" if crystal else "spark")
		shot.from_monster = true
		shot.damage = 12.0 * float(monsters.get("level"))


func _slam() -> void:
	if health <= 0.0 or monsters.call("is_still") or stunned > 0.0 or held_for > 0.0 or frozen_for > 0.0:
		return
	PowerFx.burst(get_parent(), global_position, Color(0.5, 0.3, 0.6), 40, 9.0, 0.2, 0.8, "rock")
	Polish.mark(get_parent(), global_position, "crack", Color(0.10, 0.08, 0.13), 7.0)
	var prey: Vector3 = monsters.call("prey")
	if prey.is_finite() and Vector2(prey.x - global_position.x, prey.z - global_position.z).length() < 7.5 and prey.y < global_position.y + 0.8:
		monsters.call("bite", 30.0)


# ---------------------------------------------------------------- the golem's body

func _part(id: String) -> Node3D:
	if not _parts.has(id):
		_parts[id] = _look.find_child(id, true, false) as Node3D
	return _parts[id]


## Turns to look at a spot, at once.
func face(at: Vector3) -> void:
	_look.rotation.y = Build.yaw_towards(global_position, at)


func wake() -> void:
	asleep = false
	_special = 1.5
	_label.visible = true
	_label.text = str(KINDS[kind]["name"])


## Asleep: sat down in a heap. Awake: heavy steps, both fists up before a slam.
func _pose_golem(delta: float) -> void:
	_windup -= delta
	_rest = move_toward(_rest, 1.0 if asleep else 0.0, delta * 1.4)
	var heap := smoothstep(0.0, 1.0, _rest)
	var pace := clampf(Vector2(velocity.x, velocity.z).length() / 2.0, 0.0, 1.0) * (1.0 - heap)
	var step := sin(_age * 4.5) * pace
	_raise = lerpf(_raise, 1.0 if _windup > 0.0 else 0.0, clampf(delta * (7.0 if _windup > 0.0 else 22.0), 0.0, 1.0))
	var breath := sin(_age * 1.6) * 0.04
	_look.position.y = -1.15 * heap + absf(cos(_age * 4.5)) * 0.08 * pace
	_part("Body").rotation = Vector3(-0.3 * heap - breath + 0.22 * _raise, 0, step * 0.05)
	_part("Head").rotation = Vector3(-0.45 * heap - breath, sin(_age * 0.7) * 0.15 * (1.0 - heap), 0)
	_part("ArmL").rotation = Vector3(0.45 * heap - step * 0.6 + 2.7 * _raise, 0, -breath)
	_part("ArmR").rotation = Vector3(0.45 * heap + step * 0.6 + 2.7 * _raise, 0, breath)
	_part("LegL").rotation = Vector3(1.3 * heap + step * 0.5, 0, 0)
	_part("LegR").rotation = Vector3(1.3 * heap - step * 0.5, 0, 0)
