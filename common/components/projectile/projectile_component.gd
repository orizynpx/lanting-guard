class_name ProjectileComponent extends RefCounted

var damage: int
var speed: float ## world px per second, moving right
var row: int
var max_x: float ## disappears past this x

func _init(damage: int = 5, speed: float = 192.0, row: int = 0, max_x: float = 0.0) -> void:
	self.damage = damage
	self.speed = speed
	self.row = row
	self.max_x = max_x
