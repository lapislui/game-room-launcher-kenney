class_name Residents
extends RefCounted
## Everyone who lives in town: who they are, where they live, what they do
## and their day. Pure data plus the schedule maker; TownPeople brings them
## to life.
##
## A day runs from 04:00 to 04:00 ("day hours" 4..28), so a night owl going
## home at 01:00 is at 25.0, after their evening.
##
## Places (resolved by TownPeople): "home", "work", "school", "cafe", "diner",
## "shop", "park", "stroll" (the shopping street), "quay".

## Jobs: where, the shift (day hours), what they do for you (StaffServices),
## whether they work indoors out of sight ("inside": they step out to the door
## when you come up) and what they talk about.
## Workplace keys: "lot:<TownPlan lot id>", "shop:<Town.BUILDINGS title>",
## "stall:<SupplyStall title>", "fuel", "park".
const JOBS := {
	"mechanic": {"title": "mechanic", "place": "shop:WORKSHOP", "shift": [8.0, 18.0], "service": "repair", "inside": false,
		"lines": ["Engines are honest. They tell you exactly what's wrong, loudly.", "Bring the car round and I'll have it purring.", "Hill road, was it? Everyone's first dent is on the hill road."]},
	"gas_attendant": {"title": "fuel attendant", "place": "fuel", "shift": [6.0, 22.0], "service": "refuel", "inside": false,
		"lines": ["Fuel's free, but the chat costs you a smile.", "Pull up next to me and I'll fill her right up.", "Night shifts are quiet. Just me and the moths."]},
	"doctor": {"title": "doctor", "place": "lot:Hospital", "shift": [8.0, 18.0], "service": "checkup", "inside": false,
		"lines": ["Plenty of water, plenty of sleep. That's most of medicine.", "Come in for a check-up, you'll walk out with a spring in your step.", "Nobody's been properly ill here in years. I mostly do splinters."]},
	"police": {"title": "police officer", "place": "lot:PoliceStation", "shift": [7.0, 19.0], "service": "locate", "inside": false,
		"lines": ["Crime rate's zero. I mostly find lost cats.", "Looking for someone? I know where everybody is.", "Drive carefully past the school, the kids wave at everything."]},
	"firefighter": {"title": "firefighter", "place": "lot:FireStation", "shift": [6.0, 18.0], "service": "", "inside": false,
		"lines": ["We polish the truck more than we drive it.", "Never leave a campfire on the beach going. Promise me.", "Best view in town is from the top of our ladder."]},
	"teacher": {"title": "teacher", "place": "lot:School", "shift": [8.0, 16.0], "service": "lesson", "inside": true,
		"lines": ["Want to learn something? I've always got one more fact.", "The kids are writing poems about the lighthouse this week.", "Homework is just practice for being curious."]},
	"librarian": {"title": "librarian", "place": "lot:Library", "shift": [9.0, 18.0], "service": "book", "inside": true,
		"lines": ["Every book's free to borrow and nobody ever brings them back.", "Quiet, please. Just kidding, nobody's here.", "I've got a story you'd like. Want it?"]},
	"harbour_master": {"title": "harbour master", "place": "lot:HarbourOffice", "shift": [6.0, 20.0], "service": "tides", "inside": false,
		"lines": ["Sea's in a good mood today.", "Ask me about the fishing, I know where they bite.", "The lighthouse hasn't missed a night in forty years."]},
	"barista": {"title": "barista", "place": "shop:CAFE", "shift": [7.0, 17.0], "service": "coffee", "inside": false,
		"lines": ["First cup's free. So's the second. Everything's free.", "I can draw a leaf in the foam. Mostly.", "Morning rush is three people. I love it."]},
	"shopkeeper": {"title": "shopkeeper", "place": "shop:PIXEL MART", "shift": [8.0, 21.0], "service": "snack", "inside": false,
		"lines": ["Take a snack for the road.", "We restock on Tuesdays. Every day is Tuesday.", "Pixel Mart: if we haven't got it, you didn't need it."]},
	"cook": {"title": "cook", "place": "shop:DINER", "shift": [11.0, 22.0], "service": "meal", "inside": true,
		"lines": ["Grilled fish, fresh from the harbour. Want a plate?", "The secret ingredient is more butter.", "Lunch rush is two people and a seagull."]},
	"game_clerk": {"title": "game shop clerk", "place": "shop:GAME SHOP", "shift": [10.0, 20.0], "service": "games", "inside": true,
		"lines": ["Got any good games lately?", "I've played everything twice. Recommend me something.", "Your shelves must be getting full."]},
	"postmaster": {"title": "postmaster", "place": "lot:PostOffice", "shift": [8.0, 17.0], "service": "mail", "inside": true,
		"lines": ["Your mailbox gets a package every morning at seven.", "Letters, parcels, postcards. I sort them all by smell.", "Want me to check what's waiting for you?"]},
	"teller": {"title": "bank teller", "place": "lot:Bank", "shift": [9.0, 16.0], "service": "", "inside": true,
		"lines": ["The vault's full of seashells. Long story.", "Interest rates are zero. So is the money.", "Don't tell anyone, but the bank is mostly a nap room."]},
	"curator": {"title": "museum curator", "place": "lot:Museum", "shift": [10.0, 18.0], "service": "collection", "inside": true,
		"lines": ["Every shell on this island has a story.", "Found anything shiny? I'll tell you how your collection's doing.", "The museum's oldest piece is a very old boot."]},
	"mayor": {"title": "mayor", "place": "lot:TownHall", "shift": [9.0, 17.0], "service": "census", "inside": true,
		"lines": ["Welcome! I know every soul in town. Ask me.", "My only election promise was more benches. Delivered.", "Town meeting is Friday. Bring a snack."]},
	"foreman": {"title": "factory foreman", "place": "lot:Factory", "shift": [6.0, 14.0], "service": "", "inside": false,
		"lines": ["We make solar panels and bad jokes.", "Early shift's the best shift. Ask nobody.", "Hard hats on in the yard, please."]},
	"warehouse": {"title": "warehouse worker", "place": "lot:Warehouse", "shift": [7.0, 15.0], "service": "", "inside": false,
		"lines": ["Boxes in, boxes out. It's a living.", "Something smells like oranges in crate nine.", "Ravi takes the parcels from here to your mailbox."]},
	"receptionist": {"title": "hotel receptionist", "place": "lot:Hotel", "shift": [7.0, 19.0], "service": "", "inside": true,
		"lines": ["We have one guest. He's been here since spring.", "Room with a sea view? They're all sea views.", "Checkout is whenever you feel like it."]},
	"park_keeper": {"title": "park keeper", "place": "park", "shift": [8.0, 16.0], "service": "", "inside": false,
		"lines": ["The fountain's got a coin in it. I put it there.", "Mind the flower beds, they've been through a lot."]},
	"arcade": {"title": "arcade attendant", "place": "shop:ARCADE", "shift": [12.0, 23.0], "service": "", "inside": true,
		"lines": ["High score on cabinet two is mine. Forever."]},
	"courier": {"title": "courier", "place": "lot:Warehouse", "shift": [6.5, 14.0], "service": "", "inside": false,
		"lines": ["Packages at seven, rain or shine."]},
	"stall": {"title": "stall keeper", "place": "stall", "shift": [8.0, 19.0], "service": "stall", "inside": false,
		"lines": ["Everything's free, take what you need.", "Fresh stock this morning!", "Come back tomorrow, I'll have more."]},
	"office": {"title": "office worker", "place": "lot:OfficeTower", "shift": [9.0, 17.0], "service": "", "inside": true,
		"lines": ["Spreadsheets, all day. I dream in cells.", "The view from the eighth floor is something else."]},
	"student": {"title": "student", "place": "lot:School", "shift": [8.0, 15.0], "service": "", "inside": true, "lines": []},
}

## The people: name, Kenney Mini Characters model, job ("" for none), daily
## routine ("staff", "student", "retired", "free"), night owl, their own
## lines. The first six are the friends from TownPeople.PEOPLE (who also run
## your planner errands); their lines live there.
const PEOPLE := [
	["Asha", "female-a", "park_keeper", "staff", true, []],
	["Ravi", "male-f", "courier", "staff", false, []],
	["Meera", "female-f", "", "free", true, []],
	["Tom", "male-e", "arcade", "staff", true, []],
	["Lina", "female-b", "student", "student", false, []],
	["Old Joe", "male-b", "", "retired", true, []],
	["Dev", "worker", "mechanic", "staff", false, ["My hands haven't been clean since 2009."]],
	["Priya", "female-c", "gas_attendant", "staff", true, ["I've got a cat called Diesel."]],
	["Dr. Okafor", "male-c", "doctor", "staff", false, ["I play cello on Sundays. Badly."]],
	["Officer Kim", "female-d", "police", "staff", false, ["I wanted to be an astronaut. This is close."]],
	["Marco", "male-d", "firefighter", "staff", false, ["I make a mean chilli. Station recipe."]],
	["Ms. Haddad", "female-e", "teacher", "staff", false, ["Lina is my best student. Don't tell the others."]],
	["Ines", "female-a", "librarian", "staff", false, ["I've read every book here twice."]],
	["Captain Nils", "male-g", "harbour_master", "staff", true, ["I was a sailor for thirty years. Now I watch other people sail."]],
	["Yuki", "female-b", "barista", "staff", false, ["I'm learning the ukulele. The neighbours are thrilled."]],
	["Sam", "male-a", "shopkeeper", "staff", true, ["I count the stock for fun."]],
	["Big Lou", "male-b", "cook", "staff", true, ["Never trust a skinny cook. That's me."]],
	["Zara", "female-f", "game_clerk", "staff", true, ["I beat the arcade's claw machine once. Once."]],
	["Hugo", "male-e", "postmaster", "staff", false, ["Stamps are art you can lick."]],
	["Nadia", "female-c", "teller", "staff", false, ["I collect pebbles. Shaped like other pebbles."]],
	["Elena", "female-d", "curator", "staff", false, ["History is just gossip that got old."]],
	["Mayor Abe", "male-f", "mayor", "staff", false, ["I've shaken every hand in town. Twice."]],
	["Grace", "worker", "foreman", "staff", false, ["Up at five, home by three. Best schedule there is."]],
	["Kofi", "male-c", "warehouse", "staff", false, ["I can lift more than I can carry. Think about it."]],
	["Lea", "female-e", "receptionist", "staff", false, ["I'm saving up to visit the mainland."]],
	["Bea", "female-c", "stall", "staff", false, ["Seeds want sunshine and patience."]],
	["Omar", "male-a", "stall", "staff", false, ["The sun is free power, my friend."]],
	["Pete", "male-d", "stall", "staff", false, ["Planks, stone, glass. Build something lovely."]],
	["Hana", "female-e", "stall", "staff", false, ["A rug really ties a room together."]],
	["Jun", "male-g", "stall", "staff", false, ["Never go anywhere without a repair kit."]],
	["Carla", "female-d", "office", "staff", false, ["Lunch at the café is the best part of the day."]],
	["Theo", "male-c", "office", "staff", true, ["I take the long way home. Every day."]],
	["Mina", "female-f", "student", "student", false, ["Lina and I are building a raft. Shh."]],
	["Felix", "male-g", "", "retired", false, ["Fifty years of fishing. Never caught a glowfin.", "Mornings on the quay, that's the life."]],
	["Rui", "male-a", "", "free", true, ["I paint the lighthouse. It never sits still for me.", "The park's light is best at five o'clock."]],
	["Sofia", "female-a", "", "free", false, ["I run round the island every morning. Well, most of it.", "Have you seen the windmill at sunset?"]],
	["Ben", "male-e", "", "free", true, ["I play guitar on the quay at night. Come listen.", "Sleep is for people without guitars."]],
	["Ada", "female-b", "", "retired", false, ["My tomatoes won a prize. There was one entry.", "Water your plants in the morning, love."]],
	["Noor", "female-e", "", "free", false, ["I'm writing a novel about this island. Nothing happens. It's perfect."]],
	["Leo", "male-b", "", "retired", true, ["I knew Old Joe when he was Young Joe.", "Bench by the fountain is mine after four."]],
]

## Jobs nobody can leave for lunch: they eat at the counter (or the stall).
const EATS_AT_WORK := ["cook", "barista", "shopkeeper", "stall", "gas_attendant", "park_keeper", "police"]

## How many of them live in the apartment block (Town.BUILDINGS "APARTMENTS");
## the rest share the houses, filling each one before doubling up.
const APARTMENT_FLATS := 6


static func count() -> int:
	return PEOPLE.size()


static func spec(person: String) -> Array:
	for entry: Array in PEOPLE:
		if entry[0] == person:
			return entry
	return []


static func job_of(person: String) -> String:
	var entry := spec(person)
	return str(entry[2]) if not entry.is_empty() else ""


## Homes: person -> "lot:HouseNN" or "apartments". Deterministic, so a save
## doesn't need them.
static func homes() -> Dictionary:
	var houses: Array[String] = []
	for lot in TownPlan.lots():
		if lot["kind"] == "house":
			houses.append(str(lot["id"]))
	var out := {}
	var flats := 0
	var house := 0
	for k in PEOPLE.size():
		var who: String = PEOPLE[k][0]
		if houses.is_empty() or k % 6 == 5 and flats < APARTMENT_FLATS:
			out[who] = "apartments"
			flats += 1
		else:
			out[who] = "lot:" + houses[house % houses.size()]
			house += 1
	return out


## The stall each stall keeper looks after, in SupplyStall.STALLS order.
static func stall_of(person: String) -> String:
	var keepers := PEOPLE.filter(func(e: Array) -> bool: return e[2] == "stall")
	for k in keepers.size():
		if keepers[k][0] == person and k < SupplyStall.STALLS.size():
			return str(SupplyStall.STALLS[k][0])
	return ""


## Their day as [[start day-hour, place], ...], sorted, starting and ending at
## home. `curfew` (day hours) is when everyone goes home, night owls later.
static func schedule(person: String, curfew := 22.0) -> Array:
	var entry := spec(person)
	if entry.is_empty():
		return [[4.0, "home"]]
	var times := _times(person, curfew)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(person) + 1
	var job: String = entry[2]
	var routine: String = entry[3]
	var owl: bool = entry[4]
	var home_at: float = times[0]
	var wake: float = times[1]
	var out := [[4.0, "home"]]
	var evening := ["park", "stroll", "cafe", "diner", "quay"]
	match routine:
		"staff", "student":
			var shift: Array = JOBS[job]["shift"]
			var start: float = shift[0]
			var finish: float = shift[1]
			out.append([minf(wake, start - 0.8), "home"])
			out.append([start - 0.6, "work"])  # setting off: arrives by the start
			if routine == "staff" and finish - start >= 8.0 and not EATS_AT_WORK.has(job):
				var lunch := snappedf(rng.randf_range(11.75, 13.25), 0.25)
				out.append([lunch, "cafe" if rng.randf() < 0.5 else "diner"])
				out.append([lunch + 0.75, "work"])
			out.append([finish, evening[rng.randi_range(0, evening.size() - 1)]])
			_evening(out, maxf(finish + 1.0, 17.5), owl, rng)
		"retired":
			out.append([wake + 1.5, "quay" if person == "Felix" else "park"])
			out.append([12.0, "diner" if rng.randf() < 0.5 else "cafe"])
			out.append([13.5, "stroll"])
			out.append([16.0, "park"])
			out.append([18.5, "home"])
		_:
			out.append([wake + 1.0, "stroll"])
			out.append([10.5, "shop"])
			out.append([11.5, "park"])
			out.append([13.0, "cafe"])
			out.append([14.5, "quay" if owl else "stroll"])
			out.append([17.0, "park"])
			_evening(out, 18.0, owl, rng)
	var cut := []
	for slot: Array in out:
		if float(slot[0]) < home_at:
			cut.append(slot)
	cut.append([home_at, "home"])
	cut.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return cut


## [home by, wake up, lights out] in day hours. Everyone's home by the
## curfew; night owls stay out 2.5 hours longer. Lights go out an hour or so
## after they get in.
## Home for dinner around `dinner`; night owls (and some others) go back
## out afterwards until their curfew.
static func _evening(out: Array, dinner: float, owl: bool, rng: RandomNumberGenerator) -> void:
	var home := snappedf(dinner + rng.randf_range(0.0, 1.5), 0.25)
	out.append([home, "home"])
	if owl or rng.randf() < 0.25:
		out.append([home + rng.randf_range(1.0, 1.75), ["cafe", "stroll", "quay", "diner"][rng.randi_range(0, 3)]])


static func _times(person: String, curfew: float) -> Array:
	var entry := spec(person)
	var owl: bool = entry[4] if not entry.is_empty() else false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(person)
	var home_at := curfew + (2.5 if owl else 0.0) - rng.randf_range(0.0, 1.0)
	var wake := rng.randf_range(6.0, 7.5)
	return [home_at, wake, home_at + rng.randf_range(0.8, 1.6)]


static func bedtime(person: String, curfew := 22.0) -> float:
	return _times(person, curfew)[2]


static func wake_time(person: String, curfew := 22.0) -> float:
	return _times(person, curfew)[1]


## Where in their day they are at day hour `at`: the slot's place.
static func place_at(day: Array, at: float) -> String:
	var place := "home"
	for slot: Array in day:
		if at >= float(slot[0]):
			place = slot[1]
	return place


## Clock hour (0..24) to day hour (4..28).
static func day_hour(hour: float) -> float:
	return hour + 24.0 if hour < 4.0 else hour


## Is the job's workplace open at this clock hour?
static func is_open(job: String, hour: float) -> bool:
	if not JOBS.has(job):
		return false
	var shift: Array = JOBS[job]["shift"]
	var h := day_hour(hour)
	return h >= float(shift[0]) and h < float(shift[1])
