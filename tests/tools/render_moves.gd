extends SceneTree
## Renders the casting moves (HeroMoves) as strips: each row is one move, seen
## from the front and the side as it goes. Needs a display (Xvfb on Linux):
##   OUT=/some/folder xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_moves.gd
## MOVES=jab,push draws only those. PITCH=0.5 looks up while casting.

const CELL := Vector2i(220, 260)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.55, 0.62, 0.7)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	world.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 2.6, 0)
	world.add_child(sun)
	world.add_child(Build.box_mesh(Vector3(8, 0.02, 8), Build.material(Color(0.4, 0.5, 0.4)), Vector3(0, -0.01, 0)))
	var look := HeroLook.create()
	world.add_child(look)
	var camera := Camera3D.new()
	camera.fov = 32.0
	world.add_child(camera)
	root.size = CELL
	var ids: Array = HeroMoves.MOVES.keys()
	if not OS.get_environment("MOVES").is_empty():
		ids = OS.get_environment("MOVES").split(",")
	var pitch := OS.get_environment("PITCH").to_float()
	var sheet := Image.create(CELL.x * 7, CELL.y * ids.size(), false, Image.FORMAT_RGB8)
	for row in ids.size():
		var move: Dictionary = HeroMoves.MOVES[ids[row]]
		var hit: float = move["hit"]
		var column := 0
		for view: Vector3 in [Vector3(1.6, 1.3, -4.4), Vector3(-4.6, 1.3, -0.6)]:
			camera.look_at_from_position(view, Vector3(0, 1.0, 0))
			var shots := [hit * 0.35, hit + 0.02, float(move["long"]) - 0.3] if column == 0 else [hit * 0.35, hit * 0.7, hit + 0.02, float(move["long"]) - 0.3]
			for i in 60:
				look.let_go()
				look.animate(1.0 / 30.0, "stand", 0.0, pitch)
				await process_frame
			look._tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			look.act(ids[row], move.get("loop", false))
			var time := 0.0
			for at: float in shots:
				while time < at or time == 0.0:
					look.animate(1.0 / 60.0, "stand", 0.0, pitch)
					look._tree.advance(1.0 / 60.0)
					time += 1.0 / 60.0
				await process_frame
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(image, Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
				column += 1
			look._tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var path := "%s/moves.png" % OS.get_environment("OUT")
	sheet.save_png(path)
	print("render_moves: ", path)
	quit()
