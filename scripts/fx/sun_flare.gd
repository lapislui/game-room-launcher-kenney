class_name SunFlare
extends Control
## Lens flare: soft discs in a line from the sun through the middle of the
## picture, when nothing's in the way.

## Along the line (0 the sun, 1 the middle, 2 the far side), size, colour.
const DISCS := [[0.0, 0.16, Color(1.0, 0.86, 0.6, 0.17)], [0.45, 0.035, Color(1.0, 0.75, 0.5, 0.16)], [0.8, 0.06, Color(0.6, 0.85, 1.0, 0.10)],
	[1.35, 0.025, Color(0.8, 1.0, 0.7, 0.16)], [1.7, 0.09, Color(1.0, 0.65, 0.75, 0.09)], [2.0, 0.045, Color(0.7, 0.75, 1.0, 0.13)]]

var strength := 0.0
var sun_at := Vector2.ZERO


func _init() -> void:
	name = "SunFlare"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add


func _draw() -> void:
	var middle := size / 2.0
	for disc: Array in DISCS:
		var at := sun_at.lerp(middle, disc[0]) if float(disc[0]) <= 1.0 else middle + (middle - sun_at) * (float(disc[0]) - 1.0)
		var colour: Color = disc[2]
		colour.a *= strength
		if disc[0] == 0.0:
			for k in 4:
				draw_circle(at, size.y * float(disc[1]) * (1.0 - k * 0.22), Color(colour, colour.a * 0.35), true, -1.0, true)
		else:
			draw_circle(at, size.y * float(disc[1]), colour, true, -1.0, true)
