class_name Powers
extends Node
## Your powers (O picks one): hero moves, bending the four elements, and
## magic from another world. All of them are there from the start and none
## run out. LMB and RMB use the one you've picked; some change how you move.
## Each has forms (R changes form), listed in `PowerBook`; `PowerForms` does the
## newer ones. T is a power's big move (`BigMoves`). They push loose things outdoors, training dummies and monsters. People,
## cars and the things in your rooms are never touched.
##
## player.gd asks this node first when you move (`move`), jump in mid-air
## (`air_jump`) or click (`on_action`).

signal changed

const FORM_HOLD := 0.2  # R held this long opens the dial of forms
const LIST := PowerBook.LIST
const GROUPS := PowerBook.GROUPS

const WEB_COLOUR := Color(0.5, 0.58, 0.72)  # greyer than the power: it has to show against white walls and sky
const REACH := 60.0
const HELP_DEGREES := 5.0  # aim assist: how far off you may be
const SWING_PUSH := 9.0
const SWING_MAX := 26.0
const ZIP_SPEED := 26.0
const CRAWL_SPEED := 4.0
const FLY_SPEED := 11.0
const FLY_FAST := 30.0
const RUN_FAST := 24.0
const DASH_SPEED := 55.0
const DASH_TIME := 0.22
const SLOW := 0.35
const REPEAT := {"suit": 0.22, "fire": 0.3, "water": 0.35, "earth": 0.4, "air": 0.4, "storm": 0.4,
	"web_trap": 0.4, "suit_heavy": 0.9, "suit_nano": 0.9, "speed_bolt": 0.5, "fire_blue": 0.13, "fire_burst": 0.6,
	"water_ice": 0.4, "earth_sand": 0.6, "earth_metal": 0.35, "earth_lava": 0.5, "air_dome": 0.6, "air_free": 0.4,
	"master": 0.25, "master_full": 0.7, "storm_black": 0.7, "ring": 0.5, "ring_arms": 0.16, "sorcerer": 0.35, "sorcerer_bind": 0.4, "light_sun": 0.4, "nova_cut": 0.5}
const STREAMS := ["suit", "fire", "fire_blue"]  # RMB held: a beam or a jet
## What each power's sparks and bursts are made of (PowerFx.STYLES). A form
## that isn't here goes by its power.
const STYLE := {"fire": "fire", "fire_volt": "electric", "water": "water", "water_ice": "ice", "water_heal": "star",
	"earth": "rock", "earth_sand": "sand", "earth_metal": "metal", "earth_lava": "fire", "air": "air", "suit_heavy": "rock",
	"web_volt": "electric", "speed": "electric", "storm": "electric", "light": "star", "blink": "star", "time": "star",
	"ring": "star", "sorcerer": "fire", "nova": "fire", "nova_star": "star", "nova_cut": "star", "summon": "star", "summon_ember": "fire", "summon_frost": "ice",
	"shadow": "smoke", "shield_wrath": "fire", "devour": "water"}
const CHANT := 1.2

var player: CharacterBody3D
var main: Node
var vitals: Vitals
var root: Node3D  # everything the powers make goes in here
var familiar: Familiar
var forms: PowerForms
var big: BigMoves
var current := ""
var picked := {}  # power id -> which form
var mode := ""  # "", swing, zip, crawl, fly, dash
var slowed := false

var _anchor := Vector3.ZERO
var _rope := 0.0
var _shortest := 0.0  # it reels in this far
var _line: MeshInstance3D
var _wall := Vector3.ZERO  # normal of the wall you're on
var _mode_time := 0.0
var _no_crawl := 0.0
var _coasting := false  # let go of a swing: keep your speed through the air
var _repeat_in := 0.0
var _tick := 0.0
var _grabbed: Node3D
var _jet: CPUParticles3D
var _blink_back := Vector3.INF
var _chant := -1.0
var _chant_at := Vector3.ZERO
var _ticks_before := 60
var _form_key := -1.0  # how long R has been down; -1: it isn't


func _init() -> void:
	name = "Powers"
	process_mode = Node.PROCESS_MODE_ALWAYS  # to give time back its speed when the game pauses


func setup(owner_main: Node, owner_player: CharacterBody3D, holder: Node3D) -> void:
	main = owner_main
	player = owner_player
	root = holder
	vitals = Vitals.new()
	player.add_child(vitals)
	forms = PowerForms.new(self)
	big = BigMoves.new(self)


func _exit_tree() -> void:
	end_slow_motion()


static func info(id: String) -> Dictionary:
	return PowerBook.info(id)


## The form in use: id, name, title, colour, lmb, rmb, move. Empty: no power.
func form() -> Dictionary:
	return PowerBook.form(current, int(picked.get(current, 0)))


func form_id() -> String:
	return form().get("id", "")


func colour() -> Color:
	return form().get("colour", Color.WHITE)


## Picks a form of the power you have, by its number.
func set_form(index: int) -> void:
	if current.is_empty():
		return
	var flying := mode == "fly"
	stop()
	picked[current] = posmod(index, (info(current)["forms"] as Array).size())
	if flying and _can_fly():
		mode = "fly"  # changing form up there doesn't drop you
	burst(chest(), colour(), 24, 3.0, 0.08, 0.5)
	_sound("click")
	changed.emit()


func next_form() -> void:
	set_form(int(picked.get(current, 0)) + 1)


## A tap of R is the next form; holding it opens the dial of forms.
func _watch_form_key(delta: float) -> void:
	if _form_key < 0.0:
		return
	if not Input.is_action_pressed("rotate_item"):
		_form_key = -1.0
		next_form()
		return
	_form_key += delta / maxf(Engine.time_scale, 0.01)
	if _form_key >= FORM_HOLD:
		_form_key = -1.0
		main.open_form_dial()


func _can_fly() -> bool:
	return current == "suit" or current == "ring" or current == "master" or form_id() == "air_free"


func set_current(id: String) -> void:
	if id == current or (not id.is_empty() and info(id).is_empty()):
		return
	stop()
	current = id
	changed.emit()


## A power's picked and your hands are free to use it.
func ready_to_use() -> bool:
	return not current.is_empty() and not player.input_locked and player.held == null and player.driving == null \
		and player.riding == null and player.seated_on == null and player.climbing == null and not player.traversing \
		and not (player.builder and player.builder.active)


## Lets go of everything: swings, flight, beams, slow motion.
func stop() -> void:
	end_mode()
	end_slow_motion()
	_release_grab(false)
	_stop_jet()
	_chant = -1.0
	_coasting = false


## Off to another planet: nothing you made here comes along.
func leave_planet() -> void:
	stop()
	forms.reset()
	for node in root.get_children():
		node.queue_free()
	familiar = null
	_blink_back = Vector3.INF


func end_mode() -> void:
	mode = ""
	_mode_time = 0.0
	if _line:
		_line.queue_free()
		_line = null


# ---------------------------------------------------------------- buttons

## True if the click was for the power.
func on_action(event: InputEvent) -> bool:
	if not ready_to_use():
		return false
	if event.is_action_pressed("throw"):
		primary()
		return true
	if event.is_action_pressed("use_held"):
		secondary()
		return true
	if event.is_action_pressed("power_big"):
		big.use()
		return true
	if event.is_action_pressed("rotate_item") and (info(current)["forms"] as Array).size() > 1:
		_form_key = 0.0  # let go: the next form. Held: the dial (_watch_form_key)
		return true
	return false


## Your body casts too. A jet or a beam is held for as long as the button is.
func _cast(button: int) -> void:
	var how: String = (PowerBook.CASTS.get(form_id(), ["palm", "palm"]) as Array)[button]
	if not how.is_empty() and not (how == "chant" and _chant >= 0.0):
		player.body_look.act(how, button == 1 and STREAMS.has(form_id()))


func primary() -> void:
	_cast(0)
	_repeat_in = _repeat()
	if current != "web" or form_id() != "web":
		forms.hidden_left = 0.0  # attacking gives you away
	var from := hand()
	# From your hand to the spot under the crosshair.
	var spot: Vector3 = aim(REACH, true)["point"]
	var dir := (spot - from).normalized() if spot.distance_to(from) > 1.0 else look()
	match form_id():
		"web":
			_start_swing()
		"suit":
			var hit := aim(REACH, true)
			PowerFx.beam(root, from, hit["point"], colour(), 0.05)
			burst(hit["point"], colour(), 14, 4.0)
			strike(hit["point"], 1.3, 14.0, 7.0, "")
			_sound("zap")
		"speed":
			_start_dash()
		"fire":
			var ball := PowerBolt.make(self, from, dir * 32.0, colour(), 0.22, "fire", "fire")
			ball.damage = 18.0
			ball.radius = 2.6
			ball.push = 6.0
			ball.effect = "burn"
			ball.boom = true
			_sound("flame")
		"water":
			var orb := PowerBolt.make(self, from, dir * 28.0 + Vector3(0, 2, 0), colour(), 0.26, "water", "water")
			orb.fall = 6.0
			orb.damage = 12.0
			orb.radius = 2.4
			orb.push = 11.0
			orb.effect = "wet"
			_sound("step_water")
		"earth":
			var rock := PowerBolt.make(self, from, dir * 28.0 + Vector3(0, 1.5, 0), colour(), 0.42, "rock", "rock")
			rock.fall = 12.0
			rock.damage = 28.0
			rock.radius = 1.7
			rock.push = 9.0
			_sound("thud")
		"air":
			cone(14.0, 0.75, 6.0, 15.0, "")
			burst(from + dir * 2.0, colour(), 30, 12.0, 0.08, 0.4)
			_sound("throw")
		"blink":
			_blink()
		"gravity":
			_grab()
		"storm":
			_chain()
		"light":
			vitals.heal()
			PowerFx.sigil(root, player.global_position, colour(), 4.0)
			PowerFx.ring(root, player.global_position, colour(), 8.0)
			burst(player.global_position + Vector3(0, 1.2, 0), colour(), 30, 4.0)
			for thing in targets_near(player.global_position, 8.0):
				if thing is Monster:
					(thing as Monster).hurt(5.0, Vector3.ZERO, "stun")
			_sound("chime")
		"summon", "summon_ember", "summon_frost", "summon_guard":
			_summon()
		"nova":
			_begin_chant()
		_:
			forms.primary(form_id(), from, dir)


func style() -> String:
	return STYLE.get(form_id(), STYLE.get(current, "spark"))


## Sparks (or flames, drops, stones) in the look of the power you're using.
func burst(at: Vector3, shade: Color, count := 24, speed := 6.0, size := 0.12, life := 0.6) -> void:
	PowerFx.burst(root, at, shade, count, speed, size, life, style())


func blast(at: Vector3, shade: Color, radius: float, life := 0.4) -> void:
	PowerFx.blast(root, at, shade, radius, life, style())


## How long between shots while LMB is held.
func _repeat() -> float:
	return float(REPEAT.get(form_id(), 0.0)) / (2.0 if forms.haste_left > 0.0 else 1.0)


func secondary() -> void:
	_cast(1)
	_tick = 0.0
	match form_id():
		"suit", "fire", "fire_blue":
			pass  # held: see _physics_process
		"web":
			_zip()
		"speed":
			if slowed:
				end_slow_motion()
			else:
				_start_slow_motion()
		"water":
			_freeze()
		"earth":
			_raise_stone()
		"air":
			if _outdoors():
				PowerField.make(self, "whirl", _ground_aim(35.0), 5.0, 3.5, colour())
				_sound("throw")
		"blink":
			if _blink_back.is_finite():
				_blink_to(_blink_back)
		"gravity":
			if _outdoors():
				PowerField.make(self, "gravity", _ground_aim(35.0), 6.0, 2.5, colour())
				_sound("zap")
		"storm":
			if _outdoors():
				var at := _ground_aim(REACH)
				PowerFx.lightning(root, at + Vector3(0, 35, 0), at, colour(), 0.14)
				blast(at, colour(), 3.5)
				strike(at + Vector3(0, 0.8, 0), 3.8, 60.0, 8.0, "stun")
				shake(0.3)
				_sound("zap")
		"light":
			player.toast(appraise())
			_sound("click")
		"summon", "summon_ember", "summon_frost", "summon_guard":
			if is_instance_valid(familiar):
				familiar.leave()
				familiar = null
		"nova":
			if _outdoors():
				_meteors(_ground_aim(REACH))
		_:
			forms.secondary(form_id())


## The big ones don't work in the house.
func _outdoors() -> bool:
	if main.is_indoors(player.global_position):
		player.toast("Not in the house! Take it outside.")
		return false
	return true


# ---------------------------------------------------------------- aiming and hitting

func look() -> Vector3:
	return -player.head.global_basis.z


func hand() -> Vector3:
	return player.head.global_transform * Vector3(0.28, -0.25, -0.5)


## What you're looking at: point, normal, collider (null if nothing).
## `helped`: on a controller, bent towards what you nearly aimed at.
func aim(reach: float, helped := false) -> Dictionary:
	var from: Vector3 = player.head.global_position
	return _ray(from, from + (helped_look(reach) if helped else look()) * reach)


## Where you look, or the middle of the target you're only just missing.
func helped_look(reach: float) -> Vector3:
	var target := nearly_aimed_at(reach)
	if target == null:
		return look()
	return ((target.call("centre") as Vector3) - player.head.global_position).normalized()


## The target closest to your crosshair, within a few degrees and in plain
## sight; null on mouse and keyboard, or with aim assist off.
func nearly_aimed_at(reach: float) -> Node3D:
	if Glyphs.style == Glyphs.KEYBOARD or main.settings == null or not main.settings.aim_assist:
		return null
	var from: Vector3 = player.head.global_position
	var way := look()
	var best: Node3D = null
	var closest := deg_to_rad(HELP_DEGREES)
	for node: Node3D in get_tree().get_nodes_in_group("power_target"):
		var to := (node.call("centre") as Vector3) - from
		var away := to.length()
		if away < 1.0 or away > reach or (node is Monster and (node as Monster).health <= 0.0):
			continue
		var off := maxf(0.0, way.angle_to(to) - atan(float(node.call("size")) / away))  # from its edge
		if off < closest and _ray(from, from + to)["collider"] in [node, null]:
			closest = off
			best = node
	return best


func _ray(from: Vector3, to: Vector3, past_targets := false) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var ignore: Array[RID] = [player.get_rid()]
	if past_targets:
		for node in get_tree().get_nodes_in_group("power_target"):
			ignore.append((node as CollisionObject3D).get_rid())
	query.exclude = ignore
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {"point": to, "normal": Vector3.UP, "collider": null}
	return {"point": hit["position"], "normal": hit["normal"], "collider": hit["collider"]}


## Where you look, brought down to the ground (or the sea), not onto the
## head of a monster that's there.
func _ground_aim(reach: float) -> Vector3:
	var at: Vector3 = aim(reach, true)["point"]
	var down := _ray(at + Vector3(0, 0.5, 0), at + Vector3(0, -80, 0), true)
	var y: float = (down["point"] as Vector3).y if down["collider"] != null else at.y
	return Vector3(at.x, maxf(y, Island.SEA_LEVEL), at.z)


## Everything a power may touch near a point: monsters, dummies, and loose
## things that are outdoors.
func targets_near(at: Vector3, radius: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node3D in get_tree().get_nodes_in_group("power_target"):
		if (node.call("centre") as Vector3).distance_to(at) <= radius + float(node.call("size")):
			out.append(node)
	for node: Node in get_tree().get_nodes_in_group("pickable"):
		var body := node as Pickable
		if _may_move(body) and body.global_position.distance_to(at) <= radius:
			out.append(body)
	return out


func _may_move(body: Pickable) -> bool:
	return body != null and body.is_visible_in_tree() and not body.held and not body.locked and not body.freeze \
		and not main.is_indoors(body.global_position)


func strike(at: Vector3, radius: float, damage: float, push: float, effect: String) -> void:
	for thing in targets_near(at, radius):
		_hit(thing, at, damage, push, effect)


## Hits what's in front of you, out to `reach` (spread: how wide, as a dot product).
func cone(reach: float, spread: float, damage: float, push: float, effect: String) -> void:
	var from: Vector3 = player.head.global_position
	var dir := look()
	for thing in targets_near(from, reach):
		var at: Vector3 = thing.call("centre") if thing.has_method("centre") else thing.global_position
		if (at - from).normalized().dot(dir) >= spread or at.distance_to(from) < 1.2:
			_hit(thing, from, damage, push, effect)


func _hit(thing: Node3D, from: Vector3, damage: float, push: float, effect: String) -> void:
	if thing is Pickable:
		var body := thing as Pickable
		var away := (body.global_position - from).normalized() + Vector3(0, 0.4, 0)
		body.sleeping = false
		body.linear_velocity = (body.linear_velocity + away * push).limit_length(18.0)
		return
	var to: Vector3 = thing.call("centre")
	var shove := (to - from)
	shove.y = 0.0
	thing.call("hurt", damage * forms.might(), (shove.normalized() + Vector3(0, 0.35, 0)) * push, effect)


func shake(amount: float) -> void:
	player.add_shake(amount)


func _sound(id: String) -> void:
	Sfx.play_at(player, id, -6.0)


# ---------------------------------------------------------------- every frame

func _physics_process(delta: float) -> void:
	if player == null:
		return
	if get_tree().paused:
		end_slow_motion()
		return
	_no_crawl = maxf(0.0, _no_crawl - delta)
	forms.update(delta)
	big.update(delta)
	if slowed and (player.input_locked or player.driving):
		end_slow_motion()
	if not ready_to_use():
		if not mode.is_empty() and mode != "fly":
			end_mode()
		if player.driving or player.seated_on:
			end_mode()
		_release_grab(false)
		_stop_jet()
		player.body_look.let_go()
		_chant = -1.0
		_form_key = -1.0
		return
	_watch_form_key(delta)
	_update_chant(delta)
	_hold_pose()
	if Input.is_action_pressed("throw") and REPEAT.has(form_id()):
		_repeat_in -= delta
		if _repeat_in <= 0.0:
			primary()
	if _grabbed:
		_hold_grab()
	var streaming := Input.is_action_pressed("use_held") and STREAMS.has(form_id())
	if not streaming:
		_stop_jet()
		return
	_tick -= delta
	if current == "suit":
		var hit := aim(REACH, true)
		PowerFx.beam(root, hand(), hit["point"], colour(), 0.09, 0.06)
		if _tick <= 0.0:
			_tick = 0.12
			strike(hit["point"], 1.2, 7.0, 3.0, "")
			burst(hit["point"], colour(), 6, 3.0)
			_sound("zap")
		return
	var blue := form_id() == "fire_blue"
	if _jet == null:
		_jet = PowerFx.particles(colour(), 80, 22.0 if blue else 16.0, 0.12, 0.5, "fire")
		var spread_out := Curve.new()  # a thin jet that opens into a cloud
		spread_out.max_value = 3.0
		spread_out.add_point(Vector2(0, 0.25))
		spread_out.add_point(Vector2(1, 3.0))
		_jet.scale_amount_curve = spread_out
		_jet.direction = Vector3(0, 0, -1)
		_jet.spread = 12.0
		_jet.initial_velocity_min = 12.0
		_jet.gravity = Vector3(0, 2, 0)
		_jet.position = Vector3(0.35, -0.35, -0.9)
		player.head.add_child(_jet)
	if _tick <= 0.0:
		_tick = 0.15
		cone(12.0 if blue else 8.0, 0.88, 11.0 if blue else 6.0, 1.5, "burn")
		_sound("flame")


## Moves that last as long as what they do: a line you hang from, a thing you
## have hold of, a beam.
func _hold_pose() -> void:
	if mode == "swing" or mode == "zip":
		player.body_look.act("hang", true)
	elif _grabbed:
		player.body_look.act("grasp", true)
	elif not (Input.is_action_pressed("use_held") and STREAMS.has(form_id())):
		player.body_look.let_go()


func _stop_jet() -> void:
	if _jet:
		_jet.queue_free()
		_jet = null


# ---------------------------------------------------------------- moving

## Moves you, if the power has hold of you. False: walk, swim and fall as usual.
func move(delta: float) -> bool:
	if current.is_empty() or player.driving or player.seated_on or player.riding:
		return false
	_mode_time += delta
	if player.is_on_floor() or player.swimming:
		_coasting = false
	if mode.is_empty() and current == "web" and _can_grip():
		_start_crawl()
	match mode:
		"swing":
			_swing(delta)
		"zip":
			_do_zip()
		"crawl":
			_crawl()
		"fly":
			_fly(delta)
		"dash":
			_do_dash()
		_:
			if _can_fly() and player.swimming and _pressed("jump"):
				player.velocity.y = 6.0
				_start_flying()  # straight up out of the water
				return true
			return false
	_keep_in()
	return true


func _pressed(action: String) -> bool:
	return not player.input_locked and Input.is_action_just_pressed(action)


func _held(action: String) -> bool:
	return not player.input_locked and Input.is_action_pressed(action)


func _wanted() -> Vector2:
	return Vector2.ZERO if player.input_locked else Input.get_vector("move_left", "move_right", "move_forward", "move_back")


## Space in mid-air. True if the power used it.
func air_jump() -> bool:
	if not ready_to_use():
		return false
	if _can_fly():
		_start_flying()
		return true
	match current:
		"fire":
			player.velocity.y = 9.0
			var forward := look()
			player.velocity += Vector3(forward.x, 0, forward.z) * 5.0
			burst(player.global_position, colour(), 40, 7.0, 0.18)
			_coasting = true
			_sound("flame")
		"air", "sorcerer":
			player.velocity.y = 7.5
			PowerFx.ring(root, player.global_position, colour(), 2.5, 0.35)
			_sound("throw")
		_:
			return false
	return true


## How fast you walk and swim with this power.
func walk_scale(sprinting: bool) -> float:
	if current != "speed":
		return forms.pace()
	var time := 1.0 / SLOW if slowed else 1.0  # the world slows down, you don't
	return forms.pace() * time * (RUN_FAST / 7.0 if sprinting else 1.0)


func swim_scale() -> float:
	return 3.0 if current == "water" else 1.0


## Falling: floaty with air (holding Space) and gravity magic.
func soften_fall() -> void:
	if current == "gravity" or (current in ["air", "sorcerer"] and _held("jump")):
		player.velocity.y = maxf(player.velocity.y, -2.5)


## Mid-air after a swing or rocket jump, steering only bends your path.
func air_grip() -> float:
	return 0.06 if _coasting and not player.is_on_floor() else 1.0


## Earth: a hard landing sends a shockwave out.
func landed(fall_speed: float) -> void:
	if current != "earth" or fall_speed < 7.0 or main.is_indoors(player.global_position):
		return
	var at: Vector3 = player.global_position
	PowerFx.ring(root, at, colour(), 7.0)
	burst(at + Vector3(0, 0.3, 0), colour(), 40, 7.0, 0.2)
	strike(at + Vector3(0, 0.8, 0), 6.5, 25.0, 10.0, "")
	shake(0.3)


func wants_snap() -> bool:
	return current == "speed" and _held("sprint")


## Super speed over water: fast enough, the sea holds you up.
func skims_water() -> bool:
	return current == "speed" and _held("sprint") and Vector2(player.velocity.x, player.velocity.z).length() > 10.0 \
		and player.global_position.y > Island.SEA_LEVEL - 0.6


func pose() -> String:
	match mode:
		"crawl":
			return "climb"
		"fly":
			return "fly" if player.velocity.length() > 6.0 else "fall"
		"swing", "zip":
			return "fall"
	return ""


## The end of the world, high up too, where the sea wall doesn't reach.
func _keep_in() -> void:
	var p: Vector3 = player.global_position
	var flat: Vector2 = Vector2(p.x, p.z) - main.world.middle
	if flat.length() > main.world.edge:
		flat = flat.normalized() * main.world.edge + main.world.middle
		p.x = flat.x
		p.z = flat.y
	p.y = minf(p.y, main.world.ceiling)
	if p != player.global_position:
		player.global_position = p


# ---------------------------------------------------------------- web

func _start_swing() -> void:
	var from: Vector3 = player.head.global_position
	var hit := aim(REACH)
	var found := false
	if hit["collider"] != null and (hit["point"] as Vector3).y > from.y + 1.5:
		found = true
	else:  # nothing right there: feel around above for a building or a tree
		var flat := look()
		flat.y = 0.0
		flat = flat.normalized()
		for pitch: float in [0.8, 1.05, 0.55, 0.3]:
			for yaw: float in [0.0, 0.35, -0.35, 0.8, -0.8]:
				var dir := flat.rotated(Vector3.UP, yaw) * cos(pitch) + Vector3.UP * sin(pitch)
				hit = _ray(from, from + dir * REACH * 0.8)
				if hit["collider"] != null and (hit["point"] as Vector3).y > from.y + 5.0:
					found = true
					break
			if found:
				break
		if not found:  # open country: the line goes up out of sight
			if main.is_indoors(player.global_position):
				return
			hit = {"point": from + flat * 16.0 + Vector3(0, 20, 0)}
	end_mode()
	mode = "swing"
	_anchor = hit["point"]
	_rope = maxf(4.0, chest().distance_to(_anchor))
	_shortest = maxf(4.0, _rope * 0.8)
	_line = PowerFx.rod(root, hand(), _anchor, WEB_COLOUR, 0.045)
	player.set_gliding(false)
	# A tug to get you going: up off the ground, and towards the line.
	var pull := (_anchor - chest()).normalized()
	player.velocity += Vector3(pull.x, 0, pull.z) * 5.0
	if _ray(player.global_position + Vector3(0, 0.5, 0), player.global_position + Vector3(0, -1.0, 0))["collider"] != null:
		player.velocity.y = maxf(player.velocity.y, 6.0)
	_sound("throw")


func chest() -> Vector3:
	return player.global_position + Vector3(0, 1.2, 0)


func _swing(delta: float) -> void:
	if not _held("throw") or _pressed("jump"):
		if _held("jump"):
			player.velocity.y += 4.0
		player.velocity *= 1.08
		_coasting = true
		end_mode()
		player.move_and_slide()
		return
	var wish := _wanted()
	var push: Vector3 = player.global_basis * Vector3(wish.x, 0, wish.y)
	var v: Vector3 = player.velocity + (push * SWING_PUSH + Vector3(0, -float(player.gravity), 0)) * delta
	_rope = maxf(_shortest, _rope - 6.0 * delta)
	var out := chest() - _anchor
	var away := out.normalized()
	if out.length() >= _rope:  # the line's taut: no moving further out
		v -= away * maxf(0.0, v.dot(away))
	player.velocity = v.limit_length(SWING_MAX)
	player.move_and_slide()
	out = chest() - _anchor
	if out.length() > _rope:
		player.move_and_collide(-out.normalized() * minf(out.length() - _rope, 12.0 * delta))
	PowerFx.stretch(_line, hand(), _anchor)


func _zip() -> void:
	var hit := aim(REACH)
	if hit["collider"] == null:
		return
	var body := hit["collider"] as Pickable
	if body and body.can_pick_up() and not body.freeze:
		var to_you: Vector3 = hand() - body.global_position
		body.sleeping = false
		body.linear_velocity = to_you.limit_length(14.0) * 1.6 + Vector3(0, 2.5, 0)
		PowerFx.beam(root, hand(), hit["point"], colour(), 0.02, 0.3)
		_sound("throw")
		return
	end_mode()
	mode = "zip"
	_anchor = hit["point"] + (hit["normal"] as Vector3) * 0.5
	_line = PowerFx.rod(root, hand(), hit["point"], WEB_COLOUR, 0.045)
	player.set_gliding(false)
	_sound("throw")


func _do_zip() -> void:
	var to := _anchor - chest()
	var stuck: bool = _mode_time > 0.2 and player.get_real_velocity().length() < 3.0
	if to.length() < 1.2 or _mode_time > 3.0 or stuck or _pressed("jump"):
		player.velocity = player.velocity.limit_length(5.0) + Vector3(0, 4, 0)
		_coasting = true
		end_mode()
		player.move_and_slide()
		return
	player.velocity = to.normalized() * ZIP_SPEED
	player.move_and_slide()
	PowerFx.stretch(_line, hand(), _anchor)


## In the air against something upright, pushing into it: hold on.
func _can_grip() -> bool:
	if _no_crawl > 0.0 or not ready_to_use() or player.is_on_floor() or player.swimming or not player.is_on_wall():
		return false
	var normal: Vector3 = player.get_wall_normal()
	var into: Vector3 = -player.global_basis.z
	return absf(normal.y) < 0.35 and _held("move_forward") and into.dot(-normal) > 0.4 and _wall_at(0.3, normal) and _wall_at(1.2, normal)


func _wall_at(height: float, normal: Vector3) -> bool:
	var from: Vector3 = player.global_position + Vector3(0, height, 0)
	var hit := _ray(from, from - normal * 1.0)
	return hit["collider"] is StaticBody3D and not hit["collider"] is AnimatableBody3D


func _start_crawl() -> void:
	end_mode()
	mode = "crawl"
	_wall = player.get_wall_normal()
	_wall.y = 0.0
	_wall = _wall.normalized()
	player.velocity = Vector3.ZERO
	player.set_gliding(false)


func _crawl() -> void:
	if _pressed("jump"):  # leap off
		player.velocity = _wall * 7.0 + Vector3(0, 6.0, 0)
		_coasting = true
		_let_go_of_wall()
		return
	if _held("crouch") or _pressed("crouch_toggle"):
		_let_go_of_wall()
		return
	var wish := _wanted()
	if not _wall_at(0.3, _wall):
		# Past the top (or a side): over the edge if you were climbing.
		if wish.y < 0.0:
			player.velocity = -_wall * 4.0 + Vector3(0, 4.0, 0)
			_coasting = true
		_let_go_of_wall()
		return
	var side := (-_wall).cross(Vector3.UP)
	var speed := CRAWL_SPEED * (2.0 if _held("sprint") else 1.0)
	player.velocity = (side * wish.x + Vector3.UP * -wish.y) * speed - _wall * 1.5
	player.move_and_slide()
	if player.is_on_floor() and wish.y > 0.0:
		_let_go_of_wall()


func _let_go_of_wall() -> void:
	_no_crawl = 0.35
	end_mode()
	player.move_and_slide()


# ---------------------------------------------------------------- suit

func _start_flying() -> void:
	end_mode()
	mode = "fly"
	player.set_gliding(false)
	player.velocity.y = maxf(player.velocity.y, 3.0)
	_sound("flame")


func _fly(delta: float) -> void:
	var wish := _wanted()
	var dir: Vector3 = player.head.global_basis.z * wish.y + player.global_basis.x * wish.x
	if _held("jump"):
		dir.y += 1.0
	if _held("crouch") or KeyBinds.held("crouch_toggle") and not player.input_locked:
		dir.y -= 1.0
	var speed := FLY_FAST if _held("sprint") else FLY_SPEED
	player.velocity = player.velocity.lerp(dir.limit_length(1.0) * speed, clampf(3.5 * delta, 0.0, 1.0))
	if player.global_position.y < Island.SEA_LEVEL + 0.2:
		player.velocity.y = maxf(player.velocity.y, 2.0)  # the suit skims the sea, it doesn't dive
	player.move_and_slide()
	if player.is_on_floor() and _mode_time > 0.4 and not _held("jump"):
		end_mode()


# ---------------------------------------------------------------- super speed

func _start_dash() -> void:
	end_mode()
	mode = "dash"
	var forward := look()
	if player.is_on_floor():
		forward.y = 0.0
	player.velocity = forward.normalized() * DASH_SPEED
	burst(chest(), colour(), 30, 5.0, 0.08)
	_sound("throw")


func _do_dash() -> void:
	player.move_and_slide()
	strike(chest(), 1.2, 6.0, 10.0, "")
	if _mode_time >= DASH_TIME * (SLOW if slowed else 1.0):
		player.velocity = player.velocity.limit_length(8.0)
		end_mode()


func _start_slow_motion() -> void:
	if slowed:
		return
	slowed = true
	_ticks_before = Engine.physics_ticks_per_second
	Engine.time_scale = SLOW
	Engine.physics_ticks_per_second = roundi(_ticks_before / SLOW)  # still smooth while time crawls
	changed.emit()


func end_slow_motion() -> void:
	if not slowed:
		return
	slowed = false
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = _ticks_before
	changed.emit()


# ---------------------------------------------------------------- water and earth

func _freeze() -> void:
	var ice := PowerFx.ice_material(0.95)
	var sheet := PowerShapes.floe(2.25, 0.3)
	_sound("chime")
	if player.swimming:  # a floe comes up under you
		var here: Vector3 = player.global_position
		var top := Island.SEA_LEVEL + 0.15
		PowerBlock.make(root, Transform3D(Basis(), Vector3(here.x, top - 0.15, here.z)), Vector3(4.5, 0.3, 4.5), ice, true, sheet).style = "ice"
		player.global_position = Vector3(here.x, top + 0.1, here.z)
		player.velocity = Vector3.ZERO
		return
	var hit := aim(30.0)
	if hit["collider"] is Monster:
		(hit["collider"] as Monster).hurt(8.0, Vector3.ZERO, "ice")
		PowerFx.burst(root, hit["point"], Color(0.75, 0.92, 1.0), 24, 3.0, 0.16, 0.6, "ice")
		return
	var from: Vector3 = player.head.global_position
	var dir := look()
	if dir.y < -0.02:
		var at := from + dir * ((Island.SEA_LEVEL - from.y) / dir.y)
		var reached: float = from.distance_to(at)
		if reached < 30.0 and from.distance_to(hit["point"]) > reached - 0.3 and main.world.island.height_at(at.x, at.z) < Island.SEA_LEVEL:
			PowerBlock.make(root, Transform3D(Basis(), at), Vector3(4.5, 0.3, 4.5), ice, true, sheet).style = "ice"
			return
	strike(hit["point"], 2.5, 8.0, 0.0, "ice")
	PowerFx.burst(root, hit["point"], Color(0.75, 0.92, 1.0), 24, 3.0, 0.16, 0.6, "ice")


func _raise_stone() -> void:
	if not _outdoors():
		return
	var stone := Build.material(Color(0.5, 0.45, 0.4), 0.95)
	var at := _ground_aim(14.0)
	var feet: Vector3 = player.global_position
	if player.is_on_floor() and Vector2(at.x - feet.x, at.z - feet.z).length() < 1.6:
		# A pillar under you: you go up with it.
		var size := Vector3(1.6, 3.0, 1.6)
		if not _clear_for(feet + Vector3(0, 3.1 + 0.9, 0), Vector3(0.7, 1.7, 0.7)):
			player.toast("No room to go up here.")
			return
		PowerBlock.make(root, Transform3D(Basis(), feet + Vector3(0, 1.4, 0)), size, stone, false, PowerShapes.slabs(size))
		player.global_position = feet + Vector3(0, 3.0, 0)
		player.velocity.y = 5.0
		shake(0.25)
		_sound("thud")
		return
	var facing := look()
	facing.y = 0.0
	var wall := Transform3D(Basis.looking_at(facing.normalized()), at + Vector3(0, 1.0, 0))
	if not _clear_for(wall.origin + Vector3(0, 0.4, 0), Vector3(4.0, 1.8, 0.5), wall.basis):
		player.toast("Something's in the way of a wall there.")
		return
	PowerBlock.make(root, wall, Vector3(4.0, 2.6, 0.5), stone, false, PowerShapes.slabs(Vector3(4.0, 2.6, 0.5)))
	burst(at + Vector3(0, 0.3, 0), Color(0.5, 0.45, 0.4), 20, 4.0, 0.2, 0.8)
	shake(0.2)
	_sound("thud")


## Nothing standing in this box (the ground itself doesn't count).
func _clear_for(at: Vector3, size: Vector3, turn := Basis()) -> bool:
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(turn, at)
	query.exclude = [player.get_rid()]
	for hit in player.get_world_3d().direct_space_state.intersect_shape(query, 8):
		var thing := hit["collider"] as Node
		if thing and thing.name != "Terrain" and not thing is Monster:
			return false
	return true


# ---------------------------------------------------------------- magic

func _blink() -> void:
	var from: Vector3 = player.global_position
	var hit := aim(REACH)
	var at: Vector3 = hit["point"]
	var normal: Vector3 = hit["normal"]
	if hit["collider"] != null:
		at += normal * 0.05 if normal.y > 0.6 else normal * 0.5 - Vector3(0, 0.9, 0)
	var back := -look()
	for step in 40:  # step back towards you until there's room to stand
		var spot := at + back * step * 0.5
		if spot.distance_to(from) < 1.0:
			break
		var ground: float = main.world.island.height_at(spot.x, spot.z)
		if not main.is_indoors(spot):
			spot.y = maxf(spot.y, ground + 0.1)
		if Vector2(spot.x, spot.z).distance_to(main.world.middle) < main.world.edge and player._room_for_body(player.BODY_HEIGHT, spot):
			_blink_back = from
			_blink_to(spot)
			return
	player.toast("No room to land there.")


func _blink_to(spot: Vector3, except: Array[RID] = []) -> void:
	var from: Vector3 = player.global_position
	if not player._room_for_body(player.BODY_HEIGHT, spot, except):
		player.toast("Something's standing there now.")
		return
	burst(chest(), colour(), 40, 5.0)
	player.global_position = spot
	player.velocity = Vector3.ZERO
	player.set_gliding(false)
	_blink_back = from
	burst(chest(), colour(), 40, 5.0)
	_sound("zap")


func _grab(only_monsters := false) -> void:
	var hit := aim(30.0)
	var thing := hit["collider"] as Node3D
	if not only_monsters and thing is Pickable and _may_move(thing as Pickable) or thing is Monster:
		_grabbed = thing
	else:
		var near := targets_near(hit["point"], 1.5)
		for other in near:
			if other is Pickable and not only_monsters or other is Monster:
				_grabbed = other
				break
	if _grabbed:
		_sound("zap")


func _hold_grab() -> void:
	if not is_instance_valid(_grabbed) or _grabbed.is_queued_for_deletion():
		_grabbed = null
		return
	if not Input.is_action_pressed("throw"):
		_release_grab(true)
		return
	var want: Vector3 = player.head.global_position + look() * 5.0
	var to := want - _grabbed.global_position
	if to.length() > 40.0:
		_release_grab(false)
		return
	var v := (to * 7.0).limit_length(20.0)
	if _grabbed is RigidBody3D:
		(_grabbed as RigidBody3D).sleeping = false
		(_grabbed as RigidBody3D).linear_velocity = v
	else:
		_grabbed.call("carry", v, 0.1)
	PowerFx.beam(root, hand(), _grabbed.global_position, colour(), 0.015, 0.05)


func _release_grab(throw: bool) -> void:
	var thing := _grabbed
	_grabbed = null
	if not throw or thing == null or not is_instance_valid(thing):
		return
	if thing is RigidBody3D:
		(thing as RigidBody3D).linear_velocity = look() * 20.0
	else:
		thing.call("hurt", 15.0, look() * 20.0, "stun")
	_sound("throw")


func _chain() -> void:
	var from := hand()
	var hit := aim(40.0)
	var at: Vector3 = hit["point"]
	var done: Array[Node3D] = []
	for near in targets_near(at, 3.0):
		if near.is_in_group("power_target"):
			at = near.call("centre")
			break
	PowerFx.lightning(root, from, at, colour())
	for jump in 5:
		var next: Node3D = null
		for thing in targets_near(at, 1.5 if jump == 0 else 8.0):
			if thing.is_in_group("power_target") and not done.has(thing):
				next = thing
				break
		if next == null:
			break
		var to: Vector3 = next.call("centre")
		if jump > 0:
			PowerFx.lightning(root, at, to, colour())
		next.call("hurt", 16.0, Vector3.ZERO, "stun")
		done.append(next)
		at = to
	if done.is_empty():
		strike(at, 1.5, 0.0, 5.0, "")
	burst(at, colour(), 14, 5.0)
	_sound("zap")


func _summon() -> void:
	if is_instance_valid(familiar) and familiar.kind != form_id():
		familiar.leave()  # a different fox answers
		familiar = null
	if not is_instance_valid(familiar):
		familiar = Familiar.new()
		familiar.kind = form_id()
		familiar.colour = colour()
		familiar.powers = self
		root.add_child(familiar)
		familiar.global_position = player.global_position + player.global_basis * Vector3(1.0, 1.6, -1.0)
		burst(familiar.global_position, colour(), 40, 4.0)
		_sound("chime")
		return
	familiar.attack_at(aim(REACH)["point"])


## What is that? A look at its name and what it's about.
func appraise() -> String:
	var hit := aim(REACH)
	var thing := hit["collider"] as Node
	while thing and thing != main:
		if thing is Monster:
			return (thing as Monster).describe()
		if thing is TrainingDummy:
			return "Training dummy. Weak to everything. Doesn't hold a grudge."
		if thing is Townsperson:
			var work: String = (thing as Townsperson).work
			return "%s. %s." % [(thing as Townsperson).person_name, work.capitalize() if not work.is_empty() else "Lives in town"]
		if thing is ItemPickup:
			return ItemDB.display_name((thing as ItemPickup).item_id)
		if thing is Placeable:
			return ItemDB.display_name(str((thing as Placeable).item_id))
		if thing is Pickable:
			return (thing as Pickable).display_name.capitalize()
		if thing.name == "Terrain":
			return "The island. Solid ground, as far as you can tell."
		if not str(thing.name).begins_with("@"):
			return str(thing.name).capitalize()
		thing = thing.get_parent()
	return "Nothing there to appraise."


func _begin_chant() -> void:
	if _chant >= 0.0 or not _outdoors():
		return
	_chant = CHANT
	_chant_at = _ground_aim(REACH)
	PowerFx.sigil(root, _chant_at, colour(), 11.0, CHANT * 1.4)
	PowerFx.sigil(root, _chant_at, Color(1.0, 0.8, 0.3), 6.0, CHANT * 1.4)
	PowerFx.ring(root, _chant_at, colour(), 11.0, CHANT)
	_sound("bell")


func _update_chant(delta: float) -> void:
	if _chant < 0.0:
		return
	_chant -= delta
	if _chant >= 0.0:
		return
	_chant = -1.0
	blast(_chant_at, colour(), 11.0, 0.8)
	blast(_chant_at, Color(1.0, 0.8, 0.35), 7.0, 0.6)
	burst(_chant_at + Vector3(0, 1, 0), Color(1.0, 0.7, 0.3), 70, 22.0, 0.3, 1.2)
	PowerFx.ring(root, _chant_at, Color.WHITE, 18.0, 0.6)
	strike(_chant_at + Vector3(0, 1, 0), 11.0, 250.0, 14.0, "burn")
	shake(1.0)
	_sound("thud")


func _meteors(at: Vector3) -> void:
	for k in 7:
		var land := at if k == 0 else at + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		var from := land + Vector3(randf_range(-6, 6), 26.0 + k * 7.0, randf_range(-6, 6))
		var rock := PowerBolt.make(self, from, (land - from).normalized() * 26.0, Color(1.0, 0.5, 0.2), 0.7, "rock", "fire")
		rock.damage = 40.0
		rock.radius = 3.2
		rock.push = 9.0
		rock.effect = "burn"
		rock.boom = true
	_sound("flame")
