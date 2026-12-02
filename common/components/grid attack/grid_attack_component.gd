class_name GridAttackComponent extends RefCounted

var offsets: Array[Vector2i] 
var damage: int
var cooldown: float
var timer: float

func _init(offsets: Array[Vector2i] = [], damage: int = 5, cooldown: float = 1.0, timer: float = 0.0) -> void:
	self.offsets = offsets
	self.damage = damage
	self.cooldown = cooldown
	self.timer = timer
