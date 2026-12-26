extends SceneTree
## Checks the casting moves: every form has one, the hands and feet get where
## they're told, walking keeps the legs, and held moves last until you let go.
##   godot --headless --fixed-fps 60 --path . --script res://tests/moves_test.gd

var _failures := 0
var _look: HeroLook


func _initialize() -> void:
	_run.call_deferred()


func _check(good: bool, text: String) -> void:
	if not good:
		_failures += 1
		print("FAIL: ", text)


func _run() -> void:
	_check_book()
	var before := Time.get_ticks_msec()
	_look = HeroLook.create()
	print("the body took %d ms to make" % (Time.get_ticks_msec() - before))
	if _look == null:
		_check(false, "no hero model")
	else:
		root.add_child(_look)
		_look._tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_check(_look._slots["jab"] != _look._slots["cast"], "the moves weren't made")
		_check_reach()
		_check_playing()
	_check(HeroMoves.build(Skeleton3D.new(), "x").is_empty(), "moves made for a skeleton that has no bones")
	print("MOVES TEST PASSED" if _failures == 0 else "MOVES TEST FAILED")
	quit(mini(_failures, 1))


func _check_book() -> void:
	var used := {}
	for power in PowerBook.LIST:
		for form: Dictionary in power["forms"]:
			var casts: Array = PowerBook.CASTS.get(form["id"], [])
			_check(casts.size() == 2, "%s has no moves" % form["id"])
			for id: String in casts:
				_check(id.is_empty() or HeroMoves.MOVES.has(id), "%s uses %s, which isn't a move" % [form["id"], id])
				used[id] = true
	for id: String in HeroMoves.MOVES:
		_check(used.has(id) or id in ["grasp", "hang", "read", "wave", "wave_up", "ride", "ride_behind", "piggyback", "carry", "slash", "slash_back", "slash_down"], "nothing uses the %s move" % id)
		var move: Dictionary = HeroMoves.MOVES[id]
		_check(float(move["long"]) >= float((move["keys"] as Array)[-1]["t"]), "%s ends before its last pose" % id)


func _step(count: int, pose := "stand", speed := 0.0) -> void:
	for i in count:
		_look.animate(1.0 / 60.0, pose, speed)
		_look._tree.advance(1.0 / 60.0)


func _bone(id: String) -> Vector3:
	return _look._skeleton.get_bone_global_pose(_look._skeleton.find_bone(id)).origin


## At the end of each move the wrists are where the last pose puts them (or as
## near as the arm is long), and the feet are on the ground.
func _check_reach() -> void:
	for id: String in HeroMoves.MOVES:
		var move: Dictionary = HeroMoves.MOVES[id]
		var animations := ["moves/" + id]
		if move.get("sides", false):
			animations.append("moves/%s_other" % id)
		for clip: String in animations:
			var other := clip.ends_with("_other")
			var want := {"l": HeroMoves.STAND["l"], "r": HeroMoves.STAND["r"]}
			for key: Dictionary in move["keys"]:
				want.merge(key, true)
			var player := _look._model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
			_look._tree.active = false
			player.play(clip)
			player.seek(float(move["long"]), true)
			for side: String in ["l", "r"]:
				var from: String = side if not other else ("r" if side == "l" else "l")
				var goal: Vector3 = (want[from] as Vector3) * Vector3(1.0 if side == "l" else -1.0, 1, 1)
				var shoulder := _bone("upperarm_" + side)
				var arm := (_bone("lowerarm_" + side) - shoulder).length() + (_bone("hand_" + side) - _bone("lowerarm_" + side)).length()
				var short := maxf(0.0, goal.distance_to(shoulder) - arm)
				_check(_bone("hand_" + side).distance_to(goal) < short + 0.04, "%s: the %s hand is %.2f m off" % [clip, side, _bone("hand_" + side).distance_to(goal)])
				_check(short < 0.16, "%s: the %s hand is asked to go %.2f m too far" % [clip, side, short])
				var foot := _bone("foot_" + side)
				var lifted: float = (want.get("f" + from, Vector3.ZERO) as Vector3).y  # off the ground only if the pose says so
				_check(absf(foot.y - 0.079 - lifted) < 0.03, "%s: the %s foot is %.2f m off its place" % [clip, side, foot.y - 0.079 - lifted])
			_look._tree.active = true


func _check_playing() -> void:
	_step(30)
	var hip := _bone("pelvis").y
	_look.act("slam")
	_step(16)
	_check(_bone("pelvis").y < hip - 0.2, "standing still, a slam should bend the knees")
	_step(120)
	_check(_look.move_name().is_empty() and absf(_bone("pelvis").y - hip) < 0.05, "you should stand up again after a slam")
	_look.act("raise")  # its first moment, with nothing of the slam left in it
	_look._tree.set("parameters/legs/blend_amount", 1.0)
	for i in 2:
		_look._tree.advance(0.001)
	_check(_bone("pelvis").y > 0.75, "a new move should not start from the one before (hips at %.2f)" % _bone("pelvis").y)
	_step(90)
	_step(30, "walk", 4.0)
	_look.act("push")
	_step(12, "walk", 4.0)
	_check(_bone("hand_l").z > 0.35 and _bone("hand_r").z > 0.35, "both hands should push while you jog (%.2f, %.2f)" % [_bone("hand_l").z, _bone("hand_r").z])
	_check(_look._legs_in == 0.0, "the legs should keep jogging")
	_step(90)
	_look.act("jab")
	_step(9)
	var first := _bone("hand_l").z > _bone("hand_r").z
	_look.act("jab")
	_step(9)
	_check(first != (_bone("hand_l").z > _bone("hand_r").z), "punches should take turns")
	_look.act("aim", true)
	_step(200)
	_check(_look.move_name() == "aim" and _bone("hand_r").z > 0.35, "a held beam should keep your hands up")
	_look.let_go()
	_step(40)
	_check(_look.move_name().is_empty(), "letting go should end it")
	for i in 30:  # firing as fast as it goes: never a gap
		if i % 8 == 0:
			_look.act("jab")
		_step(1)
	_check(_look._move_in > 0.95, "quick fire should not drop the arms in between")
	_step(90)
	_look.act("no such move")
	_check(_look.move_name().is_empty(), "an unknown move should do nothing")
