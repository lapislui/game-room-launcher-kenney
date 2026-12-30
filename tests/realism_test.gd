extends SceneTree
## High graphics (scripts/fx/realism.gd): every material turns lifelike, and
## turns back exactly as drawn as it was.
##   godot --headless --fixed-fps 60 --path . --script res://tests/realism_test.gd

const PROPS := ["diffuse_mode", "specular_mode", "roughness", "roughness_texture", "metallic", "metallic_specular", "metallic_texture",
	"normal_enabled", "normal_texture", "ao_enabled", "ao_texture", "clearcoat_enabled", "rim_enabled", "albedo_texture", "albedo_color", "detail_enabled"]

var _failures := 0
var _main: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(good: bool, text: String) -> void:
	if not good:
		_failures += 1
		print("FAIL: ", text)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	for file: String in ["library", "settings", "save", "planner"]:
		_main.set(file + "_path", "user://realism_test_%s.json" % file)
		_forget(file)
	_main.show_main_menu = false
	_main.load_save_on_start = false
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"
	root.add_child(_main)
	_main.synvy.base_url = "http://127.0.0.1:1"
	await _frames(10)
	_graphics("balanced")
	await _main.planets.go(Planets.ISLAND)
	await _frames(30)
	var before := _picture_of_all()
	_check(before.size() > 100, "the town's materials are known: %d" % before.size())
	_check(not _main._env.sdfgi_enabled and _main.ink_pass.visible, "balanced is drawn, with ink")

	_graphics("high")
	await _frames(5)
	var env: Environment = _main._env
	_check(Realism.on and env.sdfgi_enabled and env.ssao_enabled and env.ssr_enabled and root.use_taa, "High has the light, shadows and reflections")
	_check(not _main.ink_pass.visible, "and no ink")
	var toon := 0
	var relief := 0
	for ref: WeakRef in Drawn._known:
		var mat := ref.get_ref() as BaseMaterial3D
		if mat and mat.diffuse_mode == BaseMaterial3D.DIFFUSE_TOON:
			toon += 1
		if mat and mat.normal_enabled:
			relief += 1
	_check(toon == 0, "%d materials are still drawn" % toon)
	_check(relief > 80, "most have relief: %d" % relief)
	var road := _main.find_child("Streets", true, false) as MeshInstance3D
	var asphalt := road.material_override as BaseMaterial3D
	_check(asphalt.normal_texture != null and asphalt.ao_enabled and asphalt.albedo_texture.resource_path.contains("asphalt_02"), "the road is photographed asphalt")
	var ground := (_main.world.find_child("TerrainMesh", true, false) as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
	_check(ground.shader.resource_path.contains("terrain_real") and ground.get_shader_parameter("rock_normal") != null, "so is the ground")
	_check(_main.day_night.sky_material.shader.resource_path.contains("sky_real"), "a lifelike sky")
	# Made while it's on: lifelike from the start.
	_check(Build.material(Color.RED).diffuse_mode == BaseMaterial3D.DIFFUSE_BURLEY, "new things are lifelike too")

	_graphics("balanced")
	await _frames(5)
	var after := _picture_of_all()
	var changed := 0
	for id: int in before:
		if after.has(id) and after[id] != before[id]:
			changed += 1
			if changed <= 3:
				print("   was ", before[id], "\n   now ", after[id])
	_check(changed == 0, "%d of %d materials didn't come back as they were" % [changed, before.size()])
	_check(ground.shader.resource_path.ends_with("terrain.gdshader") and _main.ink_pass.visible and not env.sdfgi_enabled, "drawn again")
	_graphics("battery")
	_check(not Realism.on, "battery saver is drawn")
	for file: String in ["library", "settings", "save", "planner"]:
		_forget(file)
	print("REALISM TEST PASSED" if _failures == 0 else "REALISM TEST FAILED: %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _graphics(mode: String) -> void:
	_main.settings.graphics = mode
	_main._apply_settings()


## Every known material's settings (and a shader's, and its ink), by id.
func _picture_of_all() -> Dictionary:
	var out := {}
	for ref: WeakRef in Drawn._known:
		var mat: Variant = ref.get_ref()
		if mat is ShaderMaterial:
			out[mat.get_instance_id()] = [mat.shader, mat.next_pass]
		elif mat is BaseMaterial3D:
			out[mat.get_instance_id()] = PROPS.map(func(prop: String) -> Variant: return mat.get(prop))
	return out


func _forget(file: String) -> void:
	var path := ProjectSettings.globalize_path("user://realism_test_%s.json" % file)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
