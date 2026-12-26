class_name SynvyHelper
extends StaticBody3D
## Synvy, your task app in person. She goes where you go: on foot at your side,
## through the air after you when you fly, behind you on a pet, in the seat
## next to yours in the car, or on your back. She can also wait at home on her
## bench by the front door. E on her opens Synvy (sign in or register, your
## tasks, giving tasks to friends, friends, alerts); `SynvyMenu` is where you
## say what she does. When someone gives you a task she waves and calls it out.

signal mode_changed

const WITH := "with"
const BACK := "back"
const BENCH := "bench"
const GREET_RANGE := 6.0
const NEAR := 1.7  # how close she walks
const LOST := 26.0  # further off than this she's suddenly there again
const WALK := 3.2
const RUN := 9.0
const READ_AFTER := 5.0  # standing about this long, out comes the tablet
const EVERY_LIGHT := 1 | 2 | DayNight.OUTSIDE

var main: Node
var look: CharacterLook
var bench: Node3D
var mode := WITH
var doing := "sit"  # sit, stand, walk, fly, back, ride, drive or away
var _shape: CollisionShape3D
var _tag: Label3D
var _bubble: Label3D
var _bubble_time := 0.0
var _wave_time := 0.0
var _greet_cool := 0.0
var _speed := 0.0
var _air := 0.0
var _still := 0.0
var _stuck := 0.0
var _apart := 0.0
var _carried := false  # she's on your back now
var _bare: Outfit  # the outfit of yours whose cloak is off for her


func _init(owner_main: Node, seat: Node3D) -> void:
	name = "Synvy"
	main = owner_main
	bench = seat
	look = HeroLook.create("synvy") if Outfit.exists("synvy") else null
	if look == null:
		look = CharacterLook.new().build(Color(0.78, 0.58, 0.45), Color(0.18, 0.72, 0.78), Color(0.16, 0.16, 0.24), Color(0.1, 0.07, 0.06), 1)
	add_child(look)
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 1.4, 0.7)
	_shape.shape = box
	_shape.position = Vector3(0, 0.7, -0.1)
	add_child(_shape)
	_bubble = Label3D.new()
	_bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.font_size = 34
	_bubble.pixel_size = 0.0045
	_bubble.outline_size = 10
	_bubble.width = 620
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.modulate = Color(0.85, 1.0, 1.0)
	_bubble.visible = false
	add_child(_bubble)
	_tag = Label3D.new()
	_tag.text = "Synvy"
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.font_size = 24
	_tag.pixel_size = 0.004
	_tag.outline_size = 6
	_tag.modulate = Color(0.55, 0.95, 1.0, 0.9)
	add_child(_tag)
	for label: Label3D in [_bubble, _tag]:
		label.layers = EVERY_LIGHT
	look.set_layers(EVERY_LIGHT)


func _ready() -> void:
	add_to_group("interactable")
	main.planets.arrived.connect(func(_planet: String) -> void:
		if mode != BENCH:
			come_to_you())
	set_mode(mode, false)


func you() -> CharacterBody3D:
	return main.player


## What she does from now on: WITH, BACK or BENCH.
func set_mode(to: String, tell := true) -> void:
	if not to in [WITH, BACK, BENCH]:
		to = WITH
	var before := doing
	mode = to
	_put_down()
	look.position = Vector3.ZERO
	_shape.disabled = mode != BENCH
	if mode == BENCH:
		_do("sit")
		look.position = Vector3(0, 0.09, -0.24)  # on the seat, clear of the back
		var seat := bench.global_transform * Vector3(0, 0, -0.04)
		global_transform = Transform3D(Basis(Vector3.UP, bench.global_rotation.y + PI), Vector3(seat.x, bench.global_position.y, seat.z))  # facing out
	elif main.powers == null:
		_do("stand")  # still being built: she comes with the first frame
		global_position = Vector3(0, 0, 1000)
	elif before in ["sit", "away"] or global_position.distance_to(you().global_position) > 6.0:
		come_to_you()
	else:
		_do("stand")
		_stand_beside()
	reset_physics_interpolation()
	if tell:
		say({WITH: "Right behind you!", BACK: "Hold on tight. Or, well, I will.", BENCH: "I'll keep your tasks warm."}[mode], 3.5)
	mode_changed.emit()


## The same planet as you, and to be seen.
func is_here() -> bool:
	return mode != BENCH or main.planets.here == Planets.MOON


func get_prompt() -> String:
	var client: SynvyClient = main.synvy
	var hop := "      [Hold E]  Hop on my back" if mode != BENCH else "      [Hold E]  Come with me"
	if not client.signed_in():
		return "[E]  Synvy: sign in to your tasks" + hop
	return "[E]  Synvy: your tasks (%d today)" % client.filtered("today").size() + hop


func use(player: Node) -> void:
	main.open_synvy()
	player.did("talk")


## E held on her.
func hold_use(_player: Node) -> void:
	set_mode(WITH if mode == BENCH else BACK)


## Walking with you she has no body to bump into: are you looking at her from
## near enough to talk?
func looked_at(from: Vector3, way: Vector3, reach := 3.0) -> bool:
	if not visible or not doing in ["stand", "walk"]:
		return false
	var to := global_position + Vector3(0, 1.1, 0) - from
	var along := to.dot(way)
	var off := to - way * along
	return along > 0.0 and along < reach and Vector2(off.x, off.z).length() < 0.4 and absf(off.y) < 0.9


func say(text: String, seconds := 6.0) -> void:
	_bubble.text = text
	_bubble.visible = true
	_bubble_time = seconds


## Someone gave you a task: wave and call it out.
func announce(text: String) -> void:
	_wave_time = 2.5
	say(text, 9.0)


func _physics_process(delta: float) -> void:
	if _bubble_time > 0.0:
		_bubble_time -= delta
		if _bubble_time <= 0.0:
			_bubble.visible = false
	_wave_time -= delta
	_greet_cool -= delta
	var tall: float = {"sit": 1.68, "ride": 1.45, "drive": 1.45}.get(doing, 1.95)
	_tag.position.y = tall
	_bubble.position.y = tall + 0.17
	if main.planets.travelling:
		visible = false
		return
	if mode == BENCH:
		visible = main.planets.here == Planets.MOON
		if visible:
			_on_bench(delta)
		return
	_come_along(delta)
	visible = doing != "away"
	if visible and _greet_cool <= 0.0 and doing in ["stand", "walk"]:
		_greet_cool = INF  # once is enough when she's with you
		_wave_time = 1.6
		say(greeting(), 5.0)


func _on_bench(delta: float) -> void:
	var player := you()
	if _greet_cool <= 0.0 and player.global_position.distance_to(global_position) < GREET_RANGE and not main.is_indoors(player.global_position):
		_greet_cool = 120.0
		_wave_time = 1.6
		say(greeting(), 5.0)
	var hero := look as HeroLook
	if hero == null:
		look.animate(delta, "sit_wave" if _wave_time > 0.0 else "sit_read", 0.0)
		return
	hero.act("wave" if _wave_time > 0.0 else "read", true)
	hero.animate(delta, "sit", 0.0, 0.0 if _wave_time > 0.0 or _bubble_time > 0.0 else -0.45)


# ---------------------------------------------------------------- with you

## Which of the ways of coming along it is now, and the change between them.
func _do(what: String) -> void:
	if what == doing and (what != "sit" or look.held == "tablet"):
		return
	doing = what
	_still = 0.0
	var hero := look as HeroLook
	look.hold("tablet" if what == "sit" else "")
	if hero == null:
		return
	hero.let_go()
	hero.resting = {"back": "piggyback", "ride": "ride_behind"}.get(what, "")
	if hero.outfit:  # she sits on, or rides against, something with a back
		hero.outfit.show_part("Cloak", what in ["stand", "walk", "fly"])


func _come_along(delta: float) -> void:
	var player := you()
	var hero := player.body_look as HeroLook
	if player.driving:
		_put_down()
		_sit_in_car(delta)
	elif player.riding:
		_put_down()
		_do("ride")
		var seat: Transform3D = player.riding.seat()
		look.animate(delta, "stand" if look is HeroLook else "sit", 0.0)
		global_transform = seat.translated_local(Vector3(0, -player.SADDLE_HIPS, 0.40))
	elif player.seated_on is AnimatableBody3D:  # the bus
		_put_down()
		_do("away")
	elif mode == BACK and hero != null and player.seated_on == null and player.climbing == null and not player.crawling:
		_on_your_back(hero, delta)
	else:
		if doing in ["away", "drive"]:
			come_to_you()
		elif doing in ["ride", "back"]:
			_put_down()
			_do("stand")
			_stand_beside()
		_follow(delta)
	look.set_shadow_only(doing == "back" and not player.third_person)
	if doing != "back" or player.third_person:
		_tag.visible = doing != "back"


func _on_your_back(hero: HeroLook, delta: float) -> void:
	_do("back")
	if not _carried:
		_carried = true
		_air = 0.0
		Sfx.play_at(you(), "sit")
	hero.resting = "carry"
	if hero.outfit != _bare:  # she's where your cloak was
		_bare = hero.outfit
		if _bare:
			_bare.show_part("Cloak", false)
	look.animate(delta, "stand", 0.0)
	global_transform = hero.on_back(Vector3(0, 0.22, 0.27))
	_tag.visible = false


func _put_down() -> void:
	if not _carried:
		return
	_carried = false
	var hero := you().body_look as HeroLook
	if hero:
		if hero.resting == "carry":
			hero.resting = ""
		if hero.outfit:
			hero.outfit.show_part("Cloak", true)
	_bare = null
	_tag.visible = true
	Sfx.play_at(you(), "sit", -4.0, 1.2)


func _sit_in_car(delta: float) -> void:
	var car := you().driving as Node3D
	if not car.has_method("passenger_seat"):
		_do("away")
		return
	_do("drive")
	look.animate(delta, "sit", 0.0)
	global_transform = car.call("passenger_seat")


func come_to_you() -> void:
	_put_down()
	_do("stand")
	_air = 0.0
	_speed = 0.0
	_stuck = 0.0
	_apart = 0.0
	_stand_beside()
	reset_physics_interpolation()


## A clear spot next to you.
func _stand_beside() -> void:
	var from: Vector3 = you().global_position
	var best := from
	for turn: float in [-1.9, 1.9, -1.2, 1.2, PI]:
		var way := (-you().global_basis.z).rotated(Vector3.UP, turn)
		if _ray(from + Vector3(0, 1.0, 0), from + Vector3(0, 1.0, 0) + way * (NEAR - 0.3))["collider"] == null:
			best = from + way * (NEAR - 0.6)
			break
	global_transform = Transform3D(Basis(Vector3.UP, you().rotation.y), Vector3(best.x, _ground(best), best.z))


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return (main.powers as Powers)._ray(from, to, true)


## What she'd stand on here, or the top of the sea: she hovers over it.
func _ground(at: Vector3) -> float:
	var hit := _ray(at + Vector3(0, 0.9, 0), at - Vector3(0, 30.0, 0))
	return maxf(hit["point"].y if hit["collider"] else at.y, float(you().water_level) + 0.1)


func _follow(delta: float) -> void:
	var player := you()
	var from := global_position.distance_to(player.global_position)
	var over := player.global_position.y - _ground(player.global_position)
	var level := absf(global_position.y - _air - player.global_position.y)
	_apart = _apart + delta if level > 2.4 and player.is_on_floor() else 0.0
	if from > LOST or _apart > 3.0 or _stuck > 2.5:
		come_to_you()
		return
	var goal := player.global_position + player.global_basis * (Vector3(-2.0, 0, 0.8) if _air > 1.0 else Vector3.ZERO)
	var to := (goal - global_position) * Vector3(1, 0, 1)
	var away := to.length()
	var near := 0.4 if _air > 1.0 else NEAR
	var want := 0.0
	if away > near + (0.1 if _speed > 0.3 else 0.9):
		want = clampf((away - near) * 2.0 + 1.0, 1.2, RUN if _air < 1.0 else 34.0)
		if want < WALK:
			want = minf(want, 2.0)
	var way := to.normalized() if away > 0.05 else -global_basis.z
	if want == 0.0 and away < 0.7 and _air < 1.0 and (player.velocity * Vector3(1, 0, 1)).length() > 0.5:
		way = -way  # she steps out of your way
		want = 1.5
	_speed = lerpf(_speed, want, clampf(delta * 6.0, 0.0, 1.0))
	if want == 0.0 and _speed < 0.2:
		_speed = 0.0
	# She flies when you do.
	_air = lerpf(_air, over + 0.2 if over > 2.5 else 0.0, clampf(delta * 3.0, 0.0, 1.0))
	if over <= 2.5 and _air < 0.04:
		_air = 0.0
	var step := Vector3.ZERO
	if _speed > 0.0:
		step = _way_round(way, delta) * _speed * delta
	_stuck = _stuck + delta if want > 0.0 and step == Vector3.ZERO else maxf(0.0, _stuck - delta)
	var next := global_position + step
	next.y = lerpf(global_position.y, _ground(next) + _air, clampf(delta * 12.0, 0.0, 1.0))
	global_position = next
	var facing := way if _speed > 0.3 else (player.global_position - global_position) * Vector3(1, 0, 1)
	if facing.length() > 0.01 and (_speed > 0.3 or _wave_time > 0.0 or _bubble_time > 0.0):
		rotation.y = lerp_angle(rotation.y, atan2(-facing.x, -facing.z), clampf(delta * 8.0, 0.0, 1.0))
	_move_body(delta)


## Straight on, or round what's in the way; zero if she can't.
func _way_round(way: Vector3, delta: float) -> Vector3:
	var chest := global_position + Vector3(0, 0.9, 0)
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var try := way.rotated(Vector3.UP, turn)
		if _ray(chest, chest + try * (0.4 + _speed * delta))["collider"] == null:
			return try
	return Vector3.ZERO


func _move_body(delta: float) -> void:
	if _air > 0.6:
		_do("fly")
	else:
		_do("walk" if _speed > 0.3 else "stand")
	_still += delta
	var hero := look as HeroLook
	if hero == null:
		look.animate(delta, "walk" if doing == "walk" else "stand", _speed)
		return
	hero.travel = Vector2(0, -_speed)
	var reading := doing == "stand" and _still > READ_AFTER and _wave_time <= 0.0
	if look.held != ("tablet" if reading else ""):
		look.hold("tablet" if reading else "")
	if _wave_time > 0.0 and doing != "fly":
		hero.act("wave_up", true)
	elif reading:
		hero.act("read", true)
	else:
		hero.let_go()
	hero.animate(delta, ("fly" if _speed > 4.0 else "fall") if doing == "fly" else doing, _speed, -0.35 if reading and _bubble_time <= 0.0 else 0.0)


func greeting() -> String:
	var client: SynvyClient = main.synvy
	if not client.signed_in():
		return "Hi, I'm Synvy! Sign in with me and I'll keep your tasks."
	var today := client.filtered("today").size()
	var given := client.filtered("to_me").size()
	if today == 0:
		return "Hi @%s! Nothing due today." % client.username()
	return "Hi @%s! %d task%s today%s." % [client.username(), today, "" if today == 1 else "s", (", %d from friends" % given) if given > 0 else ""]
