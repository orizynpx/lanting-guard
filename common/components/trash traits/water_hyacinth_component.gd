class_name WaterHyacinthComponent extends RefCounted
## Eceng Gondok: untargetable alone; merges into other trash as a shield.

var shield_hp: int
var speed_penalty: float
## Trash this hyacinth merged into (-1 = not merged).
var host_id: int = -1

func _init(shield_hp: int = 3, speed_penalty: float = 0.2) -> void:
	self.shield_hp = shield_hp
	self.speed_penalty = speed_penalty
