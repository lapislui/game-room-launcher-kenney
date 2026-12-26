class_name QuestHud
extends Control
## Your quest and what you've just picked up (top left), and the golem's
## health (top middle).

const SHOW_FOR := 4.0

var main: Node
var _quest: Label
var _feed: VBoxContainer
var _boss: VBoxContainer
var _boss_name: Label
var _boss_bar: ProgressBar


func setup(owner_main: Node) -> void:
	name = "QuestHud"
	main = owner_main
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var side := VBoxContainer.new()
	side.position = Vector2(16, 16)
	side.custom_minimum_size = Vector2(420, 0)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side)
	_quest = _label(18, Color(1.0, 0.88, 0.55))
	side.add_child(_quest)
	_feed = VBoxContainer.new()
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(_feed)
	_boss = VBoxContainer.new()
	add_child(_boss)
	_boss.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss.offset_left = -260
	_boss.offset_right = 260
	_boss.offset_top = 52
	_boss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss.visible = false
	_boss_name = _label(22, Color(0.7, 0.93, 1.0))
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss.add_child(_boss_name)
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(520, 16)
	_boss_bar.show_percentage = false
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Array in [["background", Color(0, 0, 0, 0.6)], ["fill", Color(0.35, 0.78, 1.0)]]:
		var style := StyleBoxFlat.new()
		style.bg_color = part[1]
		style.set_corner_radius_all(6)
		_boss_bar.add_theme_stylebox_override(part[0], style)
	_boss.add_child(_boss_bar)
	main.quests.changed.connect(refresh)
	main.quests.got.connect(_on_got)
	refresh()


func _label(font_size: int, colour: Color) -> Label:
	var out := Label.new()
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.add_theme_font_size_override("font_size", font_size)
	out.add_theme_constant_override("outline_size", 6)
	out.add_theme_color_override("font_color", colour)
	out.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	return out


func refresh() -> void:
	_quest.text = main.quests.status()
	_quest.visible = not _quest.text.is_empty()


func _on_got(id: String, count: int) -> void:
	for line: Label in _feed.get_children():  # more of the same adds up
		if line.get_meta("id") == id and not line.is_queued_for_deletion():
			count += int(line.get_meta("count"))
			_feed.remove_child(line)
			line.queue_free()
	var row := _label(16, Color.WHITE)
	row.text = "+%d  %s" % [count, ItemDB.display_name(id)]
	row.set_meta("id", id)
	row.set_meta("count", count)
	_feed.add_child(row)
	while _feed.get_child_count() > 6:
		var first := _feed.get_child(0)
		_feed.remove_child(first)
		first.queue_free()
	var tween := row.create_tween()
	tween.tween_interval(SHOW_FOR)
	tween.tween_property(row, "modulate:a", 0.0, 0.5)
	tween.tween_callback(row.queue_free)


func _process(_delta: float) -> void:
	var den := main.foes as MineMonsters
	var golem: Monster = den.golem if den and is_instance_valid(den.golem) else null
	_boss.visible = golem != null and not golem.asleep and golem.global_position.distance_to(main.player.global_position) < 32.0
	if _boss.visible:
		_boss_name.text = str(Monster.KINDS[golem.kind]["name"])
		_boss_bar.max_value = golem.full
		_boss_bar.value = golem.health
