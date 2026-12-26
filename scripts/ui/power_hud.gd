class_name PowerHud
extends VBoxContainer
## Bottom right: your health, always there, then the power you've picked, its
## form and its buttons. The wave you're on shows under the compass.

var powers: Powers
var _name: Label
var _keys: Label
var _bar: ProgressBar
var _health: Label
var _wave: Label
var _monsters: Monsters


func setup(owner_powers: Powers, owner_monsters: Monsters) -> void:
	name = "PowerHud"
	powers = owner_powers
	_monsters = owner_monsters
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_vertical = Control.GROW_DIRECTION_BEGIN  # more lines go up, not off the screen
	offset_left = -330
	offset_right = -16
	offset_top = -240
	offset_bottom = -14
	_health = _label(15)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 14)
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.55)
	back.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override("background", back)
	fill.bg_color = Color(0.95, 0.3, 0.35)
	fill.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override("fill", fill)
	add_child(_bar)
	_name = _label(20)
	_keys = _label(13)
	_wave = Label.new()
	_wave.name = "WaveLabel"
	_wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave.add_theme_font_size_override("font_size", 24)
	_wave.add_theme_constant_override("outline_size", 7)
	_wave.add_theme_color_override("font_color", Color(0.85, 0.65, 1.0))
	_wave.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	get_parent().add_child(_wave)
	_wave.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_wave.offset_left = -220
	_wave.offset_right = 220
	_wave.offset_top = 52
	_wave.offset_bottom = 88
	_monsters.changed.connect(refresh)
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
	_health.text = "Health  %d" % ceili(powers.vitals.health)
	_bar.value = powers.vitals.health
	_wave.text = powers.main.foes.status()
	var on := not powers.current.is_empty()
	_name.visible = on
	_keys.visible = on
	if not on:
		return
	var states := powers.forms.active()
	if powers.slowed:
		states = "time slowed" if states.is_empty() else states + ", time slowed"
	_name.text = str(powers.form()["title"]) + ("" if states.is_empty() else "\n(%s)" % states)
	_name.add_theme_color_override("font_color", powers.colour().lightened(0.45))
	_keys.text = PowerUI.help_text(powers.current, int(powers.picked.get(powers.current, 0)), powers.big.left(powers.current)).replace("      ", "\n")
