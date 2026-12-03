class_name EnrageComponent extends RefCounted
## LimnoGuard Rusak: speeds up once its HP drops to a ratio of the maximum.

var hp_ratio: float
var speed_mult: float
## Set once the speed has changed.
var triggered: bool = false

func _init(hp_ratio: float = 0.5, speed_mult: float = 2.0) -> void:
	self.hp_ratio = hp_ratio
	self.speed_mult = speed_mult
