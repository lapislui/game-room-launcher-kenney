class_name GuildUI
extends PanelUI
## Talking to Maeve (quests, potions, scrolls) or Bram (swords). Made the first
## time you talk to one of them.

const SHOP := {
	"potion_health": {"coin": 12, "slime_gel": 1},
	"potion_speed": {"coin": 12, "bat_wing": 1},
	"potion_strength": {"coin": 18, "crystal": 2},
	"scroll_home": {"coin": 10},
}
## What Bram wants for each sword; it takes the one before it.
const FORGE := [
	["sword_iron", {"coin": 20}],
	["sword_steel", {"sword_iron": 1, "coin": 60, "iron_ore": 6}],
	["sword_crystal", {"sword_steel": 1, "coin": 120, "crystal": 12}],
	["sword_golemheart", {"sword_crystal": 1, "coin": 250, "golem_heart": 2}],
]

var quests: Quests
var who := "Maeve"
var _name: Label
var _says: Label
var _purse: Label
var _rows: VBoxContainer


func setup(owner_player: Node, owner_quests: Quests) -> void:
	name = "GuildWindow"
	player = owner_player
	quests = owner_quests
	close_actions = ["menu", "interact"]
	var top := HBoxContainer.new()
	box.add_child(top)
	_name = heading("")
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_name)
	var coin := TextureRect.new()
	coin.texture = ItemDB.icon("coin")
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.custom_minimum_size = Vector2(28, 28)
	top.add_child(coin)
	_purse = heading("")
	top.add_child(_purse)
	_says = Label.new()
	_says.custom_minimum_size = Vector2(640, 0)
	_says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_says.add_theme_font_size_override("font_size", 19)
	box.add_child(_says)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	box.add_child(_rows)
	var hint := Label.new()
	KeyBinds.label(hint, "[E]  Goodbye")
	hint.modulate = Color(1, 1, 1, 0.6)
	box.add_child(hint)


func open(person: String) -> void:
	who = person
	_name.text = "Maeve, of the Guild" if who == "Maeve" else "Bram, blacksmith"
	_says.text = _greeting()
	refresh()
	open_window()


func _greeting() -> String:
	if who == "Bram":
		if best_sword() < 0:
			return "No sword? Can't have that." if quests.joined else "Talk to Maeve first. She does the names, I do the metal."
		if best_sword() == FORGE.size() - 1:
			return "I've got nothing left to teach that blade. Look after it."
		return "Let's see it. Hm. I can do better, if you bring me what it needs."
	if not quests.joined:
		return "New face! This is the Adventurers' Guild. We look after the Crystal Mine, and right now the mine could use some looking after. Want in? You get a sword and a potion."
	if quests.is_ready():
		return "I heard the lift. Well?"
	if quests.taken:
		return quests.current()["ask"]
	return "Good timing. I've got something for you."


## Where your best sword stands in FORGE, -1 for none.
func best_sword() -> int:
	for k in range(FORGE.size() - 1, -1, -1):
		if player.inventory.count_of(FORGE[k][0]) > 0:
			return k
	return -1


func refresh() -> void:
	_purse.text = str(player.inventory.count_of("coin"))
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	if who == "Bram":
		_fill_forge()
	else:
		_fill_guild()
	var first := _rows.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return not b.disabled)
	if not first.is_empty():
		_focus.call_deferred(first[0])


func _focus(button: Button) -> void:
	if is_instance_valid(button) and button.is_visible_in_tree():
		button.grab_focus()


func _fill_guild() -> void:
	if not quests.joined:
		_row("", "Join the Guild", _text_of(Quests.JOINING), "Join", true, func() -> void:
			quests.join()
			_says.text = "Welcome in. Swing it with {throw}. Now, about those slimes..."
			_says.text = Glyphs.translate(_says.text))
		return
	var quest := quests.current()
	var what := "%s   %d / %d" % [quest["title"], quests.progress(), quest["need"]] if quests.taken else str(quest["title"])
	var reward := "Reward: " + _text_of(quest["reward"])
	if quests.taken:
		_row("", what, reward, "Hand in", quests.is_ready(), func() -> void: _says.text = quests.hand_in())
	else:
		_row("", what, reward, "Take it", true, func() -> void:
			quests.take()
			_says.text = quest["ask"])
	_rows.add_child(heading("Supplies", 18))
	for id: String in SHOP:
		_shop_row(id, SHOP[id], "Buy", ItemDB.def(id)["desc"])


func _fill_forge() -> void:
	if not quests.joined:
		return
	var next := best_sword() + 1
	if next >= FORGE.size():
		return
	var id: String = FORGE[next][0]
	_shop_row(id, FORGE[next][1], "Buy" if next == 0 else "Forge it", "%d damage a swing" % int(ItemDB.SWORDS[id]["damage"]))


func _shop_row(id: String, cost: Dictionary, verb: String, about: String) -> void:
	_row(id, ItemDB.display_name(id), "%s\n%s" % [Glyphs.translate(about), _cost_text(cost)], verb, quests.can_pay(cost), func() -> void:
		if quests.buy(id, cost):
			Sfx.play_at(player, "clang" if who == "Bram" else "coin", -4.0)
			if who == "Bram":
				player.did("forge")
				if id == "sword_golemheart":
					player.did("golemheart")
				_says.text = "There. Mind the edge, it doesn't know you yet.")


## "60 coins (you have 12), ..."
func _cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for id: String in cost:
		var have: int = player.inventory.count_of(id)
		var part := "your %s" % ItemDB.display_name(id).to_lower() if ItemDB.SWORDS.has(id) else _how_many(id, cost[id])
		if have < int(cost[id]):
			part += " (you have %d)" % have
		parts.append(part)
	return "Costs " + ", ".join(parts)


## "2 bat wings"
static func _how_many(id: String, count: int) -> String:
	var word := ItemDB.display_name(id).to_lower()
	if count != 1 and not id in ["coin", "iron_ore", "slime_gel"]:
		word += "s"
	return "%d %s" % [count, word]


static func _text_of(what: Dictionary) -> String:
	var parts: Array[String] = []
	for id: String in what:
		parts.append(_how_many(id, what[id]))
	return ", ".join(parts)


func _row(icon_id: String, title: String, about: String, verb: String, can: bool, act: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	if not icon_id.is_empty():
		var picture := TextureRect.new()
		picture.texture = ItemDB.icon(icon_id)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.custom_minimum_size = Vector2(56, 56)
		row.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 18)
	words.add_child(name_label)
	var small := Label.new()
	small.text = about
	small.modulate = Color(1, 1, 1, 0.7)
	small.add_theme_font_size_override("font_size", 14)
	words.add_child(small)
	row.add_child(words)
	var button := Button.new()
	button.text = verb
	button.custom_minimum_size = Vector2(110, 40)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.disabled = not can
	button.pressed.connect(func() -> void:
		act.call()
		refresh())
	row.add_child(button)
	_rows.add_child(row)
