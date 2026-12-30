class_name DayNight
extends Node3D
## The sun and moon going round, and the sky, outdoor light and fog following
## them. One in-game day lasts day_minutes real minutes (24 by default). Only the outside world
## is lit by the sun and moon (render layer 3, OUTSIDE): the rooms keep their
## own lamps and neon, and the house walls would let sunlight leak in otherwise.

signal night_changed(is_night: bool)

const OUTSIDE := 4  # render layer 3: terrain, house exterior, town, trees
const CAVE_DARK := Color(0.09, 0.08, 0.17)
const MOON_TURN := 150.0  # seconds for your moon to turn once, seen from the island
const PLANET_TURN := 240.0  # and for the planet, seen from the moon
const PLANET_WAY := Vector3(-0.86, 0.47, -0.11)  # what the gaming chair's window looks at
const DAY_MINUTES := 24.0  # the default: one game hour per real minute
## Real minutes per game day (the World settings' "Day length").
static var day_minutes := DAY_MINUTES

## 0..24
var hour := 17.0
var paused := false
var is_night := false
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_material := ShaderMaterial.new()
var env: Environment
## The sea of the planet you are on, if it has one (Planets sets it).
var sea_material: ShaderMaterial
## Daylight 0 (night) .. 1 (midday), for the outdoor ambient light.
var daylight := 1.0
## From the weather (0..1): grey skies and a weaker sun; fog pulls the view in.
var overcast := 0.0
var fog_amount := 0.0
## The view distance's fog, set by the graphics mode; fog shortens it.
var fog_begin := 100.0
var fog_end := 280.0
var _refresh := 0.0
var _sky := Sky.new()
var _cave := false  # down the mine: no sky, no sun
var _spin := 0.0
var _space := false  # up on the moon: stars, a steady sun, no weather


func setup(environment: Environment) -> void:
	env = environment
	name = "DayNight"
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_cull_mask = OUTSIDE
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_normal_bias = 3.0  # long walls seen edge-on to the sun stay clean
	sun.shadow_blur = 0.4  # a clean edge, as if drawn
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_cull_mask = OUTSIDE
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)

	sky_material.shader = preload("res://shaders/drawn_sky.gdshader")
	sky_material.set_shader_parameter("clouds", preload("res://assets/sky/clouds.png"))
	_sky.radiance_size = Sky.RADIANCE_SIZE_32  # nothing is lit by it
	_sky.sky_material = sky_material
	_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL  # cheap: the sky changes slowly
	env.background_mode = Environment.BG_SKY
	env.sky = _sky
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_curve = 1.4
	env.fog_sky_affect = 0.0
	_update()


## Lifelike (High): the sky lights things, so it's sharper, and the sun's
## shadows soften with distance.
func look_real(real: bool) -> void:
	Realism.swap(sky_material)
	_sky.radiance_size = Sky.RADIANCE_SIZE_256 if real else Sky.RADIANCE_SIZE_32
	sun.light_angular_distance = 0.5 if real else 0.0
	sun.shadow_blur = 1.0 if real else 0.4
	sun.shadow_normal_bias = 1.5 if real else 3.0


## On the moon the sky is black and full of stars, whatever the hour. The
## clock keeps going, so you still know when it's bedtime.
func set_space(on: bool) -> void:
	_space = on
	env.fog_enabled = not on
	if on:
		var stars := ShaderMaterial.new()
		stars.shader = preload("res://shaders/space_sky.gdshader")
		stars.set_shader_parameter("planet_way", PLANET_WAY)
		_sky.sky_material = stars
	else:
		_sky.sky_material = sky_material
	_update()


## Down in the mine: rock all round, and a dark blue haze.
func set_cave(on: bool) -> void:
	_cave = on
	env.background_mode = Environment.BG_COLOR if on else Environment.BG_SKY
	env.background_color = CAVE_DARK
	_update()


func _process(delta: float) -> void:
	if not paused:
		hour = fposmod(hour + delta * 24.0 / (day_minutes * 60.0), 24.0)
	_spin += delta
	if _space:
		(_sky.sky_material as ShaderMaterial).set_shader_parameter("spin", fposmod(_spin / PLANET_TURN, 1000.0))
	elif not _cave:
		sky_material.set_shader_parameter("moon_spin", fposmod(_spin / MOON_TURN, 1.0))
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.25
		_update()


func set_hour(value: float) -> void:
	hour = fposmod(value, 24.0)
	_update()


## Where your moon stands in the island's sky.
func moon_way() -> Vector3:
	var turn := hour / 24.0 * TAU
	var up := 0.50 + 0.14 * sin(turn * 2.0)
	return Vector3(-sin(turn) * cos(up), sin(up), cos(turn) * cos(up))


## Sun height: 1 at noon, 0 at 6:00 and 18:00, -1 at midnight.
func sun_height() -> float:
	return sin((hour - 6.0) / 24.0 * TAU)


func _update() -> void:
	var angle := (hour - 6.0) / 24.0 * TAU  # 0 at sunrise, PI at sunset
	# The sun rises in the east (+x), crosses the south sky, sets in the west.
	sun.rotation = Vector3(-angle, PI / 2.0 + 0.35, 0.0)
	# Your moon goes round once a day, opposite the sun, and never sets.
	var way := moon_way()
	moon.basis = Basis.looking_at(-way)
	var height := sun_height()
	daylight = smoothstep(-0.12, 0.35, height)
	var golden := 1.0 - smoothstep(0.0, 0.35, absf(height))  # near the horizon
	sun.light_energy = smoothstep(-0.05, 0.15, height) * 0.62 * (1.0 - overcast * 0.65)
	sun.light_color = Color(1.0, 0.90, 0.74).lerp(Color(1.0, 0.55, 0.28), golden)
	sun.visible = height > -0.08
	moon.light_energy = (1.0 - smoothstep(-0.2, 0.05, height)) * 0.22
	moon.visible = height < 0.08

	if _cave:
		sun.visible = false
		moon.visible = false
		env.fog_light_color = CAVE_DARK
		env.fog_light_energy = 1.0
		env.fog_depth_begin = 14.0
		env.fog_depth_end = 75.0
		_tell_night(height)
		return
	if _space:
		sun.rotation = Vector3(-0.75, 0.7, 0.0)
		sun.light_energy = 0.6
		sun.light_color = Color(1.0, 0.97, 0.92)
		sun.visible = true
		moon.visible = false
		_tell_night(height)
		return

	var top := Color(0.03, 0.04, 0.16).lerp(Color(0.17, 0.36, 0.62), daylight).lerp(Color(0.36, 0.22, 0.56), golden * 0.75)
	var horizon := Color(0.16, 0.13, 0.36).lerp(Color(0.80, 0.84, 0.80), daylight).lerp(Color(1.0, 0.56, 0.32), golden * 0.85)
	var light := Color(0.26, 0.26, 0.50).lerp(Color(0.98, 0.94, 0.86), daylight).lerp(Color(1.0, 0.78, 0.56), golden * 0.9)
	var shade := Color(0.15, 0.14, 0.36).lerp(Color(0.60, 0.67, 0.78), daylight).lerp(Color(0.80, 0.42, 0.52), golden * 0.85)
	var grey := Color(0.56, 0.60, 0.68) * lerpf(0.2, 1.0, daylight)
	top = top.lerp(grey * 0.85, overcast * 0.8)
	horizon = horizon.lerp(grey, overcast * 0.7)
	light = light.lerp(grey * 1.15, overcast * 0.8)
	shade = shade.lerp(grey * 0.8, overcast * 0.8)
	# Below the horizon you're looking at far-off sea (high up on a hill or a
	# paraglider), so the sky's lower half is sea-coloured, not a grey band.
	var sea := Color(0.15, 0.36, 0.48).lerp(Color(0.05, 0.08, 0.22), 1.0 - daylight).lerp(horizon, 0.25)
	for pair: Array in [["top", top], ["horizon", horizon], ["sea", sea], ["cloud_light", light], ["cloud_shade", shade],
			["sun_colour", Color(1.0, 0.97, 0.80).lerp(Color(1.0, 0.70, 0.42), golden) if height > -0.08 else Color(0.92, 0.95, 1.0)],
			["night", 1.0 - daylight], ["turn", hour / 24.0], ["moon_way", way], ["moon_there", (1.0 - overcast * 0.85) * (1.0 - fog_amount)]]:
		sky_material.set_shader_parameter(pair[0], pair[1])
	if sea_material:
		sea_material.set_shader_parameter("light", Color(0.22, 0.24, 0.48).lerp(Color.WHITE, daylight).lerp(Color(1.0, 0.72, 0.66), golden * 0.7))
		sea_material.set_shader_parameter("far_colour", sea)
		sea_material.set_shader_parameter("far_from", fog_begin)
		sea_material.set_shader_parameter("far_to", lerpf(fog_end, 70.0, fog_amount) * 0.95)
	env.fog_light_color = horizon
	env.fog_light_energy = lerpf(0.3, 1.0, daylight)
	env.fog_depth_begin = lerpf(fog_begin, 4.0, fog_amount)
	env.fog_depth_end = lerpf(fog_end, 70.0, fog_amount)

	_tell_night(height)


func _tell_night(height: float) -> void:
	var night := height < -0.05
	if night != is_night:
		is_night = night
		night_changed.emit(night)


## The light outside, for the outdoor half of the ambient blend.
func outdoor_ambient() -> Array:
	if _cave:
		return [Color(0.74, 0.70, 1.0), 0.95]
	if _space:
		return [Color(0.66, 0.68, 1.0), 0.5]
	# Shadows are a cool violet blue, as in the characters.
	var color := Color(0.40, 0.42, 0.85).lerp(Color(0.70, 0.71, 0.92), daylight)
	return [color.lerp(Color(0.55, 0.58, 0.64), overcast * 0.5), lerpf(0.36, 0.52, daylight) * (1.0 - overcast * 0.2)]  # moonlit nights, not pitch black
