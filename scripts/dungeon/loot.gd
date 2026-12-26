class_name Loot
extends Node3D
## Something a monster, a chest or a vein gave up: it hops out, then flies to
## you and into your backpack.

const PULL := 6.0  # this near, it comes to you
const WAIT := 0.55

var id := ""
var count := 1
var _player: CharacterBody3D
var _speed := Vector3.ZERO
var _floor := 0.0
var _age := 0.0
var _taken := false


## loot: item -> how many.
static func scatter(parent: Node3D, at: Vector3, loot: Dictionary, player: CharacterBody3D, floor_y: float) -> void:
	for item: String in loot:
		if int(loot[item]) <= 0:
			continue
		var out := Loot.new()
		out.id = item
		out.count = int(loot[item])
		out._player = player
		out._floor = floor_y
		var way := Vector2.from_angle(randf() * TAU) * randf_range(0.8, 2.2)
		out._speed = Vector3(way.x, randf_range(4.0, 5.5), way.y)
		parent.add_child(out)
		out.global_position = at


func _ready() -> void:
	add_to_group("loot")
	var look := ItemDB.model(id)
	look.scale *= 0.55 if ItemDB.SWORDS.has(id) else 1.8
	add_child(look)
	Placeable.apply_layer(self, DayNight.OUTSIDE)


func _physics_process(delta: float) -> void:
	_age += delta
	rotation.y += delta * 4.0
	if _age < WAIT or global_position.distance_to(_player.global_position) > PULL and _age < 20.0:
		_speed.y -= 14.0 * delta
		global_position += _speed * delta
		if global_position.y < _floor + 0.1:
			global_position.y = _floor + 0.1
			_speed = Vector3(_speed.x * 0.4, absf(_speed.y) * 0.35, _speed.z * 0.4)
		return
	var goal := _player.global_position + Vector3(0, 1.0, 0)
	global_position = global_position.move_toward(goal, delta * (6.0 + _age * 8.0))
	if global_position.distance_to(goal) < 0.35:
		take()


## Into the backpack (also when you leave with some still in the air).
func take() -> void:
	if _taken:
		return
	_taken = true
	_player.give(id, count)
	var quests: Quests = _player.powers.main.quests
	quests.picked_up(id, count)
	Sfx.play_at(_player, "coin" if id == "coin" else "pickup", -8.0, randf_range(0.95, 1.1))
	queue_free()
