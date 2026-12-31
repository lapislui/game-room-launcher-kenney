class_name Moon
extends World
## Home. Your rooms under an air dome on a small grey moon: a path, two
## benches, Synvy's bench by the front door, the mailbox, and a few
## trees. Light on purpose: it's all that's loaded while you play.

const DOME := 25.0
const MAILBOX_AT := Vector3(-5.6, 0.0, 13.0)
const TREES := [["tree_oak", Vector2(-13.0, 13.0), 4.6], ["tree_default", Vector2(16.5, 11.5), 4.0], ["tree_detailed", Vector2(-14.5, 3.5), 4.4],
	["tree_oak", Vector2(17.5, -5.5), 5.0], ["tree_default", Vector2(9.5, 20.5), 3.6], ["plant_bushLarge", Vector2(-9.0, 19.0), 1.0],
	["plant_bushDetailed", Vector2(12.8, 7.2), 0.8], ["plant_bushLarge", Vector2(-9.5, 7.0), 0.9], ["plant_bushDetailed", Vector2(0.8, 7.0), 0.6]]

var mailbox: Node3D


func build(house: HouseExterior) -> void:
	name = "Moon"
	island = MoonGround.new(11)
	middle = MoonGround.MIDDLE
	edge = DOME - 1.0
	ceiling = DOME - 3.0
	_build_ground()
	_build_dome()
	house.build(self, true)
	_build_yard()
	_set_outside_layer(self)
	set_night(true)  # it's always dark up here: the porch light stays on


## The lamps never go off.
func set_night(_night: bool) -> void:
	super(true)


func _build_ground() -> void:
	var n := island.verts_per_side
	var step := MoonGround.GRID
	var corner := MoonGround.MIDDLE - Vector2.ONE * MoonGround.REACH
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n:
		for i in n:
			var at := corner + Vector2(i, j) * step
			tool.set_uv(at / 9.0)
			tool.add_vertex(Vector3(at.x, island.height_at(at.x, at.y), at.y))
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			for k: int in [a, a + 1, a + n, a + 1, a + n + 1, a + n]:
				tool.add_index(k)
	tool.generate_normals()
	tool.generate_tangents()
	var dust := StandardMaterial3D.new()
	dust.albedo_color = Color(0.62, 0.62, 0.68)
	dust.roughness = 1.0
	dust.metallic_specular = 0.1
	dust.albedo_texture = _speckle(false)
	dust.normal_enabled = true
	dust.normal_texture = _speckle(true)
	dust.normal_scale = 0.7
	tool.set_material(dust)
	var body := StaticBody3D.new()
	body.name = "Terrain"
	var ground := MeshInstance3D.new()
	ground.mesh = tool.commit()
	body.add_child(ground)
	# Only what's under the dome is walked on, and that's level.
	body.add_child(Build.box_shape(Vector3(DOME * 2.4, 2.0, DOME * 2.4), Vector3(middle.x, Island.FLAT - 1.0, middle.y)))
	add_child(body)


static func _speckle(bumps: bool) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.02
	noise.fractal_octaves = 5
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise
	texture.as_normal_map = bumps
	texture.bump_strength = 5.0
	texture.generate_mipmaps = true
	if not bumps:
		var shades := Gradient.new()
		shades.set_color(0, Color(0.62, 0.62, 0.64))
		shades.set_color(1, Color(1, 1, 1))
		texture.color_ramp = shades
	return texture


func _build_dome() -> void:
	var ball := SphereMesh.new()
	ball.radius = DOME
	ball.height = DOME  # half a ball
	ball.is_hemisphere = true
	ball.radial_segments = 48
	ball.rings = 16
	var body := StaticBody3D.new()
	body.name = "Dome"
	body.position = Vector3(middle.x, Island.FLAT, middle.y)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/moon_dome.gdshader")
	var look := MeshInstance3D.new()
	look.mesh = ball
	look.material_override = glass
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(look)
	var wall := ball.create_trimesh_shape()
	wall.backface_collision = true  # you're inside it
	var shape := CollisionShape3D.new()
	shape.shape = wall
	body.add_child(shape)
	var rim := TorusMesh.new()
	rim.inner_radius = DOME - 0.35
	rim.outer_radius = DOME + 0.35
	rim.rings = 48
	rim.ring_segments = 8
	rim.material = Build.material(Color(0.35, 0.36, 0.42), 0.5, 0.5)
	var rim_look := MeshInstance3D.new()
	rim_look.mesh = rim
	body.add_child(rim_look)
	add_child(body)


func _build_yard() -> void:
	var yard := Node3D.new()
	yard.name = "Yard"
	add_child(yard)
	# A ring of lawn round the house, kept alive by the dome.
	var lawn := CylinderMesh.new()
	lawn.top_radius = 17.0
	lawn.bottom_radius = 17.6
	lawn.height = 0.05
	lawn.radial_segments = 48
	lawn.material = Materials.textured("leafy_grass", Color(0.50, 0.86, 0.62), 3.0)
	var lawn_look := MeshInstance3D.new()
	lawn_look.mesh = lawn
	lawn_look.position = Vector3(middle.x, -0.045, middle.y)
	yard.add_child(lawn_look)
	var concrete := Materials.surface("concrete")
	var x := HouseExterior.FRONT_DOOR_X
	var z := HouseExterior.GAME_Z1 + 2.4
	while z < Planets.ARRIVE_AT.z + 0.4:
		yard.add_child(Build.box_mesh(Vector3(1.1, 0.06, 0.7), concrete, Vector3(x, -0.02, z)))
		z += 1.0
	for spec: Array in [[Vector3(HouseExterior.GATE_X - 1.75, 0.0, HouseExterior.GAME_Z1 + 4.8), PI / 2.0], [Vector3(HouseExterior.GATE_X + 1.75, 0.0, HouseExterior.GAME_Z1 + 4.8), -PI / 2.0]]:
		var bench := GardenBench.new()
		bench.remove_from_group("bench")  # nobody's messengers come up here
		bench.position = spec[0]
		bench.rotation.y = spec[1]
		yard.add_child(bench)
	var synvy_bench := GardenBench.new()
	synvy_bench.name = "SynvyBench"
	synvy_bench.remove_from_group("bench")
	synvy_bench.position = Vector3(HouseExterior.GATE_X + 2.7, 0.0, HouseExterior.GAME_Z1 + 0.45)
	yard.add_child(synvy_bench)
	mailbox = preload("res://scripts/world/mailbox.gd").new()
	mailbox.position = MAILBOX_AT
	yard.add_child(mailbox)
	for spec: Array in TREES:
		_plant(yard, spec[0], spec[1], spec[2])
	for k in 6:  # lamps round the edge of the lawn
		var way := Vector2.from_angle(k * TAU / 6.0 + 0.4) * 17.3
		var foot := Vector3(middle.x + way.x, 0.0, middle.y + way.y)
		yard.add_child(Build.cylinder_mesh(0.05, 0.9, Build.material(Color(0.2, 0.2, 0.25), 0.5, 0.5), foot + Vector3(0, 0.45, 0)))
		yard.add_child(Build.sphere_mesh(0.13, Build.glow_material(Color(1.0, 0.8, 0.5), 2.4), foot + Vector3(0, 0.98, 0)))


func _plant(yard: Node3D, kind: String, at: Vector2, tall: float) -> void:
	var path := Drawn.model_path(Nature.TREE_DIR + kind + ".glb")
	if not ResourceLoader.exists(path):
		return
	var plant := (load(path) as PackedScene).instantiate() as Node3D
	Materials.kenney_colours(plant, Nature.RECOLOUR)
	for mesh: MeshInstance3D in plant.find_children("*", "MeshInstance3D", true, false):
		for k in mesh.get_surface_override_material_count():
			(mesh.get_active_material(k) as BaseMaterial3D).metallic = 0.0  # Kenney's come fully metallic
	var own := Materials.mesh_bounds(plant)
	plant.scale = Vector3.ONE * (tall / maxf(own.size.y, 0.01))
	var body := StaticBody3D.new()
	body.name = "Tree" if tall > 2.0 else "Plant"
	body.position = Vector3(at.x, 0.0, at.y)
	body.rotation.y = at.x * 1.7
	body.add_child(TwoLooks.new(plant, func() -> Node3D:
		var box := AABB(own.position * plant.scale.x, own.size * plant.scale.x)
		if ResourceLoader.exists("res://assets/models/real/trees/%s.glb" % kind):
			return Nature.tree_node(kind, box)
		return TwoLooks.fit(Materials.poly_haven_model("shrub_03" if kind.contains("bush") else "fern_02"), box)))
	if tall > 2.0:
		body.add_child(Build.cylinder_shape(0.25, tall * 0.7, Vector3(0, tall * 0.35, 0)))
	yard.add_child(body, true)
