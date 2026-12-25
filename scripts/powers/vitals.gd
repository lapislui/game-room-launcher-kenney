class_name Vitals
extends Node
## Your health. Only monsters hurt you. It comes back by itself after a few
## quiet seconds; at zero you're knocked out and come round by your front door.

signal changed
signal knocked_out

const FULL := 100.0
const REST := 5.0  # seconds without a hit before it starts coming back
const REGEN := 12.0  # a second

var health := FULL
var guard := 1.0  # the share of a hit that gets through (shields, armour)
var spared := 0.0  # what the guard kept off you (Payback gives it back)
var _since_hit := REST


func _init() -> void:
	name = "Vitals"


func hurt(amount: float) -> void:
	spared += amount * (1.0 - guard)
	amount *= guard
	if health <= 0.0 or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	_since_hit = 0.0
	Sfx.play_at(get_parent() as Node3D, "thud", -2.0, 0.6)
	changed.emit()
	if health <= 0.0:
		knocked_out.emit()


func heal(amount := FULL) -> void:
	health = minf(FULL, health + amount)
	changed.emit()


func _physics_process(delta: float) -> void:
	if health >= FULL:
		return
	_since_hit += delta
	if _since_hit >= REST:
		heal(REGEN * delta)
