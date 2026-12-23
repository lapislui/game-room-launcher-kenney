class_name PowerHud
extends VBoxContainer
## Bottom right: the power you've picked and its buttons, and your health
## when it isn't full.

var powers: Powers
var _name: Label
var _keys: Label
var _bar: ProgressBar
var _health: Label


func setup(owner_powers: Powers) -> void:
	name = "PowerHud"
	powers = owner_powers
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -330
	offset_right = -16
	offset_top = -190
	offset_bottom = -14
	_health = _label(15)
	_health.text = "Health"
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 14)
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.3, 0.35)
	fill.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override("fill", fill)
	add_child(_bar)
	_name = _label(20)
	_keys = _label(13)
	powers.changed.connect(refresh)
	powers.vitals.changed.connect(refresh)
	refresh()


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_child(label)
	return label


func refresh() -> void:
	var hurt := powers.vitals.health < Vitals.FULL
	_health.visible = hurt
	_bar.visible = hurt
	_bar.value = powers.vitals.health
	var on := not powers.current.is_empty()
	_name.visible = on
	_keys.visible = on
	if not on:
		return
	_name.text = str(Powers.info(powers.current)["name"]) + ("  (time slowed)" if powers.slowed else "")
	_name.add_theme_color_override("font_color", powers.colour())
	_keys.text = PowerUI.help_text(powers.current).replace("      ", "\n")
