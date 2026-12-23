class_name TrainingDummy
extends StaticBody3D
## A straw dummy to try your powers on. It rocks back when it's hit and shows
## how hard; it never breaks.

var hits := 0
var last_damage := 0.0
var _look := Node3D.new()
var _sway := Vector3.ZERO
var _sway_speed := Vector3.ZERO
var _label: Label3D
var _show := 0.0


func _ready() -> void:
	add_to_group("power_target")
	var straw := Build.material(Color(0.86, 0.72, 0.4), 0.95)
	var wood := Build.material(Color(0.42, 0.28, 0.17), 0.9)
	var red := Build.material(Color(0.85, 0.2, 0.2), 0.8)
	add_child(_look)
	_look.add_child(Build.cylinder_mesh(0.05, 1.7, wood, Vector3(0, 0.85, 0)))
	_look.add_child(Build.cylinder_mesh(0.22, 0.7, straw, Vector3(0, 1.1, 0)))
	_look.add_child(Build.box_mesh(Vector3(1.1, 0.12, 0.12), straw, Vector3(0, 1.32, 0)))
	_look.add_child(Build.sphere_mesh(0.17, straw, Vector3(0, 1.66, 0)))
	_look.add_child(Build.box_mesh(Vector3(0.24, 0.24, 0.02), red, Vector3(0, 1.12, 0.22)))
	add_child(Build.cylinder_shape(0.25, 1.8, Vector3(0, 0.9, 0)))
	add_child(Build.box_shape(Vector3(1.1, 0.12, 0.12), Vector3(0, 1.32, 0)))
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 64
	_label.pixel_size = 0.004
	_label.outline_size = 14
	_label.position = Vector3(0, 2.2, 0)
	_label.visible = false
	add_child(_label)
	Placeable.apply_layer(self, DayNight.OUTSIDE)


func centre() -> Vector3:
	return global_position + Vector3(0, 1.1, 0)


func size() -> float:
	return 0.4


func hurt(amount: float, push: Vector3, _effect: String) -> void:
	hits += 1
	last_damage = amount
	var local := global_basis.inverse() * push
	_sway_speed += Vector3(local.z, 0, -local.x).limit_length(14.0) * 0.5 + Vector3(1.5, 0, 0)
	_label.text = str(roundi(amount))
	_label.visible = true
	_show = 1.2


## Whirlwinds and gravity only rattle it: it's staked down.
func carry(speed: Vector3, _seconds: float) -> void:
	_sway_speed += Vector3(speed.z, 0, -speed.x) * 0.02


func _physics_process(delta: float) -> void:
	_sway_speed += (-_sway * 60.0 - _sway_speed * 4.0) * delta
	_sway = (_sway + _sway_speed * delta).limit_length(0.9)
	_look.rotation = _sway
	if _show > 0.0:
		_show -= delta
		_label.visible = _show > 0.0
