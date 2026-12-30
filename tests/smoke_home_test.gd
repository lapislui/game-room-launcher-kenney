extends "res://tests/smoke_base.gd"
## Windows and curtains, building, the Windows side, Synvy, saving and loading.
##   godot --headless --fixed-fps 60 --path . --script res://tests/smoke_home_test.gd


func _checks() -> void:
	await _check_windows_and_curtains()
	await _check_building()
	await _main.planets.go(Planets.MOON, true)
	await _frames(10)
	await _check_desktop()
	await _check_synvy()
	await _check_save_load()


## Windows: the tray menu, notifications for reminders and alarms (with
## Snooze/Dismiss links that come back through the commands file), closing
## the window (ask, hide to the tray, keep reminding), one copy at a time,
## and the registry scripts for links, the app identity and start-up.
func _check_desktop() -> void:
	var main: Node = _main
	var plans: Planner = main.planner
	var tray: Tray = main.tray
	if tray.menu == null or tray.menu.get_item_index(Tray.QUIT) < 0 or tray.menu.get_item_index(Tray.SNOOZE) < 0:
		_fail("The tray menu should have Open, Snooze, Dismiss, Quit...")
	if main.settings.close_action != "ask" or not main.settings.notifications or not main.settings.start_with_windows:
		_fail("By default: ask on close, notifications on, start with Windows")
	if not main.pause_menu._menu_controls.has("close_action") or not main.pause_menu._menu_controls.has("start_with_windows"):
		_fail("Settings should have the closing and start-with-Windows options")
	var decoded := Marshalls.base64_to_raw(Notifier.encode("héllo 'x'")).get_string_from_utf16()
	if decoded != "héllo 'x'":
		_fail("PowerShell -EncodedCommand text should round-trip (%s)" % decoded)

	# Reminders and alarms as Windows notifications.
	var fake_now := {"year": 2026, "month": 12, "day": 18, "hour": 9, "minute": 20, "second": 30, "weekday": 5}
	plans.clock = func() -> Dictionary: return fake_now.duplicate()
	plans.items.clear()
	var item := plans.add("Stretch <now> & \"drink\" water", "09:30", "once", true)
	var id := int(item["id"])
	_toasts.clear()
	plans.check()
	var heads_up: Array = _toasts.back() if not _toasts.is_empty() else ["", ""]
	if not str(heads_up[1]).contains("Coming up") or not str(heads_up[1]).contains("Stretch &lt;now&gt; &amp; &quot;drink&quot;") \
			or not str(heads_up[0]).contains("CreateToastNotifier") or not str(heads_up[0]).contains("$t.Tag = 'plan%d'" % id):
		_fail("The heads-up should be a Windows notification, text escaped (%s)" % str(heads_up))
	fake_now["minute"] = 30
	fake_now["second"] = 0
	plans.check()
	var alarm_xml := str(_toasts.back()[1])
	if not main.is_alarm_ringing() or not alarm_xml.contains('scenario="reminder"') or not alarm_xml.contains("gameroom:snooze?id=%d" % id) \
			or not alarm_xml.contains("gameroom:dismiss?id=%d" % id):
		_fail("An alarm should be a notification that stays, with Snooze and Dismiss (%s)" % alarm_xml)
	tray.refresh()
	if tray.menu.is_item_disabled(tray.menu.get_item_index(Tray.SNOOZE)):
		_fail("Snooze should be on in the tray menu while the alarm rings")
	# Snooze pressed on the notification: Windows opens the link, the handler leaves it in commands.txt.
	_toasts.clear()
	main.desktop.send("gameroom:snooze?id=%d/" % id)
	main.desktop.read_commands()
	if main.is_alarm_ringing() or plans.items[0]["snooze"] != "09:35" \
			or not _toasts.any(func(t: Array) -> bool: return str(t[0]).contains("History.Remove('plan%d'" % id)):
		_fail("Snooze on the notification should snooze the alarm and take the notification down")
	fake_now["minute"] = 35
	plans.check()
	main.desktop.send("gameroom:dismiss?id=999")
	main.desktop.read_commands()
	if not main.is_alarm_ringing():
		_fail("Dismiss for another item shouldn't stop this alarm")
	main.desktop.send("gameroom:dismiss?id=%d" % id)
	main.desktop.read_commands()
	if main.is_alarm_ringing() or FileAccess.file_exists(main.desktop.commands_path()):
		_fail("Dismiss on the notification should stop the alarm (and the commands file is used up)")
	main.tray.handle(Tray.NOTIFICATIONS)
	var before := _toasts.size()
	main.notifier.notify("x", "y")
	if main.settings.notifications or main.notifier.enabled or _toasts.size() != before:
		_fail("Turning notifications off in the tray should stop them")
	main.tray.handle(Tray.NOTIFICATIONS)

	# Closing the window: asked, hide to the tray (remembered), reminders keep coming.
	main.request_close()
	if not main.close_dialog.visible or main.in_tray:
		_fail("Closing the window should ask first")
	main.close_dialog.remember.button_pressed = true
	main.close_dialog.pick("tray")
	if not main.in_tray or not paused or main.settings.close_action != "tray" or RenderingServer.render_loop_enabled:
		_fail("Hide to tray: paused, nothing drawn, choice remembered (%s, %s)" % [main.in_tray, main.settings.close_action])
	if not _toasts.any(func(t: Array) -> bool: return str(t[1]).contains("in the tray")):
		_fail("The first time it goes to the tray it should say reminders keep coming")
	plans.items.clear()
	plans.add("Call Dad", "09:45", "once", false)
	_toasts.clear()
	await _seconds(1.3)  # the planner ticks once a second, even paused in the tray
	if not _toasts.any(func(t: Array) -> bool: return str(t[1]).contains("Call Dad")):
		_fail("Reminders should still come while the game is in the tray")
	main.request_close()  # remembered: straight to the tray, no question
	if main.close_dialog.visible:
		_fail("With 'hide to tray' remembered it shouldn't ask again")
	main.desktop.send("gameroom:open")  # clicking a notification, or opening the game again
	await _seconds(1.2)
	if main.in_tray or paused:
		_fail("Opening from a notification should bring the game back, unpaused")

	# One copy at a time: a fresh heartbeat from another copy means hand over.
	var other := DesktopLink.new(TEST_DESKTOP)
	if other.other_copy_running():
		_fail("Our own heartbeat isn't another copy")
	var beat := FileAccess.open(other.heartbeat_path(), FileAccess.WRITE)
	beat.store_string(JSON.stringify({"pid": OS.get_process_id() + 1, "beat": Time.get_unix_time_from_system()}))
	beat.close()
	if not other.other_copy_running():
		_fail("A fresh heartbeat from another process means a copy is running")
	beat = FileAccess.open(other.heartbeat_path(), FileAccess.WRITE)
	beat.store_string(JSON.stringify({"pid": OS.get_process_id() + 1, "beat": Time.get_unix_time_from_system() - 30.0}))
	beat.close()
	if other.other_copy_running():
		_fail("A stale heartbeat (crashed copy) shouldn't block starting")
	other.free()
	main.desktop.write_heartbeat()

	# The Windows side, as scripts.
	if DesktopLink.parse("gameroom:snooze?id=12") != ["snooze", 12] or DesktopLink.parse("gameroom:open/".trim_suffix("/")) != ["open", -1]:
		_fail("gameroom: links should parse")
	var on := DesktopLink.autostart_script(true, "C:/Games/Bob's Room/GameRoomLauncher.exe")
	if not on.contains("CurrentVersion\\Run") or not on.contains("'\"C:\\Games\\Bob''s Room\\GameRoomLauncher.exe\" -- --tray'"):
		_fail("Start with Windows should add a Run entry that opens it in the tray (%s)" % on)
	if not DesktopLink.autostart_script(false, "x").contains("Remove-ItemProperty"):
		_fail("Turning start with Windows off should remove the Run entry")
	var links := DesktopLink.register_script("C:/Users/k/AppData/gameroom_link.vbs", "C:/Users/k/AppData/tray_icon.png")
	if not links.contains("URL Protocol") or not links.contains('wscript.exe "C:\\Users\\k\\AppData\\gameroom_link.vbs" "%1"') \
			or not links.contains("AppUserModelId\\" + Notifier.APP_ID) or not links.contains("DisplayName' -Value 'Game Room'"):
		_fail("The registry script should set up gameroom: links and the Game Room identity (%s)" % links)
	if not DesktopLink.link_handler_vbs().contains("commands.txt") or not DesktopLink.show_window_script(1234, 0).contains("ShowWindow([System.IntPtr]1234, 0)"):
		_fail("The link handler and the window-hiding script should be right")
	var reread := LauncherSettings.new(main.settings.path)
	reread.load_settings()
	if reread.close_action != "tray" or not reread.notifications or not reread.start_with_windows:
		_fail("The closing choice and switches should be saved")
	main.settings.close_action = "ask"
	main.settings.save_settings()
	plans.clock = func() -> Dictionary: return Time.get_datetime_dict_from_system()
	plans.items.clear()
	plans.save()


## Synvy sits on her own bench by the front door (not one messengers use),
## with her tablet; E on her opens the Synvy window on the sign-in page, and
## the planner's Synvy items are hers to manage.
func _check_synvy() -> void:
	var main: Node = _main
	var synvy: SynvyHelper = main.synvy_helper
	synvy.set_mode(SynvyHelper.BENCH, false)
	var bench: Node3D = synvy.bench
	if bench == null or bench.name != "SynvyBench" or bench.is_in_group("bench"):
		_fail("Synvy should have her own bench, kept out of the messengers' benches")
	var seat := bench.global_transform * Vector3(0, 0, -0.04)
	if Vector2(synvy.global_position.x, synvy.global_position.z).distance_to(Vector2(seat.x, seat.z)) > 0.05 \
			or synvy.look.held != "tablet" or Vector2(bench.global_position.x, bench.global_position.z).distance_to(TownPeople.DOOR_POINT) > 4.0:
		_fail("Synvy should sit on her bench by the front door with her tablet")
	if not String(synvy.get_prompt()).contains("sign in") or main.synvy.signed_in():
		_fail("Signed out, Synvy offers to sign you in ('%s')" % synvy.get_prompt())
	synvy._greet_cool = 0.0  # she may have said hello already, earlier in the run
	_player.global_position = Vector3(bench.global_position.x, 0.05, bench.global_position.z + 2.5)
	await _frames(3)
	if not synvy._bubble.visible or not synvy._bubble.text.contains("I'm Synvy"):
		_fail("Synvy should say hello when you come past ('%s')" % synvy._bubble.text)
	synvy.use(_player)
	var window: SynvyUI = main.synvy_ui
	if not window.visible or not window.login_page.visible or window.main_page.visible or not _player.input_locked:
		_fail("E on Synvy should open her window on the sign-in page")
	window._set_mode(true)
	if not window.name_row.visible or window.go_button.text != "Create account":
		_fail("Create an account should ask for your name too")
	window.id_field.text = ""
	window.submit()
	if not window.status.text.contains("Fill in"):
		_fail("Signing in with nothing filled in should say what's missing")
	window.close()
	if window.visible or _player.input_locked:
		_fail("The Synvy window should close")
	synvy.announce("New task! @alex assigned you: \"Fix the bike\"")
	if not synvy._bubble.text.contains("Fix the bike"):
		_fail("Synvy should call out a task someone gave you")


## The game room's real windows and curtains, and the see-through shop windows.
func _check_windows_and_curtains() -> void:
	var main: Node = _main
	var room: GameRoom = main.game_room
	if room.curtains.size() != GameRoom.WINDOWS.size():
		_fail("Every game room window should have curtains (%d)" % room.curtains.size())
		return
	# Out through a window: the glass stops you, but nothing else is in the way.
	var space := (main as Node3D).get_world_3d().direct_space_state
	for k in GameRoom.WINDOWS.size():
		var spec: Array = GameRoom.WINDOWS[k]
		var mid_y: float = float(spec[2]) + float(spec[3]) / 2.0
		var inside := Vector3(float(spec[1]), mid_y, GameRoom.SIZE.z / 2.0 - 0.6) if spec[0] == "south" \
			else Vector3(-GameRoom.SIZE.x / 2.0 + 0.6, mid_y, float(spec[1]))
		var outside := Vector3(inside.x, mid_y, inside.z + 1.6) if spec[0] == "south" else Vector3(inside.x - 1.6, mid_y, inside.z)
		var origin: Vector3 = room.global_position
		var ray := PhysicsRayQueryParameters3D.create(origin + inside, origin + outside)
		ray.exclude = [_player.get_rid(), room.curtains[k].get_rid()]
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or not str(hit["collider"].name).begins_with("Window"):
			_fail("Window %d should be glass you can't walk through (hit %s)" % [k, str(hit.get("collider"))])
	var glass := room.get_node("Window0").get_child(0) as MeshInstance3D
	var pane := glass.mesh.surface_get_material(0) as BaseMaterial3D if glass.material_override == null else glass.material_override as BaseMaterial3D
	if glass.get_surface_override_material(0) != null:
		pane = glass.get_surface_override_material(0) as BaseMaterial3D
	if pane == null or pane.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		_fail("The game room's window glass should be see-through")
	# Bookcases for a huge library stay inside the room, apart, and clear of
	# the windows and their drawn-back curtains (each window plus 0.15 m a side).
	var foot: Array[Rect2] = []
	var all_spots := room.bookcase_transforms(GameRoom.BOOKCASE_SPOTS)
	if all_spots.size() != GameRoom.BOOKCASE_SPOTS or all_spots[-1] == all_spots[-2]:
		_fail("There should be %d distinct bookcase spots" % GameRoom.BOOKCASE_SPOTS)
	for xform: Transform3D in all_spots:
		var half := xform.basis * Vector3(GameRoom.BOOKCASE_WIDTH / 2.0, 0, 0.15)
		var r := Rect2(Vector2(xform.origin.x, xform.origin.z) - Vector2(absf(half.x), absf(half.z)), Vector2(absf(half.x), absf(half.z)) * 2.0)
		if not Rect2(-GameRoom.SIZE.x / 2.0, -GameRoom.SIZE.z / 2.0, GameRoom.SIZE.x, GameRoom.SIZE.z).grow(0.01).encloses(r):
			_fail("A bookcase at %s pokes out of the room" % str(xform.origin))
		for other in foot:
			if other.grow(-0.02).intersects(r.grow(-0.02)):
				_fail("Bookcases at %s and %s overlap" % [str(other.get_center()), str(r.get_center())])
		for spec: Array in GameRoom.WINDOWS:
			var c: float = spec[1]
			var span := GameRoom.WINDOW_WIDTH / 2.0 + 0.15
			var zone := Rect2(c - span, GameRoom.SIZE.z / 2.0 - 0.4, span * 2.0, 0.4) if spec[0] == "south" \
				else Rect2(-GameRoom.SIZE.x / 2.0, c - span, 0.4, span * 2.0)
			if zone.grow(-0.02).intersects(r):
				_fail("A bookcase at %s stands in front of a window" % str(xform.origin))
		foot.append(r)
	# E on a curtain draws it; it slides across.
	var c: Curtains = room.curtains[0]
	room.set_curtains(true)
	await _seconds(0.8)
	if c.cover() > 0.05 or c.get_prompt() != "[E]  Close curtains":
		_fail("Open curtains should be drawn back (cover %.2f)" % c.cover())
	c.use(_player)
	await _seconds(0.8)
	if c.is_open or c.cover() < 0.95 or c.get_prompt() != "[E]  Open curtains":
		_fail("E should shut the curtains (cover %.2f)" % c.cover())
	if not room.curtains[1].is_open:
		_fail("E on one window's curtains shouldn't shut the others")
	# Nightfall shuts them all, morning opens them; you can open them again at night.
	main.day_night.set_hour(17.0)
	main.day_night.set_hour(23.0)
	if room.curtains.any(func(x: Curtains) -> bool: return x.is_open):
		_fail("The curtains should shut at nightfall")
	room.curtains[2].use(_player)
	if not room.curtains[2].is_open:
		_fail("You should be able to open the curtains at night")
	main.day_night.set_hour(8.0)
	if not room.curtains.all(func(x: Curtains) -> bool: return x.is_open):
		_fail("The curtains should open in the morning")
	main.day_night.set_hour(12.0)
	# The walk-in buildings: their model's glass is see-through, rooms on show.
	await main.planets.go(Planets.ISLAND)
	var interiors: Interiors = main.world.town.interiors
	for key: String in Interiors.KEYS:
		if not interiors.glazed(key):
			_fail("%s should have see-through windows" % key)
			continue
		var node := interiors.get_node(key.substr(key.find(":") + 1).to_pascal_case().replace(" ", "")) as Node3D
		var inner := node.get_node("Room") as Node3D
		if not inner.visible or (inner.get_node("RoomWalls") as Node3D).visible:
			_fail("%s: from outside you should see into the room through the model's own walls" % key)


func _check_building() -> void:
	var main: Node = _main
	_player.stand_up()
	_player.input_locked = false
	var isl: Island = main.world.island
	var inv: Inventory = _player.inventory
	var bm: BuildMode = main.build_mode
	inv.clear()
	inv.add("potted_plant", 2)
	inv.add("wall_lamp", 1)
	inv.add("poster", 1)
	inv.add("planks", 30)
	inv.add("glass", 6)
	_player.select(0)

	# Place tab: a potted plant on the lawn, on the 0.25 m grid.
	var spot := Vector3(-8.3, 0.0, 12.1)
	_player.global_position = Vector3(spot.x, isl.height_at(spot.x, spot.z) + 0.05, spot.z)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	_player.head.rotation.x = -0.9
	bm.set_active(true)
	bm.tab = "place"
	bm.index = bm.entries().find("potted_plant")
	await _frames(10)
	if not bm.active or not main.build_bar.visible or main.inventory_ui.get_node("Hotbar").visible:
		_fail("B should open build mode, its bar in place of the hotbar")
	if bm.current_id() != "potted_plant" or bm.ghost == null or not bm.valid or not bm.grid.visible:
		_fail("Build mode should preview the plant with a grid (%s, valid %s: %s)" % [bm.current_id(), bm.valid, bm.reason])
	var t := bm.target.origin
	if absf(fmod(absf(t.x), 0.25)) > 0.001 and absf(fmod(absf(t.x), 0.25) - 0.25) > 0.001:
		_fail("Things should snap to the 0.25 m grid (x %.3f)" % t.x)
	var plant: Node = bm.place()
	if plant == null or inv.count_of("potted_plant") != 1:
		_fail("LMB should place the plant from your backpack")
	await _frames(3)
	bm.turn()
	await _frames(3)
	var turned := bm.target.basis.get_euler().y
	if absf(angle_difference(turned, plant.global_rotation.y)) < 0.5:
		_fail("R should turn the next one a quarter turn")

	# A lamp on the garage's outside wall.
	var g := HouseExterior.GARAGE
	var wall_x := g.end.x
	_player.global_position = Vector3(wall_x + 2.0, 0.05, g.get_center().y - 0.3)
	_player.rotation.y = -PI / 2.0 + PI  # facing -X, the wall
	_player.rotation.y = PI / 2.0
	_player.head.rotation.x = 0.0
	bm.index = bm.entries().find("wall_lamp")
	await _frames(10)
	if bm.current_id() != "wall_lamp" or not bm.valid:
		_fail("A wall lamp should go on the garage wall (%s)" % bm.reason)
	var lamp: Node = bm.place()
	if lamp == null or absf(lamp.global_position.x - wall_x) > 0.05 or absf(angle_difference(lamp.global_rotation.y, PI / 2.0)) > 0.05:
		_fail("The lamp should sit flat on the wall, facing out (%s)" % (lamp.global_transform if lamp else "none"))
	# Posters don't go on the floor.
	bm.index = bm.entries().find("poster")
	_player.head.rotation.x = -1.0
	await _frames(10)
	if bm.valid or not bm.reason.contains("wall"):
		_fail("A poster on the ground should be refused ('%s')" % bm.reason)

	# The car's roof rack: things ride along.
	var car: Car = main.car
	car.global_position = Vector3(5.0, isl.height_at(5.0, 14.0) + 0.6, 14.0)
	car.rotation = Vector3.ZERO
	car.linear_velocity = Vector3.ZERO
	await _seconds(1.0)
	inv.add("potted_plant", 1)
	bm.index = bm.entries().find("potted_plant")
	var roof := car.global_transform * Vector3(0, car.rack_height(), -0.45)
	_player.global_position = Vector3(roof.x + 2.6, isl.height_at(roof.x + 2.6, roof.z) + 0.05, roof.z)
	_player.rotation.y = PI / 2.0  # facing -X, the car
	await _frames(3)
	var drop: float = _player.head.global_position.y - roof.y
	_player.head.rotation.x = -atan2(drop, 2.6)
	await _frames(10)
	var rack_ok := bm.valid and bm.target_parent == car
	var on_car: Node = bm.place() if rack_ok else null
	if on_car == null or on_car.get_parent() != car:
		_fail("Things put on the car's roof should go on its rack (%s, parent %s)" % [bm.reason, bm.target_parent])
	else:
		var offset: Vector3 = car.to_local(on_car.global_position)
		car.global_position += Vector3(6.0, 0.5, 0)
		await _seconds(1.0)
		if car.to_local(on_car.global_position).distance_to(offset) > 0.01:
			_fail("A plant on the rack should ride along with the car")

	# Build tab: a floor, a wall on its edge, a duplicate refused, take-down refunds.
	bm.tab = "build"
	bm.material_kind = "wood"
	var site := Vector2(-11.0, 15.0)
	_player.global_position = Vector3(site.x, isl.height_at(site.x, site.y) + 0.05, site.y + 2.5)
	_player.rotation.y = 0.0
	_player.head.rotation.x = -0.75
	bm.index = Structure.SHAPES.find("floor")
	await _frames(10)
	if bm.current_id() != "s_floor_wood" or not bm.valid:
		_fail("Should be able to build a wooden floor (%s)" % bm.reason)
	var floor_spot := bm.target.origin
	if absf(fposmod(floor_spot.x, 2.0) - 1.0) > 0.001 or absf(fposmod(floor_spot.z, 2.0) - 1.0) > 0.001:
		_fail("Floors should sit in 2 m cells (%s)" % floor_spot)
	var planks_before := inv.count_of("planks")
	var floor_piece: Node = bm.place()
	if floor_piece == null or inv.count_of("planks") != planks_before - 4:
		_fail("A floor should cost 4 planks")
	await _frames(5)
	if bm.valid or not bm.reason.contains("already"):
		_fail("Building the same floor twice should be refused ('%s')" % bm.reason)
	bm.index = Structure.SHAPES.find("wall")
	await _frames(10)
	if not bm.valid:
		_fail("A wall should fit on the floor's edge (%s)" % bm.reason)
	else:
		var wall_spot := bm.target.origin
		var on_edge := absf(fposmod(wall_spot.x, 2.0)) < 0.001 or absf(fposmod(wall_spot.z, 2.0)) < 0.001
		if not on_edge or wall_spot.y < floor_spot.y + Structure.FLOOR_THICK - 0.06:
			_fail("Walls should stand on cell edges, on top of the floor (%s vs floor %s)" % [wall_spot, floor_spot])
		bm.place()
	bm.index = Structure.SHAPES.find("window")
	await _frames(5)
	var glass_before := inv.count_of("glass")
	if bm.valid and bm.place() and inv.count_of("glass") != glass_before - 2:
		_fail("A window should use 2 glass")
	inv.clear()
	await _frames(5)
	bm.index = Structure.SHAPES.find("floor")
	await _frames(5)
	if bm.valid or not bm.reason.contains("materials"):
		_fail("Without planks you shouldn't be able to build ('%s')" % bm.reason)
	_player.pick_up_placed(floor_piece)
	await _frames(2)
	if inv.count_of("planks") != 4 or is_instance_valid(floor_piece):
		_fail("Taking a floor down should give its 4 planks back")
	bm.set_active(false)
	await _frames(3)
	if bm.active or main.build_bar.visible or not main.inventory_ui.get_node("Hotbar").visible:
		_fail("Leaving build mode should bring the hotbar back")
	if main.build_bar == null or Structure.cost_of("s_stairs_stone")[0] != ["stone", 6]:
		_fail("Stone stairs should cost 6 stone blocks")
	var stairs := Placeable.create("s_stairs_wood")
	main.placed_root.add_child(stairs)
	stairs.global_position = Vector3(8.0, isl.height_at(8.0, 9.0), 9.0)
	await _frames(3)
	_player.global_position = stairs.global_position + Vector3(0, 0.1, 2.6)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	Input.action_press("move_forward")
	var highest := -99.0
	for i in 150:
		await physics_frame
		highest = maxf(highest, _player.global_position.y)
	Input.action_release("move_forward")
	if highest < stairs.global_position.y + 2.2:
		_fail("You should be able to walk up the stairs (%.2f m up)" % (highest - stairs.global_position.y))
	stairs.free()

	# The pause screen and its pages; the world stops while it's up.
	_player.global_position = Vector3(0, 0.05, 2.0)
	_player.velocity = Vector3.ZERO
	await _frames(5)
	main.pause_menu._open_menu()
	if not paused or not main.pause_menu._pause_page.visible or main.pause_menu._menu.visible:
		_fail("Esc should show the pause screen with the world paused")
	main.pause_menu.open_settings()
	if main.pause_menu._pause_page.visible or not main.pause_menu._menu.visible:
		_fail("Settings should open from the pause screen")
	await _press_escape()
	if not main.pause_menu._pause_page.visible or not main.pause_menu.is_menu_open():
		_fail("Esc in settings should go back to the pause screen")
	main.pause_menu._show_controls_page()
	if not main.pause_menu._controls_label.text.contains("BUILDING"):
		_fail("The controls page should list the controls")
	await _press_escape()
	await _press_escape()
	if main.pause_menu.is_menu_open() or paused:
		_fail("Esc on the pause screen should resume")

	# The title screen.
	var title: MainMenu = main.main_menu
	title.open()
	if not title.is_open() or not paused or main.hud.visible:
		_fail("The main menu should cover the paused game")
	title.start()
	if title.is_open() or paused or not main.hud.visible or _player.input_locked:
		_fail("Continue should go into the game")
	title.open()
	main.pause_menu.open_settings_from_main_menu()
	if title.visible or not main.pause_menu._menu.visible:
		_fail("Settings from the title screen should open settings")
	main.pause_menu._settings_back()
	if not title.visible or main.pause_menu.is_menu_open():
		_fail("Back from settings should return to the title screen")
	title.start()
	if is_instance_valid(plant):
		plant.queue_free()
	if is_instance_valid(lamp):
		lamp.queue_free()
	if on_car and is_instance_valid(on_car):
		on_car.queue_free()
	for node in main.placed_root.get_children():
		if str(node.get("item_id")).begins_with("s_"):
			node.queue_free()
	await _frames(3)


## Save and load: change the house, save, build a fresh launcher from the save
## and check it all came back; a broken save is ignored; Start over deletes it.
func _check_save_load() -> void:
	var main: Node = _main
	var car: Car = main.car
	main.day_night.paused = true
	main.day_night.set_hour(21.25)
	for i in main.game_room.curtains.size():
		main.game_room.curtains[i].set_open(i != 1, false)  # nightfall shut them; two opened again by hand
	main.game_room.door.use(_player)
	main.game_room.front_door.use(_player)
	var drawer: Node = main.get_node("Bedroom/Dresser/Drawer1")
	if not drawer.is_open:
		drawer.use(_player)
	if main.game_room.light_switch.is_on:
		main.game_room.light_switch.use(_player)
	if main.tv.is_on:
		main.tv.use(_player)
	if not main.bedroom.radio.is_on:
		main.bedroom.radio.use(_player)
	var mug: Pickable = main.get_node("Bedroom/Mug")
	mug.global_position = Vector3(1.0, 0.6, 1.5)
	var can: Pickable = main.find_child("Jerrycan", true, false)
	can.litres = 4.0
	await _seconds(1.2)
	await main.planets.go(Planets.ISLAND)
	car.global_transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(30.0, main.world.island.height_at(30.0, 26.0) + 0.5, 26.0))
	car.linear_velocity = Vector3.ZERO
	car.fuel = 12.5
	if not car.headlights_on:
		car.toggle_headlights()
	var book: Pickable = main.get_node("Bedroom/Book")
	car.store(book)
	await _seconds(1.0)
	# The backpack, something put down, the boot and a dent.
	_player.inventory.clear()
	_player.inventory.set_slot(2, {"id": "tomato", "count": 5, "data": {}})
	var pad: Pickable = main.find_child("Gamepad", true, false)
	_player.inventory.add_object(pad, 4)
	var saved_planter := Placeable.create("planter")
	main.placed_root.add_child(saved_planter)
	saved_planter.global_position = Vector3(-8.0, main.world.island.height_at(-8.0, 13.0), 13.0)
	saved_planter.set_state({"crop": "lettuce", "growth": 0.5, "water_hours": 2.0})
	car.condition = 0.4
	car.boot.clear()
	car.boot.add("repair_kit", 2)
	_player.select(2)
	main.goals.note("photo")
	main.weather.set_kind("windy", 5.0, true)
	main.collectibles.collect(5)
	main.post.day = 4
	var saved_wall := Placeable.create("s_wall_stone")
	main.placed_root.add_child(saved_wall)
	saved_wall.global_position = Vector3(-14.0, main.world.island.height_at(-14.0, 18.0), 18.0)
	var rack_plant := Placeable.create("potted_plant")
	car.add_child(rack_plant)
	rack_plant.position = Vector3(0.25, 0.77, -0.5)
	car.add_collision_exception_with(rack_plant)
	car.enter(_player)
	var car_at := car.global_position
	var mug_at := mug.global_position
	if not main.save_now() or not FileAccess.file_exists(TEST_SAVE):
		_fail("Saving should write the save file")
		return

	# A brand new launcher, loading that save.
	car.try_exit()
	main.queue_free()
	await _frames(3)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.library_path = TEST_LIBRARY
	_main.settings_path = TEST_SETTINGS
	_main.save_path = TEST_SAVE
	_main.planner_path = TEST_PLANNER
	_main.show_main_menu = false
	_main.cover_cache_dir = TEST_COVERS
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"
	_main.scan_on_startup = false
	_main.desktop_folder = TEST_DESKTOP
	root.add_child(_main)
	_main.game_monitor.auto_poll = false
	_player = _main.get_node("Player")
	await _frames(5)
	var loaded: Node = _main
	if absf(loaded.day_night.hour - 21.25) > 0.05:
		_fail("The time of day should come back (%.2f)" % loaded.day_night.hour)
	if not loaded.game_room.door.is_open or not loaded.game_room.front_door.is_open:
		_fail("Open doors should still be open")
	if not loaded.get_node("Bedroom/Dresser/Drawer1").is_open:
		_fail("The open drawer should still be open")
	var curtains_back: Array = loaded.game_room.curtains.map(func(c: Curtains) -> bool: return c.is_open)
	if curtains_back != [true, false, true]:
		_fail("The game room's curtains should be as they were left (%s)" % str(curtains_back))
	if loaded.game_room.light_switch.is_on or loaded.tv.is_on or not loaded.bedroom.radio.is_on:
		_fail("Lights, TV and radio should be as they were left")
	if loaded.get_node("Bedroom/Mug").global_position.distance_to(mug_at) > 0.3:
		_fail("The mug should be where it was left (%s vs %s)" % [loaded.get_node("Bedroom/Mug").global_position, mug_at])
	if absf(loaded.find_child("Jerrycan", true, false).litres - 4.0) > 0.01:
		_fail("The jerrycan should hold what it held")
	var loaded_car: Car = loaded.car
	if loaded_car.global_position.distance_to(car_at) > 1.0 or absf(loaded_car.fuel - 12.5) > 0.5 or not loaded_car.headlights_on:
		_fail("The car should be where it was parked, with its fuel and lights (at %s, %.1f l)" % [loaded_car.global_position, loaded_car.fuel])
	if loaded_car.cargo.size() != 1 or loaded_car.cargo[0].name != "Book":
		_fail("The book should still be on the car's seat")
	if _player.driving != null or not loaded.is_indoors(_player.global_position):
		_fail("You saved out on the island, so you should wake up in your room")
	var island_placed: Node3D = loaded.planets.placed(Planets.ISLAND)
	var loaded_inv: Inventory = _player.inventory
	var tomatoes: Variant = loaded_inv.get_slot(2)
	if tomatoes == null or tomatoes["id"] != "tomato" or tomatoes["count"] != 5 or _player.selected != 2:
		_fail("The backpack should come back as it was (slot 3: %s)" % str(tomatoes))
	var pad_slot: Variant = loaded_inv.get_slot(4)
	if pad_slot == null or pad_slot.get("node") != loaded.find_child("Gamepad", true, false) or pad_slot["node"].visible:
		_fail("The pocketed gamepad should still be in the backpack, out of sight")
	var found_planter: Node = null
	for node in island_placed.get_children():
		if node.get("item_id") == "planter":
			found_planter = node
	if found_planter == null or found_planter.crop != "lettuce" or absf(found_planter.growth - 0.5) > 0.01 \
			or found_planter.global_position.distance_to(Vector3(-8.0, 0.0, 13.0)) > 1.0:
		_fail("The planter should still be on the lawn with its lettuce half grown")
	var crate_still := false
	for node in island_placed.get_children():
		crate_still = crate_still or node.get("title") == "Starter crate"
	if not crate_still:
		_fail("The (emptied) starter crate should still be in the garage")
	if absf(loaded_car.condition - 0.4) > 0.01 or loaded_car.boot.count_of("repair_kit") != 2:
		_fail("The car's condition and boot should come back")
	await _frames(5)  # shells and gems are placed a couple of physics frames in
	if loaded.weather.kind != "windy" or not loaded.collectibles.taken.has(5) or loaded.post.day != 4 or not loaded.goals.is_done("photo"):
		_fail("Weather, found shells, the post and goals should come back (%s, %s, %d, %s)" % [loaded.weather.kind, loaded.collectibles.taken.has(5), loaded.post.day, loaded.goals.is_done("photo")])
	var wall_back := false
	for node in island_placed.get_children():
		wall_back = wall_back or node.get("item_id") == "s_wall_stone"
	var plant_back: Node = null
	for node in loaded_car.get_children():
		if node is Placeable:
			plant_back = node
	if not wall_back or plant_back == null or plant_back.position.distance_to(Vector3(0.25, 0.77, -0.5)) > 0.01:
		_fail("A stone wall and the plant on the car's rack should come back (wall %s, plant %s)" % [wall_back, plant_back])
	if loaded.collectibles.ready_to_play and loaded.collectibles._pieces[5].visible:
		_fail("A shell you found shouldn't be back in the world")

	# A broken save is ignored, with a message.
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	var broken := SaveGame.new(TEST_SAVE)
	if broken.load_into(loaded) or broken.last_error.is_empty():
		_fail("A broken save should be refused with a message")

	# Start over forgets the save.
	loaded.save_now()
	loaded.reset_world(false)
	if FileAccess.file_exists(TEST_SAVE):
		_fail("Start over should delete the save")
	if loaded.bedroom.radio.is_on:
		loaded.bedroom.radio.use(_player)  # stop the music before the test quits
