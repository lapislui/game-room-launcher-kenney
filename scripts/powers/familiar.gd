class_name Familiar
extends Node3D
## A little spirit fox that floats at your shoulder and goes for the nearest
## monster by itself.

const SEES := 22.0
const EVERY := 0.9

var powers: Powers
var kind := "summon"  # which fox: the form that called it
var colour := Color(0.55, 1.0, 0.8)
var great_left := 0.0  # seconds left of being huge
var _cool := 0.0
var _age := 0.0


func _ready() -> void:
	name = "Familiar"
	var fur := PowerFx.glow(colour)
	var pale := PowerFx.glow(Color(0.92, 1.0, 0.97))
	var dark := PowerFx.glow(Color(0.08, 0.2, 0.18))
	scale = Vector3.ONE * 0.8
	add_child(Build.box_mesh(Vector3(0.18, 0.16, 0.34), fur))
	add_child(Build.box_mesh(Vector3(0.22, 0.2, 0.18), fur, Vector3(0, 0.12, -0.24)))
	add_child(Build.box_mesh(Vector3(0.09, 0.07, 0.1), pale, Vector3(0, 0.07, -0.37)))
	for side: float in [-1.0, 1.0]:
		add_child(Build.box_mesh(Vector3(0.06, 0.12, 0.04), fur, Vector3(side * 0.08, 0.27, -0.22), Vector3(0, 0, -side * 0.2)))
		add_child(Build.box_mesh(Vector3(0.03, 0.04, 0.02), dark, Vector3(side * 0.06, 0.15, -0.335)))
	for k in 3:  # three tails
		add_child(Build.box_mesh(Vector3(0.08, 0.08, 0.32), pale if k == 1 else fur, Vector3((k - 1) * 0.1, 0.1, 0.28), Vector3(0.5, (k - 1) * 0.5, 0)))
	Placeable.apply_layer(self, PowerFx.LAYERS)
	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = 0.7
	light.omni_range = 4.0
	light.light_cull_mask = PowerFx.LAYERS
	add_child(light)


func _physics_process(delta: float) -> void:
	_age += delta
	_cool -= delta
	great_left = maxf(0.0, great_left - delta)
	var size := lerpf(scale.x, 5.0 if great_left > 0.0 else 0.8, clampf(delta * 5.0, 0.0, 1.0))
	if kind == "summon_guard" and powers.vitals.health < Vitals.FULL:
		powers.vitals.heal(4.0 * delta)
	var player := powers.player
	var want := player.global_transform * (Vector3(1.6, 1.75 + sin(_age * 2.2) * 0.12, -2.6) if great_left <= 0.0 else Vector3(3.6, 2.6 + sin(_age * 2.2) * 0.3, -6.0))
	global_position = want if global_position.distance_to(want) > 40.0 else global_position.lerp(want, clampf(delta * 5.0, 0.0, 1.0))
	var prey := nearest()
	var face := prey.centre() if prey else global_position + player.global_basis * Vector3(0, 0, -4)
	if Vector2(face.x - global_position.x, face.z - global_position.z).length() > 0.2:
		look_at(face)
	scale = Vector3.ONE * size  # look_at forgets it
	if prey and _cool <= 0.0:
		attack_at(prey.centre())


func nearest() -> Monster:
	return (powers.main.monsters as Monsters).nearest(powers.player.global_position, SEES)


func attack_at(at: Vector3) -> void:
	var great := great_left > 0.0
	_cool = 0.45 if great else EVERY
	var shot := PowerBolt.make(powers, global_position, (at - global_position).normalized() * 26.0, colour, 0.4 if great else 0.12, {"summon_ember": "fire", "summon_frost": "spear"}.get(kind, "orb"), {"summon_ember": "fire", "summon_frost": "ice"}.get(kind, "star"))
	shot.damage = 42.0 if great else 12.0
	shot.radius = 3.0 if great else 1.2
	shot.boom = great
	shot.effect = {"summon_ember": "burn", "summon_frost": "slow"}.get(kind, "")


## Huge for a while, and it hits like it.
func grow(seconds: float) -> void:
	great_left = seconds
	_cool = 0.6
	PowerFx.burst(get_parent(), global_position, colour, 50, 9.0, 0.2, 0.9, "star")


func leave() -> void:
	PowerFx.burst(get_parent(), global_position, colour, 30, 4.0)
	queue_free()
