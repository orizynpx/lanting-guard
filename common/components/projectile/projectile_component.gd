class_name ProjectileComponent extends RefCounted

var damage: int
var velocity: Vector2 ## world px per second
var max_distance: float ## disappears after flying this far
var travelled: float

func _init(damage: int = 5, velocity: Vector2 = Vector2.ZERO, max_distance: float = 0.0, travelled: float = 0.0) -> void:
	self.damage = damage
	self.velocity = velocity
	self.max_distance = max_distance
	self.travelled = travelled
