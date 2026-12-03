class_name ExplodeComponent extends RefCounted
## Aki Mobil: explodes when destroyed or when it hits a jukung, damaging nearby jukung.

var damage: int
var radius_tiles: int
## Set when it has exploded, so it explodes only once.
var exploded: bool = false

func _init(damage: int = 2, radius_tiles: int = 1) -> void:
	self.damage = damage
	self.radius_tiles = radius_tiles
