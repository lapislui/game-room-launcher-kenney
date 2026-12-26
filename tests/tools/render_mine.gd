extends SceneTree
## Pictures of the Crystal Mine and the Guild. From the project folder:
##   OUT=/some/folder [VIEWS=landing,hall] xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/render_mine.gd

## where you stand (room, offset), what you look at (room, offset), tilt; with monsters
const VIEWS := {
	"landing": ["landing", Vector3(0, 0, 0.4), "gallery", Vector3(0, 0.5, 0)],
	"gallery": ["gallery", Vector3(0, 0, 8.0), "gallery", Vector3(-1, 0.6, -4)],
	"ore": ["ore", Vector3(5.5, 0, 2.0), "ore", Vector3(-4, 0.6, 1)],
	"bats": ["bats", Vector3(-7, 0, 6), "bats", Vector3(3, 1.5, -2)],
	"golem": ["hall", Vector3(1.5, 0, 6.0), "hall", Vector3(0, 1.8, -4)],
	"hall": ["hall", Vector3(6, 0, 12.0), "hall", Vector3(-1, 1.5, -4)],
	"fight": ["hall", Vector3(2.0, 0, 5.0), "hall", Vector3(0, 1.8, -3)],
	"body": ["gallery", Vector3(0, 0, 5.0), "gallery", Vector3(0, 0.8, -2)],
	"idle": ["landing", Vector3(0, 0, 0.0), "gallery", Vector3(0, 0.5, 0)],
	"guild": [], "smith": [], "front": [], "talk": [], "shop": [], "bag": [],
}

var _main: Node
var _out := ""


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_out = OS.get_environment("OUT")
	RenderingServer.render_loop_enabled = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set(file + "_path", "user://render_mine_%s.json" % file)
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never the real API
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	await _wait(10)
	_main.day_night.paused = true
	for label: Label in _main.hud.find_children("*", "Label", true, false):  # the list of keys
		if label.text.contains("pocket"):
			label.modulate.a = 0.0
	var only := OS.get_environment("VIEWS").split(",", false)
	var player: CharacterBody3D = _main.player
	_main.quests.join()
	_main.quests.take()
	player.give("sword_crystal", 1)
	player.give("coin", 180)
	player.give("crystal", 5)
	for view: String in VIEWS:
		if not only.is_empty() and not only.has(view):
			continue
		var spec: Array = VIEWS[view]
		if spec.is_empty():
			await _guild(view)
			continue
		if _main.planets.here != Planets.MINE:
			await _main.planets.go(Planets.MINE, true)
			await _wait(5)
		var at: Vector3 = MineGround.middle_of(spec[0]) + spec[1]
		at.y = _main.world.ground.height_at(at.x, at.z) + 0.1
		player.powers.vitals.heal()
		player.global_position = at
		player.set_third_person(view in ["body", "idle"])
		_look(MineGround.middle_of(spec[2]) + spec[3])
		await _wait(45 if view != "golem" else 4)
		player.global_position = at
		_look(MineGround.middle_of(spec[2]) + spec[3])
		if view == "fight":
			_main.den.golem.wake()
			_main.den.golem._special = 0.0
			await _wait(20)
		_hold_sword()
		await _wait(8)
		if view in ["gallery", "body", "fight"]:
			player.swordplay.swing("sword_crystal")
			await _wait(6)
		await _shoot(view)
	quit()


func _hold_sword() -> void:
	var player: CharacterBody3D = _main.player
	for i in 9:
		var slot: Variant = player.inventory.get_slot(i)
		if slot != null and slot["id"] == "sword_crystal":
			player.select(i)


func _guild(view: String) -> void:
	if _main.planets.here != Planets.ISLAND:
		await _main.planets.go(Planets.ISLAND, true)
		await _wait(20)
	_main.day_night.hour = 12.0
	var player: CharacterBody3D = _main.player
	var room := Interiors.info("lot:Guild")
	var at: Vector2 = room["inside"]
	var goal: Vector2 = room["staff"]
	match view:
		"smith":
			at = (room["centre"] as Vector2) + (room["front"] as Vector2) * 2.5
			goal = room["smith"]
		"front":
			_main.hud.visible = false
			player.select(8)
			at = (room["door"] as Vector2) + (room["front"] as Vector2) * 10.0 - (room["right"] as Vector2) * 9.0
			goal = room["centre"]
	player.global_position = Vector3(at.x, Interiors.FLOOR_TOP + 0.1, at.y)
	player.set_third_person(false)
	_look(Vector3(goal.x, Interiors.FLOOR_TOP + (5.0 if view == "front" else 1.3), goal.y))
	await _wait(60)
	_look(Vector3(goal.x, Interiors.FLOOR_TOP + (5.0 if view == "front" else 1.3), goal.y))
	match view:
		"talk":
			_main.open_guild("Maeve")
		"shop":
			_main.open_guild("Bram")
		"bag":
			player._open_inventory()
	await _shoot(view)
	_main.hud.visible = true
	if _main.guild_ui:
		_main.guild_ui.close()


func _look(at: Vector3) -> void:
	var player: CharacterBody3D = _main.player
	var to: Vector3 = at - player.head.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	player.reset_physics_interpolation()


func _wait(frames: int) -> void:
	for k in frames:
		await process_frame


func _shoot(view: String) -> void:
	RenderingServer.render_loop_enabled = true
	await _wait(3)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/mine_%s.png" % [_out, view])
	print("render_mine: ", view)
	RenderingServer.render_loop_enabled = false
