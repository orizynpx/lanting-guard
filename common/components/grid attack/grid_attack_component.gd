class_name GridAttackComponent extends RefCounted

var range_tiles: int 
var damage: int
var cooldown: float
var timer: float

func _init(range_tiles: int = 3, damage: int = 5, cooldown: float = 1.0, timer: float = 0.0) -> void:
	self.range_tiles = range_tiles
	self.damage = damage
	self.cooldown = cooldown
	self.timer = timer
