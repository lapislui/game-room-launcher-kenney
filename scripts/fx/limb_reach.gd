class_name LimbReach
extends SkeletonModifier3D
## Feet that stand on what's under them and hands that reach what they hold
## (inverse kinematics), worked out on top of the animation each frame.

const LEGS := [["thigh_l", "calf_l", "foot_l"], ["thigh_r", "calf_r", "foot_r"]]
const ARMS := [["upperarm_l", "lowerarm_l", "hand_l"], ["upperarm_r", "lowerarm_r", "hand_r"]]
const REACH_UP := 0.42  # how much higher than the other one a foot can stand
const REACH_DOWN := 0.4

## How far each foot's ground is from where the body stands, in the skeleton's
## space, and which way that ground faces.
var ground := [0.0, 0.0]
var normals := [Vector3.UP, Vector3.UP]
var feet := 0.0  # 0..1: how much the feet follow the ground
## Where each wrist goes (a Callable giving a spot in the skeleton's space), and how much.
var hands: Array[Callable] = [Callable(), Callable()]
var hands_in := [0.0, 0.0]
var _legs: Array = []
var _arms: Array = []
var _pelvis := -1


func find_bones(skeleton: Skeleton3D) -> void:
	name = "LimbReach"
	_pelvis = skeleton.find_bone("pelvis")
	for pair: Array in [[LEGS, _legs], [ARMS, _arms]]:
		for limb: Array in pair[0]:
			(pair[1] as Array).append(limb.map(func(bone: String) -> int: return skeleton.find_bone(bone)))


## Where a foot is now, in the world.
func foot_at(side: int) -> Vector3:
	var skeleton := get_skeleton()
	return skeleton.global_transform * skeleton.get_bone_global_pose(_legs[side][2]).origin


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _pelvis < 0:
		return
	if feet > 0.01:
		_plant(skeleton)
	for side in 2:
		if float(hands_in[side]) > 0.01 and hands[side].is_valid():
			var wrist := skeleton.get_bone_global_pose(_arms[side][2])
			bend(skeleton, _arms[side], wrist.origin.lerp(hands[side].call(), hands_in[side]), wrist.basis)


func _plant(skeleton: Skeleton3D) -> void:
	var goals: Array[Transform3D] = []
	for side in 2:
		var foot := skeleton.get_bone_global_pose(_legs[side][2])
		foot.origin.y += float(ground[side]) * feet
		var tilt := Quaternion(Vector3.UP, normals[side])
		foot.basis = Basis(Quaternion.IDENTITY.slerp(tilt, feet)) * foot.basis
		goals.append(foot)
	# The hips come down to the lower foot, or that leg couldn't reach.
	var drop := minf(0.0, minf(ground[0], ground[1])) * feet
	var hips := skeleton.get_bone_global_pose(_pelvis)
	hips.origin.y += drop
	skeleton.set_bone_global_pose(_pelvis, hips)
	for side in 2:
		bend(skeleton, _legs[side], goals[side].origin, goals[side].basis)


## Two bones and an end: turns the first two so the end lands on `goal`,
## bending the way it already bends.
static func bend(skeleton: Skeleton3D, limb: Array, goal: Vector3, end_basis: Basis) -> void:
	var a := skeleton.get_bone_global_pose(limb[0])
	var b := skeleton.get_bone_global_pose(limb[1])
	var c := skeleton.get_bone_global_pose(limb[2])
	var upper := a.origin.distance_to(b.origin)
	var lower := b.origin.distance_to(c.origin)
	var to := goal - a.origin
	var far := clampf(to.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.999)
	if to.length() < 0.01:
		return
	var way := to.normalized()
	var old_way := (c.origin - a.origin).normalized()
	var elbow := b.origin - a.origin
	var pole := Quaternion(old_way, way) * (elbow - old_way * elbow.dot(old_way))
	pole -= way * pole.dot(way)
	if pole.length() < 0.001:
		pole = Vector3.BACK - way * way.z
	var along := (upper * upper + far * far - lower * lower) / (2.0 * far)
	var middle := a.origin + way * along + pole.normalized() * sqrt(maxf(0.0, upper * upper - along * along))
	a.basis = Basis(Quaternion((b.origin - a.origin).normalized(), (middle - a.origin).normalized())) * a.basis
	skeleton.set_bone_global_pose(limb[0], a)
	var end := a.origin + way * far
	var b_now := skeleton.get_bone_global_pose(limb[1])
	var c_now := skeleton.get_bone_global_pose(limb[2])
	b_now.basis = Basis(Quaternion((c_now.origin - b_now.origin).normalized(), (end - b_now.origin).normalized())) * b_now.basis
	skeleton.set_bone_global_pose(limb[1], b_now)
	skeleton.set_bone_global_pose(limb[2], Transform3D(end_basis, skeleton.get_bone_global_pose(limb[2]).origin))
