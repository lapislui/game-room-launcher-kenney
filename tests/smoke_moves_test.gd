extends "res://tests/smoke_base.gd"
## The inventory, how you move, sleeping, the map, tidying up, your body, weather, wildlife and goals.
##   godot --headless --fixed-fps 60 --path . --script res://tests/smoke_moves_test.gd


func _checks() -> void:
	await _main.planets.go(Planets.ISLAND)
	await _frames(30)
	await _check_inventory()
	await _check_moves_sleep_and_map()
	await _main.planets.go(Planets.MOON, true)
	await _check_dream_tidy()
	await _main.planets.go(Planets.ISLAND)
	await _check_more_moves()
	await _main.planets.go(Planets.ISLAND)
	await _check_life()  # after the inventory: it looks at the goals done there


## Inventory: the starter crate, stacking and moving, pocketing a real object,
## placing a planter and growing tomatoes, solar power, filling the watering
## can, dropping and picking up goods, a full backpack, the free stalls, the
## car's boot and repair kit, the lantern, and the hotbar.
func _check_inventory() -> void:
	var main: Node = _main
	var inv: Inventory = _player.inventory
	inv.clear()
	_player.select(0)
	var crate: Node = null
	for node in main.placed_root.get_children():
		if node.get("title") == "Starter crate":
			crate = node
	if crate == null or crate.contents.count_of("planter") != 2 or crate.contents.count_of("watering_can") != 1:
		_fail("There should be a starter crate in the garage with planters and a watering can")
		return
	if not String(crate.info()).contains("Open"):
		_fail("The crate's prompt should offer to open it, says '%s'" % crate.info())
	_player.open_container(crate.contents, crate.title)
	var ui: InventoryUI = main.inventory_ui
	if not ui.is_open() or not _player.input_locked:
		_fail("Opening the crate should show the backpack window and lock the controls")
	for i in crate.contents.size():
		InventoryUI.quick_move(crate.contents, i, inv)
	ui.close()
	if ui.is_open() or _player.input_locked:
		_fail("Closing the window should give the controls back")
	if inv.count_of("planter") != 2 or inv.count_of("seeds_tomato") != 6 or inv.count_of("lantern") != 1:
		_fail("Shift+click should move everything from the crate into the backpack")
	if crate.pick_up_blocker() != "":
		_fail("An empty crate can be picked up")

	var slot := _slot_of(inv, "seeds_tomato")
	var before: int = inv.count_of("seeds_tomato")
	if inv.add("seeds_tomato", 30) != 0 or inv.count_of("seeds_tomato") != before + 30:
		_fail("Seeds should stack (up to 32) and spill into another slot")
	Inventory.move(inv, slot, inv, 26)
	if inv.get_slot(26) == null or inv.get_slot(26)["id"] != "seeds_tomato":
		_fail("Dragging a slot onto an empty one should move it")

	var mug: Pickable = main.get_node("Bedroom/Mug")
	_player.pocket(mug)
	var mug_slot := _object_slot(inv, mug)
	if mug_slot < 0 or mug.visible or mug.collision_layer != 0:
		_fail("Tap E should put the mug in the backpack (hidden, out of physics)")
		return
	Inventory.move(inv, mug_slot, inv, 8)
	_player.select(8)
	await _frames(10)
	if _player.held != mug or not mug.visible:
		_fail("Selecting the mug's slot should bring it out into your hands")
	_player.select(0)
	if _player.held != null or mug.visible or _object_slot(inv, mug) != 8:
		_fail("Switching away should put the mug back in its slot")
	_player.select(8)
	await _frames(5)
	_player.drop_held()
	if inv.get_slot(8) != null or not mug.visible:
		_fail("Dropping the mug should take it out of the backpack")
	_player.select(0)

	main.day_night.paused = true
	main.day_night.set_hour(12.0)
	var spot := Vector3(-6.0, 0.0, 12.0)
	_player.global_position = spot + Vector3(0, 0.05, 0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	_player.head.rotation.x = -0.9
	Inventory.move(inv, _slot_of(inv, "planter"), inv, 0)
	_player.select(0)
	await _frames(20)
	if main.build_mode.ghost == null or not main.build_mode.valid:
		_fail("Holding a planter and looking at the lawn should show a green placing ghost")
		return
	if not _player.current_prompt().contains("Place planter box"):
		_fail("The prompt while placing says '%s'" % _player.current_prompt())
	var count_before: int = main.placed_root.get_child_count()
	_player.on_action(_key(KEY_T))
	await _frames(2)
	var planter: Node = main.placed_root.get_child(main.placed_root.get_child_count() - 1)
	if main.placed_root.get_child_count() != count_before + 1 or planter.get("item_id") != "planter" or inv.count_of("planter") != 1:
		_fail("T should put the planter down and take one from the stack")
		return
	if planter.global_position.distance_to(spot) > 3.0 or absf(planter.global_position.y - main.world.island.height_at(planter.global_position.x, planter.global_position.z)) > 0.15:
		_fail("The planter should sit on the ground in front of you (at %s)" % planter.global_position)
	if (planter.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).layers != DayNight.OUTSIDE:
		_fail("Things put down outside should be on the outside render layer")

	Inventory.move(inv, _slot_of(inv, "seeds_tomato"), inv, 1)
	_player.select(1)
	_player.global_position = planter.global_position + Vector3(0, 0.05, 1.3)
	_player.head.rotation.x = -0.85
	await _frames(10)
	if _player.focused != planter:
		_fail("Looking at the planter should focus it (focused=%s)" % str(_player.focused))
		return
	if not _player.current_prompt().contains("LMB]  Use tomato seeds"):
		_fail("The prompt with seeds at an empty planter says '%s'" % _player.current_prompt())
	var seeds_before: int = inv.count_of("seeds_tomato")
	_player.use_equipped()
	if planter.crop != "tomato" or inv.count_of("seeds_tomato") != seeds_before - 1:
		_fail("LMB with seeds should sow the planter and use a seed")
	planter.grow(4.0)
	if planter.growth > 0.0:
		_fail("A dry planter shouldn't grow")
	Inventory.move(inv, _slot_of(inv, "watering_can"), inv, 2)
	_player.select(2)
	var water_before := float(_player.selected_data().get("water", 0.0))
	_player.use_equipped()
	if planter.water_hours <= 0.0 or float(_player.selected_data().get("water", 0.0)) >= water_before:
		_fail("Watering should wet the planter and use the can's water")
	planter.grow(4.0)
	if planter.growth <= 0.0 or planter.is_ripe():
		_fail("A watered planter should grow, but not ripen in 4 hours (%.2f)" % planter.growth)
	planter.water_hours = planter.WATER_HOURS
	planter.grow(planter.GROW_HOURS)
	if not planter.is_ripe() or not String(planter.info()).contains("Harvest"):
		_fail("Kept watered, the tomatoes should ripen (%.2f)" % planter.growth)
	if planter.pick_up_blocker().is_empty():
		_fail("A planter with a crop shouldn't be picked up")
	planter.use(_player)
	if inv.count_of("tomato") != 3 or planter.crop != "":
		_fail("Harvesting should give 3 tomatoes and empty the planter")
	Inventory.move(inv, _slot_of(inv, "tomato"), inv, 3)
	_player.select(3)
	_player.use_equipped()
	if inv.count_of("tomato") != 2:
		_fail("LMB with a tomato should eat one")
	_player.pick_up_placed(planter)
	await _frames(2)
	if is_instance_valid(planter) or inv.count_of("planter") != 2:
		_fail("Hold E on a planter should put it back in the backpack")

	var battery := Placeable.create("battery")
	var panel := Placeable.create("solar_panel")
	var lamp := Placeable.create("solar_lamp")
	var power: Array[Node3D] = [battery, panel, lamp]
	for k in 3:
		main.placed_root.add_child(power[k])
		power[k].global_position = Vector3(-14.0 + k * 2.0, main.world.island.height_at(-14.0 + k * 2.0, 4.0), 4.0)
	main.item_systems.tick(10.0)
	if battery.charge < 5.0 or panel.output <= 0.5:
		_fail("A solar panel in the midday sun should charge the battery bank (%.1f)" % battery.charge)
	if lamp.lit:
		_fail("The garden lamp should be off by day")
	main.day_night.set_hour(23.0)
	var charge_before: float = battery.charge
	main.item_systems.tick(5.0)
	if not lamp.lit or battery.charge >= charge_before:
		_fail("At night the lamp should light from the battery bank")
	if panel.output > 0.01:
		_fail("No sun at night: the panel should give nothing")
	battery.charge = 0.0
	main.item_systems.tick(1.0)
	if lamp.lit:
		_fail("A flat battery bank can't keep the lamp lit")
	for p in power:
		p.free()

	_player.select(2)
	_player.selected_data()["water"] = 0.0
	var barrel := Placeable.create("rain_barrel")
	main.placed_root.add_child(barrel)
	barrel.use_tool("watering_can", _player)
	if float(_player.selected_data()["water"]) <= 0.0:
		_fail("The rain barrel should fill the watering can")
	barrel.free()
	_player.selected_data()["water"] = 0.0
	var tap: Node = main.world.find_child("GardenTap", true, false)
	if tap == null or not tap.use_tool("watering_can", _player) or float(_player.selected_data()["water"]) < WateringCan.CAPACITY:
		_fail("The garden tap should fill the watering can")

	_player.select(3)
	_player.drop_selected()
	await _frames(5)
	var pickup: ItemPickup = null
	for node in main.drops_root.get_children():
		if node is ItemPickup and node.item_id == "tomato":
			pickup = node
	if pickup == null or inv.count_of("tomato") != 1:
		_fail("Q should drop a tomato on the ground")
	else:
		_player.pocket(pickup)
		await _frames(2)
		if inv.count_of("tomato") != 2 or is_instance_valid(pickup):
			_fail("Tap E on a dropped tomato should pocket it")

	var spare := Inventory.new(inv.size())
	for i in inv.size():
		Inventory.move(inv, i, spare, i)
	for i in inv.size():
		inv.set_slot(i, {"id": "lettuce", "count": 64, "data": {}})
	var drops_before: int = main.drops_root.get_child_count()
	var left: int = _player.give("tomato", 2)
	if left != 2 or main.drops_root.get_child_count() != drops_before + 1:
		_fail("Goods that don't fit should drop at your feet")
	var duck: Pickable = main.find_child("RubberDuck", true, false)
	if duck:
		_player.pocket(duck)
		if _player.held != duck:
			_fail("With a full backpack, tap E should carry the thing instead")
		_player.drop_held()
	for i in inv.size():
		inv.set_slot(i, spare.get_slot(i))

	var samples: Array[Node] = main.world.find_children("*", "SupplySample", true, false)
	if samples.size() < 10:
		_fail("The town should have supply stalls with free things (found %d)" % samples.size())
	for sample: Node in samples:
		if sample.item_id == "solar_panel":
			sample.use(_player)
	if inv.count_of("solar_panel") != 3:
		_fail("Taking a solar panel from the stall should add one (have %d)" % inv.count_of("solar_panel"))

	var car: Car = main.car
	InventoryUI.quick_move(inv, _slot_of(inv, "lantern"), car.boot)
	if car.boot.count_of("lantern") != 1 or inv.count_of("lantern") != 0:
		_fail("Shift+click should move the lantern into the car boot")
	car.damage(0.7)
	if car.condition > 0.31:
		_fail("Damage should lower the car's condition")
	Inventory.move(inv, _slot_of(inv, "repair_kit"), inv, 4)
	_player.select(4)
	if not car.accepts_tool("repair_kit") or not car.use_tool("repair_kit", _player) or car.condition < 0.79 or inv.count_of("repair_kit") != 1:
		_fail("The repair kit should fix half the car's damage and get used up (%.2f)" % car.condition)

	InventoryUI.quick_move(car.boot, _slot_of(car.boot, "lantern"), inv)
	Inventory.move(inv, _slot_of(inv, "lantern"), inv, 5)
	_player.select(5)
	await _frames(2)
	if not _player.is_lantern_lit():
		_fail("Holding the lantern should light it")
	_player.select(6)
	await _frames(2)
	if _player.is_lantern_lit():
		_fail("Putting the lantern away should put it out")

	var view: Panel = ui._hotbar[5]
	if (view.get_node("Icon") as TextureRect).texture == null:
		_fail("The hotbar slot with the lantern should show its icon")
	main.day_night.set_hour(17.0)


func _slot_of(inv: Inventory, id: String) -> int:
	for i in inv.size():
		var s: Variant = inv.get_slot(i)
		if s != null and s["id"] == id:
			return i
	return -1


func _object_slot(inv: Inventory, node: Node) -> int:
	for i in inv.size():
		var s: Variant = inv.get_slot(i)
		if s != null and s.get("node") == node:
			return i
	return -1


## Crouching (and staying down under something low), swimming in the sea and
## diving under it, the paraglider, sleeping till morning, controller button
## names and bindings, the backpack window with a controller, and the map.
func _check_moves_sleep_and_map() -> void:
	var main: Node = _main
	_player.stand_up()
	_player.input_locked = false
	main.day_night.paused = true

	# Crouch on the lawn, then under a low shelf you can't stand up under.
	_player.global_position = Vector3(-6.0, 0.05, 12.0)
	_player.velocity = Vector3.ZERO
	_player._crouch_toggled = true
	await _frames(40)
	var capsule := _player._body_shape.shape as CapsuleShape3D
	if not _player.crouching or absf(capsule.height - _player.CROUCH_HEIGHT) > 0.01:
		_fail("C should crouch (body %.2f m)" % capsule.height)
	if absf(_player.camera.global_position.y - _player.global_position.y - _player.CROUCH_EYE) > 0.05:
		_fail("Crouching should lower your eyes to %.2f m" % _player.CROUCH_EYE)
	var low := StaticBody3D.new()
	low.add_child(Build.box_shape(Vector3(2, 0.2, 2)))
	main.add_child(low)
	low.global_position = _player.global_position + Vector3(0, 1.45, 0)
	await _frames(3)
	_player._crouch_toggled = false
	await _frames(5)
	if not _player.crouching:
		_fail("You shouldn't stand up into something low over your head")
	low.free()
	_player._crouch_toggled = false
	await _frames(40)
	if _player.crouching or absf(capsule.height - _player.BODY_HEIGHT) > 0.01:
		_fail("With headroom again you should stand back up")

	# Swimming: deep water off the south coast.
	var isl: Island = main.world.island
	var sea := Vector3(40.0, 0.0, 10.0 + Island.RADIUS + 30.0)
	if isl.height_at(sea.x, sea.z) > Island.SEA_LEVEL - 4.0:
		_fail("Test spot should be deep sea (%.1f)" % isl.height_at(sea.x, sea.z))
	_player.global_position = Vector3(sea.x, Island.SEA_LEVEL - 1.4, sea.z)
	_player.velocity = Vector3.ZERO
	await _seconds(2.5)
	var feet: float = _player.global_position.y
	if not _player.swimming or absf(feet - (Island.SEA_LEVEL - _player.SWIM_FLOAT)) > 0.35:
		_fail("In deep water you should float at the surface (feet %.2f, swimming %s)" % [feet, _player.swimming])
	if _player.is_underwater():
		_fail("Floating, your eyes should be above the water")
	_player._crouch_toggled = true  # crouch dives
	await _seconds(1.2)
	if not _player.is_underwater() or _player.global_position.y > feet - 1.0:
		_fail("Crouch should dive under the water")
	await _frames(2)
	if not main._underwater.visible:
		_fail("Under the water the screen should turn blue-green")
	_player._crouch_toggled = false
	await _seconds(3.0)
	if _player.is_underwater() or main._underwater.visible:
		_fail("Let go and you should float back up")

	# The paraglider: jump in mid-air with it in the backpack.
	var inv: Inventory = _player.inventory
	if inv.count_of("paraglider") == 0:
		inv.add("paraglider", 1)
	var hill := Vector2(-6.0, 12.0)
	var ground := isl.height_at(hill.x, hill.y)
	_player.global_position = Vector3(hill.x, ground + 14.0, hill.y)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	await _frames(20)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(2)
	if not _player.gliding or not _player._glider.visible:
		_fail("Jumping in mid-air with a paraglider should open it")
	else:
		await _seconds(1.5)
		var flat := Vector2(_player.velocity.x, _player.velocity.z).length()
		if _player.velocity.y < -2.4 or flat < _player.GLIDE_SPEED - 1.5:
			_fail("Gliding should sink slowly and fly forward (down %.1f, forward %.1f m/s)" % [-_player.velocity.y, flat])
		var waited := 0.0
		while _player.gliding and waited < 12.0:
			await _seconds(0.5)
			waited += 0.5
		if _player.gliding or _player._glider.visible:
			_fail("Landing should fold the paraglider away")
	var spare_glider := inv.count_of("paraglider")
	for i in inv.size():
		var s: Variant = inv.get_slot(i)
		if s != null and s["id"] == "paraglider":
			inv.set_slot(i, null)
	if _player.can_glide():
		_fail("Without a paraglider you can't glide")
	inv.add("paraglider", maxi(1, spare_glider))

	# Sleep: refused by day, otherwise the night passes, the garden grows, the game saves.
	main.day_night.set_hour(12.0)
	main._toast_label.text = ""
	await main.planets.go(Planets.MOON, true)  # your bed's at home
	await main.sleep_till_morning()
	if absf(main.day_night.hour - 12.0) > 0.01 or not String(main._toast_label.text).contains("not tired"):
		_fail("Sleeping at noon should be refused")
	var bed: Node = main.bedroom.bed
	bed.use(_player)
	if not _player.is_on_bed() or not _player.current_prompt().contains("Sleep till morning"):
		_fail("On the bed the prompt should offer to sleep")
	var planter := Placeable.create("planter")
	main.planets.placed(Planets.ISLAND).add_child(planter)  # it grows while you're away
	planter.global_position = Vector3(-12.0, 0.0, 10.0)
	planter.set_state({"crop": "lettuce", "growth": 0.0, "water_hours": 6.0})
	var turbine := Placeable.create("wind_turbine")
	var battery := Placeable.create("battery")
	for p: Node3D in [turbine, battery]:
		main.placed_root.add_child(p)
	turbine.global_position = Vector3(-16.0, isl.height_at(-16.0, 6.0), 6.0)
	battery.global_position = Vector3(-14.0, isl.height_at(-14.0, 6.0), 6.0)
	main.day_night.set_hour(22.0)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	await main.sleep_till_morning()
	if absf(main.day_night.hour - main.WAKE_HOUR) > 0.01:
		_fail("You should wake at 7:00 (it's %.2f)" % main.day_night.hour)
	if absf(planter.growth - 6.0 / planter.GROW_HOURS) > 0.02:
		_fail("Watered lettuce should grow for the 6 hours of water overnight (%.2f)" % planter.growth)
	if battery.charge < 5.0:
		_fail("The wind turbine should charge the battery bank overnight (%.1f)" % battery.charge)
	if not FileAccess.file_exists(TEST_SAVE) or not String(main._toast_label.text).contains("Good morning"):
		_fail("Waking up should save and say good morning")
	if _player.input_locked or main._fade.color.a > 0.01:
		_fail("After waking the screen should be clear and the controls back")
	_player.stand_up()
	for p: Node in [planter, turbine, battery]:
		p.free()

	# Controller button names and bindings.
	if Glyphs.style_for("PS5 Controller") != Glyphs.PLAYSTATION or Glyphs.style_for("DualSense Wireless Controller") != Glyphs.PLAYSTATION \
			or Glyphs.style_for("Xbox Series X Controller") != Glyphs.XBOX or Glyphs.style_for("USB Gamepad") != Glyphs.GENERIC:
		_fail("Controllers should be told apart by name")
	main.set_input_style(Glyphs.XBOX)
	if Glyphs.translate("[E]  Open      [Hold E]  Pick up") != "[X]  Open      [Hold X]  Pick up" or not main._hint_label.text.contains("RT use"):
		_fail("With an Xbox pad prompts should show its buttons (%s)" % Glyphs.translate("[E]  Open      [Hold E]  Pick up"))
	main.set_input_style(Glyphs.PLAYSTATION)
	if Glyphs.translate("[LMB]  Place      [Tab]  Boot") != "[R2]  Place      [Triangle]  Boot":
		_fail("With a PlayStation pad prompts should show its buttons")
	main.set_input_style(Glyphs.GENERIC)
	if Glyphs.translate("[E]  Use") != "[X]  Use":
		_fail("A generic pad should use the standard layout's names")
	main.set_input_style(Glyphs.KEYBOARD)
	for action in ["jump", "interact", "inventory", "throw", "move_forward", "look_left", "hotbar_next", "menu", "map", "car_throttle"]:
		if not main._has_pad_event(action):
			_fail("'%s' should have a controller binding" % action)
	_player.input_locked = true
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_LEFT_SHOULDER
	press.pressed = true
	Input.parse_input_event(press)
	await process_frame
	await process_frame
	if not Glyphs.is_pad():
		_fail("Pressing a controller button should switch prompts to the controller")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SHIFT
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	if Glyphs.is_pad():
		_fail("Touching the keyboard should switch prompts back")
	_player.input_locked = false
	var yaw_before: float = _player.rotation.y
	Input.action_press("look_right", 1.0)
	await _frames(15)
	Input.action_release("look_right")
	if _player.rotation.y >= yaw_before - 0.2:
		_fail("The right stick should turn you (%.2f -> %.2f)" % [yaw_before, _player.rotation.y])

	# The backpack window with a controller: highlight, pick up, put down.
	var ui: InventoryUI = main.inventory_ui
	inv.set_slot(9, {"id": "tomato", "count": 1, "data": {}})
	inv.set_slot(10, null)
	ui.open(null, "")
	await process_frame
	ui.pad_accept()
	ui.move_cursor(Vector2.RIGHT)
	ui.pad_accept()
	var moved: Variant = inv.get_slot(10)
	if moved == null or moved["id"] != "tomato" or inv.get_slot(9) != null:
		_fail("A then right then A should move the tomato one slot along")
	ui.close()

	# The map: drawn from the island, a compass heading, the full map on M.
	var hud: MapHUD = main.map_hud
	await main.planets.go(Planets.ISLAND)
	var image := hud.map_texture.get_image()
	var deep := MapHUD.world_to_pixel(Vector2(sea.x, sea.z), image.get_width() - 1)
	var sea_pixel := image.get_pixelv(deep)
	if sea_pixel.b < sea_pixel.r + 0.1:
		_fail("Deep sea should be blue on the map (%s)" % sea_pixel)
	var home_pixel := image.get_pixelv(MapHUD.world_to_pixel(Vector2(0.0, 0.0), image.get_width() - 1))
	if absf(home_pixel.r - 0.42) > 0.02 or absf(home_pixel.g - 0.36) > 0.02:
		_fail("The house should be marked on the map")
	_player.rotation.y = 0.0
	if absf(hud.heading()) > 0.01:
		_fail("Facing -Z should read north on the compass (%.2f)" % hud.heading())
	_player.rotation.y = -PI / 2.0
	if absf(hud.heading() - PI / 2.0) > 0.01:
		_fail("Facing +X should read east (%.2f)" % hud.heading())
	var names := []
	for m: Array in main.map_markers():
		names.append(m[0])
	for wanted in ["Home", "Town", "Fuel", "Market", "Car"]:
		if not names.has(wanted):
			_fail("The map should mark %s" % wanted)
	main.toggle_map()
	if not hud.is_full_map_open() or not _player.input_locked:
		_fail("M should open the full map")
	main.toggle_map()
	if hud.is_full_map_open() or _player.input_locked:
		_fail("M again should close it")
	main.day_night.set_hour(17.0)


## H: everything out of place floats home (the book off the car seat and the
## duck in your hands too); pocketed things stay in the pocket.
func _check_dream_tidy() -> void:
	var main: Node = _main
	_player.stand_up()
	_player.input_locked = false
	var mug: Pickable = main.get_node("Bedroom/Mug")
	var pad: Pickable = main.find_child("Gamepad", true, false)
	var duck: Pickable = main.find_child("RubberDuck", true, false)
	var book: Pickable = main.get_node("Bedroom/Book")
	var can: Pickable = main.find_child("Jerrycan", true, false)
	can.reparent(main.game_room)  # you brought it in from the island
	pad.reparent(main.game_room)  # and the pad, out there since the earlier checks
	var remote: Pickable = main.find_child("TVRemote", true, false)
	for item: Pickable in [mug, pad, can]:
		item.freeze = false
		item.global_position = Vector3(randf_range(-3.0, 3.0), 0.4, randf_range(-3.0, 3.0))
	book.global_position = Vector3(1.0, 0.4, -1.0)
	_player.global_position = Vector3(0, 0.05, 3.0)
	if remote:
		_player.inventory.clear()
		_player.pocket(remote)
	duck.global_position = Vector3(0, 1.0, 2.2)  # within reach
	_player.pick_up(duck)
	await _frames(20)
	var count: int = await main.dream_tidy.run()
	for item: Pickable in [mug, pad, duck, book, can]:
		if not item.is_home():
			_fail("%s should have floated home (%.2f m away)" % [item.name, item.global_position.distance_to(item.home_transform.origin)])
		if item.collision_layer == 0:
			_fail("%s should be solid again once it's home" % item.name)
	if count < 5:
		_fail("At least 5 things should have flown home (%d)" % count)
	if main.planets.of(can) != Planets.ISLAND:
		_fail("The jerrycan belongs in the garage, on the island")
	if _player.held != null:
		_fail("You should let go of the duck so it can fly home")
	if remote and not Inventory.is_stashed(remote):
		_fail("The pocketed remote should stay in your pocket")
	if not String(main._toast_label.text).contains("dream") or main.find_child("DreamHaze", true, false).visible:
		_fail("Afterwards the haze should lift with a 'like a dream' message")
	await main.dream_tidy.run()
	if not String(main._toast_label.text).contains("already"):
		_fail("With nothing out of place it should say so")
	if remote:
		_player.inventory.clear()
		Inventory.unstash(remote, remote.home_transform.origin)
		remote.return_home(0.0)


## Crawling (through the hollow log), sprint-sliding, vaulting the fence,
## climbing onto a ledge, the garage ladder up and down, leaning, head bob and
## the landing dip, and which surface each footstep lands on.
func _check_more_moves() -> void:
	var main: Node = _main
	_player.stand_up()
	_player.input_locked = false
	_player._crouch_toggled = false
	_player._crawl_toggled = false
	var isl: Island = main.world.island

	# Stand -> crouch -> crawl -> stand.
	_player.global_position = Vector3(-6.0, 0.05, 12.0)
	_player.velocity = Vector3.ZERO
	await _frames(10)
	var capsule := _player._body_shape.shape as CapsuleShape3D
	_player.cycle_stance()
	await _frames(30)
	if not _player.crouching or _player.crawling:
		_fail("C once should crouch")
	_player.cycle_stance()
	await _frames(40)
	if not _player.crawling or absf(capsule.height - _player.CRAWL_HEIGHT) > 0.01 or absf(_player.head.position.y - _player.CRAWL_EYE) > 0.05:
		_fail("C twice should crawl (body %.2f, eyes %.2f)" % [capsule.height, _player.head.position.y])
	_player.cycle_stance()
	await _frames(40)
	if _player.crouching or _player.crawling or absf(capsule.height - _player.BODY_HEIGHT) > 0.01:
		_fail("C a third time should stand you up")

	# The hollow log: too low to crouch through, fine crawling.
	var log_body: Node3D = main.find_child("HollowLog", true, false)
	if log_body == null:
		_fail("There should be a hollow log in the yard")
		return
	var entry := log_body.global_position + Vector3(2.7, 0, 0)
	_player.global_position = Vector3(entry.x, isl.height_at(entry.x, entry.z) + 0.05, entry.z)
	_player.rotation.y = PI / 2.0  # facing -X, into the log
	_player.head.rotation.x = 0.0
	_player.cycle_stance()
	await _frames(20)
	Input.action_press("move_forward")
	await _seconds(2.0)
	Input.action_release("move_forward")
	if _player.global_position.x < log_body.global_position.x + 1.2:
		_fail("Crouching shouldn't fit through the log (got to x %.2f)" % _player.global_position.x)
	_player.cycle_stance()
	await _frames(30)
	Input.action_press("move_forward")
	await _seconds(5.5)
	Input.action_release("move_forward")
	if _player.global_position.x > log_body.global_position.x - 1.7:
		_fail("Crawling should get you through the log (x %.2f, log ends at %.2f)" % [_player.global_position.x, log_body.global_position.x - 1.6])
	_player.cycle_stance()
	await _frames(40)
	if _player.crawling or _player.crouching:
		_fail("Out of the log you should be able to stand")

	# Sprint, then crouch: a slide.
	_player.global_position = Vector3(-2.0, isl.height_at(-2.0, 16.0) + 0.05, 16.0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = -PI / 2.0  # facing +X, along the front yard
	await _frames(5)
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await _seconds(1.0)
	if not _player.can_slide():
		_fail("Sprinting should let you slide (speed %.1f)" % Vector2(_player.velocity.x, _player.velocity.z).length())
	_player.cycle_stance()
	await _frames(3)
	var slide_speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	if not _player.sliding or slide_speed < _player.SPRINT_SPEED or not _player.crouching:
		_fail("Crouching mid-sprint should slide, fast and low (%.1f m/s)" % slide_speed)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _seconds(_player.SLIDE_TIME + 0.4)
	if _player.sliding or _player.crouching:
		_fail("The slide should end, and you stand back up")

	# Vault the west fence.
	var fence_x: float = HouseExterior.FENCE.position.x
	_player.global_position = Vector3(fence_x + 1.0, isl.height_at(fence_x + 1.0, 10.0) + 0.05, 10.0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = PI / 2.0  # facing -X, the fence
	await _frames(20)
	var ledge: Dictionary = _player.find_ledge()
	if ledge.get("kind", "") != "vault":
		_fail("The fence should be vaultable (%s)" % str(ledge))
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _seconds(1.0)
	if _player.global_position.x > fence_x - 0.3 or _player.traversing:
		_fail("Space at the fence should vault over it (x %.2f)" % _player.global_position.x)

	# Climb onto a chest-high block.
	var block := StaticBody3D.new()
	block.add_child(Build.box_shape(Vector3(2.0, 1.4, 2.0)))
	main.add_child(block)
	var ground := isl.height_at(8.0, 12.0)
	block.global_position = Vector3(8.0, ground + 0.7, 12.0)
	_player.global_position = Vector3(8.0, ground + 0.05, 13.5)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0  # facing -Z, the block
	await _frames(20)
	if _player.find_ledge().get("kind", "") != "mantle":
		_fail("A 1.4 m block should be climbable (%s)" % str(_player.find_ledge()))
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _seconds(1.2)
	if absf(_player.global_position.y - (ground + 1.4)) > 0.15:
		_fail("Space at the block should climb up onto it (feet %.2f, top %.2f)" % [_player.global_position.y, ground + 1.4])
	block.free()
	await _seconds(0.8)

	# The ladder up the garage: on, up, off onto the roof; then back down.
	var ladder: Ladder = main.find_child("Ladder", true, false)
	if ladder == null:
		_fail("The garage should have a ladder")
		return
	_player.global_position = ladder.climb_point(0.05)
	await _frames(10)
	ladder.use(_player)
	if _player.climbing != ladder:
		_fail("E on the ladder should start climbing")
	Input.action_press("move_forward")
	await _seconds(2.5)
	Input.action_release("move_forward")
	await _seconds(0.8)
	var roof_y: float = ladder.top_exit().y
	if _player.climbing or absf(_player.global_position.y - roof_y) > 0.2:
		_fail("Climbing to the top should put you on the garage roof (feet %.2f, roof %.2f)" % [_player.global_position.y, roof_y])
	if _player.surface_under() != "stone":
		_fail("The garage roof should sound like stone, not '%s'" % _player.surface_under())
	ladder.use(_player)
	if _player.climbing != ladder or absf(_player.global_position.y - ladder.top_y()) > 0.05:
		_fail("Getting on the ladder from the roof should start at the top")
	Input.action_press("move_back")
	await _seconds(2.5)
	Input.action_release("move_back")
	await _seconds(0.5)
	if _player.climbing or _player.global_position.y > 0.3:
		_fail("Climbing all the way down should step you off at the bottom (feet %.2f)" % _player.global_position.y)

	# Lean: Alt + D peeks right without stepping.
	_player.global_position = Vector3(-6.0, 0.05, 12.0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	await _frames(20)
	var x_before: float = _player.global_position.x
	Input.action_press("lean")
	Input.action_press("move_right")
	await _seconds(0.6)
	if _player.head.position.x < 0.25 or _player.head.rotation.z > -0.08 or absf(_player.global_position.x - x_before) > 0.1:
		_fail("Alt+D should lean right (head %.2f, tilt %.2f, moved %.2f)" % [_player.head.position.x, _player.head.rotation.z, _player.global_position.x - x_before])
	Input.action_release("move_right")
	Input.action_release("lean")
	await _seconds(0.6)
	if absf(_player.head.position.x) > 0.02:
		_fail("Letting go of Alt should straighten up")

	# Head bob while walking, none with it turned off; the dip on landing.
	_player.head_bob = true
	var low := 1.0
	var high := -1.0
	Input.action_press("move_back")
	for i in 60:
		await physics_frame
		low = minf(low, _player.camera.position.y)
		high = maxf(high, _player.camera.position.y)
	if high - low < 0.02:
		_fail("Walking should bob your head (%.3f)" % (high - low))
	_player.head_bob = false
	await _seconds(0.8)
	Input.action_release("move_back")
	if _player.camera.position.length() > 0.005:
		_fail("With head bob off the view should stay steady (%.3f)" % _player.camera.position.length())
	_player.head_bob = true
	var drop := Vector3(-6.0, 0.0, 12.0)
	_player.global_position = Vector3(drop.x, isl.height_at(drop.x, drop.z) + 4.0, drop.z)
	_player.velocity = Vector3.ZERO
	var dip := 0.0
	for i in 90:
		await physics_frame
		dip = maxf(dip, _player._dip)
	if dip < 0.05:
		_fail("Landing from a height should dip your view (%.3f)" % dip)

	# What footsteps sound like where.
	var beach := Vector3.ZERO
	var shallows := Vector3.ZERO
	for k in 200:
		var z := 10.0 + Island.RADIUS - 40.0 + k * 0.5
		var h := isl.height_at(40.0, z)
		if beach == Vector3.ZERO and h > Island.SEA_LEVEL + 0.2 and h < Island.SEA_LEVEL + 1.0:
			beach = Vector3(40.0, h, z)
		if shallows == Vector3.ZERO and h < Island.SEA_LEVEL - 0.15 and h > Island.SEA_LEVEL - 0.7:
			shallows = Vector3(40.0, h, z)
	var spots := {
		"grass": Vector3(-6.0, isl.height_at(-6.0, 12.0), 12.0),
		"road": Vector3(45.0, isl.height_at(45.0, 27.5), 27.5),
		"wood": Vector3(0.0, 0.0, 0.5),  # on the moon: checked after the rest
		"stone": Vector3(HouseExterior.GARAGE.position.x + 0.8, 0.0, HouseExterior.GARAGE.position.y + 1.5),
		"sand": beach,
		"water": shallows,
	}
	for surface: String in ["grass", "road", "stone", "sand", "water", "wood"]:
		if surface == "wood":
			await main.planets.go(Planets.MOON, true)
		var at: Vector3 = spots[surface]
		if at == Vector3.ZERO:
			_fail("Couldn't find a %s spot to test" % surface)
			continue
		_player.global_position = at + Vector3(0, 0.03, 0)
		_player.velocity = Vector3.ZERO
		await physics_frame
		var heard: String = _player.surface_under()
		if heard != surface:
			_fail("Footsteps at %s should sound like %s, not '%s'" % [at, surface, heard])
	for sound in ["step_grass", "step_sand", "step_road", "step_stone", "step_wood", "step_water", "step_metal"]:
		if Sfx.stream(sound) == null or Sfx.stream(sound).data.size() < 100:
			_fail("Missing footstep sound %s" % sound)
	_player.global_position = Vector3(0, 0.05, 2.0)
	_player.velocity = Vector3.ZERO
	await _frames(10)


## Your modelled body picks the right animation for each move, and wears the
## right clothes.
func _check_hero(look: CharacterLook) -> void:
	var hero := look as HeroLook
	if hero == null:
		_fail("Your body should be the hero model, not the built-in one")
		return
	for power in PowerBook.LIST:
		var costume := str(power.get("costume", ""))
		_player.powers.set_current(power["id"])
		if hero.outfit == null or hero.outfit.name != ("you" if costume.is_empty() else costume) or hero.outfit.parts.is_empty():
			_fail("%s: wrong clothes (%s)" % [power["id"], hero.outfit.name if hero.outfit else "none"])
	_player.dress(true, true, false)
	if hero.outfit.name != "you":
		_fail("With costumes off you should keep your own clothes")
	_player.powers.set_current("")
	for on: bool in [false, true]:
		_player.dress(on, on, true)
		for part in hero.outfit.parts:
			if part.name in ["Glasses", "Headphones"] and part.visible != on:
				_fail("%s should be %s" % [part.name, "on" if on else "off"])
	hero.wear("")
	if not hero._plain.visible or hero.outfit != null:
		_fail("Without an outfit the plain body should show")
	hero.wear("you")
	for want: Array in [["stand", 0.0, "idle"], ["walk", 1.2, "walk"], ["walk", 4.0, "jog"], ["walk", 7.0, "sprint"],
			["crouch", 0.0, "crouch_idle"], ["crouch", 1.5, "crouch_walk"], ["swim", 2.0, "swim"], ["climb", 1.5, "climb"],
			["fly", 12.0, "fly"], ["mantle", 0.0, "mantle"], ["no such pose", 0.0, "idle"]]:
		hero.animate(0.016, want[0], want[1])
		if hero.clip_name() != want[2]:
			_fail("Pose %s at %.1f m/s should play %s, not %s" % [want[0], want[1], want[2], hero.clip_name()])
	for i in 50:
		hero.animate(0.016, "fall", 0.0)
	hero.animate(0.016, "stand", 0.0)
	if hero.clip_name() != "land":
		_fail("Landing from a height should bend the knees (%s)" % hero.clip_name())
	for i in 40:
		hero.animate(0.016, "stand", 0.0)
	if hero.clip_name() != "idle":
		_fail("After landing you should stand again (%s)" % hero.clip_name())


## Your body and third person, zoom and binoculars, photo mode, fishing, goals
## and the journal, shells and gems, the post (packages, letters, new games),
## weather, sound, wildlife, townspeople and the planner with its reminders.
func _check_life() -> void:
	var main: Node = _main
	_player.stand_up()
	_player.input_locked = false
	var isl: Island = main.world.island
	var inv: Inventory = _player.inventory
	main.day_night.paused = true
	main.day_night.set_hour(12.0)
	_player.global_position = Vector3(-6.0, isl.height_at(-6.0, 12.0) + 0.05, 12.0)
	_player.velocity = Vector3.ZERO
	await _frames(10)

	# Body: a shadow in first person, seen in third.
	var look: CharacterLook = _player.body_look
	var mesh := look.find_children("*", "GeometryInstance3D", true, false)[0] as GeometryInstance3D
	if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		_fail("In first person your body should only cast a shadow")
	_player.set_third_person(true)
	await _frames(5)
	if _player.camera.position.z < 1.5 or mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		_fail("V should put the camera behind you with your body showing (camera z %.2f)" % _player.camera.position.z)
	_check_hero(look)
	_player.cycle_stance()
	await _frames(40)
	if look.hips.position.y > 0.7:
		_fail("Crouching should crouch the body too (hips %.2f)" % look.hips.position.y)
	_player.cycle_stance()
	_player.cycle_stance()
	await _frames(40)
	_player.set_third_person(false)
	await _frames(3)
	if _player.camera.position.length() > 0.05:
		_fail("Back in first person the camera should be at your eyes")

	# Zoom: middle mouse 2x, binoculars 5x with their mask.
	inv.add("binoculars", 1)
	Inventory.move(inv, _slot_of(inv, "binoculars"), inv, 7)
	_player.select(7)
	Input.action_press("throw")
	await _frames(30)
	if absf(_player.camera.fov - _player.base_fov / 5.0) > 0.5 or not _player.binocular_view or not main._binocular_overlay.visible:
		_fail("Holding LMB with binoculars should zoom 5x behind the mask (fov %.1f)" % _player.camera.fov)
	Input.action_release("throw")
	_player.select(0)
	Input.action_press("zoom")
	await _frames(30)
	if absf(_player.camera.fov - _player.base_fov / 2.0) > 0.5:
		_fail("Middle mouse should zoom 2x (fov %.1f)" % _player.camera.fov)
	Input.action_release("zoom")
	await _frames(30)
	if absf(_player.camera.fov - _player.base_fov) > 0.5 or main._binocular_overlay.visible:
		_fail("Letting go should zoom back out")

	# Photo mode: pause, free camera, no HUD, take a picture.
	main.open_photo_mode()
	var photo: PhotoMode = main.photo_mode
	if not photo.active or not paused or main.hud.visible or not photo.camera.current:
		_fail("P should pause, hide the HUD and switch to the photo camera")
	var cam_before := photo.camera.global_position
	Input.action_press("move_forward")
	await _seconds(0.4)
	Input.action_release("move_forward")
	if photo.camera.global_position.distance_to(cam_before) < 0.5:
		_fail("The photo camera should fly about while the world is paused")
	var shot: String = await photo.take_photo()
	if not FileAccess.file_exists(shot) or not main.goals.is_done("photo"):
		_fail("Taking a photo should save a PNG (%s)" % shot)
	photo.close()
	if photo.active or paused or not main.hud.visible or not _player.camera.current:
		_fail("Leaving photo mode should unpause and bring the HUD back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(shot))

	# Fishing off the south beach.
	var beach := Vector3.ZERO
	for k in 400:
		var z := 10.0 + Island.RADIUS - 40.0 + k * 0.5
		if isl.height_at(40.0, z) < Island.SEA_LEVEL + 0.4:
			beach = Vector3(40.0, isl.height_at(40.0, z - 2.0), z - 2.0)
			break
	inv.add("fishing_rod", 1)
	Inventory.move(inv, _slot_of(inv, "fishing_rod"), inv, 6)
	_player.select(6)
	_player.global_position = beach + Vector3(0, 0.05, 0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = PI  # facing +Z, out to sea
	_player.head.rotation.x = -0.22
	await _frames(10)
	var fishing: Fishing = main.fishing
	if fishing.water_target() == null:
		_fail("From the beach, looking out to sea, there should be water to cast into")
	_player.use_equipped()
	if fishing.state != "waiting" or not fishing.bobber.visible:
		_fail("LMB with the rod at the sea should cast")
	fishing.bite()
	var fish_before := 0
	for f: String in ItemDB.FISH + ["old_boot"]:
		fish_before += inv.count_of(f)
	_player.use_equipped()
	var fish_after := 0
	for f: String in ItemDB.FISH + ["old_boot"]:
		fish_after += inv.count_of(f)
	if fish_after != fish_before + 1 or fishing.state != "idle":
		_fail("LMB when it bites should land a catch")
	_player.use_equipped()
	fishing.bite()
	fishing._timer = 0.0
	await _frames(3)
	if fishing.state != "waiting" or not String(main._toast_label.text).contains("got away"):
		_fail("Too slow and it should get away")
	fishing.stop("")
	var night_glow := false
	for k in 100:
		if Fishing.pick(false, k / 100.0) == "glowfin":
			_fail("Glowfin shouldn't bite by day")
			break
		night_glow = night_glow or Fishing.pick(true, k / 100.0) == "glowfin"
	if not night_glow:
		_fail("Glowfin should bite at night")
	_player.head.rotation.x = 0.3
	_player.use_equipped()
	if fishing.state != "idle":
		_fail("Casting at the sky shouldn't work")

	# Goals and the journal.
	var goals: Goals = main.goals
	for id in ["pocket", "sow", "tomato", "photo"]:
		if not goals.is_done(id):
			_fail("The '%s' goal should be done by now" % id)
	if not goals.is_done("fish") and fish_after > fish_before and inv.count_of("old_boot") == 0:
		_fail("Catching a fish should count")
	main.open_journal()
	if not main.journal_ui.visible or not _player.input_locked:
		_fail("J should open the journal")
	main.journal_ui.close()

	# Shells and gems.
	var shells: Collectibles = main.collectibles
	if not shells.ready_to_play or shells.spots.size() != Collectibles.TOTAL:
		_fail("There should be %d shells and gems (%d)" % [Collectibles.TOTAL, shells.spots.size()])
	else:
		for k in shells.spots.size():
			var spot: Vector3 = shells.spots[k]
			if spot.y < isl.height_at(spot.x, spot.z) - 0.05:
				_fail("Shell %d is under the ground at %s" % [k, spot])
		var first: Vector3 = shells.spots[0]
		_player.global_position = first + Vector3(0, -0.4, 0)
		_player.velocity = Vector3.ZERO
		await _frames(15)
		if not shells.taken.has(0) or shells.count() < 1 or not goals.is_done("shell"):
			_fail("Walking into a shell should pick it up")
		var shelf: Node = main.bedroom.get_node_or_null("CollectionShelf")
		if shelf == null or not String((shelf.get_node("Count") as Label3D).text).begins_with("%d / 30" % shells.count()):
			_fail("The bedroom shelf should show what you've found")
	_player.global_position = Vector3(-6.0, isl.height_at(-6.0, 12.0) + 0.05, 12.0)
	_player.velocity = Vector3.ZERO

	# The post: a morning package and a letter, read in your hand.
	var post: Post = main.post
	var box: Node = main.mailbox
	box.contents.clear()
	post.letters_sent = 0
	post.day = 0
	post.morning()
	if box.is_empty() or not String(box.get_prompt()).contains("post") or box.flag.rotation.x > 0.1:
		_fail("The morning post should leave something in the mailbox with the flag up")
	var letter_slot := _slot_of(box.contents, "letter")
	if letter_slot < 0:
		_fail("Day one's post should have a letter")
	else:
		InventoryUI.quick_move(box.contents, letter_slot, inv)
		Inventory.move(inv, _slot_of(inv, "letter"), inv, 5)
		_player.select(5)
		_player.use_equipped()
		if not main.letter_ui.visible or not main.letter_ui._title.text.contains("Welcome"):
			_fail("LMB with a letter should open it")
		main.letter_ui.close()
		if not goals.is_done("letter"):
			_fail("Reading a letter is a goal")
	# A game installed since last time arrives by post.
	var cases := get_root().get_tree().get_nodes_in_group("game_case")
	var case_node: Pickable = cases[0]
	var exe: String = case_node.exe_path
	post.known_games.erase(exe)
	post.check_games(false)
	if not post.pending.has(exe) or not Inventory.is_stashed(case_node):
		_fail("A newly found game's case should wait in the mailbox")
	var case_slot := -1
	for i in box.contents.size():
		var s: Variant = box.contents.get_slot(i)
		if s != null and s.get("node") == case_node:
			case_slot = i
	if case_slot < 0:
		_fail("The case should be in the mailbox's slots")
	else:
		InventoryUI.quick_move(box.contents, case_slot, inv)
		if post.pending.has(exe) or not goals.is_done("delivery"):
			_fail("Taking the case out should deliver it")
		for i in inv.size():
			var s: Variant = inv.get_slot(i)
			if s != null and s.get("node") == case_node:
				inv.set_slot(i, null)
		Inventory.unstash(case_node, case_node.home_transform.origin)
		case_node.global_transform = case_node.home_transform
		case_node.freeze = true

	# Weather: rain waters the garden and fills barrels; fog closes in; panels dim.
	var weather: Weather = main.weather
	var planter := Placeable.create("planter")
	var barrel := Placeable.create("rain_barrel")
	var panel := Placeable.create("solar_panel")
	for k in 3:
		var p: Node3D = [planter, barrel, panel][k]
		main.placed_root.add_child(p)
		p.global_position = Vector3(-14.0 + k * 2.0, isl.height_at(-14.0 + k * 2.0, 14.0), 14.0)
	planter.set_state({"crop": "tomato", "growth": 0.0, "water_hours": 0.0})
	barrel.set_state({"water": 0.0})
	weather.set_kind("clear", 6.0, true)
	main.item_systems.tick(1.0, 1.0)
	var clear_output: float = panel.output
	var dry_water: float = barrel.water
	weather.set_kind("rain", 3.0, true)
	if weather.rain < 0.99 or main.day_night.overcast < 0.8:
		_fail("Rain should set in")
	barrel.set_state({"water": 0.0})
	main.item_systems.tick(1.0, 1.0)
	if planter.water_hours <= 0.0 or barrel.water < dry_water * 4.0 or panel.output > clear_output * 0.75:
		_fail("Rain should water the planter (%.1f), fill the barrel faster (%.2f vs %.2f) and dim the panel (%.2f vs %.2f)" % [planter.water_hours, barrel.water, dry_water, panel.output, clear_output])
	var sounds: Dictionary = main.soundscape.targets()
	if sounds["rain"] < 0.5:
		_fail("You should hear the rain outside")
	await _frames(2)
	if not weather._rain_fx.emitting:
		_fail("Rain should fall round you outside")
	weather.set_kind("fog", 3.0, true)
	await _frames(2)
	if main._env.fog_depth_end > 100.0:
		_fail("Fog should close the view in (%.0f m)" % main._env.fog_depth_end)
	for k in 20:
		if weather.pick_next(k / 20.0) == weather.kind:
			_fail("The weather shouldn't 'change' to what it already is")
			break
	weather.set_kind("clear", 6.0, true)
	for p: Node in [planter, barrel, panel]:
		p.free()

	# Sound: birds by day, crickets at night, waves at the beach, music for the time of day.
	var scape: Soundscape = main.soundscape
	main.day_night.set_hour(12.0)
	sounds = scape.targets()
	if sounds["birds_day"] < 0.3 or sounds["crickets_night"] > 0.01:
		_fail("By day you should hear birds, not crickets (%s)" % str(sounds))
	main.day_night.set_hour(23.0)
	sounds = scape.targets()
	if sounds["birds_day"] > 0.01 or sounds["crickets_night"] < 0.2:
		_fail("At night: crickets, no birds (%s)" % str(sounds))
	_player.global_position = beach + Vector3(0, 0.05, 0)
	sounds = scape.targets()
	if sounds["waves"] < 0.5:
		_fail("Waves should be loud on the beach (%.2f)" % sounds["waves"])
	main.day_night.set_hour(12.0)
	scape.play_next()
	if not Soundscape.TRACKS["day"].has(scape.current_track()):
		_fail("At noon the music should be a day track ('%s')" % scape.current_track())
	scape.set_music_volume(0.0)
	if not AudioServer.is_bus_mute(AudioServer.get_bus_index(Soundscape.MUSIC_BUS)):
		_fail("Music at 0 should mute the music")
	scape.set_music_volume(0.5)
	scape.stop_all()

	# Wildlife.
	var life: Wildlife = main.wildlife
	if life.birds.size() < 12 or life.gulls.size() < 3 or life.rabbits.size() < 4 or life.butterflies.size() < 4:
		_fail("There should be birds, gulls, rabbits and butterflies")
	var rabbit: Array = life.rabbits[0]
	var bunny: Node3D = rabbit[0]
	_player.global_position = bunny.global_position + Vector3(1.5, 0.3, 0)
	_player.velocity = Vector3.ZERO
	var gap_before := Vector2(bunny.global_position.x - _player.global_position.x, bunny.global_position.z - _player.global_position.z).length()
	await _seconds(1.5)
	var gap_after := Vector2(bunny.global_position.x - _player.global_position.x, bunny.global_position.z - _player.global_position.z).length()
	if gap_after < gap_before + 0.8:
		_fail("A rabbit should bolt when you get close (%.1f -> %.1f m)" % [gap_before, gap_after])
	main.day_night.set_hour(23.0)
	await _frames(3)
	if not life.fireflies.emitting or life.birds[0][0].visible:
		_fail("At night: fireflies out, birds roosting")
	main.day_night.set_hour(12.0)

	# Townspeople and the planner.
	var people: TownPeople = main.town_people
	if people.people.size() != Residents.count() or people.people.size() < 40:
		_fail("Everyone in Residents should live in town (%d)" % people.people.size())
	var asha: Townsperson = people.people[0]
	_player.global_position = asha.global_position + Vector3(2.0, 0.1, 0)
	_player.velocity = Vector3.ZERO
	await _frames(5)
	asha.use(_player)
	if not asha._bubble.visible or asha._bubble.text.is_empty() or not goals.is_done("talk"):
		_fail("E on a townsperson should get a line")
	var plans: Planner = main.planner
	var fake_now := {"year": 2026, "month": 12, "day": 17, "hour": 15, "minute": 0, "second": 0, "weekday": 4}
	plans.clock = func() -> Dictionary: return fake_now.duplicate()
	plans.items.clear()
	main.planner_ui.open()
	main.planner_ui._text.text = "Call mum"
	main.planner_ui._has_time.button_pressed = true
	main.planner_ui._hour.value = 15
	main.planner_ui._minute.value = 5
	main.planner_ui._alarm.button_pressed = true
	main.planner_ui._who.selected = 3  # Meera
	main.planner_ui._add()
	main.planner_ui.close()
	if plans.items.size() != 1 or plans.items[0]["time"] != "15:05" or plans.items[0]["who"] != "Meera" or not goals.is_done("planner"):
		_fail("The planner should add 'Call mum' at 15:05, brought by Meera (%s)" % str(plans.items))
	if not asha.next_line().contains("Call mum"):
		_fail("Townspeople should mention what's next in your planner ('%s')" % asha.next_line())
	var meera: Townsperson = people.people[2]
	meera.global_position = Vector3(110.0, main.world.island.height_at(110.0, Town.ROAD_Z), Town.ROAD_Z)  # open road
	_player.global_position = Vector3(126.0, main.world.island.height_at(126.0, Town.ROAD_Z) + 0.1, Town.ROAD_Z)
	_player.velocity = Vector3.ZERO
	plans.check()
	if not main._reminder_panel.visible or not main._reminder_label.text.contains("Coming up"):
		_fail("Ten minutes before, a heads-up should appear")
	if meera.state != "to_bench" or not meera.bench is GardenBench:
		_fail("At the heads-up Meera should head for a garden bench to wait (%s)" % meera.state)
	# Routes: along the road, in through the gate, round the house.
	var to_door := people.route(Vector2(130, 26), TownPeople.DOOR_POINT)
	if not to_door.has(people.gate_out) or not to_door.has(people.gate_in) or people.route_length(Vector2(130, 26), TownPeople.DOOR_POINT) < 130.0:
		_fail("From town to the front door should go along the road and through the gate (%s)" % str(to_door))
	var round_back := people.route(TownPeople.DOOR_POINT, Vector2(0, -9))
	var at := TownPeople.DOOR_POINT
	for point in round_back:
		if people._crosses(at, point, TownPeople.HOUSE_BLOCK):
			_fail("Routes in the yard should go round the house, not through it (%s)" % str(round_back))
		at = point
	fake_now["minute"] = 4
	fake_now["second"] = 40
	plans.check()
	if meera.state != "fetch":
		_fail("Twenty seconds before, Meera should set off (state %s)" % meera.state)
	var shouted := false
	for k in 40:
		await _seconds(0.25)
		shouted = shouted or meera._bubble.text.begins_with("Hey")
		if meera.state == "stay":
			break
	var told_gap := Vector2(meera.global_position.x - _player.global_position.x, meera.global_position.z - _player.global_position.z).length()
	if not shouted or meera.state != "stay" or not meera._bubble.text.contains("Call mum") or told_gap > Townsperson.TALK_RANGE + 0.5:
		_fail("Meera should call out, then come up and tell you (shouted %s, %s, %.1f m, '%s')" % [shouted, meera.state, told_gap, meera._bubble.text])
	_player.global_position += Vector3(10.0, 0, 0)  # walk off
	for k in 40:
		await _seconds(0.25)
		if meera._bubble.text.begins_with("Don't forget"):
			break
	var gap := Vector2(meera.global_position.x - _player.global_position.x, meera.global_position.z - _player.global_position.z).length()
	if not meera._bubble.text.begins_with("Don't forget") or gap > Townsperson.TALK_RANGE + 0.5:
		_fail("Walk off and Meera should follow and say it again (%.1f m, you at %s, '%s')" % [gap, str(_player.global_position), meera._bubble.text])
	meera.use(_player)
	if meera.state != "return":
		_fail("Saying thanks should send Meera back to town")
	fake_now["minute"] = 5
	plans.check()
	if not main.is_alarm_ringing() or not main._reminder_label.text.contains("ALARM"):
		_fail("At 15:05 the alarm should ring")
	main.dismiss_alarm(5)
	if main.is_alarm_ringing() or plans.items[0]["snooze"] != "15:10":
		_fail("Snoozing should stop it and ring again at 15:10 (%s)" % plans.items[0]["snooze"])
	fake_now["minute"] = 10
	plans.check()
	if not main.is_alarm_ringing():
		_fail("The snoozed alarm should ring again")
	main.dismiss_alarm()
	plans.set_done(int(plans.items[0]["id"]), true)
	fake_now["minute"] = 11
	plans.check()
	if main.is_alarm_ringing() or not plans.next_up().is_empty():
		_fail("Done items shouldn't ring or be next")
	var reread := Planner.new()
	reread.path = TEST_PLANNER
	reread.load_file()
	if reread.items.size() != 1 or reread.items[0]["text"] != "Call mum":
		_fail("The planner should be saved to its own file")
	reread.free()
	# At night: Ravi (who'd be home by now) comes out to find you.
	main.day_night.set_hour(23.0)
	await _frames(3)
	var ravi: Townsperson = people.people[1]
	if ravi.visible:
		_fail("Ravi goes home at night")
	ravi.global_position = Vector3(HouseExterior.GATE_X - 4.0, 0.0, 24.0)
	plans.items.clear()
	plans.add("Feed the cat", "15:30", "once", false, "Ravi")
	_player.global_position = Vector3(HouseExterior.FRONT_DOOR_X + 2.5, 0.05, HouseExterior.GAME_Z1 + 3.5)
	_player.velocity = Vector3.ZERO
	await _frames(3)
	fake_now["minute"] = 29
	fake_now["second"] = 50
	plans.check()
	await _frames(3)
	if ravi.state != "fetch" or not ravi.visible:
		_fail("Ravi should come out at night to bring a reminder (%s, visible %s)" % [ravi.state, ravi.visible])
	for k in 60:
		await _seconds(0.25)
		if ravi.state == "stay":
			break
	if ravi.state != "stay" or not ravi._bubble.text.contains("Feed the cat"):
		_fail("Ravi should come over and tell you (%s, '%s')" % [ravi.state, ravi._bubble.text])
	ravi.use(_player)
	main.day_night.set_hour(12.0)

	# Waiting in the garden: at the heads-up Tom sits on a bench by the path
	# with a book or tea, waves when you come out, then gets up when it's time.
	var benches := get_nodes_in_group("bench").filter(func(b: Node) -> bool: return b is GardenBench)
	if benches.size() != 2:
		_fail("There should be two garden benches by the path (%d)" % benches.size())
	for b: Node3D in benches:
		if not HouseExterior.FENCE.has_point(Vector2(b.global_position.x, b.global_position.z)) \
				or Vector2(b.global_position.x, b.global_position.z).distance_to(TownPeople.DOOR_POINT) > 6.0:
			_fail("Garden benches should be in the yard, near the front door")
	var tom: Townsperson = people.people[3]
	tom.global_position = Vector3(HouseExterior.GATE_X + 1.0, 0.0, 16.0)
	plans.items.clear()
	var water := plans.add("Water the plants", "16:10", "once", false, "Tom")
	_player.global_position = Vector3(10.0, 0.05, 15.0)  # across the yard
	_player.velocity = Vector3.ZERO
	fake_now["hour"] = 16
	fake_now["minute"] = 0
	fake_now["second"] = 30
	plans.check()
	if tom.state != "to_bench":
		_fail("At the heads-up Tom should go and wait in the garden (%s)" % tom.state)
	for k in 48:
		await _seconds(0.25)
		if tom.state == "bench":
			break
	var seat: Vector2 = tom.seat_point() if tom.bench else Vector2.INF
	if tom.state != "bench" or not tom.bench is GardenBench or Vector2(tom.global_position.x, tom.global_position.z).distance_to(seat) > 0.2 \
			or not tom.look.held in ["book", "cup"]:
		_fail("Tom should be sitting on a garden bench with a book or tea (%s, %s)" % [tom.state, tom.look.held])
	if people.free_bench() == tom.bench or people.free_bench() == null:
		_fail("The other bench is still free, Tom's isn't")
	_player.global_position = Vector3(HouseExterior.FRONT_DOOR_X + 1.0, 0.05, HouseExterior.GAME_Z1 + 1.6)  # come close
	await _frames(4)
	if not tom._bubble.text.contains("here for your 16:10"):
		_fail("Tom should wave and say hi when you come close ('%s')" % tom._bubble.text)
	tom.use(_player)
	if not tom._bubble.text.contains("come and get you") or tom.state != "bench":
		_fail("Chatting to Tom on the bench: he's waiting for your 16:10 ('%s')" % tom._bubble.text)
	fake_now["minute"] = 9
	fake_now["second"] = 45
	plans.check()
	if tom.state != "fetch" or tom.look.held != "" or water["sent_on"].is_empty():
		_fail("When it's nearly time Tom should get up and come (%s, holding '%s')" % [tom.state, tom.look.held])
	for k in 32:
		await _seconds(0.25)
		if tom.state == "stay":
			break
	if tom.state != "stay":
		_fail("From the bench Tom should reach you in seconds (%s)" % tom.state)
	tom.use(_player)
	plans.clock = func() -> Dictionary: return Time.get_datetime_dict_from_system()
	plans.items.clear()
	plans.save()
	_player.global_position = Vector3(0, 0.05, 2.0)
	_player.velocity = Vector3.ZERO
	main.day_night.set_hour(17.0)
	await _frames(5)
