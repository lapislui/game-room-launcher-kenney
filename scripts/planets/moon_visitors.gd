class_name MoonVisitors
extends Node3D
## Reminders in person on the moon. There's no road up here, so when the
## planner reminds you, a friend from the island (the one you picked for it, or
## whoever's free) beams up next to you, one friend for each reminder. They're
## made when they come and freed when they go: the moon stays light.

const TRY_EVERY := 1.2  # seconds: two reminders at once arrive one after the other
const REACH := [2.0, 2.6, 1.5, 3.2]
const TURNS := [0, 25, -25, 50, -50, 80, -80, 120, -120, 180]
const MOST_NAMED := 3

var main: Node
## True while a launched game runs: they wait until you're back.
var frozen := false:
	set(value):
		frozen = value
		process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
var waiting: Array[Dictionary] = []  # reminders nobody has brought yet
var _next_try := 0.0


func _init(owner_main: Node) -> void:
	name = "MoonVisitors"
	main = owner_main


func _ready() -> void:
	main.planets.arrived.connect(func(planet: String) -> void:
		if planet != Planets.MOON:  # on the island they come on foot
			waiting.clear()
			for friend in here():
				friend.free())


func here() -> Array[MoonFriend]:
	var out: Array[MoonFriend] = []
	for child in get_children():
		if child is MoonFriend and not child.is_queued_for_deletion():
			out.append(child)
	return out


## The planner is reminding you of this: someone comes to tell you.
func bring(item: Dictionary) -> void:
	for friend in here():
		if int(friend.job["id"]) == int(item["id"]) and friend.state == "stay":
			friend.job = item
			friend.remind("")  # still with you from the heads-up
			return
	for other in waiting:
		if int(other["id"]) == int(item["id"]):
			return
	waiting.append(item)


func _physics_process(delta: float) -> void:
	_next_try -= delta
	if waiting.is_empty() or _next_try > 0.0 or main.planets.here != Planets.MOON or main._any_window_open():
		return
	_next_try = TRY_EVERY
	waiting = waiting.filter(still_on)
	if waiting.is_empty():
		return
	var spec := _who(str(waiting[0].get("who", "")))
	var spot: Variant = spot_by_you()
	if spec.is_empty() or spot == null:
		return  # all six are here, or there's no room: a moment later
	var friend := MoonFriend.new()
	friend.visitors = self
	friend.setup(spec[0], spec[4], spec[2], spec[1], [] as Array[Vector2], main, TownPeople.MODELS[spec[0]])
	add_child(friend)
	friend.arrive(waiting.pop_front(), spot)


## Not ticked off, deleted or long past.
func still_on(item: Dictionary) -> bool:
	var planner: Planner = main.planner
	return planner.items.has(item) and not planner.is_done(item) and planner.seconds_until(item) > -Planner.LATE_LIMIT * 60


## The friend picked for it, or anyone who isn't here yet; [] if all are.
func _who(picked: String) -> Array:
	var busy := here().map(func(friend: MoonFriend) -> String: return friend.person_name)
	var free := TownPeople.PEOPLE.filter(func(spec: Array) -> bool: return not busy.has(spec[0]))
	for spec: Array in free:
		if spec[0] == picked:
			return spec
	return free.pick_random() if not free.is_empty() else []


## Somewhere to stand close to you, in front if there's room: floor at your
## height, nothing in the way, and no wall between you. Null if there's none.
func spot_by_you() -> Variant:
	var player: CharacterBody3D = main.player
	var space := get_world_3d().direct_space_state
	var feet := player.global_position
	var ahead := -player.global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	var body := CapsuleShape3D.new()
	body.radius = 0.32
	body.height = 1.6
	for reach: float in REACH:
		for turn: int in TURNS:
			var at := feet + ahead.rotated(Vector3.UP, deg_to_rad(turn)) * reach
			var down := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.0, 0), at + Vector3(0, -12.0, 0))
			down.exclude = [player.get_rid()]
			var floor_hit := space.intersect_ray(down)
			if floor_hit.is_empty() or (floor_hit["normal"] as Vector3).y < 0.9 or (floor_hit["position"] as Vector3).y > feet.y + 0.25:
				continue
			at = floor_hit["position"]
			var room := PhysicsShapeQueryParameters3D.new()
			room.shape = body
			room.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 1.0, 0))
			room.exclude = [player.get_rid()]
			var sight := PhysicsRayQueryParameters3D.create(feet + Vector3(0, 1.4, 0), at + Vector3(0, 1.3, 0))
			sight.exclude = [player.get_rid()]
			if space.intersect_shape(room, 1).is_empty() and space.intersect_ray(sight).is_empty():
				return at
	return null


## What else is on your planner today, in words: timed things first.
static func rest_of_today(planner: Planner, but: Dictionary) -> String:
	var now: Dictionary = planner.clock.call()
	var left := planner.items.filter(func(item: Dictionary) -> bool:
		if int(item["id"]) == int(but["id"]) or planner.is_done(item):
			return false
		# A to-do without a time stays on your list until it's done.
		return planner.is_today(item, now) or str(item["time"]).is_empty() and item["repeat"] == "once")
	if left.is_empty():
		return "That's the only thing on your planner today."
	left.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _order(a) < _order(b))
	var named: Array = left.slice(0, MOST_NAMED).map(func(item: Dictionary) -> String: return Planner.describe(item))
	var words := ", ".join(named)
	if left.size() > MOST_NAMED:
		words += ", and %d more" % (left.size() - MOST_NAMED)
	return "Still on your planner today: %s." % words


static func _order(item: Dictionary) -> int:
	var at := Planner.minutes_of(str(item["time"]))
	return at if at >= 0 else 24 * 60 + int(item["id"])
