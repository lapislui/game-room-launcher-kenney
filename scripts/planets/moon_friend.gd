class_name MoonFriend
extends Townsperson
## A friend from the island who has beamed up to the moon with a reminder (see
## MoonVisitors). They appear next to you, tell you, say what else you have
## on today, and beam home. Walk off and they appear beside you and say it
## again; for a ringing alarm they stay until you deal with it. E: got it.

const LIGHT := Color(0.45, 0.85, 1.0)
const FAR := 7.0  # further off than this they beam over to you
const STAY := 22.0
const REPEATS := 3
const AGAIN := 9.0  # seconds between calls while an alarm rings

var visitors: MoonVisitors
var _then: Array[Callable] = []  # what's still to say, in order
var _quiet := 0.0  # until the next of it
var _rang := false


func arrive(item: Dictionary, at: Vector3) -> void:
	job = item
	for part: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		part.layers = SynvyHelper.EVERY_LIGHT  # they can turn up in your rooms
	_land(at)
	remind("Hi! I beamed up to tell you. " if randf() < 0.5 else "There you are! ")


## Say the reminder (again: it's due now, or you walked off).
func remind(greeting: String) -> void:
	state = "stay"
	_stay = STAY
	_quiet = 0.7
	_then = [func() -> void:
			var words := reminder_words()
			say(greeting + words, 8.0)
			main.show_toast("%s: %s" % [person_name, words]),
		func() -> void: say(MoonVisitors.rest_of_today(main.planner, job), 8.0)]


func get_prompt() -> String:
	return "[E]  Got it, thanks %s" % person_name if state == "stay" else ""


func use(player: Node) -> void:
	if state == "stay":
		_leave("Great. See you back on the island!")
		player.did("talk")


func _physics_process(delta: float) -> void:
	_bubble_time -= delta
	_bubble.visible = _bubble_time > 0.0
	_pose_time -= delta
	_quiet -= delta
	var to: Vector3 = main.player.global_position - global_position
	_face(Vector2(to.x, to.z), delta)
	rotation.y = _heading
	look.animate(delta, "wave" if _pose_time > 0.0 else "stand", 0.0)
	if state == "leave":
		if _bubble_time <= 0.0:
			_flash()
			queue_free()
		return
	var ringing: bool = main.is_alarm_ringing() and int(main._alarm_item["id"]) == int(job["id"])
	if _rang and not ringing:
		_leave("Snoozed? I'll be back in a few minutes." if not str(job["snooze"]).is_empty() else "Right, I'll be off. Bye!")
		return
	_rang = ringing
	if not _job_still_on():
		_leave("Done already? Nice one!" if main.planner.items.has(job) else "Never mind, then. Bye!")
		return
	if to.length() > FAR and (ringing or _repeats < REPEATS):
		var spot: Variant = visitors.spot_by_you()
		if spot != null:
			_flash()
			_land(spot)
			_repeats += 1
			_then = [func() -> void: say("Don't forget: " + reminder_words(), 6.0)]
			_quiet = 0.5
			_stay = maxf(_stay, 10.0)
	if _quiet <= 0.0 and not _then.is_empty():
		(_then.pop_front() as Callable).call()
		_quiet = AGAIN
	elif _quiet <= 0.0 and ringing:
		_pose_time = 1.6
		say(reminder_words(), 6.0)
		_quiet = AGAIN
	_stay -= delta
	if _stay <= 0.0 and not ringing:
		_leave("Right, I'll be off. Bye!")


func _leave(words: String) -> void:
	state = "leave"
	_then.clear()
	_pose_time = 1.6
	say(words, 2.4)


func _land(at: Vector3) -> void:
	global_position = at
	var to: Vector3 = main.player.global_position - at
	_heading = atan2(-to.x, -to.z)
	rotation.y = _heading
	reset_physics_interpolation()
	_pose_time = 1.6
	_flash()


## The beam they come and go in.
func _flash() -> void:
	var at := global_position
	PowerFx.beam(visitors, at + Vector3(0, 2.3, 0), at, LIGHT, 0.3, 0.5)
	PowerFx.ring(visitors, at, LIGHT, 1.1, 0.6)
	PowerFx.burst(visitors, at + Vector3(0, 1.0, 0), LIGHT, 26, 2.5, 0.07, 0.7)
	Sfx.play_at(self if state != "leave" else visitors.main.player, "zap", -9.0, 1.7)
