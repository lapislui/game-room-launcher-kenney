class_name Pet
extends Node3D
## A pet that's out with you. It keeps near, goes for any monster near you,
## flies if it can when you do, sits down when you stop and falls asleep if
## you stay. No physics body: it can't block you, a door or a shot.
##
## Outdoors E gets you on its back: `player.gd` moves the two of you (you're
## the body that bumps into things) and calls `carry` to bring it along.

const SEES := 24.0  # monsters this near you
const LOST := 42.0  # further than this it's suddenly there again
const DROP := 7.0  # how far down it looks for the ground
const SIT_AFTER := 9.0
const SLEEP_AFTER := 45.0
const HOWL_EVERY := 14.0

var pets: Pets
var data: Dictionary
var kind := ""
var look: PetLook
var how := "stand"  # what it's doing: PetLook.animate
var speed := 0.0
var beaten_by_it := 0  # hits that finished something off
var _cool := 0.6
var _howl := 3.0
var _still := 0.0
var _stuck := 0.0
var _apart := 0.0  # how long it's been on another floor, or a roof
var _off := false  # catching up with you
var _air := 0.0  # metres off the ground
var _grow := 1.0
var _roof := 0.0
var _side := 1.0
var _breath := 0.0
var _next_puff := 0.0
var _happy := 0.0
var _foe: Monster
var rider: CharacterBody3D
var airborne := false  # with you on its back


func _init(owner_pets: Pets, about: Dictionary) -> void:
	pets = owner_pets
	data = about
	kind = data["id"]
	name = "Pet"
	add_to_group("interactable")
	look = PetLook.create(kind, PowerFx.LAYERS)
	add_child(look)


func you() -> CharacterBody3D:
	return pets.main.player


func size() -> float:
	return float(PetLook.TALL[kind]) * 0.5 * _grow


func centre() -> Vector3:
	return global_position + Vector3(0, size(), 0)


## Too busy to be stroked.
func busy() -> bool:
	return rider != null or is_instance_valid(_foe) or how == "fly" and kind == "dragon"


## In the car with you: the ones that can't fly don't run behind it.
func riding() -> bool:
	return you().driving != null and not data["flies"]


func get_prompt() -> String:
	var called := str(data["name"]).to_lower()
	if can_ride():
		return "[E]  Ride the %s      [Hold E]  Stroke" % called
	return "[E]  Stroke the %s" % called


## Out of doors, on your feet, with room for the two of you.
func can_ride() -> bool:
	return rider == null and you().can_mount(self)


func use(player: Node) -> void:
	if can_ride():
		player.get_on(self)
	else:
		stroke(player)


## E held down.
func hold_use(player: Node) -> void:
	stroke(player)


func stroke(player: Node) -> void:
	_happy = 2.0
	_still = SIT_AFTER * 0.5
	PowerFx.burst(get_parent(), centre() + Vector3(0, size(), 0), Color(1.0, 0.45, 0.6), 14, 1.6, 0.12, 1.0, "star")
	Sfx.play_at(player, "chime", -10.0, {"dragon": 0.6, "wolf": 0.85, "golem": 0.7}.get(kind, 1.3))


func leave() -> void:
	_puff()
	queue_free()


func _puff() -> void:
	PowerFx.burst(get_parent(), centre(), data["colour"], 26, 3.5, 0.14, 0.8, "star")


## There beside you, out of nowhere.
func come_to_you() -> void:
	_off = false
	_stuck = 0.0
	_apart = 0.0
	_air = 0.0
	speed = 0.0
	_foe = null
	_check_roof(1.0)
	scale = Vector3.ONE * _grow
	var from: Vector3 = you().global_position
	var best := from
	for turn: float in [2.3, -2.3, 1.57, -1.57, PI, 0.6, -0.6]:
		var way := (-you().global_basis.z).rotated(Vector3.UP, turn)
		var far := minf(float(data["keep"]) * _grow, 4.5)
		var hit := _ray(from + Vector3(0, 1.0, 0), from + Vector3(0, 1.0, 0) + way * (far + size() * 0.6))
		if hit["collider"] == null:
			best = from + way * far
			break
	global_position = Vector3(best.x, _ground(best + Vector3(0, 0.6, 0)), best.z)
	rotation.y = you().rotation.y
	_puff()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return (pets.main.powers as Powers)._ray(from, to, true)


## What it would stand on here; the top of the sea if that's higher.
func _ground(at: Vector3) -> float:
	var hit := _ray(at + Vector3(0, 0.9, 0), at - Vector3(0, DROP + 20.0, 0))
	var y: float = hit["point"].y if hit["collider"] else at.y
	return maxf(y, float(you().water_level) - float(PetLook.TALL[kind]) * 0.35)


## The big ones shrink where there's a ceiling over you.
func _check_roof(delta: float) -> void:
	var at: Vector3 = you().global_position
	var inside: bool = pets.main.is_indoors(at)
	if not inside and float(data["small"]) < 1.0:
		inside = _ray(at + Vector3(0, 1.8, 0), at + Vector3(0, 4.2, 0))["collider"] != null
	_roof = clampf(_roof + (delta if inside else -delta) * 2.0, 0.0, 1.0)
	_grow = move_toward(_grow, float(data["small"]) if _roof > 0.5 else 1.0, delta * 1.6)


# ---------------------------------------------------------------- with you on its back

## How big it is with a rider.
func ride_size() -> float:
	return data["ride_size"]


func saddle_height() -> float:
	return (data["saddle"] as Vector2).x * ride_size()


## Where you sit now, following its back, and which way its back leans.
func seat() -> Transform3D:
	var bones := look.skeleton
	var body := bones.find_bone("body")
	var saddle: Vector2 = data["saddle"]
	var lean := bones.global_transform * bones.get_bone_global_pose(body) * bones.get_bone_global_rest(body).affine_inverse()
	var at := lean * Vector3(0, saddle.x, saddle.y)
	var upright := global_basis.orthonormalized().get_rotation_quaternion()
	var leant := (lean.basis.orthonormalized() * Basis(Vector3.UP, PI)).get_rotation_quaternion()
	return Transform3D(Basis(upright.slerp(leant, 0.35)), at)


func ride_speed(fast: bool) -> float:
	var top := float(data["run"]) * (1.7 if fast else 0.8)
	return top * 1.35 if airborne else top


## Once a frame while you ride: it's under you, wherever you've gone.
func carry(delta: float) -> void:
	_cool -= delta
	_howl -= delta
	_still = 0.0
	_grow = move_toward(_grow, ride_size(), delta * 4.0)
	scale = Vector3.ONE * _grow
	var going := rider.velocity * Vector3(1, 0, 1)
	speed = going.length()
	global_position = rider.global_position
	if speed > 0.6:
		rotation.y = lerp_angle(rotation.y, atan2(-going.x, -going.z), clampf(delta * 8.0, 0.0, 1.0))
	how = "fly" if airborne else ("go" if speed > 0.3 else "stand")
	look.animate(delta, how, speed / _grow, 0.0)
	if _breath > 0.0:
		_breathe(delta)


## Off its back: from here it's on its own again.
func set_free() -> void:
	rider = null
	airborne = false
	_foe = null
	_breath = 0.0
	_air = maxf(0.0, global_position.y - _ground(global_position))


## LMB from its back: what it does to monsters, where you aim.
func attack(at: Vector3) -> void:
	if _cool > 0.0 or _breath > 0.0:
		return
	_cool = float(data["wait"]) * 0.6
	var powers: Powers = pets.main.powers
	var way := (at - centre()).normalized()
	match kind:
		"dragon":
			look.strike(1.1, true)
			_breath = 0.95
			_next_puff = 0.12
			Sfx.play_at(rider, "flame", -4.0, 0.7)
		"golem":
			look.strike(0.6)
			PowerFx.ring(get_parent(), global_position, data["colour"], 5.0, 0.4)
			Sfx.play_at(rider, "thud", -4.0, 1.0)
			powers.strike(global_position + Vector3(0, 0.6, 0), 5.0, float(data["damage"]), 9.0, "stun")
		_:
			look.strike(0.4)
			var bite := centre() + way * (size() + 1.4)
			PowerFx.burst(get_parent(), bite, data["colour"], 14, 4.0, 0.12, 0.4)
			Sfx.play_at(rider, "throw", -8.0, 0.8)
			powers.strike(bite, 1.9, float(data["damage"]) * 1.3, 8.0, "")
			if kind == "wolf" and _howl <= 0.0:
				_howl = HOWL_EVERY
				PowerFx.ring(get_parent(), global_position, data["colour"], 10.0, 0.7)
				Sfx.play_at(rider, "horn", -14.0, 1.5)
				powers.strike(centre(), 10.0, 4.0, 0.0, "slow")


func live(delta: float) -> void:
	_cool -= delta
	_howl -= delta
	_happy -= delta
	_check_roof(delta)
	var from := global_position.distance_to(you().global_position)
	var level := absf(global_position.y - _air - you().global_position.y)
	_apart = _apart + delta if level > 2.4 and you().is_on_floor() and not _foe and you().driving == null else 0.0
	if _apart > 4.0 or from > (LOST if you().driving == null else LOST * 1.6):
		come_to_you()
		return
	_foe = _find_foe()
	var goal := you().global_position
	var near := float(data["keep"]) * _grow
	if _air > 2.0:  # up there with you: at your side, not on your head
		goal += you().global_basis * Vector3(near, 0, -near * 0.4)
		near = 0.8
	if _foe:
		goal = _foe.global_position
		near = float(data["reach"]) + _foe.size() + size() * 0.5
	var to := goal - global_position
	to.y = 0.0
	var away := to.length()
	_off = away > near + (0.2 if _off or _foe else 1.8)
	var want := 0.0
	var way := to.normalized() if away > 0.05 else -global_basis.z
	var top := float(data["run"]) * (1.0 if you().driving == null else 3.4) * (1.6 if _air > 1.0 else 1.0)
	if _off:
		want = clampf((away - near) * 2.2 + 1.0, 1.2, top)
	elif not _foe and away < near * 0.42 and (you().velocity * Vector3(1, 0, 1)).length() > 0.5:
		way = -way  # you're walking into it: it makes room
		want = 2.5
	speed = lerpf(speed, want, clampf(delta * 6.0, 0.0, 1.0))
	if want == 0.0 and speed < 0.15:
		speed = 0.0
	_fly(delta, want)
	_walk(way, delta)
	_face(way, away, delta)
	if _foe:
		_fight(away <= near + 0.5, delta)
	_pose(delta)
	scale = Vector3.ONE * _grow


func _find_foe() -> Monster:
	var monsters: Monsters = pets.main.foes
	if not monsters.enabled or pets.main.planets.here == Planets.MOON or you().driving:
		return null
	if is_instance_valid(_foe) and not _foe.is_queued_for_deletion() and _foe.health > 0.0 and _foe.global_position.distance_to(you().global_position) < SEES + 6.0:
		return _foe  # it finishes what it started
	return monsters.nearest(you().global_position, SEES)


## How high: the owl whenever it's going somewhere, the dragon when you're up
## in the air, in a car, or far off.
func _fly(delta: float, want: float) -> void:
	var up := 0.0
	if data["flies"] and _roof < 0.5:
		var over: float = you().global_position.y - _ground(you().global_position)
		if you().driving:
			up = 5.0
		elif over > 2.5:
			up = over + 0.5
		elif kind == "owl" and (want > 0.0 or speed > 0.6):
			up = 1.5 if not _foe or _strike_soon() else 0.9
		elif kind == "dragon" and want > 8.0:
			up = 2.5
	elif kind == "owl" and want > 0.0:
		up = 1.0
	_air = lerpf(_air, up, clampf(delta * (2.6 if up > 0.0 else 3.4), 0.0, 1.0))
	if up == 0.0 and _air < 0.04:
		_air = 0.0


func _strike_soon() -> bool:
	return _cool > 0.35


func _walk(way: Vector3, delta: float) -> void:
	var step := way * speed * delta
	if speed > 0.0:
		var chest := global_position + Vector3(0, maxf(0.55, size() * 0.7), 0)
		var free := false
		for turn: float in [0.0, 0.7 * _side, -0.7 * _side, 1.4 * _side, -1.4 * _side]:
			var try := way.rotated(Vector3.UP, turn)
			if _ray(chest, chest + try * (size() * 0.7 + speed * delta + 0.25))["collider"] == null:
				free = true
				if turn != 0.0:
					_side = signf(turn)  # keep going round the same way
				step = try * speed * delta
				break
		if not free:
			step = Vector3.ZERO
		_stuck = _stuck + delta if (not free or global_position.distance_to(you().global_position) > 14.0) and not _foe else maxf(0.0, _stuck - delta)
		if _stuck > 3.0:
			come_to_you()
			return
	else:
		_stuck = 0.0
	var next := global_position + step
	var floor_y := _ground(next)
	if floor_y - (global_position.y - _air) < -3.0 and not data["flies"] and you().global_position.y > floor_y + 3.0:
		next = global_position  # the edge of something high: not over it
		floor_y = global_position.y
	next.y = lerpf(global_position.y, floor_y + _air, clampf(delta * 11.0, 0.0, 1.0))
	global_position = next


func _face(way: Vector3, away: float, delta: float) -> void:
	if speed > 0.3 or _foe or away > float(data["keep"]) + 1.0:
		var flat := way if speed > 0.3 or _foe else (you().global_position - global_position) * Vector3(1, 0, 1)
		if flat.length() > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), clampf(delta * 7.0, 0.0, 1.0))


func _pose(delta: float) -> void:
	_still = 0.0 if speed > 0.3 or _foe else _still + delta
	if _air > 0.25:
		how = "fly"
	elif speed > 0.3:
		how = "go"
	elif _still > SLEEP_AFTER:
		how = "sleep"
	elif _still > SIT_AFTER and kind in ["fox", "wolf"]:
		how = "sit"
	else:
		how = "stand"
	var to := global_basis.inverse() * (you().global_position - global_position)
	var turn := atan2(-to.x, -to.z) if how in ["stand", "sit"] and not _foe else 0.0
	look.animate(delta * (2.2 if _happy > 0.0 and how != "go" else 1.0), how, speed / _grow, turn if absf(turn) < 2.2 else 0.0)


# ---------------------------------------------------------------- monsters

func _fight(close_enough: bool, delta: float) -> void:
	if kind == "dragon":
		_breathe(delta)
	if _howl <= 0.0 and kind == "wolf":
		_howl = HOWL_EVERY
		look.strike(0.9)
		PowerFx.ring(get_parent(), global_position, data["colour"], 10.0, 0.7)
		Sfx.play_at(you(), "horn", -14.0, 1.5)
		for body in _round(global_position, 10.0):
			body.hurt(4.0, Vector3.ZERO, "slow")
	if not close_enough or _cool > 0.0 or _breath > 0.0:
		return
	_cool = data["wait"]
	match kind:
		"dragon":
			look.strike(1.1, true)
			_breath = 0.95
			_next_puff = 0.2
			Sfx.play_at(you(), "flame", -4.0, 0.7)
		"golem":
			look.strike(0.6)
			get_tree().create_timer(0.33, false).timeout.connect(_slam)
		_:
			look.strike(0.4)
			_bite(_foe, float(data["damage"]), "")


func _breathe(delta: float) -> void:
	if _breath <= 0.0:
		return
	_breath -= delta
	_next_puff -= delta
	if _next_puff > 0.0 or rider == null and not is_instance_valid(_foe):
		return
	_next_puff = 0.17
	var from := look.mouth()
	var aim: Vector3 = pets.main.powers.aim(Powers.REACH)["point"] if rider else _foe.centre()
	var fire := PowerBolt.make(pets.main.powers, from, (aim - from).normalized() * (32.0 if rider else 24.0), Color(1.0, 0.5, 0.15), 0.34, "fire", "fire")
	fire.damage = data["damage"]
	fire.radius = 1.8
	fire.push = 2.0
	fire.effect = "burn"


func _slam() -> void:
	if is_queued_for_deletion():
		return
	PowerFx.ring(get_parent(), global_position, data["colour"], 3.4, 0.4)
	PowerFx.burst(get_parent(), global_position + Vector3(0, 0.2, 0), Color(0.6, 0.55, 0.45), 24, 4.0, 0.14)
	Sfx.play_at(you(), "thud", -8.0, 1.3)
	for body in _round(global_position, 3.2):
		_bite(body, float(data["damage"]), "stun")


func _bite(foe: Monster, damage: float, effect: String) -> void:
	var way := (foe.global_position - global_position) * Vector3(1, 0, 1)
	PowerFx.burst(get_parent(), foe.centre(), data["colour"], 10, 4.0, 0.1, 0.4)
	foe.hurt(damage, way.normalized() * 4.0 + Vector3(0, 1.5, 0), effect)
	if foe.health <= 0.0:
		beaten_by_it += 1


func _round(at: Vector3, reach: float) -> Array[Monster]:
	var out: Array[Monster] = []
	for node in get_tree().get_nodes_in_group("monster"):
		var monster := node as Monster
		if not monster.is_queued_for_deletion() and monster.centre().distance_to(at) < reach + monster.size():
			out.append(monster)
	return out
