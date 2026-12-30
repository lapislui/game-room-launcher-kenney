extends SceneTree
## The powers dial: every power and form can be reached with the mouse, the
## keyboard and a controller; O and R tapped and held.
##   godot --headless --fixed-fps 60 --path . --script res://tests/dial_test.gd

var _failures := 0
var _main: Node
var _ui: PowerUI
var _powers: Powers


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


func _tap_key(code: Key) -> void:
	_key(code, true)
	await _frames(2)
	_key(code, false)
	await _frames(2)


func _pad(button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _stick(x: JoyAxis, way: Vector2) -> void:
	for k in 2:
		var event := InputEventJoypadMotion.new()
		event.axis = (x + k) as JoyAxis
		event.axis_value = way[k]
		Input.parse_input_event(event)
	Input.flush_buffered_events()


## To a spot on the dial, from its middle.
func _mouse(spot: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = _on_screen(spot)
	event.global_position = event.position
	event.relative = Vector2(3, 0)
	root.push_input(event)


func _click(spot: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.position = _on_screen(spot)
		event.global_position = event.position
		root.push_input(event)


func _on_screen(spot: Vector2) -> Vector2:
	return _ui.dial.get_global_transform_with_canvas() * (_ui.dial.size / 2.0 + spot)


func _power_spot(k: int) -> Vector2:
	return _ui.dial.power_way(k) * (PowerDial.MIDDLE + PowerDial.OUT) / 2.0


func _form_spot(k: int) -> Vector2:
	return _ui.dial.form_way(k) * (PowerDial.HOLE + PowerDial.MIDDLE) / 2.0


func _run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set(file + "_path", "user://dial_%s.json" % file)
	_main.set("show_main_menu", false)
	_main.set("load_save_on_start", false)
	_main.set("cover_api_url", "http://127.0.0.1:1/api/v2")
	_main.desktop_folder = "user://dial_desktop/"  # its own, so tests can run side by side
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	await _frames(10)
	await _main.planets.go(Planets.ISLAND)
	await _frames(20)
	_ui = _main.power_ui
	_powers = _main.powers
	_main.player.global_position = Vector3(-8, 0.1, 13)
	_main.pause_menu.set_monsters(false)
	await _frames(10)
	_check_layout()
	await _check_mouse()
	await _check_keys()
	await _check_holding()
	await _check_pad()
	print("DIAL TEST PASSED" if _failures == 0 else "DIAL TEST FAILED")
	quit(mini(_failures, 1))


func _check_layout() -> void:
	var dial := _ui.dial
	_check(dial.order.size() == PowerBook.LIST.size(), "the dial has %d powers" % dial.order.size())
	for power in PowerBook.LIST:
		var id: String = power["id"]
		_check(dial.order.count(id) == 1, "%s isn't on the dial once" % id)
		_check(PowerIcons.LINES.has(id), "%s has no picture" % id)
		for line: Array in PowerIcons.LINES.get(id, []):
			_check(line.size() % 2 == 0 and line.size() >= 4, "%s: a line in its picture has a stray number" % id)


func _check_mouse() -> void:
	for k in _ui.dial.order.size():
		var id := _ui.dial.order[k]
		_main.open_powers()
		await _frames(2)
		_mouse(_power_spot(k))
		_check(_ui.dial.id() == id, "pointing at %s found %s" % [id, _ui.dial.id()])
		var last := _ui.dial.forms().size() - 1
		_mouse(_form_spot(last))
		_check(_ui.dial.id() == id and _ui.dial.form == last, "%s: its last form can't be pointed at" % id)
		_click(_form_spot(last))
		_check(not _ui.visible and not _main.player.input_locked, "%s: a click should pick and close" % id)
		_check(_powers.current == id and int(_powers.picked.get(id, 0)) == last, "%s: the click picked %s %s" % [id, _powers.current, _powers.form_id()])
		await _frames(2)
	_main.open_powers()
	await _frames(2)
	_check(_ui.dial.id() == _powers.current, "it should open on the power you have")
	_mouse(Vector2.ZERO)
	_click(Vector2.ZERO)
	_check(_ui.visible, "a click in the middle shouldn't do anything")
	_mouse(_power_spot(3))
	_mouse(_form_spot(0))
	_click(Vector2(0, 0), MOUSE_BUTTON_WHEEL_DOWN)
	_check(_ui.dial.form == 1, "the wheel should turn the form")
	_ui._none.pressed.emit()
	_check(_powers.current.is_empty() and not _ui.visible, "its button should put powers away")
	_main.open_powers()
	await _frames(2)
	_check(_ui.dial.power == -1, "with no power nothing's pointed at")
	_ui.pick_pointed()
	_check(_ui.visible, "nothing pointed at, nothing picked")
	_ui.close()


func _check_keys() -> void:
	_powers.picked.clear()
	_powers.set_current("fire")
	var at := _ui.dial.order.find("fire")
	_main.open_powers()
	await _frames(2)
	await _tap_key(KEY_RIGHT)
	_check(_ui.dial.power == at + 1, "Right should point at the next power")
	await _tap_key(KEY_LEFT)
	await _tap_key(KEY_DOWN)
	_check(_ui.dial.power == at and _ui.dial.form == 1, "Down should point at the next form")
	var jumps: float = _main.player.global_position.y
	await _tap_key(KEY_SPACE)
	await _frames(4)
	_check(_powers.form_id() == "fire_blue" and not _ui.visible, "Space should pick (%s)" % _powers.form_id())
	_check(absf(float(_main.player.global_position.y) - jumps) < 0.05, "picking with Space made you jump")
	_main.open_powers()
	await _frames(2)
	await _tap_key(KEY_TAB)
	_check(_main.monsters.enabled, "Tab should turn monsters on")
	await _tap_key(KEY_TAB)
	_check(not _main.monsters.enabled and _ui.visible, "...and off, with the dial still up")
	await _tap_key(KEY_ESCAPE)
	_check(not _ui.visible and _powers.form_id() == "fire_blue", "Esc should close it and change nothing")
	_check(not _main.pause_menu.is_menu_open(), "Esc opened the menu as well")


## The mouse can't be captured without a screen, so the keys that need it go to
## the player directly.
func _press(action: String) -> void:
	Input.action_press(action)
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_main.player.on_action(event)


func _check_holding() -> void:
	_powers.picked.clear()
	_powers.set_current("fire")
	_press("rotate_item")
	await _frames(3)
	_check(_powers.form_id() == "fire" and not _ui.visible, "R only just down should do nothing yet")
	Input.action_release("rotate_item")
	await _frames(3)
	_check(_powers.form_id() == "fire_blue" and not _ui.visible, "a tap of R should be the next form")
	_press("rotate_item")
	await _frames(20)
	_check(_ui.visible and _ui.dial.forms_only, "holding R should open the forms")
	_mouse(Vector2(0, 500))  # as far as you like
	_check(_ui.dial.form == 2, "pointing down should be the third form of four (%d)" % _ui.dial.form)
	Input.action_release("rotate_item")
	await _frames(3)
	_check(not _ui.visible and _powers.form_id() == "fire_burst", "letting go of R should pick (%s)" % _powers.form_id())
	_press("rotate_item")
	await _frames(20)
	_ui.close()  # Esc
	Input.action_release("rotate_item")
	await _frames(3)
	_check(_powers.form_id() == "fire_burst", "Esc out of the forms should change nothing")

	_press("powers")
	await _frames(3)
	Input.action_release("powers")
	await _frames(3)
	_check(_ui.visible and not _ui.dial.forms_only and _ui._side.visible, "a tap of O should leave the dial open")
	_ui.close()
	_press("powers")
	await _frames(20)
	Input.action_release("powers")
	await _frames(3)
	_check(_ui.visible, "a slow tap of O should leave it open too")
	_ui.close()
	_press("powers")
	await _frames(20)
	_mouse(_power_spot(_ui.dial.order.find("storm")))
	Input.action_release("powers")
	await _frames(3)
	_check(not _ui.visible and _powers.current == "storm", "hold O, point, let go should pick (%s)" % _powers.current)
	_powers.set_current("")
	_press("rotate_item")
	await _frames(20)
	_check(not _ui.visible, "with no power R has no dial")
	Input.action_release("rotate_item")


func _check_pad() -> void:
	_powers.picked.clear()
	_powers.set_current("")
	_main.open_powers()
	await _frames(2)
	for k in _ui.dial.order.size():
		_stick(JOY_AXIS_LEFT_X, _ui.dial.power_way(k))
		await _frames(1)
		_check(_ui.dial.power == k, "the left stick can't reach %s" % _ui.dial.order[k])
	_stick(JOY_AXIS_LEFT_X, _ui.dial.power_way(_ui.dial.order.find("earth")))
	await _frames(1)
	_stick(JOY_AXIS_LEFT_X, Vector2.ZERO)
	await _frames(1)
	_check(_ui.dial.id() == "earth", "it should stay where you pointed")
	_stick(JOY_AXIS_RIGHT_X, Vector2(0, 1))
	await _frames(1)
	_stick(JOY_AXIS_RIGHT_X, Vector2.ZERO)
	await _frames(1)
	_check(_ui.dial.id() == "earth" and _ui.dial.form == 2, "the right stick should point at a form (%s %d)" % [_ui.dial.id(), _ui.dial.form])
	_check(_ui._none.text.contains("D-pad down"), "it should name the controller's buttons (%s)" % _ui._none.text)
	_pad(JOY_BUTTON_A, true)
	await _frames(2)
	_pad(JOY_BUTTON_A, false)
	await _frames(2)
	_check(not _ui.visible and _powers.form_id() == "earth_metal", "A should pick (%s)" % _powers.form_id())
	_main.open_powers()
	await _frames(2)
	_pad(JOY_BUTTON_B, true)
	_pad(JOY_BUTTON_B, false)
	_check(not _ui.visible and _powers.current == "earth", "B should close it")
	_main.open_powers()
	await _frames(2)
	_pad(JOY_BUTTON_DPAD_DOWN, true)
	_pad(JOY_BUTTON_DPAD_DOWN, false)
	_check(not _ui.visible and _powers.current.is_empty(), "D-pad down should put powers away")
	_main.set_input_style(Glyphs.KEYBOARD)
