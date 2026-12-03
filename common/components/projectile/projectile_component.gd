class_name ProjectileComponent extends RefCounted

var damage: int
var velocity: Vector2 ## world px per second (straight shots)
var max_distance: float
var travelled: float
var aoe: bool
var lob: bool
var start: Vector2
var target: Vector2
var flight_seconds: float ## lob only
var elapsed: float

func _init(damage: int = 1, velocity: Vector2 = Vector2.ZERO, max_distance: float = 0.0, aoe: bool = false, lob: bool = false, start: Vector2 = Vector2.ZERO, target: Vector2 = Vector2.ZERO, flight_seconds: float = 0.0) -> void:
	self.damage = damage
	self.velocity = velocity
	self.max_distance = max_distance
	self.aoe = aoe
	self.lob = lob
	self.start = start
	self.target = target
	self.flight_seconds = flight_seconds
	self.travelled = 0.0
	self.elapsed = 0.0
