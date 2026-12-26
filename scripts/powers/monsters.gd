class_name Monsters
extends Node3D
## Where monsters come from. A rift hangs in the woods west of the house: come
## near and they climb out in waves, day or night, each bigger than the last,
## with a breather in between and the Rift King every fifth. Walk away and the
## run ends. After dark a few also roam the woods wherever you are. Your yard,
## the roads and the town are safe. All of it can be turned off (pause menu,
## Settings, Monsters; or the powers window).

signal changed  # the wave, or how many are left

const RIFT_AT := Vector2(-52.0, 4.0)  # about here, moved to the nearest clearing
const RIFT_RANGE := 45.0
const RIFT_MOST := 4
const NIGHT_MOST := 3
const FAR := 90.0
const START_RANGE := 28.0  # this near the rift, the waves begin
const LEAVE_RANGE := 60.0
const LEAVE_TIME := 8.0  # seconds away (or in the yard) that end a run
const REST := 10.0  # the breather between waves
const BOSS_EVERY := 5
const COST := {"slime": 1, "bat": 1, "wisp": 2, "golem": 4}  # what each takes out of a wave's budget
const FIRST_WAVE := {"slime": 1, "bat": 2, "wisp": 2, "golem": 3}

var main: Node
var powers: Powers
var enabled := true
var waves_on := true
var night_on := true
var level := 1.0  # how hard: more of them, and harder hits
var most := 8  # out at once in a wave
var wave := 0
var best_wave := 0
var state := "idle"  # idle, rest (the next wave's coming), fight
var _queue: Array[String] = []
var _count := 0.0  # seconds to the next wave
var _next_in := 0.0
var _away := 0.0
var _wave_age := 0.0
var _shown := ""
var frozen := false  # a game's running
var rift: Node3D
var beaten_count := 0
var _wait := 3.0
var _settle := 4
var _rift_spin: Node3D


func _init() -> void:
	name = "Monsters"


func build(owner_main: Node, owner_powers: Powers) -> void:
	main = owner_main
	powers = owner_powers
	rift = Node3D.new()
	rift.name = "Rift"
	add_child(rift)
	_rift_spin = Node3D.new()
	_rift_spin.position.y = 2.4
	rift.add_child(_rift_spin)
	var violet := Color(0.65, 0.3, 1.0)
	for k in 3:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 1.2 - k * 0.3
		mesh.outer_radius = 1.35 - k * 0.3
		mesh.material = PowerFx.glow(violet.lightened(k * 0.2))
		var ring := MeshInstance3D.new()
		ring.mesh = mesh
		ring.rotation.x = PI / 2.0
		ring.scale = Vector3(0.75, 1.0, 1.4)
		_rift_spin.add_child(ring)
	var core := Build.sphere_mesh(1.0, PowerFx.glow(Color(0.08, 0.0, 0.16)))
	core.scale = Vector3(0.75, 1.4, 0.1)
	_rift_spin.add_child(core)
	var sparks := PowerFx.particles(violet, 24, 1.5, 0.1, 1.6)
	sparks.gravity = Vector3(0, 0.8, 0)
	_rift_spin.add_child(sparks)
	Placeable.apply_layer(rift, DayNight.OUTSIDE)
	var light := OmniLight3D.new()
	light.light_color = violet
	light.light_energy = 2.0
	light.omni_range = 10.0
	light.light_cull_mask = DayNight.OUTSIDE
	light.position.y = 2.4
	rift.add_child(light)


func apply_world(world: Dictionary) -> void:
	enabled = bool(world.get("monsters", true))
	waves_on = bool(world.get("monster_waves", true))
	night_on = bool(world.get("monster_night", true))
	level = float(world.get("monster_level", 1.0))
	most = int(world.get("monster_cap", 8))
	rift.visible = enabled
	if not enabled or not waves_on:
		_stop_run()
	if not enabled:
		clear()
	_tell()


## You're on the island: the rift opens (in a clearing, a few frames on).
func arrive() -> void:
	_place_rift(RIFT_AT)
	_settle = 4


func leave() -> void:
	_stop_run()
	for node in get_tree().get_nodes_in_group("monster"):
		node.free()


func clear() -> void:
	for node in get_tree().get_nodes_in_group("monster"):
		node.queue_free()


func _place_rift(at: Vector2) -> void:
	rift.global_position = Vector3(at.x, ground(Vector3(at.x, 0, at.y)), at.y)


## A clearing for the rift: no trees or rocks within 3 m. Needs physics.
func _find_clearing() -> void:
	var ball := SphereShape3D.new()
	ball.radius = 3.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	for step in 80:
		var p := RIFT_AT + Vector2.from_angle(step * 2.4) * sqrt(step) * 2.0
		var here := Vector3(p.x, 0, p.y)
		here.y = ground(here)
		if not wild(here):
			continue
		query.transform = Transform3D(Basis(), here + Vector3(0, 2.0, 0))
		var hits := get_world_3d().direct_space_state.intersect_shape(query, 8)
		if hits.all(func(hit: Dictionary) -> bool: return (hit["collider"] as Node).name == "Terrain"):
			_place_rift(p)
			return


func ground(at: Vector3) -> float:
	return main.world.island.height_at(at.x, at.z)


## Open country, off the plot, the roads, the town and the beach.
func wild(at: Vector3) -> bool:
	return Island.flatness(at.x, at.z) < 0.3 and ground(at) > 0.2


## Another way to go where `wild` says no: none, it stops there.
func way_round(_at: Vector3, _dir: Vector3) -> Vector3:
	return Vector3.ZERO


## A game's running, or time's stopped.
func is_still() -> bool:
	return frozen or powers != null and powers.forms.stop_left > 0.0


func nearest(at: Vector3, reach: float) -> Monster:
	var best: Monster = null
	for node in get_tree().get_nodes_in_group("monster"):
		var monster := node as Monster
		var away := monster.global_position.distance_to(at)
		if away < reach and monster.health > 0.0:
			best = monster
			reach = away
	return best


## Where you are, if monsters may go for you; INF if they can't. An
## afterimage draws them off, camouflage loses them.
func prey() -> Vector3:
	if powers.forms.decoy:
		return powers.forms.decoy.global_position
	if powers.forms.hidden_left > 0.0:
		return Vector3.INF
	var player := powers.player
	if player.input_locked or player.driving or player.seated_on or not wild(player.global_position):
		return Vector3.INF
	return player.global_position


func bite(damage: float) -> void:
	if powers.forms.decoy:
		return
	if powers.forms.bubble_left > 0.0:
		powers.vitals.spared += damage * level
		return
	powers.vitals.hurt(damage * level)
	powers.shake(0.3)


func beaten(monster: Monster) -> void:
	beaten_count += 1
	powers.forms.monster_fell(monster.kind, monster.global_position)
	if monster.kind == "king":
		powers.player.did("king")
	powers.player.did("monster")


func alive() -> int:
	return get_tree().get_nodes_in_group("monster").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()


func _physics_process(delta: float) -> void:
	if frozen or main == null:
		return
	_rift_spin.rotation.z += delta * 0.8
	var from_rift := powers.player.global_position - rift.global_position if powers else Vector3.BACK
	rift.rotation.y = atan2(from_rift.x, from_rift.z)  # always facing you
	if _settle > 0:
		_settle -= 1
		if _settle == 0:
			_find_clearing()
		return
	if not enabled or is_still():
		return
	if waves_on and _run_waves(delta):
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 4.0
	var you := powers.player.global_position
	var hour: float = main.day_night.hour
	var night := hour >= 20.0 or hour < 5.0
	for node: Node3D in get_tree().get_nodes_in_group("monster"):
		var near_rift := node.global_position.distance_to(rift.global_position) < RIFT_RANGE
		if node.global_position.distance_to(you) > FAR or not night and not near_rift:
			node.queue_free()
	if you.distance_to(rift.global_position) < RIFT_RANGE:
		if not waves_on and alive() < RIFT_MOST:
			var out := Vector2.from_angle(randf() * TAU) * 2.0
			spawn(_any_kind(), rift.global_position + Vector3(out.x, 0.5, out.y))
	elif night_on and night and prey().is_finite() and alive() < NIGHT_MOST:
		var way := Vector2.from_angle(randf() * TAU) * randf_range(18.0, 25.0)
		var at := you + Vector3(way.x, 0, way.y)
		if wild(at):
			spawn(_any_kind(), at)


func _any_kind() -> String:
	var roll := randf()
	return "slime" if roll < 0.4 else ("bat" if roll < 0.6 else ("wisp" if roll < 0.85 else "golem"))


# ---------------------------------------------------------------- waves

## True while a run is on.
func _run_waves(delta: float) -> bool:
	var you := powers.player.global_position
	var away := you.distance_to(rift.global_position)
	if state == "idle":
		if away > START_RANGE or not wild(you) or powers.player.input_locked:
			return false
		for node in get_tree().get_nodes_in_group("monster"):
			node.queue_free()  # stragglers from the night
		state = "rest"
		wave = 0
		_count = 5.0
		_away = 0.0
		main.show_toast("The rift is waking up. Get ready!")
		Sfx.play_at(powers.player, "bell", -6.0, 0.6)
	if powers.player.input_locked:
		return true  # a window's open: no new ones meanwhile
	_away = _away + delta if away > LEAVE_RANGE or not wild(you) else 0.0
	if _away > LEAVE_TIME:
		var reached := wave
		_stop_run()
		if reached > 0:
			main.show_toast("You left the rift at wave %d. Best cleared: %d." % [reached, best_wave])
		return true
	if state == "rest":
		_count -= delta
		if _count <= 0.0:
			_begin_wave(wave + 1)
	else:
		_fight(delta)
	_tell()
	return true


func _begin_wave(number: int) -> void:
	wave = number
	state = "fight"
	_wave_age = 0.0
	_next_in = 0.0
	_queue = plan_wave(number, level)
	var boss := _queue.has("king")
	main.show_toast("Wave %d: the Rift King!" % number if boss else "Wave %d" % number)
	Sfx.play_at(powers.player, "horn" if boss else "bell", -6.0, 0.6 if boss else 1.0)


## Who comes in a wave. A budget that grows, spent on whatever that wave may
## have; every fifth is the king with half the usual company.
static func plan_wave(number: int, how_hard := 1.0) -> Array[String]:
	var out: Array[String] = []
	var budget := roundi((2.0 + number * 2.0) * how_hard)
	if number % BOSS_EVERY == 0:
		out.append("king")
		budget = roundi(budget * 0.5)
	budget = clampi(budget, 2, 60)
	var kinds: Array = COST.keys().filter(func(kind: String) -> bool: return int(FIRST_WAVE[kind]) <= number)
	while budget > 0:
		var kind: String = kinds.pick_random()
		if int(COST[kind]) > budget:
			kind = "slime"
		out.append(kind)
		budget -= int(COST[kind])
	return out


func _fight(delta: float) -> void:
	_wave_age += delta
	_next_in -= delta
	if not _queue.is_empty() and _next_in <= 0.0 and alive() < most:
		_next_in = 0.7
		var out := Vector2.from_angle(randf() * TAU) * randf_range(2.0, 5.0)
		var at := rift.global_position + Vector3(out.x, 0.5, out.y)
		# A little tougher every wave.
		var foe := spawn(_queue.pop_front(), at if wild(at) else rift.global_position, 1.0 + 0.07 * (wave - 1))
		foe.hunter = true
	if _wave_age > 60.0 and _queue.is_empty():  # the last few are lost or stuck: they come to you
		_wave_age = 40.0
		_bring_back()
	if _queue.is_empty() and alive() == 0:
		best_wave = maxi(best_wave, wave)
		powers.player.did("wave")
		powers.vitals.heal(40.0)
		state = "rest"
		_count = REST
		main.show_toast("Wave %d cleared!" % wave)
		Sfx.play_at(powers.player, "chime", -4.0)


func _bring_back() -> void:
	var you := powers.player.global_position
	for node: Node3D in get_tree().get_nodes_in_group("monster"):
		if node.global_position.distance_to(you) < 6.0:
			continue
		for attempt in 12:
			var way := Vector2.from_angle(randf() * TAU) * 9.0
			var at := you + Vector3(way.x, 0, way.y)
			if wild(at):
				node.global_position = Vector3(at.x, ground(at) + 0.6, at.z)
				PowerFx.burst(self, node.global_position, Color(0.65, 0.3, 1.0), 24, 4.0)
				break


## The run's over: the wave goes back where it came from.
func _stop_run() -> void:
	if state != "idle":
		for node in get_tree().get_nodes_in_group("monster"):
			if (node as Monster).hunter:
				node.queue_free()
	state = "idle"
	wave = 0
	_queue.clear()
	_tell()


## You were knocked out. Says how far you got.
func knocked_out() -> String:
	var reached := wave
	_stop_run()
	clear()
	return " You got to wave %d. Best cleared: %d." % [reached, best_wave] if reached > 0 else ""


## The line at the top of the screen; empty when there's no run.
func status() -> String:
	match state:
		"rest":
			return "Wave %d in %d" % [wave + 1, ceili(_count)]
		"fight":
			return "%s   %d left" % ["Wave %d" % wave if wave % BOSS_EVERY else "Wave %d: Rift King" % wave, _queue.size() + alive()]
	return ""


func _tell() -> void:
	if status() != _shown:
		_shown = status()
		changed.emit()


func spawn(kind: String, at: Vector3, toughness := 1.0) -> Monster:
	var monster := Monster.new()
	monster.setup(self, kind, toughness)
	add_child(monster)
	at.y = maxf(at.y, ground(at) + 0.3)
	monster.global_position = at
	PowerFx.burst(self, at + Vector3(0, 0.6, 0), Color(0.65, 0.3, 1.0), 24, 4.0)
	return monster
