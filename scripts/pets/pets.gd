class_name Pets
extends Node3D
## Your pets: who there is, and the one that's out. One at a time; it comes
## with you to either planet and is saved with the game. `PetUI` (the , key) is
## the dial you pick it from, `Pet` is the animal itself.

signal changed

## keep: how near it stays, in metres. run: its top speed. fights: what it does
## to monsters. small: its size indoors. ride_size: how big it gets to carry you;
## saddle: where you sit at its own size (up, forward), from its feet.
const LIST: Array[Dictionary] = [
	{"id": "dragon", "name": "Red Dragon", "colour": Color(0.95, 0.35, 0.18), "keep": 5.0, "run": 9.5, "flies": true, "small": 0.3, "ride_size": 1.0, "saddle": Vector2(1.90, 0.18),
		"reach": 13.0, "damage": 17.0, "wait": 2.6,
		"how": "As big as a horse, and it thinks it's yours to guard.", "fights": "breathes fire: everything it touches burns", "does": "Ride it and it flies. Shrinks to fit indoors."},
	{"id": "fox", "name": "Fox", "colour": Color(1.0, 0.55, 0.22), "keep": 2.0, "run": 10.0, "flies": false, "small": 1.0, "ride_size": 2.4, "saddle": Vector2(0.45, -0.04),
		"reach": 0.7, "damage": 11.0, "wait": 0.6,
		"how": "Quick, curious, and never quite where you left it.", "fights": "quick bites, one after another", "does": "The fastest on its feet. Grows to carry you."},
	{"id": "wolf", "name": "Wolf", "colour": Color(0.62, 0.7, 0.85), "keep": 2.4, "run": 9.0, "flies": false, "small": 0.8, "ride_size": 1.5, "saddle": Vector2(0.85, -0.02),
		"reach": 0.9, "damage": 24.0, "wait": 1.1,
		"how": "A grey wolf that decided you're its pack.", "fights": "hard bites, and a howl that slows every monster near it", "does": "Sits by you when you stop. Jumps far with you on its back."},
	{"id": "owl", "name": "Owl", "colour": Color(0.9, 0.72, 0.42), "keep": 2.2, "run": 9.0, "flies": true, "small": 1.0, "ride_size": 3.6, "saddle": Vector2(0.50, -0.12),
		"reach": 0.6, "damage": 15.0, "wait": 1.2,
		"how": "Sees everything. Says nothing. Judges a little.", "fights": "swoops down on them, claws first", "does": "Always on the wing. Grows to carry you, and flies."},
	{"id": "golem", "name": "Baby Golem", "colour": Color(0.5, 0.92, 1.0), "keep": 2.2, "run": 7.5, "flies": false, "small": 1.0, "ride_size": 2.3, "saddle": Vector2(0.96, -0.03),
		"reach": 1.6, "damage": 26.0, "wait": 2.0,
		"how": "A few mossy stones that decided to be somebody.", "fights": "slams the ground: stuns everything round it", "does": "Has a plant on its head. You ride on its shoulders."},
]

var main: Node
var current := ""
var pet: Pet


func _init(owner_main: Node) -> void:
	name = "Pets"
	main = owner_main
	main.planets.arrived.connect(func(_planet: String) -> void:
		if is_instance_valid(pet):
			pet.come_to_you())


static func info(id: String) -> Dictionary:
	for entry in LIST:
		if entry["id"] == id:
			return entry
	return {}


## Calls one out, or "" to send yours home.
func choose(id: String) -> void:
	if not id.is_empty() and (info(id).is_empty() or not PetLook.exists(id)):
		id = ""
	if id == current and (id.is_empty() or is_instance_valid(pet)):
		return
	if is_instance_valid(pet):
		if pet.rider:
			pet.rider.get_off()
		pet.leave()
	pet = null
	current = id
	if not id.is_empty():
		pet = Pet.new(self, info(id))
		add_child(pet)
		pet.come_to_you()
	changed.emit()


## The pet if you're looking right at it from near enough to touch.
func looked_at(from: Vector3, way: Vector3, reach := 3.2) -> Pet:
	if not is_instance_valid(pet) or not pet.visible or pet.busy():
		return null
	var to := pet.centre() - from
	var along := to.dot(way)
	if along < 0.0 or along > reach + pet.size() or (to - way * along).length() > pet.size() * 0.75:
		return null
	return pet


func _physics_process(delta: float) -> void:
	if not is_instance_valid(pet):
		return
	pet.visible = not main.planets.travelling and not pet.riding()
	if main.planets.travelling or main.foes.frozen or pet.rider:  # a game's running: it sleeps, and costs nothing
		return
	pet.live(delta)
