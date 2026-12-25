class_name HomeDoor
extends StaticBody3D
## The island house's front door. Your rooms are on the moon now, so it leads
## there.


func _init() -> void:
	name = "HomeDoor"
	var wide := HouseExterior.FRONT_DOOR_WIDTH
	var tall := HouseExterior.FRONT_DOOR_HEIGHT
	add_child(Build.box_mesh(Vector3(wide, tall, 0.05), Build.material(Color(0.2, 0.12, 0.3), 0.5), Vector3(0, tall / 2.0, 0.03)))
	add_child(Build.box_mesh(Vector3(wide - 0.3, 0.05, 0.02), Build.glow_material(Color(0.6, 0.4, 1.0), 1.6), Vector3(0, tall * 0.72, 0.065)))
	add_child(Build.sphere_mesh(0.045, Build.material(Color(0.85, 0.7, 0.35), 0.3, 0.8), Vector3(wide / 2.0 - 0.12, 1.02, 0.09)))
	add_child(Build.box_shape(Vector3(wide, tall, 0.1), Vector3(0, tall / 2.0, 0.03)))


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return "[E]  Go home to the moon"


func use(player: Node) -> void:
	player.travel(Planets.MOON, true)
