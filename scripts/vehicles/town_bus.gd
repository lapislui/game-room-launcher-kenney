class_name TownBus
extends AnimatableBody3D
## The town's omnibus (tools/town/vehicles.py; box-built if its file is missing) that
## ServiceFleet drives round its loop of stops. Waiting at a stop, E gets you
## on: you sit by a window and ride along (the bus carries you), and standing
## up gets you off on the pavement side, best done at a stop.

const LENGTH := 9.0
const WIDTH := 2.4
const HEIGHT := 3.0
const FLOOR := 0.55  # the floor inside, over the road
const ROUTE_NAME := "TOWN LOOP"

const MODEL := Drawn.MODELS + "vehicles/bus.glb"

var traffic: TownTraffic
var vehicle: TownTraffic.Vehicle
var stop_names: Array[String] = []  # by stop index, from the fleet
var next_stop := ""
var rider: Node = null
var _last_yaw := 0.0


## The bus body, built along +z (the Car Kit's way round), origin at the
## middle of the floor plan on the road.
static func build_model() -> Node3D:
	var drawn := TownTraffic.car_model(MODEL)
	if drawn == null:
		return _box_model()
	var board := _route_label()
	board.scale = Vector3.ONE / TownTraffic.SCALE
	board.modulate = Color(0.93, 0.76, 0.42)
	board.position = Vector3(0, 2.64, 3.52) / TownTraffic.SCALE
	drawn.add_child(board)
	return drawn


static func _route_label() -> Label3D:
	var label := Label3D.new()
	label.text = ROUTE_NAME
	label.font_size = 40
	label.pixel_size = 0.004
	label.modulate = Color(0.1, 0.05, 0.0)
	label.outline_size = 0
	return label


static func _box_model() -> Node3D:
	var model := Node3D.new()
	model.name = "Model"
	var paint := Build.material(Color(0.12, 0.55, 0.62), 0.5, 0.1)
	var cream := Build.material(Color(0.95, 0.92, 0.82), 0.6)
	var glass := Build.material(Color(0.12, 0.18, 0.24, 0.45), 0.1, 0.3)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var dark := Build.material(Color(0.1, 0.1, 0.11), 0.7)
	var seat := Build.material(Color(0.7, 0.2, 0.2), 0.8)
	for mat: StandardMaterial3D in [paint, cream, glass, dark, seat]:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # walls seen from inside too
	var half_l := LENGTH / 2.0
	var half_w := WIDTH / 2.0
	var window_low := 1.35
	var window_high := 2.55
	# Floor, skirt and roof.
	model.add_child(Build.box_mesh(Vector3(WIDTH, 0.12, LENGTH), dark, Vector3(0, FLOOR - 0.06, 0)))
	for side: float in [-1.0, 1.0]:
		model.add_child(Build.box_mesh(Vector3(0.06, window_low - 0.25, LENGTH), paint, Vector3(side * half_w, (window_low + 0.25) / 2.0, 0)))
		model.add_child(Build.box_mesh(Vector3(0.05, window_high - window_low, LENGTH - 0.3), glass, Vector3(side * half_w, (window_low + window_high) / 2.0, 0)))
		model.add_child(Build.box_mesh(Vector3(0.07, HEIGHT - window_high, LENGTH), cream, Vector3(side * half_w, (window_high + HEIGHT) / 2.0, 0)))
		for k in 5:  # pillars between the windows
			model.add_child(Build.box_mesh(Vector3(0.08, window_high - window_low, 0.18), paint, Vector3(side * half_w, (window_low + window_high) / 2.0, -half_l + 0.15 + k * (LENGTH - 0.3) / 4.0)))
	model.add_child(Build.box_mesh(Vector3(WIDTH + 0.06, 0.14, LENGTH + 0.06), cream, Vector3(0, HEIGHT + 0.07, 0)))
	for end: float in [-1.0, 1.0]:
		model.add_child(Build.box_mesh(Vector3(WIDTH, window_low - 0.25, 0.06), paint, Vector3(0, (window_low + 0.25) / 2.0, end * half_l)))
		model.add_child(Build.box_mesh(Vector3(WIDTH - 0.2, window_high - window_low, 0.05), glass, Vector3(0, (window_low + window_high) / 2.0, end * half_l)))
		model.add_child(Build.box_mesh(Vector3(WIDTH, HEIGHT - window_high, 0.07), cream, Vector3(0, (window_high + HEIGHT) / 2.0, end * half_l)))
	# The route board over the windscreen.
	var board := Build.box_mesh(Vector3(1.6, 0.26, 0.04), Build.glow_material(Color(1.0, 0.7, 0.15), 1.6), Vector3(0, window_high + 0.22, half_l + 0.04))
	model.add_child(board)
	var label := _route_label()
	label.position = Vector3(0, window_high + 0.22, half_l + 0.07)
	model.add_child(label)
	# Seats in pairs either side of the aisle.
	var row := -half_l + 1.6
	while row < half_l - 1.4:
		for side: float in [-1.0, 1.0]:
			model.add_child(Build.box_mesh(Vector3(0.85, 0.12, 0.45), seat, Vector3(side * 0.62, FLOOR + 0.42, row)))
			model.add_child(Build.box_mesh(Vector3(0.85, 0.55, 0.08), seat, Vector3(side * 0.62, FLOOR + 0.72, row - 0.24)))
		row += 1.1
	# Wheels.
	for z: float in [-half_l + 1.6, half_l - 1.7]:
		for side: float in [-1.0, 1.0]:
			var wheel := Build.cylinder_mesh(0.48, 0.32, dark, Vector3(side * (half_w - 0.12), 0.48, z))
			wheel.rotation.z = PI / 2.0
			model.add_child(wheel)
	return model


## Every physics step the bus is moved: bring the rider along, turning with it.
func carry_rider() -> void:
	var yaw := rotation.y
	if rider != null and is_instance_valid(rider) and rider.get("seated_on") == self:
		rider.global_position = get_seat_feet()
		rider.rotation.y += wrapf(yaw - _last_yaw, -PI, PI)
	elif rider != null:
		rider = null
	_last_yaw = yaw


func at_stop() -> bool:
	return vehicle != null and vehicle.in_use and vehicle.halt_at < INF and vehicle.dwell > 0.0


func get_prompt() -> String:
	if rider != null or not at_stop():
		return ""
	return "[E]  Ride the bus (next stop: %s)" % next_stop if next_stop != "" else "[E]  Ride the bus"


func use(player: Node) -> void:
	if not at_stop() or player.get("driving") != null:
		return
	rider = player
	_last_yaw = rotation.y
	player.sit(self)


# The chair interface the player sits with.

func get_seat_feet() -> Vector3:
	return global_transform * Vector3(0.62, FLOOR + 0.05, LENGTH / 2.0 - 2.7)


func get_seat_yaw() -> float:
	return rotation.y + PI  # the player looks down -z: face the front


## Off on the pavement side (the bus drives on the right: its -x side).
func get_stand_point() -> Vector3:
	var out := global_transform * Vector3(-(WIDTH / 2.0 + 1.6), 0.0, LENGTH / 2.0 - 2.0)
	return Vector3(out.x, Island.FLAT + 0.25, out.z)
