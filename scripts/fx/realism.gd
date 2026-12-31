class_name Realism
extends RefCounted
## The High graphics look: photographed surfaces with relief and shine, light
## that bounces, contact shadows, reflections, film colours, a lifelike sky and
## sea, and no ink. Battery saver and Balanced stay drawn (Drawn). Switches
## while you play: Drawn keeps every material it has met and asks here.

const SHADERS := {
	"res://shaders/toon.gdshader": "res://shaders/toon_real.gdshader",
	"res://shaders/terrain.gdshader": "res://shaders/terrain_real.gdshader",
	"res://shaders/sea.gdshader": "res://shaders/sea_real.gdshader",
	"res://shaders/drawn_sky.gdshader": "res://shaders/sky_real.gdshader",
}
const INK := "res://shaders/toon_ink.gdshader"
const GROUND := {"grass": "leafy_grass", "sand": "coast_sand_01", "rock": "aerial_rocks_02"}

## Material names in the kits, and the photographed set their grain comes from.
const GRAINS := {"wood": "smoked_walnut_veneer", "carpet": "knitted_fleece"}

static var on := false
static var _grain: Texture2D
static var _smooth := {}  # path -> Texture2D


## The picture as film would take it. Only on Forward+ do all of these show.
static func light_up(env: Environment, viewport: Viewport, day_night: DayNight) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_ACES if on else Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.35 if on else 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if on else Environment.REFLECTION_SOURCE_DISABLED
	env.ssao_enabled = on
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.4
	env.ssao_light_affect = 0.12
	env.ssil_enabled = on
	env.ssil_radius = 4.0
	env.ssil_intensity = 1.0
	env.ssr_enabled = on
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.3
	env.sdfgi_enabled = on
	env.sdfgi_use_occlusion = true  # or the sun would leak in through the walls
	env.sdfgi_min_cell_size = 0.2
	env.sdfgi_cascades = 5
	viewport.use_taa = on
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	if day_night:
		day_night.look_real(on)


## A drawn material's lifelike self: what it came with, and more. `was` is what
## Drawn put away.
static func dress(mat: BaseMaterial3D, was: Dictionary) -> void:
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.metallic = was["metallic"]
	mat.metallic_specular = 0.5
	mat.roughness = was["roughness"]
	mat.roughness_texture = _picture(was["roughness_texture"])
	mat.metallic_texture = _picture(was["metallic_texture"])
	mat.normal_texture = _picture(was["normal_texture"])
	mat.normal_enabled = was["normal_enabled"]
	mat.ao_texture = _picture(was["ao_texture"])
	mat.ao_enabled = was["ao_enabled"]
	mat.clearcoat_enabled = was["clearcoat_enabled"]
	mat.rim_enabled = was["rim_enabled"]
	if was.has("photo"):
		_photograph(mat, was["photo"])
	elif not mat.normal_enabled and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled:
		_roughen(mat, was.get("scale", 1.0))


## A Materials surface, as photographed: its colour, relief, shine and shadowed cracks.
static func _photograph(mat: BaseMaterial3D, photo: Array) -> void:
	var path := func(map: String) -> String: return Materials.TEXTURE_DIR % [photo[0], map]
	mat.albedo_texture = load(path.call("albedo"))
	mat.roughness = photo[1]
	mat.roughness_texture = load(path.call("roughness"))
	mat.normal_enabled = true
	mat.normal_texture = load(path.call("normal"))
	mat.normal_scale = photo[2]
	if ResourceLoader.exists(path.call("ao")):
		mat.ao_enabled = true
		mat.ao_texture = load(path.call("ao"))
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


## Plain colours get a fine grain and uneven wear, at the same size on
## everything: `scale` is how much its model is blown up.
static func _roughen(mat: BaseMaterial3D, scale: float) -> void:
	mat.roughness = maxf(mat.roughness, 0.45) if mat.metallic < 0.3 else mat.roughness
	mat.normal_enabled = true
	mat.normal_texture = null
	mat.detail_enabled = true
	mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	mat.detail_albedo = _wear()
	mat.detail_normal = load(Materials.TEXTURE_DIR % ["plastered_wall_04", "normal"])
	for made_of: String in GRAINS:  # a kit's plain "wood" gets a real wood's grain, its cloth a weave
		if mat.resource_name.containsn(made_of):
			mat.detail_albedo = _grain_of(GRAINS[made_of])
			mat.detail_normal = load(Materials.TEXTURE_DIR % [GRAINS[made_of], "normal"])
	mat.uv2_triplanar = true
	mat.uv2_scale = Vector3.ONE * scale / 1.8


## A photographed surface's light and dark, without its colour, to go over any colour.
static func _grain_of(texture_set: String) -> Texture2D:
	if not _smooth.has(texture_set):
		var image := (load(Materials.TEXTURE_DIR % [texture_set, "albedo"]) as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_L8)
		image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		var middle := 0.0
		for y in 16:
			for x in 16:
				middle += image.get_pixel(x * 16, y * 16).r / 256.0
		for y in 256:
			for x in 256:
				image.set_pixel(x, y, Color(clampf(image.get_pixel(x, y).r / maxf(middle, 0.02) * 0.82, 0.35, 1.0), 0, 0))
		image.convert(Image.FORMAT_RGB8)
		image.generate_mipmaps()
		_smooth[texture_set] = ImageTexture.create_from_image(image)
	return _smooth[texture_set]


## Back to drawn: the parts Drawn doesn't put right itself.
static func undress(mat: BaseMaterial3D, was: Dictionary) -> void:
	mat.detail_enabled = false
	mat.detail_albedo = null
	mat.detail_normal = null
	if was.has("photo"):
		mat.albedo_texture = Materials.picture(was["photo"][0])


static func _picture(kept: Variant) -> Texture2D:
	return load(kept) as Texture2D if kept is String else kept as Texture2D


## A picture with its smaller copies, so it doesn't shimmer far off.
static func with_mipmaps(path: String) -> Texture2D:
	if not _smooth.has(path):
		var picture := load(path) as Texture2D
		var image := picture.get_image()
		if image and not image.has_mipmaps():
			if image.is_compressed():
				image.decompress()
			image.generate_mipmaps()
			picture = ImageTexture.create_from_image(image)
		_smooth[path] = picture
	return _smooth[path]


## Light and dark smudges, tiling.
static func _wear() -> Texture2D:
	if _grain == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.012
		noise.fractal_octaves = 5
		var image := noise.get_seamless_image(256, 256)
		image.convert(Image.FORMAT_RGBA8)
		for y in 256:
			for x in 256:
				var v := lerpf(0.90, 1.04, image.get_pixel(x, y).r)
				image.set_pixel(x, y, Color(minf(v, 1.0), minf(v * 0.99, 1.0), minf(v * 0.97, 1.0)))
		image.generate_mipmaps()
		_grain = ImageTexture.create_from_image(image)
	return _grain


## A shader of ours for its other self. Its settings stay.
static func swap(mat: ShaderMaterial) -> void:
	if mat.shader == null:
		return
	var path := mat.shader.resource_path
	if on and SHADERS.has(path):
		mat.shader = load(SHADERS[path])
	elif not on and SHADERS.values().has(path):
		mat.shader = load(SHADERS.find_key(path))
	else:
		return
	if path.contains("terrain") and on:
		for layer: String in GROUND:
			mat.set_shader_parameter(layer + "_albedo", load(Materials.TEXTURE_DIR % [GROUND[layer], "albedo"]))
			mat.set_shader_parameter(layer + "_normal", load(Materials.TEXTURE_DIR % [GROUND[layer], "normal"]))
	elif path.contains("terrain"):
		for layer: String in GROUND:
			mat.set_shader_parameter(layer + "_albedo", Materials.picture(GROUND[layer]))
			mat.set_shader_parameter(layer + "_normal", null)
	# The ink round a character is a second pass: put away, not thrown away.
	if on and mat.next_pass is ShaderMaterial and (mat.next_pass as ShaderMaterial).shader.resource_path == INK:
		mat.set_meta("ink", mat.next_pass)
		mat.next_pass = null
	elif not on and mat.has_meta("ink"):
		mat.next_pass = mat.get_meta("ink")
