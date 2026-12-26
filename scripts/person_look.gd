class_name PersonLook
extends CharacterLook
## A townsperson's body, drawn like you and Synvy: a model from
## assets/models/people/ (made by tools/hero/people.py) on hero.glb's skeleton,
## played with hero.glb's animations. Takes the same calls as CharacterLook.
## Dressed the first time they're near you, so people you never meet cost
## nothing. Origin at the feet, facing -Z.

const FOLDER := "res://assets/models/people/%s.glb"
const SCALE := 0.97
const BLEND := 0.2
## Pose: [the clip for the whole body, a HeroMoves move for the arms].
const CLIPS := {
	"stand": ["idle", ""], "stand_other": ["idle", ""], "walk": ["walk", ""], "jog": ["jog", ""], "sit": ["sit", ""], "sit_read": ["sit", "read"], "sit_sip": ["sit", "read"],
	"sit_wave": ["sit", "wave"], "wave": ["idle", "wave"], "knock": ["idle", "grasp"], "strum": ["idle", "read"], "tinker": ["idle", "read"],
}
const STRIDE := {"walk": 1.25, "jog": 4.4}
const JOG_FROM := 2.4
const ARMS_IN := 0.17  # radians

static var _library: AnimationLibrary  # everyone's, made once

var _model: Node3D
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _file := ""
var _clip := ""
var _outfit: Outfit
var _shadows := true


static func file_for(who: String) -> String:
	return FOLDER % who.to_lower().replace(".", "").replace(" ", "_")


## The person called `who`, or null if they have no model.
static func create(who: String) -> PersonLook:
	var file := file_for(who)
	if not ResourceLoader.exists(file) or not ResourceLoader.exists(HeroLook.PATH):
		return null
	var scene := load(HeroLook.PATH) as PackedScene
	var model := scene.instantiate() as Node3D if scene else null
	var player := model.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer if model else null
	var skeleton := model.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D if model else null
	if player == null or skeleton == null:
		push_warning("PersonLook: couldn't load %s." % HeroLook.PATH)
		if model:
			model.free()
		return null
	for plain: Node in skeleton.find_children("*", "MeshInstance3D", true, false):
		plain.free()  # the MakeHuman body
	var look := PersonLook.new()
	look.name = "Look"
	look._file = file
	look._model = model
	look._skeleton = skeleton
	look._player = player
	model.rotation.y = PI  # glTF characters face +z
	model.scale = Vector3.ONE * SCALE
	look.add_child(model)
	if _library == null:
		_library = _make_library(player, skeleton)
	player.add_animation_library("town", _library)
	look._play("stand")
	player.seek(randf() * 2.0, true)  # not all breathing in step
	return look


static func _make_library(player: AnimationPlayer, skeleton: Skeleton3D) -> AnimationLibrary:
	var out := AnimationLibrary.new()
	var path := String(player.get_node(player.root_node).get_path_to(skeleton))
	var moves := HeroMoves.build(skeleton, path)
	var spine := skeleton.find_bone("spine_01")
	for pose: String in CLIPS:
		var clip := player.get_animation(CLIPS[pose][0]).duplicate(true) as Animation
		clip.loop_mode = Animation.LOOP_LINEAR
		var move := moves.get(CLIPS[pose][1]) as Animation
		if move:  # the arms and chest come from the move, repeated to fill the clip
			for track in range(clip.get_track_count() - 1, -1, -1):
				if _above(skeleton, clip.track_get_path(track), spine):
					clip.remove_track(track)
			var rounds := maxi(1, roundi(clip.length / move.length))
			clip.length = move.length * rounds
			for track in move.get_track_count():
				if move.track_get_type(track) != Animation.TYPE_ROTATION_3D or not _above(skeleton, move.track_get_path(track), spine):
					continue
				var to := clip.add_track(Animation.TYPE_ROTATION_3D)
				clip.track_set_path(to, move.track_get_path(track))
				for turn in rounds:
					for key in move.track_get_key_count(track):
						clip.rotation_track_insert_key(to, turn * move.length + move.track_get_key_time(track, key), move.track_get_key_value(track, key))
		else:
			_relax(clip, skeleton)
			if CLIPS[pose][0] == "idle":
				_sway(clip, skeleton, 1.0 if pose == "stand" else -1.0)
		out.add_animation(pose, clip)
	return out


## The clips hold the arms out, clear of a big costume; townspeople let them hang.
static func _relax(clip: Animation, skeleton: Skeleton3D) -> void:
	for side: String in ["l", "r"]:
		var parent := skeleton.get_bone_global_rest(skeleton.find_bone("clavicle_" + side)).basis.orthonormalized()
		var turn := Basis(Vector3.BACK, ARMS_IN * (-1.0 if side == "l" else 1.0))
		var fix := (parent.inverse() * turn * parent).get_rotation_quaternion()
		for track in clip.get_track_count():
			if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and clip.track_get_path(track).get_concatenated_subnames() == "upperarm_" + side:
				for key in clip.track_get_key_count(track):
					clip.track_set_key_value(track, key, fix * (clip.track_get_key_value(track, key) as Quaternion))


## Weight on one leg, one elbow bent more than the other, head a little on one side.
static func _sway(clip: Animation, skeleton: Skeleton3D, way: float) -> void:
	for lean: Array in [["spine_01", 0.05], ["spine_03", -0.08], ["head", 0.06]]:
		_turn(clip, skeleton, lean[0], Basis(Vector3.BACK, float(lean[1]) * way))
	_turn(clip, skeleton, "spine_02", Basis(Vector3.UP, 0.10 * way))
	for side: String in ["l", "r"]:
		var arm := skeleton.get_bone_global_rest(skeleton.find_bone("hand_" + side)).origin - skeleton.get_bone_global_rest(skeleton.find_bone("lowerarm_" + side)).origin
		var bend := 0.55 if (side == "l") == (way > 0.0) else 0.25
		_turn(clip, skeleton, "lowerarm_" + side, Basis(arm.cross(Vector3.BACK).normalized(), bend))


## Turns a bone, in the model's own directions, all through a clip.
static func _turn(clip: Animation, skeleton: Skeleton3D, bone: String, turn: Basis) -> void:
	var index := skeleton.find_bone(bone)
	var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(index)).basis.orthonormalized()
	var fix := (parent.inverse() * turn * parent).get_rotation_quaternion()
	for track in clip.get_track_count():
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and clip.track_get_path(track).get_concatenated_subnames() == bone:
			for key in clip.track_get_key_count(track):
				clip.track_set_key_value(track, key, fix * (clip.track_get_key_value(track, key) as Quaternion))


static func _above(skeleton: Skeleton3D, path: NodePath, from: int) -> bool:
	var bone := skeleton.find_bone(path.get_concatenated_subnames())
	while bone >= 0 and bone != from:
		bone = skeleton.get_bone_parent(bone)
	return bone >= 0


func _play(pose: String) -> void:
	if pose == _clip:
		return
	_clip = pose
	_player.play("town/" + pose, BLEND)


## Puts the clothes, hair and face on.
func dress() -> void:
	if _outfit == null:
		_outfit = Outfit.wear_file(_file, _skeleton, DayNight.OUTSIDE)
		set_shadows(_shadows)


func dressed() -> bool:
	return _outfit != null


func set_shadows(on: bool) -> void:
	_shadows = on
	if _outfit:
		for mesh in _outfit.parts:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func hold(kind: String) -> void:
	if _prop:
		_prop.queue_free()
		_prop = null
	held = kind
	if kind.is_empty():
		return
	var hand := BoneAttachment3D.new()
	_skeleton.add_child(hand)
	hand.bone_name = "spine_03"
	# Between the hands, where the "read" arms have them.
	var bone := _skeleton.get_bone_global_rest(_skeleton.find_bone("spine_03"))
	var thing := CharacterLook.prop_for(kind)
	thing.transform = bone.affine_inverse() * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.17, 0.36))
	hand.add_child(thing)
	_prop = hand


func animate(delta: float, pose: String, speed: float, _look_pitch := 0.0, _lean := 0.0) -> void:
	dress()
	if _outfit:
		_outfit.animate(delta)
	var clip := pose if CLIPS.has(pose) else "stand"
	if clip == "stand" and _file.hash() % 2:
		clip = "stand_other"
	if pose == "walk" and speed > JOG_FROM:
		clip = "jog"
	_play(clip)
	_player.speed_scale = clampf(speed / float(STRIDE[clip]), 0.3, 2.2) if STRIDE.has(clip) else 1.0
