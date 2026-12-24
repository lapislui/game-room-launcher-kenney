class_name BigThing
extends Node3D
## Something a big move leaves in the world for a while: a wave, a little moon,
## a sanctuary. It has no mind of its own: `BigMoves` gives it what to do every
## step and what to do at the end.

var powers: Powers
var age := 0.0
var life := 1.0
var state := {}  # whatever the move needs to remember
var _step: Callable
var _end: Callable
var _next := 0.0


static func make(owner_powers: Powers, at: Vector3, seconds: float, step: Callable, end := Callable()) -> BigThing:
	var out := BigThing.new()
	out.powers = owner_powers
	out.life = seconds
	out._step = step
	out._end = end
	owner_powers.root.add_child(out)
	out.global_position = at
	return out


## True once every so many seconds.
func beat(every: float) -> bool:
	if age < _next:
		return false
	_next = age + every
	return true


func _physics_process(delta: float) -> void:
	if (powers.main.monsters as Monsters).frozen:
		return  # a game's running
	age += delta
	_step.call(self, delta)
	if age >= life:
		if _end.is_valid():
			_end.call(self)
		queue_free()
