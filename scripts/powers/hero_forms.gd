class_name HeroForms
extends RefCounted
## The two newest heroes. The Light Ring builds things out of green light: a
## fist, a hammer, a cage, cannons, swords, a train. The Sorcerer draws
## spinning circles of gold: to throw, to hide behind, to step through.
## `PowerForms` hands their forms over to this; `BigMoves` their big moves.

const GOLD := Color(1.0, 0.62, 0.15)
const REACH := 45.0

var p: Powers


func _init(owner_powers: Powers) -> void:
	p = owner_powers


func primary(id: String, from: Vector3, dir: Vector3) -> void:
	match id:
		"ring":
			_fist(from, dir)
		"ring_build":
			_hammer()
		"ring_arms":
			for side: float in [-1.0, 1.0]:
				var muzzle: Vector3 = p.player.head.global_transform * Vector3(side * 0.6, 0.12, -0.5)
				var spot: Vector3 = p.aim(Powers.REACH)["point"]
				var shot := p.forms._bolt(muzzle, (spot - muzzle).normalized() * 50.0, 0.1, 9.0, 1.1, 3.0, "")
				shot.boom = false
				var gun := thing(PowerShapes.cannon(), 0.32)
				gun.look_at_from_position(muzzle, spot)
				_brief(gun, 0.16)
			p._sound("zap")
		"sorcerer":
			var disc := p.forms._bolt(from, dir * 34.0, 0.45, 24.0, 2.0, 7.0, "burn", "circle")
			disc.boom = true
			p._sound("throw")
		"sorcerer_portal":
			_punch_through()
		"sorcerer_bind":
			_whip(from, dir)


func secondary(id: String) -> void:
	match id:
		"ring", "sorcerer":
			p.forms._shield_up(4.0)
			if id == "sorcerer":
				p.forms.redirect_left = 4.0  # what hits the circles goes back
				_circles_in_hand(4.0)
		"ring_build":
			_cage()
		"ring_arms":
			_swords()
		"sorcerer_portal":
			_step_through()
		"sorcerer_bind":
			_bands()


# ---------------------------------------------------------------- what they're made of

## Something made of light, not in the world yet.
func thing(mesh: Mesh, size: float) -> Node3D:
	var out := Node3D.new()
	var body := PowerFx.plain(mesh, PowerFx.shader(PowerFx.LIGHT, {"colour": p.colour()}))
	body.scale = Vector3.ONE * size
	out.add_child(body)
	p.root.add_child(out)
	return out


## Goes by itself, shrinking.
static func _brief(node: Node3D, seconds: float) -> void:
	var tween := node.create_tween()
	tween.tween_interval(seconds * 0.6)
	tween.tween_property(node, "scale", Vector3.ONE * 0.05, seconds * 0.4)
	tween.tween_callback(node.queue_free)


## A spell circle standing up, facing along Z: two pictures turning against
## each other inside a bright rim.
static func circle(colour: Color, radius: float) -> Node3D:
	var out := Node3D.new()
	for k in 2:
		var face := PowerFx.picture("magic_02", colour if k == 0 else colour.lightened(0.4), radius * (2.2 if k == 0 else 1.3))
		face.position.z = k * 0.03
		out.add_child(face)
	out.add_child(rim(colour, radius))
	return out


static func rim(colour: Color, radius: float) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius * 0.97
	mesh.outer_radius = radius * 1.03
	mesh.rings = 40
	mesh.ring_segments = 6
	var out := PowerFx.plain(mesh, PowerFx.glow(colour.lightened(0.35)))
	out.rotation.x = PI / 2.0
	return out


static func spin(node: Node3D, delta: float) -> void:
	(node.get_child(0) as Node3D).rotation.z += delta * 2.4
	(node.get_child(1) as Node3D).rotation.z -= delta * 4.0


## A doorway drawn in sparks, facing `look` for a moment.
func _portal(at: Vector3, look: Vector3, radius: float, seconds: float) -> void:
	var flat := look.normalized() if look.length() > 0.01 else Vector3.FORWARD
	var gate := BigThing.make(p, at, seconds, func(node: BigThing, delta: float) -> void:
		var open := smoothstep(0.0, 0.15, node.age) * smoothstep(node.life, node.life - 0.2, node.age)
		node.scale = Vector3.ONE * maxf(0.02, open)
		(node.get_child(0) as Node3D).rotation.z += delta * 6.0)
	gate.scale = Vector3.ONE * 0.02
	var film := PowerFx.picture("twirl_03", GOLD.lightened(0.3), radius * 2.0)
	gate.add_child(film)
	gate.add_child(rim(GOLD, radius))
	var sparks := PowerFx.particles(GOLD, 60, 3.0, 0.05, 0.5, "fire")
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sparks.emission_ring_axis = Vector3.BACK
	sparks.emission_ring_height = 0.05
	sparks.emission_ring_radius = radius
	sparks.emission_ring_inner_radius = radius * 0.95
	gate.add_child(sparks)
	gate.global_basis = Basis.looking_at(flat, Vector3.UP if absf(flat.y) < 0.98 else Vector3.RIGHT)


# ---------------------------------------------------------------- the light ring

func _fist(from: Vector3, dir: Vector3) -> void:
	var state := {"gone": 0.0}
	var fist := BigThing.make(p, from + dir, 1.6, func(node: BigThing, delta: float) -> void:
		var step := 30.0 * delta
		node.global_position += dir * step
		state["gone"] += step
		node.scale = Vector3.ONE * minf(1.0, 0.25 + node.age * 5.0)
		var here := node.global_position
		var hit: Dictionary = p._ray(here - dir * step, here + dir * 0.7)
		if hit["collider"] != null or not p.big.foes(here, 0.9).is_empty() or float(state["gone"]) > REACH:
			node.age = node.life, func(node: BigThing) -> void:
		p.strike(node.global_position, 2.4, 34.0, 15.0, "stun")
		p.blast(node.global_position, p.colour(), 2.2)
		p.shake(0.15)
		p._sound("thud"))
	fist.add_child(_light(PowerShapes.fist(), 0.85))
	fist.scale = Vector3.ONE * 0.25
	fist.global_basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT).scaled(Vector3.ONE * 0.25)
	p._sound("throw")


func _light(mesh: Mesh, size: float) -> MeshInstance3D:
	var out := PowerFx.plain(mesh, PowerFx.shader(PowerFx.LIGHT, {"colour": p.colour()}))
	out.scale = Vector3.ONE * size
	return out


## Comes down on its head: it turns about the end of its handle.
func _hammer() -> void:
	if not p._outdoors():
		return
	var at := p._ground_aim(30.0)
	var away := at - p.player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else p.big._ahead()
	var hammer := BigThing.make(p, at - away * 4.6 + Vector3(0, 0.7, 0), 0.85, func(node: BigThing, _delta: float) -> void:
		var down := clampf((node.age - 0.12) / 0.26, 0.0, 1.0)
		(node.get_child(0) as Node3D).rotation.x = lerpf(1.9, 0.0, down * down)
		if down >= 1.0 and not node.state.has("hit"):
			node.state["hit"] = true
			p.strike(at + Vector3(0, 0.8, 0), 4.2, 58.0, 9.0, "stun")
			PowerFx.ring(p.root, at, p.colour(), 5.0)
			p.burst(at + Vector3(0, 0.3, 0), Color(0.6, 0.55, 0.45), 40, 7.0, 0.16)
			p.shake(0.45)
			p._sound("thud"), func(node: BigThing) -> void:
		p.burst(node.global_position + away * 4.0, p.colour(), 24, 4.0))
	hammer.global_basis = Basis.looking_at(away)
	var arm := Node3D.new()
	arm.rotation.x = 1.9
	arm.add_child(_light(PowerShapes.hammer(), 1.0))
	hammer.add_child(arm)
	p._sound("throw")


func _cage() -> void:
	if not p._outdoors():
		return
	var at := p._ground_aim(35.0)
	var caught := p.big.foes(at + Vector3(0, 1, 0), 5.0)
	if caught.is_empty():
		p.player.toast("No monsters there.")
		return
	for foe in caught:
		foe.call("hurt", 10.0 * p.forms.might(), Vector3.ZERO, "cage")
	var cage := BigThing.make(p, at, 6.0, func(node: BigThing, delta: float) -> void:
		node.rotation.y += delta * 0.4
		node.scale = Vector3.ONE * maxf(0.02, smoothstep(0.0, 0.25, node.age) * smoothstep(node.life, node.life - 0.3, node.age)))
	cage.scale = Vector3.ONE * 0.02
	cage.add_child(_light(PowerShapes.cage(), 5.0))
	p._sound("door_close")


## A sword over your shoulder for every monster you see, eight at most.
func _swords() -> void:
	var seen := p.forms._foes_in_view(REACH)
	var spot: Vector3 = p.aim(Powers.REACH)["point"]
	for k in 8:
		var turn := (k - 3.5) * 0.32
		var from: Vector3 = p.player.head.global_transform * Vector3(sin(turn) * 1.7, 0.35 + cos(turn) * 0.75, -0.7)
		var sword := p.forms._bolt(from, p.look() * 27.0, 0.3, 17.0, 1.3, 4.0, "", "sword")
		sword.home_on(seen[k % seen.size()] if not seen.is_empty() else null, spot)
	p._sound("chime")


## A train of light right through them.
func train() -> bool:
	var dir := p.big._ahead()
	var from := p.player.global_position + dir * 3.0
	from.y = p.big.floor_at(from)
	var run := BigThing.make(p, from, 2.6, func(node: BigThing, delta: float) -> void:
		var at := node.global_position + dir * 20.0 * delta
		if p.main.is_indoors(at + dir * 3.0):
			node.age = node.life
			return
		at.y = lerpf(at.y, p.big.floor_at(at), minf(1.0, delta * 8.0))
		node.global_position = at
		node.scale = Vector3.ONE * minf(1.0, 0.15 + node.age * 4.0)
		for body in p.targets_near(at, 9.0):
			var there := node.global_transform.affine_inverse() * body.global_position
			if absf(there.x) > 3.1 or there.z < -3.0 or there.z > 8.0 or node.state.has(body.get_instance_id()):
				continue
			node.state[body.get_instance_id()] = true
			p._hit(body, at - dir * 3.0, 125.0, 22.0, "stun")
			p.burst(body.global_position + Vector3(0, 1, 0), p.colour(), 24, 8.0)
			p.shake(0.25)
			p._sound("thud")
		if node.beat(0.2):
			PowerFx.ring(p.root, at, p.colour(), 3.0, 0.3), func(node: BigThing) -> void:
		for k in 4:
			p.burst(node.global_transform * Vector3(0, 1.2, k * 2.2), p.colour(), 24, 6.0))
	run.global_basis = Basis.looking_at(dir).scaled(Vector3.ONE * 0.15)
	run.add_child(_light(PowerShapes.train(), 1.0))
	var lamp := OmniLight3D.new()
	lamp.light_color = p.colour()
	lamp.light_energy = 3.0
	lamp.omni_range = 12.0
	lamp.light_cull_mask = PowerFx.LAYERS
	lamp.position = Vector3(0, 1.6, -4.0)
	run.add_child(lamp)
	p.shake(0.3)
	p._sound("bell")
	return true


# ---------------------------------------------------------------- the sorcerer

## A circle for each hand, held out in front of you.
func _circles_in_hand(seconds: float) -> void:
	var pair := BigThing.make(p, p.chest(), seconds, func(node: BigThing, delta: float) -> void:
		var head: Node3D = p.player.head
		node.global_transform = Transform3D(p.player.global_basis, head.global_position)
		node.scale = Vector3.ONE * maxf(0.02, smoothstep(0.0, 0.2, node.age) * smoothstep(node.life, node.life - 0.2, node.age))
		for face: Node3D in node.get_children():
			spin(face, delta))
	pair.scale = Vector3.ONE * 0.02
	for side: float in [-1.0, 1.0]:
		var face := circle(GOLD, 0.55)
		face.position = Vector3(side * 0.62, -0.25, -1.0)
		face.rotation.y = -side * 0.25
		pair.add_child(face)


## One portal in front of you, one beside the monster: your fist comes out there.
func _punch_through() -> void:
	var foe := p.forms._foe_ahead(REACH)
	if foe == null:
		p.player.toast("Look at a monster.")
		return
	var there := foe.centre()
	var side := (there - p.chest()).cross(Vector3.UP).normalized()
	_portal(p.player.head.global_position + p.look() * 1.4 + Vector3(0, -0.2, 0), p.look(), 0.55, 0.7)
	_portal(there + side * (foe.size() + 1.2), side, 0.9, 0.9)
	p.forms.after(0.18, func() -> void:
		if not is_instance_valid(foe):
			return
		var hit := foe.centre()
		PowerFx.beam(p.root, hit + side * (foe.size() + 1.2), hit, GOLD, 0.16, 0.25)
		p.burst(hit, GOLD, 36, 8.0)
		foe.hurt(52.0 * p.forms.might(), -side * 12.0 + Vector3(0, 3, 0), "stun")
		p.shake(0.15)
		p._sound("thud"))
	p._sound("flame")


func _step_through() -> void:
	var from: Vector3 = p.player.global_position
	p._blink()
	var to: Vector3 = p.player.global_position
	if to.distance_to(from) < 0.5:
		return
	var way := to - from
	way.y = 0.0
	_portal(from + Vector3(0, 1.1, 0), way, 1.15, 0.9)
	_portal(to + Vector3(0, 1.1, 0) - way.normalized() * 0.9, way, 1.15, 0.9)


## A lash of light that cracks right across what's in front of you.
func _whip(from: Vector3, dir: Vector3) -> void:
	var out: Vector3 = p._ray(p.player.head.global_position, p.player.head.global_position + dir * 14.0)["point"]
	var side := dir.cross(Vector3.UP).normalized()
	var points := PackedVector3Array()
	var shares: Array[float] = []
	var far := from.distance_to(out)
	for k in 13:
		var t := k / 12.0
		points.append(from.lerp(out, t) + side * sin(t * TAU * 1.2) * 0.12 * far * (1.0 - t) + Vector3.UP * sin(t * PI) * 0.08 * far)
		shares.append(lerpf(1.0, 0.25, t))
	PowerFx._tube(p.root, points, GOLD, 0.07, shares, 0.35)
	p.burst(out, GOLD, 20, 6.0)
	p.forms.line(from, out, 1.3, 24.0, 7.0, "burn")
	p._sound("throw")


func _bands() -> void:
	if not p._outdoors():
		return
	var at := p._ground_aim(REACH)
	var caught := p.big.foes(at + Vector3(0, 1, 0), 7.0)
	if caught.is_empty():
		p.player.toast("No monsters there.")
		return
	PowerFx.sigil(p.root, at, GOLD, 7.0, 1.4)
	for foe in caught:
		foe.call("hurt", 12.0 * p.forms.might(), Vector3.ZERO, "hold")
		var id := foe.get_instance_id()
		var round_it := BigThing.make(p, foe.call("centre"), 3.0, func(node: BigThing, delta: float) -> void:
			var held := instance_from_id(id) as Node3D
			if held == null or held.is_queued_for_deletion():
				node.age = node.life
				return
			node.global_position = held.call("centre")
			for k in 3:
				(node.get_child(k) as Node3D).rotate_object_local(Vector3.UP, delta * 3.0)
				(node.get_child(k) as Node3D).rotate_y(delta * (1.0 + k)))
		for k in 3:
			var band := rim(GOLD, float(foe.call("size")) * 1.15 + 0.15)
			band.rotation = Vector3(0.5, k * TAU / 3.0, 0.4)
			round_it.add_child(band)
	p._sound("chime")


## Eight circles open round the spot and all burn inwards.
func ring_of_circles() -> bool:
	var at := p._ground_aim(REACH)
	PowerFx.sigil(p.root, at, GOLD, 9.0, 4.2)
	var made := BigThing.make(p, at, 4.4, func(node: BigThing, delta: float) -> void:
		var open := smoothstep(0.0, 0.7, node.age) * smoothstep(node.life, node.life - 0.35, node.age)
		node.rotation.y += delta * 0.5
		for face: Node3D in node.get_children():
			face.scale = Vector3.ONE * maxf(0.02, open)
			spin(face, delta)
		if node.age > 0.9 and node.age < node.life - 0.3 and node.beat(0.3):
			for face: Node3D in node.get_children():
				PowerFx.beam(p.root, face.global_position, at + Vector3(0, 0.8, 0), GOLD, 0.12, 0.3)
			p.strike(at + Vector3(0, 1, 0), 6.5, 24.0, 0.0, "burn")
			p.burst(at + Vector3(0, 0.8, 0), GOLD, 24, 8.0, 0.14)
			p.shake(0.12)
			p._sound("zap"), func(_node: BigThing) -> void:
		p.blast(at + Vector3(0, 1, 0), GOLD, 6.0, 0.5)
		p.strike(at + Vector3(0, 1, 0), 6.5, 40.0, 12.0, "stun")
		p.shake(0.4)
		p._sound("thud"))
	for k in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8.0)
		var face := circle(GOLD, 1.5)
		made.add_child(face)
		face.position = way * 8.0 + Vector3(0, 3.4, 0)
		face.basis = Basis.looking_at(-way * 8.0 - Vector3(0, 2.6, 0))
		face.scale = Vector3.ONE * 0.02
	p._sound("bell")
	return true
