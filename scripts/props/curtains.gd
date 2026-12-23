class_name Curtains
extends StaticBody3D
## A pair of heavy purple blackout curtains on a rail over a window. E draws
## them open or shut; main.gd also shuts them at nightfall and when a game
## starts, and opens them in the morning (you can always change them back).
## The body's thin box over the window is what you look at to use them.
## Its front (+Z) faces into the room. Call setup() before adding to the tree.

const COLOUR := Color(0.24, 0.1, 0.38)
const PLEATS := 7  # folds per panel
const OPEN_SHARE := 0.2  # how much of its half a drawn-back panel still covers
const SLIDE_TIME := 0.6

var is_open := true
var width := 1.2
var height := 1.3
var _panels: Array[Node3D] = []  # pivots at the outer edges; scaled along x to open
var _tween: Tween


## `w`, `h`: the window opening. The curtains hang a little wider and longer.
## `below`: how far past the sill they hang.
func setup(w: float, h: float, start_open := true, below := 0.15) -> void:
	width = w
	height = h
	is_open = start_open
	var cloth := Build.material(COLOUR, 0.95)
	var cloth_dark := Build.material(COLOUR.darkened(0.3), 0.95)
	var metal := Build.material(Color(0.12, 0.12, 0.14), 0.4, 0.6)
	var span := w + 0.3
	var drop := h + 0.2 + below
	var top := h / 2.0 + 0.2
	add_child(Build.box_mesh(Vector3(span + 0.1, 0.03, 0.03), metal, Vector3(0, top + 0.03, 0.02)))  # rail
	for side: float in [-1.0, 1.0]:
		add_child(Build.box_mesh(Vector3(0.05, 0.05, 0.05), metal, Vector3(side * (span / 2.0 + 0.06), top + 0.03, 0.02)))  # finials
		var pivot := Node3D.new()
		pivot.name = "Left" if side < 0.0 else "Right"
		pivot.position = Vector3(side * span / 2.0, top, 0.06)
		add_child(pivot)
		var half := span / 2.0
		var fold := half / PLEATS
		for k in PLEATS:
			# Pleats alternate in and out, so the cloth reads as folded.
			var x := -side * (fold * (k + 0.5))
			var depth := 0.035 if k % 2 == 0 else 0.0
			pivot.add_child(Build.box_mesh(Vector3(fold * 1.02, drop, 0.025), cloth if k % 2 == 0 else cloth_dark, Vector3(x, -drop / 2.0, depth)))
		_panels.append(pivot)
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(Build.box_shape(Vector3(span, drop, 0.06), Vector3(0, top - drop / 2.0, 0.06)))
	_apply(1.0 if is_open else 0.0, false)


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("curtains")


func get_prompt() -> String:
	return "[E]  Close curtains" if is_open else "[E]  Open curtains"


func use(_player: Node) -> void:
	set_open(not is_open)


func set_open(open: bool, animate := true) -> void:
	if open == is_open and animate:
		return
	is_open = open
	if animate and is_inside_tree():
		Sfx.play_at(self, "drawer", -8.0, 0.7)
	_apply(1.0 if open else 0.0, animate and is_inside_tree())


## 0 shut .. 1 drawn back.
func _apply(amount: float, animate: bool) -> void:
	var squeeze := lerpf(1.0, OPEN_SHARE, amount)
	if _tween:
		_tween.kill()
	if not animate:
		for pivot in _panels:
			pivot.scale.x = squeeze
		return
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for pivot in _panels:
		_tween.tween_property(pivot, "scale:x", squeeze, SLIDE_TIME)


## How much of the window the cloth covers now (0 open .. 1 shut): for tests.
func cover() -> float:
	if _panels.is_empty():
		return 0.0
	return clampf((_panels[0].scale.x - OPEN_SHARE) / (1.0 - OPEN_SHARE), 0.0, 1.0)
