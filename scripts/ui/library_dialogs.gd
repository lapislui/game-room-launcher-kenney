class_name LibraryDialogs
extends Node
## Adding, scanning for and removing games, and the cover art key: the windows
## the PC opens. Made by main.gd.

const GameCaseScript := preload("res://scripts/game_case.gd")

var main: Node
var _file_dialog: FileDialog
var _name_dialog: ConfirmationDialog
var _name_edit: LineEdit
var _remove_dialog: ConfirmationDialog
var _pending_exe := ""
var _scan_dialog: AcceptDialog
var _scan_folder_list: ItemList
var _forget_button: Button
var _key_edit: LineEdit
var _art_status: Label
var _folder_dialog: FileDialog
var _results_dialog: ConfirmationDialog
var _results_rows: VBoxContainer
var _result_checks: Array[CheckBox] = []
var _result_entries: Array[Dictionary] = []
var _scan_thread: Thread
var _scan_interactive := false


func _init(owner_main: Node) -> void:
	name = "LibraryDialogs"
	main = owner_main


func _build_dialogs() -> void:
	_file_dialog = FileDialog.new()
	_file_dialog.title = "Pick the game's .exe"
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.exe ; Programs", "*.lnk ; Shortcuts"])
	_file_dialog.use_native_dialog = true
	_file_dialog.file_selected.connect(_on_exe_selected)
	_file_dialog.canceled.connect(main._unlock_input)
	add_child(_file_dialog)

	_name_dialog = ConfirmationDialog.new()
	_name_dialog.title = "Name this game"
	_name_dialog.ok_button_text = "Add to room"
	_name_edit = LineEdit.new()
	_name_edit.custom_minimum_size = Vector2(420, 0)
	_name_dialog.add_child(_name_edit)
	_name_dialog.register_text_enter(_name_edit)
	_name_dialog.confirmed.connect(_on_name_confirmed)
	_name_dialog.canceled.connect(main._unlock_input)
	add_child(_name_dialog)

	_remove_dialog = ConfirmationDialog.new()
	_remove_dialog.title = "Remove game"
	_remove_dialog.ok_button_text = "Remove"
	_remove_dialog.confirmed.connect(_on_remove_confirmed)
	_remove_dialog.canceled.connect(main._unlock_input)
	add_child(_remove_dialog)

	_build_scan_dialog()
	_build_results_dialog()


func _build_scan_dialog() -> void:
	_scan_dialog = AcceptDialog.new()
	_scan_dialog.title = "Game library"
	_scan_dialog.ok_button_text = "Scan now"
	_scan_dialog.add_cancel_button("Close")
	_scan_dialog.confirmed.connect(_on_scan_now)
	_scan_dialog.canceled.connect(main._unlock_input)
	add_child(_scan_dialog)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	_scan_dialog.add_child(box)

	var info := Label.new()
	var add_one := Button.new()
	add_one.text = "Add one game (pick its .exe)..."
	add_one.pressed.connect(_on_add_one_game)
	box.add_child(add_one)
	box.add_child(HSeparator.new())
	info.text = "Scan: each subfolder of these folders counts as one game.\nWindows' installed-programs list is always checked too."
	box.add_child(info)

	_scan_folder_list = ItemList.new()
	_scan_folder_list.custom_minimum_size = Vector2(0, 160)
	box.add_child(_scan_folder_list)

	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	var add_button := Button.new()
	add_button.text = "Add folder..."
	add_button.pressed.connect(func() -> void: _folder_dialog.popup_centered_ratio(0.6))
	buttons.add_child(add_button)
	var remove_button := Button.new()
	remove_button.text = "Remove selected"
	remove_button.pressed.connect(_on_remove_scan_folder)
	buttons.add_child(remove_button)
	_forget_button = Button.new()
	_forget_button.pressed.connect(_on_forget_ignored)
	buttons.add_child(_forget_button)

	box.add_child(HSeparator.new())
	var art_title := Label.new()
	art_title.text = "Cover art from SteamGridDB (free key: steamgriddb.com > Preferences > API)"
	box.add_child(art_title)
	var key_row := HBoxContainer.new()
	box.add_child(key_row)
	_key_edit = LineEdit.new()
	_key_edit.secret = true
	_key_edit.placeholder_text = "Paste your SteamGridDB API key"
	_key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_row.add_child(_key_edit)
	var save_key := Button.new()
	save_key.text = "Save key"
	save_key.pressed.connect(_on_save_key)
	key_row.add_child(save_key)
	var refresh_art := Button.new()
	refresh_art.text = "Re-download all art"
	refresh_art.pressed.connect(_on_refresh_art)
	key_row.add_child(refresh_art)
	_art_status = Label.new()
	_art_status.modulate = Color(1, 1, 1, 0.75)
	box.add_child(_art_status)

	_folder_dialog = FileDialog.new()
	_folder_dialog.title = "Pick a folder that holds your games"
	_folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_folder_dialog.use_native_dialog = true
	_folder_dialog.dir_selected.connect(_on_scan_folder_selected)
	_scan_dialog.add_child(_folder_dialog)


func _build_results_dialog() -> void:
	_results_dialog = ConfirmationDialog.new()
	_results_dialog.ok_button_text = "Add selected"
	_results_dialog.confirmed.connect(_on_results_confirmed)
	_results_dialog.canceled.connect(main._unlock_input)
	add_child(_results_dialog)

	var box := VBoxContainer.new()
	_results_dialog.add_child(box)

	var info := Label.new()
	info.text = "Tick the games to put in the room. Unticked ones won't be suggested again."
	box.add_child(info)

	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	var all_button := Button.new()
	all_button.text = "Select all"
	all_button.pressed.connect(func() -> void: _set_all_results(true))
	buttons.add_child(all_button)
	var none_button := Button.new()
	none_button.text = "Select none"
	none_button.pressed.connect(func() -> void: _set_all_results(false))
	buttons.add_child(none_button)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(720, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_results_rows = VBoxContainer.new()
	_results_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_results_rows)


func _on_player_remove_requested(target: Node) -> void:
	if target.get("kind") != GameCaseScript.KIND_GAME:
		return
	_pending_exe = target.exe_path
	_remove_dialog.dialog_text = (
		"Remove %s from the room?\nThe game itself stays installed, and scans won't suggest it again."
		% target.game_name
	)
	main._lock_input()
	_remove_dialog.popup_centered()


func _on_exe_selected(path: String) -> void:
	if main.library.has_exe(path):
		main.show_toast("That game is already in the room", true)
		main._unlock_input()
		return
	_pending_exe = path
	_name_edit.text = GameLibrary.suggest_name(path)
	_name_dialog.popup_centered()
	_name_edit.grab_focus()
	_name_edit.select_all()


func _on_name_confirmed() -> void:
	if main.library.add_game(_name_edit.text, _pending_exe):
		main.show_toast("Added %s" % _name_edit.text.strip_edges())
		main.rebuild_games()
		main.cover_art.fetch_missing(main.library.games)
	else:
		main.show_toast(main.library.last_error, true)
	_pending_exe = ""
	main._unlock_input()


func _on_remove_confirmed() -> void:
	if main.library.remove_game(_pending_exe):
		main.settings.ignore([_pending_exe])
		main.show_toast("Removed from the room")
		main.rebuild_games()
	else:
		main.show_toast(main.library.last_error, true)
	_pending_exe = ""
	main._unlock_input()


func _open_scan_dialog() -> void:
	_refresh_scan_dialog()
	main._lock_input()
	_scan_dialog.popup_centered()


## From the library window: close it and pick a single game's exe instead.
## Input stays locked; the file picker and name dialog unlock it when done.
func _on_add_one_game() -> void:
	_scan_dialog.hide()
	_file_dialog.popup_centered_ratio(0.6)


func _refresh_scan_dialog() -> void:
	_scan_folder_list.clear()
	for folder in main.settings.scan_folders:
		_scan_folder_list.add_item(folder)
	if main.settings.scan_folders.is_empty():
		_scan_folder_list.add_item("(no folders yet, add D:/Games or wherever your games live)")
		_scan_folder_list.set_item_disabled(0, true)
	_forget_button.text = "Forget ignored (%d)" % main.settings.ignored_exes.size()
	_forget_button.disabled = main.settings.ignored_exes.is_empty()
	_key_edit.text = main.settings.steamgriddb_api_key
	_update_art_status()


func _update_art_status() -> void:
	if not main.cover_art.has_key():
		_art_status.text = "No key yet: cases show their titles instead of art."
	elif main.cover_art.is_busy():
		_art_status.text = "Downloading cover art..."
	else:
		var with_art := 0
		for game in main.library.games:
			if main.cover_art.cached_texture(game["exe"]) != null:
				with_art += 1
		_art_status.text = "%d of %d games have cover art." % [with_art, main.library.games.size()]


func _on_save_key() -> void:
	main.settings.set_api_key(_key_edit.text)
	main.cover_art.api_key = main.settings.get_api_key()
	var queued: int = main.cover_art.fetch_missing(main.library.games)
	main.show_toast("Key saved, fetching art for %d game(s)..." % queued if queued > 0 else "Key saved")
	_update_art_status()


func _on_refresh_art() -> void:
	if not main.cover_art.has_key():
		main.show_toast("Paste your SteamGridDB API key first", true)
		return
	main.cover_art.refetch(main.library.games)
	_update_art_status()


func _on_scan_folder_selected(folder: String) -> void:
	if not main.settings.add_folder(folder):
		main.show_toast(main.settings.last_error, true)
	_refresh_scan_dialog()


func _on_remove_scan_folder() -> void:
	for index in _scan_folder_list.get_selected_items():
		if not _scan_folder_list.is_item_disabled(index):
			main.settings.remove_folder(_scan_folder_list.get_item_text(index))
	_refresh_scan_dialog()


func _on_forget_ignored() -> void:
	main.settings.clear_ignored()
	_refresh_scan_dialog()


func _on_scan_now() -> void:
	main._unlock_input()
	_start_scan(true)


## Runs the scan on a background thread so the room never freezes.
## interactive: show progress and the checklist. Otherwise (startup check)
## only mention it when something new turns up.
func _start_scan(interactive: bool) -> void:
	if _scan_thread != null:
		if interactive:
			main.show_toast("Already scanning, hang on...")
		return
	_scan_interactive = interactive
	if interactive:
		main.show_toast("Scanning for games...")
	var folders: Array[String] = main.settings.scan_folders.duplicate()
	_scan_thread = Thread.new()
	_scan_thread.start(_scan_worker.bind(folders, OS.get_name() == "Windows"))


func _scan_worker(folders: Array[String], include_registry: bool) -> void:
	var results := GameScanner.scan(folders, include_registry)
	_on_scan_finished.call_deferred(results)


func _on_scan_finished(results: Array[Dictionary]) -> void:
	if _scan_thread != null:
		_scan_thread.wait_to_finish()
		_scan_thread = null

	var fresh: Array[Dictionary] = []
	for entry in results:
		if not main.library.has_exe(entry["exe"]) and not main.settings.is_ignored(entry["exe"]):
			fresh.append(entry)

	if not _scan_interactive:
		if not fresh.is_empty():
			main.show_toast("Found %d new game(s). Press {interact} on the blue SCAN stand to add them." % fresh.size())
		return
	if fresh.is_empty():
		main.show_toast("No new games found")
		return
	_show_results(fresh)


func _show_results(entries: Array[Dictionary]) -> void:
	for child in _results_rows.get_children():
		_results_rows.remove_child(child)
		child.queue_free()
	_result_checks.clear()
	_result_entries = entries

	for entry in entries:
		var check := CheckBox.new()
		var origin := "folder" if entry["source"] == "folder" else "installed programs"
		check.text = "%s   (%s, %s)" % [entry["name"], entry["exe"], origin]
		check.button_pressed = entry["suggested"]
		check.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		check.tooltip_text = entry["exe"]
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_results_rows.add_child(check)
		_result_checks.append(check)

	_results_dialog.title = "Found %d game(s)" % entries.size()
	main._lock_input()
	_results_dialog.popup_centered()


func _set_all_results(ticked: bool) -> void:
	for check in _result_checks:
		check.button_pressed = ticked


func _on_results_confirmed() -> void:
	var added := 0
	var skipped: Array[String] = []
	for i in _result_checks.size():
		var entry := _result_entries[i]
		if _result_checks[i].button_pressed:
			if main.library.add_game(entry["name"], entry["exe"]):
				added += 1
		else:
			skipped.append(entry["exe"])
	if not skipped.is_empty():
		main.settings.ignore(skipped)
	if added > 0:
		main.rebuild_games()
		main.cover_art.fetch_missing(main.library.games)
	main.show_toast("Added %d game(s) to the room" % added)
	main._unlock_input()
