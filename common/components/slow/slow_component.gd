class_name SlowComponent extends RefCounted

var multiplier: float
var remaining: float

func _init(multiplier: float = 1.0, remaining: float = 0.0) -> void:
	self.multiplier = multiplier
	self.remaining = remaining
