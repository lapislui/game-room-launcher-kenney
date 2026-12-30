extends SceneTree
## The extra polish (scripts/fx/polish.gd), each piece with it on and off.
##   godot --headless --fixed-fps 60 --path . --script res://tests/polish_test.gd

var _failures := 0
var _main: Node
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _check(good: bool, text: String) -> void:
	if not good:
		_failures += 1
		print("FAIL: ", text)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set(file + "_path", "user://polish_test_%s.json" % file)
		_forget(file)
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	_player = _main.player
	await _frames(20)
	_check_setting()
	_check_bend()
	await _check_probes()
	await _check_hurt()
	await _check_mine()
	await _check_marks()
	await _check_island()
	for file: String in ["library", "settings", "save", "planner"]:
		_forget(file)
	print("POLISH TEST PASSED" if _failures == 0 else "POLISH TEST FAILED: %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _forget(file: String) -> void:
	var path := ProjectSettings.globalize_path("user://polish_test_%s.json" % file)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _switch(turned_on: bool) -> void:
	_main.settings.polish = turned_on
	_main._apply_settings()


func _check_setting() -> void:
	_check(Polish.on, "polish starts on")
	_switch(false)
	_check(not Polish.on and not root.use_occlusion_culling and not _main.polish.probes[0].visible, "the setting turns it all off")
	_check(_main.settings.save_settings(), "settings save")
	var again := LauncherSettings.new(_main.settings.path)
	again.load_settings()
	_check(not again.polish, "the setting is saved")
	_switch(true)
	_check(Polish.on and root.use_occlusion_culling, "and back on")


## The end of a limb lands where it's told, and bones keep their length.
func _check_bend() -> void:
	var hero := HeroLook.create()
	root.add_child(hero)
	var skeleton := hero.reach.get_skeleton()
	var leg: Array = LimbReach.LEGS[0].map(func(bone: String) -> int: return skeleton.find_bone(bone))
	var at := func(k: int) -> Vector3: return skeleton.get_bone_global_pose(leg[k]).origin
	var thigh: float = (at.call(0) as Vector3).distance_to(at.call(1))
	var goal: Vector3 = (at.call(2) as Vector3) + Vector3(0.05, 0.3, 0.1)
	LimbReach.bend(skeleton, leg, goal, skeleton.get_bone_global_pose(leg[2]).basis)
	_check((at.call(2) as Vector3).distance_to(goal) < 0.01, "a foot gets to where it's sent: %s, not %s" % [at.call(2), goal])
	_check(absf((at.call(0) as Vector3).distance_to(at.call(1)) - thigh) < 0.005, "the thigh stays as long as it was")
	hero.free()


func _check_probes() -> void:
	await _frames(20)
	for probe: ReflectionProbe in _main.polish.probes:
		_check(probe.update_mode == ReflectionProbe.UPDATE_ONCE, "the rooms' light isn't redrawn every frame")
	_main._on_switch_toggled(_main.MAIN_LIGHTS, false)
	await process_frame
	await process_frame
	_check(_main.polish.probes.any(func(p: ReflectionProbe) -> bool: return p.update_mode == ReflectionProbe.UPDATE_ALWAYS), "a light switch has it worked out again")
	_main._on_switch_toggled(_main.MAIN_LIGHTS, true)


func _check_hurt() -> void:
	_main.powers.vitals.hurt(20.0)
	await process_frame
	await process_frame
	var lens: ColorRect = _main.polish.find_child("Lens", true, false)
	_check(lens.visible, "colours split when you're hurt")
	await _frames(80)
	_check(not lens.visible, "and come back together")
	_main.powers.vitals.heal()
	_main.pause_menu._open_menu()
	await _frames(20)
	_check(lens.visible and _main.polish._blur > 0.9, "the world blurs behind the menu")
	_main.pause_menu._close_menu()
	_player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _foe(kind: String, away: float) -> Monster:
	var dir := -_player.global_basis.z
	return _main.foes.spawn(kind, _player.global_position + dir * away)


func _check_mine() -> void:
	await _main.planets.go(Planets.MINE, true)
	await _frames(90)
	_check(_main.soundscape.current_track() == "mine", "the mine has its own music, not '%s'" % _main.soundscape.current_track())
	for node in get_nodes_in_group("monster"):
		node.free()
	_player.rotation.y = 0.0
	_player.head.rotation.x = -0.2
	_main.soundscape._fight_left = 0.0  # from being hurt just now
	await _frames(2)
	_check(not _main.soundscape.is_fight(), "no fight yet")
	_player.give("sword_iron", 1)
	# A step in: too far for the blade, near enough for a step.
	var slime := _foe("crystal_slime", 4.0)
	slime.set_physics_process(false)
	await _frames(3)
	var before := _player.global_position.distance_to(slime.global_position)
	var sword: Swordplay = _player.swordplay
	_check(sword.swing("sword_iron"), "a swing")
	await _frames(12)
	var after := _player.global_position.distance_to(slime.global_position)
	_check(after < before - 0.8 and after > 1.0, "a swing carries you closer: %.2f to %.2f" % [before, after])
	_check(slime.health < slime.full, "so it lands")
	_check(slime._still > 0.0, "and the slime stops for a moment")
	slime.set_physics_process(true)
	await _frames(20)
	_check(slime._still <= 0.0, "only a moment")
	_check(_main.soundscape.is_fight() and _main.soundscape.heat > 0.1, "the battle music comes in")
	# Beaten: it burns away and nothing's left behind.
	var place := slime.get_parent()
	var look: Node3D = slime._look
	slime.hurt(999.0, Vector3.ZERO, "")
	await _frames(2)
	_check(is_instance_valid(look) and look.get_parent() == place, "it burns away where it stood")
	_check(not is_instance_valid(slime), "the monster itself is gone at once")
	await _frames(75)
	_check(not is_instance_valid(look), "and nothing's left of it")
	await _frames(600)
	_check(not _main.soundscape.is_fight() and _main.soundscape.heat <= 0.0, "it calms down after")
	# Off: none of it.
	_switch(false)
	slime = _foe("crystal_slime", 2.0)
	slime.set_physics_process(false)
	await _frames(3)
	sword._since = 9.0
	sword._cool = 0.0
	sword.swing("sword_iron")
	await _frames(9)
	_check(slime.health < slime.full and slime._still <= 0.0, "switched off, a hit doesn't stop anything")
	look = slime._look
	slime.hurt(999.0, Vector3.ZERO, "")
	await _frames(3)
	_check(not is_instance_valid(look), "or burn anything away")
	_switch(true)


## Marks stay a while, fade by themselves, and never pile up.
func _check_marks() -> void:
	Polish.clear_marks()
	await _frames(2)
	var at := MineGround.middle_of("hall")
	for k in Polish.MOST_MARKS + 6:
		Polish.mark(_main.foes, at + Vector3(k % 6 - 3, 0.3, floorf(k / 6.0) - 2.5) * 1.4, "splat", Color.WHITE, 1.0)
	await _frames(2)
	var marks := func() -> int: return _main.foes.find_children("*", "Decal", true, false).size()
	_check(marks.call() == Polish.MOST_MARKS, "at most %d marks, not %d" % [Polish.MOST_MARKS, marks.call()])
	await _frames(int(Polish.MARK_LIFE + 4.0) * 60)
	_check(marks.call() == 0, "%d marks never faded" % marks.call())


func _check_island() -> void:
	await _main.planets.go(Planets.ISLAND)
	await _frames(20)
	var hiders := _main.find_children("Hides*", "OccluderInstance3D", true, false)
	_check(hiders.size() > 40, "the town's buildings hide what's behind them: %d" % hiders.size())
	# Rain wets the streets, and they dry.
	_main.weather.set_kind("rain", 5.0, true)
	_main.polish.wet = 0.0
	await _frames(300)
	var roads := get_nodes_in_group("gets_wet")
	_check(roads.size() >= 3, "road, streets and pavements get wet")
	_check(_main.polish.wet > 0.05 and roads.all(func(road: MeshInstance3D) -> bool: return road.material_overlay != null), "puddles after rain")
	_main.weather.set_kind("clear", 5.0, true)
	_main.polish.wet = 0.02
	await _frames(180)
	_check(roads.all(func(road: MeshInstance3D) -> bool: return road.material_overlay == null), "dry again")
	# A box to stand half on, half off.
	var at := Vector3(140.0, 0.0, 20.0)
	at.y = _main.world.island.height_at(at.x, at.z)
	var step := Build.static_box_mat("Step", Vector3(2.0, 0.24, 2.0), at + Vector3(1.0, 0.12, 0), null)
	_main.world.add_child(step)
	_main.settings.third_person = true
	_main._apply_settings()
	_player.global_position = at + Vector3(0.02, 0.5, 0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	await _frames(60)
	var reach: LimbReach = _player.body_look.reach
	_check(reach.feet > 0.9, "standing, your feet follow the ground")
	_check(absf(float(reach.ground[0]) - float(reach.ground[1])) > 0.15, "one up on the step, one down: %s" % [reach.ground])
	# Off an edge, a jump still counts for a moment; and one just before landing.
	step.free()
	var block := Build.static_box_mat("Block", Vector3(2.0, 2.0, 2.0), at + Vector3(0, 1.0, 0), null)
	_main.world.add_child(block)
	for turned_on: bool in [true, false]:
		_switch(turned_on)
		_player.global_position = at + Vector3(0, 2.05, 0)
		_player.velocity = Vector3.ZERO
		await _frames(20)
		_check(_player.is_on_floor(), "stood on the block")
		_player.global_position.x += 1.9  # over the edge
		await _frames(3)
		await _press_jump()
		_check((_player.velocity.y > 1.0) == turned_on, "a jump just off the edge %s: %.1f" % ["counts" if turned_on else "is too late", _player.velocity.y])
		await _frames(120)
	block.free()


func _press_jump() -> void:
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
