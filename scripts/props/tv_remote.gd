extends Pickable
## The TV remote. Pick it up and right-click: it comes up close in front of
## you with the mouse cursor free, and you click its buttons. ◀ / ▶ flip the TV
## through every game in the room, PLAY starts the game on screen, STOP asks a
## running game to close, PWR turns the TV on and off. Right-click, Esc or E
## puts it back down to carrying height.

## Buttons on the top face (+Y), the remote's tip (with the LED) towards +Z.
## name -> [centre (x, z), size (x, z), colour, label]. +X shows on the left in
## the close-up view (see CLOSE_UP_BASIS).
const BUTTONS := {
	"power": [Vector2(0.013, 0.066), Vector2(0.013, 0.013), Color(0.85, 0.15, 0.15), "PWR"],
	"stop": [Vector2(-0.013, 0.066), Vector2(0.013, 0.013), Color(0.32, 0.32, 0.36), "STOP"],
	"play": [Vector2(0.0, 0.03), Vector2(0.03, 0.022), Color(0.15, 0.7, 0.3), "PLAY"],
	"prev": [Vector2(0.013, -0.006), Vector2(0.017, 0.015), Color(0.25, 0.3, 0.42), "<"],
	"next": [Vector2(-0.013, -0.006), Vector2(0.017, 0.015), Color(0.25, 0.3, 0.42), ">"],
}
const SIZE := Vector3(0.05, 0.025, 0.17)
const BUTTON_HEIGHT := 0.005
## Close-up pose in camera space: buttons face the eyes, tip up.
## Columns: remote +X -> camera -X, remote +Y -> camera +Z, remote +Z -> camera +Y.
const CLOSE_UP_BASIS := Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
const CLOSE_UP_OFFSET := Vector3(0.0, -0.005, -0.24)

## True while held up close with the cursor free.
var close_up := false
var _buttons := {}  # name -> MeshInstance3D
var _press_time := {}  # name -> seconds left of the press dip
var _hovered := ""


func setup() -> void:
	name = "TVRemote"
	display_name = "TV remote"
	mass = 0.15
	continuous_cd = true
	can_sleep = false  # lives in a drawer: must ride along when the drawer moves
	Build.add_box(self, SIZE, Vector3.ZERO, Build.material(Color(0.12, 0.12, 0.14), 0.5))
	Build.add_box(self, Vector3(0.012, 0.006, 0.008), Vector3(0, 0.0, SIZE.z / 2.0 + 0.002), Build.glow_material(Color(1.0, 0.25, 0.2), 0.8), false)
	var top := SIZE.y / 2.0
	for key: String in BUTTONS:
		var spec: Array = BUTTONS[key]
		var centre: Vector2 = spec[0]
		var size: Vector2 = spec[1]
		var button := Build.box_mesh(Vector3(size.x, BUTTON_HEIGHT, size.y), Build.material(spec[2], 0.45), Vector3(centre.x, top + BUTTON_HEIGHT / 2.0, centre.y))
		button.name = "Button_" + key
		add_child(button)
		_buttons[key] = button
		var label := Label3D.new()
		label.text = spec[3]
		label.pixel_size = 0.00012
		# As big as fits the button's width (a glyph is about 0.62 em wide).
		label.font_size = clampi(int(size.x * 0.85 / (String(spec[3]).length() * 0.62 * label.pixel_size)), 16, 72)
		label.outline_size = 0
		label.modulate = Color(0.95, 0.95, 0.95)
		label.shaded = false
		label.double_sided = false
		# Lies on the button facing up (+Y), reading towards the tip (+Z).
		label.basis = Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
		label.position = Vector3(0, BUTTON_HEIGHT / 2.0 + 0.0004, 0)
		button.add_child(label)


func get_held_prompt() -> String:
	return "[RMB]  Use remote"


## Right-click while carrying: bring it up close (or put it back down).
func use_held(player: Node) -> void:
	if close_up:
		end_close_up(player)
	else:
		begin_close_up(player)


func begin_close_up(player: Node) -> void:
	if close_up or holder == null:
		return  # only while carried
	close_up = true
	freeze = true  # placed by hand each frame, not pulled by the carry spring
	if player and player.has_method("set_remote_view"):
		player.set_remote_view(self)


func end_close_up(player: Node = null) -> void:
	if not close_up:
		return
	close_up = false
	freeze = false
	_set_hover("")
	var who: Node = player if player else holder
	if who and who.has_method("set_remote_view"):
		who.set_remote_view(null)


func on_released(player: PhysicsBody3D) -> void:
	end_close_up(player)
	super.on_released(player)


## Where it sits up close, given the camera's transform.
static func close_up_transform(camera_xform: Transform3D) -> Transform3D:
	return camera_xform * Transform3D(CLOSE_UP_BASIS, CLOSE_UP_OFFSET)


func _process(delta: float) -> void:
	if close_up and holder and holder.get("camera"):
		var target := close_up_transform(holder.camera.global_transform)
		global_transform = global_transform.interpolate_with(target, clampf(delta * 20.0, 0.0, 1.0))
	for key: String in _press_time.keys():
		_press_time[key] -= delta
		var dip := BUTTON_HEIGHT * 0.6 if _press_time[key] > 0.0 else 0.0
		_buttons[key].position.y = SIZE.y / 2.0 + BUTTON_HEIGHT / 2.0 - dip
		if _press_time[key] <= 0.0:
			_press_time.erase(key)


## The button a ray (world space) hits, or "" if none.
func button_at(origin: Vector3, direction: Vector3) -> String:
	var inv := global_transform.affine_inverse()
	var o := inv * origin
	var d := (inv.basis * direction).normalized()
	var best := ""
	var best_t := INF
	var top := SIZE.y / 2.0
	for key: String in BUTTONS:
		var spec: Array = BUTTONS[key]
		var centre: Vector2 = spec[0]
		var size: Vector2 = spec[1]
		# A little bigger than the button, so near misses still count.
		var box := AABB(Vector3(centre.x - size.x / 2.0 - 0.002, top - 0.002, centre.y - size.y / 2.0 - 0.002),
			Vector3(size.x + 0.004, BUTTON_HEIGHT + 0.004, size.y + 0.004))
		var hit: Variant = box.intersects_ray(o, d)
		if hit != null:
			var t := (hit as Vector3 - o).length()
			if t < best_t:
				best_t = t
				best = key
	return best


func hover_at(origin: Vector3, direction: Vector3) -> void:
	_set_hover(button_at(origin, direction))


func _set_hover(key: String) -> void:
	if key == _hovered:
		return
	if _buttons.has(_hovered):
		(_buttons[_hovered] as MeshInstance3D).material_override = null
	_hovered = key
	if _buttons.has(key):
		var lit := Build.material((BUTTONS[key][2] as Color).lightened(0.35), 0.45)
		(_buttons[key] as MeshInstance3D).material_override = lit


## Click: press whatever button is under the ray. True if one was hit.
func click_at(origin: Vector3, direction: Vector3) -> bool:
	var key := button_at(origin, direction)
	if key.is_empty():
		return false
	press(key)
	return true


func press(key: String) -> void:
	if not BUTTONS.has(key):
		return
	_press_time[key] = 0.12
	Sfx.play_at(self, "click", -10.0)
	var tv := get_tree().get_first_node_in_group("tv")
	if tv == null:
		return
	match key:
		"next":
			tv.next_channel()
		"prev":
			tv.prev_channel()
		"play":
			tv.play_channel()
		"stop":
			tv.stop_running()
		"power":
			tv.toggle_power()
