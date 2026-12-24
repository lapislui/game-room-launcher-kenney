class_name ShadowAlly
extends Node3D
## A beaten monster's shadow, on your side. It goes for the nearest monster and
## keeps near you otherwise.

const SEES := 24.0

var powers: Powers
var kind := "slime"
var _cool := 0.5
var _body: MonsterLook
var _age := randf() * 6.0


func _ready() -> void:
	add_to_group("shadow_ally")
	Monster.dress(self, kind, Color(0.16, 0.1, 0.34), Color(0.6, 0.45, 1.0), true)
	_body = get_node_or_null("Body") as MonsterLook
	var smoke := PowerFx.particles(Color(0.3, 0.2, 0.7), 14, 0.8, 0.12, 0.9)
	smoke.gravity = Vector3(0, 1.5, 0)
	smoke.position.y = 0.6
	add_child(smoke)
	Placeable.apply_layer(self, DayNight.OUTSIDE)


func _physics_process(delta: float) -> void:
	var monsters: Monsters = powers.main.monsters
	if monsters.frozen:
		if _body:
			_body.pause()
		return
	_age += delta
	_cool -= delta
	var stats: Dictionary = Monster.KINDS[kind]
	var foe := monsters.nearest(global_position, SEES)
	var you := powers.player.global_position
	if global_position.distance_to(you) > 45.0:  # left behind: it comes up out of your shadow
		global_position = you + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
	var goal := foe.global_position if foe else you + powers.player.global_basis.z * 3.0  # behind you, out of the way
	var near := float(stats["size"]) + (foe.size() + 0.6 if foe else 3.0)
	var to := goal - global_position
	to.y = 0.0
	if to.length() > near:
		global_position += to.normalized() * minf(to.length() - near, 7.0 * delta)
	if _body:
		_body.animate(delta, 4.0 if to.length() > near else 0.0)
	if to.length() > 0.2:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), clampf(delta * 8.0, 0.0, 1.0))
	var float_up := 1.6 if Monster.flies(kind) else 0.0
	global_position.y = lerpf(global_position.y, maxf(monsters.ground(global_position), Island.SEA_LEVEL) + float_up + (0.0 if _body else absf(sin(_age * 5.0)) * 0.15), clampf(delta * 8.0, 0.0, 1.0))
	if foe and _cool <= 0.0 and to.length() <= near + 0.4:
		_cool = 1.0
		if _body:
			_body.act("attack")
		var hard := 2.0 if powers.forms.domain_left > 0.0 else 1.0
		foe.hurt((float(stats["damage"]) + 6.0) * hard, to.normalized() * 3.0, "")
		PowerFx.burst(get_parent(), foe.centre(), Color(0.5, 0.35, 1.0), 12, 4.0)
