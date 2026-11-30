class_name GameSpeedController
extends RefCounted
## Cycles combat speed 1x -> 2x -> 4x -> 16x -> 1x by scaling Engine.time_scale.

signal speed_changed(multiplier : float)

const SPEEDS : Array[float] = [1.0, 2.0, 4.0, 16.0]

var _index : int = 0

func current() -> float:
	return SPEEDS[_index]

func cycle() -> void:
	_index = (_index + 1) % SPEEDS.size()
	_apply()

func reset() -> void:
	_index = 0
	_apply()

func _apply() -> void:
	Engine.time_scale = SPEEDS[_index]
	speed_changed.emit(SPEEDS[_index])
