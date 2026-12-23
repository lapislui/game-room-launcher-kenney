class_name PowerUI
extends PanelUI
## O: pick a power. Three columns (hero, bending, magic); click one, or use
## the arrow keys and Enter. The card at the bottom says what it does.

var powers: Powers
var _buttons := {}  # id -> Button
var _card: Label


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
	box.add_child(_button("", "No power (hands free)", Color(0.7, 0.7, 0.75)))
	_card = Label.new()
	_card.custom_minimum_size = Vector2(640, 84)
	_card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_theme_font_size_override("font_size", 16)
	box.add_child(_card)


func _button(id: String, text: String, colour: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(202, 38)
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


func pick(id: String) -> void:
	powers.set_current(id)
	close()


func _describe(id: String) -> void:
	if id.is_empty():
		_card.text = "LMB and RMB go back to using and throwing things. Keys 1-9 put a power away too."
		return
	_card.text = help_text(id)


## What the buttons do, with the names of whatever you're playing on.
static func help_text(id: String) -> String:
	var power := Powers.info(id)
	var text := "[LMB]  %s      [RMB]  %s" % [power["lmb"], power["rmb"]]
	if not str(power["move"]).is_empty():
		text += "\n" + str(power["move"])
	return Glyphs.translate(text)
