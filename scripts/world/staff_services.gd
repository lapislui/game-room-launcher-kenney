class_name StaffServices
extends RefCounted
## What the town's staff do for you when you talk to them on shift (at their
## counter, stall or door): the mechanic fixes your car, the fuel attendant
## fills it, the doctor gives you a check-up (you move a bit faster for a
## while), the barista, shopkeeper and cook hand you something to eat, the
## librarian lends you a story, the police officer tells you where someone is,
## and so on. Each Residents.JOBS entry names its service.

const SERVE_REACH := 4.0  # how near their spot they must be (not mid-walk)
const CAR_REACH := 18.0  # how near the car must be for the mechanic and fuel
const BOOST_SECONDS := 300.0
const FACTS := [
	"An octopus has three hearts. Imagine the paperwork.",
	"Sunflowers turn to follow the sun while they're young.",
	"Lighthouses flash in patterns, so sailors know which one they're looking at.",
	"Tomatoes are a fruit. Don't tell the diner.",
	"Wind turbines turn slower than they look; the tips go very fast though.",
	"Glowing sea creatures make their own light. It's called bioluminescence.",
	"A day on Venus is longer than its year.",
]
const STORIES := [
	["The Lighthouse Keeper's Cat", "Every night the keeper lit the lamp, and every night the cat sat in the window and watched the boats come home. The sailors said she counted them. She was never wrong."],
	["The Boot That Swam", "Felix caught it on a Tuesday. He threw it back on Wednesday. On Thursday it was in his net again. They've been friends ever since."],
	["Seeds", "Ada planted one tomato seed for every year she'd lived on the island. Now the whole street gets tomatoes in August, and nobody knows whose they are."],
]
const LABELS := {
	"repair": "fix up your car", "refuel": "fill up your car", "checkup": "a quick check-up",
	"locate": "find someone for you", "lesson": "teach you something", "book": "lend you a story",
	"tides": "tell you about the fishing", "coffee": "make you a coffee", "snack": "give you a snack",
	"meal": "cook you a fish supper", "games": "chat about your games", "mail": "check your post",
	"collection": "look at your collection", "census": "tell you about the town", "stall": "hand you something",
}


## What `person` can do for you right now, in words ("fix up your car"), or
## "" (off shift, not at their spot, no service).
static func offer(person: Townsperson) -> String:
	if not Residents.JOBS.has(person.work) or person.plan_key != "work":
		return ""
	var service: String = Residents.JOBS[person.work]["service"]
	if service.is_empty() or person.main.day_night == null:
		return ""
	if not Residents.is_open(person.work, person.main.day_night.hour):
		return ""
	var spot: Vector2 = person.plan.get("point", Vector2(INF, INF))
	var me := Vector2(person.global_position.x, person.global_position.z)
	if not person.plan.has("area") and me.distance_to(spot) > SERVE_REACH:
		return ""
	return LABELS.get(service, "")


## Do it, and say what they say.
static func serve(person: Townsperson, player: Node) -> String:
	var main := person.main
	var service: String = Residents.JOBS[person.work]["service"]
	match service:
		"repair":
			var car := _car_near(person)
			if car == null:
				return "Bring your car round and I'll fix any dents."
			if car.condition >= 0.999:
				return "Your car's in perfect shape. I checked twice."
			car.condition = 1.0
			player.did("repair_shop")
			return "All done. Good as new: 100% condition."
		"refuel":
			var car := _car_near(person)
			if car == null:
				return "Pull up by the pumps and I'll fill you up."
			var added: float = car.add_fuel(Car.FUEL_CAPACITY)
			return "Topped up, %d litres. Free as always!" % roundi(added) if added > 0.5 else "She's already full."
		"checkup":
			player.boost_until = Time.get_ticks_msec() / 1000.0 + BOOST_SECONDS
			return "Heart's strong, lungs are clear. Off you go, you'll have a spring in your step for a while."
		"locate":
			return _locate(person)
		"lesson":
			return "Did you know? " + FACTS[floori(Time.get_ticks_msec() / 1000.0) % FACTS.size()]
		"book":
			var story: Array = STORIES[randi() % STORIES.size()]
			if player.give("letter", 1, {"title": story[0], "text": story[1]}) > 0:
				return "Here, \"%s\". Your bag's full, so it's at your feet. No need to bring it back." % story[0]
			return "Here, \"%s\". Read it with {throw}. No need to bring it back." % story[0]
		"tides":
			var hour: float = main.day_night.hour
			if hour >= 20.0 or hour < 5.0:
				return "Night's the time for glowfin. Cast off the end of the pier."
			return "Mornings and evenings are best. Try the north pier, the sardines love it."
		"coffee":
			return _give(player, "coffee", "One coffee, extra warm.")
		"snack":
			return _give(player, "snack", "Here, for the road.")
		"meal":
			return _give(player, "fish_plate", "One fish supper. Mind, it's hot.")
		"games":
			var games: Array = main.library.games if main.library else []
			if games.is_empty():
				return "Your shelves are empty? Scan your games on the PC!"
			var title := str((games[randi() % games.size()] as Dictionary).get("name", "that one"))
			return "%d games on your shelves! How's %s?" % [games.size(), title]
		"mail":
			var box: Node = main.post.mailbox if main.post else null
			if box == null:
				return "Nothing for you today."
			var count := 0
			for slot: Variant in box.contents.slots:
				if slot != null:
					count += 1
			return "%d thing%s waiting in your mailbox." % [count, "" if count == 1 else "s"] if count > 0 else "Your mailbox is empty. Next delivery's at seven."
		"collection":
			var found: int = main.collectibles.count() if main.collectibles else 0
			return "You've found %d treasures so far. Keep looking: beaches, benches, the sea floor." % found
		"census":
			return _census(main)
		"stall":
			for spec: Array in SupplyStall.STALLS:
				if spec[0] == Residents.stall_of(person.person_name):
					var item: Array = spec[3][randi() % (spec[3] as Array).size()]
					return _give(player, item[0], "Here you go, one %s." % ItemDB.display_name(item[0]).to_lower())
	return person.next_line()


static func _give(player: Node, id: String, said: String) -> String:
	if player.give(id, 1) > 0:  # it didn't fit: it's on the ground in front of you
		return said + " Your bag's full, so it's at your feet."
	return said


## The nearest car (yours or a borrowed one) within reach of `person`.
static func _car_near(person: Townsperson) -> Car:
	var best: Car = null
	var best_d := CAR_REACH
	for node in person.get_tree().get_nodes_in_group("car"):
		var car := node as Car
		var d := car.global_position.distance_to(person.global_position) if car else INF
		if d <= best_d:
			best = car
			best_d = d
	return best


## The officer knows where everyone is: one of your friends each time you ask.
static func _locate(person: Townsperson) -> String:
	var town: TownPeople = person.main.town_people
	var friends := town.messengers()
	if friends.is_empty():
		return "Everyone's accounted for."
	var who: Townsperson = friends[floori(Time.get_ticks_msec() / 4000.0) % friends.size()]
	return "%s? %s." % [who.person_name, where_words(who)]


## Where someone is, in words.
static func where_words(who: Townsperson) -> String:
	if who.on_duty():
		return "Out on an errand for you"
	match who.plan_key:
		"home":
			return "At home" if who.indoors else "On the way home"
		"work":
			return "At work" + ((" (" + str(Residents.JOBS[who.work]["title"]) + ")") if Residents.JOBS.has(who.work) else "")
		"school":
			return "At school"
		"cafe":
			return "Having a coffee at the café"
		"diner":
			return "Eating at the diner"
		"shop":
			return "Shopping at Pixel Mart"
		"park":
			return "In Central Park"
		"quay":
			return "Down at the harbour"
		"stroll":
			return "Walking along the main street"
	return "Around town"


static func _census(main: Node) -> String:
	var town: TownPeople = main.town_people
	var home := 0
	var working := 0
	for person in town.people:
		if person.plan_key == "home":
			home += 1
		elif person.plan_key == "work":
			working += 1
	return "%d people live here. Right now %d are at home, %d at work and %d out and about." % [
		town.people.size(), home, working, town.people.size() - home - working]
