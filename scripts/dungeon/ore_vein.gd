class_name OreVein
extends StaticBody3D
## A lump of rock with crystals or iron in it. E knocks a piece off, and so
## does a sword. It's grown back the next time you come down.

const FULL := 3

var kind := "crystal"
var left := FULL
var _look: Node3D


static func make(which: String) -> OreVein:
	var vein := OreVein.new()
	vein.kind = which
	vein.name = "Vein_" + which
	vein._look = MineKit.model("vein_" + which)
	vein.add_child(vein._look)
	vein.add_child(Build.box_shape(Vector3(1.4, 1.1, 1.1), Vector3(0, 0.5, 0)))
	return vein


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("vein")


func item() -> String:
	return "crystal" if kind == "crystal" else "iron_ore"


func get_prompt() -> String:
	return "[E]  Break off some %s (%d left)" % ["crystal" if kind == "crystal" else "iron ore", left] if left > 0 else ""


func use(player: Node) -> void:
	chip(player as CharacterBody3D)


func chip(player: CharacterBody3D) -> void:
	if left <= 0:
		return
	left -= 1
	var at := global_position + Vector3(0, 1.0, 0)
	var shade := Mine.BLUE if kind == "crystal" else Color(0.95, 0.6, 0.3)
	PowerFx.burst(get_parent(), at, shade, 18, 4.0, 0.09, 0.5, "rock" if kind == "ore" else "spark")
	Sfx.play_at(self, "clang", -8.0, 1.5 if kind == "crystal" else 1.0)
	Loot.scatter(get_parent() as Node3D, at, {item(): 1}, player, global_position.y)
	create_tween().tween_property(_look, "scale", Vector3.ONE * (0.55 + 0.15 * left), 0.15)
