class_name PetDial
extends PowerDial
## The pets in a ring, each with its picture (assets/models/pets/<id>_icon.png,
## made by tests/tools/render_pets.gd with ICONS=1).

const RIM := 262.0

var _pictures := {}


func _init() -> void:
	custom_minimum_size = Vector2.ONE * (RIM + 8.0) * 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slice = TAU / Pets.LIST.size()
	for k in Pets.LIST.size():
		var which := str(Pets.LIST[k]["id"])
		order.append(which)
		_starts.append((k - 0.5) * _slice)
		var picture := "res://assets/models/pets/%s_icon.png" % which
		if ResourceLoader.exists(picture):
			_pictures[which] = load(picture)


func at(spot: Vector2) -> Vector2i:
	if spot.length() < HOLE or spot.length() > RIM + 6.0:
		return Vector2i(-1, -1)
	return Vector2i(power_at(fposmod(atan2(spot.x, -spot.y), TAU)), -1)


func _draw() -> void:
	for k in order.size():
		var about := Pets.info(order[k])
		var colour: Color = about["colour"]
		var on := k == power
		_ring(HOLE + 2.0, RIM if on else RIM - 6.0, _starts[k] + 0.012, _starts[k] + _slice - 0.012,
			DARK.lerp(Color(colour, 0.96), 0.4 if on else 0.08), colour if on else Color(colour, 0.35))
		if order[k] == current:
			_rim(RIM + 3.0, _starts[k] + 0.03, _starts[k] + _slice - 0.03, colour.lightened(0.3))
		var middle := size / 2.0 + power_way(k) * (HOLE + RIM) / 2.0
		if _pictures.has(order[k]):
			var wide := 128.0 if on else 116.0
			draw_texture_rect(_pictures[order[k]], Rect2(middle - Vector2(wide / 2.0, wide / 2.0 + 12.0), Vector2.ONE * wide), false, Color.WHITE if on else Color(0.85, 0.85, 0.9))
		_text(middle + Vector2(0, 58), str(about["name"]), 15, Color.WHITE if on else colour.lightened(0.45), 130.0)
	draw_circle(size / 2.0, HOLE - 4.0, DARK, true, -1.0, true)
	_text(size / 2.0, "Pick a pet" if power < 0 else str(Pets.info(id())["name"]), 19, Color(0.85, 0.75, 1.0) if power < 0 else Color.WHITE, 160.0)
