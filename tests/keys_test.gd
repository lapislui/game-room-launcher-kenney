extends SceneTree
## Changing the keys in Settings: the new key works and the old one doesn't,
## two controls swap, the hints and prompts follow, and it's all saved.
##   godot --headless --fixed-fps 60 --path . --script res://tests/keys_test.gd

const SETTINGS := "user://keys_test_settings.json"

var _failures := 0
var _main: Node
var _tab: KeysTab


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


func _click(button: MouseButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.position = Vector2(3, 3)
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames(1)


## Does pressing `code` count as this control?
func _is(action: String, code: int) -> bool:
	var event: InputEvent
	if code > 0:
		event = InputEventKey.new()
		(event as InputEventKey).physical_keycode = code as Key
		(event as InputEventKey).pressed = true
	else:
		event = InputEventMouseButton.new()
		(event as InputEventMouseButton).button_index = -code as MouseButton
		(event as InputEventMouseButton).pressed = true
	return event.is_action_pressed(action)


func _start() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("settings_path", SETTINGS)
	_main.set("library_path", "user://keys_test_games.json")
	_main.set("save_path", "user://keys_test_save.json")
	_main.set("load_save_on_start", false)
	_main.set("scan_on_startup", false)
	root.add_child(_main)
	await _frames(20)
	_tab = _main.pause_menu.keys_tab


func _run() -> void:
	for path: String in [SETTINGS, "user://keys_test_games.json", "user://keys_test_save.json"]:
		DirAccess.remove_absolute(path)
	KeyBinds.reset_all()

	# As the game comes: no control gets in another's way, and the hints read as they always did.
	for action: String in KeyBinds.actions():
		for code: int in KeyBinds.codes(action):
			_check(KeyBinds.clashes(action, code).is_empty(), "%s starts on a key that %s has too" % [action, KeyBinds.clashes(action, code)])
	await _start()
	_check(str(_main._hint_label.text).begins_with("WASD move   Shift sprint   E use / pocket   hold E carry   1-9 / [ ] select   Tab backpack   LMB use / throw   RMB / U use carried"),
		"the hint bar should read as before: %s" % _main._hint_label.text)
	_check(not str(_main._hint_label.text).contains("{") and not str(_main.pause_menu.controls_text()).contains("{"), "every {name} in the hints should be filled in")
	_check(not Glyphs.drive_hint(_main.DRIVE_HINT).contains("{"), "every {name} in the car hint should be filled in: %s" % Glyphs.drive_hint(_main.DRIVE_HINT))
	for power: Dictionary in PowerBook.LIST:
		for i in (power["forms"] as Array).size():
			_check(not PowerUI.help_text(power["id"], i).contains("{"), "a name isn't filled in: %s" % PowerUI.help_text(power["id"], i))
	for id: String in ItemDB.ITEMS:
		_check(not Glyphs.translate(str(ItemDB.def(id)["desc"])).contains("{"), "a name isn't filled in: %s" % ItemDB.def(id)["desc"])

	# In Settings: click a key, press another.
	_main.pause_menu._open_menu()
	_main.pause_menu.open_keys()
	await _frames(2)
	_check(_tab.is_visible_in_tree(), "open_keys should show the Keys tab")
	(_tab._buttons["interact"][0] as Button).pressed.emit()
	_check(_tab.is_waiting(), "clicking a key should wait for the new one")
	await _tap(KEY_KP_5)
	_check(not _tab.is_waiting() and KeyBinds.codes("interact") == [KEY_KP_5, 0], "Num 5 should be Use now")
	_check(_is("interact", KEY_KP_5) and not _is("interact", KEY_E), "the new key should work and the old one not")
	_check(_main._has_pad_event("interact"), "the controller's button should still be there")
	_check(Glyphs.translate("[E]  Open      [Hold E]  Pick up") == "[Num 5]  Open      [Hold Num 5]  Pick up", "prompts should name the new key")
	_check(str(_main._hint_label.text).contains("Num 5 use / pocket"), "the hint bar should name the new key")

	# Esc leaves it alone, and so does a key that can't be used.
	_tab.wait_for("jump", 0)
	await _tap(KEY_ESCAPE)
	_check(not _tab.is_waiting() and KeyBinds.codes("jump") == [KEY_SPACE, 0] and _main.pause_menu.is_menu_open() and _tab.is_visible_in_tree(), "Esc should only stop the waiting")
	_tab.wait_for("jump", 0)
	await _tap(KEY_META)
	_check(KeyBinds.codes("jump") == [KEY_SPACE, 0] and KeyBinds.refused, "the Windows key can't be used")

	# A key that's taken: the two swap. Space is jump and handbrake, C is crouch and the car's camera.
	_tab.wait_for("map", 0)
	await _tap(KEY_K)
	_check(KeyBinds.codes("map") == [KEY_K, 0] and KeyBinds.codes("phone") == [KEY_M, 0], "map and phone should swap")
	_check(_tab._said.text.contains("Phone"), "it should say what moved: %s" % _tab._said.text)
	KeyBinds.assign("jump", 0, KEY_C)
	_check(KeyBinds.codes("crouch_toggle") == [KEY_SPACE, 0] and KeyBinds.codes("car_camera") == [KEY_SPACE, 0], "both controls on C should get Space")
	# Shared on purpose: the camera only works in the car.
	KeyBinds.assign("car_camera", 0, KEY_V)
	_check(KeyBinds.codes("view_toggle") == [KEY_V, 0], "V can be the car's camera and first / third person")
	# A spare that would leave another control with nothing is refused.
	var was := KeyBinds.custom.duplicate(true)
	KeyBinds.assign("pets", 1, KEY_G)
	_check(KeyBinds.refused and KeyBinds.custom == was, "a spare shouldn't take a control's only key")
	KeyBinds.assign("menu", 0, KEY_F1)
	_check(KeyBinds.refused and KeyBinds.codes("menu")[0] == KEY_ESCAPE, "Esc always opens the menu")
	KeyBinds.assign("menu", 1, KEY_F1)
	_check(KeyBinds.codes("menu") == [KEY_ESCAPE, KEY_F1], "the menu can have a second key")
	# Changing places, and taking the spare off.
	KeyBinds.assign("inventory", 0, KEY_I)
	_check(KeyBinds.codes("inventory") == [KEY_I, KEY_TAB], "the two slots should change places")
	KeyBinds.clear_second("inventory")
	_check(KeyBinds.codes("inventory") == [KEY_I, 0], "the spare should come off")

	# A mouse button works too.
	_tab.wait_for("sprint", 1)
	await _click(MOUSE_BUTTON_XBUTTON1)
	_check(_is("sprint", -MOUSE_BUTTON_XBUTTON1) and KeyBinds.name_of("sprint", true) == "Shift / Mouse 4", "Mouse 4 should sprint")
	_tab.wait_for("zoom", 0)
	await _click(MOUSE_BUTTON_LEFT)
	_check(KeyBinds.codes("zoom")[0] == -MOUSE_BUTTON_LEFT and KeyBinds.codes("throw")[0] == -MOUSE_BUTTON_MIDDLE, "LMB should go to zoom and the middle button to Use")
	_check(Glyphs.translate("[LMB]  Throw") == "[Middle mouse]  Throw", "prompts should name the mouse button")
	_tab.changed.emit()

	# With a controller the prompts name its buttons.
	_main.set_input_style(Glyphs.XBOX)
	_check(Glyphs.translate("[{car_camera}]  Camera      {throw} to eat") == "[Y]  Camera      RT to eat", "a controller's own buttons should show")
	_main.set_input_style(Glyphs.PLAYSTATION)
	_check(Glyphs.translate("[{power_big}]  Wave      {jump} up") == "[D-pad down]  Wave      Cross up", "PlayStation names should show")
	_main.set_input_style(Glyphs.KEYBOARD)

	# In the room: the new keys do the job.
	_main.pause_menu._close_menu()
	await _frames(3)
	var player: Node = _main.player
	var lamp: bool = player.flashlight.visible
	KeyBinds.assign("flashlight", 0, KEY_F6)
	_main.apply_keys()
	for code: Key in [KEY_F, KEY_F6]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = true
		player.on_action(event)
		_check(player.flashlight.visible == (lamp if code == KEY_F else not lamp), "only F6 should switch the flashlight now")
	_key(KEY_C, true)
	_check(KeyBinds.held("jump") and not KeyBinds.held("crouch_toggle"), "held() should follow the new keys")
	_key(KEY_C, false)

	# Saved, and there again next time.
	_main.settings.keys = KeyBinds.custom
	_main.settings.save_settings()
	var kept := KeyBinds.custom.duplicate(true)
	_main.queue_free()
	await _frames(5)
	KeyBinds.reset_all()
	KeyBinds.apply()
	await _start()
	_check(KeyBinds.custom == kept, "the keys should come back: %s, not %s" % [KeyBinds.custom, kept])
	_check(_is("interact", KEY_KP_5) and str(_main._hint_label.text).contains("Num 5 use / pocket"), "the saved keys should work and show from the start")
	_check(_tab._buttons.is_empty(), "the Keys tab should be empty until it's opened, to keep the room light")
	_main.pause_menu._open_menu()
	_main.pause_menu.open_keys()
	await _frames(2)
	_check((_tab._buttons["interact"][0] as Button).text == "Num 5", "the Keys tab should show the saved keys")

	# Nonsense in the file does no harm.
	KeyBinds.read({"jump": "x", "map": [0, 0], "phone": [0, float(KEY_F7)], "nothing": [1, 2], "menu": [float(KEY_F1), 0], "pets": [-4.0, 0]})
	_check(KeyBinds.custom == {"phone": [KEY_F7, 0]}, "only what makes sense should be read: %s" % KeyBinds.custom)

	# All of it back.
	KeyBinds.reset_all()
	_tab.changed.emit()
	_check(_is("interact", KEY_E) and Glyphs.translate("[E]  Open") == "[E]  Open" and (_main.settings.keys as Dictionary).is_empty(), "every key should go back")

	_main.queue_free()
	await _frames(5)
	DirAccess.remove_absolute(SETTINGS)
	print("KEYS TEST PASSED" if _failures == 0 else "KEYS TEST FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
