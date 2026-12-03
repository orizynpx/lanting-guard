class_name GridAttackComponent extends RefCounted

var offsets: Array[Vector2i] ## cells the jukung can hit, relative to its own cell
var damage: int
var cooldown: float
var timer: float
var aoe: bool ## AoE (1x1): damages every trash on the target tile
var lob: bool ## Arcs over trash to the target tile

func _init(offsets: Array[Vector2i] = [], damage: int = 1, cooldown: float = 1.0, aoe: bool = false, lob: bool = false, timer: float = 0.0) -> void:
	self.offsets = offsets
	self.damage = damage
	self.cooldown = cooldown
	self.aoe = aoe
	self.lob = lob
	self.timer = timer
