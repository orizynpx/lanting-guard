class_name GameSpeedController
extends RefCounted
## Cycles combat speed by scaling Engine.time_scale. Release builds: 1x/2x. Debug builds add 4x/16x.

signal speed_changed(multiplier : float)

const RELEASE_SPEEDS : Array[float] = [1.0, 2.0]
const DEBUG_SPEEDS : Array[float] = [1.0, 2.0, 4.0, 16.0]

var _speeds : Array[float] = DEBUG_SPEEDS if OS.is_debug_build() else RELEASE_SPEEDS
var _index : int = 0

func current() -> float:
	return _speeds[_index]

func cycle() -> void:
	_index = (_index + 1) % _speeds.size()
	_apply()

func reset() -> void:
	_index = 0
	_apply()

func _apply() -> void:
	Engine.time_scale = _speeds[_index]
	speed_changed.emit(_speeds[_index])
