class_name Polish
extends Node
## The finishing touches big games have, all behind one switch (Settings,
## "Experimental polish") so you can see the game with and without:
##   hits that stop for a moment, monsters that burn away, marks left on the
##   ground, light bouncing round the rooms, feet and hands that reach
##   (LimbReach), buildings hiding what's behind them, puddles, lens flare, the
##   world blurring behind menus, colours splitting when you're hurt, cars that
##   drop in pitch as they pass, and kinder jumps and sword steps.
## The battle music is in Soundscape.

const MOST_MARKS := 24
const MARK_LIFE := 14.0
const HIT_STOP := 0.07
const COYOTE := 0.12  # seconds after an edge you can still jump
const EARLY_JUMP := 0.12  # seconds before landing a jump still counts
const DRY_IN := 90.0  # seconds
const SOAK_IN := 25.0
## Buildings that are mostly air: nothing's hidden behind them.
const HOLLOW := ["water-tower", "windmill", "detail-tank", "container"]
const SCORCHED := ["fire", "electric"]

static var on := true
static var _marks: Array[Node3D] = []
static var _pictures := {}

var main: Node
var wet := 0.0
var puddles := ShaderMaterial.new()
var probes: Array[ReflectionProbe] = []
var flare := SunFlare.new()
var _lens := ColorRect.new()
var _lens_mat := ShaderMaterial.new()
var _split := 0.0
var _health := 100.0
var _blur := 0.0
var _clear := false  # nothing between you and the sun
var _look_again := 0.0
var _probing := 0
var _light_key := ""


func _init(owner_main: Node) -> void:
	name = "Polish"
	main = owner_main
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	puddles.shader = preload("res://shaders/puddles.gdshader")
	_lens_mat.shader = preload("res://shaders/lens.gdshader")
	_lens.name = "Lens"
	_lens.material = _lens_mat
	_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lens.visible = false
	var layer := CanvasLayer.new()
	layer.name = "LensLayer"
	layer.layer = -2  # over the 3D view, under the vignette and the HUD
	layer.add_child(_lens)
	layer.add_child(flare)
	add_child(layer)
	for room: Array in [[Vector3(0, GameRoom.SIZE.y / 2.0, 0), GameRoom.SIZE, 1], [main.bedroom.center + Vector3(0, Bedroom.SIZE.y / 2.0, 0), Bedroom.SIZE, 2]]:
		_add_probe(room[0], room[1], room[2])


func apply(turned_on: bool) -> void:
	on = turned_on
	for probe in probes:
		probe.visible = on
	_probing = 12
	get_viewport().use_occlusion_culling = on
	var doppler := Camera3D.DOPPLER_TRACKING_IDLE_STEP if on else Camera3D.DOPPLER_TRACKING_DISABLED
	main.player.camera.doppler_tracking = doppler
	if not on:
		clear_marks()


func _process(delta: float) -> void:
	_update_hurt(delta)
	_update_blur(delta)
	_update_probes()
	_update_wet(delta)
	_update_flare(delta)


# ---------------------------------------------------------------- hits

## Which things in front stop for a moment when a blade lands.
static func hit_stop(things: Array, body: CharacterLook, heavy: bool) -> void:
	if not on or things.is_empty():
		return
	var time := HIT_STOP * (1.7 if heavy else 1.0)
	for thing: Node in things:
		if thing is Monster:
			(thing as Monster).hold_still(time)
	if body is HeroLook:
		(body as HeroLook).hitch(time)


## The nearest thing in front that one step would bring into reach, or INF.
static func step_to(from: Vector3, dir: Vector3, things: Array) -> Vector3:
	var best := Vector3.INF
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	for thing: Node3D in things:
		if not thing is Monster or (thing as Monster).asleep:
			continue
		var way := thing.global_position - from
		way.y = 0.0
		if way.length() > 1.9 and way.normalized().dot(flat) > 0.8 and way.length() < (best - from).length():
			best = thing.global_position
	return best


## What's left of something beaten burns away where it stood.
static func burn_away(look: Node3D, parent: Node, colour: Color) -> void:
	if not on or not look.is_inside_tree():
		return
	var was := look.global_transform
	look.get_parent().remove_child(look)
	parent.add_child(look)
	look.global_transform = was
	var mats: Array[ShaderMaterial] = []
	for mesh: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var swaps: Array[ShaderMaterial] = []
		for i in mesh.mesh.get_surface_count():
			swaps.append(_burning(mesh.get_active_material(i), colour))
		mesh.material_override = null
		for i in swaps.size():
			mesh.set_surface_override_material(i, swaps[i])
		mats.append_array(swaps)
	var tween := look.create_tween()
	tween.tween_method(func(gone: float) -> void:
		for mat in mats:
			mat.set_shader_parameter("gone", gone), 0.0, 1.0, 0.9)
	tween.tween_callback(look.queue_free)


static func _burning(was: Material, colour: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/dissolve.gdshader")
	mat.set_shader_parameter("edge", colour.lerp(Color(1.0, 0.95, 0.85), 0.35))
	mat.set_shader_parameter("paint", colour)
	var plain := was as BaseMaterial3D
	if plain:
		mat.set_shader_parameter("paint", plain.albedo_color)
		mat.set_shader_parameter("vertex_paint", plain.vertex_color_use_as_albedo)
		mat.set_shader_parameter("glow", minf(plain.emission_energy_multiplier, 1.0) if plain.emission_enabled else 0.0)
		if plain.albedo_texture:
			mat.set_shader_parameter("picture", plain.albedo_texture)
	return mat


# ---------------------------------------------------------------- marks on the ground

## A mark ("splat", "crack" or "scorch") on whatever's under `at`. They fade by
## themselves, and the oldest goes when there are too many. Decals need the
## Forward+ renderer; on the other one there simply aren't any.
static func mark(parent: Node, at: Vector3, kind: String, colour: Color, size: float) -> Decal:
	var place := parent as Node3D
	if not on or place == null or not place.is_inside_tree() or RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return null
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.6, 0), at + Vector3(0, -2.2, 0), 1)
	var hit := place.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not hit["collider"] is StaticBody3D:
		return null
	_marks = _marks.filter(func(old: Variant) -> bool: return is_instance_valid(old) and not (old as Node).is_queued_for_deletion())
	for old in _marks:
		if old.global_position.distance_to(hit["position"]) < size * 0.3:
			return null
	while _marks.size() >= MOST_MARKS:
		(_marks.pop_front() as Node).queue_free()
	var decal := Decal.new()
	decal.texture_albedo = _picture(kind)
	decal.modulate = colour
	decal.size = Vector3(size, 0.7, size)
	decal.normal_fade = 0.4
	decal.upper_fade = 2.0
	decal.lower_fade = 0.5
	decal.distance_fade_enabled = true
	decal.distance_fade_begin = 40.0
	place.add_child(decal)
	decal.global_position = hit["position"]
	decal.rotation.y = randf() * TAU
	_marks.append(decal)
	var tween := decal.create_tween()
	tween.tween_interval(MARK_LIFE)
	tween.tween_property(decal, "modulate:a", 0.0, 3.0)
	tween.tween_callback(decal.queue_free)
	return decal


static func clear_marks() -> void:
	for old: Variant in _marks:
		if is_instance_valid(old):
			(old as Node).queue_free()
	_marks.clear()


## What a blast leaves, by what it's made of.
static func blast_mark(parent: Node, at: Vector3, style: String, radius: float) -> void:
	if style == "rock":
		mark(parent, at, "crack", Color(0.10, 0.08, 0.13), clampf(radius * 1.5, 1.5, 9.0))
	elif SCORCHED.has(style):
		mark(parent, at, "scorch", Color(0.07, 0.05, 0.08, 0.85), clampf(radius * 1.2, 1.0, 7.0))


## The marks' pictures, painted here the first time: white, tinted when used.
static func _picture(kind: String) -> Texture2D:
	if _pictures.has(kind):
		return _pictures[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi() % 1000
	noise.frequency = 0.9
	var side := 192
	var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	if kind == "crack":
		for k in 9:
			var way := k * TAU / 9.0 + rng.randf_range(-0.25, 0.25)
			var at := Vector2(side, side) / 2.0
			var steps := rng.randi_range(48, 84)
			for i in steps:
				at += Vector2.from_angle(way)
				if i % 9 == 8:
					way += rng.randf_range(-0.75, 0.75)
				var wide := roundi(lerpf(4.0, 0.6, float(i) / steps))
				image.fill_rect(Rect2i(Vector2i(at - Vector2.ONE * wide * 0.5), Vector2i.ONE * maxi(1, wide)), Color.WHITE)
	else:
		var drops: Array[Vector3] = []
		for k in 11:
			var spot := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.62, 0.86)
			drops.append(Vector3(spot.x, spot.y, rng.randf_range(0.03, 0.09)))
		for y in side:
			for x in side:
				var p := (Vector2(x, y) / side - Vector2(0.5, 0.5)) * 2.0
				var wobble := noise.get_noise_2d(cos(p.angle()) * 2.2, sin(p.angle()) * 2.2)
				var alpha := 0.0
				if kind == "splat":
					alpha = 1.0 - smoothstep(0.0, 0.03, p.length() - 0.5 - wobble * 0.35)
					for drop in drops:
						alpha = maxf(alpha, 1.0 - smoothstep(0.0, 0.02, p.distance_to(Vector2(drop.x, drop.y)) - drop.z))
				else:
					var edge := 0.72 + wobble * 0.4
					alpha = (1.0 - smoothstep(0.0, 0.03, p.length() - edge)) * 0.55 + (1.0 - smoothstep(0.0, 0.03, p.length() - edge * 0.62)) * 0.45
				image.set_pixel(x, y, Color(1, 1, 1, clampf(alpha, 0.0, 1.0)))
	image.generate_mipmaps()
	_pictures[kind] = ImageTexture.create_from_image(image)
	return _pictures[kind]


# ---------------------------------------------------------------- light in the rooms

## A picture of the room from its middle, blurred, lights what no lamp
## reaches: the light that comes back off the walls, floor and curtains.
func _add_probe(at: Vector3, size: Vector3, layer: int) -> void:
	for flat: bool in [false, true]:  # half bounced, half the room's own even light
		var probe := ReflectionProbe.new()
		probe.size = size + Vector3.ONE * 0.3
		probe.interior = true
		probe.blend_distance = 0.1
		probe.max_distance = 14.0
		probe.cull_mask = layer
		probe.reflection_mask = layer
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR if flat else ReflectionProbe.AMBIENT_ENVIRONMENT
		probe.set_meta("flat", flat)
		add_child(probe)
		probe.global_position = at
		probes.append(probe)


## New pictures when a lamp, the graphics or the curtains change, not every frame.
func _update_probes() -> void:
	if not on:
		return
	var key := "%s %.2f %s" % [main._lights_on, main._indoor_ambient, main.game_room.curtains.map(func(c: Curtains) -> bool: return c.is_open)]
	if key != _light_key:
		_light_key = key
		_probing = 12
	if _probing <= 0:
		return
	_probing -= 1
	for probe in probes:
		probe.ambient_color = Color(0.5, 0.42, 0.7)
		probe.ambient_color_energy = main._indoor_ambient * 2.1
		probe.update_mode = ReflectionProbe.UPDATE_ALWAYS if _probing > 0 and not probe.get_meta("flat") else ReflectionProbe.UPDATE_ONCE


# ---------------------------------------------------------------- what's hidden

## Solid buildings hide what's behind them, so it isn't drawn. A box well
## inside each one, so nothing you could see goes missing.
static func hide_behind(root: Node3D) -> int:
	var count := 0
	for lot in TownPlan.lots():
		if Interiors.has("lot:" + str(lot["id"])) or HOLLOW.any(func(word: String) -> bool: return String(lot["model"]).contains(word)):
			continue
		var size: Vector3 = TownPlan.SIZES[lot["key"]] * TownPlan.SCALE
		var box := BoxOccluder3D.new()
		box.size = Vector3(size.x * 0.6, size.y * 0.55, size.z * 0.6)
		var hider := OccluderInstance3D.new()
		hider.name = "Hides%d" % count
		hider.occluder = box
		root.add_child(hider)
		var at: Vector2 = lot["at"]
		hider.position = Vector3(at.x, Island.FLAT + box.size.y / 2.0, at.y)
		hider.rotation.y = TownPlan.yaw_for(lot["face"])
		count += 1
	return count


# ---------------------------------------------------------------- weather, sun and lens

func _update_wet(delta: float) -> void:
	var weather: Weather = main.weather
	if weather == null:
		return
	if weather.rain > 0.3:
		wet = minf(1.0, wet + delta * weather.rain / SOAK_IN)
	else:
		wet = maxf(0.0, wet - delta / DRY_IN)
	var show_it: bool = on and wet > 0.01 and main.planets.here == Planets.ISLAND
	if show_it:
		puddles.set_shader_parameter("wet", wet)
		puddles.set_shader_parameter("raining", weather.rain)
		var light: float = main.day_night.daylight
		puddles.set_shader_parameter("sky", Color(0.10, 0.12, 0.25).lerp(Color(0.62, 0.72, 0.88), light).lerp(Color(0.5, 0.54, 0.62), weather.overcast * light * 0.7))
	for ground: GeometryInstance3D in get_tree().get_nodes_in_group("gets_wet"):
		if (ground.material_overlay != null) != show_it:
			ground.material_overlay = puddles if show_it else null


func _update_flare(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var want := 0.0
	if on and camera and main.planets.here != Planets.MINE and not main.is_indoors(camera.global_position) and main.day_night.daylight > 0.15:
		var towards: Vector3 = main.day_night.sun.global_basis.z
		var facing := (-camera.global_basis.z).dot(towards)
		if facing > 0.5 and towards.y > 0.0:
			flare.sun_at = camera.unproject_position(camera.global_position + towards * 100.0)
			_look_again -= delta
			if _look_again <= 0.0:
				_look_again = 0.1
				var ray := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + towards * 400.0)
				ray.exclude = [main.player.get_rid()]
				_clear = camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
			if _clear:
				want = smoothstep(0.5, 0.9, facing) * (1.0 - float(main.day_night.overcast))
	flare.strength = move_toward(flare.strength, want, delta * 4.0)
	flare.visible = flare.strength > 0.01
	if flare.visible:
		flare.queue_redraw()


func _update_hurt(delta: float) -> void:
	var health: float = main.powers.vitals.health if main.powers else 100.0
	if on and health < _health - 0.5:
		_split = minf(1.0, 0.45 + (_health - health) / 40.0)
	_health = health
	_split = move_toward(_split, 0.0, delta * 2.2)
	_lens_mat.set_shader_parameter("split", _split * _split)


## Menus: the world goes out of focus behind them.
func _update_blur(delta: float) -> void:
	var menu: bool = main.pause_menu.is_menu_open() or main.player.input_locked and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	_blur = move_toward(_blur, 1.0 if on and menu else 0.0, delta * 5.0)
	_lens.visible = on and (_split > 0.01 or _blur > 0.01)
	_lens_mat.set_shader_parameter("blur", _blur)
