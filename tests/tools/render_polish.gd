extends SceneTree
## The extra polish, each view with it off and on. Decals need Forward+, so
## this one runs on Vulkan (a software one will do: mesa-vulkan-drivers):
##   OUT=/some/folder [VIEWS=room,feet] xvfb-run -a -s "-screen 0 960x540x24" godot --path . \
##     --rendering-method forward_plus --resolution 960x540 --fixed-fps 60 --script res://tests/tools/render_polish.gd

const VIEWS := ["menu", "hurt", "room", "bedroom", "feet", "town", "puddles", "flare", "marks", "dissolve", "overhead"]

var _main: Node
var _player: CharacterBody3D
var _cam := Camera3D.new()


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set(file + "_path", "user://render_polish_%s.json" % file)
	_main.desktop_folder = "user://render_polish_%d" % OS.get_process_id()  # several can run at once
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never the real API
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	_player = _main.player
	_main.settings.graphics = "balanced"
	_main._apply_settings()
	RenderingServer.render_loop_enabled = false  # the game switches it back on
	_main.add_child(_cam)
	await _wait(10)
	_main.day_night.paused = true
	var only := OS.get_environment("VIEWS").split(",", false)
	for view: String in VIEWS:
		if not only.is_empty() and not only.has(view):
			continue
		for turned_on: bool in [false, true]:
			_main.settings.polish = turned_on
			_main._apply_settings()
			RenderingServer.render_loop_enabled = false  # the game switches it back on
			await call("_" + view, turned_on)
			print(view, " ready at ", Time.get_ticks_msec())
			await _snap("%s_%s" % [view, "on" if turned_on else "off"])
			if _main.pause_menu.is_menu_open():
				_main.pause_menu._close_menu()
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _snap(file: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), file])
	print("%s: %d ms, %d things drawn" % [file, Time.get_ticks_msec(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	RenderingServer.render_loop_enabled = false


func _look(from: Vector3, at: Vector3) -> void:
	_cam.fov = 65.0
	_cam.far = 400.0
	_cam.global_transform = Transform3D(Basis.IDENTITY, from).looking_at(at)
	_cam.make_current()
	_main.hud.visible = false


func _draw_rooms() -> void:  # the light needs drawn frames to be worked out
	RenderingServer.render_loop_enabled = true
	for i in 14:
		await process_frame


func _room(_on: bool) -> void:
	_look(Vector3(4.2, 1.9, 3.8), Vector3(-2.0, 0.9, -2.0))
	await _draw_rooms()


func _bedroom(_on: bool) -> void:
	var c: Vector3 = _main.bedroom.center
	_look(c + Vector3(-2.0, 1.9, 2.0), c + Vector3(1.0, 0.7, -1.0))
	await _draw_rooms()


func _island(hour: float) -> void:
	if _main.planets.here != Planets.ISLAND:
		await _main.planets.go(Planets.ISLAND)
	_main.day_night.hour = hour
	_main.weather.set_kind("clear", 9.0, true)
	await _wait(5)


func _feet(turned_on: bool) -> void:
	await _island(11.0)
	var at := Vector3(140.0, 0.0, 20.0)
	at.y = _main.world.island.height_at(at.x, at.z)
	if turned_on:
		_main.world.get_node("Step").free()
	var step := Build.static_box_mat("Step", Vector3(2.0, 0.26, 2.0), at + Vector3(1.0, 0.13, 0), Materials.surface("fence_wood"))
	step.collision_layer = 1
	_main.world.add_child(step)
	_main.settings.third_person = true
	_main._apply_settings()
	RenderingServer.render_loop_enabled = false  # the game switches it back on
	_player.rotation.y = 0.0
	_player.global_position = at + Vector3(0.02, 0.5, 0)
	await _wait(60)
	_look(at + Vector3(0.5, 0.9, -2.3), at + Vector3(0, 0.55, 0))


func _town(_on: bool) -> void:
	await _island(11.0)
	_main.settings.third_person = false
	_main._apply_settings()
	RenderingServer.render_loop_enabled = false  # the game switches it back on
	_look(Vector3(60, 2.6, 34.0), Vector3(120, 4.0, 34.0))


func _puddles(_on: bool) -> void:
	await _island(14.0)
	_main.weather.set_kind("rain", 9.0, true)
	_main.polish.wet = 0.9
	_look(Vector3(60, 2.2, 34.0), Vector3(75, 0.5, 34.0))
	await _wait(10)


func _flare(_on: bool) -> void:
	await _island(8.5)
	_main.polish.wet = 0.0
	var way: Vector3 = _main.day_night.sun.global_basis.z
	var from := Vector3(140, 12.0, 20)
	_look(from, from + (way + Vector3(0.12, -0.18, 0.12)) * 10.0)
	await _wait(60)


func _menu(_on: bool) -> void:
	_player.camera.make_current()
	_main.hud.visible = true
	_main.pause_menu._open_menu()
	for i in 40:
		await process_frame


func _hurt(_on: bool) -> void:
	_player.camera.make_current()
	_main.powers.vitals.heal()
	await _wait(5)
	_main.powers.vitals.hurt(35.0)
	await _wait(1)


func _mine() -> void:
	if _main.planets.here != Planets.MINE:
		await _main.planets.go(Planets.MINE, true)
	await _wait(5)
	for node in get_nodes_in_group("monster"):
		node.free()


func _marks(_on: bool) -> void:
	await _mine()
	var at := MineGround.middle_of("hall")
	_player.global_position = at + Vector3(9, 0.2, 9)
	_look(at + Vector3(0, 3.6, 7.0), at + Vector3(0, 0, 0.5))
	PowerFx.blast(_main.foes, at + Vector3(-2.6, 0.4, 0), Color(0.5, 0.45, 0.4), 2.6, 0.4, "rock")
	PowerFx.blast(_main.foes, at + Vector3(2.8, 0.4, 0), Color(1.0, 0.45, 0.12), 2.2, 0.4, "fire")
	var slime: Monster = _main.foes.spawn("crystal_slime", at + Vector3(0, 0.3, 2.0))
	await _wait(3)
	slime.hurt(999.0, Vector3.ZERO, "")
	await _wait(150)


func _dissolve(_on: bool) -> void:
	await _mine()
	var at := MineGround.middle_of("hall")
	_player.global_position = at + Vector3(9, 0.2, 9)
	_look(at + Vector3(0, 2.0, 6.5), at + Vector3(0, 1.4, 0))
	var golem: Monster = _main.foes.spawn("crystal_golem", at + Vector3(-1.5, 0.1, 0))
	var slime: Monster = _main.foes.spawn("crystal_slime", at + Vector3(2.0, 0.3, 1.0))
	await _wait(20)
	golem.hurt(9999.0, Vector3.ZERO, "")
	slime.hurt(9999.0, Vector3.ZERO, "")
	await _wait(28)


func _overhead(_on: bool) -> void:
	await _mine()
	var at := MineGround.middle_of("hall")
	_main.settings.third_person = true
	_main._apply_settings()
	RenderingServer.render_loop_enabled = false  # the game switches it back on
	_player.global_position = at + Vector3(0, 0.2, 0)
	_player.rotation.y = PI
	_player.give("sword_crystal", 1)
	for i in 9:
		var slot: Variant = _player.inventory.get_slot(i)
		if slot != null and slot["id"] == "sword_crystal":
			_player.select(i)
	await _wait(20)
	_player.body_look.act("slash_down")
	await _wait(14)
	_look(at + Vector3(1.6, 1.5, 2.2), at + Vector3(0, 1.2, 0))
