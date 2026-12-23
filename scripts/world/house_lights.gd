class_name HouseLights
extends Node3D
## The houses' lights, following who's in. A house's windows light up (warm)
## when someone's home and awake after dark, go dim and orange once it's late
## (curtains drawn) and dark when everyone's asleep. The porch light is on
## after dark until the last one's in bed. Opening hours signs by the staffed
## buildings' doors say OPEN or CLOSED. Driven by TownPeople a couple of times
## a second.
##
## Windows use the same trick as the downtown buildings: an additive copy of
## the house with only the painted window glass lit (Town.NIGHT_WINDOWS).

const BRIGHT := Color(1.0, 0.82, 0.55)
const CURTAINS := Color(0.55, 0.28, 0.12)
const PORCH := Color(1.0, 0.85, 0.6)

var enabled := true  # the World settings' "Lit windows at night"
var _houses := {}  # home key -> {"windows": Node3D, "porch": MeshInstance3D, "state": String}
var _signs := {}  # place key -> [Label3D, job]
var _bright: StandardMaterial3D
var _dim: StandardMaterial3D


func build(town: Town, homes: Array) -> void:
	name = "HouseLights"
	_bright = _window_material(BRIGHT)
	_dim = _window_material(CURTAINS)
	var porch_mat := Build.glow_material(PORCH, 2.0)
	for key: String in homes:
		if not key.begins_with("lot:"):
			continue  # the apartment block has its own night windows
		var body := town.root.get_node_or_null("Districts/" + key.substr(4)) as Node3D
		if body == null:
			continue
		var model: Node3D = null
		for child in body.get_children():
			if child is Node3D and not child is CollisionShape3D and not child is Label3D and child.name != "NightWindows":
				model = child
				break
		var entry := {"state": "?"}
		if model and ResourceLoader.exists(Town.NIGHT_WINDOWS):
			var windows := model.duplicate() as Node3D
			windows.name = "HouseWindows"
			for mesh: MeshInstance3D in windows.find_children("*", "MeshInstance3D", true, false):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mesh.material_override = _bright
			windows.visible = false
			body.add_child(windows)
			entry["windows"] = windows
		var door := TownPlaces.door(key)
		var inward := TownPlaces.facing_in(key)
		var side := Vector2(-inward.y, inward.x)
		var porch_at := door + inward * (TownPlaces.DOOR_OUT - 0.15) + side * 1.1
		var porch := Build.box_mesh(Vector3(0.16, 0.22, 0.16), porch_mat, Vector3(porch_at.x, Island.FLAT + 2.3, porch_at.y))
		porch.name = "Porch" + key.substr(4)
		porch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		porch.visible = false
		add_child(porch)
		entry["porch"] = porch
		_houses[key] = entry
	_build_signs()


func _window_material(colour: Color) -> StandardMaterial3D:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if ResourceLoader.exists(Town.NIGHT_WINDOWS):
		glow.albedo_texture = load(Town.NIGHT_WINDOWS)
	glow.albedo_color = colour
	glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return glow


## OPEN / CLOSED by the door of every staffed building with a door.
func _build_signs() -> void:
	for job: String in Residents.JOBS:
		var place: String = Residents.JOBS[job]["place"]
		if not (place.begins_with("lot:") or place.begins_with("shop:")) or _signs.has(place) or job == "student":
			continue
		var door := TownPlaces.door(place)
		var out := -TownPlaces.facing_in(place)
		var side := Vector2(-out.y, out.x)
		var at := door - out * (TownPlaces.DOOR_OUT - 0.05) - side * 1.5
		var label := Label3D.new()
		label.name = "Hours" + place.substr(place.find(":") + 1).to_pascal_case().replace(" ", "")
		label.font_size = 40
		label.pixel_size = 0.005
		label.outline_size = 8
		label.shaded = false
		label.position = Vector3(at.x, Island.FLAT + 1.6, at.y)
		label.rotation.y = atan2(out.x, out.y)  # the text faces the street
		add_child(label)
		_signs[place] = [label, job]


## Lights for the hour, from TownPeople.home_states().
func update(states: Dictionary, hour: float, is_night: bool) -> void:
	for key: String in _houses:
		var entry: Dictionary = _houses[key]
		var house: Dictionary = states.get(key, {})
		var state := ""
		if enabled and is_night:
			state = str(house.get("windows", ""))
		if state != entry["state"]:
			entry["state"] = state
			if entry.has("windows"):
				var windows: Node3D = entry["windows"]
				windows.visible = not state.is_empty()
				var mat := _dim if state == "late" else _bright
				for mesh: MeshInstance3D in windows.find_children("*", "MeshInstance3D", true, false):
					mesh.material_override = mat
		var porch: MeshInstance3D = entry["porch"]
		porch.visible = enabled and is_night and bool(house.get("porch", false))
	for place: String in _signs:
		var label: Label3D = _signs[place][0]
		var job: String = _signs[place][1]
		var shift: Array = Residents.JOBS[job]["shift"]
		var open := Residents.is_open(job, hour)
		label.text = ("OPEN  %s-%s" if open else "CLOSED  opens %s") % ([_clock(shift[0]), _clock(shift[1])] if open else [_clock(shift[0])])
		label.modulate = Color(0.45, 1.0, 0.55) if open else Color(1.0, 0.45, 0.4)


static func _clock(day_hour: float) -> String:
	var h := fposmod(day_hour, 24.0)
	return "%d:%02d" % [floori(h), roundi(fmod(h, 1.0) * 60.0) % 60]


func state_of(key: String) -> String:
	return str(_houses.get(key, {}).get("state", ""))


func porch_on(key: String) -> bool:
	return _houses.has(key) and (_houses[key]["porch"] as MeshInstance3D).visible
