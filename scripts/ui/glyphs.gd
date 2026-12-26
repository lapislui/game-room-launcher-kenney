class_name Glyphs
extends RefCounted
## Button names in prompts. Prompts are written with the keys the game starts
## with ("[E]  Open", "[Hold E]  Pick up") or with a control's name
## ("[{car_radio}]  Radio", "{throw} to eat"). They show the keys you chose in
## Settings (KeyBinds), or with a controller in hand its buttons: Xbox letters
## (also used for generic USB pads, which SDL maps to the same layout) or
## PlayStation shapes.

const KEYBOARD := "keyboard"
const XBOX := "xbox"
const PLAYSTATION := "playstation"
const GENERIC := "generic"

const PAD := {
	XBOX: {"E": "X", "Hold E": "Hold X", "LMB": "RT", "RMB": "LT", "Tab": "Y", "Z": "Y", "R": "D-pad right",
		"Q": "D-pad down", "T": "D-pad down", "G": "D-pad left", "F": "D-pad up", "M": "View", "Esc": "Menu", "C": "B", "Space": "A",
		"X": "-", "1-9": "LB/RB", "H": "R3", "B": "B", "K": "Y", "O": "X"},
	PLAYSTATION: {"E": "Square", "Hold E": "Hold Square", "LMB": "R2", "RMB": "L2", "Tab": "Triangle", "Z": "Triangle",
		"R": "D-pad right", "Q": "D-pad down", "T": "D-pad down", "G": "D-pad left", "F": "D-pad up", "M": "Share", "Esc": "Options",
		"C": "Circle", "Space": "Cross", "X": "-", "1-9": "L1/R1", "H": "R3", "B": "Circle", "K": "Triangle", "O": "Square"},
}

## The controller's button for a control (main._add_pad_bindings), Xbox names.
const PAD_ACTIONS := {
	"interact": "X", "throw": "RT", "use_held": "LT", "place": "RT", "inventory": "Y", "sleep": "Y", "car_camera": "Y",
	"car_headlights": "LB", "car_radio": "RB", "hotbar_prev": "LB", "hotbar_next": "RB", "rotate_item": "D-pad right",
	"drop_item": "D-pad down", "power_big": "D-pad down", "pocket": "D-pad left", "flashlight": "D-pad up", "map": "View",
	"menu": "Menu", "crouch": "B", "crouch_toggle": "B", "jump": "A", "sprint": "L3", "tidy_up": "R3", "move": "L stick",
	"move_forward": "L stick up", "slots": "LB/RB",
}
const TO_PLAYSTATION := {
	"X": "Square", "Y": "Triangle", "A": "Cross", "B": "Circle", "LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2",
	"LB/RB": "L1/R1", "View": "Share", "Menu": "Options",
}

const WALK_HINTS := {
	XBOX: "L stick move   R stick look   L3 sprint   A jump / glide   B crouch / crawl (sprinting: slide)   A at a ledge climb / vault   X use / pocket   hold X carry   LB RB select   Y backpack   RT use / throw   LT use held   D-pad: up light, down drop, left pocket, right rotate   R3 tidy up   View map (then Y phone, X powers)   Menu",
	PLAYSTATION: "L stick move   R stick look   L3 sprint   Cross jump / glide   Circle crouch / crawl (sprinting: slide)   Cross at a ledge climb / vault   Square use / pocket   hold Square carry   L1 R1 select   Triangle backpack   R2 use / throw   L2 use held   D-pad: up light, down drop, left pocket, right rotate   R3 tidy up   Share map (then Triangle phone, Square powers)   Options menu",
}
const DRIVE_HINTS := {
	XBOX: "RT drive   LT brake / reverse   L stick steer   A handbrake   Y camera   LB lights   RB radio   X get out   View map   Menu",
	PLAYSTATION: "R2 drive   L2 brake / reverse   L stick steer   Cross handbrake   Triangle camera   L1 lights   R1 radio   Square get out   Share map   Options menu",
}

static var style := KEYBOARD


## The pad family from its name, as the OS reports it.
static func style_for(joy_name: String) -> String:
	var n := joy_name.to_lower()
	for word in ["playstation", "dualshock", "dualsense", "ps4", "ps5", "ps3", "sony", "wireless controller"]:
		if n.contains(word):
			return PLAYSTATION
	for word in ["xbox", "xinput", "x-box", "microsoft"]:
		if n.contains(word):
			return XBOX
	return GENERIC


static func is_pad() -> bool:
	return style != KEYBOARD


static func _table() -> Dictionary:
	return PAD[PLAYSTATION] if style == PLAYSTATION else PAD[XBOX]


## The controller's name for a control; "" if it has no button for it.
static func _pad_name(action: String) -> String:
	var button := str(PAD_ACTIONS.get(action, ""))
	return str(TO_PLAYSTATION.get(button, button)) if style == PLAYSTATION else button


## Puts the right names into a prompt: your keys, or the controller's buttons.
## Only for text as it's written, never for text that's been through here.
static func translate(text: String) -> String:
	if text.is_empty():
		return text
	var namer := _pad_name if is_pad() else Callable()
	var out := ""
	var i := 0
	while i < text.length():
		var open := text.find("[", i)
		var close := text.find("]", open) if open >= 0 else -1
		if close < 0:
			break
		out += KeyBinds.fill(text.substr(i, open - i), namer) + "[" + _key_name(text.substr(open + 1, close - open - 1), namer) + "]"
		i = close + 1
	return out + KeyBinds.fill(text.substr(i), namer)


## What goes inside the brackets: "E", "Hold E", "LMB / T", "A/D" or "{car_radio}".
static func _key_name(key: String, namer: Callable) -> String:
	if key.contains("{"):
		return KeyBinds.fill(key, namer)
	if is_pad():
		return str(_table().get(key, key))
	for between: String in [" / ", "/"]:
		if key.contains(between):
			var parts: Array[String] = []
			for part in key.split(between):
				parts.append(_key_name(part, namer))
			return between.join(parts)
	if key.begins_with("Hold "):
		return "Hold " + _key_name(key.trim_prefix("Hold "), namer)
	return KeyBinds.name_of(KeyBinds.LETTERS[key]) if KeyBinds.LETTERS.has(key) else key


static func walk_hint(keyboard_hint: String) -> String:
	if not is_pad():
		return translate(keyboard_hint)
	return WALK_HINTS[PLAYSTATION] if style == PLAYSTATION else WALK_HINTS[XBOX]


static func drive_hint(keyboard_hint: String) -> String:
	if not is_pad():
		return translate(keyboard_hint)
	return DRIVE_HINTS[PLAYSTATION] if style == PLAYSTATION else DRIVE_HINTS[XBOX]
