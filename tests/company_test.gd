extends SceneTree
## Riding your pets, Synvy coming along (at your side, on your back, on a pet,
## in the car, on her bench), and the two worlds in each other's skies.
##   godot --headless --fixed-fps 60 --path . --script res://tests/company_test.gd

var _failures := 0
var _main: Node
var _player: CharacterBody3D
var _synvy: SynvyHelper


func _initialize() -> void:
	_run.call_deferred()


func _check(good: bool, text: String) -> void:
	if not good:
		_failures += 1
		print("FAIL: ", text)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_player.on_action(event)


func _hold(action: String, frames: int) -> void:
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set(file + "_path", "user://company_%s.json" % file)
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://company_%s.json" % file))
	_main.synvy_session_path = "user://company_synvy.cfg"
	_main.desktop_folder = "user://company_desktop/"
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	_player = _main.player
	_synvy = _main.synvy_helper
	await _frames(40)
	_check(_beside() and _synvy.visible, "She should be up and with you from the start (%s)" % _synvy.doing)
	_check(_main.is_indoors(_synvy.global_position), "In your room, too")
	await _check_menu()
	await _check_sky()
	await _main.planets.go(Planets.ISLAND)
	_main.monsters.set_physics_process(false)
	await _frames(20)
	_check(_beside() and _synvy.visible, "She should come to the island")
	await _check_walks()
	await _check_back()
	await _check_flies()
	for entry in Pets.LIST:
		await _check_ride(entry)
	await _check_car()
	await _check_leaving()
	print("COMPANY TEST PASSED" if _failures == 0 else "COMPANY TEST FAILED")
	quit(1 if _failures else 0)


func _beside(far := 4.0) -> bool:
	return _synvy.global_position.distance_to(_player.global_position) < far


func _check_menu() -> void:
	var menu: SynvyMenu = _main.synvy_menu
	_press("synvy")
	await _frames(2)
	_check(menu.visible and _player.input_locked, "Her key should open her menu")
	menu.pick(SynvyHelper.BENCH)
	await _frames(5)
	_check(not menu.visible and _synvy.doing == "sit" and _synvy.look.held == "tablet" and not _synvy._shape.disabled, "She should sit on her bench")
	_check(_synvy.global_position.distance_to(_synvy.bench.global_position) < 0.6, "That's not her bench")
	_synvy.hold_use(_player)
	await _frames(10)
	_check(_synvy.mode == SynvyHelper.WITH and _beside(), "She should come back from her bench")


func _check_sky() -> void:
	var sky: DayNight = _main.day_night
	var stars := sky._sky.sky_material as ShaderMaterial
	var was: float = stars.get_shader_parameter("spin")
	await _frames(30)
	_check(float(stars.get_shader_parameter("spin")) > was, "The planet should turn")
	# From the gaming chair the planet's in the window, whole.
	var chair: Node3D = _main.game_room.get_node("DeskChair")
	var eye: Vector3 = chair.call("get_seat_feet") + Vector3(0, 1.6, 0)
	var way: Vector3 = DayNight.PLANET_WAY
	var on_wall := eye + way * ((-GameRoom.SIZE.x / 2.0 - eye.x) / way.x)
	var spec: Array = GameRoom.WINDOWS[2]
	_check(absf(on_wall.z - float(spec[1])) < 0.45 and on_wall.y > float(spec[2]) + 0.1 and on_wall.y < float(spec[2]) + float(spec[3]) - 0.1, "The planet isn't in the gaming chair's window (%s)" % on_wall)


func _check_walks() -> void:
	_player.global_position = Vector3(-8, 0.1, 13)
	await _frames(10)
	_player.global_position = Vector3(-8, 0.1, 26)
	var seen := {}
	for i in 240:
		await physics_frame
		seen[_synvy.doing] = true
	_check(_beside() and seen.has("walk") and _synvy.doing == "stand", "She should walk after you (%s, %.1f m)" % [seen.keys(), _synvy.global_position.distance_to(_player.global_position)])
	_check(absf(_synvy.global_position.y - _player.global_position.y) < 0.3, "Feet on the ground")
	var from: Vector3 = _player.global_position + Vector3(0, 1.6, 0)
	var way := (_synvy.global_position + Vector3(0, 1.1, 0) - from).normalized()
	_check(_synvy.looked_at(from, way) and not _synvy.looked_at(from, -way), "You should be able to talk to her")
	_player.global_position = Vector3(-30, 0.1, 40)
	await _frames(30)
	_check(_beside(), "Left far behind, she should be there again")


func _check_back() -> void:
	_synvy.hold_use(_player)
	await _frames(20)
	_check(_synvy.doing == "back" and (_player.body_look as HeroLook).resting == "carry", "She should be on your back (%s)" % _synvy.doing)
	await _hold("move_forward", 60)
	var behind: Vector3 = _player.global_basis.inverse() * (_synvy.global_position - _player.global_position)
	_check(behind.z > 0.1 and behind.z < 0.7 and behind.y > 0.0 and behind.y < 0.6, "Not on your back: %s" % behind)
	_check((_player.body_look as HeroLook).move_name() == "carry", "You should have hold of her")
	_main.powers.set_current("fire")
	_main.powers.primary()
	await _frames(3)
	_check((_player.body_look as HeroLook).move_name() != "carry", "Your hands should be free for a spell")
	await _frames(90)
	_check((_player.body_look as HeroLook).move_name() == "carry", "And then hold her again (%s)" % (_player.body_look as HeroLook).move_name())
	_main.powers.set_current("")
	_synvy.set_mode(SynvyHelper.WITH)
	await _frames(20)
	_check(_synvy.doing in ["stand", "walk"] and (_player.body_look as HeroLook).resting.is_empty() and _beside(), "She should get down")


func _check_flies() -> void:
	_main.powers.set_current("suit")
	_main.powers._start_flying()
	_player.global_position += Vector3(0, 14, 0)
	await _frames(120)
	_check(_synvy.doing == "fly" and _synvy.global_position.y > 8.0 and _beside(6.0), "She should fly after you (%s, %s)" % [_synvy.doing, _synvy.global_position])
	_main.powers.set_current("")
	await _frames(200)
	_check(_synvy.doing in ["stand", "walk"], "And land again (%s)" % _synvy.doing)


func _check_ride(about: Dictionary) -> void:
	var id := str(about["id"])
	_player.global_position = Vector3(-8, 0.1, 26)
	_player.rotation.y = 0.0
	_player.head.rotation.x = 0.0
	_player.velocity = Vector3.ZERO
	await _frames(10)
	_main.pets.choose(id)
	await _frames(30)
	var pet: Pet = _main.pets.pet
	pet.global_position = Vector3(-8, 0.0, 22)
	_check(pet.get_prompt().contains("Ride"), "%s: no way on (%s)" % [id, pet.get_prompt()])
	pet.use(_player)
	await _frames(60)
	_check(_player.riding == pet and pet.rider == _player and _player.third_person, "%s should let you on" % id)
	if _player.riding == null:
		return
	_check(_player.current_prompt().contains("Get off"), "It should say how to get off")
	_check(_synvy.doing == "ride", "Synvy should be behind you on the %s (%s)" % [id, _synvy.doing])
	var hips: Vector3 = _player.body_look.global_position + Vector3(0, _player.SADDLE_HIPS, 0)
	_check(absf(hips.y - pet.global_position.y - pet.saddle_height()) < 0.45, "%s: you aren't in the saddle (%.2f, not %.2f)" % [id, hips.y - pet.global_position.y, pet.saddle_height()])
	var start: Vector3 = _player.global_position
	_player.rotation.y = PI  # out over the lawn
	await _hold("move_forward", 90)
	var went: Vector3 = _player.global_position - start
	_check(Vector2(went.x, went.z).length() > 4.0 and pet.global_position.distance_to(_player.global_position) < 0.2, "%s should go where you steer (%s)" % [id, went])
	_check(absf(angle_difference(pet.rotation.y, PI)) < 0.6, "%s should face where it's going" % id)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(15)
	if about["flies"]:
		await _hold("jump", 60)
		_check(pet.airborne and pet.how == "fly" and _player.global_position.y > 4.0, "%s should fly (%.1f m)" % [id, _player.global_position.y])
		await _hold("crouch", 200)
		_check(not pet.airborne, "%s should land" % id)
	else:
		_check(_player.global_position.y > 0.5, "%s should jump (%.1f m)" % [id, _player.global_position.y])
		await _frames(90)
	# Its attack, on a training dummy.
	var dummy := _main.world.find_child("TrainingDummy2", true, false) as Node3D
	_player.global_position = dummy.global_position + Vector3(2.6 + pet.size(), 0.1, 0)
	_player.rotation.y = PI / 2.0
	pet.rotation.y = PI / 2.0
	_player.velocity = Vector3.ZERO
	await _frames(5)
	pet._cool = 0.0
	var foe: Monster = _main.monsters.spawn("golem", dummy.global_position + Vector3(1.4, 0.3, 0))
	foe.stunned = 60.0
	var full := foe.health
	pet.attack(foe.centre())
	_player.head.look_at(foe.centre())
	await _frames(70)
	_check(not is_instance_valid(foe) or foe.health < full, "%s should hurt what you aim it at" % id)
	if is_instance_valid(foe):
		foe.queue_free()
	_player.head.rotation = Vector3.ZERO
	_press("interact")
	await _frames(20)
	_check(_player.riding == null and pet.rider == null and not _player.third_person and is_equal_approx(_player.head.position.y, _player.EYE_HEIGHT), "You should be back on your feet")
	_check(_player.body_look.position.length() < 0.01, "Your body stayed up there")
	await _frames(60)
	_check(_player.is_on_floor() and _synvy.doing in ["stand", "walk"], "Synvy should get off too (%s)" % _synvy.doing)


func _check_car() -> void:
	_player.global_position = _main.car.global_position + Vector3(3, 0.3, 0)
	await _frames(5)
	_main.car.use(_player)
	await _frames(10)
	if _player.driving == null:
		_check(false, "Couldn't get in the car")
		return
	_check(_synvy.doing == "drive" and _beside(2.5), "She should take the seat next to you (%s)" % _synvy.doing)
	_main.car.try_exit()
	await _frames(20)
	_check(_synvy.doing in ["stand", "walk"] and _beside(), "And get out with you (%s)" % _synvy.doing)


## Riding off to the moon, and what's saved.
func _check_leaving() -> void:
	_player.global_position = Vector3(-8, 0.1, 26)
	_main.pets.choose("wolf")
	await _frames(30)
	_main.pets.pet.global_position = Vector3(-8, 0.0, 22)
	_main.pets.pet.use(_player)
	await _frames(10)
	_synvy.set_mode(SynvyHelper.BACK, false)
	await _main.planets.go(Planets.MINE)
	await _frames(20)
	_check(_player.riding == null and _beside() and _synvy.visible, "All three should be down in the mine")
	_check(_synvy.doing == "back", "Still on your back (%s)" % _synvy.doing)
	await _main.planets.go(Planets.MOON, true)
	await _frames(20)
	_check(not _main.pets.pet.can_ride() and _main.pets.pet.get_prompt().contains("Stroke"), "No riding in the house")
	_main.save_now(true)
	_synvy.set_mode(SynvyHelper.BENCH, false)
	_main.save_game.load_into(_main)
	_check(_synvy.mode == SynvyHelper.BACK, "What she does should be saved (%s)" % _synvy.mode)
	_player.sit(_main.game_room.get_node("DeskChair"))
	await _frames(10)
	_check(_synvy.doing in ["stand", "walk"], "She should get down when you sit (%s)" % _synvy.doing)
