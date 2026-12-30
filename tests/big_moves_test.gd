extends SceneTree
## Uses the big move of every power on a group of monsters: it has to do what
## the book says, keep you waiting, and leave nothing behind.
##   godot --headless --fixed-fps 60 --path . --script res://tests/big_moves_test.gd
## PART=1, 2, 3 (a third of the powers each) or 4 (the rest) does only that.
## Its own user:// files, never your save.

const YARD := Vector3(-8.0, 0.1, 13.0)

var _main: Node3D
var _player: CharacterBody3D
var _powers: Powers
var _monsters: Monsters
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(good: bool, text: String) -> void:
	if not good:
		_failures += 1
		print("FAIL: ", text)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _run() -> void:
	_check_book()
	_main = load("res://scenes/main.tscn").instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set("%s_path" % file, "user://big%s_%s.json" % [OS.get_environment("PART"), file])
	_main.synvy_session_path = "user://big_synvy.cfg"
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"
	_main.desktop_folder = "user://big%s_desktop/" % OS.get_environment("PART")  # its own, so tests can run side by side
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	_main.weather.set_kind("clear", 100000.0, true)
	_main.day_night.set_hour(12.0)
	_player = _main.player
	_powers = _main.powers
	_monsters = _main.monsters
	await _frames(10)
	await _main.planets.go(Planets.ISLAND)
	await _frames(40)
	_monsters.set_physics_process(false)
	var part := OS.get_environment("PART")
	for third in 3:
		if part.is_empty() or part == str(third + 1):
			await _check_every(third)
	if part.is_empty() or part == "4":
		await _check_button()
		await _check_waiting()
		await _check_own_ways()
	print("BIG MOVES TEST PASSED" if _failures == 0 else "BIG MOVES TEST FAILED")
	_main.queue_free()
	await process_frame
	quit(mini(_failures, 1))


func _check_book() -> void:
	for power in PowerBook.LIST:
		var id: String = power["id"]
		_check(PowerBook.BIG.has(id), "%s has no big move" % id)
		if not PowerBook.BIG.has(id):
			continue
		_check(HeroMoves.MOVES.has(PowerBook.BIG[id]["cast"]), "%s: your body can't do %s" % [id, PowerBook.BIG[id]["cast"]])
		_check(float(PowerBook.BIG[id]["wait"]) >= 15.0, "%s: too short a wait for a big move" % id)
	_check(PowerBook.BIG.size() == PowerBook.LIST.size(), "a big move for a power that isn't there")


## You in the yard with this power and monsters in front of you.
func _stage(id: String, kinds: Array[String]) -> Array[Monster]:
	_powers.set_current("")
	_powers.forms.reset()
	_powers.vitals.heal()
	if is_instance_valid(_powers.familiar):
		_powers.familiar.queue_free()
		_powers.familiar = null
	for node in get_nodes_in_group("monster"):
		node.queue_free()
	for node in _powers.root.get_children():
		node.queue_free()
	_player.global_position = YARD
	_player.velocity = Vector3.ZERO
	await _frames(3)
	var out: Array[Monster] = []
	for k in kinds.size():
		out.append(_monsters.spawn(kinds[k], YARD + Vector3(-7.0 - k % 2 * 2.0, 0.3, (k - (kinds.size() - 1) / 2.0) * 2.2)))
	_look_at(YARD + Vector3(-7.5, 0.6, 0))
	_powers.set_current(id)
	await _frames(2)
	return out


func _look_at(at: Vector3) -> void:
	var to: Vector3 = at - _player.head.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func _tap() -> void:
	var event := InputEventAction.new()
	event.action = "power_big"
	event.pressed = true
	_player.on_action(event)


func _check_every(third: int) -> void:
	for n in range(third, PowerBook.LIST.size(), 3):
		var id: String = PowerBook.LIST[n]["id"]
		var foes := await _stage(id, ["golem", "golem", "golem"])
		_tap()
		_check(_powers.big.left(id) > 0.0, "%s: the big move didn't go off" % id)
		_check(_player.body_look.call("move_name") == PowerBook.BIG[id]["cast"], "%s: your body doesn't move" % id)
		var lost := 0.0
		var hurt := {}
		for i in 480:  # 8 seconds
			await physics_frame
			for k in foes.size():
				if not is_instance_valid(foes[k]) or foes[k].health < foes[k].full:
					hurt[k] = true
		for foe: Variant in foes:
			lost += (foe as Monster).full - (foe as Monster).health if is_instance_valid(foe) else 160.0
		_check(hurt.size() == 3, "%s: %d of 3 monsters were hurt" % [id, hurt.size()])
		_check(lost >= 180.0, "%s: only %d damage in all for a big move" % [id, lost])
		_check(_player.global_position.is_finite() and _player.global_position.distance_to(YARD) < 6.0, "%s moved you to %s" % [id, _player.global_position])
		for foe: Variant in foes:
			if is_instance_valid(foe):
				var at := (foe as Monster).global_position
				_check(at.is_finite() and at.y > _monsters.ground(at) - 1.6, "%s left a monster at %s" % [id, at])
		_powers.set_current("")
		for node in get_nodes_in_group("monster"):
			node.queue_free()
		if is_instance_valid(_powers.familiar):
			_powers.familiar.leave()
		for i in 660:  # everything it made goes away by itself
			if _powers.root.get_children().all(func(node: Node) -> bool: return node is Decal):
				break
			await physics_frame
		var over: Array[String] = []
		for node in _powers.root.get_children():
			if node is Decal:
				continue  # a mark on the ground: those stay a while (polish_test)
			if not str(node.name).contains("Particles") or not (node as CPUParticles3D).one_shot:
				over.append("%s %s" % [node.get_class(), node.name])
		if id != "shadow":  # the fallen leave a mark there
			_check(over.size() <= _powers.forms.fallen.size(), "%s left %s" % [id, over])
		print("  %s: %d damage" % [PowerBook.BIG[id]["name"], lost])


func _check_button() -> void:
	await _stage("fire", [])
	for event: InputEvent in [InputEventKey.new(), InputEventJoypadButton.new()]:
		_powers.big.reset()
		if event is InputEventKey:
			(event as InputEventKey).physical_keycode = KEY_T
			(event as InputEventKey).pressed = true
		else:
			(event as InputEventJoypadButton).button_index = JOY_BUTTON_DPAD_DOWN
			(event as InputEventJoypadButton).pressed = true
		_player.on_action(event)
		_check(_powers.big.left("fire") > 0.0, "%s should do the big move" % event.as_text())
	_powers.big.reset()
	_powers.set_current("")
	_tap()
	_check(_powers.big.waits.is_empty(), "no power, no big move")


func _check_waiting() -> void:
	await _stage("water", ["golem"])
	_tap()
	var things := _powers.root.get_child_count()
	var first := _powers.big.left("water")
	_tap()
	_check(_powers.root.get_child_count() == things and _powers.big.left("water") == first, "a second go should have to wait")
	_check(PowerUI.help_text("water", 0, 12.4).contains("Great Wave (13 s)"), "the corner should count down: %s" % PowerUI.help_text("water", 0, 12.4))
	_powers.set_current("storm")
	_check(_powers.big.left("storm") == 0.0, "each power has its own wait")
	_powers.set_current("water")
	await _frames(60)
	_check(absf(first - _powers.big.left("water") - 1.0) < 0.1, "the wait should run down")
	_main.set_process(false)  # it sets this from the window
	_monsters.frozen = true
	var before := _powers.big.left("water")
	await _frames(20)
	_check(_powers.big.left("water") == before, "the wait should stop while a game runs")
	_monsters.frozen = false
	_main.set_process(true)
	for id: String in ["blink", "time", "speed"]:  # nothing to use it on
		await _stage(id, [])
		_look_at(YARD + Vector3(0, 40, 0.1))
		for dummy in get_nodes_in_group("power_target"):
			dummy.remove_from_group("power_target")
			dummy.add_to_group("put_back")
		_tap()
		_check(_powers.big.left(id) == 0.0, "%s with no monsters shouldn't cost you the wait" % id)
		for dummy in get_nodes_in_group("put_back"):
			dummy.remove_from_group("put_back")
			dummy.add_to_group("power_target")
	await _stage("nova", [])
	await _main.planets.go(Planets.MOON, true)
	_player.global_position = Vector3(-2, 0.1, 0)
	await _frames(2)
	if _main.is_indoors(_player.global_position):
		_tap()
		_check(_powers.big.left("nova") == 0.0, "no big moves in the house")
	else:
		_check(false, "the test isn't in the house")
	await _main.planets.go(Planets.ISLAND)


func _check_own_ways() -> void:
	# Time: a golem to a quarter, the king only loses a quarter.
	var foes := await _stage("time", ["golem", "king"])
	_tap()
	await _frames(70)
	_check(absf(foes[0].health - foes[0].full * 0.25) < 1.0, "a golem should be at a quarter (%d of %d)" % [foes[0].health, foes[0].full])
	_check(absf(foes[1].health - foes[1].full * 0.75) < 1.0, "the king should be at three quarters (%d of %d)" % [foes[1].health, foes[1].full])
	# The cocoon puts them all in one place, off the ground.
	foes = await _stage("web", ["golem", "golem", "slime"])
	var bundle := _powers._ground_aim(40.0) + Vector3(0, 2.4, 0)
	_tap()
	await _frames(100)
	for foe in foes:
		if is_instance_valid(foe):
			_check(foe.centre().distance_to(bundle) < 3.6, "a %s got away from the cocoon (%.1f m)" % [foe.kind, foe.centre().distance_to(bundle)])
	# The long drop is a long drop.
	foes = await _stage("blink", ["golem"])
	_tap()
	await _frames(3)
	_check(foes[0].global_position.y > 10.0, "the long drop starts at %.1f m" % foes[0].global_position.y)
	await _frames(60)
	_check(not is_instance_valid(foes[0]) or foes[0].global_position.y < 2.0, "it should have landed")
	# The wave takes them away.
	foes = await _stage("water", ["golem"])
	var from := foes[0].global_position.x
	_tap()
	await _frames(120)
	_check(from - foes[0].global_position.x > 6.0, "the wave moved it %.1f m" % (from - foes[0].global_position.x))
	# The storm and the sanctuary keep shots out. Payback gives them back.
	for id: String in ["air", "light", "shield"]:
		await _stage(id, [])
		_tap()
		await _frames(40)
		for k in 3:
			var shot := PowerBolt.make(_powers, YARD + Vector3(-12, 1.2, k - 1.0), Vector3(14, 0, 0), Color.WHITE, 0.14)
			shot.from_monster = true
			shot.damage = 20.0
		await _frames(80)
		_check(_powers.vitals.health >= Vitals.FULL, "%s: a shot got through" % id)
	_check(_powers.vitals.spared >= 20.0, "payback should add up what it kept off you (%d)" % _powers.vitals.spared)
	# The maw swallows the weak and only bites the strong.
	foes = await _stage("devour", ["golem", "golem", "king"])
	foes[0].health = 60.0
	_powers.vitals.hurt(50.0)
	_tap()
	await _frames(90)
	_check(not is_instance_valid(foes[0]) and is_instance_valid(foes[1]) and is_instance_valid(foes[2]), "the maw should take the weak golem and no other")
	_check(_powers.forms.eaten == "golem" and _powers.vitals.health > 60.0, "eating it should heal you and stay with you")
	# The legion doesn't count as your five shadows.
	await _stage("shadow", [])
	_tap()
	await _frames(2)
	_check(get_nodes_in_group("shadow_ally").size() == 8 and _powers.forms.shadows().is_empty(), "eight shadows, none of them your own")
	# The fox comes if it isn't there, grows, and shrinks again.
	await _stage("summon", [])
	_tap()
	await _frames(60)
	_check(is_instance_valid(_powers.familiar) and _powers.familiar.scale.x > 4.0, "the fox should be huge")
	_powers.familiar.great_left = 0.0
	await _frames(90)
	_check(_powers.familiar.scale.x < 1.0, "the fox should shrink again")
	_powers.familiar.leave()
	# A game starting stops all of it.
	await _stage("earth", ["golem"])
	_tap()
	await _frames(10)
	_main.set_process(false)  # it sets this from the window
	_monsters.frozen = true
	_check(_powers.root.get_children().any(func(n: Node) -> bool: return n is StoneGiant), "no giant")
	for node in _powers.root.get_children():
		if node is StoneGiant:
			var age: float = (node as StoneGiant)._age
			await _frames(10)
			_check((node as StoneGiant)._age == age, "the giant should stop while a game runs")
			break
	_monsters.frozen = false
	_main.set_process(true)
	# Knocked out or a save loaded: nothing hangs over.
	_powers.forms.reset()
	_check(_powers.big.waits.is_empty(), "a fresh start should clear the waits")
