extends Node

class_name PhaseManager

signal phase_changed(new_phase: int)

@export var phase_two_threshold: float = 0.66
@export var phase_three_threshold: float = 0.33
@export var speed_multipliers := {1: 1.0, 2: 1.2, 3: 1.4}
@export var damage_multipliers := {1: 1.0, 2: 1.2, 3: 1.5}

var _current_phase: int = 1

func update_phase(current_health: int, max_health: int) -> int:
	var ratio := float(current_health) / float(max_health)
	var new_phase := 1
	if ratio <= phase_three_threshold:
		new_phase = 3
	elif ratio <= phase_two_threshold:
		new_phase = 2
	if new_phase != _current_phase:
		_current_phase = new_phase
		phase_changed.emit(_current_phase)
	return _current_phase

func get_phase() -> int:
	return _current_phase

func speed_multiplier() -> float:
	return speed_multipliers.get(_current_phase, 1.0)

func damage_multiplier() -> float:
	return damage_multipliers.get(_current_phase, 1.0)
