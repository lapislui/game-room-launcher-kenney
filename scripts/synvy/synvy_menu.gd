class_name SynvyMenu
extends PanelUI
## What Synvy does: comes with you, rides on your back, or waits on her bench.
## Pressing its key twice puts her on your back, or down again (the button
## that's marked when it opens).

var helper: SynvyHelper
var _buttons := {}  # what it does -> Button
var _first: Button


func setup(owner_player: Node, synvy: SynvyHelper) -> void:
	name = "SynvyMenu"
	player = owner_player
	helper = synvy
	box.add_child(heading("Synvy"))
	for spec: Array in [[SynvyHelper.BACK, "Hop on my back"], [SynvyHelper.WITH, "Walk with me"], [SynvyHelper.BENCH, "Wait on your bench at home"], ["tasks", "Open my tasks"]]:
		var button := Button.new()
		button.text = spec[1]
		button.custom_minimum_size = Vector2(330, 44)
		button.pressed.connect(pick.bind(str(spec[0])))
		box.add_child(button)
		_buttons[spec[0]] = button


func open() -> void:
	(_buttons[SynvyHelper.WITH] as Button).text = "Get down and walk with me" if helper.mode == SynvyHelper.BACK else "Walk with me"
	for what: String in _buttons:
		(_buttons[what] as Button).disabled = what == helper.mode
	_first = _buttons[SynvyHelper.WITH if helper.mode == SynvyHelper.BACK else SynvyHelper.BACK]
	open_window()
	_first.grab_focus()


func pick(what: String) -> void:
	close()
	if what == "tasks":
		helper.main.open_synvy()
	else:
		helper.set_mode(what)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("synvy"):
		get_viewport().set_input_as_handled()
		_first.pressed.emit()
		return
	super(event)
