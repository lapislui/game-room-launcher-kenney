class_name MonsterLook
extends Node3D
## A monster's modelled, animated body (assets/models/monsters, built in
## Blender by tools/monsters). Monster.dress uses it when there is a model for
## the kind, and its own boxes and balls otherwise. Origin at the feet, facing -Z.

const MODELS := {
	"golem": {"path": "res://assets/models/monsters/golem.glb", "stride": 2.0, "glow": Color(0.2, 0.75, 1.0), "tint": Color(0.74, 0.7, 0.65)},
}
const LOOPING: Array[String] = ["idle", "walk"]
const ACTIONS: Array[String] = ["attack", "hit", "rise", "die"]
const BLEND := 0.2
const GLOW := 1.6  # how bright the cracks are
const LIES_FOR := 3.5  # how long the remains stay
const SINKS_FOR := 1.5

var kind := ""
var _player: AnimationPlayer
var _skin: StandardMaterial3D
var _acting := ""
var _flash := 0.0
var _floor := 0.0
var _dead := -1.0  # seconds since it died


## The body for this kind, or null if there's no model or it's broken.
## A shadow's is dark all over, and glows in the colour of its eyes.
static func create(which: String, shadow := false, eyes := Color.WHITE) -> MonsterLook:
	if not MODELS.has(which):
		return null
	var path: String = MODELS[which]["path"]
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	var model := scene.instantiate() as Node3D if scene else null
	var player := model.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer if model else null
	var mesh := model.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D if model else null
	var skin := mesh.get_active_material(0) as StandardMaterial3D if mesh else null
	var missing := (LOOPING + ACTIONS).filter(func(clip: String) -> bool: return player == null or not player.has_animation(clip))
	if skin == null or not missing.is_empty():
		push_warning("MonsterLook: couldn't use %s; the %s gets its built-in body." % [path, which])
		if model:
			model.free()
		return null
	var look := MonsterLook.new()
	look.name = "Body"
	look.kind = which
	look._player = player
	look._skin = skin.duplicate() as StandardMaterial3D  # its own, so one can flash alone
	look._skin.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	look._skin.emission = eyes if shadow else MODELS[which]["glow"]
	look._skin.emission_energy_multiplier = GLOW
	look._skin.albedo_color = Color(0.2, 0.16, 0.34) if shadow else MODELS[which]["tint"]  # the island's sun is strong
	mesh.set_surface_override_material(0, look._skin)
	look.add_child(model)
	for clip in LOOPING:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.play("idle")
	player.seek(randf() * player.current_animation_length, true)
	return look


## Every frame: walks at this speed (m/s), stands, or finishes what it's doing.
func animate(delta: float, speed: float) -> void:
	_flash = maxf(0.0, _flash - delta * 5.0)
	_skin.emission_energy_multiplier = GLOW * (1.0 + _flash * 3.0)
	if not _acting.is_empty() and _player.is_playing():
		_player.speed_scale = 1.0
		return
	_acting = ""
	var clip := "walk" if speed > 0.25 else "idle"
	_player.speed_scale = clampf(speed / float(MODELS[kind]["stride"]), 0.4, 2.0) if clip == "walk" else 1.0
	if _player.current_animation != clip:
		_player.play(clip, BLEND)


## Stops mid-move: frozen in ice, or time stands still.
func pause() -> void:
	_player.speed_scale = 0.0


## Plays a move once: attack, hit or rise.
func act(clip: String) -> void:
	_acting = clip
	_player.stop(true)
	_player.speed_scale = 1.0
	_player.play(clip, 0.0 if clip == "rise" else 0.08)


## The cracks flare up when something hits it.
func flash() -> void:
	_flash = 1.0


## What it's doing now, for the tests.
func clip_name() -> String:
	return _acting if not _acting.is_empty() else str(_player.current_animation)


## Falls apart where it stands (on: a point on the ground, slope: which way is
## up there), lies there, then sinks away.
func die(into: Node, on: Vector3, slope: Vector3) -> void:
	_floor = on.y
	reparent(into)
	global_basis = Basis(Quaternion(Vector3.UP, slope)) * global_basis
	act("die")
	_dead = 0.0


func _process(delta: float) -> void:
	if _dead < 0.0:
		return
	_dead += delta
	_skin.emission_energy_multiplier = GLOW * maxf(0.0, 1.0 - _dead / 1.2)
	if _dead <= LIES_FOR:
		global_position.y = move_toward(global_position.y, _floor, delta * 8.0)  # beaten in the air
	else:
		position.y -= delta * 0.7
	if _dead > LIES_FOR + SINKS_FOR:
		queue_free()
