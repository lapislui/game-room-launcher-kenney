class_name StoneGiant
extends Node3D
## A giant of rocks that climbs out of the ground, walks to the nearest monster
## and brings both fists down on it. It crumbles after a while.

const LIFE := 16.0
const PACE := 4.5
const SEES := 32.0
const RISE := 0.9
const WIND_UP := 0.45

var big: BigMoves
var _age := 0.0
var _cool := 1.2
var _swing := -1.0  # seconds into a blow
var _step := 0.0
var _body := Node3D.new()
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []


func _ready() -> void:
	add_child(_body)
	var stone := Build.material(Color(0.5, 0.46, 0.41), 0.95)
	var dark := Build.material(Color(0.38, 0.35, 0.32), 0.95)
	var moss := Build.material(Color(0.36, 0.5, 0.24), 1.0)
	_lump(_body, 0, stone, Vector3(0, 3.7, 0), Vector3(1.45, 1.35, 1.0))
	_lump(_body, 1, dark, Vector3(0, 2.5, 0), Vector3(0.95, 0.7, 0.75))
	_lump(_body, 2, moss, Vector3(-0.5, 4.75, 0.15), Vector3(0.85, 0.3, 0.65))
	_lump(_body, 3, stone, Vector3(0, 5.2, -0.35), Vector3(0.62, 0.6, 0.6))
	var eye := PowerFx.glow(Color(1.0, 0.75, 0.3))
	for side: float in [-1.0, 1.0]:
		_body.add_child(Build.box_mesh(Vector3(0.2, 0.11, 0.12), eye, Vector3(side * 0.24, 5.25, -0.92)))
		var arm := Node3D.new()
		arm.position = Vector3(side * 1.65, 4.4, 0)
		_body.add_child(arm)
		_lump(arm, 1, stone, Vector3(0, 0, 0), Vector3(0.65, 0.6, 0.6))
		_lump(arm, 2, dark, Vector3(side * 0.15, -0.95, 0), Vector3(0.42, 0.7, 0.42))
		_lump(arm, 0, stone, Vector3(side * 0.1, -2.15, -0.2), Vector3(0.62, 0.85, 0.62))
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.7, 2.2, 0)
		_body.add_child(leg)
		_lump(leg, 3, dark, Vector3(0, -0.6, 0), Vector3(0.5, 0.75, 0.5))
		_lump(leg, 1, stone, Vector3(0, -1.65, -0.1), Vector3(0.62, 0.6, 0.75))
		_legs.append(leg)
	_body.position.y = -6.5


static func _lump(under: Node3D, which: int, mat: Material, at: Vector3, size: Vector3) -> void:
	var out := PowerFx.plain(PowerShapes.rock(which), mat)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	out.position = at
	out.scale = size
	under.add_child(out)


func _physics_process(delta: float) -> void:
	if big.frozen():
		return
	_age += delta
	_cool -= delta
	if _age >= LIFE:
		PowerFx.blast(get_parent(), global_position + Vector3(0, 2.5, 0), Color(0.5, 0.45, 0.4), 3.5, 0.5, "rock")
		big.p._sound("thud")
		queue_free()
		return
	_body.position.y = -6.5 * (1.0 - smoothstep(0.0, RISE, _age))
	var foe := big.prey(global_position, SEES) if _age > RISE else null
	var you := big.p.player.global_position
	var goal: Vector3 = foe.global_position if foe else you + big.p.player.global_basis * Vector3(5, 0, 1)
	var near := 2.6 + float(foe.call("size")) if foe else 1.5
	var to := goal - global_position
	to.y = 0.0
	var walking := to.length() > near and _swing < 0.0 and _age > RISE
	if walking:
		global_position += to.normalized() * minf(to.length() - near, PACE * delta)
		_step += delta * 5.0
	if to.length() > 0.3:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), clampf(delta * 5.0, 0.0, 1.0))
	global_position.y = lerpf(global_position.y, big.floor_at(global_position), clampf(delta * 8.0, 0.0, 1.0))
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		_legs[k].rotation.x = lerpf(_legs[k].rotation.x, sin(_step) * 0.5 * side if walking else 0.0, clampf(delta * 10.0, 0.0, 1.0))
	if foe and _cool <= 0.0 and _swing < 0.0 and to.length() <= near + 0.8:
		_swing = 0.0
	var reach := sin(_step) * 0.35 if walking else 0.0
	if _swing >= 0.0:
		var before := _swing
		_swing += delta
		if _swing < WIND_UP:
			reach = -2.9 * smoothstep(0.0, WIND_UP, _swing)  # both fists up
		else:
			reach = lerpf(-2.9, 0.75, clampf((_swing - WIND_UP) / 0.13, 0.0, 1.0))
			_body.rotation.x = -0.35
		if before < WIND_UP + 0.1 and _swing >= WIND_UP + 0.1:
			_pound()
		if _swing > WIND_UP + 0.5:
			_swing = -1.0
			_cool = 0.7
	else:
		_body.rotation.x = lerpf(_body.rotation.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
	for k in 2:
		var side := 1.0 if k == 0 or _swing >= 0.0 else -1.0
		_arms[k].rotation.x = reach * side if _swing >= 0.0 else lerpf(_arms[k].rotation.x, -reach * side, clampf(delta * 8.0, 0.0, 1.0))


func _pound() -> void:
	var at := global_position - global_basis.z * 2.6
	at.y = big.floor_at(at)
	PowerFx.blast(get_parent(), at, Color(0.55, 0.48, 0.4), 2.6, 0.4, "rock")
	PowerFx.ring(get_parent(), at, Color(0.8, 0.7, 0.55), 5.0)
	big.p.strike(at + Vector3(0, 0.8, 0), 4.0, 85.0, 10.0, "stun")
	big.p.shake(0.3)
	big.p._sound("thud")
