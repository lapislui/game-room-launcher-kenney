class_name PowerDial
extends Control
## The dial: every power round the outside, family by family, and the forms of
## the one you're pointing at on the ring inside. With `forms_only` it's just
## the forms of one power, bigger. It draws, and says what's at a spot;
## `PowerUI` handles the buttons.

const OUT := 290.0
const MIDDLE := 184.0  # powers outside this, forms inside
const HOLE := 96.0
const FORMS_OUT := 235.0
const FAMILY_GAP := 0.07  # between families, in radians
const DARK := Color(0.09, 0.08, 0.15, 0.94)

var order: Array[String] = []  # clockwise from the top
var current := ""  # the power in your hands
var current_form := 0
var power := -1  # pointed at; -1: nothing yet
var form := 0
var forms_only := false
var _starts: Array[float] = []  # where each power's slice starts
var _slice := 0.0


func _init() -> void:
	custom_minimum_size = Vector2.ONE * (OUT + 6.0) * 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slice = (TAU - FAMILY_GAP * PowerBook.GROUPS.size()) / PowerBook.LIST.size()
	var angle := FAMILY_GAP / 2.0
	for group: String in PowerBook.GROUPS:
		for entry in PowerBook.LIST:
			if entry["group"] == group:
				order.append(entry["id"])
				_starts.append(angle)
				angle += _slice
		angle += FAMILY_GAP


func id() -> String:
	return "" if power < 0 else order[power]


func forms() -> Array:
	return [] if power < 0 else PowerBook.info(id())["forms"]


## The power and form numbers at a spot, from the middle of the dial.
## x: the power, or -1. y: the form, or -1.
func at(spot: Vector2) -> Vector2i:
	var far := spot.length()
	if far < HOLE:
		return Vector2i(-1, -1)
	var angle := fposmod(atan2(spot.x, -spot.y), TAU)  # clockwise from the top
	if forms_only or far < MIDDLE:
		return Vector2i(-1, form_at(angle))
	return Vector2i(power_at(angle), -1) if far <= OUT else Vector2i(-1, -1)


## The nearest power that way (the gaps between families belong to a neighbour).
func power_at(angle: float) -> int:
	var best := 0
	for k in order.size():
		if absf(angle_difference(angle, _starts[k] + _slice / 2.0)) < absf(angle_difference(angle, _starts[best] + _slice / 2.0)):
			best = k
	return best


## The first form is at the top.
func form_at(angle: float) -> int:
	var count := forms().size()
	return -1 if count == 0 else posmod(roundi(angle / TAU * count), count)


## The middle of a power's slice, as a direction.
func power_way(k: int) -> Vector2:
	return Vector2.UP.rotated(_starts[k] + _slice / 2.0)


func form_way(k: int) -> Vector2:
	return Vector2.UP.rotated(TAU * k / forms().size())


func _draw() -> void:
	if not forms_only:
		for k in order.size():
			_draw_power(k)
	var all := forms()
	for k in all.size():
		_draw_form(k)
	if not forms_only and all.is_empty():
		_ring(HOLE + 4.0, MIDDLE - 4.0, 0.0, TAU, DARK, Color(1, 1, 1, 0.08))
	draw_circle(size / 2.0, HOLE - 4.0, DARK, true, -1.0, true)
	if power < 0:
		_text(size / 2.0, "Pick a power", 17, Color(0.85, 0.75, 1.0), 150.0)
		return
	var shown := PowerBook.form(id(), form)
	var colour: Color = shown["colour"]
	PowerIcons.draw(self, id(), size / 2.0 - Vector2(0, 40), 21.0, colour.lightened(0.3))
	_text(size / 2.0 + Vector2(0, 8), str(PowerBook.info(id())["name"]), 18, Color.WHITE, 170.0)
	_text(size / 2.0 + Vector2(0, 38), str(all[form]["name"]), 14, colour.lightened(0.4), 150.0)
	if forms_only:
		var keys := "[LMB]  %s\n[RMB]  %s" % [shown["lmb"], shown["rmb"]]
		_text(size / 2.0 + Vector2(0, FORMS_OUT + 34.0), Glyphs.translate(keys), 16, Color.WHITE, size.x)


func _draw_power(k: int) -> void:
	var entry := PowerBook.info(order[k])
	var colour: Color = entry["colour"]
	var on := k == power
	_ring(MIDDLE, OUT if on else OUT - 6.0, _starts[k] + 0.008, _starts[k] + _slice - 0.008,
		DARK.lerp(Color(colour, 0.96), 0.5 if on else 0.07), colour if on else Color(colour, 0.3))
	if order[k] == current:  # the one you have: a bright rim
		_rim(OUT + 3.0, _starts[k] + 0.02, _starts[k] + _slice - 0.02, colour.lightened(0.3))
	var middle := size / 2.0 + power_way(k) * (MIDDLE + OUT - 6.0) / 2.0
	PowerIcons.draw(self, order[k], middle - Vector2(0, 17), 15.0, Color.WHITE if on else colour.lightened(0.15))
	_text(middle + Vector2(0, 18), str(entry["name"]).replace(" ", "\n"), 13, Color.WHITE if on else colour.lightened(0.45), 90.0)


func _draw_form(k: int) -> void:
	var entry := PowerBook.form(id(), k)
	var count := forms().size()
	var colour: Color = entry["colour"]
	var on := k == form
	var outer := FORMS_OUT if forms_only else MIDDLE - 6.0
	var half := TAU / count / 2.0 - (0.02 if count > 1 else 0.0)
	var angle := TAU * k / count
	_ring(HOLE + 2.0, outer, angle - half, angle + half, DARK.lerp(Color(colour, 0.96), 0.5 if on else 0.07), colour if on else Color(colour, 0.3))
	if id() == current and k == current_form:
		_rim(outer + 2.0, angle - half + 0.02, angle + half - 0.02, colour.lightened(0.3))
	_text(size / 2.0 + form_way(k) * (HOLE + outer) / 2.0, str(forms()[k]["name"]).replace(" ", "\n"), 18 if forms_only else 14,
		Color.WHITE if on else colour.lightened(0.45), 130.0 if forms_only else 100.0)


## A slice of a ring; angles are clockwise from the top.
func _ring(inner: float, outer: float, from: float, to: float, fill: Color, edge: Color) -> void:
	var steps := maxi(4, ceili((to - from) * 14.0))
	var line := PackedVector2Array()
	for k in steps + 1:
		line.append(size / 2.0 + Vector2.UP.rotated(lerpf(from, to, k / float(steps))) * outer)
	for k in steps + 1:
		line.append(size / 2.0 + Vector2.UP.rotated(lerpf(to, from, k / float(steps))) * inner)
	for k in steps:  # four corners at a time: a whole ring isn't a simple shape
		draw_colored_polygon(PackedVector2Array([line[k], line[k + 1], line[steps * 2 - k], line[steps * 2 + 1 - k]]), fill)
	line.append(line[0])
	draw_polyline(line, edge, 1.5, true)


func _rim(far: float, from: float, to: float, colour: Color) -> void:
	draw_arc(size / 2.0, far, from - PI / 2.0, to - PI / 2.0, 24, colour, 4.0, true)


## Centred on a spot, a line for each \n.
func _text(spot: Vector2, text: String, font_size: int, colour: Color, width: float) -> void:
	var font := get_theme_default_font()
	var lines := text.split("\n")
	var tall := font_size * 1.12
	for k in lines.size():
		var fits := font_size
		while fits > 9 and font.get_string_size(lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, fits).x > width:
			fits -= 1
		var base := spot + Vector2(-width / 2.0, (k - (lines.size() - 1) / 2.0) * tall + font_size * 0.36)
		draw_string_outline(font, base, lines[k], HORIZONTAL_ALIGNMENT_CENTER, width, fits, 4, Color(0, 0, 0, 0.6))
		draw_string(font, base, lines[k], HORIZONTAL_ALIGNMENT_CENTER, width, fits, colour)
