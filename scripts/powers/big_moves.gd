class_name BigMoves
extends RefCounted
## The big move of each power (T, or D-pad down): one for every power, whatever
## its form, with a wait before you can do it again. `PowerBook.BIG` has the
## names and the waits; the function called after the power does the work and
## says whether anything happened. If nothing did, there's no wait.

const NAMES_OF_LEGION := ["golem", "golem", "slime", "slime", "bat", "bat", "wisp", "king"]

var p: Powers
var waits := {}  # power id -> seconds left


func _init(owner_powers: Powers) -> void:
	p = owner_powers


func left(id: String) -> float:
	return waits.get(id, 0.0)


func reset() -> void:
	waits.clear()


func update(delta: float) -> void:
	if frozen():
		return
	for id: String in waits.keys():
		var before := left(id)
		waits[id] = before - delta
		if before - delta <= 0.0:
			waits.erase(id)
			if id == p.current:
				p._sound("chime")
		if id == p.current and ceili(before) != ceili(before - delta):
			p.changed.emit()  # the number in the corner


## True if it went off.
func use() -> bool:
	var id := p.current
	var move: Dictionary = PowerBook.BIG[id]
	if left(id) > 0.0:
		p.player.toast("%s: ready in %d s" % [move["name"], ceili(left(id))])
		return false
	if not p._outdoors() or not bool(call("_" + id)):
		return false
	waits[id] = float(move["wait"])
	p.forms.hidden_left = 0.0
	p.player.body_look.act(move["cast"])
	p.changed.emit()
	return true


# ---------------------------------------------------------------- finding things

func frozen() -> bool:
	return (p.main.monsters as Monsters).frozen


func floor_at(at: Vector3) -> float:
	return maxf((p.main.monsters as Monsters).ground(at), Island.SEA_LEVEL)


## Living monsters and training dummies near a point.
func foes(at: Vector3, radius: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for thing in p.targets_near(at, radius):
		if thing.is_in_group("power_target") and not (thing is Monster and (thing as Monster).health <= 0.0):
			out.append(thing)
	return out


## The nearest monster, or a training dummy if there's none.
func prey(at: Vector3, reach: float) -> Node3D:
	var monster := (p.main.monsters as Monsters).nearest(at, reach)
	if monster:
		return monster
	var best: Node3D = null
	for thing in foes(at, reach):
		if best == null or thing.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = thing
	return best


## Things may be gone by the time something lands, so keep their ids.
static func _ids(things: Array[Node3D]) -> Array[int]:
	var out: Array[int] = []
	for thing in things:
		out.append(thing.get_instance_id())
	return out


static func _still_there(ids: Array[int]) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for id in ids:
		var thing := instance_from_id(id) as Node3D
		if thing and not thing.is_queued_for_deletion() and not (thing is Monster and (thing as Monster).health <= 0.0):
			out.append(thing)
	return out


func _hurt(thing: Node3D, damage: float, push := Vector3.ZERO, effect := "") -> void:
	thing.call("hurt", damage * p.forms.might(), push, effect)


func _none() -> bool:
	p.player.toast("No monsters there.")
	return false


func _ahead() -> Vector3:
	var dir := p.look()
	dir.y = 0.0
	return dir.normalized() if dir.length() > 0.01 else -p.player.global_basis.z


# ---------------------------------------------------------------- hero

## Everything there is reeled into one bundle and hung up.
func _web() -> bool:
	var at := p._ground_aim(40.0) + Vector3(0, 2.4, 0)
	var ids := _ids(foes(at, 12.0))
	PowerFx.beam(p.root, p.hand(), at, Powers.WEB_COLOUR, 0.05, 0.4)
	var bundle := BigThing.make(p, at, 7.0, func(thing: BigThing, delta: float) -> void:
		var caught := _still_there(ids)
		var strands := thing.age < 1.1 and thing.beat(0.12)
		for foe in caught:
			var centre: Vector3 = foe.call("centre")
			foe.call("carry", ((at - centre) * 6.0).limit_length(15.0), 0.15)
			if strands:
				PowerFx.beam(p.root, at, centre, Powers.WEB_COLOUR, 0.03, 0.16)
		(thing.get_child(0) as Node3D).scale = Vector3.ONE * lerpf(0.2, 1.0, smoothstep(0.5, 1.3, thing.age))
		(thing.get_child(0) as Node3D).rotation.y += delta * maxf(0.0, 9.0 - thing.age * 7.0)
		if thing.age >= 1.1 and not thing.state.has("shut"):
			thing.state["shut"] = true
			for foe in caught:
				_hurt(foe, 70.0, Vector3.ZERO, "web")
			p.shake(0.3)
			p._sound("thud"), func(thing: BigThing) -> void:
		PowerFx.burst(p.root, thing.global_position, Powers.WEB_COLOUR, 30, 5.0))
	var ball := Node3D.new()
	bundle.add_child(ball)
	ball.add_child(PowerFx.plain(PowerBolt._ball(1.9), PowerFx.glow(Color(0.93, 0.95, 1.0), 0.22)))
	for k in 6:
		var net := PowerFx.plain(PowerShapes.web(), PowerFx.glow(Color(0.96, 0.97, 1.0), 0.95))
		net.rotation = Vector3(k * 0.7, k * TAU / 6.0, 0)
		net.position = net.basis.z * 1.45
		net.scale = Vector3.ONE * 1.75
		ball.add_child(net)
	for k in 5:  # what it hangs by
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 5.0) * 6.0
		var foot := Vector3(at.x + way.x, floor_at(at + way), at.z + way.z)
		PowerFx.rod(bundle, at, foot, Color(0.93, 0.95, 1.0), 0.03)
	p._sound("throw")
	return true


## A beam from orbit that follows where you look.
func _suit() -> bool:
	var at := p._ground_aim(Powers.REACH)
	var beam := BigThing.make(p, at, 4.5, func(thing: BigThing, delta: float) -> void:
		if p.ready_to_use():
			thing.global_position = thing.global_position.move_toward(p._ground_aim(Powers.REACH), 16.0 * delta)
		var here := thing.global_position
		thing.scale = Vector3.ONE * minf(1.0, minf(thing.age * 3.0, (thing.life - thing.age) * 4.0) + 0.05)
		if thing.beat(0.25):
			p.strike(here + Vector3(0, 1, 0), 3.4, 24.0, 2.0, "burn")
			PowerFx.burst(p.root, here + Vector3(0, 0.3, 0), Color(1.0, 0.7, 0.35), 14, 9.0, 0.13, 0.6, "fire")
			PowerFx.ring(p.root, here, Color(0.45, 0.85, 1.0), 4.5, 0.4)
			p.shake(0.1)
			p._sound("zap"))
	for size: Array in [[1.5, Color(0.45, 0.85, 1.0)], [0.6, Color(0.9, 0.98, 1.0)]]:
		beam.add_child(PowerFx.plain(PowerShapes.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 45, 0), Vector3(0, 90, 0)]), size[0], [1.0, 1.0, 1.0]),
			PowerFx.shader(PowerFx.BEAM, {"colour": size[1], "heat": 1.0})))
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 0.85, 1.0)
	light.light_energy = 3.0
	light.omni_range = 12.0
	light.light_cull_mask = PowerFx.LAYERS
	light.position.y = 2.0
	beam.add_child(light)
	return true


## A lap round every monster near you, before the first one falls.
func _speed() -> bool:
	var found := foes(p.player.global_position, 32.0)
	if found.is_empty():
		return _none()
	var here := p.player.global_position
	found.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(here) < b.global_position.distance_to(here))
	var ids := _ids(found.slice(0, 12))
	var trail := {"at": p.chest() + _ahead() * 2.0 - Vector3(0, 0.6, 0)}  # not out of your face
	for k in ids.size():
		p.forms.after(0.1 + k * 0.07, func() -> void:
			for foe in _still_there([ids[k]]):
				var to: Vector3 = foe.call("centre")
				var from: Vector3 = trail["at"]
				_streak(from, to)
				trail["at"] = to
				PowerFx.burst(p.root, to, p.colour(), 18, 7.0, 0.12, 0.5, "electric")
				_hurt(foe, 95.0, (to - from).normalized() * 9.0 + Vector3(0, 3, 0), "stun")
				p.shake(0.12)
				p._sound("zap"))
	p.forms.after(0.15 + ids.size() * 0.07, func() -> void:
		_streak(trail["at"], p.chest() + _ahead() * 2.0 - Vector3(0, 0.6, 0))
		PowerFx.ring(p.root, p.player.global_position, p.colour(), 4.0)
		p._sound("thud"))
	return true


func _streak(from: Vector3, to: Vector3) -> void:
	for k in 3:
		var off := Vector3(0, (k - 1) * 0.35, 0)
		PowerFx.beam(p.root, from + off, to + off, p.colour() if k != 1 else Color(1.0, 0.97, 0.8), 0.07, 0.5 + k * 0.1)
	PowerFx.lightning(p.root, from, to, p.colour(), 0.05)


func _ring() -> bool:
	return p.forms.heroes.train()


func _sorcerer() -> bool:
	return p.forms.heroes.ring_of_circles()


# ---------------------------------------------------------------- bending

func _fire() -> bool:
	var dragon := PowerDragon.new()
	dragon.big = self
	dragon.velocity = p.look() * PowerDragon.SPEED
	dragon.position = p.hand() + p.look() * 1.5
	p.root.add_child(dragon)
	PowerFx.blast(p.root, dragon.position, Color(1.0, 0.45, 0.12), 1.6, 0.4, "fire")
	p.shake(0.3)
	p._sound("flame")
	return true


## A wave as wide as a road that takes everything along with it.
func _water() -> bool:
	var dir := _ahead()
	var from := p.player.global_position + dir * 3.0
	from.y = floor_at(from)
	var wave := BigThing.make(p, from, 2.8, func(thing: BigThing, delta: float) -> void:
		var at := thing.global_position + dir * 14.0 * delta
		if p.main.is_indoors(at + dir * 2.0):
			thing.age = thing.life  # breaks on the house
			return
		at.y = lerpf(at.y, floor_at(at), minf(1.0, delta * 8.0))
		thing.global_position = at
		var tall := smoothstep(0.0, 0.35, thing.age) * smoothstep(thing.life, thing.life - 0.5, thing.age)
		(thing.get_child(0) as Node3D).scale = Vector3(1.0, maxf(0.05, tall), 1.0)
		for body in p.targets_near(at, 9.5):
			var spot := thing.global_transform.affine_inverse() * body.global_position
			if absf(spot.x) > 8.0 or spot.z < -3.0 or spot.z > 3.0:
				continue
			if body is Pickable:
				(body as Pickable).sleeping = false
				(body as Pickable).linear_velocity = dir * 13.0 + Vector3(0, 2, 0)
				continue
			body.call("carry", dir * 15.0 + Vector3(0, 1.5, 0), 0.15)
			if not thing.state.has(body.get_instance_id()):
				thing.state[body.get_instance_id()] = true
				_hurt(body, 75.0, Vector3.ZERO, "wet")
				p.shake(0.15), func(thing: BigThing) -> void:
		for k in 5:
			PowerFx.burst(p.root, thing.global_transform * Vector3((k - 2) * 3.0, 0.8, 0), Color(0.6, 0.82, 1.0), 16, 6.0, 0.2, 0.8, "water")
		p.strike(thing.global_position + Vector3(0, 1, 0), 7.0, 25.0, 6.0, "stun")
		p._sound("step_water"))
	wave.global_basis = Basis.looking_at(dir)
	var water := Build.material(Color(0.16, 0.45, 0.85, 0.86), 0.08)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	water.emission_enabled = true
	water.emission = Color(0.05, 0.2, 0.4)
	var look := PowerFx.plain(PowerShapes.wave(), water)
	look.scale.y = 0.05
	wave.add_child(look)
	var white := PowerFx.plain(PowerShapes.wave_crest(), Build.material(Color(0.94, 0.98, 1.0), 0.9))
	look.add_child(white)
	var foam := PowerFx.particles(Color(0.92, 0.97, 1.0), 70, 2.5, 0.13, 0.7, "sand")
	foam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	foam.emission_box_extents = Vector3(7.0, 0.25, 0.4)
	foam.position = Vector3(0, 3.5, -1.5)
	foam.gravity = Vector3(0, -6, 0)
	wave.add_child(foam)
	p.shake(0.4)
	p._sound("step_water")
	return true


func _earth() -> bool:
	var at := p._ground_aim(12.0)
	var giant := StoneGiant.new()
	giant.big = self
	giant.position = at
	giant.rotation.y = p.player.rotation.y
	p.root.add_child(giant)
	PowerFx.blast(p.root, at, Color(0.5, 0.45, 0.4), 3.5, 0.6, "rock")
	PowerFx.ring(p.root, at, p.colour(), 7.0)
	p.shake(0.6)
	p._sound("thud")
	return true


## You're the eye of it.
func _air() -> bool:
	var storm := BigThing.make(p, p.player.global_position, 6.0, func(thing: BigThing, delta: float) -> void:
		var you := p.player.global_position
		thing.global_position = you
		thing.rotation.y += delta * 5.0
		thing.scale = Vector3.ONE * maxf(0.05, smoothstep(0.0, 0.6, thing.age) * smoothstep(thing.life, thing.life - 0.3, thing.age))
		var hit := thing.beat(0.5)
		for body in p.targets_near(you, 15.0):
			var out := body.global_position - you
			out.y = 0.0
			var away := maxf(out.length(), 0.1)
			var round_you := Vector3.UP.cross(out / away) * 13.0 + out / away * (9.0 - away) * 2.5
			round_you.y = clampf((you.y + 3.5 - body.global_position.y) * 2.0, -2.0, 5.0)
			if body is Pickable:
				(body as Pickable).sleeping = false
				(body as Pickable).linear_velocity = (body as Pickable).linear_velocity.lerp(round_you, 0.2)
				continue
			body.call("carry", round_you, 0.15)
			if hit:
				_hurt(body, 15.0)
		for node in p.root.get_children():  # shots blow away
			var shot := node as PowerBolt
			if shot and shot.from_monster and shot.global_position.distance_to(you) < 9.0:
				shot.velocity = (shot.global_position - you).normalized() * 20.0
		if hit:
			p._sound("throw"), func(thing: BigThing) -> void:
		for body in foes(thing.global_position, 15.0):
			var out := body.global_position - thing.global_position
			out.y = 0.0
			_hurt(body, 45.0, out.normalized() * 20.0 + Vector3(0, 7, 0), "stun")
		PowerFx.ring(p.root, thing.global_position, p.colour(), 16.0, 0.6)
		p.shake(0.3))
	for k in 2:
		storm.add_child(PowerFx.plain(PowerShapes.funnel(8.0 + k * 1.5, 10.5 + k * 1.5, 9.0 - k * 2.0), PowerFx.shader(PowerFx.WHIRL, {"colour": Color(0.86, 0.96, 0.95), "thick": 0.6})))
	var dust := PowerFx.particles(Color(0.85, 0.9, 0.85), 50, 1.0, 0.14, 1.2, "air")
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = 9.5
	dust.emission_ring_inner_radius = 7.5
	dust.emission_ring_height = 1.0
	dust.gravity = Vector3(0, 5, 0)
	storm.add_child(dust)
	return true


## All four, wound together over one spot, then let go.
func _master() -> bool:
	const SHADES := [Color(1.0, 0.45, 0.12), Color(0.3, 0.65, 1.0), Color(0.62, 0.48, 0.32), Color(0.85, 0.97, 0.95)]
	const MADE_OF := ["fire", "water", "rock", "air"]
	var at := p._ground_aim(50.0)
	PowerFx.sigil(p.root, at, p.colour(), 10.0, 1.8)
	var knot := BigThing.make(p, at, 1.4, func(thing: BigThing, delta: float) -> void:
		var share := thing.age / thing.life
		for k in 4:
			var orb := thing.get_child(k) as Node3D
			orb.position = Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 4.0 + share * share * 14.0) * 9.0 * (1.0 - share * share) + Vector3(0, 9.0 - 8.0 * share * share, 0)
			orb.rotation.x += delta * 7.0
		for foe in foes(at, 10.0):
			foe.call("carry", (at + Vector3(0, 1.5, 0) - foe.global_position).limit_length(5.0), 0.1), func(_thing: BigThing) -> void:
		for k in 4:
			PowerFx.blast(p.root, at + Vector3(0, 0.6 + k * 0.5, 0), SHADES[k], 9.0 - k * 1.3, 0.5 + k * 0.1, MADE_OF[k])
			PowerFx.ring(p.root, at, SHADES[k], 14.0 - k * 2.5, 0.5 + k * 0.12)
		p.strike(at + Vector3(0, 1, 0), 10.0, 230.0, 14.0, "burn")
		p.shake(0.9)
		p._sound("thud"))
	for k in 4:
		var orb: MeshInstance3D
		if k == 2:
			orb = PowerFx.plain(PowerShapes.rock(1), Build.material(SHADES[k], 0.95))
			orb.scale = Vector3.ONE * 0.9
		else:
			orb = PowerFx.plain(PowerBolt._ball(0.8), PowerFx.shader(PowerFx.SHELL, {"colour": SHADES[k], "body": 0.5, "rim": 0.6}))
		orb.position = Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 4.0) * 9.0 + Vector3(0, 9, 0)
		orb.add_child(PowerFx.particles(SHADES[k], 30, 1.5, 0.2, 0.6, MADE_OF[k]))
		knot.add_child(orb)
	p._sound("bell")
	return true


# ---------------------------------------------------------------- magic

## The floor opens under them, high up in the air.
func _blink() -> bool:
	var at := p._ground_aim(45.0)
	var ids := _ids(foes(at + Vector3(0, 1, 0), 9.0))
	if ids.is_empty():
		return _none()
	for thing in _still_there(ids):
		var foot := Vector3(thing.global_position.x, floor_at(thing.global_position), thing.global_position.z)
		var up := 7.0 if thing is Monster and (thing as Monster).kind == "king" else 16.0
		_flat_gate(foot + Vector3(0, 0.15, 0), Color(0.7, 0.4, 1.0), float(thing.call("size")) + 1.0)
		if thing is Monster:
			_flat_gate(foot + Vector3(0, up + 1.5, 0), Color(1.0, 0.6, 0.25), float(thing.call("size")) + 1.0)
			thing.global_position.y = foot.y + up
			(thing as Monster).stunned = 1.5
			(thing as Monster).carry(Vector3(0, -24.0 if up > 10.0 else -48.0, 0), 0.75)
	p.forms.after(0.75, func() -> void:
		for thing in _still_there(ids):
			var foot := Vector3(thing.global_position.x, floor_at(thing.global_position), thing.global_position.z)
			PowerFx.ring(p.root, foot, Color(0.8, 0.6, 1.0), 3.0)
			PowerFx.burst(p.root, foot + Vector3(0, 0.3, 0), Color(0.55, 0.48, 0.4), 16, 6.0, 0.18, 0.7, "rock")
			_hurt(thing, 120.0, Vector3.ZERO, "stun")
		p.shake(0.5)
		p._sound("thud"))
	p._sound("zap")
	return true


func _flat_gate(at: Vector3, shade: Color, size: float) -> void:
	var gate := BigThing.make(p, at, 1.1, func(thing: BigThing, delta: float) -> void:
		thing.rotation.y += delta * 6.0
		thing.scale = Vector3.ONE * clampf(minf(thing.age * 8.0, (thing.life - thing.age) * 5.0), 0.02, 1.0))
	var ring := TorusMesh.new()
	ring.inner_radius = size * 0.92
	ring.outer_radius = size * 1.05
	gate.add_child(PowerFx.plain(ring, PowerFx.glow(shade)))
	var swirl := PowerFx.picture("twirl_03", shade.lightened(0.3), size * 2.0)
	swirl.rotation.x = -PI / 2.0
	gate.add_child(swirl)


## The ground tears loose, wraps round them, and comes down as a little moon.
func _gravity() -> bool:
	var at := p._ground_aim(45.0)
	var high := at + Vector3(0, 9.0, 0)
	var stones: Array[MeshInstance3D] = []
	var moon := BigThing.make(p, high, 3.1, func(thing: BigThing, delta: float) -> void:
		var grown := smoothstep(0.1, 2.0, thing.age)
		var body := thing.get_child(0) as Node3D
		body.scale = Vector3.ONE * lerpf(0.3, 3.0, grown)
		body.rotation += Vector3(0.4, 0.9, 0) * delta
		for k in stones.size():
			var come := clampf(thing.age * 0.6 - k * 0.05, 0.0, 1.0)
			var way := Vector3.FORWARD.rotated(Vector3.UP, k * 2.4 + thing.age * 2.0)
			stones[k].position = (way * 9.0 + Vector3(0, -9.0, 0)).lerp(way * 2.0, smoothstep(0.0, 1.0, come))
			stones[k].rotation += Vector3(2, 3, 1) * delta
		if thing.age > 2.65:  # down it comes
			var fall := (thing.age - 2.65) / (thing.life - 2.65)
			thing.global_position = high.lerp(at + Vector3(0, 1.5, 0), fall * fall)
		for foe in foes(high + Vector3(0, -4, 0), 13.0):
			var centre: Vector3 = foe.call("centre")
			foe.call("carry", ((thing.global_position + Vector3(0, -2.6, 0) - centre) * 4.0).limit_length(12.0 if thing.age < 2.65 else 26.0), 0.12)
		if thing.beat(0.4):
			PowerFx.burst(p.root, at + Vector3(0, 0.5, 0), Color(0.5, 0.43, 0.36), 10, 5.0, 0.2, 0.7, "sand"), func(_thing: BigThing) -> void:
		PowerFx.blast(p.root, at + Vector3(0, 1, 0), Color(0.55, 0.47, 0.4), 8.0, 0.6, "rock")
		PowerFx.ring(p.root, at, Color(0.7, 0.5, 1.0), 14.0, 0.6)
		p.strike(at + Vector3(0, 1.5, 0), 9.0, 190.0, 6.0, "stun")
		p.shake(0.9)
		p._sound("thud"))
	var ground := Build.material(Color(0.47, 0.41, 0.35), 0.95)
	moon.add_child(PowerFx.plain(PowerShapes.rock(0), ground))
	for k in 12:
		var stone := PowerFx.plain(PowerShapes.rock(k), ground)
		stone.scale = Vector3.ONE * (0.35 + 0.12 * (k % 4))
		stone.position = Vector3(0, -9, 0)
		moon.add_child(stone)
		stones.append(stone)
	moon.add_child(PowerFx.plain(PowerBolt._ball(3.8), PowerFx.shader(PowerFx.SHELL, {"colour": Color(0.55, 0.3, 0.95), "body": 0.03, "rim": 0.5})))
	PowerFx.sigil(p.root, at, p.colour(), 9.0, 3.0)
	p.shake(0.4)
	p._sound("bell")
	return true


## Lightning walks outwards from you in three rings.
func _storm() -> bool:
	var middle := p.player.global_position
	for ring in 3:
		var count: int = [5, 8, 11][ring]
		for k in count:
			p.forms.after(0.1 + ring * 0.38 + k * 0.025, func() -> void:
				var out: float = [5.0, 10.5, 16.0][ring]
				var at := middle + Vector3.FORWARD.rotated(Vector3.UP, (k + ring * 0.5) * TAU / count) * out
				at.y = floor_at(at)
				var near := foes(at + Vector3(0, 1, 0), 4.5)
				if not near.is_empty():  # it finds them
					at = near[0].global_position
				if p.main.is_indoors(at):
					return
				PowerFx.lightning(p.root, at + Vector3(randf_range(-3, 3), 26, randf_range(-3, 3)), at, p.colour(), 0.12)
				PowerFx.burst(p.root, at + Vector3(0, 0.3, 0), p.colour(), 5, 4.0, 0.3, 0.4, "electric")
				p.strike(at + Vector3(0, 0.8, 0), 3.4, 60.0, 5.0, "stun")
				if k % 3 == 0:
					p._sound("zap"))
		p.forms.after(0.1 + ring * 0.38, func() -> void:
			PowerFx.ring(p.root, middle, p.colour(), [6.0, 12.0, 18.0][ring], 0.45)
			p.shake(0.35))
	return true


## Holy ground: it heals you, and monsters can't stay on it.
func _light() -> bool:
	var at := p.player.global_position
	var circle := BigThing.make(p, at, 9.0, func(thing: BigThing, delta: float) -> void:
		thing.scale = Vector3.ONE * clampf(minf(thing.age * 3.0, (thing.life - thing.age) * 3.0), 0.02, 1.0)
		(thing.get_child(1) as Node3D).rotation.y += delta * 0.4
		var hit := thing.beat(0.5)
		if p.player.global_position.distance_to(at) < 8.0:
			p.vitals.heal(18.0 * delta)
		for foe in foes(at + Vector3(0, 1, 0), 9.0):
			var out: Vector3 = foe.global_position - at
			out.y = 0.0
			foe.call("carry", out.normalized() * 10.0, 0.12)
			if hit:
				_hurt(foe, 22.0, Vector3.ZERO, "burn")
				PowerFx.beam(p.root, foe.call("centre") + Vector3(0, 14, 0), foe.call("centre"), p.colour(), 0.09, 0.35)
		for node in p.root.get_children():
			var shot := node as PowerBolt
			if shot and shot.from_monster and shot.global_position.distance_to(at) < 8.2:
				PowerFx.burst(p.root, shot.global_position, p.colour(), 8, 3.0)
				shot.queue_free())
	circle.add_child(PowerFx.plain(PowerBolt._ball(8.0), PowerFx.shader(PowerFx.SHELL, {"colour": Color(1.0, 0.93, 0.6), "body": 0.02, "rim": 0.55})))
	var sign_on_it := PowerFx.picture("magic_02", Color(1.0, 0.9, 0.5), 16.0)
	sign_on_it.rotation.x = -PI / 2.0
	sign_on_it.position.y = 0.14
	circle.add_child(sign_on_it)
	var motes := PowerFx.particles(Color(1.0, 0.95, 0.7), 40, 0.5, 0.09, 2.0, "star")
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(6, 0.2, 6)
	motes.gravity = Vector3(0, 1.5, 0)
	circle.add_child(motes)
	p._sound("chime")
	return true


## Winds a monster back to the weakest it has been: a quarter of its health.
func _time() -> bool:
	var from: Vector3 = p.player.head.global_position
	var seen: Array[Node3D] = []
	for foe in foes(from, 35.0):
		if ((foe.call("centre") as Vector3) - from).normalized().dot(p.look()) > 0.5:
			seen.append(foe)
	if seen.is_empty():
		return _none()
	for foe in seen:
		if foe is Monster:
			(foe as Monster).stunned = 1.6
		var centre: Vector3 = foe.call("centre")
		var size := float(foe.call("size")) * 1.3 + 0.5
		_clock(centre + (from - centre).normalized() * (size * 0.7 + 0.4), size)  # in front of it
	var ids := _ids(seen)
	p.forms.after(1.0, func() -> void:
		for foe in _still_there(ids):
			PowerFx.burst(p.root, foe.call("centre"), p.colour(), 26, 5.0, 0.12, 0.6, "star")
			var monster := foe as Monster
			if monster == null:
				foe.call("hurt", 60.0, Vector3.ZERO, "slow")
				continue
			var weakest := monster.full * 0.25
			if monster.kind == "king":
				weakest = monster.health - monster.full * 0.25  # too old for all of it
			monster.hurt(maxf(20.0, monster.health - weakest), Vector3.ZERO, "slow")
		p.shake(0.3)
		p._sound("chime"))
	PowerFx.ring(p.root, p.player.global_position, p.colour(), 20.0, 0.9)
	p._sound("bell")
	return true


## A clock face running backwards.
func _clock(at: Vector3, size: float) -> void:
	var shade := Color(0.6, 1.0, 0.8)
	var clock := BigThing.make(p, at, 1.05, func(thing: BigThing, delta: float) -> void:
		thing.look_at(p.player.head.global_position + Vector3(0, 0.01, 0))
		(thing.get_child(1) as Node3D).rotation.z += delta * 16.0
		(thing.get_child(2) as Node3D).rotation.z += delta * 3.0
		(thing.get_child(0) as Node3D).rotation.z += delta * 1.5)
	clock.add_child(PowerFx.picture("magic_02", shade, size * 2.4))
	for k in 2:
		var hand := Node3D.new()
		hand.add_child(PowerFx.plain(BoxMesh.new(), PowerFx.glow(Color(0.95, 1.0, 0.97))))
		(hand.get_child(0) as Node3D).scale = Vector3(0.06, 0.95 - k * 0.35, 0.03) * size
		(hand.get_child(0) as Node3D).position = Vector3(0, 0.45 - k * 0.17, -0.02) * size
		hand.rotation.z = k * 2.0
		clock.add_child(hand)


## A star is born over them, falls in on itself, and that's that.
func _nova() -> bool:
	var at := p._ground_aim(Powers.REACH)
	var high := at + Vector3(0, 11.0, 0)
	for k in 3:
		PowerFx.sigil(p.root, at + Vector3(0, k * 5.0, 0), p.colour().lerp(Color(1.0, 0.8, 0.3), k * 0.4), 15.0 - k * 4.0, 3.2)
	PowerFx.ring(p.root, at, p.colour(), 16.0, 2.4)
	var star := BigThing.make(p, high, 2.4, func(thing: BigThing, delta: float) -> void:
		var share := thing.age / thing.life
		thing.scale = Vector3.ONE * (smoothstep(0.0, 0.55, share) if share < 0.65 else lerpf(1.0, 0.12, smoothstep(0.65, 0.97, share)))
		thing.scale = thing.scale.max(Vector3.ONE * 0.05)
		thing.rotation.y += delta * (1.0 + share * 20.0)
		if thing.beat(0.35):
			p.shake(0.08 + share * 0.25), func(_thing: BigThing) -> void:
		PowerFx.beam(p.root, high, at, Color(1.0, 0.95, 0.85), 1.6, 0.5)
		p.blast(at + Vector3(0, 1, 0), Color(1.0, 0.35, 0.3), 16.0, 1.0)
		p.blast(at + Vector3(0, 1, 0), Color(1.0, 0.8, 0.35), 10.0, 0.7)
		PowerFx.ring(p.root, at, Color.WHITE, 26.0, 0.8)
		PowerFx.ring(p.root, at, p.colour(), 20.0, 1.0)
		p.strike(at + Vector3(0, 1, 0), 16.0, 420.0, 18.0, "burn")
		p.shake(1.0)
		p._sound("thud"))
	star.scale = Vector3.ONE * 0.05
	star.add_child(PowerFx.plain(PowerBolt._ball(2.6), PowerFx.glow(Color(1.0, 0.95, 0.8))))
	star.add_child(PowerFx.plain(PowerBolt._ball(3.6), PowerFx.shader(PowerFx.SHELL, {"colour": Color(1.0, 0.4, 0.25), "body": 0.3, "rim": 0.8})))
	var corona := PowerFx.particles(Color(1.0, 0.5, 0.25), 40, 3.0, 0.4, 0.8, "fire")
	corona.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	corona.emission_sphere_radius = 3.0
	star.add_child(corona)
	p.forms.after(1.2, func() -> void: p.player.body_look.act("chant"))
	p._sound("bell")
	return true


# ---------------------------------------------------------------- otherworld

## Your fox, the size of a house. Called if it isn't here.
func _summon() -> bool:
	if not is_instance_valid(p.familiar) or p.familiar.kind != p.form_id():
		p._summon()
	p.familiar.grow(12.0)
	PowerFx.sigil(p.root, p.player.global_position + _ahead() * 4.0, p.colour(), 6.0, 1.6)
	p.shake(0.3)
	p._sound("bell")
	return true


## Eight shadows out of nowhere, a king among them. They don't stay.
func _shadow() -> bool:
	var ahead := _ahead()
	for k in NAMES_OF_LEGION.size():
		var way := ahead.rotated(Vector3.UP, (k - 3.5) * 0.36) * (5.0 + k % 2 * 2.5)
		var at := p.player.global_position + way
		at.y = floor_at(at)
		var ally := ShadowAlly.new()
		ally.powers = p
		ally.kind = NAMES_OF_LEGION[k]
		ally.left = 14.0
		ally.position = at
		p.root.add_child(ally)
		ally.rotation.y = p.player.rotation.y
		PowerFx.ring(p.root, at, p.colour(), 2.0)
		PowerFx.burst(p.root, at + Vector3(0, 0.6, 0), Color(0.2, 0.1, 0.5), 16, 4.0, 0.16, 0.9, "smoke")
	p.shake(0.4)
	p._sound("bell")
	return true


## Nothing gets through for a while. Then they get it all back.
func _shield() -> bool:
	const SECONDS := 6.0
	p.forms._shield_up(SECONDS)
	p.vitals.spared = 0.0
	var plates := BigThing.make(p, p.player.global_position, SECONDS, func(thing: BigThing, delta: float) -> void:
		thing.global_position = p.player.global_position + Vector3(0, 1.1, 0)
		thing.rotation.y += delta * (1.5 + thing.age), func(_thing: BigThing) -> void:
		var back := 70.0 + minf(p.vitals.spared * 4.0, 330.0)
		p.blast(p.chest(), p.colour(), 10.0, 0.5)
		PowerFx.ring(p.root, p.player.global_position, p.colour(), 13.0)
		p.strike(p.chest(), 12.0, back, 16.0, "stun")
		p.shake(0.6)
		p._sound("thud"))
	for k in 6:
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 6.0)
		var plate := Node3D.new()
		plate.position = way * 2.6
		plate.basis = Basis.looking_at(way) * Basis(Vector3.RIGHT, PI / 2.0)
		plate.scale_object_local(Vector3(0.95, 0.1, 0.95))
		plate.add_child(PowerFx.plain(PowerShapes.plate(), PowerFx.shader(PowerFx.SHELL, {"colour": p.colour(), "body": 0.2, "rim": 0.3})))
		plate.add_child(PowerFx.plain(PowerShapes.plate_rim(), PowerFx.glow(p.colour().lightened(0.35))))
		plates.add_child(plate)
	return true


## A mouth in the ground. What's weak enough stays in it.
func _devour() -> bool:
	const SHUT := 1.1
	var at := p._ground_aim(35.0)
	var jaws: Array[Node3D] = []
	var maw := BigThing.make(p, at, 1.7, func(thing: BigThing, _delta: float) -> void:
		thing.scale = Vector3.ONE * clampf(minf(thing.age * 4.0, (thing.life - thing.age) * 4.0), 0.02, 1.0)
		var closed := smoothstep(SHUT - 0.18, SHUT, thing.age)
		for jaw in jaws:
			jaw.rotation.x = lerpf(0.35, -1.25, closed)
		for foe in foes(at + Vector3(0, 1, 0), 8.0):
			foe.call("carry", ((at + Vector3(0, 0.6, 0) - foe.global_position) * 4.0).limit_length(9.0), 0.12)
		if thing.age >= SHUT and not thing.state.has("shut"):
			thing.state["shut"] = true
			_bite_down(at))
	var hole := CylinderMesh.new()
	hole.top_radius = 6.0
	hole.bottom_radius = 6.0
	hole.height = 0.04
	maw.add_child(PowerFx.plain(hole, PowerFx.glow(Color(0.02, 0.03, 0.08))))
	(maw.get_child(0) as Node3D).position.y = 0.12
	var swirl := PowerFx.picture("twirl_03", Color(0.3, 0.6, 1.0), 11.0)
	swirl.rotation.x = -PI / 2.0
	swirl.position.y = 0.17
	maw.add_child(swirl)
	var bone := Build.material(Color(0.93, 0.92, 0.86), 0.5)
	for k in 16:
		var turn := Node3D.new()
		turn.rotation.y = k * TAU / 16.0
		maw.add_child(turn)
		var jaw := Node3D.new()  # turns on the rim
		jaw.position.z = 5.8
		turn.add_child(jaw)
		var tooth := PowerFx.plain(PowerShapes.spear(), bone)
		tooth.rotation.x = PI / 2.0
		tooth.scale = Vector3(3.0, 3.0, 1.5 + 0.5 * (k % 2))
		tooth.position.y = 1.0
		jaw.add_child(tooth)
		jaws.append(jaw)
	p._sound("step_water")
	return true


func _bite_down(at: Vector3) -> void:
	var best := 0.0
	var swallowed := 0
	for foe in foes(at + Vector3(0, 1, 0), 8.0):
		var monster := foe as Monster
		if monster and monster.kind != "king" and monster.health <= monster.full * 0.5 or monster and monster.kind == "slime":
			swallowed += 1
			if monster.full > best:
				best = monster.full
				p.forms.eaten = monster.kind
			monster.hurt(99999.0, Vector3.ZERO, "slow")
		else:
			_hurt(foe, 110.0, Vector3.ZERO, "slow")
	if swallowed > 0:
		p.vitals.heal(15.0 * swallowed)
		p.player.toast("Swallowed %d. {use_held} does what the biggest one did." % swallowed)
		p.changed.emit()
	PowerFx.burst(p.root, at + Vector3(0, 1.2, 0), Color(0.15, 0.35, 0.7), 40, 7.0, 0.2, 0.7, "water")
	p.shake(0.6)
	p._sound("thud")
