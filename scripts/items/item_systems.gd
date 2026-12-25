class_name ItemSystems
extends Node
## Runs the placed things once a second: solar panels and turbines charge
## battery banks within reach, garden lamps near a charged bank light at
## night, planters grow, rain barrels fill. Placed things live under `root`.

const TICK := 1.0

var root: Node3D
var day_night: DayNight
var weather: Weather
## Is this thing inside the house? (no sun on panels indoors)
var is_indoors: Callable
## Is it somewhere it rains? (not on the moon)
var gets_rain: Callable
## Which planet it's on: power doesn't reach across.
var planet_of: Callable
var _timer := 0.0


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = TICK
	tick(TICK)


## One step of `seconds` real time (tests call this directly). game_hours
## overrides the hours that pass for crops and barrels (sleeping).
func tick(seconds: float, game_hours := -1.0) -> void:
	if root == null:
		return
	if game_hours < 0.0:
		game_hours = 0.0
		if day_night and not day_night.paused:
			game_hours = seconds * 24.0 / (DayNight.day_minutes * 60.0)
	var daylight := day_night.daylight if day_night else 1.0
	var night := day_night.is_night if day_night else false
	var batteries: Array[Node] = []
	var generators: Array = []  # [node, output]
	var lamps: Array[Node] = []
	# Everything put down: in the placed root, and up on the car's roof rack.
	var placed: Array[Node] = []
	placed.append_array(root.get_children())
	for node in get_tree().get_nodes_in_group("placeable"):
		if node.get_parent() != root and not node.is_queued_for_deletion():
			placed.append(node)
	for node in placed:
		match node.get("item_id"):
			"battery":
				batteries.append(node)
			"solar_panel":
				var sunny: bool = not (is_indoors.is_valid() and is_indoors.call(node))
				var clouds := weather.overcast if weather and _rained_on(node) else 0.0
				node.output = node.PEAK * daylight * (1.0 - clouds * 0.7) if sunny else 0.0
				generators.append([node, node.output])
			"wind_turbine":
				generators.append([node, node.OUTPUT * (1.0 + (weather.wind if weather else 0.0))])
			"solar_lamp", "wall_lamp":
				lamps.append(node)
			"planter":
				if weather and weather.rain > 0.5 and not (is_indoors.is_valid() and is_indoors.call(node)) and _rained_on(node):
					node.water_hours = maxf(node.water_hours, node.WATER_HOURS)  # the rain waters it
				node.grow(game_hours)
			"rain_barrel":
				if not (is_indoors.is_valid() and is_indoors.call(node)):
					node.add_water(node.PER_HOUR * game_hours * (5.0 if weather and weather.rain > 0.5 and _rained_on(node) else 1.0))
	for gen in generators:
		var in_reach := _in_reach(batteries, gen[0])
		for battery in in_reach:
			battery.add_charge(float(gen[1]) * seconds / in_reach.size())
	for lamp in lamps:
		var lit := false
		if night:
			for battery in _in_reach(batteries, lamp):
				if battery.charge > 0.0:
					battery.add_charge(-lamp.DRAW * seconds)
					lit = true
					break
		if lit != lamp.lit:
			lamp.set_lit(lit)


func _rained_on(node: Node3D) -> bool:
	return not gets_rain.is_valid() or gets_rain.call(node)


func _in_reach(batteries: Array[Node], thing: Node3D) -> Array[Node]:
	var found: Array[Node] = []
	for battery in batteries:
		if battery.global_position.distance_to(thing.global_position) <= battery.REACH \
				and (not planet_of.is_valid() or planet_of.call(battery) == planet_of.call(thing)):
			found.append(battery)
	return found
