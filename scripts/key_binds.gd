class_name KeyBinds
extends RefCounted
## Every keyboard and mouse control: what it starts as, what you changed it to
## (Settings, Keys), and what to call it on screen. Each control has two slots.
## A code is a physical key (positive), a mouse button (negative) or 0 for none.
## The wheel always picks a slot, Esc always opens the menu, and a controller's
## buttons are set in main.gd.
##
## Text that names a control says {interact}, {jump} and so on, and gets the
## real name from fill(). {use_held+} names both slots, {move} the four walking
## keys, {slots} the nine hotbar keys.

const LMB := -MOUSE_BUTTON_LEFT
const RMB := -MOUSE_BUTTON_RIGHT
const MMB := -MOUSE_BUTTON_MIDDLE

## Where a control works. Two may share a key only if they never work at once:
## C is the camera in the car and crouch on foot.
const EVERYWHERE := ["foot", "power", "car"]
const ON_FOOT := ["foot", "power"]

## [title, [[action, label, first slot, second slot, where it works], ...]]
const GROUPS := [
	["Moving", [
		["move_forward", "Forward (car: drive)", KEY_W, KEY_UP, EVERYWHERE],
		["move_back", "Back (car: brake, reverse)", KEY_S, KEY_DOWN, EVERYWHERE],
		["move_left", "Left", KEY_A, KEY_LEFT, EVERYWHERE],
		["move_right", "Right", KEY_D, KEY_RIGHT, EVERYWHERE],
		["jump", "Jump, climb, fly (car: handbrake)", KEY_SPACE, 0, EVERYWHERE],
		["sprint", "Sprint", KEY_SHIFT, 0, ON_FOOT],
		["crouch", "Crouch (hold)", KEY_CTRL, 0, ON_FOOT],
		["crouch_toggle", "Crouch, crawl, stand", KEY_C, 0, ON_FOOT],
		["lean", "Lean (hold, with left or right)", KEY_ALT, 0, ON_FOOT],
		["view_toggle", "First / third person", KEY_V, 0, ON_FOOT],
		["zoom", "Zoom", MMB, KEY_Y, ON_FOOT],
	]],
	["Hands and backpack", [
		["interact", "Use, talk, pocket (hold: carry)", KEY_E, 0, EVERYWHERE],
		["throw", "Use what's selected, throw", LMB, 0, ON_FOOT],
		["use_held", "Use what you carry", RMB, KEY_U, ON_FOOT],
		["inventory", "Backpack", KEY_TAB, KEY_I, ON_FOOT],
		["drop_item", "Drop", KEY_Q, 0, ON_FOOT],
		["pocket", "Pocket what you carry", KEY_G, 0, ON_FOOT],
		["flashlight", "Flashlight (building: material)", KEY_F, 0, EVERYWHERE],
		["remove_game", "Remove a game from the room", KEY_X, 0, ON_FOOT],
		["sleep", "Sleep (on the bed)", KEY_Z, 0, ON_FOOT],
		["tidy_up", "Tidy up", KEY_H, 0, ON_FOOT],
	]],
	["Building", [
		["build_mode", "Build mode", KEY_B, 0, ON_FOOT],
		["place", "Place", KEY_T, 0, ["foot"]],
		["rotate_item", "Rotate (powers: next form)", KEY_R, 0, ON_FOOT],
	]],
	["Powers and pets", [
		["powers", "Powers", KEY_O, 0, ON_FOOT],
		["power_big", "Big move", KEY_T, 0, ["power"]],
		["pets", "Pets", KEY_COMMA, 0, ON_FOOT],
		["synvy", "Synvy (twice: on your back)", KEY_PERIOD, 0, ON_FOOT],
		["world_jump", "Cross to the island, or home", KEY_L, 0, ON_FOOT],
	]],
	["Windows", [
		["menu", "Menu", KEY_ESCAPE, 0, EVERYWHERE],
		["map", "Map", KEY_M, 0, EVERYWHERE],
		["phone", "Phone", KEY_K, 0, EVERYWHERE],
		["journal", "Journal", KEY_J, 0, ON_FOOT],
		["planner", "Planner", KEY_N, 0, ON_FOOT],
		["photo_mode", "Photo mode", KEY_P, 0, ON_FOOT],
	]],
	["Car", [
		["car_camera", "Camera", KEY_C, 0, ["car"]],
		["car_headlights", "Headlights", KEY_L, 0, ["car"]],
		["car_radio", "Radio", KEY_R, 0, ["car"]],
	]],
	["Hotbar", [
		["hotbar_prev", "Previous slot (or the wheel)", KEY_BRACKETLEFT, 0, ON_FOOT],
		["hotbar_next", "Next slot (or the wheel)", KEY_BRACKETRIGHT, 0, ON_FOOT],
		["hotbar_1", "Slot 1", KEY_1, 0, ON_FOOT],
		["hotbar_2", "Slot 2", KEY_2, 0, ON_FOOT],
		["hotbar_3", "Slot 3", KEY_3, 0, ON_FOOT],
		["hotbar_4", "Slot 4", KEY_4, 0, ON_FOOT],
		["hotbar_5", "Slot 5", KEY_5, 0, ON_FOOT],
		["hotbar_6", "Slot 6", KEY_6, 0, ON_FOOT],
		["hotbar_7", "Slot 7", KEY_7, 0, ON_FOOT],
		["hotbar_8", "Slot 8", KEY_8, 0, ON_FOOT],
		["hotbar_9", "Slot 9", KEY_9, 0, ON_FOOT],
	]],
]

## Prompts all over the game say "[E]  Open": which control each letter means.
const LETTERS := {
	"E": "interact", "LMB": "throw", "RMB": "use_held", "Tab": "inventory", "Z": "sleep", "R": "rotate_item",
	"Q": "drop_item", "T": "place", "G": "pocket", "F": "flashlight", "M": "map", "C": "crouch_toggle",
	"Space": "jump", "X": "remove_game", "H": "tidy_up", "B": "build_mode", "K": "phone", "O": "powers",
	"J": "journal", "N": "planner", "P": "photo_mode", "A": "move_left", "D": "move_right",
}
const SHORT_NAMES := {
	KEY_ESCAPE: "Esc", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/",
	KEY_BACKSLASH: "\\", KEY_SEMICOLON: ";", KEY_APOSTROPHE: "'", KEY_MINUS: "-", KEY_EQUAL: "=", KEY_QUOTELEFT: "`",
	KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn", KEY_INSERT: "Ins", KEY_DELETE: "Del", KEY_CAPSLOCK: "Caps",
}
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "Middle mouse",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5",
}

## Only what you changed: action -> [first slot, second slot].
static var custom := {}


## Did the last assign() change nothing because it couldn't be done?
static var refused := false
static var _rows := _index()  # action -> its row in GROUPS


static func _index() -> Dictionary:
	var out := {}
	for group: Array in GROUPS:
		for row: Array in group[1]:
			out[row[0]] = row
	return out


static func actions() -> Array:
	return _rows.keys()


static func _row(action: String) -> Array:
	return _rows.get(action, [])


static func label_of(action: String) -> String:
	return str(_row(action)[1])


static func defaults(action: String) -> Array:
	var row := _row(action)
	return [int(row[2]), int(row[3])]


## The two codes a control has now.
static func codes(action: String) -> Array:
	return custom[action] if custom.has(action) else defaults(action)


## Can a control be on this key or button? Not Esc (that's the menu), the
## wheel, or the Windows key.
static func allowed(code: int) -> bool:
	if code < 0:
		return MOUSE_NAMES.has(-code)
	return code > 0 and not code in [KEY_ESCAPE, KEY_META, KEY_UNKNOWN] and not OS.get_keycode_string(code as Key).is_empty()


## The code for what was just pressed; 0 if it can't be used.
static func code_of(event: InputEvent) -> int:
	var code := 0
	if event is InputEventKey:
		var key := event as InputEventKey
		code = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	elif event is InputEventMouseButton:
		code = -(event as InputEventMouseButton).button_index
	return code if allowed(code) else 0


## The other controls that would answer to `code` along with this one.
static func clashes(action: String, code: int) -> Array[String]:
	var out: Array[String] = []
	if code == 0:
		return out
	var here: Array = _row(action)[4]
	for other: String in actions():
		if other != action and codes(other).has(code) \
				and (_row(other)[4] as Array).any(func(where: String) -> bool: return here.has(where)):
			out.append(other)
	return out


## Puts a control on a new key. A control that already had that key gets this
## one's old key in exchange. Returns what happened, to show; "" when there's
## nothing to add. Nothing changes if it can't be done (see `refused`).
static func assign(action: String, slot: int, code: int) -> String:
	refused = true
	if action == "menu" and slot == 0:
		return "Esc always opens the menu. You can add a second key."
	if not allowed(code):
		return "That one can't be used."
	var mine := codes(action).duplicate()
	if mine[slot] == code:
		refused = false
		return ""
	var before := custom.duplicate(true)
	if mine[1 - slot] == code:  # it's in the other slot: they change places
		mine[1 - slot] = mine[slot]
		mine[slot] = code
		_store(action, mine)
		refused = false
		return ""
	var old: int = mine[slot]
	var others := clashes(action, code)
	mine[slot] = code
	_store(action, mine)
	for other in others:
		var theirs := codes(other).duplicate()
		var at := theirs.find(code)
		theirs[at] = 0
		_store(other, theirs)
		if old != 0 and allowed(old) and clashes(other, old).is_empty():
			theirs[at] = old
		elif theirs[1 - at] == 0:
			custom = before
			return "%s is \"%s\". Give that another key first." % [name_of_code(code), label_of(other)]
		if theirs[0] == 0:
			theirs.reverse()
		_store(other, theirs)
	refused = false
	if others.is_empty():
		return ""
	var said: Array[String] = []
	for other in others:
		said.append("\"%s\" is on %s now" % [label_of(other), name_of(other, true)])
	return ", ".join(said) + "."


## Empties the second slot.
static func clear_second(action: String) -> void:
	_store(action, [codes(action)[0], 0])


static func reset_all() -> void:
	custom = {}


static func _store(action: String, now: Array) -> void:
	if now == defaults(action):
		custom.erase(action)
	else:
		custom[action] = now


## Reads what settings.json has; anything that makes no sense is left at its default.
static func read(saved: Variant) -> void:
	custom = {}
	if not saved is Dictionary:
		return
	for action: String in actions():
		var pair: Variant = (saved as Dictionary).get(action)
		if not pair is Array or (pair as Array).size() != 2:
			continue
		var now := []
		for value: Variant in pair:
			var code := int(value) if value is float or value is int else 0
			now.append(code if allowed(code) else 0)
		if action == "menu":
			now[0] = KEY_ESCAPE
		if now[0] == 0:
			now.reverse()
		if now[0] != 0:
			_store(action, now)


## Puts the keys and mouse buttons into Godot's input map. Controller buttons stay.
static func apply() -> void:
	for action: String in actions():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for event in InputMap.action_get_events(action):
			if event is InputEventKey or event is InputEventMouseButton:
				InputMap.action_erase_event(action, event)
		for code: int in codes(action):
			if code > 0:
				var key := InputEventKey.new()
				key.physical_keycode = code as Key
				InputMap.action_add_event(action, key)
			elif code < 0:
				var button := InputEventMouseButton.new()
				button.button_index = -code as MouseButton
				InputMap.action_add_event(action, button)


## Is a control's key or mouse button down? (Input.is_action_pressed counts the controller too.)
static func held(action: String) -> bool:
	for code: int in codes(action):
		if code > 0 and Input.is_physical_key_pressed(code as Key) or code < 0 and Input.is_mouse_button_pressed(-code as MouseButton):
			return true
	return false


# ---------------------------------------------------------------- names

static func name_of_code(code: int) -> String:
	if code == 0:
		return ""
	if code < 0:
		return str(MOUSE_NAMES.get(-code, "Mouse %d" % -code))
	var key := code as Key
	if SHORT_NAMES.has(key):
		return SHORT_NAMES[key]
	if DisplayServer.get_name() == "Windows":
		var printed := DisplayServer.keyboard_get_keycode_from_physical(key)  # what's printed on it, on your layout
		if printed != KEY_NONE:
			key = printed
	return str(SHORT_NAMES.get(key, OS.get_keycode_string(key).replace("Kp ", "Num ")))


static func name_of(action: String, both := false) -> String:
	var now := codes(action)
	if both and now[1] != 0:
		return "%s / %s" % [name_of_code(now[0]), name_of_code(now[1])]
	return name_of_code(now[0])


## The name for one {token}; "" if it isn't one.
static func token(word: String) -> String:
	if word == "move":
		return _together(["move_forward", "move_left", "move_back", "move_right"], "")
	if word == "slots":
		var names: Array[String] = []
		for i in 9:
			names.append(name_of("hotbar_%d" % (i + 1)))
		return "1-9" if "".join(names) == "123456789" else " ".join(names)
	var both := word.ends_with("+")
	var action := word.trim_suffix("+")
	return "" if _row(action).is_empty() else name_of(action, both)


## WASD, or Up / Left / Down / Right when they aren't single letters.
static func _together(list: Array, between: String) -> String:
	var names: Array[String] = []
	for action: String in list:
		names.append(name_of(action))
	return between.join(names) if names.all(func(n: String) -> bool: return n.length() == 1) else " / ".join(names)


## `text` with your keys in it. `namer` gives a control's name (Glyphs passes the controller's).
static func fill(text: String, namer := Callable()) -> String:
	var out := ""
	var i := 0
	while i < text.length():
		var open := text.find("{", i)
		var close := text.find("}", open) if open >= 0 else -1
		if close < 0:
			break
		var word := text.substr(open + 1, close - open - 1)
		var name := token(word)
		if not name.is_empty() and namer.is_valid():
			var other := str(namer.call(word.trim_suffix("+")))
			name = other if not other.is_empty() else name
		if name.is_empty():
			out += text.substr(i, open + 1 - i)
			i = open + 1
		else:
			out += text.substr(i, open - i) + name
			i = close + 1
	return out + text.substr(i)


## A label or button whose text names keys: filled in now, and again whenever
## the keys or the controller change (main.refresh_key_names).
static func label(node: Control, text: String) -> void:
	node.set_meta("key_text", text)
	node.add_to_group("key_text")
	node.set("text", Glyphs.translate(text))
