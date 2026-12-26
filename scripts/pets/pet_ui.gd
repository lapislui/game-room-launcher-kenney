class_name PetUI
extends PanelUI
## The pets dial. The , key: click one, or hold the key, point and let go.
## Arrow keys and Enter, or a controller's stick and A; Q sends yours home.

const HOLD := 0.25

var pets: Pets
var dial: PetDial
var _title: Label
var _card: Label
var _none: Button
var _synvy: Button
var _held := -1.0  # how long the key has been down; -1: let go
var _pointed := false
var _mouse_ready := false
var _armed := false
var _stick := Vector2.ZERO


func setup(owner_player: Node, owner_pets: Pets) -> void:
	name = "PetUI"
	player = owner_player
	pets = owner_pets
	close_actions = ["menu", "pets", "powers"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	box.add_child(row)
	dial = PetDial.new()
	row.add_child(dial)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(290, 0)
	side.add_theme_constant_override("separation", 10)
	row.add_child(side)
	_title = heading("Pets")
	side.add_child(_title)
	_card = Label.new()
	_card.custom_minimum_size = Vector2(290, 0)
	_card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_theme_font_size_override("font_size", 16)
	_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_card)
	_none = Button.new()
	_none.custom_minimum_size = Vector2(290, 36)
	_none.focus_mode = Control.FOCUS_NONE
	_none.pressed.connect(pick.bind(""))
	side.add_child(_none)
	_synvy = Button.new()
	_synvy.custom_minimum_size = Vector2(290, 36)
	_synvy.focus_mode = Control.FOCUS_NONE
	_synvy.pressed.connect(_go_to_synvy)
	side.add_child(_synvy)


## holding: the key that opened it is down, and letting go picks.
func open(holding := true) -> void:
	dial.current = pets.current
	dial.power = dial.order.find(pets.current)
	_held = 0.0 if holding else -1.0
	_pointed = false
	_mouse_ready = false
	_armed = false
	_stick = Vector2.ZERO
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
	if _stick.length() > 0.55:
		point(dial.power_at(fposmod(atan2(_stick.x, -_stick.y), TAU)))
	if _held < 0.0:
		return
	if Input.is_action_pressed("pets"):
		_held += delta / maxf(Engine.time_scale, 0.01)
		return
	var long := _held >= HOLD
	_held = -1.0
	if long and _pointed:
		pick_pointed()


func _input(event: InputEvent) -> void:
	super(event)
	if not visible:
		return
	pets.main.note_device(event)
	if event is InputEventMouse:
		var mouse := event as InputEventMouse
		var there := dial.at(dial.get_global_transform_with_canvas().affine_inverse() * mouse.position - dial.size / 2.0).x if _mouse_ready else -1
		var click := event as InputEventMouseButton
		if there >= 0 and click == null:
			point(there)
		elif there >= 0 and click.button_index == MOUSE_BUTTON_LEFT:
			_pick_on_release(click.pressed)
		return
	var tilt := event as InputEventJoypadMotion
	if tilt:
		if tilt.axis == JOY_AXIS_LEFT_X:
			_stick.x = tilt.axis_value
		elif tilt.axis == JOY_AXIS_LEFT_Y:
			_stick.y = tilt.axis_value
		get_viewport().set_input_as_handled()
	elif event.is_action("ui_accept") or event.is_action("jump"):
		_pick_on_release(event.is_pressed())
	elif event.is_action_pressed("synvy") or event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		_go_to_synvy()
	elif event.is_action_pressed("drop_item"):
		get_viewport().set_input_as_handled()
		pick("")
	else:
		for step: Array in [["ui_left", -1], ["ui_up", -1], ["ui_right", 1], ["ui_down", 1]]:
			if event.is_action_pressed(step[0], true):
				get_viewport().set_input_as_handled()
				point(posmod(dial.power + int(step[1]), dial.order.size()) if dial.power >= 0 else 0)


func _pick_on_release(down: bool) -> void:
	get_viewport().set_input_as_handled()
	if down:
		_armed = true
	elif _armed:
		pick_pointed()


func point(k: int) -> void:
	_pointed = true
	if k != dial.power:
		dial.power = k
		refresh()


func pick_pointed() -> void:
	if dial.power >= 0:
		pick(dial.id())


func pick(id: String) -> void:
	close()
	pets.choose(id)


func _go_to_synvy() -> void:
	close()
	pets.main.open_synvy_menu()


func refresh() -> void:
	_synvy.text = Glyphs.translate("[Tab]  Synvy")
	dial.queue_redraw()
	_none.text = Glyphs.translate("[Q]  Send it home" if not pets.current.is_empty() else "[Q]  No pet")
	var about := Pets.info(dial.id())
	if about.is_empty():
		_title.text = "Pets"
		_card.text = Glyphs.translate("Pick one and it comes along: to the island, back home, anywhere. It fights at your side, and outdoors you can ride it: {interact} on it.")
		return
	_title.text = str(about["name"])
	_card.text = "%s\n\nIn a fight: %s.\n\n%s" % [about["how"], about["fights"], about["does"]]
