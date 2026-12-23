class_name TownPeople
extends Node3D
## Everyone in town (Residents): forty people with a home, most with a job,
## living their day. They leave home in the morning, work their shift (staff
## stand at their counters, stalls and doors), go for lunch, the park or the
## quay, and are home by the curfew (night owls later). At home they're
## indoors, out of sight, with their windows lit until bedtime.
##
## Only the people near you are really "there" (shown, animated, colliding):
## the nearest `max_active` within `active_range`. The rest are simulated on
## paper, a step every half second, so forty people cost about what six did.
## While a game you launched is running the town is frozen; afterwards
## everyone is put where their day says.
##
## The six friends in PEOPLE (Asha, Ravi, ...) also run your planner errands:
## they walk over (along the road and through the yard gate, not through
## walls) to remind you.

const PEOPLE := [
	["Asha", 1, [Color(0.62, 0.42, 0.3), Color(0.95, 0.5, 0.25), Color(0.25, 0.25, 0.35), Color(0.08, 0.06, 0.05)], true,
		["Morning! Or is it afternoon? I lose track out here.", "The market stalls give everything away. Take a paraglider, the hills are lovely.", "I saw something glowing on the beach last night.", "Rain's good for gardens and for fishing, my gran always said."]],
	["Ravi", 2, [Color(0.55, 0.38, 0.26), Color(0.3, 0.7, 0.55), Color(0.3, 0.27, 0.22), Color(0.85, 0.2, 0.2)], false,
		["Fuel's free at the station. Just pull up next to a pump.", "If your car's dented, a repair kit from ROAD READY sorts it.", "Ever tried driving to the end of the road? Quiet out there.", "I do deliveries. Your mailbox gets a package every morning."]],
	["Meera", 1, [Color(0.78, 0.58, 0.45), Color(0.75, 0.45, 0.95), Color(0.2, 0.2, 0.3), Color(0.2, 0.12, 0.08)], true,
		["Hello! Have you planned your day? Press N, I'll remind you.", "Solar panels need the sun. Turbines don't care, they just need wind.", "There's a hollow log in your yard. I used to crawl through it as a kid.", "Night fishing is magic. Some fish glow!"]],
	["Tom", 0, [Color(0.93, 0.76, 0.62), Color(0.35, 0.45, 0.6), Color(0.45, 0.35, 0.25), Color(0.6, 0.42, 0.2)], false,
		["Nice day for it, whatever it is.", "Your garage roof has a cracking view. There's a ladder round the side.", "Some say gems glow on the sea floor. You'd have to dive for them.", "Sprint and crouch to slide. Don't tell my mum I taught you."]],
	["Lina", 1, [Color(0.98, 0.84, 0.72), Color(0.95, 0.75, 0.3), Color(0.25, 0.4, 0.55), Color(0.92, 0.78, 0.45)], false,
		["I'm saving up for nothing, everything's free here.", "Tomatoes take about eight hours to grow. Keep them watered!", "You can see the whole island from the highest hill.", "When you've made a mess, just close your eyes and imagine it tidy. Works for me. (Press H.)"]],
	["Old Joe", 2, [Color(0.85, 0.68, 0.55), Color(0.45, 0.35, 0.3), Color(0.25, 0.25, 0.25), Color(0.8, 0.8, 0.8)], true,
		["Been on this island sixty years. Never seen it this busy.", "There's a shell under one of these benches, I'd bet my hat on it.", "Fog rolls in some days. Thick as soup.", "Get some sleep, young one. The bed does wonders."]],
]

## The six friends' Kenney Mini Characters models (everyone else's is in
## Residents.PEOPLE). Change one here to re-cast them.
const MODELS := {
	"Asha": "female-a", "Ravi": "male-f", "Meera": "female-f",
	"Tom": "male-e", "Lina": "female-b", "Old Joe": "male-b",
}

## Where a messenger stands to knock: on the porch, outside the front door.
const DOOR_POINT := Vector2(HouseExterior.FRONT_DOOR_X, HouseExterior.GAME_Z1 + 1.4)
## The house and garage, with a margin: routes go round this.
const HOUSE_BLOCK := Rect2(-5.9, -5.4, 24.7, 11.0)
const WEST_SIDE := -7.5
const EAST_SIDE := 20.6

const TICK := 0.5  # seconds between simulation steps
const PAPER_SPEED := 6.0  # m/s when nobody's watching
const LATE := 1.0  # game hours after which someone still on the way just arrives
const GREET_RANGE := 10.0  # staff working out of sight step out to their door
const JUMP := 0.25  # game hours: a bigger step than this between frames is a jump

var main: Node
var people: Array[Townsperson] = []
var gate_out := Vector2(HouseExterior.GATE_X, HouseExterior.FENCE.position.y + HouseExterior.FENCE.size.y + 1.5)
var gate_in := Vector2(HouseExterior.GATE_X, HouseExterior.FENCE.position.y + HouseExterior.FENCE.size.y - 1.5)
## World settings (the pause menu's World tab, via main.apply_world()).
var density := 1.0  # share of the non-staff residents who go out
var schedules_on := true
var curfew := 22.0  # day hours (4..28)
var active_range := 80.0
var max_active := 24
var shadows := true
## True while a launched game runs: nothing moves.
var frozen := false:
	set(value):
		var thawing := frozen and not value
		frozen = value
		# Everyone (the people drawn walk in their own physics step) stops.
		process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
		if thawing:
			snap_all(true)  # the town caught up while you played
var homes := {}  # name -> TownPlaces key
var claimed := {}  # name -> plan, while an ambient event has them (AmbientEvents)
var _days := {}  # name -> Residents.schedule
var _tick := 0.0
var _seats := {}  # "cafe:2" -> who's sitting there
var _last_hour := -1.0
var lights: HouseLights


func _init(owner_main: Node) -> void:
	name = "TownPeople"
	main = owner_main


func build() -> void:
	homes = Residents.homes()
	var stroll := TownPlaces.area("stroll")
	for spec: Array in Residents.PEOPLE:
		var who: String = spec[0]
		var friend := _friend(who)
		var job: String = spec[2]
		var lines: Array = []
		if not friend.is_empty():
			lines = friend[4]
		else:
			if Residents.JOBS.has(job):
				lines.append_array(Residents.JOBS[job]["lines"])
			lines.append_array(spec[5])
		var colours: Array = friend[2] if not friend.is_empty() else _colours_for(who)
		var hair: int = friend[1] if not friend.is_empty() else hash(who) % 3
		var person := Townsperson.new()
		person.setup(who, lines, colours, hair, stroll, main, MODELS.get(who, spec[1]))
		person.messenger = not friend.is_empty()
		person.work = job
		person.home_key = homes.get(who, "apartments")
		person.set_meta("night_owl", spec[4])
		add_child(person)
		people.append(person)
	if main.world and main.world.town:
		lights = HouseLights.new()
		add_child(lights)
		lights.build(main.world.town, homes.values())
	refresh_days()
	snap_all(false)
	_last_hour = main.day_night.hour if main.day_night else -1.0


## The friend's entry in PEOPLE, or [].
static func _friend(who: String) -> Array:
	for entry: Array in PEOPLE:
		if entry[0] == who:
			return entry
	return []


## Box-figure colours (skin, shirt, trousers, hair) if their model is missing.
static func _colours_for(who: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(who)
	var skin := Color(0.98, 0.84, 0.72).lerp(Color(0.45, 0.3, 0.2), rng.randf())
	return [skin, Color.from_hsv(rng.randf(), 0.55, 0.85), Color.from_hsv(rng.randf(), 0.3, 0.35), Color.from_hsv(0.08, 0.6, rng.randf_range(0.1, 0.9))]


## Work out everyone's day again (after the curfew or density changes).
func refresh_days() -> void:
	for person in people:
		_days[person.person_name] = Residents.schedule(person.person_name, curfew)


func day_of(person: Townsperson) -> Array:
	return _days.get(person.person_name, [[4.0, "home"]])


## Does this person go out today, at this density? Staff always do.
func goes_out(person: Townsperson) -> bool:
	if Residents.JOBS.has(person.work) and person.work != "student":
		return true
	return float(hash(person.person_name) % 1000) / 1000.0 < density


## Where `person` should be right now (a place key).
func place_now(person: Townsperson) -> String:
	if claimed.has(person.person_name):
		return "event"
	var dh := Residents.day_hour(main.day_night.hour if main.day_night else 12.0)
	if not goes_out(person):
		return "home"
	if not schedules_on:
		return "stroll" if dh >= 7.0 and dh < curfew else "home"
	return Residents.place_at(day_of(person), dh)


## What a place key means for this person: where to go and what to do there.
##   point (Vector2) or area (spots to wander), inside (out of sight once
##   there), face, sit, door (the building they step out of)
func plan_for(person: Townsperson, key: String) -> Dictionary:
	match key:
		"event":
			return claimed.get(person.person_name, {"area": TownPlaces.area("stroll")})
		"home":
			return {"point": TownPlaces.door(person.home_key), "inside": true, "face": TownPlaces.facing_in(person.home_key)}
		"work":
			return _work_plan(person)
		"school":
			return {"point": TownPlaces.door("lot:School"), "inside": true}
		"diner":
			return {"point": TownPlaces.door("shop:DINER"), "inside": true}
		"cafe":
			var room := Interiors.info("shop:CAFE")
			if room.is_empty():
				return {"point": TownPlaces.door("shop:CAFE"), "inside": true}
			var seats: Array = room["seats"]
			for k in seats.size():
				var id := "cafe:%d" % ((k + hash(person.person_name)) % seats.size())
				if not _seats.has(id) or _seats[id] == person.person_name:
					_seats[id] = person.person_name
					var seat: Array = seats[int(id.get_slice(":", 1))]
					return {"point": seat[0], "face": seat[1], "sit": true, "seat": id}
			return {"point": TownPlaces.door("shop:DINER"), "inside": true}  # café's full: the diner
		"shop":
			var shop := Interiors.info("shop:PIXEL MART")
			if shop.is_empty():
				return {"point": TownPlaces.door("shop:PIXEL MART"), "inside": true}
			return {"area": shop["browse"]}
	return {"area": TownPlaces.area(key)}  # park, stroll, quay


func _work_plan(person: Townsperson) -> Dictionary:
	if not Residents.JOBS.has(person.work):
		return {"area": TownPlaces.area("stroll")}
	var job: Dictionary = Residents.JOBS[person.work]
	var place: String = job["place"]
	if place == "stall":
		var title := Residents.stall_of(person.person_name)
		return {"point": TownPlaces.stall_spot(title), "face": Vector2(0, 1)}
	if Interiors.has(place):
		var room := Interiors.info(place)
		if not room.is_empty():
			return {"point": room["staff"], "face": room["staff_face"]}
	match place:
		"fuel":
			return {"point": TownPlaces.door("fuel"), "face": Vector2(0, 1)}
		"park":
			return {"area": TownPlaces.area("park")}
	if bool(job["inside"]):
		return {"point": TownPlaces.door(place), "inside": true, "door": place}
	# Works outside their building: by the door, a step to one side.
	var frame := TownPlaces.frame(place)
	var front: Vector2 = frame.get("front", Vector2(0, 1))
	var right := Vector2(-front.y, front.x)
	return {"point": TownPlaces.door(place) + right * 2.2, "face": front}


func _process(delta: float) -> void:
	if frozen or main.day_night == null or people.is_empty():
		return
	# The clock jumped (sleeping, a test, the debug clock): everyone's simply
	# where their day says, rather than racing across town.
	var hour: float = main.day_night.hour
	var moved := absf(angle_difference(hour / 24.0 * TAU, _last_hour / 24.0 * TAU)) / TAU * 24.0
	_last_hour = hour
	if moved > JUMP:
		snap_all(false)
		_tick = TICK
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	var dh := Residents.day_hour(main.day_night.hour)
	for person in people:
		if person.on_duty():
			continue
		var key := place_now(person)
		if key != person.plan_key:
			_set_plan(person, key, dh)
		elif not person.arrived() and not person.active and _since(person.plan_since, dh) > LATE:
			person.arrive_now()  # nobody saw the walk: they're simply there
	_greeters()
	_choose_active()
	for person in people:
		if not person.active and not person.indoors:
			person.paper_step(TICK, PAPER_SPEED)
	update_lights()


func update_lights() -> void:
	if lights:
		lights.update(home_states(), main.day_night.hour, main.day_night.is_night)


func _since(start: float, now: float) -> float:
	return now - start if now >= start else now + 24.0 - start


func _set_plan(person: Townsperson, key: String, dh: float) -> void:
	_release_seat(person)
	person.plan_key = key
	person.plan_since = dh
	person.set_plan(plan_for(person, key))


func _release_seat(person: Townsperson) -> void:
	var seat := str(person.plan.get("seat", ""))
	if not seat.is_empty() and _seats.get(seat, "") == person.person_name:
		_seats.erase(seat)


## Staff working indoors out of sight come out to the door when you walk up
## (so you can talk to them), and go back in when you've gone.
func _greeters() -> void:
	var you := _flat(main.player.global_position)
	for person in people:
		var door_key := str(person.plan.get("door", ""))
		if door_key.is_empty() or person.on_duty():
			continue
		var near := you.distance_to(person.plan["point"]) < GREET_RANGE
		if near and person.indoors:
			person.step_out()
		elif not near and person.stepped_out and you.distance_to(person.plan["point"]) > GREET_RANGE * 1.6:
			person.step_in()


## Show, animate and collide only the nearest people within range.
func _choose_active() -> void:
	var you: Vector3 = main.player.global_position
	var ranked: Array[Townsperson] = []
	for person in people:
		if person.on_duty() or not person.indoors and person.global_position.distance_to(you) < active_range:
			ranked.append(person)
	ranked.sort_custom(func(a: Townsperson, b: Townsperson) -> bool:
		if a.on_duty() != b.on_duty():
			return a.on_duty()
		return a.global_position.distance_squared_to(you) < b.global_position.distance_squared_to(you))
	var chosen := {}
	for k in mini(ranked.size(), max_active):
		chosen[ranked[k]] = true
	for k in ranked.size():
		if ranked[k].on_duty():
			chosen[ranked[k]] = true  # errands always play out in full
	for person in people:
		person.set_active(chosen.has(person))


## Everyone (not on an errand) straight to where their day has them, as if
## they'd got there: on load, after sleeping, after a game. `far_only` leaves
## the people you can see alone.
func snap_all(far_only: bool) -> void:
	if main.day_night == null:
		return
	var dh := Residents.day_hour(main.day_night.hour)
	var you: Vector3 = main.player.global_position if main.player else Vector3.ZERO
	for person in people:
		if person.on_duty():
			continue
		if far_only and person.active and person.global_position.distance_to(you) < active_range * 0.5:
			continue
		var key := place_now(person)
		if key != person.plan_key:
			_set_plan(person, key, dh)
		person.arrive_now()
	_choose_active()
	update_lights()


## Settings from the World tab.
func apply_world(world: Dictionary) -> void:
	var new_density := float(world.get("npc_density", density))
	var new_schedules := bool(world.get("schedules", schedules_on))
	var new_curfew := Residents.day_hour(float(world.get("curfew", curfew)))
	active_range = float(world.get("npc_range", active_range))
	max_active = int(world.get("npc_cap", max_active))
	shadows = bool(world.get("npc_shadows", shadows))
	if lights:
		lights.enabled = bool(world.get("house_lights", lights.enabled))
	if not is_equal_approx(new_curfew, curfew) or not is_equal_approx(new_density, density) or new_schedules != schedules_on:
		curfew = new_curfew
		density = new_density
		schedules_on = new_schedules
		refresh_days()
	for person in people:
		person.set_shadows(shadows)
	if not people.is_empty():
		snap_all(true)


## Each home's lights: key -> {"windows": "lit", "late" (curtains drawn) or
## "" (nobody in and awake), "porch": on while anyone's up or still out}.
func home_states() -> Dictionary:
	var dh := Residents.day_hour(main.day_night.hour if main.day_night else 12.0)
	var out := {}
	for person in people:
		var key := person.home_key
		if not out.has(key):
			out[key] = {"windows": "", "porch": false}
		var house: Dictionary = out[key]
		var home := person.plan_key == "home" and person.indoors and not person.on_duty()
		if not home:
			house["porch"] = true  # someone's still out: the light's left on for them
			continue
		if dh >= Residents.bedtime(person.person_name, curfew) or dh < Residents.wake_time(person.person_name, curfew):
			continue  # asleep
		house["porch"] = true
		if house["windows"] != "lit":
			house["windows"] = "late" if dh >= curfew else "lit"
	return out


## Where people walk: the ground, the pavements, the floor of a room.
func ground_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if main.world and main.world.town and main.world.town.interiors:
		for key: String in Interiors.KEYS:
			if TownPlaces.rect_of(key).grow(-Interiors.WALL).has_point(p):
				return Interiors.FLOOR_TOP
	var ground: float = main.world.island.height_at(x, z)
	if absf(z - Town.ROAD_Z) > Island.ROAD_HALF_WIDTH and x > 90.0 and x < Island.TOWN.end.x:
		ground = maxf(ground, Island.FLAT + 0.13)  # up on the main street's pavement
	return ground


## The person nearest the player (within `reach` m), or null.
func nearest(reach: float) -> Townsperson:
	var best: Townsperson = null
	var best_d := reach
	for person in people:
		if not person.visible:
			continue
		var d := person.global_position.distance_to(main.player.global_position)
		if d < best_d:
			best_d = d
			best = person
	return best


## The six friends who run planner errands.
## An ambient event borrows `person`: they walk to the plan's spot and stay
## there (pose, sit, face), and talk about the event while it's on.
func claim(person: Townsperson, plan: Dictionary, talk: Dictionary) -> void:
	claimed[person.person_name] = plan
	person.event_talk = talk
	_set_plan(person, "event", Residents.day_hour(main.day_night.hour if main.day_night else 12.0))
	if not person.visible:
		person.arrive_now()  # nobody sees them walk over: they're already there


## Back to their day: walking off to it, or (`snap`, after a jump of the
## clock) already there.
func release(person: Townsperson, snap := false) -> void:
	claimed.erase(person.person_name)
	person.event_talk = {}
	if snap:
		_set_plan(person, place_now(person), Residents.day_hour(main.day_night.hour if main.day_night else 12.0))
		person.arrive_now()
	else:
		person.plan_key = ""  # the next tick gives them their plan again


## Who an event could borrow: out and about, not working, not bringing you
## a reminder, not already in an event.
func free_for_event(hour: float) -> Array[Townsperson]:
	var out: Array[Townsperson] = []
	for person in people:
		if person.on_duty() or person.messenger and person.busy() or claimed.has(person.person_name):
			continue
		if person.work != "" and Residents.is_open(person.work, hour):
			continue
		out.append(person)
	return out


func messengers() -> Array[Townsperson]:
	var out: Array[Townsperson] = []
	for person in people:
		if person.messenger:
			out.append(person)
	return out


## Who brings this planner item: the person picked for it, or (if none was
## picked, or they're already busy) whoever can get to you quickest, out and
## about first. Null if everyone's busy.
func pick(item: Dictionary) -> Townsperson:
	for person in messengers():  # already waiting for it on a bench
		if person.state in ["to_bench", "bench"] and int(person.job.get("id", -1)) == int(item.get("id", -2)):
			return person
	var who := str(item.get("who", ""))
	for person in messengers():
		if person.person_name == who and not person.busy():
			return person
	var goal := player_goal()
	var best: Townsperson = null
	var best_score := INF
	for person in messengers():
		if person.busy():
			continue
		var score := route_length(_flat(person.global_position), goal) + (0.0 if person.visible else 1000.0)
		if claimed.has(person.person_name):
			score += 5000.0  # busy with an event: only if nobody else can come
		if score < best_score:
			best_score = score
			best = person
	return best


## Seconds the messenger for this item needs to reach you, or -1.
func travel_seconds(item: Dictionary) -> float:
	var person := pick(item)
	if person == null:
		return -1.0
	return route_length(_flat(person.global_position), player_goal()) / Townsperson.HURRY_SPEED


## The 10-minute heads-up: whoever will bring this goes to wait on a bench in
## your garden. Nothing happens if every bench is taken (they come from town
## as usual).
func wait_for(item: Dictionary) -> void:
	if people.any(func(p: Townsperson) -> bool: return int(p.job.get("id", -1)) == int(item.get("id", -2))):
		return  # someone's already on it (sent off the same second, say)
	var person := pick(item)
	if person == null or person.busy():
		return
	var seat := free_bench()
	if seat:
		_free_from_event(person)
		person.wait_on(item, seat)


## A bench in your garden nobody's on (nearest the front door first).
func free_bench() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("bench"):
		var seat := node as Node3D
		if seat == null or not seat.is_inside_tree() or not HouseExterior.FENCE.has_point(_flat(seat.global_position)):
			continue
		if main.player.seated_on == seat or people.any(func(p: Townsperson) -> bool: return p.bench == seat):
			continue
		var d := _flat(seat.global_position).distance_to(DOOR_POINT)
		if d < best_d:
			best_d = d
			best = seat
	return best


## The planner says it's time to set off.
func send(item: Dictionary) -> void:
	var person := pick(item)
	if person:
		_free_from_event(person)
		person.send(item)


## A reminder comes first: someone in an event leaves it (and it ends).
func _free_from_event(person: Townsperson) -> void:
	if claimed.has(person.person_name):
		if main.events:
			main.events.let_go(person)
		else:
			release(person)


## Where a messenger heads for: you, or the front door if you're indoors.
func player_goal() -> Vector2:
	if main.is_indoors(main.player.global_position):
		return DOOR_POINT
	return _flat(main.player.global_position)


## A walk from `from` to `to` (the points after `from`, ending at `to`).
func route(from: Vector2, to: Vector2) -> Array[Vector2]:
	var plot: Rect2 = HouseExterior.FENCE
	var from_in := plot.has_point(from)
	var to_in := plot.has_point(to)
	var points: Array[Vector2] = []
	if from_in and to_in:
		points = _yard_path(from, to)
	elif from_in:
		points = _yard_path(from, gate_in)
		points.append(gate_out)
		points.append_array(_outside_path(gate_out, to))
	elif to_in:
		points = _outside_path(from, gate_out)
		points.append(gate_in)
		points.append_array(_yard_path(gate_in, to))
	else:
		points = _outside_path(from, to)
	return points


func route_length(from: Vector2, to: Vector2) -> float:
	var total := 0.0
	var at := from
	for point in route(from, to):
		total += at.distance_to(point)
		at = point
	return total


## Inside the fence: straight, or round the west or east end of the house.
func _yard_path(from: Vector2, to: Vector2) -> Array[Vector2]:
	if not _crosses(from, to, HOUSE_BLOCK):
		return [to]
	var best: Array[Vector2] = []
	var best_length := INF
	for side_x in [WEST_SIDE, EAST_SIDE]:
		var a := Vector2(side_x, _side_z(from))
		var b := Vector2(side_x, _side_z(to))
		var length := from.distance_to(a) + a.distance_to(b) + b.distance_to(to)
		if length < best_length:
			best_length = length
			best = [a, b, to]
	return best


func _side_z(point: Vector2) -> float:
	if point.y >= HOUSE_BLOCK.get_center().y:
		return HOUSE_BLOCK.end.y + 0.8
	return HOUSE_BLOCK.position.y - 0.8


func _crosses(from: Vector2, to: Vector2, box: Rect2) -> bool:
	for k in range(1, 40):
		if box.has_point(from.lerp(to, k / 40.0)):
			return true
	return false


## Outside the fence: along the streets' pavements (TownRoutes). In or out
## of a room (the café, the shop, the clinic, the police desk) goes through
## its doorway, never through a wall.
func _outside_path(from: Vector2, to: Vector2) -> Array[Vector2]:
	var room_from := _room_at(from)
	var room_to := _room_at(to)
	if not room_from.is_empty() and room_from == room_to:
		return [to]  # about the same room
	var start := from
	var points: Array[Vector2] = []
	if not room_from.is_empty():
		points.append(room_from["inside"])
		points.append(room_from["door"])
		start = room_from["door"]
	var end := to if room_to.is_empty() else (room_to["door"] as Vector2)
	points.append_array(TownRoutes.path(start, end))
	if not room_to.is_empty():
		points.append(room_to["inside"])
		points.append(to)
	return points


static var _rooms: Array[Dictionary] = []


## The room `point` is in, if any (its Interiors.info).
static func _room_at(point: Vector2) -> Dictionary:
	if _rooms.is_empty():
		for key: String in Interiors.KIND:
			var room := Interiors.info(key)
			if not room.is_empty():
				_rooms.append(room)
	for room in _rooms:
		if (room["rect"] as Rect2).has_point(point):
			return room
	return {}


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
