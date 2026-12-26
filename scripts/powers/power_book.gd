class_name PowerBook
extends RefCounted
## Every power and its forms: names, colours, what the buttons do, and how it
## works. Data only; `Powers` and `PowerForms` do the work.
##
## A form's id is unique. The first form of a power has the power's own id.
## A form takes its power's colour and moves unless it gives its own.
## `costume`: the Outfit you wear while it's picked.
## Where the ideas come from: docs/powers.md.

const GROUPS := ["Hero", "Bending", "Magic", "Otherworld"]

const LIST: Array[Dictionary] = [
	{"id": "web", "name": "Web Slinger", "group": "Hero", "colour": Color(0.92, 0.95, 1.0), "costume": "web",
		"how": "Lines shot from the wrist, and hands that cling to walls.",
		"move": "Jump at a wall and hold {move_forward} to crawl up it",
		"forms": [
			{"id": "web", "name": "Swing", "lmb": "hold to swing", "rmb": "zip there / pull a thing to you"},
			{"id": "web_trap", "name": "Traps", "lmb": "web shot: sticks a monster to the spot", "rmb": "web grabber: drags everything to one point"},
			{"id": "web_volt", "name": "Volt", "colour": Color(1.0, 0.85, 0.2), "lmb": "leap in with an electric punch", "rmb": "camouflage: monsters lose you until you strike"},
		]},
	{"id": "suit", "name": "Flight Suit", "group": "Hero", "colour": Color(0.45, 0.85, 1.0), "costume": "suit",
		"how": "A reactor in the chest feeds the boots, the palms and everything else.",
		"move": "{jump} in the air to fly: {jump} up, {crouch_toggle} or {crouch} down, {sprint} fast",
		"forms": [
			{"id": "suit", "name": "Flight", "lmb": "energy blast", "rmb": "hold for a beam"},
			{"id": "suit_heavy", "name": "Heavy Armour", "colour": Color(1.0, 0.45, 0.3), "lmb": "six homing missiles", "rmb": "ground slam", "move": "You take half damage. {jump} in the air to fly"},
			{"id": "suit_nano", "name": "Nano", "colour": Color(0.55, 1.0, 0.95), "lmb": "chest beam: goes through everything in line", "rmb": "energy shield for 4 seconds"},
		]},
	{"id": "speed", "name": "Super Speed", "group": "Hero", "colour": Color(1.0, 0.85, 0.25), "costume": "speed",
		"how": "So fast that water holds you, the world looks slow and walls are mostly gaps.",
		"move": "{sprint} to run flat out, even over water",
		"forms": [
			{"id": "speed", "name": "Runner", "lmb": "dash", "rmb": "slow time on / off"},
			{"id": "speed_bolt", "name": "Lightning Runner", "colour": Color(1.0, 0.7, 0.15), "lmb": "throw the lightning you've built up (more at a run)", "rmb": "spin your arms: a tornado"},
			{"id": "speed_phase", "name": "Phase", "colour": Color(1.0, 0.5, 0.35), "lmb": "vibrate through what's in front of you", "rmb": "leave an afterimage for monsters to chase"},
		]},
	{"id": "ring", "name": "Light Ring", "group": "Hero", "colour": Color(0.35, 1.0, 0.55), "costume": "jade",
		"how": "A ring that makes whatever you can picture, out of green light.",
		"move": "{jump} in the air to fly: {jump} up, {crouch_toggle} or {crouch} down, {sprint} fast",
		"forms": [
			{"id": "ring", "name": "Fist", "lmb": "a giant fist goes where you look", "rmb": "a shell of light for 4 seconds"},
			{"id": "ring_build", "name": "Builder", "colour": Color(0.55, 1.0, 0.45), "lmb": "a hammer comes down where you look", "rmb": "a cage: holds everything in it"},
			{"id": "ring_arms", "name": "Armoury", "colour": Color(0.3, 0.95, 0.75), "lmb": "two cannons at your shoulders", "rmb": "eight swords that find their own way"},
		]},
	{"id": "sorcerer", "name": "Sorcerer", "group": "Hero", "colour": Color(1.0, 0.62, 0.15), "costume": "sorcerer",
		"how": "Circles of gold, drawn in the air: to throw, to hide behind, to step through.",
		"move": "{jump} in the air: the cloak lifts you. Hold it to float down",
		"forms": [
			{"id": "sorcerer", "name": "Circles", "lmb": "throw a spinning circle", "rmb": "a circle on each hand for 4 seconds: shots go back"},
			{"id": "sorcerer_portal", "name": "Portals", "colour": Color(1.0, 0.75, 0.3), "lmb": "punch through a portal: it comes out by the monster", "rmb": "step through one to where you look"},
			{"id": "sorcerer_bind", "name": "Bindings", "colour": Color(1.0, 0.45, 0.2), "lmb": "a whip of light", "rmb": "bands of light hold every monster there"},
		]},
	{"id": "fire", "name": "Fire", "group": "Bending", "colour": Color(1.0, 0.45, 0.12),
		"how": "The breath feeds it. Calm it and it turns blue, split it and it's lightning.",
		"move": "{jump} in the air: rocket jump",
		"forms": [
			{"id": "fire", "name": "Fire", "lmb": "fireball", "rmb": "hold for a flame jet"},
			{"id": "fire_blue", "name": "Blue Fire", "colour": Color(0.25, 0.6, 1.0), "lmb": "quick fire daggers", "rmb": "hold for a hotter, longer jet"},
			{"id": "fire_burst", "name": "Combustion", "colour": Color(1.0, 0.65, 0.3), "lmb": "a ray that blows up where it lands", "rmb": "dragon's breath: a wide wall of fire"},
			{"id": "fire_volt", "name": "Cold Fire", "colour": Color(0.6, 0.85, 1.0), "lmb": "split the energy, then one big bolt", "rmb": "redirect: for 3 seconds shots fly back where you look"},
		]},
	{"id": "water", "name": "Water", "group": "Bending", "colour": Color(0.3, 0.65, 1.0),
		"how": "Push and pull. The same water is a whip, a blade of ice or a cure.",
		"move": "Swim three times as fast",
		"forms": [
			{"id": "water", "name": "Water", "lmb": "water blast", "rmb": "freeze water or a monster"},
			{"id": "water_ice", "name": "Ice", "colour": Color(0.7, 0.92, 1.0), "lmb": "three ice spears", "rmb": "freeze everything round you"},
			{"id": "water_heal", "name": "Healing", "colour": Color(0.4, 0.95, 0.9), "lmb": "heal, and keep healing for 8 seconds", "rmb": "a ring of water whips"},
			{"id": "water_puppet", "name": "Puppet", "colour": Color(0.75, 0.15, 0.3), "lmb": "hold to move a monster by its own water, let go to throw", "rmb": "every monster near you stops dead"},
		]},
	{"id": "earth", "name": "Earth", "group": "Bending", "colour": Color(0.6, 0.48, 0.34),
		"how": "Stand firm and move what's under you. Metal is earth too, and so is lava.",
		"move": "Land from high up and the ground knocks everything back",
		"forms": [
			{"id": "earth", "name": "Stone", "lmb": "throw a rock", "rmb": "stone wall (look at your feet: a pillar lifts you)"},
			{"id": "earth_sand", "name": "Sand", "colour": Color(0.9, 0.78, 0.5), "lmb": "sand in their eyes: stuns a wide cone", "rmb": "sandstorm"},
			{"id": "earth_metal", "name": "Metal", "colour": Color(0.72, 0.76, 0.82), "lmb": "three metal shards", "rmb": "metal armour: a third of the damage for 12 seconds"},
			{"id": "earth_lava", "name": "Lava", "colour": Color(1.0, 0.35, 0.08), "lmb": "spinning lava disc", "rmb": "melt the ground into a pool"},
		]},
	{"id": "air", "name": "Air", "group": "Bending", "colour": Color(0.8, 0.95, 0.92),
		"how": "Go round, never through. Let go of everything and you float.",
		"move": "{jump} in the air: jump again. Hold it to float down",
		"forms": [
			{"id": "air", "name": "Wind", "lmb": "gust", "rmb": "whirlwind"},
			{"id": "air_dome", "name": "Dome", "colour": Color(0.7, 0.9, 1.0), "lmb": "air cannon", "rmb": "air shield for 4 seconds, and it throws them back"},
			{"id": "air_free", "name": "Weightless", "colour": Color(0.95, 0.95, 1.0), "lmb": "air blade: cuts everything in line", "rmb": "take the air from round a monster", "move": "{jump} in the air to fly: {jump} up, {crouch_toggle} or {crouch} down, {sprint} fast"},
		]},
	{"id": "master", "name": "Four Elements", "group": "Bending", "colour": Color(0.85, 0.95, 1.0),
		"how": "All four at once, with every lifetime you've had behind them.",
		"move": "{jump} in the air to fly: {jump} up, {crouch_toggle} or {crouch} down, {sprint} fast",
		"forms": [
			{"id": "master", "name": "In turn", "lmb": "fire, ice, rock and air, one after the other", "rmb": "a ring of all four round you"},
			{"id": "master_full", "name": "Awakened", "colour": Color(0.6, 0.95, 1.0), "lmb": "all four at once", "rmb": "elemental storm where you look"},
		]},
	{"id": "blink", "name": "Teleport", "group": "Magic", "colour": Color(0.7, 0.4, 1.0),
		"how": "Skip the space in between, or fold it and leave the door open.",
		"move": "",
		"forms": [
			{"id": "blink", "name": "Blink", "lmb": "teleport where you look", "rmb": "swap back to where you were"},
			{"id": "blink_gate", "name": "Gates", "colour": Color(0.4, 0.75, 1.0), "lmb": "open a gate, then a second: walk between them", "rmb": "close them"},
			{"id": "blink_swap", "name": "Swap", "colour": Color(0.95, 0.45, 0.95), "lmb": "swap places with a monster or a loose thing", "rmb": "appear behind a monster and hit it"},
			{"id": "blink_world", "name": "Worlds", "colour": Color(0.35, 0.7, 1.0), "lmb": "go to the island, or home to the moon", "rmb": "the same, indoors: the Guild, or your room"},
		]},
	{"id": "gravity", "name": "Gravity", "group": "Magic", "colour": Color(0.5, 0.3, 0.9),
		"how": "Decide which way is down, and for whom.",
		"move": "You fall slowly",
		"forms": [
			{"id": "gravity", "name": "Lift", "lmb": "hold to lift, let go to throw", "rmb": "lift everything there, then slam it"},
			{"id": "gravity_hole", "name": "Black Hole", "colour": Color(0.35, 0.1, 0.6), "lmb": "throw a black hole", "rmb": "crush everything there flat"},
			{"id": "gravity_push", "name": "Push and Pull", "colour": Color(0.75, 0.6, 1.0), "lmb": "push everything away", "rmb": "pull everything to you"},
		]},
	{"id": "storm", "name": "Lightning", "group": "Magic", "colour": Color(0.65, 0.8, 1.0),
		"how": "It wants the ground. You choose what's in the way.",
		"move": "",
		"forms": [
			{"id": "storm", "name": "Lightning", "lmb": "chain lightning", "rmb": "call down a strike"},
			{"id": "storm_black", "name": "Black Lightning", "colour": Color(0.55, 0.2, 0.75), "lmb": "one heavy black bolt", "rmb": "a thundercloud that keeps striking"},
		]},
	{"id": "light", "name": "Holy Light", "group": "Magic", "colour": Color(1.0, 0.95, 0.6),
		"how": "It mends, it guards, and through a lens it burns.",
		"move": "",
		"forms": [
			{"id": "light", "name": "Holy Light", "lmb": "heal, and stun monsters near you", "rmb": "appraise what you look at"},
			{"id": "light_sun", "name": "Sun Lens", "colour": Color(1.0, 0.8, 0.3), "lmb": "sunlight through a drop of water (weak at night)", "rmb": "a ray for every monster in sight, up to 8"},
			{"id": "light_bless", "name": "Blessing", "colour": Color(1.0, 0.9, 0.8), "lmb": "for 12 seconds you hit half as hard again and move faster", "rmb": "barrier for 5 seconds"},
		]},
	{"id": "time", "name": "Time", "group": "Magic", "colour": Color(0.55, 0.9, 0.75),
		"how": "Top-tier magic: only the caster moves.",
		"move": "",
		"forms": [
			{"id": "time", "name": "Stop", "lmb": "monsters and their shots stop for 4 seconds", "rmb": "go back to where you were 4 seconds ago, health too"},
			{"id": "time_haste", "name": "Haste", "colour": Color(0.75, 1.0, 0.6), "lmb": "you're twice as fast for 10 seconds", "rmb": "a field where monsters crawl"},
		]},
	{"id": "nova", "name": "Grand Explosion", "group": "Magic", "colour": Color(1.0, 0.25, 0.4),
		"how": "The strongest tiers need a chant, and everyone sees it coming.",
		"move": "",
		"forms": [
			{"id": "nova", "name": "Explosion", "lmb": "chant, then one huge explosion", "rmb": "meteor shower"},
			{"id": "nova_star", "name": "Fallen Star", "colour": Color(0.6, 0.8, 1.0), "lmb": "chant, then a pillar of light from the sky", "rmb": "heart grasp: one monster, enormous damage"},
			{"id": "nova_cut", "name": "Space Cut", "colour": Color(0.9, 0.9, 1.0), "lmb": "cut the air itself: hits everything in line", "rmb": "three cuts at once"},
		]},
	{"id": "summon", "name": "Familiar", "group": "Otherworld", "colour": Color(0.5, 1.0, 0.75),
		"how": "A contract with a spirit. It keeps its side.",
		"move": "It fights beside you, whatever power you use",
		"forms": [
			{"id": "summon", "name": "Spirit Fox", "lmb": "summon it / send it to attack", "rmb": "send it home"},
			{"id": "summon_ember", "name": "Ember Fox", "colour": Color(1.0, 0.55, 0.25), "lmb": "summon it: its shots set fire to things", "rmb": "send it home"},
			{"id": "summon_frost", "name": "Frost Fox", "colour": Color(0.6, 0.85, 1.0), "lmb": "summon it: its shots slow monsters down", "rmb": "send it home"},
			{"id": "summon_guard", "name": "Guardian Fox", "colour": Color(1.0, 0.9, 0.5), "lmb": "summon it: it heals you and takes a third of the damage", "rmb": "send it home"},
		]},
	{"id": "shadow", "name": "Shadow Army", "group": "Otherworld", "colour": Color(0.45, 0.35, 0.95),
		"how": "Beat a monster and its shadow is yours to call up. Five at most.",
		"move": "Shadows fight beside you, whatever power you use",
		"forms": [
			{"id": "shadow", "name": "Arise", "lmb": "raise the monsters that fell near you", "rmb": "swap places with a shadow"},
			{"id": "shadow_lord", "name": "Domain", "colour": Color(0.3, 0.2, 0.75), "lmb": "your ground for 12 seconds: shadows hit twice as hard, monsters crawl", "rmb": "an unseen hand lifts a group and drops it"},
		]},
	{"id": "shield", "name": "Shield", "group": "Otherworld", "colour": Color(0.4, 0.95, 0.6),
		"how": "It can't attack, until it's angry.",
		"move": "Monsters do a quarter of the damage while it's picked",
		"forms": [
			{"id": "shield", "name": "Guardian", "lmb": "a shield hangs in the air where you look (stand on it too)", "rmb": "shield prison: locks a monster in"},
			{"id": "shield_wrath", "name": "Wrath", "colour": Color(0.75, 0.1, 0.12), "lmb": "dark fire bursts out of you", "rmb": "prison full of spikes"},
		]},
	{"id": "devour", "name": "Devourer", "group": "Otherworld", "colour": Color(0.35, 0.75, 1.0),
		"how": "Eat a monster and keep what it could do. Weaken it below a third first; slimes go down whole.",
		"move": "",
		"forms": [
			{"id": "devour", "name": "Devour", "lmb": "swallow a weak monster in front of you (heals you)", "rmb": "use what you ate last"},
		]},
]

## The big move of each power, for all its forms (BigMoves). wait: seconds
## before you can do it again. cast: how your body does it (HeroMoves).
const BIG := {
	"web": {"name": "Cocoon", "text": "reel every monster there into one bundle and hang it up", "wait": 22.0, "cast": "pull"},
	"suit": {"name": "Orbital Beam", "text": "a beam from orbit follows where you look", "wait": 30.0, "cast": "star"},
	"speed": {"name": "Lap of Honour", "text": "hit every monster near you before the first one falls", "wait": 20.0, "cast": "burst"},
	"ring": {"name": "Night Train", "text": "a train of green light runs right through them", "wait": 24.0, "cast": "push"},
	"sorcerer": {"name": "Eightfold Circle", "text": "eight circles open round the spot and burn inwards", "wait": 32.0, "cast": "raise"},
	"fire": {"name": "Fire Dragon", "text": "a dragon that hunts monsters down", "wait": 30.0, "cast": "push"},
	"water": {"name": "Great Wave", "text": "a wave that carries everything away", "wait": 22.0, "cast": "push"},
	"earth": {"name": "Stone Giant", "text": "a giant climbs out of the ground and fights for you", "wait": 40.0, "cast": "heave"},
	"air": {"name": "Eye of the Storm", "text": "a cyclone round you: shots can't get in", "wait": 30.0, "cast": "raise"},
	"master": {"name": "Convergence", "text": "all four elements wound together, then let go", "wait": 35.0, "cast": "raise"},
	"blink": {"name": "Long Drop", "text": "a gate under every monster there, and one high above", "wait": 24.0, "cast": "slam"},
	"gravity": {"name": "Little Moon", "text": "the ground wraps round them, and comes down", "wait": 32.0, "cast": "raise"},
	"storm": {"name": "Thunder Rings", "text": "lightning walks outwards from you, three rings of it", "wait": 26.0, "cast": "raise"},
	"light": {"name": "Sanctuary", "text": "holy ground: heals you, throws monsters and their shots out", "wait": 35.0, "cast": "mend"},
	"time": {"name": "Weakest Hour", "text": "wind the monsters you see back to a quarter of their health", "wait": 40.0, "cast": "pull"},
	"nova": {"name": "Dying Star", "text": "a star falls in on itself where you look", "wait": 50.0, "cast": "raise"},
	"summon": {"name": "Great Fox", "text": "your fox grows huge for 12 seconds", "wait": 35.0, "cast": "raise"},
	"shadow": {"name": "Legion", "text": "eight shadows, a king among them, for 14 seconds", "wait": 40.0, "cast": "raise"},
	"shield": {"name": "Payback", "text": "nothing gets through for 6 seconds, then they get it all back", "wait": 30.0, "cast": "guard"},
	"devour": {"name": "Maw", "text": "a mouth in the ground swallows what's below half health", "wait": 30.0, "cast": "slam"},
}

## How your body casts each form, LMB then RMB (HeroMoves). "" for none.
const CASTS := {
	"web": ["", ""], "web_trap": ["flick", "pull"], "web_volt": ["jab", "guard"],
	"suit": ["palm", "aim"], "suit_heavy": ["guard", "slam"], "suit_nano": ["burst", "guard"],
	"speed": ["", "burst"], "speed_bolt": ["hurl", "raise"], "speed_phase": ["palm", "burst"],
	"ring": ["jab", "guard"], "ring_build": ["slam", "pull"], "ring_arms": ["palm", "raise"],
	"sorcerer": ["hurl", "guard"], "sorcerer_portal": ["jab", "cut"], "sorcerer_bind": ["cut", "pull"],
	"fire": ["jab", "aim"], "fire_blue": ["jab", "aim"], "fire_burst": ["push", "burst"], "fire_volt": ["split", "pull"],
	"water": ["push", "palm"], "water_ice": ["hurl", "burst"], "water_heal": ["mend", "cut"], "water_puppet": ["", "raise"],
	"earth": ["hurl", "heave"], "earth_sand": ["cut", "raise"], "earth_metal": ["hurl", "guard"], "earth_lava": ["cut", "slam"],
	"air": ["push", "raise"], "air_dome": ["push", "burst"], "air_free": ["cut", "pull"],
	"master": ["palm", "burst"], "master_full": ["push", "raise"],
	"blink": ["flick", "pull"], "blink_gate": ["cut", "pull"], "blink_swap": ["pull", "jab"], "blink_world": ["cut", "raise"],
	"gravity": ["", "raise"], "gravity_hole": ["push", "slam"], "gravity_push": ["burst", "pull"],
	"storm": ["palm", "raise"], "storm_black": ["hurl", "raise"],
	"light": ["mend", "flick"], "light_sun": ["palm", "raise"], "light_bless": ["raise", "guard"],
	"time": ["burst", "pull"], "time_haste": ["mend", "push"],
	"nova": ["chant", "raise"], "nova_star": ["star", "pull"], "nova_cut": ["cut", "cut"],
	"summon": ["palm", "pull"], "summon_ember": ["palm", "pull"], "summon_frost": ["palm", "pull"], "summon_guard": ["palm", "pull"],
	"shadow": ["raise", "pull"], "shadow_lord": ["slam", "raise"],
	"shield": ["palm", "pull"], "shield_wrath": ["burst", "pull"], "devour": ["pull", "push"],
}


static func info(id: String) -> Dictionary:
	for power in LIST:
		if power["id"] == id:
			return power
	return {}


## One form with everything filled in: id, name, title, colour, lmb, rmb, move.
static func form(id: String, index: int) -> Dictionary:
	var power := info(id)
	if power.is_empty():
		return {}
	var forms: Array = power["forms"]
	var out: Dictionary = (forms[clampi(index, 0, forms.size() - 1)] as Dictionary).duplicate()
	out["title"] = power["name"] if forms.size() == 1 else "%s: %s" % [power["name"], out["name"]]
	for key: String in ["colour", "move"]:
		if not out.has(key):
			out[key] = power[key]
	return out
