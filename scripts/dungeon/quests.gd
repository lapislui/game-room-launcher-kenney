class_name Quests
extends Node
## What the Guild has asked of you, and how far you've got. Three quests in
## order, then bounties for ever. Saved with the game.

signal changed
signal got(id: String, count: int)  # something went into your backpack

## want: "beat:<kind>", or "bring:<item>" (handed over at the end).
const LIST := [
	{"id": "slimes", "title": "Slime trouble", "want": "beat:crystal_slime", "need": 5, "reward": {"coin": 40, "potion_health": 1},
		"ask": "The slimes are eating the crystals straight off the walls. Thin them out: five will do. Take the lift at the back.",
		"thanks": "Five! And you've still got both eyebrows. The miners will be pleased."},
	{"id": "crystals", "title": "Blue light", "want": "bring:crystal", "need": 8, "reward": {"coin": 60, "potion_strength": 1},
		"ask": "Half the lanterns in town run on mine crystals and we're nearly out. Bring me eight. Look along the walls, a good whack breaks them off.",
		"thanks": "Look at the glow on those. The street lamps are safe for another winter."},
	{"id": "golem", "title": "The thing in the hall", "want": "beat:crystal_golem", "need": 1, "reward": {"coin": 150, "potion_health": 2},
		"ask": "Something woke up at the bottom of the mine. It's made of rock, it's three metres tall, and it slams the floor. When you see the ring, get out of it.",
		"thanks": "You beat it? Sit down. No, stand up, I want to shake your hand. Bram can do something with that heart."},
]
const BOUNTIES := [
	{"id": "b_slimes", "title": "Bounty: slimes", "want": "beat:crystal_slime", "need": 8, "reward": {"coin": 60}, "ask": "They're back. They're always back. Eight slimes.", "thanks": "Paid in full. Same time next week?"},
	{"id": "b_bats", "title": "Bounty: bats", "want": "beat:cave_bat", "need": 6, "reward": {"coin": 60}, "ask": "The Bat Hall's full again. Six of them, please.", "thanks": "Quiet at last. I could hear them from here."},
	{"id": "b_ore", "title": "Order: iron ore", "want": "bring:iron_ore", "need": 6, "reward": {"coin": 70}, "ask": "Bram's short of iron and too proud to say so. Six lumps of ore.", "thanks": "I'll tell Bram I found them. Thank you."},
	{"id": "b_golem", "title": "Bounty: the golem", "want": "beat:crystal_golem", "need": 1, "reward": {"coin": 120, "potion_strength": 1}, "ask": "It's put itself back together. You know the way.", "thanks": "That's twice as tidy as last time."},
]
const JOINING := {"sword_iron": 1, "potion_health": 1}

var main: Node
var joined := false
var step := 0  # how many of LIST are handed in
var bounty := 0  # which of BOUNTIES comes next
var taken := false  # you've said yes to the one that's up
var count := 0


func _init(owner_main: Node) -> void:
	name = "Quests"
	main = owner_main


## The one that's up now, taken or not.
func current() -> Dictionary:
	return LIST[step] if step < LIST.size() else BOUNTIES[bounty % BOUNTIES.size()]


func progress() -> int:
	if not taken:
		return 0
	var quest := current()
	var want := str(quest["want"])
	var have: int = main.player.inventory.count_of(want.trim_prefix("bring:")) if want.begins_with("bring:") else count
	return mini(have, int(quest["need"]))


func is_ready() -> bool:
	return taken and progress() >= int(current()["need"])


func join() -> void:
	if joined:
		return
	joined = true
	_pay(JOINING)
	main.player.did("guild")
	changed.emit()


func take() -> void:
	if joined and not taken:
		taken = true
		count = 0
		changed.emit()


## Hands it in. Returns what Maeve says, or "" if it isn't done.
func hand_in() -> String:
	if not is_ready():
		return ""
	var quest := current()
	var want := str(quest["want"])
	if want.begins_with("bring:"):
		spend({want.trim_prefix("bring:"): int(quest["need"])})
	_pay(quest["reward"])
	if step < LIST.size():
		step += 1
	else:
		bounty += 1
	taken = false
	count = 0
	main.player.did("quest")
	changed.emit()
	return quest["thanks"]


func beat(kind: String) -> void:
	if taken and current()["want"] == "beat:" + kind:
		count += 1
		if is_ready():
			main.show_toast("Quest done: %s. Back to Maeve!" % current()["title"])
		changed.emit()


func picked_up(id: String, how_many: int) -> void:
	got.emit(id, how_many)
	changed.emit()


## The line on the screen.
func status() -> String:
	if not taken:
		return ""
	var quest := current()
	return "%s   %d / %d" % [quest["title"], progress(), quest["need"]] if not is_ready() else "%s: done. See Maeve at the Guild." % quest["title"]


func _pay(what: Dictionary) -> void:
	for id: String in what:
		main.player.give(id, int(what[id]))
		got.emit(id, int(what[id]))


# ---------------------------------------------------------------- buying

func can_pay(cost: Dictionary) -> bool:
	return cost.keys().all(func(id: String) -> bool: return main.player.inventory.count_of(id) >= int(cost[id]))


func spend(cost: Dictionary) -> bool:
	if not can_pay(cost):
		return false
	var bag: Inventory = main.player.inventory
	for id: String in cost:
		var left := int(cost[id])
		for i in bag.size():
			var slot: Variant = bag.get_slot(i)
			if left > 0 and slot != null and slot["id"] == id:
				left -= bag.take(i, left)
	return true


## Pays and gets it. False if you can't.
func buy(id: String, cost: Dictionary) -> bool:
	if not spend(cost):
		return false
	_pay({id: 1})
	changed.emit()
	return true


func get_state() -> Dictionary:
	return {"joined": joined, "step": step, "bounty": bounty, "taken": taken, "count": count}


func set_state(state: Dictionary) -> void:
	joined = bool(state.get("joined", false))
	step = clampi(int(state.get("step", 0)), 0, LIST.size())
	bounty = maxi(0, int(state.get("bounty", 0)))
	taken = joined and bool(state.get("taken", false))
	count = maxi(0, int(state.get("count", 0)))
	changed.emit()
