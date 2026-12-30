class_name Swordplay
extends Node
## Swinging a sword: left, right, then overhead, one after another while you
## keep clicking. Hits what's in front of you and knocks pieces off veins.

const WAIT := 0.4
const REACH := 3.0
const KEEP := 1.1  # seconds before the next swing starts from the first again
## The body's move, the held sword's turn (from, to, in degrees), how hard.
const SWINGS := [
	["slash", Vector3(20, -60, -70), Vector3(-75, 60, 40), 1.0],
	["slash_back", Vector3(-70, 70, 75), Vector3(-60, -65, -50), 1.0],
	["slash_down", Vector3(55, 0, 0), Vector3(-110, 0, 0), 1.6],
]
const STRONG_FOR := 60.0

var player: CharacterBody3D
var strong_until := 0.0
var _cool := 0.0
var _step := 0
var _since := 9.0
var _tween: Tween


func _init(owner_player: CharacterBody3D) -> void:
	name = "Swordplay"
	player = owner_player


func _physics_process(delta: float) -> void:
	_cool -= delta
	_since += delta


func is_strong() -> bool:
	return Time.get_ticks_msec() / 1000.0 < strong_until


func swing(id: String) -> bool:
	var powers: Powers = player.powers
	if _cool > 0.0 or powers == null or player.swimming or player.gliding or player.climbing:
		return false
	if powers.main.is_indoors(player.global_position):
		player.toast("Not in the house! Take it outside.")
		return false
	if _since > KEEP:
		_step = 0
	var blow: Array = SWINGS[_step]
	_cool = WAIT * (1.35 if _step == 2 else 1.0)
	_since = 0.0
	var sword: Dictionary = ItemDB.SWORDS[id]
	player.body_look.act(blow[0])
	_turn_in_hand(blow)
	_step_in(powers)
	Sfx.play_at(player, "swing", -6.0, [1.0, 1.12, 0.85][_step])
	var damage := float(sword["damage"]) * float(blow[3]) * (1.5 if is_strong() else 1.0)
	var push := 7.0 if _step == 2 else 3.5
	_step = (_step + 1) % SWINGS.size()
	get_tree().create_timer(0.1, false, true).timeout.connect(_land.bind(damage, push, sword))
	return true


func _land(damage: float, push: float, sword: Dictionary) -> void:
	var powers: Powers = player.powers
	var from: Vector3 = player.head.global_position
	var dir := powers.look()
	_draw_arc(from, dir, sword["colour"])
	var struck := powers.targets_near(from, REACH).filter(func(thing: Node3D) -> bool: return thing.has_method("hurt") and _ahead(from, dir, thing.call("centre")))
	powers.cone(REACH, 0.35, damage, push, "")
	for vein: OreVein in get_tree().get_nodes_in_group("vein"):
		var at := vein.global_position + Vector3(0, 0.6, 0)
		if at.distance_to(from) < REACH + 0.4 and _ahead(from, dir, at):
			vein.chip(player)
			break
	if not struck.is_empty():
		_stop_on(struck, damage)
		Sfx.play_at(player, "clang", -10.0, randf_range(0.9, 1.1))
		powers.shake(0.15)


## A swing that would just miss carries you a step closer.
func _step_in(powers: Powers) -> void:
	if not Polish.on or not player.is_on_floor():
		return
	var at := Polish.step_to(player.global_position, powers.look(), powers.targets_near(player.head.global_position, REACH + 1.6))
	if at.is_finite():
		player.step_towards(at)


## The blade, your body and what it hit all stop for a moment.
func _stop_on(struck: Array, damage: float) -> void:
	if not Polish.on:
		return
	var alive := struck.filter(func(thing: Variant) -> bool: return is_instance_valid(thing) and not (thing as Node).is_queued_for_deletion())
	var heavy := _step == 0  # the overhead one was just swung
	Polish.hit_stop(alive, player.body_look, heavy)
	if _tween and _tween.is_running():
		var held := _tween
		held.pause()
		get_tree().create_timer(Polish.HIT_STOP * (1.7 if heavy else 1.0), false, true).timeout.connect(func() -> void:
			if held.is_valid():
				held.play())
	if damage > 0.0 and heavy:
		player.powers.shake(0.15)


static func _ahead(from: Vector3, dir: Vector3, at: Vector3) -> bool:
	return at.distance_to(from) < 1.2 or (at - from).normalized().dot(dir) > 0.35


## A bright crescent where the blade went.
func _draw_arc(from: Vector3, dir: Vector3, colour: Color) -> void:
	var blow := (_step + 2) % 3  # the one just swung
	var side := dir.cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = player.global_basis.x
	var up := side.cross(dir)
	var tilt: float = [-0.45, 0.35, 1.45][blow]
	var arc := PowerFx.plain(_crescent(), PowerFx.glow(colour, 0.75))
	player.powers.root.add_child(arc)
	arc.layers = PowerFx.LAYERS
	var flat := Basis(side, up, -dir)
	# Set off from your eyes and leaning up, or you'd see it edge on.
	var turned := flat * Basis(Vector3.BACK, tilt)
	arc.global_transform = Transform3D(turned * Basis(Vector3.RIGHT, 0.35), from - turned.y * 0.6 + dir * 0.35)
	arc.scale = Vector3.ONE * 0.75
	var tween := arc.create_tween()
	tween.tween_property(arc, "scale", Vector3.ONE * 1.1, 0.16)
	tween.parallel().tween_property(arc.material_override, "albedo_color:a", 0.0, 0.16)
	tween.tween_callback(arc.queue_free)


static var _arc: ArrayMesh

## Lying flat, its belly pointing -z.
static func _crescent() -> ArrayMesh:
	if _arc:
		return _arc
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 14
	for k in steps:
		var points: Array[Vector3] = []
		for t: float in [float(k) / steps, float(k + 1) / steps]:
			var way := Vector3(sin(lerpf(-1.25, 1.25, t)), 0, -cos(lerpf(-1.25, 1.25, t)))
			points.append(way * 2.0)
			points.append(way * (2.0 - 0.5 * sin(PI * t)))
		for i: int in [0, 1, 2, 2, 1, 3, 0, 2, 1, 2, 3, 1]:  # both sides
			tool.add_vertex(points[i])
	_arc = tool.commit()
	return _arc


func _turn_in_hand(blow: Array) -> void:
	var held: Node3D = player.hand_model()
	if held == null:
		return
	if _tween:
		_tween.kill()
	var home: Vector3 = player.SWORD_TURN
	var from: Vector3 = blow[1] * PI / 180.0
	var to: Vector3 = blow[2] * PI / 180.0
	_tween = held.create_tween()
	_tween.tween_property(held, "rotation", home + from * 0.6, 0.06)
	_tween.parallel().tween_property(held, "position", player.HAND_POSITION + Vector3(-from.y * 0.1, 0.12, 0.05), 0.06)
	_tween.tween_property(held, "rotation", home + to, 0.1).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(held, "position", player.HAND_POSITION + Vector3(-to.y * 0.35 - 0.15, 0.05, -0.15), 0.1)
	_tween.tween_property(held, "rotation", home, 0.2)
	_tween.parallel().tween_property(held, "position", player.HAND_POSITION, 0.2)
