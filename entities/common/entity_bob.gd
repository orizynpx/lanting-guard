class_name EntityBob
extends RefCounted
## Floating on the river: a sprite's y offset bobs 1 gameplay px up and down around its rest
## position, in whole pixels. Each entity gets its own speed and phase so a crowd does not move in
## step. Driven by game time (follows pause and fast forward).

const AMPLITUDE := 1.0
const PERIOD_MIN := 1.1
const PERIOD_MAX := 1.7

var rest_y : float
var _period : float
var _phase : float
var _time : float = 0.0

func _init(rest_offset_y : float) -> void:
	rest_y = rest_offset_y
	_period = randf_range(PERIOD_MIN, PERIOD_MAX)
	_phase = randf() * TAU

## Advances the bob and returns the y offset to use this frame.
func step(delta : float) -> float:
	_time += delta
	return rest_y + roundf(AMPLITUDE * sin(TAU * _time / _period + _phase))
