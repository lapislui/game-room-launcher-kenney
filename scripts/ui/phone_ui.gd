class_name PhoneUI
extends Control
## Your phone (K; on a controller, Y on the island map). Four apps:
##   Map      the island, live: you, the bus, the ferry and boats, the
##            service vehicles, events going on and people out and about
##   Transit  where the bus is headed, and the ferry's sailings
##   Events   what's happening around town, how far and which way
##   People   where everyone in town is right now
## Q / E (LB / RB, or click the tabs) switch apps; up / down zoom the map or
## scroll a list; K, Esc or B put it away.

const APPS := ["Map", "Transit", "Events", "People"]
const SIZE := Vector2(340, 600)
const SCREEN := Rect2(18, 52, 304, 460)  # the screen inside the phone body
const ZOOMS := [0.0, 200.0, 100.0]  # metres across the map; 0 = the whole island
const ROLE_COLOURS := {
	"police": Color(0.35, 0.55, 1.0), "ambulance": Color(1.0, 1.0, 1.0), "fire": Color(1.0, 0.3, 0.25),
	"garbage": Color(0.55, 0.75, 0.4), "delivery": Color(0.95, 0.65, 0.35),
}
const BUS_COLOUR := Color(1.0, 0.85, 0.2)
const BOAT_COLOUR := Color(0.6, 0.95, 1.0)
const EVENT_COLOUR := Color(1.0, 0.5, 0.85)
const PERSON_COLOUR := Color(0.85, 0.85, 0.85, 0.85)

signal closed

var main: Node
var map_texture: Texture2D
var app := 0
var zoom := 1
var _body: Panel
var _tabs: Array[Button] = []
var _screen: Control
var _list: RichTextLabel
var _clock: Label
var _redraw := 0.0


func _init() -> void:
	name = "Phone"
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(owner_main: Node, texture: Texture2D) -> void:
	main = owner_main
	map_texture = texture
	_body = Panel.new()
	_body.name = "Body"
	var shell := StyleBoxFlat.new()
	shell.bg_color = Color(0.07, 0.06, 0.1, 0.97)
	shell.border_color = Color(0.55, 0.35, 0.95, 0.9)
	shell.set_border_width_all(3)
	shell.set_corner_radius_all(34)
	_body.add_theme_stylebox_override("panel", shell)
	_body.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_body.offset_left = -SIZE.x - 40.0
	_body.offset_right = -40.0
	_body.offset_top = -SIZE.y / 2.0 - 20.0
	_body.offset_bottom = SIZE.y / 2.0 - 20.0
	add_child(_body)

	_clock = Label.new()
	_clock.position = Vector2(SCREEN.position.x + 6, 22)
	_clock.size = Vector2(SCREEN.size.x - 12, 26)
	_clock.add_theme_font_size_override("font_size", 15)
	_clock.add_theme_color_override("font_color", Color(0.9, 0.85, 1.0))
	_body.add_child(_clock)

	_screen = Control.new()
	_screen.name = "Screen"
	_screen.position = SCREEN.position
	_screen.size = SCREEN.size
	_screen.clip_contents = true
	_screen.draw.connect(_draw_screen)
	_body.add_child(_screen)

	_list = RichTextLabel.new()
	_list.name = "List"
	_list.bbcode_enabled = true
	_list.position = SCREEN.position + Vector2(10, 8)
	_list.size = SCREEN.size - Vector2(20, 16)
	_list.add_theme_font_size_override("normal_font_size", 15)
	_list.add_theme_font_size_override("bold_font_size", 16)
	_list.scroll_active = true
	_body.add_child(_list)

	var row := HBoxContainer.new()
	row.position = Vector2(SCREEN.position.x, SCREEN.end.y + 10)
	row.size = Vector2(SCREEN.size.x, 34)
	row.add_theme_constant_override("separation", 4)
	_body.add_child(row)
	for k in APPS.size():
		var tab := Button.new()
		tab.text = APPS[k]
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(open_app.bind(k))
		row.add_child(tab)
		_tabs.append(tab)

	var hint := Label.new()
	hint.name = "Hint"
	hint.position = Vector2(SCREEN.position.x, SCREEN.end.y + 46)
	hint.size = Vector2(SCREEN.size.x, 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.7, 0.65, 0.85))
	hint.text = "Q / E apps    up / down zoom, scroll    K close"
	_body.add_child(hint)
	open_app(0)


func is_open() -> bool:
	return visible


func set_open(open: bool) -> void:
	visible = open
	if open:
		_refresh()
		var hint: Label = _body.get_node("Hint")
		hint.text = PhoneUI.hint_for(Glyphs.style)
	else:
		closed.emit()


static func hint_for(style: String) -> String:
	match style:
		Glyphs.KEYBOARD:
			return KeyBinds.fill("{drop_item} / {interact} apps    up / down zoom, scroll    {phone} close")
		Glyphs.PLAYSTATION:
			return "L1 / R1 apps    D-pad zoom, scroll    Circle close"
	return "LB / RB apps    D-pad zoom, scroll    B close"


func open_app(index: int) -> void:
	app = wrapi(index, 0, APPS.size())
	for k in _tabs.size():
		_tabs[k].button_pressed = k == app
	_list.visible = app != 0
	_refresh()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var handled := true
	if event.is_action_pressed("phone") or event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		set_open(false)
	elif event.is_action_pressed("drop_item") and not event is InputEventJoypadButton or event.is_action_pressed("hotbar_prev") or event.is_action_pressed("ui_left"):
		open_app(app - 1)
	elif event.is_action_pressed("interact") and not event is InputEventJoypadButton or event.is_action_pressed("hotbar_next") or event.is_action_pressed("ui_right"):
		open_app(app + 1)
	elif event.is_action_pressed("ui_up"):
		_scroll(-1)
	elif event.is_action_pressed("ui_down"):
		_scroll(1)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _scroll(step: int) -> void:
	if app == 0:
		zoom = clampi(zoom - step, 0, ZOOMS.size() - 1)  # up zooms in
		_screen.queue_redraw()
	else:
		var bar := _list.get_v_scroll_bar()
		bar.value = clampf(bar.value + step * 60.0, 0.0, bar.max_value)


func _process(delta: float) -> void:
	if not visible:
		return
	_redraw -= delta
	if _redraw > 0.0:
		return
	_redraw = 0.25
	_refresh()


func _refresh() -> void:
	if main == null:
		return
	var hour: float = main.day_night.hour if main.day_night else 12.0
	var minutes := floori(hour * 60.0)
	_clock.text = "%02d:%02d          %s" % [floori(minutes / 60.0) % 24, minutes % 60, APPS[app]]
	_screen.queue_redraw()
	if app == 0:
		return
	var lines: Array[String] = []
	match app:
		1:
			lines = transit_lines()
		2:
			lines = event_lines()
		3:
			lines = people_lines()
	var text := "\n".join(lines)
	if _list.text != text:
		var scroll := _list.get_v_scroll_bar().value
		_list.text = text
		_list.get_v_scroll_bar().set_deferred("value", scroll)


# ---------------------------------------------------------------- the apps' text

func transit_lines() -> Array[String]:
	var out: Array[String] = ["[b]Town Loop bus[/b]"]
	var hour: float = main.day_night.hour if main.day_night else 12.0
	var fleet: ServiceFleet = main.traffic.fleet if main.traffic else null
	if fleet == null or not fleet.bus_on:
		out.append("Not running today.")
	elif hour < ServiceFleet.BUS_HOURS[0] or hour >= ServiceFleet.BUS_HOURS[1]:
		out.append("Runs %s to %s. Back in the morning." % [_time(ServiceFleet.BUS_HOURS[0]), _time(ServiceFleet.BUS_HOURS[1])])
	elif fleet.bus:
		var bus := fleet.bus
		if bus.at_stop():
			out.append("At %s now." % (bus.next_stop if bus.next_stop != "" else "a stop"))  # next_stop is this one till it leaves
		else:
			out.append("On the way to %s." % (bus.next_stop if bus.next_stop != "" else "the next stop"))
		out.append("%d m from you." % roundi(_dist(bus.global_position)))
	out.append("Stops: " + ", ".join(fleet.stop_names() if fleet else []))
	out.append("")
	out.append("[b]Island ferry[/b]")
	var boats: TownBoats = main.boats
	if boats == null or not boats.enabled or boats.ferry == null:
		out.append("Not sailing today.")
	else:
		out.append("At sea." if boats.ferry.moving else "In at the pier.")
		var times: Array[String] = []
		var next := -1.0
		for t: float in TownBoats.FERRY_TIMES:
			times.append(_time(t))
			if next < 0.0 and t > hour:
				next = t
		out.append("Sails at " + ", ".join(times) + ".")
		out.append("Next sailing: %s." % (_time(next) if next >= 0.0 else "tomorrow, " + _time(TownBoats.FERRY_TIMES[0])))
	return out


func event_lines() -> Array[String]:
	var out: Array[String] = []
	var events: AmbientEvents = main.events
	if events == null or not events.enabled:
		return ["Events are switched off (pause menu, World)."]
	for e in events.current:
		var at: Vector3 = e["at"]
		var state := "  [color=#9f9](done)[/color]" if bool(e["solved"]) else ""
		out.append("[b]%s[/b]%s" % [e["title"], state])
		out.append("%d m %s" % [roundi(_dist(at)), _direction(at)])
		out.append("")
	if out.is_empty():
		out.append("Nothing going on nearby right now.")
		out.append("")
		out.append("Things happen around town now and then: a busker, someone who needs a hand, a picnic in the park.")
	return out


func people_lines() -> Array[String]:
	var out: Array[String] = []
	var town: TownPeople = main.town_people
	if town == null:
		return ["Nobody's about."]
	var people := town.people.duplicate()
	people.sort_custom(func(a: Townsperson, b: Townsperson) -> bool: return a.person_name < b.person_name)
	for person: Townsperson in people:
		var job := str(Residents.JOBS[person.work]["title"]) if Residents.JOBS.has(person.work) else ""
		var where := StaffServices.where_words(person)
		if town.claimed.has(person.person_name):
			where = "Busy with something in town"
		out.append("[b]%s[/b]%s" % [person.person_name, "  [color=#bbb](%s)[/color]" % job if job != "" else ""])
		out.append("   " + where)
	return out


static func _time(hour: float) -> String:
	var minutes := roundi(hour * 60.0)
	return "%d:%02d" % [floori(minutes / 60.0) % 24, minutes % 60]


func _dist(at: Vector3) -> float:
	var me: Vector3 = main.player.global_position
	return Vector2(at.x - me.x, at.z - me.z).length()


func _direction(at: Vector3) -> String:
	var me: Vector3 = main.player.global_position
	var angle := fposmod(rad_to_deg(MapHUD.bearing(me, at)) + 22.5, 360.0)
	return ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][floori(angle / 45.0) % 8]


# ---------------------------------------------------------------- the map app

## Everything on the map now: [label, position, colour, size]. Labels are
## shown for the bigger ones.
func map_dots() -> Array:
	var out: Array = []
	if main.town_people:
		for person in main.town_people.people:
			if not person.indoors and person.plan_key != "home":
				out.append(["", person.global_position, PERSON_COLOUR, 2.5])
	if main.traffic:
		for v: TownTraffic.Vehicle in main.traffic.vehicles:
			if v.in_use and ROLE_COLOURS.has(v.role) and v.body.visible:
				out.append([v.role.capitalize(), v.body.global_position, ROLE_COLOURS[v.role], 4.5])
		var fleet: ServiceFleet = main.traffic.fleet
		if fleet and fleet.bus and fleet.bus.visible:
			out.append(["Bus", fleet.bus.global_position, BUS_COLOUR, 5.5])
	if main.boats and main.boats.enabled:
		for boat: Node in main.get_tree().get_nodes_in_group("boats"):
			var body := boat as Node3D
			if body and body.visible:
				var ferry: bool = main.boats.ferry != null and body == main.boats.ferry.body
				out.append(["Ferry" if ferry else "", body.global_position, BOAT_COLOUR, 5.5 if ferry else 3.5])
	if main.events:
		for e in main.events.current:
			out.append(["Event", e["at"], EVENT_COLOUR, 6.0])
	for m: Array in main.map_markers():
		out.append([m[0], m[1], m[2], 4.0])
	return out


func _draw_screen() -> void:
	var c := _screen
	var view := c.size
	c.draw_rect(Rect2(Vector2.ZERO, view), Color(0.1, 0.27, 0.5))
	if app != 0:
		c.draw_rect(Rect2(Vector2.ZERO, view), Color(0.04, 0.035, 0.07))
		return
	if main == null or map_texture == null:
		return
	var me: Vector3 = main.player.global_position
	var span: float = ZOOMS[zoom] if ZOOMS[zoom] > 0.0 else Island.SIZE
	var px_per_m := view.x / span
	var centre_m := Vector2(me.x, me.z) if ZOOMS[zoom] > 0.0 else Island.ORIGIN + Vector2(Island.SIZE, Island.SIZE) / 2.0
	var to_screen := func(p: Vector2) -> Vector2: return view / 2.0 + (p - centre_m) * px_per_m
	var top_left: Vector2 = to_screen.call(Island.ORIGIN)
	c.draw_texture_rect(map_texture, Rect2(top_left, Vector2(Island.SIZE, Island.SIZE) * px_per_m), false)
	var font := get_theme_default_font()
	for dot: Array in map_dots():
		var pos: Vector3 = dot[1]
		var p: Vector2 = to_screen.call(Vector2(pos.x, pos.z))
		if not Rect2(Vector2.ZERO, view).grow(10).has_point(p):
			continue
		var r: float = dot[3]
		c.draw_circle(p, r + 1.5, Color(0, 0, 0, 0.6))
		c.draw_circle(p, r, dot[2])
		var label: String = dot[0]
		if label != "" and (r >= 5.5 or zoom > 0):  # the island view: only the big ones
			c.draw_string(font, p + Vector2(r + 3, 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.95))
	MapHUD._draw_arrow(c, to_screen.call(Vector2(me.x, me.z)), main.map_hud.heading() if main.map_hud else 0.0, 9.0)
	var scale_text := "Whole island" if ZOOMS[zoom] <= 0.0 else "%d m across" % roundi(span)
	c.draw_rect(Rect2(Vector2(0, view.y - 24), Vector2(view.x, 24)), Color(0, 0, 0, 0.55))
	c.draw_string(font, Vector2(8, view.y - 7), scale_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.9, 0.9, 1.0))
	c.draw_string(font, Vector2(view.x - 16, 18), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.45, 0.4))
