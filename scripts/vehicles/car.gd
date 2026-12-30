class_name Car
extends VehicleBody3D
## The sports car in the garage. E gets you in; W/S drive and brake (and
## reverse), A/D steer, Space is the handbrake, C swaps the cockpit and chase
## cameras, L the headlights, R the radio, E gets you out once it's stopped.
## Things you're carrying can be put in it (E while looking at it) and ride
## along on the passenger seat. It runs on fuel: fill up at the station in
## town, or pour in the jerrycan from the garage.
##
## Arcade handling: grippy tyres, low body roll, extra downforce, speed-
## sensitive steering, and it rights itself if it ends up on its roof.

signal entered(player: Node)
signal exited(player: Node)

const LENGTH := 4.4
const WIDTH := 1.9
const MAX_ENGINE_FORCE := 3400.0
const MAX_BRAKE := 120.0
const TOP_SPEED := 38.0  # m/s, about 137 km/h
const MAX_STEER := 0.48
const MIN_STEER := 0.12  # at top speed
const FUEL_CAPACITY := 40.0  # litres
## Litres per second: idling, and extra at full throttle (a full tank is
## about four and a half minutes flat out).
const FUEL_IDLE := 0.02
const FUEL_THROTTLE := 0.13
const EXIT_SPEED := 2.5
const CARGO_SLOTS := 4
const BOOT_SLOTS := 12
const CRASH_SPEED := 7.0  # m/s lost in one step: a crash that dents the car
const REPAIR_AMOUNT := 0.5
const PAINT := Color(0.42, 0.08, 0.72)
const GLOW := Color(0.1, 0.9, 1.0)
## The body and wheels: the sports sedan from Kenney's Car Kit (CC0), scaled
## up from toy size. If the file is missing the car is built from boxes in
## code instead (_build_body), so the game still runs.
const MODEL_PATH := "res://assets/models/kenney_car_kit/sedan-sports.glb"
const MODEL_SCALE := 1.3  # roof stays below eye height, so the rack is in reach
const WHEEL_Y := -0.05  # height of the wheel hubs, in the car's own space
const WHEEL_REST := 0.14

## Which Car Kit model the body is (yours is the sports sedan; town cars you
## borrow are whatever was parked).
var model_path := MODEL_PATH
## A town car you borrowed: it goes back where it came from once you leave it.
var borrowed := false
var fuel := 28.0
## 1 = like new. Dents from crashes take top speed and power away.
var condition := 1.0
## The boot: goods and pocketed things (Tab while looking at the car).
var boot := Inventory.new(BOOT_SLOTS)
var _last_velocity := Vector3.ZERO
var driver: Node = null
var headlights_on := false
var radio_on := false
var chase_camera := false
var cargo: Array[Pickable] = []
var _leaving: Array[Pickable] = []
var throttle_input := 0.0

var cockpit_camera: Camera3D
var follow_camera: Camera3D
var _speed_fov := 0.0  # extra field of view from speed
var _jolt := 0.0  # 0..1 after a crash, fading
var _cockpit_yaw := 0.0
var _cockpit_pitch := 0.0
var _headlights: Array[SpotLight3D] = []
var _headlight_glow: StandardMaterial3D
var _brake_glow: StandardMaterial3D
var _steering_wheel: Node3D
var _dash_label: Label3D
var _engine: AudioStreamPlayer3D
var _radio: AudioStreamPlayer3D
var _upside_down_time := 0.0
var _wheels: Array[VehicleWheel3D] = []
var _dash_timer := 0.0
## True when the body is the Kenney model, false for the built-in fallback.
var uses_model := false
# Size and shape, measured from the model (or the fallback's constants).
var _width := WIDTH
var _front := LENGTH / 2.0
var _back := -LENGTH / 2.0
var _roof := 0.8
var _lamp_y := 0.14
var _cabin_lift := 0.0  # seats, dash and eyes sit higher in the taller model
var _shell: Node3D  # the model's body, see-through from the driver's seat
var _cockpit_frame: Node3D  # roof, pillars and doors seen from the driver's seat
## One per wheel: position, radius, front (steers), mesh (the tyre to show).
var _wheel_specs: Array[Dictionary] = []


func _init(body_model := MODEL_PATH) -> void:
	model_path = body_model
	name = "Car"
	mass = 1150.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.25, 0.1)
	angular_damp = 1.2
	can_sleep = true
	add_to_group("interactable")
	add_to_group("car")
	if not _build_model_body():
		_build_body()
	_build_wheels()
	_build_cabin()
	_build_lights()
	_build_sound()


# ---------------------------------------------------------------- driving

func _physics_process(delta: float) -> void:
	_release_taken_cargo()
	var speed := linear_velocity.dot(global_basis.z)  # + forward, - reverse
	var steer_in := 0.0
	var throttle := 0.0
	var brake_in := 0.0
	var handbrake := false
	if driver and not driver.input_locked:
		var drive := clampf(Input.get_axis("move_back", "move_forward")
			+ Input.get_action_strength("car_throttle") - Input.get_action_strength("car_brake"), -1.0, 1.0)
		steer_in = Input.get_axis("move_right", "move_left")  # A turns left (+ steering is a left turn)
		handbrake = Input.is_action_pressed("jump")
		if drive > 0.0:
			throttle = drive if speed > -1.0 else 0.0
			brake_in = 1.0 if speed < -1.0 else 0.0
		elif drive < 0.0:
			# Brake while rolling forward, then reverse.
			if speed > 1.0:
				brake_in = -drive
			else:
				throttle = drive * 0.5
	if fuel <= 0.0:
		throttle = 0.0
	_check_crash()
	throttle *= 0.55 + 0.45 * condition  # a battered engine pulls less
	throttle_input = throttle
	var speed_share := clampf(absf(speed) / TOP_SPEED, 0.0, 1.0)
	engine_force = throttle * MAX_ENGINE_FORCE * (1.0 - speed_share * speed_share)
	brake = brake_in * MAX_BRAKE + (MAX_BRAKE * 0.6 if handbrake else 0.0)
	if driver == null:
		brake = 40.0  # parked: handbrake on
	elif throttle == 0.0 and brake_in == 0.0 and not handbrake:
		brake = 2.5  # off the pedals: engine braking, and it won't creep down a slope
	var max_steer := lerpf(MAX_STEER, MIN_STEER, speed_share)
	steering = move_toward(steering, steer_in * max_steer, delta * 2.6)
	if handbrake:
		for wheel in _wheels:
			if not wheel.use_as_steering:
				wheel.wheel_friction_slip = 1.4  # back end steps out
	else:
		for wheel in _wheels:
			wheel.wheel_friction_slip = 3.6

	# Arcade helpers: downforce, and bleeding off sideways slide.
	var on_ground := _wheels_on_ground() >= 3
	if on_ground:
		apply_central_force(-global_basis.y * linear_velocity.length_squared() * 2.2)
		var side := global_basis.x
		var slide := linear_velocity.dot(side)
		if not handbrake:  # as a force: writing linear_velocity here would fight the suspension
			apply_central_force(-side * slide * mass * 3.0)
	_burn_fuel(delta, throttle)
	_right_if_flipped(delta)
	if driver:
		_steering_wheel.rotation.z = -steering * 3.0
		_brake_glow.emission_energy_multiplier = 3.5 if brake > 10.0 or throttle < 0.0 else 1.2
	_engine.pitch_scale = 0.6 + speed_share * 1.6 + throttle * 0.15
	_engine.volume_db = -14.0 + throttle * 5.0 if driver else -80.0


func _process(delta: float) -> void:
	if driver == null:
		return
	if not chase_camera and not driver.input_locked:  # the right stick looks round the cabin
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if look != Vector2.ZERO:
			var turn := 2.2 * float(driver.get("sensitivity_scale")) * delta
			_cockpit_yaw = clampf(_cockpit_yaw - look.x * turn, -1.8, 1.8)
			_cockpit_pitch = clampf(_cockpit_pitch - look.y * turn, -1.0, 0.7)
			cockpit_camera.rotation = Vector3(_cockpit_pitch, PI + _cockpit_yaw, 0)
	_camera_feel(delta)
	if chase_camera:
		var behind := global_transform * Vector3(0, 2.1, -6.2)
		follow_camera.global_position = follow_camera.global_position.lerp(behind, clampf(delta * 6.0, 0.0, 1.0))
		follow_camera.look_at(global_position + Vector3(0, 0.9, 0) + global_basis.z * 2.0, Vector3.UP)
	_dash_timer -= delta
	if _dash_timer <= 0.0:
		_dash_timer = 0.2
		_dash_label.text = dashboard_text()


func _unhandled_input(event: InputEvent) -> void:
	if driver == null or driver.input_locked:
		return
	var motion := event as InputEventMouseMotion
	if motion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not chase_camera:
		var sensitivity := 0.0025 * float(driver.get("sensitivity_scale"))
		_cockpit_yaw = clampf(_cockpit_yaw - motion.relative.x * sensitivity, -1.8, 1.8)
		_cockpit_pitch = clampf(_cockpit_pitch - motion.relative.y * sensitivity, -1.0, 0.7)
		cockpit_camera.rotation = Vector3(_cockpit_pitch, PI + _cockpit_yaw, 0)
	elif event.is_action_pressed("car_camera"):
		toggle_camera()
	elif event.is_action_pressed("car_headlights"):
		toggle_headlights()
	elif event.is_action_pressed("car_radio"):
		toggle_radio()


## Speed you can feel: the view widens with speed, the cockpit hums with a
## faint road rumble, and a crash knocks it. Follows the head bob setting.
func _camera_feel(delta: float) -> void:
	var calm := not bool(driver.get("head_bob"))
	var share := 0.0 if calm else clampf(linear_velocity.length() / TOP_SPEED, 0.0, 1.0)
	_speed_fov = lerpf(_speed_fov, share * 14.0, clampf(delta * 3.0, 0.0, 1.0))
	cockpit_camera.fov = 78.0 + _speed_fov
	follow_camera.fov = 70.0 + _speed_fov * 0.8
	_jolt = move_toward(_jolt, 0.0, delta * 2.0)
	if calm:
		_jolt = 0.0
	var t := Time.get_ticks_msec() * 0.001
	var rumble := share * share * 0.004 + _jolt * _jolt * 0.03
	if not chase_camera:
		cockpit_camera.rotation = Vector3(_cockpit_pitch + sin(t * 53.0) * rumble, PI + _cockpit_yaw + sin(t * 47.0 + 1.1) * rumble * 0.6, sin(t * 31.0) * rumble * 0.5)


## A sudden stop at speed (hitting a wall or a tree) dents the car.
func _check_crash() -> void:
	var lost := (_last_velocity - linear_velocity).length()
	_last_velocity = linear_velocity
	if lost > CRASH_SPEED and driver:
		damage(clampf((lost - CRASH_SPEED) * 0.025, 0.0, 0.4))


func damage(amount: float) -> void:
	condition = clampf(condition - amount, 0.0, 1.0)
	Sfx.play_at(self, "thud", 0.0, 0.6)
	_jolt = clampf(_jolt + 0.3 + amount * 2.0, 0.0, 1.0)  # the view knocks with the hit


func accepts_tool(tool_id: String) -> bool:
	return tool_id == "repair_kit" and driver == null


## Tools used on the car from outside: the repair kit.
func use_tool(tool_id: String, player: Node) -> bool:
	if tool_id != "repair_kit" or driver:
		return false
	if condition >= 0.999:
		player.toast("The car doesn't need fixing.")
		return true
	condition = minf(1.0, condition + REPAIR_AMOUNT)
	player.consume_selected(1)
	Sfx.play_at(self, "drawer", -2.0, 0.7)
	player.toast("Fixed the car up: %d%% condition." % roundi(condition * 100.0))
	return true


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


func dashboard_text() -> String:
	var parts := ["%d km/h" % roundi(speed_kmh()), "FUEL %d%%" % roundi(fuel_share() * 100.0)]
	if fuel <= 0.0:
		parts[1] = "OUT OF FUEL"
	elif fuel_share() < 0.15:
		parts[1] += " LOW"
	if condition < 0.6:
		parts.append("DAMAGED %d%%" % roundi(condition * 100.0))
	if radio_on:
		parts.append("RADIO")
	return "   ".join(parts)


## Shown at the top of the screen while driving.
func get_driving_hint() -> String:
	var stop := "[E]  Get out" if linear_velocity.length() < EXIT_SPEED else "Stop to get out"
	return "%s      [{car_camera}]  Camera      [{car_headlights}]  Lights      [{car_radio}]  Radio      [Space]  Handbrake" % stop


func fuel_share() -> float:
	return fuel / FUEL_CAPACITY


func add_fuel(litres: float) -> float:
	var added := clampf(litres, 0.0, FUEL_CAPACITY - fuel)
	fuel += added
	return added


func _burn_fuel(delta: float, throttle: float) -> void:
	if driver == null or fuel <= 0.0:
		return
	fuel = maxf(0.0, fuel - (FUEL_IDLE + absf(throttle) * FUEL_THROTTLE) * delta)


func _wheels_on_ground() -> int:
	var count := 0
	for wheel in _wheels:
		if wheel.is_in_contact():
			count += 1
	return count


## On its roof or side for a couple of seconds: lift it and put it back on its wheels.
func _right_if_flipped(delta: float) -> void:
	if global_basis.y.dot(Vector3.UP) < 0.3 and linear_velocity.length() < 3.0:
		_upside_down_time += delta
		if _upside_down_time > 2.0:
			reset_upright()
	else:
		_upside_down_time = 0.0


func reset_upright() -> void:
	_upside_down_time = 0.0
	var forward := global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.01:
		forward = Vector3.FORWARD
	var upright := Basis.looking_at(-forward.normalized(), Vector3.UP)
	global_transform = Transform3D(upright, global_position + Vector3(0, 1.2, 0))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


# ---------------------------------------------------------------- getting in and out

func get_prompt() -> String:
	if driver:
		return ""
	var state := "Fuel %d%%   Condition %d%%" % [roundi(fuel_share() * 100.0), roundi(condition * 100.0)]
	if borrowed:
		return "[E]  Get in (borrowed: leave it anywhere)      %s" % state
	return "[E]  Get in the car      [Tab]  Boot      %s" % state


func use(player: Node) -> void:
	enter(player)


func enter(player: Node) -> void:
	if driver or player.get("held") != null:
		return
	driver = player
	can_sleep = false
	sleeping = false
	_cockpit_yaw = 0.0
	_cockpit_pitch = 0.0
	cockpit_camera.rotation = Vector3(0, PI, 0)
	follow_camera.global_position = global_transform * Vector3(0, 2.1, -6.2)
	(follow_camera if chase_camera else cockpit_camera).current = true
	_update_shell()
	_engine.play()
	Sfx.play_at(self, "door_close", -4.0, 1.4)
	player.enter_car(self)
	entered.emit(player)


## Gets the driver out beside the car, if it's slow enough. Returns false if not.
func try_exit() -> bool:
	if driver == null or linear_velocity.length() > EXIT_SPEED:
		return false
	var player := driver
	driver = null
	can_sleep = true
	engine_force = 0.0
	brake = 8.0
	_engine.stop()
	cockpit_camera.current = false
	follow_camera.current = false
	_update_shell()
	player.leave_car(self, exit_point())
	Sfx.play_at(self, "door_close", -4.0, 1.4)
	exited.emit(player)
	return true


## Beside the driver's door, or the other side if that's blocked.
func exit_point() -> Vector3:
	var space := get_world_3d().direct_space_state
	for side in [1.0, -1.0]:
		var spot := global_transform * Vector3(side * (_width / 2.0 + 0.8), -0.3, -0.2)
		var query := PhysicsShapeQueryParameters3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.35
		capsule.height = 1.7
		query.shape = capsule
		query.transform = Transform3D(Basis(), spot + Vector3(0, 0.9, 0))
		query.exclude = [get_rid()]
		if space.intersect_shape(query, 1).is_empty():
			return spot
	return global_position + Vector3(0, 1.8, 0)  # on the roof, as a last resort


## Where the driver's eyes are (the cockpit camera), for the player to follow.
func seat_position() -> Vector3:
	return cockpit_camera.global_position


## Where someone next to you has their feet and which way they face.
func passenger_seat() -> Transform3D:
	var eyes := cockpit_camera.position
	return global_transform.orthonormalized() * Transform3D(Basis(Vector3.UP, PI), Vector3(-eyes.x, eyes.y - 1.36, eyes.z - 0.05))


func toggle_camera() -> void:
	chase_camera = not chase_camera
	(follow_camera if chase_camera else cockpit_camera).current = true
	_update_shell()
	if chase_camera:
		follow_camera.global_position = global_transform * Vector3(0, 2.1, -6.2)


func current_camera() -> Camera3D:
	return follow_camera if chase_camera else cockpit_camera


func set_view_distance(far: float) -> void:
	cockpit_camera.far = far
	follow_camera.far = far


func toggle_headlights() -> void:
	headlights_on = not headlights_on
	for light in _headlights:
		light.visible = headlights_on
	_headlight_glow.emission_energy_multiplier = 4.0 if headlights_on else 0.3
	Sfx.play_at(self, "click")


func toggle_radio() -> void:
	radio_on = not radio_on
	if radio_on:
		_radio.play()
	else:
		_radio.stop()
	Sfx.play_at(self, "click")


# ---------------------------------------------------------------- cargo

## A borrowed town car takes nothing: it isn't saved, and it drives off home
## once you leave it, so whatever was in it would be lost.
func can_store() -> bool:
	return not borrowed and driver == null and cargo.size() < CARGO_SLOTS


## Puts something you're carrying on the passenger seat / footwell.
func store(item: Pickable) -> bool:
	if not can_store() or item == null:
		return false
	cargo.append(item)
	item.freeze = true
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.reparent(self, false)
	var slot := cargo.size() - 1
	item.transform = Transform3D(Basis(), Vector3(0.38, 0.12 + 0.12 * (slot % 2), -0.2 - 0.3 * int(slot / 2.0)))
	item.add_collision_exception_with(self)
	Sfx.play_at(self, "thud", -6.0)
	return true


## Takes something off the seat without picking it up (the house tidying
## itself): back under `parent`, kept clear of the car until it's away.
func unload(item: Pickable, parent: Node) -> void:
	if not cargo.has(item):
		return
	cargo.erase(item)
	item.reparent(parent)
	_leaving.append(item)


## Something picked back up out of the car goes back to the world. It stays
## unable to collide with the car until it's well clear: it starts inside the
## car's collision box, and the push apart would throw the car in the air.
func _release_taken_cargo() -> void:
	for item in cargo.duplicate():
		if not is_instance_valid(item):
			cargo.erase(item)
		elif item.held:
			cargo.erase(item)
			item.reparent(get_parent())
			_leaving.append(item)
	for item in _leaving.duplicate():
		if not is_instance_valid(item):
			_leaving.erase(item)
		elif not item.held and item.global_position.distance_to(global_position) > 3.5:
			item.remove_collision_exception_with(self)
			_leaving.erase(item)


## Height of the roof rack's bars, in the car's own space.
func rack_height() -> float:
	return _roof - 0.03


## How high above the ground the car's origin sits on its wheels: where to put it down.
func ride_height() -> float:
	var radius: float = _wheel_specs[0].radius if not _wheel_specs.is_empty() else 0.34
	return -WHEEL_Y + WHEEL_REST + radius - 0.09  # settled on its springs


# ---------------------------------------------------------------- build

## The Kenney sedan: its wheels are taken off and put on the VehicleWheel3Ds
## (so they spin and steer), and the car's size is measured from the body.
## Returns false, building nothing, if the model can't be loaded.
func _build_model_body() -> bool:
	model_path = Drawn.model_path(model_path)
	if not ResourceLoader.exists(model_path):
		push_warning("Car: %s is missing, using the built-in car." % model_path)
		return false
	var scene := load(model_path) as PackedScene
	var model := scene.instantiate() as Node3D if scene else null
	if model == null:
		push_warning("Car: couldn't load %s, using the built-in car." % model_path)
		return false
	var tyres: Array[MeshInstance3D] = []
	for child in model.get_children():
		if child is MeshInstance3D and is_road_wheel(String(child.name)):
			tyres.append(child as MeshInstance3D)
	if tyres.size() != 4:
		push_warning("Car: %s doesn't have four wheels, using the built-in car." % model_path)
		model.free()
		return false
	uses_model = true
	var hub_y := (tyres[0].transform * tyres[0].get_aabb().get_center()).y
	var offset := Vector3(0, WHEEL_Y - hub_y * MODEL_SCALE, 0)
	for tyre in tyres:
		var aabb := tyre.get_aabb()
		var hub := offset + tyre.transform * aabb.get_center() * MODEL_SCALE
		tyre.owner = null
		model.remove_child(tyre)
		var sized := tyre.basis.scaled(Vector3.ONE * MODEL_SCALE)
		tyre.transform = Transform3D(sized, -(sized * aabb.get_center()))  # centred on the hub
		_wheel_specs.append({position = hub, radius = aabb.size.y / 2.0 * MODEL_SCALE, front = hub.z > 0.0, mesh = tyre})
	model.name = "Body"
	model.scale = Vector3.ONE * MODEL_SCALE
	model.position = offset
	add_child(model)

	var box := _mesh_bounds(model, model.transform)
	_width = box.size.x
	_front = box.end.z
	_back = box.position.z
	_roof = box.end.y
	_lamp_y = box.position.y + box.size.y * 0.3
	_cabin_lift = clampf(_roof - 0.85, 0.0, 0.4)
	# Collision: body and cabin boxes, from just above the wheel hubs, so the
	# suspension rays never hit the car itself.
	var waist := box.position.y + box.size.y * 0.5
	add_child(Build.box_shape(Vector3(_width, waist, _front - _back - 0.1), Vector3(0, waist / 2.0, box.get_center().z)))
	add_child(Build.box_shape(Vector3(_width - 0.3, _roof - waist, (_front - _back) * 0.45),
		Vector3(0, (waist + _roof) / 2.0, box.get_center().z - 0.2)))
	_build_roof_rack(_roof, (_front - _back) * 0.35, (_front + _back) / 2.0 - 0.3)
	_shell = model
	_build_cockpit_frame(waist)
	return true


## A wheel the car stands on ("wheel-front-left"), not a spare on the back.
static func is_road_wheel(part: String) -> bool:
	return part.begins_with("wheel-") and (part.ends_with("left") or part.ends_with("right"))


## The model's windows are painted on, so from the driver's seat the body is
## hidden (it still casts its shadow) and this simple frame stands in for it.
func _build_cockpit_frame(belt: float) -> void:
	_cockpit_frame = Node3D.new()
	_cockpit_frame.name = "CockpitFrame"
	_cockpit_frame.visible = false
	add_child(_cockpit_frame)
	var paint := Build.material(Color(0.12, 0.11, 0.16) if model_path.ends_with("sedan-sports.glb") else Color(0.86, 0.3, 0.2), 0.45)  # yours is black
	var trim := Build.material(Color(0.05, 0.05, 0.06), 0.6)
	var half := _width / 2.0
	var roof := _roof - 0.06
	# Windscreen base, roof front and back, rear window base: shares of the length.
	var screen := _front * 0.5
	var roof_front := _front * 0.05
	var roof_back := _back * 0.6
	var rear := _back * 0.8
	_cockpit_frame.add_child(Build.box_mesh(Vector3(_width - 0.3, 0.04, roof_front - roof_back), paint,
		Vector3(0, roof, (roof_front + roof_back) / 2.0)))
	_cockpit_frame.add_child(Build.box_mesh(Vector3(_width - 0.2, 0.04, _front - screen), paint,
		Vector3(0, belt - 0.02, (_front + screen) / 2.0)))  # the bonnet, out ahead
	_cockpit_frame.add_child(Build.box_mesh(Vector3(_width - 0.3, 0.04, screen - rear), trim, Vector3(0, -0.1, (screen + rear) / 2.0)))  # floor
	for side in [-1.0, 1.0]:
		_cockpit_frame.add_child(_strut(Vector3(side * (half - 0.2), belt, screen), Vector3(side * (half - 0.25), roof, roof_front), 0.07, trim))
		_cockpit_frame.add_child(_strut(Vector3(side * (half - 0.2), belt, rear), Vector3(side * (half - 0.25), roof, roof_back), 0.1, trim))
		_cockpit_frame.add_child(Build.box_mesh(Vector3(0.06, belt + 0.25, screen - rear), paint,
			Vector3(side * (half - 0.12), (belt - 0.25) / 2.0, (screen + rear) / 2.0)))  # door, up to the window line


## A bar from a to b (pillars).
static func _strut(a: Vector3, b: Vector3, thickness: float, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thickness, thickness, a.distance_to(b))
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) / 2.0)
	return node


## Body hidden only while you look out from the driver's seat.
func _update_shell() -> void:
	if _shell == null:
		return
	var inside := driver != null and not chase_camera
	_cockpit_frame.visible = inside
	var cast := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if inside else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for node in _shell.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = cast


## Every mesh under node, as one box in the car's space.
static func _mesh_bounds(node: Node, xform: Transform3D) -> AABB:
	var box := AABB()
	var first := true
	if node is MeshInstance3D:
		box = xform * (node as MeshInstance3D).get_aabb()
		first = false
	for child in node.get_children():
		if child is Node3D:
			var inner := _mesh_bounds(child, xform * (child as Node3D).transform)
			if inner.size != Vector3.ZERO:
				box = inner if first else box.merge(inner)
				first = false
	return box


## A roof rack: things put on it in build mode ride along.
func _build_roof_rack(height: float, length := 1.7, middle := -0.45) -> void:
	var rack := Build.material(Color(0.1, 0.1, 0.11), 0.4, 0.7)
	var bar_x := minf(0.68, _width / 2.0 - 0.25)
	for x in [-bar_x, bar_x]:
		add_child(Build.box_mesh(Vector3(0.04, 0.04, length), rack, Vector3(x, height - 0.03, middle)))
	for k in [-1.0, 0.0, 1.0]:
		add_child(Build.box_mesh(Vector3(bar_x * 2.0 + 0.04, 0.03, 0.04), rack, Vector3(0, height - 0.03, middle + k * (length / 2.0 - 0.05))))


## The fallback car, built from boxes: used only if the model is missing.
func _build_body() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = PAINT
	paint.metallic = 0.65
	paint.roughness = 0.22
	paint.clearcoat_enabled = true
	paint.clearcoat = 1.0
	paint.clearcoat_roughness = 0.08
	var black := Build.material(Color(0.03, 0.03, 0.035), 0.5)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.05, 0.08, 0.12, 0.35)
	glass.roughness = 0.04
	glass.metallic_specular = 1.0

	# Front is +z. Body: low wedge nose, cabin, short tail with a spoiler.
	add_child(_hull(Vector3(WIDTH, 0.5, LENGTH - 0.3), Vector3(WIDTH - 0.1, 0.5, LENGTH - 0.9), -0.25, 0.25, 0.0, -0.15, paint))
	add_child(_hull(Vector3(WIDTH - 0.06, 0.0, 1.4), Vector3(WIDTH - 0.3, 0.0, 1.2), 0.25, 0.18, 1.45, 1.4, paint, true))  # sloping bonnet
	add_child(_hull(Vector3(WIDTH - 0.2, 0.0, 2.0), Vector3(WIDTH - 0.5, 0.0, 1.0), 0.25, 0.78, -0.35, -0.55, glass, true))  # glasshouse
	add_child(Build.box_mesh(Vector3(WIDTH - 0.52, 0.04, 0.95), paint, Vector3(0, 0.8, -0.55)))  # roof
	# Pillars, so the glass reads as windows.
	for x in [-1.0, 1.0]:
		add_child(Build.box_mesh(Vector3(0.035, 0.62, 0.035), black, Vector3(x * (WIDTH / 2.0 - 0.21), 0.52, 0.55), Vector3(-0.85, 0, 0)))
		add_child(Build.box_mesh(Vector3(0.06, 0.55, 0.06), black, Vector3(x * (WIDTH / 2.0 - 0.18), 0.52, -1.2), Vector3(0.7, 0, 0)))
	# Spoiler.
	add_child(Build.box_mesh(Vector3(WIDTH - 0.2, 0.04, 0.32), paint, Vector3(0, 0.55, -LENGTH / 2.0 + 0.2)))
	for x in [-0.6, 0.6]:
		add_child(Build.box_mesh(Vector3(0.05, 0.25, 0.12), black, Vector3(x, 0.4, -LENGTH / 2.0 + 0.22)))
	# Black sills, grille and bumpers.
	add_child(Build.box_mesh(Vector3(WIDTH + 0.02, 0.12, LENGTH - 1.6), black, Vector3(0, -0.2, 0)))
	add_child(Build.box_mesh(Vector3(WIDTH - 0.3, 0.12, 0.06), black, Vector3(0, -0.12, LENGTH / 2.0 - 0.14)))
	add_child(Build.box_mesh(Vector3(WIDTH - 0.1, 0.18, 0.08), black, Vector3(0, -0.12, -LENGTH / 2.0 + 0.15)))

	# Collision: body and cabin boxes. The body box starts just above the
	# wheel mounts, so the suspension rays never hit the car itself.
	add_child(Build.box_shape(Vector3(WIDTH, 0.42, LENGTH - 0.25), Vector3(0, 0.21, 0)))
	add_child(Build.box_shape(Vector3(WIDTH - 0.3, 0.5, 1.9), Vector3(0, 0.5, -0.45)))
	_build_roof_rack(0.8)


func _build_wheels() -> void:
	if _wheel_specs.is_empty():  # the fallback car: plain cylinders
		var tyre := Build.material(Color(0.03, 0.03, 0.03), 0.9)
		var rim := Materials.surface("metal", Color(0.75, 0.75, 0.8))
		for corner in [[-1.0, 1.0], [1.0, 1.0], [-1.0, -1.0], [1.0, -1.0]]:
			var look := Node3D.new()
			var tread := Build.cylinder_mesh(0.34, 0.24, tyre)
			tread.rotation.z = PI / 2.0
			look.add_child(tread)
			var hub := Build.cylinder_mesh(0.22, 0.25, rim)
			hub.rotation.z = PI / 2.0
			look.add_child(hub)
			_wheel_specs.append({position = Vector3(corner[0] * (WIDTH / 2.0 - 0.17), WHEEL_Y, corner[1] * 1.38),
				radius = 0.34, front = corner[1] > 0.0, mesh = look})
	for spec in _wheel_specs:
		var wheel := VehicleWheel3D.new()
		var at: Vector3 = spec.position
		wheel.name = "Wheel%s%s" % ["Front" if spec.front else "Rear", "Left" if at.x > 0.0 else "Right"]
		wheel.position = at
		wheel.use_as_steering = spec.front
		wheel.use_as_traction = true  # all-wheel drive: easier on the hills
		wheel.wheel_radius = spec.radius
		wheel.wheel_rest_length = WHEEL_REST
		wheel.suspension_travel = 0.16
		wheel.suspension_stiffness = 45.0
		wheel.suspension_max_force = 9000.0
		wheel.damping_compression = 2.6
		wheel.damping_relaxation = 3.4
		wheel.wheel_friction_slip = 3.6
		wheel.wheel_roll_influence = 0.06
		wheel.add_child(spec.mesh as Node3D)
		add_child(wheel)
		_wheels.append(wheel)


func _build_cabin() -> void:
	var trim := Build.material(Color(0.06, 0.06, 0.07), 0.6)
	var seat := Materials.surface("leather", Color(0.15, 0.13, 0.13))
	var lift := Vector3(0, _cabin_lift, 0)
	for x in [-0.38, 0.38]:
		add_child(Build.box_mesh(Vector3(0.5, 0.12, 0.5), seat, Vector3(x, 0.02, -0.25) + lift))
		add_child(Build.box_mesh(Vector3(0.5, 0.6, 0.12), seat, Vector3(x, 0.32, -0.55) + lift, Vector3(-0.2, 0, 0)))
	add_child(Build.box_mesh(Vector3(_width - 0.3, 0.22, 0.4), trim, Vector3(0, 0.33, 0.75) + lift))  # dashboard
	_steering_wheel = Node3D.new()
	_steering_wheel.position = Vector3(-0.38, 0.38, 0.45) + lift
	_steering_wheel.rotation.x = -0.35
	var ring := TorusMesh.new()
	ring.inner_radius = 0.15
	ring.outer_radius = 0.18
	ring.ring_segments = 8
	ring.rings = 18
	ring.material = trim
	var ring_node := MeshInstance3D.new()
	ring_node.mesh = ring
	ring_node.rotation.x = PI / 2.0
	_steering_wheel.add_child(ring_node)
	_steering_wheel.add_child(Build.box_mesh(Vector3(0.3, 0.03, 0.03), trim))
	add_child(_steering_wheel)
	_dash_label = Label3D.new()
	_dash_label.font_size = 40
	_dash_label.pixel_size = 0.0012
	_dash_label.modulate = Color(0.3, 1.0, 1.0)
	_dash_label.shaded = false
	_dash_label.position = Vector3(0.05, 0.5, 0.66) + lift  # middle of the dash, clear of the wheel
	_dash_label.rotation = Vector3(-0.5, PI, 0)
	add_child(_dash_label)

	cockpit_camera = Camera3D.new()
	cockpit_camera.name = "CockpitCamera"
	cockpit_camera.position = Vector3(-0.38, 0.62, -0.28) + lift
	cockpit_camera.rotation = Vector3(0, PI, 0)  # cameras look down -z; the car faces +z
	cockpit_camera.fov = 78.0
	cockpit_camera.near = 0.05
	add_child(cockpit_camera)
	follow_camera = Camera3D.new()
	follow_camera.name = "ChaseCamera"
	follow_camera.top_level = true
	follow_camera.fov = 70.0
	add_child(follow_camera)


func _build_lights() -> void:
	_headlight_glow = Build.glow_material(Color(0.95, 0.97, 1.0), 0.3)
	_brake_glow = Build.glow_material(Color(1.0, 0.05, 0.08), 1.2)
	for x in [-1.0, 1.0]:
		if not uses_model:  # the model has its own lamps
			add_child(Build.box_mesh(Vector3(0.42, 0.07, 0.05), _headlight_glow, Vector3(x * 0.6, _lamp_y, _front - 0.12)))
		var beam := SpotLight3D.new()
		beam.position = Vector3(x * 0.6, _lamp_y, _front)
		beam.rotation = Vector3(-0.06, PI, 0)  # spots shine down -z
		beam.light_color = Color(1.0, 0.96, 0.88)
		beam.light_energy = 6.0
		beam.spot_range = 38.0
		beam.spot_angle = 26.0
		beam.spot_attenuation = 0.8
		beam.visible = false
		add_child(beam)
		_headlights.append(beam)
	if not uses_model:
		add_child(Build.box_mesh(Vector3(_width - 0.3, 0.05, 0.04), _brake_glow, Vector3(0, _lamp_y + 0.06, _back + 0.11)))
	# Neon underglow.
	add_child(Build.box_mesh(Vector3(_width - 0.4, 0.02, _front - _back - 1.4), Build.glow_material(GLOW, 4.0), Vector3(0, -0.27, (_front + _back) / 2.0)))
	var under := OmniLight3D.new()
	under.name = "Underglow"
	under.position = Vector3(0, -0.3, 0)
	under.light_color = GLOW
	under.light_energy = 1.6
	under.omni_range = 3.2
	under.add_to_group("fx_lights")
	add_child(under)


func _build_sound() -> void:
	_engine = AudioStreamPlayer3D.new()
	_engine.stream = Sfx.stream("engine")
	_engine.unit_size = 6.0
	_engine.bus = Effects.world_bus()
	_engine.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	add_child(_engine)
	_radio = AudioStreamPlayer3D.new()
	_radio.stream = preload("res://scripts/props/radio.gd").make_tune()
	_radio.volume_db = -6.0
	_radio.unit_size = 4.0
	_radio.position = Vector3(0, 0.35, 0.6)
	add_child(_radio)


## A box whose top is narrower/shorter than its bottom (wedges, the cabin).
## Bottom and top are centred at z offsets bz and tz; flat-shaded.
static func _hull(bottom: Vector3, top: Vector3, y0: float, y1: float, bz: float, tz: float,
		mat: Material, open_bottom := false) -> MeshInstance3D:
	var b := [Vector3(-bottom.x / 2, y0, bz - bottom.z / 2), Vector3(bottom.x / 2, y0, bz - bottom.z / 2),
		Vector3(bottom.x / 2, y0, bz + bottom.z / 2), Vector3(-bottom.x / 2, y0, bz + bottom.z / 2)]
	var t := [Vector3(-top.x / 2, y1, tz - top.z / 2), Vector3(top.x / 2, y1, tz - top.z / 2),
		Vector3(top.x / 2, y1, tz + top.z / 2), Vector3(-top.x / 2, y1, tz + top.z / 2)]
	var faces := [[t[0], t[3], t[2], t[1]], [b[0], b[1], t[1], t[0]], [b[1], b[2], t[2], t[1]],
		[b[2], b[3], t[3], t[2]], [b[3], b[0], t[0], t[3]]]
	if not open_bottom:
		faces.append([b[0], b[3], b[2], b[1]])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in faces:
		var n: Vector3 = (face[1] - face[0]).cross(face[2] - face[0]).normalized()
		for k in [0, 1, 2, 0, 2, 3]:
			tool.set_normal(-n)
			tool.add_vertex(face[k])
	var mesh := tool.commit()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	return node
