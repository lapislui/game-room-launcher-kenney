class_name PowerUI
extends PanelUI
## The powers dial (`PowerDial`). O: every power, with the forms of the one
## you point at on the ring inside; click, or hold O, point and let go.
## Holding R: only the forms of the power you have; point and let go.
## Mouse, arrow keys and Enter, or a controller's sticks (left: power, right:
## form) and A. Monsters can be turned off here too.

const HOLD := 0.25  # O held this long picks when you let go

var powers: Powers
var dial: PowerDial
var _side: VBoxContainer
var _title: Label
var _card: Label
var _keys: Label
var _none: Button
var _monsters: Button
var _pets: Button
var _held := -1.0  # how long the key that opened it has been down; -1: let go
var _pointed := false  # you've pointed at something since it opened
var _mouse_ready := false
var _armed := false  # the button went down in here
var _sticks := {}  # axis -> how far


func setup(owner_player: Node, owner_powers: Powers) -> void:
	name = "PowerUI"
	player = owner_player
	powers = owner_powers
	close_actions = ["menu", "powers"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	box.add_child(row)
	dial = PowerDial.new()
	row.add_child(dial)
	_side = VBoxContainer.new()
	_side.custom_minimum_size = Vector2(290, 0)
	_side.add_theme_constant_override("separation", 10)
	row.add_child(_side)
	_title = heading("Powers")
	_side.add_child(_title)
	_card = _text(15)
	_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card.clip_text = true
	_side.add_child(_card)
	_keys = _text(13)
	_keys.modulate = Color(1, 1, 1, 0.65)
	_side.add_child(_keys)
	_none = _button(pick.bind(""))
	_pets = _button(_open_pets)
	_monsters = _button(_toggle_monsters)
	_monsters.name = "MonstersToggle"


func _text(font_size: int) -> Label:
	var label := Label.new()
	label.custom_minimum_size = Vector2(290, 0)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(on_press: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(290, 36)
	button.focus_mode = Control.FOCUS_NONE  # Enter and A are for the dial
	button.pressed.connect(on_press)
	_side.add_child(button)
	return button


func open() -> void:
	_open(false)


## Only the forms of the power you have, for as long as R is held.
func open_forms() -> void:
	if not powers.current.is_empty():
		_open(true)


func _open(forms_only: bool) -> void:
	dial.forms_only = forms_only
	dial.current = powers.current
	dial.current_form = int(powers.picked.get(powers.current, 0))
	dial.power = dial.order.find(powers.current)
	dial.form = dial.current_form
	_side.visible = not forms_only
	panel.self_modulate.a = 0.0 if forms_only else 1.0
	_held = 0.0
	_pointed = false
	_mouse_ready = false
	_armed = false
	_sticks.clear()
	open_window()
	refresh()
	await get_tree().process_frame  # the dial has its place now
	if visible:
		if not Glyphs.is_pad():
			get_viewport().warp_mouse(dial.get_global_transform_with_canvas() * (dial.size / 2.0))
		_mouse_ready = true


func _process(delta: float) -> void:
	if not visible:
		return
	_point_with(_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y), dial.forms_only)
	_point_with(_stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y), true)
	if _held < 0.0:
		return
	if Input.is_action_pressed("rotate_item" if dial.forms_only else "powers"):
		_held += delta / maxf(Engine.time_scale, 0.01)
		return
	var long := _held >= HOLD
	_held = -1.0
	if dial.forms_only or (long and _pointed):
		pick_pointed()


func _input(event: InputEvent) -> void:
	super(event)
	if not visible:
		return
	powers.main.note_device(event)  # what's used here never reaches main
	if event is InputEventMouseMotion:
		if _mouse_ready:
			var there := dial.at(_from_middle(event))
			if there.x >= 0:
				point_power(there.x)
			elif there.y >= 0:
				point_form(there.y)
		return
	var click := event as InputEventMouseButton
	if click:
		if click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_step_form(-1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			_done()
		elif click.button_index == MOUSE_BUTTON_LEFT and _mouse_ready and dial.at(_from_middle(click)) != Vector2i(-1, -1):
			_done()
			_pick_on_release(click.pressed)
		return
	var tilt := event as InputEventJoypadMotion
	if tilt:
		_sticks[tilt.axis] = tilt.axis_value  # _process looks: a stick's two halves come one after the other
		_done()
		return
	if event.is_action("ui_accept") or event.is_action("jump"):  # jump: A on a controller
		_done()
		_pick_on_release(event.is_pressed())
	elif event.is_action_pressed("drop_item") and not dial.forms_only:
		_done()
		pick("")
	elif event.is_action_pressed("interact") and not dial.forms_only:
		_done()
		_open_pets()
	elif event.is_action_pressed("inventory") and not dial.forms_only:
		_done()
		_toggle_monsters()
	elif event.is_action_pressed("hotbar_prev") or event.is_action_pressed("ui_up"):
		_done()
		_step_form(-1)
	elif event.is_action_pressed("hotbar_next") or event.is_action_pressed("ui_down"):
		_done()
		_step_form(1)
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		_done()
		var step := -1 if event.is_action_pressed("ui_left", true) else 1
		if dial.forms_only:
			_step_form(step)
		else:
			point_power(posmod(dial.power + step, dial.order.size()) if dial.power >= 0 else 0)


## Picking on the way up, like a button: on the way down, Space or A would
## make you jump too.
func _pick_on_release(down: bool) -> void:
	if down:
		_armed = true
	elif _armed:
		pick_pointed()


func _done() -> void:
	get_viewport().set_input_as_handled()


func _from_middle(event: InputEventMouse) -> Vector2:
	return dial.get_global_transform_with_canvas().affine_inverse() * event.position - dial.size / 2.0


func _stick(x: JoyAxis, y: JoyAxis) -> Vector2:
	return Vector2(float(_sticks.get(x, 0.0)), float(_sticks.get(y, 0.0)))


## Let go of the stick and it stays where you pointed.
func _point_with(stick: Vector2, at_forms: bool) -> void:
	if stick.length() < 0.55:
		return
	var angle := fposmod(atan2(stick.x, -stick.y), TAU)
	if at_forms:
		point_form(dial.form_at(angle))
	else:
		point_power(dial.power_at(angle))


func point_power(k: int) -> void:
	_pointed = true
	if k == dial.power:
		return
	dial.power = k
	Outfit.fetch(str(Powers.info(dial.id()).get("costume", "")))  # so it's there when you pick
	dial.form = int(powers.picked.get(dial.id(), 0))  # the form you left it in
	refresh()


func point_form(k: int) -> void:
	if k < 0 or k >= dial.forms().size():
		return
	_pointed = true
	if k != dial.form:
		dial.form = k
		refresh()


func _step_form(step: int) -> void:
	if dial.power >= 0:
		point_form(posmod(dial.form + step, dial.forms().size()))


func pick_pointed() -> void:
	if dial.power < 0:
		return
	pick(dial.id(), dial.form)


## No form: the one you left it in.
func pick(id: String, form := -1) -> void:
	if not id.is_empty() and form >= 0 and form != int(powers.picked.get(id, 0)):
		if id == powers.current:
			powers.set_form(form)
		else:
			powers.picked[id] = form
	powers.set_current(id)
	close()


func _open_pets() -> void:
	close()
	powers.main.open_pets(false)


func _toggle_monsters() -> void:
	powers.main.pause_menu.set_monsters(not powers.main.monsters.enabled)
	refresh()


func refresh() -> void:
	dial.queue_redraw()
	_none.text = Glyphs.translate("[Q]  Put powers away")
	_pets.text = Glyphs.translate("[E]  Pets")
	_monsters.text = Glyphs.translate("[Tab]  Monsters: %s" % ("ON" if powers.main.monsters.enabled else "OFF"))
	_keys.text = "Left stick: power.  Right stick: form.  %s picks." % ("Cross" if Glyphs.style == Glyphs.PLAYSTATION else "A") if Glyphs.is_pad() \
		else KeyBinds.fill("Point and click. The inner ring (or the wheel) is its form. Or hold {powers}, point and let go.")
	var id := dial.id()
	if id.is_empty():
		_title.text = "Powers"
		_card.text = "Every power has a few forms and one big move."
		return
	var power := Powers.info(id)
	var form := PowerBook.form(id, dial.form)
	var big: Dictionary = PowerBook.BIG[id]
	_title.text = str(form["title"])
	var lines: Array[String] = [str(power["how"]), "[LMB]  %s" % form["lmb"], "[RMB]  %s" % form["rmb"],
		"[{power_big}]  %s: %s. Every %d seconds." % [big["name"], big["text"], big["wait"]], str(form["move"])]
	_card.text = Glyphs.translate("\n\n".join(lines.filter(func(line: String) -> bool: return not line.is_empty())))


## What the buttons do in one form, with the names of whatever you're playing on.
## `wait`: seconds before the big move is ready.
static func help_text(id: String, index := 0, wait := 0.0) -> String:
	var form := PowerBook.form(id, index)
	var text := "[LMB]  %s      [RMB]  %s" % [form["lmb"], form["rmb"]]
	text += "      [{power_big}]  %s%s" % [PowerBook.BIG[id]["name"], "" if wait <= 0.0 else " (%d s)" % ceili(wait)]
	if (Powers.info(id)["forms"] as Array).size() > 1:
		text += "      [R]  next form, hold to choose"
	if not str(form["move"]).is_empty():
		text += "\n" + str(form["move"])
	return Glyphs.translate(text)
