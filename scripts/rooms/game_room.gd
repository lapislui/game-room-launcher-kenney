class_name GameRoom
extends Node3D
## The main room: a gamer's den. Dark plaster walls and carpet, RGB LED strips
## around the ceiling and behind the TV, a neon sign, a wall-mounted TV over a
## media stand with the console, a sofa, coffee table and bean bag on a rug, a
## PC desk, an arcade cabinet, plants, a dartboard and framed posters.
## Surfaces use CC0 photo textures and the furniture CC0 models (see CREDITS.md). Recently played games stand face-out on
## ledges beside the TV; the rest go spine-out in bookcases.
## Origin is the middle of the floor. North (-Z) is the TV wall; the door to the
## bedroom is in the east (+X) wall.

const SIZE := Vector3(10.0, 3.0, 9.0)  # width (x), height (y), depth (z)
const WALL := 0.3
const DOOR_Z := 1.5  # doorway in the east wall runs from here...
const DOOR_WIDTH := 1.0  # ...this far along z
const DOOR_HEIGHT := 2.2
const SPAWN := Vector3(0.0, 0.05, 3.0)
## Front door in the south wall, out to the porch and the island.
const FRONT_DOOR_X := -3.85
const FRONT_DOOR_WIDTH := 1.0
const DESK_WOOD := Color(0.13, 0.12, 0.14)  # the Kenney desk, near-black like the old top
const LIGHTS := "main_lights"
## Real windows: [wall, centre along it (x for south, z for west), sill, height].
## Two in the front wall between the posters, one over the PC desk.
const WINDOWS := [["south", -1.3, 1.0, 1.3], ["south", 1.3, 1.0, 1.3], ["west", -1.6, 1.35, 1.1]]
const WINDOW_WIDTH := 1.2

const TVScript := preload("res://scripts/props/tv.gd")
const ConsoleScript := preload("res://scripts/props/console.gd")
const ChairScript := preload("res://scripts/props/chair.gd")
const LedStripScript := preload("res://scripts/props/led_strip.gd")
const PCMonitorScript := preload("res://scripts/props/pc_monitor.gd")
const ArcadeScript := preload("res://scripts/props/arcade.gd")
const DoorScript := preload("res://scripts/props/door.gd")
const LightSwitchScript := preload("res://scripts/props/light_switch.gd")

const ACCENT := Color(0.55, 0.25, 1.0)  # purple
const ACCENT_2 := Color(0.1, 0.85, 0.95)  # cyan
const SHELF_WOOD := Color(0.6, 0.55, 0.52)  # tint over the walnut texture

var tv: StaticBody3D
var console: StaticBody3D
var pc_monitor: StaticBody3D
var arcade: StaticBody3D
var light_switch: StaticBody3D
var door: AnimatableBody3D
var front_door: AnimatableBody3D
var poster_materials: Array[StandardMaterial3D] = []
var curtains: Array[Curtains] = []
var main_panel_material: StandardMaterial3D


func build() -> void:
	name = "GameRoom"
	_build_shell()
	_build_lighting()
	_build_tv_wall()
	_build_seating()
	_build_pc_corner()
	_build_decor()
	_build_windows()


## Wall ledges beside the TV for recently played games (face-out), top row first.
func ledge_transforms() -> Array[Transform3D]:
	var z := -SIZE.z / 2.0 + 0.06
	var spots: Array[Transform3D] = []
	for y in [1.62, 1.12]:
		for x in [-2.45, 2.45]:
			spots.append(Transform3D(Basis(), Vector3(x, y, z)))
	return spots


const LEDGE_WIDTH := 1.45
const BOOKCASE_WIDTH := 1.1


const BOOKCASE_SPOTS := 28  # wall spots plus the freestanding rows below

## Bookcases (spine-out) for everything else. Wall spots first, each clear
## of the windows (and their drawn-back curtains), the doors, the corner
## plants, the dartboard and the PC desk: west by the spawn, east, the front
## wall south of the bedroom door and north of the PC desk, then the front
## wall either side of and between the windows. A big library then gets freestanding back-to-back
## rows in the open floor between the sofa and where you come in.
func bookcase_transforms(count: int) -> Array[Transform3D]:
	var west := -SIZE.x / 2.0 + 0.16
	var east := SIZE.x / 2.0 - 0.16
	var south := SIZE.z / 2.0 - 0.16
	var to_east := Basis(Vector3.UP, PI / 2.0)  # backs to the west wall
	var to_west := Basis(Vector3.UP, -PI / 2.0)
	var to_north := Basis(Vector3.UP, PI)
	var spots: Array[Transform3D] = [
		Transform3D(to_east, Vector3(west, 0, 1.1)),
		Transform3D(to_east, Vector3(west, 0, 2.3)),
		Transform3D(to_west, Vector3(east, 0, -2.2)),
		Transform3D(to_west, Vector3(east, 0, -0.9)),
		Transform3D(to_west, Vector3(east, 0, 3.1)),  # south of the bedroom door
		Transform3D(to_west, Vector3(east, 0, 0.3)),  # north of the light switch
		Transform3D(to_east, Vector3(west, 0, -3.0)),  # north of the PC desk
		# The front wall last: these stand in front of the posters.
		Transform3D(to_north, Vector3(-2.6, 0, south)),
		Transform3D(to_north, Vector3(2.6, 0, south)),
		Transform3D(to_north, Vector3(0.0, 0, south)),  # between the windows
	]
	# Freestanding rows, back to back, clear of the sofa, the spawn and the doors.
	for row: Array in [[1.45, Basis.IDENTITY.rotated(Vector3.UP, PI), [-2.4, -1.2, 0.0, 1.2, 2.4]],
			[1.75, Basis.IDENTITY, [-2.4, -1.2, 0.0, 1.2, 2.4]],
			[2.75, Basis.IDENTITY.rotated(Vector3.UP, PI), [-2.4, -1.2, 1.2, 2.4]],  # the spawn stays clear
			[3.05, Basis.IDENTITY, [-2.4, -1.2, 1.2, 2.4]]]:
		for x: float in row[2]:
			spots.append(Transform3D(row[1], Vector3(x, 0, float(row[0]))))
	if count > spots.size():
		push_warning("GameRoom: %d bookcases asked for, room for %d; the rest share the last spot." % [count, spots.size()])
		while spots.size() < count:
			spots.append(spots[-1])
	spots.resize(count)
	return spots


## The window openings in one wall: [from, sill, to, top], along the wall, in order.
static func window_holes(wall_name: String) -> Array:
	var out: Array = []
	for spec: Array in WINDOWS:
		if spec[0] == wall_name:
			var c: float = spec[1]
			out.append([c - WINDOW_WIDTH / 2.0, float(spec[2]), c + WINDOW_WIDTH / 2.0, float(spec[2]) + float(spec[3])])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


## A wall `WALL` thick from `a` to `b` along x (`along_x`) or z, at `fixed`,
## with window holes cut in it: full-height pieces between them, and pieces
## above and below each.
func _holed_wall(wall_name: String, along_x: bool, fixed: float, a: float, b: float, holes: Array, mat: Material) -> void:
	var h := SIZE.y
	var pieces: Array = []  # [from, to, y0, y1]
	var cuts: Array = [a]
	for hole: Array in holes:
		cuts.append(hole[0])
		cuts.append(hole[2])
		pieces.append([hole[0], hole[2], 0.0, hole[1]])
		pieces.append([hole[0], hole[2], hole[3], h])
	cuts.append(b)
	for k in range(0, cuts.size(), 2):
		pieces.append([cuts[k], cuts[k + 1], 0.0, h])
	var n := 0
	for p: Array in pieces:
		var from: float = p[0]
		var to: float = p[1]
		var y0: float = p[2]
		var y1: float = p[3]
		if to - from < 0.001 or y1 - y0 < 0.001:
			continue
		var size := Vector3(to - from, y1 - y0, WALL) if along_x else Vector3(WALL, y1 - y0, to - from)
		var pos := Vector3((from + to) / 2.0, (y0 + y1) / 2.0, fixed) if along_x else Vector3(fixed, (y0 + y1) / 2.0, (from + to) / 2.0)
		add_child(Build.static_box_mat(wall_name if n == 0 else "%s%d" % [wall_name, n], size, pos, mat))
		n += 1


## Glass in each opening (solid: nothing goes through), a dark frame on the
## inside, and purple blackout curtains on a rail above.
func _build_windows() -> void:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.75, 0.85, 0.95, 0.1)
	glass.roughness = 0.05
	glass.metallic_specular = 0.9
	var frame := Materials.surface("black_wood")
	var k := 0
	for spec: Array in WINDOWS:
		var south: bool = spec[0] == "south"
		var sill: float = spec[2]
		var tall: float = spec[3]
		var mid_y := sill + tall / 2.0
		var window := StaticBody3D.new()
		window.name = "Window%d" % k
		if south:
			window.position = Vector3(float(spec[1]), mid_y, SIZE.z / 2.0 + WALL / 2.0)
			window.rotation.y = PI  # local +z faces into the room
		else:
			window.position = Vector3(-SIZE.x / 2.0 - WALL / 2.0, mid_y, float(spec[1]))
			window.rotation.y = PI / 2.0
		var pane := Build.box_mesh(Vector3(WINDOW_WIDTH, tall, 0.01), glass)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		window.add_child(pane)
		window.add_child(Build.box_shape(Vector3(WINDOW_WIDTH, tall, 0.04)))
		var inner := WALL / 2.0 - 0.02  # the room-side face of the wall
		for side in [-1.0, 1.0]:
			window.add_child(Build.box_mesh(Vector3(0.06, tall + 0.12, 0.05), frame, Vector3(side * (WINDOW_WIDTH / 2.0 + 0.03), 0, inner)))
		window.add_child(Build.box_mesh(Vector3(WINDOW_WIDTH + 0.12, 0.06, 0.05), frame, Vector3(0, tall / 2.0 + 0.03, inner)))
		window.add_child(Build.box_mesh(Vector3(WINDOW_WIDTH + 0.2, 0.04, 0.18), frame, Vector3(0, -tall / 2.0 - 0.02, inner + 0.05)))  # sill
		window.add_child(Build.box_mesh(Vector3(0.04, tall, 0.03), frame, Vector3(0, 0, 0.0)))  # mullion
		add_child(window)
		var c := Curtains.new()
		c.name = "Curtains%d" % k
		c.setup(WINDOW_WIDTH, tall, true, 0.15 if south else 0.0)
		c.position = window.position + window.basis.z * (WALL / 2.0)
		c.position.y = mid_y
		c.rotation.y = window.rotation.y
		add_child(c)
		curtains.append(c)
		k += 1


## Every curtain in the room open or shut (night, a game starting, morning).
func set_curtains(open: bool) -> void:
	for c in curtains:
		c.set_open(open)


# ---------------------------------------------------------------- shell

func _build_shell() -> void:
	var w := SIZE.x
	var h := SIZE.y
	var d := SIZE.z
	var t := WALL
	var floor_mat := Materials.surface("game_floor")
	var wall := Materials.surface("game_wall")
	add_child(Build.static_box_mat("Floor", Vector3(w, t, d), Vector3(0, -t / 2.0, 0), floor_mat))
	add_child(Build.static_box_mat("Ceiling", Vector3(w, t, d), Vector3(0, h + t / 2.0, 0), Materials.surface("game_ceiling")))
	# Exposed brick behind the TV, plaster everywhere else.
	add_child(Build.static_box_mat("WallNorth", Vector3(w + 2.0 * t, h, t), Vector3(0, h / 2.0, -d / 2.0 - t / 2.0), Materials.surface("game_accent_wall")))
	# South wall, with the front door in it.
	var south_z := d / 2.0 + t / 2.0
	var fd0 := FRONT_DOOR_X - FRONT_DOOR_WIDTH / 2.0
	var fd1 := FRONT_DOOR_X + FRONT_DOOR_WIDTH / 2.0
	var west_end := -w / 2.0 - t
	var east_end := w / 2.0 + t
	_holed_wall("WallSouth", true, south_z, fd1, east_end, window_holes("south"), wall)
	add_child(Build.static_box_mat("WallSouthWest", Vector3(fd0 - west_end, h, t), Vector3((west_end + fd0) / 2.0, h / 2.0, south_z), wall))
	add_child(Build.static_box_mat("FrontDoorLintel", Vector3(FRONT_DOOR_WIDTH, h - DOOR_HEIGHT, t), Vector3(FRONT_DOOR_X, (h + DOOR_HEIGHT) / 2.0, south_z), wall))
	var front_hinge := Node3D.new()
	front_hinge.name = "FrontDoorHinge"
	front_hinge.position = Vector3(fd0 + 0.01, 0.0, south_z)
	front_hinge.rotation.y = PI / 2.0  # the panel runs along +x and swings into the room
	front_door = DoorScript.new()
	front_door.setup(FRONT_DOOR_WIDTH - 0.02, DOOR_HEIGHT - 0.05)
	front_hinge.add_child(front_door)
	add_child(front_hinge)
	_holed_wall("WallWest", false, -w / 2.0 - t / 2.0, -d / 2.0, d / 2.0, window_holes("west"), wall)

	var east_x := w / 2.0 + t / 2.0
	var door_end := DOOR_Z + DOOR_WIDTH
	var north_len := DOOR_Z + d / 2.0
	var south_len := d / 2.0 - door_end
	add_child(Build.static_box_mat("WallEast", Vector3(t, h, north_len), Vector3(east_x, h / 2.0, -d / 2.0 + north_len / 2.0), wall))
	add_child(Build.static_box_mat("WallEastSouth", Vector3(t, h, south_len), Vector3(east_x, h / 2.0, door_end + south_len / 2.0), wall))
	add_child(Build.static_box_mat("DoorLintel", Vector3(t, h - DOOR_HEIGHT, DOOR_WIDTH), Vector3(east_x, (h + DOOR_HEIGHT) / 2.0, DOOR_Z + DOOR_WIDTH / 2.0), wall))

	var hinge := Node3D.new()
	hinge.name = "DoorHinge"
	hinge.position = Vector3(east_x, 0.0, DOOR_Z + 0.01)
	door = DoorScript.new()
	door.setup(DOOR_WIDTH - 0.02, DOOR_HEIGHT - 0.05)
	hinge.add_child(door)
	add_child(hinge)

	light_switch = LightSwitchScript.new()
	light_switch.name = "MainSwitch"
	light_switch.setup(LIGHTS)
	light_switch.position = Vector3(east_x - t / 2.0 - 0.011, 1.3, DOOR_Z - 0.35)
	light_switch.rotation.y = -PI / 2.0
	add_child(light_switch)

	# Black skirting boards make the walls read as walls, not boxes.
	var skirting := Materials.surface("black_wood")
	var trim := Node3D.new()
	trim.name = "Skirting"
	trim.add_child(Build.box_mesh(Vector3(w, 0.08, 0.015), skirting, Vector3(0, 0.04, -d / 2.0 + 0.008)))
	# South side: either side of the front door.
	var door_left := FRONT_DOOR_X - FRONT_DOOR_WIDTH / 2.0
	var door_right := FRONT_DOOR_X + FRONT_DOOR_WIDTH / 2.0
	trim.add_child(Build.box_mesh(Vector3(door_left + w / 2.0, 0.08, 0.015), skirting, Vector3((-w / 2.0 + door_left) / 2.0, 0.04, d / 2.0 - 0.008)))
	trim.add_child(Build.box_mesh(Vector3(w / 2.0 - door_right, 0.08, 0.015), skirting, Vector3((door_right + w / 2.0) / 2.0, 0.04, d / 2.0 - 0.008)))
	trim.add_child(Build.box_mesh(Vector3(0.015, 0.08, d), skirting, Vector3(-w / 2.0 + 0.008, 0.04, 0)))
	add_child(trim)


# ---------------------------------------------------------------- light

func _build_lighting() -> void:
	# Ceiling panel: the main light, on the switch by the door.
	# Unshaded and below full white: reads as a light panel without blooming
	# across the whole screen.
	var panel_material := StandardMaterial3D.new()
	panel_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	panel_material.albedo_color = Color(0.78, 0.75, 0.7)
	main_panel_material = panel_material
	add_child(Build.box_mesh(Vector3(0.8, 0.04, 0.8), panel_material, Vector3(0, SIZE.y - 0.02, 0)))
	var main := OmniLight3D.new()
	main.name = "CeilingLight"
	main.position = Vector3(0, SIZE.y - 0.3, 0)
	main.omni_range = 9.0
	main.light_energy = 0.85  # the neon and LEDs do most of the lighting
	main.light_color = Color(1.0, 0.93, 0.85)
	main.shadow_enabled = true
	main.light_cull_mask = 1  # not the bedroom: through the doorway it made a hot spot on its floor
	main.add_to_group(LIGHTS)
	add_child(main)

	# LED strips along the top of every wall, each wall its own colour (cyan
	# left, purple right, magenta over the brick), washing the wall below.
	var y := SIZE.y - 0.06
	var hx := SIZE.x / 2.0 - 0.03
	var hz := SIZE.z / 2.0 - 0.03
	var strips := [
		[Vector3(0, y, -hz), 0.0, SIZE.x, Color(1.0, 0.22, 0.85), 1.5],
		[Vector3(hx, y, 0), -PI / 2.0, SIZE.z, Color(0.62, 0.18, 1.0), 1.5],
		[Vector3(0, y, hz), PI, SIZE.x, Color(0.55, 0.3, 1.0), 0.6],  # behind you: quieter
		[Vector3(-hx, y, 0), PI / 2.0, SIZE.z, Color(0.1, 0.72, 1.0), 1.5],
	]
	for i in strips.size():
		var spec: Array = strips[i]
		var strip: MeshInstance3D = LedStripScript.new()
		strip.name = "LedStrip%d" % i
		strip.setup(spec[2], i * 0.25, true, spec[3], spec[4], 1)  # layer 1 only: not the bedroom
		strip.brightness = 4.0
		strip.position = spec[0]
		strip.rotation.y = spec[1]
		add_child(strip)


# ---------------------------------------------------------------- TV wall

func _build_tv_wall() -> void:
	var wall_z := -SIZE.z / 2.0
	# Low media stand.
	var stand := StaticBody3D.new()
	stand.name = "MediaStand"
	stand.position = Vector3(0, 0, wall_z + 0.24)
	var black := Materials.surface("black_wood")
	Build.add_box(stand, Vector3(2.2, 0.45, 0.45), Vector3(0, 0.225 + 0.05, 0), black)
	Build.add_box(stand, Vector3(2.1, 0.05, 0.4), Vector3(0, 0.025, 0), Build.material(Color(0.02, 0.02, 0.02)), false)
	add_child(stand)
	var under_glow: MeshInstance3D = LedStripScript.new()
	under_glow.name = "StandGlow"
	under_glow.setup(2.0, 0.5, false, Color(0.55, 0.25, 1.0))
	under_glow.position = Vector3(0, 0.04, wall_z + 0.47)
	add_child(under_glow)
	var top := 0.5

	console = ConsoleScript.new()
	console.setup()
	console.position = Vector3(-0.55, top, wall_z + 0.28)
	add_child(console)

	tv = TVScript.new()
	tv.setup(Vector2(2.0, 1.125), true)
	tv.position = Vector3(0, 1.45, wall_z + 0.03)
	add_child(tv)
	var backlight: MeshInstance3D = LedStripScript.new()  # bias lighting behind the TV
	backlight.name = "TVBacklight"
	backlight.setup(1.9, 0.75, false, Color(0.3, 0.45, 1.0))
	backlight.position = Vector3(0, 2.05, wall_z + 0.012)
	backlight.brightness = 5.0
	add_child(backlight)

	# Stand dressing: a soundbar, two little plants and a candle.
	Build.add_box(self, Vector3(0.8, 0.07, 0.09), Vector3(0.35, top + 0.035, wall_z + 0.36), Materials.surface("metal", Color(0.12, 0.12, 0.13)))
	for x in [-0.98, 0.98]:
		Furniture.plant(self, Vector3(x, top, wall_z + 0.26), "potted_plant_04", 0.0, false)
	var candle_pos := Vector3(0.88, top, wall_z + 0.4)
	add_child(Build.cylinder_mesh(0.03, 0.07, Build.material(Color(0.95, 0.92, 0.85), 0.6), candle_pos + Vector3(0, 0.035, 0)))
	add_child(Build.box_mesh(Vector3(0.008, 0.02, 0.008), Build.glow_material(Color(1.0, 0.6, 0.2), 4.0), candle_pos + Vector3(0, 0.08, 0)))
	var flame := OmniLight3D.new()
	flame.name = "CandleLight"
	flame.add_to_group("fx_lights")
	flame.position = candle_pos + Vector3(0, 0.12, 0.02)
	flame.light_color = Color(1.0, 0.55, 0.2)
	flame.light_energy = 0.5
	flame.omni_range = 1.2
	add_child(flame)

	# Neon sign above the TV.
	var neon := Label3D.new()
	neon.name = "NeonSign"
	neon.text = "GAME ON"
	neon.font_size = 140
	neon.pixel_size = 0.0035
	neon.outline_size = 0
	neon.modulate = Color(1.25, 0.42, 1.5)  # a touch over 1.0: glows without washing out to white
	neon.outline_size = 22
	neon.outline_modulate = Color(0.85, 0.1, 1.0, 0.45)  # the tube's halo
	neon.shaded = false
	neon.position = Vector3(0, 2.55, wall_z + 0.02)
	add_child(neon)
	var neon_light := OmniLight3D.new()
	neon_light.light_color = Color(0.95, 0.35, 1.0)
	neon_light.light_energy = 1.8
	neon_light.omni_range = 4.0
	neon_light.position = Vector3(0, 2.5, wall_z + 0.4)
	add_child(neon_light)

	# A controller lying on the stand, for picking up and fiddling with.
	var pad := Pickable.new()
	pad.name = "Gamepad"
	pad.display_name = "controller"
	pad.mass = 0.25
	pad.position = Vector3(0.55, top + 0.025, wall_z + 0.3)
	pad.rotation.y = 0.3
	var pad_mat := Build.material(Color(0.1, 0.1, 0.12), 0.4)
	Build.add_box(pad, Vector3(0.16, 0.04, 0.09), Vector3.ZERO, pad_mat)
	for x in [-0.07, 0.07]:
		Build.add_box(pad, Vector3(0.05, 0.035, 0.08), Vector3(x, -0.005, 0.04), pad_mat, false)
	Build.add_box(pad, Vector3(0.03, 0.008, 0.015), Vector3(0, 0.022, -0.02), Build.glow_material(ACCENT_2, 2.0), false)
	add_child(pad)

	# A toy racer (Kenney Toy Car Kit, CC0) between the console and the
	# soundbar: pick it up, throw it. Left out if the model is missing.
	var toy_look := Materials.kenney_model("res://assets/models/kenney_toy_car/vehicle-racer.glb", AABB(Vector3(-0.055, 0, -0.09), Vector3(0.11, 0.09, 0.18)), 0.0, true)
	if toy_look:
		var toy := Pickable.new()
		toy.name = "ToyCar"
		toy.display_name = "toy car"
		toy.mass = 0.1
		toy.position = Vector3(-0.22, top + 0.002, wall_z + 0.36)
		toy.rotation.y = PI / 2.0 + 0.35  # nose towards the room, turned a little
		toy.add_child(toy_look)
		toy.add_child(Build.box_shape(Vector3(0.11, 0.09, 0.18), Vector3(0, 0.045, 0)))
		add_child(toy)


# ---------------------------------------------------------------- seating

func _build_seating() -> void:
	Furniture.rug(self, Vector3(0, 0, -1.9), Vector2(3.4, 2.6), Materials.surface("velvet", Color(0.5, 0.16, 0.72)), Color(0.05, 0.03, 0.08), Color(0.42, 0.14, 0.6))

	var sofa: StaticBody3D = ChairScript.new()
	sofa.name = "Sofa"
	sofa.setup(ChairScript.SOFA, ACCENT)
	Materials.tint_model(sofa, Color(0.3, 0.28, 0.3))  # brown leather to black
	sofa.position = Vector3(0, 0, -0.85)
	sofa.rotation.y = PI  # facing the TV
	add_child(sofa)

	var table_look := Materials.model("modern_coffee_table_01")
	Materials.tint_model(table_look, Color(0.32, 0.3, 0.34))  # the Kenney table is cream: dark, like the sofa
	var table := Build.model_body("CoffeeTable", table_look, Vector3(0.6, 0.39, 1.2))
	table.position = Vector3(0, 0, -2.25)
	table.rotation.y = PI / 2.0  # long side along the sofa
	add_child(table)

	# Pendant lamp over the sofa (kept out of the line of sight to the TV), on the main switch.
	var pendant := Materials.model("modern_ceiling_lamp_01")
	pendant.position = Vector3(0, SIZE.y - 0.82, -0.75)  # cord partly hidden in the ceiling
	Materials.no_shadows(pendant)  # it hangs right under the ceiling light
	Materials.tint_model(pendant, Color.WHITE, 0.25)  # a soft glow, not a glare reflected in every floor
	add_child(pendant)
	var pendant_light := OmniLight3D.new()
	pendant_light.name = "PendantLight"
	pendant_light.position = Vector3(0, SIZE.y - 0.7, -0.75)
	pendant_light.light_color = Color(1.0, 0.82, 0.6)
	pendant_light.light_energy = 0.7
	pendant_light.omni_range = 3.0
	pendant_light.light_cull_mask = 1
	pendant_light.add_to_group(LIGHTS)
	add_child(pendant_light)

	var beanbag: StaticBody3D = ChairScript.new()
	beanbag.name = "BeanBag"
	beanbag.setup(ChairScript.BEANBAG, Color(0.5, 0.32, 1.0))
	beanbag.position = Vector3(-1.75, 0, -1.6)
	beanbag.rotation.y = PI - 0.5
	add_child(beanbag)


# ---------------------------------------------------------------- PC corner

func _build_pc_corner() -> void:
	var west := -SIZE.x / 2.0
	var desk_z := -1.6
	var desk := StaticBody3D.new()
	desk.name = "PCDesk"
	desk.position = Vector3(west + 0.4, 0, desk_z)
	desk.rotation.y = PI / 2.0  # front (+Z) faces east, into the room
	# Kenney's desk (its drawer at the front), stained near-black; boxes if missing.
	var desk_look := Materials.kenney_furniture("desk", AABB(Vector3(-0.75, 0, -0.35), Vector3(1.5, 0.76, 0.7)))
	var top_mat := Materials.surface("black_wood")
	var legs := Materials.surface("metal")
	if desk_look:
		desk_look.name = "Desk"
		Materials.kenney_colours(desk_look, {"wood": DESK_WOOD})
		desk.add_child(TwoLooks.scanned(desk_look, "metal_office_desk"))
	var solid_parts := [[Vector3(1.5, 0.04, 0.7), Vector3(0, 0.74, 0), top_mat],
		[Vector3(0.05, 0.72, 0.65), Vector3(-0.72, 0.36, 0), legs], [Vector3(0.05, 0.72, 0.65), Vector3(0.72, 0.36, 0), legs]]
	for part: Array in solid_parts:
		if desk_look:
			desk.add_child(Build.box_shape(part[0], part[1]))
		else:
			Build.add_box(desk, part[0], part[1], part[2])
	add_child(desk)
	var desk_glow: MeshInstance3D = LedStripScript.new()
	desk_glow.name = "DeskGlow"
	desk_glow.setup(1.4, 0.15, false, Color(0.5, 0.3, 1.0))
	desk_glow.brightness = 5.0
	desk_glow.position = Vector3(west + 0.76, 0.7, desk_z)
	desk_glow.rotation.y = PI / 2.0
	add_child(desk_glow)

	pc_monitor = PCMonitorScript.new()
	pc_monitor.setup()
	pc_monitor.position = Vector3(west + 0.25, 0.76, desk_z)
	pc_monitor.rotation.y = PI / 2.0
	add_child(pc_monitor)
	add_child(_desk_gadget("computerKeyboard", Vector3(0.44, 0.02, 0.14), Vector3(west + 0.55, 0.77, desk_z)))
	add_child(_desk_gadget("computerMouse", Vector3(0.06, 0.03, 0.1), Vector3(west + 0.55, 0.775, desk_z + 0.35)))

	# PC tower under the desk with a glowing side panel.
	var tower := StaticBody3D.new()
	tower.name = "PCTower"
	tower.position = Vector3(west + 0.35, 0, desk_z - 0.5)
	tower.rotation.y = PI / 2.0
	Build.add_box(tower, Vector3(0.22, 0.46, 0.45), Vector3(0, 0.23, 0), Materials.surface("metal"))
	Build.add_box(tower, Vector3(0.005, 0.36, 0.35), Vector3(0.112, 0.25, 0), Build.glow_material(ACCENT_2, 1.4), false)
	# RGB fans behind the glass side panel.
	for spec in [[0.34, Color(0.2, 0.8, 1.0)], [0.15, Color(1.0, 0.25, 0.85)]]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.055
		ring.outer_radius = 0.07
		ring.material = Build.glow_material(spec[1], 3.0)
		var fan := MeshInstance3D.new()
		fan.mesh = ring
		fan.position = Vector3(0.116, spec[0], 0.0)
		fan.rotation.z = PI / 2.0
		tower.add_child(fan)
	add_child(tower)

	var desk_chair: StaticBody3D = ChairScript.new()
	desk_chair.name = "DeskChair"
	desk_chair.setup(ChairScript.GAMING, Color(0.8, 0.08, 0.12))
	desk_chair.position = Vector3(west + 1.25, 0, desk_z)
	desk_chair.rotation.y = -PI / 2.0  # facing the monitor
	add_child(desk_chair)

	# Desk clutter: an arm lamp, a little succulent, and a rubber duck you can throw.
	Furniture.decor(self, "desk_lamp_arm_01", Transform3D(Basis(Vector3.UP, -PI / 2.0 + 0.5), Vector3(west + 0.2, 0.76, desk_z + 0.62)))
	Furniture.plant(self, Vector3(west + 0.3, 0.76, desk_z - 0.62), "potted_plant_04", 0.0, false)
	var duck := Pickable.new()
	duck.name = "RubberDuck"
	duck.display_name = "rubber duck"
	duck.mass = 0.05
	duck.position = Vector3(west + 0.62, 0.78, desk_z - 0.45)
	duck.rotation.y = PI / 2.0 + 0.4
	duck.add_child(Materials.model("rubber_duck_toy", 0.35))
	duck.add_child(Build.box_shape(Vector3(0.075, 0.1, 0.105), Vector3(0, 0.05, 0)))
	add_child(duck)
	var desk_light := OmniLight3D.new()  # the arm lamp's glow on the desk
	desk_light.name = "DeskLampLight"
	desk_light.position = Vector3(west + 0.5, 1.25, desk_z + 0.35)
	desk_light.light_color = Color(1.0, 0.62, 0.3)
	desk_light.light_energy = 1.6
	desk_light.omni_range = 2.6
	desk_light.add_to_group(LIGHTS)
	add_child(desk_light)


## Kenney's keyboard or mouse (CC0) at the box's size and spot, turned to face
## the chair; a dark box if the model is missing.
func _desk_gadget(piece: String, size: Vector3, pos: Vector3) -> Node3D:
	var look := Materials.kenney_furniture(piece, AABB(Vector3(-size.x / 2.0, 0, -size.z / 2.0), Vector3(size.x, size.y, size.z)))
	if look == null:
		return _rotated_box(size, Color(0.06, 0.06, 0.07), pos, PI / 2.0)
	look.name = piece.to_pascal_case()
	Materials.kenney_colours(look, {"metalDark": Color(0.06, 0.06, 0.07), "metalMedium": Color(0.16, 0.16, 0.18)})
	look.position = pos - Vector3(0, size.y / 2.0, 0)
	look.rotation.y = PI / 2.0
	return look


func _rotated_box(size: Vector3, color: Color, pos: Vector3, yaw: float) -> MeshInstance3D:
	var mesh := Build.box_mesh(size, Build.material(color, 0.4), pos)
	mesh.rotation.y = yaw
	return mesh


# ---------------------------------------------------------------- decor

func _build_decor() -> void:
	arcade = ArcadeScript.new()
	arcade.setup(ACCENT)
	arcade.position = Vector3(SIZE.x / 2.0 - 0.45, 0, -3.6)
	arcade.rotation.y = -PI / 2.0
	add_child(arcade)

	Furniture.plant(self, Vector3(-SIZE.x / 2.0 + 0.45, 0, -SIZE.z / 2.0 + 0.45), "potted_plant_01")
	Furniture.plant(self, Vector3(SIZE.x / 2.0 - 0.5, 0, SIZE.z / 2.0 - 0.5), "potted_plant_02", 0.7)
	Furniture.decor(self, "cardboard_box_01", Transform3D(Basis(Vector3.UP, 0.25), Vector3(-SIZE.x / 2.0 + 1.1, 0.183, -SIZE.z / 2.0 + 0.4)))
	Furniture.decor(self, "dartboard", Transform3D(Basis(Vector3.UP, PI), Vector3(3.9, 1.75, SIZE.z / 2.0 - 0.005)))
	Furniture.decor(self, "wall_clock", Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(SIZE.x / 2.0 - 0.005, 2.35, -1.55)))
	Furniture.lamp(self, Vector3(-SIZE.x / 2.0 + 0.35, 0, -0.15), LIGHTS, true)

	# Three framed posters on the wall behind the spawn; main.gd puts the
	# covers of recently played games on them.
	var south := SIZE.z / 2.0 - 0.02
	var placeholder: Array[Texture2D] = [
		Furniture.gradient_art(Color(0.4, 0.1, 0.6), Color(0.1, 0.6, 0.9)),
		Furniture.gradient_art(Color(0.9, 0.3, 0.3), Color(0.3, 0.1, 0.5)),
		Furniture.gradient_art(Color(0.1, 0.5, 0.4), Color(0.9, 0.8, 0.2)),
	]
	for i in 3:
		var xform := Transform3D(Basis(Vector3.UP, PI), Vector3(-2.6 + 2.6 * i, 1.65, south))  # between the windows
		poster_materials.append(Furniture.poster(self, xform, Vector2(0.6, 0.9), placeholder[i]))
