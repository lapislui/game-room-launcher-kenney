extends SceneTree
## The first dungeon, all the way round: join the Guild, take the quest, down
## in the lift, beat what's there with a sword, veins and chests, the golem,
## being knocked out, back up, get paid, a better sword, potions, the save.
##   godot --headless --fixed-fps 60 --path . --script res://tests/dungeon_test.gd

var _failures := 0
var _main: Node
var _player: CharacterBody3D
var _quests: Quests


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


func _have(id: String) -> int:
	return _player.inventory.count_of(id)


func _hold(id: String) -> void:
	for i in 9:
		var slot: Variant = _player.inventory.get_slot(i)
		if slot != null and slot["id"] == id:
			_player.select(i)
			return
	_check(false, "%s isn't on the hotbar" % id)


func _look(at: Vector3) -> void:
	var to: Vector3 = at - _player.head.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set(file + "_path", "user://dungeon_test_%s.json" % file)
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://dungeon_test_%s.json" % file))
	_main.synvy_session_path = "user://dungeon_test_synvy.cfg"
	_main.desktop_folder = "user://dungeon_test_desktop/"
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	_player = _main.player
	_quests = _main.quests
	await _frames(20)
	_check_items()
	await _check_ground()
	await _check_guild()
	await _check_mine()
	await _check_golem()
	await _check_back()
	await _check_save()
	print("DUNGEON TEST PASSED" if _failures == 0 else "DUNGEON TEST FAILED: %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_items() -> void:
	for id: String in ItemDB.SWORDS.keys() + ItemDB.DRINKS + ["coin", "crystal", "iron_ore", "slime_gel", "bat_wing", "golem_heart"]:
		_check(ItemDB.ITEMS.has(id), "%s isn't an item" % id)
		_check(ItemDB.icon(id) != null, "%s has no picture" % id)
		_check(MineKit.has(id), "%s has no model" % id)
	for spec: Array in GuildUI.FORGE:
		for id: String in spec[1]:
			_check(ItemDB.ITEMS.has(id), "Bram wants %s, which isn't an item" % id)
	for kind: String in ["crystal_slime", "cave_bat", "crystal_golem"]:
		_check(MineKit.has(Monster.KINDS[kind]["model"]), "%s has no model" % kind)


## Every spot people and things stand on is open ground, and you can walk from
## the lift to every room.
func _check_ground() -> void:
	var ground := MineGround.new(23)
	for tunnel: Array in MineGround.TUNNELS:
		var a: Vector2 = MineGround.ROOMS[tunnel[0]][1]
		var b: Vector2 = MineGround.ROOMS[tunnel[1]][1]
		var before := ground.height_at(a.x, a.y)
		for k in 101:
			var at := a.lerp(b, k / 100.0)
			_check(ground.rock(at.x, at.y) < -1.0, "the way is blocked at %s" % at)
			var here := ground.height_at(at.x, at.y)
			_check(absf(here - before) / maxf(a.distance_to(b) / 100.0, 0.01) < 0.7, "too steep at %s" % at)
			before = here
	for spec: Array in Mine.VEINS:
		_check(absf(ground.rock(spec[1].x, spec[1].y)) < 2.2, "a vein at %s isn't at the wall (%.1f)" % [spec[1], ground.rock(spec[1].x, spec[1].y)])
	await process_frame


func _check_guild() -> void:
	_main.take_lift(true)
	await _frames(5)
	_check(_main.planets.here == Planets.MOON, "the lift took someone who isn't a member")
	await _main.planets.go(Planets.ISLAND, true)
	await _frames(20)
	var room := Interiors.info("lot:Guild")
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	_check((room["rect"] as Rect2).has_point(at), "you don't arrive in the Guild")
	_check(_player.is_on_floor(), "you're not on the Guild's floor")
	var maeve: GuildStaff = _main.world.get_node_or_null("Maeve")
	var bram: GuildStaff = _main.world.get_node_or_null("Bram")
	_check(maeve != null and bram != null, "no Maeve or no Bram")
	_check(maeve.get_prompt().contains("join"), "Maeve doesn't ask you to join")
	maeve.use(_player)
	await _frames(2)
	_check(_main.guild_ui.visible and _player.input_locked, "Maeve's window didn't open")
	_press("Join")
	_check(_quests.joined and _have("sword_iron") == 1 and _have("potion_health") == 1, "joining gave no sword or potion")
	_press("Take it")
	_check(_quests.taken and _quests.status().contains("0 / 5"), "the quest isn't on: %s" % _quests.status())
	_check(_quests.hand_in() == "", "handed in a quest that isn't done")
	_main.guild_ui.close()
	_check(not _player.input_locked, "still locked after talking")
	bram.use(_player)
	await _frames(2)
	_check(_main.guild_ui.best_sword() == 0, "Bram doesn't see your sword")
	_main.guild_ui.close()
	var lifts: Array = _main.world.find_children("MineLift_down", "", true, false)
	_check(lifts.size() == 1, "no lift in the Guild")
	(lifts[0] as MineLift).use(_player)
	await _frames(3)
	while _main.planets.travelling:
		await process_frame
	await _frames(10)


func _press(text: String) -> void:
	for button: Button in _main.guild_ui.find_children("*", "Button", true, false):
		if button.text == text and not button.disabled and not button.is_queued_for_deletion():
			button.pressed.emit()
			return
	_check(false, "no \"%s\" button to press" % text)


func _check_mine() -> void:
	_check(_main.planets.here == Planets.MINE, "the lift didn't go down")
	_check(_main.town_people == null and _main.world is Mine, "the island's still there")
	_check(_main.foes is MineMonsters and _main.foes != _main.monsters, "main.foes isn't the mine's")
	_check(_player.is_on_floor(), "you're not standing on the landing")
	_check(not _main.day_night.sun.visible, "the sun shines in the mine")
	# Nothing you use is in the wall (tests/tools/overlap_audit.gd leaves the rock to this).
	var ground: MineGround = _main.world.ground
	for id: String in _main.world.chests:
		var chest_at: Vector3 = _main.world.chests[id].position
		_check(ground.rock(chest_at.x, chest_at.z) < -0.7, "the %s chest is in the rock" % id)
	for lift: MineLift in _main.world.find_children("MineLift_*", "", true, false):
		for corner: Vector3 in [Vector3(-1.1, 0, -2.0), Vector3(1.1, 0, -2.0), Vector3(-1.1, 0, 1.1), Vector3(1.1, 0, 1.1)]:
			var spot := lift.to_global(corner)
			_check(ground.rock(spot.x, spot.z) < 0.0, "a corner of %s is in the rock" % lift.name)
	# Into the rock and back out.
	_player.global_position = Vector3(20, 1, 0)
	await _frames(5)
	_check(_main.world.ground.rock(_player.global_position.x, _player.global_position.z) < 0.0, "stuck in the rock")
	# Walk down the first tunnel: the monsters come out in the gallery.
	_player.powers.vitals.heal()
	var gallery := MineGround.middle_of("gallery")
	_player.global_position = gallery + Vector3(0, 0.3, 7.0)
	await _frames(20)
	_check(_player.is_on_floor(), "you fell through the gallery's floor")
	var slimes := _kind("crystal_slime")
	_check(slimes.size() == 4, "%d slimes in the gallery, not 4" % slimes.size())
	# One by sword.
	_hold("sword_iron")
	var slime: Monster = slimes[0]
	for other in slimes.slice(1):
		other.set_physics_process(false)
		other.global_position = gallery + Vector3(-6, 0.4, -3)
	var before := slime.health
	var swings := 0
	while is_instance_valid(slime) and slime.health > 0.0 and swings < 12:
		slime.global_position = _player.global_position + Vector3(0, 0.3, -1.8)
		_look(slime.centre())
		_player.use_equipped()
		swings += 1
		await _frames(34)
		_player.powers.vitals.heal()
	_check(swings >= 2 and swings < 8, "a slime (%d) took %d swings" % [before, swings])
	_check(_quests.count == 1, "the slime didn't count (%d)" % _quests.count)
	await _frames(120)
	_check(_have("coin") >= 2, "its coins didn't come to you (%d)" % _have("coin"))
	for other in slimes.slice(1):
		other.hurt(999.0, Vector3.ZERO, "")
	# The ore cave: two slimes and a bat, a chest, the veins.
	_player.global_position = MineGround.middle_of("ore") + Vector3(0, 0.3, 0)
	await _frames(12)
	_check(_kind("cave_bat").size() == 1, "no bat in the Ore Cave")
	for monster in _kind("crystal_slime") + _kind("cave_bat"):
		monster.hurt(999.0, Vector3.ZERO, "")
	_check(_quests.is_ready(), "five slimes, and the quest isn't done")
	var ore: Array = get_nodes_in_group("vein").filter(func(v: OreVein) -> bool: return v.kind == "ore")
	var vein: OreVein = ore[1]
	var had := _have("iron_ore")
	for k in 5:
		vein.use(_player)
	_check(vein.left == 0 and vein.get_prompt() == "", "a vein doesn't run out")
	var chest: TreasureChest = _main.world.chests["ore"]
	chest.use(_player)
	_check(chest.is_open, "the chest stayed shut")
	chest.use(_player)
	await _frames(1300)  # what's far off comes after a while
	_check(_have("iron_ore") == had + 6, "%d iron ore, not %d" % [_have("iron_ore"), had + 6])
	_check(get_nodes_in_group("loot").is_empty(), "loot left lying about")
	# The rooms stay cleared.
	_player.global_position = gallery + Vector3(0, 0.3, 7.0)
	await _frames(20)
	_check(_kind("crystal_slime").is_empty(), "the gallery filled up again")


func _kind(kind: String) -> Array:
	return get_nodes_in_group("monster").filter(func(m: Monster) -> bool: return m.kind == kind and not m.is_queued_for_deletion())


func _check_golem() -> void:
	var den: MineMonsters = _main.den
	var chest: TreasureChest = _main.world.chests["hall"]
	chest.use(_player)
	_check(not chest.is_open, "the golem's chest opens while it stands")
	var hall := MineGround.middle_of("hall")
	_player.global_position = hall + Vector3(0, 0.3, 13.0)
	await _frames(30)
	_check(den.golem.asleep, "the golem woke with you at the door")
	var health := _player.powers.vitals.health as float
	_player.global_position = hall + Vector3(0, 0.3, 4.0)
	await _frames(10)
	_check(not den.golem.asleep, "the golem sleeps on")
	var waited := 0
	while _player.powers.vitals.health >= health and waited < 400:
		await _frames(1)
		waited += 1
	_check(_player.powers.vitals.health < health, "the golem never hit you")
	_player.powers.vitals.hurt(9999.0)
	await _frames(30)
	_check(MineGround.room_at(_player.global_position) == "landing", "knocked out, and not back at the lift")
	_check(den.golem.asleep and den.golem.health == den.golem.full, "the golem didn't go back to sleep")
	_player.global_position = hall + Vector3(0, 0.3, 12.0)
	await _frames(5)
	den.golem.hurt(den.golem.full * 0.6, Vector3.ZERO, "")
	_check(not den.golem.asleep, "hitting it doesn't wake it")
	await _frames(5)
	_check(_kind("crystal_slime").size() == 3, "the golem didn't call its slimes")
	den.golem.hurt(9999.0, Vector3.ZERO, "")
	await _frames(5)
	_check(den.golem_down and chest.shut.is_empty(), "it fell, and the chest's still shut")
	for slime in _kind("crystal_slime"):
		slime.hurt(999.0, Vector3.ZERO, "")
	chest.use(_player)
	await _frames(1300)
	_check(_have("golem_heart") == 1 and _have("scroll_home") == 1, "no heart, or no scroll")


func _check_back() -> void:
	var up := _main.world.get_node("MineLift_out") as MineLift
	up.use(_player)
	await _frames(3)
	while _main.planets.travelling:
		await process_frame
	await _frames(10)
	_check(_main.planets.here == Planets.ISLAND and _main.den == null and _main.foes == _main.monsters, "the lift didn't come up right")
	_check(not _main.world is Mine and get_nodes_in_group("vein").is_empty(), "the mine's still there")
	var coins := _have("coin")
	_main.open_guild("Maeve")
	_press("Hand in")
	_check(_have("coin") == coins + 40 and _quests.step == 1, "no pay for the slimes")
	_press("Take it")
	_player.give("crystal", 8)
	_check(_quests.is_ready(), "eight crystals aren't enough")
	var had := _have("crystal")
	_press("Hand in")
	_check(_have("crystal") == had - 8, "she didn't take the crystals")
	_main.guild_ui.close()
	# Steel.
	_player.give("coin", 200)
	_player.give("iron_ore", 6)
	coins = _have("coin")
	_main.open_guild("Bram")
	_press("Forge it")
	_check(_have("sword_steel") == 1 and _have("sword_iron") == 0 and _have("coin") == coins - 60, "Bram's sums are off")
	_main.guild_ui.close()
	_check(not _quests.buy("sword_golemheart", GuildUI.FORGE[3][1]), "the best sword for nothing")
	# Potions.
	_player.powers.vitals.health = 20.0
	var potions := _have("potion_health")
	_player._drink("potion_health")
	_check(is_equal_approx(_player.powers.vitals.health, 70.0), "a health potion gives %.0f" % (_player.powers.vitals.health - 20.0))
	_check(potions > 0, "no health potions")
	_player._drink("potion_strength")
	_check(_player.swordplay.is_strong(), "the strength potion does nothing")
	# Home by scroll.
	_hold("scroll_home")
	_player.use_equipped()
	await _frames(3)
	while _main.planets.travelling:
		await process_frame
	_check(_main.planets.here == Planets.MOON and _have("scroll_home") == 0, "the scroll didn't take you home")
	# With monsters off the mine is empty and nothing's locked.
	_main.pause_menu.set_monsters(false)
	await _main.planets.go(Planets.MINE, true)
	await _frames(20)
	_check(get_nodes_in_group("monster").is_empty() and _main.den.golem_down, "monsters off, but the mine isn't clear")
	_check((_main.world.chests["hall"] as TreasureChest).shut.is_empty(), "monsters off, and the chest's locked")
	_main.pause_menu.set_monsters(true)
	await _main.planets.go(Planets.MOON, true)


func _check_save() -> void:
	_quests.take()
	var state: Dictionary = JSON.parse_string(JSON.stringify(_quests.get_state()))
	var other := Quests.new(_main)
	other.set_state(state)
	_check(other.joined and other.step == 2 and other.taken, "the quests aren't saved right: %s" % state)
	other.set_state({"step": 99, "bounty": -4})
	_check(not other.current().is_empty() and other.step == 3, "a bad save breaks the quests")
	other.free()
	await process_frame
