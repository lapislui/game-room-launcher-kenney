class_name GuildStaff
extends StaticBody3D
## Maeve behind the Guild's counter, or Bram at the forge. E to talk.

const GREET := {"Maeve": "Over here! Mind the slime on the floor.", "Bram": "Hot metal. Watch your sleeves."}

var main: Node
var who := "Maeve"
var _look: CharacterLook
var _bubble: Label3D
var _left := 0.0
var _greeted := false


func _init(owner_main: Node, person: String) -> void:
	name = person
	main = owner_main
	who = person
	_look = PersonLook.create(person)
	if _look == null:
		_look = CharacterLook.new().build(Color(0.78, 0.58, 0.45), Color(0.5, 0.2, 0.2), Color(0.2, 0.18, 0.24), Color(0.3, 0.12, 0.1), 1)
	add_child(_look)
	var shape := Build.cylinder_shape(0.35, 1.75, Vector3(0, 0.875, 0))
	add_child(shape)
	add_child(_label(person, 2.0, 26, Color(1.0, 0.86, 0.55)))
	_bubble = _label("", 2.2, 34, Color(1.0, 0.97, 0.88))
	_bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_bubble.visible = false
	add_child(_bubble)


func _label(text: String, up: float, font_size: int, colour: Color) -> Label3D:
	var out := Label3D.new()
	out.text = text
	out.position.y = up
	out.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	out.font_size = font_size
	out.pixel_size = 0.0045
	out.outline_size = 9
	out.width = 560
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.modulate = colour
	return out


func _ready() -> void:
	add_to_group("interactable")
	Placeable.apply_layer(self, DayNight.OUTSIDE)


func get_prompt() -> String:
	if who == "Bram":
		return "[E]  Bram: swords"
	var quests: Quests = main.quests
	if not quests.joined:
		return "[E]  Maeve: join the Guild"
	return "[E]  Maeve: hand in \"%s\"" % quests.current()["title"] if quests.is_ready() else "[E]  Maeve: quests and supplies"


func use(player: Node) -> void:
	main.open_guild(who)
	player.did("talk")


func _physics_process(delta: float) -> void:
	var away: float = main.player.global_position.distance_to(global_position)
	if away > 30.0:
		_greeted = false
		return
	if away < 6.0 and not _greeted:
		_greeted = true
		_left = 4.0
		_bubble.text = GREET[who]
		_bubble.visible = true
	_left -= delta
	if _left <= 0.0:
		_bubble.visible = false
	_look.animate(delta, "wave" if _left > 2.4 else ("tinker" if who == "Bram" else "stand"), 0.0)
