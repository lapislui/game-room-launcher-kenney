class_name PowerForms
extends RefCounted
## What the extra forms of the powers do, and everything that lasts a while:
## shields, armour, haste, stopped time, gates, shadows. `Powers` does the
## first form of each older power, aiming, hitting and moving.

const SHADOWS := 5
const FALLEN_KEEP := 45.0  # seconds a beaten monster can be raised
const MEMORY := 4.0  # how far back you can go in time
const WEAK := 0.34  # the Devourer eats what's below this share of its health

var p: Powers
var heroes: HeroForms  # the Light Ring and the Sorcerer

var bubble_left := 0.0  # nothing gets through
var armour_left := 0.0
var bless_left := 0.0
var haste_left := 0.0
var regen_left := 0.0
var hidden_left := 0.0
var redirect_left := 0.0
var decoy_left := 0.0
var stop_left := 0.0
var domain_left := 0.0
var domain_at := Vector3.ZERO
var decoy: Node3D
var eaten := ""  # kind of monster
var gates: Array[Node3D] = []
var fallen: Array[Dictionary] = []  # kind, at, left, mark

var _bubble: MeshInstance3D
var _later: Array[Dictionary] = []  # left, call
var _past: Array[Dictionary] = []  # where you were: at, health
var _past_tick := 0.0
var _gate_rest := 0.0
var _turn := 0


func _init(owner_powers: Powers) -> void:
	p = owner_powers
	heroes = HeroForms.new(owner_powers)


# ---------------------------------------------------------------- the buttons

func primary(id: String, from: Vector3, dir: Vector3) -> void:
	var colour := p.colour()
	match id:
		"web_trap":
			_bolt(from, dir * 40.0, 0.12, 6.0, 1.4, 0.0, "web", "web")
			p._sound("throw")
		"web_volt":
			_leap(9.0)
			after(0.18, _punch.bind(35.0, 12.0))
		"suit_heavy":
			_missiles(6)
		"suit_nano":
			var out := from + dir * Powers.REACH
			var hit := p._ray(p.player.head.global_position, out)
			PowerFx.beam(p.root, from, hit["point"], colour, 0.22, 0.4)
			line(from, hit["point"], 0.9, 55.0, 8.0, "")
			p.blast(hit["point"], colour, 1.6)
			p.shake(0.25)
			p._sound("zap")
		"speed_bolt":
			var running := Vector2(p.player.velocity.x, p.player.velocity.z).length()
			_big_bolt(from, 25.0 + minf(running, 24.0) * 2.0)
		"speed_phase":
			_phase(dir)
		"fire_blue":
			var dagger := _bolt(from, dir * 46.0, 0.12, 15.0, 1.3, 3.0, "burn", "fire")
			dagger.boom = false
			p._sound("flame")
		"fire_burst":
			var spot := p.aim(Powers.REACH)["point"] as Vector3
			PowerFx.beam(p.root, p.player.head.global_position + Vector3(0, -0.05, 0) + dir * 0.6, spot, colour, 0.025, 0.3)
			p.blast(spot, colour, 3.6)
			p.strike(spot, 3.6, 42.0, 12.0, "burn")
			p.shake(0.2)
			p._sound("thud")
		"fire_volt":
			p.burst(from, colour, 40, 3.0, 0.06, 0.5)
			after(0.45, func() -> void: _big_bolt(p.hand(), 75.0))
			p._sound("zap")
		"water_ice":
			for side: float in [-0.08, 0.0, 0.08]:
				var spear := _bolt(from, dir.rotated(Vector3.UP, side) * 36.0, 0.11, 13.0, 1.2, 1.0, "ice", "spear")
				spear.fall = 3.0
			p._sound("chime")
		"water_heal":
			p.vitals.heal(35.0)
			regen_left = 8.0
			PowerFx.ring(p.root, p.player.global_position, colour, 2.5)
			p.burst(p.chest(), colour, 30, 3.0)
			p._sound("step_water")
		"water_puppet":
			p._grab(true)
		"earth_sand":
			p.cone(13.0, 0.7, 10.0, 4.0, "stun")
			for k in 3:
				p.burst(from + dir * (2.0 + k * 3.0), colour, 50, 7.0, 0.07, 0.7)
			p._sound("throw")
		"earth_metal":
			for side: float in [-0.05, 0.0, 0.05]:
				var shard := _bolt(from, dir.rotated(Vector3.UP, side) * 48.0, 0.09, 13.0, 1.1, 4.0, "", "shard")
				shard.fall = 3.0
			p._sound("thud")
		"earth_lava":
			var disc := _bolt(from, dir * 30.0, 0.3, 34.0, 2.2, 6.0, "burn", "disc")
			disc.fall = 4.0
			disc.boom = true
			p._sound("flame")
		"air_dome":
			var ball := _bolt(from, dir * 34.0, 0.4, 24.0, 3.5, 18.0, "", "air")
			ball.boom = true
			p._sound("throw")
		"air_free":
			_slash(from, dir, 26.0, 26.0, 0.0)
		"master":
			_turn += 1
			_element(_turn % 4, from, dir)
		"master_full":
			for k in 4:
				_element(k, from, dir.rotated(Vector3.UP, (k - 1.5) * 0.06))
			p.shake(0.15)
		"blink_gate":
			_open_gate()
		"blink_world":
			_open_world_gate()
		"blink_swap":
			_swap()
		"gravity_hole":
			if not p._outdoors():
				return
			var hole := _bolt(from, dir * 22.0, 0.35, 5.0, 1.0, 0.0, "", "hole")
			hole.on_burst = func(at: Vector3) -> void: PowerField.make(p, "hole", at + Vector3(0, 1.2, 0), 8.0, 3.0, colour)
			p._sound("zap")
		"gravity_push":
			PowerFx.ring(p.root, p.player.global_position, colour, 12.0, 0.4)
			p.strike(p.chest(), 12.0, 15.0, 18.0, "")
			p.shake(0.2)
			p._sound("thud")
		"storm_black":
			_big_bolt(from, 65.0)
		"light_sun":
			_sun_ray(p.aim(Powers.REACH)["point"], 45.0)
			p._sound("zap")
		"light_bless":
			bless_left = 12.0
			PowerFx.sigil(p.root, p.player.global_position, colour, 3.0)
			PowerFx.ring(p.root, p.player.global_position, colour, 3.0)
			p.burst(p.chest(), colour, 50, 3.0, 0.08, 1.2)
			p._sound("chime")
			p.changed.emit()
		"time":
			stop_left = 4.0
			PowerFx.sigil(p.root, p.player.global_position, colour, 6.0)
			PowerFx.ring(p.root, p.player.global_position, colour, 30.0, 0.8)
			p._sound("bell")
			p.changed.emit()
		"time_haste":
			haste_left = 10.0
			PowerFx.ring(p.root, p.player.global_position, colour, 3.0)
			p._sound("chime")
			p.changed.emit()
		"nova_star":
			_fallen_star()
		"nova_cut":
			_slash(from, dir, 45.0, 70.0, 0.0)
		"shadow":
			_arise()
		"shadow_lord":
			domain_left = 12.0
			domain_at = p.player.global_position
			PowerField.make(p, "slow", domain_at, 14.0, 12.0, colour)
			PowerFx.ring(p.root, domain_at, colour, 14.0, 0.8)
			p._sound("bell")
		"shield":
			_air_shield()
		"shield_wrath":
			if not p._outdoors():
				return
			p.blast(p.chest(), colour, 7.0, 0.5)
			p.burst(p.chest(), Color(0.15, 0.02, 0.05), 90, 14.0, 0.25, 0.8)
			p.strike(p.chest(), 7.5, 50.0, 10.0, "burn")
			p.shake(0.3)
			p._sound("flame")
		"devour":
			_devour()
		_:
			heroes.primary(id, from, dir)


func secondary(id: String) -> void:
	var colour := p.colour()
	var here := p.player.global_position
	match id:
		"web_trap":
			if p._outdoors():
				var spot := p.aim(35.0)["point"] as Vector3
				PowerFx.beam(p.root, p.hand(), spot, Powers.WEB_COLOUR, 0.03, 0.3)
				PowerField.make(p, "pull", spot, 9.0, 1.2, colour)
				p._sound("throw")
		"web_volt":
			hidden_left = 10.0
			p.burst(p.chest(), Color(0.7, 0.9, 0.8), 40, 2.0, 0.08, 0.8)
			p._sound("click")
			p.changed.emit()
		"suit_heavy":
			if not p._outdoors():
				return
			p.end_mode()
			PowerFx.ring(p.root, here, colour, 9.0)
			p.burst(here, Color(0.6, 0.5, 0.4), 60, 9.0, 0.2)
			p.strike(here + Vector3(0, 0.8, 0), 9.0, 60.0, 14.0, "stun")
			p.shake(0.6)
			p._sound("thud")
		"suit_nano":
			_shield_up(4.0)
		"speed_bolt":
			if p._outdoors():
				PowerField.make(p, "whirl", p._ground_aim(25.0), 6.0, 3.0, colour)
				p._sound("throw")
		"speed_phase":
			_afterimage()
		"fire_burst":
			p.cone(13.0, 0.55, 38.0, 8.0, "burn")
			var mouth: Vector3 = p.player.head.global_position
			var way := p.look()
			for k in 5:  # it rolls out, wider and redder
				after(k * 0.07, func() -> void:
					var at := mouth + way * (2.0 + k * 2.4)
					p.blast(at, Color(1.0, 0.7 - k * 0.12, 0.12), 0.8 + k * 0.55, 0.5)
					p.burst(at, Color(1.0, 0.75 - k * 0.1, 0.2), 40, 4.0 + k * 1.5, 0.25, 0.9))
			p._sound("flame")
		"fire_volt":
			redirect_left = 3.0
			PowerFx.ring(p.root, here, colour, 2.0)
			p._sound("zap")
			p.changed.emit()
		"water_ice":
			PowerFx.ring(p.root, here, colour, 8.0)
			p.burst(here + Vector3(0, 0.5, 0), colour, 70, 9.0)
			p.strike(here + Vector3(0, 1, 0), 8.0, 8.0, 0.0, "ice")
			p._sound("chime")
		"water_heal":
			for k in 8:
				var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8.0)
				PowerFx.beam(p.root, p.chest() + way * 0.8, p.chest() + way.rotated(Vector3.UP, 0.5) * 6.0, colour, 0.08, 0.35)
			p.strike(p.chest(), 6.5, 20.0, 12.0, "wet")
			p._sound("step_water")
		"water_puppet":
			for thing in p.targets_near(here, 14.0):
				if thing.is_in_group("power_target"):
					thing.call("hurt", 4.0, Vector3.ZERO, "hold")
					p.burst(thing.call("centre"), colour, 12, 1.5)
			PowerFx.ring(p.root, here, colour, 14.0)
			p._sound("bell")
		"earth_sand":
			if p._outdoors():
				PowerField.make(p, "sand", p._ground_aim(30.0), 8.0, 5.0, colour)
				p._sound("throw")
		"earth_metal":
			armour_left = 12.0
			p.burst(p.chest(), colour, 40, 2.0, 0.14)
			p._sound("thud")
			p.changed.emit()
		"earth_lava":
			if p._outdoors():
				PowerField.make(p, "lava", p._ground_aim(30.0), 4.5, 7.0, colour)
				p._sound("flame")
		"air_dome":
			_shield_up(4.0)
			p.strike(p.chest(), 5.0, 8.0, 16.0, "")
		"air_free":
			var foe := _foe_ahead(30.0)
			if foe == null:
				p.player.toast("Look at a monster.")
				return
			foe.hurt(0.0, Vector3.ZERO, "hold")
			for k in 5:
				after(0.5 * k, _choke.bind(foe))
			p._sound("throw")
		"master":
			_all_round(9.0, 60.0)
		"master_full":
			if p._outdoors():
				var at := p._ground_aim(40.0)
				PowerField.make(p, "whirl", at, 7.0, 4.0, Color(0.8, 0.95, 0.92))
				PowerField.make(p, "lava", at, 5.0, 4.0, Color(1.0, 0.35, 0.08))
				PowerField.make(p, "storm", at, 7.0, 4.0, Color(0.6, 0.85, 1.0))
				p._sound("bell")
		"blink_gate":
			close_gates()
		"blink_world":
			p.player.travel(Planets.other(p.main.planets.here))
		"blink_swap":
			_behind()
		"gravity_hole":
			if p._outdoors():
				var at := p._ground_aim(35.0)
				PowerFx.ring(p.root, at, colour, 6.0, 0.3)
				p.strike(at + Vector3(0, 1, 0), 6.0, 45.0, 0.0, "stun")
				p.shake(0.4)
				p._sound("thud")
		"gravity_push":
			PowerField.make(p, "pull", p.chest() + p.look() * 3.0, 14.0, 1.0, colour)
			p._sound("zap")
		"storm_black":
			if p._outdoors():
				PowerField.make(p, "storm", p._ground_aim(40.0), 7.0, 5.0, colour)
				p._sound("zap")
		"light_sun":
			var hits := 0
			for foe in _foes_in_view(45.0):
				_sun_ray(foe.call("centre"), 35.0)
				hits += 1
				if hits >= 8:
					break
			if hits == 0:
				p.player.toast("Nothing in sight to aim at.")
			p._sound("zap")
		"light_bless":
			_shield_up(5.0)
		"time":
			_rewind()
		"time_haste":
			if p._outdoors():
				PowerField.make(p, "slow", p._ground_aim(35.0), 8.0, 8.0, colour)
				p._sound("bell")
		"nova_star":
			var foe := _foe_ahead(40.0)
			if foe == null:
				p.player.toast("Look at a monster.")
				return
			PowerFx.burst(p.root, foe.centre(), Color(0.9, 0.05, 0.15), 40, 4.0, 0.14, 0.7, "water")
			foe.hurt(200.0, Vector3.ZERO, "stun")
			p._sound("thud")
		"nova_cut":
			for tilt: float in [-0.6, 0.0, 0.6]:
				_slash(p.hand(), p.look().rotated(Vector3.UP, tilt * 0.25), 45.0, 45.0, tilt)
		"shadow":
			_trade_with_shadow()
		"shadow_lord":
			if p._outdoors():
				PowerField.make(p, "gravity", p._ground_aim(35.0), 7.0, 1.6, colour)
				p._sound("zap")
		"shield":
			_prison(false)
		"shield_wrath":
			_prison(true)
		"devour":
			_use_eaten()
		_:
			heroes.secondary(id)


# ---------------------------------------------------------------- what lasts

func update(delta: float) -> void:
	for k in range(_later.size() - 1, -1, -1):
		_later[k]["left"] -= delta
		if _later[k]["left"] <= 0.0:
			var due: Callable = _later[k]["call"]
			_later.remove_at(k)
			due.call()
	var before := active()
	bubble_left = maxf(0.0, bubble_left - delta)
	armour_left = maxf(0.0, armour_left - delta)
	bless_left = maxf(0.0, bless_left - delta)
	haste_left = maxf(0.0, haste_left - delta)
	hidden_left = maxf(0.0, hidden_left - delta)
	redirect_left = maxf(0.0, redirect_left - delta)
	stop_left = maxf(0.0, stop_left - delta)
	domain_left = maxf(0.0, domain_left - delta)
	decoy_left = maxf(0.0, decoy_left - delta)
	if regen_left > 0.0:
		regen_left = maxf(0.0, regen_left - delta)
		p.vitals.heal(6.0 * delta)
	if decoy_left <= 0.0 and decoy:
		decoy.queue_free()
		decoy = null
	if bubble_left <= 0.0 and _bubble:
		_bubble.queue_free()
		_bubble = null
	if active() != before:
		p.changed.emit()
	p.vitals.guard = guard()
	for k in range(fallen.size() - 1, -1, -1):
		fallen[k]["left"] -= delta
		if fallen[k]["left"] <= 0.0:
			_forget(k)
	_past_tick -= delta
	if _past_tick <= 0.0:
		_past_tick = 0.1
		_past.append({"at": p.player.global_position, "health": p.vitals.health})
		if _past.size() > int(MEMORY * 10.0):
			_past.pop_front()
	_use_gates(delta)


## Does `then` in a moment.
func after(seconds: float, then: Callable) -> void:
	_later.append({"left": seconds, "call": then})


## What's on you right now, for the corner of the screen.
func active() -> String:
	var out: Array[String] = []
	for state: Array in [[bubble_left, "shielded"], [armour_left, "armoured"], [bless_left, "blessed"], [haste_left, "hasted"],
			[hidden_left, "unseen"], [redirect_left, "redirecting"], [stop_left, "time stopped"], [domain_left, "domain"]]:
		if float(state[0]) > 0.0:
			out.append(state[1])
	if p.current == "devour" and not eaten.is_empty():
		out.append("ate a %s" % str(Monster.KINDS[eaten]["name"]).to_lower())
	return ", ".join(out)


## The share of a monster's hit that reaches you.
func guard() -> float:
	if bubble_left > 0.0:
		return 0.0
	var out := 1.0
	if p.current == "shield":
		out *= 0.25
	if p.form_id() == "suit_heavy":
		out *= 0.5
	if armour_left > 0.0:
		out *= 0.33
	if is_instance_valid(p.familiar) and p.familiar.kind == "summon_guard":
		out *= 0.67
	return out


func might() -> float:
	return 1.5 if bless_left > 0.0 else 1.0


func pace() -> float:
	return (1.3 if bless_left > 0.0 else 1.0) * (2.0 if haste_left > 0.0 else 1.0)


## Everything back to normal (knocked out, a save loaded).
func reset() -> void:
	bubble_left = 0.0
	armour_left = 0.0
	bless_left = 0.0
	haste_left = 0.0
	regen_left = 0.0
	hidden_left = 0.0
	redirect_left = 0.0
	decoy_left = 0.0
	stop_left = 0.0
	domain_left = 0.0
	p.big.reset()
	_later.clear()
	_past.clear()
	close_gates()
	while not fallen.is_empty():
		_forget(0)
	for ally in p.get_tree().get_nodes_in_group("shadow_ally"):
		ally.queue_free()


# ---------------------------------------------------------------- hitting

func _bolt(from: Vector3, speed: Vector3, size: float, damage: float, radius: float, push: float, effect: String, shape := "orb") -> PowerBolt:
	var bolt := PowerBolt.make(p, from, speed, p.colour(), size, shape, p.style())
	bolt.damage = damage
	bolt.radius = radius
	bolt.push = push
	bolt.effect = effect
	return bolt


## Hits everything within `width` of a straight line.
func line(from: Vector3, to: Vector3, width: float, damage: float, push: float, effect: String) -> void:
	for thing in p.targets_near((from + to) / 2.0, from.distance_to(to) / 2.0 + width):
		var at: Vector3 = thing.call("centre") if thing.has_method("centre") else thing.global_position
		var size: float = thing.call("size") if thing.has_method("size") else 0.2
		if Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) <= width + size:
			p._hit(thing, from, damage, push, effect)


func _slash(from: Vector3, dir: Vector3, reach: float, damage: float, tilt: float) -> void:
	var out: Vector3 = p._ray(p.player.head.global_position, p.player.head.global_position + dir * reach)["point"]
	var side := dir.cross(Vector3.UP).normalized().rotated(dir, tilt) * 1.6
	for k in 3:  # three crescents, one behind the other
		PowerFx.slash(p.root, from - dir * k * 0.7, out - dir * k * 0.7, side, p.colour(), 0.45 + k * 0.08)
	PowerFx.beam(p.root, out - side, out + side, p.colour(), 0.03, 0.3)
	line(from, out, 1.2, damage, 6.0, "")
	p._sound("throw")


func _big_bolt(from: Vector3, damage: float) -> void:
	var hit := p.aim(Powers.REACH)
	var at: Vector3 = hit["point"]
	for near in p.targets_near(at, 2.5):
		if near.is_in_group("power_target"):
			at = near.call("centre")
			break
	PowerFx.lightning(p.root, from, at, p.colour(), 0.12)
	PowerFx.lightning(p.root, from, at, p.colour().lightened(0.4), 0.04)
	p.blast(at, p.colour(), 2.0)
	p.strike(at, 1.6, damage, 9.0, "stun")
	p.shake(0.25)
	p._sound("zap")


func _punch(damage: float, push: float) -> void:
	p.cone(5.0, 0.4, damage, push, "stun")
	p.burst(p.chest() + p.look() * 1.5, p.colour(), 40, 8.0)
	PowerFx.lightning(p.root, p.hand(), p.hand() + p.look() * 3.0, p.colour())
	p._sound("zap")


func _leap(speed: float) -> void:
	var dir := p.look()
	p.player.velocity += Vector3(dir.x, 0, dir.z) * speed + Vector3(0, 2.0, 0)
	p._coasting = true


func _missiles(count: int) -> void:
	var foes := _foes_in_view(50.0)
	var spot: Vector3 = p.aim(Powers.REACH)["point"]
	for k in count:
		var side := (k - (count - 1) / 2.0) * 0.18
		var from: Vector3 = p.player.head.global_transform * Vector3(side * 2.0, 0.35, -0.4)
		var missile := _bolt(from, ((spot - from).normalized() + Vector3(0, 0.25, 0)).rotated(Vector3.UP, -side).normalized() * 24.0, 0.09, 16.0, 2.0, 5.0, "burn", "missile")
		missile.style = "fire"
		missile.boom = true
		missile.home_on(foes[k % foes.size()] if not foes.is_empty() else null, spot)
	p._sound("flame")


func _sun_ray(at: Vector3, damage: float) -> void:
	var hour: float = p.main.day_night.hour
	var bright := 1.0 if hour > 6.0 and hour < 19.0 else 0.4
	PowerFx.beam(p.root, at + Vector3(2, 30, 1), at, p.colour(), 0.1, 0.35)
	p.burst(at, p.colour(), 16, 4.0)
	p.strike(at, 1.2, damage * bright, 2.0, "burn")


func _element(which: int, from: Vector3, dir: Vector3) -> void:
	var bolt: PowerBolt
	match which:
		0:
			bolt = PowerBolt.make(p, from, dir * 32.0, Color(1.0, 0.45, 0.12), 0.22, "fire", "fire")
			bolt.effect = "burn"
		1:
			bolt = PowerBolt.make(p, from, dir * 34.0, Color(0.7, 0.92, 1.0), 0.14, "spear", "ice")
			bolt.effect = "ice"
		2:
			bolt = PowerBolt.make(p, from, dir * 30.0, Color(0.6, 0.48, 0.34), 0.38, "rock", "rock")
		_:
			bolt = PowerBolt.make(p, from, dir * 36.0, Color(0.85, 0.97, 0.95), 0.3, "air", "air")
			bolt.effect = "wet"
	bolt.damage = 22.0
	bolt.radius = 2.4
	bolt.push = 14.0 if which == 3 else 5.0
	bolt.boom = true
	p._sound(["flame", "chime", "thud", "throw"][which])


func _all_round(radius: float, damage: float) -> void:
	if not p._outdoors():
		return
	var shades := [Color(1.0, 0.45, 0.12), Color(0.3, 0.65, 1.0), Color(0.6, 0.48, 0.34), Color(0.85, 0.97, 0.95)]
	for k in 4:
		PowerFx.ring(p.root, p.player.global_position + Vector3(0, k * 0.5, 0), shades[k], radius - k, 0.4 + k * 0.1)
	p.strike(p.chest(), radius, damage, 14.0, "burn")
	p.shake(0.5)
	p._sound("thud")


func _foes_in_view(reach: float) -> Array[Node3D]:
	var from: Vector3 = p.player.head.global_position
	var out: Array[Node3D] = []
	for thing in p.targets_near(from, reach):
		if not thing.is_in_group("power_target"):
			continue
		var to: Vector3 = (thing.call("centre") as Vector3) - from
		if to.normalized().dot(p.look()) > 0.6:
			out.append(thing)
	return out


## The monster under the crosshair, or the nearest one to it.
func _foe_ahead(reach: float) -> Monster:
	var from: Vector3 = p.player.head.global_position
	var best: Monster = null
	var best_dot := 0.93
	for node in p.get_tree().get_nodes_in_group("monster"):
		var foe := node as Monster
		var to := foe.centre() - from
		var dot: float = to.normalized().dot(p.look())
		if foe.health > 0.0 and to.length() < reach and dot > best_dot:
			best = foe
			best_dot = dot
	return best


func _choke(foe_ref: Variant) -> void:
	if not is_instance_valid(foe_ref):
		return
	var foe := foe_ref as Monster
	p.burst(foe.centre(), p.colour(), 14, -3.0, 0.08, 0.4)
	foe.hurt(14.0 * might(), Vector3.ZERO, "hold")


func _fallen_star() -> void:
	if not p._outdoors():
		return
	var at := p._ground_aim(Powers.REACH)
	var colour := p.colour()
	PowerFx.sigil(p.root, at, colour, 7.0, 1.6)
	PowerFx.ring(p.root, at, colour, 7.0, 0.9)
	p._sound("bell")
	after(0.9, func() -> void:
		PowerFx.beam(p.root, at + Vector3(0, 80, 0), at, colour, 3.0, 0.9)
		PowerFx.beam(p.root, at + Vector3(0, 80, 0), at, Color.WHITE, 1.2, 0.6)
		PowerFx.ring(p.root, at, Color.WHITE, 12.0, 0.6)
		p.strike(at + Vector3(0, 1, 0), 7.0, 190.0, 6.0, "stun")
		p.shake(0.8)
		p._sound("thud"))


# ---------------------------------------------------------------- guarding

func _shield_up(seconds: float) -> void:
	bubble_left = seconds
	if _bubble:
		_bubble.queue_free()
	_bubble = PowerFx.plain(PowerBolt._ball(1.25), PowerFx.shader(PowerFx.SHELL, {"colour": p.colour(), "body": 0.04, "rim": 0.8, "cells": 0.5}))
	_bubble.position.y = 1.0
	p.player.add_child(_bubble)
	PowerFx.ring(p.root, p.player.global_position, p.colour(), 2.0)
	p._sound("chime")
	p.changed.emit()


## A shield hanging in the air: cover, or a step.
func _air_shield() -> void:
	if not p._outdoors():
		return
	var dir := p.look()
	var at: Vector3 = p.player.head.global_position + dir * 3.5
	var flat := absf(dir.y) > 0.75  # looking up or down: lying flat, to stand on
	var turn := Basis() if flat else Basis.looking_at(Vector3(dir.x, 0, dir.z).normalized())
	var size := Vector3(2.2, 0.15, 2.2) if flat else Vector3(2.2, 2.2, 0.15)
	if flat and dir.y < 0.0:
		at = p.player.global_position + Vector3(0, -0.12, 0)
	elif not p._clear_for(at, size, turn):
		p.player.toast("Something's in the way of a shield there.")
		return
	var plate := PowerBlock.make(p.root, Transform3D(turn, at), size, PowerFx.glow(p.colour(), 0.0))
	plate.style = "spark"
	plate.shade = p.colour()
	var face := Node3D.new()  # a six-sided plate over the solid square
	face.scale = Vector3(1.25, 0.12, 1.25)
	if not flat:
		face.rotation.x = PI / 2.0
	face.add_child(PowerFx.plain(PowerShapes.plate(), PowerFx.shader(PowerFx.SHELL, {"colour": p.colour(), "body": 0.3, "rim": 0.3})))
	face.add_child(PowerFx.plain(PowerShapes.plate_rim(), PowerFx.glow(p.colour().lightened(0.35))))
	plate.add_child(face)
	p._sound("chime")


func _prison(spikes: bool) -> void:
	var foe := _foe_ahead(30.0)
	if foe == null:
		p.player.toast("Look at a monster.")
		return
	foe.hurt(5.0, Vector3.ZERO, "cage")
	PowerFx.ring(p.root, foe.global_position, p.colour(), foe.size() * 2.5)
	p._sound("door_close")
	if spikes:
		after(0.8, func() -> void:
			if is_instance_valid(foe):
				for k in 6:
					var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 6.0) * foe.size() * 2.5
					_spike(foe.centre() + way, foe.centre())
				foe.hurt(130.0 * might(), Vector3.ZERO, "")
				p._sound("thud"))


func _spike(from: Vector3, to: Vector3) -> void:
	var out := PowerFx.plain(PowerShapes.spear(), Build.material(Color(0.22, 0.0, 0.04), 0.3, 0.5))
	p.root.add_child(out)
	out.look_at_from_position(from, to)
	out.scale = Vector3.ONE * maxf(0.5, from.distance_to(to) * 0.45)
	var tween := out.create_tween()
	tween.tween_property(out, "global_position", from.lerp(to, 0.5), 0.12)
	tween.tween_interval(0.4)
	tween.tween_callback(out.queue_free)


## A shot that reaches you while you're redirecting goes back. True if it did.
func send_back(bolt: PowerBolt) -> bool:
	if redirect_left <= 0.0:
		return false
	bolt.from_monster = false
	bolt.velocity = p.look() * 30.0
	bolt.global_position = p.hand()
	bolt.damage *= 4.0
	bolt.effect = "stun"
	p._sound("zap")
	return true


# ---------------------------------------------------------------- getting about

## Through a wall: the nearest place past it with room for you.
func _phase(dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var here := p.player.global_position
	var crossed := false
	for step in range(1, 33):
		var spot := here + flat * step * 0.5
		if not p.main.is_indoors(spot):
			spot.y = maxf(spot.y, p.main.world.island.height_at(spot.x, spot.z) + 0.1)
		var free: bool = p.player._room_for_body(p.player.BODY_HEIGHT, spot)
		if not free:
			crossed = true
		elif (crossed or step == 12) and Vector2(spot.x, spot.z).distance_to(p.main.world.middle) < p.main.world.edge:
			line(here + Vector3(0, 1, 0), spot + Vector3(0, 1, 0), 0.8, 25.0, 4.0, "stun")
			p._blink_to(spot)
			return
	p.player.toast("Too thick to get through.")


func _afterimage() -> void:
	if decoy:
		decoy.queue_free()
	decoy = Node3D.new()
	var skin := PowerFx.glow(p.colour(), 0.4)
	decoy.add_child(Build.cylinder_mesh(0.22, 1.3, skin, Vector3(0, 0.75, 0)))
	decoy.add_child(Build.sphere_mesh(0.17, skin, Vector3(0, 1.6, 0)))
	Placeable.apply_layer(decoy, PowerFx.LAYERS)
	p.root.add_child(decoy)
	decoy.global_position = p.player.global_position
	decoy_left = 8.0
	p._sound("throw")


## A gate to the other planet, where you look. One at a time.
func _open_world_gate() -> void:
	var at := p._ground_aim(12.0)
	var back := p.player.global_position - at
	back.y = 0.0
	at += back.normalized()  # clear of a wall you're looking at
	back -= back.normalized()
	if back.length() < 2.0:  # you'd be standing in it
		at = p.player.global_position + Vector3(p.look().x, 0, p.look().z).normalized() * 2.2
		back = p.player.global_position - at
	if not p.player._room_for_body(p.player.BODY_HEIGHT, at + Vector3(0, 0.1, 0)):
		p.player.toast("No room for a gate there.")
		return
	for node in p.root.get_children():
		if node is WorldGate:
			node.queue_free()
	var gate := WorldGate.make(Planets.other(p.main.planets.here), p.player)
	p.root.add_child(gate)
	gate.global_position = at
	gate.rotation.y = atan2(back.x, back.z)
	PowerFx.ring(p.root, at, p.colour(), 2.5, 0.4)
	p._sound("chime")


func _open_gate() -> void:
	var at := p._ground_aim(Powers.REACH)
	var back := p.player.global_position - at
	back.y = 0.0
	at += back.normalized() * 0.8
	if not p.main.is_indoors(at):
		at.y = maxf(at.y, p.main.world.island.height_at(at.x, at.z))
	if not p.player._room_for_body(p.player.BODY_HEIGHT, at + Vector3(0, 0.1, 0)):
		p.player.toast("No room for a gate there.")
		return
	if gates.size() >= 2:
		(gates.pop_front() as Node3D).queue_free()
	var gate := Node3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.95
	mesh.outer_radius = 1.1
	mesh.material = PowerFx.glow(p.colour() if gates.is_empty() else Color(1.0, 0.6, 0.25))
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.rotation.x = PI / 2.0
	ring.position.y = 1.15
	gate.add_child(ring)
	var film := Build.cylinder_mesh(0.95, 0.02, PowerFx.glow(Color(0.5, 0.7, 1.0), 0.3), Vector3(0, 1.15, 0))
	film.rotation.x = PI / 2.0
	gate.add_child(film)
	var swirl := PowerFx.picture("twirl_03", Color(0.7, 0.85, 1.0), 2.1)
	swirl.position = Vector3(0, 1.15, 0.03)
	gate.add_child(swirl)
	Placeable.apply_layer(gate, PowerFx.LAYERS)
	p.root.add_child(gate)
	gate.global_position = at
	gate.rotation.y = atan2(back.x, back.z)
	gates.append(gate)
	_gate_rest = 0.5
	p._sound("zap")


func close_gates() -> void:
	for gate in gates:
		gate.queue_free()
	gates.clear()


func _use_gates(delta: float) -> void:
	var here := p.player.global_position
	var inside := -1
	for k in gates.size():
		if gates[k].global_position.distance_to(here) < 1.0:
			inside = k
	_gate_rest = maxf(0.0, _gate_rest - delta)
	if inside < 0 or gates.size() < 2:
		return
	if _gate_rest > 0.0:
		_gate_rest = 0.3  # step out of it before it takes you again
		return
	if p.player.driving or p.player.seated_on:
		return
	var out := gates[1 - inside].global_position + Vector3(0, 0.1, 0)
	if p.player._room_for_body(p.player.BODY_HEIGHT, out):
		_gate_rest = 0.3
		p.player.global_position = out
		p.burst(p.chest(), Color(0.5, 0.7, 1.0), 30, 4.0)
		p._sound("zap")


func _swap() -> void:
	var thing: Node3D = _foe_ahead(45.0)
	if thing == null:
		var body := p.aim(45.0)["collider"] as Pickable
		if body and p._may_move(body):
			thing = body
	if thing == null:
		p.player.toast("Look at a monster or a loose thing.")
		return
	var there := thing.global_position + Vector3(0, 0.1, 0)
	var here := p.player.global_position
	thing.global_position = here + Vector3(0, 0.3, 0)
	p._blink_to(there, [(thing as PhysicsBody3D).get_rid()])  # it's on its way out of there
	if p.player.global_position.distance_to(there) > 0.5:
		thing.global_position = there  # no room for you: nothing happened


func _behind() -> void:
	var foe := _foe_ahead(45.0)
	if foe == null:
		p.player.toast("Look at a monster.")
		return
	var away := foe.global_position - p.player.global_position
	away.y = 0.0
	var spot := foe.global_position + away.normalized() * (foe.size() + 1.2)
	spot.y = maxf(spot.y if not Monster.flies(foe.kind) else 0.0, p.main.world.island.height_at(spot.x, spot.z) + 0.1)
	p._blink_to(spot)
	if p.player.global_position.distance_to(spot) < 0.5:
		p.player.rotation.y += PI
	foe.hurt(60.0 * might(), -away.normalized() * 6.0, "stun")


func _rewind() -> void:
	if _past.is_empty():
		return
	var then: Dictionary = _past[0]
	if not p.player._room_for_body(p.player.BODY_HEIGHT, then["at"]):
		p.player.toast("Something's standing there now.")
		return
	p.end_mode()
	p._blink_to(then["at"])
	p.vitals.heal(maxf(0.0, float(then["health"]) - p.vitals.health))
	_past.clear()


# ---------------------------------------------------------------- shadows and eating

## A monster fell: its shadow stays a while.
func monster_fell(kind: String, at: Vector3) -> void:
	if fallen.size() >= 8:
		_forget(0)
	var mark := PowerFx.particles(Color(0.35, 0.2, 0.8), 10, 0.5, 0.1, 1.2, "smoke")
	mark.gravity = Vector3(0, 1.0, 0)
	p.root.add_child(mark)
	mark.global_position = at + Vector3(0, 0.2, 0)
	fallen.append({"kind": kind, "at": at, "left": FALLEN_KEEP, "mark": mark})


func _forget(index: int) -> void:
	(fallen[index]["mark"] as Node).queue_free()
	fallen.remove_at(index)


func shadows() -> Array[ShadowAlly]:
	var out: Array[ShadowAlly] = []
	for node in p.get_tree().get_nodes_in_group("shadow_ally"):
		if not node.is_queued_for_deletion() and (node as ShadowAlly).left == INF:  # not a Legion's
			out.append(node as ShadowAlly)
	return out


func _arise() -> void:
	var raised := 0
	for k in range(fallen.size() - 1, -1, -1):
		if shadows().size() >= SHADOWS:
			break
		var at: Vector3 = fallen[k]["at"]
		if at.distance_to(p.player.global_position) > 35.0:
			continue
		var ally := ShadowAlly.new()
		ally.powers = p
		ally.kind = fallen[k]["kind"]
		p.root.add_child(ally)
		ally.global_position = at
		PowerFx.ring(p.root, at, p.colour(), 2.0)
		p.burst(at, Color(0.2, 0.1, 0.5), 40, 5.0, 0.16, 0.9)
		_forget(k)
		raised += 1
	if raised > 0:
		p._sound("bell")
	elif shadows().size() >= SHADOWS:
		p.player.toast("Five shadows is your limit.")
	else:
		p.player.toast("No fallen monsters near. Beat one first.")


func _trade_with_shadow() -> void:
	var best: ShadowAlly = null
	var best_dot := -2.0
	for ally in shadows():
		var dot: float = (ally.global_position - p.player.head.global_position).normalized().dot(p.look())
		if dot > best_dot:
			best = ally
			best_dot = dot
	if best == null:
		p.player.toast("No shadows to swap with.")
		return
	var here := p.player.global_position
	var there := best.global_position
	there.y = p.main.world.island.height_at(there.x, there.z) + 0.1
	p._blink_to(there)
	if p.player.global_position.distance_to(there) < 0.5:
		best.global_position = here


func _devour() -> void:
	var foe := _foe_ahead(7.0)
	p.burst(p.hand() + p.look() * 1.5, Color(0.1, 0.25, 0.45), 40, 5.0, 0.16, 0.5)
	p._sound("step_water")
	if foe == null:
		p.cone(5.0, 0.6, 14.0, 2.0, "")
		return
	if foe.moves == "slime" or foe.health <= foe.full * WEAK:
		eaten = foe.moves
		p.vitals.heal(30.0)
		p.player.toast("You ate a %s. {use_held} does what it did." % str(Monster.KINDS[foe.kind]["name"]).to_lower())
		foe.hurt(99999.0, Vector3.ZERO, "")
		p.changed.emit()
	else:
		foe.hurt(18.0 * might(), Vector3.ZERO, "")


func _use_eaten() -> void:
	var from := p.hand()
	match eaten:
		"":
			p.player.toast("Eat a monster first.")
		"slime":  # acid
			p.cone(9.0, 0.7, 28.0, 3.0, "wet")
			p.burst(from + p.look() * 3.0, Monster.KINDS["slime"]["colour"], 70, 8.0, 0.14)
			p._sound("step_water")
		"bat":  # a scream
			p.cone(14.0, 0.5, 14.0, 12.0, "stun")
			PowerFx.ring(p.root, p.player.global_position, Monster.KINDS["bat"]["colour"], 8.0)
			p._sound("zap")
		"wisp":  # its sparks, and they follow
			var foes := _foes_in_view(40.0)
			for k in 3:
				var spark := _bolt(from, p.look().rotated(Vector3.UP, (k - 1) * 0.3) * 22.0, 0.14, 22.0, 1.4, 3.0, "stun")
				spark.home_on(foes[k % foes.size()] if not foes.is_empty() else null, p.aim(Powers.REACH)["point"])
			p._sound("zap")
		_:  # golem, king: the slam
			if not p._outdoors():
				return
			var big := eaten == "king"
			PowerFx.ring(p.root, p.player.global_position, p.colour(), 12.0 if big else 8.0)
			p.strike(p.chest(), 12.0 if big else 8.0, 110.0 if big else 55.0, 14.0, "stun")
			p.shake(0.6)
			p._sound("thud")
