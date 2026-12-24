class_name PowerUI
extends PanelUI
## O: pick a power. A column for each family; click one, or use the arrow keys
## and Enter. The card at the bottom says how it works and lists its forms.
## Monsters can be turned off here too.

var powers: Powers
var _buttons := {}  # id -> Button
var _card: Label
var _monsters: Button


func setup(owner_player: Node, owner_powers: Powers) -> void:
	name = "PowerUI"
	player = owner_player
	powers = owner_powers
	close_actions = ["menu", "powers"]
	box.add_child(heading("Powers"))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	box.add_child(columns)
	for group: String in Powers.GROUPS:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		columns.add_child(column)
		column.add_child(heading(group, 18))
		for power in Powers.LIST:
			if power["group"] == group:
				column.add_child(_button(power["id"], power["name"], power["colour"]))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	var none := _button("", "No power (hands free)", Color(0.7, 0.7, 0.75))
	none.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(none)
	_monsters = Button.new()
	_monsters.name = "MonstersToggle"
	_monsters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_monsters.custom_minimum_size = Vector2(202, 36)
	_monsters.pressed.connect(_toggle_monsters)
	row.add_child(_monsters)
	_card = Label.new()
	_card.custom_minimum_size = Vector2(862, 198)
	_card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_theme_font_size_override("font_size", 15)
	box.add_child(_card)


func _button(id: String, text: String, colour: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(202, 36)
	button.add_theme_color_override("font_color", colour.lightened(0.25))
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.pressed.connect(pick.bind(id))
	button.focus_entered.connect(_describe.bind(id))
	button.mouse_entered.connect(button.grab_focus)
	_buttons[id] = button
	return button


func open() -> void:
	open_window()
	(_buttons[powers.current] as Button).grab_focus()
	_describe(powers.current)
	_label_monsters()


func _toggle_monsters() -> void:
	powers.main.set_monsters(not powers.main.monsters.enabled)
	_label_monsters()


func _label_monsters() -> void:
	_monsters.text = "Monsters: ON (click to turn off)" if powers.main.monsters.enabled else "Monsters: OFF (click to turn on)"


func pick(id: String) -> void:
	powers.set_current(id)
	close()


func _describe(id: String) -> void:
	if id.is_empty():
		_card.text = "LMB and RMB go back to using and throwing things. Keys 1-9 put a power away too."
		return
	var power := Powers.info(id)
	var lines: Array[String] = [str(power["how"]), str(power["move"])]
	var all: Array = power["forms"]
	lines.append("[T]  %s: %s. Every %d seconds." % [PowerBook.BIG[id]["name"], PowerBook.BIG[id]["text"], PowerBook.BIG[id]["wait"]])
	if all.size() > 1:
		lines.append("[R] changes form:")
	for k in all.size():
		lines.append("%s  -  [LMB] %s.  [RMB] %s." % [all[k]["name"], all[k]["lmb"], all[k]["rmb"]])
	_card.text = Glyphs.translate("\n".join(lines.filter(func(line: String) -> bool: return not line.is_empty())))


## What the buttons do in one form, with the names of whatever you're playing on.
## `wait`: seconds before the big move is ready.
static func help_text(id: String, index := 0, wait := 0.0) -> String:
	var form := PowerBook.form(id, index)
	var text := "[LMB]  %s      [RMB]  %s" % [form["lmb"], form["rmb"]]
	text += "      [T]  %s%s" % [PowerBook.BIG[id]["name"], "" if wait <= 0.0 else " (%d s)" % ceili(wait)]
	if (Powers.info(id)["forms"] as Array).size() > 1:
		text += "      [R]  next form"
	if not str(form["move"]).is_empty():
		text += "\n" + str(form["move"])
	return Glyphs.translate(text)
