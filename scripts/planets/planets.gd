class_name Planets
extends Node
## Your two planets and getting between them. The moon has your rooms: it's
## small and always there, only parked (hidden, switched off) while you're
## away. The island is built when you go and freed when you leave, so while you
## play a PC game it takes no memory at all.
##
## Things that belong to you outlive the island: your car, the jerrycan, what
## you've put down and what's lying about hang under `things`, one node per
## planet, and are parked with it.
##
## The Crystal Mine under the Guild works the same way: a third place, built
## when you go down (the island's freed) and freed when you leave.

signal arrived(planet: String)

const MOON := "moon"
const ISLAND := "island"
const MINE := "mine"
const TITLES := {MOON: "the moon", ISLAND: "the island", MINE: "the Crystal Mine"}
const GATE_AT := Vector3(4.0, 0.0, 13.0)  # the same spot in both yards
const ARRIVE_AT := Vector3(2.0, 0.05, 13.0)
const NO_SEA := -1000.0

var main: Node
var here := MOON
var travelling := false
var moon: Moon
var things := {}  # planet -> Node3D
## Which island doors stand open ("garage", or a node path), while it's gone.
var island_doors := {}
var _cover: ColorRect
var _cover_words: Label
var _clock := 0.0


func _init(owner_main: Node) -> void:
	name = "Planets"
	main = owner_main
	process_mode = Node.PROCESS_MODE_ALWAYS  # a game can start while everything's paused


func _ready() -> void:
	for planet: String in TITLES:
		var holder := Node3D.new()
		holder.name = planet.capitalize() + "Things"
		for part: String in ["Placed", "Dropped"]:
			var node := Node3D.new()
			node.name = part
			holder.add_child(node)
		main.add_child(holder)
		things[planet] = holder
	_park(things[ISLAND], true)
	_park(things[MINE], true)
	var layer := CanvasLayer.new()
	layer.name = "Travel"
	layer.layer = 4
	add_child(layer)
	_cover = ColorRect.new()
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/travel.gdshader")
	_cover.material = look
	_cover.visible = false
	layer.add_child(_cover)
	_cover_words = Label.new()
	_cover_words.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_cover_words.offset_top = -90.0
	_cover_words.offset_bottom = -50.0
	_cover_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cover_words.add_theme_font_size_override("font_size", 24)
	_cover_words.add_theme_constant_override("outline_size", 6)
	_cover_words.add_theme_color_override("font_outline_color", Color.BLACK)
	_cover_words.visible = false
	layer.add_child(_cover_words)


func _process(delta: float) -> void:
	if _cover.visible:
		_clock += minf(delta, 0.05)  # a long frame doesn't jump the picture on
		(_cover.material as ShaderMaterial).set_shader_parameter("clock", _clock)


func placed(planet: String) -> Node3D:
	return things[planet].get_node("Placed")


func dropped(planet: String) -> Node3D:
	return things[planet].get_node("Dropped")


## Which planet something is on.
func of(node: Node) -> String:
	if (things[MINE] as Node).is_ancestor_of(node) or main.world is Mine and main.world.is_ancestor_of(node):
		return MINE
	if (things[ISLAND] as Node).is_ancestor_of(node) or main.world != moon and main.world.is_ancestor_of(node):
		return ISLAND
	return MOON


static func other(planet: String) -> String:
	return ISLAND if planet == MOON else MOON


# ---------------------------------------------------------------- travelling

## Off to another planet. indoors: arrive in your room, not at the gate, and on
## the island in the Guild, at the lift.
func go(to: String, indoors := false) -> void:
	if travelling or to == here or not TITLES.has(to):
		return
	travelling = true
	if main.dream_tidy.running:
		await main.dream_tidy.finished
	var player: CharacterBody3D = main.player
	_let_go()
	main.save_now(true)
	var was_locked: bool = player.input_locked
	player.input_locked = true
	player.set_physics_process(false)  # no ground under you for a moment
	Sfx.play_at(player, "chime", -4.0, 0.7)
	_cover_words.text = "Travelling to %s..." % TITLES[to]
	await _fade_cover(1.0)
	_cover_words.visible = true
	if here == ISLAND:
		await _leave_island()
	elif here == MINE:
		await _leave_mine()
	_bring_pockets(to)
	for node: Node3D in _moon_parts():
		_park(node, to != MOON)
	_park(things[ISLAND], to != ISLAND)
	_park(things[MINE], to != MINE)
	here = to
	if to == ISLAND:
		await _build_island()
	elif to == MINE:
		await _build_mine()
	else:
		main.world = moon
	_settle_in()
	var at: Vector3 = main.PLAYER_SPAWN if indoors and to == MOON else ARRIVE_AT
	var turn := 0.0 if at != ARRIVE_AT else Build.yaw_towards(ARRIVE_AT, Vector3(HouseExterior.FRONT_DOOR_X, 0, HouseExterior.GAME_Z1)) + PI
	if to == MINE:
		at = Mine.arrival()
		turn = 0.0
	elif indoors and to == ISLAND:
		var lift: Dictionary = Interiors.info("lot:Guild")
		at = Vector3(lift["lift_front"].x, Interiors.FLOOR_TOP + 0.05, lift["lift_front"].y)
		turn = Build.yaw_towards(Vector3.ZERO, Vector3(lift["front"].x, 0, lift["front"].y))
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.rotation.y = turn
	player.head.rotation.x = 0.0
	player.reset_physics_interpolation()
	for k in 3:
		await get_tree().process_frame
	player.set_physics_process(true)
	travelling = false
	_cover_words.visible = false
	arrived.emit(to)
	await _fade_cover(0.0)
	if not was_locked and not travelling and not main._any_window_open():
		player.input_locked = false


## A PC game has started: you play from your room, with the island gone.
func bring_home() -> void:
	if travelling:
		await arrived
	go(MOON, true)


func _fade_cover(amount: float) -> void:
	var look := _cover.material as ShaderMaterial
	_cover.visible = true
	if RenderingServer.render_loop_enabled and DisplayServer.get_name() != "headless":
		var tween := create_tween()
		tween.tween_method(func(value: float) -> void: look.set_shader_parameter("amount", value), 1.0 - amount, amount, 0.8)
		await tween.finished
	look.set_shader_parameter("amount", amount)
	_cover.visible = amount > 0.0


## Out of the car, off the ladder, line in, hands empty.
func _let_go() -> void:
	var player: CharacterBody3D = main.player
	if main.photo_mode.active:
		main.photo_mode.close()
	if player.driving:
		player.driving.linear_velocity = Vector3.ZERO
		player.driving.try_exit()
	if player.seated_on:
		player.stand_up()
	if player.climbing:
		player.stop_climb()
	player.set_gliding(false)
	main.fishing.stop("")
	main.build_mode.set_active(false)
	main.powers.leave_planet()
	if player.held:
		player.pocket_held()
	if player.held:  # no room for it: it stays behind
		player.release_held()
	player.clear_focus()


## What's in your backpack comes along, except games: they go back on their
## shelves (they only play in the console at home).
func _bring_pockets(to: String) -> void:
	var bag: Inventory = main.player.inventory
	var games := 0
	for i in bag.size():
		var slot: Variant = bag.get_slot(i)
		if slot == null or slot["id"] != "object":
			continue
		var item: Pickable = slot["node"]
		if item.get("kind") == "game":
			bag.set_slot(i, null)
			Inventory.unstash(item, item.home_transform.origin)
			item.return_home(0.0)
			games += 1
		else:
			item.reparent(things[to])
	if games > 0:
		main.show_toast("Your games stay on the shelf at home.")


func _moon_parts() -> Array[Node3D]:
	return [moon, main.game_room, main.bedroom, main._games_root, things[MOON]]


## Hidden, still, and out of the physics world.
static func _park(node: Node3D, away: bool) -> void:
	node.visible = not away
	node.process_mode = Node.PROCESS_MODE_DISABLED if away else Node.PROCESS_MODE_INHERIT


## Points everything at the planet you're on now.
func _settle_in() -> void:
	var on_island := here == ISLAND
	main.placed_root = placed(here)
	main.drops_root = dropped(here)
	var player: CharacterBody3D = main.player
	player.placed_root = main.placed_root
	player.drops_root = main.drops_root
	player.island = main.world.island
	player.water_level = Island.SEA_LEVEL if on_island else NO_SEA
	main.map_hud.visible = on_island
	main.day_night.set_space(here == MOON)
	main.day_night.set_cave(here == MINE)
	main.day_night.sea_material = main.world.sea_material if on_island else null
	main.world.set_night(main.day_night.is_night)


# ---------------------------------------------------------------- the mine

func _build_mine() -> void:
	await get_tree().process_frame
	var mine := Mine.new()
	main.world = mine
	main.add_child(mine)
	mine.build()
	await get_tree().process_frame
	var den := MineMonsters.new()
	mine.add_child(den)
	den.open(main, main.monsters, mine)
	den.changed.connect(main.power_hud.refresh)
	main.den = den


func _leave_mine() -> void:
	main.den.leave()
	main.den = null
	var gone: World = main.world
	main.world = moon
	_park(gone, true)
	await get_tree().process_frame
	gone.free()
	main.power_hud.refresh()
	await get_tree().process_frame
	Materials.drop_unused()


# ---------------------------------------------------------------- the island

## One frame between the parts, so the picture keeps moving.
func _build_island() -> void:
	await get_tree().process_frame
	var world := World.new()
	main.world = world
	main.add_child(world)
	world.build(main.make_house())
	await get_tree().process_frame
	main.nature = Nature.new()
	world.add_child(main.nature)
	main.nature.build(world.island)
	World._set_outside_layer(main.nature)
	var gate := WorldGate.make(MOON)
	gate.position = GATE_AT
	gate.rotation.y = -PI / 2.0
	world.add_child(gate)
	var stalls := SupplyStall.build_all()
	world.add_child(stalls)
	Placeable.apply_layer(stalls, DayNight.OUTSIDE)
	var tap: StaticBody3D = preload("res://scripts/items/garden_tap.gd").new()
	tap.position = Vector3(HouseExterior.GARAGE.end.x + 0.08, 0.7, HouseExterior.GARAGE.get_center().y + 1.5)
	tap.rotation.y = PI / 2.0
	world.add_child(tap)
	Placeable.apply_layer(tap, DayNight.OUTSIDE)
	for k in 3:
		var dummy := TrainingDummy.new()
		dummy.name = "TrainingDummy%d" % (k + 1)
		dummy.position = Vector3(-15.0, 0.0, -8.5 + k * 2.5)
		dummy.rotation.y = PI / 2.0  # facing the yard
		world.add_child(dummy)
	await get_tree().process_frame
	main.wildlife = Wildlife.new(main)
	world.add_child(main.wildlife)
	main.wildlife.build()
	main.town_people = TownPeople.new(main)
	world.add_child(main.town_people)
	main.town_people.build()
	var guild := Interiors.info("lot:Guild")
	for spec: Array in [["Maeve", guild["staff"], guild["staff_face"]], ["Bram", guild["smith"], guild["smith_face"]]]:
		var person := GuildStaff.new(main, spec[0])
		person.position = Vector3(spec[1].x, Interiors.FLOOR_TOP, spec[1].y)
		person.rotation.y = atan2(-spec[2].x, -spec[2].y)
		world.add_child(person)
	await get_tree().process_frame
	main.traffic = TownTraffic.new()
	world.add_child(main.traffic)
	main.traffic.build(main)
	await get_tree().process_frame
	main.boats = TownBoats.new()
	world.add_child(main.boats)
	main.boats.build(main)
	main.town_sounds = TownSounds.new()
	world.add_child(main.town_sounds)
	main.town_sounds.build(main)
	main.events = AmbientEvents.new()
	world.add_child(main.events)
	main.events.build(main)
	SaveGame.set_doors(main, island_doors)
	main.set_up_map()
	main.monsters.arrive()
	if main.settings:
		main.apply_graphics()
		main.apply_world()
	if main.collectibles.spots.is_empty():
		await main.collectibles.place()


func _leave_island() -> void:
	island_doors = SaveGame.doors_in(main, main.world)
	_park(main.world, true)
	main.monsters.leave()
	for part: String in ["nature", "wildlife", "town_people", "traffic", "boats", "town_sounds", "events"]:
		main.set(part, null)
	var gone: World = main.world
	main.world = moon
	await get_tree().process_frame
	gone.free()
	await get_tree().process_frame
	Materials.drop_unused()
