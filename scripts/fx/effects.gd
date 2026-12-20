class_name Effects
extends Node
## Atmosphere and feedback that make the place feel alive:
## - Sound spaces: sound effects and ambience go through a "World" bus with a
##   room echo indoors (bigger in the garage) and muffling underwater and in
##   the cockpit. Music keeps its own bus, untouched.
## - A soft vignette that deepens underwater.
## - Colour grading by time of day: warm and rich at golden hour, cooler and
##   deeper at night.
## - On Balanced and High only: volumetric fog outdoors (sunbeams, morning and
##   evening haze, thicker in foggy weather) and dust motes drifting in the rooms.
## - Sparkle bursts for moments: a shell or gem found, a game going into the console.
## Camera feel (sprint and speed field of view, landing and crash shake) lives
## in player.gd and car.gd.

const WORLD_BUS := "World"
const REVERB := 0  # effect slots on the World bus
const LOWPASS := 1

var main: Node
var _tick := 0.0
var _vignette: ShaderMaterial
var _vignette_amount := 0.18
var _fog_density := 0.0
var _atmosphere := false  # volumetric fog and dust (Balanced and High)
var _dust: Array[GPUParticles3D] = []


func _init(owner_main: Node) -> void:
	name = "Effects"
	main = owner_main


func _ready() -> void:
	Effects.world_bus()
	_build_vignette()
	_build_dust()


## Called by main whenever the graphics mode changes.
func set_quality(mode: String) -> void:
	_atmosphere = mode != "battery"
	var env: Environment = main.get("_env")
	if env:
		env.volumetric_fog_enabled = _atmosphere
		if _atmosphere:
			env.volumetric_fog_density = _fog_density
			env.volumetric_fog_anisotropy = 0.6  # light scatters forward: beams towards the sun
			env.volumetric_fog_length = 48.0 if mode == "balanced" else 80.0
			env.volumetric_fog_detail_spread = 2.0
			env.volumetric_fog_ambient_inject = 0.15
			env.volumetric_fog_sky_affect = 0.0
	for dust in _dust:
		dust.emitting = _atmosphere
		dust.visible = _atmosphere


func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.1
		_update_sound_space()
	_update_vignette(delta)
	_update_grading(delta)


# ---------------------------------------------------------------- sound spaces

## The bus for sounds that happen in the world (not music or menus), made on
## first use. Returns its name, for an audio player's `bus`.
static func world_bus() -> StringName:
	if AudioServer.get_bus_index(WORLD_BUS) >= 0:
		return WORLD_BUS
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, WORLD_BUS)
	AudioServer.set_bus_send(bus, "Master")
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.35
	reverb.damping = 0.6
	reverb.spread = 0.8
	reverb.dry = 1.0
	reverb.wet = 0.0
	AudioServer.add_bus_effect(bus, reverb, REVERB)
	var lowpass := AudioEffectLowPassFilter.new()
	lowpass.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(bus, lowpass, LOWPASS)
	AudioServer.set_bus_effect_enabled(bus, REVERB, false)
	AudioServer.set_bus_effect_enabled(bus, LOWPASS, false)
	return WORLD_BUS


## Which space the player's ears are in: "room", "garage" or "outside".
func space_at(pos: Vector3) -> String:
	if main.is_indoors(pos):
		return "room"
	var garage := HouseExterior.GARAGE
	if garage.has_point(Vector2(pos.x, pos.z)) and pos.y < HouseExterior.GARAGE_DOOR_HEIGHT + 0.6:
		return "garage"
	return "outside"


func _update_sound_space() -> void:
	var bus := AudioServer.get_bus_index(WORLD_BUS)
	var player: Node3D = main.get("player")
	if bus < 0 or player == null:
		return
	var reverb := AudioServer.get_bus_effect(bus, REVERB) as AudioEffectReverb
	var lowpass := AudioServer.get_bus_effect(bus, LOWPASS) as AudioEffectLowPassFilter
	var space := space_at(player.global_position)
	var wet := {"room": 0.12, "garage": 0.28, "outside": 0.0}[space] as float
	reverb.room_size = 0.75 if space == "garage" else 0.35
	reverb.wet = lerpf(reverb.wet, wet, 0.3)
	AudioServer.set_bus_effect_enabled(bus, REVERB, reverb.wet > 0.01)
	var cutoff := 20000.0
	if player.has_method("is_underwater") and player.driving == null and player.is_underwater():
		cutoff = 500.0
	elif player.driving != null and not bool(player.driving.get("chase_camera")):
		cutoff = 3200.0  # inside the cabin
	lowpass.cutoff_hz = lerpf(lowpass.cutoff_hz, cutoff, 0.35)
	AudioServer.set_bus_effect_enabled(bus, LOWPASS, lowpass.cutoff_hz < 15000.0)


# ---------------------------------------------------------------- vignette

func _build_vignette() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float amount = 0.18;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.02, 1.0);
void fragment() {
	vec2 d = UV - vec2(0.5);
	float v = smoothstep(0.35, 0.85, length(d * vec2(1.0, 0.75)) * 1.25);
	COLOR = vec4(tint.rgb, v * amount);
}
"""
	_vignette = ShaderMaterial.new()
	_vignette.shader = shader
	var rect := ColorRect.new()
	rect.name = "Vignette"
	rect.material = _vignette
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.name = "VignetteLayer"
	layer.layer = -1  # over the 3D view, under every bit of HUD
	layer.add_child(rect)
	add_child(layer)


func _update_vignette(delta: float) -> void:
	var player: Node = main.get("player")
	var target := 0.18
	var tint := Color(0.0, 0.0, 0.02)
	if player and player.driving == null and player.is_underwater():
		target = 0.6
		tint = Color(0.0, 0.06, 0.08)
	_vignette_amount = lerpf(_vignette_amount, target, clampf(delta * 3.0, 0.0, 1.0))
	_vignette.set_shader_parameter("amount", _vignette_amount)
	_vignette.set_shader_parameter("tint", tint)


# ---------------------------------------------------------------- grading and fog

## Saturation and contrast by time of day, and the volumetric fog's density.
func _update_grading(delta: float) -> void:
	var env: Environment = main.get("_env")
	var day_night: Node = main.get("day_night")
	if env == null or day_night == null:
		return
	var hour: float = day_night.hour
	var daylight: float = day_night.daylight
	# Golden hour: around 6:30 and 18:30, fading over an hour and a half each side.
	var golden := maxf(1.0 - absf(hour - 6.5) / 1.5, 1.0 - absf(hour - 18.5) / 1.5)
	golden = clampf(golden, 0.0, 1.0)
	var night := 1.0 - smoothstep(0.05, 0.35, daylight)
	var rate := clampf(delta * 0.5, 0.0, 1.0)
	env.adjustment_saturation = lerpf(env.adjustment_saturation, 1.05 + golden * 0.15 - night * 0.1, rate)
	env.adjustment_contrast = lerpf(env.adjustment_contrast, 1.08 + night * 0.05, rate)
	if not _atmosphere:
		return
	var player: Node3D = main.get("player")
	var inside: bool = player != null and main.is_indoors(player.global_position)
	var weather: Node = main.get("weather")
	var foggy: float = weather.get("fog") if weather and weather.get("fog") != null else 0.0
	# A light haze by day, thicker at dawn and dusk and in fog; none indoors
	# (the sun's light would show through the walls).
	var want: float = 0.0 if inside else 0.006 + golden * 0.014 + night * 0.004 + foggy * 0.03
	_fog_density = lerpf(_fog_density, want, clampf(delta * 1.5, 0.0, 1.0))
	env.volumetric_fog_density = _fog_density
	env.volumetric_fog_albedo = Color(1.0, 0.9, 0.78).lerp(Color(0.75, 0.82, 1.0), night)


# ---------------------------------------------------------------- dust motes

func _build_dust() -> void:
	var rooms: Array = [
		[main.get("game_room"), Vector3.ZERO, GameRoom.SIZE],
		[main.get("bedroom"), (main.get("bedroom") as Bedroom).center if main.get("bedroom") else Vector3.ZERO, Bedroom.SIZE],
	]
	for spec in rooms:
		var room: Node3D = spec[0]
		if room == null:
			continue
		var size: Vector3 = spec[2]
		var dust := GPUParticles3D.new()
		dust.name = "DustMotes"
		dust.amount = 90
		dust.lifetime = 14.0
		dust.preprocess = 14.0
		dust.fixed_fps = 20
		dust.visibility_aabb = AABB(-size / 2.0, size)
		var process := ParticleProcessMaterial.new()
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		process.emission_box_extents = size / 2.0 * Vector3(0.9, 0.45, 0.9)
		process.gravity = Vector3(0, -0.004, 0)
		process.direction = Vector3(0, 1, 0)
		process.spread = 180.0
		process.initial_velocity_min = 0.01
		process.initial_velocity_max = 0.04
		process.turbulence_enabled = true
		process.turbulence_noise_strength = 0.3
		process.turbulence_noise_scale = 3.0
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0))
		fade.set_color(1, Color(1, 1, 1, 0))
		fade.add_point(0.2, Color(1, 1, 1, 1))
		fade.add_point(0.8, Color(1, 1, 1, 1))
		var ramp := GradientTexture1D.new()
		ramp.gradient = fade
		process.color_ramp = ramp
		dust.process_material = process
		var quad := QuadMesh.new()
		quad.size = Vector2(0.012, 0.012)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color(1.0, 0.92, 0.8, 0.35)
		quad.material = mat
		dust.draw_pass_1 = quad
		dust.position = (spec[1] as Vector3) + Vector3(0, size.y * 0.5, 0)
		dust.emitting = false
		dust.visible = false
		room.add_child(dust)
		_dust.append(dust)
		# Keep the outdoor haze out of the room, seen from outside too.
		# (Volumetric fog is Forward+ only: nothing to clear on OpenGL.)
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":
			continue
		var clear := FogVolume.new()
		clear.name = "NoFog"
		clear.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		clear.size = size + Vector3(0.4, 0.4, 0.4)
		var no_fog := FogMaterial.new()
		no_fog.density = -1.0
		clear.material = no_fog
		clear.position = dust.position
		room.add_child(clear)


# ---------------------------------------------------------------- bursts

## A burst of glowing sparkles at a spot, for moments worth celebrating.
func burst(pos: Vector3, colour: Color, count := 28) -> void:
	var sparks := CPUParticles3D.new()
	sparks.name = "Sparkles"
	sparks.one_shot = true
	sparks.emitting = false
	sparks.amount = count
	sparks.lifetime = 1.1
	sparks.explosiveness = 0.9
	sparks.direction = Vector3.UP
	sparks.spread = 180.0
	sparks.initial_velocity_min = 0.6
	sparks.initial_velocity_max = 1.8
	sparks.gravity = Vector3(0, -1.2, 0)
	sparks.damping_min = 1.0
	sparks.damping_max = 2.0
	sparks.scale_amount_min = 0.6
	sparks.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	sparks.scale_amount_curve = shrink
	var quad := QuadMesh.new()
	quad.size = Vector2(0.04, 0.04)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = colour
	mat.emission_enabled = true
	mat.emission = colour
	mat.emission_energy_multiplier = 3.0
	quad.material = mat
	sparks.mesh = quad
	main.add_child(sparks)
	sparks.global_position = pos
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)
