class_name KeysTab
extends VBoxContainer
## The Keys tab in Settings: every control with its two keys. Click one, then
## press the key or mouse button you want. Esc leaves it as it was.

signal changed

const CHANGED := Color(1.0, 0.85, 0.45)
const WARNING := Color(1.0, 0.45, 0.4)

var _said: Label
var _list: VBoxContainer
var _buttons := {}  # action -> [first button, second button]
var _clears := {}  # action -> the button that empties the second slot
var _action := ""  # the one waiting for a key; "" = none
var _slot := 0


func _init() -> void:
	name = "Keys"
	add_theme_constant_override("separation", 10)
	var gap := Control.new()
	add_child(gap)
	_said = Label.new()
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.custom_minimum_size = Vector2(0, 50)
	_said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_said)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 360)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	_list = list
	var reset := Button.new()
	reset.text = "Put every key back"
	reset.pressed.connect(func() -> void:
		KeyBinds.reset_all()
		changed.emit()
		refresh("Every key is back as it was."))
	add_child(reset)
	refresh()
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree() and _buttons.is_empty():
			_fill_list()
			refresh()
		elif not _action.is_empty() and not is_visible_in_tree():
			stop_waiting())


## The rows are made the first time you look: there are hundreds of pieces,
## and the room should stay light while you play.
func _fill_list() -> void:
	for group: Array in KeyBinds.GROUPS:
		var title := Label.new()
		title.text = group[0]
		title.add_theme_font_size_override("font_size", 19)
		title.add_theme_color_override("font_color", Color(0.85, 0.75, 1.0))
		_list.add_child(title)
		for row: Array in group[1]:
			_add_row( row[0], row[1])


func _add_row(action: String, text: String) -> void:
	var row := HBoxContainer.new()
	_list.add_child(row)
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var pair: Array[Button] = []
	for slot in 2:
		var button := Button.new()
		button.custom_minimum_size = Vector2(118, 32)
		for state: String in ["normal", "hover", "disabled"]:
			button.add_theme_stylebox_override(state, _key_cap(state == "hover"))
		button.pressed.connect(wait_for.bind(action, slot))
		row.add_child(button)
		pair.append(button)
	if action == "menu":
		pair[0].disabled = true
	_buttons[action] = pair
	var clear := Button.new()
	clear.text = "x"
	clear.tooltip_text = "Take the second key off"
	clear.custom_minimum_size = Vector2(30, 32)
	clear.pressed.connect(func() -> void:
		KeyBinds.clear_second(action)
		changed.emit()
		pair[1].grab_focus()
		refresh())
	row.add_child(clear)
	_clears[action] = clear


## A key's look: a small raised cap.
func _key_cap(bright: bool) -> StyleBoxFlat:
	var cap := StyleBoxFlat.new()
	cap.bg_color = Color(0.3, 0.27, 0.42) if bright else Color(0.2, 0.19, 0.27)
	cap.border_color = Color(1, 1, 1, 0.22)
	cap.set_border_width_all(1)
	cap.border_width_bottom = 3
	cap.set_corner_radius_all(5)
	return cap


## Shows the keys as they are, and a line about what just happened.
func refresh(text := "", warning := false) -> void:
	_said.text = text if not text.is_empty() else "Click a key, then press the one you want. The second column is a spare. The hints on screen follow."
	_said.modulate = WARNING if warning else Color.WHITE
	for action: String in _buttons:
		var now := KeyBinds.codes(action)
		var usual := KeyBinds.defaults(action)
		for slot in 2:
			var button: Button = _buttons[action][slot]
			button.text = KeyBinds.name_of_code(now[slot]) if now[slot] != 0 else "-"
			var colour := Color.WHITE
			if not KeyBinds.clashes(action, now[slot]).is_empty():
				colour = WARNING
			elif now[slot] != usual[slot]:
				colour = CHANGED
			button.modulate = colour
		(_clears[action] as Button).disabled = now[1] == 0


func wait_for(action: String, slot: int) -> void:
	refresh("\"%s\": press a key or a mouse button. Esc leaves it as it is." % KeyBinds.label_of(action))
	_action = action
	_slot = slot
	(_buttons[action][slot] as Button).text = "..."


func is_waiting() -> bool:
	return not _action.is_empty()


func stop_waiting() -> void:
	_action = ""
	refresh()


func _input(event: InputEvent) -> void:
	if _action.is_empty() or not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventJoypadButton or event is InputEventKey and event.is_action_pressed("ui_cancel"):
		stop_waiting()
		return
	var action := _action
	_action = ""
	var text := KeyBinds.assign(action, _slot, KeyBinds.code_of(event))
	var refused := KeyBinds.refused
	if not refused:
		changed.emit()
	refresh(text, refused)
