extends SceneTree
## Uses every power like a player would, and fights the monsters:
##   godot --headless --fixed-fps 60 --path . --script res://tests/powers_test.gd
## (--fixed-fps: as fast as the computer can, not in real time.)
## Its own user:// files, never your save.

var _main: Node3D
var _player: CharacterBody3D
var _powers: Powers
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _fail(text: String) -> void:
	_failures.append(text)
	print("FAIL: ", text)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.library_path = "user://powers_library.json"
	_main.settings_path = "user://powers_settings.json"
	_main.save_path = "user://powers_save.json"
	_main.planner_path = "user://powers_planner.json"
	_main.synvy_session_path = "user://powers_synvy.cfg"
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never the real servers
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	_main.weather.set_kind("clear", 100000.0, true)
	_main.day_night.set_hour(12.0)
	_player = _main.player
	_powers = _main.powers
	await _frames(40)
	_main.monsters.set_physics_process(false)  # none but the ones the test spawns
	await _check_picking()
	await _check_web()
	await _check_suit()
	await _check_speed()
	await _check_elements()
	await _check_magic()
	await _check_room_is_safe()
	await _check_monsters()
	await _check_save()
	if _failures.is_empty():
		print("POWERS TEST PASSED")
	else:
		print("POWERS TEST FAILED: %d" % _failures.size())
	_main.queue_free()
	await process_frame
	quit(0 if _failures.is_empty() else 1)


## Puts you somewhere, facing `at`, standing still, with a power picked.
func _stand(p: Vector3, at: Vector3, power: String) -> void:
	_powers.set_current("")
	_player.global_position = p
	_player.velocity = Vector3.ZERO
	_powers.set_current(power)
	for i in 40:  # settled on your feet (or swimming)
		await physics_frame
		if _player.is_on_floor() or _player.swimming:
			break
	_look_at(at)
	await _frames(2)


func _look_at(at: Vector3) -> void:
	var to: Vector3 = at - _player.head.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func _press(action: String, down := true) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	if down:
		Input.action_press(action)
		_player.on_action(event)
	else:
		Input.action_release(action)


func _tap(action: String) -> void:
	_press(action)
	await _frames(1)
	_press(action, false)


func _hold(actions: Array[String], frames: int) -> void:
	for action in actions:
		Input.action_press(action)
	await _frames(frames)
	for action in actions:
		Input.action_release(action)


## Open, level ground in the west of the yard.
func _yard() -> Vector3:
	return Vector3(-8.0, 0.1, 13.0)


func _check_picking() -> void:
	await _tap("powers")
	if not _main.power_ui.visible or not _player.input_locked:
		_fail("O should open the powers window")
	for power in Powers.LIST:
		for style: String in [Glyphs.KEYBOARD, Glyphs.XBOX]:
			Glyphs.style = style
			if PowerUI.help_text(power["id"]).contains("LMB") != (style == Glyphs.KEYBOARD):
				_fail("%s: help should name the buttons you're using" % power["id"])
	Glyphs.style = Glyphs.KEYBOARD
	_main.power_ui.pick("fire")
	if _main.power_ui.visible or _player.input_locked or _powers.current != "fire":
		_fail("Picking fire should close the window with fire ready")
	var key := InputEventAction.new()
	key.action = "hotbar_2"
	key.pressed = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_player._unhandled_input(key)
		if not _powers.current.is_empty():
			_fail("1-9 should put the power away")


func _check_web() -> void:
	# A swing in the open: off the ground, along, and never past the line's length.
	await _stand(Vector3(-8.0, 0.1, 15.0), Vector3(-40.0, 12.0, 15.0), "web")
	var from := _player.global_position
	Input.action_press("move_forward")
	_press("throw")
	if _powers.mode != "swing":
		_fail("LMB with web should start a swing")
	var top := 0.0
	var fastest := 0.0
	for i in 70:
		await physics_frame
		top = maxf(top, _player.global_position.y)
		fastest = maxf(fastest, _player.velocity.length())
		if _powers.mode == "swing" and _powers.chest().distance_to(_powers._anchor) > _powers._rope + 0.8:
			_fail("The web stretched to %.1f of %.1f m" % [_powers.chest().distance_to(_powers._anchor), _powers._rope])
			break
	if top < 1.5 or fastest < 6.0 or _player.global_position.distance_to(from) < 6.0:
		_fail("The swing went nowhere (top %.1f, fastest %.1f, %.1f m along)" % [top, fastest, _player.global_position.distance_to(from)])
	_press("throw", false)
	Input.action_release("move_forward")
	await _frames(2)
	if _powers.mode == "swing":
		_fail("Letting go of LMB should let go of the web")
	# Up a tall building: jump at it, hold W, over the top.
	var tower := _building()
	var face: Vector3 = tower["at"]
	var normal: Vector3 = tower["normal"]
	await _stand(face + normal * 1.2, face, "web")
	Input.action_press("move_forward")
	await _tap("jump")
	await _frames(40)
	if _powers.mode != "crawl":
		_fail("Jumping at a wall holding W should stick to it (mode '%s')" % _powers.mode)
	Input.action_press("sprint")
	for i in 900:
		await physics_frame
		if _powers.mode != "crawl":
			break
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await _frames(60)
	if _player.global_position.y < float(tower["top"]) - 1.0:
		_fail("Crawling should take you onto the roof (%.1f m of %.1f)" % [_player.global_position.y, tower["top"]])
	# Zip back to the ground.
	await _stand(face + normal * 6.0, face + Vector3(0, 9, 0), "web")
	await _tap("use_held")
	await _frames(35)
	if _player.global_position.y < 3.0:
		_fail("RMB should zip you up to where you aim (%.1f m)" % _player.global_position.y)
	_powers.stop()


## A tall building's street side: a point on its face, which way it looks, its roof.
func _building() -> Dictionary:
	var space := _main.get_world_3d().direct_space_state
	for x in range(56, 100, 2):
		for from_z: float in [26.0]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 11.0, from_z), Vector3(x, 11.0, from_z - 30.0))
			var hit := space.intersect_ray(q)
			if hit.is_empty() or (hit["normal"] as Vector3).z < 0.9:
				continue
			var p: Vector3 = hit["position"]
			var low := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.0, from_z - 6.0), Vector3(x, 1.0, p.z - 1.0)))
			if low.is_empty() or absf((low["position"] as Vector3).z - p.z) > 0.1:
				continue
			var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 100.0, p.z - 1.0), Vector3(x, 0.0, p.z - 1.0)))
			return {"at": Vector3(x, 0.2, p.z), "normal": Vector3(0, 0, 1), "top": (roof["position"] as Vector3).y}
	_fail("No tall building found to climb")
	return {"at": Vector3.ZERO, "normal": Vector3(0, 0, 1), "top": 0.0}


func _check_suit() -> void:
	await _stand(_yard(), _yard() + Vector3(-30, 20, 0), "suit")
	await _tap("jump")
	await _frames(12)
	await _tap("jump")
	await _frames(2)
	if _powers.mode != "fly":
		_fail("Space in the air should start flying")
	await _hold(["move_forward", "sprint"], 90)
	if _player.global_position.y < 6.0:
		_fail("Flying where you look should climb (%.1f m)" % _player.global_position.y)
	var hover := _player.global_position.y
	await _frames(60)
	var settled := _player.global_position.y
	await _frames(60)
	if absf(_player.global_position.y - settled) > 0.5 or hover < 5.0:
		_fail("Letting go should hover (%.1f to %.1f)" % [settled, _player.global_position.y])
	# The edge of the world holds high up too.
	_player.global_position = Vector3(Island.CENTER.x - Powers.EDGE + 5.0, 60.0, Island.CENTER.y)
	_look_at(_player.head.global_position + Vector3(-50, 5, 0))
	await _hold(["move_forward", "sprint"], 60)
	if Vector2(_player.global_position.x, _player.global_position.z).distance_to(Island.CENTER) > Powers.EDGE + 0.5:
		_fail("The suit flew off the edge of the world")
	# Landing ends it.
	_player.global_position = _yard() + Vector3(0, 3, 0)
	_player.velocity = Vector3.ZERO
	await _hold(["crouch"], 120)
	if _powers.mode == "fly" or _player.global_position.y > 0.6:
		_fail("Coming down onto the ground should land you")
	await _hit_dummy("suit", "throw")
	await _hit_dummy("suit", "use_held")


func _hit_dummy(power: String, action: String) -> void:
	var dummy: TrainingDummy = _main.world.get_node("TrainingDummy2")
	var before := dummy.hits
	await _stand(dummy.global_position + Vector3(6.0, 0.1, 0), dummy.centre(), power)
	_press(action)
	await _frames(50)
	_press(action, false)
	for i in 220:  # whirlwinds and gravity take a few seconds
		if dummy.hits > before:
			break
		await physics_frame
	await _frames(20)
	if dummy.hits == before:
		_fail("%s (%s) didn't hit the training dummy" % [power, action])


func _check_speed() -> void:
	# Along Main Street's edge, flat out.
	await _stand(Vector3(-8.0, 0.1, 21.5), Vector3(30.0, 1.6, 21.5), "speed")
	await _hold(["move_forward", "sprint"], 40)
	var fast := Vector2(_player.velocity.x, _player.velocity.z).length()
	if fast < 18.0:
		_fail("Super speed only reached %.1f m/s" % fast)
	# Over the sea without sinking.
	var shore := Vector3(Island.CENTER.x - Island.RADIUS - 8.0, 0.0, Island.CENTER.y)
	await _stand(Vector3(shore.x, Island.SEA_LEVEL + 0.3, shore.z), shore + Vector3(0, 0, 60), "speed")
	_player.global_position = Vector3(shore.x, Island.SEA_LEVEL + 0.3, shore.z)  # as if running off the beach
	_player.swimming = false
	_player.velocity = Vector3(0, 0, 20)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _frames(50)
	if _player.swimming or _player.global_position.y < Island.SEA_LEVEL - 0.3:
		_fail("Super speed should run over the sea (y %.2f)" % _player.global_position.y)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await _frames(90)
	if not _player.swimming:
		_fail("Slowing down on the sea should drop you in")
	# Slow time: the world slows, and everything's put back after.
	await _stand(_yard(), _yard() + Vector3(-9, 1.6, 0), "speed")
	var ticks := Engine.physics_ticks_per_second
	await _tap("use_held")
	if not is_equal_approx(Engine.time_scale, Powers.SLOW):
		_fail("RMB should slow time")
	_player.input_locked = true
	await _frames(3)
	_player.input_locked = false
	if Engine.time_scale != 1.0 or Engine.physics_ticks_per_second != ticks:
		_fail("Opening a window should give time its speed back")
	await _tap("use_held")
	_powers.set_current("")
	if Engine.time_scale != 1.0:
		_fail("Putting super speed away should give time its speed back")
	await _stand(_yard(), _yard() + Vector3(20, 1.6, 0), "speed")
	var from := _player.global_position
	await _tap("throw")
	await _frames(25)
	if _player.global_position.distance_to(from) < 6.0:
		_fail("The dash only went %.1f m" % _player.global_position.distance_to(from))


func _check_elements() -> void:
	for power: String in ["fire", "water", "earth", "air"]:
		await _hit_dummy(power, "throw")
	await _hit_dummy("fire", "use_held")
	await _hit_dummy("air", "use_held")
	# The jumps.
	for power: String in ["fire", "air"]:
		await _stand(_yard(), _yard() + Vector3(-9, 1.6, 0), power)
		await _tap("jump")
		await _frames(15)
		var before := _player.global_position.y
		await _tap("jump")
		await _frames(20)
		if _player.global_position.y < before + 0.8:
			_fail("%s: Space in the air should take you up again" % power)
		await _frames(150)
	# Air pushes a loose thing outdoors.
	var ball := _loose_thing(_yard() + Vector3(-3, 0.5, 0))
	await _stand(_yard(), ball.global_position, "air")
	var at := ball.global_position
	await _tap("throw")
	await _frames(30)
	if ball.global_position.distance_to(at) < 1.0:
		_fail("A gust should push loose things")
	ball.queue_free()
	# Earth: landing from high up knocks what's round you back.
	var near: TrainingDummy = _main.world.get_node("TrainingDummy2")
	await _stand(near.global_position + Vector3(4, 0.1, 0), near.centre(), "earth")
	var hits_before := near.hits
	_player.global_position.y += 6.0
	await _frames(90)
	if near.hits == hits_before:
		_fail("Earth: a hard landing should send out a shockwave")
	# Earth: a pillar under you, and a wall in front.
	await _stand(_yard(), _yard() + Vector3(0.0, 0, -0.5), "earth")
	await _tap("use_held")
	await _frames(100)
	if _player.global_position.y < 2.5 or not _player.is_on_floor():
		_fail("Looking down, RMB should lift you on a pillar (%.2f m)" % _player.global_position.y)
	for block in get_nodes_in_group("power_block"):
		block.free()
	await _stand(_yard(), _yard() + Vector3(-5, 0, 0), "earth")
	await _tap("use_held")
	await _frames(3)
	var hit := _powers.aim(20.0)
	if not hit["collider"] is PowerBlock:
		_fail("RMB should raise a stone wall in front of you")
	for block in get_nodes_in_group("power_block"):
		block.free()
	# Water: a floe to climb out on.
	await _stand(Vector3(Island.CENTER.x - Island.RADIUS - 14.0, Island.SEA_LEVEL - 1.3, Island.CENTER.y), Vector3(-200, 0, 10), "water")
	await _frames(30)
	if not _player.swimming:
		_fail("The water test should start in the sea")
	await _tap("use_held")
	await _frames(40)
	if _player.swimming or not _player.is_on_floor():
		_fail("Freezing the sea should leave you standing on ice")
	_look_at(_player.global_position + Vector3(0, 0, 5))
	await _tap("use_held")
	await _frames(3)
	if get_nodes_in_group("power_block").size() != 2:
		_fail("Freezing the water ahead should make another floe")
	for block in get_nodes_in_group("power_block"):
		block.free()


func _loose_thing(at: Vector3) -> Pickable:
	var ball := Pickable.new()
	ball.display_name = "ball"
	ball.mass = 0.5
	ball.add_child(Build.box_shape(Vector3(0.3, 0.3, 0.3)))
	_main.add_child(ball)
	ball.global_position = at
	return ball


func _check_magic() -> void:
	# Teleport out and back.
	await _stand(_yard(), _yard() + Vector3(-6, 0, -4), "blink")
	var from := _player.global_position
	await _tap("throw")
	await _frames(5)
	if _player.global_position.distance_to(from) < 5.0 or not _player._room_for_body(_player.BODY_HEIGHT):
		_fail("Teleport should put you where you look, in the clear (%s)" % _player.global_position)
	await _tap("use_held")
	await _frames(5)
	if _player.global_position.distance_to(from) > 1.0:
		_fail("RMB should swap you back")
	# At a wall: in front of it, not in it.
	await _stand(Vector3(-2.0, 0.1, 14.0), Vector3(-2.0, 1.0, 0.0), "blink")
	await _tap("throw")
	await _frames(5)
	if _main.is_indoors(_player.global_position) or not _player._room_for_body(_player.BODY_HEIGHT):
		_fail("Teleporting at the house should stop outside it (%s)" % _player.global_position)
	# Gravity: lift, then throw.
	var ball := _loose_thing(_yard() + Vector3(-4, 0.4, 0))
	await _frames(20)
	await _stand(_yard(), ball.global_position, "gravity")
	_press("throw")
	_look_at(_yard() + Vector3(-10, 8, 0))
	await _frames(40)
	if ball.global_position.y < 2.0:
		_fail("Gravity should lift what you grab (%.1f m)" % ball.global_position.y)
	_press("throw", false)
	await _frames(2)
	if ball.linear_velocity.length() < 10.0:
		_fail("Letting go should throw it")
	ball.queue_free()
	await _hit_dummy("storm", "throw")
	await _hit_dummy("storm", "use_held")
	await _hit_dummy("gravity", "use_held")
	# Heal and appraise.
	_powers.vitals.hurt(60.0)
	await _stand(_yard(), _main.world.get_node("TrainingDummy1").centre(), "light")
	if _main.hud.get_node("PowerHud")._bar.value > 45.0:
		_fail("Hurt, the health bar should say so")
	await _tap("throw")
	if _powers.vitals.health < Vitals.FULL:
		_fail("Holy Light should heal you")
	if not _powers.appraise().begins_with("Training dummy"):
		_fail("Appraising the dummy said '%s'" % _powers.appraise())
	# The explosion: after the chant, not before.
	var dummy: TrainingDummy = _main.world.get_node("TrainingDummy2")
	await _stand(dummy.global_position + Vector3(12, 0.1, 0), dummy.global_position, "nova")
	var before := dummy.hits
	await _tap("throw")
	await _frames(20)
	if dummy.hits != before:
		_fail("The explosion should wait for the chant")
	await _frames(80)
	if dummy.hits == before or dummy.last_damage < 200.0:
		_fail("The explosion should hit hard (%.0f)" % dummy.last_damage)
	before = dummy.hits
	await _tap("use_held")
	await _frames(200)
	if dummy.hits == before:
		_fail("Meteors should land around the dummy")


## Indoors nothing of yours moves, and the big spells refuse.
func _check_room_is_safe() -> void:
	var duck: Pickable = _main.game_room.find_child("RubberDuck", true, false)
	var at := duck.global_position
	for power: String in ["suit", "fire", "air", "gravity", "nova"]:
		await _stand(Vector3(-2.6, 0.1, -0.2), at, power)
		await _tap("throw")
		await _frames(30)
		await _tap("use_held")
		await _frames(20)
	if duck.global_position.distance_to(at) > 0.1:
		_fail("Powers shouldn't move things in the game room (duck moved %.2f m)" % duck.global_position.distance_to(at))
	if _powers._chant >= 0.0:
		_fail("No explosions in the house")


## The modelled golem: puts itself together, raises its fists before they land
## (so you can get away, or stop it), and leaves its rocks behind.
func _check_golem_body(rift: Vector3) -> void:
	var monsters: Monsters = _main.monsters
	for escape: String in ["", "walk away", "stun it"]:
		_powers.vitals.heal()
		await _stand(rift + Vector3(0, 0.6, 0), rift + Vector3(3, 1, 0), "")
		var golem := monsters.spawn("golem", rift + Vector3(3, 0.5, 0))
		var body := golem._body
		if body == null:
			_fail("The golem should have its model")
			golem.free()
			return
		if body.clip_name() != "rise":
			_fail("A new golem should put itself together (%s)" % body.clip_name())
		for i in 400:
			await physics_frame
			if golem._swing > 0.0:
				break
		if golem._swing <= 0.0 or body.clip_name() != "attack" or _powers.vitals.health < Vitals.FULL:
			_fail("The golem should raise its fists before anything hurts")
		match escape:
			"walk away":
				_player.global_position += (_player.global_position - golem.global_position).normalized() * 3.0
			"stun it":
				golem.hurt(1.0, Vector3.ZERO, "stun")
		await _frames(int(Monster.SWING * 60.0) + 3)
		if (_powers.vitals.health < Vitals.FULL) != escape.is_empty():
			_fail("Golem's blow: health %.0f after \"%s\"" % [_powers.vitals.health, escape])
		golem.hurt(9999.0, Vector3.ZERO, "")
		await _frames(2)
		if not is_instance_valid(body) or body.clip_name() != "die" or monsters.alive() != 0:
			_fail("A beaten golem should fall apart")
		else:
			body.free()


func _check_monsters() -> void:
	var monsters: Monsters = _main.monsters
	var rift: Vector3 = monsters.rift.global_position
	if not monsters.wild(rift) or monsters.wild(Vector3.ZERO) or monsters.wild(Vector3(110, 0, 26)):
		_fail("The rift belongs in the woods, the house and town don't")
	# Each kind comes for you and hurts you.
	for kind: String in Monster.KINDS:
		_powers.vitals.heal()
		await _stand(rift + Vector3(0, 0.6, 0), rift + Vector3(5, 1, 0), "")
		var foe := monsters.spawn(kind, rift + Vector3(5, 0.5, 0))
		var hurt := false
		for i in 420:
			await physics_frame
			if _powers.vitals.health < Vitals.FULL - 5.0:
				hurt = true
				break
		if not hurt:
			_fail("%s never got you (at %.1f m)" % [kind, foe.global_position.distance_to(_player.global_position)])
		foe.free()
	await _check_golem_body(rift)
	# Hits, weaknesses, freezing, dying, the goal.
	_powers.vitals.heal()
	var slime := monsters.spawn("slime", rift + Vector3(6, 0.5, 0))
	slime.hurt(10.0, Vector3.ZERO, "burn")
	if not is_equal_approx(slime.health, 45.0 - 16.0):
		_fail("Fire should hurt a slime more (%.1f left)" % slime.health)
	slime.hurt(1.0, Vector3.ZERO, "ice")
	await _frames(20)
	var stood := Vector2(slime.global_position.x, slime.global_position.z)
	await _frames(40)
	if Vector2(slime.global_position.x, slime.global_position.z).distance_to(stood) > 0.4:
		_fail("Frozen, a slime shouldn't move")
	if not slime.describe().contains("Slime"):
		_fail("Appraising a slime should say so")
	slime.hurt(500.0, Vector3.ZERO, "")
	await _frames(2)
	if monsters.alive() != 0 or not _main.goals.is_done("monster"):
		_fail("Beating a monster should count")
	# The familiar fights by itself.
	await _stand(rift + Vector3(0, 0.6, 0), rift + Vector3(8, 1, 0), "summon")
	await _tap("throw")
	var golem := monsters.spawn("golem", rift + Vector3(8, 0.5, 0))
	await _frames(150)
	if not is_instance_valid(golem) or golem.health >= 160.0:
		_fail("The familiar should attack monsters on its own")
	monsters.clear()
	await _tap("use_held")
	await _frames(3)
	if _powers.familiar != null:
		_fail("RMB should send the familiar home")
	# They keep out of your yard, and can't touch you there.
	_player.global_position = _yard()
	if monsters.prey().is_finite():
		_fail("You should be safe in your yard")
	# Waves off (forms_test plays those): the rift keeps a few about while you're near, none when monsters are off.
	_main.settings.world["monster_waves"] = false
	_main.apply_world()
	monsters.set_physics_process(true)
	_player.global_position = rift + Vector3(12, 1.0, 0)
	_powers.set_current("suit")
	_player.input_locked = true
	for i in 30:
		monsters._wait = 0.0
		await _frames(2)
	if monsters.alive() != Monsters.RIFT_MOST:
		_fail("The rift should keep %d monsters out (%d)" % [Monsters.RIFT_MOST, monsters.alive()])
	_main.settings.world["monsters"] = false
	_main.apply_world()
	await _frames(10)
	if monsters.alive() != 0:
		_fail("Turning monsters off should clear them")
	_main.settings.world["monsters"] = true
	_main.settings.world["monster_waves"] = true
	_main.apply_world()
	monsters.set_physics_process(false)
	_player.input_locked = false
	# Knocked out: home, whole again.
	_powers.vitals.hurt(500.0)
	await _frames(3)
	if not _main.is_indoors(_player.global_position) or _powers.vitals.health < Vitals.FULL:
		_fail("Knocked out, you should wake up at home")


func _check_save() -> void:
	_powers.set_current("earth")
	var data: Dictionary = _main.save_game.collect(_main)
	_powers.set_current("")
	_main.save_game.apply(_main, data)
	if _powers.current != "earth":
		_fail("The save should remember your power")
	_powers.set_current("")
	await _frames(2)
