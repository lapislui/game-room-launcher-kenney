extends SceneTree
## The pets: each has a body, follows you, fights, comes along to the other
## planet, rests, and is remembered; the dial works with mouse, keys and pad.
##   godot --headless --fixed-fps 60 --path . --script res://tests/pets_test.gd

var _failures := 0
var _main: Node
var _pets: Pets
var _player: CharacterBody3D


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


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	await _frames(2)
	_key(code, false)
	await _frames(2)


## The , key. Headless there's no captured mouse, so the walking keys are
## called directly.
func _open_key(down: bool) -> void:
	_key(KEY_COMMA, down)
	if down:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_COMMA
		event.pressed = true
		_player.on_action(event)
	await _frames(3)


func _start() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set(file + "_path", "user://pets_test_%s.json" % file)
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pets_test_%s.json" % file))
	_main.synvy_session_path = "user://pets_test_synvy.cfg"
	_main.desktop_folder = "user://pets_test_desktop/"
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	_player = _main.player
	_pets = _main.pets


func _run() -> void:
	_start()
	await _frames(20)
	_check_looks()
	await _check_dial()
	await _check_indoors()
	await _main.planets.go(Planets.ISLAND)
	_main.monsters.set_physics_process(false)
	for entry in Pets.LIST:
		await _check_follows(entry["id"])
		await _check_fights(entry["id"])
	await _check_rests()
	await _check_strokes()
	await _check_comes_along()
	_check_saved()
	print("PETS TEST PASSED" if _failures == 0 else "PETS TEST FAILED")
	quit(1 if _failures else 0)


## Every pet has its model, its picture and every bone the moves turn.
func _check_looks() -> void:
	for entry in Pets.LIST:
		var id := str(entry["id"])
		_check(ResourceLoader.exists("res://assets/models/pets/%s_icon.png" % id), "%s has no picture" % id)
		var look := PetLook.create(id)
		_check(look != null, "%s has no model" % id)
		if look == null:
			continue
		root.add_child(look)
		for how: String in ["stand", "go", "fly", "sit", "sleep"]:
			look.strike(0.3, id == "dragon")
			for i in 5:
				look.animate(1.0 / 60.0, how, 4.0, 0.3)
			for bone: String in look._want:
				if not look._bones.has(bone) and PetLook.FOUR_LEGS.has(id):
					_check(bone.begins_with("tail_") or bone.begins_with("neck_") or bone == "jaw", "%s has no bone %s" % [id, bone])
			_check(look.mouth().is_finite(), "%s: broken pose (%s)" % [id, how])
		for shape: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
			_check((shape.get_surface_override_material(0) as ShaderMaterial).get_shader_parameter("paint") != null, "%s isn't painted" % id)
		look.queue_free()


func _check_dial() -> void:
	var ui: PetUI = _main.pet_ui
	await _open_key(true)
	await _open_key(false)
	_check(ui.visible and _player.input_locked, "The , key should open the pets")
	for k in ui.dial.order.size():
		var there := ui.dial.at(ui.dial.power_way(k) * 180.0).x
		_check(there == k, "the mouse can't reach %s" % ui.dial.order[k])
	await _tap(KEY_RIGHT)
	await _tap(KEY_RIGHT)
	await _tap(KEY_ENTER)
	_check(not ui.visible and _pets.current == "fox" and is_instance_valid(_pets.pet), "Enter should call the fox (%s)" % _pets.current)
	await _open_key(true)  # hold, point, let go
	await _frames(2)
	ui.point(ui.dial.order.find("owl"))
	await _frames(25)
	await _open_key(false)
	_check(not ui.visible and _pets.current == "owl", "Letting go should pick (%s)" % _pets.current)
	_main.open_pets(false)
	await _frames(3)
	var tilt := InputEventJoypadMotion.new()
	tilt.axis = JOY_AXIS_LEFT_X
	tilt.axis_value = 1.0
	Input.parse_input_event(tilt)
	Input.flush_buffered_events()
	await _frames(2)
	tilt.axis_value = 0.0  # and let go of it
	Input.parse_input_event(tilt)
	Input.flush_buffered_events()
	_check(ui.dial.id() == "fox" or ui.dial.id() == "wolf", "the stick should point (%s)" % ui.dial.id())
	await _tap(KEY_Q)
	_check(not ui.visible and _pets.current.is_empty() and _pets.pet == null, "Q should send it home")
	_main.open_powers()
	await _frames(3)
	await _tap(KEY_E)
	_check(ui.visible and not _main.power_ui.visible, "E on the powers dial should open the pets")
	ui.close()
	await _frames(3)
	_check(not _player.input_locked, "Closing should give your controls back")


## In your room the dragon's small, and inside with you.
func _check_indoors() -> void:
	_player.global_position = _main.PLAYER_SPAWN
	await _frames(10)
	_pets.choose("dragon")
	await _frames(90)
	_check(_pets.pet.scale.x < 0.4, "The dragon should shrink indoors (%.2f)" % _pets.pet.scale.x)
	_check(_main.is_indoors(_pets.pet.global_position), "The dragon should be in the room with you (%s)" % _pets.pet.global_position)
	_check(absf(_pets.pet.global_position.y - _player.global_position.y) < 0.5, "It should be on the floor (%s)" % _pets.pet.global_position)


func _check_follows(id: String) -> void:
	_main.monsters.clear()
	_player.global_position = Vector3(-8, 0.1, 13)
	_player.velocity = Vector3.ZERO
	await _frames(5)
	_pets.choose("")
	_pets.choose(id)
	await _frames(20)
	var pet := _pets.pet
	_check(pet.global_position.distance_to(_player.global_position) < 8.0, "%s should come to you" % id)
	var before := pet.global_position
	_player.global_position = Vector3(-8, 0.1, 26)
	var moves := {}
	for i in 60 * 5:
		await physics_frame
		moves[pet.how] = true
	var away := pet.global_position.distance_to(_player.global_position)
	_check(away < float(Pets.info(id)["keep"]) + 3.5 and pet.global_position.distance_to(before) > 3.0, "%s should follow you (%.1f m off)" % [id, away])
	_check(moves.has("fly" if id == "owl" else "go"), "%s should be seen moving (%s)" % [id, moves.keys()])
	_check(pet._air < 0.3, "%s should be back on the ground (%.1f)" % [id, pet._air])
	_player.global_position = Vector3(-30, 0.1, 40)  # out of reach: it's there again anyway
	await _frames(60 * 6)
	_check(pet.global_position.distance_to(_player.global_position) < 9.0, "%s got lost (%.1f m)" % [id, pet.global_position.distance_to(_player.global_position)])


func _check_fights(id: String) -> void:
	_player.global_position = _main.monsters.rift.global_position + Vector3(8, 1, 0)
	await _frames(90)
	_pets.pet.come_to_you()
	var foe: Monster = _main.monsters.spawn("golem", _player.global_position + Vector3(9, 0.3, 0))
	foe.stunned = 60.0
	var full := foe.health
	var beaten: int = _main.monsters.beaten_count
	for i in 60 * 12:
		await physics_frame
		if not is_instance_valid(foe):
			break
	_check(not is_instance_valid(foe) or foe.health < full - 60.0, "%s should hurt a monster (%.0f of %.0f left)" % [id, foe.health if is_instance_valid(foe) else 0.0, full])
	if is_instance_valid(foe):
		foe.hurt(9999.0, Vector3.ZERO, "")
	_check(_main.monsters.beaten_count > beaten, "It should count as beaten (%s)" % id)
	await _frames(60)
	_check(_pets.pet._foe == null, "%s should come back after the fight" % id)


func _check_rests() -> void:
	_player.global_position = Vector3(-8, 0.1, 13)
	_pets.choose("wolf")
	_pets.pet.come_to_you()
	await _frames(60)
	_pets.pet._still = Pet.SIT_AFTER
	await _frames(5)
	_check(_pets.pet.how == "sit", "The wolf should sit (%s)" % _pets.pet.how)
	_pets.pet._still = Pet.SLEEP_AFTER
	await _frames(60)
	_check(_pets.pet.how == "sleep" and _pets.pet.look._lids < 0.2, "The wolf should sleep, eyes shut (%s)" % _pets.pet.how)
	_main.monsters.frozen = true  # a game's running
	var was: Vector3 = _pets.pet.global_position
	_player.global_position += Vector3(8, 0, 0)
	for i in 60:
		_main.monsters.frozen = true  # main keeps setting it back: this window isn't hidden
		await physics_frame
	_check(_pets.pet.global_position == was, "It should stay asleep while a game runs")
	_main.monsters.frozen = false


func _check_strokes() -> void:
	_pets.pet.come_to_you()
	_player.velocity = Vector3.ZERO
	await _frames(10)
	var from: Vector3 = _player.global_position + Vector3(0, 1.6, 0)
	_pets.pet.global_position = _player.global_position + Vector3(0, 0, -1.8)
	var way := (_pets.pet.centre() - from).normalized()
	_check(_pets.looked_at(from, way) == _pets.pet, "You should be able to stroke it")
	_check(_pets.looked_at(from, -way) == null, "Not with your back to it")
	_check(_pets.pet.get_prompt().contains("[E]"), "It should say how")
	_pets.pet.stroke(_player)


func _check_comes_along() -> void:
	await _main.planets.go(Planets.MOON)
	await _frames(30)
	_check(is_instance_valid(_pets.pet) and _pets.pet.visible and _pets.pet.global_position.distance_to(_player.global_position) < 8.0, "Your pet should come along to the moon")
	_pets.pet.global_position = _player.global_position + Vector3(0, 3.6, 0)  # up on the roof
	await _frames(60 * 6)
	_check(absf(_pets.pet.global_position.y - _player.global_position.y) < 1.5, "It should get down off the roof (%s)" % _pets.pet.global_position)


func _check_saved() -> void:
	_main.save_now(true)
	_pets.choose("")
	_main.save_game.load_into(_main)
	_check(_pets.current == "wolf", "Your pet should be saved (%s)" % _pets.current)
