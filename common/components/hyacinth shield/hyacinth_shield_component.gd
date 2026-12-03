class_name HyacinthShieldComponent extends RefCounted
## Eceng Gondok merged into a trash: absorbs hits first (no carry-over) and slows the trash.

var hp: int
var speed_penalty: float

func _init(hp: int = 3, speed_penalty: float = 0.2) -> void:
	self.hp = hp
	self.speed_penalty = speed_penalty
