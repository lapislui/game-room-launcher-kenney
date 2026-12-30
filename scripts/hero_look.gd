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
## Moves played on top. The model's own only use the upper body. HeroMoves' use
## the legs too while you stand still.
const ACTIONS := ["cast", "punch", "throw", "pickup", "hurt"]
const MOVE_IN := 0.05  # seconds to get into a move, and out of it
const MOVE_OUT := 0.28
const LEGS := ["pelvis", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"]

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
var _slots := {}  # move -> the inputs to play it from, taken in turn
var _lengths := {}
## A move it falls back to when it isn't doing anything else: riding, being
## carried. "" for none.
var resting := "":
	set(value):
		if value != resting and _move == resting and _move_held:
			_move_held = false
			_move_left = 0.0
		resting = value
var _move := ""
var _move_left := 0.0
var _move_held := false
var _move_in := 0.0  # how much of the upper body the move has
var _legs_in := 0.0
var _turns := 0
var _switches: Array[AnimationNodeTransition] = []
var outfit: Outfit
var _plain: MeshInstance3D  # hero.glb's own body
var _glasses := true
var _headphones := true
var _layers := 1
var _held_thing: BoneAttachment3D
var _shadow_only := false
var _armed := ""
var _sword: BoneAttachment3D
var stands_on: CollisionObject3D  # whose body this is, for feet that fit the ground (null: they don't)
var reach: LimbReach
var _hitch := 0.0


## Tilts the neck and head to where you look, on top of the animation.
class HeadTurn:
	extends SkeletonModifier3D
	var pitch := 0.0
	var aim := 0.0  # how far the chest (and so the arms) follows where you look
	var bones: Array[int] = []
	var chest: Array[int] = []

	func _process_modification_with_delta(_delta: float) -> void:
		var skeleton := get_skeleton()
		if skeleton == null:
			return
		if absf(aim) > 0.01:
			for bone in chest:
				var bent := skeleton.get_bone_global_pose(bone)
				bent.basis = Basis(Vector3.RIGHT, -aim / chest.size()) * bent.basis
				skeleton.set_bone_global_pose(bone, bent)
		if absf(pitch) < 0.01:
			return
		for bone in bones:
			var pose := skeleton.get_bone_global_pose(bone)
			pose.basis = Basis(Vector3.RIGHT, -pitch / bones.size()) * pose.basis
			skeleton.set_bone_global_pose(bone, pose)


## The hero in an outfit, or null if the model is missing or broken.
static func create(wearing := "you") -> HeroLook:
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
	look.wear(wearing)
	return look


## Changes clothes: an Outfit's name, or "" for the plain MakeHuman body.
func wear(wearing: String) -> void:
	if (outfit.name if outfit else "") == wearing:
		return
	var next := Outfit.wear(wearing, _skeleton, _layers) if wearing != "" else null
	if next == null and wearing != "":
		return  # keep what's on
	if outfit:
		outfit.take_off()
	outfit = next
	_plain.visible = outfit == null
	_show_extras()
	set_shadow_only(_shadow_only)


## Glasses and headphones, if the outfit has them.
func set_extras(glasses: bool, headphones: bool) -> void:
	_glasses = glasses
	_headphones = headphones
	_show_extras()


func _show_extras() -> void:
	if outfit:
		outfit.show_part("Glasses", _glasses)
		outfit.show_part("Headphones", _headphones)


func _set_up(model: Node3D, player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	_model = model
	_skeleton = skeleton
	_plain = skeleton.find_children("*", "MeshInstance3D", true, false).front()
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
	for bone: String in ["spine_01", "spine_02", "spine_03"]:
		if skeleton.find_bone(bone) >= 0:
			_turner.chest.append(skeleton.find_bone(bone))
	skeleton.add_child(_turner)
	reach = LimbReach.new()
	reach.find_bones(skeleton)
	skeleton.add_child(reach)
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
	var root_path := String(player.get_node(player.root_node).get_path_to(skeleton))
	var made := HeroMoves.build(skeleton, root_path)
	if made.is_empty():
		push_warning("HeroLook: the casting moves don't fit this skeleton; using the one it came with.")
	else:
		var library := AnimationLibrary.new()
		for id: String in made:
			library.add_animation(id, made[id])
		player.add_animation_library("moves", library)
	# Two inputs for every move, so it can blend into itself.
	var clips: Array[String] = []
	for id: String in ACTIONS:
		_slots[id] = [clips.size(), clips.size() + 1]
		_lengths[id] = player.get_animation(id).length
		clips.append_array([id, id])
	for id: String in HeroMoves.MOVES:
		if made.is_empty():
			_slots[id] = _slots["cast"]
			_lengths[id] = _lengths["cast"]
			continue
		_slots[id] = [clips.size(), clips.size() + 1]
		_lengths[id] = float(HeroMoves.MOVES[id]["long"])
		clips.append_array(["moves/" + id, "moves/" + (id + "_other" if made.has(id + "_other") else id)])
	var upper := _with_moves(blend, "upper", clips, "rate")
	var legs := _with_moves(blend, "legs", clips, "upper")
	var spine := skeleton.find_bone("spine_01")
	for bone in skeleton.get_bone_count():
		var up := bone
		while up >= 0 and up != spine:
			up = skeleton.get_bone_parent(up)
		var id := skeleton.get_bone_name(bone)
		if up == spine:
			upper.set_filter_path(NodePath("%s:%s" % [root_path, id]), true)
		elif LEGS.has(id):
			legs.set_filter_path(NodePath("%s:%s" % [root_path, id]), true)
	blend.connect_node("output", 0, "legs")
	return blend


## Lays the moves over `under`, on the bones the returned node lets through.
func _with_moves(blend: AnimationNodeBlendTree, id: String, clips: Array[String], under: String) -> AnimationNodeBlend2:
	var moves := AnimationNodeTransition.new()
	moves.input_count = clips.size()
	_switches.append(moves)
	blend.add_node(id + "_moves", moves)
	for i in clips.size():
		var node := AnimationNodeAnimation.new()
		node.animation = clips[i]
		moves.set_input_name(i, str(i))
		moves.set_input_reset(i, true)
		blend.add_node("%s_%d" % [id, i], node)
		blend.connect_node(id + "_moves", i, "%s_%d" % [id, i])
	var over := AnimationNodeBlend2.new()
	over.filter_enabled = true
	blend.add_node(id, over)
	blend.connect_node(id, 0, under)
	blend.connect_node(id, 1, id + "_moves")
	return over


func _add_clip(blend: AnimationNodeBlendTree, clip: String) -> void:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	blend.add_node(clip, node)


func _play(clip: String) -> void:
	if clip == _clip:
		return
	_clip = clip
	_tree.set("parameters/base/transition_request", clip)


## `keep` holds it until `let_go`.
func act(what: String, keep := false) -> void:
	if not _slots.has(what):
		return
	if keep and _move_held and _move == what:
		return
	_turns += 1
	for switch in _switches:  # blend from a move that's still going, not from an old one
		switch.xfade_time = 0.06 if _move_in > 0.1 else 0.0
	_move = what
	_move_held = keep
	_move_left = _lengths[what]
	_move_in = maxf(_move_in, 0.05)
	var slot: int = _slots[what][_turns % 2]
	for part: String in ["upper", "legs"]:
		_tree.set("parameters/%s_moves/transition_request" % part, str(slot))


func let_go() -> void:
	if _move_held and _move != resting:
		_move_held = false
		_move_left = 0.0


## The move playing now ("" when it's over), for the tests.
func move_name() -> String:
	return _move


func _blend_moves(delta: float, still: bool) -> void:
	if not _move_held:
		_move_left = maxf(0.0, _move_left - delta)
		if not resting.is_empty() and _move_left <= MOVE_OUT * 0.4:
			act(resting, true)
	var on := _move_held or _move_left > MOVE_OUT * 0.4
	_move_in = move_toward(_move_in, 1.0 if on else 0.0, delta / (MOVE_IN if on else MOVE_OUT))
	if _move_in <= 0.0:
		_move = ""
	var legs_on := on and still and not ACTIONS.has(_move)
	_legs_in = move_toward(_legs_in, 1.0 if legs_on else 0.0, delta / (0.08 if legs_on else 0.18))
	_tree.set("parameters/upper/blend_amount", smoothstep(0.0, 1.0, _move_in))
	_tree.set("parameters/legs/blend_amount", smoothstep(0.0, 1.0, _legs_in))


## Where somebody on this body's back is: `at` is from its feet as it stands
## straight (up, and +z behind), and follows the chest from there.
func on_back(at: Vector3) -> Transform3D:
	var chest := _skeleton.find_bone("spine_03")
	var bent := _skeleton.get_bone_global_pose(chest) * _skeleton.get_bone_global_rest(chest).affine_inverse()
	var there := _skeleton.global_transform * bent * Transform3D(Basis(Vector3.UP, PI), Vector3(at.x, at.y, -at.z))
	return there.orthonormalized()


## The clip playing now, for the tests.
func clip_name() -> String:
	return _clip


func animate(delta: float, pose: String, speed: float, look_pitch := 0.0, lean := 0.0) -> void:
	if outfit:
		outfit.animate(delta)
	_update_hitch(delta)
	_reach_out(delta, pose, speed)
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
	_blend_moves(delta, pose == "stand" and _landing <= 0.0)
	# Casting, the arms go up or down with your aim.
	var aiming := 0.0 if lying or _move.is_empty() or ACTIONS.has(_move) or _move == "hang" or _move == resting else _move_in
	_turner.aim = lerpf(_turner.aim, clampf(look_pitch * 0.75, -0.6, 0.8) * aiming, minf(1.0, delta * 16.0))
	_turner.pitch = lerpf(_turner.pitch, 0.0 if lying else clampf(look_pitch * 0.6, -0.7, 0.7) * (1.0 - 0.7 * aiming), k)
	hips.position.y = (_skeleton.get_bone_global_pose(_pelvis).origin.y * SCALE + _model.position.y) if _pelvis >= 0 else 0.92


## Stops mid-move for a moment, as a blade does in what it hits.
func hitch(seconds: float) -> void:
	_hitch = seconds
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func _update_hitch(delta: float) -> void:
	if _hitch > 0.0:
		_hitch -= delta
		if _hitch <= 0.0:
			_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


## Feet onto the ground under each of them, and hands onto what's in them.
func _reach_out(delta: float, pose: String, speed: float) -> void:
	var k := minf(1.0, delta * 12.0)
	var planted: bool = Polish.on and stands_on != null and not _shadow_only and (pose == "stand" or pose == "walk" and speed < SPRINT_FROM) and is_inside_tree()
	reach.feet = lerpf(reach.feet, 1.0 if planted else 0.0, k)
	if planted:
		var space := get_world_3d().direct_space_state
		for side in 2:
			var foot := reach.foot_at(side)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(foot.x, global_position.y + 0.5, foot.z), Vector3(foot.x, global_position.y - 0.5, foot.z))
			ray.exclude = [stands_on.get_rid()]
			var hit := space.intersect_ray(ray)
			var off := 0.0
			var facing := Vector3.UP
			if not hit.is_empty() and not hit["collider"] is RigidBody3D and (hit["normal"] as Vector3).y > 0.6:
				off = clampf(hit["position"].y - global_position.y, -LimbReach.REACH_DOWN, LimbReach.REACH_UP)
				facing = (_skeleton.global_basis.inverse() * (hit["normal"] as Vector3)).normalized()
			reach.ground[side] = lerpf(reach.ground[side], off / SCALE, k)
			reach.normals[side] = (reach.normals[side] as Vector3).slerp(facing, k).normalized()
	var both := Polish.on and _move == "slash_down" and _sword != null
	for side in 2:
		var on_tablet := Polish.on and held == "tablet" and _held_thing != null
		if on_tablet:
			reach.hands[side] = _tablet_edge.bind(side)
		elif both and side == 0:
			reach.hands[side] = _by_right_hand
		reach.hands_in[side] = lerpf(reach.hands_in[side], 1.0 if on_tablet or both and side == 0 else 0.0, k)


func _tablet_edge(side: int) -> Vector3:
	if _held_thing == null or _held_thing.get_child_count() == 0:
		return _skeleton.get_bone_global_pose(_skeleton.find_bone("hand_l" if side == 0 else "hand_r")).origin
	var tablet := _held_thing.get_child(0) as Node3D
	return _skeleton.get_bone_global_pose(_skeleton.find_bone("spine_03")) * (tablet.transform * Vector3(0.155 if side == 0 else -0.155, -0.02, 0.05))


## On the hilt, under the right one.
func _by_right_hand() -> Vector3:
	var right := _skeleton.get_bone_global_pose(_skeleton.find_bone("hand_r"))
	var index := _skeleton.get_bone_global_pose(_skeleton.find_bone("index_01_r")).origin
	var little := _skeleton.get_bone_global_pose(_skeleton.find_bone("pinky_01_r")).origin
	return right.origin + (little - index).normalized() * 0.1


## Only Synvy's tablet: you hold real items in first person.
func hold(kind: String) -> void:
	held = kind
	if _held_thing:
		_held_thing.queue_free()
		_held_thing = null
	if kind != "tablet":
		return
	_held_thing = BoneAttachment3D.new()
	_skeleton.add_child(_held_thing)
	_held_thing.bone_name = "spine_03"
	var tablet := Node3D.new()
	_held_thing.add_child(tablet)
	# Placed as if she stood, in front of her where the "read" move has the hands.
	var bone := _skeleton.get_bone_global_rest(_skeleton.find_bone("spine_03"))
	tablet.transform = bone.affine_inverse() * Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0, 1.17, 0.39))
	tablet.add_child(Build.box_mesh(Vector3(0.24, 0.012, 0.17), Build.material(Color(0.1, 0.11, 0.14), 0.4)))
	tablet.add_child(Build.box_mesh(Vector3(0.215, 0.004, 0.145), Build.glow_material(Color(0.45, 0.85, 1.0), 0.7), Vector3(0, 0.007, 0)))


## A sword in your right hand ("" puts it away). Seen from behind only.
func arm(id: String) -> void:
	if id == _armed:
		return
	_armed = id
	if _sword:
		_sword.queue_free()
		_sword = null
	if id.is_empty():
		return
	_sword = BoneAttachment3D.new()
	_skeleton.add_child(_sword)
	_sword.bone_name = "hand_r"
	var at := func(bone: String) -> Vector3: return _skeleton.get_bone_global_rest(_skeleton.find_bone(bone)).origin
	var wrist: Vector3 = at.call("hand_r")
	var along: Vector3 = ((at.call("middle_01_r") as Vector3) - wrist)
	var blade: Vector3 = ((at.call("index_01_r") as Vector3) - (at.call("pinky_01_r") as Vector3)).normalized()
	var palm := blade.cross(along).normalized()
	var grip := Transform3D(Basis(palm.cross(blade).cross(blade).normalized() * -1.0, blade, palm.cross(blade).normalized()).orthonormalized(), wrist + along * 0.95 + palm * 0.035)
	var look := ItemDB.model(id)
	look.transform = _skeleton.get_bone_global_rest(_skeleton.find_bone("hand_r")).affine_inverse() * grip
	_sword.add_child(look)
	for mesh: GeometryInstance3D in look.find_children("*", "GeometryInstance3D", true, false):
		mesh.layers = _layers


func set_layers(layer: int) -> void:
	_layers = layer
	super.set_layers(layer)


func set_shadow_only(on: bool) -> void:
	_shadow_only = on
	super.set_shadow_only(on)
