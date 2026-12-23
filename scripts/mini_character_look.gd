class_name MiniCharacterLook
extends CharacterLook
## A townsperson's body: a Kenney Mini Characters model (CC0), played with the
## kit's own animations. Takes the same calls as CharacterLook (animate with a
## pose and a speed, hold), so a Townsperson can use either.
## Origin at the feet, facing -Z, like CharacterLook.

const DIR := "res://assets/models/kenney_mini_characters/"
const HEIGHT := 1.75  # metres, top of the head
const MODEL_HEIGHT := 0.775  # the kit's characters, head included, in file units
const WALK_ANIM_SPEED := 1.3  # m/s the walk clip looks right at
const SPRINT_ANIM_SPEED := 3.6
const BLEND := 0.2
## The kit's "sit" sits on the floor: lifted this much, it sits on a bench seat.
const SIT_LIFT := 0.42
## Our poses, as the kit's clips. The kit has no wave or knock: reaching out
## with the right hand stands in for both.
const CLIPS := {
	"stand": "idle", "walk": "walk", "sit": "sit", "sit_read": "sit", "sit_sip": "sit",
	"sit_wave": "sit", "wave": "interact-right", "knock": "interact-right",
	"strum": "interact-right", "tinker": "interact-right",
}
const LOOPING := ["idle", "walk", "sprint", "sit", "interact-right"]

var _model: Node3D
var _player: AnimationPlayer
var _hand: BoneAttachment3D
var _clip := ""


## The character for `model_id` (e.g. "female-a"), or null if its file is
## missing (the townsperson then gets the built-in CharacterLook).
static func create(model_id: String) -> MiniCharacterLook:
	var path := DIR + "character-%s.glb" % model_id
	if not ResourceLoader.exists(path):
		push_warning("MiniCharacterLook: %s is missing." % path)
		return null
	var scene := load(path) as PackedScene
	var model := scene.instantiate() as Node3D if scene else null
	if model == null:
		push_warning("MiniCharacterLook: couldn't load %s." % path)
		return null
	var look := MiniCharacterLook.new()
	look.name = "Look"
	model.rotation.y = PI  # the kit's characters face +z
	model.scale = Vector3.ONE * (HEIGHT / MODEL_HEIGHT)
	look.add_child(model)
	look._model = model
	look._player = model.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer
	if look._player:
		for clip: String in LOOPING:
			if look._player.has_animation(clip):
				look._player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		if look._player.has_animation("idle"):  # posed from the start, even while the game is paused
			look._player.play("idle")
			look._player.advance(0.0)
			look._clip = "idle"
	var skeleton := model.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	if skeleton and skeleton.find_bone("arm-right") >= 0:
		look._hand = BoneAttachment3D.new()
		look._hand.bone_name = "arm-right"
		skeleton.add_child(look._hand)
	return look


func hold(kind: String) -> void:
	if _prop:
		_prop.queue_free()
		_prop = null
	held = kind
	if kind.is_empty() or _hand == null:
		return
	_prop = CharacterLook.prop_for(kind)
	# Into the hand at the end of the arm (bone space is at file scale).
	_prop.scale = Vector3.ONE / scale_to_metres()
	_prop.position = Vector3(-0.2, -0.05, 0.08)
	_hand.add_child(_prop)


func scale_to_metres() -> float:
	return HEIGHT / MODEL_HEIGHT


## Same signature as CharacterLook.animate: look_pitch and lean aren't used.
func animate(_delta: float, pose: String, speed: float, _look_pitch := 0.0, _lean := 0.0) -> void:
	if _player == null:
		return
	var clip: String = CLIPS.get(pose, "idle")
	var rate := 1.0
	if pose == "walk":
		if speed > (WALK_ANIM_SPEED + SPRINT_ANIM_SPEED) / 2.0:
			clip = "sprint"
			rate = speed / SPRINT_ANIM_SPEED
		else:
			rate = maxf(0.4, speed / WALK_ANIM_SPEED)
	if not _player.has_animation(clip):
		clip = "idle"
	if clip != _clip:
		_clip = clip
		_player.play(clip, BLEND)
		_model.position.y = SIT_LIFT if clip == "sit" else 0.0
	_player.speed_scale = rate
