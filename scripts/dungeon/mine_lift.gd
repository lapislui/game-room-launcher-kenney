class_name MineLift
extends StaticBody3D
## The cage between the Guild and the mine. "down" is in the Guild, "up" at
## the mine's landing, "out" in the golem's hall (it works once it's beaten).

var kind := "down"


static func make(which: String) -> MineLift:
	var lift := MineLift.new()
	lift.kind = which
	lift.name = "MineLift_" + which
	var size := 0.88
	lift.add_child(MineKit.model("lift", size))
	lift.add_child(Build.box_shape(Vector3(2.2, 2.7, 0.16), Vector3(0, 1.35, 1.0)))  # its back; the open side faces -z
	for side: float in [-1.0, 1.0]:
		lift.add_child(Build.box_shape(Vector3(0.16, 2.7, 2.2), Vector3(side * 1.0, 1.35, 0)))
	lift.add_child(Build.box_shape(Vector3(2.2, 0.08, 2.2), Vector3(0, 0.04, 0)))
	var light := OmniLight3D.new()
	light.light_color = Mine.WARM
	light.light_energy = 0.7
	light.omni_range = 5.0
	light.position = Vector3(0, 2.0, -0.4)
	lift.add_child(light)
	return lift


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	match kind:
		"down":
			return "[E]  Take the lift down to the Crystal Mine"
		"up":
			return "[E]  Take the lift up to the Guild"
	return "[E]  Take the lift up to the Guild" if _works() else "The lift's winch is jammed. It won't move with that golem stamping about."


func use(player: Node) -> void:
	if _works():
		player.powers.main.take_lift(kind == "down")
	else:
		player.toast("The lift won't move with that golem stamping about.")


func _works() -> bool:
	var den := get_tree().get_first_node_in_group("den") as MineMonsters
	return kind != "out" or den == null or den.golem_down
