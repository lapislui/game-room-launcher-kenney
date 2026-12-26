class_name MineMonsters
extends Monsters
## Who lives in the Crystal Mine. A room's monsters come out of the walls when
## you walk in, once a trip. The golem sleeps in its hall until you come near.
## Everything that asks `main.foes` about monsters gets this one down here.

const CAST := {
	"gallery": ["crystal_slime", "crystal_slime", "crystal_slime", "crystal_slime"],
	"ore": ["crystal_slime", "crystal_slime", "cave_bat"],
	"bats": ["cave_bat", "cave_bat", "cave_bat", "cave_bat", "cave_bat", "crystal_slime"],
}
const WAKES := 11.0
const COLOUR := Color(0.45, 0.85, 1.0)

var mine: Mine
var golem: Monster
var golem_down := false
var _met := {}  # rooms you've been in this trip
var _called := false  # the golem's slimes


func open(owner_main: Node, rift_monsters: Monsters, where: Mine) -> void:
	name = "MineMonsters"
	add_to_group("den")
	main = owner_main
	powers = rift_monsters.powers
	mine = where
	enabled = rift_monsters.enabled
	level = rift_monsters.level
	best_wave = rift_monsters.best_wave
	frozen = rift_monsters.frozen
	if enabled:
		_seat_golem()
	else:  # monsters are off: nothing to beat, so nothing's locked
		_golem_fell()


## The settings changed while you're down here.
func apply_world(world: Dictionary) -> void:
	level = float(world.get("monster_level", 1.0))
	var on := bool(world.get("monsters", true))
	if on == enabled:
		return
	enabled = on
	if not on:
		clear()
		golem = null
		_golem_fell()
	_tell()


func _seat_golem() -> void:
	golem = spawn("crystal_golem", MineGround.middle_of("hall") + Vector3(0, 0.1, -4.0))
	golem.asleep = true
	golem.face(MineGround.middle_of("rest"))
	_called = false


func leave() -> void:
	for node in get_tree().get_nodes_in_group("loot"):
		(node as Loot).take()
	for node in get_tree().get_nodes_in_group("monster"):
		node.free()


func ground(at: Vector3) -> float:
	return mine.ground.height_at(at.x, at.z)


func wild(at: Vector3) -> bool:
	return mine.ground.rock(at.x, at.z) < -0.7


## Round the corner instead of into the wall.
func way_round(at: Vector3, dir: Vector3) -> Vector3:
	for turn: float in [0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var other := dir.rotated(Vector3.UP, turn)
		if wild(at + other * 1.6):
			return other
	return Vector3.ZERO


func prey() -> Vector3:
	if powers.forms.decoy:
		return powers.forms.decoy.global_position
	if powers.forms.hidden_left > 0.0 or powers.player.input_locked:
		return Vector3.INF
	return powers.player.global_position


func beaten(monster: Monster) -> void:
	beaten_count += 1
	powers.forms.monster_fell(monster.kind, monster.global_position)
	powers.player.did("monster")
	powers.player.did("beat:" + monster.kind)
	main.quests.beat(monster.kind)
	var loot := {}
	match monster.kind:
		"crystal_slime":
			loot = {"coin": randi_range(2, 4), "slime_gel": 1 if randf() < 0.6 else 0}
		"cave_bat":
			loot = {"coin": randi_range(1, 3), "bat_wing": 1 if randf() < 0.5 else 0}
		"crystal_golem":
			loot = {"coin": 40, "crystal": 4, "golem_heart": 1}
	Loot.scatter(mine, monster.centre(), loot, powers.player, ground(monster.global_position))
	if monster == golem:
		golem = null
		_golem_fell()
		powers.shake(0.8)
		main.show_toast("The Crystal Golem has fallen!")
		Sfx.play_at(powers.player, "bell", -2.0, 0.8)
	_tell()


func _golem_fell() -> void:
	golem_down = true
	var chest: TreasureChest = mine.chests.get("hall")
	if chest:
		chest.shut = ""


func _physics_process(delta: float) -> void:
	if frozen or main == null or powers == null:
		return
	mine.keep_inside(powers.player)
	if not enabled or is_still():
		return
	var room := MineGround.room_at(powers.player.global_position)
	if CAST.has(room) and not _met.has(room) and not powers.player.input_locked:
		_met[room] = true
		_come_out(room)
	if is_instance_valid(golem):
		if golem.asleep and golem.global_position.distance_to(powers.player.global_position) < WAKES:
			_wake()
		elif not golem.asleep and not _called and golem.health < golem.full * 0.5:
			_called = true
			main.show_toast("The golem calls its slimes!")
			for k in 3:
				var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 3.0) * 4.0
				spawn("crystal_slime", golem.global_position + way)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.3
		_tell()


func _come_out(room: String) -> void:
	var entry := MineGround.room(room)
	var you := powers.player.global_position
	for kind: String in CAST[room]:
		for attempt in 12:
			var way := Vector2.from_angle(randf() * TAU) * randf_range(2.0, float(entry[2]) - 1.5)
			var at := Vector3(entry[1].x + way.x, 0, entry[1].y + way.y)
			at.y = ground(at) + 0.4
			if attempt == 11 or wild(at) and Vector2(at.x - you.x, at.z - you.z).length() > 5.0:
				spawn(kind, at)
				break
	Sfx.play_at(powers.player, "throw", -6.0, 0.6)


func _wake() -> void:
	golem.wake()
	powers.shake(0.7)
	Sfx.play_at(powers.player, "roar", 0.0)
	main.show_toast("The Crystal Golem wakes!")


## Knocked out: you're at the lift again. The golem goes back to sleep, whole.
func knocked_out() -> String:
	for node in get_tree().get_nodes_in_group("monster"):
		if node == golem or (node as Monster).kind == "crystal_slime" and MineGround.room_at((node as Monster).global_position) == "hall":
			node.queue_free()
	if not golem_down and enabled:
		_seat_golem()
	_tell()
	return ""


## The rooms' line at the top. The golem has a bar of its own (QuestHud).
func status() -> String:
	if not enabled or is_instance_valid(golem) and not golem.asleep:
		return ""
	var here := MineGround.room(MineGround.room_at(powers.player.global_position))
	if here.is_empty() or String(here[5]).is_empty():
		return ""
	var left := 0
	for node in get_tree().get_nodes_in_group("monster"):
		if node != golem and not node.is_queued_for_deletion() and MineGround.room_at((node as Monster).global_position) == here[0]:
			left += 1
	return "%s   %d left" % [here[5], left] if left > 0 else str(here[5])


func spawn(kind: String, at: Vector3, toughness := 1.0) -> Monster:
	var out := super(kind, at, toughness)
	out.hunter = kind != "crystal_golem" and MineGround.room_at(at) == "hall"
	return out
