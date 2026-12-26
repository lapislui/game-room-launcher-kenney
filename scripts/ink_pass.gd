class_name InkPass
extends MeshInstance3D
## The ink lines round everything: one pass over the picture that looks for
## edges in how far away things are. Costs the same however much is on screen.


func _init() -> void:
	name = "InkPass"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ink_pass.gdshader")
	mat.render_priority = -100  # before flames and glass, which go over the lines
	quad.material = mat
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)  # never culled
