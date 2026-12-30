extends SceneTree
## Uses both buttons of every form of every power on a real monster, checks
## what lasts (shields, gates, time, shadows), then plays the waves:
##   godot --headless --fixed-fps 60 --path . --script res://tests/forms_test.gd
## Its own user:// files, never your save.

## Forms whose button has to hurt the monster in front of you.
const LMB_HURTS := ["web_trap", "web_volt", "suit_heavy", "suit_nano", "speed_bolt", "fire_blue", "fire_burst", "fire_volt",
	"water_ice", "earth_sand", "earth_metal", "earth_lava", "air_dome", "air_free", "master", "master_full", "gravity_hole",
	"gravity_push", "storm_black", "light_sun", "nova_star", "nova_cut", "shield_wrath", "devour",
	"ring", "ring_build", "ring_arms", "sorcerer", "sorcerer_portal", "sorcerer_bind"]
const RMB_HURTS := ["web_trap", "suit_heavy", "speed_bolt", "fire_blue", "fire_burst", "water_ice", "water_heal", "water_puppet",
	"earth_sand", "earth_lava", "air_dome", "air_free", "master", "master_full", "blink_swap", "gravity_hole", "gravity_push",
	"storm_black", "light_sun", "nova_star", "nova_cut", "shadow_lord", "shield", "shield_wrath",
	"ring_build", "ring_arms", "sorcerer_bind"]
const YARD := Vector3(-8.0, 0.1, 13.0)

var _main: Node3D
var _player: CharacterBody3D
var _powers: Powers
var _monsters: Monsters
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
	_main.library_path = "user://forms_library.json"
	_main.settings_path = "user://forms_settings.json"
	_main.save_path = "user://forms_save.json"
	_main.planner_path = "user://forms_planner.json"
	_main.synvy_session_path = "user://forms_synvy.cfg"
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"
	_main.desktop_folder = "user://forms_desktop/"  # its own, so tests can run side by side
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
	_check_book()
	await _check_attacks()
	await _check_guards()
	await _check_travel()
	await _check_time()
	await _check_shadows()
	await _check_eating()
	await _check_switches()
	await _check_waves()
	if _failures.is_empty():
		print("FORMS TEST PASSED")
	else:
		print("FORMS TEST FAILED: %d" % _failures.size())
	_main.queue_free()
	await process_frame
	quit(0 if _failures.is_empty() else 1)


func _pick(form_id: String) -> void:
	if form_id.is_empty():
		_powers.set_current("")
		return
	for power in Powers.LIST:
		var forms: Array = power["forms"]
		for k in forms.size():
			if forms[k]["id"] == form_id:
				_powers.picked[power["id"]] = k
				_powers.set_current("")
				_powers.set_current(power["id"])
				return
	_fail("No form called %s" % form_id)


func _stand(at: Vector3, look_at: Vector3, form_id: String) -> void:
	_powers.set_current("")
	_powers.forms.reset()
	for node in _main.get_node("PowerEffects").get_children():
		node.free()
	_powers.forms._bubble = null
	_powers.forms.decoy = null
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	await _frames(6)
	_aim(look_at)
	_pick(form_id)
	await _frames(1)


func _aim(at: Vector3) -> void:
	var to: Vector3 = at - _player.head.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func _tap(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.action_press(action)
	_player.on_action(event)
	await _frames(1)
	Input.action_release(action)


## In the yard nothing can go for you, so it stands there and takes it.
func _target(kind := "golem", away := 3.6) -> Monster:
	for node in get_nodes_in_group("monster"):
		node.free()
	return _monsters.spawn(kind, YARD + Vector3(-away, 0.2, 0))


func _check_book() -> void:
	var ids := {}
	for power in PowerBook.LIST:
		if power["forms"][0]["id"] != power["id"]:
			_fail("%s: the first form should have the power's id" % power["id"])
		for form: Dictionary in power["forms"]:
			if ids.has(form["id"]):
				_fail("Two forms called %s" % form["id"])
			ids[form["id"]] = true
	print("%d powers, %d forms" % [PowerBook.LIST.size(), ids.size()])


func _check_attacks() -> void:
	for pair: Array in [[LMB_HURTS, "throw"], [RMB_HURTS, "use_held"]]:
		for id: String in pair[0]:
			var foe := _target()
			await _stand(YARD, foe.centre(), id)
			_aim(foe.centre())
			if id == "fire_blue" and pair[1] == "use_held":
				Input.action_press("use_held")
				await _frames(30)
				Input.action_release("use_held")
			else:
				await _tap(pair[1])
			var hurt := false
			for i in 300:
				if not is_instance_valid(foe) or foe.health < foe.full:
					hurt = true
					break
				await physics_frame
			if not hurt:
				_fail("%s (%s) didn't hurt the monster in front of you" % [id, pair[1]])
	# Aimed at a monster, a ground spell still goes on the ground.
	var tall := _target()
	await _stand(YARD, tall.centre(), "earth_lava")
	_aim(tall.centre())
	if absf(_powers._ground_aim(30.0).y) > 0.3:
		_fail("Lava should lie on the ground, not on the monster (%.1f m up)" % _powers._ground_aim(30.0).y)
	# Webs and prisons hold it.
	for pair: Array in [["web_trap", "throw"], ["shield", "use_held"], ["water_puppet", "use_held"], ["ring_build", "use_held"], ["sorcerer_bind", "use_held"]]:
		var foe := _target()
		await _stand(YARD, foe.centre(), pair[0])
		_aim(foe.centre())
		await _tap(pair[1])
		await _frames(30)
		if foe.held_for <= 0.0:
			_fail("%s should hold a monster still" % pair[0])
	# The puppet: lift it, throw it.
	var puppet := _target("slime")
	await _stand(YARD, puppet.centre(), "water_puppet")
	_aim(puppet.centre())
	Input.action_press("throw")
	_powers.primary()
	_aim(YARD + Vector3(-6, 7, 0))
	await _frames(40)
	if puppet.global_position.y < 1.5:
		_fail("Puppet should lift a monster (%.1f m)" % puppet.global_position.y)
	Input.action_release("throw")
	puppet.free()


func _check_guards() -> void:
	for id: String in ["suit_nano", "air_dome", "light_bless", "ring", "sorcerer"]:
		await _stand(YARD, YARD + Vector3(-9, 1.6, 0), id)
		await _tap("use_held")
		await _frames(2)
		_powers.vitals.hurt(40.0)
		if _powers.vitals.health < Vitals.FULL:
			_fail("%s: nothing should get through the shield" % id)
	for pair: Array in [["shield", 0.25], ["suit_heavy", 0.5]]:
		await _stand(YARD, YARD + Vector3(-9, 1.6, 0), pair[0])
		await _frames(2)
		_powers.vitals.hurt(40.0)
		if absf(Vitals.FULL - _powers.vitals.health - 40.0 * float(pair[1])) > 0.1:
			_fail("%s let %.0f of 40 through" % [pair[0], Vitals.FULL - _powers.vitals.health])
		_powers.vitals.heal()
	await _stand(YARD, YARD + Vector3(-9, 1.6, 0), "earth_metal")
	await _tap("use_held")
	await _frames(2)
	if _powers.forms.guard() > 0.4:
		_fail("Metal armour should take most of a hit")
	# Redirecting sends a shot back at who fired it.
	var foe := _target("golem", 8.0)
	await _stand(YARD, foe.centre(), "fire_volt")
	_aim(foe.centre())
	await _tap("use_held")
	var shot := PowerBolt.make(_powers, foe.centre() + Vector3(1.5, 0, 0), Vector3(13, 0, 0), Color.WHITE, 0.14)
	shot.from_monster = true
	await _frames(90)
	if _powers.vitals.health < Vitals.FULL or foe.health >= foe.full:
		_fail("A redirected shot should hit the monster, not you")
	# Healing goes on for a while.
	await _stand(YARD, YARD + Vector3(-9, 1.6, 0), "water_heal")
	_powers.vitals.hurt(80.0)
	await _tap("throw")
	var first := _powers.vitals.health
	await _frames(120)
	if first < 50.0 or _powers.vitals.health < first + 8.0:
		_fail("Healing water should heal, then keep on healing")
	_powers.vitals.heal()
	# A shield in the air, solid.
	await _stand(YARD, YARD + Vector3(-9, 1.6, 0), "shield")
	await _tap("throw")
	await _frames(3)
	if not _powers.aim(6.0)["collider"] is PowerBlock:
		_fail("The shield should hang in front of you")


func _check_travel() -> void:
	# Through the wall of the house, on the moon.
	await _main.planets.go(Planets.MOON)
	await _stand(Vector3(-2.0, 0.1, 9.0), Vector3(-2.0, 1.6, 0.0), "speed_phase")
	for i in 10:
		if _main.is_indoors(_player.global_position):
			break
		await _tap("throw")
		await _frames(3)
	if not _player._room_for_body(_player.BODY_HEIGHT):
		_fail("Phasing left you inside something (%s)" % _player.global_position)
	if not _main.is_indoors(_player.global_position):
		_fail("Phasing at the house should get you in (%s)" % _player.global_position)
	_monsters.set_physics_process(true)  # the rift finds its clearing again
	await _main.planets.go(Planets.ISLAND)
	await _frames(10)
	_monsters.set_physics_process(false)
	# Gates.
	await _stand(YARD, YARD + Vector3(-5, 0, 0), "blink_gate")
	await _tap("throw")
	_aim(YARD + Vector3(0, 0, 7))
	await _frames(2)
	await _tap("throw")
	if _powers.forms.gates.size() != 2:
		_fail("Two clicks should open two gates (%d)" % _powers.forms.gates.size())
	else:
		await _frames(40)
		var far := _powers.forms.gates[1].global_position
		_player.global_position = _powers.forms.gates[0].global_position + Vector3(0, 0.1, 0)
		await _frames(4)
		if _player.global_position.distance_to(far) > 1.0:
			_fail("Walking into one gate should bring you out of the other")
		await _frames(60)
		if _player.global_position.distance_to(far) > 1.0:
			_fail("You shouldn't bounce straight back through a gate")
	await _tap("use_held")
	if not _powers.forms.gates.is_empty():
		_fail("RMB should close the gates")
	# Swapping places.
	var foe := _target("slime", 7.0)
	await _stand(YARD, foe.centre(), "blink_swap")
	await _frames(20)
	_aim(foe.centre())
	var there := foe.global_position
	await _tap("throw")
	if _player.global_position.distance_to(there) > 1.5 or foe.global_position.distance_to(YARD) > 1.5:
		_fail("Swap should trade your places (you %s, it %s, was %s)" % [_player.global_position, foe.global_position, there])
	foe.free()
	# Weightless and Four Elements fly.
	for id: String in ["air_free", "ring", "master"]:
		await _stand(YARD, YARD + Vector3(-9, 1.6, 0), id)
		await _tap("jump")
		await _frames(12)
		await _tap("jump")
		await _frames(2)
		if _powers.mode != "fly":
			_fail("%s: Space in the air should start flying" % id)
	_powers.set_form(1)
	if _powers.mode != "fly" or _powers.form_id() != "master_full":
		_fail("Changing form in the air shouldn't drop you")


func _check_time() -> void:
	var foe := _target("wisp", 8.0)
	await _stand(YARD, YARD + Vector3(-9, 1.6, 0), "time")
	await _tap("throw")
	var stood := foe.global_position
	await _frames(60)
	if foe.global_position.distance_to(stood) > 0.01:
		_fail("Stopped time should stop a monster")
	await _frames(210)
	if _powers.forms.stop_left > 0.0 or foe.global_position.distance_to(stood) < 0.01:
		_fail("Time should start again after 4 seconds")
	foe.free()
	await _stand(YARD, YARD + Vector3(-9, 1.6, 0), "time")
	await _frames(20)
	_player.global_position += Vector3(4, 0, 0)
	_powers.vitals.hurt(50.0)
	await _frames(10)
	await _tap("use_held")
	await _frames(3)
	if _player.global_position.distance_to(YARD) > 1.0 or _powers.vitals.health < Vitals.FULL:
		_fail("Going back should undo the last few seconds (%.1f m off, %.0f health)" % [_player.global_position.distance_to(YARD), _powers.vitals.health])
	await _stand(YARD, YARD + Vector3(-9, 1.6, 0), "time_haste")
	await _tap("throw")
	if not is_equal_approx(_powers.walk_scale(false), 2.0):
		_fail("Haste should double your speed")


func _check_shadows() -> void:
	var rift := _monsters.rift.global_position
	var here := rift + Vector3(0, 0.6, 0)
	for node in get_nodes_in_group("monster"):
		node.free()
	await _stand(here, here + Vector3(6, 1, 0), "shadow")
	await _tap("throw")
	if not _powers.forms.shadows().is_empty():
		_fail("Nothing's fallen: no shadow should rise")
	for k in 7:
		_monsters.spawn("slime", here + Vector3(4, 0, k - 3)).hurt(500.0, Vector3.ZERO, "")
	await _frames(3)
	await _tap("throw")
	if _powers.forms.shadows().size() != PowerForms.SHADOWS:
		_fail("Seven fell: %d shadows should rise (%d did)" % [PowerForms.SHADOWS, _powers.forms.shadows().size()])
	var foe := _monsters.spawn("golem", here + Vector3(9, 0, 0))
	await _frames(180)
	if is_instance_valid(foe) and foe.health >= foe.full:
		_fail("Shadows should fight for you")
	var ally := _powers.forms.shadows()[0]
	ally.global_position = here + Vector3(0, 0, 5)
	_aim(ally.global_position)
	await _tap("use_held")
	if Vector2(_player.global_position.x, _player.global_position.z).distance_to(Vector2(here.x, here.z)) < 1.0:
		_fail("RMB should swap you with a shadow")
	# Camouflage and afterimages.
	_player.global_position = here
	if not _monsters.prey().is_finite():
		_fail("By the rift you're fair game")
	_pick("web_volt")
	await _tap("use_held")
	if _monsters.prey().is_finite():
		_fail("Camouflaged, monsters shouldn't see you")
	await _tap("throw")
	if not _monsters.prey().is_finite():
		_fail("Attacking should give you away")
	_pick("speed_phase")
	await _tap("use_held")
	_player.global_position = here + Vector3(0, 0, 4)
	if _monsters.prey().distance_to(here) > 1.5:
		_fail("Monsters should go for the afterimage")
	_powers.forms.reset()
	await _frames(3)
	if not _powers.forms.shadows().is_empty():
		_fail("Reset should send the shadows away")
	# Each fox.
	for id: String in ["summon_ember", "summon_guard"]:
		_pick(id)
		await _tap("throw")
		if _powers.familiar == null or _powers.familiar.kind != id:
			_fail("%s should call that fox" % id)
	await _tap("use_held")


func _check_eating() -> void:
	for kind: String in Monster.KINDS:
		var foe := _target(kind)
		foe.health = foe.full * 0.3
		await _stand(YARD, foe.centre(), "devour")
		_aim(foe.centre())
		await _tap("throw")
		if _powers.forms.eaten != Monster.like(kind):
			_fail("Should have eaten a weak %s" % kind)
		var next := _target()
		_aim(next.centre())
		await _tap("use_held")
		await _frames(60)
		if is_instance_valid(next) and next.health >= next.full:
			_fail("What the %s could do should hurt a golem" % kind)
	var strong := _target()
	_powers.forms.eaten = ""
	_aim(strong.centre())
	await _tap("throw")
	if not _powers.forms.eaten.is_empty():
		_fail("A golem in good health shouldn't be eaten")


## R, the health bar, and turning monsters off.
func _check_switches() -> void:
	await _stand(YARD, YARD + Vector3(-9, 1.6, 0), "fire")
	await _tap("rotate_item")
	await _frames(2)  # it changes when you let go
	if _powers.form_id() != "fire_blue":
		_fail("R should change form (%s)" % _powers.form_id())
	var data: Dictionary = _main.save_game.collect(_main)
	_powers.set_form(0)
	_main.save_game.apply(_main, data)
	if _powers.form_id() != "fire_blue":
		_fail("The save should remember your form")
	var bar: ProgressBar = _main.hud.get_node("PowerHud")._bar
	_powers.set_current("")
	_powers.vitals.heal()
	if not bar.is_visible_in_tree() or bar.value < Vitals.FULL:
		_fail("Your health should always show")
	_target()
	_main.open_powers()
	_main.power_ui._monsters.pressed.emit()
	await _frames(2)
	if _monsters.enabled or _monsters.alive() != 0 or _main.settings.world["monsters"]:
		_fail("The powers window should turn monsters off")
	_main.power_ui._monsters.pressed.emit()
	_main.power_ui.close()
	if not _monsters.enabled:
		_fail("...and on again")
	_main.pause_menu._open_menu()
	for key: String in ["monsters", "monster_waves", "monster_night"]:
		_main.pause_menu._menu_controls[key].button_pressed = false
	_main.pause_menu._menu_controls["monster_level"].value = 2.0
	if _monsters.enabled or _monsters.waves_on or _monsters.night_on or _monsters.level != 2.0:
		_fail("The Monsters tab should change what it says")
	for key: String in ["monsters", "monster_waves", "monster_night"]:
		_main.pause_menu._menu_controls[key].button_pressed = true
	_main.pause_menu._menu_controls["monster_level"].value = 1.0
	_main.pause_menu._close_menu()


func _check_waves() -> void:
	for number in range(1, 12):
		var plan := Monsters.plan_wave(number)
		if plan.has("king") != (number % Monsters.BOSS_EVERY == 0):
			_fail("Wave %d: the king comes every fifth" % number)
	if Monsters.plan_wave(1).has("golem"):
		_fail("No golems in the first wave")
	var label: Label = _main.hud.get_node("WaveLabel")
	var rift := _monsters.rift.global_position
	await _stand(rift + Vector3(3, 0.6, 0), rift + Vector3(9, 1, 0), "")
	_monsters.set_physics_process(true)
	await _frames(3)
	if _monsters.state != "rest" or not label.text.begins_with("Wave 1 in"):
		_fail("Near the rift the waves should be about to start (%s, '%s')" % [_monsters.state, label.text])
	for number in range(1, 6):
		_monsters._count = 0.0
		var most_out := 0
		for i in 1200:
			await physics_frame
			_powers.vitals.heal()
			most_out = maxi(most_out, _monsters.alive())
			if i % 60 == 59 and _monsters._queue.size() < 3 or _monsters.alive() >= _monsters.most:
				for node in get_nodes_in_group("monster"):
					if not node.is_queued_for_deletion():
						(node as Monster).hurt(9999.0, Vector3.ZERO, "")
			if _monsters.state == "rest" and _monsters.wave == number:
				break
		if _monsters.best_wave != number:
			_fail("Wave %d should have been cleared (%s)" % [number, _monsters.status()])
			break
		if most_out > _monsters.most:
			_fail("Never more than %d out at once (%d)" % [_monsters.most, most_out])
	if not _main.goals.is_done("king") or not _main.goals.is_done("wave"):
		_fail("Waves and the king should count towards goals")
	# Lost ones come to you.
	_monsters._count = 0.0
	await _frames(400)
	for node: Node3D in get_nodes_in_group("monster"):
		node.global_position = rift + Vector3(-30, 1, 0)
	_monsters._queue.clear()
	_monsters._wave_age = 61.0
	await _frames(2)
	for node: Node3D in get_nodes_in_group("monster"):
		if node.global_position.distance_to(_player.global_position) > 14.0:
			_fail("A lost monster should be brought back (%.0f m)" % node.global_position.distance_to(_player.global_position))
	# Walking away ends it.
	_player.global_position = YARD
	for i in 540:
		await physics_frame
		_powers.vitals.heal()
	if _monsters.state != "idle" or _monsters.alive() != 0 or not label.text.is_empty():
		_fail("Leaving should end the run (%s, %d left)" % [_monsters.state, _monsters.alive()])
	# Knocked out ends it too, and the save keeps your best.
	_player.global_position = rift + Vector3(3, 0.6, 0)
	await _frames(5)
	_powers.vitals.hurt(500.0)
	await _frames(3)
	if _monsters.state != "idle" or _player.global_position.distance_to(_main.COME_ROUND) > 0.5:
		_fail("Knocked out, the run ends and you come round by your front door")
	var data: Dictionary = _main.save_game.collect(_main)
	_monsters.best_wave = 0
	_main.save_game.apply(_main, data)
	if _monsters.best_wave < 5:
		_fail("The save should keep your best wave")
