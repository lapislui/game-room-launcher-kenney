class_name ParkedCar
extends StaticBody3D
## A town car parked on a driveway pad beside the pavement. E borrows it: it
## turns into a real car you drive (TownTraffic.borrow), with whatever fuel
## its owner left in it, and goes back to the town once you've left it.

var model_path := ""
var kind := ""  # "taxi", "suv luxury"...
var spot := -1  # index into TrafficLanes.parking_spots()
var traffic: Node = null  # the TownTraffic that owns it


func setup(owner_traffic: Node, path: String, spot_index: int) -> void:
	traffic = owner_traffic
	model_path = path
	spot = spot_index
	kind = path.get_file().get_basename().replace("-", " ")
	name = "Parked%d" % spot_index
	add_to_group("interactable")
	var model := TownTraffic.car_model(path)
	if model == null:
		return
	add_child(model)
	var box := TownTraffic.model_box(model)
	add_child(Build.box_shape(Vector3(box.size.x, box.size.y * 0.8, box.size.z), Vector3(0, box.size.y * 0.42, box.get_center().z)))


func get_prompt() -> String:
	return "[E]  Borrow the %s (leave it anywhere when you're done)" % kind


func use(player: Node) -> void:
	if player.get("held") != null:
		return
	traffic.borrow(self, player)
