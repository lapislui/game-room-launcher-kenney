class_name TownSounds
extends Node3D
## The sounds of the town, all synthesized (Sfx), placed where they happen:
##   engines    the few cars nearest you hum, higher as they speed up
##   café       a murmur of voices while the café is open
##   gulls      calling over the harbour by day
##   bell       the town hall strikes the hour, 8:00 to 20:00
##   bus        air brakes as it pulls in at a stop
##   ferry      its horn as it leaves the pier and as it comes back
## Loudness follows the World tab's "Town sounds" slider. Like the rest of
## the town it goes quiet and stops while a game runs.

const ENGINES := 4  # cars heard at once: the nearest moving ones
const ENGINE_RANGE := 45.0
const CAFE_RANGE := 40.0
const HARBOUR := Vector3(176.0, 1.0, -4.0)
const HARBOUR_RANGE := 140.0
const BELL_HOURS := [8, 20]  # first and last hour struck
const BELL_GAP := 2.4  # seconds between strikes

var main: Node
var level := 0.8:  # 0..1, from the World tab
	set(value):
		level = clampf(value, 0.0, 1.0)
		_apply_level()
var frozen := false:
	set(value):
		frozen = value
		process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
		if value:
			_silence()
var _engines: Array[AudioStreamPlayer3D] = []
var _cafe: AudioStreamPlayer3D
var _cafe_at := Vector3.ZERO
var _bell_at := Vector3.ZERO
var _bell_left := 0  # strikes still to ring this hour
var _bell_wait := 0.0
var _last_hour := -1
var _gull_wait := 4.0
var _bus_was_stopped := false
var _ferry_was_moving := false
var _tick := 0.0
## Everything played, for the tests: [[sound, position], ...] (the last 20).
var heard: Array = []


const MADE_LATER: Array[String] = ["chatter", "bell", "horn", "gull", "air_brake", "busker"]


func build(owner_main: Node) -> void:
	main = owner_main
	name = "TownSounds"
	Sfx.prepare(MADE_LATER)  # on a worker thread: each plays once it's ready
	for k in ENGINES:
		var engine := _player("engine", -14.0, ENGINE_RANGE)
		engine.name = "Engine%d" % k
		_engines.append(engine)
	var cafe := Interiors.info("shop:CAFE")
	if not cafe.is_empty():
		var c: Vector2 = cafe["centre"]
		_cafe_at = Vector3(c.x, Island.FLAT + 1.4, c.y)
	_cafe = _player("", -10.0, CAFE_RANGE)  # its stream comes when it's made
	_cafe.name = "Cafe"
	_cafe.position = _cafe_at
	var hall := TownPlaces.frame("lot:TownHall")
	if not hall.is_empty():
		var h: Vector2 = hall["centre"]
		_bell_at = Vector3(h.x, Island.FLAT + 12.0, h.y)


func _player(sound: String, volume_db: float, reach: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	if not sound.is_empty():
		player.stream = Sfx.stream(sound)
	player.volume_db = volume_db + _gain_db()  # the slider's level, from the start
	player.set_meta("base_db", volume_db)
	player.unit_size = reach / 6.0
	player.max_distance = reach
	player.bus = Effects.world_bus()
	add_child(player)
	return player


func _apply_level() -> void:
	for child in get_children():
		if child is AudioStreamPlayer3D:
			var player := child as AudioStreamPlayer3D
			player.volume_db = float(player.get_meta("base_db", 0.0)) + _gain_db()


func _gain_db() -> float:
	return linear_to_db(maxf(level, 0.0001))


func _silence() -> void:
	for child in get_children():
		if child is AudioStreamPlayer3D:
			(child as AudioStreamPlayer3D).stop()
			if child.has_meta("one_shot"):
				child.queue_free()  # stopping doesn't send `finished`, so it wouldn't free itself


## A one-off sound at `at`, heard up to `reach` metres away.
func play(sound: String, at: Vector3, volume_db := 0.0, reach := 60.0) -> void:
	heard.append([sound, at])
	if heard.size() > 20:
		heard.pop_front()
	if Sfx.muted or level <= 0.001 or not is_inside_tree() or not Sfx.ready(sound):
		return
	var player := _player(sound, volume_db, reach)
	player.set_meta("one_shot", true)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()


func _process(delta: float) -> void:
	if main == null or main.player == null:
		return
	_bell(delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.2
	var you: Vector3 = main.player.global_position
	var hour: float = main.day_night.hour if main.day_night else 12.0
	_update_engines(you)
	_update_cafe(you, hour)
	_update_gulls(you, hour, 0.2)
	_watch_bus()
	_watch_ferry()


func _update_engines(you: Vector3) -> void:
	var near: Array = []
	if main.traffic and level > 0.001:
		for v: TownTraffic.Vehicle in main.traffic.vehicles:
			if v.in_use and v.speed > 0.5 and v.body.visible:
				var d := v.body.global_position.distance_to(you)
				if d < ENGINE_RANGE:
					near.append([d, v])
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in ENGINES:
		var engine := _engines[k]
		if k < near.size():
			var v: TownTraffic.Vehicle = near[k][1]
			engine.global_position = v.body.global_position + Vector3(0, 0.6, 0)
			engine.pitch_scale = 0.7 + v.speed / 14.0
			if not engine.playing:
				engine.play(randf())
		elif engine.playing:
			engine.stop()


func _update_cafe(you: Vector3, hour: float) -> void:
	if _cafe.stream == null and Sfx.ready("chatter"):
		_cafe.stream = Sfx.stream("chatter")
	var on := _cafe.stream != null and level > 0.001 and Residents.is_open("barista", hour) and you.distance_to(_cafe_at) < CAFE_RANGE
	if on and not _cafe.playing:
		_cafe.play(randf() * 5.0)
	elif not on and _cafe.playing:
		_cafe.stop()


func _update_gulls(you: Vector3, hour: float, step: float) -> void:
	_gull_wait -= step
	if _gull_wait > 0.0:
		return
	_gull_wait = randf_range(5.0, 16.0)
	if hour < 6.0 or hour >= 20.0 or you.distance_to(HARBOUR) > HARBOUR_RANGE:
		return
	var at := HARBOUR + Vector3(randf_range(-25.0, 25.0), randf_range(8.0, 16.0), randf_range(-30.0, 30.0))
	play("gull", at, -6.0, 70.0)


## The hour, struck once per hour number (1 to 12) at the town hall.
func _bell(delta: float) -> void:
	var hour := floori(main.day_night.hour) if main.day_night else 12
	if hour != _last_hour:
		_bell_left = 0  # a new hour (or a jump past bell hours): last hour's strikes are over
		if _last_hour >= 0 and hour >= BELL_HOURS[0] and hour <= BELL_HOURS[1]:
			_bell_left = hour % 12 if hour % 12 != 0 else 12
			_bell_wait = 0.0
		_last_hour = hour
	if _bell_left <= 0:
		return
	_bell_wait -= delta
	if _bell_wait <= 0.0:
		_bell_left -= 1
		_bell_wait = BELL_GAP
		play("bell", _bell_at, -2.0, 260.0)


func _watch_bus() -> void:
	var fleet: ServiceFleet = main.traffic.fleet if main.traffic else null
	if fleet == null or fleet.bus == null:
		return
	var stopped := fleet.bus.at_stop()
	if stopped and not _bus_was_stopped:
		play("air_brake", fleet.bus.global_position + Vector3(0, 0.5, 0), -4.0, 50.0)
	_bus_was_stopped = stopped


func _watch_ferry() -> void:
	var boats: TownBoats = main.boats
	if boats == null or boats.ferry == null:
		return
	var moving := boats.ferry.moving
	if moving != _ferry_was_moving:
		play("horn", boats.ferry.body.global_position + Vector3(0, 9.0, 0), 2.0, 400.0)
	_ferry_was_moving = moving


func apply_world(world: Dictionary) -> void:
	level = float(world.get("town_sounds", level))
