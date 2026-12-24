class_name HeroLook
extends CharacterLook
## Your own body: a modelled, rigged character (assets/models/hero/hero.glb,
## built in Blender by tools/hero) with real animations that blend into each
## other. Takes the same calls as CharacterLook, which stays as the fallback
## when the model is missing. Origin at the feet, facing -Z.

const PATH := "res://assets/models/hero/hero.glb"
const SCALE := 0.97  # 1.78 m with hair
const BLEND := 0.18
## Our poses as clips; walking, crouching and swimming depend on the speed.
const CLIPS := {
	"stand": "idle", "crouch": "crouch_idle", "slide": "slide", "crawl": "crawl", "swim": "swim_idle",
	"glide": "glide", "climb": "climb", "sit": "sit", "fall": "fall", "fly": "fly", "mantle": "mantle",
}
const LOOPING := ["idle", "walk", "jog", "sprint", "crouch_idle", "crouch_walk", "slide", "crawl",
	"swim", "swim_idle", "glide", "climb", "sit", "fall", "fly"]
const BASE := ["idle", "walk", "jog", "sprint", "crouch_idle", "crouch_walk", "slide", "crawl",
	"swim", "swim_idle", "glide", "climb", "sit", "fall", "fly", "mantle", "land"]
## The speed (m/s) each moving clip's feet match the ground at.
const STRIDE := {"walk": 1.25, "jog": 4.4, "sprint": 7.6, "crouch_walk": 1.0, "crawl": 0.8, "climb": 1.5, "swim": 2.2}
const JOG_FROM := 2.2
const SPRINT_FROM := 5.5
## Clips whose body has to sit higher or lower than they were made.
const LIFT := {"slide": 0.1, "swim": 0.15}
const HARD_LANDING := 0.6  # seconds in the air before landing bends the knees
const LANDING_TIME := 0.45
const MAX_TURN := 1.05  # how far the body turns towards a sideways step
## Moves played over whatever the legs are doing.
const ACTIONS := ["cast", "punch", "throw", "pickup", "hurt"]

var _model: Node3D
var _skeleton: Skeleton3D
var _tree: AnimationTree
var _turner: HeadTurn
var _pelvis := -1
var _clip := ""
var _air := 0.0
var _landing := 0.0
var _turn := 0.0
var _rate := 1.0


## Tilts the neck and head to where you look, on top of the animation.
class HeadTurn:
	extends SkeletonModifier3D
	var pitch := 0.0
	var bones: Array[int] = []

	func _process_modification_with_delta(_delta: float) -> void:
		var skeleton := get_skeleton()
		if skeleton == null or absf(pitch) < 0.01:
			return
		for bone in bones:
			var pose := skeleton.get_bone_global_pose(bone)
			pose.basis = Basis(Vector3.RIGHT, -pitch / bones.size()) * pose.basis
			skeleton.set_bone_global_pose(bone, pose)


## The hero, or null if the model is missing or broken.
static func create() -> HeroLook:
	if not ResourceLoader.exists(PATH):
		push_warning("HeroLook: %s is missing; using the built-in body." % PATH)
		return null
	var scene := load(PATH) as PackedScene
	var model := scene.instantiate() as Node3D if scene else null
	var player := model.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer if model else null
	var skeleton := model.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D if model else null
	if player == null or skeleton == null:
		push_warning("HeroLook: couldn't load %s; using the built-in body." % PATH)
		if model:
			model.free()
		return null
	for clip: String in BASE + ACTIONS:
		if not player.has_animation(clip):
			push_warning("HeroLook: the %s animation is missing; using the built-in body." % clip)
			model.free()
			return null
	var look := HeroLook.new()
	look._set_up(model, player, skeleton)
	return look


func _set_up(model: Node3D, player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	_model = model
	_skeleton = skeleton
	model.rotation.y = PI  # glTF characters face +z
	model.scale = Vector3.ONE * SCALE
	add_child(model)
	hips = Node3D.new()  # follows the pelvis, like the built-in body's
	hips.name = "Hips"
	add_child(hips)
	_pelvis = skeleton.find_bone("pelvis")
	for clip: String in LOOPING:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_turner = HeadTurn.new()
	_turner.name = "HeadTurn"
	for bone: String in ["neck_01", "head"]:
		if skeleton.find_bone(bone) >= 0:
			_turner.bones.append(skeleton.find_bone(bone))
	skeleton.add_child(_turner)
	_tree = AnimationTree.new()
	_tree.name = "AnimationTree"
	_tree.tree_root = _blend_tree(player, skeleton)
	model.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.active = true
	_play("idle")


## Which clip the body plays, how fast, and one action on top (upper body).
func _blend_tree(player: AnimationPlayer, skeleton: Skeleton3D) -> AnimationNodeBlendTree:
	var blend := AnimationNodeBlendTree.new()
	var base := AnimationNodeTransition.new()
	base.input_count = BASE.size()
	base.xfade_time = BLEND
	blend.add_node("base", base)
	for i in BASE.size():
		base.set_input_name(i, BASE[i])
		_add_clip(blend, BASE[i])
		blend.connect_node("base", i, BASE[i])
	blend.add_node("rate", AnimationNodeTimeScale.new())
	blend.connect_node("rate", 0, "base")
	var moves := AnimationNodeTransition.new()
	moves.input_count = ACTIONS.size()
	blend.add_node("moves", moves)
	for i in ACTIONS.size():
		moves.set_input_name(i, ACTIONS[i])
		_add_clip(blend, ACTIONS[i])
		blend.connect_node("moves", i, ACTIONS[i])
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.08
	shot.fadeout_time = 0.25
	shot.filter_enabled = true
	var root_path := String(player.get_node(player.root_node).get_path_to(skeleton))
	var spine := skeleton.find_bone("spine_01")
	for bone in skeleton.get_bone_count():
		var up := bone
		while up >= 0 and up != spine:
			up = skeleton.get_bone_parent(up)
		if up == spine:
			shot.set_filter_path(NodePath("%s:%s" % [root_path, skeleton.get_bone_name(bone)]), true)
	blend.add_node("act", shot)
	blend.connect_node("act", 0, "rate")
	blend.connect_node("act", 1, "moves")
	blend.connect_node("output", 0, "act")
	return blend


func _add_clip(blend: AnimationNodeBlendTree, clip: String) -> void:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	blend.add_node(clip, node)


func _play(clip: String) -> void:
	if clip == _clip:
		return
	_clip = clip
	_tree.set("parameters/base/transition_request", clip)


func act(what: String) -> void:
	if not ACTIONS.has(what):
		return
	_tree.set("parameters/moves/transition_request", what)
	_tree.set("parameters/act/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## The clip playing now, for the tests.
func clip_name() -> String:
	return _clip


func animate(delta: float, pose: String, speed: float, look_pitch := 0.0, lean := 0.0) -> void:
	if pose == "fall":
		_air += delta
	else:
		if _air > HARD_LANDING and pose == "stand":
			_landing = LANDING_TIME
		_air = 0.0
	_landing = maxf(0.0, _landing - delta) if pose == "stand" else 0.0
	var clip: String = CLIPS.get(pose, "idle")
	match pose:
		"walk":
			clip = "walk" if speed < JOG_FROM else ("jog" if speed < SPRINT_FROM else "sprint")
		"crouch":
			clip = "crouch_walk" if speed > 0.3 else "crouch_idle"
		"swim":
			clip = "swim" if speed > 0.5 else "swim_idle"
	if _landing > 0.0:
		clip = "land"
	_play(clip)
	# Feet keep up with the ground; walking backwards plays it backwards.
	var on_feet := pose == "walk" or pose == "crouch"
	var backwards := on_feet and travel.y > 0.1 and travel.y > absf(travel.x) * 0.5
	var rate := 1.0
	if STRIDE.has(clip):
		rate = clampf(speed / float(STRIDE[clip]), 0.0, 2.2)
		if backwards:
			rate = -rate
	elif clip == "land":
		rate = 1.6
	_rate = rate if signf(rate) != signf(_rate) else lerpf(_rate, rate, minf(1.0, delta * 10.0))
	_tree.set("parameters/rate/scale", _rate)
	# Turn towards where you're going, so stepping sideways isn't a glide.
	var turn := 0.0
	if on_feet and travel.length() > 0.3:
		var way := -travel if backwards else travel
		turn = clampf(atan2(-way.x, -way.y), -MAX_TURN, MAX_TURN)
	_turn = lerp_angle(_turn, turn, minf(1.0, delta * 10.0))
	var k := minf(1.0, delta * 10.0)
	_model.rotation.y = PI + _turn
	_model.rotation.z = lerpf(_model.rotation.z, lean * 0.25, k)
	_model.position.y = lerpf(_model.position.y, float(LIFT.get(clip, 0.0)), k)
	var lying := pose in ["crawl", "swim", "fly", "slide"]
	_turner.pitch = lerpf(_turner.pitch, 0.0 if lying else clampf(look_pitch * 0.6, -0.7, 0.7), k)
	hips.position.y = (_skeleton.get_bone_global_pose(_pelvis).origin.y * SCALE + _model.position.y) if _pelvis >= 0 else 0.92


func hold(_kind: String) -> void:
	pass  # you hold real items in first person
