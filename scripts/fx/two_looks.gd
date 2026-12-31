class_name TwoLooks
extends Node3D
## A thing with a drawn model and a lifelike one for High graphics. The
## lifelike one is only loaded while High is on. Both fill the same space, so
## collision and whatever stands on it stay as they are.

var drawn: Node3D
var real: Node3D
var _make: Callable  # -> Node3D, or null if it can't be made


func _init(drawn_look: Node3D, make_real: Callable) -> void:
	drawn = drawn_look
	_make = make_real
	add_child(drawn)
	add_to_group("two_looks")


func _enter_tree() -> void:
	refresh()


## The one that suits the graphics setting (Realism.on).
func refresh() -> void:
	if Realism.on and real == null:
		real = _make.call()
		if real:
			_match(real)
			add_child(real)
	elif not Realism.on and real:
		real.free()
		real = null
	drawn.visible = real == null


## On the same layers (indoors, outdoors), seen from as far, as the drawn one.
func _match(node: Node3D) -> void:
	var like := drawn as GeometryInstance3D
	if like == null:
		like = drawn.find_children("*", "GeometryInstance3D", true, false).front()
	if like == null:
		return
	var all := node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		all.append(node)
	for mesh: GeometryInstance3D in all:
		mesh.layers = like.layers
		mesh.cast_shadow = like.cast_shadow
		mesh.visibility_range_end = like.visibility_range_end
		mesh.visibility_range_end_margin = like.visibility_range_end_margin


## A model stretched to fill `box`.
static func fit(node: Node3D, box: AABB) -> Node3D:
	var own := Materials.mesh_bounds(node)
	var holder := Node3D.new()
	var by := box.size / own.size
	node.scale *= by
	node.position = box.position - own.position * by + node.position * by
	holder.add_child(node)
	return holder
