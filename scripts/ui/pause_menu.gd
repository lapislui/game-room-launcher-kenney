class_name PauseMenu
extends Node
## The pause screen and Settings (Esc), and the controls page. Made by main.gd,
## which keeps the settings themselves and applies them.

var main: Node
var _reset_armed_until := 0.0
var _pause_page: PanelContainer
var _controls_page: PanelContainer
var _controls_label: Label
var _pause_buttons: Array[Button] = []
var _settings_from_title := false
var _menu: PanelContainer
var _menu_controls := {}
var keys_tab: KeysTab


func _init(owner_main: Node) -> void:
	name = "PauseMenu"
	main = owner_main


func _build_menu() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Menu"
	layer.layer = 5
	add_child(layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu = PanelContainer.new()
	_menu.custom_minimum_size = Vector2(440, 0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.09, 0.09, 0.12, 1.0)
	panel_style.border_color = Color(1, 1, 1, 0.12)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(10)
	_menu.add_theme_stylebox_override("panel", panel_style)
	center.add_child(_menu)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	root.add_child(center)
	layer.add_child(root)
	root.visible = false
	_menu.set_meta("root", root)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	_menu.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var title := Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var tabs := TabContainer.new()
	tabs.name = "SettingsTabs"
	box.add_child(tabs)
	_menu_controls["tabs"] = tabs
	var general := VBoxContainer.new()
	general.name = "General"
	general.add_theme_constant_override("separation", 12)
	tabs.add_child(general)
	var world_scroll := ScrollContainer.new()  # a long tab: it scrolls on small windows
	world_scroll.name = "World"
	world_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	world_scroll.custom_minimum_size = Vector2(0, 360)
	tabs.add_child(world_scroll)
	var world_box := VBoxContainer.new()
	world_box.add_theme_constant_override("separation", 10)
	world_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world_scroll.add_child(world_box)
	var monsters_box := VBoxContainer.new()
	monsters_box.name = "Monsters"
	monsters_box.add_theme_constant_override("separation", 12)
	tabs.add_child(monsters_box)
	_build_monsters_tab(monsters_box)
	keys_tab = KeysTab.new()
	keys_tab.changed.connect(func() -> void:
		main.settings.keys = KeyBinds.custom
		main.apply_keys())
	tabs.add_child(keys_tab)
	_menu_controls["sensitivity"] = _menu_slider(general, "Mouse sensitivity", 0.2, 4.0, 0.05, "%.2fx")
	_menu_controls["fov"] = _menu_slider(general, "Field of view", 50.0, 110.0, 1.0, "%d°")
	_menu_controls["volume"] = _menu_slider(general, "Volume", 0.0, 1.0, 0.01, "%.0f%%", 100.0)
	_menu_controls["music"] = _menu_slider(general, "Music", 0.0, 1.0, 0.01, "%.0f%%", 100.0)
	_menu_controls["invert_y"] = _menu_check(general, "Invert mouse Y")
	_menu_controls["show_hints"] = _menu_check(general, "Show controls")
	_menu_controls["head_bob"] = _menu_check(general, "Head bob and landing dip")
	_menu_controls["third_person"] = _menu_check(general, "Third-person view ({view_toggle})")
	_menu_controls["glasses"] = _menu_check(general, "Your glasses")
	_menu_controls["headphones"] = _menu_check(general, "Your headphones")
	_menu_controls["costumes"] = _menu_check(general, "Costumes with hero powers")
	_menu_controls["ink_lines"] = _menu_check(general, "Ink lines round everything")
	_menu_controls["polish"] = _menu_check(general, "Extra polish (experimental)")
	_menu_controls["aim_assist"] = _menu_check(general, "Aim assist for powers (controller)")

	var graphics_row := HBoxContainer.new()
	general.add_child(graphics_row)
	var graphics_label := Label.new()
	graphics_label.text = "Graphics"
	graphics_label.custom_minimum_size = Vector2(170, 0)
	graphics_row.add_child(graphics_label)
	var graphics := OptionButton.new()
	graphics.add_item("Battery saver (lightest)")
	graphics.add_item("Balanced")
	graphics.add_item("High (realistic: needs a strong graphics card)")
	graphics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	graphics.item_selected.connect(func(_index: int) -> void: _read_menu())
	graphics_row.add_child(graphics)
	_menu_controls["graphics"] = graphics

	var close_row := HBoxContainer.new()
	general.add_child(close_row)
	var close_label := Label.new()
	close_label.text = "Closing the window"
	close_label.custom_minimum_size = Vector2(170, 0)
	close_row.add_child(close_label)
	var close_choice := OptionButton.new()
	close_choice.add_item("Ask me")
	close_choice.add_item("Hide to tray (keep reminding)")
	close_choice.add_item("Quit")
	close_choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_choice.item_selected.connect(func(_index: int) -> void: _read_menu())
	close_row.add_child(close_choice)
	_menu_controls["close_action"] = close_choice
	_menu_controls["notifications"] = _menu_check(general, "Windows notifications (reminders, alarms, games)")
	_menu_controls["start_with_windows"] = _menu_check(general, "Start with Windows, in the tray")

	var report := Button.new()
	report.text = "Save a problem report"
	report.tooltip_text = "Your PC's details and the end of the log, in a file on this PC. Nothing is sent, and keys and names are taken out."
	report.pressed.connect(func() -> void: main.save_problem_report())
	general.add_child(report)

	_build_world_tab(world_box)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)
	var resume := Button.new()
	resume.text = "Back"
	resume.custom_minimum_size = Vector2(140, 40)
	resume.pressed.connect(_settings_back)
	buttons.add_child(resume)
	var quit_button := Button.new()
	quit_button.text = "Quit launcher"
	quit_button.custom_minimum_size = Vector2(140, 40)
	quit_button.pressed.connect(main.quit_launcher)
	var reset_button := Button.new()
	reset_button.text = "Start over (reset the moon and island)"
	reset_button.pressed.connect(func() -> void:
		if Time.get_ticks_msec() / 1000.0 < _reset_armed_until:
			main.reset_world()
		else:
			_reset_armed_until = Time.get_ticks_msec() / 1000.0 + 4.0
			reset_button.text = "Click again to really start over"
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				reset_button.text = "Start over (reset the moon and island)")
	)
	_menu_controls["reset"] = reset_button
	buttons.add_child(quit_button)
	box.add_child(reset_button)
	_build_pause_page(center)
	layer.process_mode = Node.PROCESS_MODE_ALWAYS  # works while the world is paused
	var catcher := MenuKeys.new(main)
	add_child(catcher)


## The pause screen (Esc): resume, the game's windows and modes, settings,
## the controls, saving, back to the title screen, quit.
func _build_pause_page(center: CenterContainer) -> void:
	_pause_page = PanelContainer.new()
	_pause_page.custom_minimum_size = Vector2(380, 0)
	_pause_page.add_theme_stylebox_override("panel", _menu.get_theme_stylebox("panel"))
	center.add_child(_pause_page)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	_pause_page.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var title := Label.new()
	title.text = "Paused"
	title.add_theme_font_size_override("font_size", 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_pause_buttons.clear()
	for spec: Array in [
			["Resume", _close_menu],
			["Build mode ({build_mode})", func() -> void: _close_menu(); main.build_mode.set_active(true)],
			["Journal ({journal})", func() -> void: _close_menu(); main.open_journal()],
			["Planner ({planner})", func() -> void: _close_menu(); main.open_planner()],
			["Photo mode ({photo_mode})", func() -> void: _close_menu(); main.open_photo_mode()],
			["Settings", open_settings],
			["Controls", func() -> void: _show_controls_page()],
			["Save game", func() -> void:
				main.save_now()
				main.show_toast("Saved.")],
			["Main menu", func() -> void:
				main.save_now()
				_menu.get_meta("root").visible = false
				main.main_menu.open()],
			["Quit launcher", main.quit_launcher]]:
		var button := Button.new()
		KeyBinds.label(button, spec[0])
		button.custom_minimum_size = Vector2(300, 38)
		button.pressed.connect(spec[1])
		box.add_child(button)
		_pause_buttons.append(button)
	_controls_page = PanelContainer.new()
	_controls_page.add_theme_stylebox_override("panel", _menu.get_theme_stylebox("panel"))
	_controls_page.visible = false
	center.add_child(_controls_page)
	var cbox := VBoxContainer.new()
	cbox.add_theme_constant_override("separation", 10)
	_controls_page.add_child(cbox)
	var ctitle := Label.new()
	ctitle.text = "Controls"
	ctitle.add_theme_font_size_override("font_size", 28)
	cbox.add_child(ctitle)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 460)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cbox.add_child(scroll)
	_controls_label = Label.new()
	_controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_controls_label.custom_minimum_size = Vector2(620, 0)
	scroll.add_child(_controls_label)
	var change := Button.new()
	change.text = "Change keys"
	change.pressed.connect(open_keys)
	cbox.add_child(change)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(func() -> void: _show_page(_pause_page))
	cbox.add_child(back)
	_controls_page.set_meta("back", back)


## Which page of the menu shows: the pause screen, settings or controls.
func _show_page(page: Control) -> void:
	for p: Control in [_pause_page, _menu, _controls_page]:
		p.visible = p == page
	if page == _pause_page and not _pause_buttons.is_empty():
		_pause_buttons[0].grab_focus()
	elif page == _menu:
		_menu_controls["sensitivity"].grab_focus()
	elif page == _controls_page:
		(_controls_page.get_meta("back") as Button).grab_focus()


func open_settings() -> void:
	_show_page(_menu)


## Settings, on the Keys tab.
func open_keys() -> void:
	open_settings()
	var tabs: TabContainer = _menu_controls["tabs"]
	tabs.current_tab = tabs.get_tab_idx_from_control(keys_tab)
	tabs.get_tab_bar().grab_focus()


func _show_controls_page() -> void:
	_controls_label.text = controls_text()
	_show_page(_controls_page)


## Back from settings: to the pause screen, or the title screen if it came from there.
func _settings_back() -> void:
	if _settings_from_title:
		_settings_from_title = false
		_menu.get_meta("root").visible = false
		if not main.settings.save_settings():
			main.show_toast(main.settings.last_error, true)
		main.main_menu.open()
		return
	_show_page(_pause_page)


func open_settings_from_main_menu() -> void:
	_settings_from_title = true
	main.main_menu.visible = false
	_open_menu()
	open_settings()


## Esc / B while the menu is up: back a page, or close it.
func menu_back() -> void:
	if main.close_dialog and main.close_dialog.visible:
		main.close_dialog.pick("cancel")
		return
	if not is_menu_open():
		return
	if _pause_page.visible:
		_close_menu()
	else:
		_settings_back()


func controls_text() -> String:
	return KeyBinds.fill(CONTROLS_TEXT)


const CONTROLS_TEXT := """Change any of these in Settings, Keys.

WALKING
{move} move    {sprint} sprint    {jump} jump (at a ledge: climb or vault; in the air with a paraglider: glide)
{crouch_toggle} crouch / crawl / stand (sprinting: slide)    {crouch} hold to crouch    {lean} + {move_left}/{move_right} lean
{interact} use / pocket    hold {interact} carry or pick up    {pocket} pocket what you carry    {drop_item} drop
{slots}, wheel or {hotbar_prev} {hotbar_next} select    {inventory} backpack    {throw} use / throw    {use_held+} use what you carry
{flashlight} flashlight    {view_toggle} first / third person    {zoom+} zoom    {tidy_up} tidy up (a dream)
{remove_game} (looking at a game case) remove the game from the shelf

BUILDING
{build_mode} build mode    {inventory} Place / Build    {flashlight} material    {slots}, wheel or {hotbar_prev} {hotbar_next} pick    {rotate_item} rotate    {throw} or {place} place
A placeable selected in the hotbar shows its ghost outside build mode too: {rotate_item} rotate, {throw} or {place} place
hold {interact} on a placed thing: pick it up (building pieces give their materials back)

POWERS
{powers} pick a power (hero, bending, magic, otherworld) or none    {throw} and {use_held} use it    {power_big} its big move    {rotate_item} changes its form    {slots} put it away
Go near the rift in the woods west of the house and monsters come in waves; some roam at night. Turn them off in Settings, Monsters

TRAVEL
Your house is on a small moon. {world_jump} takes you to the island and home again, from anywhere; so does Teleport's Worlds form
The island house's front door leads home too. Starting a game always brings you home first

COMPANY
{interact} on your pet (outdoors) ride it    then: {move} go, {sprint} faster, {jump} jump or fly up, {crouch} down, {throw} attack, {interact} get off
{synvy} Synvy: on your back, at your side, or on her bench    {synvy} twice on your back, or down again

THE REST
{map} map (on the island)    {phone} phone    {pets} pets    {journal} journal    {planner} planner    {photo_mode} photo mode    {sleep} (on the bed) sleep
TV remote (hold it, {use_held+}): click its buttons, or {move_left}/{move_right} change channel, {jump} / Enter / {place} play, {remove_game} stop, {flashlight} power, {use_held+} / {interact} / Esc put it down
Esc pause    In the car: {move_forward}/{move_back} drive, {move_left}/{move_right} steer, {jump} handbrake, {car_camera} camera, {car_headlights} lights, {car_radio} radio, {interact} get out

CONTROLLER (its buttons can't be changed)
L stick move, R stick look, L3 sprint, A jump, B crouch, X use (hold: carry), Y backpack
RT use / throw, LT use held, LB/RB hotbar, D-pad: light, drop, pocket, rotate
View map, Menu pause, R3 tidy up. In build mode: LB/RB pick, Y switch tab, D-pad up material, RT place, B done."""


func _menu_slider(box: VBoxContainer, text: String, min_value: float, max_value: float, step: float, fmt: String, display_scale := 1.0) -> HSlider:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(170, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(60, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	slider.value_changed.connect(func(value: float) -> void:
		value_label.text = fmt % (value * display_scale)
		_read_menu()
	)
	return slider


const WORLD_SLIDERS := ["npc_density", "curfew", "day_minutes", "npc_range", "npc_cap", "traffic_cars", "parked_cars", "traffic_range", "town_sounds", "event_rate", "monster_level", "monster_cap"]
const WORLD_CHECKS := ["schedules", "npc_shadows", "house_lights", "traffic_lights", "bus", "services", "boats", "events", "monsters", "monster_waves", "monster_night"]


## The World tab: the town's people, their day, and how much of it is drawn.
func _build_world_tab(box: VBoxContainer) -> void:
	var note := Label.new()
	note.text = "The town and its people. Everything here pauses while a game runs."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	box.add_child(note)
	_menu_controls["npc_density"] = _menu_slider(box, "People out and about", 0.25, 1.0, 0.05, "%.0f%%", 100.0)
	_menu_controls["schedules"] = _menu_check(box, "Daily routines (work, lunch, home at night)")
	_menu_controls["curfew"] = _menu_slider(box, "Most people home by", 20.0, 26.0, 0.5, "%s")
	_menu_controls["day_minutes"] = _menu_slider(box, "Length of a day", 12.0, 120.0, 6.0, "%d min")
	_menu_controls["npc_range"] = _menu_slider(box, "People drawn within", 40.0, 200.0, 10.0, "%d m")
	_menu_controls["npc_cap"] = _menu_slider(box, "Most people drawn", 6.0, 40.0, 1.0, "%d")
	_menu_controls["npc_shadows"] = _menu_check(box, "People cast shadows")
	_menu_controls["house_lights"] = _menu_check(box, "Lit windows and porch lights at night")
	_menu_controls["traffic_cars"] = _menu_slider(box, "Cars on the road (busiest)", 0.0, 20.0, 1.0, "%d")
	_menu_controls["parked_cars"] = _menu_slider(box, "Parked cars to borrow", 0.0, 40.0, 1.0, "%d")
	_menu_controls["traffic_range"] = _menu_slider(box, "Cars drawn within", 60.0, 300.0, 10.0, "%d m")
	_menu_controls["traffic_lights"] = _menu_check(box, "Traffic lights (off: cars take turns)")
	_menu_controls["bus"] = _menu_check(box, "Town bus ({interact} at a stop to ride)")
	_menu_controls["services"] = _menu_check(box, "Police, ambulance, fire, bins and deliveries")
	_menu_controls["boats"] = _menu_check(box, "Boats and the island ferry")
	_menu_controls["town_sounds"] = _menu_slider(box, "Town sounds", 0.0, 1.0, 0.05, "%d%%", 100.0)
	_menu_controls["events"] = _menu_check(box, "Little events around town")
	_menu_controls["event_rate"] = _menu_slider(box, "How often", 0.25, 2.0, 0.25, "%.2fx")
	# The curfew reads as a clock time, not a number.
	var curfew: HSlider = _menu_controls["curfew"]
	var curfew_label := curfew.get_parent().get_child(2) as Label
	curfew.value_changed.connect(func(value: float) -> void: curfew_label.text = HouseLights._clock(value))


## The Monsters tab.
func _build_monsters_tab(box: VBoxContainer) -> void:
	_menu_controls["monsters"] = _menu_check(box, "Monsters (off: none anywhere)")
	_menu_controls["monster_waves"] = _menu_check(box, "Waves at the rift (off: just a few hang about it)")
	_menu_controls["monster_night"] = _menu_check(box, "Some roam the woods at night")
	_menu_controls["monster_level"] = _menu_slider(box, "How hard", 0.5, 2.0, 0.25, "%.2fx")
	_menu_controls["monster_cap"] = _menu_slider(box, "Most out at once", 3.0, 16.0, 1.0, "%d")
	var note := Label.new()
	note.text = "The rift is in the woods west of the house, marked on the map. Go near it and the waves begin; walk away and they stop. Every fifth wave is the Rift King. Your yard, the roads and the town are always safe."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	box.add_child(note)


## Monsters on or off from outside the pause menu (the powers window).
func set_monsters(on: bool) -> void:
	main.settings.world["monsters"] = on
	main.apply_world()
	if not main.settings.save_settings():
		main.show_toast(main.settings.last_error, true)


func _menu_check(box: VBoxContainer, text: String) -> CheckButton:
	var check := CheckButton.new()
	KeyBinds.label(check, text)
	check.toggled.connect(func(_on: bool) -> void: _read_menu())
	box.add_child(check)
	return check


func is_menu_open() -> bool:
	return _menu.get_meta("root").visible


func _open_menu() -> void:
	_menu_controls["sensitivity"].set_value_no_signal(main.settings.mouse_sensitivity)
	_menu_controls["fov"].set_value_no_signal(main.settings.fov)
	_menu_controls["volume"].set_value_no_signal(main.settings.volume)
	_menu_controls["music"].set_value_no_signal(main.settings.music_volume)
	for key in ["sensitivity", "fov", "volume", "music"]:
		_menu_controls[key].value_changed.emit(_menu_controls[key].value)  # refresh the number labels
	_menu_controls["invert_y"].set_pressed_no_signal(main.settings.invert_y)
	_menu_controls["show_hints"].set_pressed_no_signal(main.settings.show_hints)
	_menu_controls["head_bob"].set_pressed_no_signal(main.settings.head_bob)
	_menu_controls["third_person"].set_pressed_no_signal(main.settings.third_person)
	_menu_controls["glasses"].set_pressed_no_signal(main.settings.glasses)
	_menu_controls["headphones"].set_pressed_no_signal(main.settings.headphones)
	_menu_controls["ink_lines"].set_pressed_no_signal(main.settings.ink_lines)
	_menu_controls["polish"].set_pressed_no_signal(main.settings.polish)
	_menu_controls["aim_assist"].set_pressed_no_signal(main.settings.aim_assist)
	_menu_controls["costumes"].set_pressed_no_signal(main.settings.costumes)
	_menu_controls["graphics"].select(LauncherSettings.GRAPHICS_MODES.find(main.settings.graphics))
	_menu_controls["close_action"].select(LauncherSettings.CLOSE_ACTIONS.find(main.settings.close_action))
	_menu_controls["notifications"].set_pressed_no_signal(main.settings.notifications)
	_menu_controls["start_with_windows"].set_pressed_no_signal(main.settings.start_with_windows)
	for key: String in WORLD_SLIDERS:
		_menu_controls[key].set_value_no_signal(float(main.settings.world[key]))
		_menu_controls[key].value_changed.emit(_menu_controls[key].value)
	for key: String in WORLD_CHECKS:
		_menu_controls[key].set_pressed_no_signal(bool(main.settings.world[key]))
	_menu.get_meta("root").visible = true
	_show_page(_pause_page)
	get_tree().paused = true
	main._lock_input()


func _close_menu() -> void:
	_menu.get_meta("root").visible = false
	get_tree().paused = false
	if not main.settings.save_settings():
		main.show_toast(main.settings.last_error, true)
	if main.notifier:
		main.apply_desktop_settings()
	main._unlock_input()


# Live preview: every change applies immediately, saved when the menu closes.
func _read_menu() -> void:
	if not is_menu_open():
		return
	main.settings.mouse_sensitivity = _menu_controls["sensitivity"].value
	main.settings.fov = _menu_controls["fov"].value
	main.settings.volume = _menu_controls["volume"].value
	main.settings.invert_y = _menu_controls["invert_y"].button_pressed
	main.settings.show_hints = _menu_controls["show_hints"].button_pressed
	main.settings.head_bob = _menu_controls["head_bob"].button_pressed
	main.settings.third_person = _menu_controls["third_person"].button_pressed
	main.settings.glasses = _menu_controls["glasses"].button_pressed
	main.settings.headphones = _menu_controls["headphones"].button_pressed
	main.settings.ink_lines = _menu_controls["ink_lines"].button_pressed
	main.settings.polish = _menu_controls["polish"].button_pressed
	main.settings.aim_assist = _menu_controls["aim_assist"].button_pressed
	main.settings.costumes = _menu_controls["costumes"].button_pressed
	main.settings.music_volume = _menu_controls["music"].value
	main.settings.graphics = LauncherSettings.GRAPHICS_MODES[maxi(0, _menu_controls["graphics"].selected)]
	main.settings.close_action = LauncherSettings.CLOSE_ACTIONS[maxi(0, _menu_controls["close_action"].selected)]
	main.settings.notifications = _menu_controls["notifications"].button_pressed
	main.settings.start_with_windows = _menu_controls["start_with_windows"].button_pressed
	for key: String in WORLD_SLIDERS:
		main.settings.world[key] = LauncherSettings._world_value(key, _menu_controls[key].value)
	for key: String in WORLD_CHECKS:
		main.settings.world[key] = _menu_controls[key].button_pressed
	main._apply_settings()
