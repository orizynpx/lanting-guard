class_name GameSpeedController
extends RefCounted
## Cycles combat speed by scaling Engine.time_scale: 1x (fast forward off) -> 2x -> 3x -> 1x.

signal speed_changed(multiplier : float)

const SPEEDS : Array[float] = [1.0, 2.0, 3.0]

var _index : int = 0

func current() -> float:
	return SPEEDS[_index]

func index() -> int:
	return _index

func cycle() -> void:
	_index = (_index + 1) % SPEEDS.size()
	_apply()

func reset() -> void:
	_index = 0
	_apply()

func _apply() -> void:
	Engine.time_scale = SPEEDS[_index]
	speed_changed.emit(SPEEDS[_index])
