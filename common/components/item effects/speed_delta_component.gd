class_name SpeedDeltaComponent extends RefCounted
## Temporary change to a trash's speed multiplier (Bola Lumpur mud).

var delta: float
var remaining: float

func _init(delta: float = 0.0, remaining: float = 0.0) -> void:
	self.delta = delta
	self.remaining = remaining
