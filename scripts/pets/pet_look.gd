class_name PetLook
extends Node3D
## A pet's body (assets/models/pets/<kind>.glb, made by tools/pets/pets.py) and
## how it moves. There are no recorded animations: every bone stands square to
## the world at rest, so each frame says how far each one turns, and they ease
## there. `animate` once a frame; `strike` for a bite, a slam or a breath.

const FOLDER := "res://assets/models/pets/%s.glb"
const FOUR_LEGS := ["dragon", "fox", "wolf"]
## How far the body sinks when it lies down, in metres, and its height.
const LIE := {"dragon": 0.80, "fox": 0.24, "wolf": 0.45, "owl": 0.05, "golem": 0.14}
const TALL := {"dragon": 2.9, "fox": 0.75, "wolf": 1.35, "owl": 0.62, "golem": 1.1}
const STRIDE := {"dragon": 1.9, "fox": 5.2, "wolf": 3.2, "owl": 7.0, "golem": 6.5}  # steps for each metre

var kind := ""
var skeleton: Skeleton3D
var material: ShaderMaterial
var _bones := {}
var _now := {}  # bone -> how far it's turned
var _want := {}
var _lift := 0.0
var _phase := 0.0
var _age := randf() * 9.0
var _strike := 0.0  # 1 down to 0
var _strike_time := 0.5
var _breath := false
var _next_blink := 2.0
var _lids := 1.0  # 1: eyes open


static func exists(which: String) -> bool:
	return ResourceLoader.exists(FOLDER % which)


static func create(which: String, layers := 1) -> PetLook:
	var scene := load(FOLDER % which) as PackedScene if exists(which) else null
	if scene == null:
		push_warning("PetLook: %s is missing." % which)
		return null
	var out := PetLook.new()
	out.kind = which
	var model := scene.instantiate() as Node3D
	model.rotation.y = PI  # made facing +z
	out.add_child(model)
	out.skeleton = model.find_children("*", "Skeleton3D", true, false).front()
	for bone in out.skeleton.get_bone_count():
		out._bones[out.skeleton.get_bone_name(bone)] = bone
	out.material = ShaderMaterial.new()
	out.material.shader = load("res://shaders/toon.gdshader")
	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/toon_ink.gdshader")
	out.material.next_pass = ink
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var source := mesh.mesh.surface_get_material(0) as BaseMaterial3D
		out.material.set_shader_parameter("paint", source.albedo_texture if source else null)
		var made := out.material
		if mesh.name == "Wings":  # skin too thin for the ink line
			made = out.material.duplicate()
			made.next_pass = null
		mesh.set_surface_override_material(0, made)
		mesh.layers = layers
		mesh.extra_cull_margin = 1.0
	return out


## A bite, a slam or a swoop; `breath`: mouth open and held.
func strike(seconds := 0.5, breath := false) -> void:
	_strike = 1.0
	_strike_time = seconds
	_breath = breath


func mouth() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(_bones["jaw" if _bones.has("jaw") else "head"]).origin - global_basis.z * 0.5 * global_basis.get_scale().x


## how: stand, go, fly, sit or sleep. speed in m/s; `turn`: where it looks,
## to its left (+) or right, in radians.
func animate(delta: float, how: String, speed := 0.0, turn := 0.0) -> void:
	_age += delta
	_strike = maxf(0.0, _strike - delta / _strike_time)
	_want.clear()
	var pace := clampf(speed / 3.0, 0.0, 1.0)
	_phase += delta * (minf(speed, 9.0) * float(STRIDE[kind]) if how == "go" else 0.0)
	var lift := 0.0
	var breathe := sin(_age * (1.0 if how == "sleep" else 1.9))
	_turn("head", Vector3(0.02 * breathe, clampf(turn, -0.9, 0.9) * 0.7, 0))
	_turn("neck_0", Vector3(0.015 * breathe, clampf(turn, -0.9, 0.9) * 0.3, 0))
	var wag := sin(_age * (3.0 if how != "sleep" else 0.5)) * (0.16 if how != "sleep" else 0.03)
	for k in 5:
		_turn("tail_%d" % k, Vector3(0.0, wag * (0.6 + k * 0.25) * (1.4 if kind == "fox" else 1.0) + sin(_phase - k * 0.7) * 0.06 * pace, 0))
	match how:
		"go":
			lift += absf(sin(_phase)) * 0.03 * float(TALL[kind]) * pace
			_step(pace)
		"fly":
			_tuck()
		"sit":
			lift -= _sit()
		"sleep":
			lift -= _lie()
	_wings(how, speed)
	if _strike > 0.0:
		_hit(how)
	var ease_in := clampf(delta * (16.0 if _strike > 0.0 or how == "go" else 7.0), 0.0, 1.0)
	for bone: String in _bones:
		var now: Vector3 = (_now.get(bone, Vector3.ZERO) as Vector3).lerp(_want.get(bone, Vector3.ZERO), ease_in)
		_now[bone] = now
		skeleton.set_bone_pose_rotation(_bones[bone], Quaternion(Vector3.BACK, now.z) * Quaternion(Vector3.UP, now.y) if bone.begins_with("wing") else Quaternion.from_euler(now))
	_next_blink -= delta
	if _next_blink < -0.14:
		_next_blink = randf_range(1.5, 6.0)
	_lids = move_toward(_lids, 0.07 if how == "sleep" or _next_blink < 0.0 else 1.0, delta * 14.0)
	skeleton.set_bone_pose_scale(_bones["eyes"], Vector3(1, _lids, 1))
	_lift = lerpf(_lift, lift + breathe * 0.004 * float(TALL[kind]), ease_in)
	var rest := skeleton.get_bone_rest(_bones["body"]).origin
	skeleton.set_bone_pose_position(_bones["body"], rest + Vector3(0, _lift, 0))
	if how == "go" and FOUR_LEGS.has(kind):  # the lowest foot is on the ground
		var low := INF
		for foot: String in ["leg_fl_2", "leg_fr_2", "leg_bl_2", "leg_br_2"]:
			var ankle := skeleton.get_bone_global_rest(_bones[foot]).origin
			low = minf(low, (skeleton.get_bone_global_pose(_bones[foot]) * Vector3(0, -ankle.y, ankle.y * 0.3)).y)
		skeleton.set_bone_pose_position(_bones["body"], rest + Vector3(0, _lift - low, 0))


func _turn(bone: String, by: Vector3) -> void:
	_want[bone] = (_want.get(bone, Vector3.ZERO) as Vector3) + by


## Legs in pairs across: +x swings a leg back.
func _step(pace: float) -> void:
	var far := lerpf(0.25, 0.62, pace)
	for side: String in ["l", "r"]:
		var turn := _phase + (0.0 if side == "l" else PI)
		if FOUR_LEGS.has(kind):
			var up_front := maxf(0.0, cos(turn))
			var up_back := maxf(0.0, -cos(turn))
			_turn("leg_f%s_0" % side, Vector3(-sin(turn) * far - up_front * far * 0.7, 0, 0))
			_turn("leg_f%s_1" % side, Vector3(up_front * far * 2.4, 0, 0))
			_turn("leg_f%s_2" % side, Vector3(up_front * far * 0.5, 0, 0))
			_turn("leg_b%s_0" % side, Vector3(sin(turn) * far - up_back * far * 0.4, 0, 0))
			_turn("leg_b%s_1" % side, Vector3(up_back * far * 1.3, 0, 0))
			_turn("leg_b%s_2" % side, Vector3(-up_back * far * 0.7, 0, 0))
		else:
			_turn("leg_f%s_0" % side, Vector3(-sin(turn) * far, 0, 0))
			_turn("arm_%s_0" % side, Vector3(sin(turn) * far * 0.8, 0, 0))
	if not FOUR_LEGS.has(kind):
		_turn("body", Vector3(0.05, 0, sin(_phase) * 0.09))
	else:
		_turn("body", Vector3(sin(_phase * 2.0) * 0.03 * pace, 0, 0))
		_turn("neck_0", Vector3(0.18 * pace if kind != "dragon" else 0.0, 0, 0))


func _tuck() -> void:
	for side: String in ["l", "r"]:
		_turn("leg_f%s_0" % side, Vector3(0.7, 0, 0))
		_turn("leg_f%s_1" % side, Vector3(0.6 if FOUR_LEGS.has(kind) else 0.0, 0, 0))
		_turn("leg_b%s_0" % side, Vector3(0.9, 0, 0))
		_turn("leg_b%s_1" % side, Vector3(0.4, 0, 0))
	if kind == "owl":
		_turn("body", Vector3(1.05, 0, 0))
		_turn("head", Vector3(-0.95, 0, 0))
	else:
		_turn("neck_0", Vector3(0.35, 0, 0))
		_turn("neck_1", Vector3(0.45, 0, 0))
		_turn("neck_2", Vector3(0.1, 0, 0))
		_turn("head", Vector3(-0.75, 0, 0))


## Haunches down, front legs straight. Returns how far the middle sinks.
func _sit() -> float:
	if kind != "fox" and kind != "wolf":
		return 0.0
	var tilt := 0.62
	_turn("body", Vector3(-tilt, 0, 0))
	_turn("neck_0", Vector3(tilt * 0.5, 0, 0))
	_turn("head", Vector3(tilt * 0.5, 0, 0))
	for side: String in ["l", "r"]:
		_turn("leg_f%s_0" % side, Vector3(tilt - 0.08, 0, 0))
		_turn("leg_b%s_0" % side, Vector3(-0.55, 0, 0))
		_turn("leg_b%s_1" % side, Vector3(1.75, 0, 0))
		_turn("leg_b%s_2" % side, Vector3(-0.75, 0, 0))
	_turn("tail_0", Vector3(tilt * 1.25, 0.2, 0))
	_turn("tail_1", Vector3(0.12, 0.4, 0))
	_turn("tail_2", Vector3(0.1, 0.5, 0))
	return float(LIE[kind]) * 0.42


func _lie() -> float:
	for side: String in ["l", "r"]:
		if FOUR_LEGS.has(kind):
			_turn("leg_f%s_0" % side, Vector3(1.15, 0, 0))
			_turn("leg_f%s_1" % side, Vector3(-2.6, 0, 0))
			_turn("leg_f%s_2" % side, Vector3(0.1, 0, 0))
			_turn("leg_b%s_0" % side, Vector3(-1.0, 0, 0))
			_turn("leg_b%s_1" % side, Vector3(2.3, 0, 0))
			_turn("leg_b%s_2" % side, Vector3(-1.5, 0, 0))
		elif kind == "golem":
			_turn("leg_f%s_0" % side, Vector3(-1.35, 0, 0))
			_turn("arm_%s_0" % side, Vector3(-0.25, 0, 0))
	if kind == "dragon":  # the neck comes down and round
		_turn("neck_0", Vector3(0.75, 0.25, 0))
		_turn("neck_1", Vector3(0.75, 0.35, 0))
		_turn("neck_2", Vector3(0.35, 0.35, 0))
		_turn("head", Vector3(-1.35, 0.1, 0))
		for k in 5:
			_turn("tail_%d" % k, Vector3(0.10 if k < 2 else -0.05, 0.38, 0))
	elif FOUR_LEGS.has(kind):
		_turn("neck_0", Vector3(0.75, 0.3, 0))
		_turn("head", Vector3(-0.35, 0.3, 0))
		for k in 4:
			_turn("tail_%d" % k, Vector3(0.12, 0.5, 0))
	else:
		_turn("head", Vector3(0.35, 0, 0))
	return float(LIE[kind])


func _wings(how: String, speed: float) -> void:
	if not _bones.has("wing_l_0"):
		return
	var spread := how == "fly" or _breath and _strike > 0.0
	var beat := sin(_age * (4.2 if kind == "dragon" else 11.0)) * (0.55 if speed < 4.0 or kind == "owl" else 0.38)
	for side: String in ["l", "r"]:
		var s := 1.0 if side == "l" else -1.0
		if spread:
			_turn("wing_%s_0" % side, Vector3(0, 0, s * (beat + 0.12 if how == "fly" else 0.45)))
			_turn("wing_%s_1" % side, Vector3(0, 0, s * beat * 0.45 if how == "fly" else 0.0))
			_turn("wing_%s_2" % side, Vector3(0, 0, s * beat * 0.4 if how == "fly" else 0.0))
		elif kind == "dragon":
			_turn("wing_%s_0" % side, Vector3(0, s * (0.75 if how != "sleep" else 1.1), s * (1.25 if how != "sleep" else 0.55)))  # stood up along its flanks
			_turn("wing_%s_1" % side, Vector3(0, -s * 1.43, 0))
			_turn("wing_%s_2" % side, Vector3(0, s * 2.05, 0))
		else:
			_turn("wing_%s_0" % side, Vector3(0, s * 0.25, -s * 1.35))
			_turn("wing_%s_1" % side, Vector3(0, s * 0.2, -s * 0.15))


func _hit(how: String) -> void:
	var out := sin((1.0 - _strike) * PI)
	if _breath:
		_turn("jaw", Vector3(0.62 * minf(1.0, out * 3.0), 0, 0))
		_turn("head", Vector3(0.25 * out, 0, 0))
		_turn("neck_1", Vector3(0.25 * out, 0, 0))
		return
	match kind:
		"golem":  # both fists up, then down
			var up := 1.0 if _strike > 0.45 else 0.0
			for side: String in ["l", "r"]:
				_turn("arm_%s_0" % side, Vector3(-2.7 * up - 0.7 * (1.0 - up), 0, 0))
			_turn("body", Vector3(-0.2 * up + 0.35 * (1.0 - up), 0, 0))
		"owl":
			_turn("body", Vector3(-0.9 * out if how == "fly" else 0.0, 0, 0))
			for side: String in ["l", "r"]:
				_turn("leg_f%s_0" % side, Vector3(-1.6 * out, 0, 0))
		_:
			_turn("neck_0", Vector3(0.35 * out, 0, 0))
			_turn("head", Vector3(-0.3 * out, 0, 0))
			_turn("jaw", Vector3(0.45 * (1.0 if _strike > 0.35 else 0.0), 0, 0))
