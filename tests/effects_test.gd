extends SceneTree
## Checks how the powers look: the shapes are whole and face outwards, every
## style makes particles (with and without its pictures), each form throws the
## right thing, and nothing is left lying about.
##   godot --headless --fixed-fps 60 --path . --script res://tests/effects_test.gd

const THROWN := {"fire": "fire", "water": "water", "earth": "rock", "web_trap": "web", "suit_heavy": "missile", "fire_blue": "fire",
	"water_ice": "spear", "earth_metal": "shard", "earth_lava": "disc", "air_dome": "air", "gravity_hole": "hole"}

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(good: bool, text: String) -> void:
	if not good:
		_failures += 1
		print("FAIL: ", text)


func _run() -> void:
	_check_shapes()
	_check_styles()
	_check_places()
	await _check_powers()
	print("EFFECTS TEST PASSED" if _failures == 0 else "EFFECTS TEST FAILED")
	quit(mini(_failures, 1))


func _check_shapes() -> void:
	var shapes := {"rock": PowerShapes.rock(), "spear": PowerShapes.spear(), "shard": PowerShapes.shard(), "disc": PowerShapes.disc(),
		"missile": PowerShapes.missile(), "crystals": PowerShapes.crystals(), "floe": PowerShapes.floe(2.25, 0.3), "plate": PowerShapes.plate(),
		"wall": PowerShapes.slabs(Vector3(4.0, 2.6, 0.5)), "web": PowerShapes.web(), "band": PowerShapes.band(), "funnel": PowerShapes.funnel(1, 3, 6),
		"wave": PowerShapes.wave(), "wave_crest": PowerShapes.wave_crest(), "dragon_head": PowerShapes.dragon_head(), "dragon_part": PowerShapes.dragon_part(),
		"fist": PowerShapes.fist(), "hammer": PowerShapes.hammer(), "cage": PowerShapes.cage(), "cannon": PowerShapes.cannon(), "sword": PowerShapes.sword(), "train": PowerShapes.train()}
	for id: String in shapes:
		var arrays := (shapes[id] as ArrayMesh).surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var good := verts.size() >= 12
		for v in verts:
			good = good and v.is_finite()
		for n: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			good = good and absf(n.length() - 1.0) < 0.01
		_check(good, "%s has bad corners or normals" % id)
	for id: String in ["rock", "spear", "disc", "plate"]:  # one lump round the middle
		var arrays := (shapes[id] as ArrayMesh).surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var inwards := 0
		for k in range(0, verts.size(), 3):
			if normals[k].dot(verts[k] + verts[k + 1] + verts[k + 2]) < -0.01:
				inwards += 1
		_check(inwards == 0, "%s has %d faces inside out" % [id, inwards])
	_check(PowerShapes.rock(1) == PowerShapes.rock(1), "rocks are made again for every shot")
	var wall := PowerShapes.slabs(Vector3(4.0, 2.6, 0.5)).get_aabb().size
	_check(wall.distance_to(Vector3(4.0, 2.6, 0.5)) < 0.6, "the wall looks %s, not 4 x 2.6 x 0.5" % wall)
	var spear := PowerShapes.spear().get_aabb()
	_check(spear.size.z > spear.size.x * 3.0 and spear.position.z < -1.0, "the spear doesn't point along -Z")


func _check_styles() -> void:
	for style: String in PowerFx.STYLES:
		var bits := PowerFx.particles(Color.RED, 5, 1.0, 0.1, 0.5, style)
		_check(bits.mesh != null and not bits.mesh is BoxMesh, "%s has no look of its own" % style)
		bits.free()
	for id: String in ["magic_02", "slash_02", "twirl_03"]:
		_check(PowerFx.sprite(id) != null, "%s.png is missing" % id)
	var kept: Dictionary = PowerFx._shared.duplicate()
	for style: String in PowerFx.STYLES:  # as if the pictures weren't there
		for id: String in PowerFx.STYLES[style].get("sprites", []):
			PowerFx._shared[id] = null
	var plain := PowerFx.particles(Color.RED, 5, 1.0, 0.1, 0.5, "fire")
	_check(plain.mesh is BoxMesh, "no square sparks when the pictures are missing")
	plain.free()
	PowerFx._shared = kept


## A burst must be where it was asked for before it lets its first spark go.
func _check_places() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var early: Array[String] = []
	holder.child_entered_tree.connect(func(node: Node) -> void:
		if node is CPUParticles3D and (node as CPUParticles3D).emitting and not (node as CPUParticles3D).position.is_equal_approx(Vector3(50, 2, 9)):
			early.append(node.name))
	PowerFx.burst(holder, Vector3(50, 2, 9), Color.RED)
	PowerFx._cloud(holder, Vector3(50, 2, 9), Color.RED, 2.0, 0.5, "fire", 6)
	_check(early.is_empty(), "%d bursts start at the world's middle" % early.size())
	for node in holder.get_children():
		_check((node as CPUParticles3D).emitting, "a burst never starts")
	holder.free()


func _check_powers() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		main.set("%s_path" % file, "user://effects_%s.json" % file)
	main.set("synvy_session_path", "user://effects_synvy.cfg")
	main.set("show_main_menu", false)
	main.set("load_save_on_start", false)
	main.set("cover_api_url", "http://127.0.0.1:1/api/v2")
	main.set("desktop_folder", "user://effects_desktop/")  # its own, so tests can run side by side
	root.add_child(main)
	main.get("synvy").set("base_url", "http://127.0.0.1:1")
	var player: CharacterBody3D = main.get("player")
	var powers: Powers = main.get("powers")
	for i in 10:
		await physics_frame
	await (main.get("planets") as Planets).go(Planets.ISLAND)
	for i in 40:
		await physics_frame
	(main.get("monsters") as Node).set_physics_process(false)
	player.global_position = Vector3(-8.0, 0.1, 13.0)
	(player.get("head") as Node3D).rotation.x = 0.4
	for power in PowerBook.LIST:
		for k in (power["forms"] as Array).size():
			var form: String = power["forms"][k]["id"]
			_check(PowerFx.STYLES.has(Powers.STYLE.get(form, "spark")), "%s has an unknown style" % form)
			if not THROWN.has(form):
				continue
			powers.picked[power["id"]] = k
			powers.set_current(power["id"])
			powers.primary()
			var shape := ""
			for node in powers.root.get_children():
				if node is PowerBolt:
					shape = (node as PowerBolt).shape
			_check(shape == THROWN[form], "%s throws a %s, not a %s" % [form, shape, THROWN[form]])
			for node in powers.root.get_children():
				node.free()
	for way: Vector3 in [Vector3.UP, Vector3.DOWN]:  # straight up and down
		PowerBolt.make(powers, player.global_position + Vector3(0, 30, 0), way * 20.0, Color.WHITE, 0.1, "spear", "ice")
	for style: String in PowerFx.STYLES:
		PowerFx.blast(powers.root, player.global_position, Color.RED, 2.0, 0.4, style)
	PowerFx.lightning(powers.root, Vector3.ZERO, Vector3(0, 20, 0), Color.WHITE)
	PowerFx.lightning(powers.root, Vector3.ZERO, Vector3.ZERO, Color.WHITE)
	PowerFx.slash(powers.root, Vector3.ZERO, Vector3.ZERO, Vector3.RIGHT, Color.WHITE)
	PowerFx.sigil(powers.root, Vector3.ZERO, Color.WHITE, 2.0)
	for kind: String in ["whirl", "sand", "gravity", "pull", "hole", "lava", "slow", "storm"]:
		PowerField.make(powers, kind, player.global_position + Vector3(-9, 0, 0), 3.0, 1.0, Color.WHITE)
	powers.set_current("")
	for i in 420:
		await physics_frame
	var left := powers.root.get_children().filter(func(node: Node) -> bool: return not node is Decal)  # marks on the ground stay a while (polish_test)
	_check(left.is_empty(), "%d effects never went away" % left.size())
