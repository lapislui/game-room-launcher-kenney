class_name TreasureChest
extends StaticBody3D
## A chest: open it once a trip, and what's in it comes to you.

var loot := {}
var shut := ""  # why it won't open yet ("" when it will)
var is_open := false
var _look: Node3D


static func make(what: Dictionary, locked := "") -> TreasureChest:
	var chest := TreasureChest.new()
	chest.loot = what
	chest.shut = locked
	chest._look = MineKit.model("chest_rich" if not locked.is_empty() else "chest")
	chest.add_child(chest._look)
	chest.add_child(Build.box_shape(Vector3(1.1, 0.75, 0.7), Vector3(0, 0.375, 0)))
	return chest


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	if is_open:
		return ""
	return "[E]  Open the chest" if shut.is_empty() else "It won't open. %s" % shut


func use(player: Node) -> void:
	if is_open:
		return
	if not shut.is_empty():
		Sfx.play_at(self, "knock", -6.0, 1.3)
		player.toast("It won't open. %s" % shut)
		return
	is_open = true
	Sfx.play_at(self, "door_open", -4.0, 1.3)
	Sfx.play_at(self, "chime", -8.0, 1.2)
	var lid := _look.find_child("Lid", true, false) as Node3D
	if lid:
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(lid, "rotation:x", 1.9, 0.5)
	PowerFx.burst(get_parent(), global_position + Vector3(0, 0.7, 0), Color(1.0, 0.8, 0.35), 40, 3.5, 0.1, 0.9)
	Loot.scatter(get_parent() as Node3D, global_position + Vector3(0, 0.7, 0), loot, player as CharacterBody3D, global_position.y)
	player.did("chest")
