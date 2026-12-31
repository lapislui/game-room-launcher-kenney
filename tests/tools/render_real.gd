extends SceneTree
## The High look next to Balanced, from the same spots. On Vulkan (slow without
## a graphics card: the town takes a few minutes):
##   OUT=/some/folder [VIEWS=room,street] xvfb-run -a -s "-screen 0 960x540x24" godot --path . \
##     --rendering-method forward_plus --resolution 960x540 --fixed-fps 60 --script res://tests/tools/render_real.gd

## planet, from, at, hour
const VIEWS := {
	"room": [Planets.MOON, Vector3(3.6, 1.6, 3.6), Vector3(-2.0, 1.0, -2.6), 20.0],
	"bedroom": [Planets.MOON, Vector3.INF, Vector3.INF, 20.0],
	"street": [Planets.ISLAND, Vector3(50.0, 1.9, 40.0), Vector3(57.0, 3.2, 8.0), 9.5],
	"shore": [Planets.ISLAND, Vector3(168.0, 3.4, 44.0), Vector3(196.0, 0.0, 74.0), 16.5],
	"house": [Planets.ISLAND, Vector3(104.0, 2.0, 66.0), Vector3(80.0, 3.0, 52.0), 17.6],
	"woods": [Planets.ISLAND, Vector3(-11.93, 2.0, -30.19), Vector3(15.2, 3.4, -42.9), 10.5],
	"hills": [Planets.ISLAND, Vector3(20.0, 9.0, 50.0), Vector3(-60.0, 6.0, 110.0), 10.5],
	"moon": [Planets.MOON, Vector3(-4.0, 2.0, 19.0), Vector3(-16.0, 2.0, 6.0), 12.0],
	"bush": [Planets.MOON, Vector3(-7.0, 1.3, 16.6), Vector3(-9.2, 0.4, 19.0), 12.0],
	"you": [Planets.ISLAND, Vector3(141.2, 1.6, 22.6), Vector3(140.0, 1.1, 20.0), 10.0],
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		main.set(file + "_path", "user://render_real_%s.json" % file)
	main.desktop_folder = "user://render_real_%d" % OS.get_process_id()
	main.show_main_menu = false
	main.load_save_on_start = false
	main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never the real API
	if OS.get_environment("MODES") == "high":  # from the start: switching has every material compiled twice
		var set_high := LauncherSettings.new(main.settings_path)
		set_high.graphics = "high"
		set_high.save_settings()
	root.add_child(main)
	main.synvy.base_url = "http://127.0.0.1:1"
	main.hud.visible = false
	main.day_night.paused = true
	var cam := Camera3D.new()
	cam.fov = 65.0
	cam.far = 500.0
	main.add_child(cam)
	var modes := OS.get_environment("MODES").split(",") if OS.has_environment("MODES") else PackedStringArray(["balanced", "high"])
	var only := OS.get_environment("VIEWS").split(",", false)
	for view: String in VIEWS:
		if not only.is_empty() and not only.has(view):
			continue
		var spec: Array = VIEWS[view]
		var from: Vector3 = spec[1]
		var at: Vector3 = spec[2]
		if view == "bedroom":
			from = main.bedroom.center + Vector3(-2.0, 1.7, 2.0)
			at = main.bedroom.center + Vector3(1.0, 0.8, -1.0)
		for mode: String in modes:
			main.settings.graphics = mode
			main.settings.third_person = view == "you"
			main._apply_settings()
			RenderingServer.render_loop_enabled = false  # the game switches it back on
			if main.planets.here != spec[0]:
				await main.planets.go(spec[0])
			RenderingServer.render_loop_enabled = false
			main.day_night.hour = spec[3]
			main.weather.set_kind("clear", 9.0, true)
			if spec[0] == Planets.ISLAND:
				var stand := at if view == "you" else from
				main.player.global_position = Vector3(stand.x, main.world.island.height_at(stand.x, stand.z) + 0.2, stand.z)
				main.player.rotation.y = PI + 0.4
			cam.look_at_from_position(from, at)
			cam.make_current()
			for i in 40:
				await physics_frame
			if OS.has_environment("NO_SDFGI"):  # heavy without a graphics card
				main._env.sdfgi_enabled = false
			RenderingServer.render_loop_enabled = true
			for i in (int(OS.get_environment("FRAMES")) if OS.has_environment("FRAMES") else 45 if mode == "high" else 8):  # bounce light and TAA need a while
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/real_%s_%s.png" % [OS.get_environment("OUT"), view, mode])
			print("%s %s: %d ms" % [view, mode, Time.get_ticks_msec()])
			var used := func(what: RenderingServer.RenderingInfo) -> float: return RenderingServer.get_rendering_info(what) / 1048576.0
			print("   video memory %.0f MB (pictures %.0f, shapes %.0f), %.2f million triangles, %d draws" % [used.call(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
				used.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED), used.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
			RenderingServer.render_loop_enabled = false
	quit()
