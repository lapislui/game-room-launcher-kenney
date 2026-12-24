class_name PowerBlock
extends StaticBody3D
## Something solid a power puts in the world for a while: a stone wall, a
## stone pillar or an ice floe. It sinks away by itself.

const LIFE := 14.0

var style := "rock"
var shade := Color(0.5, 0.45, 0.4)
var _left := LIFE


static func make(root: Node, xform: Transform3D, size: Vector3, mat: Material, round_shape := false, shape: Mesh = null) -> PowerBlock:
	var block := PowerBlock.new()
	block.add_to_group("power_block")
	var look: MeshInstance3D
	if round_shape:
		look = Build.cylinder_mesh(size.x / 2.0, size.y, mat)
		block.add_child(Build.cylinder_shape(size.x / 2.0, size.y))
	else:
		look = Build.box_mesh(size, mat)
		block.add_child(Build.box_shape(size))
	if shape:  # looks like this, still solid like the box or cylinder
		look.mesh = shape
		look.material_override = mat
	look.layers = PowerFx.LAYERS
	block.add_child(look)
	root.add_child(block)
	block.global_transform = xform
	# The look rises out of the ground; it's solid from the start.
	look.position.y = -size.y
	look.create_tween().tween_property(look, "position:y", 0.0, 0.2)
	return block


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		PowerFx.burst(get_parent(), global_position, shade, 14, 3.0, 0.2, 0.7, style)
		queue_free()
